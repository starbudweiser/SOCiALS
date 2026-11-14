// SOCiALS — visite guidée (1.9.0) : huit étapes, un voile qui découpe l'élément présenté, une bulle, des cartes centrées.
// Maquettes T1 à T4 (`maquettes/refonte/Visite*.dc.html`) : elles font loi. Les vues WebKit passent devant tout SwiftUI : le voile
// est donc une fenêtre fille de la fenêtre principale (`TourPanel`), comme les bulles du fil. La visite ne touche à aucune donnée :
// elle change la vue et le compte affiché, puis remet tout comme avant (`Baseline`).
import AppKit
import SwiftUI

// MARK: - Préférences

enum TourPrefs {
    private static let key = "tourOffered"
    /// En démonstration, rien n'est écrit sur le disque : le réglage reste en mémoire.
    nonisolated(unsafe) private static var memory = false
    /// La visite a déjà été proposée (ou l'appli avait déjà des comptes à sa première version avec visite) : elle ne l'est plus d'office.
    static var offered: Bool {
        get { DemoMode.enabled ? memory : UserDefaults.standard.bool(forKey: key) }
        set { if DemoMode.enabled { memory = newValue } else { UserDefaults.standard.set(newValue, forKey: key) } }
    }
}

// MARK: - Le guide de l'utilisateur (PDF livré dans l'appli)

enum TourGuide {
    /// Le français quand l'appli est en français, l'anglais sinon (espagnol et italien compris).
    static var fileName: String { L.lang == "fr" ? "SOCiALS_Guide_utilisateur_FR.pdf" : "SOCiALS_User_Guide_EN.pdf" }
    static var url: URL? {
        guard let u = Bundle.main.resourceURL?.appendingPathComponent("Guide/\(fileName)"), FileManager.default.fileExists(atPath: u.path) else { return nil }
        return u
    }
    /// Sur un clic seulement. En essai, le chemin choisi est écrit sans ouvrir le PDF.
    @MainActor static func open() {
        guard let u = url else { print("tour · guide introuvable : \(fileName)"); fflush(stdout); return }
        if DemoMode.enabled { print("tour · guide choisi : \(u.path)"); fflush(stdout); return }
        NSWorkspace.shared.open(u)
    }
}

// MARK: - Textes

enum TourText {
    static func title(_ n: Int) -> String { L.t("tour.s\(n).title") }
    @MainActor static func text(_ n: Int) -> String {
        switch n {
        case 6: return L.t("tour.s6.text", chord(.glance))
        case 7: return L.t("tour.s7.text", chord(.curtain))
        default: return L.t("tour.s\(n).text")
        }
    }
    /// Le raccourci réglé (⌥⌘Espace et ⌥⌘R par défaut).
    @MainActor private static func chord(_ slot: HotKeySlot) -> String {
        (Chord.current(slot) ?? Chord.parse(slot.defaultStorage))?.symbols.joined() ?? ""
    }
    /// Les chapitres de la carte d'accueil : (symbole, titre).
    static let chapters: [(String, String)] = [
        ("person.2", "tour.s2.title"), ("clock", "tour.s3.title"), ("list.bullet.rectangle", "tour.s4.title"), ("moon", "tour.s5.title"),
        ("eye", "tour.s6.title"), ("lock", "tour.s7.title"), ("rectangle.split.2x1", "tour.s8.title"), ("checkmark", "tour.go"),
    ]
}

// MARK: - Cible, bulle

/// Ce que montre la découpe du voile.
enum TourTarget: Equatable {
    /// Rien à découper : carte centrée (étape sans élément, élément introuvable ou caché).
    case card
    /// Un élément de la fenêtre (repère de la fenêtre, depuis le coin haut gauche) et le rayon de la découpe (marge de 4 comprise).
    case spot(CGRect, radius: CGFloat)
    /// L'icône de la barre de menus (repère de l'écran) : la bulle est dans son propre petit panneau.
    case icon(CGRect)
}

enum TourArrowSide { case left, top, bottom }

/// Où la bulle se pose, et où est sa flèche (distance depuis le coin haut gauche de la bulle, le long du côté qui la porte).
struct TourPlacement: Equatable {
    var origin: CGPoint
    var size: CGSize
    var side: TourArrowSide
    var arrow: CGFloat
}

// MARK: - Le centre de la visite

@MainActor
final class TourCenter: ObservableObject {
    static let shared = TourCenter()
    static let steps = 8
    static let endStep = 9

    /// 1 : l'accueil, 2 à 8 : les étapes, 9 : la fin. `nil` : pas de visite.
    @Published private(set) var step: Int?
    @Published private(set) var target: TourTarget = .card
    @Published private(set) var bubble: TourPlacement?
    /// Faux le temps que la vue (et la mise en page) suive le changement d'étape.
    @Published private(set) var ready = true
    /// Le rayon des coins de la fenêtre, pour que le voile ne dépasse pas.
    @Published private(set) var corner: CGFloat = 16
    /// Cadres des boutons (repère de leur panneau), pour les essais `--hittest` et `--tour-act click:…`.
    var hits: [String: CGRect] = [:]
    var localHits: [String: CGRect] = [:]
    var active: Bool { step != nil }

    /// L'état à rendre à la fin ou à Passer.
    private struct Baseline {
        var view: PeopleView
        var selected: UUID?
        var person: UUID?
        var digest: UUID?
        var lastService: UUID?
    }
    private var baseline: Baseline?
    private var window: NSWindow?
    private var panel: TourPanel?
    private var iconPanel: TourIconPanel?
    private var timer: Timer?
    private var monitor: Any?
    private var observers: [NSObjectProtocol] = []
    private var bubbleSize = CGSize.zero
    private var generation = 0
    private var offerPending = false
    private var silent: Bool { CommandLine.arguments.contains("--silent") }

    // MARK: déclenchement

    /// Les essais ne proposent rien d'office, sauf `--tour-offer`.
    private var offerAllowed: Bool { !DemoMode.enabled || DemoMode.tourOffer != nil }

    /// Au lancement : un compte existe déjà, la visite n'a jamais été proposée → on la marque comme vue sans rien proposer
    /// (les utilisateurs actuels la trouvent dans le menu Aide).
    func launchCheck() {
        guard offerAllowed, !TourPrefs.offered, !AppModel.shared.accounts.isEmpty else { return }
        TourPrefs.offered = true
        if DemoMode.enabled { print("tour-offer · base existante (\(AppModel.shared.accounts.count) comptes) : visite non proposée, marquée vue"); fflush(stdout) }
    }

    /// Le premier compte vient d'être ajouté : l'accueil est proposé une fois, 1,5 s plus tard, quand rien d'autre n'est ouvert.
    func firstAccountAdded() {
        guard offerAllowed, !TourPrefs.offered, !offerPending else { return }
        offerPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.offerWhenIdle(attempt: 0) }
    }

    /// Jamais par-dessus la feuille d'ajout, la palette ⌘K, le coup d'œil ou le rideau : on attend qu'ils se ferment.
    private func offerWhenIdle(attempt: Int) {
        guard !TourPrefs.offered, !AppModel.shared.accounts.isEmpty else { offerPending = false; return }
        let m = AppModel.shared
        let busy = m.showAdd || m.showQuick || Glance.shared.isOpen || CurtainCenter.shared.drawn || FeedBubbles.shared.kind != nil || active || !m.mainWindowVisible
        if busy {
            if attempt < 600 { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.offerWhenIdle(attempt: attempt + 1) } }
            else { offerPending = false }
            return
        }
        offerPending = false
        TourPrefs.offered = true
        start()
    }

    /// Aide › Visite guidée de SOCiALS (ou le menu de l'icône) : ouvre la fenêtre principale si besoin.
    func startFromMenu() {
        guard !active else { return }
        Presence.shared.showMain()
        startWhenReady(attempt: 0)
    }

    private func startWhenReady(attempt: Int) {
        if let w = Presence.shared.mainWindow, w.isVisible, !w.isMiniaturized { start(); return }
        if attempt < 12 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in self?.startWhenReady(attempt: attempt + 1) } }
    }

    /// Ouvre la visite à l'étape `first` (1 : l'accueil). Sans compte, ou sous le rideau, elle ne s'ouvre pas.
    func start(at first: Int = 1) {
        let m = AppModel.shared
        guard !active, let w = Presence.shared.mainWindow, w.isVisible, !w.isMiniaturized, !m.accounts.isEmpty, !CurtainCenter.shared.drawn else { return }
        // la visite passe devant ce qui était ouvert par-dessus la fenêtre
        if m.showAdd { m.showAdd = false }
        if m.showQuick { m.showQuick = false }
        FeedBubbles.shared.dismiss(animated: false)
        Glance.shared.close(animated: false)
        baseline = Baseline(view: m.sidebarView, selected: m.selectedID, person: m.currentPersonID, digest: m.selectedDigestID, lastService: m.lastServiceID)
        window = w
        corner = Self.cornerRadius(of: w)
        target = .card
        bubble = nil
        ready = false
        step = first
        panel = TourPanel(window: w, tour: self, silent: silent)
        watch(w)
        go(first, animated: false)
    }

    // MARK: navigation

    func next() {
        guard let s = step else { return }
        if s >= Self.endStep { finish() } else { go(s + 1) }
    }
    func back() {
        guard let s = step, s > 1 else { return }
        go(s - 1)
    }
    /// Passer, Échap, « Plus tard » de l'accueil.
    func skip() { end() }
    /// « Terminer » de la dernière carte.
    func finish() { end() }

    /// Aide › Guide de l'utilisateur et « Ouvrir le guide » : ouvre le PDF, puis termine la visite.
    func openGuideAndFinish() { TourGuide.open(); end() }

    private func go(_ n: Int, animated: Bool = true) {
        generation += 1
        let g = generation
        ready = false
        step = n
        bubble = nil
        bubbleSize = .zero
        let changed = prepare(n)
        DispatchQueue.main.asyncAfter(deadline: .now() + (changed ? 0.42 : 0.04)) { [weak self] in
            guard let self, self.generation == g, self.step == n else { return }
            self.settle()
        }
    }

    private func settle() {
        guard let n = step else { return }
        let t = computeTarget(n)
        if case .icon(let r) = t { showIcon(r, step: n) } else { closeIcon() }
        withAnimation(animationFor(t)) { target = t }
        ready = true
    }

    private func animationFor(_ t: TourTarget) -> Animation? { M.spring }

    // MARK: ce que la visite prépare (et remet)

    /// Prépare la vue de l'étape ; vrai si la mise en page doit suivre avant de relever les cadres.
    private func prepare(_ n: Int) -> Bool {
        let m = AppModel.shared
        guard let b = baseline else { return false }
        var changed = false
        if n == 4, !ColumnsCenter.shared.on, let a = m.ordered.first(where: { $0.feed == .timed }) {
            if m.selectedID != a.id { m.select(a.id); changed = true }          // un réseau minuté : la capsule Messages | Fil apparaît
        } else if m.selectedID != b.selected || m.currentPersonID != b.person || m.selectedDigestID != b.digest {
            restoreSelection()
            changed = true
        }
        if (2 ... 8).contains(n), !m.accounts.isEmpty, m.sidebarView != .people {
            withAnimation(M.spring) { m.sidebarView = .people }
            changed = true
        }
        return changed
    }

    private func restoreSelection() {
        guard let b = baseline else { return }
        let m = AppModel.shared
        let moved = m.selectedID != b.selected
        m.selectedID = b.selected
        m.currentPersonID = b.person
        m.selectedDigestID = b.digest
        m.lastServiceID = b.lastService
        if moved {
            FeedCenter.shared.selectionChanged()
            LockCenter.shared.selectionChanged()
            m.selected?.wake()
            m.scheduleSave()
        }
    }

    private func restoreBaseline() {
        guard let b = baseline else { return }
        let m = AppModel.shared
        restoreSelection()
        if m.sidebarView != b.view { withAnimation(M.spring) { m.sidebarView = b.view } }
        baseline = nil
    }

    // MARK: l'élément de chaque étape

    private func valid(_ r: CGRect, in w: NSWindow) -> Bool {
        r.width > 1 && r.height > 1 && CGRect(origin: .zero, size: w.frame.size).insetBy(dx: -1, dy: -1).contains(r)
    }

    private func computeTarget(_ n: Int) -> TourTarget {
        guard let w = window else { return .card }
        let m = AppModel.shared, fa = FeedAnchors.shared, cols = ColumnsCenter.shared
        func capsule(_ r: CGRect) -> TourTarget { valid(r, in: w) ? .spot(r, radius: r.height / 2 + 4) : .card }
        switch n {
        case 2:
            // la liste de la barre latérale, du segment Personnes | Services jusqu'au-dessus de la bande des services (le rail : sa liste)
            guard !m.sidebarHidden, m.sidebarView == .people, !m.accounts.isEmpty else { return .card }
            var r = fa.peopleList
            if !m.isRail { r = CGRect(x: r.minX + 8, y: r.minY + 12, width: r.width - 16, height: r.height - 12 - 4) }
            return valid(r, in: w) ? .spot(r, radius: 14) : .card
        case 3:
            guard m.currentPerson != nil, !cols.on, !CurtainCenter.shared.drawn else { return .card }
            return capsule(fa.actions)
        case 4:
            guard !cols.on, let s = m.selected, s.account.feed == .timed else { return .card }
            return capsule(fa.capsule)
        case 6:
            guard let r = Self.iconRect() else { return .card }
            return .icon(r)
        case 8:
            guard !m.accounts.isEmpty, !CurtainCenter.shared.drawn else { return .card }
            return capsule(fa.present)
        default:
            return .card
        }
    }

    /// L'icône de la barre de menus, à l'écran (nil sans icône : présence Dock seul, essais silencieux sans `--status`).
    static func iconRect() -> CGRect? {
        guard let b = Presence.shared.statusButton, let w = b.window else { return nil }
        let r = w.convertToScreen(b.convert(b.bounds, to: nil))
        return r.width > 1 ? r : nil
    }

    // MARK: la bulle

    /// La vue a mesuré la bulle : on la pose.
    func bubbleMeasured(_ size: CGSize) {
        guard size.width > 1, size != bubbleSize else { return }
        bubbleSize = size
        placeBubble()
    }

    private func placeBubble() {
        guard let w = window, case .spot(let r, _) = target, bubbleSize.width > 1 else { bubble = nil; return }
        let p = Self.place(spot: r, size: bubbleSize, in: w.frame.size)
        withAnimation(M.spring) { bubble = p }
    }

    /// À droite de l'élément s'il y a la place (la liste), sinon dessous (la barre d'outils), sinon dessus ; toujours à 12 au moins des bords.
    static func place(spot r: CGRect, size s: CGSize, in win: CGSize) -> TourPlacement {
        let edge: CGFloat = 12
        func clampX(_ x: CGFloat) -> CGFloat { min(max(x, edge), max(edge, win.width - edge - s.width)) }
        func clampY(_ y: CGFloat) -> CGFloat { min(max(y, edge), max(edge, win.height - edge - s.height)) }
        // à droite d'un élément haut (la liste) : la flèche vise sa première ligne
        if r.height > 120, r.maxX + 22 + s.width + edge <= win.width {
            let y = clampY(r.minY + 24)
            return TourPlacement(origin: CGPoint(x: r.maxX + 22, y: y), size: s, side: .left, arrow: min(max(r.minY + 77 - y, 24), s.height - 24))
        }
        let x = clampX(r.midX - s.width / 2)
        let arrowX = min(max(r.midX - x, 24), s.width - 24)
        if r.maxY + 16 + s.height + edge <= win.height {
            return TourPlacement(origin: CGPoint(x: x, y: r.maxY + 16), size: s, side: .top, arrow: arrowX)
        }
        return TourPlacement(origin: CGPoint(x: x, y: clampY(r.minY - 16 - s.height)), size: s, side: .bottom, arrow: arrowX)
    }

    // MARK: icône de la barre de menus (étape 6)

    private func showIcon(_ r: CGRect, step n: Int) {
        closeIcon()
        iconPanel = TourIconPanel(tour: self, step: n, icon: r, silent: silent, parent: window)
    }
    private func closeIcon() { iconPanel?.close(); iconPanel = nil }

    /// Essais : l'image du petit panneau de l'étape 6.
    func captureIcon(to path: String) {
        if let p = iconPanel?.panel { print("tour · panneau d'icône : cadre \(p.frame) visible \(p.isVisible) n° \(p.windowNumber)") } else { print("tour · aucun panneau d'icône (étape \(step.map(String.init) ?? "—"))") }
        guard let img = iconPanel?.image(), let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { print("tour · pas de panneau d'icône à capturer"); return }
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }

    // MARK: veille de la fenêtre, clavier

    private static func cornerRadius(of w: NSWindow) -> CGFloat {
        if let r = w.contentView?.superview?.layer?.cornerRadius, r > 4 { return r }
        if #available(macOS 26.0, *) { return 26 }
        return 10
    }

    private func watch(_ w: NSWindow) {
        let nc = NotificationCenter.default
        for n in [NSWindow.didResizeNotification, NSWindow.didEnterFullScreenNotification, NSWindow.didExitFullScreenNotification] {
            observers.append(nc.addObserver(forName: n, object: w, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.windowChanged() }
            })
        }
        for n in [NSWindow.willCloseNotification, NSWindow.didMiniaturizeNotification] {
            observers.append(nc.addObserver(forName: n, object: w, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.end(animated: false) }
            })
        }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] e in
            MainActor.assumeIsolated { self?.key(e) ?? e }
        }
        // l'élément peut bouger (mise en page, listes qui changent) : le projecteur le suit ; le coup d'œil et le rideau ferment la visite
        timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.tick() } }
    }

    private func unwatch() {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers = []
        if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
        timer?.invalidate(); timer = nil
    }

    private func windowChanged() {
        panel?.reframe()
        guard step != nil, ready else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in self?.refreshTarget() }
    }

    private func tick() {
        guard active else { return }
        if CurtainCenter.shared.drawn || Glance.shared.isOpen { end(animated: false); return }
        guard let w = window, w.isVisible else { end(animated: false); return }
        if ready { refreshTarget() }
    }

    /// Relève de nouveau le cadre de l'élément de l'étape ; la découpe glisse si elle a bougé.
    private func refreshTarget() {
        guard let n = step, ready else { return }
        let t = computeTarget(n)
        guard t != target else { return }
        if case .icon(let r) = t { showIcon(r, step: n) } else if case .icon = target { closeIcon() }
        withAnimation(M.spring) { target = t }
        placeBubble()
    }

    /// → ou Entrée : Suivant ; ← : Précédent ; Échap : Passer. Pendant la visite, aucune autre touche n'atteint la page (⌘Q, ⌘H… restent possibles).
    func key(_ e: NSEvent) -> NSEvent? {
        guard active, let w = window, e.window === w || e.window === panel?.panel else { return e }
        if e.modifierFlags.contains(.command) { return e }
        switch e.keyCode {
        case 124, 36, 76: next()
        case 123: back()
        case 53: skip()
        default: break
        }
        return nil
    }

    // MARK: fin

    /// Ferme la visite et remet la vue, le compte affiché et la personne ouverte comme avant.
    func end(animated: Bool = true) {
        guard step != nil else { return }
        let wasKey = panel?.panel.isKeyWindow ?? false
        unwatch()
        generation += 1
        step = nil
        ready = false
        target = .card
        bubble = nil
        closeIcon()
        panel?.close(animated: animated)
        panel = nil
        restoreBaseline()
        if wasKey { window?.makeKey() }
        window = nil
    }

    // MARK: essais

    var stateKey: String {
        let m = AppModel.shared
        return "vue \(m.sidebarView.rawValue) · compte \(accountName(m.selectedID)) · personne \(PeopleStore.shared.person(m.currentPersonID)?.displayName ?? "aucune")"
    }

    private func accountName(_ id: UUID?) -> String {
        AppModel.shared.accounts.first { $0.id == id }.map { $0.displayName + ($0.label.isEmpty ? "" : " · " + $0.label) } ?? "aucun"
    }

    private func rectS(_ r: CGRect) -> String { "[\(Int(r.minX.rounded())),\(Int(r.minY.rounded())) \(Int(r.width.rounded()))×\(Int(r.height.rounded()))]" }

    /// L'étape, le cadre de l'élément, la position de la bulle, la vue, le compte affiché et la personne ouverte.
    var stateLine: String {
        var cadre = "carte centrée"
        if case .spot(let r, _) = target { cadre = "cadre \(rectS(r))" }
        if case .icon(let r) = target { cadre = "icône (écran) \(rectS(r))" }
        let bulle = bubble.map { "bulle (\(Int($0.origin.x.rounded())),\(Int($0.origin.y.rounded())) \(Int($0.size.width.rounded()))×\(Int($0.size.height.rounded())) flèche \($0.side))" } ?? "sans bulle"
        var pied = ""
        if let b = bubble, let n = hits["next"], let k = hits["skip"] {
            let over = n.maxX - (b.origin.x + b.size.width - 15)
            pied = " · pied \(over > 0.5 ? "DÉBORDE de \(Int(over.rounded())) pt" : "tient (\(Int((-over).rounded())) pt de marge)") [Passer \(Int(k.width)), Suivant \(Int(n.width))]"
        }
        return "étape \(step.map(String.init) ?? "—") · \(cadre) · \(bulle)\(pied) · \(stateKey)"
    }

    /// Le milieu d'un bouton, dans le repère de la fenêtre depuis son coin haut gauche (essais `--hittest tour:<nom>`).
    func hitPoint(_ name: String) -> NSPoint? {
        guard let w = window else { return nil }
        switch name {
        case "veil": return NSPoint(x: w.frame.width * 0.5, y: w.frame.height - 40)
        case "hole": if case .spot(let r, _) = target { return NSPoint(x: r.midX, y: r.midY) } else { return nil }
        default:
            // un bouton de la bulle : sa position dans la bulle, plus celle de la bulle
            if case .spot = target, let b = bubble, let l = localHits[name] { return NSPoint(x: b.origin.x + l.midX, y: b.origin.y + l.midY) }
            return hits[name].map { NSPoint(x: $0.midX, y: $0.midY) }
        }
    }

    /// Rejoue un clic de souris sur le panneau de la visite par le chemin des vrais événements (`NSApp.sendEvent`).
    func simulateClick(at p: NSPoint, in win: NSWindow?) {
        guard let win else { return }
        let n = ProcessInfo.processInfo.systemUptime
        let pt = NSPoint(x: p.x, y: win.frame.height - p.y)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            if let e = NSEvent.mouseEvent(with: type, location: pt, modifierFlags: [], timestamp: n, windowNumber: win.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { NSApp.sendEvent(e) }
        }
    }

    /// `--hittest tour:<nom>` : envoie un clic à ce bouton (ou au voile, ou au trou de la découpe) et dit ce qui a changé.
    func probe(_ name: String) -> String {
        guard let p = hitPoint(name) else { return "tour:\(name) : introuvable (étape \(step.map(String.init) ?? "—"))" }
        let before = (step, stateKey)
        simulateClick(at: p, in: panel?.panel)
        let after = (step, stateKey)
        let stepS = before.0 == after.0 ? "étape \(before.0.map(String.init) ?? "—") inchangée" : "étape \(before.0.map(String.init) ?? "—") → \(after.0.map(String.init) ?? "fin")"
        return "tour:\(name) → clic envoyé au panneau en \(Int(p.x)),\(Int(p.y)) : \(stepS), vue/compte/personne \(before.1 == after.1 ? "inchangés" : "CHANGÉS : \(after.1)")"
    }

    /// `--tour-act` : une action, puis (0,7 s plus tard, la mise en page a suivi) l'état.
    func demoAct(_ act: String) {
        switch act {
        case "start": start()
        case "next": next()
        case "back": back()
        case "skip": skip()
        case "finish": finish()
        case "esc":
            if let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window?.windowNumber ?? 0, context: nil, characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53) { _ = key(e) }
        case "open-guide": openGuideAndFinish()
        default:
            if act.hasPrefix("click:") { print("tour · \(probe(String(act.dropFirst(6))))") }
            else { print("tour · action inconnue : \(act)") }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            guard let self else { return }
            print("tour · \(act) → \(self.active ? self.stateLine : "visite fermée · \(self.stateKey)")"); fflush(stdout)
        }
    }

    /// Les actions l'une après l'autre (la suivante part 1 s après la précédente, quand son état est écrit), puis `done`.
    func demoRun(_ acts: [String], done: @escaping () -> Void) {
        guard let a = acts.first else { done(); return }
        demoAct(a)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in self?.demoRun(Array(acts.dropFirst()), done: done) }
    }

    /// `--tour-offer [existing]` : l'ajout du premier compte sur une base vide (ou le lancement sur une base qui a déjà des comptes).
    func demoOffer(_ mode: String) {
        let m = AppModel.shared
        func log(_ s: String) { print("tour-offer · \(s)"); fflush(stdout) }
        func menuStateAfterValidate() -> String {
            guard let it = NSApp.helpMenu?.items.first, let d = AppDelegate.shared else { return "menu introuvable" }
            return d.validateMenuItem(it) ? "actif" : "grisé"
        }
        if mode == "existing" {
            launchCheck()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                log("base existante : \(m.accounts.count) comptes, offered=\(TourPrefs.offered), visite ouverte : \(self.active ? "OUI" : "non")")
                m.add(def: Catalog.def("tg")!, label: "", url: nil, name: nil)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                log("après un ajout de plus : visite ouverte : \(self.active ? "OUI" : "non") · Aide › Visite guidée : \(menuStateAfterValidate())")
                NSApp.terminate(nil)
            }
            return
        }
        log("base vide : \(m.accounts.count) compte, offered=\(TourPrefs.offered) · Aide › Visite guidée : \(menuStateAfterValidate())")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            m.add(def: Catalog.def("wa")!, label: "", url: nil, name: nil)
            log("premier compte ajouté : \(m.accounts.count) compte · Aide › Visite guidée : \(menuStateAfterValidate())")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
            log("1,5 s après : visite ouverte : \(self.active ? "OUI, étape \(self.step ?? 0)" : "non"), offered=\(TourPrefs.offered)")
            self.skip()
            if let a = m.accounts.first { m.remove(a.id) }
            log("compte retiré : \(m.accounts.count) compte")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) { m.add(def: Catalog.def("ms")!, label: "", url: nil, name: nil) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 8.0) {
            log("deuxième premier compte : visite ouverte : \(self.active ? "OUI (à tort)" : "non (une seule fois)"), offered=\(TourPrefs.offered)")
            NSApp.terminate(nil)
        }
    }
}

// MARK: - Les fenêtres de la visite

private final class TourNSPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private final class TourHost<V: View>: NSHostingView<V> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
}

/// Le voile : un `NSPanel` sans bord, transparent, fenêtre fille de la fenêtre principale, au cadre de la fenêtre (le contenu va jusqu'en haut :
/// le repère de `FeedAnchors` y tombe tel quel). Il suit les déplacements tout seul, les changements de taille par `reframe()`.
@MainActor
final class TourPanel {
    let panel: NSPanel
    private weak var window: NSWindow?

    init(window w: NSWindow, tour: TourCenter, silent: Bool) {
        let host = TourHost(rootView: TourOverlay(tour: tour))
        host.sizingOptions = []
        let p = TourNSPanel(contentRect: w.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.isMovable = false
        p.contentView = host
        host.frame = NSRect(origin: .zero, size: w.frame.size)
        w.addChildWindow(p, ordered: .above)
        if !silent { p.orderFront(nil) }
        panel = p
        window = w
    }

    func reframe() {
        guard let w = window, panel.frame != w.frame else { return }
        panel.setFrame(w.frame, display: true)
    }

    func close(animated: Bool) {
        let p = panel
        p.parent?.removeChildWindow(p)
        if animated {
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.15; p.animator().alphaValue = 0 }, completionHandler: { p.orderOut(nil) })
        } else { p.orderOut(nil) }
    }
}

/// L'étape 6 : la bulle est dans son propre petit panneau, sous l'icône de la barre de menus (flèche vers le haut) ; le voile de la fenêtre reste.
@MainActor
final class TourIconPanel {
    let panel: NSPanel
    /// Marges autour de la bulle, pour son ombre (0 18 50).
    static let margins = (top: CGFloat(14), side: CGFloat(60), bottom: CGFloat(80))

    init(tour: TourCenter, step: Int, icon r: CGRect, silent: Bool, parent: NSWindow?) {
        let screen = NSScreen.screens.first { $0.frame.intersects(r) } ?? NSScreen.main ?? NSScreen.screens[0]
        let f = screen.frame
        let width: CGFloat = 320
        let bx = min(max(r.midX - width / 2, f.minX + 8), f.maxX - width - 8)
        let arrow = min(max(r.midX - bx, 24), width - 24)
        let host = TourHost(rootView: TourIconBubble(tour: tour, step: step, arrow: arrow))
        let size = host.fittingSize
        // le haut de la bulle : 16 pt sous l'icône (la flèche la touche presque)
        let bubbleTop = r.minY - 16
        let origin = NSPoint(x: bx - Self.margins.side, y: bubbleTop + Self.margins.top - size.height)
        let p = TourNSPanel(contentRect: NSRect(origin: origin, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.isMovable = false
        p.level = silent ? (parent?.level ?? .normal) : .popUpMenu
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        p.contentView = host
        host.frame = NSRect(origin: .zero, size: size)
        if silent { p.orderBack(nil) } else { p.orderFront(nil) }
        panel = p
    }

    var frame: NSRect { panel.frame }

    func image() -> NSImage? {
        guard let cg = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(panel.windowNumber), [.boundsIgnoreFraming, .bestResolution]) else { return nil }
        return NSImage(cgImage: cg, size: panel.frame.size)
    }

    func close() { panel.orderOut(nil) }
}

// MARK: - Le voile

/// Le voile plein avec un trou arrondi (remplissage pair-impair) : la découpe glisse d'un élément à l'autre.
struct TourVeilShape: Shape {
    var hole: CGRect
    var radius: CGFloat
    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat>> {
        get { .init(.init(hole.minX, hole.minY), .init(.init(hole.width, hole.height), radius)) }
        set { hole = CGRect(x: newValue.first.first, y: newValue.first.second, width: newValue.second.first.first, height: newValue.second.first.second); radius = newValue.second.second }
    }
    func path(in rect: CGRect) -> Path {
        var p = Path(rect)
        if hole.width > 0.5, hole.height > 0.5 { p.addRoundedRect(in: hole, cornerSize: CGSize(width: radius, height: radius), style: .continuous) }
        return p
    }
}

extension View {
    /// Relève le cadre d'un bouton de la visite pour les essais : dans le repère de son panneau, et dans celui de sa bulle (le déplacement animé de la
    /// bulle n'est pas toujours relevé jusqu'au bout : le centre ajoute alors la position de la bulle au cadre relevé dans la bulle).
    func tourHit(_ name: String) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .named("tour")) } action: { TourCenter.shared.hits[name] = $0 }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("tourbox")) } action: { TourCenter.shared.localHits[name] = $0 }
    }
}

/// Le contenu du panneau de la visite : voile (noir à 55 % en sombre, 32 % en clair) avec sa découpe, puis la carte ou la bulle de l'étape.
struct TourOverlay: View {
    @ObservedObject var tour: TourCenter
    @Environment(\.colorScheme) private var scheme
    @State private var shown = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                veil(geo.size)
                if tour.ready, let step = tour.step {
                    stage(step).id(step).transition(.opacity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .contentShape(Rectangle())
            .onTapGesture { }          // le voile avale les clics : seuls les boutons de la bulle et de la carte réagissent
        }
        .coordinateSpace(name: "tour")
        .opacity(shown ? 1 : 0)
        .animation(.easeOut(duration: 0.18), value: tour.ready)
        .onAppear { withAnimation(.easeOut(duration: 0.2)) { shown = true } }
    }

    private func veil(_ size: CGSize) -> some View {
        var hole = CGRect(x: size.width / 2, y: size.height / 2, width: 0, height: 0)
        var radius: CGFloat = 0
        if case .spot(let r, let rad) = tour.target { hole = r.insetBy(dx: -4, dy: -4); radius = rad }
        let dark = scheme == .dark
        let accent = Color.accentColor
        return ZStack(alignment: .topLeading) {
            TourVeilShape(hole: hole, radius: radius)
                .fill(Color.black.opacity(dark ? 0.55 : 0.32), style: FillStyle(eoFill: true))
            if hole.width > 0.5 {
                // l'intérieur de la découpe avale aussi les clics (un voile presque invisible : une fenêtre transparente les laisserait passer)
                RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Color.black.opacity(0.02))
                    .frame(width: hole.width, height: hole.height).position(x: hole.midX, y: hole.midY)
                // filet d'accent de 2 px autour de l'élément, et halo
                RoundedRectangle(cornerRadius: radius + 2, style: .continuous).strokeBorder(accent, lineWidth: 2)
                    .frame(width: hole.width + 4, height: hole.height + 4)
                    .shadow(color: accent.opacity(dark ? 0.35 : 0.3), radius: 9)
                    .position(x: hole.midX, y: hole.midY)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: tour.corner, style: .continuous))
        .animation(M.spring, value: tour.target)
    }

    @ViewBuilder private func stage(_ step: Int) -> some View {
        switch step {
        case 1: TourWelcomeCard(tour: tour).frame(maxWidth: .infinity, maxHeight: .infinity)
        case TourCenter.endStep: TourEndCard(tour: tour).frame(maxWidth: .infinity, maxHeight: .infinity)
        default:
            switch tour.target {
            case .card: TourStepCard(tour: tour, step: step).frame(maxWidth: .infinity, maxHeight: .infinity)
            case .spot: TourPlacedBubble(tour: tour, step: step)
            case .icon: Color.clear
            }
        }
    }
}

// MARK: - La bulle

/// La bulle d'une étape posée à côté de l'élément : elle se mesure, puis le centre la place.
struct TourPlacedBubble: View {
    @ObservedObject var tour: TourCenter
    let step: Int

    var body: some View {
        let p = tour.bubble
        TourBubbleChrome(side: p?.side ?? .left, arrow: p?.arrow ?? 40) { TourBubbleContent(tour: tour, step: step) }
            .coordinateSpace(name: "tourbox")
            .fixedSize()
            .onGeometryChange(for: CGSize.self) { $0.size } action: { tour.bubbleMeasured($0) }
            .offset(x: p?.origin.x ?? 0, y: (p?.origin.y ?? 0) + (p == nil ? 6 : 0))          // un petit déplacement à l'apparition
            .opacity(p == nil ? 0 : 1)
            .animation(.easeOut(duration: 0.22), value: p == nil)
    }
}

/// La bulle de l'étape 6, dans son petit panneau sous l'icône de la barre de menus.
struct TourIconBubble: View {
    @ObservedObject var tour: TourCenter
    let step: Int
    let arrow: CGFloat

    var body: some View {
        TourBubbleChrome(side: .top, arrow: arrow) { TourBubbleContent(tour: tour, step: step) }
            .fixedSize()
            .padding(.init(top: TourIconPanel.margins.top, leading: TourIconPanel.margins.side, bottom: TourIconPanel.margins.bottom, trailing: TourIconPanel.margins.side))
            .coordinateSpace(name: "tour")
    }
}

/// Le fond de la bulle : fenêtre, filet de 0,5, rayon 16, ombre 0 18 50 à 35 %, flèche de 14 (un carré tourné de 45°).
struct TourBubbleChrome<Content: View>: View {
    var side: TourArrowSide
    var arrow: CGFloat
    @ViewBuilder var content: Content
    private static var reach: CGFloat { 7 * 2.0.squareRoot() }

    var body: some View {
        let r = Self.reach
        content
            .background { RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.win).shadow(color: .black.opacity(0.35), radius: 25, x: 0, y: 18) }
            .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.sep, lineWidth: 0.5).allowsHitTesting(false) }
            .overlay(alignment: side == .bottom ? .bottomLeading : .topLeading) {
                TourArrow(side: side)
                    .offset(x: side == .left ? -r : arrow - r, y: side == .left ? arrow - r : side == .top ? -r : r)
                    .allowsHitTesting(false)
            }
    }
}

private struct TourDiamond: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY)); p.addLine(to: CGPoint(x: rect.minX, y: rect.midY)); p.closeSubpath()
        return p
    }
}

/// Les deux arêtes extérieures du carré tourné (celles qui se rejoignent au sommet de la flèche).
private struct TourArrowEdges: Shape {
    var side: TourArrowSide
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let t = CGPoint(x: rect.midX, y: rect.minY), l = CGPoint(x: rect.minX, y: rect.midY), r = CGPoint(x: rect.maxX, y: rect.midY), b = CGPoint(x: rect.midX, y: rect.maxY)
        switch side {
        case .top: p.move(to: l); p.addLine(to: t); p.addLine(to: r)
        case .left: p.move(to: t); p.addLine(to: l); p.addLine(to: b)
        case .bottom: p.move(to: l); p.addLine(to: b); p.addLine(to: r)
        }
        return p
    }
}

struct TourArrow: View {
    var side: TourArrowSide
    var body: some View {
        let d = 14 * 2.0.squareRoot()          // la diagonale du carré de 14
        ZStack {
            TourDiamond().fill(Theme.win)
            TourArrowEdges(side: side).stroke(Theme.sep, style: StrokeStyle(lineWidth: 0.5, lineJoin: .miter))
        }
        .frame(width: d, height: d)
    }
}

/// « n sur 8 », le titre, le texte, puis le pied : les points, Passer, Précédent, Suivant.
struct TourBubbleContent: View {
    @ObservedObject var tour: TourCenter
    let step: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L.t("tour.of", step, TourCenter.steps)).font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.accentColor)
            Text(TourText.title(step)).font(.system(size: 15, weight: .bold)).tracking(-0.15)
            Text(TourText.text(step)).font(.system(size: 12.5)).foregroundStyle(Theme.text2).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            TourFooter(tour: tour, step: step).padding(.top, 8)
        }
        .padding(.init(top: 16, leading: 15, bottom: 14, trailing: 15))
        .frame(width: 320, alignment: .leading)
    }
}

/// Les huit points (6 × 6 ; l'étape en cours en trait de 16 × 6 d'accent ; les étapes passées en `text3` à 55 %).
struct TourDots: View {
    let current: Int
    var gap: CGFloat = 5
    var wide: CGFloat = 16
    var body: some View {
        HStack(spacing: gap) {
            ForEach(1 ... TourCenter.steps, id: \.self) { k in
                Capsule().fill(k == current ? Color.accentColor : k < current ? Theme.text3.opacity(0.55) : Theme.fill2)
                    .frame(width: k == current ? wide : 6, height: 6)
            }
        }
    }
}

/// Passer (lien), Précédent (capsule), Suivant (capsule d'accent) ; à la dernière étape, Suivant devient Terminer.
/// Les mesures sont resserrées d'un cran sur la maquette (points de 2,5 et d'un trait de 14, boutons de 10, marges de 15, Passer en 11,5) :
/// avec les mesures de la maquette, « Suivant » et « Terminer » dépassaient de la bulle de 320 en français.
struct TourFooter: View {
    @ObservedObject var tour: TourCenter
    let step: Int

    var body: some View {
        HStack(spacing: 5) {
            TourDots(current: step, gap: 2.5, wide: 14)
            Spacer(minLength: 3)
            Button(L.t("tour.skip")) { tour.skip() }
                .buttonStyle(.plain).font(.system(size: 11.5)).foregroundStyle(Theme.text2).lineLimit(1).fixedSize().tourHit("skip")
            Button(L.t("tour.back")) { tour.back() }
                .buttonStyle(BubbleButtonStyle(height: 28, hPad: 10)).lineLimit(1).fixedSize().tourHit("back")
            Button(L.t(step == TourCenter.steps ? "tour.finish" : "tour.next")) { tour.next() }
                .buttonStyle(BubbleButtonStyle(prominent: true, height: 28, hPad: 10)).lineLimit(1).fixedSize().tourHit("next")
        }
    }
}

// MARK: - Les cartes centrées

/// Fond d'une carte centrée : rayon 20, fenêtre, ombre 0 24 70 à 40 %.
private struct TourCardChrome<Content: View>: View {
    var width: CGFloat
    @ViewBuilder var content: Content
    var body: some View {
        content
            .frame(width: width)
            .background { RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.win).shadow(color: .black.opacity(0.4), radius: 35, x: 0, y: 24) }
            .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.sep, lineWidth: 0.5).allowsHitTesting(false) }
    }
}

/// L'icône de l'appli de l'accueil : 64, rayon 15, dégradé indigo et la bulle blanche.
private struct TourAppIcon: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 15, style: .continuous)
            .fill(LinearGradient(colors: [Color(hex: "#9a86ff"), Color(hex: "#4a38d4")], startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: 64, height: 64)
            .shadow(color: Color(hex: "#4a38d4").opacity(0.35), radius: 10, y: 8)
            .overlay { TourBubbleGlyph().fill(Color.white).frame(width: 34, height: 34) }
    }
}

private struct TourBubbleGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let k = rect.width / 20
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * k, y: rect.minY + y * k) }
        var path = Path()
        path.move(to: p(10, 3.2))
        path.addCurve(to: p(17.2, 9.3), control1: p(14.1, 3.2), control2: p(17.2, 5.9))
        path.addCurve(to: p(10, 15.4), control1: p(17.2, 12.7), control2: p(14.1, 15.4))
        path.addCurve(to: p(7.4, 15.0), control1: p(9.1, 15.4), control2: p(8.2, 15.3))
        path.addLine(to: p(3.6, 16.6))
        path.addLine(to: p(4.6, 13.4))
        path.addCurve(to: p(2.8, 9.3), control1: p(3.5, 12.3), control2: p(2.8, 10.9))
        path.addCurve(to: p(10, 3.2), control1: p(2.8, 5.9), control2: p(5.9, 3.2))
        path.closeSubpath()
        return path
    }
}

/// T1 : l'accueil. L'icône, « Bienvenue dans SOCiALS », le texte, les chapitres sur deux colonnes, Plus tard et Commencer la visite.
struct TourWelcomeCard: View {
    @ObservedObject var tour: TourCenter

    var body: some View {
        TourCardChrome(width: 460) {
            VStack(spacing: 0) {
                TourAppIcon()
                brandText(L.t("tour.welcome.title")).font(.system(size: 21, weight: .bold)).tracking(-0.4).padding(.top, 16)
                brandText(L.t("tour.welcome.text")).font(.system(size: 13)).foregroundStyle(Theme.text2).lineSpacing(3)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 360).padding(.top, 6)
                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 8) {
                    ForEach(0 ..< TourText.chapters.count / 2, id: \.self) { row in
                        GridRow {
                            ForEach(0 ..< 2, id: \.self) { col in
                                let c = TourText.chapters[row * 2 + col]
                                HStack(spacing: 8) {
                                    Image(systemName: c.0).font(.system(size: 13, weight: .medium)).foregroundStyle(Color.accentColor).frame(width: 15)
                                    Text(L.t(c.1)).font(.system(size: 12.5))
                                }
                            }
                        }
                    }
                }
                .padding(.top, 18).padding(.bottom, 4).frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 10) {
                    Button(L.t("tour.later")) { tour.skip() }.buttonStyle(BubbleButtonStyle(height: 32, hPad: 16)).tourHit("later")
                    Button(L.t("tour.start")) { tour.next() }.buttonStyle(BubbleButtonStyle(prominent: true, height: 32, hPad: 18)).tourHit("start")
                }
                .padding(.top, 20)
                Text(L.t("tour.note")).font(.system(size: 11)).foregroundStyle(Theme.text3).padding(.top, 14)
            }
            .padding(.init(top: 30, leading: 32, bottom: 24, trailing: 32))
        }
    }
}

/// T4 : la fin. Le rond d'accent à 12 % avec la coche, « Vous êtes prêt », Ouvrir le guide et Terminer.
struct TourEndCard: View {
    @ObservedObject var tour: TourCenter

    var body: some View {
        TourCardChrome(width: 420) {
            VStack(spacing: 0) {
                Circle().fill(Color.accentColor.opacity(0.14)).frame(width: 56, height: 56)
                    .overlay { Image(systemName: "checkmark").font(.system(size: 24, weight: .semibold)).foregroundStyle(Color.accentColor) }
                Text(L.t("tour.end.title")).font(.system(size: 20, weight: .bold)).tracking(-0.4).padding(.top, 14)
                Text(L.t("tour.end.text")).font(.system(size: 13)).foregroundStyle(Theme.text2).lineSpacing(3)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 330).padding(.top, 6)
                HStack(spacing: 10) {
                    Button(L.t("tour.guide.open")) { tour.openGuideAndFinish() }.buttonStyle(BubbleButtonStyle(height: 32, hPad: 16)).tourHit("guide")
                    Button(L.t("tour.finish")) { tour.finish() }.buttonStyle(BubbleButtonStyle(prominent: true, height: 32, hPad: 22)).tourHit("finish")
                }
                .padding(.top, 20)
            }
            .padding(.init(top: 30, leading: 32, bottom: 26, trailing: 32))
        }
    }
}

/// Une étape sans élément à montrer (étapes 5 et 7, élément caché ou introuvable) : même titre et même texte, en carte centrée.
/// Les étapes 5 et 7 ont leur bouton vers les réglages ; la visite reste sur son étape.
struct TourStepCard: View {
    @ObservedObject var tour: TourCenter
    let step: Int

    private var action: (title: String, tab: Int)? {
        switch step {
        case 5: return (L.t("tour.calm.action"), SettingsNav.calm)
        case 7: return (L.t("tour.privacy.action"), SettingsNav.privacy)
        default: return nil
        }
    }

    var body: some View {
        TourCardChrome(width: 440) {
            VStack(alignment: .leading, spacing: 6) {
                Text(L.t("tour.of", step, TourCenter.steps)).font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.accentColor)
                Text(TourText.title(step)).font(.system(size: 18, weight: .bold)).tracking(-0.2)
                Text(TourText.text(step)).font(.system(size: 13)).foregroundStyle(Theme.text2).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                if let a = action {
                    Button(a.title) { AppDelegate.shared?.showSettings(tab: a.tab) }
                        .buttonStyle(BubbleButtonStyle(height: 30, hPad: 14)).padding(.top, 8).tourHit("action")
                }
                TourFooter(tour: tour, step: step).padding(.top, 12)
            }
            .padding(.init(top: 24, leading: 26, bottom: 20, trailing: 26))
        }
    }
}
