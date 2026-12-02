"""SOCiALS, document « Conception » (FR | EN) au modèle commun de Socle."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from socle_pdf import *
import diagrams as G

VERSION = APP["version"]

d = Doc("conception", ("Conception et architecture", "Design and architecture"), "cover-conception.jpg")
d.cover(("Comment SOCiALS est construit : sessions isolées, pont de notifications, personnes, calme, verrou, interface et livraison.",
         "How SOCiALS is built: isolated sessions, notification bridge, people, calm, lock, interface and delivery."))
d.toc()

# 1 -------------------------------------------------------------------------------------------------------------------------------
d.opener("1", ("Vue d'ensemble et architecture", "Overview and architecture"),
         ("Une appli macOS native qui ouvre les pages officielles des messageries et des réseaux, chacune dans sa propre session.",
          "A native macOS app that opens the official pages of messaging apps and social networks, each in its own session."),
         "co-ensemble.jpg", ("Vue d'ensemble", "Overview"))

d.add(title(("Vue d'ensemble", "Overview"), ("Une fenêtre pour toutes les messageries", "One window for every messaging app")) +
      text(["SOCiALS réunit plus de vingt services (WhatsApp, Messenger, Telegram, Instagram, X, LinkedIn, Discord, Slack, Teams, Gmail, GitHub…), n'importe quel site par son adresse et des applications du Mac comme Signal Desktop. Elle est écrite en Swift (SwiftUI, AppKit et WebKit), sans dépendance externe.",
            f"Elle fait partie du DESKTOP MAC TOOLKIT, sous licence MIT. Ce document décrit la version {VERSION}."],
           ["SOCiALS brings together more than twenty services (WhatsApp, Messenger, Telegram, Instagram, X, LinkedIn, Discord, Slack, Teams, Gmail, GitHub…), any website by its address and Mac apps such as Signal Desktop. It is written in Swift (SwiftUI, AppKit and WebKit), with no external dependency.",
            f"It is part of the DESKTOP MAC TOOLKIT, under the MIT license. This document describes version {VERSION}."], tags=True) +
      cards([("Une session par compte", "Cookies et données séparés : deux comptes Instagram ne se voient jamais.", "One session per account", "Separate cookies and data: two Instagram accounts never see each other."),
             ("Rien ne quitte le Mac", "Aucun serveur intermédiaire. Personnes et résumés sont calculés sur place.", "Nothing leaves the Mac", "No intermediate server. People and digests are worked out locally."),
             ("Les gens d'abord", "La barre latérale montre qui vous attend plutôt que des logos de services.", "People first", "The sidebar shows who is waiting for you rather than service logos."),
             ("Le calme", "Ce qui peut attendre arrive groupé, aux moments que vous choisissez.", "Calm", "What can wait arrives grouped, at the times you choose."),
             ("Silencieuse", "Elle vit dans la barre de menus et ne prend jamais le focus d'elle-même.", "Quiet", "It lives in the menu bar and never takes focus on its own."),
             ("Quatre langues", "Français, anglais, espagnol et italien, selon la langue du Mac.", "Four languages", "French, English, Spanish and Italian, following the Mac's language.")], cols=3),
      ("Vue d'ensemble", "Overview"))

d.add(title(("Architecture", "Architecture"), ("Les couches de l'appli", "The app's layers")) +
      text(["L'interface (SwiftUI dans des fenêtres AppKit) s'appuie sur une couche de logique : le modèle des comptes, les personnes, le calme, le fil, le verrou et la visite. Chaque compte web est servi par un <code>WebHost</code>, une vue WebKit avec son propre magasin de données. Quatre choses seulement sont écrites sur le disque."],
           ["The interface (SwiftUI inside AppKit windows) rests on a logic layer: the accounts model, people, calm, the feed, the lock and the tour. Each web account is served by a <code>WebHost</code>, a WebKit view with its own data store. Only four things are written to disk."]) +
      full_fig(G.architecture_bi(), ("Figure 1", "Les couches de SOCiALS / SOCiALS's layers"), width="74%"),
      ("Architecture", "Architecture"))

d.add(title(("Architecture", "Architecture"), ("Les fichiers sources", "The source files")) +
      table((["Fichier", "Rôle"], ["File", "Role"]),
            [(["AppDelegate · main", "Cycle de vie, fenêtres, menus, essais silencieux"], ["AppDelegate · main", "Life cycle, windows, menus, silent tests"]),
             (["MainView · Sidebar · WindowChrome", "Fenêtre principale, barre latérale (300 px ou 64 px), bandeau de titre"], ["MainView · Sidebar · WindowChrome", "Main window, sidebar (300 px or 64 px), title band"]),
             (["Model · Catalog · ExternalApp", "Comptes, catalogue des services, applis du Mac"], ["Model · Catalog · ExternalApp", "Accounts, service catalogue, Mac apps"]),
             (["WebHost", "Session d'un compte, veille, pont de notifications, téléchargements, connexion"], ["WebHost", "An account's session, sleep, notification bridge, downloads, sign-in"]),
             (["People · Calm · Feed", "Personnes, moments et résumés, fil d'actualité"], ["People · Calm · Feed", "People, moments and digests, news feed"]),
             (["Glance · Columns · Lock · Curtain", "Coup d'œil, côte à côte, verrou, rideau"], ["Glance · Columns · Lock · Curtain", "Glance, side by side, lock, curtain"]),
             (["SettingsView · AddSheet · About · Tour", "Réglages, ajout d'un service, À propos, visite guidée"], ["SettingsView · AddSheet · About · Tour", "Settings, adding a service, About, guided tour"]),
             (["Theme · L10n · Demo · Capture", "Matières et couleurs, textes en 4 langues, démonstration, captures"], ["Theme · L10n · Demo · Capture", "Materials and colours, texts in 4 languages, demo, captures"]),
             (["Socle · Updater · UpdaterView", "Recopiés depuis Socle par <code>build_app.sh</code>, jamais modifiés ici"], ["Socle · Updater · UpdaterView", "Copied from Socle by <code>build_app.sh</code>, never edited here"])]),
      ("Architecture", "Architecture"))

# 2 -------------------------------------------------------------------------------------------------------------------------------
d.opener("2", ("Sessions et pages web", "Sessions and web pages"),
         ("Chaque compte ouvre la vraie page de son service, dans un magasin de données qui n'appartient qu'à lui.",
          "Each account opens its service's real page, in a data store that belongs to it alone."),
         "co-sessions.jpg", ("Sessions", "Sessions"), right=True)

d.add(title(("Sessions", "Sessions"), ("Un magasin de données par compte", "One data store per account")) +
      text(["Un compte, c'est un service du catalogue (ou une adresse libre) et un identifiant. Cet identifiant ouvre un magasin WebKit persistant (<code>WKWebsiteDataStore(forIdentifier:)</code>) : cookies, stockage local et cache restent séparés. On peut donc avoir Instagram « Perso » et Instagram « Pro » côte à côte.",
            "L'appli se présente comme le Safari installé sur le Mac, avec sa vraie version. Google et Meta recoupent l'identité annoncée avec les fonctions du moteur : une identité trop ancienne les rend méfiants. Les fenêtres de connexion (Google, Microsoft, Facebook…) s'ouvrent dans la session du compte."],
           ["An account is a catalogue service (or a free address) plus an identifier. That identifier opens a persistent WebKit store (<code>WKWebsiteDataStore(forIdentifier:)</code>): cookies, local storage and cache stay separate. So you can have Instagram “Personal” and Instagram “Work” side by side.",
            "The app presents itself as the Safari installed on the Mac, with its real version. Google and Meta check the announced identity against the engine's features, and an outdated identity makes them suspicious. Sign-in windows (Google, Microsoft, Facebook…) open inside the account's session."]) +
      table((["Catégorie", "Services du catalogue"], ["Category", "Catalogue services"]),
            [(["Messageries", "WhatsApp · Messenger · Telegram · Google Messages · Skype · Signal (appli du Mac)"], ["Messaging", "WhatsApp · Messenger · Telegram · Google Messages · Skype · Signal (Mac app)"]),
             (["Réseaux", "Instagram · Facebook · X · LinkedIn · Threads · Bluesky · Mastodon · Reddit · Pinterest · Tumblr · Snapchat"], ["Social", "Instagram · Facebook · X · LinkedIn · Threads · Bluesky · Mastodon · Reddit · Pinterest · Tumblr · Snapchat"]),
             (["Vidéo", "TikTok · YouTube · Twitch"], ["Video", "TikTok · YouTube · Twitch"]),
             (["Travail", "Discord · Slack · Teams · Gmail · Outlook · GitHub"], ["Work", "Discord · Slack · Teams · Gmail · Outlook · GitHub"]),
             (["Autres", "Tout site par son adresse ; toute appli du Mac en raccourci"], ["Other", "Any website by its address; any Mac app as a shortcut"])]),
      ("Sessions", "Sessions"))

d.add(title(("Sessions", "Sessions"), ("Veille, mémoire et non lus", "Sleep, memory and unread counts")) +
      bullets([("<b>Mise en veille</b> : un service inactif depuis le délai choisi (minutes ou une heure) perd sa vue WebKit. La mémoire est rendue, la session reste ; il se recharge au clic sur sa dernière adresse.", "<b>Sleep</b>: a service idle for the chosen delay (minutes or one hour) loses its WebKit view. The memory is released and the session stays; it reloads on click at its last address."),
               ("<b>Services qui notifient</b> : ils peuvent rester éveillés pour ne manquer aucun message (Réglages ▸ Performances).", "<b>Services that notify</b>: they can stay awake so no message is missed (Settings ▸ Performance)."),
               ("<b>Mémoire réelle</b> : l'empreinte physique du processus web de chaque compte est mesurée et affichée.", "<b>Real memory</b>: the physical footprint of each account's web process is measured and shown."),
               ("<b>Non lus</b> : lus dans le titre des pages, additionnés dans la barre latérale, la barre de menus et le Dock.", "<b>Unread counts</b>: read from page titles, added up in the sidebar, the menu bar and the Dock."),
               ("<b>Le reste</b> : téléchargements, caméra et micro pour les appels, zoom par compte, page d'erreur hors ligne avec nouvel essai.", "<b>The rest</b>: downloads, camera and microphone for calls, per-account zoom, offline error page with retry.")]) +
      note(("<b>Applis du Mac.</b> Signal n'a pas de version web. Un compte « appli » n'affiche rien : il lance l'application ou la met au premier plan.",
            "<b>Mac apps.</b> Signal has no web version. An “app” account shows nothing: it launches the application or brings it to the front.")),
      ("Sessions", "Sessions"))

d.add(title(("Sessions", "Sessions"), ("Le pont de notifications", "The notification bridge")) +
      text(["WebKit intégré n'a pas d'API <code>Notification</code>. Un script posé au début de chaque page la remplace par des fonctions qui se présentent comme natives (nom, longueur, <code>toString</code>) et répondent « autorisé ». Les messages passent par un monde JavaScript isolé : la page ne voit pas <code>window.webkit.messageHandlers</code>, l'un des signes qui trahissent un navigateur intégré. Le nom de l'événement change à chaque lancement.",
            "Au clic sur une bannière, l'appli rejoue le clic de la notification dans la page, qui ouvre elle-même la bonne conversation."],
           ["Embedded WebKit has no <code>Notification</code> API. A script placed at the start of each page replaces it with functions that present themselves as native (name, length, <code>toString</code>) and answer “granted”. Messages go through an isolated JavaScript world: the page cannot see <code>window.webkit.messageHandlers</code>, one of the signs that give away an embedded browser. The event name changes at every launch.",
            "When a banner is clicked, the app replays the notification's click in the page, which then opens the right conversation itself."]) +
      full_fig(G.stacked(G.notify_flow), ("Figure 2", "Le trajet d'une notification / A notification's path"), width="92%"),
      ("Sessions", "Sessions"))

# 3 -------------------------------------------------------------------------------------------------------------------------------
d.opener("3", ("Personnes, calme et vie privée", "People, calm and privacy"),
         ("Ce que les notifications disent est rangé par personne, retenu quand ça peut attendre, et caché quand un compte est fermé.",
          "What notifications say is sorted by person, held back when it can wait, and hidden when an account is locked."),
         "co-gens.jpg", ("Personnes", "People"))

d.add(title(("Personnes", "People"), ("Des personnes plutôt que des services", "People rather than services")) +
      text(["Chaque notification reçue donne un nom, un compte, un texte et parfois un visage. <code>People</code> en fait des personnes : qui vous attend, où, depuis quand. Une même personne vue sur deux services peut être regroupée. Le tout est enregistré dans <code>people.json</code>, sur ce Mac seulement.",
            "« Plus tard » range une personne jusqu'à l'heure dite, « Fait » la retire de la liste, un clic ouvre la conversation dans la page du service."],
           ["Each notification received gives a name, an account, a text and sometimes a face. <code>People</code> turns these into people: who is waiting, where, since when. The same person seen on two services can be grouped. Everything is saved in <code>people.json</code>, on this Mac only.",
            "“Later” puts a person away until the chosen time, “Done” removes them from the list, and a click opens the conversation in the service's page."]) +
      table((["Donnée", "Où", "Contenu"], ["Data", "Where", "Content"]),
            [(["Comptes", "accounts.json", "Service, libellé, dernière adresse, règles"], ["Accounts", "accounts.json", "Service, label, last address, rules"]),
             (["Personnes", "people.json", "Noms, visages, derniers messages, rappels"], ["People", "people.json", "Names, faces, last messages, reminders"]),
             (["Sessions", "Magasins WebKit", "Cookies et stockage de chaque compte"], ["Sessions", "WebKit stores", "Each account's cookies and storage"]),
             (["Réglages", "UserDefaults", "Préférences, taille de la fenêtre, raccourcis"], ["Settings", "UserDefaults", "Preferences, window size, shortcuts"])]) +
      note(("Dossier : <code>~/Library/Application Support/SOCiALS</code> (<code>SOCiALS DEV</code> pour l'édition de développement).",
            "Folder: <code>~/Library/Application Support/SOCiALS</code> (<code>SOCiALS DEV</code> for the development edition).")),
      ("Personnes", "People"))

d.add(title(("Le calme", "Calm"), ("Tout de suite, ou par moments", "Right away, or at set times")) +
      text(["En mode « Par moments » (9 h, 13 h et 18 h par défaut, six moments au plus), ce qui peut attendre ne fait ni bannière, ni son, ni pastille. À l'heure dite, un résumé arrive : une notification et une ligne « Résumé de 13 h » dans la barre latérale.",
            "Les résumés sont rédigés sur le Mac par Apple Intelligence (macOS 26 et plus, sans connexion), avec une phrase de repli quand elle n'est pas disponible."],
           ["In “At set times” mode (9:00, 13:00 and 18:00 by default, six times at most), what can wait makes no banner, no sound and no badge. At the set time a digest arrives: a notification and a “13:00 digest” row in the sidebar.",
            "Digests are written on the Mac by Apple Intelligence (macOS 26 and later, offline), with a fallback sentence when it is not available."]) +
      bullets([("Les proches (« Toujours me prévenir ») passent toujours ; une personne en sourdine ne sonne jamais.", "Close contacts (“Always notify me”) always get through; a muted person never rings."),
               ("Chaque service peut avoir sa règle : Tout de suite, Heures de travail, Par moments ou Silencieux.", "Each service can have its own rule: Right away, Working hours, At set times or Silent."),
               ("La concentration du Mac peut être suivie.", "The Mac's Focus can be followed.")]),
      ("Le calme", "Calm"))

d.add(title(("Vie privée", "Privacy"), ("Verrou, rideau et fil", "Lock, curtain and feed")) +
      text(["<b>Le verrou</b> protège un compte par Touch ID (ou l'Apple Watch, ou le mot de passe du Mac). Fermé, il ne montre ni sa page, ni le texte, ni les images de ses messages, dans les listes, les résumés et les bannières. Aucun texte d'un compte protégé n'est écrit sur le disque. Il se referme après un délai sans activité, quand le Mac s'endort ou se verrouille, et sur ⌥⌘L.",
            "<b>Le rideau</b> (⌥⌘R) voile tout d'un coup : page figée et floue, barre latérale en squelette, bannières suspendues. Il se tire tout seul quand un écran est branché ou recopié, et ne se lève jamais tout seul.",
            "<b>Le fil</b> : sur Instagram, Facebook, X et LinkedIn, l'appli reconnaît les adresses du fil et peut l'interdire, le limiter à une durée par jour ou montrer le temps écoulé. Elle ramène alors à la messagerie."],
           ["<b>The lock</b> protects an account with Touch ID (or the Apple Watch, or the Mac's password). When locked it shows neither its page nor the text or images of its messages, in lists, digests and banners. No text from a protected account is written to disk. It locks again after a period of inactivity, when the Mac sleeps or locks, and on ⌥⌘L.",
            "<b>The curtain</b> (⌥⌘R) veils everything at once: frozen, blurred page, skeleton sidebar, banners held back. It closes by itself when a display is connected or mirrored, and never opens by itself.",
            "<b>The feed</b>: on Instagram, Facebook, X and LinkedIn, the app recognises feed addresses and can block the feed, limit it to a daily duration or show the time spent. It then takes you back to messages."]),
      ("Vie privée", "Privacy"))

# 4 -------------------------------------------------------------------------------------------------------------------------------
d.opener("4", ("Le design", "Design"),
         ("Flat Mat Design de Socle : surfaces mates, opaques, sans flou, avec le bandeau de titre « Mix 2 » et le clair sable.",
          "Socle's Flat Mat Design: matte, opaque surfaces with no blur, with the “Mix 2” title band and sand light mode."),
         "co-design.jpg", ("Design", "Design"), right=True)

d.add(title(("Design", "Design"), ("Flat Mat Design", "Flat Mat Design")) +
      text(["Le panneau latéral et les capsules sont mats et opaques ; la page du service est posée dans une carte arrondie (rayon 12) à 12 px des bords. Les mouvements sont des ressorts de 0,38 s sans rebond, remplacés par un fondu quand « réduire les animations » est actif. Le sombre est le sombre commun de Socle, le clair est le sable de Socle, jusque dans la barre de titre."],
           ["The side panel and the capsules are matte and opaque; the service page sits in a rounded card (radius 12) 12 px from the edges. Motion uses 0.38 s springs with no bounce, replaced by a fade when “reduce motion” is on. Dark is Socle's shared dark, light is Socle's sand, all the way into the title bar."]) +
      full_fig(G.palette_bi(), ("Figure 3", "Les deux thèmes de Socle, avec la couleur du « i » / Socle's two themes, with the colour of the “i”"), width="82%"),
      ("Design", "Design"))

d.add(title(("Design", "Design"), ("Le bandeau de titre", "The title band")) +
      text(["Depuis la 2.1.0, la barre de titre du système laisse la place au bandeau « Mix 2 » de Socle : 52 px de haut, filet en bas. Les boutons de fenêtre, le nom de l'appli et les outils de la page sont sur le même axe, à 26 px. Les outils partent de x 324 avec la barre latérale, de x 228 en icônes seules ou barre masquée."],
           ["Since 2.1.0, the system title bar gives way to Socle's “Mix 2” band: 52 px high, with a hairline at the bottom. The window buttons, the app name and the page tools share one axis, at 26 px. The tools start at x 324 with the sidebar, at x 228 with icons only or the sidebar hidden."]) +
      full_fig(G.band_bi(), ("Figure 4", "Mesures du bandeau / Band measurements"), width="80%") +
      bullets([("Le « i » du nom prend la couleur du logo : #8b7bff en sombre, #5b4be0 en clair. Jamais de couleur dans un menu.", "The “i” in the name takes the logo colour: #8b7bff in dark, #5b4be0 in light. Never any colour inside a menu."),
               ("Les filets font 1 px : ils restent nets sur les écrans non Retina.", "Hairlines are 1 px so they stay crisp on non-Retina displays.")]),
      ("Design", "Design"))

d.add(title(("Design", "Design"), ("Textes et langues", "Text and languages")) +
      text(["Tous les textes sont dans une seule table, <code>L10n.swift</code> : une clé, quatre valeurs (français, anglais, espagnol, italien). Aucun texte visible n'est écrit en dur. L'appli suit la langue du Mac et passe à l'anglais si elle n'est pas l'une des quatre. <code>tests/check_l10n.sh</code> vérifie qu'aucune valeur ne manque.",
            "Les maquettes validées font loi : <code>maquettes/index.html</code> pour la charpente, le canevas « SOCiALS — Refonte » pour les sept étapes, <code>maquettes/barre-de-titre</code> pour le bandeau."],
           ["All texts live in a single table, <code>L10n.swift</code>: one key, four values (French, English, Spanish, Italian). No visible text is hard-coded. The app follows the Mac's language and falls back to English if it is not one of the four. <code>tests/check_l10n.sh</code> checks that no value is missing.",
            "The approved mock-ups are the reference: <code>maquettes/index.html</code> for the framework, the “SOCiALS — Refonte” canvas for the seven stages, <code>maquettes/barre-de-titre</code> for the band."]) +
      note(("<b>Présence.</b> Par défaut l'appli vit dans la barre de menus seule (<code>LSUIElement</code>), avec une silhouette en couleur. Le menu s'ouvre sous l'icône par le code de l'appli, jamais par <code>statusItem.menu</code>, qui l'ouvrirait loin de l'icône sur plusieurs écrans.",
            "<b>Presence.</b> By default the app lives in the menu bar only (<code>LSUIElement</code>), with a colour silhouette. The menu is opened under the icon by the app's own code, never through <code>statusItem.menu</code>, which would open it far from the icon on multiple displays.")),
      ("Design", "Design"))

# 5 -------------------------------------------------------------------------------------------------------------------------------
d.opener("5", ("Développement et livraison", "Development and delivery"),
         ("Une édition de développement pour tester, une version locale pour contrôler, la notarisation sur demande.",
          "A development edition to test, a local copy to check, notarization on request."),
         "co-livraison.jpg", ("Livraison", "Delivery"))

d.add(title(("Livraison", "Delivery"), ("Du code à la release", "From code to release")) +
      full_fig(G.stacked(G.release_flow), ("Figure 5", "Édition DEV et version locale à chaque retouche, notarisation et push sur demande / DEV edition and local copy at each change, notarization and push on request"), width="80%") +
      bullets([("<code>DEV=1 ./build_app.sh</code> : « SOCiALS DEV.app » (<code>fr.stephan.socials.dev</code>), avec ses propres données.", "<code>DEV=1 ./build_app.sh</code>: “SOCiALS DEV.app” (<code>fr.stephan.socials.dev</code>), with its own data."),
               ("<code>./build_app.sh</code> : binaire universel (arm64 et x86_64, macOS 14 et plus), signé avec le certificat local, installé dans Applications Personnelles.", "<code>./build_app.sh</code>: universal binary (arm64 and x86_64, macOS 14 and later), signed with the local certificate, installed in Applications Personnelles."),
               ("<code>./release.sh</code> : Developer ID, notarisation Apple, release GitHub avec notes en quatre langues.", "<code>./release.sh</code>: Developer ID, Apple notarization, GitHub release with notes in four languages."),
               ("Mise à jour automatique : recherche quotidienne dans les releases, signature vérifiée, jamais pendant un traitement.", "Automatic updates: daily check of the releases, signature verified, never during work in progress.")]),
      ("Livraison", "Delivery"))

d.add(title(("Livraison", "Delivery"), ("Essais sans fenêtre au premier plan", "Tests with no window in front")) +
      text(["Avec <code>SOCIALS_DEMO=1</code>, l'appli charge les comptes et le contenu des maquettes, sans réseau ni écriture sur le disque. <code>--silent</code> la garde derrière les autres fenêtres, <code>--capture</code> écrit l'image d'une fenêtre. Chaque fonction a ses options pour rejouer des gestes sans souris et écrire l'état obtenu ; la liste complète est dans le README."],
           ["With <code>SOCIALS_DEMO=1</code>, the app loads the mock-ups' accounts and content, with no network and no disk writes. <code>--silent</code> keeps it behind other windows, <code>--capture</code> writes a window's image. Each feature has options to replay gestures without a mouse and write the resulting state; the full list is in the README."]) +
      table((["Option", "Ce qu'elle montre"], ["Option", "What it shows"]),
            [(["<code>--people list|later|merge</code>", "La vue Personnes et ses gestes"], ["<code>--people list|later|merge</code>", "The People view and its gestures"]),
             (["<code>--calm before|digest|settings</code>", "Le calme avant et pendant le résumé"], ["<code>--calm before|digest|settings</code>", "Calm before and during the digest"]),
             (["<code>--glance open|calm|wide</code>", "Le coup d'œil, sans activer l'appli"], ["<code>--glance open|calm|wide</code>", "The glance, without activating the app"]),
             (["<code>--lock locked|names|open</code>", "Le verrou ; Touch ID simulé par <code>--lock-auth</code>"], ["<code>--lock locked|names|open</code>", "The lock; Touch ID simulated by <code>--lock-auth</code>"]),
             (["<code>--columns four|drop|narrow</code>", "Le côte à côte"], ["<code>--columns four|drop|narrow</code>", "Side by side"]),
             (["<code>--tour 1…9</code>", "La visite guidée à une étape donnée"], ["<code>--tour 1…9</code>", "The guided tour at a given step"]),
             (["<code>--hittest \"x,y\"</code>", "Quelle vue reçoit un clic à ce point"], ["<code>--hittest \"x,y\"</code>", "Which view receives a click at that point"])]),
      ("Livraison", "Delivery"))

d.add(title(("Livraison", "Delivery"), ("Versions publiées", "Released versions")) +
      table((["Version", "Date", "Contenu"], ["Version", "Date", "What it brought"]),
            [(["1.0 à 1.1.3", "12-13 nov. 2026", "Première version, sessions isolées, veille, notifications"], ["1.0 to 1.1.3", "Nov 12-13, 2026", "First version, isolated sessions, sleep, notifications"]),
             (["1.2 à 1.8", "13-14 nov. 2026", "La refonte en sept étapes : charpente, sans fil, les gens d'abord, calme, coup d'œil, verrou et rideau, côte à côte"], ["1.2 to 1.8", "Nov 13-14, 2026", "The seven-stage redesign: framework, no feed, people first, calm, glance, lock and curtain, side by side"]),
             (["1.9.0", "15 nov. 2026", "Visite guidée et guide de l'utilisateur"], ["1.9.0", "Nov 15, 2026", "Guided tour and user guide"]),
             (["1.10.0", "19 nov. 2026", "Flat Mat Design"], ["1.10.0", "Nov 19, 2026", "Flat Mat Design"]),
             (["2.0.0 · 2.0.1", "21 nov. et 1er déc.", "GitHub parmi les services, corrections"], ["2.0.0 · 2.0.1", "Nov 21 and Dec 1", "GitHub among the services, fixes"]),
             (["2.1.0 · 2.1.1", "1er déc. 2026", "Bandeau « Mix 2 », clair sable, guide bilingue"], ["2.1.0 · 2.1.1", "Dec 1, 2026", "“Mix 2” band, sand light mode, bilingual guide"]),
             (["2.1.2", "2 déc. 2026", "Mise à jour automatique sur tout Mac, même sans outils de développement"], ["2.1.2", "Dec 2, 2026", "Automatic updates on any Mac, even without developer tools"])]),
      ("Livraison", "Delivery"))

d.add(title(("Annexes", "Appendices"), ("Glossaire", "Glossary")) +
      table((["Terme", "Sens"], ["Term", "Meaning"]),
            [(["Compte", "Un service et sa session isolée"], ["Account", "A service and its isolated session"]),
             (["Magasin de données", "Cookies, stockage et cache WebKit propres à un compte"], ["Data store", "WebKit cookies, storage and cache that belong to one account"]),
             (["Pont", "Script qui remplace l'API Notification et relaie les messages à l'appli"], ["Bridge", "Script that replaces the Notification API and relays messages to the app"]),
             (["Moment", "Heure à laquelle le calme livre son résumé"], ["Moment", "Time at which calm delivers its digest"]),
             (["Colonne de passage", "Colonne posée à droite en côte à côte, fermée par Échap"], ["Passing column", "Column placed on the right in side by side, closed with Esc"]),
             (["Notarisation", "Contrôle d'Apple d'une appli diffusée hors App Store"], ["Notarization", "Apple's check of an app shipped outside the App Store"])]) +
      identity("SOCiALS fait partie du DESKTOP MAC TOOLKIT.", "SOCiALS is part of the DESKTOP MAC TOOLKIT.") +
      note(("<b>♥ Soutenir le projet</b> : facultatif, aucune fonction bloquée. github.com/sponsors/starbudweiser. Inspirée de Franz, sans lien avec ses auteurs.",
            "<b>♥ Support the project</b>: optional, no feature locked. github.com/sponsors/starbudweiser. Inspired by Franz, with no connection to its authors.")),
      ("Annexes", "Appendices"))
