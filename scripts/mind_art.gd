# 四系心法绝技：固定起手阵眼，分段结算命中和像素演出。
class_name MindArt
extends RefCounted

const SwordArtFX = preload("res://scripts/sword_art_fx.gd")

const COLORS := {
	"xf_taibai": Color(0.42, 0.96, 0.94),
	"xf_xuesha": Color(1.0, 0.36, 0.12),
	"xf_xuanming": Color(0.56, 0.84, 1.0),
	"xf_zixiao": Color(0.77, 0.52, 1.0),
}

const TITLES := {
	"xf_taibai": "剑开天门",
	"xf_xuesha": "焚天血凰",
	"xf_xuanming": "千山暮雪",
	"xf_zixiao": "九霄雷狱",
}

const CIRCLE_FX := {
	"xf_taibai": "circle_sword",
	"xf_xuesha": "circle_fire",
	"xf_xuanming": "circle_frost",
	"xf_zixiao": "circle_thunder",
}

const EVENTS := {
	"xf_taibai": [0.36, 0.62, 0.90, 1.21],
	"xf_xuesha": [0.36, 0.82, 1.24],
	"xf_xuanming": [0.38, 1.24],
	"xf_zixiao": [0.36, 0.82, 1.24],
}

var caster: Node2D
var mind_id := ""
var level := 1
var attack := 1.0
var origin := Vector2.ZERO
var radius := 280.0
var elapsed := 0.0

var _team := 0
var _color := Color.WHITE
var _title := ""
var _events: Array[float] = []
var _done_events: Array[bool] = []
var _ice_victims: Array[WeakRef] = []
var _blood_heals := 0
var _phoenix: Texture2D
var _dimmed := false


func _init(p_caster: Node2D, p_id: String, p_level: int, p_attack: float) -> void:
	caster = p_caster
	mind_id = p_id
	level = p_level
	attack = maxf(1.0, p_attack)
	_color = COLORS.get(mind_id, Color.WHITE)
	_title = TITLES.get(mind_id, "心法绝技")
	_events.assign(EVENTS.get(mind_id, [0.36, 0.82, 1.24]))
	_done_events.resize(_events.size())
	_done_events.fill(false)
	var art: Dictionary = GameData.MIND_ARTS.get(mind_id, {})
	radius = float(art.get("radius", 280.0))
	if is_instance_valid(caster):
		origin = caster.global_position
		_team = int(caster.get("team_id"))
	if mind_id == "xf_xuesha":
		_phoenix = AssetDB.tex("fx/mind_blood_phoenix.png")


func begin(fx: Node) -> void:
	if not is_instance_valid(caster) or not is_instance_valid(fx):
		return
	# 阵心和结算范围都锁定起手时的位置，避免人物位移后范围与阵纹错位。
	var diameter_scale := radius * 2.0 / 288.0
	fx.spawn_vfx(CIRCLE_FX.get(mind_id, "circle_sword"), origin, {
		"scale": Vector2(diameter_scale, diameter_scale),
		"loop": true, "fade": 0.25, "spin": 0.38,
		"color": Color(1.0, 1.0, 1.0, 0.57),
		"life": 1.66,
		"ground": true,
	})
	fx.spawn_ring(origin, radius, Color(_color.r, _color.g, _color.b, 0.80), 0.52, 3.5)
	fx.spawn_ring(origin, radius * 0.72, Color(1.0, 0.91, 0.72, 0.62), 0.72, 1.5)
	fx.spawn_sparks(origin + Vector2(0, -12), 18, _color, 120.0, 0.44, -22.0)
	fx.add_shake(2.8)
	AssetDB.play_sfx("cast", 0.03)


func advance(fx: Node, delta: float) -> bool:
	if not is_instance_valid(caster):
		return false
	elapsed += delta
	if mind_id == "xf_taibai" and not _dimmed and elapsed >= 0.55:
		# 巨剑蓄势：四周压暗，只留剑光
		_dimmed = true
		if fx.has_method("dim_world"):
			fx.call("dim_world", 0.5, 0.95)
	for i in range(_events.size()):
		if not _done_events[i] and elapsed >= _events[i]:
			_done_events[i] = true
			_resolve_event(fx, i)
	return elapsed < 1.78


func _resolve_event(fx: Node, index: int) -> void:
	match mind_id:
		"xf_taibai":
			if index < 3:
				_sword_rain(fx, index)
			else:
				_sky_sword_fall(fx)
		"xf_xuesha":
			_fire_pulse(fx, index)
		"xf_xuanming":
			if index == 0:
				_ice_seal(fx)
			else:
				_ice_shatter(fx)
		"xf_zixiao":
			_thunder_pulse(fx, index)


func _targets() -> Array[Node2D]:
	var result: Array[Node2D] = []
	var seen := {}
	var world: Variant = caster.get("world_ref")
	if world == null or not is_instance_valid(world) or not world.has_method("get_combatants"):
		return result
	for candidate in world.call("get_combatants"):
		if not is_instance_valid(candidate) or not candidate is Node2D:
			continue
		var actor := candidate as Node2D
		if bool(actor.get("is_dead")) or int(actor.get("team_id")) == _team:
			continue
		if origin.distance_to(actor.global_position) > radius + maxf(0.0, float(actor.get("hit_radius"))):
			continue
		var iid := actor.get_instance_id()
		if not seen.has(iid):
			seen[iid] = true
			result.append(actor)
	result.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position)
	)
	return result


func _hit(fx: Node, target: Node2D, multiplier: float, poise: float, kind: String) -> float:
	var old_kind := String(fx.get("magic_kind"))
	fx.set("magic_kind", kind)
	var dealt: float = fx.apply_hit_with_affixes(caster, target, attack * multiplier, Vector2.ZERO, _color, [], poise)
	fx.set("magic_kind", old_kind)
	return dealt


func _sword_rain(fx: Node, wave: int) -> void:
	var tint := Color(0.54, 0.96, 0.96)
	fx.add_shake(4.6 if wave == 2 else 3.0)
	fx.spawn_ring(origin, radius * (0.76 + float(wave) * 0.08), tint, 0.35, 2.6)
	fx.spawn_vfx("sword_rain", origin + Vector2(0, -6), {
		"from": 1,
		"to": 5,
		"scale": 1.16 if wave == 2 else 0.96,
		"life": 0.30,
		"ground": true,
		"color": tint,
	})
	fx.spawn_dir_sparks(origin + Vector2(0, -22), Vector2.UP, 16, tint, 200.0, 1.38)
	if wave == 0:
		AssetDB.play_sfx("sword_ring", 0.04)
		fx.trigger_hitstop(0.045)
	for target in _targets():
		if _hit(fx, target, 0.92 if wave == 2 else 0.70, 15.0 if wave == 2 else 11.0, "sword") <= 0.0:
			continue
		if target.has_method("add_sword_mark"):
			target.call("add_sword_mark", 1)


func _sky_sword_fall(fx: Node) -> void:
	# 贯地巨剑压轴。剑印留在敌人身上，玩家可以接普通万剑归宗引爆。
	fx.add_shake(11.5)
	fx.trigger_hitstop(0.075)
	fx.trigger_slowmo(0.15, 0.70)
	fx.spawn_vfx("execute", origin + Vector2(0, -28), {"scale": 1.78, "life": 0.35})
	fx.spawn_ring(origin, radius, Color(0.60, 0.99, 0.97), 0.42, 4.4)
	fx.spawn_vfx("sword_rain", origin + Vector2(0, -6), {
		"from": 3, "to": 5, "scale": 1.76, "life": 0.38, "ground": true,
		"color": Color(0.60, 0.98, 0.96),
	})
	fx.spawn_dir_sparks(origin + Vector2(0, -10), Vector2.UP, 28, Color(0.60, 0.99, 0.96), 280.0, 1.65)
	fx.spawn_sparks(origin + Vector2(0, -40), 17, Color(1.0, 0.94, 0.68), 195.0, 0.43, 110.0)
	AssetDB.play_sfx("sword_ring", 0.02)
	# 巨剑落地：闪白、镜头推近、屏幕冲击波、地裂碎石余烬
	if fx.has_method("spawn_sword_impact"):
		fx.call("spawn_sword_impact", origin, 2.6)
		fx.call("flash_screen", Color(0.75, 1.0, 0.95), 0.8, 0.16)
		fx.call("punch_camera", 0.075)
		fx.call("spawn_shockwave", origin, 430.0, 1.4, 0.6)
		fx.call("spawn_shockwave", origin, 240.0, 0.9, 0.35)
	for target in _targets():
		_hit(fx, target, 2.0 + 0.16 * float(level - 1), 34.0, "sword")


func _fire_pulse(fx: Node, wave: int) -> void:
	var tint := Color(1.0, 0.38, 0.10)
	fx.add_shake(6.3 if wave == 2 else 4.2)
	fx.spawn_ring(origin, radius, Color(1.0, 0.43, 0.12), 0.45, 3.5)
	fx.spawn_vfx("fire_ring", origin, {
		"scale": radius * 2.0 / 192.0,
		"life": 0.38,
		"ground": true,
		"color": tint,
		"rot": float(wave) * 0.32,
	})
	fx.spawn_vfx("fire_burst", origin + Vector2(0, -16), {
		"scale": 1.56 if wave == 2 else 1.22, "life": 0.36, "color": tint,
	})
	fx.spawn_sparks(origin + Vector2(0, -14), 15, Color(1.0, 0.62, 0.16), 180.0, 0.40, -75.0)
	if wave == 0:
		AssetDB.play_sfx("fire_blast", 0.03)
		fx.trigger_hitstop(0.052)
	var damage := 1.23 if wave == 2 else 0.88
	for target in _targets():
		var was_burning := float(target.get("burn_timer")) > 0.0
		if _hit(fx, target, damage, 16.0 if wave == 2 else 10.0, "fire") <= 0.0:
			continue
		if target.has_method("apply_burn"):
			target.call("apply_burn", 3.7, attack * (0.32 + 0.03 * float(level - 1)), caster)
		if was_burning and _blood_heals < 3:
			_blood_heal(target, fx)


func _blood_heal(target: Node2D, fx: Node) -> void:
	if not is_instance_valid(caster) or not caster.has_method("heal_hp"):
		return
	var before := float(caster.get("hp"))
	var heal_amount := 6.0 + 2.0 * float(level - 1)
	caster.call("heal_hp", heal_amount, true)
	if float(caster.get("hp")) > before:
		_blood_heals += 1
		fx.spawn_vfx("heal", target.global_position + Vector2(0, -42), {"scale": 0.72, "life": 0.30, "color": Color(1.0, 0.55, 0.24)})
		fx.spawn_sparks(caster.global_position + Vector2(0, -22), 8, Color(1.0, 0.60, 0.27), 100.0, 0.30, -50.0)


func _ice_seal(fx: Node) -> void:
	var tint := Color(0.58, 0.89, 1.0)
	fx.add_shake(3.2)
	fx.spawn_ring(origin, radius, tint, 0.42, 3.2)
	fx.spawn_vfx("frost_seal", origin + Vector2(0, -10), {
		"scale": 1.66, "life": 0.46, "color": tint,
	})
	fx.spawn_vfx("ice_spike", origin + Vector2(0, -16), {
		"scale": 1.52, "life": 0.39, "color": tint,
	})
	fx.spawn_dir_sparks(origin + Vector2(0, -8), Vector2.UP, 19, Color(0.75, 0.94, 1.0), 175.0, 1.5)
	AssetDB.play_sfx("ice_shatter", 0.05)
	fx.trigger_hitstop(0.055)
	_ice_victims.clear()
	for target in _targets():
		if _hit(fx, target, 1.36 if level >= 2 else 1.15, 17.0, "ice") <= 0.0:
			continue
		if target.has_method("add_frost_stack"):
			# 走游戏已有霜层与冰封接口，狼王仍按其现有冰封抗性处理时长。
			target.call("add_frost_stack", 3, caster)
			if float(target.get("frozen_timer")) > 0.0:
				_ice_victims.append(weakref(target))


func _ice_shatter(fx: Node) -> void:
	fx.add_shake(10.0)
	fx.trigger_hitstop(0.070)
	fx.spawn_vfx("frost_seal", origin + Vector2(0, -8), {
		"from": 3, "to": 5, "scale": 1.82, "life": 0.40,
		"color": Color(0.74, 0.96, 1.0),
	})
	fx.spawn_ring(origin, radius, Color(0.62, 0.91, 1.0), 0.38, 4.0)
	fx.spawn_dir_sparks(origin + Vector2(0, -12), Vector2.UP, 32, Color(0.76, 0.96, 1.0), 255.0, 1.75)
	AssetDB.play_sfx("ice_shatter", 0.03)
	var old_kind := String(fx.get("magic_kind"))
	fx.set("magic_kind", "ice")
	for weak_victim in _ice_victims:
		var ref: WeakRef = weak_victim
		var target: Variant = ref.get_ref()
		if target == null or not is_instance_valid(target) or bool(target.get("is_dead")):
			continue
		# 冰封期间承受碎冰重击，按冻结时间自然结算；只有确实冻结的目标进入此段。
		fx.apply_hit_with_affixes(caster, target, attack * (2.10 + 0.15 * float(level - 1)), Vector2.ZERO, Color(0.65, 0.93, 1.0), [], 32.0)
		if float(target.get("frozen_timer")) > 0.0:
			target.set("frozen_timer", 0.0)
	fx.set("magic_kind", old_kind)
	for weak_victim in _ice_victims:
		var target: Variant = weak_victim.get_ref()
		if target != null and is_instance_valid(target) and not bool(target.get("is_dead")):
			fx.spawn_sparks(target.global_position + Vector2(0, -24), 4, Color(0.75, 0.95, 1.0), 110.0, 0.27)


func _thunder_pulse(fx: Node, wave: int) -> void:
	var tint := Color(0.80, 0.60, 1.0)
	fx.add_shake(7.0 if wave == 2 else 4.5)
	fx.spawn_ring(origin, radius, Color(0.83, 0.67, 1.0), 0.43, 3.4)
	fx.spawn_vfx("thunder", origin + Vector2(0, -12), {
		"scale": 1.48 if wave == 2 else 1.12, "life": 0.37, "color": tint,
	})
	fx.spawn_vfx("execute", origin + Vector2(0, -32), {
		"scale": 1.08 if wave == 2 else 0.72, "life": 0.31,
	})
	fx.spawn_sparks(origin + Vector2(0, -20), 13, Color(0.90, 0.77, 1.0), 210.0, 0.33)
	if wave == 0:
		AssetDB.play_sfx("thunder", 0.04)
		fx.trigger_hitstop(0.045)
	var targets := _targets()
	if targets.is_empty():
		return
	var damage := 1.45 if wave == 2 else 0.91
	var hit_targets: Array[Node2D] = []
	var old_kind := String(fx.get("magic_kind"))
	fx.set("magic_kind", "thunder")
	for target in targets:
		var pre_marked := float(target.get("thunder_mark_timer")) > 0.0
		var poise_hit := 22.0 if wave == 2 else 14.0
		if pre_marked:
			poise_hit += 24.0 if wave == 2 else 10.0
		if _hit(fx, target, damage, poise_hit, "thunder") <= 0.0:
			continue
		if target.has_method("apply_thunder_mark"):
			target.call("apply_thunder_mark", 6.0)
		hit_targets.append(target)
	fx.set("magic_kind", old_kind)
	# 把阵内命中目标串成一道短链。链光沿目标跳转，但每波每个目标只受一次伤害。
	var chain_count := mini(hit_targets.size(), 7 if level >= 2 else 5)
	var previous := origin + Vector2(0, -12)
	for i in range(chain_count):
		var target := hit_targets[i]
		var next_point: Vector2 = target.global_position + Vector2(0, -25)
		fx.spawn_lightning_bolt(previous, next_point, tint, 5.0 if i == 0 else 3.2, 0.24)
		previous = next_point
	if wave == 2 and not hit_targets.is_empty() and mind_id == GameState.equipped_mind_method:
		caster.set("thunder_charge", minf(100.0, float(caster.get("thunder_charge")) + 40.0 + float(level - 1) * 10.0))
		GameState.stats_changed.emit()


func draw_layer(ci: CanvasItem, ground: bool) -> void:
	if ground:
		_draw_ground(ci)
	else:
		_draw_foreground(ci)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_ground(ci: CanvasItem) -> void:
	var reveal := clampf(elapsed / 0.24, 0.0, 1.0)
	var fade := clampf((1.78 - elapsed) / 0.32, 0.0, 1.0)
	if fade <= 0.0:
		return
	var spin := elapsed * (0.82 if mind_id != "xf_zixiao" else -1.12)
	ci.draw_set_transform(origin, 0.0, Vector2.ONE)
	ci.draw_circle(Vector2.ZERO, radius * reveal, Color(_color.r, _color.g, _color.b, 0.038 * fade))
	ci.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 96, Color(_color.r, _color.g, _color.b, 0.62 * fade), 2.2)
	ci.draw_arc(Vector2.ZERO, radius * 0.95, spin, spin + TAU, 72, Color(1.0, 0.94, 0.76, 0.35 * fade), 1.2)
	ci.draw_arc(Vector2.ZERO, radius * 0.66, -spin * 1.34, -spin * 1.34 + TAU, 64, Color(_color.r, _color.g, _color.b, 0.48 * fade), 1.8)
	ci.draw_arc(Vector2.ZERO, radius * 0.24, spin * 1.7, spin * 1.7 + TAU, 40, Color(1.0, 0.96, 0.80, 0.62 * fade), 1.3)
	for i in range(8):
		var angle := spin + float(i) * TAU / 8.0
		var start := Vector2.from_angle(angle) * radius * 0.86
		var finish := Vector2.from_angle(angle) * radius * (0.96 if i % 2 == 0 else 0.93)
		ci.draw_line(start, finish, Color(1.0, 0.92, 0.70, 0.72 * fade), 3.0 if i % 2 == 0 else 1.6)
		ci.draw_circle(Vector2.from_angle(angle) * radius * 0.72, 3.4, Color(1.0, 0.96, 0.82, 0.72 * fade))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_foreground(ci: CanvasItem) -> void:
	match mind_id:
		"xf_taibai":
			_draw_sky_sword(ci)
		"xf_xuesha":
			_draw_blood_phoenix(ci)
		"xf_xuanming":
			_draw_ice_spires(ci)
		"xf_zixiao":
			_draw_thunder_lances(ci)


func draw_title(ci: CanvasItem) -> void:
	if elapsed < 0.06 or elapsed > 1.20:
		return
	var alpha := minf(clampf(elapsed / 0.17, 0.0, 1.0), clampf((1.20 - elapsed) / 0.27, 0.0, 1.0))
	_draw_title_at(ci, origin + Vector2(0, -166), alpha, 43.0)


func _draw_title_at(ci: CanvasItem, at: Vector2, alpha: float, size: float) -> void:
	var font: Font = AssetDB.font_wild if AssetDB.font_wild != null else AssetDB.font_serif
	if font == null:
		return
	var text := "【%s】" % _title
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size)).x
	var scale_factor := 0.92 + 0.08 * clampf(elapsed / 0.18, 0.0, 1.0)
	ci.draw_set_transform(at, 0.0, Vector2(scale_factor, scale_factor))
	var baseline := Vector2(-width * 0.5, 0.0)
	var shade := Color(0.035, 0.025, 0.035, alpha * 0.9)
	var glow := Color(_color.r, _color.g, _color.b, alpha * 0.54)
	ci.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), 9, shade)
	ci.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), 4, glow)
	ci.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), Color(1.0, 0.97, 0.87, alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# 剑开天门压轴巨剑：天门裂开 → 巨剑拖着残影与风线贯地 → 插地颤鸣 → 化作灵光碎点散去。
const GATE_AT := Vector2(0, -262)
const SWORD_LAND := 1.21

func _draw_sky_sword(ci: CanvasItem) -> void:
	_draw_sky_gate(ci)
	_draw_lock_beam(ci)
	if elapsed < 0.78 or elapsed > 1.72:
		return
	var alpha := clampf((elapsed - 0.78) / 0.08, 0.0, 1.0) * clampf((1.72 - elapsed) / 0.30, 0.0, 1.0)
	var y := 0.0
	var slam := 0.0
	if elapsed < SWORD_CHARGE_END:
		# 蓄势：从天门里缓缓压下，越压越慢
		var cu := clampf((elapsed - 0.78) / (SWORD_CHARGE_END - 0.78), 0.0, 1.0)
		y = lerpf(-300.0, -165.0, _ease_out_q(cu))
	elif elapsed < SWORD_LAND:
		# 猛砸：剩下一段距离在极短时间内加速砸到底
		var su := clampf((elapsed - SWORD_CHARGE_END) / (SWORD_LAND - SWORD_CHARGE_END), 0.0, 1.0)
		slam = su
		y = lerpf(-165.0, -4.0, su * su * su)
	else:
		y = -4.0
	var at := origin + Vector2(0, y)
	var angle := -0.03 + sin(elapsed * 4.0) * 0.012
	if elapsed < SWORD_CHARGE_END:
		angle += sin(elapsed * 60.0) * 0.006   # 蓄力时剑身细颤
		_draw_charge_motes(ci, at)
	elif elapsed < SWORD_LAND:
		# 猛砸残影：剑身被拉长的青色拖影
		for k in range(1, 5):
			var ghost := at + Vector2(0, -float(k) * 30.0 * slam)
			_draw_blade_ghost(ci, ghost, angle, 0.45 / float(k))
		for i in range(8):
			var sx := (-1.0 if i % 2 == 0 else 1.0) * (30.0 + float(i) * 8.0)
			var sy := -40.0 - float((i * 53) % 200)
			ci.draw_line(at + Vector2(sx, sy), at + Vector2(sx, sy - 120.0), Color(1.2, 2.0, 1.9, 0.7 * slam), 2.0)
	else:
		var lt := elapsed - SWORD_LAND
		angle += sin(lt * 52.0) * 0.05 * exp(-lt * 8.0)
	var up := Vector2.UP.rotated(angle)
	for k in range(5):
		SwordArtFX.glow_dot(ci, at + up * (30.0 + 55.0 * float(k)), 60.0, Color(0.30, 0.85, 0.8, 0.2 * alpha))
	if elapsed < SWORD_LAND and elapsed >= SWORD_CHARGE_END:
		SwordArtFX.glow_beam(ci, at + up * 600.0, at + up * 280.0, 70.0, Color(0.5, 1.3, 1.25, 0.6 * alpha))
	_draw_blade_ghost(ci, at, angle, 0.30 * alpha, 1.45)
	_draw_giant_blade(ci, at, angle, alpha)
	_draw_blade_motes(ci, at, angle)


const SWORD_CHARGE_END := 1.08


# 锁定光柱：天门到落点之间一道越来越亮的竖直光束，落点光圈收拢，告诉玩家「要砸这里」。
func _draw_lock_beam(ci: CanvasItem) -> void:
	if elapsed < 0.62 or elapsed > SWORD_LAND + 0.04:
		return
	var u := clampf((elapsed - 0.62) / (SWORD_LAND - 0.62), 0.0, 1.0)
	var top := origin + GATE_AT
	# 光柱只在巨剑现身前亮，剑身出来后收成细线，免得把剑身糊成一片白
	var beam_a := clampf(1.0 - (elapsed - 0.80) / 0.12, 0.0, 1.0)
	if beam_a > 0.0:
		var w := 10.0 + 30.0 * clampf((elapsed - 0.62) / 0.18, 0.0, 1.0)
		SwordArtFX.glow_beam(ci, top, origin, w, Color(0.42, 0.96, 0.94, 0.55 * beam_a))
		SwordArtFX.glow_beam(ci, top, origin, w * 0.2, Color(1.6, 2.4, 2.3, 0.8 * beam_a))
	SwordArtFX.glow_dot(ci, origin, 40.0 + 40.0 * u, Color(0.6, 1.3, 1.25, 0.45 * u))
	ci.draw_set_transform(origin, 0.0, Vector2(1.0, 0.5))
	var rr := lerpf(150.0, 36.0, _smooth(u))
	ci.draw_arc(Vector2.ZERO, rr, 0.0, TAU, 48, Color(1.4, 2.2, 2.1, 0.5 + 0.5 * u), 3.0)
	ci.draw_arc(Vector2.ZERO, rr * 0.7, elapsed * 3.0, elapsed * 3.0 + TAU * 0.7, 32, Color(2.0, 1.7, 0.9, 0.6 * u), 2.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# 蓄力：灵光碎点从四周旋入剑身。
func _draw_charge_motes(ci: CanvasItem, at: Vector2) -> void:
	for i in range(16):
		var ph := fmod(elapsed * 1.6 + float(i) * 0.137, 1.0)
		var ang := float(i) * 2.399 + elapsed * 3.0
		var dist := lerpf(150.0, 6.0, ph)
		var p := at + Vector2(0, -130) + Vector2(cos(ang) * dist, sin(ang) * dist * 0.6)
		var a := ph * 1.2
		ci.draw_line(p, p.lerp(at + Vector2(0, -130), 0.12), Color(1.4, 2.3, 2.2, minf(1.0, a)), 2.0)


static func _ease_out_q(u: float) -> float:
	return 1.0 - pow(1.0 - u, 3.0)


# 天门：巨剑现身前，阵心上空先裂开一道竖直金光缝，向两侧放出光芒，巨剑从缝里落下后合拢。
func _draw_sky_gate(ci: CanvasItem) -> void:
	if elapsed < 0.50 or elapsed > 1.10:
		return
	var open_u := clampf((elapsed - 0.50) / 0.28, 0.0, 1.0)
	var close_u := clampf((elapsed - 0.86) / 0.24, 0.0, 1.0)
	var width := 26.0 * _smooth(open_u) * (1.0 - _smooth(close_u))
	var alpha := clampf(open_u * 2.0, 0.0, 1.0) * (1.0 - close_u)
	if alpha <= 0.0:
		return
	var c := origin + GATE_AT
	SwordArtFX.glow_dot(ci, c, 130.0 * _smooth(open_u), Color(1.6, 1.3, 0.6, 0.6 * alpha))
	for i in range(9):
		var ang := PI * 0.5 + (float(i) - 4.0) * 0.17
		var ray_len := (90.0 + float((i * 37) % 50)) * _smooth(open_u)
		ci.draw_line(c, c - Vector2.from_angle(ang) * ray_len, Color(1.8, 1.5, 0.8, 0.45 * alpha), 3.0)
		ci.draw_line(c, c + Vector2.from_angle(ang) * ray_len * 0.6, Color(1.0, 0.90, 0.58, 0.20 * alpha), 2.0)
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -78), c + Vector2(width, 0), c + Vector2(0, 78), c + Vector2(-width, 0),
	]), Color(2.0, 1.6, 0.8, 0.75 * alpha))
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -64), c + Vector2(width * 0.45, 0), c + Vector2(0, 64), c + Vector2(-width * 0.45, 0),
	]), Color(2.8, 2.7, 2.3, alpha))


func _draw_giant_blade(ci: CanvasItem, at: Vector2, angle: float, alpha: float) -> void:
	ci.draw_set_transform(at, angle, Vector2.ONE)
	var blade_outline := PackedVector2Array([
		Vector2(-9, -260), Vector2(-14, -222), Vector2(-22, -76),
		Vector2(0, 0), Vector2(22, -76), Vector2(14, -222),
		Vector2(8, -260), Vector2(0, -272),
	])
	var blade := PackedVector2Array([
		Vector2(-6, -254), Vector2(-10, -215), Vector2(-16, -78),
		Vector2(0, -12), Vector2(16, -78), Vector2(10, -215),
		Vector2(6, -254), Vector2(0, -263),
	])
	ci.draw_colored_polygon(blade_outline, Color(0.045, 0.31, 0.35, alpha))
	ci.draw_colored_polygon(blade, Color(0.45, 1.05, 1.0, alpha))
	ci.draw_line(Vector2(0, -248), Vector2(0, -27), Color(2.6, 2.7, 2.4, alpha), 3.0)
	ci.draw_line(Vector2(-12, -176), Vector2(-1, -42), Color(0.19, 0.72, 0.74, 0.8 * alpha), 2.0)
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-38, -209), Vector2(-47, -198), Vector2(-30, -189),
		Vector2(0, -196), Vector2(30, -189), Vector2(47, -198),
		Vector2(38, -209), Vector2(0, -201),
	]), Color(1.9, 1.45, 0.55, alpha))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-9, -215), Vector2(0, -202), Vector2(9, -215),
		Vector2(0, -226),
	]), Color(0.80, 1.0, 0.88, alpha))
	ci.draw_line(Vector2(0, -264), Vector2(0, -292), Color(1.0, 0.83, 0.38, alpha), 9.0)
	ci.draw_line(Vector2(0, -262), Vector2(0, -289), Color(0.42, 0.96, 0.90, alpha), 4.0)
	ci.draw_circle(Vector2.ZERO, 7.0, Color(1.0, 0.91, 0.55, alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# 只画剑身轮廓的单色剪影，用作残影和外层光晕。
func _draw_blade_ghost(ci: CanvasItem, at: Vector2, angle: float, alpha: float, grow := 1.0) -> void:
	if alpha <= 0.0:
		return
	ci.draw_set_transform(at, angle, Vector2(grow, 1.0 + (grow - 1.0) * 0.15))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-9, -260), Vector2(-14, -222), Vector2(-22, -76),
		Vector2(0, 0), Vector2(22, -76), Vector2(14, -222),
		Vector2(8, -260), Vector2(0, -272),
	]), Color(0.42, 0.96, 0.94, alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# 收势：剑身自下而上碎成灵光小方点，向上飘散。
func _draw_blade_motes(ci: CanvasItem, at: Vector2, angle: float) -> void:
	var dissolve := clampf((elapsed - 1.40) / 0.32, 0.0, 1.0)
	if dissolve <= 0.0:
		return
	var rot := Transform2D(angle, at)
	for i in range(22):
		var frac := fmod(float(i) * 0.618, 1.0)
		if frac > dissolve:
			continue
		var local := Vector2(sin(float(i) * 2.3) * 14.0, -260.0 * frac)
		var rise := (dissolve - frac) * 120.0
		var p: Vector2 = rot * local + Vector2(sin(float(i) * 1.7 + elapsed * 6.0) * 6.0, -rise)
		var a := clampf(1.0 - (dissolve - frac) * 2.2, 0.0, 1.0)
		ci.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(1.3, 2.2, 2.1, a))


static func _smooth(u: float) -> float:
	return u * u * (3.0 - 2.0 * u)


func _draw_blood_phoenix(ci: CanvasItem) -> void:
	if elapsed < 0.28 or elapsed > 1.72:
		return
	var fade_in := clampf((elapsed - 0.28) / 0.18, 0.0, 1.0)
	var fade_out := clampf((1.72 - elapsed) / 0.30, 0.0, 1.0)
	var alpha := fade_in * fade_out
	var wave := sin((elapsed - 0.28) * 3.2)
	var at := origin + Vector2(0, -120 + wave * 14.0)
	if _phoenix != null:
		var sz := _phoenix.get_size()
		var scale_fit := minf(1.0, minf(500.0 / maxf(1.0, sz.x), 360.0 / maxf(1.0, sz.y)))
		ci.draw_set_transform(at, -wave * 0.025, Vector2.ONE * scale_fit)
		ci.draw_texture_rect(_phoenix, Rect2(-sz * 0.5, sz), false, Color(1.0, 0.77, 0.48, alpha))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		_draw_phoenix_fallback(ci, at, alpha, wave)


func _draw_phoenix_fallback(ci: CanvasItem, at: Vector2, alpha: float, wave: float) -> void:
	ci.draw_set_transform(at, 0.0, Vector2.ONE)
	var wing_outer := Color(0.86, 0.13, 0.035, alpha * 0.80)
	var wing_inner := Color(1.0, 0.39, 0.055, alpha * 0.88)
	var fire_core := Color(1.0, 0.82, 0.27, alpha)
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-20, -18), Vector2(-88, -48), Vector2(-182, -70),
		Vector2(-248, -120), Vector2(-212, -50), Vector2(-155, -6),
		Vector2(-222, -26), Vector2(-178, 22), Vector2(-106, 32),
		Vector2(-55, 18),
	]), wing_outer)
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(20, -18), Vector2(88, -48), Vector2(182, -70),
		Vector2(248, -120), Vector2(212, -50), Vector2(155, -6),
		Vector2(222, -26), Vector2(178, 22), Vector2(106, 32),
		Vector2(55, 18),
	]), wing_outer)
	for i in range(6):
		var frac := float(i) / 5.0
		var xl := lerpf(-58.0, -212.0, frac)
		var xr := -xl
		var yl := lerpf(5.0, -78.0, frac) + sin(elapsed * 5.0 + float(i)) * 6.0
		ci.draw_line(Vector2(-32, -14), Vector2(xl, yl - 42.0), wing_inner, 13.0 - float(i))
		ci.draw_line(Vector2(32, -14), Vector2(xr, yl - 42.0), wing_inner, 13.0 - float(i))
		ci.draw_line(Vector2(-32, -14), Vector2(xl, yl - 42.0), fire_core, 3.0)
		ci.draw_line(Vector2(32, -14), Vector2(xr, yl - 42.0), fire_core, 3.0)
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-39, -14), Vector2(-16, -47), Vector2(0, -58),
		Vector2(18, -46), Vector2(39, -13), Vector2(22, 30),
		Vector2(0, 55), Vector2(-22, 30),
	]), wing_inner)
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-15, -44), Vector2(0, -69), Vector2(20, -44),
		Vector2(16, -5), Vector2(0, 25), Vector2(-16, -5),
	]), fire_core)
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(15, -48), Vector2(48, -64), Vector2(36, -40),
	]), Color(1.0, 0.40, 0.06, alpha))
	ci.draw_circle(Vector2(14, -47), 4.0, Color(1.0, 0.98, 0.72, alpha))
	ci.draw_line(Vector2(-13, 36), Vector2(-27, 77), wing_inner, 9.0)
	ci.draw_line(Vector2(0, 40), Vector2(0, 88), fire_core, 10.0)
	ci.draw_line(Vector2(13, 36), Vector2(28, 77), wing_inner, 9.0)
	for i in range(5):
		var tail_x := float(i - 2) * 12.0
		var tail_y := 66.0 + absf(float(i - 2)) * 5.0
		ci.draw_line(Vector2(0, 34), Vector2(tail_x, tail_y + wave * 6.0), fire_core, 5.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_ice_spires(ci: CanvasItem) -> void:
	if elapsed < 0.24 or elapsed > 1.64:
		return
	var fade := clampf((1.64 - elapsed) / 0.31, 0.0, 1.0)
	var frost := minf(elapsed / 0.38, 1.0)
	for i in range(9):
		var angle := float(i) * TAU / 9.0 + elapsed * 0.38
		var dist := radius * lerpf(0.54, 0.93, float(i % 3) / 2.0)
		var pos := origin + Vector2(cos(angle) * dist, sin(angle) * dist * 0.45)
		var height := (72.0 + float((i * 7) % 4) * 23.0) * frost
		ci.draw_colored_polygon(PackedVector2Array([
			pos + Vector2(-20, 0), pos + Vector2(-7, -height * 0.62),
			pos + Vector2(0, -height), pos + Vector2(17, -height * 0.54),
			pos + Vector2(20, 0),
		]), Color(0.36, 0.73, 0.91, 0.52 * fade))
		ci.draw_colored_polygon(PackedVector2Array([
			pos + Vector2(-7, 0), pos + Vector2(-2, -height * 0.62),
			pos + Vector2(0, -height * 0.92), pos + Vector2(8, 0),
		]), Color(0.85, 0.98, 1.0, 0.83 * fade))


func _draw_thunder_lances(ci: CanvasItem) -> void:
	if elapsed < 0.20 or elapsed > 1.55:
		return
	var pulse := sin(elapsed * 27.0)
	var fade := clampf((1.55 - elapsed) / 0.36, 0.0, 1.0)
	for i in range(8):
		var angle := float(i) * TAU / 8.0 + elapsed * 0.72
		var direction := Vector2.from_angle(angle)
		var base := origin + direction * radius * 0.73
		var top := base + Vector2(0, -145.0 - pulse * 14.0)
		var knee := base.lerp(top, 0.48) + direction.orthogonal() * (14.0 if i % 2 == 0 else -14.0)
		ci.draw_line(base, knee, Color(0.57, 0.30, 0.97, fade * 0.70), 9.0)
		ci.draw_line(knee, top, Color(0.93, 0.86, 1.0, fade * 0.90), 3.0)
		ci.draw_line(base, top, Color(0.74, 0.50, 1.0, fade * 0.40), 2.0)
