// SOCiALS — le verrou (refonte, étape 6) : chaque compte peut être protégé par Touch ID. Fermé, il ne montre ni sa page, ni le texte,
// ni les images de ses messages. L'état ouvert ou fermé ne vit qu'en mémoire : au lancement, tous les comptes protégés sont fermés,
// et aucun texte d'un compte protégé n'est écrit sur le disque (voir `PeopleStore.save`).
import AppKit
import Combine
import LocalAuthentication
import SwiftUI
import WebKit

// MARK: - Demande d'authentification

enum LockAuth {
    /// Essais (avec `SOCIALS_DEMO=1`) : jamais de feuille système, qui prendrait le focus. `--lock-auth ok|fail` simule la réponse (`ok` par défaut).
    static var demoAnswer: Bool {
        let a = CommandLine.arguments
        guard let i = a.firstIndex(of: "--lock-auth"), a.indices.contains(i + 1) else { return true }
        return a[i + 1] != "fail"
    }

    /// Touch ID, Apple Watch ou mot de passe du Mac (`.deviceOwnerAuthentication`). `reason` est un infinitif : macOS écrit « SOCiALS veut … ».
    @MainActor static func request(reason: String, completion: @escaping @MainActor (Bool) -> Void) {
        if DemoMode.enabled {
            let ok = demoAnswer
            DispatchQueue.main.async { MainActor.assumeIsolated { completion(ok) } }
            return
        }
        let ctx = LAContext()
        var err: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else {
            // un Mac sans mot de passe n'a rien à demander ; toute autre impossibilité refuse
            let none = err?.code == LAError.passcodeNotSet.rawValue
            completion(none)
            return
        }
        ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { ok, _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { completion(ok) } }
        }
    }
}

// MARK: - Le centre du verrou

@MainActor
final class LockCenter: ObservableObject {
    static let shared = LockCenter()
    private let defaults = UserDefaults.standard

    /// Les comptes protégés qui sont ouverts. Vide au lancement.
    @Published private(set) var open: Set<UUID> = []
    /// Minutes sans activité avant de refermer (1, 5, 15, 60) ; 0 : en quittant le compte.
    @Published var delay: Int { didSet { save("lockDelay", delay) } }
    /// « Masquer aussi les noms » : les personnes d'un compte fermé quittent la liste, une ligne par compte les remplace.
    @Published var hideNames: Bool { didSet { save("lockHideNames", hideNames); PeopleStore.shared.changed() } }

    static let delays = [1, 5, 15, 60, 0]

    private var busy = false
    private var activity: [UUID: Date] = [:]
    private var lastInput = Date.distantPast
    /// Essais : `--lock-act idle` avance l'horloge au-delà du délai.
    private var clockOffset: TimeInterval = 0
    private var timer: Timer?
    private var monitor: Any?
    private var pending: [UUID: [(Date, () -> Void)]] = [:]

    var now: Date { Date().addingTimeInterval(clockOffset) }

    private init() {
        let d = UserDefaults.standard
        let v = d.object(forKey: "lockDelay") as? Int ?? 5
        // essais : toujours les valeurs par défaut (rien ne se lit ni ne s'écrit dans les préférences de l'édition de développement)
        delay = DemoMode.enabled || !Self.delays.contains(v) ? 5 : v
        hideNames = DemoMode.enabled ? false : d.bool(forKey: "lockHideNames")
    }

    private func save(_ key: String, _ v: Any) { if !DemoMode.enabled { defaults.set(v, forKey: key) } }

    // MARK: lecture

    func account(_ id: UUID) -> Account? { AppModel.shared.accounts.first { $0.id == id } }
    func isProtected(_ id: UUID) -> Bool { account(id)?.isProtected ?? false }
    func isLocked(_ id: UUID) -> Bool { isProtected(id) && !open.contains(id) }
    func isLocked(_ id: UUID?) -> Bool { id.map { isLocked($0) } ?? false }
    var lockedIDs: Set<UUID> { Set(AppModel.shared.accounts.filter { $0.isProtected && !open.contains($0.id) }.map(\.id)) }
    var anyOpen: Bool { AppModel.shared.accounts.contains { $0.isProtected && open.contains($0.id) } }
    var anyProtected: Bool { AppModel.shared.accounts.contains { $0.isProtected } }

    /// « WhatsApp · Pro » : le nom du compte, avec son libellé.
    func name(_ id: UUID) -> String {
        guard let a = account(id) else { return "" }
        return a.displayName + (a.label.isEmpty ? "" : " · \(a.label)")
    }

    // MARK: ouvrir, fermer

    /// Demande Touch ID pour ce compte (un Touch ID n'ouvre qu'un compte). `then` s'exécute à l'ouverture.
    func unlock(_ id: UUID, then: (() -> Void)? = nil) {
        guard isLocked(id) else { then?(); return }
        if let then { pending[id, default: []].append((now, then)) }
        guard !busy else { return }
        busy = true
        LockAuth.request(reason: L.t("lock.reason", name(id))) { [weak self] ok in
            guard let self else { return }
            self.busy = false
            if ok { self.opened(id) } else { self.pending[id] = nil }
        }
    }

    /// Une action qui attend l'ouverture du compte (le rejeu du clic d'une bannière) : elle ne déclenche pas Touch ID d'elle-même.
    func whenUnlocked(_ id: UUID, _ action: @escaping () -> Void) {
        if isLocked(id) { pending[id, default: []].append((now, action)) } else { action() }
    }

    private func opened(_ id: UUID) {
        guard isProtected(id) else { return }
        open.insert(id)
        activity[id] = now
        lastInput = now
        stateChanged()
        Glance.shared.accountUnlocked(id)
        WebHostView.current?.refocus()
        let todo = (pending[id] ?? []).filter { now.timeIntervalSince($0.0) < 120 }
        pending[id] = nil
        todo.forEach { $0.1() }
    }

    /// Referme un compte : sa vue est cachée tout de suite (une vue prêtée au coup d'œil est d'abord rendue).
    func lock(_ id: UUID) {
        guard open.contains(id) else { return }
        open.remove(id)
        activity[id] = nil
        pending[id] = nil
        Glance.shared.accountLocked(id)
        stateChanged()
        WebHostView.current?.refocus()
    }

    func lockAll() {
        let ids = open
        guard !ids.isEmpty else { return }
        open = []
        activity = [:]
        pending = [:]
        for id in ids { Glance.shared.accountLocked(id) }
        stateChanged()
        WebHostView.current?.refocus()
    }

    /// Tout ce qui dépend de l'état : la fenêtre (vues cachées, plaque), les listes, l'icône de la barre de menus.
    private func stateChanged() {
        WebHostView.current?.refreshVisibility()
        AppModel.shared.objectWillChange.send()
        PeopleStore.shared.objectWillChange.send()
        Presence.shared.refresh()
    }

    // MARK: protéger, retirer la protection

    /// Protéger : aucune demande, le compte se ferme tout de suite. Retirer : Touch ID d'abord ; si la demande échoue, l'interrupteur reste allumé.
    func setProtected(_ id: UUID, _ on: Bool) {
        guard let a = account(id), !a.isApp else { return }
        if on {
            guard !a.isProtected else { return }
            AppModel.shared.update(id) { $0.protected = true }
            open.remove(id)
            Glance.shared.accountLocked(id)
            protectionChanged()
        } else {
            guard a.isProtected, !busy else { return }
            busy = true
            LockAuth.request(reason: L.t("lock.reason.remove", name(id))) { [weak self] ok in
                guard let self else { return }
                self.busy = false
                if ok {
                    AppModel.shared.update(id) { $0.protected = nil }
                    self.open.remove(id)
                    self.protectionChanged()
                } else {
                    self.objectWillChange.send()          // l'interrupteur reprend sa place
                    print("lock : retrait refusé pour \(self.name(id))")
                }
            }
        }
    }

    private func protectionChanged() {
        stateChanged()
        PeopleStore.shared.changed()          // le disque suit : aperçus effacés (ou rendus) à l'enregistrement
    }

    // MARK: inactivité, veille, verrouillage du Mac

    /// Une minuterie de 15 s, un moniteur de saisies, la veille et le verrouillage du Mac.
    func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.evaluate() } }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]) { [weak self] e in
            MainActor.assumeIsolated { self?.lastInput = self?.now ?? Date() }
            return e
        }
        let ws = NSWorkspace.shared.notificationCenter
        for n in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification] {
            ws.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.lockAll() } }
        }
        let dc = DistributedNotificationCenter.default()
        for n in ["com.apple.screenIsLocked", "com.apple.screensaver.didstart"] {
            dc.addObserver(forName: Notification.Name(n), object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.lockAll() } }
        }
    }

    /// Le compte est-il sous les yeux de l'utilisateur : choisi dans la fenêtre principale (visible), ou affiché dans le coup d'œil ?
    private func isVisible(_ id: UUID) -> Bool {
        if Glance.shared.isOpen, Glance.shared.shownAccount == id { return true }
        let m = AppModel.shared
        guard m.selectedID == id || ColumnsCenter.shared.visibleIDs.contains(id), let w = Presence.shared.mainWindow else { return false }
        return w.isVisible && !w.isMiniaturized
    }

    /// Jamais de reverrouillage pendant un appel : la caméra ou le micro de la page est en marche.
    private func inCall(_ id: UUID) -> Bool {
        guard let wv = AppModel.shared.sessions[id]?.webView else { return false }
        return wv.cameraCaptureState == .active || wv.microphoneCaptureState == .active
    }

    /// « Activité » : le compte est visible et une saisie a eu lieu dans l'appli dans la dernière minute. Avec un délai de 0, il se referme dès
    /// qu'il n'est plus visible.
    func evaluate() {
        let t = now
        for id in Array(open) {
            guard isProtected(id) else { open.remove(id); continue }
            if inCall(id) { activity[id] = t; continue }
            let visible = isVisible(id)
            if delay == 0 { if !visible { lock(id) }; continue }
            if visible, t.timeIntervalSince(lastInput) < 60 { activity[id] = t }
            if t.timeIntervalSince(activity[id] ?? t) > Double(delay) * 60 { lock(id) }
        }
    }

    /// La sélection a changé : avec « En quittant le compte », l'ancien se referme tout de suite.
    func selectionChanged() { if delay == 0, !open.isEmpty { evaluate() } }

    // MARK: ce que montre une liste

    /// L'aperçu d'une personne dont le dernier message vient d'un compte fermé devient « Message verrouillé ».
    func previewLocked(_ p: Person) -> Bool { p.latest.map { isLocked($0.accountID) } ?? false }
    func previewText(_ p: Person) -> String { previewLocked(p) ? L.t("lock.msg") : p.preview }
    /// Un compte protégé n'envoie jamais de texte ni de photo dans une bannière, même ouvert : la bannière est hors de SOCiALS.
    func bannerLocked(_ accountID: UUID) -> Bool { isProtected(accountID) }

    /// Avec les noms masqués : toutes les identités de la personne sont dans des comptes fermés.
    func fullyHidden(_ p: Person) -> Bool { hideNames && !p.identities.isEmpty && p.identities.allSatisfy { isLocked($0.accountID) } }
    func visible(_ people: [Person]) -> [Person] { hideNames ? people.filter { !fullyHidden($0) } : people }

    /// « Vous attendent » avec les noms masqués : une ligne par compte fermé, au rang de sa personne la plus récente (la liste est triée).
    func grouped(_ people: [Person]) -> [ListItem] {
        guard hideNames else { return people.map(ListItem.person) }
        var out: [ListItem] = [], at: [UUID: Int] = [:]
        for p in people {
            guard fullyHidden(p), let acc = p.latest?.accountID ?? p.identities.first?.accountID else { out.append(.person(p)); continue }
            if let i = at[acc], case .locked(var g) = out[i] { g.people.append(p); out[i] = .locked(g) }
            else { at[acc] = out.count; out.append(.locked(LockedAccountGroup(accountID: acc, people: [p]))) }
        }
        return out
    }
}

/// Les personnes en attente d'un compte fermé, quand les noms sont masqués.
struct LockedAccountGroup: Identifiable {
    let accountID: UUID
    var people: [Person]
    var id: UUID { accountID }
    var messages: Int { people.reduce(0) { $0 + max(0, $1.count) } }
    var last: Date { people.map { $0.shownDate }.max() ?? .distantPast }
}

enum ListItem: Identifiable {
    case person(Person), locked(LockedAccountGroup)
    var id: String { switch self { case .person(let p): return "p" + p.id.uuidString; case .locked(let g): return "a" + g.accountID.uuidString } }
}

// MARK: - La plaque d'un compte fermé (V1) et sa version réduite du coup d'œil (V2)

private let touchIDColor = Theme.dyn(dark: NSColor(srgbRed: 1, green: 0x37 / 255, blue: 0x5f / 255, alpha: 1), light: NSColor(srgbRed: 1, green: 0x2d / 255, blue: 0x55 / 255, alpha: 1))

struct LockPlate: View {
    let accountID: UUID
    var reduced = false
    @ObservedObject private var lock = LockCenter.shared
    @ObservedObject private var model = AppModel.shared
    @ObservedObject private var curtain = CurtainCenter.shared

    private var delayText: String {
        switch lock.delay {
        case 0: return L.t("lock.after.leave")
        case 60: return L.t("lock.after.hour")
        default: return L.t("lock.after.min", lock.delay)
        }
    }

    var body: some View {
        let d: CGFloat = reduced ? 52 : 72
        let tile: CGFloat = reduced ? 17 : 22
        let acc = lock.account(accountID)
        VStack(spacing: 0) {
            Circle().fill(Theme.fill).frame(width: d, height: d)
                .overlay { Image(systemName: "touchid").font(.system(size: reduced ? 26 : 36)).foregroundStyle(touchIDColor) }
                .overlay(alignment: .bottomTrailing) {
                    if let acc {
                        ServiceTile(account: acc, icon: model.sessions[acc.id]?.icon, size: tile).glyph(0.5)
                            .background(RoundedRectangle(cornerRadius: tile * 0.27 + 2.5, style: .continuous).fill(Theme.win).padding(-2.5))
                            .offset(x: 3, y: 3)
                    }
                }
            Text(L.t("lock.title", lock.name(accountID))).font(.system(size: reduced ? 14 : 17, weight: .bold)).multilineTextAlignment(.center).lineLimit(2)
                .padding(.top, reduced ? 12 : 16)
            Text(L.t("lock.sub")).font(.system(size: reduced ? 12 : 13)).foregroundStyle(Theme.text2).padding(.top, 4)
            Group {
                if reduced {
                    Button(L.t("lock.unlock")) { lock.unlock(accountID) }.buttonStyle(BubbleButtonStyle(prominent: true, height: 28, hPad: 16))
                } else {
                    Button(L.t("lock.unlock")) { lock.unlock(accountID) }.buttonStyle(CapsuleButtonStyle(prominent: true, height: 34, hPad: 22))
                }
            }
            .padding(.top, reduced ? 14 : 19)
            .keyboardShortcut(.defaultAction)
            if !reduced { Text(delayText).font(.system(size: 11.5)).foregroundStyle(Theme.text3).padding(.top, 14) }
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.win)
        .blur(radius: curtain.drawn ? 30 : 0)          // sous le rideau, la plaque reste dessous, floutée
        .accessibilityElement(children: .contain)
    }
}

/// La plaque posée par-dessus les vues WebKit : elle prend le premier répondant, sinon les touches iraient dans la page cachée.
final class LockCoverHost: NSHostingView<LockPlate> {
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
}

// MARK: - La ligne d'un compte fermé (noms masqués)

/// La tuile de 36 avec une pastille cadenas (17, fond fenêtre), le nom du compte, « %d personnes vous attendent », le total et l'heure.
struct LockedAccountRowView: View {
    let group: LockedAccountGroup
    var picked = false
    var onPick: () -> Void
    @State private var hover = false
    @Environment(\.redactionReasons) private var redaction

    var body: some View {
        let lock = LockCenter.shared
        let acc = lock.account(group.accountID)
        let n = group.people.count
        let title = lock.name(group.accountID)
        HStack(spacing: 10) {
            ZStack(alignment: .bottomTrailing) {
                if let acc { ServiceTile(account: acc, icon: AppModel.shared.sessions[acc.id]?.icon, size: 36).glyph(0.46) }
                Image(systemName: "lock.fill").font(.system(size: 8, weight: .semibold)).foregroundStyle(Theme.text2)
                    .frame(width: 17, height: 17).background(Circle().fill(Theme.win))
                    .offset(x: 4, y: 4)
            }
            .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    Spacer(minLength: 0)
                    Text(PeopleFormat.stamp(group.last)).font(.system(size: 11).monospacedDigit()).foregroundStyle(Theme.text3).lineLimit(1)
                }
                HStack(spacing: 6) {
                    Text(n == 1 ? L.t("glance.waiting.1") : L.t("glance.waiting.n", n)).font(.system(size: 12)).foregroundStyle(Theme.text2).lineLimit(1)
                    Spacer(minLength: 0)
                    if group.messages > 0, !redaction.contains(.placeholder) { CountBadge(count: group.messages) }
                }
            }
        }
        .padding(.horizontal, 10).frame(height: 54)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(picked ? Theme.fill2 : hover ? Theme.fill : .clear))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture(perform: onPick)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title + ", " + (n == 1 ? L.t("glance.waiting.1") : L.t("glance.waiting.n", n)))
        .accessibilityAddTraits(picked ? [.isButton, .isSelected] : .isButton)
    }
}

/// La ligne d'une personne dont le compte est fermé : cadenas de 11 puis « Message verrouillé ».
struct LockedPreview: View {
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "lock").font(.system(size: 11)).foregroundStyle(Theme.text3)
            Text(L.t("lock.msg")).font(.system(size: 12)).foregroundStyle(Theme.text2).lineLimit(1)
        }
    }
}

/// Le bouton rond en verre de 36 de la barre d'outils (compte protégé ouvert) : un clic referme le compte.
struct LockButton: View {
    let accountID: UUID
    var body: some View {
        Button { LockCenter.shared.lock(accountID) } label: {
            Image(systemName: "lock.open").font(.system(size: 14)).foregroundStyle(Theme.text2)
                .frame(width: M.barItem, height: M.barItem).contentShape(Circle())
        }
        .buttonStyle(.plain).bandCapsule()
        .help(L.t("lock.btn.help")).accessibilityLabel(L.t("lock.btn.help"))
    }
}

/// Un petit cadenas sur la tuile d'un compte fermé (vue Services).
struct LockBadge: View {
    var size: CGFloat = 13
    var body: some View {
        Image(systemName: "lock.fill").font(.system(size: size * 0.55, weight: .semibold)).foregroundStyle(Theme.text2)
            .frame(width: size, height: size).background(Circle().fill(Theme.ring))
    }
}

// MARK: - Essais (`--lock-act`)

extension LockCenter {
    /// Les comptes protégés, dans l'ordre de la liste : le premier est celui des actions d'essai.
    private var demoTarget: Account? { AppModel.shared.accounts.first { $0.isProtected } ?? AppModel.shared.accounts.first { $0.key == "wa" && $0.label == "Pro" } }

    /// Pose l'état d'un essai : `open` : le compte protégé est ouvert.
    func demoOpenAll() { open = Set(AppModel.shared.accounts.filter { $0.isProtected }.map(\.id)); activity = Dictionary(uniqueKeysWithValues: open.map { ($0, now) }) }

    func demoAct(_ name: String) {
        let m = AppModel.shared
        let target = demoTarget
        if name == "quit" { fflush(stdout); NSApp.terminate(nil); return }
        switch name {
        case "unlock": if let t = target { unlock(t.id) }
        case "lock": if let t = target { lock(t.id) }
        case "idle":
            clockOffset += Double(max(delay, 1) + 1) * 60
            evaluate()
        case "input": lastInput = now
        case "sleep": lockAll()
        case "toggle-off": if let t = target { setProtected(t.id, false) }
        case "toggle-on": if let t = target { setProtected(t.id, true) }
        case "curtain": CurtainCenter.shared.toggle()
        case "screen": CurtainCenter.shared.simulateScreenAdded()
        case "wake": CurtainCenter.shared.simulateWake()
        case "lift": CurtainCenter.shared.lift()
        case "hibernate": m.selected?.hibernate()            // la page choisie s'endort (veille pendant l'absence)
        case "return": m.wakeShown()                         // retour devant la fenêtre
        case "select": if let t = target { m.select(t.id, launch: true) }
        case "deliver": CalmPrefs.mode = .moments; PeopleStore.shared.deliverNow()
        case "dumpdisk": print(PeopleStore.shared.demoDiskCheck())
        default:
            if name.hasPrefix("notify:") { demoNotify(String(name.dropFirst(7))) }       // notify:Nom|clé|texte
        }
        // l'état, après chaque geste (laisse à Touch ID simulé le temps de répondre)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { MainActor.assumeIsolated { self.printState(name) } }
    }

    private func printState(_ after: String) {
        let m = AppModel.shared
        let prot = m.accounts.filter { $0.isProtected }
        let opened = prot.filter { open.contains($0.id) }.map { name($0.id) }
        let closed = prot.filter { !open.contains($0.id) }.map { name($0.id) }
        let visible = m.selectedID.map { isLocked($0) ? "plaque" : "page" } ?? "-"
        print("lock : \(after) → protégés \(prot.count) · ouverts [\(opened.joined(separator: ", "))] · fermés [\(closed.joined(separator: ", "))] · délai \(delay) min · rideau \(CurtainCenter.shared.drawn ? "tiré" : "levé") · fenêtre : \(visible) · page choisie \(m.selected?.isLoaded == true ? "éveillée" : "endormie")")
        fflush(stdout)
    }

    /// Une notification reçue par un compte : la même chaîne que la page (liste des personnes, décision du calme, bannière), avec la bannière écrite dans le journal.
    private func demoNotify(_ spec: String) {
        let p = spec.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard p.count >= 3, let a = AppModel.shared.accounts.first(where: { $0.key == p[1] && (p.count < 4 || $0.label == p[3]) }),
              let s = AppModel.shared.sessions[a.id] else { print("lock : compte introuvable pour « \(spec) »"); return }
        let body = p[2]
        let who = PeopleStore.shared.ingest(account: a, title: p[0], body: body, icon: nil, noteID: nil, link: nil)
        let decision = Calm.decide(account: a, person: who)
        PeopleStore.shared.settle(person: who, account: a, decision: decision, title: p[0], body: body)
        let before = Notifier.demoSent
        defer { print("lock : \(Notifier.demoSent - before) notification(s) construite(s) pour « \(p[0]) » (rideau \(CurtainCenter.shared.drawn ? "tiré" : "levé"))") }
        switch decision {
        case .banner: Notifier.post(from: s, title: p[0], body: body, tag: "")
        case .bannerClose: if let who { Notifier.postClose(from: s, person: who, body: body, tag: "") }
        case .listOnly, .hold: print("lock : décision \(decision), pas de bannière")
        }
    }
}
