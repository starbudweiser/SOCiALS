#!/bin/zsh
# Régénère l'icône : SOCiALS_1024.png et SOCiALS.icns (build_app.sh se sert de SOCiALS.icns).
set -euo pipefail
cd "$(dirname "$0")"
T=$(mktemp -d)
swift make_icon.swift SOCiALS_1024.png
mkdir "$T/icon.iconset"
for s in 16 32 128 256 512; do
  sips -z $s $s SOCiALS_1024.png --out "$T/icon.iconset/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) SOCiALS_1024.png --out "$T/icon.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$T/icon.iconset" -o SOCiALS.icns
rm -rf "$T"
echo "OK : assets/SOCiALS_1024.png, assets/SOCiALS.icns"
