#!/usr/bin/env bash
# Rebuild Frey's weapon sets: model and render the three swords and three bows -> fit them into Frey's frames.
# Run in Git Bash, about 30 minutes.
set -e
cd "$(dirname "$0")/../../.."
BLENDER="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.3/blender.exe}"
RAW="$(cygpath -m "${TEMP:-/tmp}")/crimson_raw/weapon_sets"
SRC=characters/adult_mc/source
rm -rf "${RAW:?}"; mkdir -p "$RAW"
declare -A SETS=([swords]="sword_dawnblade,sword_cinderfang sword_veilrapier" [bows]="bow_galerecurve,bow_obsidianwarbow bow_splitbow")
for kind in swords bows; do
  mkdir -p "$RAW/$kind"
  for pair in ${SETS[$kind]}; do  # two at a time: more EEVEE renders at once run out of GPU memory
    pids=()
    for w in ${pair/,/ }; do
      "$BLENDER" -b mobs/rift_hound/source/rift_hound.blend --python-exit-code 1 -P $SRC/build_weapon_$kind.py -- - "$RAW/$kind" $w > "$RAW/${kind}_$w.log" 2>&1 & pids+=($!)
    done
    for p in "${pids[@]}"; do wait "$p" || { echo "render failed, see $RAW/*.log"; exit 1; }; done
  done
  "$BLENDER" -b mobs/rift_hound/source/rift_hound.blend --python-exit-code 1 -P $SRC/build_weapon_$kind.py -- "$(cygpath -ma $SRC/weapon_$kind.blend)" - > "$RAW/${kind}_save.log" 2>&1 \
    || { echo "save failed, see $RAW/${kind}_save.log"; exit 1; }
done
python $SRC/weapon_sprites.py "$RAW/swords" "$RAW/bows"
