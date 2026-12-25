// SOCiALS — éléments d'interface « Flat Mat Design » : matières, couleurs système, capsules, tuiles de service.
// Mesures reprises des maquettes validées (voir les sections « Design Apple de l'auteur » et « Flat Mat Design » de Socle).
import AppKit
import SwiftUI

/// Mesures de la charpente (maquettes C1 à C9 de la refonte, étape 1) : panneau de verre flottant, capsules, carte de contenu.
enum M {
    static let panel: CGFloat = 300       // barre latérale complète
    static let rail: CGFloat = 64         // icônes seules
    static let gap: CGFloat = 12          // marge du panneau et de la carte avec les bords de la fenêtre
    static let panelRadius: CGFloat = 13
    static let cardRadius: CGFloat = 12
    static let top: CGFloat = 64          // haut du panneau et de la carte : le bandeau de titre (52) est au-dessus
    static let panelTop: CGFloat = 10     // marge en tête du panneau
    static let rowHeight: CGFloat = 32
    static let barItem: CGFloat = 28      // toutes les capsules du bandeau, sur l'axe de 26 px
    static let toggleX: CGFloat = 282     // bouton de barre latérale : au bout du panneau, ou après le nom (icônes seules, barre masquée)
    static let toggleXShort: CGFloat = 186
    static let toolsShort: CGFloat = 228  // départ des outils en icônes seules ou barre masquée
    static let bubbleTop: CGFloat = 48    // bulles ancrées : 8 px sous les capsules du bandeau
    static let arrow: CGFloat = 36        // flèches posées sur les colonnes

    /// Bord gauche de la carte de contenu (et de la barre d'outils) selon l'état de la barre latérale.
    static func contentLeft(hidden: Bool, compact: Bool) -> CGFloat { hidden ? gap : gap + (compact ? rail : panel) + gap }

    /// Ressort de 0,38 s sans rebond ; avec « réduire les animations », un simple fondu.
    static var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    static var spring: Animation { reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.38, dampingFraction: 1) }
}

enum Theme {
    static func dyn(dark: NSColor, light: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { a in a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light })
    }
    /// Remplissage des capsules et du survol.
    static let fill = dyn(dark: NSColor(white: 1, alpha: 0.08), light: NSColor(srgbRed: 0xe1 / 255, green: 0xd6 / 255, blue: 0xbd / 255, alpha: 1))
    /// Remplissage appuyé : ligne sélectionnée, onglet actif.
    static let fill2 = dyn(dark: NSColor(white: 1, alpha: 0.15), light: NSColor(srgbRed: 0xdb / 255, green: 0xcd / 255, blue: 0xae / 255, alpha: 1))
    /// Remplissage aplati sur le fond de la fenêtre (`--fill-solid` des maquettes du calme) : l'anneau des pastilles de la frise.
    static let fillSolid = dyn(dark: NSColor(srgbRed: 0x23 / 255, green: 0x23 / 255, blue: 0x27 / 255, alpha: 1), light: NSColor(srgbRed: 0xe1 / 255, green: 0xd6 / 255, blue: 0xbd / 255, alpha: 1))
    // Clair sable (Socle) : le sombre garde les couleurs du système.
    /// Cartes de groupe : voile clair en sombre, surface sable en clair.
    static let card = dyn(dark: NSColor(white: 1, alpha: 0.08), light: NSColor(srgbRed: 0xf7 / 255, green: 0xf1 / 255, blue: 0xe3 / 255, alpha: 1))
    /// Champ, liste déroulante, fond d'un sélecteur segmenté ; choix actif d'un sélecteur ; option non choisie (Socle, « Clair sable »).
    static let sunken = dyn(dark: NSColor(white: 1, alpha: 0.08), light: NSColor(srgbRed: 0xe6 / 255, green: 0xdc / 255, blue: 0xc4 / 255, alpha: 1))
    static let segOn = dyn(dark: NSColor(white: 1, alpha: 0.15), light: NSColor(srgbRed: 0xf7 / 255, green: 0xf1 / 255, blue: 0xe3 / 255, alpha: 1))
    static let inset = dyn(dark: NSColor(white: 1, alpha: 0.08), light: NSColor(srgbRed: 0xef / 255, green: 0xe7 / 255, blue: 0xd3 / 255, alpha: 1))
    static let accent = Color(nsColor: NSColor(name: nil) { a in
        a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .controlAccentColor : NSColor(srgbRed: 0x03 / 255, green: 0x69 / 255, blue: 0xa1 / 255, alpha: 1) })
    static func dynNS(dark: NSColor, light: NSColor) -> NSColor { NSColor(name: nil) { a in a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light } }
    static let sepNS = dynNS(dark: .separatorColor, light: NSColor(srgbRed: 0xd6 / 255, green: 0xc9 / 255, blue: 0xab / 255, alpha: 1))
    static let textNS = dynNS(dark: .labelColor, light: NSColor(srgbRed: 0x2b / 255, green: 0x26 / 255, blue: 0x19 / 255, alpha: 1))
    static let text2NS = dynNS(dark: .secondaryLabelColor, light: NSColor(srgbRed: 0x5c / 255, green: 0x53 / 255, blue: 0x3d / 255, alpha: 1))
    static let sep = Color(nsColor: sepNS)
    static let text = Color(nsColor: textNS)
    static let text2 = Color(nsColor: text2NS)
    static let text3 = dyn(dark: .tertiaryLabelColor, light: NSColor(srgbRed: 0x5f / 255, green: 0x55 / 255, blue: 0x3e / 255, alpha: 1))
    /// Pastille de non lus ; `danger` : texte d'une action destructive.
    static let red = Color(nsColor: .systemRed)
    static let danger = dyn(dark: .systemRed, light: NSColor(srgbRed: 0x9e / 255, green: 0x2c / 255, blue: 0x1b / 255, alpha: 1))
    static let switchOn = dyn(dark: .systemGreen, light: NSColor(srgbRed: 0x34 / 255, green: 0xc7 / 255, blue: 0x59 / 255, alpha: 1))
    static let green = dyn(dark: .systemGreen, light: NSColor(srgbRed: 0x27 / 255, green: 0x60 / 255, blue: 0x38 / 255, alpha: 1))
    /// Fonds de la maquette : fenêtre (`--chat`), carte de contenu (`--win`), anneau des pastilles (`--ring`), état « hors connexion » (`--orange`).
    static let chatNS = NSColor(name: nil) { a in a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(srgbRed: 0x13 / 255, green: 0x13 / 255, blue: 0x16 / 255, alpha: 1) : NSColor(srgbRed: 0xec / 255, green: 0xe3 / 255, blue: 0xd0 / 255, alpha: 1) }
    static let chat = Color(nsColor: chatNS)
    static let winNS = NSColor(name: nil) { a in a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(srgbRed: 0x1c / 255, green: 0x1c / 255, blue: 0x1f / 255, alpha: 1) : NSColor(srgbRed: 0xf7 / 255, green: 0xf1 / 255, blue: 0xe3 / 255, alpha: 1) }
    static let win = Color(nsColor: winNS)
    static let ring = dyn(dark: NSColor(srgbRed: 0x2b / 255, green: 0x2b / 255, blue: 0x31 / 255, alpha: 1), light: NSColor(srgbRed: 0xe1 / 255, green: 0xd6 / 255, blue: 0xbd / 255, alpha: 1))
    /// Ligne choisie d'« Aller à… » : accent en sombre, sable appuyé en clair (jamais de bleu plein).
    static let quickFill = dyn(dark: .controlAccentColor, light: NSColor(srgbRed: 0xdb / 255, green: 0xcd / 255, blue: 0xae / 255, alpha: 1))
    static let quickText = dyn(dark: .white, light: NSColor(srgbRed: 0x2b / 255, green: 0x26 / 255, blue: 0x19 / 255, alpha: 1))
    static let quickSub = dyn(dark: NSColor(white: 1, alpha: 0.8), light: NSColor(srgbRed: 0x5c / 255, green: 0x53 / 255, blue: 0x3d / 255, alpha: 1))
    static let orange = dyn(dark: NSColor(srgbRed: 1, green: 0x9f / 255, blue: 0x0a / 255, alpha: 1), light: NSColor(srgbRed: 0x76 / 255, green: 0x4b / 255, blue: 0x06 / 255, alpha: 1))
    /// Voile de la feuille d'ajout (`--scrim`).
    static let scrimNS = dynNS(dark: NSColor(white: 0, alpha: 0.34), light: NSColor(srgbRed: 43 / 255, green: 38 / 255, blue: 25 / 255, alpha: 0.24))
    /// Lettre minuscule du nom de l'appli (règle « Nom de l'appli ») : #8b7bff en sombre, #5b4be0 en clair.
    static let indigo = dyn(dark: NSColor(srgbRed: 0x8b / 255, green: 0x7b / 255, blue: 1, alpha: 1), light: NSColor(srgbRed: 0x5b / 255, green: 0x4b / 255, blue: 0xe0 / 255, alpha: 1))
    static let indigoNS = NSColor(name: nil) { a in
        a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(srgbRed: 0x8b / 255, green: 0x7b / 255, blue: 1, alpha: 1) : NSColor(srgbRed: 0x5b / 255, green: 0x4b / 255, blue: 0xe0 / 255, alpha: 1)
    }
}

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
        let v = UInt64(s, radix: 16) ?? 0x8e8e93
        self.init(.sRGB, red: Double((v >> 16) & 0xff) / 255, green: Double((v >> 8) & 0xff) / 255, blue: Double(v & 0xff) / 255)
    }
}

/// Texte où la lettre minuscule du nom « SOCiALS » prend la couleur de l'appli.
func brandText(_ s: String) -> Text {
    var a = AttributedString(s)
    var from = a.startIndex
    while let r = a[from...].range(of: "SOCiALS") {
        let i = a.index(r.lowerBound, offsetByCharacters: 3)
        a[i ..< a.index(i, offsetByCharacters: 1)].foregroundColor = Theme.indigo
        from = r.upperBound
    }
    return Text(a)
}

// MARK: - Matières

struct VisualEffect: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var blending: NSVisualEffectView.BlendingMode = .behindWindow
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = blending
        v.state = .followsWindowActiveState
        return v
    }
    func updateNSView(_ v: NSVisualEffectView, context: Context) { v.material = material; v.blendingMode = blending }
}

// MARK: - Matière mate (Flat Mat Design)

/// Surfaces mates de « Flat Mat Design » (Socle) : opaques, sans flou. Surface posée (`--solid`) pour le panneau latéral et
/// les capsules d'outils ; surface flottante (`--solid2`) pour ce qui passe au-dessus du contenu (feuille, « Aller à… »,
/// Coup d'œil, bulles), seule à porter une ombre. Maquettes M2 à M4 de la page « 9 · Matière ».
extension Theme {
    static let solid = dyn(dark: NSColor(srgbRed: 0x23 / 255, green: 0x23 / 255, blue: 0x27 / 255, alpha: 1), light: NSColor(srgbRed: 0xf7 / 255, green: 0xf1 / 255, blue: 0xe3 / 255, alpha: 1))
    static let solid2 = dyn(dark: NSColor(srgbRed: 0x2c / 255, green: 0x2c / 255, blue: 0x31 / 255, alpha: 1), light: NSColor(srgbRed: 0xf7 / 255, green: 0xf1 / 255, blue: 0xe3 / 255, alpha: 1))
}

private struct GlassModifier: ViewModifier {
    var radius: CGFloat
    var strong: Bool
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .foregroundStyle(Theme.text)
            .background {
                if strong {
                    shape.fill(Theme.solid2).shadow(color: .black.opacity(0.22), radius: 16, y: 12)
                } else {
                    shape.fill(Theme.solid)
                }
            }
            .overlay { shape.strokeBorder(Theme.sep, lineWidth: 1).allowsHitTesting(false) }
    }
}

extension View {
    /// Surface mate arrondie (panneau, capsules, feuille) ; `strong` : surface flottante, avec son ombre.
    /// Le nom « glass » reste celui des appels, d'avant le passage au mat.
    func glass(radius: CGFloat, strong: Bool = false) -> some View { modifier(GlassModifier(radius: radius, strong: strong)) }
    /// Capsule du bandeau de titre : un remplissage, sans filet ni ombre (contrôle, ou champ pour un sélecteur et « Aller à… »).
    func bandCapsule(_ fill: Color = Theme.fill) -> some View { background(Capsule().fill(fill)) }
}

/// Zone qui déplace la fenêtre (fond des barres, sans barre de titre visible).
struct DragRegion: NSViewRepresentable {
    final class V: NSView { override var mouseDownCanMoveWindow: Bool { true } }
    func makeNSView(context: Context) -> NSView { V() }
    func updateNSView(_ v: NSView, context: Context) {}
}

// MARK: - Tuiles de service (monogramme sur la couleur de la marque, ou icône réelle du site)

struct ServiceTile: View {
    var def: ServiceDef?
    var name: String = ""
    var icon: NSImage?
    var size: CGFloat
    /// Icône d'une appli du Mac : elle a une marge transparente autour du dessin, qu'on agrandit pour remplir la pastille.
    var padded = false
    /// Taille du monogramme, en part de la tuile (les maquettes de la vue Personnes en posent plusieurs : 0,36 à 0,57).
    var glyphScale: CGFloat = 0.5

    init(def: ServiceDef, size: CGFloat) { self.def = def; self.size = size; self.name = def.name }
    init(account: Account, icon: NSImage?, size: CGFloat) {
        self.def = account.def; self.name = account.displayName; self.icon = icon; self.size = size
        self.padded = account.isApp && icon != nil
    }

    /// Couleur de la tuile en hexadécimal (aplat) : aussi utilisée par la page d'erreur.
    static func hexColor(def: ServiceDef?, name: String) -> String {
        if let d = def, d.key != "custom" { return d.colors.first ?? "#8e8e93" }
        let palette = ["#6364ff", "#0ea5a4", "#e0689a", "#f59e0b", "#3b82f6", "#10b981", "#7a5af8"]
        let h = name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xffff }
        return palette[h % palette.count]
    }
    static func glyph(def: ServiceDef?, name: String) -> String {
        if let d = def, d.key != "custom" { return d.glyph }
        return name.first.map { String($0).uppercased() } ?? "+"
    }
    /// Le même, avec un monogramme de `scale` fois la tuile.
    func glyph(_ scale: CGFloat) -> ServiceTile { var t = self; t.glyphScale = scale; return t }
    private var color: Color { Color(hex: Self.hexColor(def: def, name: name)) }
    private var glyph: String { Self.glyph(def: def, name: name) }

    var body: some View {
        ZStack {
            if let icon {
                Image(nsImage: icon).resizable().interpolation(.high).scaleEffect(padded ? 1.24 : 1)
            } else {
                Rectangle().fill(color)
                Text(glyph)
                    .font(.system(size: size * glyphScale, weight: .bold))
                    .foregroundStyle(def?.darkGlyph == true ? Color.black.opacity(0.8) : .white)
                    .minimumScaleFactor(0.5)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * (padded ? 0.225 : 0.27), style: .continuous))
    }
}

struct CountBadge: View {
    let count: Int
    var body: some View {
        Text(count > 999 ? "999+" : "\(count)")
            .font(.system(size: 11, weight: .semibold).monospacedDigit())
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .frame(minWidth: 20, minHeight: 18)
            .background(Capsule().fill(Theme.red))
    }
}

// MARK: - Contrôles

/// Zone cliquable AppKit, posée au-dessus du dessin SwiftUI. Sur macOS récent, la liste défilante de la barre latérale
/// s'étend jusqu'au haut de la fenêtre, sous la barre du haut, et reçoit à la place les clics des boutons SwiftUI qui s'y
/// trouvent : ces boutons passent donc par une vue AppKit, qui est au-dessus.
struct AppKitClick: NSViewRepresentable {
    @Binding var hover: Bool
    @Binding var down: Bool
    var help: String
    var action: () -> Void

    final class V: NSView {
        var onHover: (Bool) -> Void = { _ in }
        var onDown: (Bool) -> Void = { _ in }
        var onClick: () -> Void = {}
        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func updateTrackingAreas() {
            trackingAreas.forEach(removeTrackingArea)
            addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
            super.updateTrackingAreas()
        }
        override func mouseEntered(with e: NSEvent) { onHover(true) }
        override func mouseExited(with e: NSEvent) { onHover(false) }
        override func mouseDown(with e: NSEvent) { onDown(true) }
        override func mouseUp(with e: NSEvent) {
            onDown(false)
            if bounds.contains(convert(e.locationInWindow, from: nil)) { onClick() }
        }
    }

    func makeNSView(context: Context) -> V { V() }
    func updateNSView(_ v: V, context: Context) {
        v.onHover = { hover = $0 }
        v.onDown = { down = $0 }
        v.onClick = action
        v.toolTip = help.isEmpty ? nil : help
    }
}

/// Glyphe « réglages » des maquettes : deux curseurs (traits de 1,7 sur 16 × 16).
struct SlidersGlyph: View {
    var body: some View {
        Canvas { ctx, size in
            let k = size.width / 16
            var p = Path()
            for (a, b) in [((2.5, 4.5), (9.5, 4.5)), ((12.5, 4.5), (13.5, 4.5)), ((2.5, 11.5), (3.5, 11.5)), ((6.5, 11.5), (13.5, 11.5))] {
                p.move(to: CGPoint(x: a.0 * k, y: a.1 * k)); p.addLine(to: CGPoint(x: b.0 * k, y: b.1 * k))
            }
            p.addEllipse(in: CGRect(x: (11 - 1.5) * k, y: (4.5 - 1.5) * k, width: 3 * k, height: 3 * k))
            p.addEllipse(in: CGRect(x: (5 - 1.5) * k, y: (11.5 - 1.5) * k, width: 3 * k, height: 3 * k))
            ctx.stroke(p, with: .foreground, style: StrokeStyle(lineWidth: 1.7 * k, lineCap: .round, lineJoin: .round))
        }
        .frame(width: 16, height: 16)
    }
}

struct IconButton: View {
    let symbol: String
    /// Glyphe dessiné à la place du symbole système.
    var glyph: AnyView? = nil
    var size: CGFloat = 30
    var help: String = ""
    /// Clic reçu par une vue AppKit (boutons que la liste défilante de la barre latérale recouvre).
    var appKit = false
    var action: () -> Void
    @State private var hover = false
    @State private var down = false
    var body: some View {
        let icon = Group { if let glyph { glyph } else { Image(systemName: symbol).font(.system(size: 14, weight: .regular)) } }
            .foregroundStyle(Theme.text2)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(down ? Theme.fill2 : hover ? Theme.fill : .clear))
            .contentShape(Rectangle())
        Group {
            if appKit {
                icon.overlay(AppKitClick(hover: $hover, down: $down, help: help, action: action))
            } else {
                icon
                    .onHover { hover = $0 }
                    .gesture(DragGesture(minimumDistance: 0).onChanged { _ in down = true }.onEnded { v in
                        down = false
                        if abs(v.translation.width) < size, abs(v.translation.height) < size { action() }
                    })
                    .help(help)
            }
        }
            .accessibilityLabel(help)
            .accessibilityAddTraits(.isButton)
    }
}

/// Bouton d'un groupe de verre de la barre d'outils (navigation) : zone de 32 × 30, survol discret.
struct BarButton: View {
    let symbol: String
    let help: String
    var enabled = true
    var action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 13.5)).foregroundStyle(Theme.text2)
                .frame(width: 32, height: M.barItem)
                .background(Capsule().fill(hover && enabled ? Theme.fill2 : .clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : 0.35)
        .onHover { hover = $0 }
        .help(help).accessibilityLabel(help)
    }
}

/// Capsule d'action : remplissage discret, ou accent pour l'action par défaut.
struct CapsuleButtonStyle: ButtonStyle {
    var prominent = false
    var height: CGFloat = 32
    var hPad: CGFloat = 18
    /// Remplissage de la capsule secondaire : `Theme.fill` (par défaut des maquettes) ou `Theme.fill2` sur un fond déjà rempli.
    var fill: Color = Theme.fill
    /// Couleur du texte (rouge pour une action destructive) ; par défaut blanc sur l'accent, sinon la couleur du texte.
    var tint: Color? = nil
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(tint ?? (prominent ? Color.white : Theme.text))
            .padding(.horizontal, hPad)
            .frame(height: height)
            .background(Capsule().fill(prominent ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(fill)))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// Pastille de remplissage (champ de recherche, bouton rond de la barre d'outils).
struct PillBackground: ViewModifier {
    var height: CGFloat = 30
    func body(content: Content) -> some View {
        content.frame(height: height).background(Capsule().fill(Theme.sunken))
    }
}
extension View { func pill(height: CGFloat = 30) -> some View { modifier(PillBackground(height: height)) } }

/// Interrupteur du Mac (38 × 23) : le contrôle natif, à sa taille de réglages.
struct SwitchRow: View {
    let title: String
    var subtitle: String?
    @Binding var isOn: Bool
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13)).lineLimit(1)
                if let subtitle { Text(subtitle).font(.system(size: 12)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 8)
            Toggle("", isOn: $isOn).labelsHidden().toggleStyle(.switch).tint(Theme.switchOn)
        }
    }
}

/// Choix segmenté en capsule (réglages, catégories de la feuille d'ajout).
struct CapsuleSegmented<T: Hashable>: View {
    let options: [(T, String)]
    @Binding var selection: T
    var font: CGFloat = 12
    var hPad: CGFloat = 11
    /// Largeur totale : les choix se la partagent à parts égales (réglages) ; sans elle, chacun prend la place de son texte.
    var width: CGFloat? = nil
    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.0) { value, label in
                Text(label)
                    .font(.system(size: font, weight: .medium))
                    .lineLimit(1)
                    .foregroundStyle(selection == value ? Theme.text : Theme.text2)
                    .padding(.horizontal, width == nil ? hPad : 0).frame(maxWidth: width == nil ? nil : .infinity).frame(height: 24 + (font > 12 ? 4 : 0))
                    .background(Capsule().fill(selection == value ? Theme.segOn : .clear))
                    .contentShape(Capsule())
                    .onTapGesture { withAnimation(.easeOut(duration: 0.12)) { selection = value } }
            }
        }
        .padding(2)
        .background(Capsule().fill(Theme.sunken))
        .frame(width: width)
        .fixedSize(horizontal: width == nil, vertical: true)
    }
}

/// Menu local en capsule avec chevrons haut-bas.
struct PopupPill<T: Hashable>: View {
    let options: [(T, String)]
    @Binding var selection: T
    var body: some View {
        Menu {
            ForEach(options, id: \.0) { value, label in
                Button { selection = value } label: {
                    if selection == value { Label(label, systemImage: "checkmark") } else { Text(label) }
                }
            }
        } label: {
            HStack(spacing: 8) {
                Text(options.first { $0.0 == selection }?.1 ?? "").font(.system(size: 12, weight: .medium))
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(Theme.text2)
            }
            .padding(.leading, 11).padding(.trailing, 8).frame(height: 24)
            .background(Capsule().fill(Theme.sunken))
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
    }
}

// MARK: - Silhouette de l'icône (bulle à trois points)

/// La bulle de l'icône, dans le repère 64 × 64 de la maquette. Avec `holes`, les trois points sont découpés.
struct BubbleShape: Shape {
    var holes = true
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let s = min(rect.width, rect.height) / 64
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * s + (rect.width - 64 * s) / 2, y: rect.minY + y * s + (rect.height - 64 * s) / 2) }
        p.move(to: pt(23, 8)); p.addLine(to: pt(41, 8))
        p.addArc(tangent1End: pt(56, 8), tangent2End: pt(56, 23), radius: 15 * s)
        p.addLine(to: pt(56, 31))
        p.addArc(tangent1End: pt(56, 46), tangent2End: pt(41, 46), radius: 15 * s)
        p.addLine(to: pt(32, 46)); p.addLine(to: pt(20, 57)); p.addLine(to: pt(20, 46)); p.addLine(to: pt(23, 46))
        p.addArc(tangent1End: pt(8, 46), tangent2End: pt(8, 31), radius: 15 * s)
        p.addLine(to: pt(8, 23))
        p.addArc(tangent1End: pt(8, 8), tangent2End: pt(23, 8), radius: 15 * s)
        p.closeSubpath()
        if holes { for x in [22.0, 32.0, 42.0] { p.addEllipse(in: CGRect(x: pt(CGFloat(x) - 3.6, 23.4).x, y: pt(0, 23.4).y, width: 7.2 * s, height: 7.2 * s)) } }
        return p
    }
}
