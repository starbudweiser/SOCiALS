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

    /// `--people <état>` : écran de la vue Personnes posé sur une liste fictive (list, later, merge, goto, intro, calm ; voir `PeopleStore.loadDemo`).
    static var peopleState: String? {
        let a = CommandLine.arguments
        guard let i = a.firstIndex(of: "--people"), a.indices.contains(i + 1) else { return nil }
        return a[i + 1]
    }
    /// `--people-ingest "Nom|clé|texte"` (autant de fois que voulu) : simule une notification reçue par le compte de cette clé.
    static var peopleIngests: [String] {
        let a = CommandLine.arguments
        return a.indices.compactMap { a[$0] == "--people-ingest" && a.indices.contains($0 + 1) ? a[$0 + 1] : nil }
    }
    /// `--people-bridge` : essai de bout en bout du pont de notifications avec une page de démonstration (capture, avatar, rejeu du clic).
    static var bridge: Bool { CommandLine.arguments.contains("--people-bridge") }
    /// `--calm <état>` : écran du calme sur une liste fictive (before = L1, digest = L3, settings = L5 avec `--capture-settings --tab 2`).
    /// `--calm-deliver` pose `before`, `--calm-notify` pose `digest`, quand aucun état n'est donné.
    static var calmState: String? {
        let a = CommandLine.arguments
        if let i = a.firstIndex(of: "--calm"), a.indices.contains(i + 1) { return a[i + 1] }
        if a.contains("--calm-deliver") { return "before" }
        if a.contains("--calm-notify") { return "digest" }
        return nil
    }
    /// `--glance <état>` : le coup d'œil sur la liste fictive des maquettes O2 à O4 (open, calm, wide). `--glance-cycle N` l'ouvre puis le ferme N fois.
    static var glanceState: String? {
        let a = CommandLine.arguments
        if let i = a.firstIndex(of: "--glance"), a.indices.contains(i + 1) { return a[i + 1] }
        if a.contains("--glance-cycle") || a.contains("--capture-glance") || a.contains("--menu-icon-capture") { return "open" }
        return nil
    }
    /// `--lock <état>` : le verrou sur la liste fictive des maquettes V1 à V5 (locked, names, open, glance ; settings avec `--capture-settings --tab 7`).
    /// `--curtain <état>` : le rideau (window = V3, glance = V4). Voir `AppDelegate.scheduleLockDemo`.
    static var lockState: String? {
        let a = CommandLine.arguments
        if let i = a.firstIndex(of: "--lock"), a.indices.contains(i + 1) { return a[i + 1] }
        if a.contains("--lock-act") || a.contains("--lock-auth") { return "locked" }
        if a.contains("--capture-settings"), let i = a.firstIndex(of: "--tab"), a.indices.contains(i + 1), a[i + 1] == "7", curtainState == nil { return "settings" }
        return nil
    }
    static var curtainState: String? {
        let a = CommandLine.arguments
        guard let i = a.firstIndex(of: "--curtain"), a.indices.contains(i + 1) else { return nil }
        return a[i + 1]
    }
    static var lockList: Bool { lockState != nil || curtainState != nil }
    /// Les états du coup d'œil, de la vue Personnes, du calme et du verrou posent tous la liste des comptes des maquettes de la vue Personnes.
    static var peopleList: Bool { peopleState != nil || bridge || calmState != nil || glanceState != nil || lockList }
    /// Le mot cherché dans la palette ⌘K en démonstration (G5).
    static var quickQuery: String? { peopleState == "goto" ? "ma" : nil }

    /// Le verrou : Nora Blanc (compte protégé) est la personne ouverte, sauf avec les noms masqués (la ligne du compte la remplace) et sous le rideau (Léa).
    @MainActor static func pickLockPerson(_ m: AppModel) {
        let name = curtainState != nil ? "Léa Martin" : lockState == "names" ? "" : "Nora Blanc"
        guard let p = PeopleStore.shared.people.first(where: { $0.displayName == name }) else { return }
        m.currentPersonID = p.id
    }

    /// La personne ouverte par chaque état de la maquette : Léa Martin, avec le compte du dernier message.
    @MainActor static func pickPerson(_ m: AppModel, _ state: String) {
        guard ["list", "later", "merge", "goto"].contains(state), let p = PeopleStore.shared.people.first(where: { $0.displayName == "Léa Martin" }) else { return }
        m.currentPersonID = p.id
    }

    static func file() -> StoreFile {
        func a(_ k: String, _ l: String = "") -> Account { var x = Account(key: k, label: l); x.wantsNotifications = false; return x }
        if lockList {
            // V5 : WhatsApp · Pro, WhatsApp · Perso et Gmail · Pro ; sinon la liste des maquettes V1 à V4 (WhatsApp · Pro est protégé)
            var pro = a("wa", "Pro"); pro.protected = true
            let perso = a("wa", "Perso")
            if lockState == "settings" {
                var gmail = a("gl", "Pro"); gmail.protected = true
                return StoreFile(accounts: [pro, perso, gmail], selected: nil)
            }
            let list = [pro, perso, a("ms"), a("ig"), a("tg"), a("sl"), a("dc")]
            return StoreFile(accounts: list, selected: curtainState == "window" ? perso.id : pro.id)
        }
        if peopleList {
            // la liste des comptes des maquettes de la vue Personnes : W M I T S D G
            let list = bridge ? [a("wa"), a("ms")] : [a("wa"), a("ms"), a("ig"), a("tg"), a("sl"), a("dc"), a("gl")]
            let state = peopleState ?? ""
            return StoreFile(accounts: list, selected: ["intro", "calm"].contains(state) || calmState != nil || glanceState != nil ? nil : list[0].id)
        }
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
        if peopleList {
            // vue Personnes : points rouges sur WhatsApp, Messenger et Slack (G1), aucun quand tout est calme (L1 : avant le résumé)
            let quiet = bridge || ["intro", "calm"].contains(peopleState ?? "") || ["before", "settings"].contains(calmState ?? "")
            for a in m.accounts { m.sessions[a.id]?.unread = quiet ? 0 : ["wa": 3, "ms": 1, "sl": 3][a.key] ?? 0; m.sessions[a.id]?.demoAwake = true }
            return
        }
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
        if DemoMode.bridge, key == "wa" { return bridge }
        if DemoMode.glanceState != nil, key == "ms" { return glanceMessenger }
        if DemoMode.glanceState != nil, key == "wa" { return glanceWide }
        if key == "ig" { return ["minute", "done", "run"].contains(DemoMode.feedState ?? "") || DemoMode.feedState == nil ? feed : chat }
        return chat
    }

    /// Essai du pont : une page qui envoie quatre notifications (icône en `data:`, icône en `blob:`, titre égal au nom du service, écouteur `click`),
    /// dont le clic change le texte de la page.
    private static let bridge = """
    <!doctype html><meta charset="utf-8"><style>body{font:14px -apple-system,sans-serif;background:#0b141a;color:#e9edef;padding:30px}#s{font-size:22px;margin-top:16px}</style>
    <h2>Pont de notifications (essai)</h2><div id="s">En attente</div><pre id="d"></pre>
    <script>
    function av(c,t,cb){var k=document.createElement('canvas');k.width=k.height=96;var x=k.getContext('2d');x.fillStyle=c;x.fillRect(0,0,96,96);x.fillStyle='#fff';x.font='bold 44px sans-serif';x.textAlign='center';x.textBaseline='middle';x.fillText(t,48,52);cb(k);}
    function fire(name,body,icon,tag){var n=new Notification(name,{body:body,icon:icon,tag:tag});n.onclick=function(){document.getElementById('s').textContent='clic rejoué : '+name;};}
    setTimeout(function(){document.getElementById('d').textContent=JSON.stringify({ts:String(Notification.prototype.addEventListener),name:Notification.prototype.addEventListener.name,len:Notification.prototype.addEventListener.length,
      leak:Object.getOwnPropertyNames(window).filter(function(k){return /^(sc|sr)[0-9a-f]{10}$/i.test(k)||['table','order','seq','lst','_fetch','note','linkOf'].indexOf(k)>=0;}),webkit:!!(window.webkit&&window.webkit.messageHandlers)});},300);
    setTimeout(function(){av('#7a5af8','LM',function(k){fire('Léa Martin','On se retrouve à 19 h ?',k.toDataURL('image/png'),'a');});},700);
    setTimeout(function(){av('#0ea5a4','KB',function(k){k.toBlob(function(b){fire('Karim Benali','Tu passes à quelle heure ?',URL.createObjectURL(b),'b');});});},1200);
    setTimeout(function(){new Notification('WhatsApp',{body:'sans auteur : ignoré'});},1500);
    setTimeout(function(){document.title='(3) WhatsApp';},2200);
    setTimeout(function(){document.title='WhatsApp';},5200);        // le compteur du service revient à zéro : « lu »
    setTimeout(function(){var n=new Notification('Équipe Atlas',{body:'Sophie : la démo est prête'});n.addEventListener('click',function(){document.getElementById('s').textContent='écouteur click : Équipe Atlas';});},1700);
    </script>
    """

    /// Coup d'œil O2 : la page de Messenger (maquette), qui s'adapte à toute largeur.
    private static let glanceMessenger = """
    <!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width"><style>
    :root{--bg:#1c1c1f;--in:#2b2b30;--fill:rgba(255,255,255,.08);--t2:#98989f;--sep:rgba(255,255,255,.1);--tx:#f5f5f7}
    @media (prefers-color-scheme: light){:root{--bg:#fff;--in:#efeff3;--fill:rgba(0,0,0,.05);--t2:#6e6e73;--sep:rgba(0,0,0,.1);--tx:#1d1d1f}}
    *{box-sizing:border-box;margin:0;padding:0}html,body{height:100%}body{display:flex;flex-direction:column;background:var(--bg);color:var(--tx);font:13px -apple-system,sans-serif}
    .h{height:56px;flex:none;display:flex;align-items:center;gap:10px;padding:0 12px;box-shadow:0 .5px 0 var(--sep)}.av{width:36px;height:36px;border-radius:50%;background:linear-gradient(135deg,#4fc3ff,#2a7bf5);color:#fff;display:grid;place-items:center;font-weight:600;font-size:13px}
    .h b{display:block;font-weight:600}.h small{color:var(--t2);font-size:11.5px}.ic{color:#0a7cff;font-size:20px}
    .ms{flex:1;padding:14px 14px 10px;display:flex;flex-direction:column;justify-content:flex-end;gap:5px}
    .b{max-width:72%;padding:8px 12px;border-radius:18px;line-height:1.36}.i{background:var(--in);align-self:flex-start}.o{background:#0a7cff;color:#fff;align-self:flex-end}
    .d{align-self:center;color:var(--t2);font-size:11px;margin:8px 0}
    .c{height:54px;flex:none;display:flex;align-items:center;gap:12px;padding:0 12px}.c div{flex:1;height:36px;border-radius:18px;background:var(--fill);display:flex;align-items:center;padding:0 14px}
    .c input{flex:1;background:none;border:0;outline:0;color:var(--tx);font:13px -apple-system,sans-serif}
    </style>
    <div class="h"><span class="ic">‹</span><div class="av">KB</div><div style="flex:1"><b>Karim Benali</b><small>Actif il y a 5 min</small></div><span class="ic">✆</span><span class="ic">▭</span></div>
    <div class="ms"><div class="b o">Merci pour mardi soir, c'était super.</div><div class="b i">Avec plaisir ! On remet ça vite.</div><div class="d">Aujourd'hui 17:44</div>
    <div class="b i">Salut ! Léa t'a dit pour samedi ?</div><div class="b o">Oui, chez Fernand à 20 h 30.</div><div class="b i">Top. Tu passes à quelle heure ? Je peux te prendre en voiture.</div></div>
    <div class="c"><span class="ic">⊕</span><span class="ic">▣</span><div><input value="Vers 20 h, merci !" id="t"></div><span class="ic">✎</span></div>
    <script>document.getElementById('t').focus();</script>
    """

    /// Coup d'œil O4 : la page de WhatsApp (maquette), deux colonnes, d'au moins 760 px de large (elle déborde à 440 px).
    private static let glanceWide = """
    <!doctype html><meta charset="utf-8"><style>
    :root{--bg:#161618;--pane:#1c1c1f;--in:#2b2b30;--out:#144d37;--fill:rgba(255,255,255,.08);--t2:#98989f;--sep:rgba(255,255,255,.1);--tx:#f5f5f7;--hl:#2a2a2e}
    @media (prefers-color-scheme: light){:root{--bg:#efeae2;--pane:#fff;--in:#fff;--out:#d9fdd3;--fill:rgba(0,0,0,.05);--t2:#6e6e73;--sep:rgba(0,0,0,.1);--tx:#111b21;--hl:#f0f2f5}}
    *{box-sizing:border-box;margin:0;padding:0}html,body{height:100%}body{display:flex;min-width:792px;background:var(--bg);color:var(--tx);font:13px -apple-system,sans-serif}
    .cl{width:330px;flex:none;border-right:.5px solid var(--sep);background:var(--pane);display:flex;flex-direction:column}
    .cl h4{padding:16px 16px 10px;font-size:19px;font-weight:700}.cs{margin:0 14px 10px;height:34px;border-radius:17px;background:var(--fill);color:var(--t2);display:flex;align-items:center;padding:0 14px}
    .ch{display:flex;gap:6px;padding:0 14px 8px}.ch span{height:26px;padding:0 11px;border-radius:13px;background:var(--fill);font-size:12px;color:var(--t2);display:inline-flex;align-items:center}.ch .on{background:rgba(33,192,99,.18);color:#21c063;font-weight:600}
    .ci{display:flex;gap:12px;padding:10px 16px;align-items:center;height:66px}.ci.on{background:var(--hl)}.av{width:44px;height:44px;border-radius:50%;flex:none;display:grid;place-items:center;font-weight:600;color:#fff;font-size:14px}
    .t{flex:1;min-width:0}.t b{font-weight:500;display:block}.t span{display:block;color:var(--t2);font-size:12.5px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    em{font-style:normal;font-size:11px;color:var(--t2);align-self:flex-start;margin-top:8px}.u{background:#21c063;color:#fff;font-weight:700;font-size:11px;min-width:20px;height:20px;border-radius:10px;display:grid;place-items:center;margin-left:-30px;margin-top:26px}
    .cv{flex:1;min-width:0;display:flex;flex-direction:column}.h{height:68px;display:flex;align-items:center;gap:12px;padding:0 14px;border-bottom:.5px solid var(--sep);background:var(--pane)}.h small{display:block;color:var(--t2);font-size:12px}
    .ms{flex:1;padding:18px 7%;display:flex;flex-direction:column;gap:7px;justify-content:flex-end}.m{max-width:70%;padding:8px 12px;border-radius:12px;background:var(--in);line-height:1.36}.m.o{align-self:flex-end;background:var(--out);border-bottom-right-radius:6px}.m small{display:block;color:var(--t2);font-size:10.5px;margin-top:3px}
    .c{height:62px;display:flex;align-items:center;padding:0 14px;background:var(--pane);gap:12px}.c div{flex:1;height:38px;border-radius:19px;background:var(--fill);display:flex;align-items:center;padding:0 16px;color:var(--t2)}
    </style>
    <div class="cl"><h4>Discussions</h4><div class="cs">Rechercher</div><div class="ch"><span class="on">Toutes</span><span>Non lues</span><span>Favoris</span><span>Groupes</span></div>
    <div class="ci on"><div class="av" style="background:linear-gradient(135deg,#ff7a8a,#f2547d)">LM</div><div class="t"><b>Léa Martin</b><span>J'ai réservé chez Fernand, 20 h 30.</span></div><em>18:04</em><div class="u">2</div></div>
    <div class="ci"><div class="av" style="background:linear-gradient(135deg,#ffb36b,#ff7a45)">M</div><div class="t"><b>Maman</b><span>Bisous, à dimanche</span></div><em>16:40</em></div>
    <div class="ci"><div class="av" style="background:linear-gradient(135deg,#ffc15e,#ff8a3d)">TG</div><div class="t"><b>Thomas Girard</b><span>Vous : Merci pour hier !</span></div><em>Hier</em></div>
    <div class="ci"><div class="av" style="background:linear-gradient(135deg,#3ddc97,#10a068)">CV</div><div class="t"><b>Club vélo Lyon</b><span>Paul : sortie dimanche 8 h</span></div><em>Hier</em></div>
    <div class="ci"><div class="av" style="background:linear-gradient(135deg,#d58cff,#a05ae8)">CR</div><div class="t"><b>Camille Roux</b><span>Photo</span></div><em>Mer.</em></div></div>
    <div class="cv"><div class="h"><div class="av" style="background:linear-gradient(135deg,#ff7a8a,#f2547d);width:40px;height:40px">LM</div><div><b style="font-weight:500">Léa Martin</b><small>vu aujourd'hui à 18:04</small></div></div>
    <div class="ms"><div class="m">Coucou ! Tu es toujours partant pour samedi soir ?<small>17:58</small></div><div class="m o">Carrément. On se retrouve où ?<small>18:01</small></div><div class="m">J'ai réservé chez Fernand, 20 h 30.</div><div class="m">Karim vient aussi, il te demande l'heure sur Messenger.<small>18:04</small></div></div>
    <div class="c">+<div>Entrez un message</div></div></div>
    """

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
