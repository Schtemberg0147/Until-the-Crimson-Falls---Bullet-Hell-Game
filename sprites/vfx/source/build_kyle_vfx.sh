#!/usr/bin/env bash
# Rebuild Kyle's attack effect sheets (claw rake, charged slam, wave and lance projections, impacts): model and render -> pixel art. Run in Git Bash.
set -e
cd "$(dirname "$0")/../.."
BLENDER="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.3/blender.exe}"
RAW="$(cygpath -m "${TEMP:-/tmp}")/crimson_raw/kyle_vfx"
rm -rf "$RAW" vfx/source/kyle_vfx.blend; mkdir -p "$RAW"
"$BLENDER" -b mobs/rift_hound/source/rift_hound.blend --python-exit-code 1 -P vfx/source/build_kyle_vfx.py -- "$(cygpath -ma vfx/source/kyle_vfx.blend)" "$RAW" > "$RAW/build.log" 2>&1 \
  || { echo "build failed, see $RAW/build.log"; exit 1; }
python vfx/source/kyle_vfx_pixelize.py "$RAW"
