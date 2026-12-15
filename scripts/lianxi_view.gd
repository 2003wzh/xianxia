# 敛息藏境 · 左栏气息图：打坐插画 + 两圈气息
#   金色虚线大圈 —— 真实境界的气息（只有自己知道）
#   墨青/朱砂实圈 —— 外人神识所见的气息，随示人境界收缩，缓缓呼吸
class_name LianxiView
extends Control

var _art: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art = AssetDB.tex("ui/lianxi_art.png")
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nvoid fragment(){ vec4 c = texture(TEXTURE, UV); vec2 q = abs(UV - 0.5) * 2.0; float e = max(q.x * 0.95, q.y); c.a *= 1.0 - smoothstep(0.70, 1.0, e); COLOR = c; }"
	var tr := TextureRect.new()
	tr.texture = _art
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = sh
	tr.material = m
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.show_behind_parent = true
	add_child(tr)


func _process(_d: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


static func aura_r(idx: int) -> float:
	return minf(150.0, 42.0 + 30.0 * float(idx + 1))


func _ink_ring(c: Vector2, r: float, col: Color, w: float, t: float, wob: float) -> void:
	var pts := PackedVector2Array()
	var n := 72
	for i in range(n + 1):
		var a := TAU * float(i) / float(n)
		var rr := r + sin(a * 3.0 + t * 1.3) * wob + sin(a * 7.0 - t * 0.9) * wob * 0.45
		pts.append(c + Vector2(cos(a), sin(a) * 0.92) * rr)
	draw_polyline(pts, col, w, true)


func _dashed(c: Vector2, r: float, col: Color, t: float) -> void:
	var segs := 28
	for i in range(segs):
		var a0 := TAU * float(i) / float(segs) + t * 0.12
		draw_arc(c, r, a0, a0 + TAU / float(segs) * 0.55, 6, col, 1.6, true)


func _draw() -> void:
	var t := Time.get_ticks_msec() * 0.001
	var c := Vector2(size.x * 0.5, size.y * 0.555)   # 插画丹田的光点处
	var true_i := GameState.realm_idx
	var shown := GameState.shown_realm()
	var hiding := GameState.concealing()
	var rt := aura_r(true_i)
	var rs := aura_r(shown)
	# 真境：金色虚线（自己可见）
	_dashed(c, rt, Color(0.80, 0.62, 0.26, 0.55 if hiding else 0.85), t)
	# 外人所见：呼吸的墨圈
	var br := 0.5 + 0.5 * sin(t * (1.4 if hiding else 2.2))
	var col := Color(0.20, 0.42, 0.40) if hiding else Color(0.86, 0.62, 0.22)
	if GameState.conceal_on and GameState.conceal_broken:
		col = Color(0.70, 0.16, 0.12)
	for k in range(3):
		var kk := float(k)
		_ink_ring(c, rs - kk * 7.0 + br * 4.0, Color(col, 0.55 - kk * 0.15), 3.0 - kk * 0.8, t + kk, 2.6)
	# 敛息时：气丝向内收（从真境圈螺旋流向示人圈）
	if hiding:
		for i in range(10):
			var ph := fposmod(t * 0.35 + float(i) / 10.0, 1.0)
			var a := TAU * float(i) / 10.0 + t * 0.4
			var r := lerpf(rt + 10.0, rs, ph)
			var p := c + Vector2(cos(a + ph * 1.6), sin(a + ph * 1.6) * 0.92) * r
			draw_circle(p, 2.4 * (1.0 - ph) + 0.8, Color(0.86, 0.70, 0.36, 0.75 * (1.0 - ph)))
	# 底部两行：真境 / 示人
	var f: Font = AssetDB.font_brush if AssetDB.font_brush != null else AssetDB.font_sans
	var y := size.y - 34.0
	draw_string(f, Vector2(0, y), "真境  " + GameState.realm_text(true_i), HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Color(0.58, 0.44, 0.16))
	var st := "示人  " + GameState.realm_text(shown)
	if GameState.conceal_on and GameState.conceal_broken:
		st = "藏锋已露"
	draw_string(f, Vector2(0, y + 24), st, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Color(0.68, 0.15, 0.11) if GameState.conceal_on else Color(0.38, 0.35, 0.31))
