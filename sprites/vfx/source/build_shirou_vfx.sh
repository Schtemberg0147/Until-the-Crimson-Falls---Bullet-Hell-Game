#!/usr/bin/env bash
# Rebuild Shirou's spear effect sheets (thrust, sweep, charged drill lance, impacts): model and render -> pixel art. Run in Git Bash.
set -e
cd "$(dirname "$0")/../.."
BLENDER="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.3/blender.exe}"
RAW="$(cygpath -m "${TEMP:-/tmp}")/crimson_raw/shirou_vfx"
rm -rf "$RAW" vfx/source/shirou_vfx.blend; mkdir -p "$RAW"
"$BLENDER" -b mobs/rift_hound/source/rift_hound.blend --python-exit-code 1 -P vfx/source/build_shirou_vfx.py -- "$(cygpath -ma vfx/source/shirou_vfx.blend)" "$RAW" > "$RAW/build.log" 2>&1 \
  || { echo "build failed, see $RAW/build.log"; exit 1; }
python vfx/source/shirou_vfx_pixelize.py "$RAW"
