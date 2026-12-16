#!/usr/bin/env bash
# Rebuild Kyle's and Shirou's combat sprites: render -> pixel strips -> visual scenes. Run in Git Bash, about 40 minutes.
set -e
cd "$(dirname "$0")/.."
BLENDER="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.3/blender.exe}"
RAW="$(cygpath -m "${TEMP:-/tmp}")/crimson_raw"
build() { # name, blend file, output folder
  rm -rf "$RAW/$1"; mkdir -p "$RAW/$1"
  local pids=()
  for d in N,NE E,SE S,SW W,NW; do
    "$BLENDER" -b "$2" --python-exit-code 1 -P source/combat_render.py -- "$1" "$RAW/$1" --dirs $d > "$RAW/$1_$d.log" 2>&1 & pids+=($!)
  done
  for p in "${pids[@]}"; do wait "$p" || { echo "$1 render failed, see $RAW/$1_*.log"; exit 1; }; done
  python source/combat_pixelize.py "$1" "$RAW/$1" "$3" --no-fx
}
build kyle mentor/source/mentor.blend mentor/combat
build shirou shirou/source/shirou.blend shirou/combat
python source/bake_visual.py
