"""SOCiALS, document « Interface » (FR | EN) au modèle commun de Socle. Captures sombres : ../source/captures.sh."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from socle_pdf import *
import diagrams as G


def grid(items, cols=2):
    """Planche de captures : items = [(fichier, titre fr, texte fr, titre en, texte en)]."""
    def cell(l, f, t, s):
        return (f'<div style="break-inside:avoid"><div class="shot" style="border-radius:6px">{img(lang_file(f, l))}</div>'
                f'<div style="margin-top:3px;font-size:8.6pt;line-height:1.3"><b>{t}</b><br><span style="color:var(--ink2)">{s}</span></div></div>')
    g = lambda i: f'<div style="display:grid;grid-template-columns:repeat({cols},1fr);gap:5px 6px">' + "".join(cell(("fr", "en")[i], it[0], it[1 + 2 * i], it[2 + 2 * i]) for it in items) + "</div>"
    return bi2(g(0), g(1))


def one(kfr, ken, tfr, ten, name, fr, en, section):
    """Une capture par colonne, avec sa légende."""
    d.add(title((kfr, ken), (tfr, ten)) + shot(name, (fr, en)), section)


d = Doc("interface", ("L'interface graphique", "The graphical interface"), "cover-interface.jpg")
d.cover(("Chaque fenêtre de SOCiALS, écran par écran : fenêtre principale, personnes, fil et calme, coup d'œil, verrou, côte à côte, réglages et menus.",
         "Every SOCiALS window, screen by screen: main window, people, feed and calm, glance, lock, side by side, settings and menus."))
d.toc()

# 1 -------------------------------------------------------------------------------------------------------------------------------
d.opener("1", ("Vue d'ensemble", "Overview"),
         ("Une fenêtre principale, une icône dans la barre de menus, et quelques fenêtres qui s'ouvrent à la demande.",
          "One main window, an icon in the menu bar, and a few windows that open on demand."),
         "ui-ensemble.jpg", ("Vue d'ensemble", "Overview"))

d.add(title(("Fenêtres", "Windows"), ("Comment on y arrive", "How to reach them")) +
      text(["SOCiALS vit dans la barre de menus. Son icône montre les visages des personnes qui vous attendent ; un clic ouvre le coup d'œil, un clic droit le menu. Fermer la fenêtre principale garde l'appli active. Le design est le Flat Mat de Socle, en sombre ou en clair sable, au choix du Mac."],
           ["SOCiALS lives in the menu bar. Its icon shows the faces of the people waiting for you; a click opens the glance, a right-click the menu. Closing the main window keeps the app running. The design is Socle's Flat Mat, in dark or sand light, following the Mac."]) +
      full_fig(G.windows_bi(), ("Figure 1", "Les fenêtres de SOCiALS et comment on y arrive / SOCiALS's windows and how to reach them"), width="74%"),
      ("Vue d'ensemble", "Overview"))

d.add(title(("Fenêtres", "Windows"), ("Tailles et ouvertures", "Sizes and ways to open")) +
      table((["Fenêtre", "Taille", "Ouverture"], ["Window", "Size", "How to open"]),
            [(["Fenêtre principale", "1160 × 720, 900 × 560 au moins", "Menu de l'icône, ou au lancement"], ["Main window", "1160 × 720, at least 900 × 560", "Icon menu, or at launch"]),
             (["Coup d'œil", "320 sans page, 740 avec une page", "Clic sur l'icône, ou ⌥⌘Espace"], ["Glance", "320 without a page, 740 with one", "Click the icon, or ⌥⌘Space"]),
             (["Ajouter un service", "Feuille de 720 px", "⌘N, ou « + » en bas de la barre latérale"], ["Add a service", "720 px sheet", "⌘N, or “+” at the bottom of the sidebar"]),
             (["Réglages", "780 px de large, huit pages", "⌘,"], ["Settings", "780 px wide, eight pages", "⌘,"]),
             (["À propos", "Colonne de 356 px", "SOCiALS ▸ À propos de SOCiALS"], ["About", "356 px column", "SOCiALS ▸ About SOCiALS"]),
             (["Fenêtre de connexion", "Taille demandée par le site", "Ouverte par la page (Google, Microsoft, Meta…)"], ["Sign-in window", "Size asked by the site", "Opened by the page (Google, Microsoft, Meta…)"])]) +
      h3(("Règles communes", "Shared rules")) +
      bullets([("Aucune fenêtre ne passe devant votre travail sans que vous l'ayez demandée.", "No window comes in front of your work unless you asked for it."),
               ("Bandeau de titre de 52 px : boutons de fenêtre, nom et outils sur le même axe.", "52 px title band: window buttons, name and tools on one axis."),
               ("Surfaces mates et opaques, carte arrondie à 12 px des bords, mêmes marges partout.", "Matte, opaque surfaces, rounded card 12 px from the edges, the same margins everywhere."),
               ("Chaque texte existe en français, anglais, espagnol et italien.", "Every text exists in French, English, Spanish and Italian.")]),
      ("Vue d'ensemble", "Overview"))

zones = [("<b>Bandeau</b> : glissez-le pour déplacer la fenêtre", "<b>Band</b>: drag it to move the window"),
         ("<b>Barre latérale</b> (⌥⌘S)", "<b>Sidebar</b> (⌥⌘S)"),
         ("<b>Précédent, suivant, recharger</b>", "<b>Back, forward, reload</b>"),
         ("<b>Service ou personne</b> affichés", "<b>Service or person</b> on screen"),
         ("<b>Une page ou côte à côte</b>, Ne pas déranger", "<b>One page or side by side</b>, Do Not Disturb"),
         ("<b>Aller à…</b> (⌘K)", "<b>Go to…</b> (⌘K)"),
         ("<b>Personnes | Services</b>", "<b>People | Services</b>"),
         ("<b>Fil aujourd'hui</b>", "<b>Feed today</b>"),
         ("<b>Ajouter</b> et réglages", "<b>Add</b> and settings")]
marks = [(20.5, 3.6), (27.5, 3.6), (34, 3.6), (63.5, 3.6), (79.5, 3.6), (93, 3.6), (15, 17.8), (27.5, 83.5), (30, 94.6)]
d.add(title(("Fenêtre principale", "Main window"), ("Les zones de la fenêtre", "The window's zones")) +
      shot_marked("01_services", marks, zones),
      ("Vue d'ensemble", "Overview"))

# 2 -------------------------------------------------------------------------------------------------------------------------------
d.opener("2", ("La fenêtre principale", "The main window"),
         ("La barre latérale montre des personnes ou des services ; la page du service occupe la carte de droite.",
          "The sidebar shows people or services; the service page fills the card on the right."),
         "ui-fenetre.jpg", ("Fenêtre", "Window"), right=True)

one("Barre latérale", "Sidebar", "Personnes", "People", "02_personnes",
    "Qui vous attend, où et depuis quand. Un clic ouvre la conversation dans la page du service ; « Personnes | Services » en haut de la barre bascule vers la liste des comptes, avec leurs non lus.",
    "Who is waiting, where and since when. A click opens the conversation in the service's page; “People | Services” at the top of the sidebar switches to the list of accounts, with their unread counts.", ("Fenêtre", "Window"))
one("Barre latérale", "Sidebar", "Plus tard", "Later", "03_plus_tard",
    "Dans une heure, ce soir, demain : la personne quitte la liste et revient à l'heure dite.",
    "In an hour, tonight, tomorrow: the person leaves the list and comes back at the chosen time.", ("Fenêtre", "Window"))
one("Navigation", "Navigation", "Aller à… (⌘K)", "Go to… (⌘K)", "04_aller_a",
    "Quelques lettres, puis Entrée : une personne ou un service s'ouvre.",
    "A few letters, then Return: a person or a service opens.", ("Fenêtre", "Window"))
one("Comptes", "Accounts", "Premiers pas", "First steps", "05_premiers_pas",
    "Une fenêtre vide propose les services les plus courants, à un clic.",
    "An empty window offers the most common services, one click away.", ("Fenêtre", "Window"))
one("Comptes", "Accounts", "Ajouter un service (⌘N)", "Add a service (⌘N)", "06_ajout",
    "Le catalogue par catégories, un site par son adresse, une appli du Mac, et un libellé pour distinguer deux comptes du même service.",
    "The catalogue by category, a website by its address, a Mac app, and a label to tell two accounts of the same service apart.", ("Fenêtre", "Window"))
d.add(title(("Fenêtre", "Window"), ("Fenêtre étroite", "Narrow window")) +
      shot_side("17_etroite",
                "<p>Quand la fenêtre rétrécit, la barre latérale passe en icônes seules (64 px) : les visages et les logos restent, les noms s'affichent au survol. Les outils du bandeau partent alors de x 228.</p><p>⌥⌘S masque complètement la barre latérale ; la page prend toute la largeur.</p>",
                "<p>When the window gets narrow, the sidebar switches to icons only (64 px): faces and logos stay, names show on hover. The band's tools then start at x 228.</p><p>⌥⌘S hides the sidebar completely; the page takes the full width.</p>", "70mm"),
      ("Fenêtre", "Window"))

# 3 -------------------------------------------------------------------------------------------------------------------------------
d.opener("3", ("Fil et calme", "Feed and calm"),
         ("Les écrans qui gardent le fil d'actualité à sa place et retiennent ce qui peut attendre.",
          "The screens that keep the news feed in its place and hold back what can wait."),
         "co-gens.jpg", ("Fil et calme", "Feed and calm"))

one("Fil", "Feed", "Choisir pour le fil", "Choosing for the feed", "07_fil_choix",
    "Sur Instagram, Facebook, X ou LinkedIn, une bulle propose : messages seulement, fil limité ou fil ouvert.",
    "On Instagram, Facebook, X or LinkedIn, a bubble offers: messages only, limited feed or open feed.", ("Fil et calme", "Feed and calm"))
one("Fil", "Feed", "Le temps écoulé", "Time spent", "08_fil_minute",
    "Une bulle sous le bandeau compte les minutes du jour, puis ramène aux messages quand la limite est atteinte.",
    "A bubble under the band counts the day's minutes, then takes you back to messages when the limit is reached.", ("Fil et calme", "Feed and calm"))
one("Le calme", "Calm", "Avant le moment", "Before the time", "09_calme_avant",
    "Ce qui attend est compté, sans bannière ni son. Les proches passent toujours.",
    "What is waiting is counted, with no banner or sound. Close contacts always get through.", ("Fil et calme", "Feed and calm"))
one("Le calme", "Calm", "Le résumé", "The digest", "10_calme_resume",
    "À l'heure dite, une ligne « Résumé de 13 h » rassemble les messages retenus.",
    "At the set time, a “13:00 digest” row gathers the held messages.", ("Fil et calme", "Feed and calm"))

# 4 -------------------------------------------------------------------------------------------------------------------------------
d.opener("4", ("Coup d'œil, verrou, côte à côte", "Glance, lock, side by side"),
         ("Répondre sans quitter l'appli en cours, protéger un compte, garder plusieurs services sous les yeux.",
          "Reply without leaving the current app, protect an account, keep several services in view."),
         "ui-outils.jpg", ("Outils", "Tools"), right=True)

one("Coup d'œil", "Glance", "Le panneau de la barre de menus", "The menu bar panel", "11_coup_doeil",
    "La liste des personnes, sous l'icône. On répond dans la vraie page du service, sans activer SOCiALS ni quitter l'appli en cours.",
    "The list of people, under the icon. You reply in the service's real page, without activating SOCiALS or leaving the current app.", ("Outils", "Tools"))
one("Coup d'œil", "Glance", "Avec une page", "With a page", "12_coup_doeil_large",
    "La page s'ouvre à côté de la liste (740 px). « Agrandir » la fait passer dans la fenêtre principale.",
    "The page opens next to the list (740 px). “Expand” moves it into the main window.", ("Outils", "Tools"))
one("Vie privée", "Privacy", "Le verrou", "The lock", "13_verrou",
    "Compte fermé : une plaque à la place de la page, « Message verrouillé » dans les listes. Touch ID l'ouvre.",
    "Locked account: a plate instead of the page, “Message locked” in the lists. Touch ID opens it.", ("Outils", "Tools"))
one("Vie privée", "Privacy", "Le rideau (⌥⌘R)", "The curtain (⌥⌘R)", "14_rideau",
    "Page figée et floue, barre latérale en squelette, bannières suspendues, icône de la barre de menus barrée.",
    "Frozen, blurred page, skeleton sidebar, banners held back, menu bar icon struck through.", ("Outils", "Tools"))
one("Côte à côte", "Side by side", "Plusieurs services en colonnes (⌥⌘C)", "Several services in columns (⌥⌘C)", "15_cote_a_cote",
    "De deux à quatre colonnes au format téléphone ; la barre latérale devient un rail pour garder les personnes sous les yeux.",
    "Two to four phone-sized columns; the sidebar becomes a rail to keep people in view.", ("Outils", "Tools"))
one("Côte à côte", "Side by side", "La colonne de passage", "The passing column", "16_passage",
    "Une personne d'un service sans colonne s'ouvre à droite. « Garder » en fait une vraie colonne, Échap la ferme.",
    "A person from a service with no column opens on the right. “Keep” turns it into a real column, Esc closes it.", ("Outils", "Tools"))

# 5 -------------------------------------------------------------------------------------------------------------------------------
d.opener("5", ("Réglages et menus", "Settings and menus"),
         ("Huit pages de réglages, la fenêtre À propos et les menus de l'appli.",
          "Eight settings pages, the About window and the app's menus."),
         "ui-reglages.jpg", ("Réglages", "Settings"))

d.add(title(("Réglages", "Settings"), ('Général', 'General')) +
      shot_side('20_reglages_0', "<p><b>Présence</b> : barre de menus, Dock ou les deux ; l'icône (visages des personnes qui attendent) ; le raccourci du coup d'œil ; l'ouverture à la session.</p><p><b>Affichage</b> : vue de départ (Personnes ou Services), barre latérale complète ou icônes seules.</p><p><b>Langue</b> et <b>mises à jour</b> : installation automatique, bouton Rechercher.</p>", '<p><b>Presence</b>: menu bar, Dock or both; the icon (faces of the people waiting); the glance shortcut; opening at login.</p><p><b>Display</b>: starting view (People or Services), full sidebar or icons only.</p><p><b>Language</b> and <b>updates</b>: automatic install, Check button.</p>', "72mm"),
      ("Réglages", "Settings"))

d.add(title(("Réglages", "Settings"), ('Personnes', 'People')) +
      shot_side('21_reglages_1', "<p><b>Liste</b> : quand une personne quitte « Vous attendent » (dès que c'est lu), combien de temps elle reste dans « Récemment ».</p><p><b>Services suivis</b> : ceux dont les notifications construisent la liste.</p><p><b>Confidentialité</b> : personnes masquées, effacer la liste. Noms, images et aperçus restent sur ce Mac.</p>", '<p><b>List</b>: when a person leaves “Waiting for you” (as soon as it is read), how long they stay in “Recently”.</p><p><b>Followed services</b>: those whose notifications build the list.</p><p><b>Privacy</b>: hidden people, clear the list. Names, images and previews stay on this Mac.</p>', "72mm"),
      ("Réglages", "Settings"))

d.add(title(("Réglages", "Settings"), ('Le calme', 'Calm')) +
      shot_side('22_reglages_2', '<p><b>Vous prévenir</b> : tout de suite, ou par moments.</p><p><b>Toujours me prévenir</b> : les proches passent tout de suite, même par moments et pendant une concentration.</p><p><b>Exceptions par service</b>, puis <b>sur ce Mac</b> : suivre la concentration, résumés rédigés par Apple Intelligence sans connexion.</p>', '<p><b>Notify you</b>: right away, or at set times.</p><p><b>Always notify me</b>: close contacts get through right away, even at set times and during a Focus.</p><p><b>Per-service exceptions</b>, then <b>on this Mac</b>: follow Focus, digests written by Apple Intelligence offline.</p>', "72mm"),
      ("Réglages", "Settings"))

d.add(title(("Réglages", "Settings"), ('Équilibre', 'Balance')) +
      shot_side('23_reglages_3', "<p><b>Réseaux</b> : pour chacun, fil minuté (les messages d'abord, le fil à la demande), fermé ou libre.</p><p><b>Fil minuté</b> : durée proposée, limite par jour tous réseaux confondus, jours sans fil.</p><p><b>Cette semaine</b> : les minutes de fil, jour par jour. Ces chiffres restent sur le Mac.</p>", '<p><b>Networks</b>: for each, timed feed (messages first, feed on request), closed or free.</p><p><b>Timed feed</b>: suggested duration, daily limit across all networks, feed-free days.</p><p><b>This week</b>: feed minutes, day by day. These figures stay on the Mac.</p>', "72mm"),
      ("Réglages", "Settings"))

d.add(title(("Réglages", "Settings"), ('Services', 'Services')) +
      shot_side('24_reglages_4', "<p><b>Côte à côte</b> : colonnes au plus (2 à 4), où s'ouvre une personne sans colonne, barre latérale réduite en rail.</p><p><b>Dispositions</b> : colonnes, ordre et comptes enregistrés sous un nom.</p><p><b>Comptes</b> : notifications de chacun, suppression.</p>", '<p><b>Side by side</b>: maximum columns (2 to 4), where a person with no column opens, sidebar shrunk to a rail.</p><p><b>Layouts</b>: columns, order and accounts saved under a name.</p><p><b>Accounts</b>: notifications for each, removal.</p>', "72mm"),
      ("Réglages", "Settings"))

d.add(title(("Réglages", "Settings"), ('Alertes', 'Alerts')) +
      shot_side('25_reglages_5', "<p><b>Notifications</b> : notifications du système, son, texte des messages (sinon, seul le nom du service).</p><p><b>Ne pas déranger</b> : coupe toutes les notifications et atténue l'icône.</p><p>Un bouton ouvre les réglages de notifications de macOS.</p>", '<p><b>Notifications</b>: system notifications, sound, message text (otherwise only the service name).</p><p><b>Do Not Disturb</b>: silences every notification and dims the icon.</p><p>A button opens macOS notification settings.</p>', "72mm"),
      ("Réglages", "Settings"))

d.add(title(("Réglages", "Settings"), ('Performances', 'Performance')) +
      shot_side('26_reglages_6', '<p><b>Mise en veille</b> des services inactifs, après un délai ; les services qui notifient peuvent rester éveillés.</p><p><b>Mémoire utilisée</b> : la mesure réelle de chaque service, ou « En veille ».</p>', "<p><b>Sleep</b> for idle services, after a delay; services that notify can stay awake.</p><p><b>Memory used</b>: each service's real measurement, or “Asleep”.</p>", "72mm"),
      ("Réglages", "Settings"))

d.add(title(("Réglages", "Settings"), ('Vie privée', 'Privacy')) +
      shot_side('27_reglages_7', '<p><b>Verrou</b> : un interrupteur par compte, délai avant de se reverrouiller, masquer aussi les noms.</p><p><b>Rideau</b> : raccourci, tirer tout seul quand un écran est branché ou recopié, lever avec Touch ID.</p><p><b>Sessions</b> : caméra et micro pour les appels, effacer toutes les données.</p>', '<p><b>Lock</b>: one switch per account, delay before locking again, hide names too.</p><p><b>Curtain</b>: shortcut, close by itself when a display is connected or mirrored, open with Touch ID.</p><p><b>Sessions</b>: camera and microphone for calls, erase all data.</p>', "72mm"),
      ("Réglages", "Settings"))

d.add(title(("Menus", "Menus"), ("Les menus de l'appli", "The app's menus")) +
      table((["Menu", "Entrées"], ["Menu", "Items"]),
            [(["SOCiALS", "À propos · Réglages… (⌘,) · Masquer · Quitter (⌘Q)"], ["SOCiALS", "About · Settings… (⌘,) · Hide · Quit (⌘Q)"]),
             (["Fichier", "Ajouter un service… (⌘N) · Fermer (⌘W)"], ["File", "Add a Service… (⌘N) · Close (⌘W)"]),
             (["Édition", "Annuler · Rétablir · Couper · Copier · Coller · Tout sélectionner"], ["Edit", "Undo · Redo · Cut · Copy · Paste · Select All"]),
             (["Présentation", "Barre latérale (⌥⌘S) · Côte à côte (⌥⌘C) · Recharger (⌘R) · Précédent · Suivant · Zoom · Plein écran · Rideau (⌥⌘R)"], ["View", "Sidebar (⌥⌘S) · Side by Side (⌥⌘C) · Reload (⌘R) · Back · Forward · Zoom · Full Screen · Curtain (⌥⌘R)"]),
             (["Service", "Les comptes (⌘1 … ⌘9), suivant et précédent"], ["Service", "The accounts (⌘1 … ⌘9), next and previous"]),
             (["Fenêtre", "Placer dans le Dock · Réduire/agrandir"], ["Window", "Minimize · Zoom"]),
             (["Aide", "Visite guidée de SOCiALS · Guide de l'utilisateur"], ["Help", "SOCiALS Guided Tour · User Guide"])]) +
      note(("Le nom de l'appli n'a jamais de couleur dans un menu ; le « i » coloré reste pour les fenêtres et les dialogues.",
            "The app name never has colour inside a menu; the coloured “i” stays for windows and dialogs.")),
      ("Réglages", "Settings"))

d.add(title(("À propos", "About"), ("La fenêtre À propos", "The About window")) +
      shot_side("30_a_propos",
                "<p>Modèle de Socle : nom avec le « i » violet, version, collection DESKTOP MAC TOOLKIT, auteurs, licence MIT.</p><p>La dernière ligne, « ♥ Soutenir le projet », ouvre la page GitHub Sponsors. C'est facultatif et aucune fonction n'est bloquée.</p>",
                "<p>Socle template: name with the violet “i”, version, DESKTOP MAC TOOLKIT collection, authors, MIT license.</p><p>The last line, “♥ Support the project”, opens the GitHub Sponsors page. It is optional and no feature is locked.</p>", "56mm") +
      identity("SOCiALS fait partie du DESKTOP MAC TOOLKIT.", "SOCiALS is part of the DESKTOP MAC TOOLKIT."),
      ("Réglages", "Settings"))
