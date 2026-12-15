# 「底座 + 悬浮物」发光呼吸动画（如天书石台）：底座不动，悬浮物上下缓浮，身后光晕明暗呼吸，光点上升
#   godot -s tools/float_anim.gd -- base.png float.png out.png 格宽 格高 帧数 悬浮物中心Y 光色hex [浮动幅度=4]
# 底座贴格子底部居中；悬浮物中心放在 (格宽/2, 悬浮物中心Y)；光晕做成 3 圈硬边色阶，保持像素风
extends SceneTree


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var base := _load(a[0])
	var flo := _load(a[1])
	var out_p := String(a[2])
	var cw := int(a[3])
	var ch := int(a[4])
	var n := int(a[5])
	var fy := int(a[6])
	var glow := Color.html(String(a[7]))
	var amp := float(a[8]) if a.size() > 8 else 4.0
	var sheet := Image.create(cw * n, ch, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))
	var bx := (cw - base.get_width()) / 2
	var by := ch - base.get_height()
	var cx := cw / 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var motes: Array[Vector3] = [] # x, 起始 y, 相位
	for i in range(10):
		motes.append(Vector3(rng.randi_range(cx - 70, cx + 70), rng.randi_range(fy - 40, by + 40), rng.randf()))
	for f in range(n):
		var t := float(f) / float(n)
		var s := sin(t * TAU)
		var frame := Image.create(cw, ch, false, Image.FORMAT_RGBA8)
		frame.fill(Color(0, 0, 0, 0))
		# 光晕：3 圈硬边，强度随呼吸变化
		var k := 0.55 + 0.45 * (s * 0.5 + 0.5)
		var r0 := 96.0 + 18.0 * k
		var oy := int(round(-s * amp))
		for y in range(ch):
			for x in range(cw):
				var dx := float(x - cx)
				var dy := float(y - (fy + oy)) * 1.15
				var d := sqrt(dx * dx + dy * dy)
				var al := 0.0
				if d < r0 * 0.55:
					al = 0.36
				elif d < r0 * 0.8:
					al = 0.22
				elif d < r0:
					al = 0.10
				# 底座射向悬浮物的光柱
				if absf(dx) < 10.0 + 4.0 * k and y > fy + oy and y < by + 70:
					al = maxf(al, 0.45 if absf(dx) < 5.0 else 0.25)
				if al > 0.0:
					frame.set_pixel(x, y, Color(glow.r, glow.g, glow.b, al * k))
		frame.blend_rect(base, Rect2i(Vector2i.ZERO, base.get_size()), Vector2i(bx, by))
		# 悬浮物（越亮的帧整体提亮一点）
		var fl: Image = flo.duplicate()
		var lift := 0.08 * k
		for y in range(fl.get_height()):
			for x in range(fl.get_width()):
				var c: Color = fl.get_pixel(x, y)
				if c.a > 0.5:
					fl.set_pixel(x, y, c.lightened(lift))
		frame.blend_rect(fl, Rect2i(Vector2i.ZERO, fl.get_size()), Vector2i(cx - fl.get_width() / 2, fy + oy - fl.get_height() / 2))
		# 上升光点（2x2 亮点，循环上升）
		for m in motes:
			var p := fmod(m.z + t, 1.0)
			var my := int(m.y - p * 90.0)
			var mx := int(m.x + sin((p + m.z) * TAU) * 3.0)
			if my > 2 and my < ch - 2:
				var mc := Color(1, 0.97, 0.8, 1.0 - p * 0.7)
				for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
					frame.set_pixel(mx + d.x, my + d.y, mc)
		sheet.blit_rect(frame, Rect2i(0, 0, cw, ch), Vector2i(f * cw, 0))
	sheet.save_png(_p(out_p))
	print("float anim ", out_p, " ", sheet.get_size(), " cell=", cw, "x", ch)
	quit()


func _load(s: String) -> Image:
	var im := Image.load_from_file(_p(s))
	im.convert(Image.FORMAT_RGBA8)
	return im


func _p(s: String) -> String:
	return s if s.is_absolute_path() else ProjectSettings.globalize_path("res://" + s)
