# 仙城行人 / 掌柜 / 守卫：沿路线来回走动或原地站立，玩家走近时冒出一句闲话气泡
class_name TownNPC
extends Node2D

var outfit := ""
var tint := Color.WHITE
var route: Array[Vector2] = []
var speed := 46.0
var lines: Array = []
var title := ""
var face := "down"

var _idx := 0
var _dir_step := 1
var _pause := 0.0
var _walk_clock := 0.0
var _idle_clock := 0.0
var _flip := false
var _bubble := ""
var _bubble_t := 0.0
var _bubble_cd := 0.0
var _stage: Node2D


func setup(stage: Node2D, p_outfit: String, p_tint: Color, p_route: Array[Vector2], p_lines: Array, p_title := "", p_speed := 46.0) -> void:
	_stage = stage
	outfit = p_outfit
	tint = p_tint
	route = p_route
	lines = p_lines
	title = p_title
	speed = p_speed
	position = route[0]
	_idx = 0
	_pause = randf_range(0.0, 2.0)
	_bubble_cd = randf_range(0.4, 2.0)
	_idle_clock = randf() * 4.0


func _process(delta: float) -> void:
	_idle_clock += delta
	var moving := false
	if route.size() > 1:
		if _pause > 0.0:
			_pause -= delta
		else:
			var tgt: Vector2 = route[_idx]
			var to := tgt - position
			var step := speed * delta
			if to.length() <= step:
				position = tgt
				_pause = randf_range(0.6, 2.8)
				if _idx + _dir_step >= route.size() or _idx + _dir_step < 0:
					_dir_step = -_dir_step
				_idx += _dir_step
			else:
				var v := to.normalized()
				position += v * step
				moving = true
				if absf(v.x) > absf(v.y) * 1.2:
					face = "side"
					_flip = v.x < 0.0
				else:
					face = "down" if v.y > 0.0 else "up"
	if moving:
		_walk_clock += delta
	else:
		_walk_clock = 0.0

	# 闲话气泡：玩家走近才说，免得满街都在冒字
	_bubble_cd -= delta
	if _bubble_t > 0.0:
		_bubble_t -= delta
	elif _bubble_cd <= 0.0 and not lines.is_empty() and _stage != null:
		var pl = _stage.get("player")
		if pl != null and is_instance_valid(pl) and (pl as Node2D).global_position.distance_to(global_position) < 190.0:
			_bubble = String(lines[randi() % lines.size()])
			_bubble_t = 3.6
			_bubble_cd = randf_range(7.0, 13.0)
		else:
			_bubble_cd = 0.8
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 14.0, Color(0.03, 0.04, 0.06, 0.34))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var act := "walk" if _walk_clock > 0.0 else "idle"
	var info := AssetDB.char_sheet_info(act, face, outfit)
	var tex: Texture2D = info["tex"]
	if tex != null:
		var n := maxi(1, int(info["n"]))
		var fr := (int(_walk_clock * 7.5) if act == "walk" else int(_idle_clock * 2.2)) % n
		var cw := float(info["cw"])
		var ch := float(info["ch"])
		var sx := -1.0 if (String(info["dir"]) == "side" and _flip) else 1.0
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(sx, 1.0))
		draw_texture_rect_region(tex, Rect2(-cw * 0.5, -ch + 2.0, cw, ch), Rect2(fr * cw, 0, cw, ch), tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var fnt: Font = AssetDB.font_sans
	if fnt == null:
		return
	var pl = _stage.get("player") if _stage != null else null
	var near: bool = pl != null and is_instance_valid(pl) and (pl as Node2D).global_position.distance_to(global_position) < 230.0
	if title != "" and near:
		var tw := fnt.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string_outline(fnt, Vector2(-tw * 0.5, -92), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0.10, 0.08, 0.06, 0.85))
		draw_string(fnt, Vector2(-tw * 0.5, -92), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.98, 0.86, 0.56))
	if _bubble_t > 0.0 and _bubble != "":
		var a := clampf(_bubble_t / 0.3, 0.0, 1.0) * clampf((3.6 - _bubble_t) / 0.2, 0.0, 1.0)
		var sz := fnt.get_string_size(_bubble, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		var top := -112.0 if title != "" else -100.0
		var r := Rect2(-sz.x * 0.5 - 9, top - 22, sz.x + 18, 28)
		draw_rect(r, Color(0.97, 0.94, 0.86, 0.94 * a))
		draw_rect(r, Color(0.16, 0.12, 0.09, 0.9 * a), false, 2.0)
		var tri := PackedVector2Array([Vector2(-6, r.end.y), Vector2(6, r.end.y), Vector2(0, r.end.y + 7)])
		draw_colored_polygon(tri, Color(0.97, 0.94, 0.86, 0.94 * a))
		draw_string(fnt, Vector2(-sz.x * 0.5, top - 3), _bubble, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.16, 0.12, 0.09, a))
