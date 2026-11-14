// SOCiALS — le coup d'œil (refonte, étape 5) : un panneau sous l'icône de la barre de menus où l'on répond dans la vraie page du service,
// sans quitter l'appli en cours. Non activant (la barre de menus reste celle de l'appli au premier plan) mais il prend le clavier.
// La page est la vue web du compte, prêtée à la fenêtre principale (`lent`) le temps du coup d'œil, puis rendue.
import AppKit
import Carbon.HIToolbox
import Combine
import SwiftUI
import WebKit

// MARK: - Raccourci global

/// Un accord de touches : code de touche et modificateurs au format Carbon (⌘ 256, ⇧ 512, ⌥ 2048, ⌃ 4096). Réglage `glanceHotkey` : « 49,2304 ».
struct Chord: Equatable {
    var code: Int
    var mods: Int

    static let defaultStorage = "49,2304"           // ⌥⌘Espace
    static var stored: Chord? { current(.glance) }
    /// L'accord enregistré pour un emplacement (coup d'œil ou rideau) ; nil : aucun raccourci.
    static func current(_ slot: HotKeySlot) -> Chord? { parse(UserDefaults.standard.string(forKey: slot.key) ?? slot.defaultStorage) }
    var storage: String { "\(code),\(mods)" }

    static func parse(_ s: String) -> Chord? {
        let p = s.split(separator: ",").compactMap { Int($0) }
        return p.count == 2 ? Chord(code: p[0], mods: p[1]) : nil
    }

    static func carbon(_ f: NSEvent.ModifierFlags) -> Int {
        var m = 0
        if f.contains(.command) { m |= cmdKey }
        if f.contains(.shift) { m |= shiftKey }
        if f.contains(.option) { m |= optionKey }
        if f.contains(.control) { m |= controlKey }
        return m
    }
    var flags: NSEvent.ModifierFlags {
        var f: NSEvent.ModifierFlags = []
        if mods & cmdKey != 0 { f.insert(.command) }
        if mods & shiftKey != 0 { f.insert(.shift) }
        if mods & optionKey != 0 { f.insert(.option) }
        if mods & controlKey != 0 { f.insert(.control) }
        return f
    }
    /// Les touches à afficher, dans l'ordre du Mac : ⌃ ⌥ ⇧ ⌘ puis la touche.
    var symbols: [String] {
        var s: [String] = []
        if mods & controlKey != 0 { s.append("⌃") }
        if mods & optionKey != 0 { s.append("⌥") }
        if mods & shiftKey != 0 { s.append("⇧") }
        if mods & cmdKey != 0 { s.append("⌘") }
        return s + [Self.keyName(code)]
    }
    /// L'équivalent clavier d'une entrée de menu (espace, lettre ou chiffre), sinon rien.
    var keyEquivalent: String {
        if code == 49 { return " " }
        let n = Self.keyName(code)
        return n.count == 1 ? n.lowercased() : ""
    }

    static func keyName(_ code: Int) -> String {
        let special: [Int: String] = [49: L.t("set.glance.space"), 36: L.t("set.glance.return"), 76: L.t("set.glance.return"), 48: L.t("set.glance.tab"),
                                      123: "←", 124: "→", 125: "↓", 126: "↑", 122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7",
                                      100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12"]
        if let s = special[code] { return s }
        guard let src = TISCopyCurrentASCIICapableKeyboardInputSource()?.takeRetainedValue(),
              let ptr = TISGetInputSourceProperty(src, kTISPropertyUnicodeKeyLayoutData) else { return "?" }
        let data = Unmanaged<CFData>.fromOpaque(ptr).takeUnretainedValue()
        let layout = unsafeBitCast(CFDataGetBytePtr(data), to: UnsafePointer<UCKeyboardLayout>.self)
        var dead: UInt32 = 0, len = 0
        var chars = [UniChar](repeating: 0, count: 4)
        let status = UCKeyTranslate(layout, UInt16(code), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysBit), &dead, 4, &len, &chars)
        guard status == noErr, len > 0 else { return "?" }
        return String(utf16CodeUnits: chars, count: len).uppercased()
    }
}

/// Les deux raccourcis globaux se partagent un seul gestionnaire Carbon ; l'emplacement se lit dans la signature de l'identifiant.
enum HotKeySlot: Int, CaseIterable {
    case glance, curtain
    /// « SOC1 » : le coup d'œil ; « SOC2 » : le rideau.
    var signature: OSType { self == .glance ? 0x534F4331 : 0x534F4332 }
    var key: String { self == .glance ? "glanceHotkey" : "curtainHotkey" }
    var defaultStorage: String { self == .glance ? "49,2304" : "15,2304" }          // ⌥⌘Espace ; ⌥⌘R
}

private let hotKeyHandler: EventHandlerUPP = { _, event, _ in
    var id = EventHotKeyID()
    let st = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
    guard st == noErr else { return OSStatus(eventNotHandledErr) }
    let curtain = id.signature == HotKeySlot.curtain.signature
    DispatchQueue.main.async { MainActor.assumeIsolated { if curtain { CurtainCenter.shared.toggle() } else { Glance.shared.toggle(fromHotkey: true) } } }
    return noErr
}

/// Les raccourcis globaux, par `RegisterEventHotKey` (Carbon) : aucune autorisation d'accessibilité.
@MainActor
final class HotKeyCenter {
    static let shared = HotKeyCenter()
    private var refs: [HotKeySlot: EventHotKeyRef] = [:]
    private var installed = false
    private var current: [HotKeySlot: Chord] = [:]
    private var serial: UInt32 = 0

    private func install() {
        guard !installed else { return }
        installed = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        _ = InstallEventHandler(GetApplicationEventTarget(), hotKeyHandler, 1, &spec, nil, nil)
    }

    /// Enregistre les réglages au lancement.
    func apply() {
        for slot in HotKeySlot.allCases { if let c = Chord.current(slot) { _ = set(c, slot: slot, persist: false) } }
    }

    /// Enregistre un nouvel accord ; l'ancien est gardé si le système le refuse, ou si l'autre emplacement l'a déjà. `nil` : plus de raccourci.
    @discardableResult
    func set(_ chord: Chord?, slot: HotKeySlot = .glance, persist: Bool = true) -> Bool {
        install()
        if chord == current[slot], chord != nil { return true }
        if let c = chord, HotKeySlot.allCases.contains(where: { $0 != slot && Chord.current($0) == c }) { return false }
        var newRef: EventHotKeyRef?
        if let c = chord {
            serial += 1
            let id = EventHotKeyID(signature: slot.signature, id: serial)
            let st = RegisterEventHotKey(UInt32(c.code), UInt32(c.mods), id, GetApplicationEventTarget(), 0, &newRef)
            guard st == noErr, newRef != nil else { return false }
        }
        if let r = refs[slot] { UnregisterEventHotKey(r) }
        refs[slot] = newRef
        current[slot] = chord
        if persist { UserDefaults.standard.set(chord?.storage ?? "", forKey: slot.key) }
        Presence.shared.refresh()
        AppDelegate.shared?.buildMenus()
        return true
    }
}

// MARK: - Le panneau

final class GlancePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_ sender: Any?) { MainActor.assumeIsolated { Glance.shared.close() } }
}

private final class GlanceHost<V: View>: NSHostingView<V> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
}

/// L'emplacement de la page dans le panneau : la vue web prêtée y est posée, à la taille de l'emplacement.
final class GlanceSlot: NSView {
    private(set) weak var attached: WKWebView?
    func attach(_ wv: WKWebView) {
        if attached !== wv { attached?.removeFromSuperview() }
        wv.removeFromSuperview()                      // jamais deux parents
        wv.frame = bounds
        wv.autoresizingMask = [.width, .height]
        wv.isHidden = false
        addSubview(wv)
        attached = wv
    }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

struct PageSlot: NSViewRepresentable {
    func makeNSView(context: Context) -> GlanceSlot {
        let v = GlanceSlot()
        Glance.shared.slotReady(v)
        return v
    }
    func updateNSView(_ v: GlanceSlot, context: Context) { Glance.shared.slotReady(v) }
}

/// Le coup d'œil : ouverture, fermeture, personne affichée, prêt de la vue web.
@MainActor
final class Glance: ObservableObject {
    static let shared = Glance()

    /// Les comptes dont la vue web est dans le panneau : la fenêtre principale n'y touche pas (voir `WebHostView.sync`).
    @Published private(set) var lent: Set<UUID> = []
    /// La personne affichée à droite ; nil : « Personne ne vous attend » (O3), sans page.
    @Published private(set) var shownID: UUID?
    /// Largeur de la page quand le site est large (O4) ; nil : page de 440.
    @Published private(set) var pageWide: CGFloat?
    @Published private(set) var isOpen = false
    /// Le nom de l'appli au premier plan à l'ouverture (« Répondez sans quitter … »).
    @Published private(set) var appName = ""
    /// Le compte dont la page est affichée.
    @Published private(set) var shownAccount: UUID?

    static let columnWidth: CGFloat = 300
    static let pageNormal: CGFloat = 440           // 740 − 300 (maquette O2)
    static let pageWideMax: CGFloat = 792          // 856 − 64 (maquette O4)
    static let railWidth: CGFloat = 64
    static let height: CGFloat = 600

    private(set) var panel: GlancePanel?
    private var host: NSView?
    private weak var slot: GlanceSlot?
    private var pendingView: WKWebView?
    fileprivate var demoHolder: GlanceSlot?          // essais : l'emplacement qui prête une vue web hors fenêtre
    private var lentWasAsleep = false
    private var shownWasWaiting = false
    private var wideCache: [UUID: CGFloat] = [:]
    private var measureToken = 0
    private var bag = Set<AnyCancellable>()
    private var localMonitor: Any?
    private var globalMonitor: Any?
    private var observers: [NSObjectProtocol] = []
    private var closing = false
    private var demo = false
    // où le panneau se place : milieu de l'icône (repère de l'écran), bas de la barre de menus, écran de l'icône
    private var anchorMidX: CGFloat = 0
    private var menuBottom: CGFloat = 0
    private var screen: NSScreen = NSScreen.main ?? NSScreen.screens[0]

    var session: ServiceSession? { shownAccount.flatMap { AppModel.shared.sessions[$0] } }
    var hasPage: Bool { shownID != nil }
    var isWide: Bool { hasPage && pageWide != nil }
    var pageWidth: CGFloat { pageWide ?? Self.pageNormal }
    var panelWidth: CGFloat { !hasPage ? 320 : (isWide ? Self.railWidth + pageWidth : Self.columnWidth + Self.pageNormal) }

    // MARK: ouvrir, fermer

    func toggle(fromHotkey: Bool = false) {
        if isOpen, !closing { close() } else { open() }
    }

    /// Ouvre le coup d'œil sur `person` (clic sur une bannière), sinon sur la première personne qui attend.
    func open(person: UUID? = nil, demoMode: Bool = false) {
        TourCenter.shared.end(animated: false)          // la visite guidée se ferme d'abord
        if closing { finishClose() }
        if isOpen {                                    // déjà ouvert : un clic sur une bannière change la personne affichée
            if let id = person, let p = PeopleStore.shared.person(id) { show(p) }
            return
        }
        demo = demoMode
        measureAnchor()
        let store = PeopleStore.shared
        appName = demo ? "Rédaction" : (NSWorkspace.shared.frontmostApplication?.localizedName ?? "SOCiALS")
        let first = CurtainCenter.shared.drawn ? nil : person.flatMap { store.person($0) } ?? store.waiting.first
        shownID = nil; shownAccount = nil; pageWide = nil
        isOpen = true

        let root = GlanceRoot()
        let h = GlanceHost(rootView: root)
        h.frame = NSRect(x: 0, y: 0, width: 320, height: 200)
        let p = GlancePanel(contentRect: h.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.becomesKeyOnlyIfNeeded = false
        p.isMovable = false
        p.level = demo ? .normal : .popUpMenu
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        p.contentView = h
        panel = p
        host = h
        if let f = first { show(f, initial: true) }
        place()
        if demo { p.orderBack(nil) } else { p.orderFrontRegardless(); p.makeKey() }
        Presence.shared.setHighlight(true)
        watch(p)
        // la taille suit le contenu (liste qui change, page large, O3 ↔ O2)
        let changes = Publishers.Merge4(objectWillChange.map { _ in () }, store.objectWillChange.map { _ in () },
                                        AppModel.shared.objectWillChange.map { _ in () }, FeedBubbles.shared.objectWillChange.map { _ in () })
        changes.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.relayout() }.store(in: &bag)
        store.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.peopleChanged() }.store(in: &bag)
        DispatchQueue.main.async { [weak self] in self?.relayout() }
    }

    func close(animated: Bool = true) {
        guard isOpen, !closing else { return }
        closing = true
        FeedBubbles.shared.dismiss(animated: false)
        unwatch()
        Presence.shared.setHighlight(false)
        guard let p = panel, animated, !demo else { finishClose(); return }
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.15; p.animator().alphaValue = 0 }, completionHandler: { [weak self] in
            MainActor.assumeIsolated { self?.finishClose() }
        })
    }

    private func finishClose() {
        guard let p = panel else { closing = false; return }
        returnView()
        bag.removeAll()
        measureToken += 1
        isOpen = false
        shownID = nil; shownAccount = nil
        panel = nil; host = nil; slot = nil
        p.orderOut(nil)
        p.contentView = nil
        p.close()
        closing = false
    }

    /// L'icône (ou, sans icône, le haut de l'écran sous le pointeur) : où le panneau se place.
    private func measureAnchor() {
        if let b = Presence.shared.statusButton, let w = b.window, !demo {
            let r = w.convertToScreen(b.convert(b.bounds, to: nil))
            screen = w.screen ?? NSScreen.screens.first { $0.frame.intersects(r) } ?? screen
            anchorMidX = r.midX
            menuBottom = r.minY
        } else {
            let mouse = NSEvent.mouseLocation
            screen = demo ? (NSScreen.main ?? screen) : (NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main ?? screen)
            anchorMidX = screen.frame.maxX - 160
            let vf = screen.visibleFrame
            menuBottom = vf.maxY < screen.frame.maxY ? vf.maxY : screen.frame.maxY - 24
        }
    }

    /// 6 pt sous la barre de menus, centré sous l'icône, jamais hors de l'écran de l'icône (marge 8).
    private func place() {
        guard let p = panel, let h = host else { return }
        let size = h.fittingSize
        guard size.width > 50, size.height > 50 else { return }
        let f = screen.frame
        let x = min(max(anchorMidX - size.width / 2, f.minX + 8), f.maxX - size.width - 8)
        let y = max(menuBottom - 6 - size.height, f.minY + 8)
        let r = NSRect(x: x.rounded(), y: y.rounded(), width: size.width, height: size.height)
        if p.frame != r { p.setFrame(r, display: true) }
    }

    private func relayout() {
        guard panel != nil, !closing else { return }
        host?.layoutSubtreeIfNeeded()
        place()
    }

    // MARK: fermeture : Échap, ⌘W, un clic à côté, le panneau perd la main

    private func watch(_ p: GlancePanel) {
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] e in
            MainActor.assumeIsolated { self?.handle(e) ?? e }
        }
        guard !demo else { return }
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
        observers.append(NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: p, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                // une fenêtre fille (la bulle « Plus tard ») peut avoir la main : le panneau reste
                DispatchQueue.main.async {
                    guard let self, let p = self.panel, !p.isKeyWindow, !(p.childWindows ?? []).contains(where: { $0.isKeyWindow }) else { return }
                    self.close()
                }
            }
        })
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        })
    }

    private func unwatch() {
        if let m = localMonitor { NSEvent.removeMonitor(m); localMonitor = nil }
        if let m = globalMonitor { NSEvent.removeMonitor(m); globalMonitor = nil }
        observers.forEach { NotificationCenter.default.removeObserver($0); NSWorkspace.shared.notificationCenter.removeObserver($0) }
        observers = []
    }

    private func handle(_ e: NSEvent) -> NSEvent? {
        guard let p = panel, !closing else { return e }
        if e.type == .keyDown {
            guard e.window === p else { return e }
            if e.keyCode == 53 {                         // Échap, avant la page ; la bulle ouverte part d'abord
                if FeedBubbles.shared.kind != nil { FeedBubbles.shared.dismiss() } else { close() }
                return nil
            }
            if e.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command, e.charactersIgnoringModifiers == "w" { close(); return nil }
            return e
        }
        guard let w = e.window else { close(); return e }
        if w === p || w.parent === p { return e }
        if w === Presence.shared.statusWindow { return e }       // l'icône elle-même rouvre ou ferme (`Presence.statusClicked`)
        close()
        return e
    }

    // MARK: la personne affichée

    /// Affiche une personne à droite : la vue web de son compte est prêtée au panneau.
    func show(_ p: Person, initial: Bool = false) {
        let store = PeopleStore.shared, model = AppModel.shared
        guard !CurtainCenter.shared.drawn else { return }
        FeedBubbles.shared.dismiss(animated: false)
        measureToken += 1
        let target = store.targetAccount(for: p)
        if let cur = shownAccount, cur != target { returnView() }
        shownID = p.id
        shownWasWaiting = p.state == .waiting
        shownAccount = target
        guard let target, let s = model.sessions[target], !s.isApp else { pageWide = nil; return }
        if LockCenter.shared.isLocked(target) { pageWide = nil; return }          // la vue web n'est jamais prêtée tant que le compte est fermé
        pageWide = wideCache[target]
        lentWasAsleep = !s.isLoaded
        s.wake()                                           // une session endormie est éveillée avant d'être prêtée
        s.lastActive = Date()
        guard let wv = s.webView else { return }
        lent.insert(target)
        pendingView = wv
        if let slot { slot.attach(wv) }
        let token = measureToken
        // le clic de la notification d'origine est rejoué sur la vue prêtée (après le chargement d'une session éveillée)
        whenLoaded(s) { [weak self] in
            guard let self, token == self.measureToken else { return }
            PeopleStore.shared.open(p.id, suggest: false, glance: true)
        }
        measure(s, token: token)
        if !initial { focusPage() }
    }

    func slotReady(_ v: GlanceSlot) {
        slot = v
        if let wv = pendingView, v.attached !== wv { v.attach(wv); focusPage() }
    }

    /// La page garde le clavier : on peut taper tout de suite dans le champ du site (sauf en essai, où rien ne prend la main).
    private func focusPage() {
        guard !demo, let p = panel else { return }
        DispatchQueue.main.async { [weak self] in
            guard let wv = self?.pendingView, wv.window === p else { return }
            p.makeFirstResponder(wv)
        }
    }

    private func whenLoaded(_ s: ServiceSession, _ then: @escaping () -> Void) {
        if !lentWasAsleep, !s.isLoading { then(); return }
        var done = false
        var c: AnyCancellable?
        c = s.$isLoading.filter { !$0 }.first().receive(on: DispatchQueue.main).sink { _ in
            guard !done else { return }; done = true; c?.cancel(); then()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { guard !done else { return }; done = true; c?.cancel(); then() }
    }

    /// Rend la vue web à la fenêtre principale (à la fermeture, ou au changement de compte).
    private func returnView() {
        guard let id = shownAccount, lent.contains(id) else { lent = []; pendingView = nil; return }
        let wv = AppModel.shared.sessions[id]?.webView
        pendingView = nil
        lent.remove(id)
        if let wv { WebHostView.current?.home(id, wv) }          // sa colonne, son passage, ou la carte
    }

    /// Le site est-il plus large que la page de 440 ? Mesuré après le chargement : le panneau passe alors à la liste en rail (O4).
    private func measure(_ s: ServiceSession, token: Int) {
        Task { @MainActor [weak self] in
            for _ in 0..<40 where s.isLoading { try? await Task.sleep(for: .milliseconds(250)) }
            try? await Task.sleep(for: .milliseconds(600))
            guard let self, token == self.measureToken, self.shownAccount == s.id, self.pageWide == nil, let wv = s.webView else { return }
            let r = try? await wv.evaluateJavaScript("[document.documentElement.scrollWidth, document.documentElement.clientWidth]")
            guard let a = r as? [NSNumber], a.count == 2 else { return }
            let sw = CGFloat(truncating: a[0]), cw = CGFloat(truncating: a[1])
            guard sw > cw + 8, token == self.measureToken else { return }
            let w = min(max(sw.rounded(.up), Self.pageNormal), Self.pageWideMax)
            self.wideCache[s.id] = w
            self.pageWide = w
            Browser.debug("coup d'œil : site large (\(Int(sw)) pt) → rail")
        }
    }

    /// « Plus tard » et « Fait » rangent la personne : la suivante s'affiche, ou O3. Quelqu'un écrit pendant O3 : sa page s'affiche.
    private func peopleChanged() {
        guard isOpen, !closing, !CurtainCenter.shared.drawn else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isOpen, !self.closing else { return }
            let store = PeopleStore.shared
            guard let id = self.shownID else {
                if let first = store.waiting.first { self.show(first) }
                return
            }
            guard let p = store.person(id) else { self.next(after: id); return }       // retirée ou masquée
            if self.shownWasWaiting, p.state != .waiting { self.next(after: id) }
        }
    }

    /// La personne suivante de « Vous attendent », s'il en reste ; sinon « Personne ne vous attend ».
    func next(after id: UUID) {
        if let n = PeopleStore.shared.waiting.first(where: { $0.id != id }) { show(n) } else { showCalm() }
    }

    func showCalm() {
        measureToken += 1
        FeedBubbles.shared.dismiss(animated: false)
        returnView()
        shownID = nil; shownAccount = nil; pageWide = nil
    }

    // MARK: verrou et rideau (étape 6)

    /// Le rideau se tire : la vue prêtée est rendue, le panneau passe au panneau réduit du rideau.
    func curtainDrawn() {
        guard isOpen else { return }
        measureToken += 1
        FeedBubbles.shared.dismiss(animated: false)
        returnView()
        shownID = nil; shownAccount = nil; pageWide = nil
    }

    /// Le compte affiché vient de se fermer : la vue est rendue à la fenêtre (cachée par le verrou) et la plaque réduite prend sa place.
    func accountLocked(_ id: UUID) {
        guard shownAccount == id else { return }
        measureToken += 1
        returnView()
        objectWillChange.send()
    }

    /// Touch ID a ouvert le compte affiché : la vue web est prêtée comme à l'étape 5.
    func accountUnlocked(_ id: UUID) {
        guard isOpen, shownAccount == id, let pid = shownID, let p = PeopleStore.shared.person(pid) else { return }
        show(p)
    }

    // MARK: actions

    func done() {
        guard let id = shownID, let p = PeopleStore.shared.person(id) else { return }
        FeedBubbles.shared.dismiss(animated: false)
        let wasWaiting = p.state == .waiting
        PeopleStore.shared.done(id)
        if !wasWaiting { next(after: id) }                 // déjà rangée (« Récemment ») : on passe à la suivante
    }

    func later() {
        guard let id = shownID, let p = panel else { return }
        if case .later(let i)? = FeedBubbles.shared.kind, i == id { FeedBubbles.shared.dismiss(); return }
        FeedBubbles.shared.show(.later(id), in: p, target: .glanceLater)
    }

    /// « Agrandir » : la personne s'ouvre dans la fenêtre principale (SOCiALS passe au premier plan).
    func expand() {
        guard let id = shownID else { return }
        close(animated: false)
        Presence.shared.showMain()
        PeopleStore.shared.open(id)
    }

    func openApp() {
        close(animated: false)
        Presence.shared.showMain()
    }

    func openDigest(_ id: UUID) {
        close(animated: false)
        Presence.shared.showMain()
        AppModel.shared.openDigest(id)
    }

    /// Pour les essais : la vue web qui est dans le panneau.
    var pageView: WKWebView? { pendingView }
}

// MARK: - Contenu du panneau

struct GlanceRoot: View {
    @ObservedObject private var curtain = CurtainCenter.shared
    @ObservedObject private var glance = Glance.shared
    @ObservedObject private var store = PeopleStore.shared
    @ObservedObject private var model = AppModel.shared
    @State private var shown = false

    var body: some View {
        let hasPage = glance.hasPage
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        Group {
            if curtain.drawn {
                CurtainPanel()                                  // V4 : le rideau est tiré, ni liste ni page
            } else {
                HStack(spacing: 0) {
                    if glance.isWide { GlanceRail().frame(width: Glance.railWidth) } else { GlanceColumn(hasPage: hasPage).frame(width: hasPage ? Glance.columnWidth : 320) }
                    if hasPage { GlanceRight().frame(width: glance.pageWidth) }
                }
            }
        }
        .frame(height: hasPage ? Glance.height : nil)
        .fixedSize(horizontal: true, vertical: !hasPage)
        .clipShape(shape)
        .glass(radius: 18, strong: true)
        .coordinateSpace(name: "root")
        .scaleEffect(M.reduceMotion || shown ? 1 : 0.97, anchor: .top)
        .opacity(shown ? 1 : 0)
        .onAppear { withAnimation(M.reduceMotion ? .easeOut(duration: 0.18) : .spring(response: 0.25, dampingFraction: 1)) { shown = true } }
    }
}

private struct GlanceBottom: View {
    @ObservedObject private var model = AppModel.shared
    var body: some View {
        HStack(spacing: 8) {
            Button { Glance.shared.openApp() } label: { brandText(L.t("mb.open")).frame(maxWidth: .infinity) }
                .buttonStyle(CapsuleButtonStyle(height: 34, hPad: 0))
            DNDButton()
        }
        .padding(.top, 10)
    }
}

private struct DNDButton: View {
    @ObservedObject private var model = AppModel.shared
    var body: some View {
        Button { model.dnd.toggle() } label: {
            Image(systemName: model.dnd ? "moon.fill" : "moon").font(.system(size: 14)).foregroundStyle(model.dnd ? Color.accentColor : Theme.text2)
                .frame(width: 34, height: 34).background(Circle().fill(Theme.fill)).contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(L.t("svc.dnd")).accessibilityLabel(L.t("svc.dnd"))
    }
}

private struct GlanceDigestRow: View {
    let live: Digest
    @ObservedObject private var store = PeopleStore.shared
    @State private var hover = false
    var body: some View {
        let entries = store.liveEntries
        let sub = L.t("glance.digest.sub", Calm.ppl(entries.count), Calm.msgs(entries.reduce(0) { $0 + $1.count }))
        HStack(spacing: 10) {
            AvatarStack(items: store.stackItems(entries))
            VStack(alignment: .leading, spacing: 0) {
                Text(live.title).font(.system(size: 12.5, weight: .semibold)).lineLimit(1)
                Text(sub).font(.system(size: 11.5)).foregroundStyle(Theme.text2).lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.text3)
        }
        .padding(.horizontal, 10).frame(height: 48)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(hover ? Theme.fill : .clear))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture { Glance.shared.openDigest(live.id) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(live.title + ", " + sub)
        .accessibilityAddTraits(.isButton)
    }
}

/// La colonne de gauche : la liste de « Vous attendent » (O2) ou, quand personne n'attend, la coche et « Récemment » (O3).
private struct GlanceColumn: View {
    let hasPage: Bool
    @ObservedObject private var glance = Glance.shared
    @ObservedObject private var store = PeopleStore.shared
    @ObservedObject private var model = AppModel.shared
    @ObservedObject private var lock = LockCenter.shared

    /// Le résumé livré non rangé (O2) : pile d'avatars de 24, « Résumé de 18 h », « 6 personnes, 9 messages », chevron ; un clic l'ouvre dans la fenêtre.
    private func digestRow(_ live: Digest) -> some View {
        GlanceDigestRow(live: live)
    }

    private func row(_ p: Person, big: Bool) -> some View {
        PersonRow(model: model, person: p, big: big, pickedID: glance.shownID) { glance.show($0) }
    }

    /// Une personne, ou (noms masqués) la ligne d'un compte fermé : un clic affiche sa plaque réduite.
    @ViewBuilder private func item(_ it: ListItem) -> some View {
        switch it {
        case .person(let p): row(p, big: true)
        case .locked(let g):
            LockedAccountRowView(group: g, picked: glance.shownAccount == g.accountID) { if let p = g.people.first { glance.show(p) } }
        }
    }

    var body: some View {
        let waiting = store.waiting
        if waiting.isEmpty { calm } else { list(waiting) }
    }

    // O2
    private func list(_ waiting: [Person]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(waiting.count == 1 ? L.t("glance.waiting.1") : L.t("glance.waiting.n", waiting.count)).font(.system(size: 15, weight: .bold)).lineLimit(1)
                Text(L.t("glance.reply", glance.appName)).font(.system(size: 12)).foregroundStyle(Theme.text2).lineLimit(1)
            }
            .padding(.horizontal, 6).padding(.bottom, 10)
            // la liste ne défile que s'il y a trop de monde pour la hauteur du panneau (5 lignes de 54 et le résumé tiennent sans défiler)
            let rows = VStack(spacing: 0) {
                ForEach(lock.grouped(waiting)) { item($0) }
                if let live = store.liveDigest {
                    Rectangle().fill(Theme.sep).frame(height: 0.5).padding(.horizontal, 10).padding(.vertical, 8)
                    digestRow(live)
                }
            }
            if waiting.count > 5 { ScrollView(.vertical, showsIndicators: false) { rows } } else { rows }
            Spacer(minLength: 0)
            GlanceBottom()
        }
        .padding(.init(top: 16, leading: 12, bottom: 12, trailing: 12))
        .frame(maxHeight: .infinity)
    }

    // O3
    private var calm: some View {
        let next = store.nextSummary
        let recent = Array(lock.visible(store.recent).prefix(5))
        return VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 0) {
                Circle().fill(Color(red: 48 / 255, green: 209 / 255, blue: 88 / 255).opacity(0.18)).frame(width: 52, height: 52)
                    .overlay { Image(systemName: "checkmark").font(.system(size: 22, weight: .bold)).foregroundStyle(Theme.green) }
                Text(L.t("people.calm")).font(.system(size: 15, weight: .bold)).padding(.top, 12)
                Group {
                    if CalmPrefs.mode == .moments, next.people > 0, let at = Calm.nextMoment(after: PeopleClock.now) {
                        Text(L.t("glance.next", PeopleFormat.hourLabel(at), Calm.ppl(next.people)))
                    } else if let p = store.nextReturn, let d = p.date {
                        Text(L.t("people.returns", p.displayName, PeopleFormat.spoken(d)))
                    }
                }
                .font(.system(size: 12)).foregroundStyle(Theme.text2).multilineTextAlignment(.center).padding(.top, 3)
                if next.people > 0 {
                    Text(L.t("calm.seenow")).font(.system(size: 12)).foregroundStyle(Color.accentColor).padding(.top, 6)
                        .contentShape(Rectangle()).onTapGesture { store.deliverNow() }
                        .accessibilityAddTraits(.isButton)
                }
            }
            .frame(maxWidth: .infinity).padding(.top, 6).padding(.bottom, 16)
            if !recent.isEmpty {
                Text(L.t("people.recent")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.text2).padding(.horizontal, 10).padding(.top, 4).padding(.bottom, 6)
                ForEach(recent) { row($0, big: false) }
            }
            if let live = store.liveDigest {
                Rectangle().fill(Theme.sep).frame(height: 0.5).padding(.horizontal, 10).padding(.vertical, 8)
                digestRow(live)
            }
            Spacer(minLength: 37)
            GlanceBottom()
        }
        .padding(.init(top: 18, leading: 12, bottom: 12, trailing: 12))
    }
}

/// La liste en rail de 64 (O4) : avatars de 36 dans des cases de 48, séparateur, résumé en pile de deux avatars avec l'heure, Ne pas déranger.
private struct GlanceRail: View {
    @ObservedObject private var glance = Glance.shared
    @ObservedObject private var store = PeopleStore.shared
    @ObservedObject private var lock = LockCenter.shared

    var body: some View {
        let people = lock.visible(store.waiting.isEmpty ? Array(store.recent.prefix(5)) : store.waiting)
        VStack(spacing: 6) {
            ForEach(people) { p in
                PersonAvatar(person: p, size: 36, badge: 15)
                    .frame(width: 48, height: 48)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(glance.shownID == p.id ? Theme.fill2 : .clear))
                    .contentShape(Rectangle())
                    .onTapGesture { glance.show(p) }
                    .help(p.displayName).accessibilityLabel(p.displayName).accessibilityAddTraits(.isButton)
            }
            if let live = store.liveDigest {
                Rectangle().fill(Theme.sep).frame(width: 28, height: 0.5).padding(.vertical, 4)
                VStack(spacing: 6) {
                    AvatarStack(items: Array(store.stackItems(store.liveEntries).prefix(2)))
                    Text(live.railLabel).font(.system(size: 10.5)).foregroundStyle(Theme.text3)
                }
                .contentShape(Rectangle()).onTapGesture { glance.openDigest(live.id) }
                .help(live.title).accessibilityLabel(live.title).accessibilityAddTraits(.isButton)
            }
            Spacer(minLength: 0)
            DNDButton()
        }
        .padding(.init(top: 14, leading: 0, bottom: 12, trailing: 0))
        .frame(maxHeight: .infinity)
    }
}

/// La colonne de droite : en-tête de 46 (tuile, service, « page officielle », Plus tard, Fait, Agrandir), la page, « Échap pour fermer ».
private struct GlanceRight: View {
    @ObservedObject private var glance = Glance.shared
    @ObservedObject private var bubbles = FeedBubbles.shared
    @ObservedObject private var lock = LockCenter.shared

    private func pill(_ symbol: String, _ title: String, pressed: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 12))
                Text(title).font(.system(size: 12, weight: .medium)).lineLimit(1)
            }
            .foregroundStyle(Color.primary)
            .padding(.horizontal, 10).frame(height: 26)
            .fixedSize()
            .background(Capsule().fill(pressed ? Theme.fill2 : Theme.fill))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    var body: some View {
        let acc = glance.shownAccount.flatMap { id in AppModel.shared.accounts.first { $0.id == id } }
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                if let acc {
                    ServiceTile(account: acc, icon: AppModel.shared.sessions[acc.id]?.icon, size: 20).glyph(0.5)
                    Text(acc.displayName).font(.system(size: 12.5, weight: .semibold)).lineLimit(1).layoutPriority(0)
                    Text(L.t("glance.official")).font(.system(size: 12)).foregroundStyle(Theme.text3).lineLimit(1).layoutPriority(0)
                }
                Spacer(minLength: 0)
                pill("clock", L.t("people.later"), pressed: { if case .later? = bubbles.kind { return true }; return false }()) { glance.later() }
                    .reportFrame(.glanceLater)
                pill("checkmark", L.t("people.done")) { glance.done() }
                Button { glance.expand() } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 14)).foregroundStyle(Theme.text2)
                        .frame(width: 28, height: 28).contentShape(Rectangle())
                }
                .buttonStyle(.plain).help(L.t("glance.expand")).accessibilityLabel(L.t("glance.expand"))
            }
            .padding(.leading, 14).padding(.trailing, 10).frame(height: 46)
            .overlay(alignment: .bottom) {
                ZStack(alignment: .bottom) {
                    Rectangle().fill(Theme.sep).frame(height: 0.5)
                    if let s = glance.session { ProgressLine(session: s) }
                }
            }
            // un compte fermé : la plaque réduite, jamais la page (sa vue web n'est pas prêtée)
            if let acc, lock.isLocked(acc.id) { LockPlate(accountID: acc.id, reduced: true).frame(maxWidth: .infinity, maxHeight: .infinity) }
            else { PageSlot().frame(maxWidth: .infinity, maxHeight: .infinity) }
            Text(L.t("glance.esc")).font(.system(size: 11)).foregroundStyle(Theme.text3).frame(maxWidth: .infinity).frame(height: 28)
                .overlay(alignment: .top) { Rectangle().fill(Theme.sep).frame(height: 0.5) }
        }
        .background(Theme.win)
        .overlay(alignment: .leading) { Rectangle().fill(Theme.sep).frame(width: 0.5) }
    }
}

// MARK: - Réglages : le champ de raccourci (O5)

/// Touches en capsules de 24 (`fill2`, rayon 6, 12/600). Un clic enregistre le prochain accord (au moins ⌘, ⌥ ou ⌃) ; Échap annule ;
/// retour arrière efface ; un accord refusé par le système fait trembler le champ, qui garde l'ancien.
struct ShortcutField: View {
    let slot: HotKeySlot
    @AppStorage private var stored: String
    @State private var recording = false
    @State private var shake: CGFloat = 0
    @State private var monitor: Any?

    init(slot: HotKeySlot = .glance) {
        self.slot = slot
        _stored = AppStorage(wrappedValue: slot.defaultStorage, slot.key)
    }

    private struct Shake: GeometryEffect {
        var amount: CGFloat
        var animatableData: CGFloat { get { amount } set { amount = newValue } }
        func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: 6 * sin(amount * .pi * 6), y: 0)) }
    }

    private func chip(_ s: String) -> some View {
        Text(s).font(.system(size: 12, weight: .semibold)).lineLimit(1)
            .padding(.horizontal, 7).frame(minWidth: 26).frame(height: 24)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.fill2))
    }

    var body: some View {
        HStack(spacing: 4) {
            if recording {
                Text(L.t("set.glance.type")).font(.system(size: 12, weight: .medium)).foregroundStyle(Color.accentColor)
                    .padding(.horizontal, 10).frame(height: 24)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.fill2))
                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Color.accentColor, lineWidth: 1))
            } else if let c = Chord.parse(stored) {
                ForEach(Array(c.symbols.enumerated()), id: \.offset) { _, s in chip(s) }
            } else {
                Text(L.t("set.glance.none")).font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.text2).padding(.horizontal, 10).frame(height: 24)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.fill))
            }
        }
        .modifier(Shake(amount: shake))
        .contentShape(Rectangle())
        .onTapGesture { recording ? stop() : start() }
        .onDisappear { stop() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L.t(slot == .glance ? "set.glance.title" : "pv.curtain.key"))
        .accessibilityValue(Chord.parse(stored)?.symbols.joined(separator: " ") ?? L.t("set.glance.none"))
        .accessibilityAddTraits(.isButton)
    }

    private func start() {
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { e in
            MainActor.assumeIsolated { handle(e) ? nil : e }
        }
    }

    private func stop() {
        recording = false
        if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
    }

    /// Vrai si la touche est consommée.
    private func handle(_ e: NSEvent) -> Bool {
        guard recording else { return false }
        if e.keyCode == 53 { stop(); return true }                              // Échap : annule
        if e.keyCode == 51 || e.keyCode == 117 {                                // retour arrière : plus de raccourci
            HotKeyCenter.shared.set(nil, slot: slot)
            stop(); return true
        }
        let mods = Chord.carbon(e.modifierFlags.intersection(.deviceIndependentFlagsMask))
        guard mods & (cmdKey | optionKey | controlKey) != 0 else { return true }   // il faut au moins ⌘, ⌥ ou ⌃
        let c = Chord(code: Int(e.keyCode), mods: mods)
        if HotKeyCenter.shared.set(c, slot: slot) { stop() }
        else { withAnimation(.linear(duration: 0.4)) { shake += 1 } }                // déjà pris : le champ tremble et garde l'ancien
        return true
    }
}

// MARK: - Essais (`--glance`, `--capture-glance`, `--glance-cycle`, `--glance-act`, `--glance-hit`)

extension Glance {
    /// Ouvre le coup d'œil sur la liste fictive des maquettes, sans activer l'appli : `open` (O2), `calm` (O3), `wide` (O4).
    func demoOpen(_ state: String) {
        let store = PeopleStore.shared
        if state == "wide", let lea = store.people.first(where: { $0.displayName == "Léa Martin" }) {
            open(person: lea.id, demoMode: true)
        } else {
            open(demoMode: true)
        }
    }

    /// Rejoue des gestes sans souris : `later` (ouvre la bulle), `later1h`, `done`, `expand`, `calm`, `digest`, `esc`, `pick_<nom>`, `click_X_Y`, `bubble_X_Y`
    /// (repère du panneau ou de la bulle, depuis le coin haut gauche), `dump`.
    /// Essai `--columns-act glance:<clé>` : la vue web d'une colonne est prêtée à un emplacement hors fenêtre (la colonne montre « Ouvert dans le coup d'œil »),
    /// puis rendue à sa place. Avec `hold`, elle reste prêtée (état `glance`).
    func demoLend(_ id: UUID, hold: Bool = false) {
        guard let wv = AppModel.shared.sessions[id]?.webView else { return }
        let holder = GlanceSlot(frame: NSRect(x: 0, y: 0, width: 440, height: 600))
        holder.attach(wv)
        lent.insert(id)
        if hold { demoHolder = holder; return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self else { return }
            print("glance : prêtée, page \(wv.superview === holder), colonne \(WebHostView.current?.columnView(for: id)?.web === wv)")
            self.lent.remove(id)
            holder.attached?.removeFromSuperview()
            WebHostView.current?.home(id, wv)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                let cv = WebHostView.current?.columnView(for: id)
                print("glance : rendue, dans sa colonne \(wv.superview === cv && cv != nil), cadre \(Int(wv.frame.width))×\(Int(wv.frame.height)), cachée \(wv.isHidden)")
                fflush(stdout)
            }
        }
    }
    func demoAct(_ name: String) {
        if name == "quit" { fflush(stdout); NSApp.terminate(nil); return }
        guard let p = panel else { print("glance : panneau fermé (\(name))"); fflush(stdout); return }
        let store = PeopleStore.shared
        switch name {
        case "later": later()
        case "later1h": if let id = shownID { store.later(id, until: PeopleClock.now.addingTimeInterval(3600)) }
        case "done": done()
        case "expand": expand()
        case "calm": showCalm()
        case "digest": if let d = store.liveDigest { openDigest(d.id) }
        case "esc": close()
        case "dump": break
        default:
            if name.hasPrefix("pick_"), let person = store.people.first(where: { $0.displayName == String(name.dropFirst(5)) }) { show(person) }
            let parts = name.split(separator: "_").map(String.init)
            if parts.count == 3, parts[0] == "click", let x = Double(parts[1]), let y = Double(parts[2]) { click(p, x: x, y: y) }
            if parts.count == 3, parts[0] == "bubble", let x = Double(parts[1]), let y = Double(parts[2]), let b = FeedBubbles.shared.childPanel { click(b, x: x, y: y) }
        }
        let wv = pageView
        print("glance : \(name) → personne \(shownID.flatMap { store.person($0)?.displayName } ?? "aucune"), compte \(shownAccount.flatMap { id in AppModel.shared.accounts.first { $0.id == id }?.key } ?? "-"), large \(pageWide.map { "\(Int($0))" } ?? "non"), prêtées \(lent.count), page \(wv.map { "\(Int($0.frame.width))×\(Int($0.frame.height))" } ?? "-"), bulle \(FeedBubbles.shared.kind != nil)")
        fflush(stdout)
    }

    /// Un clic de souris rejoué par le chemin des vrais événements ; le relâchement vient 80 ms après l'appui, comme avec la main.
    private func click(_ w: NSWindow, x: Double, y: Double) {
        let pt = NSPoint(x: x, y: w.frame.height - y)
        func send(_ type: NSEvent.EventType) {
            if let e = NSEvent.mouseEvent(with: type, location: pt, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { NSApp.sendEvent(e) }
        }
        send(.leftMouseDown)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { send(.leftMouseUp) }
    }

    /// `--glance-hit "x,y;x,y"` : quelle vue reçoit le clic à ces points (depuis le coin haut gauche du panneau).
    func printHit(_ spec: String) {
        guard let p = panel, let root = p.contentView?.superview else { print("glance-hit : pas de panneau"); return }
        print("glance-hit : panneau \(Int(p.frame.width))×\(Int(p.frame.height))")
        for part in spec.split(separator: ";") {
            let xy = part.split(separator: ",").compactMap { Double($0) }
            guard xy.count == 2 else { continue }
            var chain: [String] = []
            var v = root.hitTest(NSPoint(x: xy[0], y: p.frame.height - xy[1]))
            while let c = v, chain.count < 5 { chain.append(String(describing: type(of: c)).replacingOccurrences(of: "SwiftUI.", with: "")); v = c.superview }
            print("hit \(part) : \(chain.joined(separator: " < "))")
        }
        fflush(stdout)
    }

    /// `--capture-glance fichier.png` : image du panneau seul (et de ses fenêtres filles), la page ajoutée par son propre instantané.
    func capture(to path: String, then done: @escaping () -> Void) {
        guard let p = panel, let cg = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(p.windowNumber), [.boundsIgnoreFraming, .bestResolution]) else { print("capture-glance : pas de panneau"); done(); return }
        let base = NSImage(cgImage: cg, size: p.frame.size)
        func write(_ img: NSImage) {
            if let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) { try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path)) }
            done()
        }
        func compose(web: NSImage?, in wv: WKWebView?) {
            let out = NSImage(size: p.frame.size, flipped: false) { rect in
                base.draw(in: rect)
                if let web, let wv { web.draw(in: wv.convert(wv.bounds, to: nil)) }
                for c in p.childWindows ?? [] {
                    guard let cc = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(c.windowNumber), [.boundsIgnoreFraming, .bestResolution]) else { continue }
                    NSImage(cgImage: cc, size: c.frame.size).draw(in: NSRect(x: c.frame.minX - p.frame.minX, y: c.frame.minY - p.frame.minY, width: c.frame.width, height: c.frame.height))
                }
                return true
            }
            write(out)
        }
        if let wv = pageView, wv.window === p { wv.takeSnapshot(with: nil) { snap, _ in compose(web: snap, in: wv) } } else { compose(web: nil, in: nil) }
    }

    /// `--glance-cycle N` : ouvre puis ferme le coup d'œil N fois ; la vue web doit revenir dans la fenêtre, à la bonne taille, sans que la page
    /// ait été rechargée (même adresse, même historique, même marque dans la page).
    func demoCycle(_ n: Int, then done: @escaping () -> Void) {
        let model = AppModel.shared
        guard let ms = model.accounts.first(where: { $0.key == "ms" }) else { done(); return }
        model.select(ms.id)
        guard let wv = model.sessions[ms.id]?.webView else { print("cycle : pas de vue web"); done(); return }
        wv.evaluateJavaScript("window.__marque = 'intacte'; location.href") { url, _ in
            MainActor.assumeIsolated {
                let url0 = (url as? String) ?? "", back0 = wv.backForwardList.backList.count
                let size0 = wv.frame.size, parent0 = wv.superview
                print("cycle : départ — adresse \(url0.prefix(40)), historique \(back0), taille \(Int(size0.width))×\(Int(size0.height))")
                var bad = 0
                @MainActor func step(_ i: Int) {
                    guard i <= n else { print(bad == 0 ? "cycle : \(n) tours, aucune perte (page, taille, parent)" : "cycle : \(bad) écart(s) sur \(n) tours"); done(); return }
                    guard let personID = PeopleStore.shared.people.first(where: { $0.displayName == "Karim Benali" })?.id else { done(); return }
                    self.open(person: personID, demoMode: true)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        MainActor.assumeIsolated {
                            let inside = wv.window === self.panel && model.sessions[ms.id]?.webView === wv && self.lent.contains(ms.id)
                            self.close(animated: false)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                MainActor.assumeIsolated {
                                    wv.evaluateJavaScript("[window.__marque, location.href].join('|')") { r, _ in
                                        MainActor.assumeIsolated {
                                            let s = (r as? String) ?? ""
                                            if i == 1 { print("cycle : relu après le 1er tour → \(s.prefix(60))") }
                                            let sameFrame = abs(wv.frame.width - size0.width) < 1 && abs(wv.frame.height - size0.height) < 1
                                            let ok = inside && s.hasPrefix("intacte|") && wv.superview === parent0 && sameFrame && wv.backForwardList.backList.count == back0 && !self.lent.contains(ms.id)
                                            if !ok { bad += 1 }
                                            if i <= 3 || i == n || !ok {
                                                print("cycle \(i) : prêtée \(inside), marque \(s.hasPrefix("intacte|")), parent \(wv.superview === parent0), taille \(Int(wv.frame.width))×\(Int(wv.frame.height)) (départ \(Int(size0.width))×\(Int(size0.height))), historique \(wv.backForwardList.backList.count) → \(ok ? "OK" : "ÉCART")")
                                            }
                                            step(i + 1)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                step(1)
            }
        }
    }
}
