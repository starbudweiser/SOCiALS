// SOCiALS — les gens d'abord (refonte, étape 3) : personnes, identités, stockage, actions, regroupement, rappels.
// La liste se construit sur ce Mac à partir des notifications que les pages envoient déjà à SOCiALS (nom, aperçu, image) ;
// rien ne passe par un serveur. Un clic ouvre la conversation dans le site officiel, en rejouant le clic de la notification d'origine.
import AppKit
import CryptoKit
import SwiftUI

// MARK: - Préférences

/// Vue de la barre latérale : les personnes (par défaut) ou les services.
enum PeopleView: String { case people, services }

enum PeoplePrefs {
    static let recentDays = [1, 7, 30]
    private static var d: UserDefaults { .standard }
    /// Essais : valeurs de la maquette, sans lire les préférences de l'édition de développement.
    static var demoIntroShown = true

    static var startView: PeopleView {
        get { PeopleView(rawValue: d.string(forKey: "startView") ?? "") ?? .people }
        set { d.set(newValue.rawValue, forKey: "startView") }
    }
    /// Vrai : une personne quitte « Vous attendent » dès que le compteur du service revient à zéro ; faux : seulement avec « Fait ».
    static var exitOnRead: Bool { DemoMode.enabled ? true : d.bool(forKey: "peopleExitOnRead") }
    static var recentDaysKept: Int {
        if DemoMode.enabled { return 7 }
        let v = d.integer(forKey: "peopleRecentDays")
        return recentDays.contains(v) ? v : 7
    }
    static var introShown: Bool {
        get { DemoMode.enabled ? demoIntroShown : d.bool(forKey: "peopleIntroShown") }
        set { if DemoMode.enabled { demoIntroShown = newValue } else { d.set(newValue, forKey: "peopleIntroShown") } }
    }
}

// MARK: - Horloge et formats

enum PeopleClock {
    /// `--fast-later` : une heure passe en une seconde (pour voir un rappel revenir).
    static let fast = CommandLine.arguments.contains("--fast-later")
    private static let origin = Date()
    /// Essais : l'heure de la maquette (vendredi 13 novembre 2026, 18:06) quand `--people` pose une liste fictive.
    static var base: Date?
    static var now: Date {
        let elapsed = Date().timeIntervalSince(origin)
        if fast { return (base ?? origin).addingTimeInterval(elapsed * 3600) }
        return base ?? Date()
    }
    static var calendar: Calendar { var c = Calendar.current; c.locale = L.locale; return c }
}

enum PeopleFormat {
    /// Sans accents ni casse, espaces réduits : « Léa  Martin » et « lea martin » donnent la même chaîne.
    static func normalize(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
    private static func words(_ s: String) -> [String] { normalize(s).split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init) }
    /// Sans espaces ni ponctuation : « Léa Martin » et « lea.martin » donnent « leamartin ».
    static func squash(_ s: String) -> String { words(s).joined() }

    /// Deux noms proches : le même nom normalisé, ou bien, espaces et ponctuation retirés, l'un contient l'autre et le plus court
    /// a au moins deux mots (« Léa Martin » et « lea.martin ») ; un prénom seul ne suffit jamais.
    static func close(_ a: String, _ b: String) -> Bool {
        if normalize(a) == normalize(b) { return true }
        let sa = squash(a), sb = squash(b)
        let (long, short, shortName) = sa.count >= sb.count ? (sa, sb, b) : (sb, sa, a)
        return short.count >= 4 && words(shortName).count >= 2 && long.contains(short)
    }

    /// Une ou deux lettres : les initiales des deux premiers mots, ou la première lettre d'un mot seul.
    static func initials(_ name: String) -> String {
        let w = name.folding(options: .diacriticInsensitive, locale: nil).split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        guard let f = w.first else { return "?" }
        if w.count >= 2, let s = w[1].first { return (String(f.prefix(1)) + String(s)).uppercased() }
        return String(f.prefix(1)).uppercased()
    }

    /// Les huit dégradés des maquettes (`g1` à `g8` de socials.css), du haut-gauche au bas-droit.
    static let tones: [(String, String)] = [
        ("#ff9a8b", "#ff5e8a"), ("#6ad7ff", "#3d7bff"), ("#ffcf6b", "#ff8a3d"), ("#b39bff", "#6b4fe0"),
        ("#7be3a8", "#22a86b"), ("#f9b5e5", "#a678f0"), ("#b8c3d6", "#6f7f99"), ("#ffd36e", "#f0566a"),
    ]
    /// Choisi par empreinte du nom, donc stable d'un lancement à l'autre.
    static func tone(for name: String) -> Int {
        Int(Array(SHA256.hash(data: Data(normalize(name).utf8))).first ?? 0) % tones.count
    }

    private static var formatters: [String: DateFormatter] = [:]
    private static func df(_ f: String) -> DateFormatter {
        let k = L.lang + "|" + f
        if let d = formatters[k] { return d }
        let d = DateFormatter(); d.locale = L.locale; d.dateFormat = f
        formatters[k] = d
        return d
    }
    /// « 18:04 » ; en anglais « 6:04 PM ».
    static func clock(_ d: Date) -> String { df(L.lang == "en" ? "h:mm a" : "H:mm").string(from: d) }
    static func weekday(_ d: Date) -> String { df("EEE").string(from: d) }
    static func cap(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }

    /// Heure d'un message : l'heure aujourd'hui, « Hier », le jour de la semaine, sinon la date.
    static func stamp(_ d: Date, now: Date = PeopleClock.now) -> String {
        let cal = PeopleClock.calendar
        if cal.isDate(d, inSameDayAs: now) { return clock(d) }
        if cal.isDate(d, inSameDayAs: cal.date(byAdding: .day, value: -1, to: now) ?? now) { return L.t("people.yesterday") }
        if let days = cal.dateComponents([.day], from: cal.startOfDay(for: d), to: cal.startOfDay(for: now)).day, days < 7 { return cap(weekday(d)) }
        return df("d MMM").string(from: d)
    }
    /// Heure de retour d'un « plus tard » : « 19:06 », « sam. 9:00 ».
    static func when(_ d: Date, now: Date = PeopleClock.now) -> String {
        PeopleClock.calendar.isDate(d, inSameDayAs: now) ? clock(d) : weekday(d) + " " + clock(d)
    }

    /// « lundi à 9 h » : pour la phrase « Nina Costa revient lundi à 9 h. ».
    static func spoken(_ d: Date, now: Date = PeopleClock.now) -> String {
        let cal = PeopleClock.calendar
        let t: String
        switch L.lang {
        case "fr":
            let c = cal.dateComponents([.hour, .minute], from: d)
            t = (c.minute ?? 0) == 0 ? "\(c.hour ?? 0) h" : "\(c.hour ?? 0) h \(String(format: "%02d", c.minute ?? 0))"
        case "en": t = df("h:mm a").string(from: d)
        default: t = df("H:mm").string(from: d)
        }
        if cal.isDate(d, inSameDayAs: now) { return L.t("people.when.today", t) }
        if cal.isDate(d, inSameDayAs: cal.date(byAdding: .day, value: 1, to: now) ?? now) { return L.t("people.when.tomorrow", t) }
        if let days = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: d)).day, days < 7 {
            return L.t("people.when.day", df("EEEE").string(from: d), t)
        }
        return L.t("people.when.date", df("d MMMM").string(from: d), t)
    }

    /// « WhatsApp et Instagram ».
    static func list(_ names: [String]) -> String {
        let f = ListFormatter(); f.locale = L.locale
        return f.string(from: names) ?? names.joined(separator: ", ")
    }
}

// MARK: - Modèle

/// Un nom reçu d'un compte. Clé : compte + nom normalisé.
struct Identity: Codable, Equatable {
    var accountID: UUID
    /// Le nom tel que reçu.
    var name: String
    /// Nom du fichier d'avatar (PNG de 72 px dans `avatars/`).
    var avatar: String?
    var count = 0
    /// Référence de la dernière notification (pour rejouer son clic) et lien éventuel (notifications d'un service worker).
    var noteID: Int?
    var link: String?
    var last = Date.distantPast
    var preview = ""

    var key: String { Identity.key(accountID, name) }
    static func key(_ account: UUID, _ name: String) -> String { account.uuidString + "|" + PeopleFormat.normalize(name) }
}

struct Person: Codable, Identifiable, Equatable {
    enum State: String, Codable { case waiting, later, recent, hidden }

    var id = UUID()
    var identities: [Identity]
    /// Nom choisi par « Renommer… » (ne vaut que dans SOCiALS).
    var customName: String?
    var state = State.waiting
    /// `later` : heure de retour ; `recent` : depuis quand ; `waiting` avec rappel : l'heure du rappel.
    var date: Date?
    var reminder = false
    /// Essais : dégradé imposé (0 à 7) ; sinon il vient de l'empreinte du nom.
    var tone: Int?

    var displayName: String { customName ?? identities.first?.name ?? "" }
    var count: Int { identities.reduce(0) { $0 + $1.count } }
    /// L'identité du dernier message : son aperçu, son heure et son compte sont ceux de la ligne.
    var latest: Identity? { identities.max { $0.last < $1.last } }
    var preview: String { latest?.preview ?? "" }
    var lastDate: Date { latest?.last ?? .distantPast }
    var lastAccount: UUID? { latest?.accountID }
    var accountIDs: [UUID] { var seen: [UUID] = []; for i in identities where !seen.contains(i.accountID) { seen.append(i.accountID) }; return seen }
    /// Pour le tri de « Vous attendent » : un rappel compte à son heure de retour.
    var rank: Date { reminder ? (date ?? lastDate) : lastDate }
    var toneIndex: Int { tone ?? PeopleFormat.tone(for: identities.first?.name ?? displayName) }
    /// L'heure montrée à droite de la ligne : le dernier message (ou le rappel), le retour d'un « plus tard », ou l'entrée dans « Récemment ».
    var shownDate: Date {
        switch state {
        case .waiting: return rank
        case .later: return date ?? lastDate
        default: return date ?? lastDate
        }
    }
}

private struct PeopleFile: Codable {
    var people: [Person]
    var declined: [String]
}

/// Un choix de la bulle « Me le rappeler ».
struct LaterChoice: Identifiable {
    let id: String
    let titleKey: String
    let date: Date
}

enum LaterChoices {
    /// Dans 1 heure ; Ce soir 20 h (absent après 19 h) ; Demain matin 9 h ; Lundi matin du vendredi au samedi, sinon Après-demain.
    /// Le dimanche, « Demain matin » est déjà le lundi : « Lundi matin » ne revient pas en double.
    static func all(now: Date = PeopleClock.now) -> [LaterChoice] {
        let cal = PeopleClock.calendar
        let today = cal.startOfDay(for: now)
        func at(_ day: Int, _ hour: Int) -> Date {
            let d = cal.date(byAdding: .day, value: day, to: today) ?? today
            return cal.date(bySettingHour: hour, minute: 0, second: 0, of: d) ?? d
        }
        var out = [LaterChoice(id: "1h", titleKey: "people.later.1h", date: now.addingTimeInterval(3600))]
        if now < at(0, 19) { out.append(LaterChoice(id: "tonight", titleKey: "people.later.tonight", date: at(0, 20))) }
        out.append(LaterChoice(id: "tomorrow", titleKey: "people.later.tomorrow", date: at(1, 9)))
        switch cal.component(.weekday, from: now) {            // 1 = dimanche … 7 = samedi
        case 6: out.append(LaterChoice(id: "monday", titleKey: "people.later.monday", date: at(3, 9)))
        case 7: out.append(LaterChoice(id: "monday", titleKey: "people.later.monday", date: at(2, 9)))
        case 1: break
        default: out.append(LaterChoice(id: "dayafter", titleKey: "people.later.dayafter", date: at(2, 9)))
        }
        return out
    }
}

// MARK: - Le magasin des personnes

@MainActor
final class PeopleStore: ObservableObject {
    static let shared = PeopleStore()

    @Published private(set) var people: [Person] = []
    /// Les paires d'identités pour lesquelles « Non » a été répondu (« La même personne ? »).
    private(set) var declined: Set<String> = []

    private var images: [String: NSImage] = [:]
    private var pendingIcons: [String: String] = [:]       // « compte|notification » → clé de l'identité, pour l'icône qui arrive en second
    private var avatarTried: Set<String> = []
    private var saveWork: DispatchWorkItem?
    private var fastTimer: Timer?

    static var dir: URL { Paths.support.appendingPathComponent("avatars", isDirectory: true) }
    static var file: URL { Paths.support.appendingPathComponent("people.json") }

    private init() {
        if PeopleClock.fast {
            // un rappel doit revenir en une seconde : la vérification ne peut pas attendre la minuterie de 30 s
            fastTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.minuteTick() } }
        }
    }

    // MARK: lecture

    var visible: [Person] { people.filter { $0.state != .hidden } }
    var waiting: [Person] { people.filter { $0.state == .waiting }.sorted { $0.rank > $1.rank } }
    /// Du retour le plus proche au plus lointain.
    var later: [Person] { people.filter { $0.state == .later }.sorted { ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture) } }
    var recent: [Person] { people.filter { $0.state == .recent }.sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) } }
    var hidden: [Person] { people.filter { $0.state == .hidden } }
    /// Le prochain retour d'un « plus tard » (phrase de l'écran « Personne n'attend »).
    var nextReturn: Person? { later.first }

    func person(_ id: UUID?) -> Person? { id.flatMap { id in people.first { $0.id == id } } }
    private func index(_ id: UUID) -> Int? { people.firstIndex { $0.id == id } }

    /// Recherche sans accents ni casse, sur le nom affiché et les noms des identités.
    func matches(_ p: Person, _ query: String) -> Bool {
        let q = PeopleFormat.normalize(query)
        guard !q.isEmpty else { return true }
        return ([p.displayName] + p.identities.map { $0.name }).contains { PeopleFormat.normalize($0).contains(q) }
    }

    /// Les noms des services d'une personne, dans l'ordre : « WhatsApp et Instagram ».
    func serviceNames(_ p: Person) -> [String] {
        p.accountIDs.compactMap { id in AppModel.shared.accounts.first { $0.id == id }?.displayName }
    }

    // MARK: avatars

    func image(for p: Person) -> NSImage? {
        // l'avatar de la dernière identité, sinon celui de la première qui en a un
        for i in [p.latest].compactMap({ $0 }) + p.identities {
            if let n = i.avatar, let img = image(named: n) { return img }
        }
        return nil
    }

    private func image(named n: String) -> NSImage? {
        if let i = images[n] { return i }
        guard !DemoMode.enabled, let i = NSImage(contentsOf: Self.dir.appendingPathComponent(n)) else { return nil }
        images[n] = i
        return i
    }

    private static func hash(_ s: String) -> String {
        SHA256.hash(data: Data(s.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    /// PNG carré de 72 px, recadré au centre.
    private static func avatarPNG(_ img: NSImage) -> Data? {
        let size = 72, s = img.size
        guard s.width >= 16, s.height >= 16,
              let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                         isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.imageInterpolation = .high
        let side = min(s.width, s.height)
        img.draw(in: NSRect(x: 0, y: 0, width: size, height: size), from: NSRect(x: (s.width - side) / 2, y: (s.height - side) / 2, width: side, height: side),
                 operation: .copy, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])
    }

    private func setAvatar(_ img: NSImage, identity key: String) {
        guard let png = Self.avatarPNG(img), let small = NSImage(data: png) else { return }
        let name = Self.hash(key) + ".png"
        images[name] = small
        if !DemoMode.enabled {
            try? FileManager.default.createDirectory(at: Self.dir, withIntermediateDirectories: true)
            try? png.write(to: Self.dir.appendingPathComponent(name), options: .atomic)
        }
        for i in people.indices {
            for j in people[i].identities.indices where people[i].identities[j].key == key { people[i].identities[j].avatar = name }
        }
        changed()
    }

    private func avatar(fromDataURL s: String, identity key: String) {
        guard s.hasPrefix("data:image/"), let comma = s.firstIndex(of: ","), s[s.startIndex..<comma].contains(";base64"),
              let data = Data(base64Encoded: String(s[s.index(after: comma)...])), data.count <= 400_000, let img = NSImage(data: data) else { return }
        setAvatar(img, identity: key)
    }

    /// Une icône `https:` est téléchargée par l'appli : session éphémère, sans cookies, 256 Ko au plus.
    private func download(_ url: URL, identity key: String) {
        guard url.scheme == "https" else { return }
        Task {
            let cfg = URLSessionConfiguration.ephemeral
            cfg.httpCookieStorage = nil; cfg.timeoutIntervalForRequest = 15
            var req = URLRequest(url: url)
            req.setValue(Browser.userAgent, forHTTPHeaderField: "User-Agent")
            guard let (data, resp) = try? await URLSession(configuration: cfg).data(for: req), (resp as? HTTPURLResponse)?.statusCode == 200,
                  data.count <= 262_144, let img = NSImage(data: data) else { return }
            await MainActor.run { self.setAvatar(img, identity: key) }
        }
    }

    /// L'icône d'une notification qui n'a pu être convertie que dans la page (`blob:`) arrive dans un second message.
    func iconArrived(accountID: UUID, noteID: Int, dataURL: String) {
        guard let key = pendingIcons["\(accountID.uuidString)|\(noteID)"] else { return }
        avatar(fromDataURL: dataURL, identity: key)
    }

    // MARK: ingestion

    /// Une notification reçue par un compte suivi. Pas de titre, ou un titre égal au nom du service : pas d'auteur, pas de personne.
    func ingest(account: Account, title: String, body: String, icon: String?, noteID: Int?, link: String?) {
        guard account.followsPeople else { return }
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let n = PeopleFormat.normalize(name)
        guard !n.isEmpty, n != PeopleFormat.normalize(account.displayName), n != PeopleFormat.normalize(account.def?.name ?? "") else { return }
        let key = Identity.key(account.id, name)
        let now = PeopleClock.now
        var pi = people.firstIndex { $0.identities.contains { $0.key == key } }
        if let i = pi, people[i].state == .hidden { return }
        if pi == nil {
            people.append(Person(identities: [Identity(accountID: account.id, name: name)]))
            pi = people.count - 1
        }
        let i = pi!
        let j = people[i].identities.firstIndex { $0.key == key }!
        people[i].identities[j].count += 1
        people[i].identities[j].noteID = noteID
        people[i].identities[j].link = link ?? people[i].identities[j].link
        people[i].identities[j].last = now
        people[i].identities[j].preview = body
        people[i].state = .waiting
        people[i].date = nil
        people[i].reminder = false
        if let noteID {
            pendingIcons["\(account.id.uuidString)|\(noteID)"] = key
            if pendingIcons.count > 100 { pendingIcons.removeAll() }
        }
        if let icon, !icon.isEmpty, !avatarTried.contains(key) {
            avatarTried.insert(key)
            if icon.hasPrefix("data:") { avatar(fromDataURL: icon, identity: key) } else if let u = URL(string: icon) { download(u, identity: key) }
        }
        Browser.debug("personne : \(name) (\(account.displayName)), \(people[i].count) en attente")
        changed()
    }

    /// Le compteur d'un service est revenu à zéro : « lu ». Les compteurs de ses identités tombent à 0 ; une personne dont tous les
    /// compteurs sont à 0 passe dans « Récemment ». (Un service sans compteur lisible ne fait jamais sortir personne : il faut « Fait ».)
    func unreadCleared(_ accountID: UUID) {
        guard PeoplePrefs.exitOnRead else { return }
        let now = PeopleClock.now
        var any = false
        for i in people.indices {
            var touched = false
            for j in people[i].identities.indices where people[i].identities[j].accountID == accountID && people[i].identities[j].count > 0 {
                people[i].identities[j].count = 0; touched = true
            }
            if touched, people[i].state == .waiting, people[i].count == 0 {
                people[i].state = .recent; people[i].date = now; people[i].reminder = false; any = true
            }
        }
        if any { Browser.debug("personnes : sortie de « Vous attendent » (lu)"); changed() }
    }

    func accountRemoved(_ id: UUID) {
        for i in people.indices { people[i].identities.removeAll { $0.accountID == id } }
        people.removeAll { $0.identities.isEmpty }
        changed()
    }

    // MARK: actions

    /// Ouvrir une personne : le compte du dernier message (ou celui demandé) s'ouvre, puis le clic de sa dernière notification est rejoué.
    /// Sans objet à rejouer (veille, rechargement), le service s'ouvre simplement. Ouvrir ne retire pas la personne de « Vous attendent ».
    func open(_ id: UUID, account: UUID? = nil, suggest: Bool = true) {
        guard let p = person(id) else { return }
        let m = AppModel.shared
        let alive = p.accountIDs.filter { a in m.accounts.contains { $0.id == a } }
        guard let target = [account, p.lastAccount].compactMap({ $0 }).first(where: { alive.contains($0) }) ?? alive.first else { return }
        m.select(target, launch: true)
        m.currentPersonID = id
        if let ident = p.identities.filter({ $0.accountID == target }).max(by: { $0.last < $1.last }) {
            m.sessions[target]?.replayClick(noteID: ident.noteID, link: ident.link)
        }
        if suggest, account == nil, let q = suggestion(for: id) {
            // une autre identité au nom proche : « La même personne ? » (bulle sous la capsule de la personne)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { FeedBubbles.shared.show(.merge(id, q.0.id)) }
        }
    }

    /// Fait : la personne passe dans « Récemment », compteurs à 0. La conversation reste affichée. ⌘Z annule.
    func done(_ id: UUID) {
        guard let i = index(id), people[i].state != .recent else { return }
        let before = people[i]
        for j in people[i].identities.indices { people[i].identities[j].count = 0 }
        people[i].state = .recent; people[i].date = PeopleClock.now; people[i].reminder = false
        registerUndo(restoring: before, name: L.t("people.done"))
        changed()
    }

    /// Plus tard : elle revient à l'heure dite (voir `minuteTick`).
    func later(_ id: UUID, until: Date) {
        guard let i = index(id) else { return }
        let before = people[i]
        people[i].state = .later; people[i].date = until; people[i].reminder = false
        registerUndo(restoring: before, name: L.t("people.later"))
        changed()
    }

    /// Une vérification par minute (la minuterie du modèle) : le retour des « plus tard », et le ménage de « Récemment ».
    func minuteTick() {
        let now = PeopleClock.now
        var back: [Person] = []
        for i in people.indices where people[i].state == .later {
            guard let d = people[i].date, d <= now else { continue }
            people[i].state = .waiting; people[i].reminder = true; people[i].date = d
            back.append(people[i])
        }
        let before = people.count
        pruneRecent(now)
        if !back.isEmpty || people.count != before {
            changed()
            for p in back {
                Browser.debug("rappel : \(p.displayName)")
                Notifier.reminder(person: p.id, name: p.displayName, preview: p.preview)
            }
        }
    }

    /// Les personnes plus vieilles que la durée choisie quittent « Récemment » (au lancement, puis à chaque vérification, donc à minuit).
    private func pruneRecent(_ now: Date = PeopleClock.now) {
        let cut = now.addingTimeInterval(-Double(PeoplePrefs.recentDaysKept) * 86_400)
        let old: (Person) -> Bool = { $0.state == .recent && ($0.date ?? now) < cut }
        if people.contains(where: old) { people.removeAll(where: old) }          // pas de publication inutile toutes les 30 s
    }

    func rename(_ id: UUID, to name: String) {
        guard let i = index(id) else { return }
        let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
        people[i].customName = t.isEmpty || t == people[i].identities.first?.name ? nil : t
        changed()
    }

    /// « Retirer de la liste » : la personne est supprimée et revient au prochain message.
    func remove(_ id: UUID) {
        people.removeAll { $0.id == id }
        if AppModel.shared.currentPersonID == id { AppModel.shared.currentPersonID = nil }
        changed()
    }

    /// « Masquer cette personne » : plus jamais listée, mais ses identités restent reconnues pour le rester.
    func hide(_ id: UUID) {
        guard let i = index(id) else { return }
        people[i].state = .hidden; people[i].date = nil; people[i].reminder = false
        for j in people[i].identities.indices { people[i].identities[j].count = 0 }
        if AppModel.shared.currentPersonID == id { AppModel.shared.currentPersonID = nil }
        changed()
    }

    func unhide(_ id: UUID) {
        guard let i = index(id) else { return }
        people[i].state = .recent; people[i].date = PeopleClock.now
        changed()
    }

    /// Efface la liste, les paires refusées et les avatars (Réglages › Personnes › Confidentialité).
    func clearAll() {
        people = []; declined = []; images = [:]; avatarTried = []; pendingIcons = [:]
        AppModel.shared.currentPersonID = nil
        if !DemoMode.enabled {
            try? FileManager.default.removeItem(at: Self.file)
            try? FileManager.default.removeItem(at: Self.dir)
        }
        changed()
    }

    // MARK: regroupement

    private static func pairKey(_ a: Identity, _ b: Identity) -> String { [a.key, b.key].sorted().joined(separator: "~") }

    /// Une autre personne, d'un autre compte, au nom proche (« Léa Martin » et « lea.martin »), sauf si « Non » a déjà été répondu.
    func suggestion(for id: UUID) -> (Person, Identity, Identity)? {
        guard let p = person(id), p.state != .hidden else { return nil }
        for q in people where q.id != id && q.state != .hidden {
            for a in p.identities {
                for b in q.identities where a.accountID != b.accountID && PeopleFormat.close(a.name, b.name) && !declined.contains(Self.pairKey(a, b)) {
                    return (q, a, b)
                }
            }
        }
        return nil
    }

    func decline(_ a: UUID, _ b: UUID) {
        guard let p = person(a), let q = person(b) else { return }
        for x in p.identities { for y in q.identities { declined.insert(Self.pairKey(x, y)) } }
        changed()
    }

    /// « Regrouper » : les identités rejoignent la personne `keep` ; les compteurs s'additionnent, le dernier aperçu gagne.
    func merge(_ keep: UUID, with other: UUID) {
        guard keep != other, let i = index(keep), let j = index(other) else { return }
        let a = people[i], b = people[j]
        var m = a
        m.identities = a.identities + b.identities
        let order: [Person.State] = [.waiting, .later, .recent, .hidden]
        if let rb = order.firstIndex(of: b.state), let ra = order.firstIndex(of: a.state), rb < ra {
            m.state = b.state; m.date = b.date; m.reminder = b.reminder
        } else if a.state == b.state {
            m.reminder = a.reminder || b.reminder
            if a.state == .later { m.date = min(a.date ?? .distantFuture, b.date ?? .distantFuture) }
            if a.state == .recent { m.date = max(a.date ?? .distantPast, b.date ?? .distantPast) }
        }
        people[i] = m
        people.remove(at: j)
        changed()
    }

    /// « Séparer » : chaque identité redevient une personne.
    func split(_ id: UUID) {
        guard let i = index(id), people[i].identities.count > 1 else { return }
        let p = people[i]
        people[i].identities = [p.identities[0]]
        for ident in p.identities.dropFirst() {
            var q = Person(identities: [ident])
            q.state = p.state; q.date = p.date; q.reminder = p.reminder
            people.append(q)
        }
        changed()
    }

    // MARK: annulation (⌘Z)

    /// Le gestionnaire d'annulation de la fenêtre principale : « Fait » et « Plus tard » s'annulent (et se rétablissent).
    private func registerUndo(restoring before: Person, name: String) {
        guard let um = Presence.shared.mainWindow?.undoManager else { return }
        um.registerUndo(withTarget: self) { s in MainActor.assumeIsolated { s.restore(before, name: name) } }
        um.setActionName(name)
    }

    private func restore(_ p: Person, name: String) {
        guard let i = index(p.id) else { return }
        let current = people[i]
        people[i] = p
        registerUndo(restoring: current, name: name)
        changed()
    }

    // MARK: enregistrement

    func load() {
        guard !DemoMode.enabled else { return }
        if let d = try? Data(contentsOf: Self.file) {
            let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
            if let f = try? dec.decode(PeopleFile.self, from: d) { people = f.people; declined = Set(f.declined) }
        }
        pruneRecent()
    }

    private func changed() {
        scheduleSave()
        objectWillChange.send()
    }

    private func scheduleSave() {
        guard !DemoMode.enabled else { return }
        saveWork?.cancel()
        let w = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.save() } }
        saveWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: w)
    }

    func save() {
        guard !DemoMode.enabled else { return }
        try? FileManager.default.createDirectory(at: Paths.support, withIntermediateDirectories: true)
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]; enc.dateEncodingStrategy = .iso8601
        if let d = try? enc.encode(PeopleFile(people: people, declined: declined.sorted())) { try? d.write(to: Self.file, options: .atomic) }
    }

    // MARK: essais (`--people <état>`, `--people-ingest`)

    /// La liste fictive des maquettes (G1 à G8), à l'heure de la maquette : vendredi 13 novembre 2026, 18:06.
    func loadDemo(_ state: String) {
        guard DemoMode.enabled else { return }
        let cal = Calendar.current
        var c = DateComponents(); c.year = 2026; c.month = 11; c.day = 13; c.hour = 18; c.minute = 6
        let now = cal.date(from: c) ?? Date()
        PeopleClock.base = now
        func at(_ h: Int, _ m: Int, day: Int = 0) -> Date {
            let d = cal.date(byAdding: .day, value: day, to: cal.startOfDay(for: now)) ?? now
            return cal.date(bySettingHour: h, minute: m, second: 0, of: d) ?? d
        }
        let acc = AppModel.shared.accounts
        func ident(_ key: String, _ name: String, _ count: Int, _ preview: String, _ last: Date) -> Identity {
            var i = Identity(accountID: acc.first { $0.key == key }?.id ?? UUID(), name: name)
            i.count = count; i.preview = preview; i.last = last
            return i
        }
        func person(_ ids: [Identity], tone: Int, _ st: Person.State = .waiting, date: Date? = nil, reminder: Bool = false) -> Person {
            var p = Person(identities: ids); p.tone = tone; p.state = st; p.date = date; p.reminder = reminder
            return p
        }
        PeoplePrefs.demoIntroShown = state != "intro"
        declined = []
        people = []
        if state == "intro" { return }
        let lea = ident("wa", "Léa Martin", 2, "J'ai réservé chez Fernand, 20 h 30.", at(18, 4))
        let leaIG = ident("ig", "lea.martin", 1, "Tu as vu le menu ?", at(16, 5))
        let karim = ident("ms", "Karim Benali", 1, "Tu passes à quelle heure samedi ?", at(17, 52))
        let atlas = ident("sl", "Équipe Atlas", 3, "Sophie : la démo passe à jeudi 10 h", at(17, 30))
        let nina = person([ident("ig", "Nina Costa", 0, "Merci !", at(12, 0))], tone: 6, .later, date: at(9, 0, day: 3))
        if state == "calm" {
            var l = lea; l.count = 0
            var k = karim; k.count = 0
            var a = atlas; a.count = 0
            people = [person([l], tone: 0, .recent, date: at(18, 12)), person([k], tone: 1, .recent, date: at(18, 5)), person([a], tone: 3, .recent, date: at(17, 41)), nina]
            return
        }
        // Léa regroupée (G1, G2, G5) ou ses deux identités encore séparées (G3)
        if state == "merge" {
            people = [person([lea], tone: 0), person([leaIG], tone: 0)]
        } else {
            people = [person([lea, leaIG], tone: 0)]
        }
        people += [
            person([karim], tone: 1),
            person([atlas], tone: 3),
            person([ident("dc", "Julien Dubois", 0, "Le devis est en pièce jointe", at(8, 40))], tone: 2, .waiting, date: at(9, 0), reminder: true),
            nina,
            person([ident("ig", "Sophie Laurent", 0, "Ok !", at(16, 12))], tone: 5, .recent, date: at(16, 12)),
            person([ident("tg", "Marc Roux", 0, "À demain", at(15, 40))], tone: 4, .recent, date: at(15, 40)),
        ]
        // deux personnes masquées (Réglages › Personnes, G8)
        people += [person([ident("ig", "Hugo Perrin", 0, "", at(10, 0, day: -2))], tone: 2, .hidden), person([ident("wa", "Inès Caron", 0, "", at(11, 0, day: -3))], tone: 5, .hidden)]
        if state == "goto" { people.append(person([ident("wa", "Maman", 0, "Bisous, à dimanche", at(20, 0, day: -1))], tone: 7, .recent, date: at(20, 0, day: -1))) }
    }

    /// `--people-ingest "Nom|clé|texte"` : simule une notification reçue par le compte de cette clé.
    func demoIngest(_ spec: String) {
        let p = spec.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard p.count >= 3, let a = AppModel.shared.accounts.first(where: { $0.key == p[1] }) else { print("people: compte introuvable pour « \(spec) »"); return }
        ingest(account: a, title: p[0], body: p[2...].joined(separator: "|"), icon: nil, noteID: nil, link: nil)
        print(dump())
    }

    func dump() -> String {
        func line(_ p: Person) -> String {
            let names = p.identities.map { i in "\(i.name)×\(i.count)@\(AppModel.shared.accounts.first { $0.id == i.accountID }?.key ?? "?")\(i.avatar == nil ? "" : "[avatar]")" }.joined(separator: ", ")
            return "  \(p.displayName) · \(names) · \(p.state.rawValue)\(p.reminder ? " (rappel)" : "") · \(p.preview)"
        }
        return "people:\n" + (waiting + later + recent + hidden).map(line).joined(separator: "\n")
    }
}

// MARK: - Avatars et pastilles

/// Pastille du service : tuile de 15 (13 dans les lignes de 42), contour `ring`.
struct ServiceBadge: View {
    let account: Account
    var icon: NSImage?
    let size: CGFloat
    var body: some View {
        ServiceTile(account: account, icon: icon, size: size).glyph(0.55)
            .background(RoundedRectangle(cornerRadius: size * 0.27 + 2, style: .continuous).fill(Theme.ring).padding(-2))
    }
}

/// Avatar rond : l'image reçue, sinon les initiales sur un dégradé. `badge` : taille de la pastille du service du dernier message.
struct PersonAvatar: View {
    let person: Person
    var size: CGFloat
    var badge: CGFloat? = nil
    /// Le compte de la pastille ; par défaut celui du dernier message.
    var accountID: UUID? = nil

    var body: some View {
        let img = PeopleStore.shared.image(for: person)
        let tone = PeopleFormat.tones[person.toneIndex % PeopleFormat.tones.count]
        ZStack {
            if let img {
                Image(nsImage: img).resizable().interpolation(.high).scaledToFill()
            } else {
                LinearGradient(colors: [Color(hex: tone.0), Color(hex: tone.1)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Text(PeopleFormat.initials(person.displayName)).font(.system(size: (size * 0.36).rounded(), weight: .semibold)).foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(alignment: .bottomTrailing) {
            if let b = badge, let a = (accountID ?? person.lastAccount).flatMap({ id in AppModel.shared.accounts.first { $0.id == id } }) {
                ServiceBadge(account: a, icon: AppModel.shared.sessions[a.id]?.icon, size: b).offset(x: 3, y: 3)
            }
        }
        .frame(width: size, height: size)
    }
}
