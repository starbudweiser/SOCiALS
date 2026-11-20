// SOCiALS — catalogue des services proposés, et compte (un service + sa session isolée).
import Foundation

enum Category: String, Codable, CaseIterable {
    case messaging, social, work, video, other
    var titleKey: String { "cat.\(rawValue)" }
}

struct ServiceDef: Identifiable {
    let key: String
    let name: String
    let url: String
    let cat: Category
    /// Couleur de la marque (une valeur) ou dégradé (plusieurs), du bas-gauche vers le haut-droit.
    let colors: [String]
    let glyph: String
    var darkGlyph = false
    /// Suffixes de domaine ouverts dans la fenêtre du service (le reste s'ouvre dans le navigateur).
    var hosts: [String] = []
    var needsURL = false
    /// Application externe : le service est un raccourci qui lance une appli du Mac (pas de site à charger).
    var isApp = false
    var bundleID: String? = nil
    var id: String { key }
}

enum Catalog {
    static let all: [ServiceDef] = [
        // messageries
        ServiceDef(key: "wa", name: "WhatsApp", url: "https://web.whatsapp.com", cat: .messaging, colors: ["#25d366"], glyph: "W", hosts: ["whatsapp.com", "whatsapp.net"]),
        ServiceDef(key: "ms", name: "Messenger", url: "https://www.messenger.com", cat: .messaging, colors: ["#0a7cff", "#a033ff", "#ff5c87"], glyph: "M", hosts: ["messenger.com", "facebook.com", "fbcdn.net"]),
        ServiceDef(key: "tg", name: "Telegram", url: "https://web.telegram.org/a/", cat: .messaging, colors: ["#2aabee"], glyph: "T", hosts: ["telegram.org", "t.me"]),
        ServiceDef(key: "gm", name: "Google Messages", url: "https://messages.google.com/web", cat: .messaging, colors: ["#1a73e8"], glyph: "G", hosts: ["google.com"]),
        ServiceDef(key: "sk", name: "Skype", url: "https://web.skype.com", cat: .messaging, colors: ["#00aff0"], glyph: "S", hosts: ["skype.com", "live.com", "microsoft.com"]),
        // Signal n'a pas de version web : raccourci vers Signal Desktop.
        ServiceDef(key: "sg", name: "Signal", url: "", cat: .messaging, colors: ["#3a76f0"], glyph: "S", isApp: true, bundleID: "org.whispersystems.signal-desktop"),
        // réseaux
        ServiceDef(key: "ig", name: "Instagram", url: "https://www.instagram.com", cat: .social, colors: ["#fdc468", "#fa7e1e", "#d62976", "#962fbf", "#4f5bd5"], glyph: "I", hosts: ["instagram.com", "facebook.com", "cdninstagram.com", "fbcdn.net"]),
        ServiceDef(key: "fb", name: "Facebook", url: "https://www.facebook.com", cat: .social, colors: ["#1877f2"], glyph: "f", hosts: ["facebook.com", "fbcdn.net", "messenger.com"]),
        ServiceDef(key: "x", name: "X", url: "https://x.com", cat: .social, colors: ["#111111"], glyph: "X", hosts: ["x.com", "twitter.com", "twimg.com"]),
        ServiceDef(key: "li", name: "LinkedIn", url: "https://www.linkedin.com", cat: .social, colors: ["#0a66c2"], glyph: "in", hosts: ["linkedin.com", "licdn.com"]),
        ServiceDef(key: "th", name: "Threads", url: "https://www.threads.com", cat: .social, colors: ["#1c1c1e"], glyph: "@", hosts: ["threads.com", "threads.net", "instagram.com", "facebook.com"]),
        ServiceDef(key: "bs", name: "Bluesky", url: "https://bsky.app", cat: .social, colors: ["#1185fe"], glyph: "B", hosts: ["bsky.app", "bsky.social"]),
        ServiceDef(key: "mt", name: "Mastodon", url: "https://mastodon.social", cat: .social, colors: ["#6364ff"], glyph: "M", hosts: ["mastodon.social"], needsURL: false),
        ServiceDef(key: "rd", name: "Reddit", url: "https://www.reddit.com", cat: .social, colors: ["#ff4500"], glyph: "R", hosts: ["reddit.com", "redd.it", "redditstatic.com"]),
        ServiceDef(key: "pn", name: "Pinterest", url: "https://www.pinterest.com", cat: .social, colors: ["#e60023"], glyph: "P", hosts: ["pinterest.com", "pinimg.com"]),
        ServiceDef(key: "tu", name: "Tumblr", url: "https://www.tumblr.com", cat: .social, colors: ["#36465d"], glyph: "t", hosts: ["tumblr.com"]),
        ServiceDef(key: "sc", name: "Snapchat", url: "https://www.snapchat.com/web", cat: .social, colors: ["#fffc00"], glyph: "S", darkGlyph: true, hosts: ["snapchat.com"]),
        // vidéo
        ServiceDef(key: "tt", name: "TikTok", url: "https://www.tiktok.com", cat: .video, colors: ["#010101"], glyph: "♪", hosts: ["tiktok.com", "tiktokcdn.com"]),
        ServiceDef(key: "yt", name: "YouTube", url: "https://www.youtube.com", cat: .video, colors: ["#ff0000"], glyph: "▶", hosts: ["youtube.com", "youtu.be", "ytimg.com", "google.com"]),
        ServiceDef(key: "tw", name: "Twitch", url: "https://www.twitch.tv", cat: .video, colors: ["#9146ff"], glyph: "T", hosts: ["twitch.tv", "twitchcdn.net"]),
        // travail
        ServiceDef(key: "dc", name: "Discord", url: "https://discord.com/app", cat: .work, colors: ["#5865f2"], glyph: "D", hosts: ["discord.com", "discordapp.com", "discord.gg"]),
        ServiceDef(key: "sl", name: "Slack", url: "https://app.slack.com", cat: .work, colors: ["#4a154b"], glyph: "S", hosts: ["slack.com", "slack-edge.com"]),
        ServiceDef(key: "tm", name: "Teams", url: "https://teams.microsoft.com", cat: .work, colors: ["#6264a7"], glyph: "T", hosts: ["microsoft.com", "office.com", "live.com", "microsoftonline.com", "skype.com"]),
        ServiceDef(key: "gl", name: "Gmail", url: "https://mail.google.com", cat: .work, colors: ["#ea4335"], glyph: "G", hosts: ["google.com", "gstatic.com"]),
        ServiceDef(key: "ol", name: "Outlook", url: "https://outlook.office.com/mail", cat: .work, colors: ["#0f6cbd"], glyph: "O", hosts: ["office.com", "microsoft.com", "live.com", "microsoftonline.com", "outlook.com"]),
        ServiceDef(key: "gh", name: "GitHub", url: "https://github.com", cat: .work, colors: ["#24292f"], glyph: "G", hosts: ["github.com", "githubusercontent.com", "githubassets.com", "github.io"]),
    ]

    /// Site libre : l'adresse est saisie par l'utilisateur.
    static let custom = ServiceDef(key: "custom", name: "", url: "", cat: .other, colors: ["#8e8e93"], glyph: "+", needsURL: true)

    /// Application libre : l'utilisateur choisit une appli du Mac.
    static let customApp = ServiceDef(key: "app", name: "", url: "", cat: .other, colors: ["#8e8e93"], glyph: "+", isApp: true)

    static func def(_ key: String) -> ServiceDef? { all.first { $0.key == key } }

    /// Fournisseurs d'identification : toujours ouverts dans la fenêtre du service, pour que la connexion aboutisse.
    static let authHosts = ["accounts.google.com", "appleid.apple.com", "login.microsoftonline.com", "login.live.com", "login.microsoft.com",
                            "github.com", "id.atlassian.com", "www.facebook.com", "m.facebook.com", "oauth.reddit.com", "api.twitter.com", "twitter.com"]
}

// MARK: - Fil d'actualité (refonte, étape 2)

/// Réglage d'un réseau : `timed` (messages d'abord, fil minuté), `closed` (jamais de fil), `open` (le site tel quel).
enum FeedMode: String, Codable, CaseIterable {
    case timed, closed, open
    var titleKey: String { "feed.mode.\(rawValue)" }
}

/// Adresses d'un réseau concerné : sa messagerie (départ), son fil (adresse ouverte) et les chemins qui comptent comme fil.
/// Les publications, profils et liens ouverts depuis une conversation restent permis : seuls ces chemins sont du fil.
struct FeedRule {
    let messages: String
    let feed: String
    /// Noms d'hôte du réseau : un chemin n'est du fil que sur ces hôtes (pas sur `l.instagram.com`, ni sur les domaines de connexion).
    let hosts: [String]
    /// Chemins égaux à la valeur (la racine `/`).
    let exact: [String]
    /// Chemins qui commencent par la valeur (`/explore`, `/explore/`, `/explore/tags/…`).
    let prefixes: [String]

    func isFeed(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme.hasPrefix("http"), let host = url.host?.lowercased(),
              hosts.contains(host) else { return false }
        var p = url.path.lowercased()
        if p.isEmpty { p = "/" }
        if exact.contains(p) { return true }
        return prefixes.contains { p == $0 || p.hasPrefix($0 + "/") || p.hasPrefix($0 + "?") }
    }
    var messagesURL: URL { URL(string: messages)! }
    var feedURL: URL { URL(string: feed)! }
}

enum FeedRules {
    /// Essais : `SOCIALS_FEED_TESTBASE=http://127.0.0.1:8099` remplace le domaine de chaque réseau par un serveur local.
    static let testBase: String? = ProcessInfo.processInfo.environment["SOCIALS_FEED_TESTBASE"]

    private static let real: [String: FeedRule] = [
        "ig": FeedRule(messages: "https://www.instagram.com/direct/inbox/", feed: "https://www.instagram.com/", hosts: ["instagram.com", "www.instagram.com", "m.instagram.com"],
                       exact: ["/"], prefixes: ["/explore", "/reels"]),
        "fb": FeedRule(messages: "https://www.facebook.com/messages/", feed: "https://www.facebook.com/", hosts: ["facebook.com", "www.facebook.com", "m.facebook.com", "web.facebook.com"],
                       exact: ["/", "/home.php"], prefixes: ["/watch", "/reel"]),
        "x": FeedRule(messages: "https://x.com/messages", feed: "https://x.com/home", hosts: ["x.com", "www.x.com", "twitter.com", "www.twitter.com", "mobile.twitter.com"],
                      exact: [], prefixes: ["/home", "/explore"]),
        "li": FeedRule(messages: "https://www.linkedin.com/messaging/", feed: "https://www.linkedin.com/feed/", hosts: ["linkedin.com", "www.linkedin.com"],
                       exact: [], prefixes: ["/feed"]),
    ]

    static func rule(for key: String) -> FeedRule? {
        guard let r = real[key] else { return nil }
        guard let base = testBase, let b = URL(string: base), let host = b.host else { return r }
        func swap(_ s: String) -> String {
            guard var c = URLComponents(string: s) else { return s }
            c.scheme = b.scheme; c.host = host; c.port = b.port
            return c.string ?? s
        }
        return FeedRule(messages: swap(r.messages), feed: swap(r.feed), hosts: [host], exact: r.exact, prefixes: r.prefixes)
    }
}

// MARK: - Le calme (refonte, étape 4)

/// Réglage « Prévenir » d'un compte ; nil : comme le reste (mode général). Voir `Calm.decide`.
enum CalmRule: String, Codable, CaseIterable {
    case now, workHours, moments, silent
    var titleKey: String { "calm.rule.\(rawValue)" }
}

struct Account: Codable, Identifiable, Equatable {
    var id = UUID()
    var key: String
    var label = ""
    /// Adresse choisie (site libre, instance Mastodon…) ; sinon celle du catalogue.
    var url: String?
    /// Nom affiché d'un site libre.
    var name: String?
    var notifications = true
    /// Le service a demandé l'autorisation d'envoyer des notifications : il reste éveillé si la préférence le demande.
    var wantsNotifications = false
    var lastURL: String?
    /// Application externe : emplacement choisi et identifiant (sert à la retrouver si elle a été déplacée).
    var appPath: String?
    var bundleID: String?
    /// Réglage du fil d'actualité ; nil : minuté pour les réseaux concernés (voir `feed`).
    var feedMode: FeedMode?
    /// Le compte alimente la liste des personnes (étape 3) ; nil : valeur par défaut (voir `followsPeople`).
    var inPeople: Bool?
    /// Exception du calme pour ce compte (Tout de suite, Heures de travail, Par moments, Silencieux) ; nil : comme le reste.
    var calm: CalmRule?
    /// Quand l'exception a été posée : l'ordre des exceptions dans Réglages › Le calme.
    var calmSince: Date?
    /// Protégé par Touch ID (étape 6) : fermé au lancement, il ne montre ni sa page, ni le texte, ni les images de ses messages tant qu'il n'est pas ouvert.
    var protected: Bool?

    init(key: String, label: String = "", url: String? = nil, name: String? = nil) {
        self.key = key; self.label = label; self.url = url; self.name = name
    }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        key = try c.decode(String.self, forKey: .key)
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? ""
        url = try c.decodeIfPresent(String.self, forKey: .url)
        name = try c.decodeIfPresent(String.self, forKey: .name)
        notifications = try c.decodeIfPresent(Bool.self, forKey: .notifications) ?? true
        wantsNotifications = try c.decodeIfPresent(Bool.self, forKey: .wantsNotifications) ?? false
        lastURL = try c.decodeIfPresent(String.self, forKey: .lastURL)
        appPath = try c.decodeIfPresent(String.self, forKey: .appPath)
        bundleID = try c.decodeIfPresent(String.self, forKey: .bundleID)
        feedMode = try c.decodeIfPresent(FeedMode.self, forKey: .feedMode)
        inPeople = try c.decodeIfPresent(Bool.self, forKey: .inPeople)
        calm = try c.decodeIfPresent(CalmRule.self, forKey: .calm)
        calmSince = try c.decodeIfPresent(Date.self, forKey: .calmSince)
        protected = try c.decodeIfPresent(Bool.self, forKey: .protected)
    }

    var def: ServiceDef? { Catalog.def(key) }
    /// Un interrupteur « services suivis » existe pour les messageries, les réseaux et le travail : ni vidéo, ni sites libres, ni applis du Mac.
    var canFollowPeople: Bool { !isApp && key != "custom" && [.messaging, .social, .work].contains(category) }
    /// Suivi par défaut : tout sauf les boîtes mail (Gmail, Outlook) ; jamais les applis du Mac.
    var followsPeople: Bool { canFollowPeople && (inPeople ?? !(key == "gl" || key == "ol")) }
    var isApp: Bool { key == "app" || def?.isApp == true }
    /// Un compte protégé par le verrou (jamais une application externe). Sa version « ouverte » ou « fermée » vit dans `LockCenter`.
    var isProtected: Bool { !isApp && protected == true }
    var displayName: String { name ?? def?.name ?? key }
    var category: Category { def?.cat ?? .other }
    var startURL: URL { URL(string: url ?? def?.url ?? "") ?? URL(string: "about:blank")! }
    /// Règles du fil si le service est concerné (Instagram, Facebook, X, LinkedIn), sinon nil.
    var feedRule: FeedRule? { isApp || url != nil && FeedRules.testBase == nil ? nil : FeedRules.rule(for: key) }
    /// Mode du fil : nil pour les autres services ; minuté par défaut.
    var feed: FeedMode? { feedRule == nil ? nil : (feedMode ?? .timed) }
    var hosts: [String] {
        var h = def?.hosts ?? []
        if let host = startURL.host { h.append(Account.baseDomain(host)) }
        return h
    }

    /// Domaine de base approximatif (les deux derniers segments, trois pour co.uk et semblables).
    static func baseDomain(_ host: String) -> String {
        let p = host.lowercased().split(separator: ".").map(String.init)
        guard p.count > 2 else { return host.lowercased() }
        let two = ["co", "com", "org", "net", "gov", "ac"]
        if p.count >= 3, two.contains(p[p.count - 2]), p.last!.count == 2 { return p.suffix(3).joined(separator: ".") }
        return p.suffix(2).joined(separator: ".")
    }

    func isInternal(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return true }
        if Catalog.authHosts.contains(host) { return true }
        if let t = FeedRules.testBase, URL(string: t)?.host?.lowercased() == host { return true }     // essais du fil
        return hosts.contains { host == $0 || host.hasSuffix("." + $0) }
    }
}
