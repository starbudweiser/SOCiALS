# SOCiALS : guide de l'utilisateur

Version 2.1.3 · macOS 14 ou plus (Apple Silicon ou Intel) · DESKTOP MAC TOOLKIT

SOCiALS réunit vos messageries et vos réseaux sociaux dans une seule fenêtre. Chaque compte ouvre la page officielle du service dans sa propre session : identifiants et cookies ne passent jamais d'un compte à l'autre. La version illustrée de ce guide est le PDF [SOCiALS-documentation-FR-EN.pdf](Guide%20utilisateur/SOCiALS-documentation-FR-EN.pdf).

## Installation

1. Téléchargez `SOCiALS.zip` depuis la dernière version sur GitHub (page « Releases »).
2. Décompressez, puis glissez `SOCiALS.app` dans Applications.
3. Au premier lancement, cliquez sur un service proposé ou sur « Choisir les services… ».
4. Connectez-vous comme dans Safari. La session reste sur ce Mac.

SOCiALS vit dans la barre de menus et peut aussi s'afficher dans le Dock (Réglages > Général). Après le premier compte, une visite guidée en huit étapes est proposée ; le menu Aide la relance.

## Ajouter et retirer des comptes

- ⌘N ajoute un service : messageries, réseaux sociaux, outils de travail, vidéo, n'importe quel site par son adresse.
- Vous pouvez ajouter plusieurs comptes d'un même service et leur donner un libellé (« Perso », « Pro »).
- La catégorie « Applis du Mac » ajoute une application installée, que SOCiALS lance ou met au premier plan.
- Pour retirer un compte, ouvrez son menu dans la barre latérale ou Réglages > Services.

## La fenêtre

Le bandeau de titre contient le bouton de la barre latérale, les flèches et le rechargement, le service ou la personne affichés, le choix entre une page et le côte à côte, « Ne pas déranger » et « Aller à… » (⌘K). La barre latérale bascule entre Personnes et Services.

## Les gens d'abord

La vue Personnes se construit avec les notifications de vos services. Une personne n'y apparaît qu'une fois, même si elle vous écrit sur plusieurs services. Si deux noms se ressemblent, SOCiALS demande « La même personne ? » et un clic les réunit.

- « Vous attendent » : un clic ouvre la conversation dans le bon service.
- « Plus tard » : la personne revient à l'heure choisie (dans une heure, ce soir, demain matin, lundi matin ou à une date).
- « Fait » la range dans « Récemment ». ⌘Z annule.

Noms, images et aperçus restent sur ce Mac. Un service en veille ne transmet aucune notification.

## Sans fil d'actualité

Chaque réseau a son mode (Réglages > Équilibre) :

- Minuté : les messages d'abord, le fil pour 5, 10, 15 ou 30 minutes à la demande ;
- Fermé : jamais de fil ;
- Libre : le site tel quel.

Une bulle prévient une minute avant la fin, puis un voile recouvre la page. Vous pouvez fixer une limite par jour et des jours sans fil.

## Le calme

Vous êtes prévenu tout de suite, ou par moments : 9 h, 13 h et 18 h par défaut, six moments au plus. Entre deux résumés, rien ne vous interrompt, sauf vos proches (« Toujours me prévenir »). Chaque service peut avoir sa règle et la concentration du Mac peut être suivie. Avec Apple Intelligence (macOS 26 ou plus, Apple Silicon), les résumés sont rédigés sur le Mac ; sinon ils citent le début des messages.

## Coup d'œil

L'icône de la barre de menus montre les visages des personnes qui vous attendent. Un clic, ou ⌥⌘Espace depuis n'importe quelle appli, ouvre un panneau où vous répondez dans la page du service. Échap le ferme.

## Verrou et rideau

- Le verrou protège un compte par Touch ID, Apple Watch ou le mot de passe du Mac. Un compte fermé ne montre ni sa page, ni ses textes, ni ses images. Il se referme après 5 minutes d'inactivité (réglable), à la veille et au verrouillage du Mac ; ⌥⌘L referme tout.
- Le rideau (⌥⌘R) voile toutes les conversations. Il peut se tirer tout seul quand un écran est branché ou recopié. Un partage d'écran en visioconférence n'est pas détecté : tirez-le vous-même.

## Côte à côte

⌥⌘C affiche de deux à quatre services en colonnes au format téléphone. « + » ajoute une colonne, et un en-tête se glisse pour la déplacer. Une personne dont le service n'a pas de colonne s'ouvre dans une colonne de passage ; « Garder » la conserve. Les dispositions enregistrent les colonnes, leur ordre et leurs comptes.

## Raccourcis

| Touches | Action |
|---|---|
| ⌘K | Aller à… |
| ⌘1 à ⌘9 | Ouvrir un des neuf premiers comptes |
| ⌃⇥, ⌃⇧⇥ | Compte suivant, précédent |
| ⌘N | Ajouter un service |
| ⌘R, ⌘[, ⌘] | Recharger, page précédente, suivante |
| ⌘+, ⌘−, ⌘0 | Zoom |
| ⌥⌘S | Barre latérale |
| ⌥⌘C | Côte à côte |
| ⌥⌘Espace | Coup d'œil, partout |
| ⌥⌘R | Rideau, partout |
| ⌥⌘L | Verrouiller les comptes protégés |
| ⌥⌘D | Ne pas déranger |
| ⌘Z | Annuler « Fait » |
| ⌃⌘F | Plein écran |
| ⌘, | Réglages |

## Questions fréquentes

- Une page ne répond plus : ⌘R. Un service en veille se recharge au clic sans perdre sa session.
- Pas de notification : vérifiez Réglages > Alertes, « Ne pas déranger » et les réglages de macOS.
- Une connexion échoue : « Effacer les données… » dans le menu du compte, puis reconnectez-vous.
- Mise à jour : automatique ; Réglages > Général permet aussi de la rechercher.

## Données et licence

Personnes, résumés et temps de fil restent dans `~/Library/Application Support/SOCiALS`. Réglages > Vie privée > « Effacer toutes les données… » déconnecte tous les comptes.

SOCiALS est publié sous licence MIT, en l'état et sans garantie. Il est inspiré de Franz, sans lien avec ses auteurs. Code : github.com/starbudweiser/SOCiALS. Soutien facultatif : github.com/sponsors/starbudweiser.
