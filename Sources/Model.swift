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
    @Published var showQuick = false
    @Published var langTick = 0
    /// Infobulle du panneau en icônes seules (survol d'une tuile).
    @Published var railTip: RailTip?
    @Published var dnd: Bool { didSet { defaults.set(dnd, forKey: "dnd"); Presence.shared.refresh() } }
    /// Barre latérale réduite aux icônes (choix des réglages) ; `sidebarHidden` : barre entièrement masquée (bouton de la barre d'outils).
    @Published var compact: Bool { didSet { defaults.set(compact, forKey: "sidebarCompact") } }
    @Published var sidebarHidden: Bool { didSet { defaults.set(sidebarHidden, forKey: "sidebarHidden") } }

    private var saveWork: DispatchWorkItem?
    private var timer: Timer?
    private var lastLang = L.lang
    private var lastMode = ""

    var mainWindowVisible: Bool { Presence.shared.mainWindow?.isVisible ?? false }
    var selected: ServiceSession? { selectedID.flatMap { sessions[$0] } }

    private init() {
        dnd = defaults.bool(forKey: "dnd")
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
        selectedID = file.selected.flatMap { id in accounts.contains { $0.id == id } ? id : nil } ?? ordered.first?.id
        if DemoMode.enabled { DemoMode.decorate(self) }
        selected?.wake()
        if !DemoMode.enabled {
            // les services qui notifient se lancent un par un, sans écraser le démarrage
            let others = ordered.filter { $0.id != selectedID && $0.wantsNotifications && $0.notifications }
            for (i, a) in others.enumerated() {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2 + Double(i) * 1.5) { [weak self] in self?.sessions[a.id]?.wake() }
            }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.tick() } }
        recount()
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
        if let d = try? enc.encode(StoreFile(accounts: accounts, selected: selectedID)) { try? d.write(to: Paths.accountsFile, options: .atomic) }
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
        selectedID = id
        s.lastActive = Date()
        s.wake()
        if launch, s.isApp { s.launchApp() }
        scheduleSave()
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
        let wasSelected = selectedID == id
        s.hibernate()
        sessions[id] = nil
        accounts.removeAll { $0.id == id }
        if !s.isApp { Task { try? await Task.sleep(nanoseconds: 600_000_000); try? await WKWebsiteDataStore.remove(forIdentifier: id) } }
        if wasSelected { selectedID = ordered.first?.id; selected?.wake() }
        structureTick += 1
        recount()
        save()
    }

    func update(_ id: UUID, _ change: (inout Account) -> Void) {
        guard let i = accounts.firstIndex(where: { $0.id == id }) else { return }
        change(&accounts[i])
        sessions[id]?.update(accounts[i])
        scheduleSave()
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
        guard defaults.bool(forKey: "hibernate") else { return }
        let limit = Double(max(1, defaults.integer(forKey: "hibernateMinutes"))) * 60
        let keep = defaults.bool(forKey: "keepAwake")
        for s in sessions.values where s.isLoaded {
            if s.id == selectedID, mainWindowVisible, NSApp.isActive { s.lastActive = Date(); continue }
            if keep, s.account.wantsNotifications, s.account.notifications { continue }
            if Date().timeIntervalSince(s.lastActive) > limit { s.hibernate() }
        }
    }

    func hibernateIdle() {
        for s in sessions.values where s.isLoaded && s.id != selectedID { s.hibernate() }
        if !mainWindowVisible { selected?.hibernate() }
    }

    func toggleSidebar() { withAnimation(M.spring) { sidebarHidden.toggle() } }
}
