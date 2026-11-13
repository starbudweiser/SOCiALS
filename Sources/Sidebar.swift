// SOCiALS — panneau de verre flottant (300 px) et son mode icônes seules (64 px) : refonte, étape 1 (C1, C2, C3).
import SwiftUI

struct SidebarView: View {
    @ObservedObject var model: AppModel

    /// Masqué, le panneau glisse vers la gauche (un décalage, plus une largeur) ; avec « réduire les animations », il s'efface en fondu.
    var body: some View {
        let w = model.compact ? M.rail : M.panel
        let hidden = model.sidebarHidden
        ZStack(alignment: .topLeading) {
            DragRegion().frame(height: M.topRow)
            Group {
                if model.compact { RailContent(model: model).transition(.opacity) }
                else { ExpandedContent(model: model).transition(.opacity) }
            }
        }
        .frame(width: w).frame(maxHeight: .infinity)
        .glass(radius: M.panelRadius)
        .padding(.leading, M.gap).padding(.vertical, M.gap)
        .offset(x: hidden && !M.reduceMotion ? -(w + 2 * M.gap) : 0)
        .opacity(hidden && M.reduceMotion ? 0 : 1)
        .allowsHitTesting(!hidden)
        .accessibilityHidden(hidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Panneau complet

struct ExpandedContent: View {
    @ObservedObject var model: AppModel
    @State private var query = ""

    private var filtered: [AccountSection] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return model.sections }
        return model.sections.compactMap { sec in
            let l = sec.accounts.filter { $0.displayName.lowercased().contains(q) || $0.label.lowercased().contains(q) }
            return l.isEmpty ? nil : AccountSection(category: sec.category, accounts: l)
        }
    }

    var body: some View {
        // la rangée du haut vient APRÈS la liste dans la pile : la liste (vue AppKit) peut s'étendre jusqu'au haut de la fenêtre,
        // et le bouton, lui aussi une vue AppKit, doit être au-dessus pour recevoir le clic
        ZStack(alignment: .top) {
            sidebarBody
            HStack {
                Spacer()
                IconButton(symbol: "sidebar.left", size: 30, help: L.t("side.collapse"), appKit: true) { model.toggleSidebar() }
            }
            .padding(.trailing, 10).frame(height: M.topRow)
        }
    }

    private var search: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(Theme.text3)
            TextField(L.t("side.search"), text: $query).textFieldStyle(.plain).font(.system(size: 12.5))
        }
        .padding(.horizontal, 12).frame(height: 30)
        .background(Capsule().fill(Theme.fill))
        .padding(.horizontal, 10)
    }

    private var placeholder: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach([0.55, 0.4], id: \.self) { o in
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 36 * 0.27, style: .continuous).fill(Theme.fill2).frame(width: 36, height: 36)
                    VStack(alignment: .leading, spacing: 6) {
                        Capsule().fill(Theme.fill2).frame(width: o > 0.5 ? 82 : 66, height: 9)
                        Capsule().fill(Theme.fill).frame(width: o > 0.5 ? 118 : 104, height: 8)
                    }
                    Spacer(minLength: 0)
                }
                .opacity(o)
            }
            Text(L.t("side.empty")).font(.system(size: 12)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.init(top: 16, leading: 14, bottom: 16, trailing: 14))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.sep, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
        .padding(.horizontal, 14).padding(.top, 12)
    }

    private var sidebarBody: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: M.topRow)
            if model.accounts.isEmpty {
                placeholder
                Spacer(minLength: 0)
            } else {
                search
                let list = filtered
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(list) { section in
                            Text(L.t(section.category.titleKey))
                                .font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.text2)
                                .padding(.init(top: 12, leading: 10, bottom: 5, trailing: 10))
                            ForEach(section.accounts) { a in
                                if let s = model.sessions[a.id] { SidebarRow(model: model, session: s, account: a) }
                            }
                        }
                        if list.isEmpty {
                            Text(L.t("quick.none")).font(.system(size: 12)).foregroundStyle(Theme.text2).frame(maxWidth: .infinity, minHeight: 60)
                        }
                    }
                    .padding(.horizontal, 10).padding(.top, 6)
                }
            }
            FeedCard(model: model)
            HStack(spacing: 8) {
                Button { withAnimation(.spring(response: 0.35, dampingFraction: 1)) { model.showAdd = true } } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Color.accentColor)
                        Text(L.t("side.add")).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12).frame(height: 34).background(Capsule().fill(Theme.fill)).contentShape(Capsule())
                }
                .buttonStyle(.plain)
                IconButton(symbol: "slider.horizontal.3", glyph: AnyView(SlidersGlyph()), size: 30, help: L.t("side.settings")) { AppDelegate.shared?.showSettings() }
            }
            .padding(.horizontal, 10).padding(.top, 8).padding(.bottom, 10)
        }
    }
}

/// Carte « Fil aujourd'hui » (F1 à F5) : minutes utilisées sur la limite, barre, et ce qu'il reste. Un clic ouvre Réglages › Équilibre.
/// Elle n'existe que s'il y a au moins un réseau minuté ou fermé.
struct FeedCard: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var feed = FeedCenter.shared

    var body: some View {
        if model.accounts.contains(where: { $0.feed == .timed || $0.feed == .closed }) {
            let used = feed.usedToday, limit = feed.limitSeconds
            let reached = feed.limitReached
            let bar = reached ? Theme.orange : Color.accentColor
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(L.t("feed.card.title")).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    Spacer(minLength: 0)
                    Text(limit.map { L.t("feed.card.of", used / 60, $0 / 60) } ?? L.t("feed.card.used", used / 60))
                        .font(.system(size: 11.5).monospacedDigit()).foregroundStyle(Theme.text2).lineLimit(1)
                }
                if let limit {
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.fill2)
                            Capsule().fill(bar).frame(width: g.size.width * min(1, Double(used) / Double(limit)))
                        }
                    }
                    .frame(height: 4).padding(.top, 8)
                    Text(feed.isOffDay ? L.t("feed.card.offday") : reached ? L.t("feed.card.reached") : L.t("feed.card.left", (max(0, limit - used) + 59) / 60))
                        .font(.system(size: 11.5)).foregroundStyle(Theme.text2).lineLimit(1).padding(.top, 7)
                }
            }
            .padding(.init(top: 10, leading: 12, bottom: 11, trailing: 12))
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.fill))
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .onTapGesture { AppDelegate.shared?.showSettings(tab: SettingsNav.balance) }
            .padding(.horizontal, 10)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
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
        HStack(spacing: 10) {
            ServiceTile(account: account, icon: session.icon, size: 22).opacity(awake ? 1 : 0.5)
            (Text(account.displayName) + Text(account.label.isEmpty ? "" : " · \(account.label)").foregroundColor(Theme.text2))
                .font(.system(size: 13)).lineLimit(1).truncationMode(.tail)
                .foregroundStyle(awake ? Color.primary : Theme.text2)
            Spacer(minLength: 4)
            if session.unread > 0 { CountBadge(count: session.unread) }
            else if session.isApp {
                if session.running { Circle().fill(Theme.green).frame(width: 6, height: 6) }
                Image(systemName: "arrow.up.right").font(.system(size: 10.5, weight: .medium)).foregroundStyle(Theme.text3)
            }
            else if !awake { Image(systemName: "moon").font(.system(size: 12)).foregroundStyle(Theme.text3) }
        }
        .padding(.horizontal, 10)
        .frame(height: M.rowHeight)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(selected ? Theme.fill2 : hover ? Theme.fill : .clear))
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

    /// F7 : réglage du fil d'actualité du réseau, et « Ouvrir le fil… » (minuté seulement).
    @ViewBuilder private func feedMenu(_ mode: FeedMode) -> some View {
        Menu(L.t("feed.menu")) {
            ForEach(FeedMode.allCases, id: \.self) { m in
                Toggle(L.t(m.titleKey), isOn: Binding(get: { mode == m }, set: { _ in model.update(account.id) { $0.feedMode = m } }))
            }
            Divider()
            Button(L.t("feed.menu.settings")) { AppDelegate.shared?.showSettings(tab: SettingsNav.balance) }
        }
        Button(L.t("feed.menu.open")) {
            model.select(account.id)
            Presence.shared.showMain()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { FeedCenter.shared.requestOpen(account.id) }
        }
        .disabled(mode != .timed)
        Divider()
    }

    @ViewBuilder private var webMenu: some View {
        Button(L.t("ctx.reload")) { session.reload() }
        if session.isLoaded { Button(L.t("ctx.sleep")) { session.hibernate() } } else { Button(L.t("ctx.wake")) { session.wake() } }
        Toggle(L.t("ctx.notifs"), isOn: Binding(get: { account.notifications }, set: { v in model.update(account.id) { $0.notifications = v } }))
        Divider()
        if let mode = account.feed { feedMenu(mode) }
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

// MARK: - Icônes seules (C3) : panneau de verre de 64 px

struct RailContent: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: M.topRow)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 10) {
                    ForEach(Array(model.sections.enumerated()), id: \.element.id) { i, section in
                        if i > 0 { Rectangle().fill(Theme.sep).frame(width: 28, height: 0.5).padding(.vertical, 2) }
                        ForEach(section.accounts) { a in
                            if let s = model.sessions[a.id] { RailItem(model: model, session: s, account: a) }
                        }
                    }
                }
                .padding(.vertical, 6).frame(maxWidth: .infinity)
            }
            Button { withAnimation(.spring(response: 0.35, dampingFraction: 1)) { model.showAdd = true } } label: {
                Image(systemName: "plus").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.accentColor)
                    .frame(width: 34, height: 34).background(Circle().fill(Theme.fill)).contentShape(Circle())
            }
            .buttonStyle(.plain).help(L.t("side.add")).accessibilityLabel(L.t("side.add")).padding(.top, 8).padding(.bottom, 10)
        }
        .frame(width: M.rail)
    }
}

/// Ancre invisible d'une tuile : donne sa position dans la fenêtre au moment du survol (les repères de SwiftUI ne traversent pas la liste défilante).
private final class AnchorBox { weak var view: NSView? }
private struct TileAnchor: NSViewRepresentable {
    let box: AnchorBox
    final class V: NSView { override func hitTest(_ p: NSPoint) -> NSView? { nil } }
    func makeNSView(context: Context) -> V { let v = V(); box.view = v; return v }
    func updateNSView(_ v: V, context: Context) { box.view = v }
}

struct RailItem: View {
    @ObservedObject var model: AppModel
    @ObservedObject var session: ServiceSession
    let account: Account
    @State private var hover = false
    @State private var box = AnchorBox()
    private var selected: Bool { model.selectedID == account.id }

    /// Milieu de la tuile, en points depuis le haut de la fenêtre.
    private var midY: CGFloat {
        guard let v = box.view, let w = v.window else { return 0 }
        return w.frame.height - v.convert(v.bounds, to: nil).midY
    }

    private var tip: RailTip {
        let title = account.displayName + (account.label.isEmpty ? "" : " · \(account.label)")
        let detail: String
        if session.unread > 0 { detail = L.unreadLine(session.unread) }
        else if account.isApp { detail = session.running ? L.t("app.running") : L.t("app.closed") }
        else { detail = session.isLoaded ? session.host : L.t("status.sleeping") }
        return RailTip(id: account.id, title: title, detail: detail, y: midY)
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ServiceTile(account: account, icon: session.icon, size: 38).opacity(session.appearsLoaded ? 1 : 0.5)
                .padding(3).frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(selected ? Theme.fill2 : hover ? Theme.fill : .clear))
            if session.isApp, session.running {
                Circle().fill(Theme.green).frame(width: 7, height: 7).overlay(Circle().stroke(Theme.ring, lineWidth: 2)).offset(x: -1, y: 35)
            }
            if session.unread > 0 {
                Text(session.unread > 99 ? "99+" : "\(session.unread)")
                    .font(.system(size: 10, weight: .semibold).monospacedDigit()).foregroundStyle(.white)
                    .padding(.horizontal, 4).frame(minWidth: 16, minHeight: 16)
                    .background(Capsule().fill(Theme.red))
                    .overlay(Capsule().stroke(Theme.ring, lineWidth: 2))
                    .offset(x: 4, y: -2)
            }
        }
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .background(TileAnchor(box: box))
        .onAppear {
            // essai : SOCIALS_TIP=<clé du service> affiche son infobulle sans survol
            if ProcessInfo.processInfo.environment["SOCIALS_TIP"] == account.key, !(account.key == "ig" && account.label != "Pro") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { model.railTip = tip }
            }
        }
        .onHover { inside in
            hover = inside
            if inside { model.railTip = tip } else if model.railTip?.id == account.id { model.railTip = nil }
        }
        .onTapGesture { model.select(account.id, launch: true) }
        .draggable(account.id.uuidString)
        .dropDestination(for: String.self) { items, _ in
            if let s = items.first, let id = UUID(uuidString: s) { model.move(id, before: account.id) }
            return true
        }
        .contextMenu { AccountMenu(model: model, session: session, account: account) }
        .accessibilityLabel(account.displayName + (account.label.isEmpty ? "" : " \(account.label)"))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}
