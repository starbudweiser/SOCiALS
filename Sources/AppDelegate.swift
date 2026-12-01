// SOCiALS — cycle de vie, fenêtres, menus de l'appli, essais sans fenêtre au premier plan (`--silent`, `--capture`).
import AppKit
import Combine
import SwiftUI
import UserNotifications
import WebKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    static var shared: AppDelegate?
    var mainWindow: NSWindow?
    private var settingsWindow: NSWindow?
    private var serviceMenu = NSMenu()
    private var sidebarItem: NSMenuItem?
    private var curtainItem: NSMenuItem?
    private var columnsItem: NSMenuItem?
    private let args = CommandLine.arguments
    private var lightsBag = Set<AnyCancellable>()

    private func arg(_ name: String) -> String? {
        guard let i = args.firstIndex(of: name), args.indices.contains(i + 1) else { return nil }
        return args[i + 1]
    }
    private var silent: Bool { args.contains("--silent") }

    // MARK: lancement

    func applicationWillFinishLaunching(_ n: Notification) {
        AppDelegate.shared = self
        Prefs.register()
        UserDefaults.standard.register(defaults: ["autoUpdate": true])
        if let a = arg("--appearance") { NSApp.appearance = NSAppearance(named: a == "light" ? .aqua : .darkAqua) }
        if let l = arg("--lang") { UserDefaults.standard.set(l, forKey: "lang") }
        NSApp.setActivationPolicy(IconMode.current.showsDock ? .regular : .accessory)
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        if Bundle.main.bundleURL.pathExtension == "app" { UNUserNotificationCenter.current().delegate = NotifierDelegate.shared }
        buildMenus()
        if args.contains("--collapsed") { AppModel.shared.compact = true }
        if args.contains("--expanded") { AppModel.shared.compact = false }
        if args.contains("--hidden") { AppModel.shared.sidebarHidden = true }
        if args.contains("--shown") { AppModel.shared.sidebarHidden = false }
        AppModel.shared.load()
        TourCenter.shared.launchCheck()         // des comptes existent déjà : la visite guidée est marquée vue, sans rien proposer
        LockCenter.shared.start()               // inactivité, veille et verrouillage du Mac
        CurtainCenter.shared.start()            // un écran branché ou recopié tire le rideau
        watchLights()
        Presence.shared.openMain = { [weak self] in self?.openMainWindow() }
        Presence.shared.apply()

        let engine = UpdateEngine.shared
        engine.configure(repo: "SOCiALS", lang: { L.lang }, brandName: "SOCiALS")
        engine.autoInstall = { UserDefaults.standard.bool(forKey: "autoUpdate") }
        if !Browser.isDev { engine.start() }
        engine.installAppMenuItem()

        scheduleFeedDemo()
        scheduleCalm()
        schedulePeopleDemo()
        scheduleGlanceDemo()
        scheduleLockDemo()
        scheduleColumnsDemo()
        scheduleTourDemo()
        if !silent { HotKeyCenter.shared.apply() }             // les raccourcis globaux, coup d'œil et rideau (jamais pendant un essai silencieux)
        let wantsCapture = arg("--capture") != nil || arg("--capture-settings") != nil || arg("--capture-about") != nil || arg("--hittest") != nil
            || arg("--capture-glance") != nil || arg("--menu-icon-capture") != nil || arg("--capture-tour-bubble") != nil
        if wantsCapture { runCaptures() }
        else if silent, DemoMode.enabled, arg("--columns-act") != nil || args.contains("--dump-menus") || DemoMode.tourList || DemoMode.tourOffer != nil { openMainWindow() }          // essais du côte à côte : la fenêtre, derrière les autres
        else if !silent && !launchedAsLoginItem { openMainWindow() }
    }

    /// Essais du coup d'œil (avec `SOCIALS_DEMO=1`) : `--glance open|calm|wide` l'ouvre sur la liste fictive des maquettes O2 à O4 (sans activer l'appli),
    /// `--glance-act nom@secondes,…` rejoue des gestes, `--glance-cycle N` l'ouvre et le ferme N fois, `--glance-hit "x,y;x,y"` dit quelle vue reçoit le clic.
    private func scheduleGlanceDemo() {
        guard DemoMode.enabled, let st = DemoMode.glanceState, arg("--menu-icon-capture") == nil else { return }
        let g = Glance.shared
        if let n = arg("--glance-cycle").flatMap({ Int($0) }) {
            openMainWindow()
            if let ms = AppModel.shared.accounts.first(where: { $0.key == "ms" }) { AppModel.shared.select(ms.id) }          // la page se charge avant le premier tour
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { g.demoCycle(n) { NSApp.terminate(nil) } }
            return
        }
        // la fenêtre principale (cachée derrière) montre Messenger : sa plaque « Ouvert dans le coup d'œil » se voit avec `--capture`
        if arg("--capture") != nil, let ms = AppModel.shared.accounts.first(where: { $0.key == "ms" }) { openMainWindow(); AppModel.shared.select(ms.id) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { g.demoOpen(st) }
        for act in (arg("--glance-act") ?? "").split(separator: ",") {
            let p = act.split(separator: "@"), t = p.count == 2 ? Double(p[1]) ?? 1 : 1
            DispatchQueue.main.asyncAfter(deadline: .now() + t) { g.demoAct(String(p[0])) }
        }
        if let spec = arg("--glance-hit") { DispatchQueue.main.asyncAfter(deadline: .now() + (Double(arg("--wait") ?? "") ?? 3.5)) { g.printHit(spec); if !self.args.contains("--glance-act") { NSApp.terminate(nil) } } }
    }

    /// Essais du verrou et du rideau (avec `SOCIALS_DEMO=1`) : `--lock locked|names|open|glance` et `--curtain window|glance` posent un écran sur la liste fictive des
    /// maquettes V1 à V5 ; `--lock-act nom@secondes,…` rejoue des gestes (unlock, idle, sleep, toggle-off, curtain, screen…) et écrit l'état après chacun ;
    /// `--lock-auth ok|fail` simule la réponse de Touch ID (jamais de feuille système, qui prendrait le focus).
    private func scheduleLockDemo() {
        guard DemoMode.enabled, DemoMode.lockList else { return }
        let lock = LockCenter.shared, curtain = CurtainCenter.shared
        let st = DemoMode.lockState ?? "", cs = DemoMode.curtainState ?? ""
        if st == "names" { lock.hideNames = true }
        if st == "open" { lock.demoOpenAll() }
        if cs == "window" || cs == "glance" { DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { curtain.draw() } }
        if st == "glance" || cs == "glance", arg("--menu-icon-capture") == nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                let nora = PeopleStore.shared.people.first { $0.displayName == "Nora Blanc" }
                Glance.shared.open(person: cs == "glance" ? nil : nora?.id, demoMode: true)
            }
        }
        for act in (arg("--lock-act") ?? "").split(separator: ",") {
            let p = act.split(separator: "@"), t = p.count == 2 ? Double(p[1]) ?? 1 : 1
            DispatchQueue.main.asyncAfter(deadline: .now() + t) { lock.demoAct(String(p[0])) }
        }
        // quelle vue reçoit le clic dans le panneau du coup d'œil (plaque réduite, panneau du rideau)
        if let spec = arg("--glance-hit"), st == "glance" || cs == "glance" {
            DispatchQueue.main.asyncAfter(deadline: .now() + (Double(arg("--wait") ?? "") ?? 3.5)) { Glance.shared.printHit(spec); if !self.args.contains("--lock-act") { NSApp.terminate(nil) } }
        }
    }

    /// Essais du côte à côte (avec `SOCIALS_DEMO=1`) : `--columns four|drop|insert|passing|narrow|locked|curtain|glance` pose un écran de D1 à D5 (avec `--size`),
    /// `--columns-act enter,add:tg@1,move:tg@0,remove:ig,person:Julien,keep,key:5,done,esc,max:3,save:Test,apply:Test,scroll:-200,glance:ms,relaunch,exit`
    /// joue une suite d'actions (1,3 s entre deux) et écrit l'état après chacune, `--dump-menus` écrit les trois menus de D7.
    private func scheduleColumnsDemo() {
        guard DemoMode.enabled, let st = DemoMode.columnsState else { return }
        let m = AppModel.shared, c = ColumnsCenter.shared
        func id(_ k: String) -> UUID? { m.accounts.first { $0.key == k }?.id }
        // le glisser des maquettes D2 et D3 : la zone de dépôt est posée sans souris (le minuteur qui la cacherait est suspendu)
        if st == "drop" || st == "insert" {
            ColumnDropView.holdForDemo = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                guard let ms = id("ms"), let sl = id("sl") else { return }
                if st == "drop" { c.dragging = ms }
                else { c.dragging = sl; DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { WebHostView.current?.dropPreview(index: 1, id: sl) } }
            }
        }
        if st == "locked", let wa = id("tg") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { m.update(wa) { $0.protected = true }; LockCenter.shared.lock(wa) }
        }
        if st == "curtain" { DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { CurtainCenter.shared.draw() } }
        if st == "glance", let ms = id("ms") { DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { Glance.shared.demoLend(ms, hold: true) } }
        let acts = (arg("--columns-act") ?? "").split(separator: ",").map(String.init)
        for (i, act) in acts.enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + 2.0 + Double(i) * 1.5) { c.demoAct(act) } }
        if !acts.isEmpty, arg("--capture") == nil, arg("--hittest") == nil, arg("--capture-settings") == nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5 + Double(acts.count) * 1.5) { print("colonnes · fin : \(c.stateLine)"); fflush(stdout); NSApp.terminate(nil) }
        }
        if args.contains("--dump-menus") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [self] in
                let view = NSApp.mainMenu?.items.first { $0.submenu?.title == L.t("menu.view") }?.submenu
                view?.update()
                print("menu Présentation : " + (view.map { ColumnsMenus.describe($0) } ?? "introuvable"))
                if let col = c.columns.dropFirst().first { print("menu ⋯ d'une colonne (\(c.account(col)?.displayName ?? "")) : " + ColumnsMenus.describe(ColumnsMenus.columnMenu(col))) }
                print("menu des dispositions (\(c.layoutName)) : " + ColumnsMenus.describe(ColumnsMenus.layoutMenu()))
                print("menu du « + » : " + ColumnsMenus.describe(ColumnsMenus.addMenu()))
                if let help = NSApp.helpMenu { help.update(); print("menu Aide (\(help.title)) : " + ColumnsMenus.describe(help) + " · helpMenu déclaré : " + (NSApp.mainMenu?.items.last?.submenu === help ? "oui, dernier menu" : "oui")) } else { print("menu Aide : introuvable") }
                fflush(stdout)
                NSApp.terminate(nil)
            }
        }
    }

    /// Essais de la visite guidée (avec `SOCIALS_DEMO=1`, jamais au premier plan) : `--tour <n>` l'ouvre à l'étape n (1 à 9) sur la liste fictive des maquettes T1 à T4
    /// (avec `--capture`, l'image contient le panneau de la visite ; `--capture-tour-bubble` écrit celle du petit panneau de l'étape 6, avec `--status`),
    /// `--tour-act start,next,back,skip,esc,finish,open-guide,click:<bouton>` rejoue des gestes (1,5 s entre deux) et écrit l'état après chacun,
    /// `--tour-offer [existing]` simule l'ajout du premier compte sur une base vide, `--hittest "tour:next;tour:veil;tour:hole"` envoie un clic au panneau.
    private func scheduleTourDemo() {
        guard DemoMode.enabled else { return }
        let t = TourCenter.shared
        if let mode = DemoMode.tourOffer { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { t.demoOffer(mode) }; return }
        let acts = DemoMode.tourAct
        let quiet = arg("--capture") == nil && arg("--hittest") == nil && arg("--capture-settings") == nil
        if let n = DemoMode.tourStep {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { t.start(at: n) }
            if acts.isEmpty, quiet {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) { print("tour · \(t.stateLine)"); fflush(stdout); NSApp.terminate(nil) }
            }
        }
        if !acts.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                t.demoRun(acts) {
                    guard quiet else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { print("tour · fin : \(t.active ? t.stateLine : t.stateKey)"); fflush(stdout); NSApp.terminate(nil) }
                }
            }
        }
    }

    /// Essais du fil d'actualité (avec `SOCIALS_DEMO=1`) : `--feed <état>` pose un écran, `--feed-act nom@secondes,…` rejoue des clics.
    private func scheduleFeedDemo() {
        guard DemoMode.enabled || FeedRules.testBase != nil else { return }
        if DemoMode.enabled, let st = DemoMode.feedState { DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { FeedCenter.shared.applyDemo(st) } }
        for act in (arg("--feed-act") ?? "").split(separator: ",") {
            let p = act.split(separator: "@"), t = p.count == 2 ? Double(p[1]) ?? 1 : 1
            DispatchQueue.main.asyncAfter(deadline: .now() + t) { FeedCenter.shared.demoAct(String(p[0])) }
        }
    }

    /// Essais de la vue Personnes (avec `SOCIALS_DEMO=1`) : `--people <état>` pose un écran, `--people-ingest "Nom|clé|texte"` simule une notification,
    /// `--people-act nom@secondes,…` rejoue des gestes (done, undo, later1h, open_<nom>, read_<clé>, dump), `--people-bridge` essaie le pont de bout en bout.
    private func schedulePeopleDemo() {
        guard DemoMode.enabled else { return }
        let m = AppModel.shared, store = PeopleStore.shared
        for spec in DemoMode.peopleIngests { store.demoIngest(spec) }
        if let st = DemoMode.peopleState {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                guard let id = m.currentPersonID else { if st == "goto" { m.showQuick = true }; return }
                switch st {
                case "later": FeedBubbles.shared.show(.later(id))
                case "merge": store.open(id)
                case "goto": m.showQuick = true
                default: break
                }
            }
        }
        for act in (arg("--people-act") ?? "").split(separator: ",") {
            let p = act.split(separator: "@"), t = p.count == 2 ? Double(p[1]) ?? 1 : 1
            DispatchQueue.main.asyncAfter(deadline: .now() + t) { [self] in demoPeopleAct(String(p[0])) }
        }
        if DemoMode.bridge {
            // les notifications de la page de démonstration arrivent en moins de 3 s ; on ouvre ensuite Léa, puis l'équipe (écouteur `click`)
            func probe(_ name: String, after: Double) {
                DispatchQueue.main.asyncAfter(deadline: .now() + after) {
                    guard let p = store.people.first(where: { $0.displayName == name }) else { print("bridge: \(name) absent de la liste"); return }
                    store.open(p.id)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                        m.selected?.webView?.evaluateJavaScript("document.getElementById('s').textContent") { r, _ in print("bridge: après « \(name) » : \(r ?? "nil")") }
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
                print(store.dump())
                // le pont reste invisible : rien de lisible sur `window`, les fonctions ajoutées se présentent comme natives
                m.selected?.webView?.evaluateJavaScript("document.getElementById('d').textContent") { r, _ in print("bridge: aspect dans la page : \(r ?? "nil")") }
            }
            probe("Léa Martin", after: 4)
            probe("Équipe Atlas", after: 6)
            DispatchQueue.main.asyncAfter(deadline: .now() + 7.5) { print("bridge: après le retour du compteur à zéro (3 → 0)\n" + store.dump()) }
        }
    }

    /// Le calme : un moment manqué (Mac en veille, appli fermée) est livré au réveil et au lancement ; la concentration est surveillée.
    private func scheduleCalm() {
        FocusWatcher.shared.start()
        if DemoMode.enabled {
            if args.contains("--focus-on") { CalmPrefs.followFocus = true }       // une concentration simulée, suivie
            if let m = arg("--calm-mode"), let mode = CalmMode(rawValue: m) { CalmPrefs.mode = mode }
            if args.contains("--calm-ai") { Task { await CalmWriter.demo(); NSApp.terminate(nil) } }
            if args.contains("--calm-notify") { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { Notifier.demoCheck() } }
            if args.contains("--calm-deliver") { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { PeopleStore.shared.deliverNow() } }
            return
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { MainActor.assumeIsolated { PeopleStore.shared.minuteTick() } }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { PeopleStore.shared.minuteTick() }
    }

    private func demoPeopleAct(_ name: String) {
        let m = AppModel.shared, store = PeopleStore.shared
        switch name {
        case "done": if let id = m.currentPersonID { store.done(id) }
        // ⌘Z : le menu Édition envoie `undo:` à la chaîne des répondeurs, et la fenêtre y répond par son gestionnaire d'annulation
        // (sans fenêtre clé, en essai silencieux, on l'envoie à la fenêtre principale elle-même)
        case "undo": print("undo : \(Presence.shared.mainWindow?.tryToPerform(Selector(("undo:")), with: nil) ?? false)")
        case "later1h": if let id = m.currentPersonID { store.later(id, until: PeopleClock.now.addingTimeInterval(3600)) }
        case "dump": break
        // le calme : « Voir maintenant », « Tout ranger », fin d'une concentration simulée, changement de mode
        case "deliver": store.deliverNow()
        case "tidy": store.tidyAll()
        case "focus_off": FocusWatcher.shared.endSimulation()
        case "mode_now": CalmCenter.shared.setMode(.now)
        case "mode_moments": CalmCenter.shared.setMode(.moments)
        case "open_digest": if let d = store.liveDigest { m.openDigest(d.id) }
        // le coup d'œil : l'icône de la barre de menus (avec `--status`) et l'enregistrement du raccourci global (sans le déclencher)
        case "icon":
            let b = Presence.shared.statusButton
            print("icône : image \(b?.image.map { "\(Int($0.size.width))×\(Int($0.size.height)) pt, \($0.representations.first.map { "\($0.pixelsWide)×\($0.pixelsHigh) px" } ?? "?"), modèle \($0.isTemplate)" } ?? "aucune"), titre « \(b?.attributedTitle.string ?? "") », info-bulle « \(b?.toolTip ?? "") »")
        case "hotkey":
            let c = Chord.stored
            print("raccourci : \(c.map { $0.symbols.joined(separator: " ") } ?? "aucun") → enregistrement \(c.map { HotKeyCenter.shared.set($0, persist: false) } ?? false), deuxième appel identique \(c.map { HotKeyCenter.shared.set($0, persist: false) } ?? false)")
        case "missed": store.simulateMissed()            // un moment manqué : livré au « lancement suivant », avec son heure réelle
        case "roundtrip": store.roundTrip()
        case "focus": print(FocusWatcher.shared.probe())
        case "menu":
            // le menu de l'icône (C8), lu entrée par entrée ; les lignes de personnes sont dessinées dans `<SOCIALS_MENU_PNG>` (essai)
            let menu = Presence.shared.makeMenu()
            print("menu : " + menu.items.map { $0.isSeparatorItem ? "—" : $0.view != nil ? "[personne] " + ($0.view as? PersonMenuRowView).map { _ in "ligne" }! : $0.title }.joined(separator: " | "))
            if let path = ProcessInfo.processInfo.environment["SOCIALS_MENU_PNG"] {
                for (i, v) in menu.items.compactMap({ $0.view }).enumerated() {
                    guard let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { continue }
                    v.cacheDisplay(in: v.bounds, to: rep)
                    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(path)_\(i).png"))
                }
            }
        default:
            if name.hasPrefix("open_"), let p = store.people.first(where: { $0.displayName == String(name.dropFirst(5)) }) { store.open(p.id) }
            if name.hasPrefix("read_"), let a = m.accounts.first(where: { $0.key == String(name.dropFirst(5)) }) { store.unreadCleared(a.id) }
            for (prefix, apply) in [("close_", { (id: UUID) in store.setClose(id, true) }), ("mute_", { (id: UUID) in store.setMuted(id, true) }),
                                    ("normal_", { (id: UUID) in store.setClose(id, false); store.setMuted(id, false) })] where name.hasPrefix(prefix) {
                if let p = store.people.first(where: { $0.displayName == String(name.dropFirst(prefix.count)) }) { apply(p.id) }
            }
            if name.hasPrefix("ingest:") { store.demoIngest(String(name.dropFirst(7))) }       // ingest:Nom|clé|texte
            if name.hasPrefix("rule_") {         // rule_<clé>_<now|workHours|moments|silent|rest> : exception du calme d'un compte
                let parts = name.split(separator: "_").map(String.init)
                if parts.count == 3, let a = m.accounts.first(where: { $0.key == parts[1] }) { m.setCalm(a.id, CalmRule(rawValue: parts[2])) }
            }
        }
        print(store.dump())
        fflush(stdout)
    }

    /// Au démarrage de la session, l'appli reste dans la barre de menus sans ouvrir de fenêtre.
    private var launchedAsLoginItem: Bool {
        guard let e = NSAppleEventManager.shared().currentAppleEvent else { return false }
        return e.eventID == AEEventID(kAEOpenApplication)
            && e.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        Presence.shared.showMain(); return false
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ n: Notification) { LockCenter.shared.lockAll(); AppModel.shared.save(); FeedCenter.shared.quit() }

    // MARK: fenêtres

    func openMainWindow() {
        let first = mainWindow == nil
        if first { mainWindow = makeMainWindow() }
        guard let w = mainWindow else { return }
        Presence.shared.mainWindow = w
        if first { w.socleCenter() }
        if silent { w.orderBack(nil) } else { NSApp.activate(ignoringOtherApps: true); w.makeKeyAndOrderFront(nil) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { FeedCenter.shared.showTipIfNeeded() }
    }

    private func makeMainWindow() -> NSWindow {
        let d = UserDefaults.standard
        var size = NSSize(width: 1160, height: 720)
        if d.double(forKey: "winW") > 0 { size = NSSize(width: d.double(forKey: "winW"), height: d.double(forKey: "winH")) }
        // essais : `--size 1160x720` impose la taille (sans toucher aux réglages enregistrés)
        if let t = arg("--size")?.split(separator: "x").compactMap({ Double($0) }), t.count == 2 { size = NSSize(width: t[0], height: t[1]) }
        if let screen = NSScreen.main { size = NSSize(width: min(size.width, screen.visibleFrame.width), height: min(size.height, screen.visibleFrame.height)) }
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        w.title = "SOCiALS"
        w.titleVisibility = .hidden
        w.titlebarAppearsTransparent = true
        w.toolbar = NSToolbar(identifier: "main")      // barre vide : place les boutons de la fenêtre à la hauteur de la rangée du haut du panneau
        w.toolbarStyle = .unified
        w.titlebarSeparatorStyle = .none
        w.isReleasedWhenClosed = false
        w.minSize = NSSize(width: 900, height: 560)
        w.backgroundColor = Theme.chatNS
        w.delegate = self
        let host = NSHostingController(rootView: RootView().tint(Theme.accent))
        host.sizingOptions = []
        w.contentViewController = host
        w.setContentSize(size)
        DispatchQueue.main.async { [weak self] in self?.positionLights() }
        return w
    }

    // MARK: boutons de la fenêtre

    /// Positions d'origine du système (x) des trois boutons, relevées tant qu'on ne les a pas déplacés.
    private var lightsHomeX: [CGFloat] = []

    /// Cale les trois boutons de la fenêtre sur la rangée du haut du panneau (centre à 31 px du haut, 30 px barre masquée), et, en icônes
    /// seules, les resserre pour qu'ils tiennent dans les 64 px du panneau. Le système les replace à chaque mise en page : on les recale.
    func positionLights() {
        guard let w = mainWindow else { return }
        let types: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
        let buttons = types.compactMap { w.standardWindowButton($0) }
        guard buttons.count == 3, let host = buttons[0].superview else { return }
        let m = AppModel.shared
        let compact = m.isRail && !m.sidebarHidden
        if lightsHomeX.isEmpty, !compact { lightsHomeX = buttons.map { $0.frame.origin.x } }     // relevées une seule fois, avant tout déplacement
        let centerFromTop: CGFloat = m.sidebarHidden ? 30 : 31
        let yHost = host.convert(NSPoint(x: 0, y: w.frame.height - centerFromTop), from: nil).y
        for (i, b) in buttons.enumerated() {
            let x: CGFloat = compact ? 17 + CGFloat(i) * 17 : (lightsHomeX.indices.contains(i) ? lightsHomeX[i] : 20 + CGFloat(i) * 20)
            let o = NSPoint(x: x, y: yHost - b.frame.height / 2)
            if b.frame.origin != o { b.setFrameOrigin(o) }
        }
    }

    private func watchLights() {
        let m = AppModel.shared
        m.$compact.combineLatest(m.$sidebarHidden, m.$railForced).dropFirst()
            .sink { [weak self] _ in DispatchQueue.main.async { self?.positionLights() } }.store(in: &lightsBag)
    }
    func windowDidBecomeKey(_ n: Notification) {
        DispatchQueue.main.async { [weak self] in self?.positionLights() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { FeedCenter.shared.showTipIfNeeded() }      // F1 : l'astuce, une seule fois
    }
    func windowDidEndLiveResize(_ n: Notification) { DispatchQueue.main.async { [weak self] in self?.positionLights() } }
    func windowDidExitFullScreen(_ n: Notification) { DispatchQueue.main.async { [weak self] in self?.positionLights() } }

    func windowDidResize(_ n: Notification) {
        guard let w = n.object as? NSWindow, w === mainWindow, !w.isMiniaturized else { return }
        DispatchQueue.main.async { [weak self] in self?.positionLights() }
        UserDefaults.standard.set(w.contentLayoutRect.width, forKey: "winW")
        UserDefaults.standard.set(w.contentLayoutRect.height + (w.frame.height - w.contentLayoutRect.height), forKey: "winH")
    }

    func showSettings(tab: Int = 0) {
        SettingsNav.shared.tab = tab
        if settingsWindow == nil {
            let host = NSHostingController(rootView: SettingsView().tint(Theme.accent))
            host.sizingOptions = []
            let w = NSWindow(contentViewController: host)
            w.styleMask = [.titled, .closable, .fullSizeContentView]
            w.title = L.t("menu.settings")
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.toolbar = NSToolbar(identifier: "settings")
            w.toolbarStyle = .unified
            w.titlebarSeparatorStyle = .none
            w.isReleasedWhenClosed = false
            let h = host.view.fittingSize.height
            w.setFrame(NSRect(x: 0, y: 0, width: 760, height: h > 100 ? h : 600), display: false)
            w.backgroundColor = Theme.chatNS
            settingsWindow = w
            if settingsHeight > 100 { fitSettings(height: settingsHeight) }
            w.updaterCenter()
        }
        guard let w = settingsWindow else { return }
        if silent { w.orderBack(nil) } else { NSApp.activate(ignoringOtherApps: true); w.makeKeyAndOrderFront(nil) }
    }

    /// Hauteur des réglages = celle de l'onglet affiché ; le haut de la fenêtre reste en place.
    private var settingsHeight: CGFloat = 0
    func fitSettings(height h: CGFloat) {
        guard h > 100 else { return }
        settingsHeight = h
        guard let w = settingsWindow else { return }
        let f = w.frame
        w.setFrame(NSRect(x: f.minX, y: f.maxY - h, width: 760, height: h), display: true)
    }

    // MARK: essais sans fenêtre au premier plan

    @MainActor private func runCaptures() {
        if let dir = arg("--menu-icon-capture") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { Presence.writeIconSheets(to: dir); NSApp.terminate(nil) }
            return
        }
        if arg("--capture") != nil || (arg("--hittest") != nil && arg("--capture-settings") == nil) { openMainWindow() }
        if args.contains("--add") { AppModel.shared.showAdd = true }
        if arg("--capture-settings") != nil { showSettings(tab: Int(arg("--tab") ?? "0") ?? 0) }
        DispatchQueue.main.asyncAfter(deadline: .now() + (Double(arg("--wait") ?? "") ?? 3.5)) { [self] in
            if let spec = arg("--hittest") { printHit(spec, in: arg("--capture-settings") != nil ? settingsWindow : mainWindow) }          // avec `--capture-settings` : la fenêtre des réglages
            snapshot(arg("--capture").flatMap { _ in mainWindow }, to: arg("--capture")) { [self] in
                snapshot(arg("--capture-settings").flatMap { _ in settingsWindow }, to: arg("--capture-settings")) { [self] in
                    let glancePath = arg("--capture-glance")
                    func glance(_ then: @escaping () -> Void) {
                        if let g = glancePath { MainActor.assumeIsolated { Glance.shared.capture(to: g, then: then) } } else { then() }
                    }
                    if let p = arg("--capture-tour-bubble") { TourCenter.shared.captureIcon(to: p) }          // le petit panneau de l'étape 6
                    glance {
                        if let p = arg("--capture-about") {
                            let w = About.makeWindow(); w.orderBack(nil)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.snapshot(w, to: p) { NSApp.terminate(nil) } }
                        } else { NSApp.terminate(nil) }
                    }
                }
            }
        }
    }

    /// Le milieu d'un bouton nommé, dans le repère de la fenêtre depuis le coin haut gauche.
    private func namedPoint(_ name: String, in w: NSWindow) -> NSPoint? {
        if name.hasPrefix("tour:") { return TourCenter.shared.hitPoint(String(name.dropFirst(5))) }
        if name == "next" || name == "prev" { return WebHostView.current?.arrowCenter(forward: name == "next") }
        guard let v = ColumnsAnchors.views[name]?.view, v.window === w else { return nil }
        let r = v.convert(NSPoint(x: v.bounds.midX, y: v.bounds.midY), to: nil)
        return NSPoint(x: r.x, y: w.frame.height - r.y)
    }

    /// `--hittest "x,y;x,y"` (depuis le coin haut gauche de la fenêtre) : quelle vue recevrait le clic à ce point.
    private func printHit(_ spec: String, in window: NSWindow?) {
        guard let w = window, let root = w.contentView?.superview else { print("hit: pas de fenêtre"); return }
        let fa = FeedAnchors.shared
        print("repères : identité \(fa.identity) · capsule \(fa.capsule) · fil \(fa.fil)")
        for part in spec.split(separator: ";") {
            var xy = part.split(separator: ",").compactMap { Double($0) }
            // un nom au lieu de coordonnées : le bouton d'un en-tête ou de la barre d'outils (more:<clé>, close:<clé>, later, done, keep, plus, thumb:<i>, seg:single, seg:cols, next, prev)
            if xy.count != 2, let p = namedPoint(String(part), in: w) { xy = [Double(p.x), Double(p.y)]; print("hit \(part) → \(Int(p.x)),\(Int(p.y))") }
            guard xy.count == 2 else { print("hit \(part) : introuvable"); continue }
            var chain: [String] = []
            var v = root.hitTest(NSPoint(x: xy[0], y: w.frame.height - xy[1]))
            while let c = v, chain.count < 4 {
                let f = c.convert(c.bounds, to: nil)
                chain.append("\(type(of: c)) [\(Int(f.minX)),\(Int(w.frame.height - f.maxY))  \(Int(f.width))×\(Int(f.height))]"); v = c.superview
            }
            print("hit \(part) : \(chain.joined(separator: " < "))")
            if part.hasPrefix("tour:") { print(TourCenter.shared.probe(String(part.dropFirst(5)))); continue }          // un clic sur le panneau de la visite : ce qu'il change
            // la bulle ancrée, fenêtre fille : mêmes coordonnées (depuis le coin haut gauche de la fenêtre principale)
            if let p = FeedBubbles.shared.childPanel, let proot = p.contentView?.superview {
                let sp = NSPoint(x: w.frame.minX + xy[0], y: w.frame.maxY - xy[1])
                if p.frame.contains(sp) {
                    var pc: [String] = []
                    var pv = proot.hitTest(p.convertPoint(fromScreen: sp))
                    while let c = pv, pc.count < 4 { pc.append(String(describing: type(of: c))); pv = c.superview }
                    print("hit \(part) bulle : \(pc.joined(separator: " < "))")
                }
            }
        }
    }

    /// Image de la fenêtre sans la mettre au premier plan : la vue WebKit, qui ne se dessine pas hors écran, est ajoutée par son propre instantané.
    private func snapshot(_ w: NSWindow?, to path: String?, then done: @escaping () -> Void) {
        guard let w, let path,
              let cg = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(w.windowNumber), [.boundsIgnoreFraming, .bestResolution]) else { done(); return }
        let base = NSImage(cgImage: cg, size: w.frame.size)
        func write(_ img: NSImage) {
            if let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) { try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path)) }
            done()
        }
        // les bulles ancrées sont des fenêtres filles : elles s'ajoutent par-dessus, chacune par sa propre image
        func compose(web: NSImage?, in wv: WKWebView?) {
            let out = NSImage(size: w.frame.size, flipped: false) { rect in
                base.draw(in: rect)
                if let web, let wv { web.draw(in: wv.convert(wv.bounds, to: nil)) }
                for c in w.childWindows ?? [] {
                    guard let cc = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(c.windowNumber), [.boundsIgnoreFraming, .bestResolution]) else { continue }
                    NSImage(cgImage: cc, size: c.frame.size).draw(in: NSRect(x: c.frame.minX - w.frame.minX, y: c.frame.minY - w.frame.minY, width: c.frame.width, height: c.frame.height))
                }
                return true
            }
            write(out)
        }
        // côte à côte : chaque page est remplacée un instant par son image (la fenêtre, derrière les autres, ne dessine pas les vues WebKit), puis la fenêtre
        // entière est prise : fondus, ombre du passage, boutons et en-têtes restent à leur place
        if let host = WebHostView.current, host.window === w, ColumnsCenter.shared.on || host.dropActive, !CurtainCenter.shared.drawn, !AppModel.shared.showAdd {
            host.freezeColumns { thaw in
                guard let cg2 = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(w.windowNumber), [.boundsIgnoreFraming, .bestResolution]) else { thaw(); done(); return }
                let frozen = NSImage(cgImage: cg2, size: w.frame.size)
                thaw()
                let out = NSImage(size: w.frame.size, flipped: false) { rect in
                    frozen.draw(in: rect)
                    for c in w.childWindows ?? [] {
                        guard let cc = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(c.windowNumber), [.boundsIgnoreFraming, .bestResolution]) else { continue }
                        NSImage(cgImage: cc, size: c.frame.size).draw(in: NSRect(x: c.frame.minX - w.frame.minX, y: c.frame.minY - w.frame.minY, width: c.frame.width, height: c.frame.height))
                    }
                    return true
                }
                write(out)
            }
            return
        }
        guard let wv = AppModel.shared.selected?.webView, wv.window === w, !wv.isHidden, !AppModel.shared.showAdd, AppModel.shared.railTip == nil,
              FeedCenter.shared.veil == nil, !CurtainCenter.shared.drawn else { compose(web: nil, in: nil); return }
        wv.takeSnapshot(with: nil) { snap, _ in compose(web: snap, in: wv) }
    }

    // MARK: menus

    private func item(_ title: String, _ sel: Selector?, _ key: String = "", mods: NSEvent.ModifierFlags = .command, target: AnyObject? = nil) -> NSMenuItem {
        let it = NSMenuItem(title: title, action: sel, keyEquivalent: key)
        it.keyEquivalentModifierMask = mods
        it.target = target
        return it
    }
    private func menu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let top = NSMenuItem(); let m = NSMenu(title: title); items.forEach { m.addItem($0) }; top.submenu = m; return top
    }

    func buildMenus() {
        let me = self
        let main = NSMenu()
        main.addItem(menu("SOCiALS", [
            item(L.t("menu.about"), #selector(openAbout), target: me),
            .separator(),
            item(L.t("menu.settings"), #selector(openSettings), ",", target: me),
            .separator(),
            item(L.t("menu.hide"), #selector(NSApplication.hide(_:)), "h"),
            item(L.t("menu.hideothers"), #selector(NSApplication.hideOtherApplications(_:)), "h", mods: [.command, .option]),
            item(L.t("menu.showall"), #selector(NSApplication.unhideAllApplications(_:))),
            .separator(),
            item(L.t("menu.quit"), #selector(NSApplication.terminate(_:)), "q"),
        ]))
        main.addItem(menu(L.t("menu.file"), [
            item(L.t("menu.add"), #selector(addService), "n", target: me),
            .separator(),
            item(L.t("menu.close"), #selector(NSWindow.performClose(_:)), "w"),
        ]))
        main.addItem(menu(L.t("menu.edit"), [
            item(L.t("edit.undo"), Selector(("undo:")), "z"),
            item(L.t("edit.redo"), Selector(("redo:")), "z", mods: [.command, .shift]),
            .separator(),
            item(L.t("edit.cut"), #selector(NSText.cut(_:)), "x"),
            item(L.t("edit.copy"), #selector(NSText.copy(_:)), "c"),
            item(L.t("edit.paste"), #selector(NSText.paste(_:)), "v"),
            item(L.t("edit.selectall"), #selector(NSText.selectAll(_:)), "a"),
        ]))
        let side = item(L.t("view.sidebar.hide"), #selector(toggleSidebar), "s", mods: [.command, .option], target: me)
        sidebarItem = side
        // « Tirer le rideau » / « Lever le rideau » : le raccourci du réglage (⌥⌘R par défaut) ; le titre suit l'état (voir `validateMenuItem`)
        let chord = Chord.current(.curtain)
        let curtain = item(L.t("curtain.draw"), #selector(toggleCurtain), chord?.keyEquivalent ?? "", mods: chord?.flags ?? .command, target: me)
        curtainItem = curtain
        // « Côte à côte » (⌥⌘C) : coché quand le côte à côte est actif, grisé avec un seul compte web
        let sideBySide = item(L.t("cols.side"), #selector(toggleColumns), "c", mods: [.command, .option], target: me)
        columnsItem = sideBySide
        main.addItem(menu(L.t("menu.view"), [
            side,
            sideBySide,
            .separator(),
            item(L.t("view.reload"), #selector(reload), "r", target: me),
            item(L.t("view.back"), #selector(goBack), "[", target: me),
            item(L.t("view.forward"), #selector(goForward), "]", target: me),
            .separator(),
            item(L.t("view.zoomin"), #selector(zoomIn), "+", target: me),
            item(L.t("view.zoomout"), #selector(zoomOut), "-", target: me),
            item(L.t("view.zoomreset"), #selector(zoomReset), "0", target: me),
            .separator(),
            item(L.t("view.fullscreen"), #selector(NSWindow.toggleFullScreen(_:)), "f", mods: [.command, .control]),
            .separator(),
            curtain,
        ]))
        let svc = menu(L.t("menu.service"), [])
        serviceMenu = svc.submenu!
        serviceMenu.delegate = me
        main.addItem(svc)
        let win = menu(L.t("menu.window"), [
            item(L.t("win.minimize"), #selector(NSWindow.performMiniaturize(_:)), "m"),
            item(L.t("win.zoom"), #selector(NSWindow.performZoom(_:))),
        ])
        main.addItem(win)
        NSApp.windowsMenu = win.submenu
        // Aide : déclaré comme `helpMenu`, macOS y ajoute lui-même le champ de recherche ; le nom de l'appli n'a pas de couleur dans un menu
        let help = menu(L.t("menu.help"), [
            item(L.t("menu.tour"), #selector(startTour), target: me),
            item(L.t("menu.guide"), #selector(openGuide), target: me),
        ])
        main.addItem(help)
        NSApp.helpMenu = help.submenu
        NSApp.mainMenu = main
        menuNeedsUpdate(serviceMenu)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === serviceMenu else { return }
        let model = AppModel.shared
        menu.removeAllItems()
        menu.addItem(item(L.t("svc.goto"), #selector(quickSwitch), "k", target: self))
        menu.addItem(item(L.t("svc.next"), #selector(nextService), "\t", mods: .control, target: self))
        menu.addItem(item(L.t("svc.prev"), #selector(previousService), "\t", mods: [.control, .shift], target: self))
        menu.addItem(.separator())
        for (i, a) in model.ordered.prefix(9).enumerated() {
            let it = item(a.displayName + (a.label.isEmpty ? "" : " · \(a.label)"), #selector(pickNumbered(_:)), "\(i + 1)", target: self)
            it.tag = i
            it.state = model.selectedID == a.id ? .on : .off
            menu.addItem(it)
        }
        if !model.ordered.isEmpty { menu.addItem(.separator()) }
        let dnd = item(L.t("svc.dnd"), #selector(toggleDND), "d", mods: [.command, .option], target: self)
        dnd.state = model.dnd ? .on : .off
        menu.addItem(dnd)
        menu.addItem(item(L.t("svc.sleepthis"), #selector(sleepThis), target: self))
        menu.addItem(item(L.t("svc.sleepidle"), #selector(sleepIdle), target: self))
        menu.addItem(.separator())
        menu.addItem(item(L.t("lock.lockall"), #selector(lockAll), "l", mods: [.command, .option], target: self))          // active si un compte protégé est ouvert
    }

    func validateMenuItem(_ it: NSMenuItem) -> Bool {
        if it === sidebarItem { it.title = L.t(AppModel.shared.sidebarHidden ? "view.sidebar.show" : "view.sidebar.hide") }
        if it === curtainItem { it.title = L.t(CurtainCenter.shared.drawn ? "curtain.lift" : "curtain.draw") }
        if it === columnsItem { it.state = ColumnsCenter.shared.on ? .on : .off; return ColumnsCenter.shared.on || ColumnsCenter.shared.canEnter }
        if it.action == #selector(lockAll) { return LockCenter.shared.anyOpen }
        if it.action == #selector(startTour) { return !AppModel.shared.accounts.isEmpty && !CurtainCenter.shared.drawn }          // grisé sans aucun compte
        if [#selector(reload), #selector(goBack), #selector(goForward), #selector(zoomIn), #selector(zoomOut), #selector(zoomReset), #selector(sleepThis)].contains(it.action ?? Selector(("")))
        { return AppModel.shared.selected != nil }
        return true
    }

    // MARK: actions

    @objc private func openAbout() { About.show() }
    @objc private func openSettings() { showSettings() }
    @objc private func addService() { Presence.shared.showMain(); withAnimation(.spring(response: 0.35, dampingFraction: 1)) { AppModel.shared.showAdd = true } }
    @objc private func toggleSidebar() { AppModel.shared.toggleSidebar() }
    @objc private func reload() { AppModel.shared.selected?.reload() }
    @objc private func goBack() { AppModel.shared.selected?.back() }
    @objc private func goForward() { AppModel.shared.selected?.forward() }
    @objc private func zoomIn() { if let s = AppModel.shared.selected { s.setZoom(s.zoom + 0.1) } }
    @objc private func zoomOut() { if let s = AppModel.shared.selected { s.setZoom(s.zoom - 0.1) } }
    @objc private func zoomReset() { AppModel.shared.selected?.setZoom(1) }
    @objc private func quickSwitch() { guard !CurtainCenter.shared.drawn else { return }; Presence.shared.showMain(); AppModel.shared.showQuick = true }          // ⌘K est désactivé sous le rideau
    @objc private func toggleCurtain() { CurtainCenter.shared.toggle() }
    @objc private func toggleColumns() { Presence.shared.showMain(); ColumnsCenter.shared.toggle() }
    @objc private func lockAll() { LockCenter.shared.lockAll() }
    @objc private func startTour() { TourCenter.shared.startFromMenu() }
    @objc private func openGuide() { TourGuide.open() }
    @objc private func nextService() { AppModel.shared.selectNext(1) }
    @objc private func previousService() { AppModel.shared.selectNext(-1) }
    @objc private func pickNumbered(_ s: NSMenuItem) { AppModel.shared.selectIndex(s.tag); Presence.shared.showMain() }
    @objc private func toggleDND() { AppModel.shared.dnd.toggle() }
    @objc private func sleepThis() { AppModel.shared.selected?.hibernate() }
    @objc private func sleepIdle() { AppModel.shared.hibernateIdle() }
}
