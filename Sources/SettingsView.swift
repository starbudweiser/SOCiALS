// SOCiALS — réglages (maquette 5) : Général, Services, Alertes, Performances, Vie privée.
import Combine
import ServiceManagement
import SwiftUI

private enum SettingsTab: Int, CaseIterable {
    case general, services, alerts, perf, privacy
    var symbol: String { ["slider.horizontal.3", "square.grid.2x2", "bell", "cpu", "lock"][rawValue] }
    var titleKey: String { ["set.tab.general", "set.tab.services", "set.tab.alerts", "set.tab.perf", "set.tab.privacy"][rawValue] }
}

// MARK: - Briques

private let settingsBG = Theme.dyn(dark: NSColor(srgbRed: 0x25 / 255, green: 0x25 / 255, blue: 0x27 / 255, alpha: 1), light: NSColor(srgbRed: 0xec / 255, green: 0xec / 255, blue: 0xef / 255, alpha: 1))
private let cardBG = Theme.dyn(dark: NSColor(srgbRed: 0x30 / 255, green: 0x30 / 255, blue: 0x33 / 255, alpha: 1), light: .white)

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

private struct SDivider: View { var body: some View { Rectangle().fill(Theme.sep).frame(height: 0.5) } }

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
    @State var tab: Int = 0

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottom) {
                VisualEffect(material: .headerView, blending: .withinWindow)
                DragRegion()
                HStack(spacing: 2) {
                    ForEach(SettingsTab.allCases, id: \.rawValue) { t in
                        VStack(spacing: 4) {
                            Image(systemName: t.symbol).font(.system(size: 17)).frame(height: 20)
                            Text(L.t(t.titleKey)).font(.system(size: 11)).lineLimit(1)
                        }
                        .foregroundStyle(tab == t.rawValue ? Color.primary : Theme.text2)
                        .frame(width: 74, height: 52)
                        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(tab == t.rawValue ? Theme.fill2 : .clear))
                        .contentShape(Rectangle())
                        .onTapGesture { tab = t.rawValue }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(L.t(t.titleKey))
                        .accessibilityAddTraits(tab == t.rawValue ? [.isButton, .isSelected] : .isButton)
                    }
                }
                .padding(.leading, 40).padding(.bottom, 8)
            }
            .frame(height: 78)
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.sep).frame(height: 0.5) }
            Group {
                switch SettingsTab(rawValue: tab) ?? .general {
                case .general: GeneralTab()
                case .services: ServicesTab(model: model)
                case .alerts: AlertsTab(model: model)
                case .perf: PerfTab(model: model)
                case .privacy: PrivacyTab(model: model)
                }
            }
            .padding(.init(top: 20, leading: 20, bottom: 22, trailing: 20))
        }
        .frame(width: 520)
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
                    CapsuleSegmented(options: [("menubar", L.t("set.pres.menubar")), ("dock", L.t("set.pres.dock")), ("both", L.t("set.pres.both"))], selection: $iconMode)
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
                    LabelBlock(title: L.t("set.sidebar"), subtitle: L.t("set.sidebar.sub"))
                    Spacer(minLength: 8)
                    CapsuleSegmented(options: [(false, L.t("set.sidebar.full")), (true, L.t("set.sidebar.icons"))],
                                     selection: Binding(get: { model.compact }, set: { v in withAnimation(.spring(response: 0.38, dampingFraction: 1)) { model.compact = v } }))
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
                        .buttonStyle(CapsuleButtonStyle(height: 26)).font(.system(size: 12.5))
                }
            }
        }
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
                    }.buttonStyle(CapsuleButtonStyle(height: 26)).font(.system(size: 12.5))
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
                    }.buttonStyle(CapsuleButtonStyle(height: 26)).font(.system(size: 12.5))
                    Spacer()
                }
            }
        }
    }
}
