"""SOCiALS : schémas des documents « Conception » et « Interface » (SVG, sombre commun de Socle, libellés bilingues)."""
import html

C = dict(bg="#131316", card="#1c1c1f", s1="#232327", s2="#2c2c31", txt="#f5f5f7", t2="#a1a1a8", brand="#8b7bff", acc="#0a84ff",
         green="#30d158", orange="#ff9f0a", red="#ff453a", teal="#30b0c7")
LINE = "#3a3a42"


def box(x, y, w, h, title, sub="", fill=C["s1"], stroke=LINE, tc=C["txt"], sc=C["t2"]):
    s = f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="10" fill="{fill}" stroke="{stroke}" stroke-width="1"/>'
    s += f'<text x="{x + w / 2}" y="{y + (h / 2 - (6 if sub else -4))}" text-anchor="middle" fill="{tc}" font-size="12.5" font-weight="600">{html.escape(title)}</text>'
    if sub:
        s += f'<text x="{x + w / 2}" y="{y + h / 2 + 12}" text-anchor="middle" fill="{sc}" font-size="10.5">{html.escape(sub)}</text>'
    return s


def arrow(x1, y1, x2, y2, color="#6e6e76"):
    return f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{color}" stroke-width="1.6" marker-end="url(#ah)"/>'


def label(x, y, t):
    return f'<text x="{x}" y="{y}" fill="{C["t2"]}" font-size="11" font-weight="700" letter-spacing="1.2">{html.escape(t)}</text>'


DEFS = '<defs><marker id="ah" markerWidth="8" markerHeight="8" refX="7" refY="4" orient="auto"><path d="M0,0 L8,4 L0,8 z" fill="#8a8a93"/></marker></defs>'


def svg(w, h, body):
    return (f'<svg viewBox="0 0 {w} {h}" xmlns="http://www.w3.org/2000/svg" font-family="-apple-system,Helvetica Neue,Arial,sans-serif">'
            f'<rect width="{w}" height="{h}" rx="14" fill="{C["bg"]}"/>{DEFS}{body}</svg>')


def stacked(fn, *a):
    """Le schéma en français puis en anglais, l'un sous l'autre, en pleine largeur."""
    return fn("fr", *a) + '<div style="height:2.5mm"></div>' + fn("en", *a)


VIOLET = dict(fill="#2a2450", stroke=C["brand"])
TEAL = dict(fill="#10343a", stroke=C["teal"])


def architecture_bi():
    """Les couches de SOCiALS."""
    b = label(24, 30, "INTERFACE (SWIFTUI + APPKIT) / INTERFACE")
    top = [("Fenêtre principale", "MainView · Sidebar"), ("Côte à côte", "Columns"), ("Coup d'œil", "Glance"), ("Réglages", "SettingsView"), ("Barre de menus", "Presence")]
    for i, (n, s) in enumerate(top):
        b += box(24 + i * 160, 44, 150, 52, n, s, **VIOLET)
    b += label(24, 136, "LOGIQUE / LOGIC")
    mid = [("Model", "comptes / accounts"), ("People", "personnes / people"), ("Calm", "moments · résumés"), ("Feed", "fil / feed"), ("Lock · Curtain", "verrou · rideau"), ("Tour", "visite / tour")]
    for i, (n, s) in enumerate(mid):
        b += box(24 + i * 133, 150, 125, 52, n, s, fill=C["s2"])
    b += label(24, 242, "PAGES DES SERVICES / SERVICE PAGES")
    b += box(24, 256, 380, 58, "WebHost : une WKWebView par compte", "one WKWebView per account · data store isolé / isolated", **TEAL)
    b += box(420, 256, 210, 58, "Pont de notifications", "Notification bridge (JS)", **TEAL)
    b += box(646, 256, 168, 58, "ExternalApp", "Signal Desktop…", fill=C["s1"])
    b += label(24, 354, "SUR LE DISQUE / ON DISK")
    disk = [("accounts.json", "comptes / accounts"), ("people.json", "personnes / people"), ("WebKit", "un magasin par compte"), ("UserDefaults", "réglages / settings")]
    for i, (n, s) in enumerate(disk):
        b += box(24 + i * 200, 368, 190, 44, n, s, fill=C["card"])
    for x in (99, 259, 419, 579, 739):
        b += arrow(x, 96, min(x, 760), 148)
    b += arrow(150, 202, 150, 254) + arrow(416, 202, 520, 254) + arrow(700, 202, 720, 254)
    b += arrow(120, 314, 120, 366) + arrow(320, 314, 320, 366) + arrow(520, 314, 520, 366)
    return svg(840, 428, b)


def notify_flow(lang):
    """Le trajet d'une notification, de la page à l'écran."""
    t = {"fr": [("La page", "new Notification()"), ("Le pont", "monde JS isolé"), ("Personnes", "qui · où · quand"), ("Le calme", "tout de suite ou moment"), ("Le verrou", "texte masqué si fermé"), ("L'écran", "bannière · pastille · résumé")],
         "en": [("The page", "new Notification()"), ("The bridge", "isolated JS world"), ("People", "who · where · when"), ("Calm", "now or at a moment"), ("The lock", "text hidden when locked"), ("The screen", "banner · badge · digest")]}[lang]
    cols = [C["teal"], C["teal"], C["brand"], C["brand"], C["orange"], C["green"]]
    b = ""
    for i, (s, u) in enumerate(t):
        x = 14 + i * 138
        b += f'<rect x="{x}" y="22" width="124" height="78" rx="12" fill="{C["s1"]}" stroke="{cols[i]}" stroke-width="1.5"/>'
        b += f'<circle cx="{x + 20}" cy="44" r="11" fill="{cols[i]}"/><text x="{x + 20}" y="48" text-anchor="middle" fill="#111" font-size="12" font-weight="700">{i + 1}</text>'
        b += f'<text x="{x + 62}" y="72" text-anchor="middle" fill="{C["txt"]}" font-size="12" font-weight="600">{html.escape(s)}</text>'
        b += f'<text x="{x + 62}" y="89" text-anchor="middle" fill="{C["t2"]}" font-size="10">{html.escape(u)}</text>'
        if i < 5:
            b += arrow(x + 124, 61, x + 138, 61)
    return svg(850, 120, b)


def release_flow(lang):
    steps = {"fr": ["Modifier", "Tester\n(édition DEV)", "Installer\n(build_app.sh)", "Valider", "Notariser\n(release.sh)", "Pousser\n(main)"],
             "en": ["Change", "Test\n(DEV edition)", "Install\n(build_app.sh)", "Approve", "Notarize\n(release.sh)", "Push\n(main)"]}[lang]
    b = ""
    for i, s in enumerate(steps):
        x = 14 + i * 138
        fill, stroke = (C["s1"], C["acc"]) if i < 4 else ("#10341d", C["green"])
        b += f'<rect x="{x}" y="22" width="124" height="64" rx="12" fill="{fill}" stroke="{stroke}" stroke-width="1.4"/>'
        lines = s.split("\n")
        for j, ln in enumerate(lines):
            b += f'<text x="{x + 62}" y="{(50 if len(lines) == 1 else 46) + j * 15}" text-anchor="middle" fill="{C["txt"]}" font-size="12" font-weight="600">{html.escape(ln)}</text>'
        if i < 5:
            b += arrow(x + 124, 54, x + 138, 54)
    return svg(850, 104, b)


def palette_bi():
    """Les deux thèmes : sombre commun et clair sable de Socle."""
    rows = [("SOMBRE / DARK", [("#131316", "fenêtre", "window"), ("#1c1c1f", "carte", "card"), ("#232327", "surface", "surface"), ("#2c2c31", "flottant", "floating"), ("#8b7bff", "lettre i", "letter i")]),
            ("CLAIR SABLE / SAND LIGHT", [("#ece3d0", "fenêtre", "window"), ("#f7f1e3", "surface", "surface"), ("#e1d6bd", "contrôle", "control"), ("#2b2619", "texte", "text"), ("#5b4be0", "lettre i", "letter i")])]
    b = ""
    for r, (name, items) in enumerate(rows):
        y = 14 + r * 120
        b += label(14, y + 12, name)
        for i, (c, fr, en) in enumerate(items):
            x = 14 + i * 166
            b += f'<rect x="{x}" y="{y + 22}" width="156" height="46" rx="10" fill="{c}" stroke="{LINE}"/>'
            b += f'<text x="{x + 8}" y="{y + 84}" fill="{C["txt"]}" font-size="11" font-weight="600">{c}</text>'
            b += f'<text x="{x + 8}" y="{y + 98}" fill="{C["t2"]}" font-size="10">{html.escape(fr)} / {html.escape(en)}</text>'
    return svg(850, 250, b)


def band_bi():
    """Le bandeau de titre « Mix 2 » : 52 px, un seul axe."""
    b = f'<rect x="14" y="14" width="822" height="200" rx="12" fill="#1a1a1d" stroke="{LINE}"/>'
    b += f'<rect x="14" y="14" width="822" height="52" rx="12" fill="{C["s1"]}"/><rect x="14" y="54" width="822" height="12" fill="{C["s1"]}"/>'
    b += f'<line x1="14" y1="66" x2="836" y2="66" stroke="{LINE}"/>'
    b += f'<line x1="14" y1="40" x2="836" y2="40" stroke="{C["orange"]}" stroke-dasharray="4 4" stroke-width="1"/>'
    for i, c in enumerate(("#ff5f57", "#febc2e", "#28c840")):
        b += f'<circle cx="{34 + i * 23}" cy="40" r="6" fill="{c}"/>'
    b += f'<text x="118" y="45" fill="{C["txt"]}" font-size="14" font-weight="700">SOC<tspan fill="{C["brand"]}">i</tspan>ALS</text>'
    for i, w in enumerate((28, 28, 28, 180, 92, 28)):
        x = 338 + sum((28, 28, 28, 180, 92, 28)[:i]) + i * 8
        b += f'<rect x="{x}" y="26" width="{w}" height="28" rx="8" fill="#ffffff14"/>'
    b += f'<rect x="26" y="78" width="300" height="124" rx="13" fill="{C["s2"]}"/><rect x="338" y="78" width="486" height="124" rx="12" fill="{C["card"]}"/>'
    b += f'<text x="176" y="146" text-anchor="middle" fill="{C["t2"]}" font-size="11">barre latérale 300 / sidebar 300</text>'
    b += f'<text x="581" y="146" text-anchor="middle" fill="{C["t2"]}" font-size="11">page du service / service page</text>'
    b += f'<text x="840" y="44" text-anchor="end" fill="{C["orange"]}" font-size="10">axe 26</text>'
    notes = [(34, "x 20 · 43 · 66"), (118, "nom x 104 / name"), (338, "outils x 324 / tools")]
    for x, t in notes:
        b += f'<text x="{x}" y="236" fill="{C["t2"]}" font-size="10.5">{html.escape(t)}</text>'
    b += f'<text x="620" y="236" fill="{C["t2"]}" font-size="10.5">bandeau 52 · marges 12 / band 52 · margins 12</text>'
    return svg(850, 250, b)


def windows_bi():
    """Les fenêtres de SOCiALS et comment on y arrive."""
    b = box(40, 14, 330, 50, "Icône de la barre de menus / Menu bar icon", "visages · menu au clic droit / faces · right-click menu", **VIOLET)
    b += box(480, 14, 330, 50, "Fenêtre principale / Main window", "1160 × 720, 900 × 560 au moins / minimum", **VIOLET)
    left = [("Coup d’œil", "Glance", "⌥⌘Espace / ⌥⌘Space"), ("Menu de l’icône", "Icon menu", "clic droit / right-click")]
    for i, (fr, en, s) in enumerate(left):
        x = 14 + i * 196
        b += box(x, 120, 186, 56, f"{fr} / {en}", s, fill=C["s1"], stroke=C["teal"] if i == 0 else LINE)
        b += arrow(205, 64, x + 93, 118)
    right = [("Ajouter", "Add", "⌘N · 720"), ("Réglages", "Settings", "⌘, · 780"), ("Visite", "Tour", "Aide / Help"), ("À propos", "About", "356")]
    for i, (fr, en, s) in enumerate(right):
        x = 430 + i * 104
        b += box(x, 120, 98, 56, fr, f"{en} · {s}", fill=C["s1"])
        b += arrow(645, 64, x + 49, 118)
    b += arrow(370, 39, 478, 39)
    sub = [("Fenêtre de connexion", "Sign-in window"), ("Bulles du fil", "Feed bubbles"), ("Côte à côte · ⌥⌘C", "Side by Side"), ("Rideau · ⌥⌘R", "Curtain")]
    for i, (fr, en) in enumerate(sub):
        x = 14 + i * 206
        b += box(x, 230, 196, 56, fr, en, fill=C["card"])
        b += arrow(645, 176, x + 98, 228)
    return svg(850, 304, b)
