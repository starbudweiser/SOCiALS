// SOCiALS — barre latérale (236 px) et rail réduit (72 px) : maquettes 1 et 2.
import SwiftUI

struct SidebarView: View {
    @ObservedObject var model: AppModel

    /// Masquée, la barre glisse vers la gauche : son contenu garde sa largeur, calé à droite, et la fenêtre le rogne.
    var body: some View {
        let w = model.compact ? M.rail : M.sidebar
        ZStack(alignment: .topLeading) {
            VisualEffect(material: .sidebar)
            DragRegion().frame(height: M.bar)
            Group {
                if model.compact { RailContent(model: model).transition(.opacity) }
                else { ExpandedContent(model: model).transition(.opacity) }
            }
        }
        .frame(width: w)
        .overlay(alignment: .trailing) { Rectangle().fill(Theme.sep).frame(width: 0.5) }
        .frame(width: model.sidebarHidden ? 0 : w, alignment: .trailing)
        .clipped()
        .allowsHitTesting(!model.sidebarHidden)
    }
}

// MARK: - Barre complète

struct ExpandedContent: View {
    @ObservedObject var model: AppModel

    var body: some View {
        // la barre du haut vient APRÈS la liste dans la pile : la liste (vue AppKit) s'étend jusqu'au haut de la fenêtre,
        // et le bouton, lui aussi une vue AppKit, doit être au-dessus pour recevoir le clic
        ZStack(alignment: .top) {
            sidebarBody
            HStack {
                Spacer()
                IconButton(symbol: "sidebar.left", help: L.t("side.collapse"), appKit: true) { model.toggleSidebar() }
            }
            .padding(.trailing, 4).frame(height: M.bar)
        }
    }

    private var sidebarBody: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: M.bar)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(model.sections) { section in
                        Text(L.t(section.category.titleKey))
                            .font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.text2)
                            .padding(.init(top: 15, leading: 10, bottom: 5, trailing: 10))
                        ForEach(section.accounts) { a in
                            if let s = model.sessions[a.id] { SidebarRow(model: model, session: s, account: a) }
                        }
                    }
                }
                .padding(.horizontal, 10)
            }
            HStack(spacing: 8) {
                Button { withAnimation(.spring(response: 0.35, dampingFraction: 1)) { model.showAdd = true } } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.accentColor)
                        Text(L.t("side.add")).font(.system(size: 13, weight: .medium)).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12).pill(height: 34).contentShape(Capsule())
                }
                .buttonStyle(.plain)
                IconButton(symbol: "slider.horizontal.3", size: 30, help: L.t("side.settings")) { AppDelegate.shared?.showSettings() }
            }
            .padding(.horizontal, 10).padding(.top, 8).padding(.bottom, 12)
        }
    }
}

struct SidebarRow: View {
    @ObservedObject var model: AppModel
    @ObservedObject var session: ServiceSession
    let account: Account
    @State private var hover = false

    private var selected: Bool { model.selectedID == account.id }
    private var awake: Bool { session.appearsLoaded }

    var body: some View {
        HStack(spacing: 9) {
            ServiceTile(account: account, icon: session.icon, size: 22).opacity(awake ? 1 : 0.5)
            (Text(account.displayName) + Text(account.label.isEmpty ? "" : " · \(account.label)").foregroundColor(Theme.text2))
                .font(.system(size: 13)).lineLimit(1).truncationMode(.tail)
                .foregroundStyle(awake ? Color.primary : Theme.text2)
            Spacer(minLength: 4)
            if session.unread > 0 { CountBadge(count: session.unread) }
            else if session.isApp { if session.running { Circle().fill(Theme.green).frame(width: 6, height: 6).padding(.trailing, 3) } }
            else if !awake { Image(systemName: "moon").font(.system(size: 12)).foregroundStyle(Theme.text3) }
        }
        .padding(.horizontal, 10)
        .frame(height: M.rowHeight)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(selected ? Theme.fill2 : hover ? Theme.fill : .clear))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture { model.select(account.id, launch: true) }
        .draggable(account.id.uuidString)
        .dropDestination(for: String.self) { items, _ in
            if let s = items.first, let id = UUID(uuidString: s) { model.move(id, before: account.id) }
            return true
        }
        .contextMenu { AccountMenu(model: model, session: session, account: account) }
        .help(account.displayName + (account.label.isEmpty ? "" : " · \(account.label)"))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(account.displayName + (account.label.isEmpty ? "" : " \(account.label)") + (session.unread > 0 ? ", \(L.unreadLine(session.unread))" : ""))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Menu contextuel d'un compte (barre latérale et rail).
struct AccountMenu: View {
    @ObservedObject var model: AppModel
    @ObservedObject var session: ServiceSession
    let account: Account

    var body: some View {
        if account.isApp { appMenu } else { webMenu }
    }

    @ViewBuilder private var appMenu: some View {
        Button(L.t("ctx.openapp")) { session.launchApp() }
        Button(L.t("ctx.reveal")) { if let u = AppLink.url(for: account) { NSWorkspace.shared.activateFileViewerSelecting([u]) } }
        Button(L.t("ctx.chooseapp")) { session.chooseApp() }
        Divider()
        Button(L.t("ctx.rename")) {
            if let name = Dialogs.rename(current: account.label, account: account) { model.update(account.id) { $0.label = name } }
        }
        Button(L.t("ctx.up")) { model.nudge(account.id, up: true) }
        Button(L.t("ctx.down")) { model.nudge(account.id, up: false) }
        Divider()
        Button(L.t("ctx.remove")) {
            if Dialogs.confirm(title: L.t("svc.remove.title", account.displayName), text: L.t("app.remove.text"), button: L.t("svc.remove.confirm")) {
                model.remove(account.id)
            }
        }
    }

    @ViewBuilder private var webMenu: some View {
        Button(L.t("ctx.reload")) { session.reload() }
        if session.isLoaded { Button(L.t("ctx.sleep")) { session.hibernate() } } else { Button(L.t("ctx.wake")) { session.wake() } }
        Toggle(L.t("ctx.notifs"), isOn: Binding(get: { account.notifications }, set: { v in model.update(account.id) { $0.notifications = v } }))
        Divider()
        Button(L.t("ctx.rename")) {
            if let name = Dialogs.rename(current: account.label, account: account) { model.update(account.id) { $0.label = name } }
        }
        Button(L.t("ctx.up")) { model.nudge(account.id, up: true) }
        Button(L.t("ctx.down")) { model.nudge(account.id, up: false) }
        Divider()
        Button(L.t("ctx.clear")) {
            if Dialogs.confirm(title: L.t("svc.clear.title", account.displayName), text: L.t("svc.clear.text"), button: L.t("svc.clear.confirm")) {
                Task { await session.eraseData(); if model.selectedID == account.id { session.wake() } }
            }
        }
        Button(L.t("ctx.remove")) {
            if Dialogs.confirm(title: L.t("svc.remove.title", account.displayName), text: L.t("svc.remove.text"), button: L.t("svc.remove.confirm")) {
                model.remove(account.id)
            }
        }
    }
}

// MARK: - Rail réduit

struct RailContent: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 44)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 3) {
                    ForEach(Array(model.sections.enumerated()), id: \.element.id) { i, section in
                        if i > 0 { Rectangle().fill(Theme.sep).frame(width: 28, height: 0.5).padding(.vertical, 4) }
                        ForEach(section.accounts) { a in
                            if let s = model.sessions[a.id] { RailItem(model: model, session: s, account: a) }
                        }
                    }
                }
                .padding(.top, 6)
            }
            Button { withAnimation(.spring(response: 0.35, dampingFraction: 1)) { model.showAdd = true } } label: {
                Image(systemName: "plus").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.accentColor)
                    .frame(width: 34, height: 34).background(Circle().fill(Theme.fill))
            }
            .buttonStyle(.plain).help(L.t("side.add")).padding(.vertical, 12)
        }
        .frame(width: M.rail)
    }
}

struct RailItem: View {
    @ObservedObject var model: AppModel
    @ObservedObject var session: ServiceSession
    let account: Account
    @State private var hover = false
    private var selected: Bool { model.selectedID == account.id }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ServiceTile(account: account, icon: session.icon, size: 28).opacity(session.appearsLoaded ? 1 : 0.5)
                .frame(width: 48, height: 36)
            if session.isApp, session.running {
                Circle().fill(Theme.green).frame(width: 6, height: 6).offset(x: -4, y: 28)
            }
            if session.unread > 0 {
                Text(session.unread > 99 ? "99+" : "\(session.unread)")
                    .font(.system(size: 10, weight: .semibold).monospacedDigit()).foregroundStyle(.white)
                    .padding(.horizontal, 4).frame(minWidth: 16, minHeight: 16)
                    .background(Capsule().fill(Theme.red))
                    .overlay(Capsule().stroke(Color(nsColor: .windowBackgroundColor).opacity(0.0), lineWidth: 0))
                    .offset(x: 0, y: -3)
            }
        }
        .frame(width: 48, height: 36)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(selected ? Theme.fill2 : hover ? Theme.fill : .clear))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture { model.select(account.id, launch: true) }
        .draggable(account.id.uuidString)
        .dropDestination(for: String.self) { items, _ in
            if let s = items.first, let id = UUID(uuidString: s) { model.move(id, before: account.id) }
            return true
        }
        .contextMenu { AccountMenu(model: model, session: session, account: account) }
        .help(account.displayName + (account.label.isEmpty ? "" : " · \(account.label)"))
        .accessibilityLabel(account.displayName + (account.label.isEmpty ? "" : " \(account.label)"))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}
