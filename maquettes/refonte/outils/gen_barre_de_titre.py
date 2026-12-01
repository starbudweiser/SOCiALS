import base64, pathlib
OUT=pathlib.Path("/Volumes/OWC 6To/TAF/DEV/APPLICATIONS/SOCiALS/maquettes/barre-de-titre/index.html")
def img(n): return "data:image/png;base64,"+base64.b64encode((OUT.parent/n).read_bytes()).decode()
def svg(p,w=16): return f'<svg width="{w}" height="{w}" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round">{p}</svg>'
SIDE=svg('<rect x="1.8" y="3" width="12.4" height="10" rx="2"/><path d="M6 3v10M3.4 5.4h1M3.4 7.4h1"/>')
PREV=svg('<path d="M10 3.5 5.5 8l4.5 4.5"/>',15);NEXT=svg('<path d="M6 3.5 10.5 8 6 12.5"/>',15)
REL=svg('<path d="M13 8a5 5 0 1 1-1.6-3.7L13 5.6M13 2.6v3h-3"/>',15)
PAGE=svg('<rect x="3" y="4" width="10" height="8" rx="1.8"/>');COLS=svg('<rect x="2" y="3.5" width="12" height="9" rx="1.6"/><path d="M6 3.5v9M10 3.5v9"/>')
MOON=svg('<path d="M13.2 9.6A5.6 5.6 0 0 1 6.4 2.8a5.6 5.6 0 1 0 6.8 6.8z"/>');LOUPE=svg('<circle cx="7" cy="7" r="4.4"/><path d="m10.4 10.4 3.2 3.2"/>',14)
SLID=svg('<path d="M2.5 4.5h7M12.5 4.5h1M2.5 11.5h1M6.5 11.5h7"/><circle cx="11" cy="4.5" r="1.5"/><circle cx="5" cy="11.5" r="1.5"/>')
GRID=svg('<rect x="2.5" y="2.5" width="4.6" height="4.6" rx="1"/><rect x="8.9" y="2.5" width="4.6" height="4.6" rx="1"/><rect x="2.5" y="8.9" width="4.6" height="4.6" rx="1"/><rect x="8.9" y="8.9" width="4.6" height="4.6" rx="1"/>')
CH=svg('<path d="M5.5 6.2 8 3.7l2.5 2.5M5.5 9.8 8 12.3l2.5-2.5"/>',12)
def tile(c,g,s=22): return f'<span class="tile" style="width:{s}px;height:{s}px;background:{c};font-size:{round(s*.46)}px;border-radius:{s*.27}px">{g}</span>'
SV=[("Messageries",[("#25d366","W","WhatsApp","",3),("#0a7cff","M","Messenger","",5),("#2aabee","T","Telegram","",2),("#1a73e8","G","Google Messages","",0)]),
("Réseaux",[("#d62976","I","Instagram","Perso",0),("#d62976","I","Instagram","Pro",2),("#111","X","X","",0),("#0a66c2","in","LinkedIn","",0),("#8e8b84","@","Threads","z",0),("#1185fe","B","Bluesky","",0)]),
("Travail",[("#4a154b","S","Slack","",0),("#5865f2","D","Discord","",0)])]
def rows():
    h=""
    for t,l in SV:
        h+=f'<div class="sec">{t}</div>'
        for i,(c,g,n,lab,k) in enumerate(l):
            z=lab=="z"; sel=" sel" if n=="WhatsApp" else ""
            h+=f'<div class="row{sel}{" doze" if z else ""}">{tile(c,g)}<span>{n}'+(f' <i>· {lab}</i>' if lab and not z else '')+'</span>'+(f'<b>{k}</b>' if k else '')+(f'<em>{MOON}</em>' if z else '')+'</div>'
    return h
def side(top=""):
    return f'''<div class="panel">{top}<div class="search">{LOUPE}Rechercher un service</div><div class="seg wide"><span>Personnes</span><span class="on">Services</span></div>
<div class="list">{rows()}</div><div class="feed"><div><b>Fil aujourd'hui</b><span>0 min sur 20</span></div><u></u><p>Il reste 20 min</p></div>
<div class="foot"><div class="add"><b>+</b>Ajouter un service</div><span class="ib">{SLID}</span></div></div>'''
def rail(top=""):
    h=f'<div class="panel rail">{top}<span class="grid">{GRID}</span>'
    for si,(t,l) in enumerate(SV[:2]):
        if si: h+='<hr>'
        for c,g,n,lab,k in l:
            h+=f'<div class="rt{" sel" if n=="WhatsApp" else ""}">{tile(c,g,38)}'+(f'<b>{k}</b>' if k else '')+'</div>'
    return h+'<span class="plus">+</span></div>'
CHAT=[("#7c5cff","LM","Léa Martin","On se retrouve à 19 h ?","10:43",2),("#11a5a5","AT","Atelier — équipe","Karim : le build est prêt","10:12",1),("#e0649a","M","Maman","Appelle-moi quand tu peux","9:30",0),("#f59e0b","JS","Julie (Studio)","Super, merci pour les fichiers","Hier",0),("#3b82f6","GR","Groupe rando","Photo","Hier",0),("#10b981","K","Karim","D'accord, je regarde ça","Mar.",0)]
WEB='<div class="web"><div class="wl"><h3>Discussions</h3><div class="ws">Rechercher</div>'+"".join(f'<div class="wr{" on" if i==0 else ""}"><span style="background:{c}">{a}</span><div><b>{n}</b><p>{m}</p></div><div class="wt">{h}'+(f'<u>{k}</u>' if k else '')+'</div></div>' for i,(c,a,n,m,h,k) in enumerate(CHAT))+'</div><div class="wc"><div class="wh"><span style="background:#7c5cff">LM</span><div><b>Léa Martin</b><p>en ligne</p></div></div><div class="wm"><div>Tu as vu la nouvelle version ?<i>10:41</i></div><div class="me">Oui, elle est top. On la teste ce soir ?<i>10:42</i></div><div>Parfait. On se retrouve à 19 h ?<i>10:43</i></div></div><div class="wi"><div>Écrivez un message</div></div></div></div>'
def lights(x=20,y=26,step=23): return "".join(f'<span class="light" style="left:{x+i*step}px;top:{y-7}px;background:{c}"></span>' for i,c in enumerate(("#ff5f57","#febc2e","#28c840")))
NAME='SOC<span class="mk">i</span>ALS'
NAV=f'<div class="nav"><span class="off">{PREV}</span><span class="off">{NEXT}</span><span>{REL}</span></div>'
PRES=f'<div class="pres"><span class="on">{PAGE}</span><span>{COLS}</span></div>'
GO=f'<div class="go">{LOUPE}Aller à…<kbd>⌘K</kbd></div>'
def A(v):
    toggle=f'<span class="ib tg">{SIDE}</span>'
    band=f'<div class="band">{lights()}<span class="name">{NAME}</span>{toggle}<div class="tools">{NAV}<div class="ident">{tile("#25d366","W",18)}<b>WhatsApp</b><i>web.whatsapp.com</i></div><div class="sp"></div>{PRES}<span class="moon">{MOON}</span>{GO}</div></div>'
    body={'expanded':side(),'collapsed':rail(),'hidden':''}[v]
    return f'<div class="win a {v}">{band}{body}<div class="card">{WEB}</div></div>'
def B(v):
    tg=f'<span class="ib">{SIDE}</span>'
    if v=='expanded': p=side(f'<div class="ptop">{tg}</div>'); l=lights(20,30)
    elif v=='collapsed': p=rail('<div class="ptop"></div>'); l=lights(15,30,17)
    else: p=''; l=lights(20,30)
    sb='' if v=='expanded' else f'<span class="round">{SIDE}</span>'
    bar=f'<div class="caps">{sb}{NAV}<div class="ident">{tile("#25d366","W",28)}<div><b>WhatsApp</b><i>web.whatsapp.com</i></div></div><div class="sp"></div>{PRES}<span class="round">{MOON}</span>{GO}</div>'
    return f'<div class="win b {v}">{p}{bar}<div class="card">{WEB}</div>{l}</div>'
TABS=[("Général",SLID),("Personnes",svg('<circle cx="6" cy="5.6" r="2.4"/><path d="M1.8 13c.3-2.8 2-4 4.2-4s3.9 1.2 4.2 4M10.6 3.6a2.2 2.2 0 0 1 0 4.2M12 9.4c1.4.5 2.1 1.800 2.300 3.600"/>')),("Le calme",MOON),("Équilibre",svg('<circle cx="8" cy="8.400" r="5.200"/><path d="M8 8.400 5.800 5.600M8 2v1.400"/>')),("Services",GRID),("Alertes",svg('<path d="M3 11.500h10c-1-1-1.400-2-1.400-4.500a3.600 3.600 0 0 0-7.200 0c0 2.500-.4 3.500-1.400 4.500zM6.800 13.600h2.400"/>')),("Performances",svg('<rect x="4" y="4" width="8" height="8" rx="1.400"/><path d="M6.500 2v2M9.500 2v2M6.500 12v2M9.500 12v2M2 6.500h2M2 9.500h2M12 6.500h2M12 9.500h2"/>')),("Vie privée",svg('<rect x="3.600" y="7" width="8.800" height="6.600" rx="1.400"/><path d="M5.400 7V5a2.600 2.600 0 0 1 5.200 0v2"/>'))]
def seg(o,on,w): return f'<div class="seg" style="width:{w}px">'+"".join(f'<span class="{"on" if i==on else ""}">{x}</span>' for i,x in enumerate(o))+'</div>'
def line(t,s,c): return f'<div class="ln"><div><b>{t}</b>'+(f'<p>{s}</p>' if s else '')+f'</div>{c}</div>'
pop=lambda t:f'<span class="pop">{t}{CH}</span>'; sw=lambda on:f'<span class="sw {"on" if on else ""}"></span>'
BODY='<div class="sbody"><h4>Présence</h4><div class="grp">'+line("Afficher SOCiALS dans","",seg(["Barre de menus","Dock","Les deux"],0,310))+line("Icône de la barre de menus","Les visages de ceux qui vous attendent",pop("Visages"))+line("Coup d'œil","Clic sur l'icône, ou ce raccourci, depuis n'importe quelle appli",'<span class="keys"><kbd>⌥</kbd><kbd>⌘</kbd><kbd>Espace</kbd></span>')+line("Ouvrir à l'ouverture de session","",sw(0))+'</div><h4>Affichage</h4><div class="grp">'+line("Vue de départ","Ce que montre la barre latérale à l'ouverture",seg(["Personnes","Services"],0,190))+line("Barre latérale","Noms des services, ou icônes seules. Le bouton en haut la masque entièrement.",seg(["Complète","Icônes seules"],0,190))+'</div><h4>Langue</h4><div class="grp">'+line("Langue de l'interface","Suit la langue du Mac : français, anglais, espagnol ou italien.",pop("Automatique (Français)"))+'</div><h4>Mises à jour</h4><div class="grp">'+line("Installer automatiquement","",sw(1))+line(f"{NAME} 2.0.1 est à jour","Vérifié aujourd'hui",'<span class="btn">Rechercher</span>')+'</div></div>'
tabs='<div class="tabs">'+"".join(f'<span class="{"on" if i==0 else ""}">{ic}<i>{t}</i></span>' for i,(t,ic) in enumerate(TABS))+'</div>'
SA=f'<div class="win set sa"><div class="band">{lights()}<span class="name">Réglages de {NAME}</span></div>{tabs}{BODY}</div>'
SB=f'<div class="win set sb">{tabs}{BODY}{lights(20,39)}</div>'
V=['expanded','collapsed','hidden','settings']
scr=""
for k,f,s in (("a",A,SA),("b",B,SB)):
    for v in V: scr+=f'<div class="scr" data-k="{k}" data-v="{v}">{s if v=="settings" else f(v)}</div>'
for v in V: scr+=f'<div class="scr" data-k="now" data-v="{v}"><img class="l" src="{img(f"actuel_{v}_light.png")}"><img class="d" src="{img(f"actuel_{v}_dark.png")}"></div>'
CSS='''
*{box-sizing:border-box;margin:0}body{font:13px/1.3 -apple-system,"SF Pro Text",system-ui;-webkit-font-smoothing:antialiased;background:#57534b;color:#fff;min-width:1120px}
#bar{display:flex;gap:18px;padding:14px 20px;background:#1c1c1f;align-items:center;flex-wrap:wrap}#bar div{display:flex;background:#2c2c31;border-radius:9px;padding:3px}
#bar button{all:unset;padding:6px 13px;border-radius:7px;color:#c9c9d0;cursor:pointer;font-size:13px}#bar button.on{background:#0a84ff;color:#fff}
#note{padding:12px 20px 0;max-width:1120px;margin:auto;line-height:1.5;color:#f1ede4}main{padding:18px 20px 50px;display:flex;justify-content:center}.scr{display:none}.scr.show{display:block}.scr img{display:none;filter:drop-shadow(0 18px 34px rgba(0,0,0,.45))}
.light .scr img.l,.dark .scr img.d{display:block}
.light{--chat:#ece3d0;--win:#f7f1e3;--solid:#f7f1e3;--sunken:#e6dcc4;--segon:#f7f1e3;--inset:#efe7d3;--control:#e1d6bd;--sel:#dbcdae;--sep:#d6c9ab;--t:#2b2619;--t2:#5c533d;--t3:#5f553e;--acc:#0369a1;--grp:#f7f1e3;--mk:#5b4be0;--ring:#e1d6bd}
.dark{--chat:#131316;--win:#1c1c1f;--solid:#232327;--sunken:rgba(255,255,255,.08);--segon:rgba(255,255,255,.15);--inset:rgba(255,255,255,.08);--control:rgba(255,255,255,.08);--sel:rgba(255,255,255,.15);--sep:rgba(255,255,255,.09);--t:#f5f5f7;--t2:rgba(235,235,245,.62);--t3:rgba(235,235,245,.5);--acc:#0a84ff;--grp:rgba(255,255,255,.08);--mk:#8b7bff;--ring:#2b2b31}
.win{position:relative;width:1080px;height:720px;border-radius:14px;overflow:hidden;background:var(--chat);color:var(--t);box-shadow:0 18px 44px rgba(0,0,0,.45),0 0 0 .5px rgba(0,0,0,.4)}
.light>i{}.win span.light{position:absolute;width:14px;height:14px;border-radius:50%;box-shadow:inset 0 0 0 .5px rgba(0,0,0,.2);z-index:5}
.tile{display:inline-flex;align-items:center;justify-content:center;color:#fff;font-weight:700;flex:none}.mk{color:var(--mk)}
.ib{display:flex;width:30px;height:30px;align-items:center;justify-content:center;color:var(--t2);flex:none}.sp{flex:1}
.panel{position:absolute;width:300px;background:var(--solid);border-radius:13px;box-shadow:inset 0 0 0 1px var(--sep);padding:10px;display:flex;flex-direction:column}
.search{height:30px;border-radius:15px;background:var(--sunken);color:var(--t2);display:flex;align-items:center;gap:8px;padding:0 11px;flex:none}
.seg{display:flex;background:var(--sunken);border-radius:15px;padding:2px;font-weight:500;font-size:12px;color:var(--t2);flex:none}.seg span{flex:1;text-align:center;line-height:24px;border-radius:12px;white-space:nowrap}.seg .on{background:var(--segon);color:var(--t)}
.seg.wide{margin-top:10px;font-size:13px}.list{flex:1;overflow:hidden;margin-top:6px;min-height:0}.sec{font-size:11px;font-weight:600;color:var(--t2);margin:12px 10px 5px}
.row{height:32px;display:flex;align-items:center;gap:10px;padding:0 10px;border-radius:10px}.row span:nth-child(2){flex:1}.row i{font-style:normal;color:var(--t2)}.row.sel{background:var(--sel)}.row>b{background:#ff453a;color:#fff;font-size:11px;font-weight:600;min-width:20px;height:18px;border-radius:9px;text-align:center;line-height:18px}.doze{color:var(--t2)}.doze .tile{opacity:.6}.doze em{color:var(--t3);display:flex}
.feed{background:var(--inset);border-radius:12px;padding:10px 12px;margin-top:8px;flex:none;box-shadow:inset 0 0 0 1px var(--sep)}.feed div{display:flex;justify-content:space-between}.feed span,.feed p{font-size:12px;color:var(--t2)}.feed u{display:block;height:4px;border-radius:2px;background:var(--sel);margin:9px 0}
.foot{display:flex;align-items:center;gap:8px;margin-top:8px;flex:none}.add{flex:1;height:34px;border-radius:17px;background:var(--control);display:flex;align-items:center;gap:8px;padding:0 12px;font-size:12.5px;font-weight:500}.add b{color:var(--acc);font-size:17px;font-weight:500}
.rail{width:64px;align-items:center;gap:0;padding:10px 0}.rail .grid{width:40px;height:28px;border-radius:14px;background:var(--control);display:flex;align-items:center;justify-content:center;color:var(--t2);margin-bottom:8px}.rt{position:relative;width:44px;height:44px;border-radius:12px;display:flex;align-items:center;justify-content:center;margin:3px 0}.rt.sel{background:var(--sel)}.rt b{position:absolute;right:-3px;top:-3px;background:#ff453a;color:#fff;font-size:10px;min-width:16px;height:16px;border-radius:8px;text-align:center;line-height:16px;box-shadow:0 0 0 2px var(--ring)}.rail hr{width:28px;border:0;height:1px;background:var(--sep);margin:6px}.plus{margin-top:auto;width:34px;height:34px;border-radius:50%;background:var(--control);color:var(--acc);font-size:20px;display:flex;align-items:center;justify-content:center}
.nav{display:flex;align-items:center;color:var(--t2)}.nav span{width:32px;display:flex;justify-content:center}.off{opacity:.35}
.pres{display:flex;color:var(--t2)}.pres span{display:flex;align-items:center;justify-content:center}.go{display:flex;align-items:center;gap:8px;color:var(--t2);white-space:nowrap}.go kbd{font:500 11px -apple-system,system-ui;color:var(--t2);margin-left:6px}
.card{position:absolute;border-radius:12px;overflow:hidden;box-shadow:0 0 0 1px var(--sep)}
/* A : bandeau Mix 2 */
.band{position:absolute;inset:0 0 auto 0;height:52px;background:var(--solid);border-bottom:1px solid var(--sep);z-index:3}.name{position:absolute;left:104px;top:0;line-height:52px;font-size:15px;font-weight:700}
.a .tg{position:absolute;left:282px;top:11px}.a .tools{position:absolute;left:324px;right:12px;top:12px;height:28px;display:flex;gap:8px;align-items:center}
.a.collapsed .tg,.a.hidden .tg{left:186px}.a.collapsed .tools,.a.hidden .tools{left:228px}
.a .nav{background:var(--control);border-radius:14px;height:28px}.a .ident{height:28px;border-radius:14px;background:var(--control);display:flex;align-items:center;gap:8px;padding:0 13px 0 6px}.a .ident b{font-weight:600}.a .ident i{font-style:normal;font-size:11px;color:var(--t2)}
.a .pres{background:var(--sunken);border-radius:14px;padding:2px}.a .pres span{width:34px;height:24px;border-radius:12px}.pres .on{background:var(--segon);color:var(--t)}.a .moon{width:28px;height:28px;border-radius:50%;background:var(--control);display:flex;align-items:center;justify-content:center;color:var(--t2)}.a .go{height:28px;border-radius:14px;background:var(--sunken);padding:0 12px;font-size:12.5px}
.a .panel{left:12px;top:64px;bottom:12px}.a .card{top:64px;right:12px;bottom:12px;left:324px}.a.collapsed .card{left:88px}.a.hidden .card{left:12px}
/* B : Flat Mat corrigé */
.b .panel{left:8px;top:8px;bottom:8px}.ptop{height:36px;display:flex;justify-content:flex-end;flex:none;margin:-3px 0 5px}.b .rail .ptop{margin:0}.caps{position:absolute;left:316px;right:8px;top:8px;height:44px;display:flex;gap:10px;align-items:center}.b.collapsed .caps{left:80px}.b.hidden .caps{left:99px}
.b .nav,.b .ident,.b .go,.round{background:var(--solid);box-shadow:inset 0 0 0 1px var(--sep)}.b .nav{height:36px;border-radius:18px;padding:0 2px}.b .ident{height:44px;border-radius:22px;padding:0 16px 0 8px;display:flex;align-items:center;gap:10px}.b .ident b{display:block;font-weight:600;line-height:1.2}.b .ident i{font-style:normal;font-size:11px;color:var(--t2)}.round{width:36px;height:36px;border-radius:50%;display:flex;align-items:center;justify-content:center;color:var(--t2);flex:none}
.b .pres{background:var(--sunken);border-radius:18px;padding:3px;box-shadow:inset 0 0 0 1px var(--sep)}.b .pres span{width:36px;height:30px;border-radius:15px}.b .go{height:36px;border-radius:18px;padding:0 14px}
.b .card{top:60px;right:8px;bottom:8px;left:316px}.b.collapsed .card{left:80px}.b.hidden .card{left:8px}
/* Réglages */
.set{width:780px;height:auto}.tabs{display:flex;justify-content:space-between;color:var(--t2)}.tabs span{height:52px;border-radius:13px;padding:0 9px;min-width:78px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;white-space:nowrap}.tabs i{font-style:normal;font-size:11px}.tabs svg{width:20px;height:20px}.tabs .on{background:var(--sel);color:var(--t)}.tabs span{color:var(--t)}
.sa .tabs{margin-top:52px;padding:8px 20px;height:68px;border-bottom:1px solid var(--sep);background:var(--solid)}.sb .tabs{height:78px;padding:13px 12px 13px 99px;border-bottom:1px solid var(--sep)}.sb .tabs span{min-width:76px;padding:0 6px}
.sbody{padding:20px 20px 22px}.sbody h4{font-size:12px;font-weight:600;color:var(--t2);margin:0 8px 7px}.grp{background:var(--grp);border-radius:13px;margin-bottom:20px;box-shadow:inset 0 0 0 1px var(--sep)}.grp:last-child{margin:0}.ln{min-height:42px;padding:8px 14px;display:flex;align-items:center;justify-content:space-between;position:relative}.ln+.ln:before{content:"";position:absolute;top:0;left:14px;right:0;height:1px;background:var(--sep)}.ln b{font-weight:400}.ln p{font-size:12px;color:var(--t2);margin-top:1px}
.pop{background:var(--sunken);height:24px;border-radius:12px;padding:0 8px 0 11px;font-size:12px;font-weight:500;display:flex;align-items:center;gap:6px}.btn{background:var(--control);border-radius:13px;padding:0 13px;line-height:26px;font-weight:500}.keys{display:flex;gap:4px}.keys kbd{font:500 12px -apple-system,system-ui;background:var(--control);border-radius:6px;padding:4px 7px}.sw{width:38px;height:23px;border-radius:12px;background:var(--sel);position:relative}.sw:after{content:"";position:absolute;left:2px;top:2px;width:19px;height:19px;border-radius:50%;background:#fff;box-shadow:0 1px 2px rgba(0,0,0,.25)}.sw.on{background:#34c759}.sw.on:after{left:17px}.dark .sw.on{background:#30d158}
/* page */
.web{display:flex;height:100%;background:#0b141a;color:#e9edef}.wl{width:310px;background:#121b22;border-right:1px solid #233138;flex:none}.collapsed .wl,.hidden .wl{width:310px}.wl h3{font-size:20px;padding:15px 16px 9px}.ws{margin:0 12px 8px;background:#202c33;border-radius:8px;padding:9px 12px;color:#8696a0}.wr{display:flex;height:64px;align-items:center;gap:12px;padding:0 16px}.wr.on{background:#2a3942}.wr>span,.wh>span{width:44px;height:44px;border-radius:50%;display:flex;align-items:center;justify-content:center;font-weight:600;color:#fff;flex:none}.wr div:nth-child(2){flex:1}.wr b{font-weight:600}.wr p,.wh p{color:#8696a0}.wt{font-size:11px;color:#8696a0;text-align:right}.wt u{display:block;margin:4px 0 0 auto;background:#25d366;color:#06281a;border-radius:9px;width:18px;line-height:18px;text-align:center;text-decoration:none;font-weight:700}.wc{flex:1;display:flex;flex-direction:column}.wh{height:58px;background:#202c33;display:flex;gap:12px;align-items:center;padding:0 16px}.wh>span{width:38px;height:38px}.wm{flex:1;display:flex;flex-direction:column;justify-content:flex-end;gap:8px;padding:20px 30px}.wm div{background:#202c33;border-radius:9px;padding:9px 11px;max-width:240px}.wm .me{align-self:flex-end;background:#005c4b}.wm i{display:block;text-align:right;font-style:normal;font-size:10.5px;color:#9fb0b8;margin-top:3px}.wi{background:#202c33;padding:10px 16px}.wi div{background:#2a3942;border-radius:8px;padding:9px 14px;color:#8696a0}
'''
JS='''const N={a:"<b>A. Bandeau Mix 2</b> : bandeau de 52 px, un seul axe à 26 px pour les boutons de fenêtre, le nom et les outils. Panneau et page commencent à 64 px, à 12 px des bords. Les boutons de fenêtre ne se resserrent plus en icônes seules.",b:"<b>B. Flat Mat corrigé</b> : la disposition actuelle, avec boutons de fenêtre, bouton du panneau et capsules sur le même axe (30 px). Dans les Réglages, les boutons sont centrés sur les onglets (39 px), à 20 px du premier.",now:"<b>Actuel</b> : captures de la 2.0.1 (fenêtre inactive, d'où les boutons gris)."};
const st={k:"a",v:"expanded",t:"light"};function go(){document.querySelectorAll("#bar button").forEach(b=>b.classList.toggle("on",st[b.dataset.g]===b.dataset.x));document.querySelectorAll(".scr").forEach(s=>s.classList.toggle("show",s.dataset.k===st.k&&s.dataset.v===st.v));document.querySelector("main").className=st.t;document.getElementById("note").innerHTML=N[st.k]}
document.querySelectorAll("#bar button").forEach(b=>b.onclick=()=>{st[b.dataset.g]=b.dataset.x;go()});location.hash.slice(1).split(",").forEach(p=>{const[a,c]=p.split("=");if(c)st[a]=c});go()'''
def grp(g,l): return '<div>'+"".join(f'<button data-g="{g}" data-x="{x}">{n}</button>' for x,n in l)+'</div>'
bar=grp("k",[("now","Actuel"),("a","A · Bandeau Mix 2"),("b","B · Flat Mat corrigé")])+grp("v",[("expanded","Fenêtre"),("collapsed","Icônes seules"),("hidden","Barre masquée"),("settings","Réglages")])+grp("t",[("light","Sable"),("dark","Sombre")])
OUT.write_text(f'<!doctype html><html lang="fr"><meta charset="utf-8"><title>SOCiALS, barre de titre et sable</title><style>{CSS}</style><body><div id="bar">{bar}</div><p id="note"></p><main>{scr}</main><script>{JS}</script>')
