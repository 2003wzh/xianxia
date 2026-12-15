# 把一张「多物件横排」像素图按透明列拆成单件：godot -s tools/split_props.gd -- in.png 输出前缀 名1 名2 ...
# 例：split_props.gd -- assets/world/sect/outer_chores_set.png assets/world/sect/outer_chore_ firewood vat basket buckets brooms sack
# 物件个数需与名字个数一致；每件裁到实心包围盒，四周留 1px 透明边
extends SceneTree


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var im := Image.load_from_file(_p(a[0]))
	im.convert(Image.FORMAT_RGBA8)
	var prefix := String(a[1])
	var names := a.slice(2)
	var w := im.get_width()
	var h := im.get_height()
	var spans: Array = []
	var start := -1
	for x in range(w + 1):
		var on := false
		if x < w:
			for y in range(h):
				if im.get_pixel(x, y).a > 0.5:
					on = true
					break
		if on and start < 0:
			start = x
		elif not on and start >= 0:
			spans.append(Vector2i(start, x))
			start = -1
	# 合并过窄的碎片到相邻物件
	var merged: Array = []
	for s in spans:
		var sp: Vector2i = s
		if not merged.is_empty() and (sp.y - sp.x < 6 or sp.x - (merged[-1] as Vector2i).y < 3):
			merged[-1] = Vector2i((merged[-1] as Vector2i).x, sp.y)
		else:
			merged.append(sp)
	if merged.size() != names.size():
		push_error("找到 %d 个物件，名字有 %d 个" % [merged.size(), names.size()])
		quit(1)
		return
	for i in range(merged.size()):
		var sp: Vector2i = merged[i]
		var reg := im.get_region(Rect2i(sp.x, 0, sp.y - sp.x, h))
		var used := reg.get_used_rect()
		reg = reg.get_region(used)
		var out := Image.create(reg.get_width() + 2, reg.get_height() + 2, false, Image.FORMAT_RGBA8)
		out.fill(Color(0, 0, 0, 0))
		out.blit_rect(reg, Rect2i(Vector2i.ZERO, reg.get_size()), Vector2i(1, 1))
		var op := prefix + String(names[i]) + ".png"
		out.save_png(_p(op))
		print("split ", op, " ", out.get_size())
	quit()


func _p(s: String) -> String:
	return s if s.is_absolute_path() else ProjectSettings.globalize_path("res://" + s)
