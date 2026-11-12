#!/bin/zsh
# Publie une version de SOCiALS (compilation, signature Developer ID, notarisation, release GitHub) via l'outil commun.
# Usage : ./release.sh [--notes "texte"] [--replace]   — la version vient de Resources/Info.plist / VERSION.
exec /Volumes/SKYRIM/TOOLS/MAC/_tools/release_app.sh SOCiALS "$@"
