# 洞府院内「试剑木人桩」：无限试招、测试三系兵器蓄力与破防，且每 3.4 秒出红光横扫供练习【极影闪身】！
class_name PracticeDummy
extends StaticBody2D

var is_player := false
var team_id := 88
var monster_name := "试剑木人桩"
var hit_radius := 20.0
var is_dead := false

var hp := 9999.0
var max_hp := 9999.0
var poise := 90.0
var max_poise := 90.0
var broken_stun_timer := 0.0

# 四系法脉印记支持（在洞府木人桩也能完美试剑印引爆、冰封碎冰、灼焚爆炎、引雷天劫！）
var sword_marks := 0
var sword_mark_timer := 0.0
var burn_timer := 0.0
var burn_dps := 0.0
var _burn_tick := 0.0
var frost_stacks := 0
var frost_decay_timer := 0.0
var frozen_timer := 0.0
var thunder_mark_timer := 0.0

var combo_dmg_total := 0
var _reset_timer := 0.0
var _hurt_flash := 0.0
var _wobble := 0.0
var _sweep_cd := 3.0
var _sweep_windup := 0.0

var world_ref: Node2D
var fx_mgr: CombatFX


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 15.0
	cs.shape = sh
	cs.position = Vector2(0, -10)
	add_child(cs)


func setup_dummy(p_world: Node2D, p_fx: CombatFX, pos: Vector2) -> void:
	world_ref = p_world
	fx_mgr = p_fx
	global_position = pos


func _process(delta: float) -> void:
	_hurt_flash = maxf(0.0, _hurt_flash - delta)
	_wobble = lerpf(_wobble, 0.0, minf(1.0, delta * 12.0))

	if broken_stun_timer > 0.0:
		broken_stun_timer -= delta
		if broken_stun_timer <= 0.0:
			poise = max_poise

	if sword_mark_timer > 0.0:
		sword_mark_timer -= delta
		if sword_mark_timer <= 0.0:
			sword_marks = 0
	if frost_decay_timer > 0.0:
		frost_decay_timer -= delta
		if frost_decay_timer <= 0.0:
			frost_stacks = 0
	if frozen_timer > 0.0:
		frozen_timer = maxf(0.0, frozen_timer - delta)
	if thunder_mark_timer > 0.0:
		thunder_mark_timer = maxf(0.0, thunder_mark_timer - delta)
	if burn_timer > 0.0:
		burn_timer -= delta
		_burn_tick -= delta
		if randf() < 0.25 and fx_mgr != null:
			fx_mgr.spawn_sparks(global_position + Vector2(randf_range(-10, 10), randf_range(-40, -10)), 1, Color(1.0, 0.50, 0.18), 35.0, 0.22, -65.0)
		if _burn_tick <= 0.0:
			_burn_tick = 0.65
			if fx_mgr != null:
				fx_mgr.magic_kind = "fire"
			take_damage(maxf(3.0, burn_dps * 0.6), Vector2.ZERO, null, false, 0.0)
			if fx_mgr != null:
				fx_mgr.magic_kind = ""

	if _reset_timer > 0.0:
		_reset_timer -= delta
		if _reset_timer <= 0.0:
			combo_dmg_total = 0
			poise = max_poise

	# 当玩家站在附近演武时，木人桩定时触发红光演武横扫（非致命 2 点轻击，用于练习【右键极影闪身】！）
	if world_ref != null and is_instance_valid(world_ref.get("player")) and broken_stun_timer <= 0.0:
		var pl: Node2D = world_ref.get("player")
		var d := global_position.distance_to(pl.global_position)
		if _sweep_windup > 0.0:
			_sweep_windup -= delta
			if _sweep_windup <= 0.0:
				_fire_practice_sweep(pl)
		elif d <= 115.0:
			_sweep_cd -= delta
			if _sweep_cd <= 0.0:
				_sweep_cd = 3.4
				_sweep_windup = 0.56
				AssetDB.play_sfx("slash", 0.25)

	queue_redraw()


func _fire_practice_sweep(pl: Node2D) -> void:
	if fx_mgr != null:
		fx_mgr.spawn_ring(global_position + Vector2(0, -24), 108.0, Color(1.0, 0.36, 0.30), 0.26, 3.0)
	if global_position.distance_to(pl.global_position) <= 108.0 and pl.has_method("take_damage"):
		# 绝不会致死（最低留 10 点气血），纯粹用来触发精准闪身或测试破招！
		var cur_hp := float(pl.get("hp"))
		var safe_dmg := 2.0 if cur_hp > 12.0 else 0.0
		var push := (pl.global_position - global_position).normalized()
		pl.call("take_damage", safe_dmg, push * 90.0, self, false, 0.0)


func apply_chill(_d: float) -> void:
	pass


func add_sword_mark(n := 1) -> void:
	sword_marks = mini(5, sword_marks + n)
	sword_mark_timer = 8.0


func consume_sword_marks() -> int:
	var c := sword_marks
	sword_marks = 0
	sword_mark_timer = 0.0
	return c


func apply_burn(duration: float, dps: float, _src: Node2D = null) -> void:
	burn_timer = maxf(burn_timer, duration)
	burn_dps = maxf(burn_dps, dps)


func add_frost_stack(n := 1, _src: Node2D = null) -> void:
	frost_decay_timer = 5.5
	if frozen_timer > 0.0:
		return
	frost_stacks = mini(3, frost_stacks + n)
	if frost_stacks >= 3:
		frost_stacks = 0
		frozen_timer = 1.8
		AssetDB.play_sfx("ice_shatter", 0.08)
		if fx_mgr != null:
			fx_mgr.spawn_float_text(global_position + Vector2(0, -18), "冰封演武！", Color(0.58, 0.95, 1.0), true)


func apply_thunder_mark(duration := 6.0) -> void:
	thunder_mark_timer = maxf(thunder_mark_timer, duration)


func take_damage(raw_dmg: float, knock_vec: Vector2, _attacker: Node2D, is_crit := false, poise_dmg := 18.0) -> float:
	if is_instance_valid(_attacker) and _attacker.get("is_player") == true:
		GameState.note_player_hit(self)
	var dmg := raw_dmg * (1.40 if broken_stun_timer > 0.0 else 1.0)
	dmg = maxf(1.0, round(dmg))
	combo_dmg_total += int(dmg)
	_reset_timer = 3.2
	_hurt_flash = 0.09
	_wobble = clampf(knock_vec.x * 0.08, -14.0, 14.0)
	if absf(_wobble) < 4.0:
		_wobble = 10.0 if randf() < 0.5 else -10.0
	AssetDB.play_sfx("heavy_hit" if is_crit else "hit", 0.08)

	if poise_dmg > 0.0 and broken_stun_timer <= 0.0:
		poise = maxf(0.0, poise - poise_dmg)
		if poise <= 0.0:
			broken_stun_timer = 1.6
			_sweep_windup = 0.0
			AssetDB.play_sfx("guard_break", 0.04)
			if fx_mgr != null:
				fx_mgr.trigger_hitstop(0.06)
				fx_mgr.add_shake(7.5)
				fx_mgr.spawn_ring(global_position + Vector2(0, -28), 78.0, Color(1.0, 0.84, 0.35), 0.30, 3.5)
				fx_mgr.spawn_float_text(global_position + Vector2(0, -28), "破防演武！", Color(1.0, 0.86, 0.35), true)

	if fx_mgr != null:
		var col := Color(1.0, 0.86, 0.32) if is_crit else Color(0.96, 0.94, 0.90)
		fx_mgr.spawn_float_text(global_position, ("%s%d" % ["暴击 " if is_crit else "-", int(dmg)]), col, is_crit)
	return dmg


func _draw() -> void:
	# 脚底椭圆影
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 18.0, Color(0.03, 0.04, 0.06, 0.42))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 红光横扫预警圈（练右键精准闪身！）
	if _sweep_windup > 0.0:
		var u := 1.0 - clampf(_sweep_windup / 0.56, 0.0, 1.0)
		draw_circle(Vector2(0, -10), 108.0 * u, Color(1.0, 0.25, 0.22, 0.14))
		draw_arc(Vector2(0, -10), 108.0, 0.0, TAU, 36, Color(1.0, 0.32, 0.26, 0.82), 2.2)

	# 像素木人桩本体（gpt-image 生成 + 像素化，摇晃响应受击方向，受击闪白）
	var dummy_tex := AssetDB.tex("world/o-dummy.png")
	draw_set_transform(Vector2.ZERO, deg_to_rad(_wobble), Vector2.ONE)
	if dummy_tex != null:
		var dsz := dummy_tex.get_size()
		var dmod := Color(2.6, 2.6, 2.6, 1.0) if _hurt_flash > 0.0 else Color.WHITE
		draw_texture_rect(dummy_tex, Rect2(-dsz.x * 0.5, -dsz.y + 4.0, dsz.x, dsz.y), false, dmod)
	else:
		draw_rect(Rect2(-10, -52, 20, 52), Color(0.56, 0.38, 0.22))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 冰封结晶壳与四系印记可视化
	if frozen_timer > 0.0:
		var ice_p := PackedVector2Array([Vector2(-20, 4), Vector2(-22, -40), Vector2(-10, -72), Vector2(12, -72), Vector2(22, -40), Vector2(18, 4)])
		draw_colored_polygon(ice_p, Color(0.45, 0.88, 1.0, 0.44))
		draw_polyline(ice_p, Color(0.90, 0.99, 1.0, 0.92), 2.0)
	if sword_marks > 0:
		for i in range(sword_marks):
			var ox := (float(i) - float(sword_marks - 1) * 0.5) * 9.0
			draw_colored_polygon(PackedVector2Array([Vector2(ox, -78), Vector2(ox + 3, -72), Vector2(ox, -67), Vector2(ox - 3, -72)]), Color(0.56, 0.98, 0.96, 0.95))
	if thunder_mark_timer > 0.0:
		draw_arc(Vector2(0, -36), 24.0, 0.0, TAU, 16, Color(0.80, 0.58, 1.0, 0.82), 2.0)

	# 韧性破防条 + 实时连段总伤显示
	var by := -82.0
	draw_rect(Rect2(-25, by, 50, 5), Color(0.05, 0.06, 0.08, 0.85))
	draw_rect(Rect2(-24, by + 1, 48.0 * clampf(poise / max_poise, 0.0, 1.0), 3), Color(0.96, 0.80, 0.34))
	if AssetDB.font_sans != null:
		var lbl := "试剑木人桩" if combo_dmg_total <= 0 else "累计伤害 %d" % combo_dmg_total
		draw_string_outline(AssetDB.font_sans, Vector2(-70, by - 5), lbl, HORIZONTAL_ALIGNMENT_CENTER, 140, 12, 3, Color(0.04, 0.05, 0.07, 0.92))
		draw_string(AssetDB.font_sans, Vector2(-70, by - 5), lbl, HORIZONTAL_ALIGNMENT_CENTER, 140, 12, Color(0.95, 0.85, 0.60))
