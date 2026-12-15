# 竖向无缝：缩到 w × h/2 后与自身上下翻转拼接：godot -s tools/vstack_tile.gd -- in.png out.png w h
extends SceneTree

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var im := Image.load_from_file(ProjectSettings.globalize_path("res://" + a[0]))
	im.convert(Image.FORMAT_RGBA8)
	var w := int(a[2])
	var h := int(a[3])
	im.resize(w, h / 2, Image.INTERPOLATE_LANCZOS)
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	out.blit_rect(im, Rect2i(0, 0, w, h / 2), Vector2i(0, 0))
	var f := im.duplicate()
	f.flip_y()
	out.blit_rect(f, Rect2i(0, 0, w, h / 2), Vector2i(0, h / 2))
	out.save_png(ProjectSettings.globalize_path("res://" + a[1]))
	print("vstack ", a[1], " ", out.get_size())
	quit()
