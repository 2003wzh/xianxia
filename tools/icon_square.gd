# 方形带框技能图标：裁掉 AI 图四周和角落颜色相近的留白 → 缩成 N×N 不透明图标
#   godot -s tools/icon_square.gd -- raw.png out.png [边长=60]
extends SceneTree


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var im := Image.load_from_file(ProjectSettings.globalize_path("res://" + a[0]))
	im.convert(Image.FORMAT_RGBA8)
	var n := int(a[2]) if a.size() > 2 else 60
	var w := im.get_width()
	var h := im.get_height()
	var bg: Color = im.get_pixel(2, 2)
	# 只有角落是透明或很浅（AI 留了外边）时才裁；否则画框本身就顶到边
	var trim := bg.a < 0.5 or (bg.r + bg.g + bg.b) / 3.0 > 0.85
	var x0 := 0
	var y0 := 0
	var x1 := w - 1
	var y1 := h - 1
	if trim:
		x0 = w
		y0 = h
		x1 = 0
		y1 = 0
		for y in range(0, h, 2):
			for x in range(0, w, 2):
				var c: Color = im.get_pixel(x, y)
				var d := absf(c.r - bg.r) + absf(c.g - bg.g) + absf(c.b - bg.b) + absf(c.a - bg.a)
				if d > 0.25:
					x0 = mini(x0, x)
					y0 = mini(y0, y)
					x1 = maxi(x1, x)
					y1 = maxi(y1, y)
	var side := maxi(x1 - x0 + 1, y1 - y0 + 1)
	var cx := (x0 + x1) / 2
	var cy := (y0 + y1) / 2
	var sx := clampi(cx - side / 2, 0, maxi(0, w - side))
	var sy := clampi(cy - side / 2, 0, maxi(0, h - side))
	side = mini(side, mini(w, h))
	var r := im.get_region(Rect2i(sx, sy, side, side))
	# 两步缩小（先 4 倍目标再到目标），边缘更利落
	r.resize(n * 4, n * 4, Image.INTERPOLATE_LANCZOS)
	r.resize(n, n, Image.INTERPOLATE_CUBIC)
	for y in range(n):
		for x in range(n):
			var c: Color = r.get_pixel(x, y)
			c.a = 1.0
			r.set_pixel(x, y, c)
	r.save_png(ProjectSettings.globalize_path("res://" + a[1]))
	print("icon ", a[1], " ", n, "x", n, " trim=", trim)
	quit()
