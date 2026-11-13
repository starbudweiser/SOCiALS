// SOCiALS — éléments d'interface « Design Apple Stephan » : matières, couleurs système, capsules, tuiles de service.
// Mesures reprises des maquettes validées (voir la section « Design Apple Stephan » de Socle).
import AppKit
import SwiftUI

enum M {
    static let sidebar: CGFloat = 236
    static let rail: CGFloat = 72
    static let bar: CGFloat = 52
    static let rowHeight: CGFloat = 30
}

enum Theme {
    static func dyn(dark: NSColor, light: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { a in a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light })
    }
    /// Remplissage des capsules et du survol.
    static let fill = dyn(dark: NSColor(white: 1, alpha: 0.08), light: NSColor(white: 0, alpha: 0.05))
    /// Remplissage appuyé : ligne sélectionnée, onglet actif.
    static let fill2 = dyn(dark: NSColor(white: 1, alpha: 0.15), light: NSColor(white: 0, alpha: 0.09))
    static let sep = Color(nsColor: .separatorColor)
    static let text2 = Color(nsColor: .secondaryLabelColor)
    static let text3 = Color(nsColor: .tertiaryLabelColor)
    static let red = Color(nsColor: .systemRed)
    static let green = Color(nsColor: .systemGreen)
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

    init(def: ServiceDef, size: CGFloat) { self.def = def; self.size = size; self.name = def.name }
    init(account: Account, icon: NSImage?, size: CGFloat) {
        self.def = account.def; self.name = account.displayName; self.icon = icon; self.size = size
        self.padded = account.isApp && icon != nil
    }

    private var colors: [Color] {
        if let d = def, d.key != "custom" { return d.colors.map { Color(hex: $0) } }
        let palette = ["#6364ff", "#0ea5a4", "#e0689a", "#f59e0b", "#3b82f6", "#10b981", "#7a5af8"]
        let h = name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xffff }
        return [Color(hex: palette[h % palette.count])]
    }
    private var glyph: String {
        if let d = def, d.key != "custom" { return d.glyph }
        return name.first.map { String($0).uppercased() } ?? "+"
    }

    var body: some View {
        ZStack {
            if let icon {
                Image(nsImage: icon).resizable().interpolation(.high).scaleEffect(padded ? 1.24 : 1)
            } else {
                Rectangle().fill(colors.count == 1 ? AnyShapeStyle(colors[0]) : AnyShapeStyle(LinearGradient(colors: colors, startPoint: .bottomLeading, endPoint: .topTrailing)))
                Text(glyph)
                    .font(.system(size: size * 0.5, weight: .bold))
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

struct IconButton: View {
    let symbol: String
    var size: CGFloat = 30
    var help: String = ""
    /// Clic reçu par une vue AppKit (boutons que la liste défilante de la barre latérale recouvre).
    var appKit = false
    var action: () -> Void
    @State private var hover = false
    @State private var down = false
    var body: some View {
        let icon = Image(systemName: symbol)
            .font(.system(size: 14, weight: .regular))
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

/// Capsule d'action : remplissage discret, ou accent pour l'action par défaut.
struct CapsuleButtonStyle: ButtonStyle {
    var prominent = false
    var height: CGFloat = 32
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .padding(.horizontal, 18)
            .frame(height: height)
            .background(Capsule().fill(prominent ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Theme.fill2)))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// Pastille de remplissage (champ de recherche, bouton rond de la barre d'outils).
struct PillBackground: ViewModifier {
    var height: CGFloat = 30
    func body(content: Content) -> some View {
        content.frame(height: height).background(Capsule().fill(Theme.fill))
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
            Toggle("", isOn: $isOn).labelsHidden().toggleStyle(.switch).tint(Theme.green)
        }
    }
}

/// Choix segmenté en capsule (réglages, catégories de la feuille d'ajout).
struct CapsuleSegmented<T: Hashable>: View {
    let options: [(T, String)]
    @Binding var selection: T
    var font: CGFloat = 12
    var hPad: CGFloat = 11
    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.0) { value, label in
                Text(label)
                    .font(.system(size: font))
                    .foregroundStyle(selection == value ? Color.primary : Theme.text2)
                    .padding(.horizontal, hPad).padding(.vertical, 4)
                    .background(Capsule().fill(selection == value ? Color(nsColor: .controlBackgroundColor).opacity(0.001) : .clear))
                    .background(Capsule().fill(selection == value ? Theme.fill2 : .clear))
                    .contentShape(Capsule())
                    .onTapGesture { withAnimation(.easeOut(duration: 0.12)) { selection = value } }
            }
        }
        .padding(2)
        .background(Capsule().fill(Theme.fill))
        .fixedSize()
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
                Text(options.first { $0.0 == selection }?.1 ?? "").font(.system(size: 12.5))
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(Theme.text2)
            }
            .padding(.leading, 13).padding(.trailing, 9).frame(height: 24)
            .background(Capsule().fill(Theme.fill2))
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
