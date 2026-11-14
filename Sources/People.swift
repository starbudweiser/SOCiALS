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
    /// `--fast-later` ou `--fast-moments` : une heure passe en une seconde (pour voir un rappel revenir, ou un moment livrer son résumé).
    static let fast = CommandLine.arguments.contains("--fast-later") || CommandLine.arguments.contains("--fast-moments")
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

    /// L'heure d'un moment : « 13 h », « 13 h 30 » en français ; « 1 PM », « 1:30 PM » en anglais ; « 13:00 » en espagnol et en italien.
    static func hourLabel(_ d: Date) -> String {
        let c = PeopleClock.calendar.dateComponents([.hour, .minute], from: d)
        let h = c.hour ?? 0, m = c.minute ?? 0
        switch L.lang {
        case "fr": return m == 0 ? "\(h) h" : "\(h) h \(String(format: "%02d", m))"
        case "en": return df(m == 0 ? "h a" : "h:mm a").string(from: d)
        default: return df("H:mm").string(from: d)
        }
    }
    /// Pluriel : 1 est le singulier (et 0 en français).
    static func one(_ n: Int) -> Bool { n == 1 || (n == 0 && L.lang == "fr") }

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
    /// Les 10 derniers messages reçus depuis que la personne a été traitée : la matière du résumé. Ils ne quittent jamais le Mac.
    var recent: [Recent] = []

    init(accountID: UUID, name: String) { self.accountID = accountID; self.name = name }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        accountID = try c.decode(UUID.self, forKey: .accountID)
        name = try c.decode(String.self, forKey: .name)
        avatar = try c.decodeIfPresent(String.self, forKey: .avatar)
        count = try c.decodeIfPresent(Int.self, forKey: .count) ?? 0
        noteID = try c.decodeIfPresent(Int.self, forKey: .noteID)
        link = try c.decodeIfPresent(String.self, forKey: .link)
        last = try c.decodeIfPresent(Date.self, forKey: .last) ?? .distantPast
        preview = try c.decodeIfPresent(String.self, forKey: .preview) ?? ""
        recent = try c.decodeIfPresent([Recent].self, forKey: .recent) ?? []
    }

    var key: String { Identity.key(accountID, name) }
    static func key(_ account: UUID, _ name: String) -> String { account.uuidString + "|" + PeopleFormat.normalize(name) }
}

struct Person: Codable, Identifiable, Equatable {
    /// `held` : gardée pour le prochain résumé ; `digest` : dans un résumé livré, pas encore rangée (voir `digestID`).
    enum State: String, Codable { case waiting, later, recent, hidden, held, digest }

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
    /// « Toujours me prévenir » et « Mettre en sourdine » : exclusifs.
    var close = false
    var muted = false
    /// Le résumé livré où elle se trouve (état `digest`).
    var digestID: UUID?

    init(identities: [Identity]) { self.identities = identities }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        identities = try c.decode([Identity].self, forKey: .identities)
        customName = try c.decodeIfPresent(String.self, forKey: .customName)
        state = try c.decodeIfPresent(State.self, forKey: .state) ?? .waiting
        date = try c.decodeIfPresent(Date.self, forKey: .date)
        reminder = try c.decodeIfPresent(Bool.self, forKey: .reminder) ?? false
        tone = try c.decodeIfPresent(Int.self, forKey: .tone)
        close = try c.decodeIfPresent(Bool.self, forKey: .close) ?? false
        muted = try c.decodeIfPresent(Bool.self, forKey: .muted) ?? false
        digestID = try c.decodeIfPresent(UUID.self, forKey: .digestID)
    }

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
    /// Le calme (étape 4) : le résumé livré non rangé, les notifications gardées des comptes sans liste, le journal du jour, le dernier moment traité.
    var digest: Digest?
    var held: [HeldAccount]?
    var log: [CalmLogEntry]?
    var lastMoment: Date?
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
    /// Le calme : le résumé livré, les notifications gardées des comptes que la liste ne suit pas, le journal du jour et le dernier moment traité.
    private(set) var digest: Digest?
    private(set) var heldAccounts: [HeldAccount] = []
    private(set) var calmLog: [CalmLogEntry] = []
    private(set) var lastMoment: Date?
    /// La rédaction du résumé en cours (Apple Intelligence), pour ne pas en lancer deux.
    private var writing: Task<Void, Never>?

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
    /// « Vous attendent » : jamais une personne en sourdine, ni une personne gardée pour un résumé.
    var waiting: [Person] { people.filter { $0.state == .waiting && !$0.muted }.sorted { $0.rank > $1.rank } }
    /// Du retour le plus proche au plus lointain.
    var later: [Person] { people.filter { $0.state == .later && !$0.muted }.sorted { ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture) } }
    var recent: [Person] { people.filter { $0.state == .recent && !$0.muted }.sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) } }
    /// « En sourdine » : toutes les personnes mises en sourdine, quel que soit leur état.
    var muted: [Person] { people.filter { $0.muted && $0.state != .hidden }.sorted { $0.lastDate > $1.lastDate } }
    /// Gardées pour le prochain résumé.
    var held: [Person] { people.filter { $0.state == .held }.sorted { $0.lastDate > $1.lastDate } }
    /// Tout ce qui attend le prochain résumé : personnes et comptes, et leurs messages.
    var nextSummary: (people: Int, messages: Int) {
        let h = held
        return (h.count + heldAccounts.count, h.reduce(0) { $0 + max(1, $1.count) } + heldAccounts.reduce(0) { $0 + $1.count })
    }
    /// Les personnes d'un résumé livré qui n'ont pas encore été rangées, dans l'ordre de leurs entrées.
    var liveEntries: [DigestEntry] {
        guard let d = digest else { return [] }
        return d.entries.filter { e in
            if let pid = e.personID { return person(pid).map { $0.state == .digest && $0.digestID == d.id } ?? false }
            return true
        }
    }
    /// Le résumé livré, tant qu'il lui reste une entrée.
    var liveDigest: Digest? { liveEntries.isEmpty ? nil : digest }
    /// Toutes les personnes que la recherche doit retrouver (même gardées, en résumé ou en sourdine), sans doublon.
    var searchable: [Person] {
        var seen = Set<UUID>(), out: [Person] = []
        for p in waiting + held + people.filter({ $0.state == .digest }) + later + recent + muted where seen.insert(p.id).inserted { out.append(p) }
        return out
    }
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

    /// Une notification reçue par un compte suivi. Pas de titre, ou un titre égal au nom du service : pas d'auteur, pas de personne (nil).
    /// Rend la personne touchée ; `Calm.decide` choisit ensuite ce qu'on en fait, et `settle` l'applique.
    @discardableResult
    func ingest(account: Account, title: String, body: String, icon: String?, noteID: Int?, link: String?) -> Person? {
        guard account.followsPeople else { return nil }
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let n = PeopleFormat.normalize(name)
        guard !n.isEmpty, n != PeopleFormat.normalize(account.displayName), n != PeopleFormat.normalize(account.def?.name ?? "") else { return nil }
        let key = Identity.key(account.id, name)
        let now = PeopleClock.now
        var pi = people.firstIndex { $0.identities.contains { $0.key == key } }
        if let i = pi, people[i].state == .hidden { return nil }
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
        // la matière du résumé : les 10 derniers messages (la page notifie parfois deux fois le même, à quelques secondes d'écart)
        if !body.isEmpty {
            var r = people[i].identities[j].recent
            if let l = r.last, l.text == body, now.timeIntervalSince(l.date) < 5 {} else { r.append(Recent(text: body, date: now)) }
            people[i].identities[j].recent = Array(r.suffix(10))
        }
        people[i].state = .waiting
        people[i].digestID = nil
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
        return people[i]
    }

    /// Applique la décision du calme à ce qui vient d'arriver : `hold` garde la personne (ou, sans personne, le compte) pour le prochain résumé.
    func settle(person: Person?, account: Account, decision: CalmDecision, title: String, body: String) {
        let now = PeopleClock.now
        if let person, let i = index(person.id) {
            if decision == .hold { people[i].state = .held; people[i].date = nil; people[i].reminder = false; people[i].digestID = nil }
        } else if decision == .hold {
            let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
            if let k = heldAccounts.firstIndex(where: { $0.accountID == account.id }) {
                heldAccounts[k].count += 1; heldAccounts[k].last = now
                if !t.isEmpty { heldAccounts[k].lastTitle = t }
            } else {
                heldAccounts.append(HeldAccount(accountID: account.id, count: 1, last: now, lastTitle: t.isEmpty ? body : t))
            }
        }
        switch decision {
        case .hold: log(.held, now)
        case .bannerClose: log(.close, now)
        default: break
        }
        changed()
    }

    func log(_ kind: CalmLogEntry.Kind, _ date: Date) {
        let cal = PeopleClock.calendar
        calmLog.removeAll { !cal.isDate($0.date, inSameDayAs: date) }
        calmLog.append(CalmLogEntry(kind: kind, date: date))
    }
    /// Le journal d'aujourd'hui (remis à zéro à minuit).
    var todayLog: [CalmLogEntry] { calmLog.filter { PeopleClock.calendar.isDate($0.date, inSameDayAs: PeopleClock.now) } }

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
            if touched, [.waiting, .held, .digest].contains(people[i].state), people[i].count == 0 {
                people[i].state = .recent; people[i].date = now; people[i].reminder = false; people[i].digestID = nil; clearRecent(i); any = true
            }
        }
        if any { Browser.debug("personnes : sortie de « Vous attendent » (lu)"); changed() }
    }

    func accountRemoved(_ id: UUID) {
        for i in people.indices { people[i].identities.removeAll { $0.accountID == id } }
        people.removeAll { $0.identities.isEmpty }
        heldAccounts.removeAll { $0.accountID == id }
        digest?.entries.removeAll { $0.accountID == id }
        changed()
    }

    // MARK: actions

    /// Ouvrir une personne : le compte du dernier message (ou celui demandé) s'ouvre, puis le clic de sa dernière notification est rejoué.
    /// Sans objet à rejouer (veille, rechargement), le service s'ouvre simplement. Ouvrir ne retire pas la personne de « Vous attendent ».
    /// Le compte qui s'ouvre pour une personne : celui demandé, sinon celui du dernier message, sinon le premier encore présent.
    func targetAccount(for p: Person, account: UUID? = nil) -> UUID? {
        let m = AppModel.shared
        let alive = p.accountIDs.filter { a in m.accounts.contains { $0.id == a } }
        return [account, p.lastAccount].compactMap({ $0 }).first(where: { alive.contains($0) }) ?? alive.first
    }

    /// `glance` : le coup d'œil affiche la conversation dans sa propre vue (prêtée) ; la sélection de la fenêtre principale ne change pas.
    func open(_ id: UUID, account: UUID? = nil, suggest: Bool = true, glance: Bool = false) {
        guard let p = person(id) else { return }
        let m = AppModel.shared
        guard let target = targetAccount(for: p, account: account) else { return }
        if !glance { ColumnsCenter.shared.route(person: id, account: target) }          // hors côte à côte : le service s'ouvre, puis la personne
        if let i = index(id), people[i].state == .held || people[i].state == .digest {
            people[i].state = .waiting; people[i].digestID = nil; changed()          // elle quitte le résumé
        }
        if let ident = p.identities.filter({ $0.accountID == target }).max(by: { $0.last < $1.last }) {
            // un compte fermé : le rejeu du clic attend son ouverture (la personne s'ouvre sur la plaque de verrou)
            LockCenter.shared.whenUnlocked(target) { m.sessions[target]?.replayClick(noteID: ident.noteID, link: ident.link) }
        }
        if suggest, !glance, account == nil, let q = suggestion(for: id) {
            // une autre identité au nom proche : « La même personne ? » (bulle sous la capsule de la personne)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { FeedBubbles.shared.show(.merge(id, q.0.id)) }
        }
    }

    private func clearRecent(_ i: Int) { for j in people[i].identities.indices { people[i].identities[j].recent = [] } }

    /// Fait : la personne passe dans « Récemment », compteurs à 0. La conversation reste affichée. ⌘Z annule.
    func done(_ id: UUID) {
        guard let i = index(id), people[i].state != .recent else { return }
        let before = people[i]
        for j in people[i].identities.indices { people[i].identities[j].count = 0 }
        people[i].state = .recent; people[i].date = PeopleClock.now; people[i].reminder = false; people[i].digestID = nil
        clearRecent(i)
        registerUndo(restoring: before, name: L.t("people.done"))
        changed()
    }

    /// Plus tard : elle revient à l'heure dite (voir `minuteTick`).
    func later(_ id: UUID, until: Date) {
        guard let i = index(id) else { return }
        let before = people[i]
        people[i].state = .later; people[i].date = until; people[i].reminder = false; people[i].digestID = nil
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
            for p in back where !p.muted {          // la sourdine ne sonne jamais
                Browser.debug("rappel : \(p.displayName)")
                Notifier.reminder(person: p.id, name: p.displayName, preview: p.preview)
            }
        }
        momentTick(now)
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
        if AppModel.shared.selectedDigestID != nil, liveDigest == nil { AppModel.shared.selectedDigestID = nil }
        if AppModel.shared.currentPersonID == id { AppModel.shared.currentPersonID = nil }
        changed()
    }

    /// « Masquer cette personne » : plus jamais listée, mais ses identités restent reconnues pour le rester.
    func hide(_ id: UUID) {
        guard let i = index(id) else { return }
        people[i].state = .hidden; people[i].date = nil; people[i].reminder = false; people[i].digestID = nil
        for j in people[i].identities.indices { people[i].identities[j].count = 0 }
        clearRecent(i)
        if AppModel.shared.currentPersonID == id { AppModel.shared.currentPersonID = nil }
        changed()
    }

    func unhide(_ id: UUID) {
        guard let i = index(id) else { return }
        people[i].state = .recent; people[i].date = PeopleClock.now
        changed()
    }

    /// « Toujours me prévenir » et « Mettre en sourdine » : l'un retire l'autre.
    func setClose(_ id: UUID, _ on: Bool) {
        guard let i = index(id) else { return }
        people[i].close = on
        if on { people[i].muted = false }
        changed()
    }

    func setMuted(_ id: UUID, _ on: Bool) {
        guard let i = index(id) else { return }
        people[i].muted = on
        if on { people[i].close = false }
        changed()
    }

    /// Efface la liste, les paires refusées et les avatars (Réglages › Personnes › Confidentialité).
    func clearAll() {
        people = []; declined = []; images = [:]; avatarTried = []; pendingIcons = [:]
        digest = nil; heldAccounts = []; calmLog = []
        AppModel.shared.selectedDigestID = nil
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
        let order: [Person.State] = [.waiting, .held, .digest, .later, .recent, .hidden]
        if let rb = order.firstIndex(of: b.state), let ra = order.firstIndex(of: a.state), rb < ra {
            m.state = b.state; m.date = b.date; m.reminder = b.reminder
        } else if a.state == b.state {
            m.reminder = a.reminder || b.reminder
            if a.state == .later { m.date = min(a.date ?? .distantFuture, b.date ?? .distantFuture) }
            if a.state == .recent { m.date = max(a.date ?? .distantPast, b.date ?? .distantPast) }
        }
        m.close = a.close || b.close
        m.muted = (a.muted || b.muted) && !m.close
        if m.state != .digest { m.digestID = nil } else { m.digestID = (a.state == .digest ? a.digestID : b.digestID) }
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
            q.state = p.state; q.date = p.date; q.reminder = p.reminder; q.digestID = p.digestID; q.close = p.close; q.muted = p.muted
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
            if let f = try? dec.decode(PeopleFile.self, from: d) {
                people = f.people; declined = Set(f.declined)
                digest = f.digest; heldAccounts = f.held ?? []; calmLog = f.log ?? []; lastMoment = f.lastMoment
            }
        }
        pruneRecent()
    }

    func changed() {
        scheduleSave()
        objectWillChange.send()
        Presence.shared.refresh()          // la pastille compte « Vous attendent » par moments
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
        if let d = try? enc.encode(redactedForDisk()) { try? d.write(to: Self.file, options: .atomic) }
    }

    /// Ce qui part sur le disque : une COPIE où les aperçus et les messages récents des comptes protégés sont vidés (identités, entrées de résumé, comptes gardés).
    /// En mémoire rien n'est effacé, sinon les aperçus disparaîtraient aussi après le déverrouillage. Les noms et les avatars restent.
    private func redactedForDisk() -> PeopleFile {
        let lock = LockCenter.shared
        var out = people
        var protectedPeople = Set<UUID>()
        for i in out.indices {
            var touched = false
            for j in out[i].identities.indices where lock.isProtected(out[i].identities[j].accountID) {
                out[i].identities[j].preview = ""
                out[i].identities[j].recent = []
                touched = true
            }
            if touched { protectedPeople.insert(out[i].id) }
        }
        var dg = digest
        if var d = dg {
            for k in d.entries.indices {
                let e = d.entries[k]
                let prot = e.personID.map { protectedPeople.contains($0) } ?? e.accountID.map { lock.isProtected($0) } ?? false
                if prot { d.entries[k].preview = ""; d.entries[k].text = "" }
            }
            dg = d
        }
        var held = heldAccounts
        for k in held.indices where lock.isProtected(held[k].accountID) { held[k].lastTitle = "" }
        return PeopleFile(people: out, declined: declined.sorted(), digest: dg, held: held, log: calmLog, lastMoment: lastMoment)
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

    /// La liste fictive des maquettes O2 à O4 du coup d'œil, à l'heure de la maquette : vendredi 13 novembre 2026, 18:24 (17:10 pour `calm`, avant le résumé de 18 h).
    /// `open` et `wide` : Karim, Léa et l'équipe attendent, le résumé de 18 h est livré ; `calm` : personne n'attend, trois personnes gardées pour 18 h.
    func loadDemoGlance(_ state: String) {
        guard DemoMode.enabled else { return }
        let cal = Calendar.current
        var c = DateComponents(); c.year = 2026; c.month = 11; c.day = 13; c.hour = state == "calm" ? 17 : 18; c.minute = state == "calm" ? 10 : 24
        let now = cal.date(from: c) ?? Date()
        PeopleClock.base = now
        func at(_ h: Int, _ m: Int) -> Date { cal.date(bySettingHour: h, minute: m, second: 0, of: cal.startOfDay(for: now)) ?? now }
        let acc = AppModel.shared.accounts
        func person(_ key: String, _ name: String, tone: Int, state st: Person.State = .waiting, count: Int = 0, last: Date, preview: String = "",
                    date: Date? = nil, close: Bool = false) -> Person {
            var i = Identity(accountID: acc.first { $0.key == key }?.id ?? UUID(), name: name)
            i.count = count; i.preview = preview; i.last = last
            var p = Person(identities: [i]); p.tone = tone; p.state = st; p.date = date; p.close = close
            return p
        }
        PeoplePrefs.demoIntroShown = true
        declined = []; digest = nil; heldAccounts = []; calmLog = []
        CalmPrefs.mode = .moments
        let karim = person("ms", "Karim Benali", tone: 1, count: 1, last: at(17, 52), preview: "Tu passes à quelle heure ?")
        let lea = person("wa", "Léa Martin", tone: 0, count: 2, last: at(17, 41), preview: "J'ai réservé chez Fernand.")
        let atlas = person("sl", "Équipe Atlas", tone: 3, count: 3, last: at(17, 30), preview: "Sophie : la démo passe à jeudi")
        let jd = person("dc", "Julien Dubois", tone: 2, state: .held, count: 1, last: at(15, 47), preview: "Le devis est en pièce jointe")
        let cv = person("tg", "Club vélo Lyon", tone: 4, state: .held, count: 2, last: at(14, 2), preview: "Paul : sortie de dimanche annulée")
        let pa = person("tg", "Paul Aubert", tone: 6, state: .held, count: 2, last: at(14, 20), preview: "On se retrouve au club ?")
        if state == "calm" {
            people = [person("wa", "Maman", tone: 7, state: .recent, last: at(16, 38), date: at(16, 38), close: true),
                      person("wa", "Léa Martin", tone: 0, state: .recent, last: at(16, 20), date: at(16, 20)),
                      person("sl", "Équipe Atlas", tone: 3, state: .recent, last: at(15, 5), date: at(15, 5)), jd, cv, pa]
        } else {
            // le résumé de 18 h : six personnes, neuf messages, non rangé
            var members: [Person] = [jd, cv, pa,
                                     person("ig", "Inès Bernard", tone: 5, count: 2, last: at(17, 10), preview: "A réagi à votre story"),
                                     person("tg", "Marc Roux", tone: 4, count: 1, last: at(16, 40), preview: "T'envoie le lien"),
                                     person("dc", "Nina Costa", tone: 6, count: 1, last: at(16, 5), preview: "Merci !")]
            let d = Digest(id: UUID(), kind: .moment, moment: at(18, 0), deliveredAt: at(18, 0), entries: [])
            var entries: [DigestEntry] = []
            for i in members.indices {
                members[i].state = .digest; members[i].digestID = d.id
                entries.append(DigestEntry(personID: members[i].id, accountID: nil, count: members[i].count, last: members[i].lastDate, preview: members[i].preview,
                                           text: members[i].preview, ai: false))
            }
            var d2 = d; d2.entries = entries
            digest = d2
            people = [karim, lea, atlas] + members
        }
        resetMoments()
        changed()
    }

    /// La liste fictive du côte à côte (D1 à D5), à l'heure des maquettes : vendredi 13 novembre 18:06. Léa (WhatsApp), Karim (Messenger), l'équipe Atlas (Slack)
    /// et Sophie (Instagram) attendent ; Julien (LinkedIn) attend en D4 (le passage) et reste rangé sinon.
    func loadDemoColumns(_ state: String) {
        guard DemoMode.enabled else { return }
        let cal = Calendar.current
        var c = DateComponents(); c.year = 2026; c.month = 11; c.day = 13; c.hour = 18; c.minute = 6
        let now = cal.date(from: c) ?? Date()
        PeopleClock.base = now
        func at(_ h: Int, _ m: Int) -> Date { cal.date(bySettingHour: h, minute: m, second: 0, of: cal.startOfDay(for: now)) ?? now }
        let acc = AppModel.shared.accounts
        func person(_ key: String, _ name: String, tone: Int, count: Int, _ preview: String, _ last: Date, _ st: Person.State = .waiting) -> Person {
            var i = Identity(accountID: acc.first { $0.key == key }?.id ?? UUID(), name: name)
            i.count = count; i.preview = preview; i.last = last
            var p = Person(identities: [i]); p.tone = tone; p.state = st; if st == .recent { p.date = last }
            return p
        }
        PeoplePrefs.demoIntroShown = true
        declined = []; digest = nil; heldAccounts = []; calmLog = []
        CalmPrefs.mode = .now
        let reading = ["four", "locked", "curtain", "glance"].contains(state)          // D1 : Karim est ouvert, sans compteur
        people = [person("wa", "Léa Martin", tone: 0, count: 2, "J'ai réservé chez Fernand, 20 h 30.", at(18, 4)),
                  person("ms", "Karim Benali", tone: 1, count: reading ? 0 : 1, "Tu passes à quelle heure ?", at(17, 52)),
                  person("sl", "Équipe Atlas", tone: 3, count: 3, "Sophie : la démo passe à jeudi 10 h", at(17, 30)),
                  person("ig", "Sophie Laurent", tone: 5, count: 0, "A envoyé un message", at(16, 12)),
                  person("li", "Julien Dubois", tone: 2, count: 0, "Voici notre devis pour la refonte.", at(8, 42), state == "passing" ? .waiting : .recent)]
        changed()
    }

    /// `--lock-act dumpdisk` : ce que `people.json` contiendrait. Aucun aperçu ni message récent d'un compte protégé ne doit s'y trouver ; ceux des autres restent.
    func demoDiskCheck() -> String {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
        guard let data = try? enc.encode(redactedForDisk()), let json = String(data: data, encoding: .utf8) else { return "disque : encodage impossible" }
        let lock = LockCenter.shared
        var secret: [String] = [], other: [String] = []
        for p in people {
            for i in p.identities {
                let texts = ([i.preview] + i.recent.map { $0.text }).filter { !$0.isEmpty }
                if lock.isProtected(i.accountID) { secret += texts } else { other += texts }
            }
        }
        for e in digest?.entries ?? [] {
            let prot = e.personID.flatMap { person($0)?.identities.contains { lock.isProtected($0.accountID) } } ?? e.accountID.map { lock.isProtected($0) } ?? false
            if prot { secret += [e.preview].filter { !$0.isEmpty } }
        }
        for h in heldAccounts where lock.isProtected(h.accountID) { secret += [h.lastTitle].filter { !$0.isEmpty } }
        let leaked = secret.filter { json.contains($0.replacingOccurrences(of: "\"", with: "\\\"")) }
        let kept = other.filter { json.contains($0.replacingOccurrences(of: "\"", with: "\\\"")) }
        return "disque : \(secret.count) texte(s) de comptes protégés, \(leaked.count) présent(s) dans people.json" + (leaked.isEmpty ? "" : " → " + leaked.joined(separator: " | ")) + " · \(kept.count)/\(other.count) texte(s) des autres comptes conservés"
    }

    /// La liste fictive des maquettes V1 à V4 du verrou et du rideau, à l'heure de la maquette : vendredi 13 novembre 2026, 18:30.
    /// Nora Blanc et Cabinet Faure écrivent à « WhatsApp · Pro » (protégé) ; Léa Martin à « WhatsApp · Perso ».
    func loadDemoLock(_ state: String) {
        guard DemoMode.enabled else { return }
        let cal = Calendar.current
        var c = DateComponents(); c.year = 2026; c.month = 11; c.day = 13; c.hour = 18; c.minute = 30
        let now = cal.date(from: c) ?? Date()
        PeopleClock.base = now
        func at(_ h: Int, _ m: Int, day: Int = 0) -> Date {
            let d = cal.date(byAdding: .day, value: day, to: cal.startOfDay(for: now)) ?? now
            return cal.date(bySettingHour: h, minute: m, second: 0, of: d) ?? d
        }
        let acc = AppModel.shared.accounts
        func person(_ key: String, _ label: String, _ name: String, tone: Int, count: Int, _ preview: String, _ last: Date, state st: Person.State = .waiting, date: Date? = nil) -> Person {
            var i = Identity(accountID: acc.first { $0.key == key && $0.label == label }?.id ?? UUID(), name: name)
            i.count = count; i.preview = preview; i.last = last
            i.recent = preview.isEmpty ? [] : [Recent(text: preview, date: last)]
            var p = Person(identities: [i]); p.tone = tone; p.state = st; p.date = date
            return p
        }
        PeoplePrefs.demoIntroShown = true
        declined = []; digest = nil; heldAccounts = []; calmLog = []
        CalmPrefs.mode = .now
        people = [
            person("wa", "Pro", "Nora Blanc", tone: 5, count: 2, "On se voit demain pour le contrat ?", at(18, 20)),
            person("wa", "Pro", "Cabinet Faure", tone: 2, count: 1, "Votre dossier est prêt, passez le signer.", at(17, 5)),
            person("wa", "Perso", "Léa Martin", tone: 0, count: 2, "J'ai réservé chez Fernand, 20 h 30.", at(18, 4)),
            person("ms", "", "Karim Benali", tone: 1, count: 1, "Tu passes à quelle heure samedi ?", at(17, 52)),
            person("sl", "", "Équipe Atlas", tone: 3, count: 3, "Sophie : la démo passe à jeudi 10 h", at(17, 30)),
            person("ig", "", "Nina Costa", tone: 6, count: 0, "Merci !", at(12, 0), state: .later, date: at(9, 0, day: 3)),
            person("tg", "", "Marc Roux", tone: 4, count: 0, "À demain", at(15, 40), state: .recent, date: at(15, 40)),
        ]
        changed()
    }

    /// `--people-ingest "Nom|clé|texte"` : simule une notification reçue par le compte de cette clé.
    func demoIngest(_ spec: String) {
        let p = spec.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard p.count >= 3, let a = AppModel.shared.accounts.first(where: { $0.key == p[1] }) else { print("people: compte introuvable pour « \(spec) »"); return }
        let body = p[2...].joined(separator: "|")
        let who = ingest(account: a, title: p[0], body: body, icon: nil, noteID: nil, link: nil)
        let d = Calm.decide(account: a, person: who)
        settle(person: who, account: a, decision: d, title: p[0], body: body)
        print("décision : \(d)")
        print(dump())
    }

    func dump() -> String {
        func line(_ p: Person) -> String {
            let names = p.identities.map { i in "\(i.name)×\(i.count)@\(AppModel.shared.accounts.first { $0.id == i.accountID }?.key ?? "?")\(i.avatar == nil ? "" : "[avatar]")" }.joined(separator: ", ")
            return "  \(p.displayName) · \(names) · \(p.state.rawValue)\(p.reminder ? " (rappel)" : "")\(p.close ? " ★" : "")\(p.muted ? " (sourdine)" : "") · \(p.preview)"
        }
        var out = "people:\n" + people.sorted { $0.rank > $1.rank }.map(line).joined(separator: "\n")
        if !heldAccounts.isEmpty {
            let names: [String] = heldAccounts.map { h in
                let key = AppModel.shared.accounts.first { $0.id == h.accountID }?.key ?? "?"
                return "\(key)×\(h.count)"
            }
            out += "\n  comptes gardés : " + names.joined(separator: ", ")
        }
        if let d = liveDigest {
            let n = liveEntries.reduce(0) { $0 + $1.count }
            out += "\n  résumé livré (\(d.kind.rawValue)) : \(liveEntries.count) entrée(s), \(n) message(s)"
        }
        return out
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
    /// Sous le rideau (`.redacted`), ni photo, ni initiales, ni pastille : un cercle plein.
    @Environment(\.redactionReasons) private var redaction

    var body: some View {
        if redaction.contains(.placeholder) {
            Circle().fill(Theme.fill2).frame(width: size, height: size)
        } else {
            visible
        }
    }

    private var visible: some View {
        let img = PeopleStore.shared.image(for: person)
        let tone = PeopleFormat.tones[person.toneIndex % PeopleFormat.tones.count]
        return ZStack {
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

// MARK: - Résumés du calme (étape 4) : moments, livraison, rédaction, rangement

extension PeopleStore {
    private var hasHeld: Bool { !heldAccounts.isEmpty || people.contains { $0.state == .held } }

    /// Les moments ont changé ou le mode vient de devenir « Par moments » : les moments déjà passés aujourd'hui ne livrent rien.
    func resetMoments() {
        lastMoment = Calm.lastPassedMoment(before: PeopleClock.now)
        scheduleSave()
    }

    /// Chaque minute, au lancement et au réveil du Mac : un moment est passé ? Un seul résumé, au nom du dernier moment passé,
    /// même si le Mac dormait ou l'appli était fermée (son heure de livraison est l'heure réelle).
    func momentTick(_ now: Date) {
        guard let passed = Calm.lastPassedMoment(before: now) else { return }
        guard let last = lastMoment else { lastMoment = passed; scheduleSave(); return }
        guard passed > last else { return }
        lastMoment = passed
        scheduleSave()
        guard CalmPrefs.mode == .moments, hasHeld else { return }
        deliver(.moment, moment: passed)
    }

    /// « Voir maintenant » : livre tout de suite ce qui est gardé (le titre porte l'heure de livraison) et ouvre le résumé.
    func deliverNow() {
        guard hasHeld else { return }
        deliver(.now, moment: PeopleClock.now)
        if let d = liveDigest { AppModel.shared.openDigest(d.id) }
    }

    /// Livre un résumé : les personnes gardées et celles du résumé précédent non rangées (il est remplacé), les notifications gardées des comptes.
    /// Les phrases de repli sont posées tout de suite ; Apple Intelligence les remplace en tâche de fond, et la notification l'attend 10 s au plus.
    func deliver(_ kind: DigestKind, moment: Date) {
        let now = PeopleClock.now
        var accounts = heldAccounts
        for e in digest?.entries ?? [] {
            guard let aid = e.accountID else { continue }
            if let k = accounts.firstIndex(where: { $0.accountID == aid }) {
                accounts[k].count += e.count
                if e.last > accounts[k].last { accounts[k].last = e.last; accounts[k].lastTitle = e.preview }
            } else { accounts.append(HeldAccount(accountID: aid, count: e.count, last: e.last, lastTitle: e.preview)) }
        }
        let held = people.indices.filter { people[$0].state == .held }
        guard !held.isEmpty || !accounts.isEmpty else { return }
        let stay = people.indices.filter { people[$0].state == .digest }
        let old = Dictionary((digest?.entries ?? []).compactMap { e in e.personID.map { ($0, e) } }, uniquingKeysWith: { a, _ in a })
        let id = UUID()
        var entries: [DigestEntry] = [], jobs: [CalmWriter.Job] = []
        for i in stay {
            people[i].digestID = id
            if let e = old[people[i].id] { entries.append(e) } else { entries.append(fresh(people[i], &jobs)) }
        }
        for i in held {
            people[i].state = .digest; people[i].digestID = id
            entries.append(fresh(people[i], &jobs))
        }
        for a in accounts {
            entries.append(DigestEntry(personID: nil, accountID: a.accountID, count: a.count, last: a.last, preview: a.lastTitle,
                                       text: LockCenter.shared.isProtected(a.accountID) ? "" : a.lastTitle, ai: false))
        }
        entries.sort { $0.last > $1.last }
        let d = Digest(id: id, kind: kind, moment: kind == .moment ? moment : now, deliveredAt: now, entries: entries)
        digest = d
        heldAccounts = []
        log(.digest, d.moment)
        changed()
        Browser.debug("résumé livré (\(kind.rawValue)) : \(entries.count) entrée(s)")
        writing?.cancel()
        writing = nil
        if CalmPrefs.aiSummaries, CalmWriter.available, !jobs.isEmpty {
            let t = Task { [weak self] in
                await CalmWriter.write(jobs) { entry, text in self?.setSentence(digest: id, entry: entry, text) }
            }
            writing = t
        }
        let pending = writing
        Task { [weak self] in
            // la notification attend la rédaction 10 s au plus, puis part avec ce qu'elle a
            if let pending {
                await withTaskGroup(of: Void.self) { g in
                    g.addTask { await pending.value }
                    g.addTask { try? await Task.sleep(nanoseconds: 10_000_000_000) }
                    await g.next()
                    g.cancelAll()
                }
            }
            guard let self, let now = self.digest, now.id == id else { return }
            Notifier.digest(now, store: self)
        }
    }

    private func fresh(_ p: Person, _ jobs: inout [CalmWriter.Job]) -> DigestEntry {
        // le dernier message vient d'un compte protégé : la phrase reste « %d messages », jamais d'aperçu ; ses messages ne vont jamais à Apple Intelligence
        let lock = LockCenter.shared
        let n = max(1, p.count)
        let prot = p.latest.map { lock.isProtected($0.accountID) } ?? false
        let e = DigestEntry(personID: p.id, accountID: nil, count: n, last: p.lastDate, preview: p.preview,
                            text: prot ? Calm.msgs(n) : CalmWriter.fallback(count: n, preview: p.preview), ai: false)
        let texts = p.identities.filter { !lock.isProtected($0.accountID) }.flatMap { $0.recent }.sorted { $0.date < $1.date }.suffix(10).map { $0.text }
        if !prot, !texts.isEmpty { jobs.append(CalmWriter.Job(entryID: e.id, name: p.displayName, messages: texts)) }
        return e
    }

    /// Une phrase rédigée arrive : elle remplace celle de repli (si le résumé est toujours celui-là).
    func setSentence(digest id: UUID, entry: UUID, _ text: String) {
        guard digest?.id == id, let k = digest?.entries.firstIndex(where: { $0.id == entry }) else { return }
        digest?.entries[k].text = text
        digest?.entries[k].ai = true
        changed()
    }

    /// « Tout ranger » : toutes les personnes du résumé passent dans « Récemment », et le résumé disparaît.
    func tidyAll() {
        guard let d = digest else { return }
        let now = PeopleClock.now
        for i in people.indices where people[i].state == .digest && people[i].digestID == d.id {
            for j in people[i].identities.indices { people[i].identities[j].count = 0 }
            people[i].state = .recent; people[i].date = now; people[i].reminder = false; people[i].digestID = nil
            for j in people[i].identities.indices { people[i].identities[j].recent = [] }
        }
        digest = nil
        AppModel.shared.selectedDigestID = nil
        changed()
    }

    /// « Fait » sur une entrée de compte (sans personne) : elle quitte le résumé.
    func dismissEntry(_ entry: UUID) {
        digest?.entries.removeAll { $0.id == entry && $0.accountID != nil }
        changed()
    }

    /// Rend à « Vous attendent » ce qui était gardé pour un moment qui ne viendra plus (le mode redevient « Tout de suite », sans résumé à livrer).
    func releaseHeld() {
        for i in people.indices where people[i].state == .held { people[i].state = .waiting }
        changed()
    }
}

// MARK: - Essais du calme (`--calm <état>`)

extension PeopleStore {
    /// La liste fictive des maquettes L1, L3 et L5, à l'heure de la maquette : vendredi 13 novembre 2026, 16:52.
    /// `before` : Par moments, trois personnes gardées ; `digest` : le résumé de 13 h livré (affiché) ; `settings` : proches et exceptions de L5.
    func loadDemoCalm(_ state: String) {
        guard DemoMode.enabled else { return }
        let cal = Calendar.current
        var c = DateComponents(); c.year = 2026; c.month = 11; c.day = 13; c.hour = 16; c.minute = 52
        let now = cal.date(from: c) ?? Date()
        PeopleClock.base = now
        func at(_ h: Int, _ m: Int, day: Int = 0) -> Date {
            let d = cal.date(byAdding: .day, value: day, to: cal.startOfDay(for: now)) ?? now
            return cal.date(bySettingHour: h, minute: m, second: 0, of: d) ?? d
        }
        let acc = AppModel.shared.accounts
        func person(_ key: String, _ name: String, tone: Int, state st: Person.State = .waiting, count: Int = 0, last: Date, preview: String = "", msgs: [String] = [],
                    date: Date? = nil, close: Bool = false, muted: Bool = false) -> Person {
            var i = Identity(accountID: acc.first { $0.key == key }?.id ?? UUID(), name: name)
            i.count = count; i.preview = preview; i.last = last
            i.recent = msgs.map { Recent(text: $0, date: last) }
            var p = Person(identities: [i]); p.tone = tone; p.state = st; p.date = date; p.close = close; p.muted = muted
            return p
        }
        PeoplePrefs.demoIntroShown = true
        declined = []; digest = nil; heldAccounts = []; calmLog = []
        CalmPrefs.mode = .moments
        if state == "settings" {
            CalmPrefs.followFocus = true
            people = [person("wa", "Maman", tone: 7, state: .recent, last: at(16, 38), date: at(16, 38), close: true),
                      person("wa", "Léa Martin", tone: 0, state: .recent, last: at(13, 20), date: at(13, 20), close: true),
                      person("sl", "Équipe Atlas", tone: 3, state: .recent, last: at(12, 15), date: at(12, 15), close: true)]
            for (i, key) in ["sl", "ig"].enumerated() {
                if let a = acc.first(where: { $0.key == key }) { AppModel.shared.setCalm(a.id, key == "sl" ? .workHours : .silent, since: Date(timeIntervalSince1970: Double(i))) }
            }
            resetMoments()
            return
        }
        let nina = person("ig", "Nina Costa", tone: 6, state: .later, last: at(12, 0), preview: "Merci !", date: at(9, 0, day: 3))
        let jd = person("dc", "Julien Dubois", tone: 2, state: .held, count: 1, last: at(15, 47), preview: "Le devis est en pièce jointe", msgs: ["Le devis est en pièce jointe"])
        if state == "digest" {
            // L3 : le résumé de 13 h, une personne qui attend (Maman, proche), Julien gardé pour 18 h, Nina plus tard, Club vélo en sourdine
            let lea = person("wa", "Léa Martin", tone: 0, state: .digest, count: 3, last: at(12, 40), preview: "Karim vient aussi, il te demande l'heure.")
            let atlas = person("sl", "Équipe Atlas", tone: 3, state: .digest, count: 2, last: at(12, 15), preview: "Sophie : la démo passe à jeudi 10 h")
            let cv = person("tg", "Club vélo Lyon", tone: 4, state: .digest, count: 2, last: at(11, 2), preview: "Paul : sortie de dimanche annulée", muted: true)
            let marc = person("tg", "Marc Roux", tone: 4, state: .digest, count: 1, last: at(10, 20), preview: "T'envoie le lien de l'album photo du week-end")
            let ines = person("ig", "Inès Bernard", tone: 5, state: .digest, count: 1, last: at(9, 48), preview: "A réagi à votre story")
            let maman = person("wa", "Maman", tone: 7, count: 1, last: at(16, 38), preview: "Tu peux m'appeler ce soir ? Rien de grave.", close: true)
            let texts = ["Dîner samedi à 20 h 30 chez Fernand ; Karim vient aussi et demande l'heure.", "La démo passe à jeudi 10 h. Sophie envoie l'ordre du jour ce soir.",
                         "Sortie de dimanche annulée, pluie annoncée.", "T'envoie le lien de l'album photo du week-end.", "A réagi à votre story."]
            let d = Digest(id: UUID(), kind: .moment, moment: at(13, 0), deliveredAt: at(13, 0), entries: zip([lea, atlas, cv, marc, ines], texts).map { p, t in
                DigestEntry(personID: p.id, accountID: nil, count: p.count, last: p.lastDate, preview: p.preview, text: t, ai: true)
            })
            var all = [lea, atlas, cv, marc, ines]
            for i in all.indices { all[i].digestID = d.id }
            people = [maman] + all + [jd, nina]
            digest = d
            for h in [9, 13] { log(.digest, at(h, 0)) }
            AppModel.shared.selectedDigestID = d.id
        } else {
            // L1 : trois personnes gardées pour 18 h (5 messages), Club vélo Lyon en sourdine, Maman et Léa déjà vues
            let pa = person("tg", "Paul Aubert", tone: 6, state: .held, count: 2, last: at(14, 20), preview: "On se retrouve au club ?", msgs: ["Tu viens samedi ?", "On se retrouve au club ?"])
            let cv = person("tg", "Club vélo Lyon", tone: 4, state: .held, count: 2, last: at(11, 2), preview: "Paul : sortie de dimanche annulée", msgs: ["Paul : sortie de dimanche annulée", "Paul : pluie annoncée, on reporte"], muted: true)
            let maman = person("wa", "Maman", tone: 7, state: .recent, last: at(16, 38), preview: "Tu peux m'appeler ce soir ? Rien de grave.", date: at(16, 38), close: true)
            let lea = person("wa", "Léa Martin", tone: 0, state: .recent, last: at(13, 20), preview: "", date: at(13, 20))
            people = [jd, pa, cv, nina, maman, lea]
            // la frise de la maquette : 11 emplacements pour 23 messages mis de côté, deux proches, les résumés de 9 h et de 13 h
            let width: Double = 408
            func minutes(_ x: Double, _ half: Double) -> Int { 420 + Int(((x + half) / width * 840).rounded()) }
            let xs: [Double] = [14, 32, 47, 87, 111, 131, 151, 207, 227, 248, 268], reps = [3, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2]
            for (x, n) in zip(xs, reps) { for _ in 0..<n { let m = minutes(x, 3); log(.held, at(m / 60, m % 60)) } }
            for x in [116.0, 274.0] { let m = minutes(x, 6); log(.close, at(m / 60, m % 60)) }
            for h in [9, 13] { log(.digest, at(h, 0)) }
        }
        resetMoments()
        changed()
    }
}

extension PeopleStore {
    /// Essai : le dernier moment traité date d'hier, comme après une nuit de veille ; la vérification livre alors un seul résumé.
    func simulateMissed() {
        lastMoment = PeopleClock.calendar.date(byAdding: .day, value: -1, to: PeopleClock.now)
        momentTick(PeopleClock.now)
    }

    /// Essai : le fichier s'écrit puis se relit à l'identique, et un fichier de l'étape 3 (sans les champs du calme) se relit encore.
    func roundTrip() {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        do {
            let f = PeopleFile(people: people, declined: declined.sorted(), digest: digest, held: heldAccounts, log: calmLog, lastMoment: lastMoment)
            let back = try dec.decode(PeopleFile.self, from: try enc.encode(f))
            print("roundtrip : \(back.people == people ? "personnes identiques" : "ÉCART personnes"), résumé \(back.digest == digest ? "identique" : "ÉCART"), \(back.log?.count ?? 0) entrée(s) de journal")
        } catch { print("roundtrip : ÉCHEC \(error)") }
        let old = """
        {"people":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","identities":[{"accountID":"6F9619FF-8B86-D011-B42D-00C04FC964F0","name":"Léa Martin","count":2,"last":"2026-11-12T10:00:00Z","preview":"Salut"}],"state":"recent","reminder":false}],"declined":[]}
        """
        do {
            let f = try dec.decode(PeopleFile.self, from: Data(old.utf8))
            let p = f.people[0]
            print("roundtrip : fichier de l'étape 3 relu — \(p.displayName), état \(p.state.rawValue), close \(p.close), muted \(p.muted), recent \(p.identities[0].recent.count), résumé \(f.digest == nil ? "aucun" : "?")")
        } catch { print("roundtrip : fichier de l'étape 3 ILLISIBLE \(error)") }
    }
}
