// SOCiALS — fenêtre principale : panneau de verre flottant, capsules d'outils flottantes, contenu du service dans une carte (refonte, étape 1).
import SwiftUI
import WebKit

struct RootView: View {
    @ObservedObject var model = AppModel.shared

    var body: some View {
        let left = M.contentLeft(hidden: model.sidebarHidden, compact: model.compact)
        ZStack(alignment: .topLeading) {
            Theme.chat
            DragRegion().frame(height: M.top)                  // la bande du haut, hors capsules, déplace la fenêtre
            if model.accounts.isEmpty {
                EmptyState(model: model).padding(.leading, left).padding(.trailing, M.gap)
            } else {
                let home = model.showsHome
                // la carte reste en place (les vues web continuent de tourner) ; sans compte choisi, l'accueil la recouvre
                ContentCard(model: model).padding(.init(top: M.top, leading: left, bottom: M.gap, trailing: M.gap))
                    .opacity(home ? 0 : 1).allowsHitTesting(!home)
                if home { PeopleHome(model: model).padding(.init(top: M.top, leading: left, bottom: M.gap, trailing: M.gap)) }
            }
            SidebarView(model: model)
            ToolbarView(model: model)
            if model.showAdd { AddSheet(model: model).transition(.opacity) }
        }
        .coordinateSpace(name: "root")
        .background(Theme.chat)
        .ignoresSafeArea()
        .id(model.langTick)
    }
}

// MARK: - Capsules de la barre d'outils (flottantes, à 8 px du haut)

struct ToolbarView: View {
    @ObservedObject var model: AppModel

    private var leading: CGFloat { model.sidebarHidden ? M.hiddenLeading : M.contentLeft(hidden: false, compact: model.compact) }
    /// Largeur de la carte de contenu : sous 700 px, la capsule Messages | Fil n'affiche que ses symboles et « Aller à… » devient rond.
    @State private var contentWidth: CGFloat = 2000
    private var narrow: Bool { contentWidth < 700 }
    /// « Plus tard » et « Fait » n'affichent que leur symbole quand la barre est trop étroite : sous 900 px s'il y a aussi la capsule
    /// Messages | Fil (réseaux minutés), sous 780 px sinon (à 1160 px de fenêtre, la barre fait 836 px : la maquette montre les mots).
    private func compactActions(_ a: Account) -> Bool { contentWidth < (a.feed == .timed ? 900 : 780) }

    var body: some View {
        HStack(spacing: 10) {
            if model.compact || model.sidebarHidden {
                Button { model.toggleSidebar() } label: {
                    Image(systemName: "sidebar.left").font(.system(size: 14)).foregroundStyle(Theme.text2)
                        .frame(width: M.barItem, height: M.barItem).contentShape(Circle())
                }
                .buttonStyle(.plain).glass(radius: M.barItem / 2)
                .help(L.t(model.sidebarHidden ? "side.expand" : "side.collapse")).accessibilityLabel(L.t(model.sidebarHidden ? "side.expand" : "side.collapse"))
            }
            if let s = model.selected, let a = model.accounts.first(where: { $0.id == s.id }) {
                let person = model.currentPerson
                SessionBar(session: s, account: a, person: person).layoutPriority(2)         // mesurées d'abord : le vide à droite n'en rogne pas le texte
                if let person { PersonActions(person: person, compact: compactActions(a)).layoutPriority(2) }
                if a.feed == .timed { FeedCapsule(session: s, account: a, narrow: narrow).layoutPriority(2) }
            }
            Spacer(minLength: 0)
            if !model.accounts.isEmpty {
                Button { model.dnd.toggle() } label: {
                    Image(systemName: model.dnd ? "moon.fill" : "moon")
                        .font(.system(size: 14))
                        .foregroundStyle(model.dnd ? Color.accentColor : Theme.text2)
                        .frame(width: M.barItem, height: M.barItem).contentShape(Circle())
                }
                .buttonStyle(.plain).glass(radius: M.barItem / 2)
                .help(L.t("tb.dnd")).accessibilityLabel(L.t("tb.dnd"))
                Button { model.showQuick.toggle() } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "magnifyingglass").font(.system(size: narrow ? 14 : 12))
                        if !narrow {
                            Text(L.t("tb.goto.short")).font(.system(size: 12.5))
                            Text("⌘K").font(.system(size: 11)).foregroundStyle(Theme.text3).padding(.leading, 6)
                        }
                    }
                    .foregroundStyle(Theme.text2)
                    .padding(.horizontal, narrow ? 0 : 14).frame(width: narrow ? M.barItem : nil).frame(height: M.barItem)
                    .background(Capsule().fill(model.showQuick ? Theme.fill2 : .clear))      // enfoncée pendant que la palette est ouverte
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain).glass(radius: M.barItem / 2)
                .help(L.t("tb.goto")).accessibilityLabel(L.t("tb.goto"))
                .reportFrame(.goto)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { contentWidth = $0 }
        .padding(.leading, leading).padding(.trailing, M.gap)
        .frame(height: M.idHeight, alignment: .center)
        .padding(.top, M.gap)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// Groupe de navigation puis capsule d'identité du service choisi.
struct SessionBar: View {
    @ObservedObject var session: ServiceSession
    let account: Account
    /// La personne ouverte : sa capsule remplace la capsule d'identité du service.
    var person: Person? = nil

    private var subtitle: (text: String, color: Color) {
        if account.isApp {
            let s = session.running ? L.t("app.running") : L.t("app.closed")
            return (account.label.isEmpty ? s : "\(account.label) · \(s)", Theme.text2)
        }
        if let f = session.failed { return (L.t(f.offline ? "status.offline" : "status.failed"), Theme.orange) }
        let h = session.isLoading ? L.t("tb.loading") : session.isLoaded ? (session.host.hasPrefix("www.") ? String(session.host.dropFirst(4)) : session.host) : L.t("status.sleeping")
        return (account.label.isEmpty ? h : "\(account.label) · \(h)", Theme.text2)
    }

    var body: some View {
        HStack(spacing: 10) {
            if !account.isApp {
                HStack(spacing: 0) {
                    BarButton(symbol: "chevron.left", help: L.t("tb.back"), enabled: session.canGoBack) { session.back() }
                    BarButton(symbol: "chevron.right", help: L.t("tb.forward"), enabled: session.canGoForward) { session.forward() }
                    BarButton(symbol: session.isLoading ? "xmark" : "arrow.clockwise", help: session.isLoading ? L.t("tb.stop") : L.t("tb.reload"), enabled: true) {
                        session.isLoading ? session.stop() : session.reload()
                    }
                }
                .padding(.horizontal, 2).frame(height: M.barItem)
                .glass(radius: M.barItem / 2)
            }
            if let person {
                PersonCapsule(person: person, session: session, account: account)
            } else {
                let sub = subtitle
                HStack(spacing: 10) {
                    ServiceTile(account: account, icon: session.icon, size: 28)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(account.displayName).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                        Text(sub.text).font(.system(size: 11)).foregroundStyle(sub.color).lineLimit(1)
                    }
                }
                .padding(.leading, 8).padding(.trailing, 16).frame(height: M.idHeight)
                .overlay(alignment: .bottomLeading) { ProgressLine(session: session) }
                .clipShape(Capsule())
                .reportFrame(.identity)
                .glass(radius: M.idHeight / 2)
            }
        }
    }
}

/// Capsule de la personne (G1 à G3) : avatar, nom, « service · heure », puis, si elle est regroupée, une tuile par service
/// (anneau d'accent sur celui qui est affiché, point rouge sur celui qui a du nouveau). Un clic sur une tuile ouvre ce compte.
struct PersonCapsule: View {
    let person: Person
    @ObservedObject var session: ServiceSession
    let account: Account
    @ObservedObject private var store = PeopleStore.shared

    private func tile(_ id: UUID) -> some View {
        let acc = AppModel.shared.accounts.first { $0.id == id }
        let shown = id == account.id
        // le point rouge marque un autre service qui a du nouveau (celui qu'on regarde est en train d'être lu)
        let fresh = !shown && person.identities.filter { $0.accountID == id }.reduce(0) { $0 + $1.count } > 0
        return ZStack(alignment: .topTrailing) {
            if let acc {
                ServiceTile(account: acc, icon: AppModel.shared.sessions[id]?.icon, size: 22).glyph(0.5)
                    .background { if shown { RoundedRectangle(cornerRadius: 22 * 0.27 + 2, style: .continuous).fill(Theme.win).padding(-2) } }
                    .background { if shown { RoundedRectangle(cornerRadius: 22 * 0.27 + 3.5, style: .continuous).fill(Color.accentColor).padding(-3.5) } }
            }
            if fresh { Circle().fill(Theme.red).frame(width: 8, height: 8).background(Circle().fill(Theme.ring).padding(-2)).offset(x: 2, y: -2) }
        }
        .frame(width: 22, height: 22)
        .contentShape(Rectangle())
        .onTapGesture { store.open(person.id, account: id) }
        .help(acc?.displayName ?? "")
        .accessibilityLabel(acc?.displayName ?? "")
        .accessibilityAddTraits(shown ? [.isButton, .isSelected] : .isButton)
    }

    var body: some View {
        let ident = person.identities.filter { $0.accountID == account.id }.max { $0.last < $1.last } ?? person.latest
        let grouped = person.accountIDs.count > 1
        HStack(spacing: 10) {
            PersonAvatar(person: person, size: 28)
            VStack(alignment: .leading, spacing: 0) {
                Text(person.displayName).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Text(L.t("people.in", account.displayName, ident.map { PeopleFormat.stamp($0.last) } ?? ""))
                    .font(.system(size: 11)).foregroundStyle(Theme.text2).lineLimit(1)
            }
            .frame(maxWidth: 240, alignment: .leading).fixedSize(horizontal: true, vertical: false)
            if grouped {
                Rectangle().fill(Theme.sep).frame(width: 0.5, height: 22).padding(.horizontal, 2)
                ForEach(person.accountIDs, id: \.self) { tile($0) }
            }
        }
        .padding(.leading, 8).padding(.trailing, grouped ? 11 : 16).frame(height: M.idHeight)
        .overlay(alignment: .bottomLeading) { ProgressLine(session: session) }
        .clipShape(Capsule())
        .reportFrame(.identity)
        .reportFrame(.person)
        .glass(radius: M.idHeight / 2)
    }
}

/// Capsule Plus tard | Fait (G1, G2) : verre de 36 px, segments de 30 px, comme Messages | Fil. « Plus tard » reste enfoncé pendant que sa
/// bulle est ouverte ; « Fait » montre une coche d'accent tant que la personne, déjà rangée, reste choisie. Sous 900 px : symboles seuls.
struct PersonActions: View {
    let person: Person
    let compact: Bool
    @ObservedObject private var bubbles = FeedBubbles.shared
    @ObservedObject private var store = PeopleStore.shared

    private var laterOpen: Bool { if case .later(let i)? = bubbles.kind { return i == person.id }; return false }

    private func segment(_ symbol: String, _ title: String, pressed: Bool = false, tint: Color? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 14))
                if !compact { Text(title).font(.system(size: 12.5, weight: .medium)).lineLimit(1) }
            }
            .foregroundStyle(tint ?? (pressed ? Color.primary : Theme.text2))
            .padding(.horizontal, compact ? 0 : 13).frame(width: compact ? 30 : nil).frame(height: 30)
            .background(Capsule().fill(pressed ? Theme.fill : .clear))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(title).accessibilityLabel(title)
    }

    var body: some View {
        let done = store.person(person.id)?.state == .recent
        HStack(spacing: 2) {
            segment("clock", L.t("people.later"), pressed: laterOpen) {
                if laterOpen { FeedBubbles.shared.dismiss() } else { FeedBubbles.shared.show(.later(person.id)) }
            }
            .reportFrame(.later)
            segment("checkmark", L.t("people.done"), tint: done ? Color.accentColor : nil) { FeedBubbles.shared.dismiss(); store.done(person.id) }
        }
        .padding(3)
        .glass(radius: 18)
    }
}

/// Capsule Messages | Fil (réseaux minutés) : verre de 36 px, deux segments de 30 px. Séance en cours : « Fil · 8:42 » et un anneau qui se vide.
struct FeedCapsule: View {
    @ObservedObject var session: ServiceSession
    let account: Account
    let narrow: Bool
    @ObservedObject private var feed = FeedCenter.shared
    @ObservedObject private var bubbles = FeedBubbles.shared

    private var running: FeedSession? { feed.session?.accountID == account.id ? feed.session : nil }
    private var veiled: Bool { feed.veil == account.id }
    private var filActive: Bool { running != nil || veiled }
    private var lastMinute: Bool { (running?.remaining ?? 99) <= 60 }
    private var choosing: Bool {
        switch bubbles.kind { case .choose(let i)?, .limit(let i, _)?: return i == account.id; default: return false }
    }
    private var filTitle: String {
        guard let r = running else { return veiled ? "\(L.t("feed.fil")) · 0:00" : L.t("feed.fil") }
        return "\(L.t("feed.fil")) · \(FeedFormat.clock(r.remaining))"
    }

    private func ring(_ frac: Double, _ color: Color) -> some View {
        ZStack {
            Circle().stroke(Theme.fill2, lineWidth: 2.2)
            if frac > 0 { Circle().trim(from: 0, to: frac).stroke(color, style: StrokeStyle(lineWidth: 2.2, lineCap: .round)).rotationEffect(.degrees(-90)) }
        }
        .padding(1.1).frame(width: 12, height: 12)
    }

    private func segment<Icon: View>(_ title: String, active: Bool, pressed: Bool = false, color: Color? = nil, help: String,
                                     action: @escaping () -> Void, @ViewBuilder icon: () -> Icon) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                icon()
                if !narrow { Text(title).font(.system(size: 12.5, weight: .medium)).monospacedDigit().lineLimit(1) }
            }
            .foregroundStyle(color ?? (active ? Color.primary : Theme.text2))
            .padding(.horizontal, narrow ? 0 : 13).frame(width: narrow ? 30 : nil).frame(height: 30)
            .background(Capsule().fill(active ? Theme.fill2 : pressed ? Theme.fill : .clear))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(help).accessibilityLabel(help)
        .accessibilityAddTraits(active ? [.isButton, .isSelected] : .isButton)
    }

    var body: some View {
        HStack(spacing: 2) {
            segment(L.t("feed.messages"), active: !filActive, help: L.t("feed.messages"), action: { feed.tapMessages(account.id) }) {
                Image(systemName: "bubble.left").font(.system(size: 12))
            }
            segment(filTitle, active: filActive, pressed: choosing, color: lastMinute && running != nil ? Theme.orange : nil, help: filTitle,
                    action: { feed.requestOpen(account.id, toggle: true) }) {
                if filActive {
                    ring(running.map { Double($0.remaining) / Double(max(1, $0.granted)) } ?? 0, lastMinute ? Theme.orange : Color.accentColor)
                } else {
                    Image(systemName: "timer").font(.system(size: 12))
                }
            }
            .reportFrame(.fil)
        }
        .padding(3)
        .reportFrame(.capsule)
        .glass(radius: 18)
    }
}

/// Trait de progression de 2,5 px, en accent, au bas de la capsule d'identité.
struct ProgressLine: View {
    @ObservedObject var session: ServiceSession
    var body: some View {
        GeometryReader { g in
            if session.isLoading && session.progress < 1 && !session.isApp {
                Capsule().fill(Color.accentColor)
                    .frame(width: max(8, g.size.width * session.progress), height: 2.5)
                    .animation(.easeOut(duration: 0.2), value: session.progress)
                    .position(x: max(8, g.size.width * session.progress) / 2, y: g.size.height - 1.25)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Aller à… (⌘K) : personnes d'abord, puis services (G5)

struct QuickSwitcher: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var store = PeopleStore.shared
    @State private var query = DemoMode.quickQuery ?? ""
    @State private var index = 0
    @FocusState private var focused: Bool

    private enum Item: Identifiable {
        case person(Person), service(Account)
        var id: String { switch self { case .person(let p): return "p" + p.id.uuidString; case .service(let a): return "s" + a.id.uuidString } }
    }

    /// Sans saisie, les personnes qui attendent viennent en tête ; avec une saisie, toute la liste (Plus tard et Récemment compris),
    /// sans accents ni casse, sur le nom affiché et les noms des identités.
    private var people: [Person] {
        let q = query.trimmingCharacters(in: .whitespaces)
        return q.isEmpty ? store.waiting : (store.waiting + store.later + store.recent).filter { store.matches($0, q) }
    }
    private var services: [Account] {
        let q = PeopleFormat.normalize(query)
        return model.ordered.filter { q.isEmpty || PeopleFormat.normalize($0.displayName).contains(q) || PeopleFormat.normalize($0.label).contains(q) }
    }
    private var items: [Item] { people.map(Item.person) + services.map(Item.service) }

    private func pick(_ it: Item) {
        model.showQuick = false
        switch it {
        case .person(let p): store.open(p.id)
        case .service(let a): model.select(a.id, launch: true)
        }
    }

    private func header(_ key: String, top: CGFloat) -> some View {
        Text(L.t(key)).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.text3)
            .padding(.horizontal, 10).padding(.top, top).padding(.bottom, 2)
    }

    private func row(_ it: Item, selected: Bool) -> some View {
        let sub = selected ? Color.white.opacity(0.8) : Theme.text2
        return HStack(spacing: 10) {
            switch it {
            case .person(let p):
                PersonAvatar(person: p, size: 28)
                VStack(alignment: .leading, spacing: 0) {
                    Text(p.displayName).font(.system(size: 13)).lineLimit(1)
                    Text(PeopleFormat.list(store.serviceNames(p))).font(.system(size: 11.5)).foregroundStyle(sub).lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(p.state == .later ? PeopleFormat.when(p.shownDate) : PeopleFormat.stamp(p.shownDate))
                    .font(.system(size: 11).monospacedDigit()).foregroundStyle(selected ? Color.white.opacity(0.8) : Theme.text3)
            case .service(let a):
                ServiceTile(account: a, icon: model.sessions[a.id]?.icon, size: 22)
                (Text(a.displayName) + Text(a.label.isEmpty ? "" : " · \(a.label)").foregroundColor(sub)).font(.system(size: 13)).lineLimit(1)
                Spacer(minLength: 8)
                if let n = model.sessions[a.id]?.unread, n > 0 { CountBadge(count: n) }
            }
        }
        .foregroundStyle(selected ? Color.white : Color.primary)
        .padding(.horizontal, 10).frame(height: 40)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(selected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color.clear)))
        .contentShape(Rectangle())
        .onTapGesture { pick(it) }
        .id(it.id)
    }

    var body: some View {
        let list = items, ppl = people.count
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").font(.system(size: 14)).foregroundStyle(Theme.text3)
                TextField(L.t("people.palette.ph"), text: $query)
                    .textFieldStyle(.plain).font(.system(size: 13)).focused($focused)
                    .onSubmit { if list.indices.contains(index) { pick(list[index]) } }
            }
            .padding(.horizontal, 11).frame(height: 34)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.fill))
            .padding(.bottom, 6)
            if list.isEmpty {
                Text(L.t("quick.none")).font(.system(size: 12)).foregroundStyle(Theme.text2).frame(maxWidth: .infinity, minHeight: 40)
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 0) {
                            if ppl > 0 { header("people.people", top: 6) }
                            ForEach(Array(list.enumerated()), id: \.element.id) { i, it in
                                if i == ppl { header("set.tab.services", top: ppl > 0 ? 8 : 6) }
                                row(it, selected: i == index)
                            }
                        }
                    }
                    .frame(maxHeight: 340)
                    .onChange(of: index) { _, i in if list.indices.contains(i) { proxy.scrollTo(list[i].id) } }
                }
            }
            HStack(spacing: 14) {
                Text(L.t("people.key.choose")); Text(L.t("people.key.open")); Text(L.t("people.key.close"))
            }
            .font(.system(size: 11)).foregroundStyle(Theme.text3)
            .frame(maxWidth: .infinity).padding(.top, 8).padding(.bottom, 3)
            .overlay(alignment: .top) { Rectangle().fill(Theme.sep).frame(height: 0.5) }
            .padding(.top, 6)
        }
        .padding(8)
        .frame(width: 360)
        .glass(radius: 16, strong: true)
        .onAppear { focused = true; index = 0 }
        .onChange(of: list.count) { _, _ in DispatchQueue.main.async { QuickPalette.shared.refit() } }
        .onChange(of: query) { _, _ in index = 0 }
        .onKeyPress(.downArrow) { index = min(index + 1, max(0, list.count - 1)); return .handled }
        .onKeyPress(.upArrow) { index = max(index - 1, 0); return .handled }
    }
}

/// La palette est un panneau sans bord, fenêtre fille de la fenêtre principale (une vue SwiftUI resterait derrière les vues WebKit), ancré à 8 px
/// sous la capsule « Aller à… », bord droit à 8 px de la fenêtre, sans flèche (maquette G5). Il peut devenir fenêtre clé pour la saisie sans activer l'appli.
private final class PalettePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private final class PaletteHost<V: View>: NSHostingView<V> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
}

@MainActor
final class QuickPalette {
    static let shared = QuickPalette()
    private var panel: NSPanel?
    private var monitor: Any?
    private var observers: [NSObjectProtocol] = []
    private let topY = M.gap + (M.idHeight + M.barItem) / 2 + 8

    /// Ouvre ou ferme le panneau selon `AppModel.showQuick` (bouton, ⌘K, menu Service).
    func sync(attempt: Int = 0) {
        guard AppModel.shared.showQuick else { close(); return }
        guard panel == nil else { return }
        guard let w = Presence.shared.mainWindow, w.isVisible, !w.isMiniaturized else {
            if attempt < 12 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in self?.sync(attempt: attempt + 1) } }
            return
        }
        let host = PaletteHost(rootView: QuickSwitcher(model: AppModel.shared))
        let size = host.fittingSize
        let p = PalettePanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.contentView = host
        host.frame = NSRect(origin: .zero, size: size)
        w.addChildWindow(p, ordered: .above)
        panel = p
        place()
        if NSApp.isActive { p.makeKeyAndOrderFront(nil) } else { p.orderFront(nil) }     // jamais d'activation de l'appli
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak p] in p?.hasShadow = true; p?.invalidateShadow() }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] e in
            MainActor.assumeIsolated { self?.handle(e) ?? e }
        }
        let nc = NotificationCenter.default
        for n in [NSWindow.willCloseNotification, NSWindow.didMiniaturizeNotification, NSWindow.didResizeNotification] {
            observers.append(nc.addObserver(forName: n, object: w, queue: .main) { _ in MainActor.assumeIsolated { AppModel.shared.showQuick = false } })
        }
        observers.append(nc.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { AppModel.shared.showQuick = false }
        })
    }

    /// Les résultats changent de nombre : le panneau suit, haut fixe.
    func refit() { place() }

    private func place() {
        guard let p = panel, let w = Presence.shared.mainWindow, let host = p.contentView else { return }
        let size = host.fittingSize, wf = w.frame
        p.setFrame(NSRect(x: wf.maxX - M.gap - size.width, y: wf.maxY - topY - size.height, width: size.width, height: size.height), display: true)
    }

    private func close() {
        if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers = []
        guard let p = panel else { return }
        panel = nil
        let main = p.parent
        main?.removeChildWindow(p)
        p.orderOut(nil)
        if NSApp.isActive { main?.makeKey() }
    }

    /// Échap ou un clic à côté ferment la palette ; un clic sur « Aller à… » alors qu'elle est ouverte la referme sans la rouvrir.
    private func handle(_ e: NSEvent) -> NSEvent? {
        guard let p = panel else { return e }
        if e.type == .keyDown {
            if e.keyCode == 53 { AppModel.shared.showQuick = false; return nil }
            return e
        }
        if e.window === p { return e }
        var onToggle = false
        if let w = e.window, w === Presence.shared.mainWindow {
            onToggle = FeedAnchors.shared.goto.contains(CGPoint(x: e.locationInWindow.x, y: w.frame.height - e.locationInWindow.y))
        }
        AppModel.shared.showQuick = false
        return onToggle ? nil : e
    }
}

// MARK: - Zone de contenu sans compte choisi : Premiers pas (G6) et Personne n'attend (G7)

struct PeopleHome: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var store = PeopleStore.shared
    @State private var introDone = PeoplePrefs.introShown

    private func circleIcon(_ size: CGFloat, symbol: String, glyph: CGFloat) -> some View {
        Circle().fill(Theme.fill).frame(width: size, height: size)
            .overlay { Image(systemName: symbol).font(.system(size: glyph, weight: .light)).foregroundStyle(Color.accentColor) }
    }

    private var followed: [Account] { model.ordered.filter { $0.followsPeople } }

    var body: some View {
        let waiting = store.waiting
        VStack(spacing: 0) {
            if waiting.isEmpty && !introDone { intro } else if waiting.isEmpty { calm } else { someone(waiting.count) }
        }
        .frame(width: 470)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // G6 · première ouverture de la vue Personnes, liste encore vide
    private var intro: some View {
        VStack(spacing: 0) {
            circleIcon(92, symbol: "person.2", glyph: 40)
            Text(L.t("people.intro.title")).font(.system(size: 24, weight: .bold)).tracking(-0.48).padding(.top, 20)
            Text(L.t("people.intro.text")).font(.system(size: 13.5)).foregroundStyle(Theme.text2).lineSpacing(3.5)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
            Text(L.t("people.intro.followed")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.text2).padding(.top, 30)
            HStack(spacing: 6) {
                ForEach(followed.prefix(6)) { a in
                    VStack(spacing: 6) {
                        ServiceTile(account: a, icon: model.sessions[a.id]?.icon, size: 36).glyph(0.36)
                        Text(a.displayName).font(.system(size: 11)).foregroundStyle(Theme.text2).lineLimit(1)
                    }
                    .frame(width: 64)
                }
            }
            .padding(.top, 12)
            HStack(spacing: 10) {
                Button(L.t("people.intro.choose")) { AppDelegate.shared?.showSettings(tab: SettingsNav.people) }.buttonStyle(BubbleButtonStyle(height: 32, hPad: 16))
                Button(L.t("people.intro.ok")) { PeoplePrefs.introShown = true; withAnimation(.easeOut(duration: 0.2)) { introDone = true } }
                    .buttonStyle(BubbleButtonStyle(prominent: true, height: 32, hPad: 18))
            }
            .padding(.top, 26)
            Text(L.t("people.intro.note")).font(.system(size: 11.5)).foregroundStyle(Theme.text3).lineSpacing(3).multilineTextAlignment(.center).padding(.top, 16)
        }
    }

    private var openRow: some View {
        VStack(spacing: 0) {
            Text(L.t("people.openservice")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.text2).padding(.top, 30)
            HStack(spacing: 10) {
                ForEach(model.ordered.prefix(5)) { a in
                    ServiceTile(account: a, icon: model.sessions[a.id]?.icon, size: 40).glyph(0.425)
                        .contentShape(Rectangle())
                        .onTapGesture { model.select(a.id, launch: true) }
                        .help(a.displayName).accessibilityLabel(a.displayName).accessibilityAddTraits(.isButton)
                }
            }
            .padding(.top, 12)
        }
    }

    // G7 · personne n'attend : la phrase cite le prochain retour d'un « plus tard » s'il existe
    private var calm: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle().fill(Theme.green.opacity(0.06)).frame(width: 116, height: 116)
                Circle().fill(RadialGradient(colors: [Theme.green.opacity(0.32), Theme.green.opacity(0.12)], center: UnitPoint(x: 0.5, y: 0.4), startRadius: 0, endRadius: 56))
                    .frame(width: 96, height: 96)
                Image(systemName: "checkmark").font(.system(size: 34, weight: .bold)).foregroundStyle(Theme.green)
            }
            .frame(width: 96, height: 96)
            Text(L.t("people.calm.title")).font(.system(size: 24, weight: .bold)).tracking(-0.48).padding(.top, 32)
            VStack(spacing: 0) {
                Text(L.t("people.calm.text"))
                if let p = store.nextReturn, let d = p.date { Text(L.t("people.returns", p.displayName, PeopleFormat.spoken(d))) }
            }
            .font(.system(size: 13.5)).foregroundStyle(Theme.text2).lineSpacing(3.5).multilineTextAlignment(.center).padding(.top, 8)
            openRow
        }
    }

    // des personnes attendent, mais aucune conversation n'est ouverte
    private func someone(_ n: Int) -> some View {
        VStack(spacing: 0) {
            circleIcon(96, symbol: "person.2", glyph: 42)
            Text(n == 1 ? L.t("people.home.1") : L.t("people.home.n", n)).font(.system(size: 24, weight: .bold)).tracking(-0.48).multilineTextAlignment(.center).padding(.top, 22)
            openRow
        }
    }
}

// MARK: - Carte de contenu

/// Le contenu du service dans une carte arrondie, filet de 0,5 px. Le filet et les coins de la vue WebKit sont dessinés par `WebHostView`.
struct ContentCard: View {
    @ObservedObject var model: AppModel
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: M.cardRadius, style: .continuous)
        ZStack {
            shape.fill(Theme.win)
            WebContainer(model: model)
            if let s = model.selected, s.isApp { AppLauncherPanel(session: s) }
        }
        .clipShape(shape)
        .overlay { if model.selected?.isApp == true { shape.strokeBorder(Theme.sep, lineWidth: 0.5) } }
    }
}

/// Premier lancement (C4) : l'invitation, centrée sur la zone de contenu.
struct EmptyState: View {
    @ObservedObject var model: AppModel

    private func suggestion(_ key: String) -> some View {
        let d = Catalog.def(key)
        return Button {
            if let d { model.add(def: d, label: "", url: nil, name: nil) }
        } label: {
            VStack(spacing: 9) {
                if let d { ServiceTile(def: d, size: 40) }
                Text(d?.name ?? "").font(.system(size: 12)).lineLimit(1)
            }
            .frame(width: 96, height: 92)
            .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Theme.fill))
            .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L.t("add.confirm", d?.name ?? ""))
    }

    var body: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 19, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: "#9a86ff"), Color(hex: "#4a38d4")], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 84, height: 84)
                .overlay { BubbleShape().fill(Color.white, style: FillStyle(eoFill: true)).frame(width: 52, height: 52) }
                .shadow(color: Color(hex: "#4a38d4").opacity(0.35), radius: 15, y: 10)
            brandText(L.t("welcome.title")).font(.system(size: 24, weight: .bold)).tracking(-0.5).padding(.top, 22)
            brandText(L.t("welcome.text")).font(.system(size: 13.5)).foregroundStyle(Theme.text2).lineSpacing(3.5)
                .multilineTextAlignment(.center).frame(maxWidth: 420).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
            Button(L.t("empty.button")) { withAnimation(.spring(response: 0.35, dampingFraction: 1)) { model.showAdd = true } }
                .buttonStyle(CapsuleButtonStyle(prominent: true, height: 36, hPad: 20)).padding(.top, 24)
            Text(L.t("welcome.oneclick")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.text2).padding(.top, 40)
            HStack(spacing: 12) { ForEach(["wa", "ms", "ig", "gl"], id: \.self) { suggestion($0) } }.padding(.top, 12)
            HStack(spacing: 5) {
                Image(systemName: "lock").font(.system(size: 10.5))
                Text(L.t("welcome.privacy")).font(.system(size: 11.5))
            }
            .foregroundStyle(Theme.text3).padding(.top, 18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Les vues WebKit des services, superposées ; seule celle du service choisi est visible

struct WebContainer: NSViewRepresentable {
    @ObservedObject var model: AppModel
    /// Le voile du temps écoulé apparaît et disparaît avec la séance.
    @ObservedObject private var feed = FeedCenter.shared

    func makeNSView(context: Context) -> WebHostView { WebHostView() }

    func updateNSView(_ v: WebHostView, context: Context) {
        _ = model.structureTick
        let items: [(UUID, WKWebView)] = model.sessions.compactMap { id, s in s.webView.map { (id, $0) } }
        v.sync(items, selected: model.selectedID)
        v.setDim(model.showAdd) { withAnimation(.spring(response: 0.3, dampingFraction: 1)) { model.showAdd = false } }
        v.setTip(model.railTip)
        let veilID = feed.veil == model.selectedID ? feed.veil : nil
        v.setVeil(veilID, webView: model.selected?.webView)
    }
}

/// Infobulle du panneau en icônes seules (C3) : une vue AppKit, pour passer au-dessus de la vue WebKit.
private final class TipHost<V: View>: NSHostingView<V> {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

final class WebHostView: NSView {
    private var lastSelected: UUID?
    private var tipView: TipHost<RailTipView>?
    /// Voile de la feuille d'ajout, posé au-dessus des vues WebKit (qui restent sinon devant tout voile de SwiftUI) ; un clic le ferme.
    private final class Dim: NSView {
        var onTap: (() -> Void)?
        override func mouseDown(with event: NSEvent) { onTap?() }
        override var wantsUpdateLayer: Bool { true }
        override func updateLayer() { layer?.backgroundColor = Theme.scrimNS.cgColor }
    }
    /// Voile du temps écoulé (F4) : posé au-dessus des vues WebKit, sous la feuille d'ajout.
    private let veil: FeedVeilView = { let v = FeedVeilView(); v.isHidden = true; return v }()
    private var veilID: UUID?
    private let dim: Dim = {
        let v = Dim(); v.wantsLayer = true
        v.isHidden = true
        return v
    }()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = M.cardRadius
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true       // la carte rogne les vues WebKit et le voile
        layer?.borderWidth = 0.5
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        effectiveAppearance.performAsCurrentDrawingAppearance { layer?.borderColor = NSColor.separatorColor.cgColor }
    }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        effectiveAppearance.performAsCurrentDrawingAppearance { layer?.borderColor = NSColor.separatorColor.cgColor }
    }

    func setDim(_ on: Bool, onTap: @escaping () -> Void) {
        dim.isHidden = !on
        dim.onTap = onTap
        raiseOverlays()
    }

    func setTip(_ tip: RailTip?) {
        guard let tip else { tipView?.isHidden = true; return }
        let host = tipView ?? TipHost(rootView: RailTipView(tip: tip))
        host.rootView = RailTipView(tip: tip)
        if tipView == nil { tipView = host; addSubview(host) }
        host.isHidden = false
        let size = host.fittingSize
        // y : milieu de la tuile survolée, dans le repère de la fenêtre (depuis le haut) ; la carte commence à M.top
        host.frame = NSRect(x: 4, y: bounds.height - (tip.y - M.top) - size.height / 2, width: size.width, height: size.height)
        raiseOverlays()
    }

    func setVeil(_ id: UUID?, webView wv: WKWebView?) {
        guard id != veilID else { return }
        veilID = id
        guard id != nil, let wv else {
            veil.isHidden = true
            if let r = window?.firstResponder, r === veil, let wv { window?.makeFirstResponder(wv) }
            return
        }
        if veil.superview !== self { veil.frame = bounds; veil.autoresizingMask = [.width, .height]; addSubview(veil) }
        veil.isHidden = true
        raiseOverlays()
        wv.takeSnapshot(with: nil) { [weak self] img, _ in
            guard let self, self.veilID == id else { return }
            self.veil.present(blurred: img.flatMap(FeedVeilView.blur))
            self.window?.makeFirstResponder(self.veil)
        }
    }

    private func raiseOverlays() {
        if veil.superview === self { addSubview(veil, positioned: .above, relativeTo: nil) }
        if dim.superview !== self { dim.frame = bounds; dim.autoresizingMask = [.width, .height] }
        addSubview(dim, positioned: .above, relativeTo: nil)
        if let t = tipView { addSubview(t, positioned: .above, relativeTo: nil) }
    }

    func sync(_ items: [(UUID, WKWebView)], selected: UUID?) {
        let live = Set(items.map { ObjectIdentifier($0.1) })
        for sub in subviews where sub !== dim && sub !== tipView && sub !== veil && !live.contains(ObjectIdentifier(sub)) { sub.removeFromSuperview() }
        for (id, wv) in items {
            if wv.superview !== self { wv.frame = bounds; wv.autoresizingMask = [.width, .height]; addSubview(wv) }
            wv.isHidden = (id != selected)
        }
        if let selected, selected != lastSelected, let wv = items.first(where: { $0.0 == selected })?.1 {
            lastSelected = selected
            DispatchQueue.main.async { wv.window?.makeFirstResponder(wv) }
        }
        raiseOverlays()
    }
}

/// Infobulle de verre (`--glass2`) : nom du service, puis une ligne d'état.
struct RailTip: Equatable {
    let id: UUID
    let title: String
    let detail: String?
    /// Milieu de la tuile survolée, dans le repère de la fenêtre.
    let y: CGFloat
}

struct RailTipView: View {
    let tip: RailTip
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(tip.title).font(.system(size: 12, weight: .semibold)).lineLimit(1)
            if let d = tip.detail { Text(d).font(.system(size: 12)).foregroundStyle(Theme.text2).lineLimit(1) }
        }
        .padding(.horizontal, 11).padding(.vertical, 7)
        .glass(radius: 10, strong: true)
        .fixedSize()
    }
}
