// SOCiALS — réglages (maquette 5) : Général, Personnes, Le calme, Équilibre, Services, Alertes, Performances, Vie privée.
import Combine
import ServiceManagement
import SwiftUI

private enum SettingsTab: Int, CaseIterable {
    case general, people, calm, balance, services, alerts, perf, privacy
    var symbol: String { ["slider.horizontal.3", "person.2", "moon", "timer", "square.grid.2x2", "bell", "cpu", "lock"][rawValue] }
    var titleKey: String { ["set.tab.general", "set.tab.people", "set.tab.calm", "set.tab.balance", "set.tab.services", "set.tab.alerts", "set.tab.perf", "set.tab.privacy"][rawValue] }
}

/// Onglet affiché par les réglages : `showSettings(tab:)` le change aussi quand la fenêtre est déjà ouverte.
@MainActor
final class SettingsNav: ObservableObject {
    static let shared = SettingsNav()
    static let balance = SettingsTab.balance.rawValue
    static let people = SettingsTab.people.rawValue
    static let services = SettingsTab.services.rawValue
    static let calm = SettingsTab.calm.rawValue
    static let privacy = SettingsTab.privacy.rawValue
    @Published var tab = 0
}

// MARK: - Briques

// fond de la fenêtre : `--chat` des maquettes ; groupes : `--fill` posé dessus
private let settingsBG = Theme.chat
private let cardBG = Theme.card

private struct SGroup<Content: View>: View {
    var title: String?
    var footnote: String?
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title { Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.text2).padding(.init(top: 0, leading: 8, bottom: 7, trailing: 8)) }
            VStack(spacing: 0) { content }
                .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(cardBG))
                .overlay { RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(Theme.sep, lineWidth: 1).allowsHitTesting(false) }
            if let footnote {
                Text(footnote).font(.system(size: 12)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
                    .padding(.init(top: 7, leading: 8, bottom: 0, trailing: 8))
            }
        }
    }
}

private struct SRow<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: 12) { content }
            .padding(.horizontal, 14).padding(.vertical, 8).frame(minHeight: 42)
    }
}

private struct SDivider: View { var body: some View { Rectangle().fill(Theme.sep).frame(height: 1).padding(.leading, 14) } }

private struct LabelBlock: View {
    let title: String
    var subtitle: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.system(size: 13)).lineLimit(1)
            if let subtitle { Text(subtitle).font(.system(size: 12)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true) }
        }
    }
}

// MARK: - Fenêtre

struct SettingsHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct SettingsView: View {
    @ObservedObject var model = AppModel.shared
    @ObservedObject private var nav = SettingsNav.shared
    private var tab: Int { nav.tab }

    var body: some View {
        VStack(spacing: 0) {
            BandBackground(title: L.t("set.window"))
            ZStack {
                WindowDragArea()
                HStack(spacing: 0) {
                    ForEach(SettingsTab.allCases, id: \.rawValue) { t in
                        if t != SettingsTab.allCases.first { Spacer(minLength: 0) }
                        VStack(spacing: 4) {
                            Image(systemName: t.symbol).font(.system(size: 17)).frame(height: 20)
                            Text(L.t(t.titleKey)).font(.system(size: 11)).lineLimit(1)
                        }
                        .foregroundStyle(Theme.text)
                        .padding(.horizontal, 9).frame(minWidth: 78).frame(height: 52)
                        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(tab == t.rawValue ? Theme.fill2 : .clear))
                        .contentShape(Rectangle())
                        .onTapGesture { nav.tab = t.rawValue }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(L.t(t.titleKey))
                        .accessibilityAddTraits(tab == t.rawValue ? [.isButton, .isSelected] : .isButton)
                    }
                }
                .padding(.horizontal, 20)
            }
            .frame(height: 68)
            .background(Theme.solid)
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.sep).frame(height: 1) }
            Group {
                switch SettingsTab(rawValue: tab) ?? .general {
                case .general: GeneralTab()
                case .people: PeopleTab(model: model)
                case .calm: CalmTab(model: model)
                case .balance: BalanceTab(model: model)
                case .services: ServicesTab(model: model)
                case .alerts: AlertsTab(model: model)
                case .perf: PerfTab(model: model)
                case .privacy: PrivacyTab(model: model)
                }
            }
            .padding(.init(top: 20, leading: 20, bottom: 22, trailing: 20))
        }
        .frame(width: 780)
        .foregroundStyle(Theme.text)
        .fixedSize(horizontal: false, vertical: true)
        .background(GeometryReader { Color.clear.preference(key: SettingsHeightKey.self, value: $0.size.height) })
        .onPreferenceChange(SettingsHeightKey.self) { h in AppDelegate.shared?.fitSettings(height: h) }
        .background(settingsBG)
        .ignoresSafeArea(.container, edges: .top)
        .id(model.langTick)
    }
}

// MARK: - Général

private struct GeneralTab: View {
    @AppStorage("iconMode") private var iconMode = "menubar"
    @AppStorage("badgeStyle") private var badge = "count"
    @AppStorage("menuIcon") private var menuIcon = "faces"
    @AppStorage("lang") private var lang = "auto"
    @AppStorage("autoUpdate") private var autoUpdate = true
    @AppStorage("startView") private var startView = "people"
    @ObservedObject private var model = AppModel.shared
    @State private var login = SMAppService.mainApp.status == .enabled

    private var lastCheck: String {
        let t = UserDefaults.standard.double(forKey: "updater.checked")
        guard t > 0 else { return L.t("set.nevercheck") }
        return L.t("set.lastcheck", Date(timeIntervalSince1970: t).formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(L.locale)))
    }
    private var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?" }

    var body: some View {
        VStack(spacing: 20) {
            SGroup(title: L.t("set.presence")) {
                SRow {
                    Text(L.t("set.show")).font(.system(size: 13))
                    Spacer(minLength: 8)
                    CapsuleSegmented(options: [("menubar", L.t("set.pres.menubar")), ("dock", L.t("set.pres.dock")), ("both", L.t("set.pres.both"))], selection: $iconMode, width: 310)
                }
                if iconMode != "dock" {
                    SDivider()
                    SRow {
                        LabelBlock(title: L.t("set.glance.icon"), subtitle: L.t("set.glance.icon.sub"))
                        Spacer(minLength: 8)
                        PopupPill(options: [("faces", L.t("set.glance.faces")), ("count", L.t("set.glance.count")), ("bubble", L.t("set.glance.bubble"))], selection: $menuIcon)
                    }
                }
                SDivider()
                SRow {
                    LabelBlock(title: L.t("set.glance.title"), subtitle: L.t("set.glance.sub"))
                    Spacer(minLength: 8)
                    ShortcutField()
                }
                if iconMode != "menubar" {
                    SDivider()
                    SRow {
                        LabelBlock(title: L.t("set.badge.dock"), subtitle: L.t("set.badge.sub"))
                        Spacer(minLength: 8)
                        PopupPill(options: [("count", L.t("set.badge.count")), ("dot", L.t("set.badge.dot")), ("none", L.t("set.badge.none"))], selection: $badge)
                    }
                }
                SDivider()
                SRow {
                    SwitchRow(title: L.t("set.login"), isOn: Binding(get: { login }, set: { v in
                        login = v
                        if v { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() }
                    }))
                }
            }
            SGroup(title: L.t("set.display")) {
                SRow {
                    LabelBlock(title: L.t("set.startview"), subtitle: L.t("set.startview.sub"))
                    Spacer(minLength: 8)
                    CapsuleSegmented(options: [("people", L.t("people.people")), ("services", L.t("set.tab.services"))], selection: $startView, width: 190)
                }
                SDivider()
                SRow {
                    LabelBlock(title: L.t("set.sidebar"), subtitle: L.t("set.sidebar.sub"))
                    Spacer(minLength: 8)
                    CapsuleSegmented(options: [(false, L.t("set.sidebar.full")), (true, L.t("set.sidebar.icons"))],
                                     selection: Binding(get: { model.compact }, set: { v in withAnimation(M.spring) { model.compact = v } }), width: 190)
                }
            }
            SGroup(title: L.t("set.lang.group")) {
                SRow {
                    LabelBlock(title: L.t("set.lang"), subtitle: L.t("set.lang.sub"))
                    Spacer(minLength: 8)
                    PopupPill(options: [("auto", L.t("set.lang.auto", L.name(of: L.systemLang)))] + L.codes.map { ($0, L.name(of: $0)) }, selection: $lang)
                }
            }
            SGroup(title: L.t("set.updates")) {
                SRow { SwitchRow(title: L.t("set.autoupdate"), isOn: $autoUpdate) }
                SDivider()
                SRow {
                    VStack(alignment: .leading, spacing: 1) {
                        brandText(L.t("set.uptodate", version)).font(.system(size: 13))
                        Text(lastCheck).font(.system(size: 12)).foregroundStyle(Theme.text2)
                    }
                    Spacer(minLength: 8)
                    Button(L.t("set.check")) { UpdateEngine.shared.checkNow() }
                        .buttonStyle(CapsuleButtonStyle(height: 26, hPad: 12)).font(.system(size: 12.5))
                }
            }
        }
    }
}

// MARK: - Personnes (G8)

private struct PeopleTab: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var store = PeopleStore.shared
    @AppStorage("peopleExitOnRead") private var exitOnRead = true
    @AppStorage("peopleRecentDays") private var days = 7
    @State private var showHidden = false

    private var followable: [Account] { model.ordered.filter { $0.canFollowPeople } }
    private var hiddenCount: Int { store.hidden.count }

    private func note(_ key: String) -> some View {
        Text(L.t(key)).font(.system(size: 11.5)).foregroundStyle(Theme.text2).lineSpacing(2.4).fixedSize(horizontal: false, vertical: true)
            .padding(.init(top: 7, leading: 8, bottom: 0, trailing: 8))
    }

    var body: some View {
        VStack(spacing: 20) {
            SGroup(title: L.t("set.people.list")) {
                SRow {
                    LabelBlock(title: L.t("set.people.exit"), subtitle: L.t("set.people.exit.sub"))
                    Spacer(minLength: 8)
                    PopupPill(options: [(true, L.t("set.people.exit.read")), (false, L.t("set.people.exit.done"))], selection: $exitOnRead)
                }
                SDivider()
                SRow {
                    Text(L.t("set.people.keep")).font(.system(size: 13))
                    Spacer(minLength: 8)
                    PopupPill(options: PeoplePrefs.recentDays.map { ($0, $0 == 1 ? L.t("set.people.days.1") : L.t("set.people.days.n", $0)) }, selection: $days)
                }
            }
            VStack(alignment: .leading, spacing: 0) {
                SGroup(title: L.t("people.intro.followed")) {
                    if followable.isEmpty {
                        SRow { Text(L.t("svc.empty")).font(.system(size: 13)).foregroundStyle(Theme.text2); Spacer() }
                    } else {
                        ScrollView(.vertical, showsIndicators: true) {
                            VStack(spacing: 0) {
                                ForEach(Array(followable.enumerated()), id: \.element.id) { i, a in
                                    if i > 0 { SDivider() }
                                    SRow {
                                        ServiceTile(account: a, icon: model.sessions[a.id]?.icon, size: 22)
                                        (Text(a.displayName) + Text(a.label.isEmpty ? "" : " · \(a.label)").foregroundColor(Theme.text2)).font(.system(size: 13)).lineLimit(1)
                                        Spacer(minLength: 8)
                                        Toggle("", isOn: Binding(get: { a.followsPeople }, set: { v in model.update(a.id) { $0.inPeople = v } }))
                                            .labelsHidden().toggleStyle(.switch).tint(Theme.switchOn)
                                    }
                                }
                            }
                        }
                        .frame(maxHeight: 400)
                    }
                }
                note("set.people.followed.note")
            }
            VStack(alignment: .leading, spacing: 0) {
                SGroup(title: L.t("set.people.privacy")) {
                    SRow {
                        Text(hiddenCount == 0 ? L.t("set.people.hidden.0") : hiddenCount == 1 ? L.t("set.people.hidden.1") : L.t("set.people.hidden.n", hiddenCount))
                            .font(.system(size: 13)).foregroundStyle(hiddenCount == 0 ? Theme.text2 : Theme.text)
                        Spacer(minLength: 8)
                        Button(L.t("set.people.manage")) { showHidden = true }
                            .buttonStyle(CapsuleButtonStyle(height: 26, hPad: 12)).font(.system(size: 12.5))
                            .disabled(hiddenCount == 0).opacity(hiddenCount == 0 ? 0.45 : 1)
                    }
                    SDivider()
                    SRow {
                        Text(L.t("set.people.erase")).font(.system(size: 13))
                        Spacer(minLength: 8)
                        Button(L.t("set.people.erase.btn")) {
                            if Dialogs.confirm(title: L.t("set.people.erase.title"), text: L.t("set.people.erase.text"), button: L.t("svc.clear.confirm")) { store.clearAll() }
                        }
                        .buttonStyle(CapsuleButtonStyle(height: 26, hPad: 12, tint: Theme.danger)).font(.system(size: 12.5))
                    }
                }
                note("set.people.privacy.note")
            }
        }
        .sheet(isPresented: $showHidden) { HiddenPeopleSheet() }
    }
}

/// « Gérer… » : les personnes masquées, avec « Afficher à nouveau ».
private struct HiddenPeopleSheet: View {
    @ObservedObject private var store = PeopleStore.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L.t("set.people.hidden.title")).font(.system(size: 15, weight: .semibold)).padding(.bottom, 12)
            VStack(spacing: 0) {
                ForEach(Array(store.hidden.enumerated()), id: \.element.id) { i, p in
                    if i > 0 { SDivider() }
                    SRow {
                        PersonAvatar(person: p, size: 28)
                        Text(p.displayName).font(.system(size: 13)).lineLimit(1)
                        Spacer(minLength: 8)
                        Button(L.t("set.people.show")) { store.unhide(p.id) }.buttonStyle(CapsuleButtonStyle(height: 26, hPad: 12)).font(.system(size: 12.5))
                    }
                }
            }
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(cardBG))
            HStack {
                Spacer()
                Button(L.t("set.people.hidden.done")) { dismiss() }.buttonStyle(CapsuleButtonStyle(prominent: true, height: 30, hPad: 18))
            }
            .padding(.top, 16)
        }
        .padding(20).frame(width: 400).background(settingsBG)
        .onChange(of: store.hidden.count) { _, n in if n == 0 { dismiss() } }
    }
}

// MARK: - Équilibre (réseaux, fil minuté, semaine)

private struct BalanceTab: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var feed = FeedCenter.shared

    private var networks: [Account] { model.ordered.filter { $0.feed != nil } }
    private var durationOptions: [(Int, String)] { FeedPrefs.durations.map { ($0, L.t("feed.min", $0)) } }
    private var limitOptions: [(Int, String)] { FeedPrefs.limits.map { ($0, $0 == 0 ? L.t("set.balance.limit.none") : FeedFormat.minutes($0)) } }

    /// Minutes de fil du lundi au dimanche de cette semaine, et l'écart avec les mêmes jours de la semaine précédente.
    private var week: (days: [Int], total: Int, delta: Int?, today: Int) {
        _ = feed.tick
        let cal = FeedClock.calendar, now = FeedClock.now
        let monday = FeedClock.monday(of: now), idx = FeedClock.weekdayIndex(now)
        let days = (0..<7).map { feed.seconds(on: cal.date(byAdding: .day, value: $0, to: monday)!) }
        let prev = cal.date(byAdding: .day, value: -7, to: monday)!
        let before = (0...idx).reduce(0) { $0 + feed.seconds(on: cal.date(byAdding: .day, value: $1, to: prev)!) }
        let now7 = (0...idx).reduce(0) { $0 + days[$1] }
        let delta = before > 0 ? Int((Double(now7 - before) / Double(before) * 100).rounded()) : nil
        return (days, days.reduce(0, +), delta, idx)
    }

    private var offDays: Set<Int> { _ = feed.tick; return FeedPrefs.offDays }

    private func modeBinding(_ a: Account) -> Binding<FeedMode> {
        Binding(get: { a.feed ?? .timed }, set: { v in model.update(a.id) { $0.feedMode = v } })
    }

    var body: some View {
        VStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 0) {
                SGroup(title: L.t("set.balance.networks")) {
                    if networks.isEmpty {
                        SRow { Text(L.t("set.balance.none")).font(.system(size: 13)).foregroundStyle(Theme.text2); Spacer() }
                    } else {
                        ForEach(Array(networks.enumerated()), id: \.element.id) { i, a in
                            if i > 0 { SDivider() }
                            SRow {
                                ServiceTile(account: a, icon: model.sessions[a.id]?.icon, size: 22)
                                (Text(a.displayName) + Text(a.label.isEmpty ? "" : " · \(a.label)").foregroundColor(Theme.text2)).font(.system(size: 13)).lineLimit(1)
                                Spacer(minLength: 8)
                                PopupPill(options: FeedMode.allCases.map { ($0, L.t($0.titleKey)) }, selection: modeBinding(a))
                            }
                        }
                    }
                }
                Text(L.t("set.balance.note")).font(.system(size: 11.5)).foregroundStyle(Theme.text2).lineSpacing(2.4).fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 16.1, alignment: .topLeading)
                    .padding(.init(top: 7, leading: 8, bottom: 0, trailing: 8))
            }
            SGroup(title: L.t("set.balance.timed")) {
                SRow {
                    Text(L.t("set.balance.duration")).font(.system(size: 13))
                    Spacer(minLength: 8)
                    PopupPill(options: durationOptions, selection: Binding(get: { FeedPrefs.duration }, set: { FeedPrefs.duration = $0; feed.prefsChanged() }))
                }
                SDivider()
                SRow {
                    LabelBlock(title: L.t("set.balance.limit"), subtitle: L.t("set.balance.limit.sub")).frame(minHeight: 33, alignment: .leading)
                    Spacer(minLength: 8)
                    PopupPill(options: limitOptions, selection: Binding(get: { FeedPrefs.dailyLimit }, set: { FeedPrefs.dailyLimit = $0; feed.prefsChanged() }))
                }
                SDivider()
                SRow {
                    Text(L.t("set.balance.days")).font(.system(size: 13))
                    Spacer(minLength: 8)
                    HStack(spacing: 4) {
                        let off = offDays
                        ForEach(0..<7, id: \.self) { i in
                            let on = off.contains(i)
                            Text(FeedClock.initials[i]).font(.system(size: 11, weight: .semibold)).foregroundStyle(on ? Color.white : Theme.text2)
                                .frame(width: 24, height: 24)
                                .background(Circle().fill(on ? Theme.accent : Theme.fill))
                                .contentShape(Circle())
                                .onTapGesture { var o = off; if on { o.remove(i) } else { o.insert(i) }; FeedPrefs.offDays = o; feed.prefsChanged() }
                                .accessibilityLabel(FeedClock.initials[i])
                                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                        }
                    }
                }
            }
            weekGroup
        }
    }

    private var weekGroup: some View {
        let w = week
        let peak = max(1, w.days.max() ?? 1)
        return SGroup(title: L.t("set.balance.week")) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(FeedFormat.minutes(w.total / 60)).font(.system(size: 20, weight: .bold).monospacedDigit()).tracking(-0.4)
                    Text(weekSummary(w.delta)).font(.system(size: 12)).foregroundStyle(Theme.text2).lineLimit(1)
                }
                .frame(minHeight: 26)
                HStack(spacing: 10) {
                    ForEach(0..<7, id: \.self) { i in
                        let v = w.days[i], isToday = i == w.today
                        VStack(spacing: 5) {
                            ZStack(alignment: .bottom) {
                                Color.clear
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(v == 0 ? Theme.fill2 : Theme.accent)
                                    .opacity(v > 0 && !isToday ? 0.55 : 1)
                                    .frame(height: max(0.04, Double(v) / Double(peak)) * 56)
                            }
                            .frame(height: 56)
                            Text(FeedClock.initials[i]).font(.system(size: 10.5, weight: isToday ? .semibold : .regular)).foregroundStyle(isToday ? Theme.text : Theme.text3)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, 10)
                Text(L.t("set.balance.foot")).font(.system(size: 11.5)).foregroundStyle(Theme.text3).frame(minHeight: 15).padding(.top, 10)
            }
            .padding(.init(top: 14, leading: 16, bottom: 12, trailing: 16))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func weekSummary(_ delta: Int?) -> String {
        guard let d = delta else { return L.t("set.balance.only") }
        if d < 0 { return L.t("set.balance.less", -d) }
        if d > 0 { return L.t("set.balance.more", d) }
        return L.t("set.balance.same")
    }
}

// MARK: - Services

private struct ServicesTab: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var cols = ColumnsCenter.shared
    @State private var hoverLayout: UUID?
    @State private var renaming: UUID?
    @State private var newName = ""

    var body: some View {
        VStack(spacing: 20) {
            sideBySide
            layouts
            accounts
        }
    }

    // MARK: Côte à côte (D6)

    private var sideBySide: some View {
        SGroup(title: L.t("cols.side"), footnote: L.t("cols.set.note")) {
            SRow {
                LabelBlock(title: L.t("cols.set.max"), subtitle: L.t("cols.set.max.sub"))
                Spacer(minLength: 8)
                CapsuleSegmented(options: [(2, "2"), (3, "3"), (4, "4")], selection: $cols.maxColumns, width: 132)
            }
            SDivider()
            SRow {
                LabelBlock(title: L.t("cols.set.person"), subtitle: L.t("cols.set.person.sub"))
                Spacer(minLength: 8)
                PopupPill(options: [(ColumnsPersonOpens.passing, L.t("cols.set.person.passing")), (ColumnsPersonOpens.single, L.t("cols.set.person.single"))], selection: $cols.personOpens)
            }
            SDivider()
            SRow { SwitchRow(title: L.t("cols.set.rail"), subtitle: L.t("cols.set.rail.sub"), isOn: $cols.railOn) }
        }
    }

    // MARK: Dispositions (D6) : le nom, les vignettes de 20, une coche sur l'active ; au survol, un crayon et une corbeille

    private func layoutRow(_ l: ColumnLayout) -> some View {
        let current = cols.on && cols.matchingLayout?.id == l.id
        let hover = hoverLayout == l.id
        return SRow {
            Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.accent).frame(width: 14).opacity(current ? 1 : 0)
            if renaming == l.id {
                TextField(L.t("cols.layout.name"), text: $newName)
                    .textFieldStyle(.plain).font(.system(size: 13))
                    .onSubmit { cols.renameLayout(l.id, to: newName); renaming = nil }
                    .onExitCommand { renaming = nil }
            } else {
                Text(l.name).font(.system(size: 13)).lineLimit(1)
            }
            Spacer(minLength: 8)
            HStack(spacing: 5) {
                ForEach(Array(l.accounts.enumerated()), id: \.offset) { _, id in
                    if let a = cols.account(id) { ServiceTile(account: a, icon: model.sessions[id]?.icon, size: 20).glyph(0.5) }
                }
            }
            if hover || renaming == l.id {
                IconButton(symbol: "pencil", size: 28, help: L.t("cols.layout.rename")) { newName = l.name; renaming = l.id }
                IconButton(symbol: "trash", size: 28, help: L.t("cols.layout.delete")) { cols.deleteLayout(l.id) }
            } else {
                // au repos, le ⋯ des maquettes ; au survol, le crayon et la corbeille
                Image(systemName: "ellipsis").font(.system(size: 14)).foregroundStyle(Theme.text2).frame(width: 28, height: 28)
                    .contentShape(Rectangle()).onTapGesture { hoverLayout = l.id }
                    .accessibilityLabel(L.t("cols.menu"))
            }
        }
        .contentShape(Rectangle())
        .onHover { hoverLayout = $0 ? l.id : (hoverLayout == l.id ? nil : hoverLayout) }
        .onTapGesture(count: 2) { if cols.on { cols.apply(l) } }
    }

    private var layouts: some View {
        SGroup(title: L.t("cols.layouts"), footnote: L.t("cols.layout.note")) {
            ForEach(cols.layouts) { l in
                layoutRow(l)
                SDivider()
            }
            SRow {
                Button(L.t("cols.layout.savecur")) { cols.promptSaveLayout() }
                    .buttonStyle(CapsuleButtonStyle(height: 26, hPad: 12)).font(.system(size: 12.5))
                    .disabled(!cols.on).opacity(cols.on ? 1 : 0.4)
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: Comptes

    private var accounts: some View {
        SGroup(title: L.t("svc.group")) {
            if model.ordered.isEmpty {
                SRow { Text(L.t("svc.empty")).font(.system(size: 13)).foregroundStyle(Theme.text2); Spacer() }
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(spacing: 0) {
                        ForEach(Array(model.ordered.enumerated()), id: \.element.id) { i, a in
                            if i > 0 { SDivider() }
                            SRow {
                                ServiceTile(account: a, icon: model.sessions[a.id]?.icon, size: 22)
                                (Text(a.displayName) + Text(a.label.isEmpty ? "" : " · \(a.label)").foregroundColor(Theme.text2)).font(.system(size: 13)).lineLimit(1)
                                Spacer(minLength: 8)
                                if !a.isApp {
                                    Text(L.t("ctx.notifs")).font(.system(size: 12)).foregroundStyle(Theme.text2)
                                    Toggle("", isOn: Binding(get: { a.notifications }, set: { v in model.update(a.id) { $0.notifications = v } }))
                                        .labelsHidden().toggleStyle(.switch).tint(Theme.switchOn)
                                }
                                IconButton(symbol: "trash", size: 28, help: L.t("ctx.remove")) {
                                    if Dialogs.confirm(title: L.t("svc.remove.title", a.displayName), text: L.t(a.isApp ? "app.remove.text" : "svc.remove.text"), button: L.t("svc.remove.confirm")) { model.remove(a.id) }
                                }
                            }
                        }
                    }
                }
                .frame(maxHeight: 440)
            }
        }
    }
}

// MARK: - Alertes

private struct AlertsTab: View {
    @ObservedObject var model: AppModel
    @AppStorage("notificationsEnabled") private var enabled = true
    @AppStorage("notifSound") private var sound = true
    @AppStorage("notifPreview") private var preview = true

    var body: some View {
        VStack(spacing: 20) {
            SGroup(title: L.t("al.group")) {
                SRow { SwitchRow(title: L.t("al.enabled"), subtitle: L.t("al.enabled.sub"), isOn: $enabled) }
                SDivider()
                SRow { SwitchRow(title: L.t("al.sound"), isOn: $sound) }
                SDivider()
                SRow { SwitchRow(title: L.t("al.preview"), subtitle: L.t("al.preview.sub"), isOn: $preview) }
            }
            SGroup {
                SRow { SwitchRow(title: L.t("al.dnd"), subtitle: L.t("al.dnd.sub"), isOn: $model.dnd) }
                SDivider()
                SRow {
                    Button(L.t("al.open")) {
                        if let u = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") { NSWorkspace.shared.open(u) }
                    }.buttonStyle(CapsuleButtonStyle(height: 26, hPad: 12)).font(.system(size: 12.5))
                    Spacer()
                }
            }
        }
    }
}

// MARK: - Performances

private struct PerfTab: View {
    @ObservedObject var model: AppModel
    @AppStorage("hibernate") private var hibernate = true
    @AppStorage("hibernateMinutes") private var minutes = 10
    @AppStorage("keepAwake") private var keep = true
    @State private var mem: [UUID: UInt64] = [:]
    private let timer = Timer.publish(every: 3, on: .main, in: .common).autoconnect()

    private var minuteOptions: [(Int, String)] {
        [(5, L.t("perf.min", 5)), (10, L.t("perf.min", 10)), (15, L.t("perf.min", 15)), (30, L.t("perf.min", 30)), (60, L.t("perf.hour"))]
    }
    private var total: UInt64 { mem.values.reduce(0, +) }
    private func mb(_ b: UInt64) -> Int { Int((Double(b) / 1_048_576).rounded()) }
    private func refresh() {
        var m: [UUID: UInt64] = [:]
        for (id, s) in model.sessions { if let wv = s.webView, let f = MemoryProbe.footprint(of: wv) { m[id] = f } }
        mem = m
    }

    var body: some View {
        VStack(spacing: 20) {
            SGroup(title: L.t("perf.sleep.group")) {
                SRow { SwitchRow(title: L.t("perf.sleep"), subtitle: L.t("perf.sleep.sub"), isOn: $hibernate) }
                SDivider()
                SRow {
                    Text(L.t("perf.after")).font(.system(size: 13))
                    Spacer(minLength: 8)
                    PopupPill(options: minuteOptions, selection: $minutes).opacity(hibernate ? 1 : 0.5).disabled(!hibernate)
                }
                SDivider()
                SRow { SwitchRow(title: L.t("perf.keep"), subtitle: L.t("perf.keep.sub"), isOn: $keep) }
            }
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(L.t("perf.mem")).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.text2)
                    Spacer()
                    Text(L.t("perf.mb", mb(total))).font(.system(size: 12, weight: .semibold).monospacedDigit())
                }
                .padding(.init(top: 0, leading: 8, bottom: 7, trailing: 8))
                VStack(spacing: 0) {
                    if model.ordered.isEmpty { SRow { Text(L.t("svc.empty")).font(.system(size: 13)).foregroundStyle(Theme.text2); Spacer() } }
                    ScrollView(.vertical, showsIndicators: true) {
                        VStack(spacing: 0) {
                            ForEach(Array(model.ordered.filter { !$0.isApp }.enumerated()), id: \.element.id) { i, a in
                                if i > 0 { SDivider() }
                                memRow(a)
                            }
                        }
                    }
                    .frame(maxHeight: 330)
                }
                .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(cardBG))
            }
        }
        .onAppear(perform: refresh)
        .onReceive(timer) { _ in refresh() }
    }

    @ViewBuilder private func memRow(_ a: Account) -> some View {
        let value = mem[a.id]
        SRow {
            ServiceTile(account: a, icon: model.sessions[a.id]?.icon, size: 20).opacity(value == nil ? 0.5 : 1)
            (Text(a.displayName) + Text(a.label.isEmpty ? "" : " · \(a.label)").foregroundColor(Theme.text2))
                .font(.system(size: 13)).lineLimit(1).foregroundStyle(value == nil ? Theme.text2 : Theme.text)
            Spacer(minLength: 8)
            if let value {
                let scale = Double(max(200 * 1_048_576, mem.values.max() ?? 1))
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.fill2)
                    GeometryReader { g in Capsule().fill(Theme.accent).frame(width: g.size.width * min(1, Double(value) / scale)) }
                }
                .frame(width: 130, height: 6)
                Text(L.t("perf.mb", mb(value))).font(.system(size: 12.5).monospacedDigit()).foregroundStyle(Theme.text2).frame(width: 62, alignment: .trailing)
            } else {
                HStack(spacing: 5) { Image(systemName: "moon").font(.system(size: 12)); Text(L.t("perf.sleeping")).font(.system(size: 12.5)) }
                    .foregroundStyle(Theme.text3).frame(width: 192, alignment: .trailing)
                Text(L.t("perf.mb", 0)).font(.system(size: 12.5).monospacedDigit()).foregroundStyle(Theme.text2).frame(width: 62, alignment: .trailing)
            }
        }
    }
}

// MARK: - Vie privée

private struct PrivacyTab: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var lock = LockCenter.shared
    @ObservedObject private var curtain = CurtainCenter.shared
    @AppStorage("allowMedia") private var media = true

    /// Tous les comptes sauf les applis externes.
    private var protectable: [Account] { model.ordered.filter { !$0.isApp } }
    private var delayOptions: [(Int, String)] {
        LockCenter.delays.map { ($0, $0 == 0 ? L.t("pv.delay.leave") : $0 == 60 ? L.t("pv.delay.hour") : L.t("pv.delay.min", $0)) }
    }

    var body: some View {
        VStack(spacing: 20) {
            SGroup(title: L.t("pv.lock"), footnote: L.t("pv.lock.note")) {
                if protectable.isEmpty {
                    SRow { Text(L.t("svc.empty")).font(.system(size: 13)).foregroundStyle(Theme.text2); Spacer() }
                } else {
                    // l'onglet défile quand il y a beaucoup de comptes
                    ScrollView(.vertical, showsIndicators: true) {
                        VStack(spacing: 0) {
                            ForEach(Array(protectable.enumerated()), id: \.element.id) { i, a in
                                if i > 0 { SDivider() }
                                SRow {
                                    ServiceTile(account: a, icon: model.sessions[a.id]?.icon, size: 22)
                                    (Text(a.displayName) + Text(a.label.isEmpty ? "" : " · \(a.label)")).font(.system(size: 13)).lineLimit(1)
                                    Spacer(minLength: 8)
                                    // protéger : aucune demande ; retirer : Touch ID d'abord, et l'interrupteur reste allumé si la demande échoue
                                    Toggle("", isOn: Binding(get: { a.isProtected }, set: { lock.setProtected(a.id, $0) }))
                                        .labelsHidden().toggleStyle(.switch).tint(Theme.switchOn)
                                        .accessibilityLabel(L.t("lock.menu.protect") + " " + lock.name(a.id))
                                }
                            }
                        }
                    }
                    .frame(maxHeight: 252)
                    SDivider()
                }
                SRow {
                    LabelBlock(title: L.t("pv.relock"), subtitle: L.t("pv.relock.sub"))
                    Spacer(minLength: 8)
                    PopupPill(options: delayOptions, selection: $lock.delay)
                }
                SDivider()
                SRow { SwitchRow(title: L.t("pv.hidenames"), subtitle: L.t("pv.hidenames.sub"), isOn: $lock.hideNames) }
            }
            SGroup(title: L.t("pv.curtain")) {
                SRow {
                    LabelBlock(title: L.t("pv.curtain.key"), subtitle: L.t("pv.curtain.key.sub"))
                    Spacer(minLength: 8)
                    ShortcutField(slot: .curtain)
                }
                SDivider()
                SRow { SwitchRow(title: L.t("pv.curtain.auto"), subtitle: L.t("pv.curtain.auto.sub"), isOn: $curtain.auto) }
                SDivider()
                SRow { SwitchRow(title: L.t("pv.curtain.touchid"), isOn: $curtain.touchID) }
            }
            SGroup(title: L.t("pv.group"), footnote: L.t("pv.text")) {
                SRow { SwitchRow(title: L.t("pv.media"), subtitle: L.t("pv.media.sub"), isOn: $media) }
                SDivider()
                SRow {
                    Button(L.t("pv.clearall")) {
                        if Dialogs.confirm(title: L.t("pv.clear.title"), text: L.t("pv.clear.text"), button: L.t("svc.clear.confirm")) { model.eraseAllData() }
                    }.buttonStyle(CapsuleButtonStyle(height: 26, hPad: 12)).font(.system(size: 12.5))
                    Spacer()
                }
            }
        }
    }
}

// MARK: - Le calme (L5)

/// Un menu en capsule comme `PopupPill`, mais dont le contenu est libre (règle d'un compte).
private struct CalmRulePill: View {
    let account: Account
    var onWorkHours: () -> Void
    @ObservedObject var model: AppModel

    private var current: CalmRule { account.calm ?? .now }
    private func title(_ r: CalmRule) -> String {
        r == .workHours ? L.t("calm.rule.workHours.range", Calm.hourLabel(CalmPrefs.workStart), Calm.hourLabel(CalmPrefs.workEnd)) : L.t(r.titleKey)
    }

    var body: some View {
        Menu {
            ForEach([CalmRule.now, .workHours, .moments, .silent], id: \.self) { r in
                Button { model.setCalm(account.id, r) } label: {
                    if current == r { Label(title(r), systemImage: "checkmark") } else { Text(title(r)) }
                }
            }
            Divider()
            Button(L.t("calm.hours.title")) { model.setCalm(account.id, .workHours); onWorkHours() }
            Divider()
            Button(L.t("calm.remove")) { model.setCalm(account.id, nil) }
        } label: {
            HStack(spacing: 8) {
                Text(title(current)).font(.system(size: 12, weight: .medium))
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(Theme.text2)
            }
            .padding(.leading, 11).padding(.trailing, 8).frame(height: 24)
            .background(Capsule().fill(Theme.sunken))
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
    }
}

private struct CalmTab: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var center = CalmCenter.shared
    @ObservedObject private var store = PeopleStore.shared
    @ObservedObject private var focus = FocusWatcher.shared
    @State private var editing: Int?
    @State private var addClose = false
    @State private var hoursFor: UUID?
    @State private var focusHelp = false

    private func note(_ key: String) -> some View {
        brandText(L.t(key)).font(.system(size: 11.5)).foregroundStyle(Theme.text2).lineSpacing(2.4).fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: 16.1, alignment: .topLeading)
            .padding(.init(top: 7, leading: 8, bottom: 0, trailing: 8))
    }

    private func date(_ minutes: Int) -> Date {
        PeopleClock.calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: PeopleClock.now) ?? PeopleClock.now
    }
    private func minutes(_ d: Date) -> Int { let c = PeopleClock.calendar.dateComponents([.hour, .minute], from: d); return (c.hour ?? 0) * 60 + (c.minute ?? 0) }

    private var close: [Person] { store.people.filter { $0.close && $0.state != .hidden } }
    private var exceptions: [Account] { model.ordered.filter { $0.calm != nil }.sorted { ($0.calmSince ?? .distantPast) < ($1.calmSince ?? .distantPast) } }
    private var others: [Account] { model.ordered.filter { $0.calm == nil && !$0.isApp } }

    var body: some View {
        let _ = center.tick
        VStack(spacing: 20) {
            messages
            closeGroup
            exceptionsGroup
            macGroup
        }
        .sheet(isPresented: $addClose) { AddCloseSheet() }
        .sheet(item: Binding(get: { hoursFor.map { HoursTarget(id: $0) } }, set: { hoursFor = $0?.id })) { _ in WorkHoursSheet() }
        .onAppear { FocusWatcher.shared.poll() }
    }

    // « Messages » : Vous prévenir (Tout de suite | Par moments) et, par moments, les moments
    private var messages: some View {
        let moments = CalmPrefs.moments
        return VStack(alignment: .leading, spacing: 0) {
            SGroup(title: L.t("calm.messages")) {
                SRow {
                    Text(L.t("calm.notifyyou")).font(.system(size: 13))
                    Spacer(minLength: 8)
                    CapsuleSegmented(options: [(CalmMode.now, L.t("calm.mode.now")), (CalmMode.moments, L.t("calm.mode.moments"))],
                                     selection: Binding(get: { CalmPrefs.mode }, set: { center.setMode($0) }), width: 240)
                }
                if CalmPrefs.mode == .moments {
                    SDivider()
                    SRow {
                        Text(L.t("calm.moments")).font(.system(size: 13))
                        Spacer(minLength: 8)
                        HStack(spacing: 6) {
                            ForEach(moments, id: \.self) { m in chip(m, count: moments.count) }
                            if moments.count < CalmPrefs.maxMoments {
                                HStack(spacing: 5) {
                                    Image(systemName: "plus").font(.system(size: 11, weight: .bold))
                                    Text(L.t("calm.add")).font(.system(size: 12.5, weight: .medium))
                                }
                                .foregroundStyle(Theme.accent)
                                .padding(.horizontal, 10).frame(height: 28)
                                .contentShape(Capsule())
                                .onTapGesture { center.addMoment() }
                                .accessibilityAddTraits(.isButton)
                            }
                        }
                    }
                    .frame(minHeight: 48)
                }
            }
            if CalmPrefs.mode == .moments { note("calm.moments.note") }
        }
    }

    private func chip(_ m: Int, count: Int) -> some View {
        Text(Calm.minutesLabel(m)).font(.system(size: 12.5, weight: .medium).monospacedDigit())
            .padding(.horizontal, 13).frame(height: 28)
            .background(Capsule().fill(Theme.fill))
            .contentShape(Capsule())
            .onTapGesture { editing = m }
            .contextMenu { if count > 1 { Button(L.t("calm.delete")) { center.removeMoment(m) } } }
            .popover(isPresented: Binding(get: { editing == m }, set: { if !$0 && editing == m { editing = nil } }), arrowEdge: .bottom) {
                DatePicker("", selection: Binding(get: { date(m) }, set: { d in
                    let n = minutes(d)
                    center.replaceMoment(m, with: n)
                    if CalmPrefs.moments.contains(n) { editing = n }
                }), displayedComponents: .hourAndMinute)
                    .labelsHidden().datePickerStyle(.stepperField).environment(\.locale, L.locale).padding(14)
            }
            .accessibilityAddTraits(.isButton)
    }

    // « Toujours me prévenir » : les proches, avatars de 44
    private var closeGroup: some View {
        VStack(alignment: .leading, spacing: 0) {
            SGroup(title: L.t("calm.menu.close")) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 74, maximum: 74), spacing: 4)], alignment: .leading, spacing: 10) {
                    ForEach(close) { p in
                        VStack(spacing: 6) {
                            PersonAvatar(person: p, size: 44)
                            Text(p.displayName).font(.system(size: 11.5)).lineLimit(1)
                        }
                        .frame(width: 74)
                        .contentShape(Rectangle())
                        .contextMenu { Button(L.t("calm.remove")) { store.setClose(p.id, false) } }
                    }
                    VStack(spacing: 6) {
                        Circle().fill(Theme.fill).frame(width: 44, height: 44)
                            .overlay { Image(systemName: "plus").font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.accent) }
                        Text(L.t("calm.add")).font(.system(size: 11.5)).foregroundStyle(Theme.text2)
                    }
                    .frame(width: 74)
                    .contentShape(Rectangle())
                    .onTapGesture { addClose = true }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                }
                .padding(.init(top: 12, leading: 10, bottom: 10, trailing: 10))
            }
            note("calm.close.note")
        }
    }

    // « Exceptions par service »
    private var exceptionsGroup: some View {
        VStack(alignment: .leading, spacing: 0) {
            SGroup(title: L.t("calm.exceptions")) {
                ForEach(exceptions) { a in
                    SRow {
                        ServiceTile(account: a, icon: model.sessions[a.id]?.icon, size: 22)
                        (Text(a.displayName) + Text(a.label.isEmpty ? "" : " · \(a.label)").foregroundColor(Theme.text2)).font(.system(size: 13)).lineLimit(1)
                        Spacer(minLength: 8)
                        CalmRulePill(account: a, onWorkHours: { hoursFor = a.id }, model: model)
                    }
                    .contextMenu { Button(L.t("calm.remove")) { model.setCalm(a.id, nil) } }
                    SDivider()
                }
                Menu {
                    ForEach(others) { a in
                        Button(a.displayName + (a.label.isEmpty ? "" : " · \(a.label)")) {
                            model.setCalm(a.id, CalmPrefs.mode == .moments ? CalmRule.now : CalmRule.moments)
                        }
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "plus").font(.system(size: 12, weight: .bold)).frame(width: 22)
                        Text(L.t("calm.addexception")).font(.system(size: 13))
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 14).padding(.vertical, 8).frame(minHeight: 42)
                    .contentShape(Rectangle())
                }
                .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
                .disabled(others.isEmpty).opacity(others.isEmpty ? 0.45 : 1)
            }
            note("calm.exceptions.note")
        }
    }

    // « Sur ce Mac » : la concentration et la rédaction par Apple Intelligence
    private var macGroup: some View {
        let ai = CalmWriter.status
        let focusReason = focus.reason
        return VStack(alignment: .leading, spacing: 0) {
            SGroup(title: L.t("calm.onmac")) {
                SRow {
                    SwitchRow(title: L.t("calm.focus"), subtitle: L.t(focusReason ?? "calm.focus.sub"),
                              isOn: Binding(get: { CalmPrefs.followFocus && focusReason == nil }, set: { v in center.setFollowFocus(v); focusHelp = v }))
                        .disabled(focusReason != nil).opacity(focusReason != nil ? 0.5 : 1)
                }
                SDivider()
                SRow {
                    SwitchRow(title: L.t("calm.ai"), subtitle: L.t(ai.reason ?? "calm.ai.sub"),
                              isOn: Binding(get: { CalmPrefs.aiSummaries && ai.ok }, set: { center.setAI($0) }))
                        .disabled(!ai.ok).opacity(ai.ok ? 1 : 0.5)
                }
            }
            if focusHelp && CalmPrefs.followFocus { note("calm.focus.help") }
        }
    }
}

private struct HoursTarget: Identifiable { let id: UUID }

/// « Heures de travail… » : les jours (pastilles comme les jours sans fil) et les deux heures.
private struct WorkHoursSheet: View {
    @ObservedObject private var center = CalmCenter.shared
    @Environment(\.dismiss) private var dismiss
    @State private var days = CalmPrefs.workDays
    @State private var start = CalmPrefs.workStart
    @State private var end = CalmPrefs.workEnd

    private func date(_ m: Int) -> Date { PeopleClock.calendar.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: PeopleClock.now) ?? PeopleClock.now }
    private func minutes(_ d: Date) -> Int { let c = PeopleClock.calendar.dateComponents([.hour, .minute], from: d); return (c.hour ?? 0) * 60 + (c.minute ?? 0) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L.t("calm.hours.title")).font(.system(size: 15, weight: .semibold)).padding(.bottom, 12)
            VStack(spacing: 0) {
                SRow {
                    Text(L.t("calm.hours.days")).font(.system(size: 13))
                    Spacer(minLength: 8)
                    HStack(spacing: 4) {
                        ForEach(0..<7, id: \.self) { i in
                            let on = days.contains(i)
                            Text(FeedClock.initials[i]).font(.system(size: 11, weight: .semibold)).foregroundStyle(on ? Color.white : Theme.text2)
                                .frame(width: 24, height: 24).background(Circle().fill(on ? Theme.accent : Theme.fill)).contentShape(Circle())
                                .onTapGesture { if on { days.remove(i) } else { days.insert(i) } }
                                .accessibilityLabel(FeedClock.initials[i]).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                        }
                    }
                }
                SDivider()
                SRow {
                    Text(L.t("calm.hours.from")).font(.system(size: 13))
                    Spacer(minLength: 8)
                    DatePicker("", selection: Binding(get: { date(start) }, set: { start = minutes($0) }), displayedComponents: .hourAndMinute).labelsHidden().datePickerStyle(.stepperField)
                }
                SDivider()
                SRow {
                    Text(L.t("calm.hours.to")).font(.system(size: 13))
                    Spacer(minLength: 8)
                    DatePicker("", selection: Binding(get: { date(end) }, set: { end = minutes($0) }), displayedComponents: .hourAndMinute).labelsHidden().datePickerStyle(.stepperField)
                }
            }
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(cardBG))
            HStack {
                Spacer()
                Button(L.t("set.people.hidden.done")) {
                    center.setWorkHours(days: days, start: min(start, end - 30), end: max(end, start + 30))
                    dismiss()
                }.buttonStyle(CapsuleButtonStyle(prominent: true, height: 30, hPad: 18))
            }
            .padding(.top, 16)
        }
        .padding(20).frame(width: 420).background(settingsBG)
    }
}

/// « Ajouter » un proche : les personnes connues, avec recherche.
private struct AddCloseSheet: View {
    @ObservedObject private var store = PeopleStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var candidates: [Person] {
        store.visible.filter { !$0.close && store.matches($0, query) }.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L.t("calm.addclose.title")).font(.system(size: 15, weight: .semibold)).padding(.bottom, 12)
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(Theme.text3)
                TextField(L.t("people.search"), text: $query).textFieldStyle(.plain).font(.system(size: 12.5))
            }
            .padding(.horizontal, 12).frame(height: 30).background(Capsule().fill(Theme.sunken)).padding(.bottom, 10)
            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 0) {
                    if candidates.isEmpty { SRow { Text(L.t("quick.none")).font(.system(size: 13)).foregroundStyle(Theme.text2); Spacer() } }
                    ForEach(Array(candidates.enumerated()), id: \.element.id) { i, p in
                        if i > 0 { SDivider() }
                        SRow {
                            PersonAvatar(person: p, size: 28)
                            Text(p.displayName).font(.system(size: 13)).lineLimit(1)
                            Spacer(minLength: 8)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { store.setClose(p.id, true); dismiss() }
                    }
                }
            }
            .frame(maxHeight: 300)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(cardBG))
            HStack {
                Spacer()
                Button(L.t("common.cancel")) { dismiss() }.buttonStyle(CapsuleButtonStyle(height: 30, hPad: 18))
            }
            .padding(.top, 16)
        }
        .padding(20).frame(width: 400).background(settingsBG)
    }
}
