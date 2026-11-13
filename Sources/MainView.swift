// SOCiALS — fenêtre principale : barre latérale, barre d'outils, contenu du service (maquettes 1 à 3).
import SwiftUI
import WebKit

struct RootView: View {
    @ObservedObject var model = AppModel.shared

    var body: some View {
        HStack(spacing: 0) {
            SidebarView(model: model)
            VStack(spacing: 0) {
                ToolbarView(model: model)
                ContentArea(model: model)
            }
        }
        .overlay {
            if model.showAdd { AddSheet(model: model).transition(.opacity) }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .ignoresSafeArea()
        .id(model.langTick)
    }
}

// MARK: - Barre d'outils (52 px)

struct ToolbarView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 12) {
            if model.compact || model.sidebarHidden {
                IconButton(symbol: "sidebar.left", help: L.t(model.sidebarHidden ? "side.expand" : "side.collapse")) { model.toggleSidebar() }
            }
            if let s = model.selected, let a = model.accounts.first(where: { $0.id == s.id }) {
                SessionBar(session: s, account: a)
            }
            Spacer(minLength: 0)
            Button { model.dnd.toggle() } label: {
                Image(systemName: model.dnd ? "moon.fill" : "moon")
                    .font(.system(size: 14))
                    .foregroundStyle(model.dnd ? Color.accentColor : Theme.text2)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Theme.fill))
            }
            .buttonStyle(.plain)
            .help(L.t("tb.dnd"))
            .accessibilityLabel(L.t("tb.dnd"))
            Button { model.showQuick.toggle() } label: {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass").font(.system(size: 12))
                    Text(L.t("tb.goto")).font(.system(size: 12.5))
                    Text("⌘K").font(.system(size: 11)).foregroundStyle(Theme.text3).padding(.leading, 6)
                }
                .foregroundStyle(Theme.text2)
                .padding(.horizontal, 13)
                .pill()
            }
            .buttonStyle(.plain)
            .popover(isPresented: $model.showQuick, arrowEdge: .bottom) { QuickSwitcher(model: model) }
        }
        .padding(.leading, model.sidebarHidden ? 86 : 14)      // barre masquée : de la place pour les trois boutons de la fenêtre
        .padding(.trailing, 14)
        .frame(height: M.bar)
        .background(ZStack { VisualEffect(material: .headerView, blending: .withinWindow); DragRegion() })
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.sep).frame(height: 0.5) }
    }
}

struct SessionBar: View {
    @ObservedObject var session: ServiceSession
    let account: Account

    private func nav(_ symbol: String, _ label: String, enabled: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 13, weight: .regular))
                .foregroundStyle(Theme.text2).frame(width: 32, height: 30).contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : 0.35).help(label).accessibilityLabel(label)
    }

    private var subtitle: String {
        if account.isApp {
            let s = session.running ? L.t("app.running") : L.t("app.closed")
            return account.label.isEmpty ? s : "\(account.label) · \(s)"
        }
        let h = session.isLoaded ? session.host : L.t("status.sleeping")
        return account.label.isEmpty ? h : "\(account.label) · \(h)"
    }

    var body: some View {
        HStack(spacing: 12) {
            if !account.isApp {
                HStack(spacing: 0) {
                    nav("chevron.left", L.t("tb.back"), enabled: session.canGoBack) { session.back() }
                    nav("chevron.right", L.t("tb.forward"), enabled: session.canGoForward) { session.forward() }
                    nav(session.isLoading ? "xmark" : "arrow.clockwise", session.isLoading ? L.t("tb.stop") : L.t("tb.reload"), enabled: true) {
                        session.isLoading ? session.stop() : session.reload()
                    }
                }
                .padding(.horizontal, 3)
                .pill()
            }
            HStack(spacing: 10) {
                ServiceTile(account: account, icon: session.icon, size: 26)
                VStack(alignment: .leading, spacing: 0) {
                    Text(account.displayName).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    Text(subtitle).font(.system(size: 11)).foregroundStyle(Theme.text2).lineLimit(1)
                }
            }
        }
    }
}

// MARK: - Saut rapide (⌘K)

struct QuickSwitcher: View {
    @ObservedObject var model: AppModel
    @State private var query = ""
    @State private var index = 0
    @FocusState private var focused: Bool

    private var results: [Account] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return model.ordered.filter { q.isEmpty || $0.displayName.lowercased().contains(q) || $0.label.lowercased().contains(q) }
    }

    private func pick(_ a: Account) { model.select(a.id, launch: true); model.showQuick = false }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(Theme.text2)
                TextField(L.t("quick.placeholder"), text: $query)
                    .textFieldStyle(.plain).font(.system(size: 13)).focused($focused)
                    .onSubmit { if results.indices.contains(index) { pick(results[index]) } }
            }
            .padding(.horizontal, 12).pill(height: 32)
            if results.isEmpty {
                Text(L.t("quick.none")).font(.system(size: 12)).foregroundStyle(Theme.text2).frame(maxWidth: .infinity, minHeight: 40)
            } else {
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(Array(results.enumerated()), id: \.element.id) { i, a in
                            HStack(spacing: 9) {
                                ServiceTile(account: a, icon: model.sessions[a.id]?.icon, size: 22)
                                Text(a.displayName).font(.system(size: 13)) + Text(a.label.isEmpty ? "" : " · \(a.label)").font(.system(size: 13)).foregroundColor(Theme.text2)
                                Spacer(minLength: 0)
                                if let n = model.sessions[a.id]?.unread, n > 0 { CountBadge(count: n) }
                            }
                            .padding(.horizontal, 10).frame(height: M.rowHeight)
                            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(i == index ? Theme.fill2 : .clear))
                            .contentShape(Rectangle())
                            .onTapGesture { pick(a) }
                        }
                    }
                }
                .frame(maxHeight: 280)
            }
        }
        .padding(12)
        .frame(width: 300)
        .onAppear { focused = true; index = 0; query = "" }
        .onChange(of: query) { _, _ in index = 0 }
        .onKeyPress(.downArrow) { index = min(index + 1, max(0, results.count - 1)); return .handled }
        .onKeyPress(.upArrow) { index = max(index - 1, 0); return .handled }
    }
}

// MARK: - Contenu

struct ContentArea: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ZStack(alignment: .top) {
            Color(nsColor: .windowBackgroundColor)
            if model.accounts.isEmpty {
                EmptyState(model: model)
            } else {
                WebContainer(model: model)
                if let s = model.selected {
                    if s.isApp { AppLauncherPanel(session: s) } else { LoadingBar(session: s) }
                }
            }
        }
    }
}

struct LoadingBar: View {
    @ObservedObject var session: ServiceSession
    var body: some View {
        GeometryReader { g in
            if session.isLoading && session.progress < 1 {
                Capsule().fill(Color.accentColor)
                    .frame(width: max(8, g.size.width * session.progress), height: 2)
                    .animation(.easeOut(duration: 0.2), value: session.progress)
            }
        }
        .frame(height: 2).allowsHitTesting(false)
    }
}

struct EmptyState: View {
    @ObservedObject var model: AppModel
    var body: some View {
        VStack(spacing: 0) {
            BubbleShape()
                .fill(LinearGradient(colors: [Color(hex: "#b3a5ff"), Color(hex: "#7461f2")], startPoint: .topLeading, endPoint: .bottomTrailing), style: FillStyle(eoFill: true))
                .frame(width: 64, height: 64)
            Text(L.t("empty.title")).font(.system(size: 19, weight: .bold)).padding(.top, 18)
            brandText(L.t("empty.text")).font(.system(size: 12.5)).foregroundStyle(Theme.text2)
                .multilineTextAlignment(.center).frame(maxWidth: 360).padding(.top, 5)
            Button(L.t("empty.button")) { withAnimation(.spring(response: 0.35, dampingFraction: 1)) { model.showAdd = true } }
                .buttonStyle(CapsuleButtonStyle(prominent: true)).padding(.top, 22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Les vues WebKit des services, superposées ; seule celle du service choisi est visible

struct WebContainer: NSViewRepresentable {
    @ObservedObject var model: AppModel

    func makeNSView(context: Context) -> WebHostView { WebHostView() }

    func updateNSView(_ v: WebHostView, context: Context) {
        _ = model.structureTick
        let items: [(UUID, WKWebView)] = model.sessions.compactMap { id, s in s.webView.map { (id, $0) } }
        v.sync(items, selected: model.selectedID)
        v.setDim(model.showAdd)
    }
}

final class WebHostView: NSView {
    private var lastSelected: UUID?
    /// Voile de la feuille d'ajout, posé au-dessus des vues WebKit (qui restent sinon devant tout voile de SwiftUI).
    private let dim: NSView = {
        let v = NSView(); v.wantsLayer = true
        v.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.34).cgColor
        v.isHidden = true
        return v
    }()

    func setDim(_ on: Bool) {
        dim.isHidden = !on
        raiseDim()
    }
    private func raiseDim() {
        if dim.superview !== self { dim.frame = bounds; dim.autoresizingMask = [.width, .height] }
        addSubview(dim, positioned: .above, relativeTo: nil)
    }

    func sync(_ items: [(UUID, WKWebView)], selected: UUID?) {
        let live = Set(items.map { ObjectIdentifier($0.1) })
        for sub in subviews where sub !== dim && !live.contains(ObjectIdentifier(sub)) { sub.removeFromSuperview() }
        for (id, wv) in items {
            if wv.superview !== self { wv.frame = bounds; wv.autoresizingMask = [.width, .height]; addSubview(wv) }
            wv.isHidden = (id != selected)
        }
        if let selected, selected != lastSelected, let wv = items.first(where: { $0.0 == selected })?.1 {
            lastSelected = selected
            DispatchQueue.main.async { wv.window?.makeFirstResponder(wv) }
        }
        raiseDim()
    }
}
