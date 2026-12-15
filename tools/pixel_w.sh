#!/usr/bin/env bash
# 按目标「宽度」像素化（art_tool pixel 只接受高度）：bash tools/pixel_w.sh raw.png out.png 目标宽 | 或 h:目标高
set -u
GODOT="/d/Tools/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe"
raw="$1"; out="$2"; tgt="$3"
if [[ "$tgt" == h:* ]]; then
  th="${tgt#h:}"
else
  "$GODOT" --headless --path . --script res://tools/art_tool.gd -- pixel "$raw" "$out" 400 >/dev/null 2>&1
  read w h < <(node -e "const b=require('fs').readFileSync(process.argv[1]);console.log(b.readUInt32BE(16),b.readUInt32BE(20))" "$out")
  th=$(( ( (tgt - 2) * (h - 2) + (w - 2) / 2 ) / (w - 2) ))
fi
"$GODOT" --headless --path . --script res://tools/art_tool.gd -- pixel "$raw" "$out" "$th" 2>&1 | grep -E "pixel saved|SCRIPT ERROR|背景"
