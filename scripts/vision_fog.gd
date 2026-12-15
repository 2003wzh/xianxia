# 林中视野迷雾 + 神识感知标记 + 屏外敌踪 + 濒死墨晕
# 夹在场景与 HUD 之间的一层：视野外被水墨雾气吞没，雾中的活物只剩神识涟漪
class_name VisionFog
extends CanvasLayer

var world: WorldStage
var hud: HudUI

var _fog: ColorRect
var _fog_mat: ShaderMaterial
var _vig: ColorRect
var _vig_mat: ShaderMaterial
var _marks: Control
var _sensed: Array = []
var _fog_amt := 0.0

const FOG_SHADER := """
shader_type canvas_item;
uniform vec2 center = vec2(640.0, 360.0);
uniform vec2 screen_size = vec2(1280.0, 720.0);
uniform float r0 = 330.0;
uniform float r1 = 470.0;
uniform float strength = 0.9;
float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
void fragment(){
	vec2 px = UV * screen_size;
	float d = distance(px, center);
	float n = noise(px * 0.010 + vec2(TIME * 0.06, TIME * 0.03)) * 0.65 + noise(px * 0.031 - TIME * 0.05) * 0.35;
	float a = smoothstep(r0, r1, d + (n - 0.5) * 90.0);
	vec3 ink = mix(vec3(0.055, 0.075, 0.072), vec3(0.13, 0.16, 0.15), n);
	COLOR = vec4(ink, a * strength);
}
"""

const VIG_SHADER := """
shader_type canvas_item;
uniform float amt = 0.0;
float hash(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment(){
	vec2 q = UV - vec2(0.5);
	q.x *= 1.6;
	float d = length(q);
	float n = hash(floor(UV * vec2(220.0, 124.0))) * 0.08;
	float a = smoothstep(0.42, 0.95, d + n) * amt;
	COLOR = vec4(mix(vec3(0.02, 0.0, 0.0), vec3(0.32, 0.03, 0.02), smoothstep(0.5, 0.9, d)), a);
}
"""


func _ready() -> void:
	layer = 5
	_fog = ColorRect.new()
	_fog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fog_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = FOG_SHADER
	_fog_mat.shader = sh
	_fog.material = _fog_mat
	add_child(_fog)

	_marks = Control.new()
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)

	_vig = ColorRect.new()
	_vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vig_mat = ShaderMaterial.new()
	var vs := Shader.new()
	vs.code = VIG_SHADER
	_vig_mat.shader = vs
	_vig.material = _vig_mat
	add_child(_vig)


func _process(delta: float) -> void:
	var _pp := Time.get_ticks_usec()
	_process_impl(delta)
	PerfProbe.add("视野神识", _pp)


func _process_impl(delta: float) -> void:
	var ok := world != null and is_instance_valid(world.player) and not GameState.is_dead
	var in_raid := ok and GameState.current_location == "raid"
	var vp := get_viewport().get_visible_rect().size
	# 迷雾浓度：进出险地时缓入缓出
	_fog_amt = move_toward(_fog_amt, 0.92 if in_raid else 0.0, delta * 1.5)
	_fog.visible = _fog_amt > 0.01
	if ok:
		var ct := world.get_viewport().get_canvas_transform()
		var sp: Vector2 = ct * (world.player.interp_pos() + Vector2(0, -24))
		var zoom := ct.get_scale().x
		var vr := world.vision_radius() * zoom
		_fog_mat.set_shader_parameter("center", sp)
		_fog_mat.set_shader_parameter("screen_size", vp)
		_fog_mat.set_shader_parameter("r0", vr * 0.80)
		_fog_mat.set_shader_parameter("r1", vr * 1.38)
		_fog_mat.set_shader_parameter("strength", _fog_amt)
		_sensed = world.sensed_combatants() if in_raid else []
		# 濒死墨晕：气血三成以下从四角洇开，越低越浓，随心跳脉动
		var hr := GameState.hp / maxf(1.0, GameState.max_hp)
		var base := clampf((0.32 - hr) / 0.32, 0.0, 1.0)
		var beat := 0.82 + 0.18 * sin(Time.get_ticks_msec() * (0.006 + base * 0.006))
		var vig_amt := base * beat * 0.95
		_vig_mat.set_shader_parameter("amt", vig_amt)
		# 气血充足时墨晕完全透明，整屏着色器仍会逐像素跑一遍：直接隐藏省掉这层全屏绘制
		_vig.visible = vig_amt > 0.001
	else:
		_sensed = []
		_vig_mat.set_shader_parameter("amt", 0.0)
		_vig.visible = false
	var blocked := hud != null and hud.is_modal_open()
	_marks.visible = not blocked
	_marks.queue_redraw()


func _draw_marks() -> void:
	if world == null or not is_instance_valid(world.player):
		return
	var ct := world.get_viewport().get_canvas_transform()
	# 当前交手目标：头顶一枚朱砂小印，对应右侧情报卡
	var tg := GameState.get_combat_target()
	if tg != null and GameState.in_combat(7.0) and tg.get("is_boss") != true and tg.get("is_dead") != true:
		var hp_pos: Vector2 = ct * (tg.global_position + Vector2(0, -74))
		var bob := sin(Time.get_ticks_msec() * 0.006) * 3.0
		var tri := PackedVector2Array([hp_pos + Vector2(-7, -9 + bob), hp_pos + Vector2(7, -9 + bob), hp_pos + Vector2(0, 1 + bob)])
		_marks.draw_colored_polygon(tri, Color(0.86, 0.16, 0.10, 0.92))
		tri.append(tri[0])
		_marks.draw_polyline(tri, Color(1.0, 0.86, 0.70, 0.9), 1.4, true)
	if _sensed.is_empty():
		return
	var vp := get_viewport().get_visible_rect().size
	var t := Time.get_ticks_msec() * 0.001
	var fnt: Font = AssetDB.font_bold if AssetDB.font_bold != null else AssetDB.font_sans
	var em := AssetDB.tex("ui/edge_mark.png")
	var center := vp * 0.5
	for s in _sensed:
		var sp: Vector2 = ct * ((s["pos"] as Vector2) + Vector2(0, -22))
		var col: Color = s["col"]
		var on_screen := Rect2(Vector2(24, 24), vp - Vector2(48, 48)).has_point(sp)
		if on_screen:
			if bool(s["visible"]):
				continue
			# 雾中神识涟漪：两圈墨晕向外荡开，中心一点灵光
			var ph := fposmod(t * 0.9 + float(s["dist"]) * 0.003, 1.0)
			for k in range(2):
				var p := fposmod(ph + k * 0.5, 1.0)
				draw_ring(sp, 8.0 + p * 30.0, Color(col, (1.0 - p) * 0.75), 2.0)
			_marks.draw_circle(sp, 3.5, Color(col, 0.95))
			if bool(s["unknown"]) and fnt != null:
				_marks.draw_string_outline(fnt, sp + Vector2(-20, -14), "？", HORIZONTAL_ALIGNMENT_CENTER, 40, 16, 3, Color(0, 0, 0, 0.8))
				_marks.draw_string(fnt, sp + Vector2(-20, -14), "？", HORIZONTAL_ALIGNMENT_CENTER, 40, 16, col.lightened(0.3))
		elif bool(s["hostile"]) and em != null:
			# 屏外敌踪：屏幕边缘一道朱砂笔锋，指向来敌；越近越浓
			var dir := (sp - center).normalized()
			var half := vp * 0.5 - Vector2(40, 40)
			var k2 := minf(half.x / maxf(0.001, absf(dir.x)), half.y / maxf(0.001, absf(dir.y)))
			var ep := center + dir * k2
			var near := 1.0 - clampf((float(s["dist"]) - 300.0) / maxf(1.0, world.sense_radius() - 300.0), 0.0, 1.0)
			var a := 0.35 + 0.6 * near
			var sz := 26.0 + 12.0 * near
			_marks.draw_set_transform(ep, dir.angle(), Vector2.ONE)
			_marks.draw_texture_rect(em, Rect2(-sz * 0.5, -sz * 0.43, sz, sz * 0.86), false, Color(col.lerp(Color(0.85, 0.12, 0.08), 0.5), a))
			_marks.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_ring(c: Vector2, r: float, col: Color, w: float) -> void:
	_marks.draw_arc(c, r, 0.0, TAU, 28, col, w, true)
