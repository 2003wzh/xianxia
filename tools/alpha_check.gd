# 检查一张图四角与整体的透明像素比例：godot -s tools/alpha_check.gd -- a.png ...
extends SceneTree

func _init() -> void:
	for p in OS.get_cmdline_user_args():
		var im := Image.load_from_file(ProjectSettings.globalize_path("res://" + p))
		im.convert(Image.FORMAT_RGBA8)
		var w := im.get_width()
		var h := im.get_height()
		var clear := 0
		var n := 0
		for y in range(0, h, 4):
			for x in range(0, w, 4):
				n += 1
				if im.get_pixel(x, y).a < 0.1:
					clear += 1
		print("%s 角落a=%.2f 透明占比 %d%%" % [p.get_file(), im.get_pixel(2, 2).a, int(100.0 * clear / n)])
	quit()
