// SOCiALS — panneau de verre flottant (300 px) et son mode icônes seules (64 px) : refonte, étape 1 (C1, C2, C3).
import SwiftUI

struct SidebarView: View {
    @ObservedObject var model: AppModel

    /// Masqué, le panneau glisse vers la gauche (un décalage, plus une largeur) ; avec « réduire les animations », il s'efface en fondu.
    var body: some View {
        let w = model.isRail ? M.rail : M.panel
        let hidden = model.sidebarHidden
        ZStack(alignment: .topLeading) {
            DragRegion().frame(height: M.topRow)
            Group {
                if model.isRail { (model.sidebarView == .people && !model.accounts.isEmpty ? AnyView(PeopleRail(model: model)) : AnyView(RailContent(model: model))).transition(.opacity) }
                else { ExpandedContent(model: model).transition(.opacity) }
            }
        }
        .frame(width: w).frame(maxHeight: .infinity)
        .glass(radius: M.panelRadius)
        .padding(.leading, M.gap).padding(.vertical, M.gap)
        .offset(x: hidden && !M.reduceMotion ? -(w + 2 * M.gap) : 0)
        .opacity(hidden && M.reduceMotion ? 0 : 1)
        .allowsHitTesting(!hidden)
        .accessibilityHidden(hidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Panneau complet

struct ExpandedContent: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var curtain = CurtainCenter.shared
    @State private var query = ""

    private var filtered: [AccountSection] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return model.sections }
        return model.sections.compactMap { sec in
            let l = sec.accounts.filter { $0.displayName.lowercased().contains(q) || $0.label.lowercased().contains(q) }
            return l.isEmpty ? nil : AccountSection(category: sec.category, accounts: l)
        }
    }

    var body: some View {
        // la rangée du haut vient APRÈS la liste dans la pile : la liste (vue AppKit) peut s'étendre jusqu'au haut de la fenêtre,
        // et le bouton, lui aussi une vue AppKit, doit être au-dessus pour recevoir le clic
        ZStack(alignment: .top) {
            sidebarBody
            HStack {
                Spacer()
                IconButton(symbol: "sidebar.left", size: 30, help: L.t("side.collapse"), appKit: true) { model.toggleSidebar() }
            }
            .padding(.trailing, 10).frame(height: M.topRow)
        }
    }

    private var search: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(Theme.text3)
            TextField(L.t(model.sidebarView == .people ? "people.search" : "side.search"), text: $query).textFieldStyle(.plain).font(.system(size: 12.5))
        }
        .padding(.horizontal, 12).frame(height: 30)
        .background(Capsule().fill(Theme.fill))
        .padding(.horizontal, 10)
    }

    /// Le segment Personnes | Services (marges 10 en haut, 4 en bas).
    private var viewSwitch: some View {
        CapsuleSegmented(options: [(PeopleView.people, L.t("people.people")), (PeopleView.services, L.t("set.tab.services"))],
                         selection: Binding(get: { model.sidebarView }, set: { query = ""; model.switchView($0) }), width: M.panel - 20)
            .padding(.horizontal, 10).padding(.top, 10).padding(.bottom, 4)
    }

    private var placeholder: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach([0.55, 0.4], id: \.self) { o in
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 36 * 0.27, style: .continuous).fill(Theme.fill2).frame(width: 36, height: 36)
                    VStack(alignment: .leading, spacing: 6) {
                        Capsule().fill(Theme.fill2).frame(width: o > 0.5 ? 82 : 66, height: 9)
                        Capsule().fill(Theme.fill).frame(width: o > 0.5 ? 118 : 104, height: 8)
                    }
                    Spacer(minLength: 0)
                }
                .opacity(o)
            }
            Text(L.t("side.empty")).font(.system(size: 12)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.init(top: 16, leading: 14, bottom: 16, trailing: 14))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.sep, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
        .padding(.horizontal, 14).padding(.top, 12)
    }

    private var servicesList: some View {
        let list = filtered
        return ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(list) { section in
                    Text(L.t(section.category.titleKey))
                        .font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.text2)
                        .padding(.init(top: 12, leading: 10, bottom: 5, trailing: 10))
                    ForEach(section.accounts) { a in
                        if let s = model.sessions[a.id] { SidebarRow(model: model, session: s, account: a) }
                    }
                }
                if list.isEmpty {
                    Text(L.t("quick.none")).font(.system(size: 12)).foregroundStyle(Theme.text2).frame(maxWidth: .infinity, minHeight: 60)
                }
            }
            .padding(.horizontal, 10).padding(.top, 6)
        }
    }

    private var sidebarBody: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: M.topRow)
            if model.accounts.isEmpty {
                placeholder
                Spacer(minLength: 0)
            } else {
                search
                VStack(spacing: 0) {
                    viewSwitch
                    // sous le rideau : la liste passe en squelette (titres, recherche et sélecteur restent lisibles) et ne reçoit plus de clic
                    Group { if model.sidebarView == .people { PeopleList(model: model, query: query) } else { servicesList } }
                        .redacted(reason: curtain.drawn ? .placeholder : [])
                        .allowsHitTesting(!curtain.drawn)
                        .accessibilityHidden(curtain.drawn)
                }
                .reportFrame(.peopleList)          // la visite guidée y découpe son projecteur (segment Personnes | Services et liste)
            }
            if model.sidebarView == .people && !model.accounts.isEmpty {
                PeopleServicesStrip(model: model)
            } else {
                FeedCard(model: model)
                HStack(spacing: 8) {
                    Button { withAnimation(.spring(response: 0.35, dampingFraction: 1)) { model.showAdd = true } } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "plus").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Color.accentColor)
                            Text(L.t("side.add")).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12).frame(height: 34).background(Capsule().fill(Theme.fill)).contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    IconButton(symbol: "slider.horizontal.3", glyph: AnyView(SlidersGlyph()), size: 30, help: L.t("side.settings")) { AppDelegate.shared?.showSettings() }
                }
                .padding(.horizontal, 10).padding(.top, 8).padding(.bottom, 10)
            }
        }
    }
}

// MARK: - Vue Personnes (G1, G6, G7)

/// Vous attendent (avec leur nombre), Plus tard, Récemment : seules les sections non vides après la première.
struct PeopleList: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var store = PeopleStore.shared
    @ObservedObject private var lock = LockCenter.shared
    let query: String

    /// Une personne, ou (noms masqués) la ligne d'un compte fermé : un clic choisit le compte, donc sa plaque.
    @ViewBuilder private func item(_ it: ListItem) -> some View {
        switch it {
        case .person(let p): PersonRow(model: model, person: p, big: true)
        case .locked(let g):
            LockedAccountRowView(group: g, picked: model.selectedID == g.accountID && model.currentPersonID == nil) { model.select(g.accountID, launch: true) }
        }
    }

    private func header(_ key: String, top: CGFloat, count: Int? = nil) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(L.t(key)).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.text2)
            Spacer(minLength: 0)
            if let count { Text("\(count)").font(.system(size: 11, weight: .semibold).monospacedDigit()).foregroundStyle(Theme.text3) }
        }
        .padding(.init(top: top, leading: 10, bottom: 6, trailing: 10))
        .unredacted()          // sous le rideau, les titres de section et leurs nombres restent lisibles
    }

    private func headerText(_ title: String, top: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.text2).lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.init(top: top, leading: 10, bottom: 6, trailing: 10))
        .unredacted()
    }

    /// La ligne de 44 px d'une liste vide : « Personne pour l'instant » (aucune personne connue) ou « Personne ne vous attend ».
    private func emptyRow(none: Bool) -> some View {
        HStack(spacing: 10) {
            Circle().fill(none ? Theme.fill : Theme.green.opacity(0.16)).frame(width: 28, height: 28)
                .overlay {
                    if none { Image(systemName: "person.2").font(.system(size: 13)).foregroundStyle(Theme.text3) }
                    else { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.green) }
                }
            Text(L.t(none ? "people.none" : "people.calm")).font(.system(size: 13)).foregroundStyle(Theme.text2).lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10).frame(height: 44)
    }

    var body: some View {
        let q = query.trimmingCharacters(in: .whitespaces)
        let waiting = store.waiting.filter { store.matches($0, q) }
        // les noms masqués quittent aussi « Plus tard », « Récemment » et la recherche tant que leur compte est fermé
        let later = lock.visible(store.later.filter { store.matches($0, q) })
        let recent = lock.visible(store.recent.filter { store.matches($0, q) })
        let muted = lock.visible(store.muted.filter { store.matches($0, q) })
        let searching = !q.isEmpty
        // le calme : le résumé livré, puis ce qui attend le prochain ; en recherche, leurs personnes restent trouvables une à une
        let live = store.liveDigest
        let next = store.nextSummary
        let heldFound = searching ? lock.visible(store.held.filter { store.matches($0, q) }) : []
        let digestFound = searching ? lock.visible(store.people.filter { $0.state == .digest && store.matches($0, q) }) : []
        let any = !waiting.isEmpty || !later.isEmpty || !recent.isEmpty || !muted.isEmpty || !heldFound.isEmpty || !digestFound.isEmpty
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                if searching && !any {
                    Text(L.t("quick.none")).font(.system(size: 12)).foregroundStyle(Theme.text2).frame(maxWidth: .infinity, minHeight: 60)
                } else {
                    if !searching || !waiting.isEmpty {
                        header("people.waiting", top: 12, count: waiting.isEmpty ? nil : waiting.count)
                        if waiting.isEmpty { emptyRow(none: store.visible.isEmpty) }
                        ForEach(searching ? lock.visible(waiting).map(ListItem.person) : lock.grouped(waiting)) { item($0) }
                    }
                    if !searching, let live {
                        headerText(live.title, top: 16)
                        DigestSummaryRow(items: store.stackItems(store.liveEntries), people: store.liveEntries.count,
                                         subtitle: L.t("calm.sub.done", Calm.msgs(store.liveEntries.reduce(0) { $0 + $1.count }), PeopleFormat.hourLabel(live.deliveredAt)),
                                         selected: model.selectedDigestID == live.id) { model.openDigest(live.id) }
                    }
                    if !searching, next.people > 0 {
                        header("calm.next", top: 16)
                        let at = Calm.nextMoment(after: PeopleClock.now).map(PeopleFormat.hourLabel) ?? ""
                        DigestSummaryRow(items: store.stackItems(nil), people: next.people, subtitle: L.t("calm.sub.next", Calm.msgs(next.messages), at), selected: false) { store.deliverNow() }
                    }
                    if !digestFound.isEmpty, let live {
                        headerText(live.title, top: 16)
                        ForEach(digestFound) { PersonRow(model: model, person: $0, big: false) }
                    }
                    if !heldFound.isEmpty {
                        header("calm.next", top: 16)
                        ForEach(heldFound) { PersonRow(model: model, person: $0, big: false) }
                    }
                    if !later.isEmpty {
                        header("people.later", top: 16)
                        ForEach(later) { PersonRow(model: model, person: $0, big: false) }
                    }
                    if !muted.isEmpty {
                        header("calm.muted", top: 16)
                        ForEach(muted) { PersonRow(model: model, person: $0, big: false) }
                    }
                    if !recent.isEmpty {
                        header("people.recent", top: 16)
                        ForEach(recent) { PersonRow(model: model, person: $0, big: false) }
                    }
                }
            }
            .padding(.horizontal, 10)
        }
    }
}

/// Pile d'avatars de 24 (contour `ring`, décalage −7) : jusqu'à trois personnes, ou la tuile d'un compte.
struct AvatarStack: View {
    let items: [StackItem]
    var size: CGFloat = 24
    var body: some View {
        HStack(spacing: -7 * size / 24) {
            ForEach(Array(items.prefix(3).enumerated()), id: \.offset) { _, it in
                Group {
                    switch it {
                    case .person(let p): PersonAvatar(person: p, size: size)
                    case .account(let a): ServiceTile(account: a, icon: AppModel.shared.sessions[a.id]?.icon, size: size).glyph(0.46)
                    }
                }
                .background(Circle().fill(Theme.ring).padding(-2))
            }
        }
    }
}

/// Ligne de résumé de 48 px (L1, L3) : pile d'avatars, « %d personnes », sous-titre, chevron. Sans aperçu.
struct DigestSummaryRow: View {
    let items: [StackItem]
    let people: Int
    let subtitle: String
    let selected: Bool
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        HStack(spacing: 10) {
            AvatarStack(items: items)
            VStack(alignment: .leading, spacing: 0) {
                Text(Calm.ppl(people)).font(.system(size: 12.5, weight: .semibold)).lineLimit(1)
                Text(subtitle).font(.system(size: 11.5)).foregroundStyle(Theme.text2).lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.text3)
        }
        .padding(.horizontal, 10).frame(height: 48)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(selected ? Theme.fill2 : hover ? Theme.fill : .clear))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture(perform: action)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Calm.ppl(people) + ", " + subtitle)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Une personne : ligne de 54 px (Vous attendent) ou de 42 px (Plus tard, Récemment). Un clic l'ouvre ; clic droit : son menu (G4).
struct PersonRow: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var lock = LockCenter.shared
    @Environment(\.redactionReasons) private var redaction
    let person: Person
    let big: Bool
    /// Le coup d'œil : la personne affichée dans son panneau, et le clic qui la choisit (sans toucher à la fenêtre principale).
    var pickedID: UUID? = nil
    var onPick: ((Person) -> Void)? = nil
    @State private var hover = false

    private var selected: Bool { !veiled && (onPick != nil ? pickedID == person.id : model.currentPersonID == person.id) }

    private var timeText: String {
        person.state == .later ? PeopleFormat.cap(PeopleFormat.when(person.shownDate)) : PeopleFormat.stamp(person.state == .held || person.state == .digest ? person.lastDate : person.shownDate)
    }

    /// Le nom, suivi d'une étoile de 11 (contour, `text2`) quand la personne est un proche.
    private func name(_ weight: Font.Weight) -> some View {
        HStack(spacing: 5) {
            Text(person.displayName).font(.system(size: 13, weight: weight)).lineLimit(1)
            if person.close { Image(systemName: "star").font(.system(size: 11)).foregroundStyle(Theme.text2) }
        }
    }

    private var veiled: Bool { redaction.contains(.placeholder) }
    /// Le compte du dernier message est fermé : « Message verrouillé », précédé d'un cadenas de 11.
    private var locked: Bool { lock.previewLocked(person) }

    @ViewBuilder private var preview: some View {
        let text = lock.previewText(person)
        if person.reminder {
            HStack(spacing: 4) {
                Image(systemName: "clock").font(.system(size: 11)).foregroundStyle(Color.accentColor)
                (Text(L.t("people.reminder")).foregroundColor(Color.accentColor) + Text(text.isEmpty ? "" : " · \(text)").foregroundColor(Theme.text2))
                    .font(.system(size: 12)).lineLimit(1)
            }
        } else if locked, !veiled {
            LockedPreview()
        } else {
            Text(text).font(.system(size: 12)).foregroundStyle(Theme.text2).lineLimit(1)
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            PersonAvatar(person: person, size: big ? 36 : 28, badge: big ? 15 : 13).opacity(person.muted && !big ? 0.75 : 1)
            if big {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        name(.semibold)
                        Spacer(minLength: 0)
                        if !veiled { Text(timeText).font(.system(size: 11).monospacedDigit()).foregroundStyle(Theme.text3).lineLimit(1) }
                    }
                    HStack(spacing: 6) {
                        preview
                        Spacer(minLength: 0)
                        if person.count > 0, !veiled { CountBadge(count: person.count) }
                    }
                }
            } else {
                name(.regular)
                Spacer(minLength: 0)
                if veiled {
                    EmptyView()
                } else if person.muted {
                    Image(systemName: "bell.slash").font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.text3)
                } else {
                    HStack(spacing: 4) {
                        if person.state == .later { Image(systemName: "clock").font(.system(size: 12)) }
                        Text(timeText).font(.system(size: 11).monospacedDigit()).lineLimit(1)
                    }
                    .foregroundStyle(Theme.text3)
                }
            }
        }
        .padding(.horizontal, 10).frame(height: big ? 54 : 42)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(selected ? Theme.fill2 : hover ? Theme.fill : .clear))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture { if let onPick { onPick(person) } else { PeopleStore.shared.open(person.id) } }
        .contextMenu { if onPick == nil { PersonMenu(person: person) } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(person.displayName + ", " + lock.previewText(person) + (person.count > 0 ? ", \(L.unreadLine(person.count))" : ""))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Menu contextuel d'une personne (G4) : ouvrir dans chaque service, plus tard, fait, renommer, regrouper, séparer, retirer, masquer.
struct PersonMenu: View {
    let person: Person

    private func accountName(_ id: UUID) -> String? {
        AppModel.shared.accounts.first { $0.id == id }.map { $0.displayName + ($0.label.isEmpty ? "" : " · \($0.label)") }
    }

    var body: some View {
        let store = PeopleStore.shared
        ForEach(person.accountIDs, id: \.self) { id in
            if let n = accountName(id) { Button(L.t("people.menu.open", n)) { Presence.shared.showMain(); store.open(person.id, account: id) } }
        }
        Divider()
        Menu(L.t("people.later")) {
            ForEach(LaterChoices.all()) { c in
                Button("\(L.t(c.titleKey))  ·  \(PeopleFormat.when(c.date))") { store.later(person.id, until: c.date) }
            }
            Divider()
            Button(L.t("people.later.pick")) {
                store.open(person.id, suggest: false)
                FeedBubbles.shared.laterCalendar = true
                FeedBubbles.shared.show(.later(person.id))
            }
        }
        Button(L.t("people.menu.done")) { store.done(person.id) }.disabled(person.state == .recent)
        Divider()
        Toggle(L.t("calm.menu.close"), isOn: Binding(get: { store.person(person.id)?.close ?? person.close }, set: { store.setClose(person.id, $0) }))
        Toggle(L.t("calm.menu.mute"), isOn: Binding(get: { store.person(person.id)?.muted ?? person.muted }, set: { store.setMuted(person.id, $0) }))
        Divider()
        Button(L.t("ctx.rename")) {
            if let name = Dialogs.renamePerson(current: person.displayName) { store.rename(person.id, to: name) }
        }
        Button(L.t("people.menu.merge")) {
            let others = store.visible.filter { $0.id != person.id }
            if let i = Dialogs.choose(title: L.t("people.menu.merge"), text: L.t("people.mergewith.text", person.displayName), options: others.map { $0.displayName },
                                      button: L.t("people.merge.yes")) { store.merge(person.id, with: others[i].id) }
        }
        if person.identities.count > 1 { Button(L.t("people.menu.split")) { store.split(person.id) } }
        Divider()
        Button(L.t("people.menu.remove")) { store.remove(person.id) }
        Button(L.t("people.menu.hide")) {
            if Dialogs.confirm(title: L.t("people.hide.title", person.displayName), text: L.t("people.hide.text"), button: L.t("people.hide.confirm")) { store.hide(person.id) }
        }
    }
}

/// Pied de la vue Personnes : séparateur, titre « Services », puis les comptes en tuiles de 26 (point rouge si non lus) et « + ».
/// Trop de comptes pour la largeur : la dernière place devient « ⋯ », qui passe à la vue Services.
struct PeopleServicesStrip: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var curtain = CurtainCenter.shared

    private func tile(_ a: Account) -> some View {
        let s = model.sessions[a.id]
        return ZStack(alignment: .topTrailing) {
            ServiceTile(account: a, icon: s?.icon, size: 26).glyph(0.46)
            if (s?.unread ?? 0) > 0, !curtain.drawn { Circle().fill(Theme.red).frame(width: 8, height: 8).background(Circle().fill(Theme.ring).padding(-2)).offset(x: 2, y: -2) }      // sous le rideau, plus de points rouges
        }
        .frame(width: 26, height: 26)
        .contentShape(Rectangle())
        .onTapGesture { model.select(a.id, launch: true) }
        .contextMenu { if let s { AccountMenu(model: model, session: s, account: a) } }
        .help(a.displayName + (a.label.isEmpty ? "" : " · \(a.label)"))
        .accessibilityLabel(a.displayName).accessibilityAddTraits(.isButton)
    }

    private func button(_ symbol: String, tint: Color, weight: Font.Weight, help: String, action: @escaping () -> Void) -> some View {
        Image(systemName: symbol).font(.system(size: 13, weight: weight)).foregroundStyle(tint)
            .frame(width: 26, height: 26)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.fill))
            .contentShape(Rectangle())
            .onTapGesture(perform: action)
            .help(help).accessibilityLabel(help).accessibilityAddTraits(.isButton)
    }

    private func strip(width: CGFloat) -> some View {
        let all = model.ordered
        let slots = max(2, Int((width + 9) / 35)) - 1          // tuiles de 26, écart 9 ; une place est celle du « + »
        let overflow = all.count > slots
        let shown = overflow ? Array(all.prefix(slots - 1)) : all
        return HStack(spacing: 9) {
            ForEach(shown) { tile($0) }
            if overflow { button("ellipsis", tint: Theme.text2, weight: .semibold, help: L.t("mb.all")) { model.switchView(.services) } }
            button("plus", tint: Color.accentColor, weight: .bold, help: L.t("side.add")) { withAnimation(.spring(response: 0.35, dampingFraction: 1)) { model.showAdd = true } }
        }
        .frame(width: width, alignment: .leading)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L.t("set.tab.services")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.text2).padding(.horizontal, 2).padding(.bottom, 8)
            GeometryReader { g in strip(width: g.size.width) }.frame(height: 26)
        }
        .padding(.horizontal, 4).padding(.top, 10)
        .overlay(alignment: .top) { Rectangle().fill(Theme.sep).frame(height: 0.5) }
        .padding(.horizontal, 10).padding(.bottom, 10)
    }
}

/// Carte « Fil aujourd'hui » (F1 à F5) : minutes utilisées sur la limite, barre, et ce qu'il reste. Un clic ouvre Réglages › Équilibre.
/// Elle n'existe que s'il y a au moins un réseau minuté ou fermé.
struct FeedCard: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var feed = FeedCenter.shared

    var body: some View {
        if model.accounts.contains(where: { $0.feed == .timed || $0.feed == .closed }) {
            let used = feed.usedToday, limit = feed.limitSeconds
            let reached = feed.limitReached
            let bar = reached ? Theme.orange : Color.accentColor
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(L.t("feed.card.title")).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    Spacer(minLength: 0)
                    Text(limit.map { L.t("feed.card.of", used / 60, $0 / 60) } ?? L.t("feed.card.used", used / 60))
                        .font(.system(size: 11.5).monospacedDigit()).foregroundStyle(Theme.text2).lineLimit(1)
                }
                if let limit {
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.fill2)
                            Capsule().fill(bar).frame(width: g.size.width * min(1, Double(used) / Double(limit)))
                        }
                    }
                    .frame(height: 4).padding(.top, 8)
                    Text(feed.isOffDay ? L.t("feed.card.offday") : reached ? L.t("feed.card.reached") : L.t("feed.card.left", (max(0, limit - used) + 59) / 60))
                        .font(.system(size: 11.5)).foregroundStyle(Theme.text2).lineLimit(1).padding(.top, 7)
                }
            }
            .padding(.init(top: 10, leading: 12, bottom: 11, trailing: 12))
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.fill))
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .onTapGesture { AppDelegate.shared?.showSettings(tab: SettingsNav.balance) }
            .padding(.horizontal, 10)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
        }
    }
}

struct SidebarRow: View {
    @ObservedObject var model: AppModel
    @ObservedObject var session: ServiceSession
    @ObservedObject private var lock = LockCenter.shared
    @Environment(\.redactionReasons) private var redaction
    let account: Account
    @State private var hover = false

    private var selected: Bool { model.selectedID == account.id }
    private var awake: Bool { session.appearsLoaded }

    var body: some View {
        HStack(spacing: 10) {
            ServiceTile(account: account, icon: session.icon, size: 22).opacity(awake ? 1 : 0.5)
                .overlay(alignment: .bottomTrailing) { if lock.isLocked(account.id) { LockBadge(size: 12).offset(x: 3, y: 3) } }          // compte fermé : un cadenas sur la tuile
            (Text(account.displayName) + Text(account.label.isEmpty ? "" : " · \(account.label)").foregroundColor(Theme.text2))
                .font(.system(size: 13)).lineLimit(1).truncationMode(.tail)
                .foregroundStyle(awake ? Color.primary : Theme.text2)
            Spacer(minLength: 4)
            if redaction.contains(.placeholder) { EmptyView() }
            else if session.unread > 0 { CountBadge(count: session.unread) }
            else if session.isApp {
                if session.running { Circle().fill(Theme.green).frame(width: 6, height: 6) }
                Image(systemName: "arrow.up.right").font(.system(size: 10.5, weight: .medium)).foregroundStyle(Theme.text3)
            }
            else if !awake { Image(systemName: "moon").font(.system(size: 12)).foregroundStyle(Theme.text3) }
        }
        .padding(.horizontal, 10)
        .frame(height: M.rowHeight)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(selected ? Theme.fill2 : hover ? Theme.fill : .clear))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture { model.select(account.id, launch: true) }
        .serviceDrag(account)
        .dropDestination(for: String.self) { items, _ in
            if let s = items.first, let id = UUID(uuidString: s) { model.move(id, before: account.id) }
            return true
        }
        .contextMenu { AccountMenu(model: model, session: session, account: account) }
        .help(account.displayName + (account.label.isEmpty ? "" : " · \(account.label)"))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(account.displayName + (account.label.isEmpty ? "" : " \(account.label)") + (session.unread > 0 ? ", \(L.unreadLine(session.unread))" : ""))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Menu contextuel d'un compte (barre latérale et rail).
struct AccountMenu: View {
    @ObservedObject var model: AppModel
    @ObservedObject var session: ServiceSession
    let account: Account

    var body: some View {
        if account.isApp { appMenu } else { webMenu }
    }

    @ViewBuilder private var appMenu: some View {
        Button(L.t("ctx.openapp")) { session.launchApp() }
        Button(L.t("ctx.reveal")) { if let u = AppLink.url(for: account) { NSWorkspace.shared.activateFileViewerSelecting([u]) } }
        Button(L.t("ctx.chooseapp")) { session.chooseApp() }
        Divider()
        Button(L.t("ctx.rename")) {
            if let name = Dialogs.rename(current: account.label, account: account) { model.update(account.id) { $0.label = name } }
        }
        Button(L.t("ctx.up")) { model.nudge(account.id, up: true) }
        Button(L.t("ctx.down")) { model.nudge(account.id, up: false) }
        Divider()
        Button(L.t("ctx.remove")) {
            if Dialogs.confirm(title: L.t("svc.remove.title", account.displayName), text: L.t("app.remove.text"), button: L.t("svc.remove.confirm")) {
                model.remove(account.id)
            }
        }
    }

    /// F7 : réglage du fil d'actualité du réseau, et « Ouvrir le fil… » (minuté seulement).
    @ViewBuilder private func feedMenu(_ mode: FeedMode) -> some View {
        Menu(L.t("feed.menu")) {
            ForEach(FeedMode.allCases, id: \.self) { m in
                Toggle(L.t(m.titleKey), isOn: Binding(get: { mode == m }, set: { _ in model.update(account.id) { $0.feedMode = m } }))
            }
            Divider()
            Button(L.t("feed.menu.settings")) { AppDelegate.shared?.showSettings(tab: SettingsNav.balance) }
        }
        Button(L.t("feed.menu.open")) {
            model.select(account.id)
            Presence.shared.showMain()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { FeedCenter.shared.requestOpen(account.id) }
        }
        .disabled(mode != .timed)
        Divider()
    }

    /// L4 · « Prévenir » : Comme le reste, Tout de suite, Heures de travail, Par moments, Silencieux (coche sur le choix), puis « Réglages du calme… ».
    @ViewBuilder private var calmMenu: some View {
        Menu(L.t("calm.menu.notify")) {
            Toggle(L.t("calm.rule.rest"), isOn: Binding(get: { account.calm == nil }, set: { _ in model.setCalm(account.id, nil) }))
            ForEach(CalmRule.allCases, id: \.self) { r in
                Toggle(L.t(r.titleKey), isOn: Binding(get: { account.calm == r }, set: { _ in model.setCalm(account.id, r) }))
            }
            Divider()
            Button(L.t("calm.menu.settings")) { AppDelegate.shared?.showSettings(tab: SettingsNav.calm) }
        }
    }

    @ViewBuilder private var webMenu: some View {
        Button(L.t("ctx.reload")) { session.reload() }
        if session.isLoaded { Button(L.t("ctx.sleep")) { session.hibernate() } } else { Button(L.t("ctx.wake")) { session.wake() } }
        Toggle(L.t("ctx.notifs"), isOn: Binding(get: { account.notifications }, set: { v in model.update(account.id) { $0.notifications = v } }))
        Toggle(L.t("lock.menu.protect"), isOn: Binding(get: { account.isProtected }, set: { v in LockCenter.shared.setProtected(account.id, v) }))
        calmMenu
        Divider()
        if let mode = account.feed { feedMenu(mode) }
        Button(L.t("ctx.rename")) {
            if let name = Dialogs.rename(current: account.label, account: account) { model.update(account.id) { $0.label = name } }
        }
        Button(L.t("ctx.up")) { model.nudge(account.id, up: true) }
        Button(L.t("ctx.down")) { model.nudge(account.id, up: false) }
        Divider()
        Button(L.t("ctx.clear")) {
            if Dialogs.confirm(title: L.t("svc.clear.title", account.displayName), text: L.t("svc.clear.text"), button: L.t("svc.clear.confirm")) {
                Task { await session.eraseData(); if model.selectedID == account.id { session.wake() } }
            }
        }
        Button(L.t("ctx.remove")) {
            if Dialogs.confirm(title: L.t("svc.remove.title", account.displayName), text: L.t("svc.remove.text"), button: L.t("svc.remove.confirm")) {
                model.remove(account.id)
            }
        }
    }
}

// MARK: - Icônes seules (C3) : panneau de verre de 64 px

/// Bouton rond du haut du rail (C3) : il alterne Personnes et Services.
struct RailViewButton: View {
    @ObservedObject var model: AppModel
    var body: some View {
        let people = model.sidebarView == .people
        Image(systemName: people ? "person" : "square.grid.2x2").font(.system(size: 14)).foregroundStyle(Theme.text2)
            .frame(width: 40, height: 28).background(Capsule().fill(Theme.fill)).contentShape(Capsule())
            .onTapGesture { model.switchView(people ? .services : .people) }
            .help(L.t(people ? "people.toservices" : "people.topeople")).accessibilityLabel(L.t(people ? "people.toservices" : "people.topeople"))
            .accessibilityAddTraits(.isButton)
            .padding(.bottom, 10)
    }
}

struct RailContent: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: M.topRow)
            if !model.accounts.isEmpty { RailViewButton(model: model) }
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 10) {
                    ForEach(Array(model.sections.enumerated()), id: \.element.id) { i, section in
                        if i > 0 { Rectangle().fill(Theme.sep).frame(width: 28, height: 0.5).padding(.vertical, 2) }
                        ForEach(section.accounts) { a in
                            if let s = model.sessions[a.id] { RailItem(model: model, session: s, account: a) }
                        }
                    }
                }
                .padding(.vertical, 6).frame(maxWidth: .infinity)
            }
            Button { withAnimation(.spring(response: 0.35, dampingFraction: 1)) { model.showAdd = true } } label: {
                Image(systemName: "plus").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.accentColor)
                    .frame(width: 34, height: 34).background(Circle().fill(Theme.fill)).contentShape(Circle())
            }
            .buttonStyle(.plain).help(L.t("side.add")).accessibilityLabel(L.t("side.add")).padding(.top, 8).padding(.bottom, 10)
        }
        .frame(width: M.rail)
    }
}

/// Ancre invisible d'une tuile : `AnchorView` (Columns.swift) donne sa position dans la fenêtre au moment du survol (les repères de SwiftUI ne traversent pas la liste défilante).

struct RailItem: View {
    @ObservedObject var model: AppModel
    @ObservedObject var session: ServiceSession
    @ObservedObject private var lock = LockCenter.shared
    @ObservedObject private var curtain = CurtainCenter.shared
    @ObservedObject private var cols = ColumnsCenter.shared
    let account: Account
    @State private var hover = false
    @State private var box = AnchorBox()
    private var selected: Bool { model.selectedID == account.id }

    /// Milieu de la tuile, en points depuis le haut de la fenêtre.
    private var midY: CGFloat {
        guard let v = box.view, let w = v.window else { return 0 }
        return w.frame.height - v.convert(v.bounds, to: nil).midY
    }

    private var tip: RailTip {
        let title = account.displayName + (account.label.isEmpty ? "" : " · \(account.label)")
        let detail: String
        if session.unread > 0 { detail = L.unreadLine(session.unread) }
        else if account.isApp { detail = session.running ? L.t("app.running") : L.t("app.closed") }
        else { detail = session.isLoaded ? session.host : L.t("status.sleeping") }
        return RailTip(id: account.id, title: title, detail: detail, y: midY)
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ServiceTile(account: account, icon: session.icon, size: 38).opacity(session.appearsLoaded ? 1 : 0.5)
                .padding(3).frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(selected ? Theme.fill2 : hover ? Theme.fill : .clear))
            if session.isApp, session.running {
                Circle().fill(Theme.green).frame(width: 7, height: 7).overlay(Circle().stroke(Theme.ring, lineWidth: 2)).offset(x: -1, y: 35)
            }
            if session.unread > 0, !curtain.drawn {
                Text(session.unread > 99 ? "99+" : "\(session.unread)")
                    .font(.system(size: 10, weight: .semibold).monospacedDigit()).foregroundStyle(.white)
                    .padding(.horizontal, 4).frame(minWidth: 16, minHeight: 16)
                    .background(Capsule().fill(Theme.red))
                    .overlay(Capsule().stroke(Theme.ring, lineWidth: 2))
                    .offset(x: 4, y: -2)
            }
            if lock.isLocked(account.id) { LockBadge(size: 14).offset(x: 1, y: 30) }
        }
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .background(AnchorView(box: box))
        .onAppear {
            // essai : SOCIALS_TIP=<clé du service> affiche son infobulle sans survol
            if ProcessInfo.processInfo.environment["SOCIALS_TIP"] == account.key, !(account.key == "ig" && account.label != "Pro") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { model.railTip = tip }
            }
        }
        .onHover { inside in
            hover = inside
            if inside { model.railTip = tip } else if model.railTip?.id == account.id { model.railTip = nil }
        }
        .overlay(alignment: .leading) { if cols.isColumn(account.id) { ColumnDot().offset(x: -8) } }          // ce service a une colonne
        .onTapGesture { model.select(account.id, launch: true) }
        .serviceDrag(account)
        .dropDestination(for: String.self) { items, _ in
            if let s = items.first, let id = UUID(uuidString: s) { model.move(id, before: account.id) }
            return true
        }
        .contextMenu { AccountMenu(model: model, session: session, account: account) }
        .accessibilityLabel(account.displayName + (account.label.isEmpty ? "" : " \(account.label)"))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

// MARK: - Icônes seules, vue Personnes (C3)

/// Le rail de 64 px : le bouton rond, les personnes qui attendent (avatar 38, pastille du service, compteur sur l'angle),
/// puis les comptes qui ont du nouveau en tuiles de 24, et « + ».
struct PeopleRail: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var store = PeopleStore.shared
    @ObservedObject private var lock = LockCenter.shared
    @ObservedObject private var curtain = CurtainCenter.shared
    @ObservedObject private var cols = ColumnsCenter.shared

    var body: some View {
        // les services qui ont du nouveau, et ceux qui ont une colonne (une pastille les marque)
        let fresh = curtain.drawn ? [] : model.ordered.filter { (model.sessions[$0.id]?.unread ?? 0) > 0 || cols.isColumn($0.id) }
        VStack(spacing: 0) {
            Color.clear.frame(height: M.topRow)
            RailViewButton(model: model)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 10) {
                    ForEach(lock.visible(store.waiting)) { PersonRailItem(model: model, person: $0) }
                    if let live = store.liveDigest {
                        // C3 : le résumé livré, après les personnes qui attendent, sous un séparateur ; un clic ouvre L3
                        Rectangle().fill(Theme.sep).frame(width: 28, height: 0.5).padding(.vertical, 2)
                        DigestRailItem(model: model, digest: live)
                    }
                }
                .padding(.vertical, 6).frame(maxWidth: .infinity)
                .redacted(reason: curtain.drawn ? .placeholder : [])
                .allowsHitTesting(!curtain.drawn)
            }
            .reportFrame(.peopleList)          // la visite guidée y découpe son projecteur (la liste du rail)
            VStack(spacing: 8) {
                if !fresh.isEmpty { Rectangle().fill(Theme.sep).frame(width: 28, height: 0.5).padding(.bottom, 2) }
                ForEach(fresh) { a in
                    ServiceTile(account: a, icon: model.sessions[a.id]?.icon, size: 24).glyph(0.46)
                        .overlay(alignment: .leading) { if cols.isColumn(a.id) { ColumnDot().offset(x: -9) } }
                        .contentShape(Rectangle())
                        .onTapGesture { model.select(a.id, launch: true) }
                        .serviceDrag(a)
                        .help(a.displayName).accessibilityLabel(a.displayName).accessibilityAddTraits(.isButton)
                }
                Button { withAnimation(.spring(response: 0.35, dampingFraction: 1)) { model.showAdd = true } } label: {
                    Image(systemName: "plus").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.accentColor)
                        .frame(width: 34, height: 34).background(Circle().fill(Theme.fill)).contentShape(Circle())
                }
                .buttonStyle(.plain).help(L.t("side.add")).accessibilityLabel(L.t("side.add")).padding(.top, 4)
            }
            .padding(.top, 8).padding(.bottom, 10)
        }
        .frame(width: M.rail)
    }
}

struct PersonRailItem: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var lock = LockCenter.shared
    @Environment(\.redactionReasons) private var redaction
    let person: Person
    @State private var hover = false
    @State private var box = AnchorBox()
    private var selected: Bool { model.currentPersonID == person.id }

    private var midY: CGFloat {
        guard let v = box.view, let w = v.window else { return 0 }
        return w.frame.height - v.convert(v.bounds, to: nil).midY
    }

    private var tip: RailTip {
        let service = person.lastAccount.flatMap { id in model.accounts.first { $0.id == id }?.displayName } ?? ""
        return RailTip(id: person.id, title: L.t("people.in", person.displayName, service), detail: lock.previewText(person).isEmpty ? nil : lock.previewText(person), y: midY)
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            PersonAvatar(person: person, size: 38, badge: 15)
                .padding(3).frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(selected ? Theme.fill2 : hover ? Theme.fill : .clear))
            if person.count > 0, !redaction.contains(.placeholder) {
                Text(person.count > 99 ? "99+" : "\(person.count)")
                    .font(.system(size: 10, weight: .semibold).monospacedDigit()).foregroundStyle(.white)
                    .padding(.horizontal, 4).frame(minWidth: 16, minHeight: 16)
                    .background(Capsule().fill(Theme.red))
                    .overlay(Capsule().stroke(Theme.ring, lineWidth: 2))
                    .offset(x: 4, y: -2)
            }
        }
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .background(AnchorView(box: box))
        .onAppear {
            // essai : SOCIALS_TIP=person:<nom> affiche l'infobulle sans survol
            if ProcessInfo.processInfo.environment["SOCIALS_TIP"] == "person:" + person.displayName {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { model.railTip = tip }
            }
        }
        .onHover { inside in
            hover = inside
            if inside { model.railTip = tip } else if model.railTip?.id == person.id { model.railTip = nil }
        }
        .onTapGesture { PeopleStore.shared.open(person.id) }
        .contextMenu { PersonMenu(person: person) }
        .accessibilityLabel(person.displayName)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Le résumé livré dans le rail (C3) : pile de 2 avatars de 26, l'heure dessous (« 13 h »).
struct DigestRailItem: View {
    @ObservedObject var model: AppModel
    let digest: Digest
    @ObservedObject private var store = PeopleStore.shared
    @State private var hover = false
    @State private var box = AnchorBox()
    private var selected: Bool { model.selectedDigestID == digest.id }

    private var midY: CGFloat {
        guard let v = box.view, let w = v.window else { return 0 }
        return w.frame.height - v.convert(v.bounds, to: nil).midY
    }

    var body: some View {
        let entries = store.liveEntries
        VStack(spacing: 3) {
            AvatarStack(items: Array(store.stackItems(entries).prefix(2)), size: 26)
            Text(digest.railLabel).font(.system(size: 11).monospacedDigit()).foregroundStyle(Theme.text3).lineLimit(1)
        }
        .frame(width: 52).padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(selected ? Theme.fill2 : hover ? Theme.fill : .clear))
        .contentShape(Rectangle())
        .background(AnchorView(box: box))
        .onHover { inside in
            hover = inside
            let tip = RailTip(id: digest.id, title: digest.title, detail: Calm.digestCounts(messages: entries.reduce(0) { $0 + $1.count }, people: entries.count), y: midY)
            if inside { model.railTip = tip } else if model.railTip?.id == digest.id { model.railTip = nil }
        }
        .onTapGesture { model.openDigest(digest.id) }
        .accessibilityLabel(digest.title)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}
