// SOCiALS — fil d'actualité (refonte, étape 2) : bulles ancrées (fenêtres filles au-dessus des vues web), voile du temps écoulé.
import AppKit
import CoreImage
import SwiftUI

enum FeedFormat {
    /// « 15 min », « 1 h », « 1 h 05 ».
    static func minutes(_ m: Int) -> String {
        if m >= 60 { return m % 60 == 0 ? L.t("feed.h", m / 60) : L.t("feed.hm", m / 60, m % 60) }
        return L.t("feed.min", m)
    }
    /// « 8:42 ».
    static func clock(_ s: Int) -> String { String(format: "%d:%02d", s / 60, s % 60) }
}

// MARK: - Repères de la barre d'outils

/// Positions de la capsule d'identité, de la capsule Messages | Fil et de son segment « Fil », dans le repère de la fenêtre (depuis le coin haut gauche).
final class FeedAnchors {
    static let shared = FeedAnchors()
    var identity = CGRect.zero, capsule = CGRect.zero, fil = CGRect.zero
    enum Kind { case identity, capsule, fil }
    func set(_ k: Kind, _ r: CGRect) {
        switch k { case .identity: identity = r; case .capsule: capsule = r; case .fil: fil = r }
    }
}

extension View {
    /// Relève la position de la vue (repère `root` de la fenêtre) pour y ancrer une bulle.
    func reportFrame(_ k: FeedAnchors.Kind) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .named("root")) } action: { FeedAnchors.shared.set(k, $0) }
    }
}

// MARK: - Bulles ancrées

enum FeedBubbleKind: Equatable {
    case tip(UUID), choose(UUID), minute(UUID), limit(UUID, offDay: Bool), closed(UUID)

    var accountID: UUID {
        switch self { case .tip(let i), .choose(let i), .minute(let i), .closed(let i): return i; case .limit(let i, _): return i }
    }
    /// Une bulle à choix se ferme par Échap ou un clic à côté ; l'information (F3, bandeau) disparaît seule.
    var modal: Bool { switch self { case .minute, .closed: return false; default: return true } }
    var autoClose: TimeInterval? { switch self { case .minute: return 4; case .closed: return 3; default: return nil } }
    /// Où la bulle est centrée : l'astuce sur la capsule entière, le bandeau sur l'identité, les autres sur le segment « Fil ».
    var target: FeedAnchors.Kind { switch self { case .tip: return .capsule; case .closed: return .identity; default: return .fil } }
}

private final class BubblePanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class BubbleHost<V: View>: NSHostingView<V> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
}

/// Une seule bulle à la fois : un `NSPanel` sans bord, fenêtre fille de la fenêtre principale (une vue SwiftUI resterait derrière
/// les vues WebKit). Elle n'active jamais l'appli et ne prend jamais le focus.
@MainActor
final class FeedBubbles: ObservableObject {
    static let shared = FeedBubbles()
    @Published private(set) var kind: FeedBubbleKind?
    private var panel: NSPanel?
    private var monitor: Any?
    private var observers: [NSObjectProtocol] = []
    private var closeWork: DispatchWorkItem?

    /// Haut de la bulle : 8 px sous les capsules de la barre d'outils.
    private let topY = M.gap + (M.idHeight + M.barItem) / 2 + 8

    /// Les fenêtres filles à inclure dans une capture de la fenêtre principale (essais).
    var childPanel: NSWindow? { panel }

    func show(_ k: FeedBubbleKind, attempt: Int = 0) {
        // la fenêtre s'ouvre (menu « Ouvrir le fil… » depuis la barre de menus) ou la barre d'outils n'est pas encore mise en page : on réessaie
        guard let w = Presence.shared.mainWindow, w.isVisible, !w.isMiniaturized else {
            if attempt < 12 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in self?.show(k, attempt: attempt + 1) } }
            return
        }
        let anchors = FeedAnchors.shared
        let anchor: CGRect
        switch k.target { case .identity: anchor = anchors.identity; case .capsule: anchor = anchors.capsule; case .fil: anchor = anchors.fil }
        guard anchor.width > 1 else {
            if attempt < 12 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in self?.show(k, attempt: attempt + 1) } }
            return
        }
        dismiss(animated: false)
        let host = BubbleHost(rootView: FeedBubbleView(kind: k))
        let size = host.fittingSize
        let wf = w.frame
        let x = min(max(anchor.midX - size.width / 2, M.gap), wf.width - size.width - M.gap)
        let origin = NSPoint(x: wf.minX + x, y: wf.maxY - topY - size.height)
        let p = BubblePanel(contentRect: NSRect(origin: origin, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.becomesKeyOnlyIfNeeded = true
        p.ignoresMouseEvents = !k.modal
        p.contentView = host
        host.frame = NSRect(origin: .zero, size: size)
        w.addChildWindow(p, ordered: .above)
        p.orderFront(nil)
        panel = p
        kind = k
        if k.modal { watch(w, panel: p) }
        // l'ombre du système suit la forme du verre une fois l'apparition finie
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak p] in p?.hasShadow = true; p?.invalidateShadow() }
        if let t = k.autoClose {
            let work = DispatchWorkItem { [weak self] in self?.dismiss() }
            closeWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + t, execute: work)
        }
    }

    /// Essais : rejoue un clic de souris (repère de la fenêtre principale depuis son coin haut gauche, ou de la bulle) ou la touche Échap,
    /// par le même chemin que les vrais événements (`NSApp.sendEvent`), sans passer par la souris réelle.
    func simulate(_ spec: String) {
        guard let w = Presence.shared.mainWindow else { return }
        let n = ProcessInfo.processInfo.systemUptime
        func send(_ type: NSEvent.EventType, to win: NSWindow, at p: NSPoint) {
            if let e = NSEvent.mouseEvent(with: type, location: p, modifierFlags: [], timestamp: n, windowNumber: win.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { NSApp.sendEvent(e) }
        }
        let parts = spec.split(separator: "_").map(String.init)
        if parts == ["esc"] {
            if let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: n, windowNumber: w.windowNumber, context: nil, characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53) { NSApp.sendEvent(e) }
        } else if parts.count == 4, parts[0] == "click", let x = Double(parts[2]), let y = Double(parts[3]) {
            if parts[1] == "bubble", let p = panel {
                let pt = NSPoint(x: x, y: p.frame.height - y)
                send(.leftMouseDown, to: p, at: pt); send(.leftMouseUp, to: p, at: pt)
            } else {
                let pt = NSPoint(x: x, y: w.frame.height - y)
                send(.leftMouseDown, to: w, at: pt); send(.leftMouseUp, to: w, at: pt)
            }
        }
    }

    func dismiss(animated: Bool = true) {
        if panel != nil { Browser.debug("bulle fermée") }
        closeWork?.cancel(); closeWork = nil
        if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
        observers.forEach { NotificationCenter.default.removeObserver($0); NSWorkspace.shared.notificationCenter.removeObserver($0) }
        observers = []
        kind = nil
        guard let p = panel else { return }
        panel = nil
        p.parent?.removeChildWindow(p)
        if animated {
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.12; p.animator().alphaValue = 0 }, completionHandler: { p.orderOut(nil) })
        } else { p.orderOut(nil) }
    }

    /// Échap ou un clic à côté ferment la bulle ; elle se ferme aussi quand la fenêtre se réduit, se ferme, change de taille ou d'espace.
    private func watch(_ w: NSWindow, panel p: NSPanel) {
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] e in
            MainActor.assumeIsolated { self?.handle(e) ?? e }
        }
        let nc = NotificationCenter.default
        for n in [NSWindow.willCloseNotification, NSWindow.didMiniaturizeNotification, NSWindow.didResizeNotification, NSWindow.didChangeOcclusionStateNotification] {
            observers.append(nc.addObserver(forName: n, object: w, queue: .main) { [weak self] note in
                MainActor.assumeIsolated {
                    if note.name == NSWindow.didChangeOcclusionStateNotification, w.occlusionState.contains(.visible) { return }
                    self?.dismiss()
                }
            })
        }
        observers.append(nc.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.dismiss() }
        })
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.dismiss() }
        })
    }

    private func handle(_ e: NSEvent) -> NSEvent? {
        guard let k = kind, let p = panel else { return e }
        if e.type == .keyDown {
            if e.keyCode == 53 { dismiss(); return nil }       // Échap : il ne se passe rien d'autre
            return e
        }
        if e.window === p { return e }
        // un clic sur le segment « Fil » alors que sa bulle est ouverte la referme (il ne la rouvre pas)
        var onToggle = false
        if let w = e.window, w === Presence.shared.mainWindow, k.target == .fil {
            onToggle = FeedAnchors.shared.fil.contains(CGPoint(x: e.locationInWindow.x, y: w.frame.height - e.locationInWindow.y))
        }
        dismiss()
        return onToggle ? nil : e
    }
}

// MARK: - Contenus

struct BubbleButtonStyle: ButtonStyle {
    var prominent = false
    var height: CGFloat = 26
    var hPad: CGFloat = 12
    var radius: CGFloat? = nil
    var fullWidth = false
    func makeBody(configuration: Configuration) -> some View {
        let fill: AnyShapeStyle = prominent ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Theme.fill)
        configuration.label
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .padding(.horizontal, hPad)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .frame(height: height)
            .background { if let radius { RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill) } else { Capsule().fill(fill) } }
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// Apparition : échelle 0,96 → 1 et opacité depuis le haut, ressort de 0,3 s sans rebond ; avec mouvements réduits, un fondu.
struct FeedBubbleView: View {
    let kind: FeedBubbleKind
    @State private var shown = false

    private var account: Account? { AppModel.shared.accounts.first { $0.id == kind.accountID } }

    var body: some View {
        content
            .scaleEffect(M.reduceMotion || shown ? 1 : 0.96, anchor: .top)
            .opacity(shown ? 1 : 0)
            .onAppear { withAnimation(M.reduceMotion ? .easeOut(duration: 0.18) : .spring(response: 0.3, dampingFraction: 1)) { shown = true } }
    }

    @ViewBuilder private var content: some View {
        let name = account?.displayName ?? ""
        switch kind {
        case .tip: TipBubble(name: name)
        case .choose(let id): ChooseBubble(id: id, name: name)
        case .minute: InfoCapsule(symbol: "timer", tint: Theme.orange, text: L.t("feed.minute"))
        case .closed: InfoCapsule(symbol: "lock", tint: Theme.text2, text: L.t("feed.closed.banner"))
        case .limit(let id, let off): LimitBubble(id: id, offDay: off)
        }
    }
}

/// F1 · astuce de la première ouverture.
private struct TipBubble: View {
    let name: String
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 11) {
                Circle().fill(Color.accentColor).frame(width: 30, height: 30)
                    .overlay { Image(systemName: "timer").font(.system(size: 15, weight: .medium)).foregroundStyle(.white) }
                VStack(alignment: .leading, spacing: 3) {
                    Text(L.t("feed.tip.title", name)).font(.system(size: 13, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                    Text(L.t("feed.tip.text")).font(.system(size: 12)).foregroundStyle(Theme.text2).lineSpacing(2.4).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Button(L.t("feed.tip.settings")) { FeedBubbles.shared.dismiss(); AppDelegate.shared?.showSettings(tab: SettingsNav.balance) }
                    .buttonStyle(BubbleButtonStyle())
                Button(L.t("feed.tip.ok")) { FeedBubbles.shared.dismiss() }
                    .buttonStyle(BubbleButtonStyle(prominent: true, hPad: 14))
            }
            .padding(.top, 12)
        }
        .padding(14).frame(width: 310)
        .glass(radius: 16, strong: true)
    }
}

/// F2 · ouvrir le fil : la durée proposée est choisie ; une durée plus longue que le reste du jour est grise et inactive.
private struct ChooseBubble: View {
    let id: UUID
    let name: String
    @State private var chosen: Int

    init(id: UUID, name: String) {
        self.id = id; self.name = name
        let remaining = FeedCenter.shared.remainingToday.map { $0 / 60 }
        let allowed = FeedPrefs.durations.filter { remaining == nil || $0 <= remaining! }
        let proposed = FeedPrefs.duration
        _chosen = State(initialValue: allowed.contains(proposed) ? proposed : (allowed.max() ?? proposed))
    }

    private var remainingMinutes: Int? { FeedCenter.shared.remainingToday.map { ($0 + 59) / 60 } }
    private func allowed(_ m: Int) -> Bool { FeedCenter.shared.remainingToday.map { m * 60 <= $0 } ?? true }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L.t("feed.open")).font(.system(size: 13.5, weight: .semibold))
            Text(remainingMinutes.map { L.t("feed.pick.sub", name, FeedFormat.minutes($0)) } ?? name)
                .font(.system(size: 12)).foregroundStyle(Theme.text2).padding(.top, 3)
            HStack(spacing: 6) {
                ForEach(FeedPrefs.durations, id: \.self) { m in
                    let ok = allowed(m)
                    Text(L.t("feed.min", m))
                        .font(.system(size: 12, weight: .medium)).lineLimit(1)
                        .foregroundStyle(m == chosen && ok ? Color.white : ok ? Color.primary : Theme.text3)
                        .frame(maxWidth: .infinity).frame(height: 28)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(m == chosen && ok ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Theme.fill)))
                        .contentShape(Rectangle())
                        .onTapGesture { if ok { chosen = m } }
                        .accessibilityLabel(L.t("feed.min", m))
                        .accessibilityAddTraits(m == chosen ? [.isButton, .isSelected] : .isButton)
                }
            }
            .padding(.top, 12)
            Button(L.t("feed.open")) { FeedCenter.shared.start(id, minutes: chosen) }
                .buttonStyle(BubbleButtonStyle(prominent: true, height: 32, radius: 9, fullWidth: true))
                .padding(.top, 14)
            Text(L.t("feed.pick.hint")).font(.system(size: 11)).foregroundStyle(Theme.text3)
                .frame(maxWidth: .infinity).padding(.top, 9)
        }
        .padding(14).frame(width: 284)
        .glass(radius: 16, strong: true)
    }
}

/// F5 · limite du jour, ou jour sans fil.
private struct LimitBubble: View {
    let id: UUID
    let offDay: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 11) {
                ClockGlyph().frame(width: 30, height: 30)
                VStack(alignment: .leading, spacing: 3) {
                    Text(offDay ? L.t("feed.off.title") : L.t("feed.limit.title", FeedPrefs.dailyLimit)).font(.system(size: 13.5, weight: .semibold))
                    Text(offDay ? L.t("feed.off.text") : L.t("feed.limit.text")).font(.system(size: 12)).foregroundStyle(Theme.text2)
                        .lineSpacing(2.4).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button(L.t("feed.stay")) { FeedBubbles.shared.dismiss() }
                .buttonStyle(BubbleButtonStyle(prominent: true, height: 32, radius: 9, fullWidth: true))
                .padding(.top, 14)
            Button { FeedCenter.shared.start(id, minutes: 5) } label: {
                Text(L.t("feed.more5")).font(.system(size: 12)).foregroundStyle(Color.accentColor).frame(maxWidth: .infinity).contentShape(Rectangle())
            }
            .buttonStyle(.plain).padding(.top, 10)
        }
        .padding(14).frame(width: 300)
        .glass(radius: 16, strong: true)
    }
}

/// Horloge orange de la maquette F5 (viewBox 30 × 30).
private struct ClockGlyph: View {
    var body: some View {
        Canvas { ctx, size in
            let k = size.width / 30, c = Theme.orange
            ctx.stroke(Path(ellipseIn: CGRect(x: 3 * k, y: 3 * k, width: 24 * k, height: 24 * k)), with: .color(c), lineWidth: 3.2 * k)
            var h = Path(); h.move(to: CGPoint(x: 15 * k, y: 9.5 * k)); h.addLine(to: CGPoint(x: 15 * k, y: 15 * k)); h.addLine(to: CGPoint(x: 18.4 * k, y: 17.2 * k))
            ctx.stroke(h, with: .color(c), style: StrokeStyle(lineWidth: 2.2 * k, lineCap: .round, lineJoin: .round))
        }
    }
}

/// F3 · « Encore une minute de fil », et le bandeau du mode fermé : une capsule de verre de 32 px.
private struct InfoCapsule: View {
    let symbol: String
    let tint: Color
    let text: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 13)).foregroundStyle(tint)
            Text(text).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
        }
        .padding(.horizontal, 14).frame(height: 32).fixedSize()
        .glass(radius: 16)
    }
}

// MARK: - F4 · temps écoulé

/// Carte du voile : coche dans un anneau, ce qui reste, et les deux issues.
struct FeedDoneCard: View {
    @ObservedObject var feed = FeedCenter.shared
    var body: some View {
        let left = feed.remainingToday
        VStack(spacing: 0) {
            ZStack {
                Circle().stroke(Color.accentColor, lineWidth: 6).frame(width: 54, height: 54)
                Path { p in p.move(to: CGPoint(x: 24, y: 33)); p.addLine(to: CGPoint(x: 30, y: 39)); p.addLine(to: CGPoint(x: 41, y: 26)) }
                    .stroke(Color.primary, style: StrokeStyle(lineWidth: 3.2, lineCap: .round, lineJoin: .round))
                    .frame(width: 64, height: 64)
            }
            .frame(width: 64, height: 64)
            Text(L.t("feed.done.title", feed.veilMinutes)).font(.system(size: 20, weight: .bold)).tracking(-0.3).padding(.top, 16)
            VStack(spacing: 0) {
                Text(L.t("feed.done.text"))
                if let left { Text(L.t("feed.done.left", FeedFormat.minutes((left + 59) / 60))) }
            }
            .font(.system(size: 13)).foregroundStyle(Theme.text2).lineSpacing(2).multilineTextAlignment(.center).padding(.top, 6)
            HStack(spacing: 10) {
                if feed.canExtend {
                    Button(L.t("feed.done.again")) { feed.extendFromVeil() }.buttonStyle(BubbleButtonStyle(height: 34, hPad: 16))
                }
                Button(L.t("feed.done.back")) { feed.backFromVeil() }.buttonStyle(BubbleButtonStyle(prominent: true, height: 34, hPad: 18))
            }
            .padding(.top, 22)
            Text(L.t("feed.done.hint")).font(.system(size: 11.5)).foregroundStyle(Theme.text3).padding(.top, 14)
        }
        .padding(.init(top: 30, leading: 30, bottom: 24, trailing: 30)).frame(width: 420)
        .glass(radius: 26, strong: true)
    }
}

/// Voile du temps écoulé, posé dans `WebHostView` (rogné par la carte) : capture floutée de la page, voile `scrim`, carte au centre.
/// Il prend tous les clics et le défilement.
final class FeedVeilView: NSView {
    private let shot = NSImageView()
    private let scrim = NSView()
    private let card = NSHostingView(rootView: FeedDoneCard())

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        shot.imageScaling = .scaleAxesIndependently
        scrim.wantsLayer = true
        addSubview(shot); addSubview(scrim); addSubview(card)
    }
    required init?(coder: NSCoder) { fatalError() }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {}
    override func rightMouseDown(with event: NSEvent) {}
    override func otherMouseDown(with event: NSEvent) {}
    override func scrollWheel(with event: NSEvent) {}
    override func magnify(with event: NSEvent) {}
    override func swipe(with event: NSEvent) {}
    override func keyDown(with event: NSEvent) {}

    override func layout() {
        super.layout()
        shot.frame = bounds; scrim.frame = bounds
        let s = card.fittingSize
        card.frame = NSRect(x: (bounds.width - s.width) / 2, y: (bounds.height - s.height) / 2, width: s.width, height: s.height)
        updateScrim()
    }
    override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); updateScrim() }
    private func updateScrim() { effectiveAppearance.performAsCurrentDrawingAppearance { scrim.layer?.backgroundColor = Theme.scrimNS.cgColor } }

    /// Pose la capture floutée et fait apparaître le voile en fondu de 0,35 s.
    func present(blurred: NSImage?) {
        shot.image = blurred
        needsLayout = true
        alphaValue = 0
        isHidden = false
        NSAnimationContext.runAnimationGroup { $0.duration = M.reduceMotion ? 0.2 : 0.35; animator().alphaValue = 1 }
    }

    /// Flou gaussien de rayon 22 (comme `blur(22px)` de la maquette), bords étendus pour ne pas s'éclaircir.
    static func blur(_ img: NSImage) -> NSImage? {
        guard let tiff = img.tiffRepresentation, let ci = CIImage(data: tiff) else { return nil }
        let k = ci.extent.width / max(1, img.size.width)
        let out = ci.clampedToExtent().applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 22 * k]).cropped(to: ci.extent)
        guard let cg = CIContext().createCGImage(out, from: ci.extent) else { return nil }
        return NSImage(cgImage: cg, size: img.size)
    }
}
