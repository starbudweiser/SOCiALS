# Documentation de SOCiALS

## Guide utilisateur

Guide bilingue (français à gauche, anglais à droite), A4 paysage, au modèle des PDF de mSLICE, avec les captures de l'appli en thème sombre (version 2.1).

- `SOCiALS-documentation-FR-EN.pdf` : le guide, livré dans l'appli.
- `SOCiALS-conception-FR-EN.pdf` : la conception (architecture, sessions, pont de notifications, personnes et calme, design, livraison).
- `SOCiALS-interface-FR-EN.pdf` : l'interface, écran par écran (fenêtres, réglages, menus).
- `SOCiALS-presentation-FR-EN.pdf` : la présentation courte de l'appli (`pdf-src/presentation.py`).
- `../GUIDE_UTILISATEUR.md` et `../USER_GUIDE_EN.md` : le guide en texte, français et anglais.
- `captures/fr`, `captures/en` : les écrans réels, pris par l'édition DEV en démonstration, en silence, thème sombre.
- `art` : les illustrations (FLUX 3 Klein en local).
- `source/captures.sh` : refait les captures (après `DEV=1 ./build_app.sh`).
- `source/lib.py` et `source/documentation.py` : la mise en page et les textes.

Pour mettre le guide à jour après un changement dans l'appli :

```bash
DEV=1 ./build_app.sh
```

```bash
"Documentation/Guide utilisateur/source/captures.sh" fr en
```

```bash
cd "Documentation/Guide utilisateur/source" && python3 documentation.py
```

## Visite guidée

La visite intégrée à l'appli (menu Aide), codée depuis la 1.9.0.

- `SOCiALS_Visite_guidee_maquettes.pdf` : maquettes T1 à T4 en sombre et en clair, décisions, les huit étapes, textes en quatre langues.
- Source des maquettes : canevas « SOCiALS — Refonte », page 8 ; générateur `maquettes/refonte/outils/gen_visite.py`.

## Études de développement

- `SOCiALS_Design_Apple_Stephan.pdf` : la charpente visuelle d'origine.
- `SOCiALS_Refonte_1_Proposition.pdf` : la proposition de refonte « Les gens d'abord ».
- `SOCiALS_Refonte_2_Maquettes_des_7_etapes.pdf` : les 46 écrans validés des sept étapes, avec leurs notes.
