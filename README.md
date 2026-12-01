# SOCiALS

## About

**SOCiALS** puts all your messaging apps and social networks in a single native macOS window, with one isolated session per account.

- Authors: Starbudweiser & Claude Code (Anthropic). MIT License, © 2026 Starbudweiser.
- Provided as is, without warranty. Inspired by [Franz](https://meetfranz.com), with no connection to its authors.
- In the app: menu **SOCiALS ▸ À propos de SOCiALS** (About).

## Fonctions

- Plus de 20 services (WhatsApp, Messenger, Telegram, Instagram, X, LinkedIn, Discord, Slack, Teams, Gmail, GitHub…), n'importe quel site par son adresse, et des applications du Mac (Signal Desktop, ou toute autre) en raccourci qui les lance.
- **Une session isolée par compte** (cookies et données séparés, `WKWebsiteDataStore(forIdentifier:)`) : plusieurs comptes d'un même service.
- **Mise en veille** des services inactifs (mémoire libérée, session conservée) et mesure réelle de la mémoire de chaque service.
- **Les gens d'abord** : la barre latérale montre des personnes plutôt que des services (qui vous attend, où, depuis quand), construites sur ce Mac à partir des notifications des pages ; un clic ouvre la conversation, « Plus tard » la fait revenir à l'heure dite, « Fait » la range. Rien ne quitte le Mac.
- **Le calme** : deux façons de prévenir, « Tout de suite » ou « Par moments » (9 h, 13 h et 18 h par défaut, 6 moments au plus). Par moments, ce qui peut attendre attend : ni bannière, ni son, ni pastille ; à l'heure dite arrive un résumé (notification et ligne « Résumé de 13 h » de la barre latérale). Les proches (« Toujours me prévenir ») passent toujours, la sourdine ne sonne jamais, chaque service peut avoir sa règle (Tout de suite, Heures de travail, Par moments, Silencieux), et la concentration du Mac peut être suivie. Les résumés sont rédigés sur le Mac par Apple Intelligence (macOS 26 et plus, sans connexion), avec repli sans elle ; rien ne quitte le Mac.
- **Le verrou** : chaque compte peut être protégé par Touch ID (Apple Watch ou mot de passe du Mac). Fermé, il ne montre ni sa page, ni le texte, ni les images de ses messages : « Message verrouillé » dans les listes, les résumés et les bannières, une plaque à la place de la page ; « Masquer aussi les noms » le réduit à une ligne par compte. Il se referme après un délai sans activité, quand le Mac s'endort ou se verrouille, et à volonté (⌥⌘L, bouton cadenas). Aucun texte d'un compte protégé n'est écrit sur le disque.
- **Le rideau** (⌥⌘R, modifiable) : voile d'un coup toutes les conversations, pour un partage d'écran ou quelqu'un derrière vous. Page figée et floue, barre latérale en squelette, bannières suspendues, icône de la barre de menus barrée ; il se tire tout seul quand un écran est branché ou recopié (vidéoprojecteur, AirPlay) et ne se lève jamais tout seul. Réglages › Vie privée.
- **Côte à côte** (⌥⌘C, Présentation) : plusieurs services restent ouverts en même temps, en colonnes au format téléphone (2 à 4 au plus), la barre latérale se réduit en rail pour garder les personnes sous les yeux. Une personne s'ouvre dans la colonne de son service, ou dans une colonne de passage posée à droite (« Garder » en fait une vraie colonne, Échap la ferme). On ajoute une colonne par le « + » ou en glissant un service sur la page, on réordonne en glissant l'en-tête, on enregistre les colonnes, leur ordre et leurs comptes sous un nom (capsule en haut à gauche, Réglages › Services). Les colonnes défilent à deux doigts et s'aimantent à leur bord quand la fenêtre est trop étroite ; un site qui ne passe pas au format téléphone reçoit sa largeur minimale mesurée. Verrou, rideau, coup d'œil et temps écoulé du fil s'y appliquent colonne par colonne.
- Pastilles de non lus (lues dans le titre des pages), total dans la barre de menus et le Dock, notifications du système, « Ne pas déranger ».
- **Le coup d'œil** : l'icône de la barre de menus montre les visages des trois dernières personnes qui vous attendent (ou leur nombre, ou la bulle seule : Réglages › Général) ; un clic, ou ⌥⌘Espace (modifiable) depuis n'importe quelle appli, ouvre un panneau où l'on répond dans la vraie page du service, sans quitter l'appli en cours et sans activer SOCiALS ; « Plus tard », « Fait », « Agrandir » (la personne s'ouvre dans la fenêtre). Clic droit : le menu. Un clic sur une bannière, fenêtre cachée, ouvre le coup d'œil sur la personne.
- Icône dans la barre de menus (silhouette en couleur + visages) : fermer la fenêtre garde l'appli active.
- Téléchargements, caméra et micro pour les appels, fenêtres de connexion (Google, Microsoft, Facebook…), zoom, ⌘K, ⌘1…⌘9.
- **Visite guidée** : huit étapes d'une minute, proposées une seule fois après l'ajout du premier compte (carte d'accueil, puis un voile qui découpe l'élément présenté, une bulle, des cartes centrées quand il n'y a rien à montrer, « Vous êtes prêt » à la fin). Elle ne touche à aucune donnée : la vue et le compte affiché reviennent comme avant à la fin ou à « Passer ». Aide › Visite guidée de SOCiALS (ou le menu de l'icône) la relance ; Aide › Guide de l'utilisateur ouvre le PDF livré dans l'appli (`Contents/Resources/Guide`, français ou anglais selon la langue). → ou Entrée : suivant, ← : précédent, Échap : passer.
- Interface en français, anglais, espagnol et italien selon la langue du Mac ; mise à jour automatique depuis les releases GitHub.

## Design

Interface « Flat Mat Design » (section du design system Socle) : panneau et capsules mats, opaques, sans flou, contenu du service dans une carte arrondie, SF Pro, clair et sombre.
Les maquettes validées sont dans `maquettes/index.html` ; le PDF d'archive est `Documentation/Études de développement/SOCiALS_Design_Apple_Stephan.pdf` (avec les PDF de la refonte).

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
  # --lock locked|names|open|glance : le verrou sur la liste fictive des maquettes V1 à V4 (WhatsApp · Pro protégé ; vendredi 13 nov. 18:30) ; avec --capture-settings --tab 7 : V5
  #   --curtain window|glance : le rideau (V3 ; V4 avec --capture-glance)      --lock-auth ok|fail : la réponse simulée de Touch ID (jamais de feuille système en essai)
  #   --lock-act unlock,idle,sleep,toggle-off,toggle-on,lock,select,curtain,lift,screen,wake,deliver,dumpdisk,notify:Nom|clé|texte|libellé,quit[@secondes],… : rejoue des gestes et écrit l'état après chacun
  #   (idle : l'horloge avance au-delà du délai ; sleep : la veille ; screen : un écran branché ; notify : une notification reçue, la bannière est écrite sans être envoyée ; dumpdisk : ce que people.json contiendrait)
  #   --menu-icon-capture dossier : ajoute l'état « rideau » (6_rideau)
  # --columns four|drop|insert|passing|narrow|locked|curtain|glance : le côte à côte sur la liste fictive des maquettes D1 à D5 (avec --size 1680x920, 1160x720 pour drop et narrow) ; --capture-settings … --tab 4 : D6
  #   --columns-act enter,exit,add:<clé>@<i>,remove:<clé>,move:<clé>@<i>,person:<nom>,key:<n>,keep,done,esc,max:<n>,save:<nom>,apply:<nom>,scroll:<dx>,glance:<clé>,relaunch,mem,sleep : joue une suite d'actions (1,5 s entre deux) et écrit l'état après chacune
  #   --dump-menus : écrit les entrées, raccourcis et états des menus de D7 (Présentation, ⋯ d'une colonne, dispositions, « + ») ; rien ne s'ouvre, rien n'est écrit dans les préférences
  # --tour <1 à 9> : la visite guidée ouverte à l'étape n (1 = accueil T1, 2 = T2, 8 = T3, 9 = fin T4) sur la liste fictive des maquettes, Léa Martin ouverte ; avec --capture, l'image contient le panneau de la visite
  #   --status --capture-tour-bubble sortie.png : le petit panneau de l'étape 6 (sous l'icône de la barre de menus)      --tour-services : on part de la vue Services      --tour-home : aucune personne ni compte ouvert
  #   --tour-act start,next,back,skip,esc,finish,open-guide,click:<bouton> : rejoue des gestes (l'un après l'autre) et écrit après chacun l'étape, le cadre de l'élément, la bulle, la vue, le compte et la personne ;
  #     boutons : start, later, next, back, skip, guide, finish, action (« Régler le calme… », « Protéger un compte… »), veil, hole (le voile et l'intérieur de la découpe ne doivent rien atteindre) ; à la fin l'état d'avant revient à l'identique
  #   --tour-offer [existing] : l'ajout du premier compte sur une base vide (la visite est proposée une fois) ou le lancement sur une base qui a déjà des comptes (jamais proposée)
  #   --dump-menus : écrit aussi le menu Aide
  # --hittest "x,y;x,y" : quelle vue reçoit le clic à ces points (depuis le coin haut gauche de la fenêtre) ; avec --capture-settings : dans la fenêtre des réglages
  #   en côte à côte, un nom remplace les coordonnées : more:<clé>, close:<clé>, later, done, keep, next, prev, plus, thumb:<i>, seg:single, seg:cols, layout
  #   avec --tour <n> : tour:<bouton> (start, later, next, back, skip, guide, finish, action, veil, hole) envoie un clic au panneau de la visite et dit ce qu'il change
"SOCiALS DEV.app/Contents/MacOS/SOCiALS" --icon-test icone.png  # icône de la barre de menus
"SOCiALS DEV.app/Contents/MacOS/SOCiALS" --check-feed            # quels chemins comptent comme fil (Instagram, Facebook, X, LinkedIn)
```

Blocage du fil, essai sur un serveur local (sans compte) : `SOCIALS_FEED_TESTBASE=http://127.0.0.1:8099` remplace le domaine des réseaux
(`/direct/inbox/` = messagerie, `/` = fil), `SOCIALS_FEED_DEBUG=1` écrit les décisions sur la sortie standard, `SOCIALS_FEED_ALWAYS=1` compte
même si la fenêtre est cachée derrière d'autres.

```bash
```

Publication (notarisation, release GitHub) : `./release.sh`, sur demande seulement.

## Support / Soutenir

SOCiALS is free. If you find it useful, you can support the project (optional): [GitHub Sponsors](https://github.com/sponsors/starbudweiser). / SOCiALS est gratuit ; s'il vous est utile, vous pouvez soutenir le projet (facultatif).
