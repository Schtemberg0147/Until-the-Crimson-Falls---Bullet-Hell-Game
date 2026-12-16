#!/usr/bin/env bash
# Smooth HD-2D VFX flipbooks (render_smooth_vfx.py, never pixelized) for one character. Run in Git Bash.
# usage: bash build_smooth.sh frey [name1,name2]   -> vfx/attacks/frey/*.png (the second argument renders only those)
set -e
cd "$(dirname "$0")/../.."
BLENDER="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.3/blender.exe}"
RAW="$(cygpath -m "${TEMP:-/tmp}")/crimson_raw/smooth_$1"
mkdir -p "$RAW"
# mentor.blend only lends its camera (the combat strips' pitch and pixel scale); its character is hidden.
"$BLENDER" -b characters/mentor/source/mentor.blend --python-exit-code 1 -P "vfx/source/smooth_$1.py" -- \
  "$(cygpath -ma vfx)" "$RAW" ${2:+--only "$2"} > "$RAW/build.log" 2>&1 || { echo "build failed, see $RAW/build.log"; exit 1; }
grep -E "^(attacks|core|skills|blessings|WARNING|vfx_manifest)" "$RAW/build.log"
