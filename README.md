# SOCiALS

## About

**SOCiALS** puts all your messaging apps and social networks in a single native macOS window — fast, simple, one isolated session per account.

- Authors: Starbudweiser & Claude Code (Anthropic) — MIT License, © 2026 Starbudweiser.
- Provided as is, without warranty. Inspired by [Franz](https://meetfranz.com), with no connection to its authors.
- In the app: menu **SOCiALS ▸ À propos de SOCiALS** (About).

## Fonctions

- Plus de 20 services (WhatsApp, Messenger, Telegram, Instagram, X, LinkedIn, Discord, Slack, Teams, Gmail…), n'importe quel site par son adresse, et des applications du Mac (Signal Desktop, ou toute autre) en raccourci qui les lance.
- **Une session isolée par compte** (cookies et données séparés, `WKWebsiteDataStore(forIdentifier:)`) : plusieurs comptes d'un même service.
- **Mise en veille** des services inactifs (mémoire libérée, session conservée) et mesure réelle de la mémoire de chaque service.
- Pastilles de non lus (lues dans le titre des pages), total dans la barre de menus et le Dock, notifications du système, « Ne pas déranger ».
- Icône dans la barre de menus (silhouette en couleur + total des non lus) : fermer la fenêtre garde l'appli active.
- Téléchargements, caméra et micro pour les appels, fenêtres de connexion (Google, Microsoft, Facebook…), zoom, ⌘K, ⌘1…⌘9.
- Interface en français, anglais, espagnol et italien selon la langue du Mac ; mise à jour automatique depuis les releases GitHub.

## Design

Interface « Design Apple Stephan » (section du design system Socle) : panneau de verre flottant, capsules flottantes, contenu du service dans une carte arrondie, SF Pro, clair et sombre.
Les maquettes validées sont dans `maquettes/index.html` ; le PDF d'archive est `docs/SOCiALS_Design_Apple_Stephan.pdf`.

## Développement

```bash
DEV=1 ./build_app.sh        # « SOCiALS DEV.app » (bundle id fr.stephan.socials.dev), dans le dossier du projet
./build_app.sh              # SOCiALS.app signée, installée dans ~/Applications/Applications Personnelles
./tests/check_l10n.sh       # chaque texte existe dans les 4 langues
```

Essais sans fenêtre au premier plan (données de démonstration, rien n'est écrit) :

```bash
SOCIALS_DEMO=1 SOCIALS_DATA_DIR=/tmp/socials-test "SOCiALS DEV.app/Contents/MacOS/SOCiALS" \
  --silent --appearance dark --capture sortie.png            # fenêtre principale
  # --size 1160x720 | --collapsed | --expanded | --hidden | --shown | --add | --lang it
  # --offline (page d'erreur, C6) | --loading (chargement figé à 62 %) | SOCIALS_TIP=<clé> (infobulle du mode icônes seules)
  # --capture-settings sortie.png --tab 0..4 | --capture-about sortie.png
  # --hittest "x,y;x,y" : quelle vue reçoit le clic à ces points (depuis le coin haut gauche de la fenêtre)
"SOCiALS DEV.app/Contents/MacOS/SOCiALS" --icon-test icone.png  # icône de la barre de menus
```

Publication (notarisation, release GitHub) : `./release.sh`, sur demande seulement.
