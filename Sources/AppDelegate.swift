// SOCiALS — cycle de vie, fenêtres, menus de l'appli, essais sans fenêtre au premier plan (`--silent`, `--capture`).
import AppKit
import SwiftUI
import UserNotifications

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    static var shared: AppDelegate?
    var mainWindow: NSWindow?
    private var settingsWindow: NSWindow?
    private var serviceMenu = NSMenu()
    private var sidebarItem: NSMenuItem?
    private let args = CommandLine.arguments

    private func arg(_ name: String) -> String? {
        guard let i = args.firstIndex(of: name), args.indices.contains(i + 1) else { return nil }
        return args[i + 1]
    }
    private var silent: Bool { args.contains("--silent") }

    // MARK: lancement

    func applicationWillFinishLaunching(_ n: Notification) {
        AppDelegate.shared = self
        Prefs.register()
        UserDefaults.standard.register(defaults: ["autoUpdate": true])
        if let a = arg("--appearance") { NSApp.appearance = NSAppearance(named: a == "light" ? .aqua : .darkAqua) }
        if let l = arg("--lang") { UserDefaults.standard.set(l, forKey: "lang") }
        NSApp.setActivationPolicy(IconMode.current.showsDock ? .regular : .accessory)
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        if Bundle.main.bundleURL.pathExtension == "app" { UNUserNotificationCenter.current().delegate = NotifierDelegate.shared }
        buildMenus()
        if args.contains("--collapsed") { AppModel.shared.compact = true }
        if args.contains("--expanded") { AppModel.shared.compact = false }
        if args.contains("--hidden") { AppModel.shared.sidebarHidden = true }
        if args.contains("--shown") { AppModel.shared.sidebarHidden = false }
        AppModel.shared.load()
        Presence.shared.openMain = { [weak self] in self?.openMainWindow() }
        Presence.shared.apply()

        let engine = UpdateEngine.shared
        engine.configure(repo: "SOCiALS", lang: { L.lang }, brandName: "SOCiALS")
        engine.autoInstall = { UserDefaults.standard.bool(forKey: "autoUpdate") }
        if !Browser.isDev { engine.start() }
        engine.installAppMenuItem()

        let wantsCapture = arg("--capture") != nil || arg("--capture-settings") != nil || arg("--capture-about") != nil || arg("--hittest") != nil
        if wantsCapture { runCaptures() }
        else if !silent && !launchedAsLoginItem { openMainWindow() }
    }

    /// Au démarrage de la session, l'appli reste dans la barre de menus sans ouvrir de fenêtre.
    private var launchedAsLoginItem: Bool {
        guard let e = NSAppleEventManager.shared().currentAppleEvent else { return false }
        return e.eventID == AEEventID(kAEOpenApplication)
            && e.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        Presence.shared.showMain(); return false
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ n: Notification) { AppModel.shared.save() }

    // MARK: fenêtres

    func openMainWindow() {
        let first = mainWindow == nil
        if first { mainWindow = makeMainWindow() }
        guard let w = mainWindow else { return }
        Presence.shared.mainWindow = w
        if first { w.socleCenter() }
        if silent { w.orderBack(nil) } else { NSApp.activate(ignoringOtherApps: true); w.makeKeyAndOrderFront(nil) }
    }

    private func makeMainWindow() -> NSWindow {
        let d = UserDefaults.standard
        var size = NSSize(width: 1040, height: 640)
        if d.double(forKey: "winW") > 0 { size = NSSize(width: d.double(forKey: "winW"), height: d.double(forKey: "winH")) }
        if let screen = NSScreen.main { size = NSSize(width: min(size.width, screen.visibleFrame.width), height: min(size.height, screen.visibleFrame.height)) }
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        w.title = "SOCiALS"
        w.titleVisibility = .hidden
        w.titlebarAppearsTransparent = true
        w.toolbar = NSToolbar(identifier: "main")      // barre vide : donne à la fenêtre la hauteur de barre de 52 px des maquettes
        w.toolbarStyle = .unified
        w.titlebarSeparatorStyle = .none
        w.isReleasedWhenClosed = false
        w.minSize = NSSize(width: 860, height: 520)
        w.delegate = self
        let host = NSHostingController(rootView: RootView())
        host.sizingOptions = []
        w.contentViewController = host
        w.setContentSize(size)
        return w
    }

    func windowDidResize(_ n: Notification) {
        guard let w = n.object as? NSWindow, w === mainWindow, !w.isMiniaturized else { return }
        UserDefaults.standard.set(w.contentLayoutRect.width, forKey: "winW")
        UserDefaults.standard.set(w.contentLayoutRect.height + (w.frame.height - w.contentLayoutRect.height), forKey: "winH")
    }

    func showSettings(tab: Int = 0) {
        if settingsWindow == nil {
            let host = NSHostingController(rootView: SettingsView(tab: tab))
            host.sizingOptions = []
            let w = NSWindow(contentViewController: host)
            w.styleMask = [.titled, .closable, .fullSizeContentView]
            w.title = L.t("menu.settings")
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.toolbar = NSToolbar(identifier: "settings")
            w.toolbarStyle = .unified
            w.titlebarSeparatorStyle = .none
            w.isReleasedWhenClosed = false
            let h = host.view.fittingSize.height
            w.setFrame(NSRect(x: 0, y: 0, width: 520, height: h > 100 ? h : 600), display: false)
            settingsWindow = w
            if settingsHeight > 100 { fitSettings(height: settingsHeight) }
            w.updaterCenter()
        }
        guard let w = settingsWindow else { return }
        if silent { w.orderBack(nil) } else { NSApp.activate(ignoringOtherApps: true); w.makeKeyAndOrderFront(nil) }
    }

    /// Hauteur des réglages = celle de l'onglet affiché ; le haut de la fenêtre reste en place.
    private var settingsHeight: CGFloat = 0
    func fitSettings(height h: CGFloat) {
        guard h > 100 else { return }
        settingsHeight = h
        guard let w = settingsWindow else { return }
        let f = w.frame
        w.setFrame(NSRect(x: f.minX, y: f.maxY - h, width: 520, height: h), display: true)
    }

    // MARK: essais sans fenêtre au premier plan

    private func runCaptures() {
        if arg("--capture") != nil || arg("--hittest") != nil { openMainWindow() }
        if args.contains("--add") { AppModel.shared.showAdd = true }
        if arg("--capture-settings") != nil { showSettings(tab: Int(arg("--tab") ?? "0") ?? 0) }
        DispatchQueue.main.asyncAfter(deadline: .now() + (Double(arg("--wait") ?? "") ?? 3.5)) { [self] in
            if let spec = arg("--hittest") { printHit(spec) }
            snapshot(arg("--capture").flatMap { _ in mainWindow }, to: arg("--capture")) { [self] in
                snapshot(arg("--capture-settings").flatMap { _ in settingsWindow }, to: arg("--capture-settings")) { [self] in
                    if let p = arg("--capture-about") {
                        let w = About.makeWindow(); w.orderBack(nil)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.snapshot(w, to: p) { NSApp.terminate(nil) } }
                    } else { NSApp.terminate(nil) }
                }
            }
        }
    }

    /// `--hittest "x,y;x,y"` (depuis le coin haut gauche de la fenêtre) : quelle vue recevrait le clic à ce point.
    private func printHit(_ spec: String) {
        guard let w = mainWindow, let root = w.contentView?.superview else { print("hit: pas de fenêtre"); return }
        for part in spec.split(separator: ";") {
            let xy = part.split(separator: ",").compactMap { Double($0) }
            guard xy.count == 2 else { continue }
            var chain: [String] = []
            var v = root.hitTest(NSPoint(x: xy[0], y: w.frame.height - xy[1]))
            while let c = v, chain.count < 4 {
                let f = c.convert(c.bounds, to: nil)
                chain.append("\(type(of: c)) [\(Int(f.minX)),\(Int(w.frame.height - f.maxY))  \(Int(f.width))×\(Int(f.height))]"); v = c.superview
            }
            print("hit \(part) : \(chain.joined(separator: " < "))")
        }
    }

    /// Image de la fenêtre sans la mettre au premier plan : la vue WebKit, qui ne se dessine pas hors écran, est ajoutée par son propre instantané.
    private func snapshot(_ w: NSWindow?, to path: String?, then done: @escaping () -> Void) {
        guard let w, let path,
              let cg = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(w.windowNumber), [.boundsIgnoreFraming, .bestResolution]) else { done(); return }
        let base = NSImage(cgImage: cg, size: w.frame.size)
        func write(_ img: NSImage) {
            if let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) { try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path)) }
            done()
        }
        guard let wv = AppModel.shared.selected?.webView, wv.window === w, !wv.isHidden, !AppModel.shared.showAdd else { write(base); return }
        wv.takeSnapshot(with: nil) { snap, _ in
            let out = NSImage(size: w.frame.size, flipped: false) { rect in
                base.draw(in: rect)
                if let snap { snap.draw(in: wv.convert(wv.bounds, to: nil)) }
                return true
            }
            write(out)
        }
    }

    // MARK: menus

    private func item(_ title: String, _ sel: Selector?, _ key: String = "", mods: NSEvent.ModifierFlags = .command, target: AnyObject? = nil) -> NSMenuItem {
        let it = NSMenuItem(title: title, action: sel, keyEquivalent: key)
        it.keyEquivalentModifierMask = mods
        it.target = target
        return it
    }
    private func menu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let top = NSMenuItem(); let m = NSMenu(title: title); items.forEach { m.addItem($0) }; top.submenu = m; return top
    }

    func buildMenus() {
        let me = self
        let main = NSMenu()
        main.addItem(menu("SOCiALS", [
            item(L.t("menu.about"), #selector(openAbout), target: me),
            .separator(),
            item(L.t("menu.settings"), #selector(openSettings), ",", target: me),
            .separator(),
            item(L.t("menu.hide"), #selector(NSApplication.hide(_:)), "h"),
            item(L.t("menu.hideothers"), #selector(NSApplication.hideOtherApplications(_:)), "h", mods: [.command, .option]),
            item(L.t("menu.showall"), #selector(NSApplication.unhideAllApplications(_:))),
            .separator(),
            item(L.t("menu.quit"), #selector(NSApplication.terminate(_:)), "q"),
        ]))
        main.addItem(menu(L.t("menu.file"), [
            item(L.t("menu.add"), #selector(addService), "n", target: me),
            .separator(),
            item(L.t("menu.close"), #selector(NSWindow.performClose(_:)), "w"),
        ]))
        main.addItem(menu(L.t("menu.edit"), [
            item(L.t("edit.undo"), Selector(("undo:")), "z"),
            item(L.t("edit.redo"), Selector(("redo:")), "z", mods: [.command, .shift]),
            .separator(),
            item(L.t("edit.cut"), #selector(NSText.cut(_:)), "x"),
            item(L.t("edit.copy"), #selector(NSText.copy(_:)), "c"),
            item(L.t("edit.paste"), #selector(NSText.paste(_:)), "v"),
            item(L.t("edit.selectall"), #selector(NSText.selectAll(_:)), "a"),
        ]))
        let side = item(L.t("view.sidebar.hide"), #selector(toggleSidebar), "s", mods: [.command, .option], target: me)
        sidebarItem = side
        main.addItem(menu(L.t("menu.view"), [
            side,
            .separator(),
            item(L.t("view.reload"), #selector(reload), "r", target: me),
            item(L.t("view.back"), #selector(goBack), "[", target: me),
            item(L.t("view.forward"), #selector(goForward), "]", target: me),
            .separator(),
            item(L.t("view.zoomin"), #selector(zoomIn), "+", target: me),
            item(L.t("view.zoomout"), #selector(zoomOut), "-", target: me),
            item(L.t("view.zoomreset"), #selector(zoomReset), "0", target: me),
            .separator(),
            item(L.t("view.fullscreen"), #selector(NSWindow.toggleFullScreen(_:)), "f", mods: [.command, .control]),
        ]))
        let svc = menu(L.t("menu.service"), [])
        serviceMenu = svc.submenu!
        serviceMenu.delegate = me
        main.addItem(svc)
        let win = menu(L.t("menu.window"), [
            item(L.t("win.minimize"), #selector(NSWindow.performMiniaturize(_:)), "m"),
            item(L.t("win.zoom"), #selector(NSWindow.performZoom(_:))),
        ])
        main.addItem(win)
        NSApp.windowsMenu = win.submenu
        NSApp.mainMenu = main
        menuNeedsUpdate(serviceMenu)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === serviceMenu else { return }
        let model = AppModel.shared
        menu.removeAllItems()
        menu.addItem(item(L.t("svc.goto"), #selector(quickSwitch), "k", target: self))
        menu.addItem(item(L.t("svc.next"), #selector(nextService), "\t", mods: .control, target: self))
        menu.addItem(item(L.t("svc.prev"), #selector(previousService), "\t", mods: [.control, .shift], target: self))
        menu.addItem(.separator())
        for (i, a) in model.ordered.prefix(9).enumerated() {
            let it = item(a.displayName + (a.label.isEmpty ? "" : " · \(a.label)"), #selector(pickNumbered(_:)), "\(i + 1)", target: self)
            it.tag = i
            it.state = model.selectedID == a.id ? .on : .off
            menu.addItem(it)
        }
        if !model.ordered.isEmpty { menu.addItem(.separator()) }
        let dnd = item(L.t("svc.dnd"), #selector(toggleDND), "d", mods: [.command, .option], target: self)
        dnd.state = model.dnd ? .on : .off
        menu.addItem(dnd)
        menu.addItem(item(L.t("svc.sleepthis"), #selector(sleepThis), target: self))
        menu.addItem(item(L.t("svc.sleepidle"), #selector(sleepIdle), target: self))
    }

    func validateMenuItem(_ it: NSMenuItem) -> Bool {
        if it === sidebarItem { it.title = L.t(AppModel.shared.sidebarHidden ? "view.sidebar.show" : "view.sidebar.hide") }
        if [#selector(reload), #selector(goBack), #selector(goForward), #selector(zoomIn), #selector(zoomOut), #selector(zoomReset), #selector(sleepThis)].contains(it.action ?? Selector(("")))
        { return AppModel.shared.selected != nil }
        return true
    }

    // MARK: actions

    @objc private func openAbout() { About.show() }
    @objc private func openSettings() { showSettings() }
    @objc private func addService() { Presence.shared.showMain(); withAnimation(.spring(response: 0.35, dampingFraction: 1)) { AppModel.shared.showAdd = true } }
    @objc private func toggleSidebar() { AppModel.shared.toggleSidebar() }
    @objc private func reload() { AppModel.shared.selected?.reload() }
    @objc private func goBack() { AppModel.shared.selected?.back() }
    @objc private func goForward() { AppModel.shared.selected?.forward() }
    @objc private func zoomIn() { if let s = AppModel.shared.selected { s.setZoom(s.zoom + 0.1) } }
    @objc private func zoomOut() { if let s = AppModel.shared.selected { s.setZoom(s.zoom - 0.1) } }
    @objc private func zoomReset() { AppModel.shared.selected?.setZoom(1) }
    @objc private func quickSwitch() { Presence.shared.showMain(); AppModel.shared.showQuick = true }
    @objc private func nextService() { AppModel.shared.selectNext(1) }
    @objc private func previousService() { AppModel.shared.selectNext(-1) }
    @objc private func pickNumbered(_ s: NSMenuItem) { AppModel.shared.selectIndex(s.tag); Presence.shared.showMain() }
    @objc private func toggleDND() { AppModel.shared.dnd.toggle() }
    @objc private func sleepThis() { AppModel.shared.selected?.hibernate() }
    @objc private func sleepIdle() { AppModel.shared.hibernateIdle() }
}
