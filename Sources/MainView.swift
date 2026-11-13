// SOCiALS — fenêtre principale : panneau de verre flottant, capsules d'outils flottantes, contenu du service dans une carte (refonte, étape 1).
import SwiftUI
import WebKit

struct RootView: View {
    @ObservedObject var model = AppModel.shared

    var body: some View {
        let left = M.contentLeft(hidden: model.sidebarHidden, compact: model.compact)
        ZStack(alignment: .topLeading) {
            Theme.chat
            DragRegion().frame(height: M.top)                  // la bande du haut, hors capsules, déplace la fenêtre
            if model.accounts.isEmpty {
                EmptyState(model: model).padding(.leading, left).padding(.trailing, M.gap)
            } else {
                ContentCard(model: model).padding(.init(top: M.top, leading: left, bottom: M.gap, trailing: M.gap))
            }
            SidebarView(model: model)
            ToolbarView(model: model)
            if model.showAdd { AddSheet(model: model).transition(.opacity) }
        }
        .coordinateSpace(name: "root")
        .background(Theme.chat)
        .ignoresSafeArea()
        .id(model.langTick)
    }
}

// MARK: - Capsules de la barre d'outils (flottantes, à 8 px du haut)

struct ToolbarView: View {
    @ObservedObject var model: AppModel

    private var leading: CGFloat { model.sidebarHidden ? M.hiddenLeading : M.contentLeft(hidden: false, compact: model.compact) }
    /// Largeur de la carte de contenu : sous 700 px, la capsule Messages | Fil n'affiche que ses symboles et « Aller à… » devient rond.
    @State private var contentWidth: CGFloat = 2000
    private var narrow: Bool { contentWidth < 700 }

    var body: some View {
        HStack(spacing: 10) {
            if model.compact || model.sidebarHidden {
                Button { model.toggleSidebar() } label: {
                    Image(systemName: "sidebar.left").font(.system(size: 14)).foregroundStyle(Theme.text2)
                        .frame(width: M.barItem, height: M.barItem).contentShape(Circle())
                }
                .buttonStyle(.plain).glass(radius: M.barItem / 2)
                .help(L.t(model.sidebarHidden ? "side.expand" : "side.collapse")).accessibilityLabel(L.t(model.sidebarHidden ? "side.expand" : "side.collapse"))
            }
            if let s = model.selected, let a = model.accounts.first(where: { $0.id == s.id }) {
                SessionBar(session: s, account: a).layoutPriority(2)         // mesurées d'abord : le vide à droite n'en rogne pas le texte
                if a.feed == .timed { FeedCapsule(session: s, account: a, narrow: narrow).layoutPriority(2) }
            }
            Spacer(minLength: 0)
            if !model.accounts.isEmpty {
                Button { model.dnd.toggle() } label: {
                    Image(systemName: model.dnd ? "moon.fill" : "moon")
                        .font(.system(size: 14))
                        .foregroundStyle(model.dnd ? Color.accentColor : Theme.text2)
                        .frame(width: M.barItem, height: M.barItem).contentShape(Circle())
                }
                .buttonStyle(.plain).glass(radius: M.barItem / 2)
                .help(L.t("tb.dnd")).accessibilityLabel(L.t("tb.dnd"))
                Button { model.showQuick.toggle() } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "magnifyingglass").font(.system(size: narrow ? 14 : 12))
                        if !narrow {
                            Text(L.t("tb.goto.short")).font(.system(size: 12.5))
                            Text("⌘K").font(.system(size: 11)).foregroundStyle(Theme.text3).padding(.leading, 6)
                        }
                    }
                    .foregroundStyle(Theme.text2)
                    .padding(.horizontal, narrow ? 0 : 14).frame(width: narrow ? M.barItem : nil).frame(height: M.barItem).contentShape(Capsule())
                }
                .buttonStyle(.plain).glass(radius: M.barItem / 2)
                .help(L.t("tb.goto")).accessibilityLabel(L.t("tb.goto"))
                .popover(isPresented: $model.showQuick, arrowEdge: .bottom) { QuickSwitcher(model: model) }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { contentWidth = $0 }
        .padding(.leading, leading).padding(.trailing, M.gap)
        .frame(height: M.idHeight, alignment: .center)
        .padding(.top, M.gap)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// Groupe de navigation puis capsule d'identité du service choisi.
struct SessionBar: View {
    @ObservedObject var session: ServiceSession
    let account: Account

    private var subtitle: (text: String, color: Color) {
        if account.isApp {
            let s = session.running ? L.t("app.running") : L.t("app.closed")
            return (account.label.isEmpty ? s : "\(account.label) · \(s)", Theme.text2)
        }
        if let f = session.failed { return (L.t(f.offline ? "status.offline" : "status.failed"), Theme.orange) }
        let h = session.isLoading ? L.t("tb.loading") : session.isLoaded ? (session.host.hasPrefix("www.") ? String(session.host.dropFirst(4)) : session.host) : L.t("status.sleeping")
        return (account.label.isEmpty ? h : "\(account.label) · \(h)", Theme.text2)
    }

    var body: some View {
        HStack(spacing: 10) {
            if !account.isApp {
                HStack(spacing: 0) {
                    BarButton(symbol: "chevron.left", help: L.t("tb.back"), enabled: session.canGoBack) { session.back() }
                    BarButton(symbol: "chevron.right", help: L.t("tb.forward"), enabled: session.canGoForward) { session.forward() }
                    BarButton(symbol: session.isLoading ? "xmark" : "arrow.clockwise", help: session.isLoading ? L.t("tb.stop") : L.t("tb.reload"), enabled: true) {
                        session.isLoading ? session.stop() : session.reload()
                    }
                }
                .padding(.horizontal, 2).frame(height: M.barItem)
                .glass(radius: M.barItem / 2)
            }
            let sub = subtitle
            HStack(spacing: 10) {
                ServiceTile(account: account, icon: session.icon, size: 28)
                VStack(alignment: .leading, spacing: 0) {
                    Text(account.displayName).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    Text(sub.text).font(.system(size: 11)).foregroundStyle(sub.color).lineLimit(1)
                }
            }
            .padding(.leading, 8).padding(.trailing, 16).frame(height: M.idHeight)
            .overlay(alignment: .bottomLeading) { ProgressLine(session: session) }
            .clipShape(Capsule())
            .reportFrame(.identity)
            .glass(radius: M.idHeight / 2)
        }
    }
}

/// Capsule Messages | Fil (réseaux minutés) : verre de 36 px, deux segments de 30 px. Séance en cours : « Fil · 8:42 » et un anneau qui se vide.
struct FeedCapsule: View {
    @ObservedObject var session: ServiceSession
    let account: Account
    let narrow: Bool
    @ObservedObject private var feed = FeedCenter.shared
    @ObservedObject private var bubbles = FeedBubbles.shared

    private var running: FeedSession? { feed.session?.accountID == account.id ? feed.session : nil }
    private var veiled: Bool { feed.veil == account.id }
    private var filActive: Bool { running != nil || veiled }
    private var lastMinute: Bool { (running?.remaining ?? 99) <= 60 }
    private var choosing: Bool {
        switch bubbles.kind { case .choose(let i)?, .limit(let i, _)?: return i == account.id; default: return false }
    }
    private var filTitle: String {
        guard let r = running else { return veiled ? "\(L.t("feed.fil")) · 0:00" : L.t("feed.fil") }
        return "\(L.t("feed.fil")) · \(FeedFormat.clock(r.remaining))"
    }

    private func ring(_ frac: Double, _ color: Color) -> some View {
        ZStack {
            Circle().stroke(Theme.fill2, lineWidth: 2.2)
            if frac > 0 { Circle().trim(from: 0, to: frac).stroke(color, style: StrokeStyle(lineWidth: 2.2, lineCap: .round)).rotationEffect(.degrees(-90)) }
        }
        .padding(1.1).frame(width: 12, height: 12)
    }

    private func segment<Icon: View>(_ title: String, active: Bool, pressed: Bool = false, color: Color? = nil, help: String,
                                     action: @escaping () -> Void, @ViewBuilder icon: () -> Icon) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                icon()
                if !narrow { Text(title).font(.system(size: 12.5, weight: .medium)).monospacedDigit().lineLimit(1) }
            }
            .foregroundStyle(color ?? (active ? Color.primary : Theme.text2))
            .padding(.horizontal, narrow ? 0 : 13).frame(width: narrow ? 30 : nil).frame(height: 30)
            .background(Capsule().fill(active ? Theme.fill2 : pressed ? Theme.fill : .clear))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(help).accessibilityLabel(help)
        .accessibilityAddTraits(active ? [.isButton, .isSelected] : .isButton)
    }

    var body: some View {
        HStack(spacing: 2) {
            segment(L.t("feed.messages"), active: !filActive, help: L.t("feed.messages"), action: { feed.tapMessages(account.id) }) {
                Image(systemName: "bubble.left").font(.system(size: 12))
            }
            segment(filTitle, active: filActive, pressed: choosing, color: lastMinute && running != nil ? Theme.orange : nil, help: filTitle,
                    action: { feed.requestOpen(account.id, toggle: true) }) {
                if filActive {
                    ring(running.map { Double($0.remaining) / Double(max(1, $0.granted)) } ?? 0, lastMinute ? Theme.orange : Color.accentColor)
                } else {
                    Image(systemName: "timer").font(.system(size: 12))
                }
            }
            .reportFrame(.fil)
        }
        .padding(3)
        .reportFrame(.capsule)
        .glass(radius: 18)
    }
}

/// Trait de progression de 2,5 px, en accent, au bas de la capsule d'identité.
struct ProgressLine: View {
    @ObservedObject var session: ServiceSession
    var body: some View {
        GeometryReader { g in
            if session.isLoading && session.progress < 1 && !session.isApp {
                Capsule().fill(Color.accentColor)
                    .frame(width: max(8, g.size.width * session.progress), height: 2.5)
                    .animation(.easeOut(duration: 0.2), value: session.progress)
                    .position(x: max(8, g.size.width * session.progress) / 2, y: g.size.height - 1.25)
            }
        }
        .allowsHitTesting(false)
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

// MARK: - Carte de contenu

/// Le contenu du service dans une carte arrondie, filet de 0,5 px. Le filet et les coins de la vue WebKit sont dessinés par `WebHostView`.
struct ContentCard: View {
    @ObservedObject var model: AppModel
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: M.cardRadius, style: .continuous)
        ZStack {
            shape.fill(Theme.win)
            WebContainer(model: model)
            if let s = model.selected, s.isApp { AppLauncherPanel(session: s) }
        }
        .clipShape(shape)
        .overlay { if model.selected?.isApp == true { shape.strokeBorder(Theme.sep, lineWidth: 0.5) } }
    }
}

/// Premier lancement (C4) : l'invitation, centrée sur la zone de contenu.
struct EmptyState: View {
    @ObservedObject var model: AppModel

    private func suggestion(_ key: String) -> some View {
        let d = Catalog.def(key)
        return Button {
            if let d { model.add(def: d, label: "", url: nil, name: nil) }
        } label: {
            VStack(spacing: 9) {
                if let d { ServiceTile(def: d, size: 40) }
                Text(d?.name ?? "").font(.system(size: 12)).lineLimit(1)
            }
            .frame(width: 96, height: 92)
            .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Theme.fill))
            .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L.t("add.confirm", d?.name ?? ""))
    }

    var body: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 19, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: "#9a86ff"), Color(hex: "#4a38d4")], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 84, height: 84)
                .overlay { BubbleShape().fill(Color.white, style: FillStyle(eoFill: true)).frame(width: 52, height: 52) }
                .shadow(color: Color(hex: "#4a38d4").opacity(0.35), radius: 15, y: 10)
            brandText(L.t("welcome.title")).font(.system(size: 24, weight: .bold)).tracking(-0.5).padding(.top, 22)
            brandText(L.t("welcome.text")).font(.system(size: 13.5)).foregroundStyle(Theme.text2).lineSpacing(3.5)
                .multilineTextAlignment(.center).frame(maxWidth: 420).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
            Button(L.t("empty.button")) { withAnimation(.spring(response: 0.35, dampingFraction: 1)) { model.showAdd = true } }
                .buttonStyle(CapsuleButtonStyle(prominent: true, height: 36, hPad: 20)).padding(.top, 24)
            Text(L.t("welcome.oneclick")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.text2).padding(.top, 40)
            HStack(spacing: 12) { ForEach(["wa", "ms", "ig", "gl"], id: \.self) { suggestion($0) } }.padding(.top, 12)
            HStack(spacing: 5) {
                Image(systemName: "lock").font(.system(size: 10.5))
                Text(L.t("welcome.privacy")).font(.system(size: 11.5))
            }
            .foregroundStyle(Theme.text3).padding(.top, 18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Les vues WebKit des services, superposées ; seule celle du service choisi est visible

struct WebContainer: NSViewRepresentable {
    @ObservedObject var model: AppModel
    /// Le voile du temps écoulé apparaît et disparaît avec la séance.
    @ObservedObject private var feed = FeedCenter.shared

    func makeNSView(context: Context) -> WebHostView { WebHostView() }

    func updateNSView(_ v: WebHostView, context: Context) {
        _ = model.structureTick
        let items: [(UUID, WKWebView)] = model.sessions.compactMap { id, s in s.webView.map { (id, $0) } }
        v.sync(items, selected: model.selectedID)
        v.setDim(model.showAdd) { withAnimation(.spring(response: 0.3, dampingFraction: 1)) { model.showAdd = false } }
        v.setTip(model.railTip)
        let veilID = feed.veil == model.selectedID ? feed.veil : nil
        v.setVeil(veilID, webView: model.selected?.webView)
    }
}

/// Infobulle du panneau en icônes seules (C3) : une vue AppKit, pour passer au-dessus de la vue WebKit.
private final class TipHost<V: View>: NSHostingView<V> {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

final class WebHostView: NSView {
    private var lastSelected: UUID?
    private var tipView: TipHost<RailTipView>?
    /// Voile de la feuille d'ajout, posé au-dessus des vues WebKit (qui restent sinon devant tout voile de SwiftUI) ; un clic le ferme.
    private final class Dim: NSView {
        var onTap: (() -> Void)?
        override func mouseDown(with event: NSEvent) { onTap?() }
        override var wantsUpdateLayer: Bool { true }
        override func updateLayer() { layer?.backgroundColor = Theme.scrimNS.cgColor }
    }
    /// Voile du temps écoulé (F4) : posé au-dessus des vues WebKit, sous la feuille d'ajout.
    private let veil: FeedVeilView = { let v = FeedVeilView(); v.isHidden = true; return v }()
    private var veilID: UUID?
    private let dim: Dim = {
        let v = Dim(); v.wantsLayer = true
        v.isHidden = true
        return v
    }()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = M.cardRadius
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true       // la carte rogne les vues WebKit et le voile
        layer?.borderWidth = 0.5
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        effectiveAppearance.performAsCurrentDrawingAppearance { layer?.borderColor = NSColor.separatorColor.cgColor }
    }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        effectiveAppearance.performAsCurrentDrawingAppearance { layer?.borderColor = NSColor.separatorColor.cgColor }
    }

    func setDim(_ on: Bool, onTap: @escaping () -> Void) {
        dim.isHidden = !on
        dim.onTap = onTap
        raiseOverlays()
    }

    func setTip(_ tip: RailTip?) {
        guard let tip else { tipView?.isHidden = true; return }
        let host = tipView ?? TipHost(rootView: RailTipView(tip: tip))
        host.rootView = RailTipView(tip: tip)
        if tipView == nil { tipView = host; addSubview(host) }
        host.isHidden = false
        let size = host.fittingSize
        // y : milieu de la tuile survolée, dans le repère de la fenêtre (depuis le haut) ; la carte commence à M.top
        host.frame = NSRect(x: 4, y: bounds.height - (tip.y - M.top) - size.height / 2, width: size.width, height: size.height)
        raiseOverlays()
    }

    func setVeil(_ id: UUID?, webView wv: WKWebView?) {
        guard id != veilID else { return }
        veilID = id
        guard id != nil, let wv else {
            veil.isHidden = true
            if let r = window?.firstResponder, r === veil, let wv { window?.makeFirstResponder(wv) }
            return
        }
        if veil.superview !== self { veil.frame = bounds; veil.autoresizingMask = [.width, .height]; addSubview(veil) }
        veil.isHidden = true
        raiseOverlays()
        wv.takeSnapshot(with: nil) { [weak self] img, _ in
            guard let self, self.veilID == id else { return }
            self.veil.present(blurred: img.flatMap(FeedVeilView.blur))
            self.window?.makeFirstResponder(self.veil)
        }
    }

    private func raiseOverlays() {
        if veil.superview === self { addSubview(veil, positioned: .above, relativeTo: nil) }
        if dim.superview !== self { dim.frame = bounds; dim.autoresizingMask = [.width, .height] }
        addSubview(dim, positioned: .above, relativeTo: nil)
        if let t = tipView { addSubview(t, positioned: .above, relativeTo: nil) }
    }

    func sync(_ items: [(UUID, WKWebView)], selected: UUID?) {
        let live = Set(items.map { ObjectIdentifier($0.1) })
        for sub in subviews where sub !== dim && sub !== tipView && sub !== veil && !live.contains(ObjectIdentifier(sub)) { sub.removeFromSuperview() }
        for (id, wv) in items {
            if wv.superview !== self { wv.frame = bounds; wv.autoresizingMask = [.width, .height]; addSubview(wv) }
            wv.isHidden = (id != selected)
        }
        if let selected, selected != lastSelected, let wv = items.first(where: { $0.0 == selected })?.1 {
            lastSelected = selected
            DispatchQueue.main.async { wv.window?.makeFirstResponder(wv) }
        }
        raiseOverlays()
    }
}

/// Infobulle de verre (`--glass2`) : nom du service, puis une ligne d'état.
struct RailTip: Equatable {
    let id: UUID
    let title: String
    let detail: String?
    /// Milieu de la tuile survolée, dans le repère de la fenêtre.
    let y: CGFloat
}

struct RailTipView: View {
    let tip: RailTip
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(tip.title).font(.system(size: 12, weight: .semibold)).lineLimit(1)
            if let d = tip.detail { Text(d).font(.system(size: 12)).foregroundStyle(Theme.text2).lineLimit(1) }
        }
        .padding(.horizontal, 11).padding(.vertical, 7)
        .glass(radius: 10, strong: true)
        .fixedSize()
    }
}
