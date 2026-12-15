# 美术验收自查：godot -s tools/qa_check.gd -- [帧数:N] a.png b.png ...
# 每张图输出：尺寸、半透明像素数（应为 0）、贴着透明区的近白像素数（白边，应接近 0）、
# 若给了帧数 N：宽度能否整除、每帧脚底基线（最下一行不透明像素）的最大差值
# 地砖用 tile:a.png 检查左右/上下边缘的平均色差（越小越无缝）
extends SceneTree


func _init() -> void:
	var n := 0
	for arg in OS.get_cmdline_user_args():
		var s := String(arg)
		if s.begins_with("帧数:") or s.begins_with("n:"):
			n = int(s.get_slice(":", 1))
			continue
		var is_tile := s.begins_with("tile:")
		if is_tile:
			s = s.substr(5)
		var im := Image.load_from_file(ProjectSettings.globalize_path("res://" + s))
		if im == null:
			print("缺文件 ", s)
			continue
		im.convert(Image.FORMAT_RGBA8)
		var w := im.get_width()
		var h := im.get_height()
		if is_tile:
			var dx := 0.0
			var dy := 0.0
			for i in range(h):
				dx += _diff(im.get_pixel(0, i), im.get_pixel(w - 1, i))
			for i in range(w):
				dy += _diff(im.get_pixel(i, 0), im.get_pixel(i, h - 1))
			var inner := 0.0
			for i in range(h):
				inner += _diff(im.get_pixel(w / 2, i), im.get_pixel(w / 2 - 1, i))
			print("%s %dx%d 左右边差 %.3f 上下边差 %.3f（参考：内部相邻列差 %.3f）" % [s, w, h, dx / h, dy / w, inner / h])
			continue
		var semi := 0
		var fringe := 0
		for y in range(h):
			for x in range(w):
				var c := im.get_pixel(x, y)
				if c.a > 0.02 and c.a < 0.98:
					semi += 1
				if c.a > 0.5 and c.r > 0.9 and c.g > 0.9 and c.b > 0.9:
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var q: Vector2i = Vector2i(x, y) + d
						if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or im.get_pixelv(q).a < 0.5:
							fringe += 1
							break
		var line := "%s %dx%d 半透明 %d 白边 %d" % [s, w, h, semi, fringe]
		if n > 0:
			if w % n != 0:
				line += " 宽度不能被 %d 整除！" % n
			else:
				var cw := w / n
				var bases: Array[int] = []
				for f in range(n):
					var b := -1
					for y in range(h - 1, -1, -1):
						for x in range(f * cw, (f + 1) * cw):
							if im.get_pixel(x, y).a > 0.5:
								b = y
								break
						if b >= 0:
							break
					bases.append(b)
				line += " 格宽 %d 基线 %s" % [cw, str(bases)]
		print(line)
	quit()


func _diff(a: Color, b: Color) -> float:
	return (absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)) / 3.0
