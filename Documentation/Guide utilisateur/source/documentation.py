"""SOCiALS : guide d'utilisation (FR | EN) au modèle des PDF de mSLICE. Captures sombres : captures.sh ; illustrations : ../art."""
from lib import *

VERSION = "2.1"


def cap(name, lang): return f"../captures/{lang}/{name}.png"


def shot(name, c, width=None):
    return fig((img(cap(name, "fr")), img(cap(name, "en"))), c, shot=True, width=width)


def sideby(name, fr, en, w="62mm"):
    def g(l, t): return f'<div style="display:flex;gap:6mm;align-items:flex-start"><div class="shot" style="width:{w};flex:none"><img src="{cap(name, l)}"></div><div style="flex:1">{t}</div></div>'
    return bi2(g("fr", fr), g("en", en))


def h4s(items, i): return "".join(f"<h4{' style=margin-top:0' if n == 0 else ''}>{a[i]}</h4><p>{b[i]}</p>" for n, (a, b) in enumerate(items))


d = Doc("documentation", "Documentation", ("Guide de l'utilisateur", "User guide"), "../art/cover.jpg", version=VERSION, date=("1er décembre 2026", "December 1, 2026"))
d.cover(("Toutes vos messageries et vos réseaux sociaux dans une seule fenêtre, une session séparée par compte.",
         "All your messaging apps and social networks in one window, with a separate session for each account."))
TOC = [("1", ("Prise en main", "Getting started")), ("2", ("Les gens d'abord", "People first")), ("3", ("Sans fil d'actualité", "No feed")), ("4", ("Le calme", "Calm")),
       ("5", ("Coup d'œil", "Glance")), ("6", ("Verrou et rideau", "Lock and curtain")), ("7", ("Côte à côte", "Side by Side")), ("8", ("Réglages et raccourcis", "Settings and shortcuts")),
       ("9", ("Aide, données et soutien", "Help, data and support"))]
PAGES = {"1": 3, "2": 9, "3": 12, "4": 16, "5": 20, "6": 22, "7": 25, "8": 29, "9": 33}
d.toc([(n, t, str(PAGES[n])) for n, t in TOC])
started = {}


def begin(n): started[n] = d.n + 1


# 1 ------------------------------------------------------------------------------------------------------------------
begin("1")
d.opener("1", ("Prise en main", "Getting started"),
         ("SOCiALS réunit WhatsApp, Messenger, Telegram, Instagram, Slack, Gmail et bien d'autres. Chaque compte ouvre la page officielle du service dans sa propre session.",
          "SOCiALS brings WhatsApp, Messenger, Telegram, Instagram, Slack, Gmail and many more together. Each account opens the service's official page in its own session."),
         "../art/start.jpg", ("Démarrer", "Start"))
d.add(title(("Installation", "Installation"), ("Quatre gestes", "Four steps")) +
      cards([("1 · Télécharger", "Prenez <code>SOCiALS.zip</code> de la dernière version sur GitHub (page « Releases »).", "1 · Download", "Take <code>SOCiALS.zip</code> from the latest release on GitHub (“Releases” page)."),
             ("2 · Installer", "Décompressez, puis glissez <b>SOCiALS.app</b> dans Applications.", "2 · Install", "Unzip, then drag <b>SOCiALS.app</b> into Applications."),
             ("3 · Choisir", "Cliquez sur un service proposé, ou sur <b>Choisir les services…</b>", "3 · Choose", "Click a suggested service, or <b>Choose services…</b>"),
             ("4 · Se connecter", "Connectez-vous comme dans Safari. La session reste sur ce Mac.", "4 · Sign in", "Sign in as you would in Safari. The session stays on this Mac.")]) +
      table((["Il vous faut", "Détail"], ["You need", "Detail"]),
            [(["Un Mac", "Apple Silicon ou Intel, macOS 14 ou plus récent"], ["A Mac", "Apple silicon or Intel, macOS 14 or later"]),
             (["Aucun compte SOCiALS", "Aucun serveur intermédiaire ne voit vos messages"], ["No SOCiALS account", "No intermediate server sees your messages"]),
             (["Mises à jour", "Recherchées chaque jour, signées et notarisées par Apple"], ["Updates", "Checked every day, signed and notarized by Apple"]),
             (["Visite guidée", "Huit étapes, proposées après le premier compte ; Aide ▸ Visite guidée la relance"], ["Guided tour", "Eight steps, offered after the first account; Help ▸ Guided Tour starts it again"])]),
      ("Démarrer", "Start"))
d.add(title(("Premier lancement", "First launch"), ("Premiers pas", "First steps")) +
      shot("05_premiers_pas", ("Les services les plus courants se choisissent en un clic.", "The most common services are one click away.")) +
      text("SOCiALS vit dans la barre de menus ; il peut aussi s'afficher dans le Dock (Réglages ▸ Général). Vous pouvez ajouter un service à tout moment avec <kbd>⌘N</kbd>.",
           "SOCiALS lives in the menu bar; it can also appear in the Dock (Settings ▸ General). You can add a service at any time with <kbd>⌘N</kbd>.", tags=True),
      ("Démarrer", "Start"))
d.add(title(("Comptes", "Accounts"), ("Ajouter vos services", "Adding your services")) +
      shot("06_ajout", ("L'ajout d'un service (⌘N).", "Adding a service (⌘N).")) +
      text(["Ajoutez plusieurs comptes d'un même service, par exemple Instagram « Perso » et « Pro » : un libellé les distingue. Identifiants et cookies ne passent jamais de l'un à l'autre.",
            "La catégorie <b>Applis du Mac</b> ajoute une application installée : SOCiALS la lance ou la met au premier plan."],
           ["Add several accounts of the same service, such as Instagram “Personal” and “Work”: a label tells them apart. Sign-ins and cookies never move from one to the other.",
            "The <b>Mac apps</b> category adds an installed application: SOCiALS launches it or brings it to the front."], tags=True) +
      note(("Pour retirer un compte, ouvrez son menu dans la barre latérale ou Réglages ▸ Services.", "To remove an account, open its menu in the sidebar or go to Settings ▸ Services.")),
      ("Démarrer", "Start"))
zones = [("<b>Bandeau de titre</b>, glissez-le pour déplacer la fenêtre", "<b>Title band</b>, drag it to move the window"),
         ("<b>Bouton de barre latérale</b> (⌥⌘S)", "<b>Sidebar button</b> (⌥⌘S)"),
         ("<b>Précédent, suivant, recharger</b>", "<b>Back, forward, reload</b>"),
         ("<b>Service ou personne</b> affichés", "<b>Service or person</b> on screen"),
         ("<b>Une page ou côte à côte</b>, puis Ne pas déranger", "<b>One page or Side by Side</b>, then Do Not Disturb"),
         ("<b>Aller à…</b> (⌘K)", "<b>Go to…</b> (⌘K)"),
         ("<b>Personnes | Services</b> et la liste", "<b>People | Services</b> and the list"),
         ("<b>Fil aujourd'hui</b>, le temps utilisé", "<b>Feed today</b>, time used"),
         ("<b>Ajouter un service</b> et réglages", "<b>Add a service</b> and settings")]
marks = [(20.5, 3.6), (27.5, 3.6), (34, 3.6), (50, 3.6), (79.5, 3.6), (93, 3.6), (15, 17.8), (21, 83), (22, 94.6)]
d.add(title(("Fenêtre", "Window"), ("Une fenêtre, neuf zones", "One window, nine zones")) +
      f'<div style="display:grid;grid-template-columns:170mm 1fr;gap:8mm"><div>{marked(cap("01_services", "fr"), marks)}<figcaption style="margin-top:6px">La vue Services en thème sombre (interface française). / The Services view, dark theme (French interface).</figcaption></div>'
      f'<ol class="legend">' + "".join(f'<li>{a}<br><span style="color:#5f594d">{b}</span></li>' for a, b in zones) + "</ol></div>",
      ("Fenêtre", "Window"))
d.add(title(("Naviguer", "Getting around"), ("Aller à une personne", "Going to a person")) +
      shot("04_aller_a", ("Aller à… : quelques lettres, puis Entrée.", "Go to…: a few letters, then Return.")) +
      table((["Touches", "Effet"], ["Keys", "Effect"]),
            [(["<kbd>⌘K</kbd>", "Chercher une personne ou un service"], ["<kbd>⌘K</kbd>", "Search for a person or a service"]),
             (["<kbd>⌘1</kbd> … <kbd>⌘9</kbd>", "Ouvrir l'un des neuf premiers comptes"], ["<kbd>⌘1</kbd> … <kbd>⌘9</kbd>", "Open one of the first nine accounts"]),
             (["<kbd>⌃⇥</kbd> <kbd>⌃⇧⇥</kbd>", "Compte suivant, précédent"], ["<kbd>⌃⇥</kbd> <kbd>⌃⇧⇥</kbd>", "Next, previous account"])]),
      ("Fenêtre", "Window"))

# 2 ------------------------------------------------------------------------------------------------------------------
begin("2")
d.opener("2", ("Les gens d'abord", "People first"),
         ("La vue Personnes se construit avec les notifications de vos services. Chaque personne n'y apparaît qu'une fois, même si elle vous écrit sur plusieurs services.",
          "The People view is built from your services' notifications. Each person appears once, even when they write to you on several services."),
         "../art/people.jpg", ("Personnes", "People"), right=True)
d.add(title(("Personnes", "People"), ("Qui vous attend", "Who is waiting")) +
      shot("02_personnes", ("Vous attendent, Plus tard, Récemment.", "Waiting for you, Later, Recent.")) +
      bullets([("<b>Vous attendent</b> : un clic ouvre la conversation dans le bon service, au bon endroit.", "<b>Waiting for you</b>: a click opens the conversation in the right service, at the right place."),
               ("Deux noms se ressemblent : « La même personne ? » Un clic les réunit.", "Two names look alike: “Same person?” One click merges them."),
               ("Noms, images et aperçus restent sur ce Mac.", "Names, pictures and previews stay on this Mac.")]),
      ("Personnes", "People"))
d.add(title(("Ranger", "Sorting"), ("Plus tard, ou fait", "Later, or done")) +
      shot("03_plus_tard", ("Plus tard : la personne revient à l'heure dite.", "Later: the person comes back at the chosen time.")) +
      bullets([("<b>Plus tard</b> : dans une heure, ce soir, demain matin, lundi matin ou à une date. La personne revient en tête, avec un rappel.", "<b>Later</b>: in an hour, this evening, tomorrow morning, Monday morning or on a date. The person comes back to the top, with a reminder."),
               ("<b>Fait</b> range la personne dans « Récemment ». <kbd>⌘Z</kbd> annule.", "<b>Done</b> moves the person to “Recent”. <kbd>⌘Z</kbd> undoes it."),
               ("Réglages ▸ Personnes : quand quitter la liste, combien de jours garder, quels services suivre.", "Settings ▸ People: when to leave the list, how many days to keep, which services to follow.")]),
      ("Personnes", "People"))

# 3 ------------------------------------------------------------------------------------------------------------------
begin("3")
d.opener("3", ("Sans fil d'actualité", "No feed"),
         ("Les réseaux sociaux s'ouvrent sur vos messages. Le fil reste fermé, sauf si vous l'ouvrez pour un temps choisi.",
          "Social networks open on your messages. The feed stays closed unless you open it for a set time."),
         "../art/feed.jpg", ("Équilibre", "Balance"))
d.add(title(("Fil minuté", "Timed feed"), ("Ouvrir le fil dix minutes", "Ten minutes of feed")) +
      shot("07_fil_choix", ("Le choix de la durée.", "Choosing a duration.")) +
      steps([("Cliquez sur <b>Fil</b> dans le bandeau.", "Click <b>Feed</b> in the title band."),
             ("Choisissez 5, 10, 15 ou 30 minutes.", "Choose 5, 10, 15 or 30 minutes.")]),
      ("Équilibre", "Balance"))
d.add(title(("Fil minuté", "Timed feed"), ("La dernière minute", "The last minute")) +
      shot("08_fil_minute", ("Le temps restant s'affiche dans le bandeau.", "The time left shows in the title band.")) +
      text("Une bulle prévient à une minute de la fin. Le temps écoulé, un voile recouvre la page : revenez aux messages ou prolongez.",
           "A bubble warns you one minute before the end. When time is up, a veil covers the page: go back to your messages or extend.", tags=True),
      ("Équilibre", "Balance"))
d.add(title(("Régler", "Adjusting"), ("Un mode par réseau", "One mode per network")) +
      sideby("23_reglages_3",
             h4s([(("Minuté", "Timed"), ("Les messages d'abord, le fil à la demande.", "Messages first, the feed on demand.")), (("Fermé", "Off"), ("Jamais de fil.", "Never a feed.")), (("Libre", "Unlimited"), ("Le site tel quel.", "The site as it is.")),
                  (("Limite et jours sans fil", "Limit and no-feed days"), ("Une limite par jour, tous réseaux confondus, et des jours sans fil.", "A daily limit across all networks, and days without a feed."))], 0),
             h4s([(("Minuté", "Timed"), ("Les messages d'abord, le fil à la demande.", "Messages first, the feed on demand.")), (("Fermé", "Off"), ("Jamais de fil.", "Never a feed.")), (("Libre", "Unlimited"), ("Le site tel quel.", "The site as it is.")),
                  (("Limite et jours sans fil", "Limit and no-feed days"), ("Une limite par jour, tous réseaux confondus, et des jours sans fil.", "A daily limit across all networks, and days without a feed."))], 1), "66mm") +
      note(("« Fil aujourd'hui » et la semaine comptent seulement le temps passé fil à l'écran. Ces chiffres restent sur ce Mac.", "“Feed today” and the week only count the time the feed is on screen. These figures stay on this Mac.")),
      ("Équilibre", "Balance"))

# 4 ------------------------------------------------------------------------------------------------------------------
begin("4")
d.opener("4", ("Le calme", "Calm"),
         ("Soyez prévenu tout de suite, ou par moments : les messages attendent alors un résumé aux heures que vous fixez.",
          "Be notified right away, or at set times: messages then wait for a summary at the hours you pick."),
         "../art/calm.jpg", ("Le calme", "Calm"), right=True)
d.add(title(("Par moments", "At set times"), ("La journée", "The day")) +
      shot("09_calme_avant", ("La frise de la journée et le prochain résumé.", "The day's timeline and the next summary.")) +
      text("Entre deux résumés, rien ne vous interrompt, sauf vos proches. La frise montre ce qui attend et l'heure de la prochaine livraison ; <b>Voir maintenant</b> l'ouvre tout de suite.",
           "Between two summaries nothing interrupts you, except your close contacts. The timeline shows what is waiting and when it will arrive; <b>See now</b> opens it right away.", tags=True),
      ("Le calme", "Calm"))
d.add(title(("Par moments", "At set times"), ("Le résumé de 13 h", "The 1 PM summary")) +
      shot("10_calme_resume", ("Le résumé livré.", "The summary, delivered.")) +
      text(["Chaque personne du résumé garde ses boutons <b>Plus tard</b> et <b>Fait</b>. <b>Tout ranger</b> vide le résumé.",
            "Les résumés sont rédigés sur ce Mac par Apple Intelligence, sans connexion."],
           ["Each person in the summary keeps the <b>Later</b> and <b>Done</b> buttons. <b>Clear all</b> empties the summary.",
            "Summaries are written on this Mac by Apple Intelligence, offline."], tags=True),
      ("Le calme", "Calm"))
CALM = [(("Proches", "Close contacts"), ("« Toujours me prévenir » : ils passent tout de suite, même pendant une concentration.", "“Always notify me”: they get through right away, even during a Focus.")),
        (("Exceptions", "Exceptions"), ("Un service peut rester silencieux : jamais de bannière, la personne attend dans la liste.", "A service can stay silent: never a banner, the person waits in the list.")),
        (("En sourdine", "Muted"), ("Une personne ou un groupe ne vous dérange plus.", "A person or a group no longer disturbs you.")),
        (("Concentration du Mac", "The Mac's Focus"), ("Pendant une concentration, tout attend le résumé, sauf vos proches.", "During a Focus, everything waits for the summary, except your close contacts."))]
d.add(title(("Régler", "Adjusting"), ("Qui passe toujours", "Who always gets through")) + sideby("22_reglages_2", h4s(CALM, 0), h4s(CALM, 1), "66mm"), ("Le calme", "Calm"))

# 5 ------------------------------------------------------------------------------------------------------------------
begin("5")
d.opener("5", ("Coup d'œil", "Glance"),
         ("L'icône de la barre de menus montre les visages de ceux qui vous attendent. Un clic, ou ⌥⌘Espace depuis n'importe quelle application : vous répondez sans quitter ce que vous faites.",
          "The menu bar icon shows the faces of the people waiting for you. One click, or ⌥⌘Space from any app: you reply without leaving what you are doing."),
         "../art/glance.jpg", ("Coup d'œil", "Glance"))
d.add(title(("Répondre", "Replying"), ("La liste, puis la page", "The list, then the page")) +
      shot("11_coup_doeil", ("La liste à gauche, la page officielle du service à droite.", "The list on the left, the service's official page on the right."), "96mm") +
      bullets([("<b>Plus tard</b> et <b>Fait</b> rangent la personne ; la suivante s'affiche.", "<b>Later</b> and <b>Done</b> set the person aside; the next one appears."),
               ("Un site trop large réduit la liste en une colonne de visages.", "A site that is too wide shrinks the list to a column of faces."),
               ("Échap ferme ; <b>Ouvrir SOCiALS</b> ouvre la fenêtre sur la même conversation.", "Esc closes; <b>Open SOCiALS</b> opens the window on the same conversation."),
               ("Réglages ▸ Général : l'icône et le raccourci.", "Settings ▸ General: the icon and the shortcut.")]),
      ("Coup d'œil", "Glance"))

# 6 ------------------------------------------------------------------------------------------------------------------
begin("6")
d.opener("6", ("Verrou et rideau", "Lock and curtain"),
         ("Le verrou protège un compte par Touch ID. Le rideau voile d'un coup toutes les conversations.",
          "The lock protects an account with Touch ID. The curtain veils every conversation at once."),
         "../art/lock.jpg", ("Vie privée", "Privacy"), right=True)
d.add(title(("Verrou", "Lock"), ("Un compte sous Touch ID", "An account behind Touch ID")) +
      shot("13_verrou", ("Un compte fermé cache sa page, ses textes et ses images, même dans la liste et les notifications.", "A locked account hides its page, texts and pictures, even in the list and in notifications.")) +
      bullets([("Il se referme après 5 minutes d'inactivité (réglable), à la veille et au verrouillage du Mac. <kbd>⌥⌘L</kbd> referme tout.", "It locks again after 5 minutes of inactivity (adjustable), when the Mac sleeps and when it locks. <kbd>⌥⌘L</kbd> locks everything."),
               ("<b>Masquer aussi les noms</b> cache les expéditeurs.", "<b>Hide names too</b> hides the senders."),
               ("Touch ID, Apple Watch ou le mot de passe du Mac. Retirer une protection demande Touch ID.", "Touch ID, Apple Watch or your Mac password. Removing a lock requires Touch ID.")]),
      ("Vie privée", "Privacy"))
d.add(title(("Rideau", "Curtain"), ("Tirer le rideau", "Drawing the curtain")) +
      shot("14_rideau", ("La page est figée et floutée, aucune bannière ne s'affiche.", "The page is frozen and blurred, no banner appears.")) +
      text("<kbd>⌥⌘R</kbd>, depuis n'importe quelle application : pour un partage d'écran ou quelqu'un derrière vous. Le rideau peut se tirer tout seul quand un écran est branché ou recopié (vidéoprojecteur, AirPlay).",
           "<kbd>⌥⌘R</kbd>, from any app: for a screen share or someone behind you. The curtain can draw itself when a display is connected or mirrored (projector, AirPlay).") +
      note(("Un partage d'écran dans une visioconférence n'est pas détectable : tirez le rideau vous-même.", "Screen sharing in a video call cannot be detected: draw the curtain yourself.")),
      ("Vie privée", "Privacy"))

# 7 ------------------------------------------------------------------------------------------------------------------
begin("7")
d.opener("7", ("Côte à côte", "Side by Side"),
         ("Plusieurs services ouverts en même temps, en colonnes au format téléphone. La barre latérale se réduit en rail pour garder les personnes sous les yeux.",
          "Several services open at once, in phone-sized columns. The sidebar shrinks to a rail to keep people in sight."),
         "../art/columns.jpg", ("Colonnes", "Columns"))
d.add(title(("Colonnes", "Columns"), ("Jusqu'à quatre colonnes", "Up to four columns")) +
      shot("15_cote_a_cote", ("La colonne de Messenger montre la personne ouverte depuis le rail.", "The Messenger column shows the person opened from the rail.")) +
      bullets([("Pour entrer : <kbd>⌥⌘C</kbd>, le bouton du bandeau, ou glissez un service sur la page.", "To start: <kbd>⌥⌘C</kbd>, the button in the title band, or drag a service onto the page."),
               ("« + » ajoute un service ; glissez un en-tête pour déplacer sa colonne.", "“+” adds a service; drag a header to move its column."),
               ("<kbd>⌘R</kbd>, <kbd>⌘[</kbd>, <kbd>⌘]</kbd> et le zoom agissent sur la dernière colonne cliquée.", "<kbd>⌘R</kbd>, <kbd>⌘[</kbd>, <kbd>⌘]</kbd> and zoom act on the last column you clicked.")]),
      ("Colonnes", "Columns"))
d.add(title(("Colonnes", "Columns"), ("De passage", "Just passing")) +
      shot("16_passage", ("La colonne de passage, posée à droite.", "The temporary column, on the right.")) +
      text("Une personne dont le service n'a pas de colonne s'ouvre dans une <b>colonne de passage</b>, à droite. <b>Garder</b> en fait une vraie colonne ; Fait, la croix ou Échap la referment.",
           "A person whose service has no column opens in a <b>temporary column</b> on the right. <b>Keep</b> turns it into a real column; Done, the cross or Esc close it.", tags=True),
      ("Colonnes", "Columns"))
d.add(title(("Colonnes", "Columns"), ("Fenêtre étroite et dispositions", "Narrow window and layouts")) +
      shot("17_etroite", ("Dans une fenêtre étroite, les colonnes défilent à l'horizontale.", "In a narrow window, the columns scroll sideways.")) +
      text("Les <b>dispositions</b> retiennent les colonnes, leur ordre et leurs comptes : passez de l'une à l'autre depuis la capsule du bandeau.",
           "<b>Layouts</b> remember the columns, their order and their accounts: switch between them from the capsule in the title band.", tags=True),
      ("Colonnes", "Columns"))

# 8 ------------------------------------------------------------------------------------------------------------------
begin("8")
d.add(title(("Réglages", "Settings"), ("Huit onglets", "Eight tabs")) +
      table((["Onglet", "Contenu"], ["Tab", "Content"]),
            [(["Général", "Présence, icône, coup d'œil, ouverture de session, vue de départ, barre latérale, langue, mises à jour"], ["General", "Presence, icon, glance, open at login, start view, sidebar, language, updates"]),
             (["Personnes", "La liste, les services suivis, la confidentialité"], ["People", "The list, followed services, privacy"]),
             (["Le calme", "Tout de suite ou par moments, proches, exceptions, concentration, résumés"], ["Calm", "Right away or at set times, close contacts, exceptions, Focus, summaries"]),
             (["Équilibre", "Le mode de chaque réseau, le fil minuté, la semaine"], ["Balance", "Each network's mode, the timed feed, the week"]),
             (["Services", "Côte à côte, dispositions, comptes et notifications"], ["Services", "Side by Side, layouts, accounts and notifications"]),
             (["Alertes", "Notifications du système, son, texte des messages, Ne pas déranger"], ["Alerts", "System notifications, sound, message text, Do Not Disturb"]),
             (["Performances", "Mise en veille des services, mémoire de chacun"], ["Performance", "Putting services to sleep, memory of each one"]),
             (["Vie privée", "Verrou, rideau, caméra et micro, effacement des données"], ["Privacy", "Lock, curtain, camera and microphone, erasing data"])]),
      ("Réglages", "Settings"))
GEN = [(("Présence", "Presence"), ("Barre de menus, Dock ou les deux.", "Menu bar, Dock or both.")),
       (("Icône et coup d'œil", "Icon and glance"), ("Visages ou nombre, et le raccourci.", "Faces or number, and the shortcut.")),
       (("Affichage", "Display"), ("Vue de départ ; barre latérale complète ou icônes seules.", "Start view; full sidebar or icons only.")),
       (("Langue", "Language"), ("Celle du Mac, ou français, anglais, espagnol, italien.", "The Mac's, or French, English, Spanish, Italian.")),
       (("Mises à jour", "Updates"), ("Installation automatique, recherche à la demande.", "Automatic installation, check on demand."))]
d.add(title(("Réglages", "Settings"), ("Général", "General")) + sideby("20_reglages_0", h4s(GEN, 0), h4s(GEN, 1), "78mm"), ("Réglages", "Settings"))
SVC = [(("Côte à côte", "Side by Side"), ("Nombre de colonnes, personne sans colonne, rail.", "Number of columns, person without a column, rail.")),
       (("Dispositions", "Layouts"), ("Enregistrer la disposition actuelle, passer de l'une à l'autre.", "Save the current layout, switch between them.")),
       (("Comptes", "Accounts"), ("Notifications de chaque compte, suppression.", "Each account's notifications, removal."))]
d.add(title(("Réglages", "Settings"), ("Services", "Services")) + sideby("24_reglages_4", h4s(SVC, 0), h4s(SVC, 1), "78mm"), ("Réglages", "Settings"))
K = [("⌘K", "Aller à…", "Go to…"), ("⌘1 … ⌘9", "Ouvrir le compte 1 à 9", "Open account 1 to 9"), ("⌘N", "Ajouter un service", "Add a service"), ("⌘R", "Recharger", "Reload"), ("⌘[ · ⌘]", "Page précédente, suivante", "Back, forward"),
     ("⌘+ · ⌘− · ⌘0", "Zoom avant, arrière, taille réelle", "Zoom in, out, actual size"), ("⌥⌘S", "Masquer ou afficher la barre latérale", "Hide or show the sidebar"), ("⌥⌘C", "Côte à côte", "Side by Side"),
     ("⌥⌘Espace", "Coup d'œil, partout", "Glance, everywhere"), ("⌥⌘R", "Rideau, partout", "Curtain, everywhere"), ("⌥⌘L", "Verrouiller les comptes protégés", "Lock protected accounts"), ("⌥⌘D", "Ne pas déranger", "Do Not Disturb"),
     ("⌘Z", "Annuler « Fait »", "Undo “Done”"), ("⌃⌘F", "Plein écran", "Full screen"), ("⌘,", "Réglages", "Settings")]
d.add(title(("Raccourcis", "Shortcuts"), ("Tout au clavier", "All on the keyboard")) +
      table((["Touches", "Action"], ["Keys", "Action"]), [([f"<kbd>{k}</kbd>", a], [f"<kbd>{k.replace('Espace', 'Space')}</kbd>", b]) for k, a, b in K]) +
      note(("Les raccourcis du coup d'œil et du rideau se changent dans Réglages ▸ Général et Vie privée.", "The glance and curtain shortcuts can be changed in Settings ▸ General and Privacy.")),
      ("Raccourcis", "Shortcuts"))

# 9 ------------------------------------------------------------------------------------------------------------------
begin("9")
d.add(title(("Dépannage", "Troubleshooting"), ("Questions fréquentes", "Frequent questions")) +
      table((["Question", "Réponse"], ["Question", "Answer"]),
            [(["Une page ne répond plus.", "<kbd>⌘R</kbd>. Un service en veille se recharge au clic, sans perdre sa session."], ["A page stops responding.", "<kbd>⌘R</kbd>. A sleeping service reloads on click and keeps its session."]),
             (["Pas de notification.", "Vérifiez Réglages ▸ Alertes, Ne pas déranger (la lune) et les réglages de macOS."], ["No notifications.", "Check Settings ▸ Alerts, Do Not Disturb (the moon) and macOS settings."]),
             (["Une connexion échoue.", "<b>Effacer les données…</b> dans le menu du compte, puis reconnectez-vous."], ["A sign-in fails.", "<b>Clear data…</b> in the account's menu, then sign in again."]),
             (["Une mise à jour ?", "Réglages ▸ Général ▸ « Rechercher ». Une mise à jour ne s'installe jamais pendant un traitement."], ["An update?", "Settings ▸ General ▸ “Check now”. An update never installs while something is in progress."])]) +
      h3(("Vie privée et données", "Privacy and data")) +
      bullets([("Chaque compte a sa session : rien n'est partagé, même entre deux comptes d'un même service.", "Each account has its own session: nothing is shared, even between two accounts of the same service."),
               ("Personnes, résumés et temps de fil restent dans <code>~/Library/Application Support/SOCiALS</code>.", "People, summaries and feed time stay in <code>~/Library/Application Support/SOCiALS</code>."),
               ("Réglages ▸ Vie privée ▸ <b>Effacer toutes les données…</b> déconnecte tout.", "Settings ▸ Privacy ▸ <b>Clear all data…</b> signs out of everything.")]),
      ("Aide", "Help"))
d.add(title(("Licence et soutien", "Licence and support"), ("Libre et gratuit", "Free and open")) +
      text(["SOCiALS est publié sous <b>licence MIT</b> et fait partie du <b>DESKTOP MAC TOOLKIT</b>. Le code est sur <b>github.com/starbudweiser/SOCiALS</b>. L'appli est fournie en l'état, sans garantie ; elle est inspirée de Franz, sans lien avec ses auteurs."],
           ["SOCiALS is published under the <b>MIT licence</b> and is part of the <b>DESKTOP MAC TOOLKIT</b>. The code is at <b>github.com/starbudweiser/SOCiALS</b>. The app is provided as is, without warranty; it is inspired by Franz, with no connection to its authors."], lead=True, tags=True) +
      note(("<b>♥ Soutenir le projet</b> : facultatif, aucune fonction bloquée. Le lien est en bas de la fenêtre « À propos » : github.com/sponsors/starbudweiser.", "<b>♥ Support the project</b>: optional, no feature locked. The link is at the bottom of the “About” window: github.com/sponsors/starbudweiser.")) +
      stats([("8", ("onglets de réglages", "settings tabs")), ("4", ("langues", "languages")), ("0", ("serveur intermédiaire", "intermediate servers")), (VERSION, ("version décrite ici", "version described here"))]),
      ("Licence", "Licence"))

if __name__ == "__main__":
    bad = {n: (PAGES[n], p) for n, p in started.items() if PAGES[n] != p}
    if bad: print("sommaire à corriger :", bad)
    print(d.to_pdf(os.path.join(HERE, "..")), d.n, "pages")
