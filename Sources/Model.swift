// SOCiALS — modèle de l'appli : comptes, sélection, non lus, mise en veille, enregistrement.
import AppKit
import SwiftUI
import WebKit

enum Paths {
    /// Dossier des données : `SOCIALS_DATA_DIR` (essais), sinon ~/Library/Application Support/<nom de l'appli> (l'édition DEV a le sien).
    static var support: URL {
        if let e = ProcessInfo.processInfo.environment["SOCIALS_DATA_DIR"] { return URL(fileURLWithPath: e, isDirectory: true) }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let name = (Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String) ?? "SOCiALS"
        return base.appendingPathComponent(name, isDirectory: true)
    }
    static var accountsFile: URL { support.appendingPathComponent("accounts.json") }
}

enum Prefs {
    static func register() {
        UserDefaults.standard.register(defaults: [
            "iconMode": "menubar", "badgeStyle": "count", "hibernate": true, "hibernateMinutes": 10, "keepAwake": true,
            "notificationsEnabled": true, "notifSound": true, "notifPreview": true, "allowMedia": true,
            "sidebarHidden": false, "dnd": false,
            "feedDuration": 10, "feedDailyLimit": 20, "feedOffDays": "", "feedTipShown": false,
            "menuIcon": "faces", "glanceHotkey": "49,2304", "curtainHotkey": "15,2304", "lockDelay": 5, "lockHideNames": false, "curtainAuto": true, "curtainTouchID": false, "startView": "people", "sidebarView": "people", "peopleExitOnRead": true, "peopleRecentDays": 7, "peopleIntroShown": false,
        ])
    }
}

struct StoreFile: Codable {
    var accounts: [Account]
    var selected: UUID?
}

struct AccountSection: Identifiable {
    let category: Category
    let accounts: [Account]
    var id: String { category.rawValue }
}

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()
    private let defaults = UserDefaults.standard

    @Published var accounts: [Account] = []
    @Published var selectedID: UUID?
    @Published var sessions: [UUID: ServiceSession] = [:]
    @Published var structureTick = 0
    @Published var memoryTick = 0
    @Published var totalUnread = 0
    @Published var showAdd = false
    /// La palette « Aller à… » (⌘K) : un panneau ancré sous la capsule, comme les bulles (voir `QuickPalette`).
    @Published var showQuick = false { didSet { QuickPalette.shared.sync() } }
    /// Vue de la barre latérale (personnes ou services) : au lancement, la « vue de départ » des réglages.
    @Published var sidebarView: PeopleView {
        didSet { if !DemoMode.enabled { defaults.set(sidebarView.rawValue, forKey: "sidebarView") } }
    }
    /// La personne dont la conversation est ouverte (capsule de la personne) ; effacée quand on choisit un service directement.
    @Published var currentPersonID: UUID?
    /// Le résumé affiché dans la zone de contenu (L3) : aucun compte n'est alors choisi.
    @Published var selectedDigestID: UUID?
    @Published var langTick = 0
    /// Infobulle du panneau en icônes seules (survol d'une tuile).
    @Published var railTip: RailTip?
    @Published var dnd: Bool { didSet { defaults.set(dnd, forKey: "dnd"); Presence.shared.refresh() } }
    /// Barre latérale réduite aux icônes (choix des réglages) ; `sidebarHidden` : barre entièrement masquée (bouton de la barre d'outils).
    @Published var compact: Bool { didSet { defaults.set(compact, forKey: "sidebarCompact") } }
    @Published var sidebarHidden: Bool { didSet { defaults.set(sidebarHidden, forKey: "sidebarHidden") } }
    /// Côte à côte : la barre latérale passe en rail sans toucher au réglage `compact` (voir `ColumnsCenter`).
    @Published var railForced = false
    /// La barre est réduite aux icônes : par le réglage, ou pour laisser la place aux colonnes. Sert à toute la mise en page.
    var isRail: Bool { compact || railForced }

    private var saveWork: DispatchWorkItem?
    private var timer: Timer?
    private var lastLang = L.lang
    private var lastMode = ""
    /// Le dernier service choisi : revient quand on passe à la vue Services sans compte choisi.
    var lastServiceID: UUID?

    var mainWindowVisible: Bool { Presence.shared.mainWindow?.isVisible ?? false }
    /// La fenêtre est réellement visible (ni fermée, ni cachée, ni recouverte entièrement, ni écran éteint).
    var mainWindowOnScreen: Bool { guard let w = Presence.shared.mainWindow, w.isVisible else { return false }; return w.occlusionState.contains(.visible) }
    var selected: ServiceSession? { selectedID.flatMap { sessions[$0] } }
    /// Pastille du Dock et de la barre de menus : en mode Par moments, les personnes de « Vous attendent » ; sinon la somme des non-lus des pages.
    var badgeCount: Int { CalmPrefs.mode == .moments ? PeopleStore.shared.waiting.count : totalUnread }

    /// Ouvre le résumé livré (L3) dans la zone de contenu : plus aucun compte n'est choisi.
    func openDigest(_ id: UUID) {
        guard PeopleStore.shared.liveDigest?.id == id else { return }
        ColumnsCenter.shared.exit()              // le résumé occupe toute la zone : retour à une seule page
        sidebarView = .people
        selectedID = nil
        currentPersonID = nil
        selectedDigestID = id
        FeedCenter.shared.selectionChanged()
    }

    /// Vue Personnes sans compte choisi : la zone de contenu montre « Premiers pas » ou « Personne n'attend » (G6, G7).
    var showsHome: Bool { sidebarView == .people && selectedID == nil && !accounts.isEmpty }
    /// La personne ouverte, si le compte choisi est l'un des siens (sinon la capsule d'identité du service reste).
    var currentPerson: Person? {
        guard let p = PeopleStore.shared.person(currentPersonID), let s = selectedID, p.accountIDs.contains(s) else { return nil }
        return p
    }

    private init() {
        dnd = defaults.bool(forKey: "dnd")
        // essais : sans `--people`, la démonstration garde la vue Services de l'étape 2
        sidebarView = DemoMode.enabled ? (DemoMode.tourServices ? .services : DemoMode.peopleState != nil || DemoMode.bridge || DemoMode.calmState != nil || DemoMode.lockList || DemoMode.columnsList ? .people : .services) : PeoplePrefs.startView
        // l'ancien réglage « sidebarCollapsed » (barre réduite) devient « sidebarCompact »
        compact = defaults.object(forKey: "sidebarCompact") as? Bool ?? defaults.bool(forKey: "sidebarCollapsed")
        sidebarHidden = defaults.bool(forKey: "sidebarHidden")
        lastMode = defaults.string(forKey: "iconMode") ?? ""
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.defaultsChanged() }
        }
    }

    private func defaultsChanged() {
        if L.lang != lastLang { lastLang = L.lang; langTick += 1; AppDelegate.shared?.buildMenus(); Presence.shared.refresh() }
        let mode = defaults.string(forKey: "iconMode") ?? ""
        if mode != lastMode { lastMode = mode; Presence.shared.apply() }
        FeedCenter.shared.prefsChanged()
        Presence.shared.refresh()
    }

    // MARK: ordre d'affichage

    var sections: [AccountSection] {
        Category.allCases.compactMap { c in
            let l = accounts.filter { $0.category == c }
            return l.isEmpty ? nil : AccountSection(category: c, accounts: l)
        }
    }
    var ordered: [Account] { sections.flatMap { $0.accounts } }

    // MARK: chargement et enregistrement

    func load() {
        var file = StoreFile(accounts: [], selected: nil)
        if DemoMode.enabled { file = DemoMode.file() }
        else if let d = try? Data(contentsOf: Paths.accountsFile), let f = try? JSONDecoder().decode(StoreFile.self, from: d) { file = f }
        accounts = file.accounts
        for a in accounts { makeSession(a) }
        let saved = file.selected.flatMap { id in accounts.contains { $0.id == id } ? id : nil }
        lastServiceID = saved ?? ordered.first?.id
        // vue Personnes au lancement : aucun compte choisi (la zone de contenu montre G6 ou G7) ; en démonstration, celui de la maquette
        selectedID = sidebarView == .people && !(DemoMode.enabled && saved != nil) ? nil : (saved ?? ordered.first?.id)
        PeopleStore.shared.load()
        if DemoMode.enabled { DemoMode.decorate(self); if let st = DemoMode.columnsState { PeopleStore.shared.loadDemoColumns(st) } else if DemoMode.lockList { PeopleStore.shared.loadDemoLock(DemoMode.lockState ?? ""); DemoMode.pickLockPerson(self) } else if let st = DemoMode.peopleState { PeopleStore.shared.loadDemo(st); DemoMode.pickPerson(self, st) } else if let st = DemoMode.calmState { PeopleStore.shared.loadDemoCalm(st) } else if let st = DemoMode.glanceState { PeopleStore.shared.loadDemoGlance(st) } }
        selected?.wake()
        if DemoMode.enabled { DemoMode.columnsSetup(self) } else { ColumnsCenter.shared.restoreOnLaunch() }          // SOCiALS rouvre en côte à côte s'il a été quitté ainsi
        if !DemoMode.enabled {
            // les services qui notifient se lancent un par un, sans écraser le démarrage
            let others = ordered.filter { $0.id != selectedID && $0.wantsNotifications && $0.notifications }
            for (i, a) in others.enumerated() {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2 + Double(i) * 1.5) { [weak self] in self?.sessions[a.id]?.wake() }
            }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.tick() } }
        recount()
        // retour devant la fenêtre (appli réactivée, fenêtre clé ou désiconifiée, Mac réveillé) : la page montrée, endormie entre-temps, se réveille
        let nc = NotificationCenter.default
        for n in [NSApplication.didBecomeActiveNotification, NSWindow.didBecomeKeyNotification, NSWindow.didDeminiaturizeNotification, NSWindow.didChangeOcclusionStateNotification] {
            nc.addObserver(forName: n, object: nil, queue: .main) { [weak self] note in
                MainActor.assumeIsolated {
                    if let w = note.object as? NSWindow, w !== Presence.shared.mainWindow { return }
                    self?.wakeShown()
                }
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { MainActor.assumeIsolated { self?.wakeShown() } }
        }
    }

    /// Réveille ce que la fenêtre montre (le compte choisi et les colonnes), si elle est visible.
    func wakeShown() {
        guard mainWindowVisible else { return }
        for id in ColumnsCenter.shared.visibleIDs.union(selectedID.map { [$0] } ?? []) {
            guard let s = sessions[id], !s.isLoaded else { continue }
            s.lastActive = Date()
            s.wake()
        }
    }

    func scheduleSave() {
        guard !DemoMode.enabled else { return }
        saveWork?.cancel()
        let w = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.save() } }
        saveWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: w)
    }

    func save() {
        guard !DemoMode.enabled else { return }
        try? FileManager.default.createDirectory(at: Paths.support, withIntermediateDirectories: true)
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? enc.encode(StoreFile(accounts: accounts, selected: selectedID ?? lastServiceID)) { try? d.write(to: Paths.accountsFile, options: .atomic) }
    }

    private func makeSession(_ a: Account) {
        let s = ServiceSession(account: a)
        s.onStructure = { [weak self] in self?.structureTick += 1 }
        s.onUnread = { [weak self] in self?.recount() }
        s.onAccountChange = { [weak self, weak s] in
            guard let self, let s, let i = self.accounts.firstIndex(where: { $0.id == s.id }) else { return }
            self.accounts[i] = s.account
            self.scheduleSave()
        }
        sessions[a.id] = s
    }

    func recount() {
        totalUnread = sessions.values.reduce(0) { $0 + $1.unread }
        Presence.shared.refresh()
    }

    // MARK: sélection

    /// `launch` : choix volontaire de l'utilisateur (clic, ⌘K, ⌘chiffre) ; une application externe est alors lancée ou mise au premier plan.
    func select(_ id: UUID, launch: Bool = false) {
        guard let s = sessions[id] else { return }
        let cols = ColumnsCenter.shared
        if cols.on, s.isApp { cols.exit() }              // une application externe n'a jamais de colonne : retour à une seule page
        if cols.on { cols.place(id, launch: launch) }    // une colonne devient active et se montre ; sinon, la colonne de passage
        selectedID = id
        lastServiceID = id
        selectedDigestID = nil
        if launch { currentPersonID = nil }          // un service choisi directement : la capsule de la personne s'efface
        else if cols.on { currentPersonID = cols.person(in: id) }          // la colonne active porte sa personne
        s.lastActive = Date()
        s.wake()
        if launch, s.isApp { s.launchApp() }
        scheduleSave()
        FeedCenter.shared.selectionChanged()
        LockCenter.shared.selectionChanged()          // « En quittant le compte » : l'ancien se referme
    }

    /// Le segment Personnes | Services. Passer à Services sans compte choisi rouvre le dernier service.
    func switchView(_ v: PeopleView) {
        guard v != sidebarView else { return }
        withAnimation(M.spring) { sidebarView = v }
        if v == .services, selectedID == nil, let id = lastServiceID ?? ordered.first?.id { select(id) }
    }

    func selectIndex(_ n: Int) { let o = ordered; if o.indices.contains(n) { select(o[n].id, launch: true) } }
    func selectNext(_ delta: Int) {
        let o = ordered
        guard !o.isEmpty else { return }
        let i = o.firstIndex { $0.id == selectedID } ?? 0
        select(o[(i + delta + o.count) % o.count].id)
    }

    // MARK: comptes

    @discardableResult
    func add(def: ServiceDef, label: String, url: String?, name: String?, appURL: URL? = nil) -> Account {
        var a = Account(key: def.key, label: label.trimmingCharacters(in: .whitespaces), url: Self.normalized(url), name: name?.trimmingCharacters(in: .whitespaces))
        if def.needsURL, (a.name ?? "").isEmpty { a.name = URL(string: a.url ?? "")?.host?.replacingOccurrences(of: "www.", with: "") ?? "Site" }
        if def.isApp {
            let found = appURL ?? def.bundleID.flatMap { AppLink.installed(bundleID: $0) }
            a.appPath = found?.path
            a.bundleID = found.flatMap { AppLink.bundleID(at: $0) } ?? def.bundleID
            if def.key == "app" { a.name = found.map { AppLink.displayName(at: $0) } ?? "App" }
        }
        accounts.append(a)
        makeSession(a)
        select(a.id)
        save()
        if accounts.count == 1 { TourCenter.shared.firstAccountAdded() }          // la visite guidée est proposée une fois, après le premier compte
        return a
    }

    static func normalized(_ s: String?) -> String? {
        guard var t = s?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
        if !t.contains("://") { t = "https://" + t }
        guard let u = URL(string: t), u.host?.contains(".") == true else { return nil }
        return u.absoluteString
    }

    func remove(_ id: UUID) {
        guard let s = sessions[id] else { return }
        ColumnsCenter.shared.accountRemoved(id)          // le compte quitte ses colonnes et ses dispositions
        let wasSelected = selectedID == id
        s.hibernate()
        sessions[id] = nil
        accounts.removeAll { $0.id == id }
        PeopleStore.shared.accountRemoved(id)
        if lastServiceID == id { lastServiceID = ordered.first?.id }
        if !s.isApp { Task { try? await Task.sleep(nanoseconds: 600_000_000); try? await WKWebsiteDataStore.remove(forIdentifier: id) } }
        if wasSelected { selectedID = ordered.first?.id; selected?.wake() }
        structureTick += 1
        recount()
        save()
    }

    func update(_ id: UUID, _ change: (inout Account) -> Void) {
        guard let i = accounts.firstIndex(where: { $0.id == id }) else { return }
        let before = accounts[i].feed
        change(&accounts[i])
        sessions[id]?.update(accounts[i])
        if before != accounts[i].feed { FeedCenter.shared.modeChanged(id) }
        scheduleSave()
    }

    /// Pose (ou retire) l'exception du calme d'un compte ; les exceptions se rangent dans l'ordre où elles ont été posées.
    func setCalm(_ id: UUID, _ rule: CalmRule?, since: Date = Date()) {
        update(id) { a in
            if rule == nil { a.calmSince = nil } else if a.calm == nil || a.calmSince == nil { a.calmSince = since }
            a.calm = rule
        }
        PeopleStore.shared.changed()
        CalmCenter.shared.refresh()
    }

    func move(_ id: UUID, before target: UUID) {
        guard id != target, let from = accounts.firstIndex(where: { $0.id == id }), let to0 = accounts.firstIndex(where: { $0.id == target }),
              accounts[from].category == accounts[to0].category else { return }
        let a = accounts.remove(at: from)
        let to = accounts.firstIndex { $0.id == target } ?? accounts.endIndex
        accounts.insert(a, at: to)
        scheduleSave()
    }

    func nudge(_ id: UUID, up: Bool) {
        guard let a = accounts.first(where: { $0.id == id }) else { return }
        let same = accounts.filter { $0.category == a.category }
        guard let i = same.firstIndex(where: { $0.id == id }) else { return }
        let j = up ? i - 1 : i + 1
        guard same.indices.contains(j) else { return }
        if up { move(id, before: same[j].id) } else { move(same[j].id, before: id) }
    }

    func eraseAllData() {
        Task { for a in accounts { await sessions[a.id]?.eraseData() }; selected?.wake() }
    }

    // MARK: veille

    func tick() {
        memoryTick += 1
        PeopleStore.shared.minuteTick()
        guard defaults.bool(forKey: "hibernate") else { return }
        let limit = Double(max(1, defaults.integer(forKey: "hibernateMinutes"))) * 60
        let keep = defaults.bool(forKey: "keepAwake")
        let shown = ColumnsCenter.shared.visibleIDs          // les colonnes et le passage comptent comme le compte choisi
        for s in sessions.values where s.isLoaded {
            if s.id == selectedID || shown.contains(s.id), mainWindowOnScreen { s.lastActive = Date(); continue }          // une page à l'écran ne s'endort jamais, même appli inactive
            if Glance.shared.lent.contains(s.id) { s.lastActive = Date(); continue }          // prêtée au coup d'œil : ne s'endort jamais
            if keep, s.account.wantsNotifications, s.account.notifications { continue }
            if Date().timeIntervalSince(s.lastActive) > limit { s.hibernate() }
        }
    }

    func hibernateIdle() {
        let shown = ColumnsCenter.shared.visibleIDs
        for s in sessions.values where s.isLoaded && s.id != selectedID && !shown.contains(s.id) && !Glance.shared.lent.contains(s.id) { s.hibernate() }
        if !mainWindowVisible {
            for id in shown.union(selectedID.map { [$0] } ?? []) where !Glance.shared.lent.contains(id) { sessions[id]?.hibernate() }
        }
    }

    func toggleSidebar() { withAnimation(M.spring) { sidebarHidden.toggle() } }
}

// MARK: - Fil d'actualité : réglages, journal, séance minutée (refonte, étape 2)

/// Séance minutée : un seul à la fois, attachée à un compte (durée accordée et secondes écoulées).
struct FeedSession: Equatable {
    let accountID: UUID
    let granted: Int
    var elapsed = 0
    var remaining: Int { max(0, granted - elapsed) }
}

/// Le jour et la semaine du journal (le lundi d'abord). En démonstration, `SOCIALS_DEMO_TODAY=aaaa-mm-jj` fixe le jour.
enum FeedClock {
    static var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.firstWeekday = 2; c.minimumDaysInFirstWeek = 4; return c }
    static var now: Date {
        if DemoMode.enabled, let t = ProcessInfo.processInfo.environment["SOCIALS_DEMO_TODAY"] {
            let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH:mm"
            if let d = f.date(from: t + " 12:00") { return d }
        }
        return Date()
    }
    static func key(_ d: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    /// 0 = lundi … 6 = dimanche.
    static func weekdayIndex(_ d: Date) -> Int { (calendar.component(.weekday, from: d) + 5) % 7 }
    static func monday(of d: Date) -> Date { calendar.startOfDay(for: calendar.date(byAdding: .day, value: -weekdayIndex(d), to: d)!) }
    /// Initiales des jours, lundi d'abord, dans la langue de l'appli.
    static var initials: [String] {
        var c = calendar; c.locale = L.locale
        let s = c.veryShortStandaloneWeekdaySymbols
        return [1, 2, 3, 4, 5, 6, 0].map { s[$0] }
    }
}

/// Réglages communs du fil (préférences). En démonstration, valeurs de la maquette.
enum FeedPrefs {
    static let durations = [5, 10, 15, 30]
    static let limits = [10, 20, 30, 45, 60, 0]
    static var demoOffDays: Set<Int>?
    private static var d: UserDefaults { .standard }

    static var duration: Int {
        get { if DemoMode.enabled { return 10 }; let v = d.integer(forKey: "feedDuration"); return durations.contains(v) ? v : 10 }
        set { d.set(newValue, forKey: "feedDuration") }
    }
    /// Minutes par jour, tous réseaux confondus ; 0 : aucune limite.
    static var dailyLimit: Int {
        get { if DemoMode.enabled { return 20 }; let v = d.integer(forKey: "feedDailyLimit"); return limits.contains(v) ? v : 20 }
        set { d.set(newValue, forKey: "feedDailyLimit") }
    }
    /// Jours sans fil, 0 = lundi … 6 = dimanche.
    static var offDays: Set<Int> {
        get {
            if DemoMode.enabled { return demoOffDays ?? [] }
            return Set((d.string(forKey: "feedOffDays") ?? "").split(separator: ",").compactMap { Int($0) }.filter { (0...6).contains($0) })
        }
        set { d.set(newValue.sorted().map(String.init).joined(separator: ","), forKey: "feedOffDays") }
    }
    static var tipShown: Bool {
        get { if DemoMode.enabled { return DemoMode.feedState != "tip" }; return d.bool(forKey: "feedTipShown") }
        set { if !DemoMode.enabled { d.set(newValue, forKey: "feedTipShown") } }
    }
}

@MainActor
final class FeedCenter: ObservableObject {
    static let shared = FeedCenter()

    enum Block { case limit, offDay }

    @Published private(set) var session: FeedSession?
    /// Compte dont le fil est voilé (temps écoulé, F4) et durée de la séance finie.
    @Published private(set) var veil: UUID?
    @Published private(set) var veilMinutes = 10
    /// Compteur qui rafraîchit les vues à chaque seconde, à chaque changement de journal ou de réglage.
    @Published private(set) var tick = 0

    /// `--feed-fast` : une minute passe en une seconde (vérification du décompte sans attendre).
    let fast = CommandLine.arguments.contains("--feed-fast")
    /// Essais : le décompte est figé (états posés par `--feed`).
    var frozen = false

    private var log: [String: Int] = [:]
    private var timer: Timer?
    private var lastSave = Date.distantPast
    private var minuteShown = false

    private init() {
        if !DemoMode.enabled, let raw = UserDefaults.standard.dictionary(forKey: "feedLog") {
            for (k, v) in raw { if let n = v as? Int { log[k] = n } else if let n = v as? Double { log[k] = Int(n) } }
        }
    }

    // MARK: journal

    var usedToday: Int { log[FeedClock.key(FeedClock.now)] ?? 0 }
    func seconds(on date: Date) -> Int { log[FeedClock.key(date)] ?? 0 }
    var limitSeconds: Int? { let m = FeedPrefs.dailyLimit; return m > 0 ? m * 60 : nil }
    var remainingToday: Int? { limitSeconds.map { max(0, $0 - usedToday) } }
    var isOffDay: Bool { FeedPrefs.offDays.contains(FeedClock.weekdayIndex(FeedClock.now)) }
    var limitReached: Bool { (remainingToday ?? 1) <= 0 }
    /// Pourquoi le fil ne s'ouvre pas : jour sans fil, ou moins de 5 minutes à la limite (la plus courte durée proposée).
    var block: Block? {
        if isOffDay { return .offDay }
        if let r = remainingToday, r < 300 { return .limit }
        return nil
    }
    /// « Encore 5 minutes » : seulement s'il reste au moins 5 minutes (ou sans limite).
    var canExtend: Bool { (remainingToday ?? 300) >= 300 }

    func setDemoLog(todaySeconds: Int) {
        guard DemoMode.enabled else { return }
        let now = FeedClock.now, cal = FeedClock.calendar
        let thisWeek = [25, 20, 30, 15, 0, 0, 0].map { $0 * 60 }, lastWeek = [40, 35, 40, 30, 20, 10, 0].map { $0 * 60 }
        log = [:]
        let idx = FeedClock.weekdayIndex(now)
        for back in 1...13 {
            guard let d = cal.date(byAdding: .day, value: -back, to: now) else { continue }
            let i = FeedClock.weekdayIndex(d)
            log[FeedClock.key(d)] = back <= idx ? thisWeek[i] : lastWeek[i]
        }
        log[FeedClock.key(now)] = todaySeconds
        tick += 1
    }

    func persist() {
        lastSave = Date()
        guard !DemoMode.enabled else { return }
        let cut = FeedClock.key(Calendar.current.date(byAdding: .day, value: -15, to: Date())!)
        log = log.filter { $0.key >= cut }
        UserDefaults.standard.set(log, forKey: "feedLog")
    }

    func prefsChanged() { tick += 1 }

    // MARK: ce qui est à l'écran

    private var windowOnScreen: Bool {
        guard let w = Presence.shared.mainWindow else { return false }
        if DemoMode.enabled || ProcessInfo.processInfo.environment["SOCIALS_FEED_ALWAYS"] == "1" { return true }   // essais : la fenêtre est derrière les autres
        return w.isVisible && !w.isMiniaturized && w.occlusionState.contains(.visible)
    }

    /// Le compte dont le fil est à l'écran : choisi, fenêtre visible, et séance minutée en cours ou mode libre sur un chemin du fil.
    private var onScreenSession: ServiceSession? {
        let m = AppModel.shared
        guard windowOnScreen, let s = m.selected, !s.isApp else { return nil }
        if let ses = session, ses.accountID == s.id { return s }
        if s.account.feed == .open, s.onFeedPath { return s }
        return nil
    }

    private var needsTimer: Bool {
        if session != nil { return true }
        if let s = AppModel.shared.selected, s.account.feed == .open, s.onFeedPath { return true }
        return false
    }

    /// Démarre ou arrête la minuterie d'une seconde : elle ne tourne que s'il y a quelque chose à compter.
    func evaluate() {
        if needsTimer, timer == nil {
            let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.tickSecond() } }
            RunLoop.main.add(t, forMode: .common)
            timer = t
        } else if !needsTimer, let t = timer {
            t.invalidate(); timer = nil
            persist()
        }
        tick += 1
    }

    private func tickSecond() {
        guard !frozen, let s = onScreenSession else {
            Browser.debug("décompte à l'arrêt : fenêtre à l'écran \(windowOnScreen), compte choisi \(AppModel.shared.selected?.account.displayName ?? "aucun")")
            return
        }
        let step = fast ? 60 : 1
        log[FeedClock.key(FeedClock.now), default: 0] += step
        if var ses = session, ses.accountID == s.id {
            ses.elapsed += step
            session = ses
            if ses.remaining <= 0 { expire(ses) }
            else if ses.remaining <= 60, !minuteShown { minuteShown = true; FeedBubbles.shared.show(.minute(s.id)) }
        }
        tick += 1
        if Date().timeIntervalSince(lastSave) > 10 { persist() }
    }

    // MARK: séance

    /// Ouvre une séance sur le fil du compte (F2 « Ouvrir le fil », F5 « Ouvrir 5 minutes quand même », F4 « Encore 5 minutes »).
    func start(_ id: UUID, minutes: Int) {
        guard let s = AppModel.shared.sessions[id] else { return }
        FeedBubbles.shared.dismiss()
        if veil != nil { clearVeil(reload: false) }
        session = FeedSession(accountID: id, granted: minutes * 60)
        minuteShown = false
        Browser.debug("séance ouverte : \(minutes) min")
        AppModel.shared.select(id)
        s.openFeed()
        evaluate()
    }

    /// Fin de séance : clic sur « Messages » (fin anticipée, le temps non utilisé n'est pas compté), veille du compte, changement de mode.
    func end(_ id: UUID, reopenMessages: Bool) {
        if veil == id { clearVeil(reload: reopenMessages); return }
        guard let ses = session, ses.accountID == id else { return }
        Browser.debug("séance finie avant l'heure : \(ses.elapsed) s comptées sur \(ses.granted)")
        session = nil
        persist()
        if reopenMessages { AppModel.shared.sessions[id]?.loadMessages() }
        FeedBubbles.shared.dismiss()
        evaluate()
    }

    /// Le temps est écoulé : voile flou, vidéos et sons en pause (F4).
    private func expire(_ ses: FeedSession) {
        session = nil
        veilMinutes = ses.granted / 60
        veil = ses.accountID
        Browser.debug("temps écoulé : voile, \(usedToday) s comptées aujourd'hui")
        persist()
        AppModel.shared.sessions[ses.accountID]?.suspendMedia(true)
        FeedBubbles.shared.dismiss()
        evaluate()
    }

    private func clearVeil(reload: Bool) {
        guard let id = veil else { return }
        veil = nil
        let s = AppModel.shared.sessions[id]
        s?.suspendMedia(false)
        if reload { s?.loadMessages() }
        evaluate()
    }

    func extendFromVeil() {
        guard let id = veil, canExtend else { return }
        clearVeil(reload: false)
        Browser.debug("encore 5 minutes")
        session = FeedSession(accountID: id, granted: 300)
        minuteShown = false
        evaluate()
    }

    func backFromVeil() { Browser.debug("retour aux messages"); clearVeil(reload: true) }

    // MARK: gestes

    /// Segment « Messages » de la capsule.
    func tapMessages(_ id: UUID) {
        FeedBubbles.shared.dismiss()
        if veil == id { backFromVeil(); return }
        if session?.accountID == id { end(id, reopenMessages: true); return }
        AppModel.shared.sessions[id]?.loadMessages()
    }

    /// Segment « Fil », « Ouvrir le fil… », ou une adresse du fil bloquée dans la page : la bulle F2, ou F5 si le fil est fermé pour aujourd'hui.
    func requestOpen(_ id: UUID, toggle: Bool = false) {
        guard let a = AppModel.shared.accounts.first(where: { $0.id == id }), a.feed == .timed else { return }
        if session?.accountID == id { AppModel.shared.sessions[id]?.openFeed(); return }
        let k: FeedBubbleKind = block.map { .limit(id, offDay: $0 == .offDay) } ?? .choose(id)
        if toggle, FeedBubbles.shared.kind == k { FeedBubbles.shared.dismiss() } else { FeedBubbles.shared.show(k) }
    }

    // MARK: événements

    func selectionChanged() {
        evaluate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.showTipIfNeeded() }
    }

    /// F1 : à la première sélection d'un réseau minuté, l'astuce.
    func showTipIfNeeded() {
        guard !FeedPrefs.tipShown, !TourCenter.shared.active, !(DemoMode.enabled && DemoMode.feedState != "tip"),
              let s = AppModel.shared.selected, s.account.feed == .timed, AppModel.shared.mainWindowVisible,
              session == nil, veil == nil, FeedBubbles.shared.kind == nil else { return }
        FeedPrefs.tipShown = true
        FeedBubbles.shared.show(.tip(s.id))
    }

    /// Le compte s'est mis en veille ou a été retiré.
    func sessionGone(_ id: UUID) {
        if session?.accountID == id { session = nil; persist() }
        if veil == id { veil = nil }
        evaluate()
    }

    func modeChanged(_ id: UUID) {
        let mode = AppModel.shared.accounts.first { $0.id == id }?.feed
        if mode != .timed {
            if session?.accountID == id { session = nil; persist() }
            if veil == id { clearVeil(reload: mode != .open) }
            FeedBubbles.shared.dismiss()
        }
        AppModel.shared.sessions[id]?.feedModeChanged()
        evaluate()
    }

    func quit() { persist() }

    // MARK: états de démonstration (`--feed`)

    /// Pose l'état d'un écran de la refonte sur le compte choisi, sans réseau ni écriture sur le disque.
    func applyDemo(_ state: String) {
        guard DemoMode.enabled, let id = AppModel.shared.selectedID else { return }
        frozen = state != "run"
        switch state {
        case "tip", "choose":
            setDemoLog(todaySeconds: 300)
            FeedBubbles.shared.show(state == "tip" ? .tip(id) : .choose(id))
        case "minute":
            setDemoLog(todaySeconds: 14 * 60)
            session = FeedSession(accountID: id, granted: 600, elapsed: 542)
            minuteShown = true
            evaluate()
            FeedBubbles.shared.show(.minute(id))
        case "run":
            setDemoLog(todaySeconds: 300)
            session = FeedSession(accountID: id, granted: 180)
            evaluate()
        case "done":
            setDemoLog(todaySeconds: 15 * 60)
            expire(FeedSession(accountID: id, granted: 600, elapsed: 600))
        case "limit":
            setDemoLog(todaySeconds: 20 * 60)
            FeedBubbles.shared.show(.limit(id, offDay: false))
        case "off":
            FeedPrefs.demoOffDays = [FeedClock.weekdayIndex(FeedClock.now)]
            setDemoLog(todaySeconds: 5 * 60)
            FeedBubbles.shared.show(.limit(id, offDay: true))
        case "closed":
            setDemoLog(todaySeconds: 5 * 60)
            FeedBubbles.shared.show(.closed(id))
        case "balance":
            FeedPrefs.demoOffDays = [6]
            setDemoLog(todaySeconds: 15 * 60)
        default:
            setDemoLog(todaySeconds: 5 * 60)
        }
    }

    /// Actions d'essai (`--feed-act nom@secondes,…`) : rejouent un clic sans souris (open, more, back, early, choose).
    func demoAct(_ name: String) {
        guard let id = AppModel.shared.selectedID else { return }
        if name.hasPrefix("click_") || name == "esc" { FeedBubbles.shared.simulate(name); return }
        switch name {
        case "open": start(id, minutes: 3)
        case "more": extendFromVeil()
        case "back": backFromVeil()
        case "early": end(id, reopenMessages: true)
        case "choose": requestOpen(id)
        case "fil": requestOpen(id, toggle: true)
        case "messages": tapMessages(id)
        case "dismiss": FeedBubbles.shared.dismiss()
        default: break
        }
    }
}
