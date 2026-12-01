// SOCiALS — fenêtre « À propos » (modèle Socle : colonne de 356 px, marges de 28, hauteur calculée d'après le contenu).
import AppKit

@MainActor
enum About {
    private static var window: NSWindow?
    private static let sideMargin: CGFloat = 28
    private static let textWidth: CGFloat = 300

    /// Texte centré ; la lettre minuscule du nom de l'appli prend sa couleur (règle « Nom de l'appli »).
    private static func label(_ text: String, size: CGFloat = 12, bold: Bool = false, secondary: Bool = false) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        let para = NSMutableParagraphStyle(); para.alignment = .center
        let attr = NSMutableAttributedString(string: text, attributes: [
            .font: bold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size), .paragraphStyle: para,
            .foregroundColor: secondary ? Theme.text2NS : Theme.textNS])
        var from = text.startIndex
        while let r = text.range(of: "SOCiALS", range: from ..< text.endIndex) {
            let i = text.index(r.lowerBound, offsetBy: 3)
            attr.addAttribute(.foregroundColor, value: Theme.indigoNS, range: NSRange(i ..< text.index(after: i), in: text))
            from = r.upperBound
        }
        field.attributedStringValue = attr
        field.alignment = .center
        field.preferredMaxLayoutWidth = textWidth
        field.isSelectable = false
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(lessThanOrEqualToConstant: textWidth).isActive = true
        return field
    }

    /// Lien « Soutenir » (règle Socle « Fenêtre À propos ») : facultatif, dans cette fenêtre seulement.
    private final class SupportOpener: NSObject { @objc func go() { NSWorkspace.shared.open(URL(string: "https://github.com/sponsors/starbudweiser")!) } }
    private static let supportOpener = SupportOpener()
    private static func supportLink() -> NSButton {
        let b = NSButton(title: "", target: supportOpener, action: #selector(SupportOpener.go))
        b.isBordered = false
        b.attributedTitle = NSAttributedString(string: "♥ " + L.t("about.support"), attributes: [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: Theme.textNS, .underlineStyle: NSUnderlineStyle.single.rawValue])
        return b
    }

    /// Aplat qui suit le thème.
    private final class FillView: NSView {
        let fill: NSColor
        init(_ fill: NSColor) { self.fill = fill; super.init(frame: .zero); wantsLayer = true }
        required init?(coder: NSCoder) { fatalError() }
        override var wantsUpdateLayer: Bool { true }
        override func updateLayer() { effectiveAppearance.performAsCurrentDrawingAppearance { layer?.backgroundColor = fill.cgColor } }
        override func viewDidChangeEffectiveAppearance() { needsDisplay = true }
    }

    static func show() {
        window?.close(); window = nil   // textes reconstruits dans la langue courante
        let w = makeWindow()
        window = w
        w.updaterCenter()
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
    }

    static func makeWindow() -> NSWindow {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "?"
        let build = info["CFBundleVersion"] as? String ?? "?"
        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 84).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 84).isActive = true
        let views: [NSView] = [
            icon,
            label("SOCiALS", size: 17, bold: true),
            label(L.t("about.version", version, build), secondary: true),
            label(L.t("about.tagline")),
            label("Starbudweiser & Claude Code (Anthropic)", bold: true),
            label(L.t("about.license")),
            label(L.t("about.disclaimer"), secondary: true),
            label(L.t("about.credit"), secondary: true),
            supportLink(),
        ]
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 12
        stack.setCustomSpacing(6, after: views[1])
        stack.setCustomSpacing(18, after: views[2])
        stack.edgeInsets = NSEdgeInsets(top: 28, left: sideMargin, bottom: 28, right: sideMargin)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.widthAnchor.constraint(equalToConstant: textWidth + 2 * sideMargin).isActive = true

        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = L.t("menu.about")
        window.isReleasedWhenClosed = false
        window.sable()
        window.titleVisibility = .hidden
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true      // bouton de fermeture seul
        window.standardWindowButton(.zoomButton)?.isHidden = true
        let content = NSView()
        // barre de titre de Socle : 30 px, surface, filet dessous
        let bar = FillView(NSColor(Theme.solid)), rule = FillView(Theme.sepNS)
        bar.translatesAutoresizingMaskIntoConstraints = false; rule.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(stack); content.addSubview(bar); bar.addSubview(rule)
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: content.topAnchor), bar.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: content.trailingAnchor), bar.heightAnchor.constraint(equalToConstant: 30),
            rule.leadingAnchor.constraint(equalTo: bar.leadingAnchor), rule.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
            rule.bottomAnchor.constraint(equalTo: bar.bottomAnchor), rule.heightAnchor.constraint(equalToConstant: 1),
            stack.topAnchor.constraint(equalTo: bar.bottomAnchor), stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor), stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])
        window.contentView = content
        for _ in 0 ..< 2 { content.layoutSubtreeIfNeeded() }
        window.setContentSize(NSSize(width: textWidth + 2 * sideMargin, height: 30 + stack.fittingSize.height))
        return window
    }
}
