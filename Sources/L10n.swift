// SOCiALS — textes de l'interface. Français d'abord, puis anglais, espagnol, italien : une seule table, quatre valeurs
// par clé dans cet ordre, donc les mêmes clés dans chaque langue (vérifié par `SOCiALS --check-l10n`).
import Foundation

enum L {
    static let codes = ["fr", "en", "es", "it"]

    /// Langue choisie dans les réglages, sinon celle du Mac si elle fait partie des quatre, sinon l'anglais.
    static var lang: String {
        if let o = UserDefaults.standard.string(forKey: "lang"), codes.contains(o) { return o }
        return systemLang
    }
    static var systemLang: String {
        let code = String((Locale.preferredLanguages.first ?? "en").prefix(2))
        return codes.contains(code) ? code : "en"
    }
    static var locale: Locale { Locale(identifier: lang) }
    static func name(of code: String) -> String {
        ["fr": "Français", "en": "English", "es": "Español", "it": "Italiano"][code] ?? code
    }

    static func t(_ key: String, _ args: CVarArg...) -> String {
        let i = codes.firstIndex(of: lang) ?? 1
        let s = table[key]?[i] ?? table[key]?[1] ?? key
        return args.isEmpty ? s : String(format: s, locale: locale, arguments: args)
    }

    static func unreadLine(_ n: Int) -> String { n == 0 ? t("unread.0") : n == 1 ? t("unread.1") : t("unread.n", n) }

    /// Écarts à signaler : clé sans exactement quatre valeurs ou valeur vide.
    static func problems() -> [String] {
        table.compactMap { k, v in v.count != 4 || v.contains(where: { $0.isEmpty }) ? k : nil }.sorted()
    }

    static let table: [String: [String]] = [
        // — menus
        "menu.about": ["À propos de SOCiALS", "About SOCiALS", "Acerca de SOCiALS", "Informazioni su SOCiALS"],
        "menu.settings": ["Réglages…", "Settings…", "Ajustes…", "Impostazioni…"],
        "menu.hide": ["Masquer SOCiALS", "Hide SOCiALS", "Ocultar SOCiALS", "Nascondi SOCiALS"],
        "menu.hideothers": ["Masquer les autres", "Hide Others", "Ocultar otros", "Nascondi altre"],
        "menu.showall": ["Tout afficher", "Show All", "Mostrar todo", "Mostra tutto"],
        "menu.quit": ["Quitter SOCiALS", "Quit SOCiALS", "Salir de SOCiALS", "Esci da SOCiALS"],
        "menu.file": ["Fichier", "File", "Archivo", "File"],
        "menu.edit": ["Édition", "Edit", "Edición", "Modifica"],
        "menu.view": ["Présentation", "View", "Visualización", "Vista"],
        "menu.service": ["Service", "Service", "Servicio", "Servizio"],
        "menu.window": ["Fenêtre", "Window", "Ventana", "Finestra"],
        "menu.add": ["Ajouter un service…", "Add a Service…", "Añadir un servicio…", "Aggiungi un servizio…"],
        "menu.close": ["Fermer la fenêtre", "Close Window", "Cerrar ventana", "Chiudi finestra"],
        "edit.undo": ["Annuler", "Undo", "Deshacer", "Annulla"],
        "edit.redo": ["Rétablir", "Redo", "Rehacer", "Ripeti"],
        "edit.cut": ["Couper", "Cut", "Cortar", "Taglia"],
        "edit.copy": ["Copier", "Copy", "Copiar", "Copia"],
        "edit.paste": ["Coller", "Paste", "Pegar", "Incolla"],
        "edit.selectall": ["Tout sélectionner", "Select All", "Seleccionar todo", "Seleziona tutto"],
        "view.sidebar.hide": ["Masquer la barre latérale", "Hide Sidebar", "Ocultar la barra lateral", "Nascondi la barra laterale"],
        "view.sidebar.show": ["Afficher la barre latérale", "Show Sidebar", "Mostrar la barra lateral", "Mostra la barra laterale"],
        "view.zoomin": ["Zoom avant", "Zoom In", "Ampliar", "Ingrandisci"],
        "view.zoomout": ["Zoom arrière", "Zoom Out", "Reducir", "Riduci"],
        "view.zoomreset": ["Taille réelle", "Actual Size", "Tamaño real", "Dimensioni reali"],
        "view.reload": ["Recharger", "Reload", "Recargar", "Ricarica"],
        "view.back": ["Précédent", "Back", "Atrás", "Indietro"],
        "view.forward": ["Suivant", "Forward", "Adelante", "Avanti"],
        "view.fullscreen": ["Passer en plein écran", "Enter Full Screen", "Pantalla completa", "Schermo intero"],
        "svc.goto": ["Aller à un service…", "Go to a Service…", "Ir a un servicio…", "Vai a un servizio…"],
        "svc.next": ["Service suivant", "Next Service", "Servicio siguiente", "Servizio successivo"],
        "svc.prev": ["Service précédent", "Previous Service", "Servicio anterior", "Servizio precedente"],
        "svc.dnd": ["Ne pas déranger", "Do Not Disturb", "No molestar", "Non disturbare"],
        "svc.sleepthis": ["Mettre ce service en veille", "Put This Service to Sleep", "Suspender este servicio", "Sospendi questo servizio"],
        "svc.sleepidle": ["Mettre les services inactifs en veille", "Put Idle Services to Sleep", "Suspender los servicios inactivos", "Sospendi i servizi inattivi"],
        "win.minimize": ["Placer dans le Dock", "Minimize", "Minimizar", "Riduci a icona"],
        "win.zoom": ["Agrandir", "Zoom", "Ampliar", "Zoom"],

        // — catégories et barre latérale
        "cat.messaging": ["Messageries", "Messaging", "Mensajería", "Messaggistica"],
        "cat.social": ["Réseaux", "Networks", "Redes", "Social"],
        "cat.work": ["Travail", "Work", "Trabajo", "Lavoro"],
        "cat.video": ["Vidéo", "Video", "Vídeo", "Video"],
        "cat.other": ["Autres", "Other", "Otros", "Altri"],
        "cat.apps": ["Applis du Mac", "Mac apps", "Apps del Mac", "App del Mac"],
        "side.add": ["Ajouter un service", "Add a service", "Añadir un servicio", "Aggiungi servizio"],
        "side.settings": ["Réglages", "Settings", "Ajustes", "Impostazioni"],
        "side.collapse": ["Masquer la barre latérale", "Hide sidebar", "Ocultar la barra lateral", "Nascondi la barra laterale"],
        "side.expand": ["Afficher la barre latérale", "Show sidebar", "Mostrar la barra lateral", "Mostra la barra laterale"],
        "empty.title": ["Aucun service pour l'instant", "No services yet", "Aún no hay servicios", "Nessun servizio per ora"],
        "empty.text": ["Ajoutez WhatsApp, Instagram, Discord… Chaque compte garde sa propre session, séparée des autres dans SOCiALS.",
                       "Add WhatsApp, Instagram, Discord… Each account keeps its own session, separate from the others in SOCiALS.",
                       "Añada WhatsApp, Instagram, Discord… Cada cuenta conserva su propia sesión, separada de las demás en SOCiALS.",
                       "Aggiungete WhatsApp, Instagram, Discord… Ogni account conserva la propria sessione, separata dalle altre in SOCiALS."],
        "empty.button": ["Ajouter un service", "Add a service", "Añadir un servicio", "Aggiungi servizio"],
        "side.search": ["Rechercher un service", "Search for a service", "Buscar un servicio", "Cerca un servizio"],
        "side.empty": ["Vos services apparaîtront ici.", "Your services will appear here.", "Sus servicios aparecerán aquí.", "I vostri servizi appariranno qui."],
        "welcome.title": ["Bienvenue dans SOCiALS", "Welcome to SOCiALS", "Le damos la bienvenida a SOCiALS", "Benvenuti in SOCiALS"],
        "welcome.text": ["Ajoutez vos messageries et vos réseaux : chaque compte garde sa propre session, séparée des autres dans SOCiALS.",
                         "Add your messaging apps and networks: each account keeps its own session, separate from the others in SOCiALS.",
                         "Añada sus mensajerías y sus redes: cada cuenta conserva su propia sesión, separada de las demás en SOCiALS.",
                         "Aggiungete le vostre app di messaggistica e i vostri social: ogni account conserva la propria sessione, separata dalle altre in SOCiALS."],
        "welcome.oneclick": ["Ou en un clic", "Or in one click", "O con un clic", "Oppure con un clic"],
        "welcome.privacy": ["Vos comptes restent dans les sites officiels, sur ce Mac.", "Your accounts stay on the official sites, on this Mac.",
                            "Sus cuentas permanecen en los sitios oficiales, en este Mac.", "I vostri account restano sui siti ufficiali, su questo Mac."],

        // — barre d'outils et saut rapide
        "tb.goto": ["Aller à un service", "Go to a service", "Ir a un servicio", "Vai a un servizio"],
        "tb.goto.short": ["Aller à…", "Go to…", "Ir a…", "Vai a…"],
        "tb.loading": ["Chargement…", "Loading…", "Cargando…", "Caricamento…"],
        "tb.dnd": ["Ne pas déranger", "Do Not Disturb", "No molestar", "Non disturbare"],
        "tb.back": ["Précédent", "Back", "Atrás", "Indietro"],
        "tb.forward": ["Suivant", "Forward", "Adelante", "Avanti"],
        "tb.reload": ["Recharger", "Reload", "Recargar", "Ricarica"],
        "tb.stop": ["Arrêter", "Stop", "Detener", "Interrompi"],
        "quick.placeholder": ["Rechercher un service", "Search for a service", "Buscar un servicio", "Cerca un servizio"],
        "quick.none": ["Aucun résultat", "No results", "Sin resultados", "Nessun risultato"],
        "status.sleeping": ["En veille", "Asleep", "Suspendido", "In pausa"],
        "status.offline": ["Hors connexion", "Offline", "Sin conexión", "Offline"],
        "status.failed": ["Chargement impossible", "Couldn't load", "No se pudo cargar", "Caricamento non riuscito"],

        // — menu contextuel d'un compte
        "ctx.reload": ["Recharger", "Reload", "Recargar", "Ricarica"],
        "ctx.rename": ["Renommer…", "Rename…", "Renombrar…", "Rinomina…"],
        "ctx.sleep": ["Mettre en veille", "Put to sleep", "Suspender", "Sospendi"],
        "ctx.wake": ["Réveiller", "Wake up", "Reactivar", "Riattiva"],
        "ctx.notifs": ["Notifications", "Notifications", "Notificaciones", "Notifiche"],
        "ctx.up": ["Monter", "Move up", "Subir", "Sposta su"],
        "ctx.down": ["Descendre", "Move down", "Bajar", "Sposta giù"],
        "ctx.clear": ["Effacer les données…", "Clear data…", "Borrar los datos…", "Cancella i dati…"],
        "ctx.remove": ["Supprimer…", "Remove…", "Eliminar…", "Rimuovi…"],
        "ren.title": ["Renommer le compte", "Rename the account", "Renombrar la cuenta", "Rinomina l'account"],
        "ren.text": ["Le libellé aide à distinguer deux comptes du même service.", "The label helps tell two accounts of the same service apart.",
                     "La etiqueta ayuda a distinguir dos cuentas del mismo servicio.", "L'etichetta aiuta a distinguere due account dello stesso servizio."],

        // — applications externes (Signal Desktop, etc.)
        "add.customapp": ["Autre application", "Other app", "Otra aplicación", "Altra app"],
        "add.apps.help": ["Les applis du Mac n'ont pas de version web : SOCiALS les lance d'un clic et les met au premier plan. Leurs messages ne s'affichent pas ici.",
                          "Mac apps have no web version: SOCiALS launches them with one click and brings them to the front. Their messages aren't shown here.",
                          "Las apps del Mac no tienen versión web: SOCiALS las abre con un clic y las pone en primer plano. Sus mensajes no se muestran aquí.",
                          "Le app del Mac non hanno una versione web: SOCiALS le avvia con un clic e le porta in primo piano. I loro messaggi non vengono mostrati qui."],
        "add.app": ["Application", "App", "Aplicación", "App"],
        "add.app.choose": ["Choisir…", "Choose…", "Elegir…", "Scegli…"],
        "add.app.none": ["Aucune application choisie.", "No app chosen.", "Ninguna aplicación elegida.", "Nessuna app scelta."],
        "add.app.found": ["Trouvée : %@, dans %@", "Found: %@, in %@", "Encontrada: %@, en %@", "Trovata: %@, in %@"],
        "add.app.missing": ["%@ est introuvable sur ce Mac. Choisissez-la, ou installez-la ensuite.", "%@ wasn't found on this Mac. Choose it, or install it later.", "No se encuentra %@ en este Mac. Elíjala o instálela más tarde.", "%@ non è presente su questo Mac. Sceglila oppure installala più tardi."],
        "add.app.panel": ["Choisissez l'application à ouvrir depuis SOCiALS.", "Choose the app to open from SOCiALS.", "Elija la aplicación que se abrirá desde SOCiALS.", "Scegli l'app da aprire da SOCiALS."],
        "app.open": ["Ouvrir %@", "Open %@", "Abrir %@", "Apri %@"],
        "app.text": ["%@ s'ouvre dans sa propre fenêtre. SOCiALS la lance ou la met au premier plan, mais n'affiche pas son contenu ici.", "%@ opens in its own window. SOCiALS launches it or brings it to the front, but doesn't show its content here.", "%@ se abre en su propia ventana. SOCiALS la abre o la pone en primer plano, pero no muestra su contenido aquí.", "%@ si apre nella sua finestra. SOCiALS la avvia o la porta in primo piano, ma non ne mostra qui il contenuto."],
        "app.missing.text": ["%@ est introuvable. Elle a peut-être été déplacée ou supprimée : choisissez-la de nouveau.", "%@ can't be found. It may have been moved or deleted: choose it again.", "No se encuentra %@. Puede que se haya movido o eliminado: elíjala de nuevo.", "%@ non è stata trovata. Potrebbe essere stata spostata o eliminata: scegli di nuovo l'app."],
        "app.running": ["En cours d'exécution", "Running", "En ejecución", "In esecuzione"],
        "app.closed": ["Fermée", "Not running", "Cerrada", "Chiusa"],
        "app.remove.text": ["L'application n'est pas désinstallée : seul son raccourci est retiré de SOCiALS.", "The app isn't uninstalled: only its shortcut is removed from SOCiALS.", "La aplicación no se desinstala: solo se quita su acceso directo de SOCiALS.", "L'app non viene disinstallata: viene rimosso solo il suo collegamento da SOCiALS."],
        "ctx.openapp": ["Ouvrir l'application", "Open app", "Abrir la aplicación", "Apri l'app"],
        "ctx.reveal": ["Afficher dans le Finder", "Show in Finder", "Mostrar en el Finder", "Mostra nel Finder"],
        "ctx.chooseapp": ["Changer d'application…", "Change app…", "Cambiar de aplicación…", "Cambia app…"],
        // — feuille « Ajouter un service »
        "add.title": ["Ajouter un service", "Add a service", "Añadir un servicio", "Aggiungi un servizio"],
        "add.sub": ["Chaque compte garde sa propre session, séparée des autres. Ajoutez-en autant que vous voulez.",
                    "Each account keeps its own session, separate from the others. Add as many as you like.",
                    "Cada cuenta conserva su propia sesión, separada de las demás. Añada todas las que quiera.",
                    "Ogni account conserva la propria sessione, separata dalle altre. Aggiungetene quanti volete."],
        "add.search": ["Rechercher un service", "Search for a service", "Buscar un servicio", "Cerca un servizio"],
        "add.all": ["Tous", "All", "Todos", "Tutti"],
        "add.custom": ["Autre site", "Other site", "Otro sitio", "Altro sito"],
        "add.label": ["Libellé du compte", "Account label", "Etiqueta de la cuenta", "Etichetta dell'account"],
        "add.label.hint": ["Facultatif. Utile pour distinguer deux comptes du même service.", "Optional. Helps tell two accounts of the same service apart.",
                           "Opcional. Útil para distinguir dos cuentas del mismo servicio.", "Facoltativo. Utile per distinguere due account dello stesso servizio."],
        "add.label.ph": ["Perso", "Personal", "Personal", "Personale"],
        "add.url": ["Adresse du site", "Site address", "Dirección del sitio", "Indirizzo del sito"],
        "add.url.hint": ["Adresse complète, par exemple https://exemple.com", "Full address, for example https://example.com",
                         "Dirección completa, por ejemplo https://ejemplo.com", "Indirizzo completo, ad esempio https://esempio.com"],
        "add.name": ["Nom affiché", "Display name", "Nombre mostrado", "Nome visualizzato"],
        "add.cancel": ["Annuler", "Cancel", "Cancelar", "Annulla"],
        "add.confirm": ["Ajouter %@", "Add %@", "Añadir %@", "Aggiungi %@"],
        "add.confirm.none": ["Ajouter", "Add", "Añadir", "Aggiungi"],

        // — barre de menus
        "mb.open": ["Ouvrir SOCiALS", "Open SOCiALS", "Abrir SOCiALS", "Apri SOCiALS"],
        "mb.all": ["Tous les services", "All services", "Todos los servicios", "Tutti i servizi"],
        "mb.sleepidle": ["Mettre les services inactifs en veille", "Put idle services to sleep", "Suspender los servicios inactivos", "Sospendi i servizi inattivi"],
        "mb.settings": ["Réglages…", "Settings…", "Ajustes…", "Impostazioni…"],
        "mb.about": ["À propos de SOCiALS", "About SOCiALS", "Acerca de SOCiALS", "Informazioni su SOCiALS"],
        "mb.quit": ["Quitter SOCiALS", "Quit SOCiALS", "Salir de SOCiALS", "Esci da SOCiALS"],
        "unread.0": ["Aucun message non lu", "No unread messages", "Ningún mensaje sin leer", "Nessun messaggio non letto"],
        "unread.1": ["1 message non lu", "1 unread message", "1 mensaje sin leer", "1 messaggio non letto"],
        "unread.n": ["%d messages non lus", "%d unread messages", "%d mensajes sin leer", "%d messaggi non letti"],

        // — réglages : onglets
        "set.tab.general": ["Général", "General", "General", "Generale"],
        "set.tab.services": ["Services", "Services", "Servicios", "Servizi"],
        "set.tab.alerts": ["Alertes", "Alerts", "Alertas", "Avvisi"],
        "set.tab.perf": ["Performances", "Performance", "Rendimiento", "Prestazioni"],
        "set.tab.privacy": ["Vie privée", "Privacy", "Privacidad", "Privacy"],
        // — réglages : général
        "set.presence": ["Présence", "Presence", "Presencia", "Presenza"],
        "set.show": ["Afficher SOCiALS dans", "Show SOCiALS in", "Mostrar SOCiALS en", "Mostra SOCiALS in"],
        "set.pres.menubar": ["Barre de menus", "Menu bar", "Barra de menús", "Barra dei menu"],
        "set.pres.dock": ["Dock", "Dock", "Dock", "Dock"],
        "set.pres.both": ["Les deux", "Both", "Ambos", "Entrambi"],
        "set.pres.note": ["Avec la barre de menus, fermer la fenêtre garde SOCiALS actif : vos messages et notifications continuent d'arriver.",
                          "With the menu bar, closing the window keeps SOCiALS running: your messages and notifications keep coming in.",
                          "Con la barra de menús, cerrar la ventana mantiene SOCiALS activo: sus mensajes y notificaciones siguen llegando.",
                          "Con la barra dei menu, chiudere la finestra lascia SOCiALS attivo: messaggi e notifiche continuano ad arrivare."],
        "set.badge": ["Pastille sur l'icône", "Icon badge", "Globo en el icono", "Badge sull'icona"],
        "set.badge.sub": ["Total des messages non lus, tous services.", "Total unread messages, all services.", "Total de mensajes sin leer, todos los servicios.", "Totale dei messaggi non letti, tutti i servizi."],
        "set.badge.count": ["Nombre de non lus", "Unread count", "Número de no leídos", "Numero di non letti"],
        "set.badge.dot": ["Simple point", "Simple dot", "Solo un punto", "Solo un punto"],
        "set.badge.none": ["Aucune", "None", "Ninguno", "Nessuno"],
        "set.login": ["Ouvrir à l'ouverture de session", "Open at login", "Abrir al iniciar sesión", "Apri all'avvio della sessione"],
        "set.display": ["Affichage", "Display", "Visualización", "Visualizzazione"],
        "set.sidebar": ["Barre latérale", "Sidebar", "Barra lateral", "Barra laterale"],
        "set.sidebar.sub": ["Noms des services, ou icônes seules. Le bouton en haut la masque entièrement.", "Service names, or icons only. The button at the top hides it completely.", "Nombres de los servicios, o solo iconos. El botón de arriba la oculta por completo.", "Nomi dei servizi, oppure solo icone. Il pulsante in alto la nasconde del tutto."],
        "set.sidebar.full": ["Complète", "Full", "Completa", "Completa"],
        "set.sidebar.icons": ["Icônes seules", "Icons only", "Solo iconos", "Solo icone"],
        "set.lang.group": ["Langue", "Language", "Idioma", "Lingua"],
        "set.lang": ["Langue de l'interface", "Interface language", "Idioma de la interfaz", "Lingua dell'interfaccia"],
        "set.lang.sub": ["Suit la langue du Mac : français, anglais, espagnol ou italien.", "Follows the Mac's language: French, English, Spanish or Italian.",
                         "Sigue el idioma del Mac: francés, inglés, español o italiano.", "Segue la lingua del Mac: francese, inglese, spagnolo o italiano."],
        "set.lang.auto": ["Automatique (%@)", "Automatic (%@)", "Automático (%@)", "Automatico (%@)"],
        "set.updates": ["Mises à jour", "Updates", "Actualizaciones", "Aggiornamenti"],
        "set.autoupdate": ["Installer automatiquement", "Install automatically", "Instalar automáticamente", "Installa automaticamente"],
        "set.uptodate": ["SOCiALS %@ est à jour", "SOCiALS %@ is up to date", "SOCiALS %@ está actualizado", "SOCiALS %@ è aggiornato"],
        "set.lastcheck": ["Dernière vérification : %@", "Last checked: %@", "Última comprobación: %@", "Ultimo controllo: %@"],
        "set.nevercheck": ["Pas encore vérifié", "Not checked yet", "Aún sin comprobar", "Non ancora controllato"],
        "set.check": ["Rechercher", "Check now", "Buscar", "Controlla"],
        // — réglages : services
        "svc.group": ["Comptes", "Accounts", "Cuentas", "Account"],
        "svc.empty": ["Aucun service ajouté.", "No services added.", "Ningún servicio añadido.", "Nessun servizio aggiunto."],
        "svc.remove.title": ["Supprimer « %@ » ?", "Remove “%@”?", "¿Eliminar «%@»?", "Rimuovere «%@»?"],
        "svc.remove.text": ["La session, les cookies et les données de ce compte seront effacés de ce Mac. Rien n'est supprimé sur le service lui-même.",
                            "This account's session, cookies and data will be erased from this Mac. Nothing is deleted on the service itself.",
                            "La sesión, las cookies y los datos de esta cuenta se borrarán de este Mac. No se elimina nada en el propio servicio.",
                            "Sessione, cookie e dati di questo account saranno cancellati da questo Mac. Nulla viene eliminato sul servizio stesso."],
        "svc.remove.confirm": ["Supprimer", "Remove", "Eliminar", "Rimuovi"],
        "svc.clear.title": ["Effacer les données de « %@ » ?", "Clear data for “%@”?", "¿Borrar los datos de «%@»?", "Cancellare i dati di «%@»?"],
        "svc.clear.text": ["Vous serez déconnecté de ce compte. Le compte reste dans SOCiALS.", "You will be signed out of this account. The account stays in SOCiALS.",
                           "Se cerrará la sesión de esta cuenta. La cuenta permanece en SOCiALS.", "Verrete disconnessi da questo account. L'account resta in SOCiALS."],
        "svc.clear.confirm": ["Effacer", "Clear", "Borrar", "Cancella"],
        // — réglages : alertes
        "al.group": ["Notifications", "Notifications", "Notificaciones", "Notifiche"],
        "al.enabled": ["Notifications du système", "System notifications", "Notificaciones del sistema", "Notifiche di sistema"],
        "al.enabled.sub": ["Affiche les notifications des services dans le centre de notifications.", "Shows services' notifications in Notification Center.",
                           "Muestra las notificaciones de los servicios en el Centro de notificaciones.", "Mostra le notifiche dei servizi nel Centro notifiche."],
        "al.dnd": ["Ne pas déranger", "Do Not Disturb", "No molestar", "Non disturbare"],
        "al.dnd.sub": ["Coupe toutes les notifications et atténue l'icône.", "Mutes every notification and dims the icon.", "Silencia todas las notificaciones y atenúa el icono.", "Silenzia tutte le notifiche e attenua l'icona."],
        "al.sound": ["Son", "Sound", "Sonido", "Suono"],
        "al.preview": ["Afficher le texte des messages", "Show message text", "Mostrar el texto de los mensajes", "Mostra il testo dei messaggi"],
        "al.preview.sub": ["Désactivé : seul le nom du service est affiché.", "Off: only the service name is shown.", "Desactivado: solo se muestra el nombre del servicio.", "Disattivato: viene mostrato solo il nome del servizio."],
        "al.open": ["Réglages de notifications du système…", "System notification settings…", "Ajustes de notificaciones del sistema…", "Impostazioni di notifica di sistema…"],
        // — réglages : performances
        "perf.sleep.group": ["Mise en veille", "Sleep", "Suspensión", "Pausa"],
        "perf.sleep": ["Mettre en veille les services inactifs", "Put idle services to sleep", "Suspender los servicios inactivos", "Sospendi i servizi inattivi"],
        "perf.sleep.sub": ["Un service en veille ne consomme plus de mémoire. Il se recharge au clic, session conservée.",
                           "A sleeping service uses no memory. It reloads on click, session kept.",
                           "Un servicio suspendido ya no consume memoria. Se recarga al hacer clic y conserva la sesión.",
                           "Un servizio in pausa non usa più memoria. Si ricarica al clic, con la sessione conservata."],
        "perf.after": ["Après", "After", "Después de", "Dopo"],
        "perf.min": ["%d minutes", "%d minutes", "%d minutos", "%d minuti"],
        "perf.hour": ["1 heure", "1 hour", "1 hora", "1 ora"],
        "perf.keep": ["Garder éveillés les services qui notifient", "Keep services that notify awake", "Mantener activos los servicios que notifican", "Mantieni attivi i servizi che notificano"],
        "perf.keep.sub": ["Pour ne manquer aucun message.", "So you never miss a message.", "Para no perderse ningún mensaje.", "Per non perdere nessun messaggio."],
        "perf.mem": ["Mémoire utilisée", "Memory used", "Memoria utilizada", "Memoria utilizzata"],
        "perf.mb": ["%d Mo", "%d MB", "%d MB", "%d MB"],
        "perf.sleeping": ["En veille", "Asleep", "Suspendido", "In pausa"],
        // — réglages : vie privée
        "pv.group": ["Sessions", "Sessions", "Sesiones", "Sessioni"],
        "pv.text": ["Chaque compte a sa propre session : cookies et données ne sont jamais partagés entre deux comptes, même du même service.",
                    "Each account has its own session: cookies and data are never shared between two accounts, even of the same service.",
                    "Cada cuenta tiene su propia sesión: las cookies y los datos nunca se comparten entre dos cuentas, ni siquiera del mismo servicio.",
                    "Ogni account ha la propria sessione: cookie e dati non sono mai condivisi tra due account, nemmeno dello stesso servizio."],
        "pv.media": ["Autoriser caméra et micro aux services", "Allow services to use camera and microphone", "Permitir cámara y micrófono a los servicios", "Consenti fotocamera e microfono ai servizi"],
        "pv.media.sub": ["Nécessaire pour les appels vidéo (WhatsApp, Messenger, Teams…).", "Needed for video calls (WhatsApp, Messenger, Teams…).",
                         "Necesario para las videollamadas (WhatsApp, Messenger, Teams…).", "Necessario per le videochiamate (WhatsApp, Messenger, Teams…)."],
        "pv.clearall": ["Effacer toutes les données…", "Clear all data…", "Borrar todos los datos…", "Cancella tutti i dati…"],
        "pv.clear.title": ["Effacer toutes les données de navigation ?", "Clear all browsing data?", "¿Borrar todos los datos de navegación?", "Cancellare tutti i dati di navigazione?"],
        "pv.clear.text": ["Vous serez déconnecté de tous les services. Les comptes restent dans SOCiALS.", "You will be signed out of every service. The accounts stay in SOCiALS.",
                          "Se cerrará la sesión en todos los servicios. Las cuentas permanecen en SOCiALS.", "Verrete disconnessi da tutti i servizi. Gli account restano in SOCiALS."],

        // — À propos
        "about.tagline": ["Toutes vos messageries et vos réseaux sociaux dans une seule fenêtre, rapide et simple, avec une session séparée par compte.",
                          "All your messaging apps and social networks in a single window, fast and simple, with a separate session for each account.",
                          "Todas sus mensajerías y redes sociales en una sola ventana, rápida y sencilla, con una sesión separada por cuenta.",
                          "Tutte le vostre app di messaggistica e i social in un'unica finestra, veloce e semplice, con una sessione separata per account."],
        "about.version": ["Version %@ (%@)", "Version %@ (%@)", "Versión %@ (%@)", "Versione %@ (%@)"],
        "about.license": ["Licence MIT. © 2026 Starbudweiser.", "MIT License. © 2026 Starbudweiser.", "Licencia MIT. © 2026 Starbudweiser.", "Licenza MIT. © 2026 Starbudweiser."],
        "about.disclaimer": ["Fourni en l'état, sans garantie.", "Provided as is, without warranty.", "Se proporciona tal cual, sin garantía.", "Fornito così com'è, senza garanzia."],
        "about.credit": ["Inspiré de Franz, sans lien avec ses auteurs.", "Inspired by Franz, with no connection to its authors.", "Inspirado en Franz, sin relación con sus autores.", "Ispirato a Franz, senza legami con i suoi autori."],

        // — pages, téléchargements, dialogues
        "err.title": ["Impossible d'ouvrir %@", "Unable to open %@", "No se puede abrir %@", "Impossibile aprire %@"],
        "err.text": ["Vérifiez votre connexion, puis réessayez.", "Check your connection, then try again.", "Compruebe su conexión y vuelva a intentarlo.", "Controllate la connessione, poi riprovate."],
        "err.offline.text": ["La connexion à Internet semble interrompue. SOCiALS réessaiera tout seul dès qu'elle reviendra.",
                             "The Internet connection seems to be down. SOCiALS will try again on its own as soon as it's back.",
                             "La conexión a Internet parece interrumpida. SOCiALS lo reintentará solo en cuanto vuelva.",
                             "La connessione a Internet sembra interrotta. SOCiALS riproverà da solo appena tornerà."],
        "err.offline.short": ["hors connexion", "offline", "sin conexión", "offline"],
        "err.detail": ["Détail : %@ (code %d)", "Detail: %@ (code %d)", "Detalle: %@ (código %d)", "Dettaglio: %@ (codice %d)"],
        "err.retry": ["Réessayer", "Try again", "Reintentar", "Riprova"],
        "dl.done": ["Téléchargement terminé", "Download finished", "Descarga terminada", "Download completato"],
        "dl.failed": ["Téléchargement impossible", "Download failed", "No se pudo descargar", "Download non riuscito"],
        "notif.service": ["Message de %@", "Message from %@", "Mensaje de %@", "Messaggio da %@"],
        "common.ok": ["OK", "OK", "OK", "OK"],
        "common.cancel": ["Annuler", "Cancel", "Cancelar", "Annulla"],
        "common.rename": ["Renommer", "Rename", "Renombrar", "Rinomina"],
    ]
}
