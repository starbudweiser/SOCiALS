"""Matière de l'interface : verre (par défaut) ou mat. M1 la fenêtre en verre, M2 la même en mat, M3 « Aller à… »
en mat, M4 le réglage dans Réglages › Général › Affichage. Le mat est une classe `flat` posée sur la planche."""
import re
from pieces import *

FLAT = """
.t-dark { --solid: #232327; --solid2: #2c2c31; }
.t-light { --solid: #ffffff; --solid2: #ffffff; }
.flat .glass { background: var(--solid); -webkit-backdrop-filter: none; backdrop-filter: none; box-shadow: 0 0 0 .5px var(--sep); }
.flat .glass2 { background: var(--solid2); -webkit-backdrop-filter: none; backdrop-filter: none;
                box-shadow: 0 0 0 .5px var(--sep), 0 12px 32px rgba(0, 0, 0, .22); }
"""

I_COLS = '<rect x="2" y="3" width="5" height="10" rx="1.4"></rect><rect x="9" y="3" width="5" height="10" rx="1.4"></rect>'
I_PAGE = '<rect x="3" y="3" width="10" height="10" rx="2"></rect>'

def toolbar_cols():
    """Barre d'outils de l'étape 7 : la capsule de présentation entre Plus tard | Fait et la lune."""
    t = toolbar()
    vseg = (f'<div class="glass vseg" style="display: flex; height: 36px; border-radius: 18px; padding: 3px; gap: 0;">'
            f'<span style="width: 36px; height: 30px; border-radius: 15px; display: flex; align-items: center; justify-content: center; background: var(--fill2);">{svg(I_PAGE, style="width: 15px; height: 15px;")}</span>'
            f'<span style="width: 36px; height: 30px; border-radius: 15px; display: flex; align-items: center; justify-content: center; color: var(--text2);">{svg(I_COLS, style="width: 15px; height: 15px;")}</span></div>')
    return t.replace('<div style="flex: 1;"></div>', '<div style="flex: 1;"></div>' + vseg, 1)

def flatten(html):
    """Passe une planche en mat : la classe `flat` sur la scène et les règles du mat dans son style."""
    return html.replace('<div class="sc {{themeClass}}"', '<div class="sc flat {{themeClass}}"', 1).replace("</style>", FLAT + "</style>", 1)

main = window(card(wa_page()), toolbar_cols(), sidebar(people_main()))

# M1, M2 : la même fenêtre, en verre puis en mat
board("MatiereVerre.dc.html", "Matière, verre", main, CSS + FLAT)
board("MatiereMat.dc.html", "Matière, mat", main, CSS + FLAT)
p = OUT / "MatiereMat.dc.html"; p.write_text(flatten(p.read_text()))

# M3 : un panneau flottant en mat, « Aller à… » (⌘K) ; les menus contextuels restent ceux de macOS
src = (OUT / "AllerA.dc.html").read_text()
src = re.sub(r"<title>[^<]*", "<title>SOCiALS — Matière, « Aller à… » en mat", src, 1)
(OUT / "MatiereMenu.dc.html").write_text(flatten(src))

# M4 : le réglage, troisième ligne du groupe Affichage, sur Mat
row = ('<div class="dv"></div>'
       '<div class="gr"><div style="flex: 1;"><div>Matière</div><div class="muted" style="font-size: 12px;">'
       'Verre translucide, ou surfaces mates, plus calmes.</div></div>'
       '<div class="seg" style="width: 190px;"><span>Verre</span><span class="on">Mat</span></div></div>')
src = (OUT / "ReglagesGeneral.dc.html").read_text().replace("Réglages, Général", "Matière, le réglage")
anchor = "Icônes seules</span></div></div>"
assert src.count(anchor) == 1
(OUT / "MatiereReglage.dc.html").write_text(flatten(src.replace(anchor, anchor + row, 1)))
print("ok")
