// Haut de fenêtre « Mix 2 » de Socle (modèle `swift/TitleBand.swift`) : boutons de fenêtre calés sur l'axe du bandeau.
// Maquette validée : maquettes/barre-de-titre, version A.
import AppKit
import SwiftUI

@MainActor
enum WindowChrome {
    static let barHeight: CGFloat = 52
    /// Distance entre le bord gauche de la fenêtre et le nom de l'appli.
    static let nameX: CGFloat = 104

    static func apply(_ window: NSWindow) {
        window.styleMask.insert(.fullSizeContentView)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden            // le titre reste défini (Mission Control, menu Fenêtre)
        window.titlebarSeparatorStyle = .none
        watch(window)
        DispatchQueue.main.async { placeButtons(window) }
    }

    /// Un changement de thème, de titre, de taille ou de focus remet la barre à 32 px sans prévenir : on surveille son cadre.
    private static func watch(_ window: NSWindow) {
        guard let container = window.standardWindowButton(.closeButton)?.superview?.superview else { return }
        let nc = NotificationCenter.default
        container.postsFrameChangedNotifications = true
        nc.addObserver(forName: NSView.frameDidChangeNotification, object: container, queue: nil) { [weak window, weak container] _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    if let window, let container, abs(container.frame.height - barHeight) > 0.5 { placeButtons(window) }
                }
            }
        }
        for name in [NSWindow.didResizeNotification, NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification, NSWindow.didExitFullScreenNotification] {
            nc.addObserver(forName: name, object: window, queue: .main) { [weak window] _ in
                DispatchQueue.main.async { MainActor.assumeIsolated { if let window { placeButtons(window) } } }
            }
        }
    }

    /// Pas de NSToolbar vide : sous macOS 27, elle recouvre le contenu SwiftUI.
    static func placeButtons(_ window: NSWindow) {
        guard !window.styleMask.contains(.fullScreen), let close = window.standardWindowButton(.closeButton),
              let container = close.superview?.superview else { return }
        let frame = NSRect(x: 0, y: window.frame.height - barHeight, width: window.frame.width, height: barHeight)
        if container.frame != frame { container.frame = frame }
        close.superview?.frame = container.bounds
        for (i, kind) in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton].enumerated() {
            guard let button = window.standardWindowButton(kind) else { continue }
            let o = NSPoint(x: 20 + CGFloat(i) * 23, y: (barHeight - button.frame.height) / 2)
            if button.frame.origin != o { button.setFrameOrigin(o) }
        }
    }
}

/// Zones vides du bandeau : elles déplacent la fenêtre (double-clic : agrandir), comme une barre de titre.
struct WindowDragArea: NSViewRepresentable {
    final class Handle: NSView {
        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 { window?.performZoom(nil) } else { window?.performDrag(with: event) }
        }
    }
    func makeNSView(context: Context) -> NSView { Handle() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

/// Fond du bandeau : surface, filet d'un pixel en bas, nom de l'appli (minuscule colorée) sur l'axe des boutons de fenêtre.
struct BandBackground: View {
    var title = "SOCiALS"
    var body: some View {
        WindowDragArea()
            .background(Theme.solid)
            .overlay(alignment: .leading) {
                brandText(title).font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.text).lineLimit(1)
                    .padding(.leading, WindowChrome.nameX).allowsHitTesting(false)
            }
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.sep).frame(height: 1).allowsHitTesting(false) }
            .frame(height: WindowChrome.barHeight)
    }
}
