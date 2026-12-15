# 按色相换色（次峰模板屋顶换成各峰主题色）：
#   godot -s tools/recolor_hue.gd -- in.png out.png 目标色hex [源色相下限=0.50] [源色相上限=0.66] [最低饱和度=0.22]
# 只改源色相区间内、饱和度够的像素（天青屋顶），保留每个像素原有的明暗层次；墨线、白玉、金饰不动。
# 例：青莲峰 2fae7a  紫霄峰 8a4fd0  霜天峰 bfe6ff  丹霞峰 d8452e  玄冥峰 2d4fa0  磐石峰 b07a3c
extends SceneTree


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var im := Image.load_from_file(_p(a[0]))
	im.convert(Image.FORMAT_RGBA8)
	var tgt := Color.html(String(a[2]))
	var h0 := float(a[3]) if a.size() > 3 else 0.50
	var h1 := float(a[4]) if a.size() > 4 else 0.66
	var smin := float(a[5]) if a.size() > 5 else 0.22
	var n := 0
	for y in range(im.get_height()):
		for x in range(im.get_width()):
			var c := im.get_pixel(x, y)
			if c.a < 0.5 or c.s < smin or c.h < h0 or c.h > h1 or c.v < 0.12:
				continue
			# 明度按目标色重新映射：保留相对明暗，整体向目标色明度靠拢
			var v := clampf(c.v * (0.55 + 0.45 * tgt.v / 0.75), 0.0, 1.0)
			var s := clampf(c.s * (tgt.s / 0.6), 0.0, 1.0)
			im.set_pixel(x, y, Color.from_hsv(tgt.h, s, v, c.a))
			n += 1
	im.save_png(_p(a[1]))
	print("recolor ", a[1], " 改色像素 ", n)
	quit()


func _p(s: String) -> String:
	return s if s.is_absolute_path() else ProjectSettings.globalize_path("res://" + s)
