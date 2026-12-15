#!/usr/bin/env bash
# P2 后处理：bash tools/p2_finalize.sh [sk|tk|badge|ill|all]
#   sk    → assets/icons/sk-*.png      60×60 不透明方形图标
#   tk    → assets/icons/tk-*.png      60×60 透明像素道具（像素化到高 58，再补边到 60×60）
#   badge → assets/ui/badge_*.png      96×96 透明徽记（像素化到高 94，再补边）
#   ill   → assets/ui/ill_*.png        480×320 插画
set -u
GODOT="/d/Tools/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe"
R=tools/gen_raw/p2
what="${1:-all}"
run() { "$GODOT" --headless --path . "$@" 2>&1 | grep -E "saved|^icon|^fit|SCRIPT ERROR"; }
if [[ "$what" == sk || "$what" == all ]]; then
  for f in $R/sk-*.png; do run -s res://tools/icon_square.gd -- "$f" "assets/icons/$(basename "$f")" 60; done
fi
if [[ "$what" == tk || "$what" == all ]]; then
  for f in $R/tk-*.png; do o="assets/icons/$(basename "$f")"; bash tools/pixel_w.sh "$f" "$o" h:58 >/dev/null; run -s res://tools/fit_box.gd -- 60 60 "$o"; done
fi
if [[ "$what" == badge || "$what" == all ]]; then
  for f in $R/badge_*.png; do o="assets/ui/$(basename "$f")"; bash tools/pixel_w.sh "$f" "$o" h:94 >/dev/null; run -s res://tools/fit_box.gd -- 96 96 "$o"; done
fi
if [[ "$what" == ill || "$what" == all ]]; then
  for f in $R/ill_*.png; do run --script res://tools/art_tool.gd -- illus "$f" "assets/ui/$(basename "$f")" 480 320; done
fi
