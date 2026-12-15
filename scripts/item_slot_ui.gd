# 高清极简暗墨细金线物品格控件：支持完全自由拖拽换位、右键快捷使用/搜刮、冷却遮罩与悬停详情
class_name ItemSlotUI
extends Panel

signal slot_clicked(container_name: String, slot_idx: int, button_index: int)
signal slot_hovered(item: Dictionary, global_rect: Rect2)
signal slot_unhovered()

var container_name := "hotbar"
var slot_idx := 0
var hotkey_text := ""
var external_loot_ref: Array = []

var _item: Dictionary = {}
var _is_hover := false
var paper := false  # 纸墨页面内：AI 墨框纸格子 + 墨色角标


func setup_slot(c_name: String, idx: int, hk := "", slot_px := 54) -> void:
	container_name = c_name
	slot_idx = idx
	hotkey_text = hk
	custom_minimum_size = Vector2(slot_px, slot_px)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(func():
		_is_hover = true
		queue_redraw()
		if not _item.is_empty():
			slot_hovered.emit(_item, get_global_rect())
	)
	mouse_exited.connect(func():
		_is_hover = false
		queue_redraw()
		slot_unhovered.emit()
	)


func set_item_data(item_or_null, ext_loot: Array = []) -> void:
	external_loot_ref = ext_loot
	if item_or_null == null or typeof(item_or_null) != TYPE_DICTIONARY:
		_item = {}
	else:
		_item = item_or_null
	queue_redraw()


# 隐藏的格子（未打开的页面里）不跑每帧逻辑
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_ENTER_TREE:
		set_process(is_visible_in_tree())


func _process(_delta: float) -> void:
	var _pp := Time.get_ticks_usec()
	_process_impl(_delta)
	PerfProbe.add("格子逻辑", _pp)


func _process_impl(_delta: float) -> void:
	if not _item.is_empty() and GameState.cooldowns.has(int(_item.get("uid", -1))):
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT or event.double_click:
			slot_clicked.emit(container_name, slot_idx, MOUSE_BUTTON_RIGHT)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT and container_name == "hotbar":
			# 单击底部快捷栏也可直接触发，同时保留拖拽能力
			pass


func _get_drag_data(_at_position: Vector2):
	if _item.is_empty():
		return null
	var preview := Control.new()
	var icon := TextureRect.new()
	icon.texture = AssetDB.icon_tex(String(_item.get("icon", "")))
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.size = Vector2(40, 40)
	icon.position = Vector2(-20, -20)
	preview.add_child(icon)
	set_drag_preview(preview)
	slot_unhovered.emit()
	return {
		"container": container_name,
		"index": slot_idx,
		"loot_ref": external_loot_ref,
	}


func _can_drop_data(_at_position: Vector2, data) -> bool:
	if typeof(data) != TYPE_DICTIONARY or not data.has("container"):
		return false
	if container_name == "weapon":
		var src_arr := GameState.get_container_array(String(data["container"]), data.get("loot_ref", []))
		var idx := int(data["index"])
		if idx >= 0 and idx < src_arr.size() and src_arr[idx] != null:
			return src_arr[idx].get("kind") == "weapon"
		return false
	return true


func _drop_data(_at_position: Vector2, data) -> void:
	var src_c := String(data["container"])
	var src_i := int(data["index"])
	var loot_arr: Array = external_loot_ref if not external_loot_ref.is_empty() else data.get("loot_ref", [])
	GameState.swap_slots(src_c, src_i, container_name, slot_idx, loot_arr)


func _draw() -> void:
	var _pp := Time.get_ticks_usec()
	_draw_impl()
	PerfProbe.add("格子绘制", _pp)


func _draw_impl() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if paper:
		_draw_paper()
		return
	# 1. 暗墨磨砂底色（空槽极简克制，绝不画丑锁头和死工具灰影！）
	var bg_col := Color(0.08, 0.09, 0.12, 0.88) if _item.is_empty() else Color(0.11, 0.13, 0.17, 0.94)
	if _is_hover:
		bg_col = bg_col.lightened(0.10)
	# 轻薄风格子：半透明墨青渐变 + 切角细线
	var slot_tex: Texture2D = null
	var c := 4.0
	var oct := PackedVector2Array([Vector2(c, 0), Vector2(size.x - c, 0), Vector2(size.x, c), Vector2(size.x, size.y - c), Vector2(size.x - c, size.y), Vector2(c, size.y), Vector2(0, size.y - c), Vector2(0, c)])
	# 水墨格：AI 浓墨方格 + 干笔银灰墨边
	var ink_slot := AssetDB.tex("ui/hb_slot.png")
	if ink_slot != null:
		draw_texture_rect(ink_slot, Rect2(Vector2.ZERO, size), false, Color(1.25, 1.2, 1.1, 0.96) if _is_hover else Color(1, 1, 1, 0.92))
	else:
		draw_polygon(oct, PackedColorArray([bg_col]))

	# 2. 1px 细金/品阶线框
	var border_col := Color(0.32, 0.29, 0.24, 0.72)
	if not _item.is_empty():
		var r_idx := clampi(int(_item.get("rarity", 0)), 0, 4)
		border_col = GameData.RARITY_COLORS[r_idx]
		border_col.a = 0.85
		# 底部淡淡的品阶内辉光条
		draw_rect(Rect2(1, size.y - 3, size.x - 2, 2), Color(border_col.r, border_col.g, border_col.b, 0.45))
	if _is_hover:
		border_col = Color(0.92, 0.78, 0.46, 1.0)
	# 品阶：底部一笔彩墨（空格不画框，墨格本身即是框）
	if not _item.is_empty():
		draw_line(Vector2(7, size.y - 6), Vector2(size.x - 7, size.y - 6), Color(border_col, 0.75), 2.0, true)
	if _is_hover:
		draw_rect(Rect2(4, 4, size.x - 8, size.y - 8), Color(0.95, 0.88, 0.70, 0.55), false, 1.5)

	# 3. 物品像素图标（保持最近邻锐利像素，居中留呼吸感）
	if not _item.is_empty():
		var tex := AssetDB.icon_tex(String(_item.get("icon", "")))
		if tex != null:
			var pad := 8.0
			var box := size - Vector2(pad * 2.0, pad * 2.0)
			var tsz := tex.get_size()
			var sc := minf(box.x / maxf(1.0, tsz.x), box.y / maxf(1.0, tsz.y))
			sc = minf(sc, 1.35)
			var dsz := (tsz * sc).round()
			var dpos := ((size - dsz) * 0.5).round()
			draw_texture_rect(tex, Rect2(dpos, dsz), false)

		# 法脉角标与重数 / 玉简标识
		var fnt := AssetDB.font_sans
		var kind := String(_item.get("kind", ""))
		if fnt != null and (kind == "skill" or kind == "skill_slip" or kind == "mind_slip"):
			var sc_id := String(_item.get("school", "rogue"))
			var sc_d: Dictionary = GameData.SCHOOLS.get(sc_id, GameData.SCHOOLS["rogue"])
			var sc_c: Color = sc_d["color"]
			var tag_txt := "心" if kind == "mind_slip" else String(sc_d["short"])
			draw_string_outline(fnt, Vector2(size.x - 16, 14), tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 2, Color(0.04, 0.05, 0.07, 0.95))
			draw_string(fnt, Vector2(size.x - 16, 14), tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, sc_c)
			if kind == "skill":
				var lv := clampi(int(_item.get("level", 1)), 1, 3)
				var lv_s: String = ["一", "二", "三"][lv - 1]
				draw_string_outline(fnt, Vector2(4, size.y - 5), lv_s, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 8, 11, 3, Color(0.04, 0.05, 0.07, 0.95))
				draw_string(fnt, Vector2(4, size.y - 5), lv_s, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 8, 11, Color(0.96, 0.86, 0.56))
			else:
				draw_string_outline(fnt, Vector2(4, size.y - 5), "简", HORIZONTAL_ALIGNMENT_RIGHT, size.x - 8, 10, 3, Color(0.04, 0.05, 0.07, 0.95))
				draw_string(fnt, Vector2(4, size.y - 5), "简", HORIZONTAL_ALIGNMENT_RIGHT, size.x - 8, 10, Color(0.92, 0.78, 0.45))

		# 堆叠数量
		var cnt := int(_item.get("count", 1))
		if fnt != null and cnt > 1:
			var c_str := str(cnt)
			draw_string_outline(fnt, Vector2(4, size.y - 5), c_str, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 8, 12, 3, Color(0.04, 0.05, 0.07, 0.95))
			draw_string(fnt, Vector2(4, size.y - 5), c_str, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 8, 12, Color(0.95, 0.93, 0.88))

		# 冷却遮罩
		var uid := int(_item.get("uid", -1))
		if GameState.cooldowns.has(uid):
			var left := float(GameState.cooldowns[uid])
			var total := maxf(0.1, float(_item.get("cd", 1.0)))
			var ratio := clampf(left / total, 0.0, 1.0)
			draw_rect(Rect2(1, size.y * (1.0 - ratio), size.x - 2, size.y * ratio), Color(0.03, 0.04, 0.06, 0.76))
			if fnt != null:
				draw_string_outline(fnt, Vector2(0, size.y * 0.5 + 5), "%.1f" % left, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, 2, Color(0, 0, 0, 0.9))
				draw_string(fnt, Vector2(0, size.y * 0.5 + 5), "%.1f" % left, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, Color(0.96, 0.86, 0.56))

	# 4. 左上角极简快捷键角标
	if not hotkey_text.is_empty() and AssetDB.font_sans != null:
		# 左上角小键帽
		var kf: Font = AssetDB.font_bold if AssetDB.font_bold != null else AssetDB.font_sans
		var kw := kf.get_string_size(hotkey_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var kr := Rect2(1, 1, maxf(15.0, kw + 8.0), 15)
		var kt := AssetDB.tex("ui/hb_key.png")
		if kt != null:
			draw_texture_rect(kt, kr, false, Color(1, 1, 1, 0.95))
		else:
			draw_rect(kr, Color(0.05, 0.05, 0.05, 0.9))
		draw_string(kf, Vector2(kr.position.x + (kr.size.x - kw) * 0.5, 12), hotkey_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.98, 0.96, 0.92))


# 纸墨格子：AI 干笔墨框 + 品阶色墨点 + 墨色角标，物品像素图标在宣纸上更鲜明
func _draw_paper() -> void:
	var st := AssetDB.tex("ui/pg_slot.png")
	if st != null:
		draw_texture_rect(st, Rect2(Vector2.ZERO, size), false, Color(0.92, 0.88, 0.80) if _is_hover else Color.WHITE)
	if _is_hover:
		draw_rect(Rect2(3, 3, size.x - 6, size.y - 6), Color(0.68, 0.15, 0.11, 0.55), false, 2.0)
	if _item.is_empty():
		return
	var r_idx := clampi(int(_item.get("rarity", 0)), 0, 4)
	var rc: Color = GameData.RARITY_COLORS[r_idx]
	rc = Color.from_hsv(rc.h, clampf(rc.s * 1.2, 0.35, 1.0), 0.55)
	# 品阶：右下角一抹墨点
	draw_circle(Vector2(size.x - 8, size.y - 8), 3.5, rc)
	draw_line(Vector2(6, size.y - 5), Vector2(size.x * 0.45, size.y - 5), Color(rc, 0.85), 2.0, true)
	var tex := AssetDB.icon_tex(String(_item.get("icon", "")))
	if tex != null:
		var pad := 8.0
		var box := size - Vector2(pad * 2.0, pad * 2.0)
		var tsz := tex.get_size()
		var sc := minf(minf(box.x / maxf(1.0, tsz.x), box.y / maxf(1.0, tsz.y)), 1.35)
		var dsz := (tsz * sc).round()
		draw_texture_rect(tex, Rect2(((size - dsz) * 0.5).round(), dsz), false)
	var fnt := AssetDB.font_bold if AssetDB.font_bold != null else AssetDB.font_sans
	var kind := String(_item.get("kind", ""))
	if fnt != null and (kind == "skill" or kind == "skill_slip" or kind == "mind_slip"):
		var sc_d: Dictionary = GameData.SCHOOLS.get(String(_item.get("school", "rogue")), GameData.SCHOOLS["rogue"])
		var scc: Color = sc_d["color"]
		var tag := "心" if kind == "mind_slip" else String(sc_d["short"])
		draw_circle(Vector2(size.x - 11, 11), 7.5, Color.from_hsv(scc.h, clampf(scc.s * 1.2, 0.5, 1.0), 0.55))
		draw_string(fnt, Vector2(size.x - 17, 15), tag, HORIZONTAL_ALIGNMENT_CENTER, 12, 10, Color(1, 0.97, 0.92))
	if fnt != null and (_item.get("kind", "") != "" and int(_item.get("count", 1)) > 1):
		var cs := str(int(_item.get("count", 1)))
		draw_string(fnt, Vector2(4, size.y - 7), cs, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 16, 12, Color(0.12, 0.11, 0.10))
	if hotkey_text != "" and fnt != null:
		draw_string(fnt, Vector2(5, 14), hotkey_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.38, 0.35, 0.31))
