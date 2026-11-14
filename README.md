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
- **Les gens d'abord** : la barre latérale montre des personnes plutôt que des services (qui vous attend, où, depuis quand), construites sur ce Mac à partir des notifications des pages ; un clic ouvre la conversation, « Plus tard » la fait revenir à l'heure dite, « Fait » la range. Rien ne quitte le Mac.
- **Le calme** : deux façons de prévenir, « Tout de suite » ou « Par moments » (9 h, 13 h et 18 h par défaut, 6 moments au plus). Par moments, ce qui peut attendre attend : ni bannière, ni son, ni pastille ; à l'heure dite arrive un résumé (notification et ligne « Résumé de 13 h » de la barre latérale). Les proches (« Toujours me prévenir ») passent toujours, la sourdine ne sonne jamais, chaque service peut avoir sa règle (Tout de suite, Heures de travail, Par moments, Silencieux), et la concentration du Mac peut être suivie. Les résumés sont rédigés sur le Mac par Apple Intelligence (macOS 26 et plus, sans connexion), avec repli sans elle ; rien ne quitte le Mac.
- Pastilles de non lus (lues dans le titre des pages), total dans la barre de menus et le Dock, notifications du système, « Ne pas déranger ».
- **Le coup d'œil** : l'icône de la barre de menus montre les visages des trois dernières personnes qui vous attendent (ou leur nombre, ou la bulle seule : Réglages › Général) ; un clic, ou ⌥⌘Espace (modifiable) depuis n'importe quelle appli, ouvre un panneau où l'on répond dans la vraie page du service, sans quitter l'appli en cours et sans activer SOCiALS ; « Plus tard », « Fait », « Agrandir » (la personne s'ouvre dans la fenêtre). Clic droit : le menu. Un clic sur une bannière, fenêtre cachée, ouvre le coup d'œil sur la personne.
- Icône dans la barre de menus (silhouette en couleur + visages) : fermer la fenêtre garde l'appli active.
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
  # --capture-settings sortie.png --tab 0..7 (1 = Personnes, 2 = Le calme, 3 = Équilibre) | --capture-about sortie.png
  # --feed tip|choose|minute|done|limit|off|closed|balance|run : écran du fil d'actualité (Instagram choisi ; liste des maquettes du fil)
  #   SOCIALS_DEMO_TODAY=2026-11-12 fixe le jour (semaine de la maquette F6) ; --feed-fast : une minute passe en une seconde
  #   --feed-act open,early,more,back,choose,fil,messages,esc,click_win_X_Y,click_bubble_X_Y[@secondes],… : rejoue des actions sans souris
  # --people list|later|merge|goto|intro|calm : la vue Personnes sur la liste fictive des maquettes (G1, G2, G3, G5, G6, G7 ; vendredi 13 nov. 18:06)
  #   --people-ingest "Nom|clé|texte" : simule une notification reçue par le compte de cette clé (wa, ms, ig…), autant de fois que voulu
  #   --people-act done,undo,later1h,open_<nom>,read_<clé>,dump[@secondes],… : rejoue des gestes sans souris ; --fast-later : une heure passe en une seconde
  #   --people-bridge : essai de bout en bout du pont de notifications (page de démonstration : icônes data: et blob:, rejeu du clic)
  # --calm before|digest|settings : le calme sur la liste fictive des maquettes L1 (avant le résumé), L3 (le résumé de 13 h) et L5 (avec --capture-settings --tab 2) ; vendredi 13 nov. 16:52
  #   --calm-mode now|moments : change le mode (essais)      --calm-deliver : livre tout de suite ce qui est gardé (« Voir maintenant »)
  #   --calm-notify : envoie les notifications d'un proche et d'un résumé puis écrit leur contenu relu (ou, si l'édition n'a pas l'autorisation de notifier, le contenu construit)
  #   --calm-ai : disponibilité d'Apple Intelligence et phrases rédigées à partir de messages de la maquette
  #   --fast-moments : une heure passe en une seconde (un moment livre son résumé) ; --focus-on : une concentration active, suivie
  #   --people-act …,deliver,tidy,missed,focus_off,mode_now,mode_moments,open_digest,close_<nom>,mute_<nom>,normal_<nom>,rule_<clé>_<règle>,ingest:Nom|clé|texte,roundtrip,focus,dump
  # --glance open|calm|wide : le coup d'œil sur la liste fictive des maquettes O2, O3, O4 (sans activer l'appli, derrière les autres fenêtres) ; vendredi 13 nov. 18:24 (17:10 pour calm)
  #   --capture-glance sortie.png : image du panneau seul (et de sa bulle « Plus tard »)      --glance-cycle N : l'ouvre et le ferme N fois (la page, sa taille et son historique doivent revenir intacts)
  #   --glance-act click_X_Y|later|later1h|done|pick_<nom>|expand|calm|digest|dump|quit[@secondes],… : rejoue des gestes (repère du panneau, depuis son coin haut gauche)
  #   --glance-hit "x,y;x,y" : quelle vue du panneau reçoit le clic      --menu-icon-capture dossier : les cinq états de l'icône (O1), en clair et en sombre
  #   --status avec --people-act icon|hotkey|menu : l'icône réelle de la barre de menus, l'enregistrement du raccourci global, le menu (clic droit)
  # --hittest "x,y;x,y" : quelle vue reçoit le clic à ces points (depuis le coin haut gauche de la fenêtre)
"SOCiALS DEV.app/Contents/MacOS/SOCiALS" --icon-test icone.png  # icône de la barre de menus
"SOCiALS DEV.app/Contents/MacOS/SOCiALS" --check-feed            # quels chemins comptent comme fil (Instagram, Facebook, X, LinkedIn)
```

Blocage du fil, essai sur un serveur local (sans compte) : `SOCIALS_FEED_TESTBASE=http://127.0.0.1:8099` remplace le domaine des réseaux
(`/direct/inbox/` = messagerie, `/` = fil), `SOCIALS_FEED_DEBUG=1` écrit les décisions sur la sortie standard, `SOCIALS_FEED_ALWAYS=1` compte
même si la fenêtre est cachée derrière d'autres.

```bash
```

Publication (notarisation, release GitHub) : `./release.sh`, sur demande seulement.
