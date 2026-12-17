#!/usr/bin/env bash
# Rebuild Shirou with every spear + secondary pair he can be given in the main menu -> shirou/weapons/<primary>__<secondary>/,
# each with its kit-coloured throw effects (element_fx.py). Vanguard Pike + Volatile Flask is his plain art in shirou/combat.
# The throws keep their baked release effects; everything else is drawn without, as in build_combat.sh. Run in Git Bash, about 2 hours.
set -e
cd "$(dirname "$0")/../.."
BLENDER="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.3/blender.exe}"
RAW="$(cygpath -m "${TEMP:-/tmp}")/crimson_raw/shirou_weapons"
PLAIN=idle,walk,dash,sword1,sword1_move,sword2,sword2_move,sword3,sword3_move,sword3_charge
THROWS=bow1,bow1_move,bow2,bow2_move,bow3,bow3_move,bow3_charge
one() { # raw dir, animations, extra flag, directions
  "$BLENDER" -b shirou/source/shirou.blend --python-exit-code 1 -P source/combat_render.py -- shirou "$1" --dirs $4 --anims $2 \
    --weapon $p --kit $k $3 > "$1_$4.log" 2>&1
}
render() { # raw dir, animations, extra flag
  local pids=() dirs=(N,NE E,SE S,SW W,NW) failed=()
  for d in "${dirs[@]}"; do one "$1" $2 "$3" $d & pids+=($!); done
  for i in "${!pids[@]}"; do wait "${pids[$i]}" || failed+=("${dirs[$i]}"); done
  # Blender's GPU renderer can crash when four run beside other GPU work (the Godot editor): retry those alone.
  for d in "${failed[@]}"; do
    one "$1" $2 "$3" $d || one "$1" $2 "$3" $d || { echo "$p + $k render failed, see $1_$d.log"; exit 1; }
  done
}
for p in spear_vanguardpike spear_halberd spear_javelin; do
  for k in kit_volatileflask kit_aegisbuckler kit_wardscroll; do
    [ "$p $k" = "spear_vanguardpike kit_volatileflask" ] && continue
    out=shirou/weapons/${p}__${k}
    [ -d "$out/elements" ] && continue                         # finished on an earlier run
    mkdir -p "$RAW/${p}__${k}_plain" "$RAW/${p}__${k}_throws"     # kept: --skip-fx resumes a stopped build
    render "$RAW/${p}__${k}_plain" $PLAIN --skip-fx
    render "$RAW/${p}__${k}_throws" $THROWS ""
    python source/combat_pixelize.py shirou "$RAW/${p}__${k}_plain" $out/combat --no-fx
    python source/combat_pixelize.py shirou "$RAW/${p}__${k}_throws" $out/combat
    python shirou/source/element_fx.py $out
  done
done
