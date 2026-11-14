#!/bin/zsh
# Construit SOCiALS.app : signée par le certificat local stable puis installée dans ~/Applications/Applications Personnelles.
#   DEV=1       : édition de développement « SOCiALS DEV.app » (bundle id …dev, données à part), dans le dossier du projet, non installée.
#   NO_INSTALL=1 : ne pas installer.   UNIVERSAL=1 : arm64 + x86_64 (publication).   VERSION=x.y.z : version.
set -euo pipefail
cd "$(dirname "$0")"
TOOLS=/Volumes/SKYRIM/TOOLS
# Sans VERSION, la version de la dernière publication (étiquette git vX.Y.Z) : une copie locale numérotée 1.0.0 serait
# remplacée par la mise à jour automatique, même par une publication plus ancienne que son code (incident du 14/11/2026).
VERSION="${VERSION:-$(git tag --list 'v[0-9]*' --sort=-v:refname 2>/dev/null | head -1 | sed 's/^v//')}"
VERSION="${VERSION:-1.0.0}"
BUILD="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
if [ -n "${DEV:-}" ]; then APP="SOCiALS DEV.app"; ID="fr.stephan.socials.dev"; NAME="SOCiALS DEV"; OPT=(-Onone -g); else APP="SOCiALS.app"; ID="fr.stephan.socials"; NAME="SOCiALS"; OPT=(-O); fi
DEST="${SOCIALS_INSTALL_DIR:-$HOME/Applications/Applications Personnelles}"

# fichiers communs : Socle et mise à jour automatique, recopiés à chaque build
[ -f "$TOOLS/DESIGN/Socle/swift/Socle.swift" ] && cp "$TOOLS/DESIGN/Socle/swift/Socle.swift" Sources/Socle.swift
for f in Updater.swift UpdaterView.swift; do [ -f "$TOOLS/MAC/_tools/shared/$f" ] && cp "$TOOLS/MAC/_tools/shared/$f" Sources/$f; done
[ -f assets/SOCiALS.icns ] || ./assets/make_icon.sh

rm -rf "$APP" build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build
ARCHS=(arm64); [ -n "${UNIVERSAL:-}" ] && ARCHS=(arm64 x86_64)
for arch in $ARCHS; do
  # FoundationModels (résumés rédigés par Apple Intelligence, macOS 26+) est lié en faible : l'appli démarre encore sur macOS 14 et 15
  LINK=(); [ "$arch" = arm64 ] && LINK=(-Xlinker -weak_framework -Xlinker FoundationModels)
  swiftc $OPT -swift-version 5 -target $arch-apple-macos14.0 $LINK -o build/SOCiALS-$arch Sources/*.swift
done
if [ ${#ARCHS[@]} -gt 1 ]; then lipo -create build/SOCiALS-arm64 build/SOCiALS-x86_64 -output "$APP/Contents/MacOS/SOCiALS"; else cp build/SOCiALS-arm64 "$APP/Contents/MacOS/SOCiALS"; fi

sed -e "s/__ID__/$ID/g" -e "s/__NAME__/$NAME/g" -e "s/__VERSION__/$VERSION/g" -e "s/__BUILD__/$BUILD/g" Resources/Info.plist > "$APP/Contents/Info.plist"
cp assets/SOCiALS.icns "$APP/Contents/Resources/AppIcon.icns"
for l in Resources/*.lproj; do cp -R "$l" "$APP/Contents/Resources/"; done
# le guide de l'utilisateur (PDF français et anglais) : ouvert par Aide › Guide de l'utilisateur et par la fin de la visite guidée
mkdir -p "$APP/Contents/Resources/Guide"
for g in "Documentation/Guide utilisateur/SOCiALS_Guide_utilisateur_FR.pdf" "Documentation/Guide utilisateur/SOCiALS_User_Guide_EN.pdf"; do
  [ -f "$g" ] && cp "$g" "$APP/Contents/Resources/Guide/" || echo "ATTENTION : $g introuvable (le guide ne sera pas dans l'appli)"
done
rm -rf build

SIGN="$TOOLS/MAC/_tools/sign_app.sh"
if [ -x "$SIGN" ]; then "$SIGN" "$APP"; else codesign --force --deep -s - "$APP"; fi
echo "OK : $APP"

if [ -z "${DEV:-}" ] && [ -z "${NO_INSTALL:-}" ]; then
  mkdir -p "$DEST"
  osascript -e "tell application id \"$ID\" to quit" 2>/dev/null || true
  rm -rf "$DEST/$APP"
  cp -R "$APP" "$DEST/"
  echo "Installée : $DEST/$APP"
fi
