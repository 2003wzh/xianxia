# 把生图得到的一行 N 帧动画切成等宽帧条：godot -s tools/frame_sheet.gd -- raw.png out.png 帧数 目标高 对齐(right|feet)
# 按透明列切分各帧，统一纵向范围与缩放，硬边 + 色阶 + 墨线外轮廓（与 art_tool pixel 一致），按对齐方式放进等宽格
extends SceneTree

const OUTLINE := Color(0.12, 0.10, 0.12, 1.0)


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var im := Image.load_from_file(ProjectSettings.globalize_path("res://" + a[0]))
	im.convert(Image.FORMAT_RGBA8)
	for yy in range(im.get_height()):
		for xx in range(im.get_width()):
			if im.get_pixel(xx, yy).a < 0.35:
				im.set_pixel(xx, yy, Color(0, 0, 0, 0))
	var n := int(a[2])
	var th := int(a[3])
	var align := String(a[4])
	var w := im.get_width()
	var h := im.get_height()
	# 每列是否有内容
	var col_on: Array[bool] = []
	for x in range(w):
		var on := false
		for y in range(0, h, 2):
			if im.get_pixel(x, y).a > 0.5:
				on = true
				break
		col_on.append(on)
	var segs: Array = []
	var x := 0
	while x < w:
		if col_on[x]:
			var x0 := x
			while x < w and col_on[x]:
				x += 1
			segs.append(Vector2i(x0, x))
		else:
			x += 1
	# 合并间距很小的碎块，直到剩 n 段
	while segs.size() > n:
		var best := 0
		var best_gap := 1 << 30
		for i in range(segs.size() - 1):
			var gap: int = (segs[i + 1] as Vector2i).x - (segs[i] as Vector2i).y
			var wsum: int = ((segs[i] as Vector2i).y - (segs[i] as Vector2i).x) + ((segs[i + 1] as Vector2i).y - (segs[i + 1] as Vector2i).x)
			var score := gap * 4 + wsum / 8
			if score < best_gap:
				best_gap = score
				best = i
		segs[best] = Vector2i((segs[best] as Vector2i).x, (segs[best + 1] as Vector2i).y)
		segs.remove_at(best + 1)
	print("segments ", segs)
	# 统一纵向范围
	var y0 := h
	var y1 := 0
	for s in segs:
		var r := im.get_region(Rect2i(s.x, 0, s.y - s.x, h)).get_used_rect()
		y0 = mini(y0, r.position.y)
		y1 = maxi(y1, r.end.y)
	var sc := float(th) / float(y1 - y0)
	var frames: Array[Image] = []
	var maxw := 0
	for s in segs:
		var fr := im.get_region(Rect2i(s.x, y0, s.y - s.x, y1 - y0))
		var fw := maxi(1, int(round(fr.get_width() * sc)))
		fr.resize(fw, th, Image.INTERPOLATE_LANCZOS)
		frames.append(_clean(fr))
		maxw = maxi(maxw, fw + 2)
	var cw := maxw + 4
	var ch := th + 2
	var out := Image.create(cw * n, ch, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	for i in range(frames.size()):
		var f := frames[i]
		var ox := 2
		if align == "right":
			ox = cw - 2 - f.get_width()
		elif align == "feet":
			ox = int(round(cw * 0.5 - _feet_x(f)))
		elif align == "center":
			ox = (cw - f.get_width()) / 2
		ox = clampi(ox, 0, cw - f.get_width())
		out.blend_rect(f, Rect2i(0, 0, f.get_width(), f.get_height()), Vector2i(i * cw + ox, 0))
	out.save_png(ProjectSettings.globalize_path("res://" + a[1]))
	print("frame sheet ", a[1], " ", out.get_size(), " cell ", cw, "x", ch)
	quit()


func _feet_x(f: Image) -> float:
	var sx := 0.0
	var cnt := 0
	for y in range(int(f.get_height() * 0.9), f.get_height()):
		for xx in range(f.get_width()):
			if f.get_pixel(xx, y).a > 0.5:
				sx += xx
				cnt += 1
	return sx / cnt if cnt > 0 else f.get_width() * 0.5


func _clean(im: Image) -> Image:
	var tw := im.get_width()
	var th := im.get_height()
	for y in range(th):
		for x in range(tw):
			var c := im.get_pixel(x, y)
			if c.a < 0.45:
				im.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				im.set_pixel(x, y, Color(snappedf(c.r, 1.0 / 20.0), snappedf(c.g, 1.0 / 20.0), snappedf(c.b, 1.0 / 20.0), 1.0))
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
	return out
