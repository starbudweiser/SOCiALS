// Clair sable (Socle) jusque dans la barre de titre ; sombre commun de Socle.
import AppKit

extension NSWindow {
    @MainActor func sable() {
        titlebarAppearsTransparent = true
        backgroundColor = NSColor(name: nil) { a in
            a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(srgbRed: 0x13 / 255, green: 0x13 / 255, blue: 0x16 / 255, alpha: 1) : NSColor(srgbRed: 0xec / 255, green: 0xe3 / 255, blue: 0xd0 / 255, alpha: 1)
        }
    }
}
