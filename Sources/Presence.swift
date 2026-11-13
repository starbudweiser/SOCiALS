// SOCiALS — présence de l'appli : barre de menus (par défaut), Dock, ou les deux (maquette 4).
// Avec la barre de menus, fermer la fenêtre ne quitte pas l'appli : les services continuent en arrière-plan.
// Jamais de `statusItem.menu` : le menu s'ouvre sous l'icône par `socleShow` (règle Socle « Menu de la barre de menus »).
import AppKit
import SwiftUI

enum IconMode: String {
    case dock, menubar, both
    var showsDock: Bool { self != .menubar }
    var showsMenuBar: Bool { self != .dock }
    static var current: IconMode { IconMode(rawValue: UserDefaults.standard.string(forKey: "iconMode") ?? "") ?? .menubar }
}

@MainActor
final class Presence: NSObject {
    static let shared = Presence()
    private var item: NSStatusItem?
    var mainWindow: NSWindow?
    var openMain: (() -> Void)?

    // MARK: politique d'activation et icône

    func apply() {
        let m = IconMode.current
        let wanted: NSApplication.ActivationPolicy = m.showsDock ? .regular : .accessory
        if NSApp.activationPolicy() != wanted { NSApp.setActivationPolicy(wanted) }
        if m.showsMenuBar { installItem() } else { removeItem() }
        refresh()
    }

    private func installItem() {
        guard item == nil, !(CommandLine.arguments.contains("--silent") && !CommandLine.arguments.contains("--status")) else { return }
        let it = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        it.menu = nil
        it.button?.target = self
        it.button?.action = #selector(statusClicked)
        it.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        it.button?.imagePosition = .imageLeading
        item = it
    }

    private func removeItem() {
        if let it = item { NSStatusBar.system.removeStatusItem(it) }
        item = nil
    }

    /// Icône (atténuée en « Ne pas déranger ») et total des non lus à sa droite, selon la préférence de pastille.
    func refresh() {
        let model = AppModel.shared
        let d = UserDefaults.standard
        let style = d.string(forKey: "badgeStyle") ?? "count"
        let n = model.badgeCount
        if let b = item?.button {
            b.image = Self.silhouette(22, alpha: model.dnd ? 0.45 : 1)
            let tint = NSColor.labelColor.withAlphaComponent(model.dnd ? 0.45 : 1)
            switch style {
            case "count" where n > 0:
                b.attributedTitle = NSAttributedString(string: " \(n)", attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium), .foregroundColor: tint])
            case "dot" where n > 0:
                b.attributedTitle = NSAttributedString(string: " ●", attributes: [.font: NSFont.systemFont(ofSize: 8), .foregroundColor: NSColor.systemRed, .baselineOffset: 2])
            default:
                b.attributedTitle = NSAttributedString(string: "")
            }
            b.imagePosition = b.attributedTitle.length > 0 ? .imageLeading : .imageOnly
            b.toolTip = L.unreadLine(n)
        }
        let showDock = IconMode.current.showsDock && style != "none" && n > 0
        NSApp.dockTile.badgeLabel = showDock ? (style == "dot" ? "●" : "\(n)") : nil
    }

    // MARK: fenêtre

    func showMain() {
        NSApp.activate(ignoringOtherApps: true)
        if let w = mainWindow, w.isVisible { w.makeKeyAndOrderFront(nil) }
        else if let w = mainWindow, w.isMiniaturized { w.deminiaturize(nil) }
        else { openMain?() }
    }

    func hideMain() { mainWindow?.close() }

    @objc private func statusClicked() {
        guard let button = item?.button else { return }
        let ev = NSApp.currentEvent
        if ev?.type == .rightMouseUp || ev?.modifierFlags.contains(.control) == true {
            item?.socleShow(makeMenu())
        } else if let w = mainWindow, w.isVisible, NSApp.isActive, !w.isMiniaturized {
            hideMain()
        } else {
            _ = button
            showMain()
        }
    }

    // MARK: menu

    private func symbol(_ name: String) -> NSImage? {
        NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 13, weight: .regular))
    }

    private func entry(_ title: String, _ sel: Selector, key: String = "", mods: NSEvent.ModifierFlags = .command, symbol name: String? = nil, state: Bool = false) -> NSMenuItem {
        let it = NSMenuItem(title: title, action: sel, keyEquivalent: key)
        it.keyEquivalentModifierMask = mods
        it.target = self
        if let name { it.image = symbol(name) }
        it.state = state ? .on : .off
        return it
    }

    func makeMenu() -> NSMenu {
        let model = AppModel.shared
        let menu = NSMenu()
        menu.autoenablesItems = false
        let openItem = entry(L.t("mb.open"), #selector(openMainItem), key: "o", symbol: "bubble.left")
        let waiting = Array(PeopleStore.shared.waiting.prefix(5))
        if !waiting.isEmpty {
            // C8 : les personnes qui attendent en tête (5 au plus), un clic ouvre la fenêtre sur la personne ; puis les entrées actuelles
            menu.addItem(NSMenuItem.sectionHeader(title: L.t("people.waiting")))
            for p in waiting {
                let id = p.id
                let service = p.lastAccount.flatMap { a in model.accounts.first { $0.id == a }?.displayName } ?? ""
                let row = PersonMenuRowView(person: p, service: service) { [weak self] in self?.showMain(); PeopleStore.shared.open(id) }
                let it = NSMenuItem(); it.view = row
                it.submenu = personSubmenu(p)          // « Toujours me prévenir » et « Mettre en sourdine », comme dans la barre latérale
                menu.addItem(it)
            }
            menu.addItem(.separator())
            menu.addItem(openItem)
        } else {
            menu.addItem(openItem)
            menu.addItem(.separator())
            menu.addItem(NSMenuItem.sectionHeader(title: L.unreadLine(model.totalUnread)))
            for a in model.ordered where (model.sessions[a.id]?.unread ?? 0) > 0 {
                let id = a.id
                let row = MenuRowView(account: a, icon: model.sessions[a.id]?.icon, count: model.sessions[a.id]?.unread ?? 0) { [weak self] in
                    model.select(id); self?.showMain()
                }
                let it = NSMenuItem(); it.view = row
                menu.addItem(it)
            }
        }
        let all = NSMenuItem(title: L.t("mb.all"), action: nil, keyEquivalent: "")
        let sub = NSMenu()
        for a in model.ordered {
            let it = NSMenuItem(title: a.displayName + (a.label.isEmpty ? "" : " · \(a.label)"), action: #selector(pickAccount(_:)), keyEquivalent: "")
            it.target = self; it.representedObject = a.id.uuidString
            it.state = model.selectedID == a.id ? .on : .off
            sub.addItem(it)
        }
        all.submenu = sub
        all.isEnabled = !model.ordered.isEmpty
        menu.addItem(all)
        menu.addItem(.separator())
        menu.addItem(entry(L.t("svc.dnd"), #selector(toggleDND), key: "d", mods: [.command, .option], symbol: "moon", state: model.dnd))
        menu.addItem(entry(L.t("mb.sleepidle"), #selector(sleepIdle), symbol: "cpu"))
        menu.addItem(.separator())
        menu.addItem(entry(L.t("mb.settings"), #selector(openSettings), key: ",", symbol: "slider.horizontal.3"))
        menu.addItem(entry(L.t("mb.about"), #selector(openAbout)))
        menu.addItem(entry(L.t("mb.quit"), #selector(quit), key: "q"))
        return menu
    }

    /// Les entrées du calme pour une personne (L4), avec coche ; choisir l'une retire l'autre.
    private func personSubmenu(_ p: Person) -> NSMenu {
        let m = NSMenu()
        m.autoenablesItems = false
        for (title, sel, on) in [(L.t("calm.menu.close"), #selector(toggleClose(_:)), p.close), (L.t("calm.menu.mute"), #selector(toggleMuted(_:)), p.muted)] {
            let it = NSMenuItem(title: title, action: sel, keyEquivalent: "")
            it.target = self; it.representedObject = p.id.uuidString; it.state = on ? .on : .off
            m.addItem(it)
        }
        return m
    }
    @objc private func toggleClose(_ s: NSMenuItem) {
        if let str = s.representedObject as? String, let id = UUID(uuidString: str), let p = PeopleStore.shared.person(id) { PeopleStore.shared.setClose(id, !p.close) }
    }
    @objc private func toggleMuted(_ s: NSMenuItem) {
        if let str = s.representedObject as? String, let id = UUID(uuidString: str), let p = PeopleStore.shared.person(id) { PeopleStore.shared.setMuted(id, !p.muted) }
    }

    @objc private func openMainItem() { showMain() }
    @objc private func pickAccount(_ s: NSMenuItem) {
        if let str = s.representedObject as? String, let id = UUID(uuidString: str) { AppModel.shared.select(id); showMain() }
    }
    @objc private func toggleDND() { AppModel.shared.dnd.toggle() }
    @objc private func sleepIdle() { AppModel.shared.hibernateIdle() }
    @objc private func openSettings() { AppDelegate.shared?.showSettings() }
    @objc private func openAbout() { About.show() }
    @objc private func quit() { NSApp.terminate(nil) }

    // MARK: silhouette en couleur (la bulle, sans carré de fond, détails découpés)

    /// La bulle remplit presque toute la hauteur de l'image (le dessin de BubbleShape laisse de la marge dans sa grille de 64 :
    /// il occupe x 8–56, y 8–57) ; l'image fait `size` points, la bulle `size − 2`.
    static func silhouette(_ size: CGFloat, alpha: CGFloat = 1) -> NSImage {
        let img = NSImage(size: NSSize(width: size, height: size), flipped: true) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setAlpha(alpha)
            let k = (size - 2) / 49
            let grid = CGRect(x: rect.midX - 32 * k, y: rect.midY - 32.5 * k, width: 64 * k, height: 64 * k)
            ctx.addPath(BubbleShape().path(in: grid).cgPath)
            ctx.clip(using: .evenOdd)
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                               colors: [NSColor(srgbRed: 0xb3 / 255, green: 0xa5 / 255, blue: 1, alpha: 1).cgColor, NSColor(srgbRed: 0x74 / 255, green: 0x61 / 255, blue: 0xf2 / 255, alpha: 1).cgColor] as CFArray,
                               locations: [0, 1])!
            ctx.drawLinearGradient(g, start: CGPoint(x: grid.minX + 8 * k, y: grid.minY + 8 * k), end: CGPoint(x: grid.minX + 56 * k, y: grid.minY + 57 * k), options: [])
            return true
        }
        img.isTemplate = false
        return img
    }
}

/// Ligne de service du menu : icône, nom, compteur rouge ; surlignée en accent sous le pointeur, comme dans la maquette.
final class MenuRowView: NSView {
    private let title: String
    private let icon: NSImage?
    private let account: Account
    private let count: Int
    private let action: () -> Void
    private var hover = false { didSet { needsDisplay = true } }

    init(account: Account, icon: NSImage?, count: Int, action: @escaping () -> Void) {
        self.account = account
        self.icon = icon
        self.count = count
        self.action = action
        self.title = account.displayName + (account.label.isEmpty ? "" : " · \(account.label)")
        super.init(frame: NSRect(x: 0, y: 0, width: 280, height: 28))
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }
    required init?(coder: NSCoder) { fatalError() }

    override func mouseEntered(with event: NSEvent) { hover = true }
    override func mouseExited(with event: NSEvent) { hover = false }
    override func mouseUp(with event: NSEvent) {
        enclosingMenuItem?.menu?.cancelTracking()
        DispatchQueue.main.async { [action] in action() }
    }

    override func draw(_ dirtyRect: NSRect) {
        let r = bounds.insetBy(dx: 5, dy: 0)
        if hover { NSColor.controlAccentColor.setFill(); NSBezierPath(roundedRect: r, xRadius: 7, yRadius: 7).fill() }
        // icône 16 px
        let tile = NSRect(x: r.minX + 5, y: (bounds.height - 16) / 2, width: 16, height: 16)
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(roundedRect: tile, xRadius: 16 * 0.27, yRadius: 16 * 0.27).addClip()
        if let icon { icon.draw(in: tile) } else {
            let hex = account.def?.colors.first ?? "#8e8e93"
            NSColor(Color(hex: hex)).setFill(); tile.fill()
            let g = NSAttributedString(string: account.def?.glyph ?? String(account.displayName.prefix(1)), attributes: [.font: NSFont.boldSystemFont(ofSize: 9), .foregroundColor: NSColor.white])
            let s = g.size(); g.draw(at: NSPoint(x: tile.midX - s.width / 2, y: tile.midY - s.height / 2))
        }
        NSGraphicsContext.restoreGraphicsState()
        let color: NSColor = hover ? .white : .labelColor
        let t = NSAttributedString(string: title, attributes: [.font: NSFont.menuFont(ofSize: 13), .foregroundColor: color])
        t.draw(at: NSPoint(x: tile.maxX + 9, y: (bounds.height - t.size().height) / 2))
        // compteur
        let c = NSAttributedString(string: "\(count)", attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold), .foregroundColor: NSColor.white])
        let cs = c.size(); let w = max(20, cs.width + 12)
        let cr = NSRect(x: r.maxX - 8 - w, y: (bounds.height - 18) / 2, width: w, height: 18)
        NSColor.systemRed.setFill(); NSBezierPath(roundedRect: cr, xRadius: 9, yRadius: 9).fill()
        c.draw(at: NSPoint(x: cr.midX - cs.width / 2, y: cr.midY - cs.height / 2))
    }
}

/// Ligne de personne du menu (C8) : avatar de 18, nom, « service · compteur » en discret ; surlignée en accent sous le pointeur.
final class PersonMenuRowView: NSView {
    private let title: String
    private let detail: String
    private let avatar: NSImage?
    private let action: () -> Void
    private var hover = false { didSet { needsDisplay = true } }

    @MainActor init(person: Person, service: String, action: @escaping () -> Void) {
        self.title = person.displayName
        self.detail = person.count > 0 ? "\(service) · \(person.count)" : service
        self.action = action
        let r = ImageRenderer(content: PersonAvatar(person: person, size: 18))
        r.scale = 2
        self.avatar = r.nsImage
        super.init(frame: NSRect(x: 0, y: 0, width: 280, height: 28))
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }
    required init?(coder: NSCoder) { fatalError() }

    override func mouseEntered(with event: NSEvent) { hover = true }
    override func mouseExited(with event: NSEvent) { hover = false }
    override func mouseUp(with event: NSEvent) {
        enclosingMenuItem?.menu?.cancelTracking()
        DispatchQueue.main.async { [action] in action() }
    }

    override func draw(_ dirtyRect: NSRect) {
        let r = bounds.insetBy(dx: 5, dy: 0)
        if hover { NSColor.controlAccentColor.setFill(); NSBezierPath(roundedRect: r, xRadius: 7, yRadius: 7).fill() }
        let box = NSRect(x: r.minX + 5, y: (bounds.height - 18) / 2, width: 18, height: 18)
        avatar?.draw(in: box)
        let sub = NSAttributedString(string: detail, attributes: [.font: NSFont.menuFont(ofSize: 12), .foregroundColor: hover ? NSColor.white.withAlphaComponent(0.8) : NSColor.secondaryLabelColor])
        let sw = min(sub.size().width, 120)
        sub.draw(with: NSRect(x: r.maxX - 8 - sw, y: (bounds.height - sub.size().height) / 2, width: sw, height: sub.size().height), options: [.truncatesLastVisibleLine, .usesLineFragmentOrigin])
        let para = NSMutableParagraphStyle(); para.lineBreakMode = .byTruncatingTail
        let t = NSAttributedString(string: title, attributes: [.font: NSFont.menuFont(ofSize: 13), .foregroundColor: hover ? NSColor.white : NSColor.labelColor, .paragraphStyle: para])
        let tx = box.maxX + 9, tw = max(20, r.maxX - 8 - sw - 8 - tx)
        t.draw(with: NSRect(x: tx, y: (bounds.height - t.size().height) / 2, width: tw, height: t.size().height), options: [.truncatesLastVisibleLine, .usesLineFragmentOrigin])
    }
}
