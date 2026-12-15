# 像素妖兽实体（幽冥妖狼、碧眼毒蛛毒潭、黑风啸月狼王二阶段狂暴 —— 韧性破防 + 红线蓄力预警 + 潜行感知）
class_name MonsterActor
extends CharacterBody2D

const MONSTER_DEFS := {
	"wolf": {
		"name": "幽冥妖狼", "prefix": "v-wolf-", "frames": 4,
		"hp": 76.0, "poise": 52.0, "atk": 13.0, "speed": 154.0, "radius": 18.0, "xp": 18, "realm": 1,
		"pounce": true, "ranged": false, "scale": 0.92,
	},
	"spider": {
		"name": "碧眼毒蛛", "prefix": "v-spi-", "frames": 4,
		"hp": 62.0, "poise": 42.0, "atk": 11.0, "speed": 118.0, "radius": 17.0, "xp": 16, "realm": 0,
		"pounce": false, "ranged": true, "scale": 0.88,
	},
	"wolf_king": {
		"name": "黑风啸月狼王", "prefix": "v-wk-", "frames": 4,
		"hp": 310.0, "poise": 135.0, "atk": 24.0, "speed": 148.0, "radius": 28.0, "xp": 95, "realm": 5,
		"pounce": true, "ranged": true, "scale": 0.90, "boss": true,
	},
}

var is_player := false
var team_id := 50
var monster_id := "wolf"
var monster_name := "幽冥妖狼"
var hit_radius := 18.0
var is_dead := false
var is_boss := false
var realm_idx := 0 # 等效修士境界（妖狼≈炼气二层，狼王≈炼气六层），参与境界压制与神识探查
var enraged := false

var hp := 76.0
var max_hp := 76.0
var hp_trail := 76.0
var poise := 52.0
var max_poise := 52.0
var poise_regen_delay := 0.0
var broken_stun_timer := 0.0

# 四系法脉印记与异常状态
var sword_marks := 0
var sword_mark_timer := 0.0
var burn_timer := 0.0
var burn_dps := 0.0
var _burn_tick := 0.0
var _burn_owner: Node2D = null
var frost_stacks := 0
var frost_decay_timer := 0.0
var frozen_timer := 0.0
var thunder_mark_timer := 0.0

var atk := 13.0
var move_speed := 152.0
var xp_reward := 18
var draw_scale := 0.92

var _frames: Array[Texture2D] = []
var _anim_t := 0.0
var _flip_h := false
var _home_pos := Vector2.ZERO

var _target: Node2D = null
var _think_t := 0.0
var _atk_cd := 0.8
var _charge_windup := 0.0
var _charge_dir := Vector2.ZERO
var _lunge_timer := 0.0
var _lunge_vel := Vector2.ZERO
var _combo_pounces_left := 0

var knockback_vel := Vector2.ZERO
var hitstun_timer := 0.0
var hurt_flash_timer := 0.0
var chill_timer := 0.0
var squash_scale := Vector2.ONE

var world_ref: Node2D
var fx_mgr: CombatFX


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 14.0
	col.shape = shape
	col.position = Vector2(0, -8)
	add_child(col)


func setup_monster(kind: String, p_world: Node2D, p_fx: CombatFX, spawn_pos: Vector2) -> void:
	monster_id = kind
	world_ref = p_world
	fx_mgr = p_fx
	global_position = spawn_pos
	reset_physics_interpolation()
	_home_pos = spawn_pos

	var d: Dictionary = MONSTER_DEFS.get(kind, MONSTER_DEFS["wolf"])
	monster_name = d["name"]
	max_hp = float(d["hp"])
	hp = max_hp
	hp_trail = hp
	max_poise = float(d["poise"])
	poise = max_poise
	atk = float(d["atk"])
	move_speed = float(d["speed"])
	hit_radius = float(d["radius"])
	xp_reward = int(d["xp"])
	draw_scale = float(d["scale"])
	is_boss = bool(d.get("boss", false))
	realm_idx = int(d.get("realm", 0))
	enraged = false

	_frames.clear()
	for i in range(int(d["frames"])):
		var t := AssetDB.tex("monsters/%s%d.png" % [d["prefix"], i])
		if t != null:
			_frames.append(t)


func _physics_process(delta: float) -> void:
	var _pp := Time.get_ticks_usec()
	_physics_impl(delta)
	PerfProbe.add("妖兽逻辑", _pp)


func _physics_impl(delta: float) -> void:
	if is_dead:
		return

	_anim_t += delta
	hp_trail = lerpf(hp_trail, hp, minf(1.0, delta * 5.5))
	_atk_cd = maxf(0.0, _atk_cd - delta)
	hitstun_timer = maxf(0.0, hitstun_timer - delta)
	hurt_flash_timer = maxf(0.0, hurt_flash_timer - delta)
	chill_timer = maxf(0.0, chill_timer - delta)
	squash_scale = squash_scale.lerp(Vector2.ONE, minf(1.0, delta * 12.0))
	knockback_vel = knockback_vel.move_toward(Vector2.ZERO, 880.0 * delta)

	# 四系法脉印记与燃烧/冰封处理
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
		if randf() < 0.28 and fx_mgr != null:
			fx_mgr.spawn_sparks(global_position + Vector2(randf_range(-16, 16), randf_range(-38, -10)), 1, Color(1.0, 0.50, 0.18), 40.0, 0.24, -65.0)
		if _burn_tick <= 0.0:
			_burn_tick = 0.60
			if fx_mgr != null:
				fx_mgr.magic_kind = "fire"
			take_damage(maxf(3.0, burn_dps * 0.6), Vector2.ZERO, _burn_owner if is_instance_valid(_burn_owner) else null, false, 0.0)
			if fx_mgr != null:
				fx_mgr.magic_kind = ""
			if is_dead:
				return

	if frozen_timer > 0.0:
		_charge_windup = 0.0
		_lunge_timer = 0.0
		velocity = knockback_vel * 0.35
		move_and_slide()
		queue_redraw()
		return

	if poise_regen_delay > 0.0:
		poise_regen_delay -= delta
	elif broken_stun_timer <= 0.0 and poise < max_poise:
		poise = minf(max_poise, poise + 14.0 * delta)

	if broken_stun_timer > 0.0:
		broken_stun_timer -= delta
		_charge_windup = 0.0
		_lunge_timer = 0.0
		_combo_pounces_left = 0
		if broken_stun_timer <= 0.0:
			poise = max_poise
		velocity = knockback_vel
		move_and_slide()
		queue_redraw()
		return

	# 蓄力红线预警阶段（清晰留给玩家右键触发【极影闪身】的黄金反应窗！）
	if _charge_windup > 0.0:
		_charge_windup -= delta
		squash_scale = Vector2(1.18, 0.80)
		velocity = knockback_vel
		move_and_slide()
		if _charge_windup <= 0.0:
			_lunge_timer = 0.24
			_lunge_vel = _charge_dir * (530.0 if enraged else (480.0 if is_boss else 420.0))
			AssetDB.play_sfx("dash", 0.12)
		queue_redraw()
		return

	# 扑击冲刺阶段
	if _lunge_timer > 0.0:
		_lunge_timer -= delta
		velocity = _lunge_vel + knockback_vel
		move_and_slide()
		_check_contact_bite(1.35)
		if _lunge_timer <= 0.0 and _combo_pounces_left > 0 and is_instance_valid(_target) and not bool(_target.get("is_dead")):
			_combo_pounces_left -= 1
			_charge_dir = (_target.global_position - global_position).normalized()
			_flip_h = _charge_dir.x < 0.0
			_charge_windup = 0.34
		queue_redraw()
		return

	_think_t -= delta
	if _think_t <= 0.0:
		_think_t = randf_range(0.30, 0.52)
		_pick_target()

	var move_dir := Vector2.ZERO
	if is_instance_valid(_target) and not bool(_target.get("is_dead")):
		if _target.get("is_stealthed") == true and global_position.distance_to(_target.global_position) > 58.0:
			_target = null
		else:
			var to_t := _target.global_position - global_position
			var dist := to_t.length()
			if absf(to_t.x) > 3.0:
				_flip_h = to_t.x < 0.0
			var d: Dictionary = MONSTER_DEFS[monster_id]

			if _atk_cd <= 0.0:
				if bool(d["pounce"]) and dist >= 65.0 and dist <= 235.0:
					_charge_dir = to_t.normalized()
					_charge_windup = 0.36 if enraged else (0.42 if is_boss else 0.45)
					_combo_pounces_left = 1 if enraged else 0
					_atk_cd = 1.65 if enraged else (2.0 if is_boss else 2.4)
					queue_redraw()
					return
				elif bool(d["ranged"]) and dist >= 85.0 and dist <= 320.0:
					_spit_venom(to_t.normalized())
					_atk_cd = 2.0 if enraged else 2.4
				elif dist <= 48.0 + hit_radius:
					_check_contact_bite(1.0)
					_atk_cd = 1.05

			# 毒蛛太近时后撤拉开距离
			if monster_id == "spider" and dist < 110.0:
				move_dir = -to_t.normalized()
			elif dist > 38.0:
				move_dir = to_t.normalized()
	else:
		var to_home := _home_pos - global_position
		if to_home.length() > 80.0:
			move_dir = to_home.normalized()
			_flip_h = move_dir.x < 0.0

	var spd := move_speed * (1.18 if enraged else 1.0) * (0.65 if chill_timer > 0.0 else 1.0)
	velocity = (Vector2.ZERO if hitstun_timer > 0.0 else move_dir * spd) + knockback_vel
	move_and_slide()
	queue_redraw()


func _pick_target() -> void:
	if world_ref == null or not world_ref.has_method("get_combatants"):
		return
	var best: Node2D = null
	var best_d := 380.0 if is_boss else 285.0
	for c in world_ref.call("get_combatants"):
		if not is_instance_valid(c) or c == self or bool(c.get("is_dead")):
			continue
		if int(c.get("team_id")) == team_id:
			continue
		var d := global_position.distance_to((c as Node2D).global_position)
		if c.get("is_stealthed") == true and d > 54.0:
			continue
		if d < best_d:
			best = c
			best_d = d
	_target = best


func _check_contact_bite(mult: float) -> void:
	if fx_mgr == null or world_ref == null or not world_ref.has_method("get_combatants"):
		return
	for c in world_ref.call("get_combatants"):
		if not is_instance_valid(c) or c == self or bool(c.get("is_dead")) or int(c.get("team_id")) == team_id:
			continue
		if global_position.distance_to((c as Node2D).global_position) <= hit_radius + float(c.get("hit_radius")) + 16.0:
			var push: Vector2 = ((c as Node2D).global_position - global_position).normalized()
			# 扑杀（mult>1）为重击：高额削韧，吃满会被扑倒跪地
			var p_dmg := 22.0 if mult <= 1.0 else (72.0 if is_boss else 58.0)
			fx_mgr.apply_hit_with_affixes(self, c, atk * mult, push * 190.0, Color(0.95, 0.32, 0.30), [], p_dmg)
			_lunge_timer = 0.0
			return


func _spit_venom(dir: Vector2) -> void:
	if fx_mgr == null:
		return
	AssetDB.play_sfx("cast", 0.14)
	var angles := [-24.0, -12.0, 0.0, 12.0, 24.0] if enraged else ([-14.0, 0.0, 14.0] if is_boss else [0.0])
	for a_deg in angles:
		var d := dir.rotated(deg_to_rad(a_deg))
		fx_mgr.spawn_projectile({
			"pos": global_position + Vector2(0, -22) + d * 18.0,
			"vel": d * (350.0 if is_boss else 290.0),
			"owner": self,
			"team": team_id,
			"dmg": atk * 0.95,
			"poise_dmg": 14.0,
			"knock": 95.0,
			"pierce": false,
			"radius": 14.0,
			"fx": "q-mo.png" if is_boss else "q-dan.png",
			"color": Color(0.84, 0.34, 1.0) if is_boss else Color(0.46, 0.92, 0.36),
			"affixes": [{"id": "chill"}],
			"spawn_poison_end": monster_id == "spider",
			"life": 1.05,
			"scale": 1.18 if is_boss else 0.95,
		})


func apply_chill(duration: float) -> void:
	chill_timer = maxf(chill_timer, duration)


func add_sword_mark(n := 1) -> void:
	if is_dead:
		return
	sword_marks = mini(5, sword_marks + n)
	sword_mark_timer = 8.0


func consume_sword_marks() -> int:
	var c := sword_marks
	sword_marks = 0
	sword_mark_timer = 0.0
	return c


func apply_burn(duration: float, dps: float, src: Node2D = null) -> void:
	if is_dead:
		return
	burn_timer = maxf(burn_timer, duration)
	# 灼焚同样吃大境界压制（不走 apply_hit_with_affixes，故在挂上时折算）
	burn_dps = maxf(burn_dps, dps * GameData.realm_dmg_mult(GameData.realm_of(src), GameData.realm_of(self)))
	if is_instance_valid(src):
		_burn_owner = src


func add_frost_stack(n := 1, src: Node2D = null) -> void:
	if is_dead:
		return
	chill_timer = maxf(chill_timer, 2.6)
	frost_decay_timer = 5.5
	if frozen_timer > 0.0:
		return
	frost_stacks = mini(3, frost_stacks + n)
	if frost_stacks >= 3:
		frost_stacks = 0
		frozen_timer = 1.05 if is_boss else 1.70
		_charge_windup = 0.0
		_lunge_timer = 0.0
		AssetDB.play_sfx("ice_shatter", 0.08)
		if fx_mgr != null:
			fx_mgr.spawn_ring(global_position + Vector2(0, -24), 76.0 if is_boss else 54.0, Color(0.55, 0.94, 1.0), 0.28, 3.2)
			fx_mgr.spawn_float_text(global_position + Vector2(0, -22), "冰封！", Color(0.58, 0.96, 1.0), true, 0.95)
		if is_instance_valid(src) and bool(src.get("is_player")):
			fx_mgr.trigger_hitstop(0.04)


func apply_thunder_mark(duration := 6.0) -> void:
	if is_dead:
		return
	thunder_mark_timer = maxf(thunder_mark_timer, duration)


func take_damage(raw_dmg: float, knock_vec: Vector2, attacker: Node2D, is_crit := false, poise_dmg := 18.0) -> float:
	if is_dead:
		return 0.0
	var dmg := raw_dmg * (1.40 if broken_stun_timer > 0.0 else 1.0)
	dmg = maxf(1.0, round(dmg))
	hp = maxf(0.0, hp - dmg)
	knockback_vel = knock_vec * (0.40 if is_boss else 1.0)
	hitstun_timer = 0.08 if is_boss else 0.10
	hurt_flash_timer = 0.09
	squash_scale = Vector2(1.16, 0.85)
	AssetDB.play_sfx("heavy_hit" if is_crit else "hit", 0.10)

	if is_instance_valid(attacker) and attacker != self:
		_target = attacker
		if attacker.get("is_player") == true:
			GameState.note_player_hit(self)

	# 削减妖兽护体韧性（在蓄力扑击红线时用重击打断双倍削韧！）
	if poise_dmg > 0.0 and broken_stun_timer <= 0.0:
		var mult := 1.65 if _charge_windup > 0.0 else 1.0
		poise = maxf(0.0, poise - poise_dmg * mult)
		poise_regen_delay = 3.4
		if poise <= 0.0:
			broken_stun_timer = 1.60
			_charge_windup = 0.0
			_lunge_timer = 0.0
			_combo_pounces_left = 0
			AssetDB.play_sfx("guard_break", 0.04)
			if fx_mgr != null:
				fx_mgr.trigger_hitstop(0.068)
				fx_mgr.add_shake(9.0)
				fx_mgr.spawn_ring(global_position + Vector2(0, -24), 94.0 if is_boss else 68.0, Color(1.0, 0.82, 0.32), 0.32, 4.0)
				fx_mgr.spawn_float_text(global_position + Vector2(0, -28), "破防打断！", Color(1.0, 0.84, 0.34), true, 1.1)

	# 啸月狼王血量跌破 55% 触发二阶段狂暴！
	if is_boss and not enraged and hp > 0.0 and hp <= max_hp * 0.55:
		enraged = true
		poise = max_poise
		broken_stun_timer = 0.0
		AssetDB.play_sfx("roar", 0.03)
		if fx_mgr != null:
			fx_mgr.add_shake(11.0)
			fx_mgr.spawn_ring(global_position + Vector2(0, -32), 145.0, Color(0.92, 0.30, 0.96), 0.45, 5.0)
			fx_mgr.spawn_float_text(global_position + Vector2(0, -48), "【啸月狂暴 · 二连扑击！】", Color(1.0, 0.42, 0.95), true, 1.5)

	if fx_mgr != null:
		var col := Color(1.0, 0.86, 0.32) if is_crit else Color(0.96, 0.94, 0.90)
		fx_mgr.spawn_float_text(global_position, ("%s%d" % ["暴击 " if is_crit else "-", int(dmg)]), col, is_crit)

	if hp <= 0.0:
		_die(attacker)
	return dmg


func _near_player(rad: float) -> bool:
	if world_ref == null:
		return false
	var pl = world_ref.get("player")
	return pl != null and is_instance_valid(pl) and global_position.distance_to((pl as Node2D).global_position) <= rad


func _die(killer: Node2D) -> void:
	is_dead = true
	if fx_mgr != null:
		fx_mgr.spawn_sparks(global_position + Vector2(0, -22), 24 if is_boss else 14, Color(0.72, 0.32, 0.92), 195.0, 0.38)
	if is_instance_valid(killer) and bool(killer.get("is_player")):
		GameState.kills_monster += 1
		GameState.add_xp(xp_reward)
		GameState.on_monster_killed()
	if world_ref != null and world_ref.has_method("spawn_monster_drop"):
		world_ref.call("spawn_monster_drop", self)
	queue_free()


func _draw() -> void:
	var _pp := Time.get_ticks_usec()
	_draw_impl()
	PerfProbe.add("妖兽绘制", _pp)


func _draw_impl() -> void:
	var sr := 34.0 if is_boss else 22.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2.ZERO, sr, Color(0.03, 0.04, 0.06, 0.42))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 狂暴妖王脚下紫红妖气光环
	if enraged:
		var pu := 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.012)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.44))
		draw_arc(Vector2.ZERO, 44.0, 0.0, TAU, 32, Color(0.92, 0.28, 0.96, 0.72 * pu), 2.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 扑击蓄力红色预警线
	if _charge_windup > 0.0:
		var end_p := _charge_dir * 145.0 + Vector2(0, -12)
		draw_line(Vector2(0, -12), end_p, Color(1.0, 0.24, 0.22, 0.78), 3.2)
		draw_circle(end_p, 6.5, Color(1.0, 0.32, 0.25, 0.85))

	if not _frames.is_empty():
		var fr_idx := int(_anim_t * (10.0 if velocity.length() > 12.0 else 4.0)) % _frames.size()
		var tex := _frames[fr_idx]
		var sz := tex.get_size() * draw_scale
		var sx := (-1.0 if _flip_h else 1.0) * squash_scale.x
		var sy := squash_scale.y
		var mod := Color.WHITE
		if hurt_flash_timer > 0.0:
			mod = Color(2.8, 2.8, 2.8, 1.0)
		elif frozen_timer > 0.0:
			mod = Color(0.55, 0.92, 1.18, 1.0)
		elif broken_stun_timer > 0.0:
			mod = Color(1.20, 1.06, 0.72, 1.0)
		elif _charge_windup > 0.0:
			mod = Color(1.38, 0.65, 0.65, 1.0)
		elif enraged:
			mod = Color(1.16, 0.88, 1.18, 1.0)
		elif chill_timer > 0.0:
			mod = Color(0.62, 0.86, 1.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(sx, sy))
		draw_texture_rect(tex, Rect2(-sz.x * 0.5, -sz.y + 4.0, sz.x, sz.y), false, mod)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 冰封半透明结晶冰雕壳 + 四系印记标记
	if frozen_timer > 0.0:
		var iw := 46.0 if is_boss else 28.0
		var ih := 86.0 if is_boss else 56.0
		var ice_p := PackedVector2Array([Vector2(-iw, 4), Vector2(-iw * 1.05, -ih * 0.55), Vector2(-iw * 0.45, -ih), Vector2(iw * 0.45, -ih), Vector2(iw * 1.05, -ih * 0.55), Vector2(iw, 4)])
		draw_colored_polygon(ice_p, Color(0.42, 0.86, 1.0, 0.42))
		draw_polyline(ice_p, Color(0.90, 0.99, 1.0, 0.92), 2.2)
	if sword_marks > 0:
		var my := -104.0 if is_boss else -60.0
		for i in range(sword_marks):
			var ox := (float(i) - float(sword_marks - 1) * 0.5) * 10.0
			draw_colored_polygon(PackedVector2Array([Vector2(ox, my - 7), Vector2(ox + 3.5, my), Vector2(ox, my + 6), Vector2(ox - 3.5, my)]), Color(0.56, 0.98, 0.96, 0.96))
	if thunder_mark_timer > 0.0:
		var p := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.02)
		draw_arc(Vector2(0, -40 if is_boss else -26), 44.0 if is_boss else 24.0, 0.0, TAU, 18, Color(0.80, 0.58, 1.0, 0.82 * p), 2.0)
	if frost_stacks > 0 and frozen_timer <= 0.0:
		var fy := -96.0 if is_boss else -56.0
		for fi in range(frost_stacks):
			draw_rect(Rect2(-10.0 + fi * 8.0, fy, 5.0, 5.0), Color(0.56, 0.94, 1.0, 0.95))

	# 破防眩晕金星
	if broken_stun_timer > 0.0:
		var ts := Time.get_ticks_msec() * 0.008
		var sy_star := -116.0 if is_boss else -66.0
		for si in range(3):
			var a := ts + si * (TAU / 3.0)
			draw_rect(Rect2(cos(a) * 18.0 - 2.0, sy_star + sin(a) * 5.0 - 2.0, 4.0, 4.0), Color(1.0, 0.88, 0.35))

	# 血条（含白条缓降）+ 护体韧性破防条 + 狼王名牌
	var top_y := (-124.0 if is_boss else -74.0)
	if hp < max_hp or poise < max_poise or is_boss:
		var bw := 76.0 if is_boss else 44.0
		draw_rect(Rect2(-bw * 0.5 - 1, top_y - 1, bw + 2, 10), Color(0.05, 0.06, 0.08, 0.88))
		draw_rect(Rect2(-bw * 0.5, top_y, bw * clampf(hp_trail / max_hp, 0.0, 1.0), 5), Color(0.96, 0.92, 0.86, 0.86))
		draw_rect(Rect2(-bw * 0.5, top_y, bw * clampf(hp / max_hp, 0.0, 1.0), 5), Color(0.86, 0.24, 0.26))
		var pc := Color(0.96, 0.80, 0.34) if broken_stun_timer <= 0.0 else Color(0.45, 0.45, 0.45)
		draw_rect(Rect2(-bw * 0.5, top_y + 6, bw * clampf(poise / max_poise, 0.0, 1.0), 2), pc)
	# 神识探查：交战中或靠近玩家时显示等效境界（按威胁上色）
	if AssetDB.font_sans != null and (is_boss or hp < max_hp or _near_player(300.0)):
		var r_lbl := GameData.realm_label_for_player(realm_idx)
		var r_y := top_y - (22.0 if is_boss else 6.0)
		draw_string_outline(AssetDB.font_sans, Vector2(-95, r_y), r_lbl, HORIZONTAL_ALIGNMENT_CENTER, 190, 11, 3, Color(0.04, 0.05, 0.07, 0.92))
		draw_string(AssetDB.font_sans, Vector2(-95, r_y), r_lbl, HORIZONTAL_ALIGNMENT_CENTER, 190, 11, GameData.realm_threat_color(realm_idx))
	if is_boss and AssetDB.font_sans != null:
		var title := ("【狂暴妖王】" if enraged else "【妖王】") + monster_name
		draw_string_outline(AssetDB.font_sans, Vector2(-95, top_y - 6), title, HORIZONTAL_ALIGNMENT_CENTER, 190, 13, 3, Color(0.04, 0.05, 0.07, 0.92))
		draw_string(AssetDB.font_sans, Vector2(-95, top_y - 6), title, HORIZONTAL_ALIGNMENT_CENTER, 190, 13, Color(1.0, 0.48, 0.92) if enraged else Color(1.0, 0.52, 0.48))
