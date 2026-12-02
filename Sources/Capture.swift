// SOCiALS — images des fenêtres pour les captures (`--capture`, `--capture-settings`, `--capture-about`, `--capture-glance`).
// SOCIALS_CAPTURE_SCALE=2 : les vues sont redessinées à 2× au lieu d'être prises au serveur de fenêtres, pour des captures Retina
// même sur un écran 1× (docs PDF). Sans la variable, rien ne change.
import AppKit
import WebKit

enum Capture {
    static let scale: CGFloat = {
        let s = ProcessInfo.processInfo.environment["SOCIALS_CAPTURE_SCALE"].flatMap(Double.init) ?? 1
        return CGFloat(max(1, min(s, 4)))
    }()

    private static func bitmap(_ size: NSSize) -> NSBitmapImageRep? {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int((size.width * scale).rounded()), pixelsHigh: Int((size.height * scale).rounded()),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        rep?.size = size
        return rep
    }

    /// Image d'une fenêtre, sans ombre. À 1× : le serveur de fenêtres. Au-delà : ses vues redessinées (les vues WebKit restent vides,
    /// leurs pages s'ajoutent par `web(_:)`), coins arrondis pour une fenêtre à barre de titre.
    static func image(of w: NSWindow) -> NSImage? {
        if scale > 1, let v = w.contentView?.superview ?? w.contentView, let rep = bitmap(v.bounds.size), let ctx = NSGraphicsContext(bitmapImageRep: rep) {
            v.displayIgnoringOpacity(v.bounds, in: ctx)
            let img = NSImage(size: v.bounds.size)
            if w.styleMask.contains(.titled), let out = bitmap(v.bounds.size), let octx = NSGraphicsContext(bitmapImageRep: out) {
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = octx
                NSBezierPath(roundedRect: NSRect(origin: .zero, size: v.bounds.size), xRadius: 16, yRadius: 16).addClip()
                rep.draw(in: NSRect(origin: .zero, size: v.bounds.size))
                NSGraphicsContext.restoreGraphicsState()
                img.addRepresentation(out)
            } else {
                img.addRepresentation(rep)
            }
            return img
        }
        guard let cg = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(w.windowNumber), [.boundsIgnoreFraming, .bestResolution]) else { return nil }
        return NSImage(cgImage: cg, size: w.frame.size)
    }

    /// Réglage de l'instantané d'une page : à la même échelle que la capture.
    static func web(_ wv: WKWebView) -> WKSnapshotConfiguration? {
        guard scale > 1 else { return nil }
        let cfg = WKSnapshotConfiguration()
        cfg.snapshotWidth = NSNumber(value: Double(wv.bounds.width * scale))
        return cfg
    }

    /// Écrit l'image en PNG, à `scale` pixels par point.
    static func write(_ img: NSImage, to path: String) {
        let url = URL(fileURLWithPath: path)
        if scale > 1, let rep = bitmap(img.size), let ctx = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = ctx
            img.draw(in: NSRect(origin: .zero, size: img.size))
            NSGraphicsContext.restoreGraphicsState()
            try? rep.representation(using: .png, properties: [:])?.write(to: url)
            return
        }
        if let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) { try? rep.representation(using: .png, properties: [:])?.write(to: url) }
    }
}
