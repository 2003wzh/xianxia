# 整幅插画「真像素化」：缩到 (W/格)×(H/格) → k-means 限色 → 最近邻放大回 W×H，得到统一像素网格、无模糊
#   godot -s tools/pixel_scene.gd -- raw.png out.png [W=480] [H=320] [格=2] [色数=40]
# 不改原图；输出不透明。用于风格 A（高清像素插画）。
extends SceneTree


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var src := Image.load_from_file(ProjectSettings.globalize_path("res://" + a[0]))
	src.convert(Image.FORMAT_RGBA8)
	var W := int(a[2]) if a.size() > 2 else 480
	var H := int(a[3]) if a.size() > 3 else 320
	var px := int(a[4]) if a.size() > 4 else 2
	var k := int(a[5]) if a.size() > 5 else 40
	var sw := W / px
	var sh := H / px
	# 先等比裁成目标宽高比，再两步缩小（保留细节、减少锯齿噪点）
	var ar := float(W) / H
	var cw := src.get_width()
	var chh := src.get_height()
	if float(cw) / chh > ar:
		cw = int(chh * ar)
	else:
		chh = int(cw / ar)
	var im := src.get_region(Rect2i((src.get_width() - cw) / 2, (src.get_height() - chh) / 2, cw, chh))
	im.resize(sw * 2, sh * 2, Image.INTERPOLATE_LANCZOS)
	im.resize(sw, sh, Image.INTERPOLATE_BILINEAR)
	# k-means 限色（初始中心按亮度排序均匀取样）
	var pix: Array[Color] = []
	for y in range(sh):
		for x in range(sw):
			pix.append(im.get_pixel(x, y))
	var sorted := pix.duplicate()
	sorted.sort_custom(func(p: Color, q: Color) -> bool: return p.get_luminance() < q.get_luminance())
	var cent: Array[Color] = []
	for i in range(k):
		cent.append(sorted[int((i + 0.5) * sorted.size() / k)])
	var lab := PackedInt32Array()
	lab.resize(pix.size())
	for it in range(10):
		var sr := PackedFloat32Array()
		var sg := PackedFloat32Array()
		var sb := PackedFloat32Array()
		var sn := PackedInt32Array()
		sr.resize(k)
		sg.resize(k)
		sb.resize(k)
		sn.resize(k)
		for i in range(pix.size()):
			var c: Color = pix[i]
			var best := 0
			var bd := 1e9
			for j in range(k):
				var e: Color = cent[j]
				var d := (c.r - e.r) * (c.r - e.r) * 0.3 + (c.g - e.g) * (c.g - e.g) * 0.59 + (c.b - e.b) * (c.b - e.b) * 0.11
				if d < bd:
					bd = d
					best = j
			lab[i] = best
			sr[best] += c.r
			sg[best] += c.g
			sb[best] += c.b
			sn[best] += 1
		for j in range(k):
			if sn[j] > 0:
				cent[j] = Color(sr[j] / sn[j], sg[j] / sn[j], sb[j] / sn[j])
	var small := Image.create(sw, sh, false, Image.FORMAT_RGBA8)
	for i in range(pix.size()):
		var c2: Color = cent[lab[i]]
		c2.a = 1.0
		small.set_pixel(i % sw, i / sw, c2)
	small.resize(W, H, Image.INTERPOLATE_NEAREST)
	small.save_png(ProjectSettings.globalize_path("res://" + a[1]))
	print("pixel scene ", a[1], " ", W, "x", H, " grid=", px, " colors=", k)
	quit()
