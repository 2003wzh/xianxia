# 把一组图片拼成一张浅底预览图：godot -s tools/contact_sheet.gd -- out.png a.png b.png ...
extends SceneTree

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var out_p: String = a[0]
	var ims: Array[Image] = []
	for i in range(1, a.size()):
		var im := Image.load_from_file(ProjectSettings.globalize_path("res://" + a[i]))
		im.convert(Image.FORMAT_RGBA8)
		ims.append(im)
	var W := 1600
	var x := 8
	var y := 8
	var row_h := 0
	var places: Array = []
	for im in ims:
		if x + im.get_width() > W - 8:
			x = 8
			y += row_h + 10
			row_h = 0
		places.append(Vector2i(x, y))
		x += im.get_width() + 10
		row_h = maxi(row_h, im.get_height())
	var canvas := Image.create(W, y + row_h + 8, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0.42, 0.45, 0.40))
	for i in range(ims.size()):
		canvas.blend_rect(ims[i], Rect2i(Vector2i.ZERO, ims[i].get_size()), places[i])
	canvas.save_png(ProjectSettings.globalize_path("res://" + out_p))
	print("sheet ", canvas.get_size())
	quit()
