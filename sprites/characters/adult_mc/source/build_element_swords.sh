#!/usr/bin/env bash
# Rebuild Frey's four elemental weapon sets: model and render the swords and bows -> fit them into Frey's frames.
# Run in Git Bash, about 40 minutes.
set -e
cd "$(dirname "$0")/../../.."
BLENDER="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.3/blender.exe}"
RAW="$(cygpath -m "${TEMP:-/tmp}")/crimson_raw/element_weapons"
SRC=characters/adult_mc/source
rm -rf "${RAW:?}"; mkdir -p "$RAW"
for kind in swords bows; do
  mkdir -p "$RAW/$kind"
  for pair in fire,wind lightning,ice; do  # two at a time: four EEVEE renders at once run out of GPU memory
    pids=()
    for el in ${pair/,/ }; do
      "$BLENDER" -b mobs/rift_hound/source/rift_hound.blend --python-exit-code 1 -P $SRC/build_element_$kind.py -- - "$RAW/$kind" $el > "$RAW/${kind}_$el.log" 2>&1 & pids+=($!)
    done
    for p in "${pids[@]}"; do wait "$p" || { echo "render failed, see $RAW/*.log"; exit 1; }; done
  done
  "$BLENDER" -b mobs/rift_hound/source/rift_hound.blend --python-exit-code 1 -P $SRC/build_element_$kind.py -- "$(cygpath -ma $SRC/element_$kind.blend)" - > "$RAW/${kind}_save.log" 2>&1 \
    || { echo "save failed, see $RAW/${kind}_save.log"; exit 1; }
done
python $SRC/element_swords.py "$RAW/swords" "$RAW/bows"
