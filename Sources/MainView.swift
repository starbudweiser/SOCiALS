// SOCiALS — fenêtre principale : panneau de verre flottant, capsules d'outils flottantes, contenu du service dans une carte (refonte, étape 1).
import SwiftUI
import WebKit

struct RootView: View {
    @ObservedObject var model = AppModel.shared

    var body: some View {
        let left = M.contentLeft(hidden: model.sidebarHidden, compact: model.isRail)
        ZStack(alignment: .topLeading) {
            Theme.chat
            DragRegion().frame(height: M.top)                  // la bande du haut, hors capsules, déplace la fenêtre
            if model.accounts.isEmpty {
                EmptyState(model: model).curtainVeil().padding(.leading, left).padding(.trailing, M.gap)
            } else {
                let home = model.showsHome
                // la carte reste en place (les vues web continuent de tourner) ; sans compte choisi, l'accueil la recouvre
                ContentCard(model: model).padding(.init(top: M.top, leading: left, bottom: M.gap, trailing: M.gap))
                    .opacity(home ? 0 : 1).allowsHitTesting(!home)
                if home { PeopleHome(model: model).curtainVeil().padding(.init(top: M.top, leading: left, bottom: M.gap, trailing: M.gap)) }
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
    @ObservedObject private var lock = LockCenter.shared
    @ObservedObject private var curtain = CurtainCenter.shared
    @ObservedObject private var cols = ColumnsCenter.shared

    private var leading: CGFloat { model.sidebarHidden ? M.hiddenLeading : M.contentLeft(hidden: false, compact: model.isRail) }
    /// Largeur de la carte de contenu : sous 700 px, la capsule Messages | Fil n'affiche que ses symboles et « Aller à… » devient rond.
    @State private var contentWidth: CGFloat = 2000
    private var narrow: Bool { contentWidth < 700 }
    /// « Plus tard » et « Fait » n'affichent que leur symbole quand la barre est trop étroite : sous 900 px s'il y a aussi la capsule
    /// Messages | Fil (réseaux minutés), sous 780 px sinon (à 1160 px de fenêtre, la barre fait 836 px : la maquette montre les mots).
    private func compactActions(_ a: Account) -> Bool { contentWidth < (a.feed == .timed ? 900 : 780) }

    /// Ne pas déranger : la lune, à droite de la capsule de présentation (une seule page comme côte à côte, maquettes D1 à D5).
    private var moonButton: some View {
        Button { model.dnd.toggle() } label: {
            Image(systemName: model.dnd ? "moon.fill" : "moon")
                .font(.system(size: 14))
                .foregroundStyle(model.dnd ? Color.accentColor : Theme.text2)
                .frame(width: M.barItem, height: M.barItem).contentShape(Circle())
        }
        .buttonStyle(.plain).glass(radius: M.barItem / 2)
        .help(L.t("tb.dnd")).accessibilityLabel(L.t("tb.dnd"))
    }

    /// « Aller à… » : une capsule ronde sous 700 px.
    private var gotoButton: some View {
        let narrow = cols.on ? contentWidth < 700 : self.narrow
        return Button { model.showQuick.toggle() } label: {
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

    var body: some View {
        // sous le rideau, la barre d'outils est vide (rien à droite non plus)
        HStack(spacing: 10) {
            if !curtain.drawn {
            if model.compact || model.sidebarHidden {
                Button { model.toggleSidebar() } label: {
                    Image(systemName: "sidebar.left").font(.system(size: 14)).foregroundStyle(Theme.text2)
                        .frame(width: M.barItem, height: M.barItem).contentShape(Circle())
                }
                .buttonStyle(.plain).glass(radius: M.barItem / 2)
                .help(L.t(model.sidebarHidden ? "side.expand" : "side.collapse")).accessibilityLabel(L.t(model.sidebarHidden ? "side.expand" : "side.collapse"))
            }
            if cols.on {
                // côte à côte : la capsule de la disposition, un vide, le « + », la présentation, « Aller à… » (le reste est dans les en-têtes)
                LayoutCapsule().layoutPriority(2)
                Spacer(minLength: 0)
                AddColumnButton()
                PresentationCapsule()
                moonButton
                gotoButton
            } else {
            if let s = model.selected, let a = model.accounts.first(where: { $0.id == s.id }) {
                let person = model.currentPerson
                SessionBar(session: s, account: a, person: person).layoutPriority(2)         // mesurées d'abord : le vide à droite n'en rogne pas le texte
                if lock.isProtected(a.id), !lock.isLocked(a.id) { LockButton(accountID: a.id).layoutPriority(2) }       // compte protégé ouvert : un clic le referme
                if let person { PersonActions(person: person, compact: compactActions(a)).layoutPriority(2) }
                if a.feed == .timed { FeedCapsule(session: s, account: a, narrow: narrow).layoutPriority(2) }
            }
            Spacer(minLength: 0)
            if !model.accounts.isEmpty {
                PresentationCapsule()
                moonButton
                gotoButton
            }
            }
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
        .reportFrame(.actions)          // la visite guidée y découpe son projecteur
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
    @ObservedObject private var lock = LockCenter.shared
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
        // les noms masqués ne se retrouvent pas non plus par la recherche
        return lock.visible(q.isEmpty ? store.waiting : (store.waiting + store.later + store.recent).filter { store.matches($0, q) })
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
        guard AppModel.shared.showQuick, !CurtainCenter.shared.drawn else { close(); return }          // ⌘K est désactivé sous le rideau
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
        if let id = model.selectedDigestID, let d = store.liveDigest, d.id == id {
            DigestView(model: model, digest: d)               // L3 : le résumé, sur le fond de la fenêtre
        } else {
            VStack(spacing: 0) {
                if waiting.isEmpty && !introDone { intro } else if waiting.isEmpty { calm } else { someone(waiting.count) }
            }
            .frame(width: 470)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear { if model.selectedDigestID != nil, store.liveDigest?.id != model.selectedDigestID { model.selectedDigestID = nil } }
        }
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

    private var openRow: some View { openRow(top: 30) }

    private func openRow(top: CGFloat) -> some View {
        VStack(spacing: 0) {
            Text(L.t("people.openservice")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.text2).padding(.top, top)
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

    // G7 · personne n'attend, avec le calme (L1) : la coche de 84, le prochain résumé, « Voir maintenant », la carte « Aujourd'hui » (Par moments)
    private var calm: some View {
        let next = store.nextSummary
        let moments = CalmPrefs.mode == .moments
        return VStack(spacing: 0) {
            ZStack {
                Circle().fill(Theme.green.opacity(0.06)).frame(width: 102, height: 102)
                Circle().fill(RadialGradient(colors: [Theme.green.opacity(0.32), Theme.green.opacity(0.12)], center: UnitPoint(x: 0.5, y: 0.4), startRadius: 0, endRadius: 49))
                    .frame(width: 84, height: 84)
                Image(systemName: "checkmark").font(.system(size: 30, weight: .bold)).foregroundStyle(Theme.green)
            }
            .frame(width: 84, height: 84)
            Text(L.t("people.calm.title")).font(.system(size: 24, weight: .bold)).tracking(-0.48).padding(.top, 21)
            VStack(spacing: 3) {
                Text(L.t("people.calm.text"))
                if moments, next.people > 0, let at = Calm.nextMoment(after: PeopleClock.now) {
                    Text(L.t("calm.next.text", PeopleFormat.hourLabel(at), Calm.ppl(next.people)))
                } else if next.people == 0, let p = store.nextReturn, let d = p.date {
                    Text(L.t("people.returns", p.displayName, PeopleFormat.spoken(d)))
                }
            }
            .font(.system(size: 13.5)).foregroundStyle(Theme.text2).lineSpacing(3.5).multilineTextAlignment(.center).padding(.top, 10)
            if next.people > 0 {
                Text(L.t("calm.seenow")).font(.system(size: 13)).foregroundStyle(Color.accentColor).padding(.top, 11.5)
                    .contentShape(Rectangle()).onTapGesture { store.deliverNow() }
                    .accessibilityAddTraits(.isButton)
            }
            if moments { CalmTodayCard().padding(.top, 26) }
            openRow(top: moments ? 26 : 30)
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
    @ObservedObject private var glance = Glance.shared
    @ObservedObject private var curtain = CurtainCenter.shared
    @ObservedObject private var cols = ColumnsCenter.shared
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: M.cardRadius, style: .continuous)
        ZStack {
            if !cols.on { shape.fill(Theme.win) }          // en colonnes, la carte est transparente : chaque colonne a son fond
            WebContainer(model: model)
            // sous le rideau, le contenu SwiftUI de la carte est flouté ; le voile et la carte du rideau sont dans `WebHostView`, au-dessus des vues WebKit
            if let s = model.selected, s.isApp { AppLauncherPanel(session: s).blur(radius: curtain.drawn ? 30 : 0) }
            // la vue web du compte affiché est dans le coup d'œil : une plaque sobre à sa place
            if !cols.on, let id = model.selectedID, glance.lent.contains(id) {
                ZStack {
                    Rectangle().fill(Theme.win)
                    Text(L.t("glance.lent")).font(.system(size: 12)).foregroundStyle(Theme.text2)
                }
                .blur(radius: curtain.drawn ? 30 : 0)
            }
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
    /// Les vues prêtées au coup d'œil : la fenêtre n'y touche pas tant qu'elles sont dans le panneau.
    @ObservedObject private var glance = Glance.shared
    /// Le verrou cache la vue d'un compte fermé (la plaque la remplace) ; le rideau pose son voile par-dessus.
    @ObservedObject private var lock = LockCenter.shared
    @ObservedObject private var curtain = CurtainCenter.shared
    /// Les colonnes, le passage et le glisser en cours : tout le côte à côte vit dans la vue AppKit.
    @ObservedObject private var cols = ColumnsCenter.shared

    func makeNSView(context: Context) -> WebHostView { WebHostView() }

    func updateNSView(_ v: WebHostView, context: Context) {
        _ = model.structureTick
        let items: [(UUID, WKWebView)] = model.sessions.compactMap { id, s in s.webView.map { (id, $0) } }
        v.sync(items, selected: model.selectedID, lent: glance.lent)
        v.refreshVisibility()
        v.setDim(model.showAdd) { withAnimation(.spring(response: 0.3, dampingFraction: 1)) { model.showAdd = false } }
        v.setTip(model.railTip)
        let veilID = feed.veil.flatMap { $0 == model.selectedID || cols.visibleIDs.contains($0) ? $0 : nil }
        v.setVeil(veilID, webView: veilID.flatMap { model.sessions[$0]?.webView })
        v.syncDrop(dragging: cols.dragging)
    }
}

/// Infobulle du panneau en icônes seules (C3) : une vue AppKit, pour passer au-dessus de la vue WebKit.
private final class TipHost<V: View>: NSHostingView<V> {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

final class WebHostView: NSView {
    /// La vue de la fenêtre principale (le coup d'œil lui rend les vues web qu'il a prêtées sans attendre une mise à jour de SwiftUI).
    private(set) static weak var current: WebHostView?
    private var lastSelected: UUID?
    private var tipView: TipHost<RailTipView>?
    /// Voile de la feuille d'ajout, posé au-dessus des vues WebKit (qui restent sinon devant tout voile de SwiftUI) ; un clic le ferme.
    private final class Dim: NSView {
        var onTap: (() -> Void)?
        override func mouseDown(with event: NSEvent) { onTap?() }
        override var wantsUpdateLayer: Bool { true }
        override func updateLayer() { layer?.backgroundColor = Theme.scrimNS.cgColor }
    }
    /// Voile du temps écoulé (F4) : posé au-dessus des vues WebKit, sous la feuille d'ajout ; en côte à côte, dans le cadre de la colonne.
    private let veil: FeedVeilView = { let v = FeedVeilView(); v.isHidden = true; return v }()
    private var veilID: UUID?
    /// La plaque d'un compte fermé (V1) : au-dessus des vues WebKit, elle prend le premier répondant, sinon les touches iraient dans la page cachée.
    private var plateView: LockCoverHost?
    private var plateID: UUID?
    /// Le rideau (V3) : par-dessus la plaque, il avale tous les événements et prend lui aussi le premier répondant.
    private let curtainView: CurtainView = { let v = CurtainView(); v.isHidden = true; return v }()
    private var curtainOn = false
    /// Le compte dont la page est sous le rideau : un autre compte choisi pendant le rideau reprend une image.
    private var curtainFor: UUID?
    private let dim: Dim = {
        let v = Dim(); v.wantsLayer = true
        v.isHidden = true
        return v
    }()

    // côte à côte (étape 7)
    private let scroll = ColumnScrollView()
    private let doc = ColumnDoc()
    private var colViews: [UUID: ColumnView] = [:]
    private var passView: ColumnView?
    private let passShadow = PassShadowView()
    private let edges = ColumnEdges()
    private let dropView = ColumnDropView()
    private var colsApplied = false
    private var clickMonitor: Any?
    private var scrollObservers: [NSObjectProtocol] = []
    private var previewIndex: Int?
    private var previewID: UUID?
    private var measured = Set<UUID>()
    private(set) var columnWidths: [CGFloat] = []
    var scrollX: CGFloat { scroll.contentView.bounds.origin.x }
    /// Essais `--hittest` : les flèches › ‹ (repère de la fenêtre, depuis le coin haut gauche).
    func arrowCenter(forward: Bool) -> NSPoint? {
        let f = forward ? edges.arrowFrames.right : edges.arrowFrames.left
        guard !f.isEmpty, let w = window else { return nil }
        let r = convert(NSPoint(x: f.midX, y: f.midY), to: nil)
        return NSPoint(x: r.x, y: w.frame.height - r.y)
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        Self.current = self
        wantsLayer = true
        applyCardLook(columns: false)
        dropView.host = self
        edges.onLeft = { [weak self] in self?.scrollStep(-1) }
        edges.onRight = { [weak self] in self?.scrollStep(1) }
        scroll.documentView = doc
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Une seule page : la carte rogne ses vues, filet de 0,5 px. En colonnes : ni coins, ni filet, ni fond (chaque colonne a les siens).
    private func applyCardLook(columns: Bool) {
        layer?.cornerRadius = columns ? 0 : M.cardRadius
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = !columns       // la carte rogne les vues WebKit et le voile
        layer?.borderWidth = columns ? 0 : 0.5
    }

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

    /// Le voile du temps écoulé : sur la page du compte choisi, ou, en côte à côte, dans le cadre de sa colonne.
    func setVeil(_ id: UUID?, webView wv: WKWebView?) {
        let home: NSView? = id.map { ColumnsCenter.shared.on ? (columnView(for: $0) ?? self) : self }
        if id == veilID {
            if id != nil, let home, !veil.isHidden, veil.superview !== home { placeVeil(in: home) }
            return
        }
        veilID = id
        guard let id, let wv, let home else {
            veil.isHidden = true
            if let r = window?.firstResponder, r === veil, let wv = (AppModel.shared.selectedID.flatMap { AppModel.shared.sessions[$0]?.webView }) { window?.makeFirstResponder(wv) }
            return
        }
        placeVeil(in: home)
        veil.isHidden = true
        raiseOverlays()
        // un compte fermé n'est jamais pris en image : le voile du temps écoulé reste sans capture
        if LockCenter.shared.isLocked(id) { veil.present(blurred: nil); window?.makeFirstResponder(veil); return }
        wv.takeSnapshot(with: nil) { [weak self] img, _ in
            guard let self, self.veilID == id else { return }
            self.veil.present(blurred: img.flatMap { FeedVeilView.blur($0) })
            self.window?.makeFirstResponder(self.veil)
        }
    }

    private func placeVeil(in home: NSView) {
        if let cv = home as? ColumnView { cv.embed(veil) }
        else { veil.removeFromSuperview(); veil.frame = bounds; veil.autoresizingMask = [.width, .height]; addSubview(veil) }
    }

    private func raiseOverlays() {
        if veil.superview === self { addSubview(veil, positioned: .above, relativeTo: nil) }
        if let p = plateView, p.superview === self { addSubview(p, positioned: .above, relativeTo: nil) }
        if curtainView.superview === self { addSubview(curtainView, positioned: .above, relativeTo: nil) }
        if dim.superview !== self { dim.frame = bounds; dim.autoresizingMask = [.width, .height] }
        addSubview(dim, positioned: .above, relativeTo: nil)
        if let t = tipView { addSubview(t, positioned: .above, relativeTo: nil) }
        // la zone de dépôt est au-dessus de tout : une page web ne voit jamais passer l'identifiant glissé
        if dropView.superview !== self { dropView.frame = bounds; dropView.autoresizingMask = [.width, .height] }
        addSubview(dropView, positioned: .above, relativeTo: nil)
    }

    // MARK: - côte à côte : colonnes, passage, défilement

    func columnView(for id: UUID) -> ColumnView? {
        if let c = colViews[id] { return c }
        if let p = passView, p.accountID == id { return p }
        return nil
    }
    private var allColumnViews: [ColumnView] { Array(colViews.values) + (passView.map { [$0] } ?? []) }

    /// Entre dans le mode colonnes (ou en sort) : la vue de défilement, la colonne de passage et les bords se posent (ou se retirent).
    private func applyMode(_ on: Bool) {
        colsApplied = on
        applyCardLook(columns: on)
        if on {
            scroll.frame = bounds; scroll.autoresizingMask = [.width, .height]
            addSubview(scroll, positioned: .below, relativeTo: nil)
            edges.frame = bounds; edges.autoresizingMask = [.width, .height]
            addSubview(edges, positioned: .above, relativeTo: scroll)
            scroll.contentView.postsBoundsChangedNotifications = true
            let nc = NotificationCenter.default
            scrollObservers = [
                nc.addObserver(forName: NSView.boundsDidChangeNotification, object: scroll.contentView, queue: .main) { [weak self] _ in self?.scrolled() },
                nc.addObserver(forName: NSScrollView.didEndLiveScrollNotification, object: scroll, queue: .main) { [weak self] _ in self?.snap() },
            ]
            clickMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] e in
                MainActor.assumeIsolated { self?.mouseDownMonitor(e) }
                return e
            }
            fade(scroll)
        } else {
            scrollObservers.forEach { NotificationCenter.default.removeObserver($0) }
            scrollObservers = []
            if let m = clickMonitor { NSEvent.removeMonitor(m); clickMonitor = nil }
            scroll.removeFromSuperview(); edges.removeFromSuperview()
            passShadow.removeFromSuperview()
            columnWidths = []
        }
    }

    /// Un fondu court (0,2 s ; 0,1 s avec « réduire les animations ») quand une vue apparaît.
    private func fade(_ v: NSView) {
        v.alphaValue = 0
        NSAnimationContext.runAnimationGroup { $0.duration = M.reduceMotion ? 0.1 : 0.22; v.animator().alphaValue = 1 }
    }

    /// Un clic dans une colonne la rend active ; le clic passe ensuite normalement à la page.
    @MainActor private func mouseDownMonitor(_ e: NSEvent) {
        guard let w = window, e.window === w, ColumnsCenter.shared.on else { return }
        let p = convert(e.locationInWindow, from: nil)
        guard bounds.contains(p) else { return }
        var hit: UUID?
        if let pv = passView, pv.frame.contains(p) { hit = pv.accountID }
        else {
            let dp = doc.convert(e.locationInWindow, from: nil)
            hit = colViews.first { $0.value.frame.contains(dp) && !$0.value.isHidden }?.key
        }
        if let hit { ColumnsCenter.shared.activate(hit) }
    }

    /// Crée, retire et range les `ColumnView`, y pose les vues web, puis recalcule la mise en page.
    func syncColumns() {
        let c = ColumnsCenter.shared, m = AppModel.shared
        if c.on != colsApplied { applyMode(c.on) }
        guard c.on else {
            for (_, cv) in colViews { cv.detachWeb(); cv.removeFromSuperview() }
            colViews = [:]
            if let p = passView { p.detachWeb(); p.removeFromSuperview(); passView = nil }
            return
        }
        for (id, cv) in colViews where !c.columns.contains(id) { cv.detachWeb(); cv.removeFromSuperview(); colViews[id] = nil }
        var created: [ColumnView] = []
        for id in c.columns where colViews[id] == nil {
            let cv = ColumnView(account: id, passing: false)
            doc.addSubview(cv)
            colViews[id] = cv
            created.append(cv)
            measureWidth(id)
        }
        // la colonne de passage : elle entre par la droite
        if let p = passView, p.accountID != c.passing {
            let old = p
            passView = nil
            if let pid = c.passing { // remplacée par une autre : l'ancienne rend sa vue web tout de suite
                old.detachWeb(); old.removeFromSuperview()
                _ = pid
            } else {
                old.detachWeb()
                let off = NSRect(x: bounds.width, y: old.frame.minY, width: old.frame.width, height: old.frame.height)
                slide(old, to: off) { old.removeFromSuperview() }
                passShadow.removeFromSuperview()
            }
        }
        var newPass = false
        if passView == nil, let pid = c.passing {
            let p = ColumnView(account: pid, passing: true)
            p.frame = NSRect(x: bounds.width, y: 0, width: ColumnsCenter.passingWidth, height: bounds.height)
            addSubview(passShadow, positioned: .above, relativeTo: edges)
            addSubview(p, positioned: .above, relativeTo: passShadow)
            passView = p
            newPass = true
            measureWidth(pid)
        }
        // les vues web des colonnes et du passage (jamais dans la carte : voir `sync`)
        let lent = Glance.shared.lent
        for id in c.visibleIDs {
            guard let cv = columnView(for: id) else { continue }
            if let wv = m.sessions[id]?.webView, !lent.contains(id), wv.superview !== cv { cv.attach(wv) }
            cv.refreshOverlays()
        }
        layoutColumns(animated: true, entering: created)
        if newPass, let p = passView {
            let f = NSRect(x: max(0, bounds.width - ColumnsCenter.passingWidth), y: 0, width: ColumnsCenter.passingWidth, height: bounds.height)
            passShadow.frame = p.frame
            slide(p, to: f, then: nil)
            slide(passShadow, to: f, then: nil)
        }
    }

    private func slide(_ v: NSView, to f: NSRect, then done: (() -> Void)?) {
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = M.reduceMotion ? 0.12 : 0.38
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0, 0, 1)
            v.animator().frame = f
            if M.reduceMotion { v.animator().alphaValue = 1 }
        }, completionHandler: { done?() })
    }

    func relayoutColumns(animated: Bool) { if colsApplied { layoutColumns(animated: animated) } }

    override func layout() {
        super.layout()
        if colsApplied { layoutColumns(animated: false) }
    }

    /// Les cadres des colonnes (`order` : un compte, ou nil pour la place ouverte pendant un glisser).
    private func frames(for order: [UUID?]) -> [NSRect] {
        let c = ColumnsCenter.shared
        let w = ColumnsCenter.widths(mins: order.map { $0.map { c.minimum($0) } ?? ColumnsCenter.minColumn }, total: bounds.width)
        var x: CGFloat = 0
        return w.map { cw in defer { x += cw + ColumnsCenter.gap }; return NSRect(x: x, y: 0, width: cw, height: bounds.height) }
    }

    private func layoutColumns(animated: Bool, entering: [ColumnView] = []) {
        let c = ColumnsCenter.shared
        guard colsApplied, bounds.width > 10 else { return }
        scroll.frame = bounds
        var order: [UUID?] = c.columns
        if let pi = previewIndex {
            order.removeAll { $0 == previewID }
            order.insert(nil, at: min(pi, order.count))
        }
        let fr = frames(for: order)
        let docW = max(bounds.width, fr.last.map { $0.maxX } ?? bounds.width)
        doc.frame = NSRect(x: 0, y: 0, width: docW, height: bounds.height)
        var real: [CGFloat] = []
        let anim = animated
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = anim ? (M.reduceMotion ? 0.12 : 0.38) : 0
            ctx.allowsImplicitAnimation = anim
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0, 0, 1)
            for (i, id) in order.enumerated() {
                guard let id, let cv = colViews[id] else { continue }
                cv.isHidden = false
                if entering.contains(where: { $0 === cv }) { cv.frame = fr[i]; fade(cv) }
                else if anim { cv.animator().frame = fr[i] } else { cv.frame = fr[i] }
            }
        }
        for (id, cv) in colViews where !order.contains(where: { $0 == id }) { cv.isHidden = true }
        for (i, id) in order.enumerated() where id != nil { real.append(fr[i].width) }
        columnWidths = real
        // la colonne de passage : collée au bord droit de la zone, mêmes haut et bas
        if let p = passView {
            let f = NSRect(x: bounds.width - ColumnsCenter.passingWidth, y: 0, width: ColumnsCenter.passingWidth, height: bounds.height)
            let entering = p.frame.minX >= bounds.width - 1 && animated          // son entrée est animée par `syncColumns`
            if !entering { p.frame = f; passShadow.frame = f }
        }
        // le défilement reste dans la zone (la fenêtre a pu changer de taille)
        let maxX = max(0, docW - bounds.width)
        let cur = scroll.contentView.bounds.origin.x
        if cur > maxX { scroll.contentView.scroll(to: NSPoint(x: maxX, y: 0)); scroll.reflectScrolledClipView(scroll.contentView) }
        dropView.state.slot = slotRect(order: order, frames: fr)
        scrolled()
        raiseOverlays()
    }

    /// La place ouverte pendant un glisser, dans le repère de la zone (depuis le haut gauche).
    private func slotRect(order: [UUID?], frames fr: [NSRect]) -> CGRect {
        guard let i = order.firstIndex(where: { $0 == nil }), fr.indices.contains(i) else { return .zero }
        return CGRect(x: fr[i].minX - scroll.contentView.bounds.origin.x, y: 0, width: fr[i].width, height: bounds.height)
    }

    // défilement : bords, vignettes, aimantation

    private func scrolled() {
        let x = scroll.contentView.bounds.origin.x
        let maxX = max(0, doc.frame.width - bounds.width)
        edges.update(canLeft: x > 1, canRight: x < maxX - 1)
        var vis: [UUID: CGFloat] = [:]
        for (id, cv) in colViews where !cv.isHidden {
            let l = max(cv.frame.minX, x), r = min(cv.frame.maxX, x + bounds.width)
            vis[id] = max(0, min(1, (r - l) / max(1, cv.frame.width)))
        }
        ColumnsCenter.shared.setVisibility(vis)
    }

    /// À la fin du mouvement, après l'inertie : l'origine s'anime jusqu'au bord gauche de la colonne la plus proche.
    private func snap() {
        let c = ColumnsCenter.shared
        let lefts = c.columns.compactMap { colViews[$0]?.frame.minX }
        guard !lefts.isEmpty else { return }
        let x = scroll.contentView.bounds.origin.x, maxX = max(0, doc.frame.width - bounds.width)
        let target = min(maxX, lefts.min { abs($0 - x) < abs($1 - x) } ?? x)
        guard abs(target - x) > 0.5 else { return }
        setOrigin(target, animated: true)
    }

    private func setOrigin(_ x: CGFloat, animated: Bool) {
        let clip = scroll.contentView
        if animated {
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = M.reduceMotion ? 0.12 : 0.38
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0, 0, 1)
                clip.animator().setBoundsOrigin(NSPoint(x: x, y: 0))
            }, completionHandler: { [weak self] in self?.scroll.reflectScrolledClipView(clip); self?.scrolled() })
        } else {
            clip.setBoundsOrigin(NSPoint(x: x, y: 0)); scroll.reflectScrolledClipView(clip); scrolled()
        }
    }

    /// Montre une colonne : rien si elle est entièrement visible, sinon son bord gauche au bord de la zone.
    func scrollTo(_ id: UUID, animated: Bool) {
        guard colsApplied, let cv = colViews[id] else { return }
        let x = scroll.contentView.bounds.origin.x, maxX = max(0, doc.frame.width - bounds.width)
        if cv.frame.minX >= x - 0.5, cv.frame.maxX <= x + bounds.width + 0.5 { return }
        setOrigin(min(maxX, max(0, cv.frame.minX)), animated: animated)
    }

    /// › et ‹ : jusqu'à la colonne suivante (ou précédente).
    private func scrollStep(_ dir: Int) {
        let lefts = ColumnsCenter.shared.columns.compactMap { colViews[$0]?.frame.minX }.sorted()
        let x = scroll.contentView.bounds.origin.x, maxX = max(0, doc.frame.width - bounds.width)
        let target = dir > 0 ? (lefts.first { $0 > x + 1 } ?? maxX) : (lefts.last { $0 < x - 1 } ?? 0)
        setOrigin(min(maxX, max(0, target)), animated: true)
    }

    /// Essai `scroll:<dx>` : un défilement, puis l'aimantation.
    func demoScroll(by dx: CGFloat) {
        let x = scroll.contentView.bounds.origin.x, maxX = max(0, doc.frame.width - bounds.width)
        setOrigin(min(maxX, max(0, x - dx)), animated: false)
        snap()
    }

    /// Essais : chaque page visible d'une colonne est remplacée par son image ; `done` reçoit la fonction qui rend les vues web.
    var dropActive: Bool { dropView.isActive }

    func freezeColumns(_ ready: @escaping (_ thaw: @escaping () -> Void) -> Void) {
        var targets = allColumnViews.compactMap { cv -> (NSView, WKWebView)? in
            guard let wv = cv.web, !wv.isHidden, wv.superview === cv else { return nil }
            return (cv, wv)
        }
        // une seule page : la page du compte choisi (sous la zone de dépôt, par exemple)
        if !ColumnsCenter.shared.on, let wv = AppModel.shared.selected?.webView, wv.superview === self, !wv.isHidden { targets.append((self, wv)) }
        var shots: [(NSView, WKWebView, NSImageView)] = []
        let group = DispatchGroup()
        for (cv, wv) in targets {
            group.enter()
            wv.takeSnapshot(with: nil) { img, _ in
                if let img {
                    let iv = NSImageView(frame: wv.frame)
                    iv.image = img; iv.imageScaling = .scaleAxesIndependently
                    shots.append((cv, wv, iv))
                }
                group.leave()
            }
        }
        group.notify(queue: .main) {
            for (cv, wv, iv) in shots { cv.addSubview(iv, positioned: .above, relativeTo: wv); wv.isHidden = true }
            self.window?.displayIfNeeded()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                ready {
                    for (_, wv, iv) in shots { iv.removeFromSuperview(); wv.isHidden = LockCenter.shared.isLocked(self.columnID(of: wv) ?? (AppModel.shared.selectedID ?? UUID())) }
                    self.refreshVisibility()
                }
            }
        }
    }
    private func columnID(of wv: WKWebView) -> UUID? { (wv.superview as? ColumnView)?.accountID }

    // glisser-déposer : la place s'ouvre sous le pointeur

    func syncDrop(dragging id: UUID?) { dropView.sync(dragging: id) }

    func insertionIndex(atX x: CGFloat, excluding id: UUID?) -> Int {
        let c = ColumnsCenter.shared
        let ids = c.columns.filter { $0 != id }
        let docX = x + scroll.contentView.bounds.origin.x
        let fr = frames(for: ids)
        return fr.firstIndex { docX < $0.midX } ?? ids.count
    }

    func dropPreview(index: Int?, id: UUID?) {
        guard previewIndex != index || previewID != id else { return }
        previewIndex = index; previewID = id
        if index != nil {
            dropView.state.mode = .insert
            dropView.state.dropped = id.flatMap { ColumnsCenter.shared.account($0) }
            dropView.state.moving = id.map { ColumnsCenter.shared.columns.contains($0) } ?? false
        } else if ColumnsCenter.shared.on { dropView.state.mode = .none }
        layoutColumns(animated: true)
    }

    // largeur minimale mesurée (même méthode que le coup d'œil)

    /// Après le chargement d'une colonne : si le site déborde du format téléphone, sa largeur minimale est retenue (une mesure par compte et par lancement).
    private func measureWidth(_ id: UUID) {
        guard !measured.contains(id), let s = AppModel.shared.sessions[id], !s.isApp else { return }
        measured.insert(id)
        Task { @MainActor [weak self] in
            for _ in 0..<40 where s.isLoading || s.webView == nil { try? await Task.sleep(for: .milliseconds(250)) }
            try? await Task.sleep(for: .milliseconds(600))
            guard let self, ColumnsCenter.shared.visibleIDs.contains(id), let wv = s.webView else { self?.measured.remove(id); return }
            let r = try? await wv.evaluateJavaScript("[document.documentElement.scrollWidth, document.documentElement.clientWidth]")
            guard let a = r as? [NSNumber], a.count == 2 else { return }
            let sw = CGFloat(truncating: a[0]), cw = CGFloat(truncating: a[1])
            guard sw > cw + 8 else { return }
            ColumnsCenter.shared.setMinWidth(id, sw.rounded(.up))
            Browser.debug("colonne : site large (\(Int(sw)) pt)")
        }
    }

    /// « Recharger » dans une colonne refait la mesure.
    func remeasure(_ id: UUID) {
        measured.remove(id)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in self?.measureWidth(id) }
    }

    // MARK: - synchronisation avec le modèle

    /// `lent` : les comptes dont la vue est prêtée au coup d'œil ; ils ne sont ni retirés ni replacés ici (la vue est dans le panneau).
    /// En côte à côte, les comptes en colonne ou en passage sont dans leur `ColumnView` : on n'y touche pas non plus.
    func sync(_ items: [(UUID, WKWebView)], selected: UUID?, lent: Set<UUID> = []) {
        let live = Set(items.map { ObjectIdentifier($0.1) })
        for sub in subviews where sub is WKWebView && !live.contains(ObjectIdentifier(sub)) { sub.removeFromSuperview() }
        syncColumns()
        let cols = ColumnsCenter.shared
        let held = lent.union(cols.visibleIDs)
        let locked = LockCenter.shared.lockedIDs
        for (id, wv) in items where !held.contains(id) {
            if wv.superview !== self { wv.frame = bounds; wv.autoresizingMask = [.width, .height]; addSubview(wv, positioned: .below, relativeTo: nil) }
            wv.isHidden = (id != selected) || locked.contains(id)          // la vue d'un compte fermé reste chargée, mais cachée
        }
        if let selected, selected != lastSelected, items.contains(where: { $0.0 == selected }) {
            lastSelected = selected
            DispatchQueue.main.async { [weak self] in self?.refocus() }
        }
        raiseOverlays()
    }

    /// Recalcule tout de suite, sans attendre SwiftUI, ce qui se voit : les vues web, les plaques de verrou, le rideau.
    func refreshVisibility() {
        let m = AppModel.shared, lock = LockCenter.shared
        let glance = Glance.shared
        for (id, s) in m.sessions {
            guard let wv = s.webView, !glance.lent.contains(id) else { continue }
            if wv.superview is ColumnView { wv.isHidden = lock.isLocked(id); continue }
            guard wv.superview === self else { continue }
            wv.isHidden = (id != m.selectedID) || lock.isLocked(id)
        }
        for cv in allColumnViews { cv.refreshOverlays() }
        let single = !ColumnsCenter.shared.on
        let a = setPlate(single ? m.selectedID.flatMap { lock.isLocked($0) && !glance.lent.contains($0) ? $0 : nil } : nil)
        let b = setCurtain(CurtainCenter.shared.drawn)
        if curtainOn, single, curtainFor != m.selectedID { startCurtain() }
        raiseOverlays()
        if a || b { refocus() }          // le premier répondant ne bouge que si la plaque ou le rideau apparaît ou disparaît
    }

    @discardableResult
    private func setPlate(_ id: UUID?) -> Bool {
        guard id != plateID || (id != nil && plateView == nil) else { return false }
        plateID = id
        guard let id else { plateView?.isHidden = true; return true }
        let p: LockCoverHost
        if let e = plateView { p = e; p.rootView = LockPlate(accountID: id) }
        else {
            p = LockCoverHost(rootView: LockPlate(accountID: id))
            p.frame = bounds; p.autoresizingMask = [.width, .height]
            addSubview(p)
            plateView = p
        }
        p.isHidden = false
        return true
    }

    /// Le rideau se tire : la page est couverte tout de suite (fond plein, voile, carte), puis l'image floutée arrive sous le voile. Une page fermée par le
    /// verrou n'est jamais prise en image : la plaque reste dessous, floutée par SwiftUI. Le rideau levé, la vue web reprend le premier répondant.
    @discardableResult
    private func setCurtain(_ on: Bool) -> Bool {
        guard on != curtainOn else { return false }
        curtainOn = on
        guard on else { curtainView.dismiss(); curtainFor = nil; return true }
        startCurtain()
        return true
    }

    private func startCurtain() {
        if ColumnsCenter.shared.on { startColumnsCurtain(); return }
        let m = AppModel.shared
        let id = m.selectedID
        curtainFor = id
        let wv = id.flatMap { m.sessions[$0]?.webView }
        let pageVisible = wv != nil && wv?.superview === self && wv?.isHidden == false && plateID == nil
        if curtainView.superview !== self { curtainView.frame = bounds; curtainView.autoresizingMask = [.width, .height]; addSubview(curtainView) }
        curtainView.show(solid: plateID == nil)
        raiseOverlays()
        if pageVisible, let wv {
            let cfg = WKSnapshotConfiguration()
            cfg.snapshotWidth = NSNumber(value: Double(max(100, bounds.width / 2)))           // réduite, puis floutée avec un rayon de 30
            wv.takeSnapshot(with: cfg) { [weak self] img, _ in
                guard let self, self.curtainOn, self.curtainFor == id else { return }
                self.curtainView.present(blurred: img.flatMap { FeedVeilView.blur($0, radius: 30) })
            }
        }
    }

    /// Une seule carte pour toute la zone : l'image floutée assemble les captures des colonnes visibles et ouvertes, chacune à sa place. Un compte
    /// fermé n'est jamais capturé : son rectangle reste uni.
    private func startColumnsCurtain() {
        curtainFor = nil
        if curtainView.superview !== self { curtainView.frame = bounds; curtainView.autoresizingMask = [.width, .height]; addSubview(curtainView) }
        curtainView.show(solid: true)
        raiseOverlays()
        let lock = LockCenter.shared, lent = Glance.shared.lent
        let size = bounds.size
        var parts: [(NSRect, NSImage?, NSImage?)] = []        // cadre de la colonne, image de la page, image de l'en-tête
        let group = DispatchGroup()
        for cv in allColumnViews where !cv.isHidden {
            let frame = cv.convert(cv.bounds, to: self)
            let index = parts.count
            parts.append((frame, nil, nil))
            if lock.isLocked(cv.accountID) || lent.contains(cv.accountID) { continue }
            parts[index].2 = cv.headerImage()
            guard let wv = cv.web, !wv.isHidden else { continue }
            group.enter()
            let cfg = WKSnapshotConfiguration()
            cfg.snapshotWidth = NSNumber(value: Double(max(100, cv.bounds.width / 2)))
            wv.takeSnapshot(with: cfg) { img, _ in parts[index].1 = img; group.leave() }
        }
        group.notify(queue: .main) { [weak self] in
            guard let self, self.curtainOn else { return }
            let composed = NSImage(size: size, flipped: false) { rect in
                Theme.chatNS.setFill(); rect.fill()
                for (f, page, head) in parts {
                    Theme.winNS.setFill()
                    NSBezierPath(roundedRect: f, xRadius: M.cardRadius, yRadius: M.cardRadius).fill()
                    if let page { page.draw(in: NSRect(x: f.minX, y: f.minY, width: f.width, height: max(0, f.height - ColumnsCenter.headerHeight))) }
                    if let head { head.draw(in: NSRect(x: f.minX, y: f.maxY - ColumnsCenter.headerHeight, width: f.width, height: ColumnsCenter.headerHeight)) }
                }
                return true
            }
            self.curtainView.present(blurred: FeedVeilView.blur(composed, radius: 30))
        }
    }

    /// Le premier répondant : le rideau, sinon la plaque d'un compte fermé (en colonnes, celle de la colonne active), sinon la vue web du compte
    /// choisi (si la fenêtre est la fenêtre clé).
    func refocus() {
        guard let w = window else { return }
        if curtainOn { if w.firstResponder !== curtainView { w.makeFirstResponder(curtainView) }; return }
        let id = AppModel.shared.selectedID
        if ColumnsCenter.shared.on {
            if let id, let plate = columnView(for: id)?.plate, !plate.isHidden { if w.firstResponder !== plate { w.makeFirstResponder(plate) }; return }
        } else if let p = plateView, plateID != nil, !p.isHidden { if w.firstResponder !== p { w.makeFirstResponder(p) }; return }
        guard w.isKeyWindow || w.firstResponder === curtainView || w.firstResponder === plateView || w.firstResponder is LockCoverHost,
              let id, !Glance.shared.lent.contains(id),
              let wv = AppModel.shared.sessions[id]?.webView, wv.superview === self || wv.superview is ColumnView, !wv.isHidden else { return }
        if w.firstResponder !== wv { w.makeFirstResponder(wv) }
    }

    /// Le coup d'œil rend la vue web d'un compte : elle revient dans sa colonne (ou son passage), sinon dans la carte, à la taille de son cadre ;
    /// le clavier ne lui revient que si la fenêtre principale est clé.
    func home(_ id: UUID, _ wv: WKWebView) {
        let selected = AppModel.shared.selectedID
        if ColumnsCenter.shared.on, let cv = columnView(for: id) {
            cv.attach(wv)
            cv.refreshOverlays()
            raiseOverlays()
            if id == selected, let w = window, w.isKeyWindow { refocus() }
        } else {
            restore(id, wv, selected: selected)
        }
    }

    private func restore(_ id: UUID, _ wv: WKWebView, selected: UUID?) {
        wv.removeFromSuperview()
        wv.frame = bounds
        wv.autoresizingMask = [.width, .height]
        wv.isHidden = (id != selected) || LockCenter.shared.isLocked(id)
        addSubview(wv, positioned: .below, relativeTo: nil)
        raiseOverlays()
        if id == selected, let w = window, w.isKeyWindow { refocus() }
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

// MARK: - L1 · la carte « Aujourd'hui » (Par moments) : ce que le calme a épargné aujourd'hui, sur une frise de 7 h à 21 h

struct CalmTodayCard: View {
    @ObservedObject private var store = PeopleStore.shared

    var body: some View {
        let log = store.todayLog
        let held = log.filter { $0.kind == .held }.count
        let close = log.filter { $0.kind == .close }.count
        let digests = log.filter { $0.kind == .digest }.count
        let next = Calm.nextMoment(after: PeopleClock.now).flatMap { PeopleClock.calendar.isDate($0, inSameDayAs: PeopleClock.now) ? $0 : nil }
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(L.t("calm.today")).font(.system(size: 13, weight: .semibold))
                Spacer(minLength: 0)
                Text(held == 1 ? L.t("calm.today.instead.1") : L.t("calm.today.instead.n", held)).font(.system(size: 11.5)).foregroundStyle(Theme.text2)
            }
            .frame(minHeight: 18)
            Text(L.t("calm.today.sub", digests == 1 ? L.t("calm.today.digests.1") : L.t("calm.today.digests.n", digests),
                     close == 1 ? L.t("calm.today.close.1") : L.t("calm.today.close.n", close)))
                .font(.system(size: 12)).foregroundStyle(Theme.text2).frame(minHeight: 17, alignment: .leading).padding(.top, 2).padding(.bottom, 10)
            CalmTimeline(log: log, next: next)
            HStack(spacing: 16) {
                legend(AnyView(Circle().fill(Theme.text3).frame(width: 6, height: 6)), L.t("calm.legend.held"))
                legend(AnyView(Circle().fill(Theme.orange).frame(width: 9, height: 9)), L.t("calm.legend.close"))
                legend(AnyView(Capsule().fill(Color.accentColor).frame(width: 16, height: 9)), L.t("calm.legend.digest"))
            }
            .frame(minHeight: 16).padding(.top, 10)
        }
        .padding(.init(top: 14, leading: 16, bottom: 13, trailing: 16))
        .frame(width: 440, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.fill))
        .accessibilityElement(children: .combine)
    }

    private func legend(_ mark: AnyView, _ text: String) -> some View {
        HStack(spacing: 6) { mark; Text(text).font(.system(size: 11.5)).foregroundStyle(Theme.text2).lineLimit(1) }
    }
}

/// La frise : un trait, les messages mis de côté (points de 6), les proches (points orange de 12), les résumés livrés (pastilles « 9 h »),
/// et le prochain (pastille cerclée).
struct CalmTimeline: View {
    let log: [CalmLogEntry]
    let next: Date?
    private let width: CGFloat = 408

    private func x(_ d: Date) -> CGFloat {
        let c = PeopleClock.calendar.dateComponents([.hour, .minute], from: d)
        let m = CGFloat((c.hour ?? 0) * 60 + (c.minute ?? 0))
        return min(max((m - 420) / 840 * width, 0), width)       // de 7 h à 21 h
    }

    private func pill(_ d: Date, next: Bool) -> some View {
        let label = PeopleFormat.hourLabel(d)
        let w = CGFloat(label.count) * 6.4 + 18
        return Text(label).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(next ? Color.accentColor : .white)
            .padding(.horizontal, 9).frame(height: 22)
            .background(Capsule().fill(next ? Theme.fillSolid : Color.accentColor))
            .overlay { if next { Capsule().strokeBorder(Color.accentColor, lineWidth: 1.5) } }
            .background(Capsule().fill(Theme.fillSolid).padding(-3))
            .position(x: min(max(x(d), w / 2 + 3), width - w / 2 - 3), y: 15)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(Theme.sep).frame(width: width, height: 1.5).position(x: width / 2, y: 15)
            ForEach(Array(log.filter { $0.kind == .held }.enumerated()), id: \.offset) { _, e in
                Circle().fill(Theme.text3).frame(width: 6, height: 6).position(x: x(e.date), y: 15)
            }
            ForEach(Array(log.filter { $0.kind == .close }.enumerated()), id: \.offset) { _, e in
                Circle().fill(Theme.orange).frame(width: 12, height: 12).background(Circle().fill(Theme.chat).padding(-3)).position(x: x(e.date), y: 15)
            }
            ForEach(Array(log.filter { $0.kind == .digest }.enumerated()), id: \.offset) { _, e in pill(e.date, next: false) }
            if let next { pill(next, next: true) }
        }
        .frame(width: width, height: 30)
    }
}

// MARK: - L3 · le résumé

struct DigestView: View {
    @ObservedObject var model: AppModel
    let digest: Digest
    @ObservedObject private var store = PeopleStore.shared
    @ObservedObject private var bubbles = FeedBubbles.shared
    @State private var hover: UUID? = DemoMode.calmState == "digest" ? PeopleStore.shared.liveEntries.first?.id : nil

    var body: some View {
        let entries = store.liveEntries
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                Text(digest.title).font(.system(size: 24, weight: .bold)).tracking(-0.48)
                Text(L.t("calm.head", Calm.msgs(entries.reduce(0) { $0 + $1.count }), Calm.ppl(entries.count), PeopleFormat.clock(digest.deliveredAt)))
                    .font(.system(size: 13.5)).foregroundStyle(Theme.text2).padding(.top, 6)
                VStack(spacing: 0) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                        if i > 0 { Rectangle().fill(Theme.sep).frame(height: 0.5).padding(.leading, 62) }
                        DigestEntryRow(entry: e, hover: hover == e.id || isLaterOpen(e), onHover: { inside in
                            if inside { hover = e.id } else if hover == e.id { hover = nil }
                        })
                    }
                }
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.fill))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.top, 19.5)
                HStack(spacing: 7) {
                    Image(systemName: "lock").font(.system(size: 13)).foregroundStyle(Theme.text3)
                    Text(L.t(entries.contains { $0.ai } ? "calm.footer.ai" : "calm.footer.plain")).font(.system(size: 12)).foregroundStyle(Theme.text3).lineLimit(2)
                    Spacer(minLength: 12)
                    Button(L.t("calm.tidy")) { store.tidyAll() }.buttonStyle(CapsuleButtonStyle(height: 30, hPad: 18))
                }
                .padding(.top, 12)
            }
            .frame(width: 600).padding(.top, 34).padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func isLaterOpen(_ e: DigestEntry) -> Bool {
        if let pid = e.personID, case .later(let i)? = bubbles.kind { return i == pid }
        return false
    }
}

struct DigestEntryRow: View {
    let entry: DigestEntry
    let hover: Bool
    let onHover: (Bool) -> Void
    @ObservedObject private var store = PeopleStore.shared
    @ObservedObject private var lock = LockCenter.shared

    private var person: Person? { entry.personID.flatMap { store.person($0) } }
    private var account: Account? { entry.accountID.flatMap { id in AppModel.shared.accounts.first { $0.id == id } } }
    /// Le compte d'une personne dont les noms sont masqués : sa tuile et son nom remplacent le visage et le nom.
    private var hiddenAccount: Account? {
        guard let p = person, lock.fullyHidden(p), let id = p.latest?.accountID else { return nil }
        return AppModel.shared.accounts.first { $0.id == id }
    }
    /// Tant que le compte est fermé, l'aperçu devient « Message verrouillé ».
    private var locked: Bool { person.map { lock.previewLocked($0) } ?? entry.accountID.map { lock.isLocked($0) } ?? false }

    private func capsule(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).font(.system(size: 12, weight: .medium))
            Text(title).font(.system(size: 12.5, weight: .medium)).lineLimit(1).fixedSize()
        }
        .padding(.horizontal, 12).frame(height: 26).fixedSize()
        .background(Capsule().fill(Theme.fill))
        .contentShape(Capsule())
        .onTapGesture(perform: action)
        .accessibilityAddTraits(.isButton)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if let h = hiddenAccount { ServiceTile(account: h, icon: AppModel.shared.sessions[h.id]?.icon, size: 36).glyph(0.46) }
            else if let person { PersonAvatar(person: person, size: 36, badge: 15) }
            else if let account { ServiceTile(account: account, icon: AppModel.shared.sessions[account.id]?.icon, size: 36).glyph(0.46) }
            // la ligne du nom porte l'heure (ou « Plus tard » et « Fait » au survol) ; la phrase dessous prend toute la largeur
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(hiddenAccount.map { lock.name($0.id) } ?? person?.displayName ?? account?.displayName ?? "").font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    if person?.close == true { Image(systemName: "star").font(.system(size: 11)).foregroundStyle(Theme.text2) }
                    if person?.muted == true { Image(systemName: "bell.slash").font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.text3) }
                    Text("· " + (person == nil ? (entry.count == 1 ? L.t("calm.notifs.1") : L.t("calm.notifs.n", entry.count)) : Calm.msgs(entry.count)))
                        .font(.system(size: 12)).foregroundStyle(Theme.text3).lineLimit(1)
                    Spacer(minLength: 8)
                    if !hover { Text(PeopleFormat.stamp(entry.last)).font(.system(size: 11).monospacedDigit()).foregroundStyle(Theme.text3).lineLimit(1) }
                }
                .frame(height: 18)
                Group {
                    if locked {
                        HStack(spacing: 5) { Image(systemName: "lock").font(.system(size: 11)).foregroundStyle(Theme.text3); Text(L.t("lock.msg")) }
                    } else {
                        Text(entry.text.isEmpty ? Calm.msgs(entry.count) : entry.text)
                    }
                }
                .font(.system(size: 12.5)).foregroundStyle(Theme.text2).lineSpacing(3).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    .padding(.trailing, 125)          // la place des deux capsules du survol : la phrase ne saute pas quand elles apparaissent
            }
            .overlay(alignment: .topTrailing) {
                if hover {
                    HStack(spacing: 6) {
                        if let person {
                            capsule("clock", L.t("people.later")) { FeedBubbles.shared.show(.later(person.id)) }.reportFrame(.later)
                            capsule("checkmark", L.t("people.done")) { store.done(person.id) }
                        } else {
                            capsule("checkmark", L.t("people.done")) { store.dismissEntry(entry.id) }
                        }
                    }
                    .offset(y: -1)
                }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(hover ? Theme.fill2 : Color.clear)
        .contentShape(Rectangle())
        .onHover(perform: onHover)
        .onTapGesture {
            if let person { store.open(person.id) }
            else if let account { AppModel.shared.select(account.id, launch: true); store.dismissEntry(entry.id) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
