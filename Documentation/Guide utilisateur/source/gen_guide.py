"""Guide de l'utilisateur de SOCiALS, en français et en anglais : HTML puis PDF (Chromium, A4).
Usage : python3 gen_guide.py      (captures d'abord : ./captures.sh)"""
import html, pathlib, re
from playwright.sync_api import sync_playwright

HERE = pathlib.Path(__file__).resolve().parent
GUIDE = HERE.parent
ROOT = GUIDE.parent.parent
VERSION = "2.1.0"
ICON = (ROOT / "assets" / "SOCiALS_1024.png").as_uri()

# ---------------------------------------------------------------- contenu
# Chaque section : (titre, [blocs]). Blocs : ("p", texte) · ("ul", [puces]) · ("fig", capture, légende) · ("figs", [(capture, légende), …])
# · ("keys", [(touches, action), …]) · ("tip", texte). **gras** autorisé dans les textes.

FR = dict(
    lang="fr", file="SOCiALS_Guide_utilisateur_FR.pdf", title="Guide de l'utilisateur",
    sub="Toutes vos messageries et vos réseaux sociaux dans une seule fenêtre, une session séparée par compte.",
    version=f"Version {VERSION} · décembre 2026", toc="Sommaire", page="Page",
    sections=[
        ("Bienvenue", [
            ("p", "SOCiALS réunit WhatsApp, Messenger, Telegram, Instagram, Slack, Gmail et bien d'autres dans une seule fenêtre. "
                  "Chaque compte ouvre la page officielle du service dans sa propre session : vos identifiants et vos cookies ne passent "
                  "jamais d'un compte à l'autre, et aucun serveur tiers ne voit vos messages."),
            ("p", "SOCiALS vous montre **les personnes** qui vous ont écrit, vous laisse choisir **quand** être prévenu, "
                  "et ouvre les réseaux sur vos messages. Le fil d'actualité reste fermé tant que vous ne l'ouvrez pas."),
            ("ul", ["macOS 14 ou plus récent, Mac Apple Silicon ou Intel.",
                    "SOCiALS vit dans la barre de menus ; il peut aussi s'afficher dans le Dock (Réglages › Général).",
                    "Mise à jour automatique depuis les publications officielles, signées et notarisées par Apple."]),
        ]),
        ("Premiers pas", [
            ("p", "Au premier lancement, la vue Personnes propose les services les plus courants. Cliquez sur l'un d'eux, "
                  "ou sur **Choisir les services…**, puis connectez-vous comme dans Safari."),
            ("figs", [("05_premiers_pas", "Premiers pas : les services suivis se choisissent en un clic."),
                      ("06_ajout", "Ajouter un service (⌘N) : chaque compte garde sa propre session.")]),
            ("ul", ["Ajoutez plusieurs comptes d'un même service (par exemple Instagram « Perso » et « Pro ») : donnez-leur un libellé pour les distinguer.",
                    "La catégorie **Applis du Mac** ajoute une application installée (Slack, Discord…) : SOCiALS la lance ou la met au premier plan.",
                    "Pour retirer un compte, ouvrez son menu dans la barre latérale ou Réglages › Services.",
                    "**Visite guidée** : proposée une fois après l'ajout du premier compte, en huit étapes (une minute environ). Elle se relance à tout moment par "
                    "**Aide › Visite guidée de SOCiALS** (ou par le menu de l'icône de la barre de menus), et **Aide › Guide de l'utilisateur** ouvre ce guide."]),
        ]),
        ("La fenêtre", [
            ("fig", "01_services", "La vue Services : la barre latérale à gauche, la page du service à droite, le bandeau de titre en haut."),
            ("ul", ["**Barre latérale** : le segment Personnes | Services choisit ce qu'elle montre. Elle peut se réduire en icônes "
                    "(Réglages › Général › Barre latérale) ou se masquer (⌥⌘S, ou le bouton du bandeau).",
                    "**Bandeau de titre** : le nom de l'appli, le bouton de la barre latérale, précédent, suivant et recharger, le service ou la personne ouverte, la présentation, "
                    "Ne pas déranger (la lune) et **Aller à…** (⌘K). Faites-le glisser pour déplacer la fenêtre.",
                    "**Aller à…** cherche à la fois les personnes et les services ; ⌘1 à ⌘9 ouvrent directement les neuf premiers comptes, "
                    "⌃⇥ et ⌃⇧⇥ passent au suivant ou au précédent."]),
            ("fig", "04_aller_a", "Aller à… (⌘K) : tapez quelques lettres, Entrée ouvre la conversation."),
        ]),
        ("Les gens d'abord", [
            ("p", "La vue Personnes se construit avec les notifications de vos services. Chaque personne n'apparaît qu'une fois, "
                  "même si elle vous écrit sur plusieurs services."),
            ("figs", [("02_personnes", "La vue Personnes : Vous attendent, Plus tard, Récemment."), ("03_plus_tard", "Plus tard : la personne revient à l'heure dite.")]),
            ("ul", ["**Vous attendent** : les personnes qui vous ont écrit. Un clic ouvre la conversation dans le bon service, au bon endroit.",
                    "**Plus tard** range une personne jusqu'à l'heure choisie : dans une heure, ce soir, demain matin, lundi matin ou à une date. "
                    "Elle revient alors en tête, avec un rappel.",
                    "**Fait** la range dans « Récemment » ; ⌘Z annule.",
                    "Quand deux noms se ressemblent, SOCiALS demande « La même personne ? » : un clic les réunit.",
                    "Réglages › Personnes : quand quitter « Vous attendent », combien de jours garder « Récemment », quels services suivre, "
                    "les personnes masquées. Noms, images et aperçus restent sur le Mac."]),
        ]),
        ("Sans fil d'actualité", [
            ("p", "Les réseaux sociaux s'ouvrent sur vos messages. Le fil d'actualité reste fermé, sauf si vous l'ouvrez pour un temps choisi."),
            ("figs", [("07_fil_choix", "Ouvrir le fil : 5, 10, 15 ou 30 minutes."),
                      ("08_fil_minute", "Le temps restant s'affiche dans la capsule Messages | Fil.")]),
            ("ul", ["Pour chaque réseau (Réglages › Équilibre) : **Minuté** (les messages d'abord, le fil à la demande), **Fermé** (jamais de fil) "
                    "ou **Libre** (le site tel quel).",
                    "Une limite par jour, tous réseaux confondus, et des jours sans fil.",
                    "Le temps écoulé, un voile recouvre la page ; vous pouvez revenir aux messages ou prolonger.",
                    "La carte « Fil aujourd'hui » et le graphique de la semaine comptent seulement le temps passé fil à l'écran. Ces chiffres restent sur le Mac."]),
        ]),
        ("Le calme", [
            ("p", "Choisissez d'être prévenu **tout de suite**, ou **par moments** : les messages attendent alors un résumé aux heures que vous fixez."),
            ("figs", [("09_calme_avant", "Par moments : la frise de la journée et le prochain résumé."),
                      ("10_calme_resume", "Le résumé de 13 h : chaque personne avec Plus tard et Fait.")]),
            ("ul", ["**Vos proches** (« Toujours me prévenir ») passent toujours tout de suite, même par moments et pendant une concentration.",
                    "**Exceptions par service** : un service peut rester silencieux (jamais de bannière, la personne attend dans la liste).",
                    "**En sourdine** : une personne ou un groupe ne vous dérange plus.",
                    "**Suivre la concentration du Mac** : pendant une concentration, tout attend le résumé, sauf vos proches.",
                    "**Résumés rédigés sur ce Mac** par Apple Intelligence, sans connexion : rien ne quitte le Mac."]),
        ]),
        ("Coup d'œil", [
            ("p", "L'icône de la barre de menus montre les visages des personnes qui vous attendent. Un clic, ou ⌥⌘Espace depuis n'importe quelle "
                  "application, ouvre le coup d'œil : vous répondez sans quitter ce que vous faites."),
            ("fig", "11_coup_doeil", "Le coup d'œil : la liste à gauche, la page officielle du service à droite."),
            ("ul", ["Plus tard et Fait rangent la personne ; la suivante s'affiche.",
                    "Un site trop large pour le panneau réduit la liste en une colonne de visages.",
                    "Échap ferme le panneau ; **Ouvrir SOCiALS** ouvre la fenêtre sur la même conversation.",
                    "Réglages › Général : l'icône (visages ou nombre) et le raccourci."]),
        ]),
        ("Verrou et rideau", [
            ("p", "**Le verrou** protège un compte par Touch ID. Fermé, il ne montre ni sa page, ni le texte, ni les images de ses messages, "
                  "même dans la liste et les notifications."),
            ("fig", "13_verrou", "Un compte verrouillé : sa page est cachée jusqu'au déverrouillage."),
            ("ul", ["Le compte se referme après quelques minutes d'inactivité (5 par défaut), à la veille et au verrouillage du Mac.",
                    "**Masquer aussi les noms** cache les expéditeurs d'un compte fermé.",
                    "⌥⌘L referme tout de suite tous les comptes protégés. Retirer une protection demande Touch ID.",
                    "Touch ID, Apple Watch ou le mot de passe du Mac."]),
            ("p", "**Le rideau** (⌥⌘R, depuis n'importe quelle application) voile d'un coup toutes les conversations : pour un partage d'écran "
                  "ou quelqu'un derrière vous. Aucune bannière ne s'affiche tant qu'il est tiré."),
            ("fig", "14_rideau", "Le rideau tiré : la page est figée et floutée."),
            ("tip", "Le rideau peut se tirer tout seul quand un écran est branché ou recopié (vidéoprojecteur, AirPlay). Un partage d'écran "
                    "dans une visioconférence n'est pas détectable : tirez-le vous-même."),
        ]),
        ("Côte à côte", [
            ("p", "Plusieurs services ouverts en même temps, en colonnes au format téléphone. La barre latérale se réduit en rail pour garder les personnes sous les yeux."),
            ("fig", "15_cote_a_cote", "Quatre colonnes : la colonne de Messenger montre la personne ouverte depuis le rail."),
            ("ul", ["Pour entrer : Présentation › Côte à côte (⌥⌘C), le bouton de présentation du bandeau, "
                    "ou glissez un service de la barre latérale sur la page.",
                    "Le « + » ajoute un service à droite ; glissez l'en-tête d'une colonne pour la déplacer. Jusqu'à quatre colonnes (réglable de 2 à 4).",
                    "⌘R, ⌘[, ⌘] et le zoom agissent sur la colonne active, la dernière cliquée.",
                    "Une personne dont le service n'a pas de colonne s'ouvre dans une **colonne de passage**, à droite. "
                    "**Garder** en fait une vraie colonne ; Fait, la croix ou Échap la referment.",
                    "Les **dispositions** retiennent les colonnes, leur ordre et leurs comptes : enregistrez-les et passez de l'une à l'autre depuis la capsule du bandeau."]),
            ("figs", [("16_passage", "La colonne de passage, posée à droite."),
                      ("17_etroite", "Fenêtre étroite : les colonnes défilent à l'horizontale.")]),
        ]),
        ("Réglages", [
            ("p", "SOCiALS › Réglages… (⌘,) : huit onglets."),
            ("ul", ["**Général** : présence (barre de menus, Dock ou les deux), icône, coup d'œil, ouverture à la connexion, vue de départ, barre latérale, langue, mises à jour.",
                    "**Personnes** : la liste, les services suivis, la confidentialité.",
                    "**Le calme** : tout de suite ou par moments, proches, exceptions, concentration, résumés.",
                    "**Équilibre** : le mode de chaque réseau, le fil minuté, la semaine.",
                    "**Services** : le côte à côte, les dispositions, les comptes et leurs notifications.",
                    "**Alertes** : notifications du système, son, texte des messages, Ne pas déranger.",
                    "**Performances** : mise en veille des services inactifs, mémoire utilisée par chaque service.",
                    "**Vie privée** : verrou, rideau, caméra et micro pour les appels, effacement des données."]),
            ("figs", [("20_reglages_0", "Réglages › Général."), ("24_reglages_4", "Réglages › Services.")]),
        ]),
        ("Raccourcis clavier", [
            ("keys", [("⌘K", "Aller à… (personnes et services)"), ("⌘1 … ⌘9", "Ouvrir le compte n°1 à 9"),
                      ("⌃⇥ · ⌃⇧⇥", "Compte suivant · précédent"), ("⌘N", "Ajouter un service"),
                      ("⌘R", "Recharger la page (la colonne active en côte à côte)"), ("⌘[ · ⌘]", "Page précédente · suivante"),
                      ("⌘+ · ⌘− · ⌘0", "Zoom avant · arrière · taille réelle"), ("⌥⌘S", "Masquer ou afficher la barre latérale"),
                      ("⌥⌘C", "Côte à côte"), ("⌥⌘Espace", "Coup d'œil, depuis n'importe quelle application"),
                      ("⌥⌘R", "Tirer ou lever le rideau, depuis n'importe quelle application"), ("⌥⌘L", "Verrouiller les comptes protégés"),
                      ("⌥⌘D", "Ne pas déranger"), ("⌘Z", "Annuler « Fait »"), ("⌃⌘F", "Plein écran"), ("⌘,", "Réglages")]),
            ("p", "Les raccourcis du coup d'œil et du rideau se changent dans Réglages › Général et Réglages › Vie privée."),
        ]),
        ("Vie privée et données", [
            ("ul", ["Chaque compte a sa propre session : cookies et données ne sont jamais partagés entre deux comptes, même d'un même service.",
                    "SOCiALS affiche les pages officielles des services ; il n'utilise aucun serveur intermédiaire.",
                    "La liste des personnes, les résumés, le temps passé sur les fils restent sur le Mac.",
                    "Les données sont dans le dossier ~/Bibliothèque/Application Support/SOCiALS.",
                    "Réglages › Vie privée › **Effacer toutes les données…** déconnecte tous les comptes et vide leurs sessions."]),
        ]),
        ("Mises à jour et aide", [
            ("ul", ["SOCiALS cherche une nouvelle version une fois par jour et vérifie sa signature avant de l'installer, jamais pendant un traitement en cours.",
                    "Réglages › Général › Mises à jour : « Installer automatiquement » et « Rechercher ».",
                    "Une page ne répond plus : ⌘R. Un service en veille se recharge au clic, sans perdre sa session.",
                    "Pas de notification : vérifiez Réglages › Alertes, Ne pas déranger (la lune) et les réglages de notifications de macOS.",
                    "Une connexion échoue : choisissez **Effacer les données…** dans le menu de ce compte, puis reconnectez-vous.",
                    "SOCiALS › À propos de SOCiALS : la version, la licence et un lien facultatif pour soutenir le projet."]),
        ]),
    ])

EN = dict(
    lang="en", file="SOCiALS_User_Guide_EN.pdf", title="User Guide",
    sub="All your messaging apps and social networks in a single window, with a separate session for each account.",
    version=f"Version {VERSION} · December 2026", toc="Contents", page="Page",
    sections=[
        ("Welcome", [
            ("p", "SOCiALS brings WhatsApp, Messenger, Telegram, Instagram, Slack, Gmail and many more together in a single window. "
                  "Each account opens the service's official page in its own session: your sign-ins and cookies never move from one "
                  "account to another, and no third-party server ever sees your messages."),
            ("p", "SOCiALS shows you **the people** who wrote to you, lets you choose **when** to be notified, "
                  "and opens social networks on your messages. The feed stays closed until you open it."),
            ("ul", ["macOS 14 or later, Apple silicon or Intel Mac.",
                    "SOCiALS lives in the menu bar; it can also appear in the Dock (Settings › General).",
                    "Automatic updates from the official releases, signed and notarized by Apple."]),
        ]),
        ("Getting started", [
            ("p", "On first launch, the People view suggests the most common services. Click one, or **Choose services…**, "
                  "then sign in as you would in Safari."),
            ("figs", [("05_premiers_pas", "Getting started: pick the services you follow in one click."),
                      ("06_ajout", "Add a service (⌘N): each account keeps its own session.")]),
            ("ul", ["Add several accounts of the same service (for example Instagram “Personal” and “Work”): give them a label to tell them apart.",
                    "The **Mac apps** category adds an installed application (Slack, Discord…): SOCiALS launches it or brings it to the front.",
                    "To remove an account, open its menu in the sidebar or go to Settings › Services.",
                    "**Guided tour**: offered once after you add your first account, in eight steps (about a minute). Start it again at any time from "
                    "**Help › SOCiALS Guided Tour** (or from the menu bar icon's menu); **Help › User Guide** opens this guide."]),
        ]),
        ("The window", [
            ("fig", "01_services", "The Services view: the sidebar on the left, the service's page on the right, the title band at the top."),
            ("ul", ["**Sidebar**: the People | Services control chooses what it shows. It can shrink to icons "
                    "(Settings › General › Sidebar) or hide completely (⌥⌘S, or the button in the band).",
                    "**Title band**: the app's name, the sidebar button, back, forward and reload, the open service or person, the view switch, "
                    "Do Not Disturb (the moon) and **Go to…** (⌘K). Drag it to move the window.",
                    "**Go to…** searches both people and services; ⌘1 to ⌘9 open the first nine accounts directly, "
                    "⌃⇥ and ⌃⇧⇥ move to the next or previous one."]),
            ("fig", "04_aller_a", "Go to… (⌘K): type a few letters, Return opens the conversation."),
        ]),
        ("People first", [
            ("p", "The People view is built from your services' notifications. Each person appears only once, "
                  "even when they write to you on several services."),
            ("figs", [("02_personnes", "The People view: Waiting for you, Later, Recent."), ("03_plus_tard", "Later: the person comes back at the chosen time.")]),
            ("ul", ["**Waiting for you**: the people who wrote to you. A click opens the conversation in the right service, at the right place.",
                    "**Later** sets a person aside until the time you choose: in an hour, this evening, tomorrow morning, Monday morning or a date. "
                    "They then come back to the top, with a reminder.",
                    "**Done** moves them to “Recent”; ⌘Z undoes it.",
                    "When two names look alike, SOCiALS asks “Same person?”: one click merges them.",
                    "Settings › People: when to leave “Waiting for you”, how many days to keep “Recent”, which services to follow, "
                    "hidden people. Names, pictures and previews stay on your Mac."]),
        ]),
        ("No feed", [
            ("p", "Social networks open on your messages. The feed stays closed, unless you open it for a set time."),
            ("figs", [("07_fil_choix", "Open the feed: 5, 10, 15 or 30 minutes."),
                      ("08_fil_minute", "The time left shows in the Messages | Feed capsule.")]),
            ("ul", ["For each network (Settings › Balance): **Timed** (messages first, the feed on demand), **Off** (never a feed) "
                    "or **Unlimited** (the site as it is).",
                    "A daily limit across all networks, and feed-free days.",
                    "When time is up, a veil covers the page; you can go back to your messages or extend.",
                    "The “Feed today” card and the weekly chart only count the time the feed is on screen. These figures stay on your Mac."]),
        ]),
        ("Calm", [
            ("p", "Choose to be notified **right away**, or **at set times**: messages then wait for a summary at the hours you pick."),
            ("figs", [("09_calme_avant", "At set times: the day's timeline and the next summary."),
                      ("10_calme_resume", "The 1 PM summary: each person with Later and Done.")]),
            ("ul", ["**Close contacts** (“Always notify me”) always get through right away, even at set times and during a Focus.",
                    "**Exceptions per service**: a service can stay silent (never a banner, the person waits in the list).",
                    "**Muted**: a person or a group no longer disturbs you.",
                    "**Follow the Mac's Focus**: during a Focus, everything waits for the summary, except your close contacts.",
                    "**Summaries written on this Mac** by Apple Intelligence, offline: nothing leaves your Mac."]),
        ]),
        ("Glance", [
            ("p", "The menu bar icon shows the faces of the people waiting for you. A click, or ⌥⌘Space from any app, opens the glance: "
                  "you reply without leaving what you are doing."),
            ("fig", "11_coup_doeil", "The glance: the list on the left, the service's official page on the right."),
            ("ul", ["Later and Done set the person aside; the next one appears.",
                    "A site too wide for the panel shrinks the list to a column of faces.",
                    "Esc closes the panel; **Open SOCiALS** opens the window on the same conversation.",
                    "Settings › General: the icon (faces or number) and the shortcut."]),
        ]),
        ("Lock and curtain", [
            ("p", "**The lock** protects an account with Touch ID. When locked, it shows neither its page nor the text or pictures of its messages, "
                  "not even in the list and in notifications."),
            ("fig", "13_verrou", "A locked account: its page stays hidden until you unlock it."),
            ("ul", ["The account locks again after a few minutes of inactivity (5 by default), when the Mac sleeps and when it locks.",
                    "**Hide names too** hides the senders of a locked account.",
                    "⌥⌘L locks all protected accounts at once. Removing a lock requires Touch ID.",
                    "Touch ID, Apple Watch or your Mac password."]),
            ("p", "**The curtain** (⌥⌘R, from any app) veils every conversation at once: for a screen share or someone behind you. "
                  "No banner appears while it is drawn."),
            ("fig", "14_rideau", "The curtain drawn: the page is frozen and blurred."),
            ("tip", "The curtain can draw itself when a display is connected or mirrored (projector, AirPlay). Screen sharing in a video call "
                    "cannot be detected: draw it yourself."),
        ]),
        ("Side by Side", [
            ("p", "Several services open at once, in phone-sized columns. The sidebar shrinks to a rail to keep people in sight."),
            ("fig", "15_cote_a_cote", "Four columns: the Messenger column shows the person opened from the rail."),
            ("ul", ["To start: View › Side by Side (⌥⌘C), the view switch in the title band, "
                    "or drag a service from the sidebar onto the page.",
                    "“+” adds a service on the right; drag a column's header to move it. Up to four columns (adjustable from 2 to 4).",
                    "⌘R, ⌘[, ⌘] and zoom act on the active column, the last one you clicked.",
                    "A person whose service has no column opens in a **temporary column** on the right. "
                    "**Keep** turns it into a real column; Done, the cross or Esc close it.",
                    "**Layouts** remember the columns, their order and their accounts: save them and switch between them from the capsule in the title band."]),
            ("figs", [("16_passage", "The temporary column, on the right."),
                      ("17_etroite", "Narrow window: the columns scroll sideways.")]),
        ]),
        ("Settings", [
            ("p", "SOCiALS › Settings… (⌘,): eight tabs."),
            ("ul", ["**General**: presence (menu bar, Dock or both), icon, glance, open at login, start view, sidebar, language, updates.",
                    "**People**: the list, followed services, privacy.",
                    "**Calm**: right away or at set times, close contacts, exceptions, Focus, summaries.",
                    "**Balance**: each network's mode, the timed feed, the week.",
                    "**Services**: Side by Side, layouts, accounts and their notifications.",
                    "**Alerts**: system notifications, sound, message text, Do Not Disturb.",
                    "**Performance**: putting inactive services to sleep, memory used by each service.",
                    "**Privacy**: lock, curtain, camera and microphone for calls, erasing data."]),
            ("figs", [("20_reglages_0", "Settings › General."), ("24_reglages_4", "Settings › Services.")]),
        ]),
        ("Keyboard shortcuts", [
            ("keys", [("⌘K", "Go to… (people and services)"), ("⌘1 … ⌘9", "Open account 1 to 9"),
                      ("⌃⇥ · ⌃⇧⇥", "Next · previous account"), ("⌘N", "Add a service"),
                      ("⌘R", "Reload the page (the active column in Side by Side)"), ("⌘[ · ⌘]", "Back · forward"),
                      ("⌘+ · ⌘− · ⌘0", "Zoom in · out · actual size"), ("⌥⌘S", "Hide or show the sidebar"),
                      ("⌥⌘C", "Side by Side"), ("⌥⌘Space", "Glance, from any app"),
                      ("⌥⌘R", "Draw or lift the curtain, from any app"), ("⌥⌘L", "Lock protected accounts"),
                      ("⌥⌘D", "Do Not Disturb"), ("⌘Z", "Undo “Done”"), ("⌃⌘F", "Full screen"), ("⌘,", "Settings")]),
            ("p", "The glance and curtain shortcuts can be changed in Settings › General and Settings › Privacy."),
        ]),
        ("Privacy and data", [
            ("ul", ["Each account has its own session: cookies and data are never shared between two accounts, even of the same service.",
                    "SOCiALS shows the services' official pages; it uses no intermediate server.",
                    "The people list, summaries and time spent on feeds stay on your Mac.",
                    "Data is stored in ~/Library/Application Support/SOCiALS.",
                    "Settings › Privacy › **Clear all data…** signs out of every account and empties their sessions."]),
        ]),
        ("Updates and help", [
            ("ul", ["SOCiALS checks for a new version once a day and verifies its signature before installing it, never while something is in progress.",
                    "Settings › General › Updates: “Install automatically” and “Check now”.",
                    "A page stops responding: ⌘R. A sleeping service reloads on click, without losing its session.",
                    "No notifications: check Settings › Alerts, Do Not Disturb (the moon) and macOS notification settings.",
                    "A sign-in fails: choose **Clear data…** in this account's menu, then sign in again.",
                    "SOCiALS › About SOCiALS: the version, the license and an optional link to support the project."]),
        ]),
    ])

# ---------------------------------------------------------------- mise en page
CSS = """
@page { size: A4; margin: 16mm 17mm 18mm; }
:root { --accent: #4a38d4; --text: #1d1d1f; --text2: #515154; --text3: #86868b; --sep: #d2d2d7; --fill: #f5f5f7; }
* { box-sizing: border-box; }
body { margin: 0; font-family: -apple-system, "SF Pro Text", "Helvetica Neue", sans-serif; color: var(--text); font-size: 10.5pt; line-height: 1.5; }
.i { color: var(--accent); }
b { font-weight: 600; }
.cover { height: 255mm; display: flex; flex-direction: column; justify-content: center; page-break-after: always; }
.cover img { width: 34mm; height: 34mm; margin-bottom: 10mm; }
.cover h1 { font-size: 40pt; letter-spacing: -.02em; line-height: 1.05; margin: 0; font-weight: 700; }
.cover h2 { font-size: 22pt; font-weight: 500; margin: 3mm 0 7mm; color: var(--text2); letter-spacing: -.01em; }
.cover p { font-size: 13pt; color: var(--text2); max-width: 130mm; margin: 0; }
.cover .v { margin-top: 14mm; font-size: 10pt; color: var(--text3); }
.toc { page-break-after: always; }
.toc h2 { font-size: 22pt; letter-spacing: -.01em; margin: 0 0 8mm; }
.toc ol { list-style: none; padding: 0; margin: 0; counter-reset: s; }
.toc li { counter-increment: s; display: flex; gap: 4mm; padding: 2.6mm 0; border-bottom: .5px solid var(--sep); font-size: 12pt; }
.toc li::before { content: counter(s, decimal-leading-zero); color: var(--accent); font-weight: 600; width: 9mm; }
section { page-break-before: always; }
section h2 { font-size: 22pt; letter-spacing: -.015em; line-height: 1.15; margin: 0 0 5mm; display: flex; align-items: baseline; gap: 3.5mm; }
section h2 span { font-size: 12pt; color: var(--accent); font-weight: 600; }
p { margin: 0 0 3.5mm; }
ul { margin: 0 0 4mm; padding-left: 5mm; }
li { margin: 0 0 1.8mm; }
li::marker { color: var(--accent); }
figure { margin: 2mm 0 6mm; break-inside: avoid; }
figure img { width: auto; max-width: 100%; max-height: 98mm; margin: 0 auto; border-radius: 2.2mm; border: .5px solid var(--sep); box-shadow: 0 1mm 4mm rgba(0,0,0,.10); display: block; }
figure.half img { max-height: 66mm; }
figure.small img { max-height: 70mm; }
.pair figure img { max-height: 70mm; }
figcaption { font-size: 9pt; color: var(--text3); margin-top: 2mm; text-align: center; }
.pair { display: grid; grid-template-columns: 1fr 1fr; gap: 6mm; break-inside: avoid; margin: 2mm 0 6mm; }
.pair figure { margin: 0; display: flex; flex-direction: column; justify-content: flex-end; }
.tip { background: var(--fill); border-radius: 2.5mm; padding: 3.5mm 4.5mm; color: var(--text2); font-size: 9.8pt; break-inside: avoid; margin: 0 0 4mm; }
table { width: 100%; border-collapse: collapse; margin: 0 0 5mm; }
td { padding: 2.4mm 0; border-bottom: .5px solid var(--sep); vertical-align: top; }
td.k { width: 42mm; font-weight: 600; white-space: nowrap; }
td.k kbd { font: inherit; background: var(--fill); border: .5px solid var(--sep); border-radius: 1.4mm; padding: .5mm 2mm; }
"""

def fmt(t):
    t = html.escape(t)
    t = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", t)
    return t.replace("SOCiALS", 'SOC<span class="i">i</span>ALS')

def shot(lang, name):
    return (GUIDE / "captures" / lang / f"{name}.png").as_uri()

def figure(lang, name, cap, cls=""):
    return f'<figure class="{cls}"><img src="{shot(lang, name)}"><figcaption>{fmt(cap)}</figcaption></figure>'

def build(d):
    L = d["lang"]
    out = [f'<!doctype html><html lang="{L}"><head><meta charset="utf-8"><title>SOCiALS, {html.escape(d["title"])}</title><style>{CSS}</style></head><body>',
           f'<div class="cover"><img src="{ICON}"><h1>{fmt("SOCiALS")}</h1><h2>{fmt(d["title"])}</h2><p>{fmt(d["sub"])}</p><div class="v">{fmt(d["version"])}</div></div>',
           f'<div class="toc"><h2>{fmt(d["toc"])}</h2><ol>' + "".join(f"<li>{fmt(t)}</li>" for t, _ in d["sections"]) + "</ol></div>"]
    for n, (title, blocks) in enumerate(d["sections"], 1):
        out.append(f'<section><h2><span>{n:02d}</span>{fmt(title)}</h2>')
        for b in blocks:
            k = b[0]
            if k == "p": out.append(f"<p>{fmt(b[1])}</p>")
            elif k == "tip": out.append(f'<div class="tip">{fmt(b[1])}</div>')
            elif k == "ul": out.append("<ul>" + "".join(f"<li>{fmt(x)}</li>" for x in b[1]) + "</ul>")
            elif k == "fig": out.append(figure(L, b[1], b[2], "half" if b[1] in ("11_coup_doeil", "13_verrou", "14_rideau") else ("small" if b[1] in ("04_aller_a", "03_plus_tard") else "")))
            elif k == "figs": out.append('<div class="pair">' + "".join(figure(L, a, c) for a, c in b[1]) + "</div>")
            elif k == "keys":
                out.append("<table>" + "".join(f'<tr><td class="k"><kbd>{html.escape(a)}</kbd></td><td>{fmt(c)}</td></tr>' for a, c in b[1]) + "</table>")
        out.append("</section>")
    out.append("</body></html>")
    return "\n".join(out)

if __name__ == "__main__":
    with sync_playwright() as pw:
        br = pw.chromium.launch()
        pg = br.new_page()
        for d in (FR, EN):
            src = HERE / f"guide_{d['lang']}.html"
            src.write_text(build(d))
            pg.goto(src.as_uri()); pg.wait_for_load_state("networkidle")
            foot = (f'<div style="width:100%;font-size:8px;color:#86868b;padding:0 17mm;display:flex;justify-content:space-between;'
                    f'font-family:-apple-system,sans-serif;"><span>SOCiALS · {html.escape(d["title"])}</span>'
                    f'<span>{d["page"]} <span class="pageNumber"></span> / <span class="totalPages"></span></span></div>')
            pg.pdf(path=str(GUIDE / d["file"]), format="A4", print_background=True, display_header_footer=True,
                   header_template="<span></span>", footer_template=foot,
                   margin={"top": "16mm", "bottom": "18mm", "left": "17mm", "right": "17mm"})
            print("ok", d["file"])
        br.close()
