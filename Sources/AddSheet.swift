// SOCiALS — feuille « Ajouter un service » (maquette 3) et boîtes de dialogue communes.
import SwiftUI

struct AddSheet: View {
    @ObservedObject var model: AppModel
    @State private var query = ""
    @State private var cat: Category? = nil
    @State private var selection: ServiceDef?
    @State private var label = ""
    @State private var urlText = ""
    @State private var nameText = ""
    @State private var appURL: URL?
    @FocusState private var searchFocused: Bool

    private var tiles: [ServiceDef] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        var list = Catalog.all.filter { (cat == nil || $0.cat == cat) && (q.isEmpty || $0.name.lowercased().contains(q)) }
        if cat == nil || cat == .other {
            if q.isEmpty || L.t("add.custom").lowercased().contains(q) { list.append(Catalog.custom) }
            if q.isEmpty || L.t("add.customapp").lowercased().contains(q) { list.append(Catalog.customApp) }
        }
        return list
    }

    private func title(_ d: ServiceDef) -> String {
        d.key == "custom" ? L.t("add.custom") : d.key == "app" ? L.t("add.customapp") : d.name
    }

    /// Appli à lancer : celle choisie, sinon celle que le Mac a pour l'identifiant du service (Signal Desktop).
    private func resolvedApp(_ s: ServiceDef) -> URL? {
        appURL ?? s.bundleID.flatMap { AppLink.installed(bundleID: $0) }
    }

    private var canAdd: Bool {
        guard let s = selection else { return false }
        if s.isApp { return s.key != "app" || appURL != nil }
        return !s.needsURL || AppModel.normalized(urlText) != nil
    }

    private func close() { withAnimation(.spring(response: 0.3, dampingFraction: 1)) { model.showAdd = false } }

    private func add() {
        guard let s = selection, canAdd else { return }
        model.add(def: s, label: label, url: s.needsURL ? urlText : nil, name: s.needsURL ? nameText : nil, appURL: appURL)
        close()
    }

    private var inputFill: Color { Theme.dyn(dark: NSColor(white: 0, alpha: 0.28), light: NSColor(white: 0, alpha: 0.06)) }

    private func field(_ text: Binding<String>, _ placeholder: String) -> some View {
        TextField(placeholder, text: text)
            .textFieldStyle(.plain).font(.system(size: 13))
            .padding(.horizontal, 11).frame(width: 190, height: 30)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(inputFill))
    }

    private func formRow(_ title: String, _ hint: String?, _ content: some View) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13, weight: .semibold))
                if let hint { Text(hint).font(.system(size: 12)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 8)
            content
        }
    }

    @ViewBuilder private func tile(_ d: ServiceDef) -> some View {
        let on = selection?.key == d.key
        Button { selection = d } label: {
            VStack(spacing: 9) {
                if d.key == "custom" || d.key == "app" {
                    Image(systemName: d.key == "app" ? "macwindow" : "plus").font(.system(size: 18, weight: .medium)).foregroundStyle(Theme.text2)
                        .frame(width: 44, height: 44)
                        .background(RoundedRectangle(cornerRadius: 44 * 0.27, style: .continuous).strokeBorder(Theme.fill2, lineWidth: 1.5))
                } else {
                    ServiceTile(def: d, size: 44)
                }
                Text(title(d)).font(.system(size: 12)).lineLimit(1)
            }
            .frame(maxWidth: .infinity).frame(height: 92)
            .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(on ? Color.accentColor.opacity(0.2) : Theme.fill))
            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(Color.accentColor, lineWidth: on ? 2 : 0))
            .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title(d))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func appHint(_ s: ServiceDef) -> String {
        if let u = resolvedApp(s) { return L.t("add.app.found", AppLink.displayName(at: u)) }
        return s.key == "app" ? L.t("add.app.none") : L.t("add.app.missing", s.name)
    }

    private var sheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L.t("add.title")).font(.system(size: 19, weight: .bold)).tracking(-0.2)
            Text(L.t("add.sub")).font(.system(size: 12.5)).foregroundStyle(Theme.text2).padding(.top, 3)
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(Theme.text2)
                    TextField(L.t("add.search"), text: $query).textFieldStyle(.plain).font(.system(size: 13)).focused($searchFocused)
                }
                .padding(.horizontal, 13).pill(height: 34)
                CapsuleSegmented(options: [(Category?.none, L.t("add.all")), (Category?.some(.messaging), L.t("cat.messaging")), (Category?.some(.social), L.t("cat.social")),
                                           (Category?.some(.work), L.t("cat.work")), (Category?.some(.video), L.t("cat.video"))],
                                 selection: $cat, font: 12.5, hPad: 13)
            }
            .padding(.top, 16).padding(.bottom, 14)
            ScrollView(.vertical, showsIndicators: false) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 10) {
                    ForEach(tiles) { tile($0) }
                }
            }
            .frame(height: 296)
            VStack(spacing: 10) {
                if selection?.needsURL == true {
                    formRow(L.t("add.name"), nil, field($nameText, ""))
                    formRow(L.t("add.url"), L.t("add.url.hint"), field($urlText, "https://"))
                }
                if let s = selection, s.isApp {
                    formRow(L.t("add.app"), appHint(s), Button(L.t("add.app.choose")) { if let u = AppLink.choose() { appURL = u } }
                        .buttonStyle(CapsuleButtonStyle(height: 28)).font(.system(size: 12.5)))
                }
                formRow(L.t("add.label"), L.t("add.label.hint"), field($label, L.t("add.label.ph")))
            }
            .padding(.horizontal, 14).padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.fill))
            .padding(.top, 16)
            HStack(spacing: 10) {
                Spacer()
                Button(L.t("add.cancel")) { close() }.buttonStyle(CapsuleButtonStyle()).keyboardShortcut(.cancelAction)
                Button(selection.map { L.t("add.confirm", title($0)) } ?? L.t("add.confirm.none")) { add() }
                    .buttonStyle(CapsuleButtonStyle(prominent: true)).keyboardShortcut(.defaultAction).disabled(!canAdd).opacity(canAdd ? 1 : 0.5)
            }
            .padding(.top, 18)
        }
        .padding(.init(top: 24, leading: 24, bottom: 20, trailing: 24))
        .frame(width: 700)
        .background(VisualEffect(material: .sheet, blending: .withinWindow))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.35), radius: 30, y: 14)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Scrim { close() }.ignoresSafeArea()
            sheet.padding(.top, 30)
        }
        .onAppear { query = ""; cat = nil; selection = nil; label = ""; urlText = ""; nameText = ""; appURL = nil; searchFocused = true }
        .onChange(of: selection?.key) { _, _ in appURL = nil }
        .task {
            // essais sans clic : SOCIALS_ADD_SELECT=<clé du service> présélectionne sa pastille
            if let k = ProcessInfo.processInfo.environment["SOCIALS_ADD_SELECT"] { selection = Catalog.all.first { $0.key == k } ?? (k == "app" ? Catalog.customApp : nil) }
        }
    }
}

@MainActor
enum Dialogs {
    static func confirm(title: String, text: String, button: String) -> Bool {
        let a = NSAlert()
        a.alertStyle = .warning
        a.messageText = title
        a.informativeText = text
        a.addButton(withTitle: button)
        a.addButton(withTitle: L.t("common.cancel"))
        a.buttons.first?.hasDestructiveAction = true
        return a.runCenteredOnAppWindow() == .alertFirstButtonReturn
    }

    static func rename(current: String, account: Account) -> String? {
        let a = NSAlert()
        a.messageText = L.t("ren.title")
        a.informativeText = L.t("ren.text")
        a.addButton(withTitle: L.t("common.rename"))
        a.addButton(withTitle: L.t("common.cancel"))
        let f = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        f.stringValue = current
        f.placeholderString = L.t("add.label.ph")
        a.accessoryView = f
        a.window.initialFirstResponder = f
        return a.runCenteredOnAppWindow() == .alertFirstButtonReturn ? f.stringValue.trimmingCharacters(in: .whitespaces) : nil
    }
}

/// Voile derrière la feuille : une vue AppKit, pour passer au-dessus de la vue WebKit (qui, sinon, resterait devant).
struct Scrim: NSViewRepresentable {
    var onTap: () -> Void
    final class V: NSView {
        var onTap: (() -> Void)?
        override func mouseDown(with event: NSEvent) { onTap?() }
    }
    func makeNSView(context: Context) -> V {
        let v = V(); v.wantsLayer = true
        v.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.34).cgColor
        v.onTap = onTap; return v
    }
    func updateNSView(_ v: V, context: Context) { v.onTap = onTap }
}
