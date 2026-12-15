# 地标动画：静态主体 + 程序特效逐帧叠加，输出 N 帧等宽横条（主体在每帧同一位置，脚底贴格子底部居中）
#   godot -s tools/landmark_fx.gd -- base.png out.png 帧数 模式 色hex 锚点x 锚点y [上边距=40] [左右边距=20] [图层.png]
# 锚点是主体图内的像素坐标（特效中心）。模式：
#   glow      光晕呼吸 + 光点上升            snow    光晕 + 全格飘雪
#   wisp      主体范围内鬼火飘升             wind    横向风丝 + 云絮流过
#   lightning 自格顶劈到锚点的闪电（第 2、3 帧）+ 锚点电光
#   rotate    图层（俯视圆盘）绕锚点旋转并压扁成椭圆，叠在主体上
#   sparks    锚点处火星四溅                 orbit   图层（朝右的飞剑）3 把绕锚点椭圆盘旋
#   fire      图层是 8 帧火焰横条，按帧取样叠在锚点（火焰底部对齐锚点）
extends SceneTree

var cw := 0
var ch := 0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var base := _load(a[0])
	var out_p := String(a[1])
	var n := int(a[2])
	var mode := String(a[3])
	var col := Color.html(String(a[4]))
	var top := int(a[7]) if a.size() > 7 else 40
	var side := int(a[8]) if a.size() > 8 else 20
	var layer: Image = _load(a[9]) if a.size() > 9 else null
	cw = base.get_width() + side * 2
	ch = base.get_height() + top
	var bx := side
	var by := top
	var ax := bx + int(a[5])
	var ay := by + int(a[6])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var parts: Array[Vector4] = [] # x, y, 相位, 随机
	for i in range(40):
		parts.append(Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var sheet := Image.create(cw * n, ch, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))
	for f in range(n):
		var t := float(f) / float(n)
		var pulse := 0.5 + 0.5 * sin(t * TAU)
		var fr := Image.create(cw, ch, false, Image.FORMAT_RGBA8)
		fr.fill(Color(0, 0, 0, 0))
		# ---- 主体之后（背景层）----
		if mode in ["glow", "snow", "rotate"]:
			_halo(fr, ax, ay, 38.0 + 10.0 * pulse, col, 0.20 + 0.16 * pulse)
		if mode == "lightning":
			_halo(fr, ax, ay, 26.0 + (14.0 if f in [1, 2] else 4.0 * pulse), col, 0.35 if f in [1, 2] else 0.15)
		fr.blend_rect(base, Rect2i(Vector2i.ZERO, base.get_size()), Vector2i(bx, by))
		# ---- 主体之前（特效层）----
		if mode in ["glow", "snow"]:
			_shimmer(fr, base, bx, by, t, col)
			_halo(fr, ax, ay, 24.0 + 8.0 * pulse, col.lightened(0.4), 0.10 + 0.12 * pulse)
			_twinkles(fr, parts, t, ax, ay, 90.0, col.lightened(0.6))
		match mode:
			"glow":
				_motes(fr, parts, t, ax, ay, 70.0, 80.0, col.lightened(0.5), 22)
			"snow":
				for p in parts:
					var sx := int(p.x * cw + sin((t + p.z) * TAU) * 4.0)
					var sy := int(fmod(p.y + t, 1.0) * ch)
					_dot(fr, sx, sy, Color(0.62, 0.80, 0.95, 0.9), 3 if p.w > 0.6 else 2)
					_dot(fr, sx, sy, Color(1, 1, 1, 1), 2 if p.w > 0.6 else 1)
				_motes(fr, parts, t, ax, ay, 40.0, 50.0, col.lightened(0.6), 6)
			"wisp":
				for i in range(12):
					var p := parts[i]
					var ph := fmod(p.z + t, 1.0)
					var wx := bx + int(p.x * base.get_width() * 0.8 + base.get_width() * 0.1 + sin((ph + p.w) * TAU) * 5.0)
					var wy := by + int(base.get_height() * (0.9 - 0.8 * fmod(p.y + ph * 0.5, 1.0)))
					var al := sin(ph * PI)
					_dot(fr, wx - 2, wy - 2, Color(col.r, col.g, col.b, 0.35 * al), 7)
					_dot(fr, wx - 1, wy - 3, Color(col.r, col.g, col.b, 0.6 * al), 5)
					_dot(fr, wx, wy - 2, Color(col.lightened(0.6).r, col.lightened(0.6).g, col.lightened(0.6).b, 0.95 * al), 3)
			"wind":
				for i in range(14):
					var p := parts[i]
					var wx := int(fmod(p.x + t, 1.0) * (cw + 40)) - 20
					var wy := int(top * 0.5 + p.y * (ch - top))
					var ln := 14 + int(p.w * 18.0)
					for k in range(ln):
						var al := 0.75 * sin(float(k) / ln * PI)
						var wyk := wy + int(sin((float(k) / 10.0 + p.z) * TAU) * 1.5)
						_px(fr, wx + k, wyk + 1, Color(0.55, 0.78, 0.95, al * 0.8))
						_px(fr, wx + k, wyk, Color(1, 1, 1, al))
			"lightning":
				if f == 1 or f == 2:
					_bolt(fr, Vector2(ax + (6 if f == 2 else -10), 0), Vector2(ax, ay), col, 1 if f == 2 else 2, rng)
				if f == 4:
					_bolt(fr, Vector2(ax, ay), Vector2(ax + 16, ay + 22), col, 1, rng)
				_motes(fr, parts, t, ax, ay + 20, 18.0, 30.0, col.lightened(0.6), 5)
			"rotate":
				if layer:
					var rot := _rotate(layer, t * TAU)
					rot.resize(rot.get_width(), int(rot.get_height() * 0.42), Image.INTERPOLATE_NEAREST)
					fr.blend_rect(rot, Rect2i(Vector2i.ZERO, rot.get_size()), Vector2i(ax - rot.get_width() / 2, ay - rot.get_height() / 2))
				_motes(fr, parts, t, ax, ay - 10, 60.0, 50.0, col.lightened(0.5), 8)
			"sparks":
				for p in parts:
					var ph := fmod(p.z + t * 2.0, 1.0)
					var ang := -PI * (0.15 + 0.7 * p.x)
					var sp := 40.0 + 50.0 * p.y
					var sx := ax + int(cos(ang) * sp * ph)
					var sy := ay + int(sin(ang) * sp * ph + 60.0 * ph * ph)
					var c := Color(1.0, 0.85 - 0.4 * ph, 0.4 - 0.3 * ph, 1.0 - ph)
					_dot(fr, sx, sy, c, 3 if p.w > 0.7 else 2)
			"orbit":
				if layer:
					for k in range(3):
						var ang := (t + float(k)) * TAU / 3.0
						var ox := ax + int(cos(ang) * 120.0)
						var oy := ay + int(sin(ang) * 26.0)
						var vx := -sin(ang)
						var tilt := clampf(cos(ang) * 0.35, -0.35, 0.35)
						var dir := tilt if vx >= 0.0 else -tilt
						for tr in range(1, 6):
							var a2 := ang - tr * 0.06
							_dot(fr, ax + int(cos(a2) * 120.0), ay + int(sin(a2) * 26.0), Color(0.85, 0.95, 1.0, 0.55 - tr * 0.09), 3)
						var src_l: Image = layer
						if vx < 0.0:
							src_l = layer.duplicate() as Image
							src_l.flip_x()
						var sw := _rotate(src_l, dir)
						fr.blend_rect(sw, Rect2i(Vector2i.ZERO, sw.get_size()), Vector2i(ox - sw.get_width() / 2, oy - sw.get_height() / 2))
			"fire":
				if layer:
					var lf := layer.get_width() / 8
					var idx := int(round(t * 8.0)) % 8
					var fl := layer.get_region(Rect2i(idx * lf, 0, lf, layer.get_height()))
					var fx0 := ax - lf / 2
					var fy0 := ay - layer.get_height()
					for y in range(fl.get_height()):
						for x in range(fl.get_width()):
							var c := fl.get_pixel(x, y)
							if c.a > 0.05:
								var tx := fx0 + x
								var ty := fy0 + y
								if tx >= 0 and ty >= 0 and tx < cw and ty < ch:
									fr.set_pixel(tx, ty, fr.get_pixel(tx, ty).blend(c))
				_halo(fr, ax, ay - 10, 30.0 + 8.0 * pulse, col, 0.10 + 0.08 * pulse)
				_motes(fr, parts, t, ax, ay - 30, 50.0, 70.0, Color(1, 0.8, 0.4), 10)
		sheet.blit_rect(fr, Rect2i(0, 0, cw, ch), Vector2i(f * cw, 0))
	sheet.save_png(_p(out_p))
	print("landmark fx ", out_p, " ", sheet.get_size(), " cell=", cw, "x", ch, " n=", n)
	quit()


# 流光：一条斜向亮带扫过主体（只提亮主体像素）
func _shimmer(im: Image, base: Image, bx: int, by: int, t: float, c: Color) -> void:
	var w := base.get_width()
	var h := base.get_height()
	var pos := -0.3 + t * 1.6
	for y in range(h):
		for x in range(w):
			if base.get_pixel(x, y).a < 0.5:
				continue
			var u := (float(x) / w + float(y) / h) * 0.5
			var d := absf(u - pos)
			if d < 0.06:
				var k := 0.32 if d < 0.025 else 0.16
				var p0 := im.get_pixel(bx + x, by + y)
				im.set_pixel(bx + x, by + y, p0.lerp(c.lightened(0.7), k))


# 星芒：十字闪光，随相位出现消失
func _twinkles(im: Image, parts: Array[Vector4], t: float, cx: int, cy: int, spread: float, c: Color) -> void:
	for i in range(20, 28):
		var p := parts[i]
		var ph := fmod(p.z + t, 1.0)
		var al := maxf(0.0, sin(ph * TAU))
		if al <= 0.05:
			continue
		var x := cx + int((p.x - 0.5) * spread * 2.0)
		var y := cy + int((p.y - 0.5) * spread)
		var r := 2 if p.w > 0.5 else 1
		for k in range(-r - 1, r + 2):
			_px(im, x + k, y, Color(c.r, c.g, c.b, al * (1.0 if absi(k) <= r else 0.4)))
			_px(im, x, y + k, Color(c.r, c.g, c.b, al * (1.0 if absi(k) <= r else 0.4)))


func _px(im: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < cw and y < ch:
		im.set_pixel(x, y, im.get_pixel(x, y).blend(c))


func _dot(im: Image, x: int, y: int, c: Color, s: int) -> void:
	for dy in range(s):
		for dx in range(s):
			_px(im, x + dx, y + dy, c)


# 3 圈硬边光晕（像素风），只画在透明处之上由调用顺序决定
func _halo(im: Image, cx: int, cy: int, r: float, c: Color, strength: float) -> void:
	var ri := int(r) + 1
	for y in range(cy - ri, cy + ri):
		for x in range(cx - ri, cx + ri):
			var d := Vector2(x - cx, (y - cy) * 1.15).length()
			var al := 0.0
			if d < r * 0.5:
				al = 1.0
			elif d < r * 0.78:
				al = 0.6
			elif d < r:
				al = 0.3
			if al > 0.0:
				_px(im, x, y, Color(c.r, c.g, c.b, al * strength))


func _motes(im: Image, parts: Array[Vector4], t: float, cx: int, cy: int, spread: float, rise: float, c: Color, count: int) -> void:
	for i in range(count):
		var p := parts[i]
		var ph := fmod(p.z + t, 1.0)
		var x := cx + int((p.x - 0.5) * spread * 2.0 + sin((ph + p.w) * TAU) * 3.0)
		var y := cy + int(p.y * spread * 0.4 - ph * rise)
		_dot(im, x, y, Color(c.r, c.g, c.b, 1.0 - ph * 0.8), 2 if p.w > 0.5 else 1)


func _bolt(im: Image, from: Vector2, to: Vector2, c: Color, w: int, rng: RandomNumberGenerator) -> void:
	var segs := 9
	var prev := from
	for i in range(1, segs + 1):
		var q := from.lerp(to, float(i) / segs)
		if i < segs:
			q.x += rng.randf_range(-9.0, 9.0)
		var steps := int(prev.distance_to(q)) + 1
		for s in range(steps):
			var pt := prev.lerp(q, float(s) / steps)
			for o in range(-w - 1, w + 2):
				_px(im, int(pt.x) + o, int(pt.y), Color(c.r, c.g, c.b, 0.55))
			for o in range(-w + 1, w):
				_px(im, int(pt.x) + o, int(pt.y), Color(1, 1, 1, 1))
		prev = q


# 最近邻旋转（保持像素硬边），画布扩成对角线大小
func _rotate(src: Image, ang: float) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var d := int(ceil(sqrt(float(w * w + h * h)))) + 2
	var out := Image.create(d, d, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	var c := cos(ang)
	var s := sin(ang)
	for y in range(d):
		for x in range(d):
			var dx := x - d / 2.0
			var dy := y - d / 2.0
			var sx := int(floor(c * dx + s * dy + w / 2.0))
			var sy := int(floor(-s * dx + c * dy + h / 2.0))
			if sx >= 0 and sy >= 0 and sx < w and sy < h:
				out.set_pixel(x, y, src.get_pixel(sx, sy))
	return out


func _load(s: String) -> Image:
	var im := Image.load_from_file(_p(s))
	im.convert(Image.FORMAT_RGBA8)
	return im


func _p(s: String) -> String:
	return s if s.is_absolute_path() else ProjectSettings.globalize_path("res://" + s)
