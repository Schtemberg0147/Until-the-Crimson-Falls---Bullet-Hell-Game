#!/usr/bin/env bash
# Rebuild Shirou's elemental throw sheets (flask, bomb, zones, charge aura): model and render -> pixel art. Run in Git Bash.
# FORMULA_ONLY=fire,wind bash build_formulas.sh rebuilds only those elements.
set -e
cd "$(dirname "$0")/../.."
BLENDER="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.3/blender.exe}"
RAW="$(cygpath -m "${TEMP:-/tmp}")/crimson_raw/formulas"
rm -rf "$RAW" vfx/source/formulas.blend; mkdir -p "$RAW"
"$BLENDER" -b mobs/rift_hound/source/rift_hound.blend --python-exit-code 1 -P vfx/source/build_formulas.py -- "$(cygpath -ma vfx/source/formulas.blend)" "$RAW" > "$RAW/build.log" 2>&1 \
  || { echo "build failed, see $RAW/build.log"; exit 1; }
python vfx/source/formulas_pixelize.py "$RAW"
