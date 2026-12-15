#!/usr/bin/env bash
# 插画 v2 入库：tools/gen_raw/ill_v2/<名>.png → assets/ui/<名>.png（保持原尺寸：ill_heifeng 768×512，其余 480×320）
# ill_apprentice 直接用风格测试图 tools/gen_raw/style/raw_B.png。旧图已备份在 tools/gen_raw/old_ill/（不会再覆盖备份）。
# 用法：bash tools/ill_v2_finalize.sh [名 ...]   不写名字则全部
set -u
GODOT="/d/Tools/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe"
mkdir -p tools/gen_raw/old_ill
cp -n assets/ui/ill_*.png tools/gen_raw/old_ill/ 2>/dev/null
names=("$@")
if [ ${#names[@]} -eq 0 ]; then
  names=(ill_apprentice)
  for f in tools/gen_raw/ill_v2/ill_*.png; do names+=("$(basename "$f" .png)"); done
fi
for n in "${names[@]}"; do
  src="tools/gen_raw/ill_v2/$n.png"
  [ "$n" = ill_apprentice ] && src="tools/gen_raw/style/raw_B.png"
  w=480; h=320
  [ "$n" = ill_heifeng ] && { w=768; h=512; }
  "$GODOT" --headless --path . --script res://tools/art_tool.gd -- illus "$src" "assets/ui/$n.png" $w $h 2>&1 | grep -E "saved|SCRIPT ERROR"
done
