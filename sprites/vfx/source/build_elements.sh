#!/usr/bin/env bash
# Rebuild the fire, ice, wind and lightning orb and impact sheets: model and render -> pixel art. Run in Git Bash.
set -e
cd "$(dirname "$0")/../.."
BLENDER="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.3/blender.exe}"
RAW="$(cygpath -m "${TEMP:-/tmp}")/crimson_raw/elements"
rm -rf "$RAW" vfx/source/elements.blend; mkdir -p "$RAW"
"$BLENDER" -b mobs/rift_hound/source/rift_hound.blend --python-exit-code 1 -P vfx/source/build_elements.py -- "$(cygpath -ma vfx/source/elements.blend)" "$RAW" > "$RAW/build.log" 2>&1 \
  || { echo "build failed, see $RAW/build.log"; exit 1; }
python vfx/source/elements_pixelize.py "$RAW"
