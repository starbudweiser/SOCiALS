import AppKit

// `SOCiALS --check-l10n` : vérifie que chaque texte existe dans les quatre langues (utilisé par tests/check_l10n.sh).
if CommandLine.arguments.contains("--check-l10n") {
    let problems = L.problems()
    if problems.isEmpty { print("OK : \(L.table.count) textes × 4 langues"); exit(0) }
    print("Textes incomplets : \(problems.joined(separator: ", "))")
    exit(1)
}

// `SOCiALS --icon-test sortie.png` : l'icône de la barre de menus aux trois états, sur fond de barre sombre et claire, agrandie.
if let i = CommandLine.arguments.firstIndex(of: "--icon-test"), CommandLine.arguments.indices.contains(i + 1) {
    MainActor.assumeIsolated {
        let w: CGFloat = 420, h: CGFloat = 160, k: CGFloat = 4
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(w * k), pixelsHigh: Int(h * k), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.cgContext.scaleBy(x: k, y: k)
        for (row, dark) in [true, false].enumerated() {
            (dark ? NSColor(white: 0.12, alpha: 1) : NSColor(white: 0.93, alpha: 1)).setFill()
            NSRect(x: 0, y: h - CGFloat(row + 1) * 80, width: w, height: 80).fill()
            let text = dark ? NSColor.white : NSColor.black
            for (n, (alpha, label)) in [(1.0, ""), (1.0, " 12"), (0.45, " 12")].enumerated() {
                let x = 20 + CGFloat(n) * 130, y = h - CGFloat(row) * 80 - 50
                Presence.silhouette(22, alpha: alpha).draw(in: NSRect(x: x, y: y - 2, width: 22, height: 22))
                NSAttributedString(string: label, attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium), .foregroundColor: text.withAlphaComponent(alpha)]).draw(at: NSPoint(x: x + 22, y: y + 1))
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
    }
    exit(0)
}

let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.run()
