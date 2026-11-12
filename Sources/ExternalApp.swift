// SOCiALS — applications externes (Signal Desktop, etc.) : un raccourci qui les lance, sans afficher leur contenu.
import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
enum AppLink {
    /// Emplacement de l'appli : celui enregistré s'il existe encore, sinon retrouvé par son identifiant.
    static func url(for a: Account) -> URL? {
        if let p = a.appPath, FileManager.default.fileExists(atPath: p) { return URL(fileURLWithPath: p) }
        if let id = a.bundleID ?? a.def?.bundleID { return NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) }
        return nil
    }

    static func installed(bundleID: String) -> URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) }
    static func bundleID(at url: URL) -> String? { Bundle(url: url)?.bundleIdentifier }
    static func icon(at url: URL) -> NSImage { NSWorkspace.shared.icon(forFile: url.path) }

    static func displayName(at url: URL) -> String {
        let b = Bundle(url: url)
        return (b?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (b?.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? url.deletingPathExtension().lastPathComponent
    }

    static func isRunning(bundleID: String?) -> Bool {
        guard let bundleID else { return false }
        return !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
    }

    /// Fenêtre de choix d'une appli (dossier Applications).
    static func choose() -> URL? {
        let p = NSOpenPanel()
        p.allowedContentTypes = [.application]
        p.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        p.canChooseDirectories = false
        p.allowsMultipleSelection = false
        p.message = L.t("add.app.panel")
        return p.runModal() == .OK ? p.url : nil
    }

    /// Lance l'appli, ou la met au premier plan si elle tourne déjà.
    static func launch(_ a: Account) {
        guard let url = url(for: a) else { return }
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: cfg) { _, _ in }
    }
}

/// Contenu affiché quand le service choisi est une application externe.
struct AppLauncherPanel: View {
    @ObservedObject var session: ServiceSession

    var body: some View {
        let a = session.account
        let found = session.appURL != nil
        VStack(spacing: 0) {
            if let icon = session.icon {
                Image(nsImage: icon).resizable().interpolation(.high).frame(width: 84, height: 84).opacity(found ? 1 : 0.5)
            } else {
                ServiceTile(account: a, icon: nil, size: 72)
            }
            Text(a.displayName).font(.system(size: 19, weight: .bold)).padding(.top, 16)
            brandText(found ? L.t("app.text", a.displayName) : L.t("app.missing.text", a.displayName))
                .font(.system(size: 12.5)).foregroundStyle(Theme.text2)
                .multilineTextAlignment(.center).frame(maxWidth: 360).padding(.top, 5)
            if found {
                Button(L.t("app.open", a.displayName)) { session.launchApp() }
                    .buttonStyle(CapsuleButtonStyle(prominent: true)).padding(.top, 22)
            } else {
                Button(L.t("add.app.choose")) { session.chooseApp() }
                    .buttonStyle(CapsuleButtonStyle(prominent: true)).padding(.top, 22)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
