// SOCiALS — feuille « Ajouter un service » (C7 : verre de 720 px, rayon 26) et boîtes de dialogue communes.
import SwiftUI

/// Choix de la rangée de catégories de la feuille.
private enum AddFilter: Hashable { case all, messaging, social, work, video, apps }

struct AddSheet: View {
    @ObservedObject var model: AppModel
    @State private var query = ""
    @State private var filter: AddFilter = .all
    @State private var selection: ServiceDef?
    @State private var label = ""
    @State private var urlText = ""
    @State private var nameText = ""
    @State private var appURL: URL?
    @FocusState private var searchFocused: Bool

    private var tiles: [ServiceDef] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        var list: [ServiceDef]
        switch filter {
        case .all: list = Catalog.all
        case .messaging: list = Catalog.all.filter { $0.cat == .messaging }
        case .social: list = Catalog.all.filter { $0.cat == .social }
        case .work: list = Catalog.all.filter { $0.cat == .work }
        case .video: list = Catalog.all.filter { $0.cat == .video }
        case .apps: list = Catalog.all.filter { $0.isApp }
        }
        list = list.filter { q.isEmpty || $0.name.lowercased().contains(q) }
        if filter == .all, q.isEmpty || L.t("add.custom").lowercased().contains(q) { list.append(Catalog.custom) }
        if filter == .all || filter == .apps, q.isEmpty || L.t("add.customapp").lowercased().contains(q) { list.append(Catalog.customApp) }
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

    private func field(_ text: Binding<String>, _ placeholder: String) -> some View {
        TextField(placeholder, text: text)
            .textFieldStyle(.plain).font(.system(size: 13))
            .padding(.horizontal, 11).frame(width: 200, height: 30)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.fill))
    }

    private func formRow(_ title: String, _ hint: String?, minHeight: CGFloat = 48, _ content: some View) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13, weight: .semibold))
                if let hint { Text(hint).font(.system(size: 12)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 8)
            content
        }
        .frame(minHeight: minHeight)
    }

    @ViewBuilder private func tile(_ d: ServiceDef) -> some View {
        let on = selection?.key == d.key
        Button { selection = d } label: {
            VStack(spacing: 9) {
                if d.key == "custom" || d.key == "app" {
                    Image(systemName: d.key == "app" ? "macwindow" : "plus").font(.system(size: 16, weight: .medium)).foregroundStyle(Theme.text2)
                        .frame(width: 42, height: 42)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Theme.text3, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                } else {
                    ServiceTile(def: d, size: 42)
                }
                Text(title(d)).font(.system(size: 12)).lineLimit(1)
            }
            .frame(maxWidth: .infinity).frame(height: 92)
            .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(on ? Color.accentColor.opacity(0.2) : Theme.fill))
            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(Color.accentColor, lineWidth: on ? 2 : 0))
            .overlay(alignment: .topTrailing) {
                if d.isApp && d.key != "app" { Image(systemName: "arrow.up.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(Theme.text2).padding(8) }
            }
            .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title(d))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func appHint(_ s: ServiceDef) -> String {
        if let u = resolvedApp(s) { return L.t("add.app.found", AppLink.displayName(at: u), u.deletingLastPathComponent().lastPathComponent) }
        return s.key == "app" ? L.t("add.app.none") : L.t("add.app.missing", s.name)
    }

    /// `maxHeight` : place restante dans la fenêtre ; la grille se raccourcit (et défile) quand la fenêtre est basse.
    private func sheet(maxHeight: CGFloat) -> some View {
        let list = tiles
        let rows = max(1, (list.count + 4) / 5)
        let natural = min(296, CGFloat(rows) * 92 + CGFloat(rows - 1) * 10)
        // hauteur du reste de la feuille (titre, recherche, aide, formulaire, boutons) : la grille prend ce qui reste de la fenêtre
        let form: CGFloat = 52 + (selection?.needsURL == true ? 97 : 0) + (selection?.isApp == true ? 48.5 : 0)
        let overhead: CGFloat = 66 + 64 + (filter == .apps ? 46 : 0) + 22 + form + 50 + 20
        return VStack(alignment: .leading, spacing: 0) {
            Text(L.t("add.title")).font(.system(size: 19, weight: .bold)).tracking(-0.2)
            Text(L.t("add.sub")).font(.system(size: 12.5)).foregroundStyle(Theme.text2).padding(.top, 3)
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(Theme.text3)
                    TextField(L.t("add.search"), text: $query).textFieldStyle(.plain).font(.system(size: 12.5)).focused($searchFocused)
                }
                .padding(.horizontal, 12).frame(height: 34)
                .background(Capsule().fill(Theme.fill))
                CapsuleSegmented(options: [(AddFilter.all, L.t("add.all")), (.messaging, L.t("cat.messaging")), (.social, L.t("cat.social")),
                                           (.work, L.t("cat.work")), (.video, L.t("cat.video")), (.apps, L.t("cat.apps"))],
                                 selection: $filter, font: 12.5, hPad: 11)
            }
            .padding(.top, 16).padding(.bottom, 14)
            ScrollView(.vertical, showsIndicators: false) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 10) {
                    ForEach(list) { tile($0) }
                }
            }
            .frame(height: min(natural, max(92, maxHeight - overhead)))
            if filter == .apps {
                brandText(L.t("add.apps.help")).font(.system(size: 12)).foregroundStyle(Theme.text2).lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true).padding(.init(top: 12, leading: 4, bottom: 0, trailing: 4))
            }
            VStack(spacing: 0) {
                if selection?.needsURL == true {
                    formRow(L.t("add.name"), nil, field($nameText, ""))
                    Rectangle().fill(Theme.sep).frame(height: 0.5)
                    formRow(L.t("add.url"), L.t("add.url.hint"), field($urlText, "https://"))
                    Rectangle().fill(Theme.sep).frame(height: 0.5)
                }
                if let s = selection, s.isApp {
                    formRow(L.t("add.app"), appHint(s), Button(L.t("add.app.choose")) { if let u = AppLink.choose() { appURL = u } }
                        .buttonStyle(CapsuleButtonStyle(height: 28, hPad: 12, fill: Theme.fill2)).font(.system(size: 12.5)))
                    Rectangle().fill(Theme.sep).frame(height: 0.5)
                }
                formRow(L.t("add.label"), L.t("add.label.hint"), minHeight: 52, field($label, L.t("add.label.ph")))
            }
            .padding(.horizontal, 14).padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.fill))
            .padding(.top, 14)
            HStack(spacing: 10) {
                Spacer()
                Button(L.t("add.cancel")) { close() }.buttonStyle(CapsuleButtonStyle(height: 32, hPad: 16)).keyboardShortcut(.cancelAction)
                Button(selection.map { L.t("add.confirm", title($0)) } ?? L.t("add.confirm.none")) { add() }
                    .buttonStyle(CapsuleButtonStyle(prominent: true, height: 32, hPad: 16)).keyboardShortcut(.defaultAction).disabled(!canAdd).opacity(canAdd ? 1 : 0.5)
            }
            .padding(.top, 18)
        }
        .padding(.init(top: 24, leading: 24, bottom: 20, trailing: 24))
        .frame(width: 720)
        .glass(radius: 26, strong: true)
    }

    var body: some View {
        ZStack(alignment: .top) {
            GeometryReader { g in
                let left = M.contentLeft(hidden: model.sidebarHidden, compact: model.compact)
                Scrim(hole: model.accounts.isEmpty ? nil : CGRect(x: left, y: M.top, width: max(0, g.size.width - left - M.gap), height: max(0, g.size.height - M.top - M.gap))) { close() }
            }
            .ignoresSafeArea()
            GeometryReader { g in sheet(maxHeight: max(300, g.size.height - 30 - 14)).padding(.top, 30).frame(maxWidth: .infinity, alignment: .top) }
        }
        .onAppear { query = ""; filter = .all; selection = nil; label = ""; urlText = ""; nameText = ""; appURL = nil; searchFocused = true }
        .onChange(of: selection?.key) { _, _ in appURL = nil }
        .task {
            // essais sans clic : SOCIALS_ADD_SELECT=<clé du service> présélectionne sa pastille ; SOCIALS_ADD_FILTER=apps ouvre « Applis du Mac »
            if let k = ProcessInfo.processInfo.environment["SOCIALS_ADD_SELECT"] { selection = Catalog.all.first { $0.key == k } ?? (k == "app" ? Catalog.customApp : nil) }
            if ProcessInfo.processInfo.environment["SOCIALS_ADD_FILTER"] == "apps" { filter = .apps }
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

    /// « Renommer… » d'une personne : le nom ne vaut que dans SOCiALS (un champ vide rend le nom reçu).
    static func renamePerson(current: String) -> String? {
        let a = NSAlert()
        a.messageText = L.t("people.rename.title")
        a.informativeText = L.t("people.rename.text")
        a.addButton(withTitle: L.t("common.rename"))
        a.addButton(withTitle: L.t("common.cancel"))
        let f = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        f.stringValue = current
        a.accessoryView = f
        a.window.initialFirstResponder = f
        return a.runCenteredOnAppWindow() == .alertFirstButtonReturn ? f.stringValue.trimmingCharacters(in: .whitespaces) : nil
    }

    /// Choisir un élément d'une liste (« Regrouper avec… ») : l'indice choisi, ou nil.
    static func choose(title: String, text: String, options: [String], button: String) -> Int? {
        guard !options.isEmpty else { return nil }
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.addButton(withTitle: button)
        a.addButton(withTitle: L.t("common.cancel"))
        let pop = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 260, height: 26), pullsDown: false)
        pop.addItems(withTitles: options)
        a.accessoryView = pop
        return a.runCenteredOnAppWindow() == .alertFirstButtonReturn ? pop.indexOfSelectedItem : nil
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

/// Voile derrière la feuille : une vue AppKit, pour passer au-dessus des vues du panneau. `hole` laisse libre la carte de contenu
/// (repère depuis le haut gauche, coins arrondis), que voile `WebHostView` lui-même : un seul voile partout, aux coins de la carte.
struct Scrim: NSViewRepresentable {
    var hole: CGRect? = nil
    var holeRadius: CGFloat = M.cardRadius
    var onTap: () -> Void
    final class V: NSView {
        var onTap: (() -> Void)?
        var hole: CGRect? { didSet { needsLayout = true } }
        var holeRadius: CGFloat = 0
        override func mouseDown(with event: NSEvent) { onTap?() }
        override var wantsUpdateLayer: Bool { true }
        override func updateLayer() { layer?.backgroundColor = Theme.scrimNS.cgColor }   // 34 % en sombre, 22 % en clair
        override func layout() {
            super.layout()
            guard let h = hole else { layer?.mask = nil; return }
            let r = CGRect(x: h.minX, y: bounds.height - h.maxY, width: h.width, height: h.height)   // repère du calque : origine en bas
            let path = CGMutablePath(); path.addRect(bounds); path.addRoundedRect(in: r, cornerWidth: holeRadius, cornerHeight: holeRadius)
            let m = CAShapeLayer(); m.frame = bounds; m.path = path; m.fillRule = .evenOdd
            layer?.mask = m
        }
    }
    func makeNSView(context: Context) -> V {
        let v = V(); v.wantsLayer = true
        v.onTap = onTap; v.hole = hole; v.holeRadius = holeRadius; return v
    }
    func updateNSView(_ v: V, context: Context) { v.onTap = onTap; v.holeRadius = holeRadius; v.hole = hole }
}
