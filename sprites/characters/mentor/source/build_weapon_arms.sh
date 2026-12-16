#!/usr/bin/env bash
# Rebuild Kyle's attack frames: his base claw (aura_nocturneclaw) attacks into mentor/combat, then his aura arm in each
# other weapon's form -> mentor/weapons/<weapon id>/combat/. Run in Git Bash, about 1-1.5 hours.
set -e
cd "$(dirname "$0")/../.."
BLENDER="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.3/blender.exe}"
RAW="$(cygpath -m "${TEMP:-/tmp}")/crimson_raw/kyle_weapons"
PRIMARY=idle,walk,dash,sword1,sword1_move,sword2,sword2_move,sword3,sword3_move,sword3_charge
SECONDARY=idle,walk,bow1,bow1_move,bow2,bow2_move,bow3,bow3_move,bow3_charge
ATTACKS=sword1,sword1_move,sword2,sword2_move,sword3,sword3_move,sword3_charge,bow1,bow1_move,bow2,bow2_move,bow3,bow3_move,bow3_charge
# weapon id, animations, rim colour round the arm
for set in "aura_nocturneclaw $ATTACKS 16,32,104" "aura_greatsword $PRIMARY 12,22,90" "aura_phantompalm $PRIMARY 10,50,100" \
           "proj_riftgrasp $SECONDARY 26,18,96" "proj_veillash $SECONDARY 6,52,80" "proj_soullance $SECONDARY 16,56,104"; do
  read -r w anims rim <<< "$set"
  mkdir -p "$RAW/$w"       # kept: --skip-fx resumes a stopped build
  pids=()
  for d in N,NE E,SE S,SW W,NW; do
    "$BLENDER" -b mentor/source/mentor.blend --python-exit-code 1 -P source/combat_render.py -- kyle "$RAW/$w" --dirs $d --anims $anims --weapon $w --skip-fx > "$RAW/${w}_$d.log" 2>&1 & pids+=($!)
  done
  for p in "${pids[@]}"; do wait "$p" || { echo "$w render failed, see $RAW/${w}_*.log"; exit 1; }; done
  out=mentor/weapons/$w/combat; [ "$w" = aura_nocturneclaw ] && out=mentor/combat     # the claw is his base art
  python source/combat_pixelize.py kyle "$RAW/$w" $out --no-fx --aura-outline $rim
done
