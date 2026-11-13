// SOCiALS — réglages (maquette 5) : Général, Personnes, Équilibre, Services, Alertes, Performances, Vie privée.
import Combine
import ServiceManagement
import SwiftUI

private enum SettingsTab: Int, CaseIterable {
    case general, people, balance, services, alerts, perf, privacy
    var symbol: String { ["slider.horizontal.3", "person.2", "timer", "square.grid.2x2", "bell", "cpu", "lock"][rawValue] }
    var titleKey: String { ["set.tab.general", "set.tab.people", "set.tab.balance", "set.tab.services", "set.tab.alerts", "set.tab.perf", "set.tab.privacy"][rawValue] }
}

/// Onglet affiché par les réglages : `showSettings(tab:)` le change aussi quand la fenêtre est déjà ouverte.
@MainActor
final class SettingsNav: ObservableObject {
    static let shared = SettingsNav()
    static let balance = SettingsTab.balance.rawValue
    static let people = SettingsTab.people.rawValue
    @Published var tab = 0
}

// MARK: - Briques

// fond de la fenêtre : `--chat` des maquettes ; groupes : `--fill` posé dessus
private let settingsBG = Theme.chat
private let cardBG = Theme.fill

private struct SGroup<Content: View>: View {
    var title: String?
    var footnote: String?
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title { Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.text2).padding(.init(top: 0, leading: 8, bottom: 7, trailing: 8)) }
            VStack(spacing: 0) { content }
                .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(cardBG))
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

private struct SDivider: View { var body: some View { Rectangle().fill(Theme.sep).frame(height: 0.5).padding(.leading, 14) } }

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
            ZStack(alignment: .leading) {
                DragRegion()
                HStack(spacing: 4) {
                    ForEach(SettingsTab.allCases, id: \.rawValue) { t in
                        VStack(spacing: 4) {
                            Image(systemName: t.symbol).font(.system(size: 17)).frame(height: 20)
                            Text(L.t(t.titleKey)).font(.system(size: 11)).lineLimit(1)
                        }
                        .foregroundStyle(tab == t.rawValue ? Color.primary : Theme.text2)
                        .frame(width: 80, height: 52)
                        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(tab == t.rawValue ? Theme.fill2 : .clear))
                        .contentShape(Rectangle())
                        .onTapGesture { nav.tab = t.rawValue }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(L.t(t.titleKey))
                        .accessibilityAddTraits(tab == t.rawValue ? [.isButton, .isSelected] : .isButton)
                    }
                }
                .padding(.leading, 82)
            }
            .frame(height: 78)
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.sep).frame(height: 0.5) }
            Group {
                switch SettingsTab(rawValue: tab) ?? .general {
                case .general: GeneralTab()
                case .people: PeopleTab(model: model)
                case .balance: BalanceTab(model: model)
                case .services: ServicesTab(model: model)
                case .alerts: AlertsTab(model: model)
                case .perf: PerfTab(model: model)
                case .privacy: PrivacyTab(model: model)
                }
            }
            .padding(.init(top: 20, leading: 20, bottom: 22, trailing: 20))
        }
        .frame(width: 680)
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
            SGroup(title: L.t("set.presence"), footnote: L.t("set.pres.note")) {
                SRow {
                    Text(L.t("set.show")).font(.system(size: 13))
                    Spacer(minLength: 8)
                    CapsuleSegmented(options: [("menubar", L.t("set.pres.menubar")), ("dock", L.t("set.pres.dock")), ("both", L.t("set.pres.both"))], selection: $iconMode, width: 310)
                }
                SDivider()
                SRow {
                    LabelBlock(title: L.t("set.badge"), subtitle: L.t("set.badge.sub"))
                    Spacer(minLength: 8)
                    PopupPill(options: [("count", L.t("set.badge.count")), ("dot", L.t("set.badge.dot")), ("none", L.t("set.badge.none"))], selection: $badge)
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
                                            .labelsHidden().toggleStyle(.switch).tint(Theme.green)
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
                            .font(.system(size: 13)).foregroundStyle(hiddenCount == 0 ? Theme.text2 : Color.primary)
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
                        .buttonStyle(CapsuleButtonStyle(height: 26, hPad: 12, tint: Theme.red)).font(.system(size: 12.5))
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
                                .background(Circle().fill(on ? Color.accentColor : Theme.fill))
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
                                    .fill(v == 0 ? Theme.fill2 : Color.accentColor)
                                    .opacity(v > 0 && !isToday ? 0.55 : 1)
                                    .frame(height: max(0.04, Double(v) / Double(peak)) * 56)
                            }
                            .frame(height: 56)
                            Text(FeedClock.initials[i]).font(.system(size: 10.5, weight: isToday ? .semibold : .regular)).foregroundStyle(isToday ? Color.primary : Theme.text3)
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
    var body: some View {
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
                                        .labelsHidden().toggleStyle(.switch).tint(Theme.green)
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
                .font(.system(size: 13)).lineLimit(1).foregroundStyle(value == nil ? Theme.text2 : Color.primary)
            Spacer(minLength: 8)
            if let value {
                let scale = Double(max(200 * 1_048_576, mem.values.max() ?? 1))
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.fill2)
                    GeometryReader { g in Capsule().fill(Color.accentColor).frame(width: g.size.width * min(1, Double(value) / scale)) }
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
    @AppStorage("allowMedia") private var media = true
    var body: some View {
        VStack(spacing: 20) {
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
