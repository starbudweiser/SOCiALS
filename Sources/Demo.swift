// SOCiALS — mode démonstration (`SOCIALS_DEMO=1`) : les comptes et le contenu des maquettes, sans réseau ni écriture sur le disque.
// Sert à comparer l'appli à la maquette par capture (`--capture`). Jamais utilisé en usage normal.
import Foundation

enum DemoMode {
    static var enabled: Bool { ProcessInfo.processInfo.environment["SOCIALS_DEMO"] == "1" }
    /// Essais de la page d'erreur (C6) : `--offline` fait échouer le chargement comme sans réseau ; `--loading` fige un chargement à 62 %.
    static var offline: Bool { CommandLine.arguments.contains("--offline") }
    static var loading: Bool { CommandLine.arguments.contains("--loading") }

    /// `--feed <état>` : écran du fil d'actualité posé sur Instagram (voir `FeedCenter.applyDemo`).
    static var feedState: String? {
        let a = CommandLine.arguments
        guard let i = a.firstIndex(of: "--feed"), a.indices.contains(i + 1) else { return nil }
        return a[i + 1]
    }

    static func file() -> StoreFile {
        func a(_ k: String, _ l: String = "") -> Account { var x = Account(key: k, label: l); x.wantsNotifications = false; return x }
        if let state = feedState {
            // liste des maquettes du fil : Instagram choisi ; en « balance », X est fermé et LinkedIn libre (maquette F6)
            var ig = a("ig"), x = a("x"), li = a("li")
            if state == "closed" { ig.feedMode = .closed }
            if state == "balance" { x.feedMode = .closed; li.feedMode = .open }
            let list = [a("wa"), a("ms"), a("tg"), a("sg"), ig, a("fb"), x, li, a("sl"), a("gl")]
            return StoreFile(accounts: list, selected: ig.id)
        }
        let list = [a("wa"), a("ms"), a("tg"), a("gm"), a("ig", "Perso"), a("ig", "Pro"), a("x"), a("li"), a("th"), a("bs"), a("sl"), a("dc"), a("tm")]
        let sel = ProcessInfo.processInfo.environment["SOCIALS_DEMO_SELECT"] ?? "wa"
        let selectedAccount = list.first { $0.key == sel && ($0.label == "Pro" || sel != "ig") } ?? list[0]
        return StoreFile(accounts: list, selected: selectedAccount.id)
    }

    /// Non lus et veilles de la maquette : Threads et Discord dorment.
    @MainActor static func decorate(_ m: AppModel) {
        let unread: [String: Int] = ["wa": 3, "ms": 5, "tg": 2]
        for a in m.accounts {
            guard let s = m.sessions[a.id] else { continue }
            if let n = unread[a.key] { s.unread = n }
            if a.key == "ig", a.label == "Pro" { s.unread = 2 }
            if m.accounts.contains(where: { $0.key == "sg" }) { s.unread = ["wa": 2, "ms": 1, "sl": 3][a.key] ?? 0; s.demoAwake = true; continue }
            let sleeping = (a.key == "th" || a.key == "dc")
            s.demoAwake = !sleeping
        }
    }
}

enum DemoContent {
    /// Contenu fictif du service sélectionné en démonstration (messagerie sombre pour WhatsApp, fil clair pour Instagram).
    static func html(for key: String) -> String? {
        guard DemoMode.enabled else { return nil }
        if key == "ig" { return ["minute", "done", "run"].contains(DemoMode.feedState ?? "") || DemoMode.feedState == nil ? feed : chat }
        return chat
    }

    private static let chat = """
    <!doctype html><meta charset="utf-8"><style>
    *{box-sizing:border-box;margin:0;padding:0}html,body{height:100%}body{display:flex;background:#0b141a;color:#e9edef;font:13px -apple-system,sans-serif}
    .cl{width:310px;background:#111b21;border-right:1px solid rgba(255,255,255,.07);display:flex;flex-direction:column}
    .cl h4{padding:16px 16px 10px;font-size:19px;font-weight:700}.cs{margin:0 12px 8px;height:34px;border-radius:9px;background:#202c33;color:#8696a0;display:flex;align-items:center;padding:0 12px;font-size:12.5px}
    .ci{display:flex;gap:12px;padding:10px 16px;align-items:center}.ci.on{background:#2a3942}.av{width:44px;height:44px;border-radius:50%;flex:none;display:grid;place-items:center;font-weight:600;color:#fff;font-size:15px}
    .t{flex:1;min-width:0}.t b{font-weight:500;display:block}.t span{display:block;color:#8696a0;font-size:12.5px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    em{font-style:normal;font-size:11px;color:#8696a0;align-self:flex-start;margin-top:3px}
    .u{background:#25d366;color:#0b141a;font-weight:700;font-size:11px;min-width:19px;height:19px;border-radius:10px;display:grid;place-items:center;margin-top:20px;margin-left:-26px}
    .cv{flex:1;display:flex;flex-direction:column}.h{height:58px;background:#202c33;display:flex;align-items:center;gap:12px;padding:0 16px}.h small{display:block;color:#8696a0;font-size:12px}
    .ms{flex:1;padding:22px 7%;display:flex;flex-direction:column;gap:7px;justify-content:flex-end}
    .m{max-width:62%;padding:7px 11px 6px;border-radius:9px;background:#202c33;line-height:1.35}.m.o{align-self:flex-end;background:#005c4b}.m small{display:block;text-align:right;font-size:10.5px;color:#8696a0;margin-top:2px}
    .c{height:58px;background:#202c33;display:flex;align-items:center;padding:0 16px}.c div{flex:1;height:38px;border-radius:9px;background:#2a3942;display:flex;align-items:center;padding:0 14px;color:#8696a0}
    </style>
    <div class="cl"><h4>Discussions</h4><div class="cs">Rechercher</div>
    <div class="ci on"><div class="av" style="background:#7a5af8">LM</div><div class="t"><b>Léa Martin</b><span>On se retrouve à 19 h ?</span></div><em>10:43</em><div class="u">2</div></div>
    <div class="ci"><div class="av" style="background:#0ea5a4">AT</div><div class="t"><b>Atelier — équipe</b><span>Karim : le build est prêt</span></div><em>10:12</em><div class="u">1</div></div>
    <div class="ci"><div class="av" style="background:#e0689a">M</div><div class="t"><b>Maman</b><span>Appelle-moi quand tu peux</span></div><em>9:30</em></div>
    <div class="ci"><div class="av" style="background:#f59e0b">JS</div><div class="t"><b>Julie (Studio)</b><span>Super, merci pour les fichiers</span></div><em>Hier</em></div>
    <div class="ci"><div class="av" style="background:#3b82f6">GR</div><div class="t"><b>Groupe rando</b><span>Photo</span></div><em>Hier</em></div>
    <div class="ci"><div class="av" style="background:#10b981">K</div><div class="t"><b>Karim</b><span>D'accord, je regarde ça</span></div><em>Mar.</em></div></div>
    <div class="cv"><div class="h"><div class="av" style="background:#7a5af8;width:38px;height:38px;font-size:13px">LM</div><div><b style="font-weight:500">Léa Martin</b><small>en ligne</small></div></div>
    <div class="ms"><div class="m">Tu as vu la nouvelle version ?<small>10:41</small></div><div class="m o">Oui, elle est top. On la teste ce soir ?<small>10:42</small></div><div class="m">Parfait. On se retrouve à 19 h ?<small>10:43</small></div></div>
    <div class="c"><div>Écrivez un message</div></div></div>
    """

    private static let feed = """
    <!doctype html><meta charset="utf-8"><style>
    *{box-sizing:border-box;margin:0;padding:0}html,body{height:100%}body{background:#fafafa;color:#262626;font:13px -apple-system,sans-serif;display:flex;justify-content:center}
    .fc{width:470px;padding:22px 0;display:flex;flex-direction:column;gap:16px}.st{display:flex;gap:16px}.st div{display:flex;flex-direction:column;align-items:center;gap:5px;font-size:11.5px;color:#444}
    .st i{width:58px;height:58px;border-radius:50%;padding:3px;display:block;background:linear-gradient(45deg,#fdc468,#d62976,#4f5bd5)}.st i::after{content:"";display:block;width:100%;height:100%;border-radius:50%;border:3px solid #fafafa;background:var(--c)}
    .post{background:#fff;border:1px solid #e6e6e6;border-radius:6px}.ph{display:flex;align-items:center;gap:10px;padding:10px 12px;font-weight:600}.ph small{display:block;font-weight:400;color:#737373;font-size:11.5px}
    .av{width:34px;height:34px;border-radius:50%;background:#f59e0b;color:#fff;display:grid;place-items:center;font-size:12px}
    .img{height:330px;background:linear-gradient(140deg,#f6d365,#fda085 55%,#f093fb)}
    @media (prefers-color-scheme: dark){body{background:#1c1c1f;color:#f5f5f7}.post{background:#1c1c1f;border-color:rgba(255,255,255,.1)}.st div{color:#c7c7cc}.st i::after{border-color:#1c1c1f}.ph small{color:#8e8e93}}</style>
    <div class="fc"><div class="st"><div><i style="--c:#f59e0b"></i>Atelier</div><div><i style="--c:#0ea5a4"></i>Studio</div><div><i style="--c:#7a5af8"></i>Coulisses</div><div><i style="--c:#e0689a"></i>Offres</div><div><i style="--c:#3b82f6"></i>Presse</div></div>
    <div class="post"><div class="ph"><div class="av">AS</div><div>atelier.starbud<small>Paris</small></div></div><div class="img"></div></div></div>
    """
}
