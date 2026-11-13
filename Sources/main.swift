import AppKit

// `SOCiALS --check-l10n` : vérifie que chaque texte existe dans les quatre langues (utilisé par tests/check_l10n.sh).
if CommandLine.arguments.contains("--check-l10n") {
    let problems = L.problems()
    if problems.isEmpty { print("OK : \(L.table.count) textes × 4 langues"); exit(0) }
    print("Textes incomplets : \(problems.joined(separator: ", "))")
    exit(1)
}

// `SOCiALS --check-feed` : vérifie quels chemins comptent comme fil d'actualité (publications et profils restent permis).
if CommandLine.arguments.contains("--check-feed") {
    let cases: [(String, String, Bool)] = [
        ("ig", "https://www.instagram.com/", true), ("ig", "https://www.instagram.com", true), ("ig", "https://www.instagram.com/?variant=following", true),
        ("ig", "https://www.instagram.com/explore/", true), ("ig", "https://www.instagram.com/explore/tags/chat/", true), ("ig", "https://www.instagram.com/reels/", true),
        ("ig", "https://www.instagram.com/reels/Cxyz/", true), ("ig", "https://www.instagram.com/direct/inbox/", false), ("ig", "https://www.instagram.com/direct/t/123/", false),
        ("ig", "https://www.instagram.com/p/Cabc/", false), ("ig", "https://www.instagram.com/reel/Cabc/", false), ("ig", "https://www.instagram.com/someone/", false),
        ("ig", "https://www.instagram.com/accounts/login/", false), ("ig", "https://www.facebook.com/", false), ("ig", "https://l.instagram.com/?u=x", false),
        ("ig", "https://www.instagram.com/explorer/", false),
        ("fb", "https://www.facebook.com/", true), ("fb", "https://www.facebook.com/watch/", true), ("fb", "https://www.facebook.com/reel/123", true),
        ("fb", "https://www.facebook.com/messages/", false), ("fb", "https://www.facebook.com/messages/t/123", false), ("fb", "https://www.facebook.com/login/", false),
        ("fb", "https://www.facebook.com/someone", false), ("fb", "https://www.instagram.com/", false),
        ("x", "https://x.com/home", true), ("x", "https://x.com/explore", true), ("x", "https://x.com/explore/tabs/trending", true), ("x", "https://x.com/", false),
        ("x", "https://x.com/messages", false), ("x", "https://x.com/i/chat", false), ("x", "https://x.com/someone/status/1", false), ("x", "https://x.com/homework", false),
        ("li", "https://www.linkedin.com/feed/", true), ("li", "https://www.linkedin.com/feed", true), ("li", "https://www.linkedin.com/feed/update/urn:li:activity:1/", true),
        ("li", "https://www.linkedin.com/messaging/", false), ("li", "https://www.linkedin.com/in/someone/", false), ("li", "https://www.linkedin.com/uas/login", false),
        ("wa", "https://web.whatsapp.com/", false),
    ]
    var bad = 0
    for (k, u, want) in cases {
        let got = FeedRules.rule(for: k)?.isFeed(URL(string: u)!) ?? false
        if got != want { bad += 1; print("ÉCART \(k) \(u) : attendu \(want), obtenu \(got)") }
    }
    print(bad == 0 ? "OK : \(cases.count) adresses" : "\(bad) écart(s)")
    exit(bad == 0 ? 0 : 1)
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
