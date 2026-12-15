# 水墨小舆图：圆形宣纸地图随身移动，撤离古阵常驻边缘指向，活物只在神识范围内显形
class_name HudMinimap
extends Control

var world: WorldStage
const R := 76.0            # 地图圆半径（像素）
const WORLD_R := 980.0     # 圆内显示的世界半径
var sense_text := ""
var sense_col := Color(0.86, 0.84, 0.78)
var _paper: Texture2D


func _ready() -> void:
	custom_minimum_size = Vector2(R * 2 + 16, R * 2 + 16)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_d: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if world == null or not is_instance_valid(world.player):
		return
	var c := size * 0.5
	var pp := world.player.global_position
	var k := R / WORLD_R
	# 1. 墨底 + 圆形贴图（多边形 UV 采样烘焙好的地形小图）
	draw_circle(c, R + 2.0, Color(0.06, 0.07, 0.07, 0.72))
	if world.minimap_tex != null:
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		var cols := PackedColorArray()
		var mw := float(world.map_w * WorldStage.TS)
		var mh := float(world.map_h * WorldStage.TS)
		for i in range(48):
			var a := TAU * i / 48.0
			var off := Vector2(cos(a), sin(a)) * R
			pts.append(c + off)
			var wp := pp + off / k
			uvs.append(Vector2(wp.x / mw, wp.y / mh))
			cols.append(Color(1, 1, 1, 0.92))
		draw_polygon(pts, cols, uvs, world.minimap_tex)
	# 2. 神识所及之圈
	var sr := world.sense_radius() * k
	if sr < R:
		draw_arc(c, sr, 0.0, TAU, 48, Color(0.30, 0.62, 0.62, 0.55), 1.2, true)
	var vr := world.vision_radius() * k
	if vr < R:
		draw_arc(c, vr, 0.0, TAU, 40, Color(0.98, 0.96, 0.90, 0.28), 1.0, true)
	# 3. 交互点：撤离古阵常驻（超出则贴边），宝箱/灵草仅在神识内
	for it in world.get_interactables():
		if bool(it.get("removed", false)):
			continue
		var kind := String(it.get("kind", ""))
		var wp: Vector2 = it["pos"]
		var off := (wp - pp) * k
		if kind == "extract_array":
			var on_edge := off.length() > R - 8.0
			if on_edge:
				off = off.normalized() * (R - 8.0)
			_diamond(c + off, 6.0 if not on_edge else 5.0, Color(0.30, 0.86, 0.74))
		elif kind == "loot_box" or kind == "herb":
			if wp.distance_to(pp) > world.sense_radius() or off.length() > R - 4.0:
				continue
			var lc := Color(0.92, 0.74, 0.32) if kind == "loot_box" else Color(0.52, 0.80, 0.46)
			draw_rect(Rect2(c + off - Vector2(2.5, 2.5), Vector2(5, 5)), lc)
	# 4. 神识感知到的活物
	var n_cult := 0
	var best_ri := -1
	var any_unknown := false
	var beasts := 0
	for s in world.sensed_combatants():
		var off2 := ((s["pos"] as Vector2) - pp) * k
		if off2.length() > R - 4.0:
			off2 = off2.normalized() * (R - 4.0)
		var col: Color = s["col"]
		var nd: Node = s["node"]
		var big: bool = nd.get("is_boss") == true
		draw_circle(c + off2, 4.5 if big else 3.0, col)
		if bool(s["unknown"]):
			draw_arc(c + off2, 6.0, 0.0, TAU, 12, Color(col, 0.8), 1.2, true)
		if bool(s["beast"]):
			beasts += 1
		else:
			n_cult += 1
			best_ri = maxi(best_ri, int(nd.get("realm_idx")))
			any_unknown = any_unknown or bool(s["unknown"])
	# 5. 自身：白色笔锋箭头指向朝向
	var fd: Vector2 = world.player.move_facing_dir if world.player.move_facing_dir.length() > 0.1 else Vector2.DOWN
	var a0 := fd.angle()
	var tri := PackedVector2Array([c + Vector2.from_angle(a0) * 7.0, c + Vector2.from_angle(a0 + 2.5) * 5.0, c + Vector2.from_angle(a0 - 2.5) * 5.0])
	draw_colored_polygon(tri, Color(1, 0.99, 0.95))
	# 6. 墨圈画框
	var ring := AssetDB.tex("ui/map_ring.png")
	if ring != null:
		draw_texture_rect(ring, Rect2(c - Vector2(R + 12, R + 12), Vector2(R + 12, R + 12) * 2.0), false)
	# 神识摘要（供 HUD 文本使用）
	if n_cult == 0 and beasts == 0:
		sense_text = "神识所及 · 四下无人"
		sense_col = Color(0.80, 0.86, 0.82)
	else:
		var parts := []
		if n_cult > 0:
			var strongest := "？？？" if any_unknown else GameData.realm_label_for_player(best_ri)
			parts.append("修士 %d · 最强 %s" % [n_cult, strongest])
		if beasts > 0:
			parts.append("妖兽 %d" % beasts)
		sense_text = "神识所及 · " + "  ".join(parts)
		var hot := any_unknown or (best_ri >= 0 and best_ri > GameState.realm_idx)
		sense_col = Color(1.0, 0.50, 0.42) if hot else Color(0.80, 0.86, 0.82)


func _diamond(p: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, Color(0.02, 0.05, 0.05, 0.9), 1.2)
