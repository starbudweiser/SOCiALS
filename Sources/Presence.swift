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

/// Réglage « Icône de la barre de menus » : les visages de ceux qui attendent (par défaut), leur nombre, ou la bulle seule.
enum MenuIconStyle: String {
    case faces, count, bubble
    static var current: MenuIconStyle { MenuIconStyle(rawValue: UserDefaults.standard.string(forKey: "menuIcon") ?? "") ?? .faces }
}

@MainActor
final class Presence: NSObject {
    static let shared = Presence()
    private var item: NSStatusItem?
    private var appearanceObservation: NSKeyValueObservation?
    var mainWindow: NSWindow?
    var openMain: (() -> Void)?
    /// L'icône de la barre de menus (le coup d'œil s'y ancre) et sa fenêtre.
    var statusButton: NSStatusBarButton? { item?.button }
    var statusWindow: NSWindow? { item?.button?.window }
    /// Le bouton reste en surbrillance tant que le coup d'œil est ouvert.
    func setHighlight(_ on: Bool) { item?.button?.highlight(on) }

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
        // les visages sont dessinés pour le thème de la barre (clair ou sombre) : on les redessine quand il change
        appearanceObservation = it.button?.observe(\.effectiveAppearance) { [weak self] _, _ in MainActor.assumeIsolated { self?.refresh() } }
    }

    private func removeItem() {
        appearanceObservation = nil
        if let it = item { NSStatusBar.system.removeStatusItem(it) }
        item = nil
    }

    /// L'icône de la barre de menus (réglage `menuIcon` : visages, nombre, bulle seule) ; la pastille du Dock suit `badgeStyle`.
    func refresh() {
        let model = AppModel.shared
        let d = UserDefaults.standard
        let style = d.string(forKey: "badgeStyle") ?? "count"
        let n = model.badgeCount
        let curtain = CurtainCenter.shared.drawn
        if let b = item?.button {
            let waiting = PeopleStore.shared.waiting
            // les noms masqués d'un compte fermé n'ont pas de visage dans l'icône
            let faces = LockCenter.shared.visible(waiting)
            let dark = b.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let mode = MenuIconStyle.current
            b.attributedTitle = NSAttributedString(string: "")
            if curtain {
                b.image = Self.menuIcon(people: [], dnd: false, dark: dark, curtain: true)          // la bulle, puis l'œil barré : ni visage ni nombre
            } else if model.dnd {
                b.image = Self.menuIcon(people: [], dnd: true, dark: dark)
            } else if mode == .faces, !faces.isEmpty {
                b.image = Self.menuIcon(people: faces, dnd: false, dark: dark)
            } else {
                b.image = Self.silhouette(22)
                if mode == .count, !waiting.isEmpty {
                    b.attributedTitle = NSAttributedString(string: " \(waiting.count)", attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold), .foregroundColor: NSColor.labelColor])
                }
            }
            b.imagePosition = b.attributedTitle.length > 0 ? .imageLeading : .imageOnly
            b.toolTip = curtain ? L.t("curtain.title") : waiting.isEmpty || model.dnd ? L.t("people.calm") : (waiting.count == 1 ? L.t("glance.waiting.1") : L.t("glance.waiting.n", waiting.count))
        }
        let showDock = IconMode.current.showsDock && style != "none" && n > 0 && !curtain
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
        guard item?.button != nil else { return }
        let ev = NSApp.currentEvent
        if ev?.type == .rightMouseUp || ev?.modifierFlags.contains(.control) == true {
            Glance.shared.close(animated: false)
            item?.socleShow(makeMenu())
        } else {
            Glance.shared.toggle()          // clic gauche : le coup d'œil s'ouvre ou se ferme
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
        let curtain = CurtainCenter.shared.drawn
        if curtain {
            // sous le rideau, le menu commence par « Lever le rideau » ; ni les personnes qui attendent, ni la liste des non-lus
            let c = Chord.current(.curtain)
            menu.addItem(entry(L.t("curtain.lift"), #selector(toggleCurtain), key: c?.keyEquivalent ?? "", mods: c?.flags ?? .command, symbol: "eye.slash"))
            menu.addItem(.separator())
        }
        // le coup d'œil en tête, son raccourci affiché (réglage Général), puis un séparateur
        let glance = entry(L.t("glance.title"), #selector(openGlance), key: Chord.stored?.keyEquivalent ?? "", mods: Chord.stored?.flags ?? .command, symbol: "eye")
        menu.addItem(glance)
        menu.addItem(.separator())
        let openItem = entry(L.t("mb.open"), #selector(openMainItem), key: "o", symbol: "bubble.left")
        let waiting = curtain ? [] : Array(LockCenter.shared.visible(PeopleStore.shared.waiting).prefix(5))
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
            if !curtain { menu.addItem(.separator()) }
            if !curtain { menu.addItem(NSMenuItem.sectionHeader(title: L.unreadLine(model.totalUnread))) }
            for a in model.ordered where !curtain && (model.sessions[a.id]?.unread ?? 0) > 0 {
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
        let lockAll = entry(L.t("lock.lockall"), #selector(lockAllItem), key: "l", mods: [.command, .option], symbol: "lock")
        lockAll.isEnabled = LockCenter.shared.anyOpen
        menu.addItem(lockAll)
        menu.addItem(entry(L.t("mb.sleepidle"), #selector(sleepIdle), symbol: "cpu"))
        menu.addItem(.separator())
        menu.addItem(entry(L.t("mb.settings"), #selector(openSettings), key: ",", symbol: "slider.horizontal.3"))
        // la barre de menus de l'appli n'existe pas quand SOCiALS n'est que dans la barre de menus du Mac : la visite et le guide sont aussi ici
        let tour = entry(L.t("menu.tour"), #selector(startTour), symbol: "questionmark.circle")
        tour.isEnabled = !model.accounts.isEmpty && !curtain
        menu.addItem(tour)
        menu.addItem(entry(L.t("menu.guide"), #selector(openGuide), symbol: "book"))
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
    @objc private func openGlance() { Glance.shared.toggle() }
    @objc private func pickAccount(_ s: NSMenuItem) {
        if let str = s.representedObject as? String, let id = UUID(uuidString: str) { AppModel.shared.select(id); showMain() }
    }
    @objc private func toggleDND() { AppModel.shared.dnd.toggle() }
    @objc private func toggleCurtain() { CurtainCenter.shared.toggle() }
    @objc private func lockAllItem() { LockCenter.shared.lockAll() }
    @objc private func sleepIdle() { AppModel.shared.hibernateIdle() }
    @objc private func openSettings() { AppDelegate.shared?.showSettings() }
    @objc private func openAbout() { About.show() }
    @objc private func startTour() { TourCenter.shared.startFromMenu() }
    @objc private func openGuide() { TourGuide.open() }
    @objc private func quit() { NSApp.terminate(nil) }

    // MARK: icône à visages (O1)

    /// Visages : la silhouette de 22 pt, 4 pt, puis les trois premières personnes (avatars de 18, décalés de −5, cernés de 1,5 pt en « découpe »,
    /// pour que l'anneau soit juste sur n'importe quelle barre), puis « +N ». « Ne pas déranger » : silhouette à 45 % et lune de 13 pt.
    /// Image de 2× pour l'écran Retina, jamais « modèle ».
    static func menuIcon(people: [Person], dnd: Bool, dark: Bool, curtain: Bool = false) -> NSImage {
        let h: CGFloat = 22, gap: CGFloat = 4
        let shown = Array(people.prefix(3))
        let more = max(0, people.count - 3)
        let textColor = dark ? NSColor.white : NSColor.black
        let moreText = NSAttributedString(string: "+\(more)", attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: textColor])
        var width = h
        if dnd || curtain { width += gap + 13 }
        else if !shown.isEmpty { width += gap + 18 + 13 * CGFloat(shown.count - 1) }
        if !dnd, !curtain, more > 0 { width += gap + ceil(moreText.size().width) }
        let scale: CGFloat = 2
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(ceil(width) * scale), pixelsHigh: Int(h * scale), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                   isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = NSSize(width: ceil(width), height: h)
        NSGraphicsContext.saveGraphicsState()
        let gc = NSGraphicsContext(bitmapImageRep: rep)!
        NSGraphicsContext.current = gc
        gc.imageInterpolation = .high
        let ctx = gc.cgContext
        silhouette(22, alpha: dnd ? 0.45 : 1).draw(in: NSRect(x: 0, y: 0, width: h, height: h))
        if dnd || curtain {
            // « Ne pas déranger » : la lune ; le rideau : l'œil barré (13, text2)
            if let m = NSImage(systemSymbolName: dnd ? "moon" : "eye.slash", accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 13, weight: .regular)) {
                let tint = (dark ? NSColor(white: 1, alpha: 0.6) : NSColor(white: 0, alpha: 0.55))
                let t = NSImage(size: m.size, flipped: false) { r in m.draw(in: r); tint.setFill(); r.fill(using: .sourceIn); return true }
                t.draw(in: NSRect(x: h + gap, y: (h - m.size.height) / 2, width: m.size.width, height: m.size.height))
            }
        } else {
            for (i, p) in shown.enumerated() {
                let cx = h + gap + 9 + 13 * CGFloat(i), cy = h / 2
                ctx.saveGState()
                // la découpe : l'anneau de 1,5 pt autour de l'avatar efface ce qui est dessous
                ctx.setBlendMode(.clear)
                ctx.fillEllipse(in: CGRect(x: cx - 10.5, y: cy - 10.5, width: 21, height: 21))
                ctx.restoreGState()
                drawAvatar(p, in: CGRect(x: cx - 9, y: cy - 9, width: 18, height: 18), ctx: ctx)
            }
            if more > 0 {
                let x = h + gap + 18 + 13 * CGFloat(shown.count - 1) + gap
                moreText.draw(at: NSPoint(x: x, y: (h - moreText.size().height) / 2))
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        let img = NSImage(size: rep.size)
        img.addRepresentation(rep)
        img.isTemplate = false
        return img
    }

    /// Un avatar rond de 18 : la photo de la personne, sinon son initiale (9 pt semi-gras, blanche) sur son dégradé.
    private static func drawAvatar(_ p: Person, in r: CGRect, ctx: CGContext) {
        ctx.saveGState()
        ctx.addEllipse(in: r)
        ctx.clip()
        if let img = PeopleStore.shared.image(for: p) {
            let s = img.size, side = min(s.width, s.height)
            img.draw(in: r, from: NSRect(x: (s.width - side) / 2, y: (s.height - side) / 2, width: side, height: side), operation: .sourceOver, fraction: 1)
        } else {
            let tone = PeopleFormat.tones[p.toneIndex % PeopleFormat.tones.count]
            func c(_ hex: String) -> CGColor { NSColor(Color(hex: hex)).usingColorSpace(.sRGB)?.cgColor ?? NSColor.gray.cgColor }
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [c(tone.0), c(tone.1)] as CFArray, locations: [0, 1])!
            ctx.drawLinearGradient(g, start: CGPoint(x: r.minX, y: r.maxY), end: CGPoint(x: r.maxX, y: r.minY), options: [])
            let letter = NSAttributedString(string: String(PeopleFormat.initials(p.displayName).prefix(1)),
                                            attributes: [.font: NSFont.systemFont(ofSize: 9, weight: .semibold), .foregroundColor: NSColor.white])
            let sz = letter.size()
            letter.draw(at: NSPoint(x: r.midX - sz.width / 2, y: r.midY - sz.height / 2))
        }
        ctx.restoreGState()
    }

    /// `--menu-icon-capture <dossier>` : l'image de l'icône pour chaque état d'O1, en sombre et en clair, sur la couleur de la barre (agrandie 6×).
    static func writeIconSheets(to dir: String) {
        let store = PeopleStore.shared
        let people = Array(store.people.prefix(5))
        let states: [(String, [Person], Bool, Int?)] = [("1_visages", Array(people.prefix(3)), false, nil), ("2_plus-de-trois", people, false, nil),
                                                        ("3_nombre", [], false, people.count), ("4_personne-nattend", [], false, nil), ("5_ne-pas-deranger", [], true, nil),
                                                        ("6_rideau", [], false, nil)]
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        for dark in [true, false] {
            let bar = dark ? NSColor(srgbRed: 0x2a / 255, green: 0x25 / 255, blue: 0x40 / 255, alpha: 1) : NSColor(srgbRed: 0xec / 255, green: 0xe9 / 255, blue: 0xf6 / 255, alpha: 1)
            let text = dark ? NSColor.white : NSColor.black
            let k: CGFloat = 6
            var cells: [(String, NSImage, NSAttributedString?)] = []
            for (name, ppl, dnd, count) in states {
                let img = name == "6_rideau" ? menuIcon(people: [], dnd: false, dark: dark, curtain: true) : ppl.isEmpty && !dnd ? silhouette(22) : menuIcon(people: ppl, dnd: dnd, dark: dark)
                let num = count.map { NSAttributedString(string: " \($0)", attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 12 * k, weight: .semibold), .foregroundColor: text]) }
                cells.append((name, img, num))
            }
            let cellW = cells.map { $0.1.size.width * k + ($0.2?.size().width ?? 0) }.max()! + 80
            let sheetSize = NSSize(width: cellW * CGFloat(cells.count) + 20, height: 44 * k / 2 + 40)
            let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(sheetSize.width), pixelsHigh: Int(sheetSize.height), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                       isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            NSGraphicsContext.current?.imageInterpolation = .high
            (dark ? NSColor(white: 0.08, alpha: 1) : NSColor(white: 0.97, alpha: 1)).setFill()
            NSRect(origin: .zero, size: sheetSize).fill()
            for (i, c) in cells.enumerated() {
                let w = c.1.size.width * k + (c.2?.size().width ?? 0)
                let box = NSRect(x: 10 + CGFloat(i) * cellW + 10, y: 20, width: cellW - 20, height: 44 * k / 2)
                bar.setFill(); NSBezierPath(roundedRect: box, xRadius: 12 * k / 2, yRadius: 12 * k / 2).fill()
                let x = box.midX - w / 2, y = box.midY - c.1.size.height * k / 2
                c.1.draw(in: NSRect(x: x, y: y, width: c.1.size.width * k, height: c.1.size.height * k))
                if let n = c.2 { n.draw(at: NSPoint(x: x + c.1.size.width * k + 2 * k, y: box.midY - n.size().height / 2)) }
                // l'image seule, à sa taille de 2× (transparente), pour la relire
                if let t = c.1.tiffRepresentation, let r = NSBitmapImageRep(data: t) {
                    try? r.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(dir)/\(c.0)_\(dark ? "sombre" : "clair").png"))
                }
            }
            NSGraphicsContext.restoreGraphicsState()
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(dir)/O1_\(dark ? "sombre" : "clair").png"))
        }
    }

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
