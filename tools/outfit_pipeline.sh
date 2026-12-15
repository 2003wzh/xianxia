#!/usr/bin/env bash
# 换装序列帧的 Godot 处理步骤（配合 tools/gen_outfit.mjs）
#   bash tools/outfit_pipeline.sh compose  <造型> [all|npc]   design + 主角原帧 -> in_*.png
#   bash tools/outfit_pipeline.sh finalize <造型> [all|npc]   raw_*.png -> assets/chars/p-<动作>-<方向>-<造型>.png
# 在 xiantu_2d 目录下运行
set -u
GODOT="/d/Tools/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe"
mode="$1"; name="$2"; set="${3:-all}"
D="tools/gen_raw/outfit/$name"
if [ "$set" = "npc" ]; then
  keys="walk-down walk-side walk-up idle-down idle-side idle-up"
else
  keys=""
  for a in walk idle chop slash thrust cast dash; do for d in down side up; do keys="$keys $a-$d"; done; done
  keys="$keys hurt-down hurt-side"
fi
for k in $keys; do
  act="${k%-*}"; dir="${k#*-}"
  base="assets/chars/p-$act-$dir.png"
  if [ "$mode" = "compose" ]; then
    "$GODOT" --headless --path . --script res://tools/art_tool.gd -- compose "$D/in_$k.png" "$D/design_3view.png" 0.55 "$base" 4 2>&1 | grep -E "saved|SCRIPT ERROR"
  elif [ "$mode" = "finalize" ]; then
    [ -f "$D/raw_$k.png" ] || { echo "缺 raw_$k"; continue; }
    "$GODOT" --headless --path . --script res://tools/art_tool.gd -- sheet "$D/raw_$k.png" "$base" "assets/chars/p-$act-$dir-$name.png" 4 2>&1 | grep -E "saved|SCRIPT ERROR|找到"
  fi
done
