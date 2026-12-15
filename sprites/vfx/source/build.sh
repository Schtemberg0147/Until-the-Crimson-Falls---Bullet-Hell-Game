#!/usr/bin/env bash
# Rebuild the weapons and XP shards: model and render -> pixel art -> scenes. Run in Git Bash.
set -e
cd "$(dirname "$0")/../.."
BLENDER="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.3/blender.exe}"
RAW="$(cygpath -m "${TEMP:-/tmp}")/crimson_raw/weapons"
rm -rf "$RAW" vfx/source/weapons.blend; mkdir -p "$RAW"
"$BLENDER" -b mobs/rift_hound/source/rift_hound.blend --python-exit-code 1 -P vfx/source/build_weapons.py -- "$(cygpath -ma vfx/source/weapons.blend)" "$RAW" > "$RAW/build.log" 2>&1 \
  || { echo "build failed, see $RAW/build.log"; exit 1; }
python vfx/source/weapons_pixelize.py "$RAW"
