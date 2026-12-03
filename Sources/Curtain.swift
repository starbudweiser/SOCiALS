// SOCiALS — le rideau (refonte, étape 6) : ⌥⌘R voile d'un coup toutes les conversations, pour un partage d'écran ou quelqu'un derrière vous.
// La page est figée et floue, la barre latérale passe en squelette, les bannières sont suspendues ; un écran branché ou recopié tire le rideau
// tout seul. Il ne se lève jamais tout seul.
import AppKit
import CoreGraphics
import SwiftUI
import WebKit

// MARK: - Le centre du rideau

@MainActor
final class CurtainCenter: ObservableObject {
    static let shared = CurtainCenter()
    private let defaults = UserDefaults.standard

    @Published private(set) var drawn = false
    /// Tirer le rideau tout seul quand un écran est branché ou recopié.
    @Published var auto: Bool { didSet { save("curtainAuto", auto) } }
    /// Lever le rideau demande Touch ID.
    @Published var touchID: Bool { didSet { save("curtainTouchID", touchID) } }

    /// Le nombre d'écrans et d'écrans recopiés : la comparaison se fait avec la dernière configuration connue.
    struct Screens: Equatable {
        var count: Int
        var mirrored: Int
        static func current() -> Screens {
            var n: UInt32 = 0
            var ids = [CGDirectDisplayID](repeating: 0, count: 16)
            CGGetOnlineDisplayList(16, &ids, &n)
            return Screens(count: NSScreen.screens.count, mirrored: ids.prefix(Int(n)).filter { CGDisplayIsInMirrorSet($0) != 0 }.count)
        }
    }
    private var known = Screens.current()
    private var wakeAt = Date.distantPast
    private var asleep = false
    private var lifting = false

    private init() {
        let d = UserDefaults.standard
        // essais : toujours les valeurs par défaut (rien ne se lit ni ne s'écrit dans les préférences de l'édition de développement)
        auto = DemoMode.enabled ? true : (d.object(forKey: "curtainAuto") as? Bool ?? true)
        touchID = DemoMode.enabled ? false : d.bool(forKey: "curtainTouchID")
    }

    private func save(_ key: String, _ v: Any) { if !DemoMode.enabled { defaults.set(v, forKey: key) } }

    // MARK: tirer, lever

    func draw() {
        guard !drawn else { return }
        TourCenter.shared.end(animated: false)               // la visite guidée se ferme d'abord (Passer), puis le rideau se tire
        drawn = true
        let m = AppModel.shared
        m.showQuick = false                                  // ⌘K est fermé, et désactivé tant que le rideau est tiré
        m.showAdd = false
        FeedBubbles.shared.dismiss(animated: false)
        Glance.shared.curtainDrawn()
        changed()
    }

    /// Lever demande Touch ID si le réglage est allumé (raison « lever le rideau »).
    func lift() {
        guard drawn, !lifting else { return }
        guard touchID else { reallyLift(); return }
        lifting = true
        LockAuth.request(reason: L.t("curtain.reason")) { [weak self] ok in
            guard let self else { return }
            self.lifting = false
            if ok { self.reallyLift() }
        }
    }

    private func reallyLift() {
        guard drawn else { return }
        drawn = false
        changed()
        AppModel.shared.wakeShown()                          // la page endormie derrière le rideau se réveille
    }

    func toggle() { if drawn { lift() } else { draw() } }

    private func changed() {
        WebHostView.current?.refreshVisibility()
        AppModel.shared.objectWillChange.send()
        PeopleStore.shared.objectWillChange.send()
        Presence.shared.refresh()
    }

    // MARK: rideau automatique

    func start() {
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.screensChanged(Screens.current()) }
        }
        // pendant la veille et au réveil, les écrans disparaissent puis reviennent (un écran externe peut mettre de longues secondes) :
        // rien ne se tire pendant la veille ni dans les 30 s qui suivent, puis la configuration retrouvée devient la référence
        let ws = NSWorkspace.shared.notificationCenter
        for n in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification] {
            ws.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.asleep = true } }
        }
        for n in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            ws.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.woke() } }
        }
    }

    private func woke() {
        asleep = false
        wakeAt = Date()
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.wakeGrace + 1) { [weak self] in
            MainActor.assumeIsolated { if let self, !self.asleep { self.known = Screens.current() } }
        }
    }

    static let wakeGrace: TimeInterval = 30

    /// Un écran de plus, ou un écran qui entre dans un groupe de recopie : le rideau se tire (si le réglage est allumé).
    func screensChanged(_ now: Screens) {
        let before = known
        known = now
        guard !asleep, Date().timeIntervalSince(wakeAt) >= Self.wakeGrace else { return }
        if auto, now.count > before.count || now.mirrored > before.mirrored { draw() }
    }

    /// Essai : le Mac se réveille (les changements d'écran des 30 s suivantes sont ignorés).
    func simulateWake() { asleep = false; wakeAt = Date() }

    /// Essai : un écran branché.
    func simulateScreenAdded() { screensChanged(Screens(count: known.count + 1, mirrored: known.mirrored)) }
}

// MARK: - Couleurs

extension CurtainCenter {
    /// Le voile posé sur la page floutée : `rgba(19,19,22,.38)` en sombre, `rgba(236,227,208,.42)` en clair.
    static let scrimNS = NSColor(name: nil) { a in
        a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(srgbRed: 19 / 255, green: 19 / 255, blue: 22 / 255, alpha: 0.38) : NSColor(srgbRed: 236 / 255, green: 227 / 255, blue: 208 / 255, alpha: 0.42)
    }
    static let scrim = Color(nsColor: scrimNS)
}

// MARK: - Les touches du réglage

struct KeyChips: View {
    var slot: HotKeySlot = .curtain
    var body: some View {
        HStack(spacing: 4) {
            if let c = Chord.current(slot) {
                ForEach(Array(c.symbols.enumerated()), id: \.offset) { _, s in
                    Text(s).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                        .padding(.horizontal, 7).frame(minWidth: 26).frame(height: 24)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.fill))
                }
            }
        }
    }
}

// MARK: - La carte au centre de la fenêtre (V3)

struct CurtainCard: View {
    @ObservedObject private var curtain = CurtainCenter.shared

    var body: some View {
        VStack(spacing: 0) {
            Circle().fill(Theme.fill2).frame(width: 64, height: 64)
                .overlay { Image(systemName: "eye.slash").font(.system(size: 30)) }
            Text(L.t("curtain.title")).font(.system(size: 20, weight: .bold)).tracking(-0.3).padding(.top, 18)
            VStack(spacing: 0) {
                Text(L.t("curtain.l1"))
                Text(L.t("curtain.l2"))
            }
            .font(.system(size: 13)).foregroundStyle(Theme.text2).lineSpacing(3).multilineTextAlignment(.center).padding(.top, 6)
            Button(L.t("curtain.lift")) { curtain.lift() }
                .buttonStyle(CapsuleButtonStyle(height: 34, hPad: 22, fill: Theme.fill2)).padding(.top, 21)
            if Chord.current(.curtain) != nil {
                HStack(spacing: 8) {
                    KeyChips()
                    Text(L.t("curtain.tolift")).font(.system(size: 11.5)).foregroundStyle(Theme.text3)
                }
                .padding(.top, 12)
            }
        }
        .padding(.init(top: 30, leading: 28, bottom: 24, trailing: 28)).frame(width: 360)
        .glass(radius: 22, strong: true)
    }
}

/// Sous le rideau, le contenu SwiftUI de la zone de contenu (accueil des personnes, résumé, invitation) est flouté et voilé, avec la même carte.
struct CurtainVeil: ViewModifier {
    @ObservedObject private var curtain = CurtainCenter.shared
    func body(content: Content) -> some View {
        content
            .blur(radius: curtain.drawn ? 30 : 0)
            .overlay {
                if curtain.drawn {
                    ZStack { CurtainCenter.scrim; CurtainCard() }
                        .clipShape(RoundedRectangle(cornerRadius: M.cardRadius, style: .continuous))
                        .contentShape(Rectangle())
                }
            }
    }
}

extension View { func curtainVeil() -> some View { modifier(CurtainVeil()) } }

// MARK: - Le panneau réduit du coup d'œil (V4)

struct CurtainPanel: View {
    @ObservedObject private var curtain = CurtainCenter.shared

    var body: some View {
        VStack(spacing: 0) {
            Circle().fill(Theme.fill2).frame(width: 52, height: 52)
                .overlay { Image(systemName: "eye.slash").font(.system(size: 24)) }
            Text(L.t("curtain.title")).font(.system(size: 15, weight: .bold)).padding(.top, 12)
            Text(L.t("curtain.panel.text")).font(.system(size: 12)).foregroundStyle(Theme.text2).lineSpacing(2).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 4)
            Button(L.t("curtain.lift")) { curtain.lift() }
                .buttonStyle(CapsuleButtonStyle(height: 34, hPad: 0, fill: Theme.fill2)).frame(maxWidth: .infinity).padding(.top, 14)
            if Chord.current(.curtain) != nil {
                HStack(spacing: 8) {
                    KeyChips()
                    Text(L.t("curtain.fromany")).font(.system(size: 11.5)).foregroundStyle(Theme.text3)
                }
                .padding(.top, 10)
            }
            Rectangle().fill(Theme.sep).frame(height: 1).padding(.top, 14)
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: "bell.slash").font(.system(size: 15)).foregroundStyle(Theme.text2).frame(width: 18)
                VStack(alignment: .leading, spacing: 1) {
                    Text(L.t("curtain.banners")).font(.system(size: 12.5, weight: .semibold))
                    Text(L.t("curtain.banners.sub")).font(.system(size: 11.5)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 12)
        }
        .padding(.init(top: 22, leading: 16, bottom: 14, trailing: 16))
        .frame(width: 320)
    }
}

// MARK: - Le voile de la page, posé dans `WebHostView`

/// Construit sur le modèle de `FeedVeilView` : une image de la vue web (réduite, floutée à 30), le voile, la carte. Il avale tous les événements et prend
/// le premier répondant. Il couvre la page tout de suite (fond plein + voile + carte) : l'image floutée arrive ensuite, jamais un instant de page lisible.
final class CurtainView: NSView {
    private let base = NSView()
    private let shot = NSImageView()
    private let scrim = NSView()
    private let card = NSHostingView(rootView: CurtainCard())

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        base.wantsLayer = true
        scrim.wantsLayer = true
        shot.imageScaling = .scaleAxesIndependently
        shot.alphaValue = 0
        addSubview(base); addSubview(shot); addSubview(scrim); addSubview(card)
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
        base.frame = bounds; shot.frame = bounds; scrim.frame = bounds
        let s = card.fittingSize
        card.frame = NSRect(x: (bounds.width - s.width) / 2, y: (bounds.height - s.height) / 2, width: s.width, height: s.height)
        updateColors()
    }
    override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); updateColors() }
    private func updateColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            base.layer?.backgroundColor = Theme.winNS.cgColor
            scrim.layer?.backgroundColor = CurtainCenter.scrimNS.cgColor
        }
    }

    /// Le rideau se tire : fond plein (sauf si la plaque de verrou reste dessous, floutée par SwiftUI), voile et carte, sans attendre l'image.
    func show(solid: Bool) {
        shot.image = nil
        shot.alphaValue = 0
        base.isHidden = !solid
        needsLayout = true
        layoutSubtreeIfNeeded()
        isHidden = false
    }

    /// L'image floutée de la page arrive : elle apparaît en fondu sous le voile.
    func present(blurred: NSImage?) {
        guard !isHidden, let blurred else { return }
        shot.image = blurred
        NSAnimationContext.runAnimationGroup { $0.duration = M.reduceMotion ? 0.1 : 0.2; shot.animator().alphaValue = 1 }
    }

    func dismiss() { isHidden = true; shot.image = nil; shot.alphaValue = 0 }

    /// Pour les essais : le bouton « Lever le rideau » de la carte, repéré dans la fenêtre.
    var cardFrame: NSRect { card.frame }
}
