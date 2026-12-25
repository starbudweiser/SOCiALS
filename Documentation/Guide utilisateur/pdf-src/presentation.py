"""SOCiALS, document « Présentation » (FR | EN). Captures sombres : ../source/captures.sh ; illustrations : ../art."""
from socle_pdf import *

d = Doc("presentation", ("Présentation", "Overview"), "co-ensemble.jpg")
d.cover(("Vos messageries et vos réseaux sociaux dans une seule fenêtre sur Mac, avec une session séparée par compte.",
         "Your messaging apps and social networks in one Mac window, with a separate session for each account."))
d.toc(art="cover.jpg")

# 1 ------------------------------------------------------------------------------------------------------------------
d.opener("1", ("Pourquoi SOCiALS", "Why SOCiALS"),
         ("Les messages arrivent sur WhatsApp, Instagram, Slack ou Gmail, chacun dans son onglet ou son appli. SOCiALS les réunit et montre qui vous attend.",
          "Messages arrive on WhatsApp, Instagram, Slack or Gmail, each in its own tab or app. SOCiALS brings them together and shows who is waiting for you."),
         "people.jpg", ("Présentation", "Overview"))
d.add(title(("Présentation", "Overview"), ("Ce que fait l'appli", "What the app does")) +
      cards([("Un compte, une session", "Plus de 20 services, n'importe quel site par son adresse et des applications du Mac en raccourci. Les cookies d'un compte ne passent jamais à un autre.",
              "One account, one session", "More than 20 services, any site by its address, and Mac apps as shortcuts. One account's cookies never reach another."),
             ("Les gens d'abord", "La barre latérale liste des personnes : qui vous attend, sur quel service et depuis quand. La liste est construite sur ce Mac à partir des notifications.",
              "People first", "The sidebar lists people: who is waiting, on which service and since when. The list is built on this Mac from notifications."),
             ("Le calme", "Vous êtes prévenu tout de suite ou par moments, à 9 h, 13 h et 18 h par défaut. Les réseaux sociaux s'ouvrent sur les messages, le fil reste à la demande.",
              "Calm", "Get notified right away or at set times, 9 AM, 1 PM and 6 PM by default. Social networks open on your messages, and the feed stays on demand."),
             ("Vie privée", "Un compte peut être verrouillé par Touch ID. Le rideau (⌥⌘R) voile toutes les conversations pendant un partage d'écran.",
              "Privacy", "An account can be locked with Touch ID. The curtain (⌥⌘R) veils every conversation during a screen share.")]),
      ("Présentation", "Overview"))
d.add(title(("Fenêtre", "Window"), ("Qui vous attend", "Who is waiting")) +
      shot("02_personnes", ("La vue Personnes à gauche, la page officielle du service à droite. Les noms et messages sont fictifs.",
                            "The People view on the left, the service's official page on the right. Names and messages are made up.")),
      ("Présentation", "Overview"))

# 2 ------------------------------------------------------------------------------------------------------------------
d.opener("2", ("Comment ça marche", "How it works"),
         ("Ajoutez un service, connectez-vous comme dans Safari, puis répondez depuis la liste des personnes.",
          "Add a service, sign in as you would in Safari, then reply from the list of people."),
         "start.jpg", ("Fonctionnement", "How it works"), right=True)
d.add(title(("Fonctionnement", "How it works"), ("En quatre étapes", "In four steps")) +
      steps([("<b>Ajouter vos services</b> (⌘N). Plusieurs comptes d'un même service sont possibles, avec un libellé pour chacun.",
              "<b>Add your services</b> (⌘N). You can have several accounts of one service, each with its own label."),
             ("<b>Se connecter</b> sur la page officielle du service. La session reste sur ce Mac.",
              "<b>Sign in</b> on the service's official page. The session stays on this Mac."),
             ("<b>Répondre aux personnes</b> qui attendent. Plus tard les fait revenir à l'heure choisie, Fait les range.",
              "<b>Reply to the people</b> waiting for you. Later brings them back at the time you choose, Done puts them away."),
             ("<b>Fermer la fenêtre.</b> L'icône de la barre de menus reste ; ⌥⌘Espace ouvre le coup d'œil pour répondre depuis n'importe quelle appli.",
              "<b>Close the window.</b> The menu bar icon stays; ⌥⌘Space opens the glance panel so you can reply from any app.")]),
      ("Fonctionnement", "How it works"))
d.add(title(("Coup d'œil", "Glance"), ("Répondre sans changer d'appli", "Reply without switching apps")) +
      shot("12_coup_doeil_large", ("Le panneau s'ouvre sur la vraie page du service.", "The panel opens on the service's real page."), "108mm"),
      ("Fonctionnement", "How it works"))
d.add(title(("Côte à côte", "Side by Side"), ("Plusieurs services à la fois", "Several services at once")) +
      shot("15_cote_a_cote", ("De deux à quatre colonnes au format téléphone (⌥⌘C).", "Two to four phone-sized columns (⌥⌘C).")),
      ("Fonctionnement", "How it works"))

# 3 ------------------------------------------------------------------------------------------------------------------
d.opener("3", ("En bref", "At a glance"),
         ("Ce qu'il faut pour l'utiliser, et ce que SOCiALS ne fait pas.",
          "What you need to run it, and what SOCiALS does not do."),
         "calm.jpg", ("En bref", "At a glance"))
d.add(title(("En bref", "At a glance"), ("Fiche technique", "Facts and limits")) +
      table((["Sujet", "Détail"], ["Topic", "Detail"]),
            [(["Version", f"{APP['version']} · licence MIT"], ["Version", f"{APP['version']} · MIT licence"]),
             (["Système", "macOS 14 ou plus · Apple Silicon ou Intel"], ["System", "macOS 14 or later · Apple silicon or Intel"]),
             (["Langues", "français, anglais, espagnol, italien"], ["Languages", "French, English, Spanish, Italian"]),
             (["Résumés rédigés", "Apple Intelligence sur le Mac (macOS 26 ou plus, Apple Silicon) ; sans elle, le résumé cite le début des messages"], ["Written summaries", "Apple Intelligence on the Mac (macOS 26 or later, Apple silicon); without it, the summary quotes the messages"]),
             (["Mises à jour", "automatiques, depuis les publications GitHub"], ["Updates", "automatic, from GitHub releases"])]) +
      h3(("Les limites", "Limits")) +
      bullets([("SOCiALS affiche les pages web des services : un service sans version web, comme Signal, est un simple raccourci vers son appli.",
                "SOCiALS shows the services' web pages: a service with no web version, such as Signal, is only a shortcut to its app."),
               ("Un service en veille ne transmet aucune notification.", "A sleeping service sends no notifications."),
               ("Un partage d'écran en visioconférence n'est pas détecté : tirez le rideau vous-même.", "Screen sharing in a video call is not detected: draw the curtain yourself."),
               ("Aucun compte SOCiALS et aucun serveur entre vous et les services.", "There is no SOCiALS account and no server between you and the services.")]),
      ("En bref", "At a glance"))

d.chapter("4", ("Licence et soutien", "Licence and support"))
d.add(title(("Licence et soutien", "Licence and support"), ("Libre et gratuit", "Free and open source")) +
      identity("SOCiALS fait partie du DESKTOP MAC TOOLKIT.", "SOCiALS is part of the DESKTOP MAC TOOLKIT.") +
      text(["SOCiALS est publié sous <b>licence MIT</b>, en l'état et sans garantie. Le code est sur <b>github.com/starbudweiser/SOCiALS</b>. L'appli est inspirée de Franz, sans lien avec ses auteurs."],
           ["SOCiALS is released under the <b>MIT licence</b>, as is and without warranty. The code is at <b>github.com/starbudweiser/SOCiALS</b>. The app is inspired by Franz, with no connection to its authors."], tags=True) +
      note(("<b>♥ Soutenir le projet</b> : facultatif, aucune fonction bloquée. Lien dans la fenêtre « À propos » : github.com/sponsors/starbudweiser.",
            "<b>♥ Support the project</b>: optional, no feature locked. Link in the “About” window: github.com/sponsors/starbudweiser.")),
      ("Licence", "Licence"))
