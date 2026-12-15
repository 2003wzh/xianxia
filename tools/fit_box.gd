# 等比缩放装进固定画布并居中（透明底）：godot -s tools/fit_box.gd -- 宽 高 a.png [b.png ...]（原地覆盖）
# 放得下就不缩放（只补边），保持像素硬边；必须缩小时缩完把 alpha 二值化，不留半透明毛边。
extends SceneTree


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var bw := int(a[0])
	var bh := int(a[1])
	for i in range(2, a.size()):
		var p := ProjectSettings.globalize_path("res://" + String(a[i]))
		var im := Image.load_from_file(p)
		im.convert(Image.FORMAT_RGBA8)
		var k := minf(float(bw) / im.get_width(), float(bh) / im.get_height())
		if k < 1.0:
			var nw0 := maxi(1, int(round(im.get_width() * k)))
			var nh0 := maxi(1, int(round(im.get_height() * k)))
			im.resize(nw0, nh0, Image.INTERPOLATE_LANCZOS)
			for y in range(nh0):
				for x in range(nw0):
					var c: Color = im.get_pixel(x, y)
					c.a = 1.0 if c.a >= 0.5 else 0.0
					im.set_pixel(x, y, c)
		var nw := im.get_width()
		var nh := im.get_height()
		var out := Image.create(bw, bh, false, Image.FORMAT_RGBA8)
		out.fill(Color(0, 0, 0, 0))
		out.blit_rect(im, Rect2i(0, 0, nw, nh), Vector2i((bw - nw) / 2, (bh - nh) / 2))
		out.save_png(p)
		print("fit ", a[i], " ", out.get_size())
	quit()
