# 美术素材离线处理工具（无需 Python）：用 Godot 自带 Image 类拼参考图 / 去底裁边像素化 / 插图缩放
# 用法（在 xiantu_2d 目录下）：
#   Godot_console.exe --headless --path . --script res://tools/art_tool.gd -- ref <out.png> <素材1> <素材2> ...
#   Godot_console.exe --headless --path . --script res://tools/art_tool.gd -- pixel <raw.png> <out.png> <目标高度px>
#   Godot_console.exe --headless --path . --script res://tools/art_tool.gd -- illus <raw.png> <out.png> <宽> <高>
#   ... -- compose <out.png> <上图> <上图缩放> <下图> <下图缩放>        上下拼接（白底），给「照搬动作换造型」出图用
#   ... -- fxsheet <raw.png> <out.png> <列> <行> <格边长> [color|gray|smoke]   黑底网格特效帧 → 横条（smoke=深灰烟）
#   ... -- sheet <raw.png> <基准帧图.png> <out.png> [帧数=4]          把 AI 出的 4 帧拆开，逐帧按基准帧（主角原图）的身高/中心/脚底对齐，
#                                                                    输出与基准完全同尺寸的序列帧，保证握兵锚点 HAND_ANCHORS 通用
extends SceneTree

const OUTLINE := Color(0.13, 0.09, 0.07, 1.0)


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.is_empty():
		push_error("缺少参数")
		quit(1)
		return
	match a[0]:
		"ref":
			_make_ref(a[1], a.slice(2))
		"pixel":
			_pixelize(a[1], a[2], int(a[3]))
		"illus":
			_illus(a[1], a[2], int(a[3]), int(a[4]))
		"compose":
			_compose(a[1], a[2], float(a[3]), a[4], float(a[5]))
		"stack":
			_stack(a[1], float(a[2]), a.slice(3))
		"fxsheet":
			_fxsheet(a[1], a[2], int(a[3]), int(a[4]), int(a[5]), a[6] if a.size() > 6 else "color")
		"fxone":
			_fxone(a[1], a[2], int(a[3]))
		"uicrop":
			_uicrop(a[1], a[2], int(a[3]))
		"crop":
			var ci := Image.load_from_file(_abs(a[1]))
			ci.convert(Image.FORMAT_RGBA8)
			var cr := ci.get_region(Rect2i(int(a[3]), int(a[4]), int(a[5]), int(a[6])))
			if a.size() > 7:
				cr.resize(int(a[7]), int(a[7]) * cr.get_height() / cr.get_width(), Image.INTERPOLATE_LANCZOS)
			cr.save_png(_abs(a[2]))
			print("cropped ", a[2], " ", cr.get_size())
		"resize":
			var im := Image.load_from_file(_abs(a[1]))
			im.convert(Image.FORMAT_RGBA8)
			im.resize(int(a[3]), int(a[4]), Image.INTERPOLATE_LANCZOS)
			im.save_png(_abs(a[2]))
			print("resized ", a[2], " ", im.get_size())
		"digits":
			_digits(a[1], a[2], int(a[3]))
		"dewhite":
			# 去掉树冠缝隙里泛洪没去掉的残白（只用于本身没有白色的图）
			var dw := Image.load_from_file(_abs(a[1]))
			dw.convert(Image.FORMAT_RGBA8)
			for y in range(dw.get_height()):
				for x in range(dw.get_width()):
					var c := dw.get_pixel(x, y)
					if c.a > 0.5 and c.r > 0.86 and c.g > 0.86 and c.b > 0.86:
						dw.set_pixel(x, y, Color(0, 0, 0, 0))
			dw.save_png(_abs(a[2]))
			print("dewhite ", a[2])
		"sheet":
			_sheet(a[1], a[2], a[3], int(a[4]) if a.size() > 4 else 4)
		_:
			push_error("未知模式 " + a[0])
	quit()


func _abs(p: String) -> String:
	return ProjectSettings.globalize_path(p) if p.begins_with("res://") else p


# 把若干现有像素道具 4 倍放大并排贴在纯白画布上，作为出图风格参考
func _make_ref(out_path: String, srcs: Array) -> void:
	var imgs: Array[Image] = []
	var total_w := 40
	var max_h := 0
	for s in srcs:
		var im := Image.load_from_file(_abs(s))
		im.convert(Image.FORMAT_RGBA8)
		im.resize(im.get_width() * 4, im.get_height() * 4, Image.INTERPOLATE_NEAREST)
		imgs.append(im)
		total_w += im.get_width() + 40
		max_h = maxi(max_h, im.get_height())
	var canvas := Image.create(total_w, max_h + 80, false, Image.FORMAT_RGBA8)
	canvas.fill(Color.WHITE)
	var x := 40
	for im in imgs:
		canvas.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, 40 + max_h - im.get_height()))
		x += im.get_width() + 40
	canvas.save_png(_abs(out_path))
	print("ref saved ", out_path, " ", canvas.get_size())


func _is_bg(c: Color) -> bool:
	if c.a < 0.16:
		return true
	var mx := maxf(c.r, maxf(c.g, c.b))
	var mn := minf(c.r, minf(c.g, c.b))
	return mn >= 0.86 and (mx - mn) <= 0.09


# 从画布四边泛洪去掉白底/假棋盘格（不会误伤物体内部的白色高光）
func _strip_bg(im: Image) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var seen := PackedByteArray()
	seen.resize(w * h)
	var stack: Array[Vector2i] = []
	for x in range(w):
		stack.append(Vector2i(x, 0))
		stack.append(Vector2i(x, h - 1))
	for y in range(h):
		stack.append(Vector2i(0, y))
		stack.append(Vector2i(w - 1, y))
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		var idx := p.y * w + p.x
		if seen[idx] == 1:
			continue
		seen[idx] = 1
		if not _is_bg(im.get_pixelv(p)):
			continue
		im.set_pixelv(p, Color(0, 0, 0, 0))
		stack.append(p + Vector2i(1, 0))
		stack.append(p + Vector2i(-1, 0))
		stack.append(p + Vector2i(0, 1))
		stack.append(p + Vector2i(0, -1))


func _pixelize(raw_path: String, out_path: String, target_h: int) -> void:
	var im := Image.load_from_file(_abs(raw_path))
	im.convert(Image.FORMAT_RGBA8)
	# 先缩到 512 量级再泛洪，速度快很多
	var pre := 512.0 / float(maxi(im.get_width(), im.get_height()))
	if pre < 1.0:
		im.resize(int(im.get_width() * pre), int(im.get_height() * pre), Image.INTERPOLATE_BILINEAR)
	# 生图已是透明底时不再泛洪抠白（免得把白墙白灯笼抠掉）
	if im.get_pixel(0, 0).a > 0.5 or im.get_pixel(im.get_width() - 1, im.get_height() - 1).a > 0.5:
		_strip_bg(im)
	else:
		# 透明底生图常带极淡的杂点，先清掉，否则包围盒会被撑大
		for yy in range(im.get_height()):
			for xx in range(im.get_width()):
				if im.get_pixel(xx, yy).a < 0.35:
					im.set_pixel(xx, yy, Color(0, 0, 0, 0))
	var used := im.get_used_rect()
	if used.size.x <= 0:
		push_error("整张图都被判为背景")
		return
	im = im.get_region(used)
	var th := target_h
	var tw := maxi(1, int(round(float(im.get_width()) * float(th) / float(im.get_height()))))
	im.resize(tw, th, Image.INTERPOLATE_LANCZOS)
	# 硬边 alpha + 色阶吸附，去掉缩放带来的半透明糊边
	for y in range(th):
		for x in range(tw):
			var c := im.get_pixel(x, y)
			if c.a < 0.45:
				im.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				im.set_pixel(x, y, Color(snappedf(c.r, 1.0 / 20.0), snappedf(c.g, 1.0 / 20.0), snappedf(c.b, 1.0 / 20.0), 1.0))
	# 外扩 1px 画布并描深色像素外轮廓，与现有道具的墨线统一
	var out := Image.create(tw + 2, th + 2, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	out.blit_rect(im, Rect2i(0, 0, tw, th), Vector2i(1, 1))
	var src := out.duplicate()
	for y in range(th + 2):
		for x in range(tw + 2):
			if src.get_pixel(x, y).a > 0.5:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < tw + 2 and q.y < th + 2 and src.get_pixelv(q).a > 0.5:
					out.set_pixel(x, y, OUTLINE)
					break
	out.save_png(_abs(out_path))
	print("pixel saved ", out_path, " ", out.get_size())


func _illus(raw_path: String, out_path: String, w: int, h: int) -> void:
	var im := Image.load_from_file(_abs(raw_path))
	im.convert(Image.FORMAT_RGBA8)
	# 按目标比例居中裁切再缩放
	var ar := float(w) / float(h)
	var sw := im.get_width()
	var sh := im.get_height()
	var cw := sw
	var ch := int(sw / ar)
	if ch > sh:
		ch = sh
		cw = int(sh * ar)
	im = im.get_region(Rect2i((sw - cw) / 2, (sh - ch) / 2, cw, ch))
	im.resize(w, h, Image.INTERPOLATE_LANCZOS)
	im.save_png(_abs(out_path))
	print("illus saved ", out_path, " ", im.get_size())


func _compose(out_path: String, top_p: String, top_sc: float, bot_p: String, bot_sc: float) -> void:
	var top := Image.load_from_file(_abs(top_p))
	top.convert(Image.FORMAT_RGBA8)
	top.resize(int(top.get_width() * top_sc), int(top.get_height() * top_sc), Image.INTERPOLATE_LANCZOS)
	var bot := Image.load_from_file(_abs(bot_p))
	bot.convert(Image.FORMAT_RGBA8)
	bot.resize(int(bot.get_width() * bot_sc), int(bot.get_height() * bot_sc), Image.INTERPOLATE_NEAREST)
	var w := maxi(top.get_width(), bot.get_width()) + 80
	var canvas := Image.create(w, top.get_height() + bot.get_height() + 120, false, Image.FORMAT_RGBA8)
	canvas.fill(Color.WHITE)
	canvas.blend_rect(top, Rect2i(Vector2i.ZERO, top.get_size()), Vector2i((w - top.get_width()) / 2, 30))
	canvas.blend_rect(bot, Rect2i(Vector2i.ZERO, bot.get_size()), Vector2i((w - bot.get_width()) / 2, top.get_height() + 90))
	canvas.save_png(_abs(out_path))
	print("compose saved ", out_path, " ", canvas.get_size())


# 实心包围盒（alpha>=0.5），返回 Rect2i；全空返回 size 0
func _solid_rect(im: Image, x0: int, x1: int) -> Rect2i:
	var minx := 1 << 30
	var miny := 1 << 30
	var maxx := -1
	var maxy := -1
	for y in range(im.get_height()):
		for x in range(x0, x1):
			if im.get_pixel(x, y).a >= 0.5:
				minx = mini(minx, x)
				maxx = maxi(maxx, x)
				miny = mini(miny, y)
				maxy = maxi(maxy, y)
	if maxx < 0:
		return Rect2i()
	return Rect2i(minx, miny, maxx - minx + 1, maxy - miny + 1)


# 在 alpha 网格上找连通块，返回按面积降序的 [{area, x0, x1}]
func _components(im: Image, step: int) -> Array:
	var gw := im.get_width() / step
	var gh := im.get_height() / step
	var on := PackedByteArray()
	on.resize(gw * gh)
	for gy in range(gh):
		for gx in range(gw):
			on[gy * gw + gx] = 1 if im.get_pixel(gx * step + step / 2, gy * step + step / 2).a >= 0.5 else 0
	var seen := PackedByteArray()
	seen.resize(gw * gh)
	var comps: Array = []
	for start in range(gw * gh):
		if on[start] == 0 or seen[start] == 1:
			continue
		var stack: Array[int] = [start]
		seen[start] = 1
		var area := 0
		var minx := gw
		var maxx := 0
		while not stack.is_empty():
			var i: int = stack.pop_back()
			area += 1
			var cx := i % gw
			var cy := i / gw
			minx = mini(minx, cx)
			maxx = maxi(maxx, cx)
			for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var nx: int = cx + d[0]
				var ny: int = cy + d[1]
				if nx < 0 or ny < 0 or nx >= gw or ny >= gh:
					continue
				var j := ny * gw + nx
				if on[j] == 1 and seen[j] == 0:
					seen[j] = 1
					stack.append(j)
		comps.append({"area": area, "x0": minx * step, "x1": (maxx + 1) * step})
	comps.sort_custom(func(a, b): return a["area"] > b["area"])
	return comps


func _sheet(raw_path: String, base_path: String, out_path: String, n: int) -> void:
	var raw := Image.load_from_file(_abs(raw_path))
	raw.convert(Image.FORMAT_RGBA8)
	var pre := 768.0 / float(raw.get_width())
	if pre < 1.0:
		raw.resize(int(raw.get_width() * pre), int(raw.get_height() * pre), Image.INTERPOLATE_BILINEAR)
	_strip_bg(raw)
	var comps := _components(raw, 2)
	if comps.is_empty():
		push_error("没找到人物")
		return
	var big: Array = comps.filter(func(c): return c["area"] >= int(comps[0]["area"]) * 0.25)
	if big.size() < n:
		push_error("%s 只找到 %d 个人物（需要 %d）" % [raw_path, big.size(), n])
		return
	big = big.slice(0, n)
	big.sort_custom(func(a, b): return a["x0"] < b["x0"])
	# 列切分：相邻两人包围盒之间取中线，零散发丝/玉佩跟着最近的人走
	var cuts: Array[int] = [0]
	for i in range(n - 1):
		cuts.append((int(big[i]["x1"]) + int(big[i + 1]["x0"])) / 2)
	cuts.append(raw.get_width())

	var base := Image.load_from_file(_abs(base_path))
	base.convert(Image.FORMAT_RGBA8)
	var cw := base.get_width() / n
	var ch := base.get_height()

	var e_rects: Array[Rect2i] = []
	var b_rects: Array[Rect2i] = []
	var ratios: Array[float] = []
	for i in range(n):
		var er := _solid_rect(raw, cuts[i], cuts[i + 1])
		var br := _solid_rect(base, i * cw, (i + 1) * cw)
		e_rects.append(er)
		b_rects.append(br)
		if er.size.y > 0 and br.size.y > 0:
			ratios.append(float(br.size.y) / float(er.size.y))
	ratios.sort()
	var sc: float = ratios[ratios.size() / 2] # 整张统一缩放（取中位数），保留帧间高矮变化

	var out := Image.create(cw * n, ch, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	for i in range(n):
		var er := e_rects[i]
		var br := b_rects[i]
		if er.size.y <= 0:
			continue
		# 以实心包围盒为中心，左右多留一些（半透明发梢）后整体缩放
		var src := raw.get_region(Rect2i(cuts[i], 0, cuts[i + 1] - cuts[i], raw.get_height()))
		var nw := maxi(1, int(round(src.get_width() * sc)))
		var nh := maxi(1, int(round(src.get_height() * sc)))
		src.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
		for y in range(nh):
			for x in range(nw):
				var c := src.get_pixel(x, y)
				src.set_pixel(x, y, Color(0, 0, 0, 0) if c.a < 0.45 else Color(c.r, c.g, c.b, 1.0))
		# 对齐：实心中心 x 对齐基准帧中心，脚底对齐基准帧脚底
		var e_cx := (float(er.position.x - cuts[i]) + er.size.x * 0.5) * sc
		var e_bottom := float(er.position.y + er.size.y) * sc
		var b_cx := float(br.position.x - i * cw) + br.size.x * 0.5 if br.size.x > 0 else cw * 0.5
		var b_bottom := float(br.position.y + br.size.y) if br.size.y > 0 else float(ch - 1)
		var ox := int(round(b_cx - e_cx))
		var oy := int(round(b_bottom - e_bottom))
		# 逐像素贴入当前格，越出格子的部分裁掉（保证格子尺寸与锚点不变）
		for y in range(nh):
			var ty := y + oy
			if ty < 0 or ty >= ch:
				continue
			for x in range(nw):
				var tx := x + ox
				if tx < 0 or tx >= cw:
					continue
				var c := src.get_pixel(x, y)
				if c.a > 0.5:
					out.set_pixel(i * cw + tx, ty, c)
	out.save_png(_abs(out_path))
	print("sheet saved ", out_path, " cell=", cw, "x", ch, " scale=", snappedf(sc, 0.001))


# 检阅用：把若干图按整数倍最近邻放大后竖排（左对齐、浅灰底）
func _stack(out_path: String, sc: float, srcs: Array) -> void:
	var imgs: Array[Image] = []
	var w := 0
	var h := 10
	for sp in srcs:
		var im := Image.load_from_file(_abs(sp))
		im.convert(Image.FORMAT_RGBA8)
		im.resize(int(im.get_width() * sc), int(im.get_height() * sc), Image.INTERPOLATE_NEAREST)
		imgs.append(im)
		w = maxi(w, im.get_width())
		h += im.get_height() + 10
	var canvas := Image.create(w + 20, h, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0.78, 0.80, 0.78))
	var y := 10
	for im in imgs:
		canvas.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(10, y))
		y += im.get_height() + 10
	canvas.save_png(_abs(out_path))
	print("stack saved ", out_path, " ", canvas.get_size())


# ---------- 特效：黑底发光图 → 透明 PNG（alpha=亮度，颜色还原），gray 模式输出白色可染色版 ----------
func _glow_to_alpha(img: Image, gray: bool) -> void:
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var c := img.get_pixel(x, y)
			var m := maxf(c.r, maxf(c.g, c.b))
			var a := clampf((m - 0.035) / 0.9, 0.0, 1.0)
			a = snappedf(a, 0.0625)
			if a <= 0.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			if gray:
				var l := clampf(0.6 + 0.4 * (c.r * 0.3 + c.g * 0.59 + c.b * 0.11) / maxf(m, 0.001), 0.0, 1.0)
				img.set_pixel(x, y, Color(l, l, l, a))
			else:
				img.set_pixel(x, y, Color(c.r / m, c.g / m, c.b / m, a))


# 网格序列帧：各帧取同一个“并集包围盒”裁切（保留帧间相对运动），等比缩放后横排成一条
func _fxsheet(raw_p: String, out_p: String, cols: int, rows: int, cell: int, mode: String) -> void:
	var src := Image.load_from_file(_abs(raw_p))
	src.convert(Image.FORMAT_RGBA8)
	var cw := src.get_width() / cols
	var chh := src.get_height() / rows
	var n := cols * rows
	var x0 := cw
	var y0 := chh
	var x1 := 0
	var y1 := 0
	var cells: Array[Image] = []
	for i in range(n):
		var c_img := src.get_region(Rect2i((i % cols) * cw, (i / cols) * chh, cw, chh))
		cells.append(c_img)
		for y in range(4, chh - 4, 2):
			for x in range(4, cw - 4, 2):
				var c := c_img.get_pixel(x, y)
				if maxf(c.r, maxf(c.g, c.b)) > 0.10:
					x0 = mini(x0, x)
					y0 = mini(y0, y)
					x1 = maxi(x1, x)
					y1 = maxi(y1, y)
	x0 = maxi(0, x0 - 6)
	y0 = maxi(0, y0 - 6)
	x1 = mini(cw - 1, x1 + 6)
	y1 = mini(chh - 1, y1 + 6)
	var bw := x1 - x0 + 1
	var bh := y1 - y0 + 1
	var fw := cell
	var fh := cell
	if bw >= bh:
		fh = maxi(8, int(round(cell * float(bh) / bw)))
	else:
		fw = maxi(8, int(round(cell * float(bw) / bh)))
	var strip := Image.create(fw * n, fh, false, Image.FORMAT_RGBA8)
	for i in range(n):
		var f := cells[i].get_region(Rect2i(x0, y0, bw, bh))
		f.resize(fw, fh, Image.INTERPOLATE_LANCZOS)
		_glow_to_alpha(f, mode == "gray")
		if mode == "smoke":
			# 黑底灰白烟 → 深灰半透明烟（亮度越高越不透明，颜色压暗）
			for yy in range(fh):
				for xx in range(fw):
					var sc := f.get_pixel(xx, yy)
					if sc.a > 0.0:
						var l := 0.16 + 0.14 * (sc.r + sc.g + sc.b) / 3.0
						f.set_pixel(xx, yy, Color(l, l, l * 1.05, minf(1.0, sc.a * 0.85)))
		strip.blit_rect(f, Rect2i(0, 0, fw, fh), Vector2i(i * fw, 0))
	strip.save_png(_abs(out_p))
	print("fxsheet saved ", out_p, " frame=", fw, "x", fh, " n=", n)


func _fxone(raw_p: String, out_p: String, size: int) -> void:
	var src := Image.load_from_file(_abs(raw_p))
	src.convert(Image.FORMAT_RGBA8)
	src.resize(size, size, Image.INTERPOLATE_LANCZOS)
	_glow_to_alpha(src, false)
	src.save_png(_abs(out_p))
	print("fxone saved ", out_p)


# UI：按 alpha 裁掉透明边，等比缩放到目标宽度
func _uicrop(raw_p: String, out_p: String, target_w: int) -> void:
	var src := Image.load_from_file(_abs(raw_p))
	src.convert(Image.FORMAT_RGBA8)
	var x0 := src.get_width()
	var y0 := src.get_height()
	var x1 := 0
	var y1 := 0
	for y in range(src.get_height()):
		for x in range(src.get_width()):
			var c := src.get_pixel(x, y)
			if c.a < 0.12:
				src.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				x0 = mini(x0, x)
				y0 = mini(y0, y)
				x1 = maxi(x1, x)
				y1 = maxi(y1, y)
	var used := Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)
	var im := src.get_region(used)
	var th := int(round(target_w * float(im.get_height()) / im.get_width()))
	im.resize(target_w, th, Image.INTERPOLATE_LANCZOS)
	im.save_png(_abs(out_p))
	print("uicrop saved ", out_p, " ", im.get_size(), " (src used ", used, ")")


# 美术数字：一行 0-9 → 等宽格子横条（高 H），按列投影自动切分，打印每个数字的实际宽度
func _digits(raw_p: String, out_p: String, H: int) -> void:
	var src := Image.load_from_file(_abs(raw_p))
	src.convert(Image.FORMAT_RGBA8)
	var w := src.get_width()
	var h := src.get_height()
	var cy := h * 0.5
	# 斜体字：沿倾角剪切投影，挑一个能切出 ≥10 段且最小间隙最大的倾角
	var best_s := 0.0
	var best_runs: Array = []
	var best_score := -1.0
	for trial in range(32):
		var fill_only := trial >= 16 # 第二轮：只看亮色字芯（白字黑边时描边会粘连）
		var sh := (trial % 16) * 0.03
		if fill_only and best_score > 0.0:
			break
		var occ := PackedInt32Array()
		occ.resize(w + int(h * 0.5) + 4)
		var off := int(h * 0.25) + 2
		for y in range(0, h, 2):
			for x in range(0, w, 2):
				var pc := src.get_pixel(x, y)
				if pc.a > 0.35 and (not fill_only or pc.get_luminance() > 0.6):
					var xs := int(x + (y - cy) * sh) + off
					if xs >= 0 and xs < occ.size():
						occ[xs] += 1
		var runs: Array = []
		var x := 0
		while x < occ.size():
			if occ[x] > 0:
				var x0 := x
				while x < occ.size() and (occ[x] > 0 or (x + 1 < occ.size() and occ[x + 1] > 0)):
					x += 1
				runs.append([x0 - off, x - 1 - off])
			else:
				x += 1
		runs = runs.filter(func(r): return r[1] - r[0] > w * 0.012)
		if runs.size() < 10:
			continue
		while runs.size() > 10:
			var bi := 0
			var bg := 99999
			for i in range(runs.size() - 1):
				var g: int = runs[i + 1][0] - runs[i][1]
				if g < bg:
					bg = g
					bi = i
			runs[bi] = [runs[bi][0], runs[bi + 1][1]]
			runs.remove_at(bi + 1)
		var min_gap := 99999.0
		for i in range(9):
			min_gap = minf(min_gap, runs[i + 1][0] - runs[i][1])
		if min_gap > best_score:
			best_score = min_gap
			best_s = sh
			best_runs = runs
	if best_runs.is_empty():
		print("digits: cannot split")
		return
	print("digits: slant=", best_s, " min_gap=", best_score)
	var glyphs: Array[Image] = []
	var max_h := 0
	for i in range(10):
		var lo: float = (best_runs[i][0] + (best_runs[i - 1][1] if i > 0 else best_runs[i][0] - 40)) * 0.5
		var hi: float = (best_runs[i][1] + (best_runs[i + 1][0] if i < 9 else best_runs[i][1] + 40)) * 0.5
		var x0 := w
		var x1 := 0
		var y0 := h
		var y1 := 0
		var g_full := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			for x in range(w):
				var c := src.get_pixel(x, y)
				if c.a <= 0.02:
					continue
				var xs := x + (y - cy) * best_s
				if xs >= lo and xs < hi:
					g_full.set_pixel(x, y, c)
					if c.a > 0.2:
						x0 = mini(x0, x)
						x1 = maxi(x1, x)
						y0 = mini(y0, y)
						y1 = maxi(y1, y)
		var g := g_full.get_region(Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1))
		glyphs.append(g)
		max_h = maxi(max_h, g.get_height())
	var sc := float(H) / max_h
	var widths: Array[int] = []
	var cell := 0
	for g in glyphs:
		g.resize(maxi(1, int(round(g.get_width() * sc))), maxi(1, int(round(g.get_height() * sc))), Image.INTERPOLATE_LANCZOS)
		widths.append(g.get_width())
		cell = maxi(cell, g.get_width())
	var strip := Image.create(cell * 10, H, false, Image.FORMAT_RGBA8)
	for i in range(10):
		var g := glyphs[i]
		strip.blit_rect(g, Rect2i(Vector2i.ZERO, g.get_size()), Vector2i(i * cell + (cell - g.get_width()) / 2, (H - g.get_height()) / 2))
	strip.save_png(_abs(out_p))
	print("digits saved ", out_p, " cell=", cell, " H=", H, " widths=", widths)
