#!/bin/zsh
# Vérifie que chaque texte existe dans les quatre langues (fr, en, es, it) : appelle le binaire de l'édition DEV.
set -euo pipefail
cd "$(dirname "$0")/.."
BIN="SOCiALS DEV.app/Contents/MacOS/SOCiALS"
[ -x "$BIN" ] || DEV=1 ./build_app.sh >/dev/null
"$BIN" --check-l10n
