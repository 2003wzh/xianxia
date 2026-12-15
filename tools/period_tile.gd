# 规则网格类贴图（砖、石板、金属板）做无缝：自动找图案的重复周期，按整周期裁切后缩放
#   godot -s tools/period_tile.gd -- in.png out.png 尺寸
# 做法：在 [宽/2, 宽) 范围内找位移 s，使图像与自身平移 s 后差异最小；裁 [0, s) 即可首尾相接。纵向同理。
extends SceneTree


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var im := Image.load_from_file(_p(a[0]))
	im.convert(Image.FORMAT_RGBA8)
	var n := int(a[2])
	# 缩到 512 计算，加快速度
	var sc := 512.0 / float(im.get_width())
	var small := im.duplicate() as Image
	small.resize(512, int(im.get_height() * sc), Image.INTERPOLATE_BILINEAR)
	var sx := _best_shift(small, true)
	var sy := _best_shift(small, false)
	var cw := int(round(sx / sc))
	var ch := int(round(sy / sc))
	var out := im.get_region(Rect2i(0, 0, cw, ch))
	out.resize(n, n, Image.INTERPOLATE_LANCZOS)
	for y in range(n):
		for x in range(n):
			var c := out.get_pixel(x, y)
			out.set_pixel(x, y, Color(snappedf(c.r, 1.0 / 24.0), snappedf(c.g, 1.0 / 24.0), snappedf(c.b, 1.0 / 24.0), 1.0))
	out.save_png(_p(a[1]))
	print("period tile ", a[1], " 周期 ", cw, "x", ch, " -> ", n)
	quit()


func _best_shift(im: Image, horiz: bool) -> int:
	var w := im.get_width()
	var h := im.get_height()
	var size := w if horiz else h
	var best := size
	var best_d := INF
	for s in range(size / 2, size - 8):
		var d := 0.0
		var cnt := 0
		for k in range(0, size - s, 3):
			for j in range(0, h if horiz else w, 6):
				var c1 := im.get_pixel(k, j) if horiz else im.get_pixel(j, k)
				var c2 := im.get_pixel(k + s, j) if horiz else im.get_pixel(j, k + s)
				d += absf(c1.r - c2.r) + absf(c1.g - c2.g) + absf(c1.b - c2.b)
				cnt += 1
		d /= float(maxi(cnt, 1))
		# 轻微偏好更大的周期（保留更多变化）
		d *= 1.0 + 0.15 * (1.0 - float(s) / float(size))
		if d < best_d:
			best_d = d
			best = s
	return best


func _p(s: String) -> String:
	return s if s.is_absolute_path() else ProjectSettings.globalize_path("res://" + s)
