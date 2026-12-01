# SOCiALS

Application macOS (Swift, SwiftUI + AppKit + WebKit) : toutes les messageries et réseaux sociaux dans une fenêtre, une session isolée par compte.

- Interface : suivre le design system Socle, section « Flat Mat Design » (Design Apple Stephan sans verre, surfaces mates, définitivement : aucun choix Verre / Mat) (https://claude.ai/artifact/TkNj2Y6SQGZwT6EyME92Ah ; copie locale `/Volumes/SKYRIM/TOOLS/DESIGN/Socle/README.md`). Les maquettes validées (`maquettes/index.html`) font loi : l'appli doit leur être conforme à 100 %, matières en mat (page « 9 · Matière » du canevas de la refonte). Haut de fenêtre (01/12/2026) : bandeau de titre « Mix 2 » de Socle, maquette `maquettes/barre-de-titre/index.html`, version A (`Sources/WindowChrome.swift`) ; clair sable de Socle, rôles dans `Sources/Theme.swift`.
- `Sources/Socle.swift`, `Updater.swift`, `UpdaterView.swift` sont recopiés par `build_app.sh` : ne pas les modifier ici.
- Textes : une seule table dans `Sources/L10n.swift` (fr, en, es, it, quatre valeurs par clé) ; `tests/check_l10n.sh` la vérifie.
- Données : `~/Library/Application Support/SOCiALS` (`SOCiALS DEV` pour l'édition de développement ; `SOCIALS_DATA_DIR` pour les essais).
- Workflow : `DEV=1 ./build_app.sh` pour tester, `./build_app.sh` met à jour la version locale ; notarisation et push seulement sur demande.
- Essais silencieux : voir README (`--silent`, `--capture`, `SOCIALS_DEMO=1`). Ne jamais lancer l'appli au premier plan pour un essai.
- Présence par défaut : barre de menus seule (`LSUIElement`), icône en silhouette de couleur ; le menu s'ouvre par `statusItem.socleShow`, jamais `statusItem.menu`.
