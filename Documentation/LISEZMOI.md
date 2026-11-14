# Documentation de SOCiALS

## Guide utilisateur

Guide de l'utilisateur en français et en anglais, avec les captures de l'appli (version 1.8.0).

- `SOCiALS_Guide_utilisateur_FR.pdf` et `SOCiALS_User_Guide_EN.pdf` : 15 pages chacun.
- `captures/fr`, `captures/en` : les écrans réels, pris par l'édition DEV en démonstration, en silence, thème clair.
- `source/captures.sh` : refait les captures (après `DEV=1 ./build_app.sh`).
- `source/gen_guide.py` : textes des deux langues et mise en page, produit les deux PDF.

Pour mettre le guide à jour après un changement dans l'appli :

```bash
DEV=1 ./build_app.sh
```

```bash
"Documentation/Guide utilisateur/source/captures.sh"
```

```bash
python3 "Documentation/Guide utilisateur/source/gen_guide.py"
```

## Visite guidée

La visite intégrée à l'appli (menu Aide). Elle est au stade des maquettes, à valider avant le codage.

- `SOCiALS_Visite_guidee_maquettes.pdf` : maquettes T1 à T4 en sombre et en clair, décisions, les huit étapes, textes en quatre langues.
- Source des maquettes : canevas « SOCiALS — Refonte », page 8 ; générateur `maquettes/refonte/outils/gen_visite.py`.

## Études de développement

- `SOCiALS_Design_Apple_Stephan.pdf` : la charpente visuelle d'origine.
- `SOCiALS_Refonte_1_Proposition.pdf` : la proposition de refonte « Les gens d'abord ».
- `SOCiALS_Refonte_2_Maquettes_des_7_etapes.pdf` : les 46 écrans validés des sept étapes, avec leurs notes.
