#!/usr/bin/env bash
# Rebuild a mini-boss: rig -> raw renders -> pixel strips -> visual scene. Run in Git Bash, about 2 minutes.
# usage: build_mob.sh <briar_stalker|censer_warden|hollow_lieutenant|red_eyed_architect>
set -e
cd "$(dirname "$0")/.."
case "$1" in
  briar_stalker) BASE=rift_hound/source/rift_hound.blend NODE=BriarStalkerVisual WALK_FPS=14.0 ;;
  censer_warden) BASE=acolyte/source/acolyte.blend NODE=CenserWardenVisual WALK_FPS=10.0 ;;
  # lieutenant_visual.tscn and villain_visual.tscn already point at these strips, so there is no scene to write.
  hollow_lieutenant) BASE="${ASSETS:-/c/BSIT 1/Assets}/lieutenant-boss-sprite/source/lieutenant_boss.blend" NODE= ;;
  red_eyed_architect) BASE="${ASSETS:-/c/BSIT 1/Assets}/villain-sprite/source/villain.blend" NODE= ;;
  *) echo "usage: build_mob.sh <briar_stalker|censer_warden|hollow_lieutenant|red_eyed_architect>"; exit 1 ;;
esac
BLENDER="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.3/blender.exe}"
RAW="$(cygpath -m "${TEMP:-/tmp}")/crimson_raw/$1"
BLEND=$1/source/$1.blend
rm -rf "$RAW" "$BLEND"; mkdir -p "$RAW"
"$BLENDER" -b "$BASE" --python-exit-code 1 -P $1/source/build_$1.py -- "$(cygpath -ma $BLEND)" > "$RAW/build.log" 2>&1 \
  || { echo "build failed, see $RAW/build.log"; exit 1; }
pids=()
for d in N,NE E,SE S,SW W,NW; do
  "$BLENDER" -b $BLEND --python-exit-code 1 -P source/mob_render.py -- "$RAW" $d > "$RAW/$d.log" 2>&1 & pids+=($!)
done
for p in "${pids[@]}"; do wait "$p" || { echo "render failed, see $RAW/*.log"; exit 1; }; done
python source/mob_pixelize.py "$RAW" $1
[ -n "$NODE" ] || exit 0
# The Rift Hound's scene is the template: same 128 px cells, foot anchor, frame counts and idle speed.
sed "s#mobs/rift_hound/#mobs/$1/#; s#RiftHoundVisual#$NODE#; s#\"speed\": 14.0#\"speed\": $WALK_FPS#" ../visuals/rift_hound_visual.tscn > ../visuals/$1_visual.tscn
