# 把一张近似无缝的「噪声类」贴图（土地、草地、沙地）做成四边无缝，不产生镜像对称感：
#   godot -s tools/seam_tile.gd -- in.png out.png 尺寸
# 做法：原图 T 平移半格得到 S（S 的四边就是 T 内部，天然连续，接缝跑到中间十字），
#       中间十字附近用 T 羽化覆盖掉 S 的接缝；最后色阶吸附成像素风。不适合砖缝规则的贴图。
extends SceneTree


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var im := Image.load_from_file(_p(a[0]))
	im.convert(Image.FORMAT_RGBA8)
	var n := int(a[2])
	im.resize(n, n, Image.INTERPOLATE_LANCZOS)
	var h := n / 2
	var out := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var band := float(n) * 0.18
	for y in range(n):
		for x in range(n):
			var s := im.get_pixel((x + h) % n, (y + h) % n)
			var t := im.get_pixel(x, y)
			var d := minf(absf(float(x) - h), absf(float(y) - h))
			var m := clampf(1.0 - d / band, 0.0, 1.0)
			m = m * m * (3.0 - 2.0 * m)
			var c := s.lerp(t, m)
			out.set_pixel(x, y, Color(snappedf(c.r, 1.0 / 24.0), snappedf(c.g, 1.0 / 24.0), snappedf(c.b, 1.0 / 24.0), 1.0))
	out.save_png(_p(a[1]))
	print("seam tile ", a[1], " ", out.get_size())
	quit()


func _p(s: String) -> String:
	return s if s.is_absolute_path() else ProjectSettings.globalize_path("res://" + s)
