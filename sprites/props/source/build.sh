#!/usr/bin/env bash
# Rebuild the props: model and render -> pixel art -> scenes. Run in Git Bash.
set -e
cd "$(dirname "$0")/../.."
BLENDER="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.3/blender.exe}"
RAW="$(cygpath -m "${TEMP:-/tmp}")/crimson_raw/props"
rm -rf "$RAW" props/source/props.blend; mkdir -p "$RAW"
"$BLENDER" -b mobs/rift_hound/source/rift_hound.blend --python-exit-code 1 -P props/source/build_props.py -- "$(cygpath -ma props/source/props.blend)" "$RAW" > "$RAW/build.log" 2>&1 \
  || { echo "build failed, see $RAW/build.log"; exit 1; }
python props/source/props_pixelize.py "$RAW"
