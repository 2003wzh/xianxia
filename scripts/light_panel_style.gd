# 轻薄风 UI 面板样式：半透明墨青渐变底 + 1px 淡金细线 + 内侧暗线 + 四角 AI 生图细线角饰
# 任意尺寸都清晰锐利，不再是厚重黑漆木框
class_name LightPanelStyle
extends StyleBox

var bg_top := Color(0.06, 0.10, 0.12, 0.78)
var bg_bottom := Color(0.03, 0.05, 0.07, 0.62)
var border := Color(0.92, 0.80, 0.52, 0.70)
var inner_line := Color(0.60, 0.92, 0.88, 0.14)
var glow := Color(0.55, 0.95, 0.90, 0.0)   # 悬停/激活时的外发光
var corner_tex: Texture2D
var corner_size := 22.0
var corner_mod := Color(1, 1, 1, 0.95)
var top_accent := Color(0.62, 0.96, 0.90, 0.55) # 顶边中段一抹亮青高光
var cut := 5.0 # 切角


static func make(pad_x := 14.0, pad_y := 10.0) -> LightPanelStyle:
	var s := LightPanelStyle.new()
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	s.corner_tex = AssetDB.tex("ui/corner.png")
	return s


func _shape(r: Rect2, inset: float) -> PackedVector2Array:
	var c := maxf(0.0, cut - inset * 0.5)
	var a := r.position + Vector2(inset, inset)
	var b := r.end - Vector2(inset, inset)
	return PackedVector2Array([
		Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c),
		Vector2(b.x - c, b.y), Vector2(a.x + c, b.y), Vector2(a.x, b.y - c), Vector2(a.x, a.y + c),
	])


func _draw(ci: RID, r: Rect2) -> void:
	var rs := RenderingServer
	if glow.a > 0.0:
		for i in range(3):
			var g := glow
			g.a = glow.a * (0.30 - i * 0.09)
			var gp := _shape(r.grow(2.0 + i * 2.0), 0.0)
			gp.append(gp[0])
			rs.canvas_item_add_polyline(ci, gp, PackedColorArray([g]), 2.0)
	# 竖直渐变底（八边形切角）
	var pts := _shape(r, 0.0)
	var cols := PackedColorArray()
	for p in pts:
		var t := clampf((p.y - r.position.y) / maxf(1.0, r.size.y), 0.0, 1.0)
		cols.append(bg_top.lerp(bg_bottom, t))
	rs.canvas_item_add_polygon(ci, pts, cols)
	# 外细金线 + 内侧暗青线
	var line := _shape(r, 0.5)
	line.append(line[0])
	rs.canvas_item_add_polyline(ci, line, PackedColorArray([border]), 1.0)
	if inner_line.a > 0.0 and r.size.x > 20 and r.size.y > 14:
		var il := _shape(r, 3.5)
		il.append(il[0])
		rs.canvas_item_add_polyline(ci, il, PackedColorArray([inner_line]), 1.0)
	# 顶边中段渐隐高光
	if top_accent.a > 0.0 and r.size.x > 40:
		var y := r.position.y + 0.5
		var x0 := r.position.x + r.size.x * 0.22
		var x1 := r.end.x - r.size.x * 0.22
		var xm := (x0 + x1) * 0.5
		var clear := Color(top_accent, 0.0)
		rs.canvas_item_add_polyline(ci, PackedVector2Array([Vector2(x0, y), Vector2(xm, y), Vector2(x1, y)]), PackedColorArray([clear, top_accent, clear]), 2.0)
	# 四角细线角饰（翻转复用同一张图）
	if corner_tex != null and r.size.x > corner_size * 2.2 and r.size.y > corner_size * 1.6:
		var cs := corner_size
		var tid := corner_tex.get_rid()
		var o := 1.0
		rs.canvas_item_add_texture_rect(ci, Rect2(r.position + Vector2(-o, -o), Vector2(cs, cs)), tid, false, corner_mod)
		rs.canvas_item_add_texture_rect(ci, Rect2(Vector2(r.end.x + o, r.position.y - o), Vector2(-cs, cs)), tid, false, corner_mod)
		rs.canvas_item_add_texture_rect(ci, Rect2(Vector2(r.position.x - o, r.end.y + o), Vector2(cs, -cs)), tid, false, corner_mod)
		rs.canvas_item_add_texture_rect(ci, Rect2(r.end + Vector2(o, o), Vector2(-cs, -cs)), tid, false, corner_mod)
