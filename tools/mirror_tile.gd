# 把一张近似无缝的贴图缩放后做 2×2 镜像拼接，保证四边绝对无缝：godot -s tools/mirror_tile.gd -- in.png out.png 半边尺寸
extends SceneTree

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var im := Image.load_from_file(ProjectSettings.globalize_path("res://" + a[0]))
	im.convert(Image.FORMAT_RGBA8)
	var n := int(a[2])
	im.resize(n, n, Image.INTERPOLATE_LANCZOS)
	var out := Image.create(n * 2, n * 2, false, Image.FORMAT_RGBA8)
	out.blit_rect(im, Rect2i(0, 0, n, n), Vector2i(0, 0))
	var fx := im.duplicate()
	fx.flip_x()
	out.blit_rect(fx, Rect2i(0, 0, n, n), Vector2i(n, 0))
	var fy := im.duplicate()
	fy.flip_y()
	out.blit_rect(fy, Rect2i(0, 0, n, n), Vector2i(0, n))
	var fxy := fx.duplicate()
	fxy.flip_y()
	out.blit_rect(fxy, Rect2i(0, 0, n, n), Vector2i(n, n))
	out.save_png(ProjectSettings.globalize_path("res://" + a[1]))
	print("mirror tile ", a[1], " ", out.get_size())
	quit()
