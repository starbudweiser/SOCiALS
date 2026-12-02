#!/bin/zsh
# Captures du guide utilisateur : l'édition DEV en démonstration, en silence, thème sombre, en français et en anglais.
# Usage : captures.sh [fr en]   (depuis n'importe où ; DEV=1 ./build_app.sh d'abord)
cd "${0:A:h}/../../.."
APP="$PWD/SOCiALS DEV.app/Contents/MacOS/SOCiALS"
OUT="$PWD/Documentation/Guide utilisateur/captures"
export SOCIALS_CAPTURE_SCALE=${SOCIALS_CAPTURE_SCALE:-2}   # captures Retina (2×), même sur un écran 1×
typeset -A S
S=(
  01_services ""
  02_personnes "--people list"
  03_plus_tard "--people later"
  04_aller_a "--people goto"
  05_premiers_pas "--people intro"
  06_ajout "--add"
  07_fil_choix "--feed choose"
  08_fil_minute "--feed minute"
  09_calme_avant "--calm before"
  10_calme_resume "--calm digest"
  13_verrou "--lock locked"
  14_rideau "--curtain window"
  15_cote_a_cote "--columns four --size 1680x920"
  16_passage "--columns passing --size 1680x920"
  17_etroite "--columns narrow --size 1160x720"
)
run() {  # run <sortie> <args…> : une instance neuve, données à part, arrêtée au bout de 40 s au plus
  local d=$(mktemp -d /tmp/claude-501/socials-doc.XXXX)
  SOCIALS_DEMO=1 SOCIALS_DEMO_TODAY=2026-11-13 SOCIALS_DATA_DIR="$d" "$APP" --silent --appearance dark --lang $L "${@:2}" --shown --expanded --size 1080x720 >/dev/null 2>&1 &
  local p=$!; for i in {1..80}; do kill -0 $p 2>/dev/null || break; sleep 0.5; done; kill $p 2>/dev/null
  rm -rf "$d"; [[ -s "$1" ]] && echo "ok  $1:t" || echo "MANQUE $1:t"
}
langs=(fr en); (( $# )) && langs=($@)
for L in $langs; do
  o="$OUT/$L"; mkdir -p "$o"
  for k in ${(ok)S}; do run "$o/$k.png" ${=S[$k]} --capture "$o/$k.png"; done
  run "$o/11_coup_doeil.png" --glance open --capture-glance "$o/11_coup_doeil.png"
  run "$o/12_coup_doeil_large.png" --glance wide --capture-glance "$o/12_coup_doeil_large.png"
  for t in 0 1 2 3 4 5 6 7; do run "$o/2${t}_reglages_$t.png" --capture-settings "$o/2${t}_reglages_$t.png" --tab $t; done
  run "$o/30_a_propos.png" --capture-about "$o/30_a_propos.png"
  d=$(mktemp -d /tmp/claude-501/socials-icon.XXXX); SOCIALS_DEMO=1 SOCIALS_DATA_DIR="$d" "$APP" --silent --lang $L --menu-icon-capture "$o/icone" >/dev/null 2>&1; rm -rf "$d"
done
