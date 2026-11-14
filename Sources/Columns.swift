// SOCiALS — côte à côte (refonte, étape 7) : plusieurs services ouverts en colonnes au format téléphone, une colonne de passage à droite,
// des dispositions enregistrées sous un nom. Tout vit dans `WebHostView` (le seul moyen de passer au-dessus des vues WebKit) :
// une vue de défilement horizontale, une `ColumnView` par colonne, la colonne de passage, la zone de dépôt.
import AppKit
import Combine
import SwiftUI
import WebKit

// MARK: - Données

struct ColumnLayout: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var accounts: [UUID]
}

@MainActor
final class ColumnsVisibility: ObservableObject {
    static let shared = ColumnsVisibility()
    @Published var values: [UUID: CGFloat] = [:]
}

/// Une personne sans colonne s'ouvre dans une colonne de passage, ou fait sortir du côte à côte.
enum ColumnsPersonOpens: String { case passing, single }

/// Les préférences du côte à côte. En démonstration, rien n'est écrit dans les préférences de Stéphan : un dictionnaire en mémoire les remplace
/// (il se relit avec l'essai `relaunch`).
enum ColumnsStore {
    nonisolated(unsafe) private static var memory: [String: Any] = [:]
    static func get(_ key: String) -> Any? { DemoMode.enabled ? memory[key] : UserDefaults.standard.object(forKey: key) }
    static func set(_ key: String, _ value: Any?) {
        if DemoMode.enabled { memory[key] = value } else if let value { UserDefaults.standard.set(value, forKey: key) } else { UserDefaults.standard.removeObject(forKey: key) }
    }
    static func ids(_ key: String) -> [UUID] { ((get(key) as? [String]) ?? []).compactMap(UUID.init(uuidString:)) }
    static func setIDs(_ key: String, _ ids: [UUID]) { set(key, ids.map(\.uuidString)) }
}

// MARK: - Le centre du côte à côte

@MainActor
final class ColumnsCenter: ObservableObject {
    static let shared = ColumnsCenter()

    static let gap: CGFloat = 8
    static let minColumn: CGFloat = 340
    static let maxMeasured: CGFloat = 760
    static let passingWidth: CGFloat = 392
    static let headerHeight: CGFloat = 44

    @Published private(set) var on = false
    /// Les comptes en colonnes, de gauche à droite.
    @Published private(set) var columns: [UUID] = []
    /// La colonne de passage (une seule) et la personne qu'elle montre.
    @Published private(set) var passing: UUID?
    @Published private(set) var passingPerson: UUID?
    /// La personne affichée dans l'en-tête de chaque colonne.
    @Published var personByColumn: [UUID: UUID] = [:]
    @Published private(set) var layouts: [ColumnLayout] = []
    @Published private(set) var activeLayoutID: UUID?
    /// Le service qu'on est en train de glisser (début du glisser : `.onDrag`).
    @Published var dragging: UUID? { didSet { WebHostView.current?.syncDrop(dragging: dragging) } }          // la zone de dépôt se pose tout de suite
    /// Essais : l'en-tête de cette colonne montre sa croix, comme au survol (D1).
    var demoHover: UUID? { didSet { objectWillChange.send() } }
    /// La part visible (0 à 1) de chaque colonne : l'opacité des vignettes de la capsule (objet à part : un défilement ne remet pas la fenêtre en page).
    var visibility: [UUID: CGFloat] { ColumnsVisibility.shared.values }
    @Published var maxColumns = 4 { didSet { ColumnsStore.set("columnsMax", maxColumns) } }
    @Published var personOpens = ColumnsPersonOpens.passing { didSet { ColumnsStore.set("columnsPersonOpens", personOpens.rawValue) } }
    @Published var railOn = true { didSet { ColumnsStore.set("columnsRail", railOn); if on { applyRail() } } }
    /// La largeur minimale mesurée de chaque compte (voir `WebHostView.measure`) : une mesure par compte et par lancement.
    var minWidth: [UUID: CGFloat] = [:]
    /// La dernière disposition, que ⌥⌘C rouvre.
    private(set) var last: [UUID] = []
    /// La colonne qui était active avant l'ouverture du passage.
    private var activeBeforePassing: UUID?

    var visibleIDs: Set<UUID> { on ? Set(columns).union(passing.map { [$0] } ?? []) : [] }
    var isFull: Bool { columns.count >= maxColumns }

    private init() {
        if let v = ColumnsStore.get("columnsMax") as? Int, (2...4).contains(v) { maxColumns = v }
        if let v = ColumnsStore.get("columnsPersonOpens") as? String, let o = ColumnsPersonOpens(rawValue: v) { personOpens = o }
        if let v = ColumnsStore.get("columnsRail") as? Bool { railOn = v }
        if let d = ColumnsStore.get("columnsMinWidth") as? [String: Double] {
            for (k, v) in d { if let id = UUID(uuidString: k) { minWidth[id] = CGFloat(v) } }
        }
        last = ColumnsStore.ids("columnsLast")
        if let d = ColumnsStore.get("columnsLayouts") as? Data, let l = try? JSONDecoder().decode([ColumnLayout].self, from: d) { layouts = l }
        activeLayoutID = (ColumnsStore.get("columnsActiveLayout") as? String).flatMap(UUID.init(uuidString:))
    }

    // MARK: lecture

    private var model: AppModel { AppModel.shared }
    func account(_ id: UUID) -> Account? { model.accounts.first { $0.id == id } }
    /// Les comptes qui peuvent aller en colonne : les services web (jamais les applications externes).
    var webAccounts: [Account] { model.ordered.filter { !$0.isApp } }
    var canEnter: Bool { webAccounts.count >= 2 }
    /// Les services web sans colonne (le menu du « + »).
    var addable: [Account] { webAccounts.filter { !columns.contains($0.id) && $0.id != passing } }
    func isColumn(_ id: UUID) -> Bool { on && (columns.contains(id) || passing == id) }
    func person(in id: UUID) -> UUID? { id == passing ? passingPerson : personByColumn[id] }

    /// La disposition enregistrée qui correspond aux colonnes (la courante d'abord).
    var matchingLayout: ColumnLayout? {
        layouts.first { $0.id == activeLayoutID && $0.accounts == columns } ?? layouts.first { $0.accounts == columns }
    }
    var layoutName: String { matchingLayout?.name ?? L.t("cols.side") }

    var stateLine: String {
        let m = model
        func key(_ id: UUID?) -> String { id.flatMap { account($0) }.map { $0.key + ($0.label.isEmpty ? "" : "·" + $0.label) } ?? "-" }
        let w = WebHostView.current?.columnWidths ?? []
        return "colonnes \(on ? columns.map { key($0) }.joined(separator: ",") : "aucune") · active \(key(m.selectedID)) · passage \(key(passing))"
            + (passingPerson.flatMap { PeopleStore.shared.person($0)?.displayName }.map { " (\($0))" } ?? "")
            + " · largeurs \(w.map { String(Int($0)) }.joined(separator: ","))"
            + " · défilement \(Int(WebHostView.current?.scrollX ?? 0))"
            + " · rail \(m.railForced ? "forcé" : m.compact ? "réglage" : "non") · sidebarCompact \(UserDefaults.standard.bool(forKey: "sidebarCompact")) · disposition \(layoutName)"
    }

    // MARK: largeurs (D1, D4, D5)

    /// `mins` : le minimum de chaque colonne. Si elles tiennent, elles se partagent la place à égalité (au moins leur minimum, les pixels d'arrondi
    /// à la dernière) ; sinon chacune garde son minimum et la zone défile.
    static func widths(mins: [CGFloat], total: CGFloat) -> [CGFloat] {
        let n = CGFloat(mins.count)
        guard n > 0 else { return [] }
        let space = total - (n - 1) * gap
        if mins.reduce(0, +) > space { return mins }
        // t tel que la somme des max(min, t) vaille `space`
        let sorted = mins.sorted()
        var t = space / n
        var fixed: CGFloat = 0
        var free = n
        for m in sorted {
            if m > t { fixed += m; free -= 1; t = free > 0 ? (space - fixed) / free : t } else { break }
        }
        var out = mins.map { max($0, t).rounded(.down) }
        out[out.count - 1] += space - out.reduce(0, +)
        return out
    }

    func minimum(_ id: UUID) -> CGFloat { max(Self.minColumn, min(Self.maxMeasured, minWidth[id] ?? 0)) }

    func setMinWidth(_ id: UUID, _ w: CGFloat) {
        minWidth[id] = min(Self.maxMeasured, w)
        if !DemoMode.enabled { ColumnsStore.set("columnsMinWidth", Dictionary(uniqueKeysWithValues: minWidth.map { ($0.key.uuidString, Double($0.value)) })) }
        WebHostView.current?.relayoutColumns(animated: true)
    }

    // MARK: entrer, sortir (D2, D7)

    /// Les comptes que ⌥⌘C rouvre : la dernière disposition, sinon le compte affiché puis le compte web le plus récemment actif.
    func startingColumns() -> [UUID] {
        let web = Set(webAccounts.map(\.id))
        var list = last.filter { web.contains($0) }
        if list.count < 2 {
            list = []
            if let s = model.selectedID, web.contains(s) { list.append(s) }
            let recent = webAccounts.filter { !list.contains($0.id) }.sorted { (model.sessions[$0.id]?.lastActive ?? .distantPast) > (model.sessions[$1.id]?.lastActive ?? .distantPast) }
            list += recent.prefix(max(0, 2 - list.count)).map(\.id)
        }
        return Array(list.prefix(maxColumns))
    }

    func toggle() { if on { exit() } else { enter() } }

    func enter(_ ids: [UUID]? = nil, active: UUID? = nil, animated: Bool = true) {
        guard !on else { return }
        let web = Set(webAccounts.map(\.id))
        var list: [UUID] = []
        for id in (ids ?? startingColumns()) where web.contains(id) && !list.contains(id) { list.append(id) }
        guard list.count >= 2 else { return }
        list = Array(list.prefix(max(maxColumns, 2)))
        let shown = model.currentPerson?.id
        let act = active.flatMap { list.contains($0) ? $0 : nil } ?? model.selectedID.flatMap { list.contains($0) ? $0 : nil } ?? list[0]
        var carried: [UUID: UUID] = [:]
        if let s = model.selectedID, let p = shown, list.contains(s) { carried[s] = p }
        withAnimation(animated ? M.spring : nil) {
            columns = list
            personByColumn = carried
            passing = nil; passingPerson = nil
            on = true
            applyRail()
        }
        for id in list { model.sessions[id]?.lastActive = Date(); model.sessions[id]?.wake() }
        model.select(act)
        if let p = personByColumn[act] { model.currentPersonID = p }
        persist()
        Browser.debug("côte à côte : entrée, \(list.count) colonnes")
    }

    /// Sortir : la colonne active (ou celle de « Afficher seule ») devient la page affichée ; le passage se ferme et le rail forcé se retire.
    func exit(showing: UUID? = nil, animated: Bool = true) {
        guard on else { return }
        let target = showing ?? model.selectedID.flatMap { isColumn($0) ? $0 : nil } ?? columns.first
        let person = target.flatMap { person(in: $0) }
        last = columns
        ColumnsStore.setIDs("columnsLast", last)
        withAnimation(animated ? M.spring : nil) {
            on = false
            columns = []; passing = nil; passingPerson = nil; personByColumn = [:]
            applyRail()          // la disposition courante est gardée : ⌥⌘C rouvre la même
        }
        persist()
        if let t = target { model.select(t); model.currentPersonID = person }
        LockCenter.shared.selectionChanged()
        Browser.debug("côte à côte : sortie")
    }

    private func applyRail() {
        model.railForced = on && railOn && !model.compact
    }

    /// Au lancement : SOCiALS rouvre en côte à côte s'il a été quitté ainsi.
    func restoreOnLaunch() {
        guard ColumnsStore.get("columnsOn") as? Bool == true else { return }
        let ids = ColumnsStore.ids("columns")
        let active = model.lastServiceID
        enter(ids, active: active, animated: false)
    }

    private func persist() {
        ColumnsStore.set("columnsOn", on)
        ColumnsStore.setIDs("columns", columns)
        ColumnsStore.set("columnsActiveLayout", activeLayoutID?.uuidString)
        if on { last = columns; ColumnsStore.setIDs("columnsLast", last) }
    }

    /// Essai `relaunch` : écrit, oublie tout, relit.
    func relaunchForTest() {
        persist()
        let ids = columns, act = model.selectedID
        withAnimation(nil) { on = false; columns = []; passing = nil; passingPerson = nil; personByColumn = [:]; model.railForced = false }
        WebHostView.current?.syncColumns()
        _ = ids; _ = act
        restoreOnLaunch()
    }

    // MARK: les colonnes

    /// Ajoute une colonne (menu du « + », dépôt). `index` : sa place ; sans lui, à droite.
    @discardableResult
    func add(_ id: UUID, at index: Int? = nil) -> Bool {
        guard on, let a = account(id), !a.isApp else { return false }
        if passing == id { return keep(at: index) }
        guard !columns.contains(id), !isFull else { return false }
        withAnimation(M.spring) { columns.insert(id, at: min(max(index ?? columns.count, 0), columns.count)) }
        model.sessions[id]?.lastActive = Date(); model.sessions[id]?.wake()
        model.select(id)
        layoutChanged()
        return true
    }

    func move(_ id: UUID, to index: Int) {
        guard on, let from = columns.firstIndex(of: id) else { return }
        var c = columns; c.remove(at: from)
        c.insert(id, at: min(max(index, 0), c.count))
        guard c != columns else { return }
        withAnimation(M.spring) { columns = c }
        layoutChanged()
    }

    func nudge(_ id: UUID, left: Bool) {
        guard let i = columns.firstIndex(of: id) else { return }
        let j = left ? i - 1 : i + 1
        guard columns.indices.contains(j) else { return }
        move(id, to: j)
    }

    /// Fermer une colonne ; l'avant-dernière fait sortir du côte à côte, sur la colonne restante.
    func remove(_ id: UUID) {
        guard on, columns.contains(id) else { return }
        let i = columns.firstIndex(of: id) ?? 0
        if columns.count <= 2 { exit(showing: columns.first { $0 != id }); return }
        withAnimation(M.spring) { columns.removeAll { $0 == id }; personByColumn[id] = nil }
        if model.selectedID == id { activate(columns[min(i, columns.count - 1)]) }
        layoutChanged()
        LockCenter.shared.selectionChanged()
    }

    func accountRemoved(_ id: UUID) {
        layouts = layouts.compactMap { var l = $0; l.accounts.removeAll { $0 == id }; return l.accounts.isEmpty ? nil : l }
        saveLayouts()
        minWidth[id] = nil
        guard on else { return }
        personByColumn[id] = nil
        if passing == id { passing = nil; passingPerson = nil }
        if columns.contains(id) { remove(id) }
    }

    private func layoutChanged() {
        if let m = matchingLayout { activeLayoutID = m.id } else { activeLayoutID = nil }
        persist()
    }

    /// Appelé par `AppModel.select` en côte à côte : une colonne existante se montre ; un service sans colonne s'ouvre en colonne de passage.
    func place(_ id: UUID, launch: Bool) {
        if columns.contains(id) { WebHostView.current?.scrollTo(id, animated: true) }
        else if passing != id { openPassing(id, person: nil) }
        if launch { if passing == id { passingPerson = nil } else { personByColumn[id] = nil } }          // un service choisi directement : sa personne s'efface
    }

    /// Un clic dans une colonne (ou une vignette de la capsule) : elle devient active.
    func activate(_ id: UUID) {
        guard on, isColumn(id), id != model.selectedID else { return }
        model.select(id)
    }

    /// Une vignette de la capsule : la colonne défile en vue et devient active.
    func show(_ id: UUID) {
        activate(id)
        WebHostView.current?.scrollTo(id, animated: true)
    }

    // MARK: la colonne de passage (D4)

    /// Ouvre le passage (le compte choisi n'a pas de colonne) ; une seconde ouverture remplace la première, qui rend sa vue web.
    func openPassing(_ id: UUID, person: UUID?) {
        guard on else { return }
        if passing == nil, let s = model.selectedID, columns.contains(s) { activeBeforePassing = s }
        withAnimation(M.spring) { passing = id; passingPerson = person }
        model.sessions[id]?.lastActive = Date(); model.sessions[id]?.wake()
    }

    /// Fait, × ou Échap : rien d'autre ne bouge, et la colonne active redevient la précédente.
    func closePassing() {
        guard on, passing != nil else { return }
        let back = activeBeforePassing.flatMap { columns.contains($0) ? $0 : nil } ?? columns.first
        withAnimation(M.spring) { passing = nil; passingPerson = nil }
        activeBeforePassing = nil
        if let b = back { model.select(b); model.currentPersonID = personByColumn[b] }
        LockCenter.shared.selectionChanged()
    }

    /// Garder : la colonne de passage devient une vraie colonne, à droite (ou à `index`).
    @discardableResult
    func keep(at index: Int? = nil) -> Bool {
        guard on, let id = passing, !isFull else { return false }
        let person = passingPerson
        withAnimation(M.spring) {
            columns.insert(id, at: min(max(index ?? columns.count, 0), columns.count))
            passing = nil; passingPerson = nil
            if let p = person { personByColumn[id] = p }
        }
        activeBeforePassing = nil
        model.select(id)
        layoutChanged()
        return true
    }

    // MARK: aiguillage d'une personne (étape 3)

    /// Ouvrir une personne : colonne de son service (active, en vue), sinon colonne de passage ou une seule page selon le réglage.
    func route(person pid: UUID, account target: UUID) {
        let m = model
        guard on else { m.select(target, launch: true); m.currentPersonID = pid; return }
        if columns.contains(target) {
            personByColumn[target] = pid
            if m.selectedID != target { m.select(target) }
            WebHostView.current?.scrollTo(target, animated: true)
        } else if passing == target {
            passingPerson = pid
            if m.selectedID != target { m.select(target) }
        } else if personOpens == .single {
            exit(showing: target)
            m.select(target, launch: true)
        } else {
            openPassing(target, person: pid)
            m.select(target)
        }
        m.currentPersonID = pid
    }

    /// « Plus tard » d'un en-tête : la bulle « Me le rappeler » s'ancre sous le bouton (repère de la fenêtre depuis le coin haut gauche).
    func showLater(_ person: UUID, below v: NSView?) {
        if let v, let w = v.window {
            let r = v.convert(v.bounds, to: nil)
            FeedAnchors.shared.later = CGRect(x: r.minX, y: w.frame.height - r.maxY, width: r.width, height: r.height)
        }
        FeedBubbles.shared.show(.later(person), in: Presence.shared.mainWindow, target: .later)
    }

    // MARK: dispositions (D6, D7)

    private func saveLayouts() {
        guard !DemoMode.enabled || true else { return }
        ColumnsStore.set("columnsLayouts", try? JSONEncoder().encode(layouts))
        ColumnsStore.set("columnsActiveLayout", activeLayoutID?.uuidString)
    }

    /// Enregistre les colonnes sous ce nom ; un nom déjà pris remplace la disposition.
    func saveLayout(named raw: String) {
        let name = raw.trimmingCharacters(in: .whitespaces)
        guard on, !name.isEmpty else { return }
        if let i = layouts.firstIndex(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) {
            layouts[i].accounts = columns; activeLayoutID = layouts[i].id
        } else {
            let l = ColumnLayout(name: name, accounts: columns); layouts.append(l); activeLayoutID = l.id
        }
        saveLayouts()
    }

    /// Choisir une disposition remplace les colonnes par les siennes (les comptes disparus sont ignorés) et ferme le passage.
    func apply(_ layout: ColumnLayout) {
        let web = Set(webAccounts.map(\.id))
        var ids: [UUID] = []
        for id in layout.accounts where web.contains(id) && !ids.contains(id) { ids.append(id) }
        ids = Array(ids.prefix(max(maxColumns, 2)))
        guard !ids.isEmpty else { return }
        if !on {
            if ids.count < 2 { for a in webAccounts where !ids.contains(a.id) && ids.count < 2 { ids.append(a.id) } }
            enter(ids); activeLayoutID = layout.id; saveLayouts(); return
        }
        if ids.count < 2 { for a in webAccounts where !ids.contains(a.id) && ids.count < 2 { ids.append(a.id) } }
        let act = model.selectedID.flatMap { ids.contains($0) ? $0 : nil } ?? ids[0]
        withAnimation(M.spring) {
            columns = ids
            personByColumn = personByColumn.filter { ids.contains($0.key) }
            passing = nil; passingPerson = nil
            activeLayoutID = layout.id
        }
        for id in ids { model.sessions[id]?.wake() }
        model.select(act)
        persist(); saveLayouts()
        LockCenter.shared.selectionChanged()
    }

    func renameLayout(_ id: UUID, to raw: String) {
        let name = raw.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, let i = layouts.firstIndex(where: { $0.id == id }) else { return }
        layouts[i].name = name
        saveLayouts()
    }

    func deleteLayout(_ id: UUID) {
        layouts.removeAll { $0.id == id }
        if activeLayoutID == id { activeLayoutID = nil }
        saveLayouts()
    }

    /// « Enregistrer la disposition… » : un champ de nom, seulement sur un clic. En essai, `save:` enregistre sans dialogue.
    func promptSaveLayout() {
        guard on else { return }
        let a = NSAlert()
        a.messageText = L.t("cols.layout.save").replacingOccurrences(of: "…", with: "")
        a.informativeText = L.t("cols.layout.text")
        a.addButton(withTitle: L.t("cols.save"))
        a.addButton(withTitle: L.t("common.cancel"))
        let f = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        f.placeholderString = L.t("cols.layout.name")
        f.stringValue = matchingLayout?.name ?? ""
        a.accessoryView = f
        a.window.initialFirstResponder = f
        if a.runCenteredOnAppWindow() == .alertFirstButtonReturn { saveLayout(named: f.stringValue) }
    }

    // MARK: visibilité (vignettes de la capsule)

    func setVisibility(_ v: [UUID: CGFloat]) {
        guard v != ColumnsVisibility.shared.values else { return }
        DispatchQueue.main.async { ColumnsVisibility.shared.values = v }
    }

    // MARK: essais (`--columns-act`)

    /// Essais : les dispositions de la maquette (D6, D7), rien d'écrit dans les préférences.
    func demoReset(layouts l: [ColumnLayout]) { layouts = l; activeLayoutID = l.first?.id }

    func demoAct(_ act: String) {
        let m = model
        func acct(_ k: String) -> Account? {
            let parts = k.split(separator: "·", maxSplits: 1).map(String.init)
            return m.accounts.first { $0.key == parts[0] && (parts.count < 2 || $0.label == parts[1]) }
        }
        let name = act.split(separator: ":", maxSplits: 1).first.map(String.init) ?? act
        let arg = act.contains(":") ? String(act.split(separator: ":", maxSplits: 1)[1]) : ""
        switch name {
        case "enter": enter()
        case "exit": exit()
        case "add":
            let p = arg.split(separator: "@").map(String.init)
            if let a = acct(p[0]) { print("add \(a.key) : \(add(a.id, at: p.count > 1 ? Int(p[1]) : nil))") }
        case "remove": if let a = acct(arg) { remove(a.id) }
        case "move":
            let p = arg.split(separator: "@").map(String.init)
            if let a = acct(p[0]), p.count > 1, let i = Int(p[1]) { move(a.id, to: i) }
        case "person":
            if let p = PeopleStore.shared.people.first(where: { $0.displayName.hasPrefix(arg) }) { PeopleStore.shared.open(p.id) }
        case "key": m.selectIndex((Int(arg) ?? 1) - 1)
        case "keep": print("keep : \(keep())")
        case "done":
            if passing != nil, let p = passingPerson { PeopleStore.shared.done(p); closePassing() }
            else if let id = m.selectedID, let p = person(in: id) { PeopleStore.shared.done(p) }
        case "esc": closePassing()
        case "max": if let n = Int(arg), (2...4).contains(n) { maxColumns = n }
        case "save": saveLayout(named: arg)
        case "apply": if let l = layouts.first(where: { $0.name == arg }) { apply(l) }
        case "scroll": WebHostView.current?.demoScroll(by: CGFloat(Double(arg) ?? 0))
        case "glance":
            if let a = acct(arg) { _ = a; Glance.shared.demoLend(a.id) }
        case "relaunch": relaunchForTest()
        case "later":
            if let id = m.selectedID, let p = person(in: id) { showLater(p, below: ColumnsAnchors.views["later"]?.view) }
        case "mem":
            // l'empreinte des pages éveillées (quatre pages actives à la fois) ; les services hors colonnes doivent rester endormis
            var line: [String] = [], total: UInt64 = 0
            for a in m.ordered {
                guard let wv = m.sessions[a.id]?.webView else { line.append("\(a.key) endormi"); continue }
                let f = MemoryProbe.footprint(of: wv) ?? 0
                total += f
                line.append("\(a.key)\(visibleIDs.contains(a.id) ? "*" : "") \(f / 1_048_576) Mo")
            }
            print("mémoire : \(line.joined(separator: " · ")) · total \(total / 1_048_576) Mo (* = en colonne)")
        case "sleep":
            // veille : les services hors colonnes s'endorment (`AppModel.hibernateIdle`), les colonnes restent éveillées
            m.hibernateIdle()
            print("veille : éveillés \(m.ordered.filter { m.sessions[$0.id]?.isLoaded == true }.map(\.key).joined(separator: ","))")
        default: break
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [self] in print("colonnes · \(act) → \(stateLine)"); fflush(stdout) }
    }
}

// MARK: - Menus (D7)

/// Une entrée de menu qui porte son action.
final class ActionItem: NSMenuItem {
    private var handler: () -> Void
    init(_ title: String, key: String = "", mods: NSEvent.ModifierFlags = .command, checked: Bool = false, enabled: Bool = true, _ handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(fire), keyEquivalent: key)
        keyEquivalentModifierMask = mods
        state = checked ? .on : .off
        isEnabled = enabled
        target = self
    }
    required init(coder: NSCoder) { fatalError() }
    @objc private func fire() { handler() }
}

@MainActor
enum ColumnsMenus {
    /// Le menu ⋯ d'une colonne : Recharger, Afficher seule, Déplacer à gauche et à droite (grisés aux bords), Fermer la colonne.
    static func columnMenu(_ id: UUID) -> NSMenu {
        let c = ColumnsCenter.shared, m = AppModel.shared
        let i = c.columns.firstIndex(of: id)
        let menu = NSMenu()
        menu.addItem(ActionItem(L.t("tb.reload"), key: "r") { m.sessions[id]?.reload(); WebHostView.current?.remeasure(id) })
        menu.addItem(ActionItem(L.t("cols.alone")) { c.exit(showing: id) })
        menu.addItem(.separator())
        menu.addItem(ActionItem(L.t("cols.left"), enabled: i.map { $0 > 0 } ?? false) { c.nudge(id, left: true) })
        menu.addItem(ActionItem(L.t("cols.right"), enabled: i.map { $0 < c.columns.count - 1 } ?? false) { c.nudge(id, left: false) })
        menu.addItem(.separator())
        menu.addItem(ActionItem(L.t("cols.close")) { id == c.passing ? c.closePassing() : c.remove(id) })
        return menu
    }

    /// Le menu des dispositions : les dispositions (la courante cochée), puis Enregistrer… et Gérer….
    static func layoutMenu() -> NSMenu {
        let c = ColumnsCenter.shared
        let menu = NSMenu()
        let cur = c.matchingLayout?.id
        for l in c.layouts { menu.addItem(ActionItem(l.name, checked: l.id == cur) { c.apply(l) }) }
        if !c.layouts.isEmpty { menu.addItem(.separator()) }
        menu.addItem(ActionItem(L.t("cols.layout.save"), enabled: c.on) { c.promptSaveLayout() })
        menu.addItem(ActionItem(L.t("cols.layout.manage")) { AppDelegate.shared?.showSettings(tab: SettingsNav.services) })
        return menu
    }

    /// Les services web sans colonne : un clic en fait une colonne, à droite.
    static func addMenu() -> NSMenu {
        let c = ColumnsCenter.shared
        let menu = NSMenu()
        for a in c.addable { menu.addItem(ActionItem(a.displayName + (a.label.isEmpty ? "" : " · \(a.label)")) { c.add(a.id) }) }
        return menu
    }

    /// Ouvre un menu sous la vue, comme les autres menus de l'appli (jamais `statusItem.menu`).
    static func pop(_ menu: NSMenu, below v: NSView?) {
        guard let v else { return }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: v.isFlipped ? v.bounds.maxY + 4 : -4), in: v)
    }

    /// `--dump-menus` : les entrées, les raccourcis et les états des trois menus de D7.
    static func describe(_ menu: NSMenu) -> String {
        menu.items.map { it in
            if it.isSeparatorItem { return "—" }
            let key = it.keyEquivalent.isEmpty ? "" : " [" + keySymbols(it) + "]"
            return it.title + key + (it.state == .on ? " ✓" : "") + (it.isEnabled ? "" : " (grisé)")
        }.joined(separator: " | ")
    }
    private static func keySymbols(_ it: NSMenuItem) -> String {
        let m = it.keyEquivalentModifierMask
        return (m.contains(.control) ? "⌃" : "") + (m.contains(.option) ? "⌥" : "") + (m.contains(.shift) ? "⇧" : "") + (m.contains(.command) ? "⌘" : "") + it.keyEquivalent.uppercased()
    }
}

/// Repère invisible d'un bouton : où ouvrir son menu, et où ancrer la bulle « Plus tard ». Avec un nom, il s'inscrit aussi dans `ColumnsAnchors`,
/// pour que l'essai `--hittest` retrouve les boutons des en-têtes et de la barre d'outils.
final class AnchorBox { weak var view: NSView? }
final class WeakView { weak var view: NSView?; init(_ v: NSView) { view = v } }
enum ColumnsAnchors { nonisolated(unsafe) static var views: [String: WeakView] = [:] }
struct AnchorView: NSViewRepresentable {
    let box: AnchorBox
    var name: String? = nil
    final class V: NSView { override func hitTest(_ p: NSPoint) -> NSView? { nil } }
    func makeNSView(context: Context) -> V { let v = V(); box.view = v; if let name { ColumnsAnchors.views[name] = WeakView(v) }; return v }
    func updateNSView(_ v: V, context: Context) { box.view = v; if let name { ColumnsAnchors.views[name] = WeakView(v) } }
}

// MARK: - L'aperçu d'un glisser : la vignette du service, tournée de −4°, avec une ombre

struct DragPreview: View {
    let account: Account
    var body: some View {
        ServiceTile(account: account, icon: AppModel.shared.sessions[account.id]?.icon, size: 40)
            .shadow(color: .black.opacity(0.35), radius: 8, y: 4)
            .rotationEffect(.degrees(-4))
            .padding(10)
    }
}

extension View {
    /// Le service se glisse vers la page : `dragging` marque le début, la zone de dépôt apparaît.
    func serviceDrag(_ account: Account) -> some View {
        onDrag {
            ColumnsCenter.shared.dragging = account.id
            return NSItemProvider(object: account.id.uuidString as NSString)
        } preview: { DragPreview(account: account) }
    }
}

// MARK: - L'en-tête d'une colonne

/// Vue d'en-tête : prend le premier clic même si la fenêtre n'est pas active, et ne déplace jamais la fenêtre.
final class ColumnHeaderHost: NSHostingView<ColumnHeader> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
}

struct ColumnHeader: View {
    let id: UUID
    let passing: Bool
    @ObservedObject private var cols = ColumnsCenter.shared
    @ObservedObject private var model = AppModel.shared
    @ObservedObject private var lock = LockCenter.shared
    @ObservedObject private var store = PeopleStore.shared
    @ObservedObject private var bubbles = FeedBubbles.shared
    @State private var hover = false
    @State private var menuBox = AnchorBox()
    @State private var laterBox = AnchorBox()

    private var account: Account? { model.accounts.first { $0.id == id } }
    private var shownPerson: Person? {
        // un compte fermé dont les noms sont masqués garde l'en-tête du service : ni nom de personne, ni compteur
        if lock.isLocked(id), lock.hideNames { return nil }
        guard let pid = cols.person(in: id), let p = store.person(pid), p.accountIDs.contains(id) else { return nil }
        return p
    }

    private func button(_ symbol: String, _ help: String, tint: Color? = nil, box: AnchorBox? = nil, name: String? = nil, action: @escaping () -> Void) -> some View {
        Image(systemName: symbol).font(.system(size: 14))
            .foregroundStyle(tint ?? Theme.text2)
            .frame(width: 28, height: 28)
            .background { if box != nil || name != nil { AnchorView(box: box ?? AnchorBox(), name: name) } }
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .onTapGesture(perform: action)
            .help(help).accessibilityLabel(help).accessibilityAddTraits(.isButton)
    }

    private func more() -> some View {
        button("ellipsis", L.t("cols.menu"), box: menuBox, name: "more:" + (account?.key ?? "")) { ColumnsMenus.pop(ColumnsMenus.columnMenu(id), below: menuBox.view) }
    }

    private func laterButton(_ p: Person) -> some View {
        let open: Bool = { if case .later(let i)? = bubbles.kind { return i == p.id }; return false }()
        return button("clock", L.t("people.later"), tint: open ? Color.primary : nil, box: laterBox, name: "later") {
            if open { FeedBubbles.shared.dismiss(); return }
            ColumnsCenter.shared.showLater(p.id, below: laterBox.view)
        }
    }

    private func doneButton(_ p: Person) -> some View {
        let done = store.person(p.id)?.state == .recent
        return button("checkmark", L.t("people.done"), tint: done ? Color.accentColor : nil, name: "done") {
            FeedBubbles.shared.dismiss(); store.done(p.id)
            if passing { cols.closePassing() }
        }
    }

    private var keepButton: some View {
        let full = cols.isFull
        return HStack(spacing: 5) {
            Image(systemName: "pin").font(.system(size: 12))
            Text(L.t("cols.keep")).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
        }
        .padding(.horizontal, 10).frame(height: 28)
        .background(Capsule().fill(Theme.fill))
        .opacity(full ? 0.4 : 1)
        .background(AnchorView(box: AnchorBox(), name: "keep"))
        .contentShape(Capsule())
        .onTapGesture { if !full { cols.keep() } }
        .help(full ? L.t("cols.max.\(cols.maxColumns)") : L.t("cols.keep")).accessibilityLabel(L.t("cols.keep")).accessibilityAddTraits(.isButton)
    }

    private func title(_ a: Account) -> some View {
        (Text(a.displayName).fontWeight(.semibold) + Text(a.label.isEmpty ? "" : " · \(a.label)").foregroundColor(Theme.text2))
            .font(.system(size: 13)).lineLimit(1).truncationMode(.tail)
    }

    var body: some View {
        let person = shownPerson
        HStack(spacing: 9) {
            if let a = account {
                if let p = person {
                    PersonAvatar(person: p, size: 28, badge: 12, accountID: id)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(p.displayName).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                        let ident = p.identities.filter { $0.accountID == id }.max { $0.last < $1.last } ?? p.latest
                        Text(passing ? L.t("cols.passing", a.displayName) : L.t("people.in", a.displayName, ident.map { PeopleFormat.stamp($0.last) } ?? ""))
                            .font(.system(size: 11)).foregroundStyle(Theme.text2).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    if passing { keepButton }
                    laterButton(p)
                    doneButton(p)
                    if passing { button("xmark", L.t("cols.close")) { cols.closePassing() } } else { more() }
                } else {
                    ServiceTile(account: a, icon: model.sessions[a.id]?.icon, size: 22)
                    if passing {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(a.displayName + (a.label.isEmpty ? "" : " · \(a.label)")).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                            Text(L.t("cols.passing.only")).font(.system(size: 11)).foregroundStyle(Theme.text2).lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        keepButton
                        button("xmark", L.t("cols.close")) { cols.closePassing() }
                    } else {
                        title(a)
                        Spacer(minLength: 4)
                        let n = model.sessions[id]?.unread ?? 0
                        if n > 0, !(lock.isLocked(id) && lock.hideNames) { CountBadge(count: n) }
                        more()
                        if hover || cols.demoHover == id { button("xmark", L.t("cols.close"), name: "close:" + a.key) { cols.remove(id) } }
                    }
                }
            }
        }
        .padding(.leading, person != nil ? 8 : 12).padding(.trailing, 6)
        .frame(height: ColumnsCenter.headerHeight)
        .background(Theme.win)
        .background(hover || cols.demoHover == id ? Theme.fill : .clear)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.sep).frame(height: 0.5) }
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .modifier(HeaderDrag(account: account, enabled: !passing))
        .accessibilityElement(children: .contain)
    }
}

/// L'en-tête d'une colonne se glisse pour réordonner les colonnes.
private struct HeaderDrag: ViewModifier {
    let account: Account?
    let enabled: Bool
    func body(content: Content) -> some View {
        if enabled, let a = account { content.serviceDrag(a) } else { content }
    }
}

/// À la place de la page d'une colonne prêtée au coup d'œil : le fond de la fenêtre et « Ouvert dans le coup d'œil ».
struct LentPlate: View {
    var body: some View {
        ZStack {
            Rectangle().fill(Theme.win)
            Text(L.t("glance.lent")).font(.system(size: 12)).foregroundStyle(Theme.text2)
        }
    }
}

/// Un bouton rond de verre (›, ‹) au bord de la zone.
struct ScrollArrow: View {
    let forward: Bool
    let action: () -> Void
    var body: some View {
        Image(systemName: forward ? "chevron.right" : "chevron.left").font(.system(size: 14, weight: .semibold)).foregroundStyle(.primary)
            .frame(width: M.barItem, height: M.barItem).contentShape(Circle())
            .onTapGesture(perform: action)
            .glass(radius: M.barItem / 2)
            .help(L.t(forward ? "cols.next" : "cols.prev")).accessibilityLabel(L.t(forward ? "cols.next" : "cols.prev")).accessibilityAddTraits(.isButton)
    }
}

// MARK: - Une colonne

/// Coins de 12, filet de 0,5 px, fond de la fenêtre ; l'en-tête de 44 en haut, la vue web dessous, par-dessus la plaque de verrou réduite,
/// la plaque du coup d'œil ou le voile du temps écoulé. Elle laisse `Échap` à la page, puis ferme le passage.
final class ColumnView: NSView {
    let accountID: UUID
    let isPassing: Bool
    private let header: ColumnHeaderHost
    private(set) weak var web: WKWebView?
    private(set) var plate: LockCoverHost?
    private var lentPlate: NSHostingView<LentPlate>?

    init(account: UUID, passing: Bool) {
        accountID = account
        isPassing = passing
        header = ColumnHeaderHost(rootView: ColumnHeader(id: account, passing: passing))
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = M.cardRadius
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        header.autoresizingMask = [.width, .minYMargin]
        addSubview(header)
        updateColors()
    }
    required init?(coder: NSCoder) { fatalError() }

    var pageRect: NSRect { NSRect(x: 0, y: 0, width: bounds.width, height: max(0, bounds.height - ColumnsCenter.headerHeight)) }

    override func layout() {
        super.layout()
        header.frame = NSRect(x: 0, y: bounds.height - ColumnsCenter.headerHeight, width: bounds.width, height: ColumnsCenter.headerHeight)
        if let wv = web, wv.superview === self, wv.frame != pageRect { wv.frame = pageRect }          // la colonne est créée sans taille : la page suit à chaque mise en page
        plate?.frame = pageRect
        lentPlate?.frame = pageRect
    }

    override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); updateColors() }
    private func updateColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = Theme.winNS.cgColor
            // le passage porte l'anneau de `--lift` (1 px en sombre, 0,5 px en clair) ; son ombre est celle de `PassShadowView`
            let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            layer?.borderWidth = isPassing ? (dark ? 1 : 0.5) : 0.5
            layer?.borderColor = (isPassing ? (dark ? NSColor(white: 1, alpha: 0.16) : NSColor(white: 0, alpha: 0.14)) : NSColor.separatorColor).cgColor
        }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    /// WebKit renvoie `Échap` dans la chaîne des répondeurs quand la page ne s'en sert pas.
    override func cancelOperation(_ sender: Any?) {
        if isPassing { MainActor.assumeIsolated { ColumnsCenter.shared.closePassing() } } else { super.cancelOperation(sender) }
    }

    /// La vue web du compte vient sous l'en-tête (jamais deux parents).
    func attach(_ wv: WKWebView) {
        if wv.superview !== self {
            wv.removeFromSuperview()
            wv.frame = pageRect
            wv.autoresizingMask = [.width, .height]
            addSubview(wv, positioned: .below, relativeTo: header)
        }
        web = wv
    }

    func detachWeb() { if web?.superview === self { web?.removeFromSuperview() }; web = nil }

    /// La plaque de verrou réduite (compte fermé) et la plaque du coup d'œil (vue prêtée) ; la vue web d'un compte fermé reste chargée, mais cachée.
    @MainActor func refreshOverlays() {
        let locked = LockCenter.shared.isLocked(accountID)
        let lent = Glance.shared.lent.contains(accountID)
        if locked, !lent {
            if plate == nil {
                let p = LockCoverHost(rootView: LockPlate(accountID: accountID, reduced: true))
                p.frame = pageRect; p.autoresizingMask = [.width, .height]
                addSubview(p, positioned: .below, relativeTo: header)
                plate = p
            }
            plate?.isHidden = false
        } else { plate?.isHidden = true }
        if lent {
            if lentPlate == nil {
                let p = NSHostingView(rootView: LentPlate())
                p.frame = pageRect; p.autoresizingMask = [.width, .height]
                addSubview(p, positioned: .below, relativeTo: header)
                lentPlate = p
            }
            lentPlate?.isHidden = false
        } else { lentPlate?.isHidden = true }
        web?.isHidden = locked
    }

    /// L'image de l'en-tête (le rideau l'assemble avec les pages) ; jamais celle d'un compte fermé.
    func headerImage() -> NSImage? {
        guard let rep = header.bitmapImageRepForCachingDisplay(in: header.bounds) else { return nil }
        header.cacheDisplay(in: header.bounds, to: rep)
        let img = NSImage(size: header.bounds.size)
        img.addRepresentation(rep)
        return img
    }

    /// Le voile du temps écoulé se pose dans le cadre de la colonne, sous l'en-tête.
    func embed(_ v: NSView) {
        v.removeFromSuperview()
        v.frame = pageRect
        v.autoresizingMask = [.width, .height]
        addSubview(v, positioned: .below, relativeTo: header)
    }
}

/// L'ombre `--lift` de la colonne de passage : une vue de fond plein dessous, qui projette l'ombre (une vue rognée ne peut pas porter la sienne).
final class PassShadowView: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = M.cardRadius
        layer?.cornerCurve = .continuous
        layer?.shadowOffset = CGSize(width: -20, height: 0)
        layer?.shadowRadius = 25
        update()
    }
    required init?(coder: NSCoder) { fatalError() }
    override var wantsUpdateLayer: Bool { true }
    override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); update() }
    override func hitTest(_ p: NSPoint) -> NSView? { nil }
    override func layout() { super.layout(); layer?.shadowPath = CGPath(roundedRect: bounds, cornerWidth: M.cardRadius, cornerHeight: M.cardRadius, transform: nil) }
    private func update() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            layer?.backgroundColor = Theme.winNS.cgColor
            layer?.shadowColor = NSColor.black.cgColor
            layer?.shadowOpacity = dark ? 0.65 : 0.20
        }
    }
}

// MARK: - La vue de défilement

final class ColumnScrollView: NSScrollView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        hasHorizontalScroller = false
        hasVerticalScroller = false
        horizontalScrollElasticity = .allowed
        verticalScrollElasticity = .none
        drawsBackground = false
        contentView.drawsBackground = false
        scrollerStyle = .overlay
        automaticallyAdjustsContentInsets = false
        contentInsets = NSEdgeInsetsZero
        borderType = .noBorder
    }
    required init?(coder: NSCoder) { fatalError() }
}

final class ColumnDoc: NSView { override var isFlipped: Bool { true } }

// MARK: - La zone de dépôt (D2, D3)

@MainActor
final class DropState: ObservableObject {
    enum Mode { case none, single, insert }
    @Published var mode = Mode.none
    /// Une seule page : la moitié survolée (vrai : la droite).
    @Published var right = true
    @Published var dropped: Account?
    @Published var shown: Account?
    /// Colonnes : la place ouverte (repère de la zone), et si c'est un déplacement (sans texte).
    @Published var slot = CGRect.zero
    @Published var moving = false
}

struct DropArtwork: View {
    @ObservedObject var state: DropState
    @Environment(\.colorScheme) private var scheme

    private var veil: Color { scheme == .dark ? Color(.sRGB, red: 19 / 255, green: 19 / 255, blue: 22 / 255, opacity: 0.84) : Color(.sRGB, red: 245 / 255, green: 245 / 255, blue: 247 / 255, opacity: 0.86) }

    private func acc12() -> Color { scheme == .dark ? Color(.sRGB, red: 10 / 255, green: 132 / 255, blue: 1, opacity: 0.16) : Color(.sRGB, red: 0, green: 122 / 255, blue: 1, opacity: 0.10) }

    private func dropBox(radius: CGFloat = 12) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous).fill(acc12())
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [6, 4])))
    }

    var body: some View { content.ignoresSafeArea() }

    @ViewBuilder private var content: some View {
        switch state.mode {
        case .none: Color.clear
        case .single:
            ZStack {
                Rectangle().fill(veil)
                HStack(spacing: 8) { half(right: false); half(right: true) }.padding(12)
            }
        case .insert:
            GeometryReader { _ in
                ZStack {
                    dropBox()
                    VStack(spacing: 0) {
                        if let a = state.dropped {
                            ServiceTile(account: a, icon: AppModel.shared.sessions[a.id]?.icon, size: 40)
                            if !state.moving {
                                Text(a.displayName).font(.system(size: 15, weight: .bold)).padding(.top, 12)
                                Text(L.t("cols.drop")).font(.system(size: 12.5)).foregroundStyle(Theme.text2).padding(.top, 3)
                            }
                        }
                    }
                }
                .frame(width: state.slot.width, height: state.slot.height)
                .position(x: state.slot.midX, y: state.slot.midY)
            }
        }
    }

    @ViewBuilder private func half(right: Bool) -> some View {
        let hot = state.right == right
        ZStack {
            if hot {
                dropBox()
                VStack(spacing: 0) {
                    Image(systemName: "rectangle.split.3x1").font(.system(size: 30, weight: .light)).foregroundStyle(Color.accentColor)
                    Text(L.t("cols.side")).font(.system(size: 17, weight: .bold)).tracking(-0.17).padding(.top, 12)
                    if let d = state.dropped, let s = state.shown {
                        Text(L.t(right ? "cols.opens.right" : "cols.opens.left", d.displayName, s.displayName)).font(.system(size: 13)).foregroundStyle(Theme.text2).padding(.top, 4)
                    }
                }
            } else {
                RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.text3, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                if !right {
                    Text(L.t("cols.dropleft")).font(.system(size: 12.5, weight: .medium)).foregroundStyle(Theme.text2)
                        .padding(.horizontal, 13).frame(height: 30).glass(radius: 15, strong: true)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private final class ArtworkHost: NSHostingView<DropArtwork> {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// Posée au-dessus de tout et visible seulement pendant un glisser : les vues WebKit ne voient jamais passer l'identifiant, que la page insérerait
/// sinon comme du texte. Elle se cache au dépôt, à la sortie et à la fin du glisser ; un minuteur la cache dès qu'aucun bouton n'est enfoncé.
final class ColumnDropView: NSView {
    weak var host: WebHostView?
    let state = DropState()
    private var art: ArtworkHost
    private var timer: Timer?
    /// Essais : la zone reste posée sans souris (D2, D3).
    nonisolated(unsafe) static var holdForDemo = false

    var isActive: Bool { !isHidden }

    override init(frame: NSRect) {
        art = ArtworkHost(rootView: DropArtwork(state: DropState()))
        super.init(frame: frame)
        art.rootView = DropArtwork(state: state)
        art.frame = bounds
        art.autoresizingMask = [.width, .height]
        addSubview(art)
        registerForDraggedTypes([.string])
        isHidden = true
    }
    required init?(coder: NSCoder) { fatalError() }

    @MainActor private var dragged: UUID? {
        if let s = (NSPasteboard(name: .drag)).string(forType: .string), let id = UUID(uuidString: s) { return id }
        return ColumnsCenter.shared.dragging
    }

    /// Le glisser commence (ou se termine) : la zone apparaît (ou disparaît).
    @MainActor func sync(dragging id: UUID?) {
        let c = ColumnsCenter.shared
        guard let id, let a = c.account(id), !a.isApp else { hide(); return }
        guard isHidden else { return }
        state.dropped = a
        state.moving = c.on && c.columns.contains(id)
        if c.on {
            state.mode = .none
        } else {
            state.mode = .single
            state.right = true
            state.shown = base(excluding: id)
        }
        // sans compte à côté duquel s'ouvrir, une seule page n'a rien à proposer
        if !c.on, state.shown == nil { hide(); return }
        isHidden = false
        timer?.invalidate()
        if Self.holdForDemo { return }
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { if NSEvent.pressedMouseButtons == 0 { ColumnsCenter.shared.dragging = nil; self?.hide() } }
        }
    }

    @MainActor func hide() {
        timer?.invalidate(); timer = nil
        isHidden = true
        state.mode = .none
        host?.dropPreview(index: nil, id: nil)
        if ColumnsCenter.shared.dragging != nil { ColumnsCenter.shared.dragging = nil }
    }

    /// En une seule page : le compte affiché, sinon le compte web le plus récemment actif.
    @MainActor private func base(excluding id: UUID) -> Account? {
        let c = ColumnsCenter.shared, m = AppModel.shared
        if let s = m.selectedID, s != id, let a = c.account(s), !a.isApp { return a }
        return c.webAccounts.filter { $0.id != id }.max { (m.sessions[$0.id]?.lastActive ?? .distantPast) < (m.sessions[$1.id]?.lastActive ?? .distantPast) }
    }

    @MainActor private func accepts(_ id: UUID) -> Bool {
        let c = ColumnsCenter.shared
        guard let a = c.account(id), !a.isApp else { return false }
        if c.on { return c.columns.contains(id) || c.passing == id || !c.isFull }
        return state.shown != nil && state.shown?.id != id
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { MainActor.assumeIsolated { update(sender) } }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { MainActor.assumeIsolated { update(sender) } }

    @MainActor private func update(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard let id = dragged, accepts(id) else { host?.dropPreview(index: nil, id: nil); return [] }
        let p = convert(sender.draggingLocation, from: nil)
        let c = ColumnsCenter.shared
        if c.on { host?.dropPreview(index: host?.insertionIndex(atX: p.x, excluding: id), id: id) }
        else { state.right = p.x >= bounds.midX }
        return .generic
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { MainActor.assumeIsolated { host?.dropPreview(index: nil, id: nil) } }
    override func draggingEnded(_ sender: NSDraggingInfo) { MainActor.assumeIsolated { hide() } }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        MainActor.assumeIsolated {
            defer { hide() }
            guard let id = dragged, accepts(id) else { return false }
            let c = ColumnsCenter.shared
            if c.on {
                let p = convert(sender.draggingLocation, from: nil)
                let i = host?.insertionIndex(atX: p.x, excluding: id) ?? c.columns.count
                if c.columns.contains(id) { c.move(id, to: i) } else { c.add(id, at: i) }
            } else if let shown = state.shown {
                c.enter(state.right ? [shown.id, id] : [id, shown.id], active: id)
            }
            return true
        }
    }
}

// MARK: - Les bords de la zone qui défile : fondus de 64 px et boutons › ‹

/// Un fondu vers `--chat` sur le bord d'une colonne coupée, qui ne prend pas les clics.
private final class FadeView: NSView {
    private let left: Bool
    private let grad = CAGradientLayer()
    init(left: Bool) {
        self.left = left
        super.init(frame: .zero)
        wantsLayer = true
        grad.startPoint = CGPoint(x: left ? 1 : 0, y: 0.5)
        grad.endPoint = CGPoint(x: left ? 0 : 1, y: 0.5)
        grad.locations = [0, 0.85]
        layer?.addSublayer(grad)
        update()
    }
    required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ p: NSPoint) -> NSView? { nil }
    override func layout() { super.layout(); grad.frame = bounds }
    override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); update() }
    private func update() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let c = Theme.chatNS.usingColorSpace(.sRGB) ?? Theme.chatNS
            grad.colors = [c.withAlphaComponent(0).cgColor, c.cgColor]
        }
    }
}

final class ArrowHost: NSHostingView<ScrollArrow> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
}

/// Posés au-dessus des colonnes : les fondus, et un bouton rond de verre de 36 au bord droit (« Colonnes suivantes ») et au bord gauche
/// (« Colonnes précédentes »), centrés en hauteur.
final class ColumnEdges: NSView {
    private let fadeL = FadeView(left: true), fadeR = FadeView(left: false)
    private let arrowL: ArrowHost, arrowR: ArrowHost
    var onLeft: () -> Void = {}
    var onRight: () -> Void = {}

    override init(frame: NSRect) {
        arrowL = ArrowHost(rootView: ScrollArrow(forward: false, action: {}))
        arrowR = ArrowHost(rootView: ScrollArrow(forward: true, action: {}))
        super.init(frame: frame)
        for v in [fadeL, fadeR, arrowL, arrowR] { addSubview(v) }
        arrowL.rootView = ScrollArrow(forward: false) { [weak self] in self?.onLeft() }
        arrowR.rootView = ScrollArrow(forward: true) { [weak self] in self?.onRight() }
        for v in [fadeL, fadeR, arrowL, arrowR] { v.isHidden = true }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ p: NSPoint) -> NSView? {
        for a in [arrowL, arrowR] where !a.isHidden && a.frame.contains(p) { return a.hitTest(convert(p, to: a.superview)) ?? a }
        return nil
    }

    func update(canLeft: Bool, canRight: Bool) {
        fadeL.isHidden = !canLeft; arrowL.isHidden = !canLeft
        fadeR.isHidden = !canRight; arrowR.isHidden = !canRight
    }

    var arrowFrames: (left: NSRect, right: NSRect) { (arrowL.frame, arrowR.frame) }

    override func layout() {
        super.layout()
        let h = bounds.height, w: CGFloat = 64, d = M.barItem
        fadeL.frame = NSRect(x: 0, y: 0, width: w, height: h)
        fadeR.frame = NSRect(x: bounds.width - w, y: 0, width: w, height: h)
        arrowL.frame = NSRect(x: 6, y: (h - d) / 2, width: d, height: d)
        arrowR.frame = NSRect(x: bounds.width - 6 - d, y: (h - d) / 2, width: d, height: d)
    }
}

// MARK: - La barre d'outils en côte à côte

/// Les deux pictogrammes de la capsule de présentation, sur la grille de 16 des maquettes : une page, trois colonnes.
struct PresentationGlyph: View {
    let columns: Bool
    var body: some View {
        Canvas { ctx, size in
            let k = size.width / 16
            var p = Path()
            let r = columns ? CGRect(x: 1.8 * k, y: 3 * k, width: 12.4 * k, height: 10 * k) : CGRect(x: 2 * k, y: 3 * k, width: 12 * k, height: 10 * k)
            p.addRoundedRect(in: r, cornerSize: CGSize(width: 2 * k, height: 2 * k))
            if columns { for x in [6.0, 10.0] { p.move(to: CGPoint(x: x * k, y: 3 * k)); p.addLine(to: CGPoint(x: x * k, y: 13 * k)) } }
            ctx.stroke(p, with: .foreground, style: StrokeStyle(lineWidth: 1.5 * k, lineCap: .round, lineJoin: .round))
        }
        .frame(width: 15, height: 15)
    }
}

/// La capsule de présentation (`vseg`) : 36 de haut, deux segments de 36 × 30 ; « Côte à côte » allumé en colonnes, « Une seule page » sinon.
struct PresentationCapsule: View {
    @ObservedObject private var cols = ColumnsCenter.shared
    @ObservedObject private var model = AppModel.shared

    private func segment(columns: Bool, help: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        let on = cols.on == columns
        return PresentationGlyph(columns: columns)
            .foregroundStyle(on ? Color.primary : Theme.text2)
            .frame(width: 36, height: 30)
            .background(Capsule().fill(on ? Theme.fill2 : .clear))
            .opacity(enabled ? 1 : 0.4)
            .background(AnchorView(box: AnchorBox(), name: columns ? "seg:cols" : "seg:single"))
            .contentShape(Capsule())
            .onTapGesture { if enabled { action() } }
            .help(help).accessibilityLabel(help)
            .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    var body: some View {
        HStack(spacing: 2) {
            segment(columns: false, help: L.t("cols.single"), enabled: true) { cols.exit() }
            segment(columns: true, help: L.t("cols.side") + "  ⌥⌘C", enabled: cols.on || cols.canEnter) { cols.enter() }
        }
        .padding(3).frame(height: M.barItem)
        .reportFrame(.present)          // la visite guidée y découpe son projecteur
        .glass(radius: M.barItem / 2)
        .accessibilityElement(children: .contain).accessibilityLabel(L.t("menu.view"))
    }
}

/// La capsule de la disposition : son nom en gras (un clic ouvre le menu), un chevron, un filet, puis une vignette de 18 par colonne.
/// Opacité : 1 si la colonne est entièrement visible, 0,6 si elle est coupée, 0,35 si elle est hors de la fenêtre.
struct LayoutCapsule: View {
    @ObservedObject private var cols = ColumnsCenter.shared
    @ObservedObject private var seen = ColumnsVisibility.shared
    @ObservedObject private var model = AppModel.shared
    @State private var box = AnchorBox()

    private func opacity(_ id: UUID) -> Double {
        let v = seen.values[id] ?? 1
        return v >= 0.99 ? 1 : v > 0.01 ? 0.6 : 0.35
    }

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Text(cols.layoutName).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 9.5, weight: .semibold)).foregroundStyle(Theme.text2)
            }
            .contentShape(Rectangle())
            .onTapGesture { ColumnsMenus.pop(ColumnsMenus.layoutMenu(), below: box.view) }
            .help(L.t("cols.layouts")).accessibilityLabel(L.t("cols.layouts")).accessibilityAddTraits(.isButton)
            Rectangle().fill(Theme.sep).frame(width: 0.5, height: 18).padding(.horizontal, 1)
            HStack(spacing: 5) {
                ForEach(Array(cols.columns.enumerated()), id: \.element) { i, id in
                    if let a = cols.account(id) {
                        ServiceTile(account: a, icon: model.sessions[id]?.icon, size: 18).glyph(0.5)
                            .opacity(opacity(id))
                            .background(AnchorView(box: AnchorBox(), name: "thumb:\(i)"))
                            .contentShape(Rectangle())
                            .onTapGesture { cols.show(id) }
                            .help(L.t("cols.show", a.displayName)).accessibilityLabel(L.t("cols.show", a.displayName)).accessibilityAddTraits(.isButton)
                    }
                }
            }
        }
        .padding(.leading, 13).padding(.trailing, 9).frame(height: M.barItem)
        .background(AnchorView(box: box, name: "layout"))
        .glass(radius: M.barItem / 2)
    }
}

/// Le « + » rond, couleur d'accent : un menu des services web sans colonne. Au maximum : grisé, avec la bulle d'aide « Quatre colonnes au plus ».
struct AddColumnButton: View {
    @ObservedObject private var cols = ColumnsCenter.shared
    @State private var box = AnchorBox()

    var body: some View {
        let full = cols.isFull || cols.addable.isEmpty
        let help = cols.isFull ? L.t("cols.max.\(cols.maxColumns)") : L.t("cols.add")
        Image(systemName: "plus").font(.system(size: 14, weight: .bold))
            .foregroundStyle(full ? Theme.text3 : Color.accentColor)
            .opacity(full ? 0.6 : 1)
            .frame(width: M.barItem, height: M.barItem).contentShape(Circle())
            .background(AnchorView(box: box, name: "plus"))
            .onTapGesture { if !full { ColumnsMenus.pop(ColumnsMenus.addMenu(), below: box.view) } }
            .glass(radius: M.barItem / 2)
            .help(help).accessibilityLabel(L.t("cols.add")).accessibilityAddTraits(.isButton)
    }
}

/// La pastille de 4 px à gauche de la vignette d'un service qui a une colonne (rail).
struct ColumnDot: View {
    var body: some View { Circle().fill(Theme.text2).frame(width: 4, height: 4) }
}
