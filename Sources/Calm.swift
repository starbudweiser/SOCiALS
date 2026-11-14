// SOCiALS — le calme (refonte, étape 4) : ce qui peut attendre arrive groupé, aux moments choisis ; les proches passent toujours.
// Préférences, décision pour chaque notification, moments, rédaction des résumés (Apple Intelligence sur le Mac, avec repli),
// concentration du Mac, notifications des proches et des résumés. Rien de tout cela ne quitte le Mac.
import AppKit
import Intents
import SwiftUI
import UserNotifications
#if canImport(FoundationModels) && arch(arm64)
import FoundationModels
#endif

// MARK: - Types enregistrés (dans people.json)

/// Ce que la notification devient : une bannière, la bannière d'un proche, rien que la liste, ou la garde pour le prochain résumé.
enum CalmDecision: Equatable { case banner, bannerClose, listOnly, hold }

/// Un message reçu (texte et heure) : la matière du résumé de la personne.
struct Recent: Codable, Equatable {
    var text: String
    var date: Date
}

/// Une notification gardée d'un compte que la liste des personnes ne suit pas (Gmail…), pour le prochain résumé.
struct HeldAccount: Codable, Equatable {
    var accountID: UUID
    var count: Int
    var last: Date
    var lastTitle: String
}

/// Le journal du jour (carte « Aujourd'hui ») : mis de côté, un proche passé tout de suite, un résumé livré.
struct CalmLogEntry: Codable, Equatable {
    enum Kind: String, Codable { case held, close, digest }
    var kind: Kind
    var date: Date
}

enum DigestKind: String, Codable { case moment, now, focus }

/// Une ligne du résumé : une personne, ou un compte sans liste (`accountID`).
struct DigestEntry: Codable, Identifiable, Equatable {
    var id = UUID()
    var personID: UUID?
    var accountID: UUID?
    var count: Int
    var last: Date
    /// Dernier aperçu (ou dernier titre, pour un compte).
    var preview: String
    /// La phrase : rédigée par Apple Intelligence (`ai`), sinon « %d messages · « aperçu » ».
    var text: String
    var ai: Bool
}

/// Un résumé livré. Un seul à la fois : le suivant reprend ses personnes non rangées et le remplace.
struct Digest: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind: DigestKind
    /// L'heure prévue (`moment`), ou l'heure de livraison pour « Voir maintenant » et la fin d'une concentration.
    var moment: Date
    var deliveredAt: Date
    var entries: [DigestEntry]

    /// « Résumé de 13 h » (un moment), « Résumé de 16:52 » (Voir maintenant), « Pendant votre concentration ».
    var title: String {
        switch kind {
        case .moment: return L.t("calm.digest.title", PeopleFormat.hourLabel(moment))
        case .now: return L.t("calm.digest.title", PeopleFormat.clock(deliveredAt))
        case .focus: return L.t("calm.digest.focus")
        }
    }
    /// L'heure sous le résumé du rail (« 13 h »).
    var railLabel: String { kind == .focus ? PeopleFormat.clock(deliveredAt) : PeopleFormat.hourLabel(moment) }
}

// MARK: - Préférences

enum CalmMode: String { case now, moments }

enum CalmPrefs {
    static let defaultMoments = [540, 780, 1080]
    static let maxMoments = 6
    private static var d: UserDefaults { .standard }
    /// Essais : les valeurs restent en mémoire, sans lire ni écrire les préférences de l'édition de développement.
    private static var mem: [String: Any] = [:]
    private static func get<T>(_ key: String, _ def: T) -> T { (DemoMode.enabled ? mem[key] : d.object(forKey: key)) as? T ?? def }
    private static func put(_ key: String, _ v: Any) { if DemoMode.enabled { mem[key] = v } else { d.set(v, forKey: key) } }

    static var mode: CalmMode {
        get { CalmMode(rawValue: get("calmMode", "now")) ?? .now }
        set { put("calmMode", newValue.rawValue) }
    }
    /// Minutes depuis minuit, triées ; 1 à 6.
    static var moments: [Int] {
        get { let m = (get("calmMoments", defaultMoments) as [Int]).filter { (0..<1440).contains($0) }.sorted(); return m.isEmpty ? defaultMoments : Array(Set(m)).sorted() }
        set { put("calmMoments", Array(Set(newValue.filter { (0..<1440).contains($0) })).sorted().prefix(maxMoments).map { $0 }) }
    }
    static var followFocus: Bool {
        get { get("calmFollowFocus", false) }
        set { put("calmFollowFocus", newValue) }
    }
    static var aiSummaries: Bool {
        get { get("calmAISummaries", true) }
        set { put("calmAISummaries", newValue) }
    }
    /// Jours de travail, 0 = lundi … 6 = dimanche (lundi à vendredi par défaut).
    static var workDays: Set<Int> {
        get { Set((get("calmWorkDays", [0, 1, 2, 3, 4]) as [Int]).filter { (0...6).contains($0) }) }
        set { put("calmWorkDays", newValue.sorted()) }
    }
    static var workStart: Int { get { get("calmWorkStart", 540) } set { put("calmWorkStart", newValue) } }
    static var workEnd: Int { get { get("calmWorkEnd", 1080) } set { put("calmWorkEnd", newValue) } }
}

/// Les réglages du calme changent par ici : la vue se rafraîchit, et ce qui dépend du mode ou des moments suit.
@MainActor
final class CalmCenter: ObservableObject {
    static let shared = CalmCenter()
    @Published private(set) var tick = 0
    private func bump() { tick += 1; PeopleStore.shared.changed() }

    func setMode(_ m: CalmMode) {
        let before = CalmPrefs.mode
        guard m != before else { return }
        CalmPrefs.mode = m
        if m == .moments { PeopleStore.shared.resetMoments() }
        // ce qui était gardé pour un moment qui ne viendra plus est livré tout de suite
        else if !PeopleStore.shared.held.isEmpty || !PeopleStore.shared.heldAccounts.isEmpty { PeopleStore.shared.deliver(.now, moment: PeopleClock.now) }
        bump()
    }
    func setMoments(_ m: [Int]) { CalmPrefs.moments = m; PeopleStore.shared.resetMoments(); bump() }
    func addMoment() {
        let m = CalmPrefs.moments
        guard m.count < CalmPrefs.maxMoments else { return }
        // la première heure pleine libre après le dernier moment (sinon avant le premier, sinon la première libre)
        var h = ((m.last ?? 0) / 60 + 1) % 24
        for _ in 0..<24 where m.contains(h * 60) { h = (h + 1) % 24 }
        setMoments(m + [h * 60])
    }
    func removeMoment(_ minutes: Int) {
        let m = CalmPrefs.moments
        guard m.count > 1 else { return }
        setMoments(m.filter { $0 != minutes })
    }
    func replaceMoment(_ old: Int, with new: Int) {
        guard old == new || !CalmPrefs.moments.contains(new) else { return }
        setMoments(CalmPrefs.moments.map { $0 == old ? new : $0 })
    }
    func setAI(_ on: Bool) { CalmPrefs.aiSummaries = on; bump() }
    func setFollowFocus(_ on: Bool) {
        CalmPrefs.followFocus = on
        bump()
        if on { FocusWatcher.shared.enable() }
    }
    func setWorkHours(days: Set<Int>, start: Int, end: Int) {
        CalmPrefs.workDays = days; CalmPrefs.workStart = start; CalmPrefs.workEnd = end
        bump()
    }
    func refresh() { bump() }
}

// MARK: - La décision

enum Calm {
    /// Pour chaque notification, dans cet ordre :
    /// 1. « Ne pas déranger » ou notifications coupées : pas de bannière (le reste continue : liste, résumé) ;
    /// 2. une personne en sourdine : gardée en mode Par moments, sinon la liste seule ;
    /// 3. un proche : sa bannière, toujours, même pendant une concentration ;
    /// 4. une concentration active, suivie : gardée ;
    /// 5. la règle du compte ; 6. le mode général.
    @MainActor
    static func decide(account: Account, person: Person?, now: Date = PeopleClock.now) -> CalmDecision {
        let d = UserDefaults.standard
        let silenced = AppModel.shared.dnd || !d.bool(forKey: "notificationsEnabled") || !account.notifications
        func quiet(_ x: CalmDecision) -> CalmDecision { silenced && (x == .banner || x == .bannerClose) ? .listOnly : x }
        let general = CalmPrefs.mode
        if let p = person, p.muted { return general == .moments ? .hold : .listOnly }
        if let p = person, p.close { return quiet(.bannerClose) }
        if CalmPrefs.followFocus && FocusWatcher.shared.isActive { return .hold }
        switch account.calm {
        case .now?: return quiet(.banner)
        case .silent?: return .listOnly
        case .moments?: return .hold
        case .workHours?: return inWorkHours(now) ? quiet(.banner) : (general == .moments ? .hold : .listOnly)
        case nil: return general == .now ? quiet(.banner) : .hold
        }
    }

    /// Heures de travail : un jour de travail, entre le début et la fin (heure locale).
    static func inWorkHours(_ now: Date) -> Bool {
        guard CalmPrefs.workDays.contains(FeedClock.weekdayIndex(now)) else { return false }
        let c = PeopleClock.calendar.dateComponents([.hour, .minute], from: now)
        let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        return m >= CalmPrefs.workStart && m < CalmPrefs.workEnd
    }

    // MARK: moments (heure locale, recalculés chaque jour : heure d'été et fuseau compris)

    static func momentDates(on day: Date) -> [Date] {
        let cal = PeopleClock.calendar
        let start = cal.startOfDay(for: day)
        return CalmPrefs.moments.compactMap { cal.date(bySettingHour: $0 / 60, minute: $0 % 60, second: 0, of: start) }
    }

    /// Le dernier moment passé (aujourd'hui, sinon hier).
    static func lastPassedMoment(before now: Date) -> Date? {
        if let t = momentDates(on: now).filter({ $0 <= now }).max() { return t }
        guard let y = PeopleClock.calendar.date(byAdding: .day, value: -1, to: now) else { return nil }
        return momentDates(on: y).max()
    }

    /// Le prochain moment (aujourd'hui, sinon le premier de demain).
    static func nextMoment(after now: Date) -> Date? {
        if let t = momentDates(on: now).filter({ $0 > now }).min() { return t }
        guard let t = PeopleClock.calendar.date(byAdding: .day, value: 1, to: now) else { return nil }
        return momentDates(on: t).min()
    }

    /// « 9 h » (une heure de réglage, dans les phrases) ; `minutesLabel` donne « 9:00 » (les puces des moments).
    static func hourLabel(_ minutes: Int) -> String {
        PeopleFormat.hourLabel(PeopleClock.calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: PeopleClock.now) ?? PeopleClock.now)
    }

    static func minutesLabel(_ minutes: Int) -> String {
        let d = PeopleClock.calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: PeopleClock.now) ?? PeopleClock.now
        return PeopleFormat.clock(d)
    }
}

// MARK: - Rédaction des phrases du résumé

enum CalmWriter {
    struct Job { let entryID: UUID; let name: String; let messages: [String] }

    /// « %d messages · « aperçu » » : la phrase sans Apple Intelligence (ou si la rédaction échoue).
    static func fallback(count: Int, preview: String) -> String {
        let p = preview.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        return count == 1 ? L.t("calm.fallback.1", p) : L.t("calm.fallback.n", count, p)
    }

    /// Apple Intelligence est-elle disponible sur ce Mac ? Sinon, la clé du texte qui dit pourquoi.
    static var status: (ok: Bool, reason: String?) {
        #if canImport(FoundationModels) && arch(arm64)
        if #available(macOS 26, *) {
            switch SystemLanguageModel.default.availability {
            case .available: return (true, nil)
            case .unavailable(let r):
                switch r {
                case .appleIntelligenceNotEnabled: return (false, "set.calm.ai.enable")
                case .modelNotReady: return (false, "set.calm.ai.preparing")
                default: return (false, "set.calm.ai.unavailable")
                }
            }
        }
        #endif
        return (false, "set.calm.ai.unavailable")
    }
    static var available: Bool { status.ok }

    /// Les consignes données au modèle (pas des textes visibles) : une réponse dans la langue de l'appli.
    private static var instructions: String {
        switch L.lang {
        case "fr": return "Tu rédiges l'aperçu de messages reçus. À chaque demande, écris UNE seule phrase en français, de 120 caractères au plus, qui reprend le contenu des messages donnés, dans le style télégraphique d'un aperçu de notification (par exemple : « Dîner samedi à 20 h 30 chez Fernand ; Karim vient aussi. »). Reprends les mots de l'expéditeur : ne cite pas son nom et n'écris pas « il demande » ni « elle dit ». N'invente rien, ne donne aucun conseil, n'ajoute pas de guillemets. Chaque demande est indépendante des précédentes."
        case "es": return "Redactas la vista previa de mensajes recibidos. En cada petición, escribe UNA sola frase en español, de 120 caracteres como máximo, que recoja el contenido de los mensajes dados, en el estilo telegráfico de una vista previa de notificación (por ejemplo: «Cena el sábado a las 20:30 en casa de Fernand; Karim también viene.»). Usa las palabras del remitente: no cites su nombre ni escribas «pregunta» o «dice». No inventes nada, no des consejos, no añadas comillas. Cada petición es independiente de las anteriores."
        case "it": return "Scrivi l'anteprima di messaggi ricevuti. A ogni richiesta, scrivi UNA sola frase in italiano, di al massimo 120 caratteri, che riprenda il contenuto dei messaggi dati, nello stile telegrafico di un'anteprima di notifica (per esempio: «Cena sabato alle 20:30 da Fernand; viene anche Karim.»). Usa le parole del mittente: non citare il suo nome e non scrivere «chiede» o «dice». Non inventare nulla, non dare consigli, non aggiungere virgolette. Ogni richiesta è indipendente dalle precedenti."
        default: return "You write the preview of received messages. For each request, write ONE single sentence in English, at most 120 characters, that restates the content of the given messages in the telegraphic style of a notification preview (for example: “Dinner Saturday 8:30 pm at Fernand's; Karim is coming too.”). Use the sender's own words: do not mention their name and do not write “he asks” or “she says”. Invent nothing, give no advice, add no quotation marks. Each request is independent of the previous ones."
        }
    }
    private static func prompt(_ j: Job) -> String {
        let head: String
        switch L.lang {
        case "fr": head = "Messages de « \(j.name) » :"
        case "es": head = "Mensajes de «\(j.name)»:"
        case "it": head = "Messaggi di «\(j.name)»:"
        default: head = "Messages from “\(j.name)”:"
        }
        let tail: String
        switch L.lang {
        case "fr": tail = "Réponds en français."
        case "es": tail = "Responde en español."
        case "it": tail = "Rispondi in italiano."
        default: tail = "Answer in English."
        }
        return head + "\n" + j.messages.map { "- " + $0.replacingOccurrences(of: "\n", with: " ") }.joined(separator: "\n") + "\n" + tail
    }

    /// Nettoie la réponse : une ligne, sans guillemets autour, 120 caractères au plus.
    static func clean(_ s: String) -> String? {
        var t = s.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        for (a, b) in [("«", "»"), ("“", "”"), ("\"", "\"")] where t.hasPrefix(a) && t.hasSuffix(b) && t.count > 2 { t = String(t.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces) }
        guard !t.isEmpty else { return nil }
        if t.count > 120 {
            let cut = t.prefix(119)
            t = (cut.lastIndex(of: " ").map { String(cut[..<$0]) } ?? String(cut)) + "…"
        }
        return t
    }

    /// Rédige une phrase par entrée, l'une après l'autre (une session par résumé). Erreur, refus ou plus de 10 s : l'entrée garde sa phrase de repli.
    static func write(_ jobs: [Job], onEach: @escaping @MainActor (UUID, String) -> Void) async {
        #if canImport(FoundationModels) && arch(arm64)
        guard #available(macOS 26, *), available else { return }
        var session = LanguageModelSession(instructions: instructions)
        for job in jobs {
            if Task.isCancelled { return }
            if let text = await sentence(session, job) { await onEach(job.entryID, text) }
            else { session = LanguageModelSession(instructions: instructions) }      // une session interrompue ne sert plus
        }
        #endif
    }

    #if canImport(FoundationModels) && arch(arm64)
    @available(macOS 26, *)
    private static func sentence(_ session: LanguageModelSession, _ job: Job) async -> String? {
        let p = prompt(job)
        return await withTaskGroup(of: String?.self) { g in
            g.addTask {
                do { return clean(try await session.respond(to: p).content) } catch { return nil }
            }
            g.addTask { try? await Task.sleep(nanoseconds: 10_000_000_000); return nil }
            let first = await g.next() ?? nil
            g.cancelAll()
            return first
        }
    }
    #endif

    /// `--calm-ai` : la disponibilité d'Apple Intelligence, et un résumé rédigé à partir des messages de la maquette.
    @MainActor
    static func demo() async {
        let s = status
        print("calm-ai : Apple Intelligence \(s.ok ? "disponible" : "indisponible (\(s.reason ?? "?"))")")
        guard s.ok else { return }
        let samples: [(String, [String])] = [
            ("Léa Martin", ["J'ai réservé chez Fernand, 20 h 30.", "Karim vient aussi, il te demande l'heure sur Messenger.", "Dîner samedi, tu confirmes ?"]),
            ("Équipe Atlas", ["Sophie : la démo passe à jeudi 10 h", "Sophie : je t'envoie l'ordre du jour ce soir"]),
            ("Club vélo Lyon", ["Paul : sortie de dimanche annulée", "Paul : pluie annoncée, on reporte"]),
        ]
        let jobs = samples.map { Job(entryID: UUID(), name: $0.0, messages: $0.1) }
        var out: [UUID: String] = [:]
        let t0 = Date()
        await write(jobs) { id, text in out[id] = text }
        for (i, j) in jobs.enumerated() {
            print("calm-ai : \(samples[i].0) → \(out[j.entryID].map { "« \($0) » (\($0.count) car.)" } ?? "(repli : \(fallback(count: samples[i].1.count, preview: samples[i].1.last ?? "")))")")
        }
        print(String(format: "calm-ai : %d/%d phrases rédigées en %.1f s", out.count, jobs.count, Date().timeIntervalSince(t0)))
    }
}

// MARK: - Concentration du Mac

/// Sait seulement si une concentration est active (pas laquelle), avec l'accord de l'utilisateur (`INFocusStatusCenter` : une autorisation
/// « Concentration » demandée quand on active l'interrupteur, qui ne demande aucun droit particulier à une appli Developer ID).
@MainActor
final class FocusWatcher: ObservableObject {
    static let shared = FocusWatcher()
    /// Essais : `--focus-on` simule une concentration active (sans toucher à celle du Mac).
    static var simulated = CommandLine.arguments.contains("--focus-on")
    @Published private(set) var authorization: INFocusStatusAuthorizationStatus = INFocusStatusCenter.default.authorizationStatus
    private var timer: Timer?
    private var wasActive = false

    var isActive: Bool {
        if Self.simulated { return true }
        guard CalmPrefs.followFocus else { return false }
        let c = INFocusStatusCenter.default
        return c.authorizationStatus == .authorized && c.focusStatus.isFocused == true
    }

    /// La raison pour laquelle le suivi ne peut pas marcher (clé de texte), sinon nil.
    var reason: String? {
        switch authorization {
        case .denied: return "set.calm.focus.denied"
        case .restricted: return "set.calm.focus.unavailable"
        default: return nil
        }
    }

    /// Surveillance toutes les 15 s tant que le suivi est activé : la fin d'une concentration, en mode Tout de suite, livre ce qui a été gardé.
    func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.poll() } }
        wasActive = isActive
    }

    func poll() {
        authorization = INFocusStatusCenter.default.authorizationStatus
        let now = isActive
        defer { wasActive = now }
        guard wasActive, !now, CalmPrefs.followFocus, CalmPrefs.mode == .now else { return }
        let store = PeopleStore.shared
        if !store.held.isEmpty || !store.heldAccounts.isEmpty { store.deliver(.focus, moment: PeopleClock.now) }
    }

    /// L'interrupteur vient d'être activé : le système demande l'accord (une seule fois).
    func enable() {
        guard !DemoMode.enabled else { return }
        INFocusStatusCenter.default.requestAuthorization { [weak self] status in
            Task { @MainActor in
                self?.authorization = status
                if status != .authorized && status != .notDetermined { CalmPrefs.followFocus = false; CalmCenter.shared.refresh() }
            }
        }
    }

    /// Essai : l'état réel de l'autorisation et de la concentration, sans rien demander (aucune fenêtre du système).
    func probe() -> String {
        let c = INFocusStatusCenter.default
        return "focus : autorisation \(c.authorizationStatus.rawValue) (0 à décider, 1 restreinte, 2 refusée, 3 autorisée), concentration active : \(c.focusStatus.isFocused.map { String($0) } ?? "inconnue")"
    }

    /// Essai : fin d'une concentration simulée.
    func endSimulation() { Self.simulated = false; poll() }
}

// MARK: - Notifications des proches et des résumés

extension Notifier {
    /// Essais : sans `--calm-notify`, les notifications des résumés et des proches ne sont pas envoyées au Mac (rien à l'écran), seulement écrites.
    static var demoQuiet: Bool { DemoMode.enabled && !CommandLine.arguments.contains("--calm-notify") }

    /// Une copie de l'avatar dans un fichier temporaire (macOS déplace la pièce jointe).
    static func avatarAttachment(for person: Person) -> UNNotificationAttachment? {
        let r = ImageRenderer(content: PersonAvatar(person: person, size: 88))
        r.scale = 2
        guard let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("socials-avatar-\(UUID().uuidString).png")
        guard (try? png.write(to: url)) != nil else { return nil }
        return try? UNNotificationAttachment(identifier: "avatar", url: url, options: nil)
    }

    /// Un proche : son nom, « Service · passe toujours », le message (ou « Nouveau message » si l'aperçu est coupé), son avatar ; le son suit Alertes.
    static func postClose(from s: ServiceSession, person: Person, body: String, tag: String) {
        let d = UserDefaults.standard
        guard !CurtainCenter.shared.drawn else { return }
        guard d.bool(forKey: "notificationsEnabled"), !AppModel.shared.dnd, s.account.notifications else { return }
        if AppModel.shared.selectedID == s.id, NSApp.isActive, AppModel.shared.mainWindowVisible { return }
        let c = UNMutableNotificationContent()
        let lock = LockCenter.shared
        if lock.bannerLocked(s.id) {
            // compte protégé : ni texte ni photo ; avec les noms masqués, ni nom ni visage
            if lock.hideNames { c.title = lock.name(s.id); c.body = L.t("calm.notif.newmessage") }
            else { c.title = person.displayName; c.subtitle = lock.name(s.id); c.body = L.t("lock.msg") }
        } else {
            c.title = person.displayName
            c.subtitle = L.t("calm.notif.close.sub", s.account.displayName)
            c.body = d.bool(forKey: "notifPreview") && !body.isEmpty ? body : L.t("calm.notif.newmessage")
            if let a = avatarAttachment(for: person) { c.attachments = [a] }
        }
        if d.bool(forKey: "notifSound") { c.sound = .default }
        c.userInfo = ["person": person.id.uuidString]
        let id = tag.isEmpty ? UUID().uuidString : "\(s.id.uuidString)-\(tag)"
        send(UNNotificationRequest(identifier: id, content: c, trigger: nil), summary: "proche « \(person.displayName) » : \(c.subtitle) · \(c.body)")
    }

    /// Un résumé : « Résumé de 13 h », « 9 messages de 5 personnes », les deux premières phrases puis « Et 3 autres. ». Pas de son si toutes les entrées sont en sourdine.
    static func digest(_ digest: Digest, store: PeopleStore) {
        let d = UserDefaults.standard
        guard !CurtainCenter.shared.drawn else { return }
        guard d.bool(forKey: "notificationsEnabled"), !AppModel.shared.dnd else { return }
        let entries = store.liveEntries
        guard !entries.isEmpty else { return }
        let c = UNMutableNotificationContent()
        c.title = digest.title
        let msgs = entries.reduce(0) { $0 + $1.count }
        c.subtitle = Calm.digestCounts(messages: msgs, people: entries.count)
        func label(_ e: DigestEntry) -> String {
            // une personne ou un compte protégé : « Nom : Message verrouillé » (noms masqués : « WhatsApp · Pro : Nouveau message »)
            let lock = LockCenter.shared
            if let acc = e.accountID ?? e.personID.flatMap({ store.person($0)?.latest?.accountID }), lock.bannerLocked(acc) {
                if lock.hideNames { return "\(lock.name(acc)) : \(L.t("calm.notif.newmessage"))" }
                let who = e.personID.flatMap { store.person($0)?.displayName } ?? lock.name(acc)
                return "\(who) : \(L.t("lock.msg"))"
            }
            let name = e.personID.flatMap { store.person($0)?.displayName } ?? e.accountID.flatMap { id in AppModel.shared.accounts.first { $0.id == id }?.displayName } ?? ""
            return "\(name) : \(e.text)"
        }
        var lines = entries.prefix(2).map(label)
        if entries.count > 2 { lines.append(entries.count - 2 == 1 ? L.t("calm.notif.more.1") : L.t("calm.notif.more.n", entries.count - 2)) }
        c.body = lines.joined(separator: " ")
        let allMuted = entries.allSatisfy { e in e.personID.flatMap { store.person($0)?.muted } ?? false }
        if d.bool(forKey: "notifSound"), !allMuted { c.sound = .default }
        c.threadIdentifier = "digest"
        c.userInfo = ["digest": digest.id.uuidString]
        send(UNNotificationRequest(identifier: "digest-\(digest.id.uuidString)", content: c, trigger: nil), summary: "résumé « \(c.title) » : \(c.subtitle) · \(c.body)")
    }

    /// Essais : le nombre de notifications construites (envoyées au Mac, ou seulement écrites en démonstration).
    static var demoSent = 0

    static func send(_ r: UNNotificationRequest, summary: String) {
        demoSent += 1
        if let capture { capture(r); return }
        if demoQuiet { print("notification : " + summary); fflush(stdout); return }
        prepare()
        UNUserNotificationCenter.current().add(r)
    }

    /// Essais : intercepte les notifications au lieu de les envoyer (édition sans autorisation de notifier).
    static var capture: ((UNNotificationRequest) -> Void)?

    /// `--calm-notify` : envoie la notification d'un proche et celle d'un résumé, puis écrit leur contenu relu par `getDeliveredNotifications`.
    /// Si l'édition n'a pas l'autorisation de notifier (réglage du Mac, que l'appli ne change pas), le contenu construit est écrit à la place.
    static func demoCheck() {
        let store = PeopleStore.shared, m = AppModel.shared
        guard let maman = store.people.first(where: { $0.displayName == "Maman" }), let wa = m.accounts.first(where: { $0.key == "wa" }), let s = m.sessions[wa.id] else {
            print("calm-notify : liste fictive absente"); NSApp.terminate(nil); return
        }
        func describe(_ c: UNNotificationContent) -> String {
            let att = c.attachments.map { a -> String in
                let size = (try? a.url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                return "\(a.identifier):\(a.url.pathExtension.uppercased()) \(size) o"
            }.joined(separator: ",")
            return "titre « \(c.title) » · sous-titre « \(c.subtitle) » · texte « \(c.body) » · pièce jointe [\(att)] · fil « \(c.threadIdentifier) » · son \(c.sound == nil ? "non" : "oui")"
        }
        func sendBoth() {
            var p = maman; p.identities[0].preview = "Tu peux m'appeler ce soir ? Rien de grave."
            postClose(from: s, person: p, body: "Tu peux m'appeler ce soir ? Rien de grave.", tag: "calm-test-close")
            if let dg = store.liveDigest { digest(dg, store: store) }
        }
        UNUserNotificationCenter.current().getNotificationSettings { st in
            let ok = st.authorizationStatus == .authorized || st.authorizationStatus == .provisional
            print("calm-notify : autorisation des notifications de cette édition = \(st.authorizationStatus.rawValue) (0 à décider, 1 refusée, 2 autorisée)")
            Task { @MainActor in
                if !ok {
                    print("calm-notify : notifications non autorisées pour cette édition : rien n'est envoyé, voici le contenu construit")
                    capture = { r in print("calm-notify : " + describe(r.content)) }
                    sendBoth()
                    capture = nil
                    NSApp.terminate(nil)
                    return
                }
                sendBoth()
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                UNUserNotificationCenter.current().getDeliveredNotifications { list in
                    for n in list.sorted(by: { $0.request.content.title < $1.request.content.title }) { print("calm-notify : " + describe(n.request.content)) }
                    print("calm-notify : \(list.count) notification(s) relue(s)")
                    UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: list.map { $0.request.identifier })
                    DispatchQueue.main.async { NSApp.terminate(nil) }
                }
            }
        }
    }
}

extension Calm {
    /// « 9 messages de 5 personnes » (pluriels compris).
    static func digestCounts(messages: Int, people: Int) -> String { L.t("calm.of", msgs(messages), ppl(people)) }
    static func msgs(_ n: Int) -> String { n == 1 ? L.t("calm.msgs.1") : L.t("calm.msgs.n", n) }
    static func ppl(_ n: Int) -> String { n == 1 ? L.t("calm.people.1") : L.t("calm.people.n", n) }
}

// MARK: - Piles d'avatars

enum StackItem {
    case person(Person), account(Account)
}

extension PeopleStore {
    /// Les avatars d'une pile : ceux des entrées d'un résumé, ou (sans entrées) de tout ce qui attend le prochain résumé.
    func stackItems(_ entries: [DigestEntry]?) -> [StackItem] {
        func account(_ id: UUID) -> StackItem? { AppModel.shared.accounts.first { $0.id == id }.map(StackItem.account) }
        // noms masqués : la tuile du compte fermé remplace le visage de la personne
        let lock = LockCenter.shared
        func shown(_ p: Person) -> StackItem? { lock.fullyHidden(p) ? (p.latest?.accountID).flatMap(account) : .person(p) }
        if let entries {
            return entries.compactMap { e in e.personID.flatMap { person($0) }.flatMap(shown) ?? e.accountID.flatMap(account) }
        }
        return held.compactMap(shown) + heldAccounts.compactMap { account($0.accountID) }
    }
}
