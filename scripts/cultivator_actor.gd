# 修士实体类 v2（玩家与各门派 AI 共用：左键按下即挥+零延迟蓄力、四大法脉心法引擎、14 门手工精制术法、5 种斗法符箓、四系印记引爆与破罡绝杀）
class_name CultivatorActor
extends CharacterBody2D

const AI_BARKS_ENGAGE := ["交出储物袋！", "此宝归我了！", "找死！", "吃我一记本门绝学！"]
const AI_BARKS_FLEE := ["点子扎手，先退！", "青山不改，后会有期！", "暂避锋芒！"]

var is_player := false
var team_id := 0
var hit_radius := 18.0
var is_dead := false

var actor_name := "顾青"
var provoked_player := false   # 先对玩家出手者：杀之不算杀孽
var _dun_earth_cd := 0.0
var faction_title := "散修"
var faction_school := "taibai"
var outfit_suffix := ""
var ai_aggro_all := false
var ai_greed := 0.5
var realm_idx := 0          # 境界序号（查 GameData.REALMS；玩家以 GameState.realm_idx 为准）
var ai_passive := false      # 过路高人：不主动出手，被打才还手

var hp := 105.0
var max_hp := 105.0
var hp_trail := 105.0
var mp := 65.0
var max_mp := 65.0
var base_atk := 14.0
var move_speed := 184.0

# 护体灵罡（韧性/破防条）
var poise := 95.0
var max_poise := 95.0
var poise_regen_delay := 0.0
var broken_stun_timer := 0.0

# 护盾与增益状态（金刚护体符 / 赤炎护心罡 / 玄冥冰甲 / 奔雷剑影 / 敛息遁影）
var shield_hp := 0.0
var shield_max := 0.0
var shield_kind := "" # "vajra", "flame", "ice"
var shield_timer := 0.0
var _flame_aura_tick := 0.0
var benlei_timer := 0.0
var benlei_level := 1
var forced_stealth_timer := 0.0
var speed_boost_timer := 0.0
var regen_hot_timer := 0.0
var regen_hot_hps := 0.0
var thunder_charge := 0.0 # 《紫霄引雷诀》移步蓄雷 (0..100)

# 四系法脉印记与异常状态（所有战斗实体统一支持！）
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

# AI 门派配置与真实随身储物袋
var ai_weapon: Dictionary = {}
var ai_mind_id := "xf_taibai"
var ai_skill_ids: Array[String] = []
var ai_bag: Array[Dictionary] = []
var ai_stones := 24
var ai_cd_timers := {}
# 交手情报（玩家在打斗中逐步看清对方）+ 底牌（不出手便看不到）
var intel_skills: Array[String] = []
var intel_casts := 0
var trump_id := ""
var trump_used := false
var _trump_rage_until := 0
var _trump_flee_until := 0
const TRUMPS := {
	"vajra": {"name": "金刚不坏身", "desc": "濒危时罡气护体，硬抗一轮猛攻"},
	"burn_blood": {"name": "燃血秘法", "desc": "以精血催动修为，攻势暴涨"},
	"xuedun": {"name": "血遁秘术", "desc": "燃血化遁光隐去身形，伺机脱身"},
}
var _ai_barked_engage := false
var _ai_barked_flee := false
var _ai_windup_timer := 0.0
var _ai_pending_action := ""
var _ai_pending_skill := ""
var _ai_pending_pos := Vector2.ZERO

# 动画与动作状态
var facing := "down"
var flip_side := false
var move_facing_dir := Vector2.DOWN
var aim_dir := Vector2.DOWN
var walk_clock := 0.0
var idle_clock := 0.0
var _footstep_dust_t := 0.0

var attack_timer := 0.0
var attack_duration := 0.24
var attack_hit_fired := false
var attack_is_heavy := false
var attack_anim_act := "slash"
var attack_anim_reverse := false
var cast_anim_timer := 0.0
var cast_anim_duration := 0.34
var combo_step := 0
var combo_reset_timer := 0.0
var attack_lunge_vel := Vector2.ZERO

# 左键「按下即挥 + 长按丝滑转蓄力」零延迟输入状态！
var _lmb_was_down := false
var _lmb_hold_t := 0.0
var _charge_time := 0.0
var _charge_ready_pinged := false
var _attack_buffer_t := 0.0

# 右键轻功闪身 & 极影破招
var dash_timer := 0.0
var dash_duration := 0.17
var dash_cd := 0.0
var dash_vel := Vector2.ZERO
var iframe_timer := 0.0
var perfect_dodge_window := 0.0
var _perfect_dodge_triggered := false
var counter_ready_timer := 0.0
var _afterimage_tick := 0.0

# 潜行隐匿（草丛 / 敛息遁影术 / 雾隐符）
var is_stealthed := false
var stealth_break_cd := 0.0

var knockback_vel := Vector2.ZERO
var hitstun_timer := 0.0
var hurt_flash_timer := 0.0
var chill_timer := 0.0
var squash_scale := Vector2.ONE

# 神行遁符引导撤离
var channel_extract_timer := 0.0
var channel_extract_slot := -1
var channel_extract_container := ""

# AI 思考状态
var _ai_think_t := 0.0
var _ai_wander_dir := Vector2.ZERO
var _ai_target: Node2D = null
var _ai_loot_goal := Vector2.ZERO
var _ai_has_goal := false

var fx_mgr: CombatFX
var world_ref: Node2D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 13.0
	col.shape = shape
	col.position = Vector2(0, -6)
	add_child(col)


func setup_player(p_world: Node2D, p_fx: CombatFX) -> void:
	is_player = true
	team_id = 0
	world_ref = p_world
	fx_mgr = p_fx
	actor_name = GameState.player_name
	outfit_suffix = ""
	sync_from_gamestate()
	poise = max_poise
	hp_trail = hp


func sync_from_gamestate() -> void:
	realm_idx = GameState.realm_idx
	max_poise = float(GameData.realm_row(realm_idx)["poise"])
	poise = minf(poise, max_poise)
	max_hp = GameState.max_hp
	hp = GameState.hp
	max_mp = GameState.max_mp
	mp = GameState.mp


# realm：境界序号（由险地区域决定，与玩家等级无关）；passive：过路高人，不主动寻衅
func setup_ai(p_world: Node2D, p_fx: CombatFX, rng: RandomNumberGenerator, realm := 0, passive := false) -> void:
	is_player = false
	world_ref = p_world
	fx_mgr = p_fx
	team_id = 100 + rng.randi_range(1, 90000)

	var fac: Dictionary = GameData.FACTIONS[rng.randi() % GameData.FACTIONS.size()]
	var sname: String = GameData.SURNAMES[rng.randi() % GameData.SURNAMES.size()]
	var gname: String = GameData.GIVEN_NAMES[rng.randi() % GameData.GIVEN_NAMES.size()]
	actor_name = sname + gname
	faction_title = fac["name"]
	faction_school = fac["school"]
	outfit_suffix = fac["outfit"]
	ai_mind_id = fac["mind"]
	ai_aggro_all = bool(fac["aggro_all"])
	ai_greed = float(fac["greed"])

	# 战力 v2.1：与玩家共用境界表
	realm_idx = clampi(realm, 0, GameData.REALMS.size() - 1)
	ai_passive = passive
	if passive:
		ai_aggro_all = false
		ai_greed = 0.0
	var row := GameData.realm_row(realm_idx)
	max_hp = float(row["hp"]) * GameData.AI_HP_SCALE
	hp = max_hp
	hp_trail = hp
	max_mp = maxf(90.0, float(row["mp"]))
	mp = max_mp
	max_poise = float(row["poise"])
	poise = max_poise
	base_atk = float(row["atk"]) * GameData.AI_ATK_SCALE
	move_speed = 140.0 + rng.randf_range(-10.0, 12.0)
	ai_stones = rng.randi_range(14, 30) * (realm_idx + 2)

	var wp_list: Array = fac["weapons"]
	ai_weapon = GameData.make_item(String(wp_list[rng.randi() % wp_list.size()]), 1)

	# 门派真实术法（敌人实战会放，死后掉对应玉简供玩家带回洞府参悟！）
	ai_skill_ids.clear()
	var sk_pool: Array = fac["skills"]
	var sk1 := String(sk_pool[rng.randi() % sk_pool.size()])
	ai_skill_ids.append(sk1)
	if sk_pool.size() > 1 and rng.randf() < 0.60:
		var sk2 := String(sk_pool[rng.randi() % sk_pool.size()])
		if sk2 != sk1:
			ai_skill_ids.append(sk2)

	# 压箱底的底牌：血量危急时才会动用，之前谁也看不出
	var tk := TRUMPS.keys()
	trump_id = String(tk[rng.randi() % tk.size()])
	trump_used = false

	# 随身真实储物袋战利品
	if rng.randf() < 0.35:
		ai_bag.append(GameData.make_mind_slip(ai_mind_id))
	ai_bag.append(GameData.make_skill_slip(sk1))
	if rng.randf() < 0.65:
		ai_bag.append(GameData.make_item("pill_huiyuan", rng.randi_range(1, 2)))
	if rng.randf() < 0.45:
		var t_pool := ["talisman_vajra", "talisman_thunder", "talisman_stealth", "talisman_poison"]
		ai_bag.append(GameData.make_item(t_pool[rng.randi() % t_pool.size()], 1))
	if rng.randf() < 0.40:
		ai_bag.append(GameData.make_secret_letter(rng))

	# 筑基及以上：专属造型 + 隐世身份 + 越级斩杀的丰厚储物袋
	if GameData.realm_major(realm_idx) >= 1:
		outfit_suffix = "-zhuji"
		faction_title = "隐世高人"
		ai_bag.append(GameData.make_mind_slip(ai_mind_id))
		ai_bag.append(GameData.pick_random_school_slip("", rng, false))
		ai_bag.append(GameData.make_item("mat_lingjing", rng.randi_range(2, 3)))
		ai_bag.append(GameData.make_item("pill_xuming", 1))
		ai_bag.append(GameData.pick_treasure(rng, true))
		ai_stones += 260


func is_charging() -> bool:
	return _charge_time >= 0.14


func charge_ratio() -> float:
	return clampf(_charge_time / maxf(0.1, _charge_threshold()), 0.0, 1.0)


func _charge_threshold() -> float:
	var wt := _get_wtype()
	var req := 0.50 if wt == "blade" else 0.42
	if is_player and GameState.has_constitution("sword_heart"):
		req *= 0.85
	return req


func _get_wtype() -> String:
	if is_player:
		return GameState.weapon_type()
	if not ai_weapon.is_empty():
		return String(GameData.ITEMS.get(ai_weapon.get("id", ""), {}).get("wtype", "sword"))
	return "sword"


func _mind_lv(xf_id: String) -> int:
	if is_player:
		return GameState.mind_level(xf_id)
	return 1 if ai_mind_id == xf_id else 0


# ================= 四系法脉印记接口 =================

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
	if is_player and GameState.has_constitution("frost_bone"):
		return
	chill_timer = maxf(chill_timer, 2.6)
	frost_decay_timer = 5.5
	if frozen_timer > 0.0:
		return
	frost_stacks = mini(3, frost_stacks + n)
	if frost_stacks >= 3:
		frost_stacks = 0
		frozen_timer = 1.65
		attack_timer = 0.0
		_ai_windup_timer = 0.0
		AssetDB.play_sfx("ice_shatter", 0.08)
		if fx_mgr != null:
			fx_mgr.spawn_ring(global_position + Vector2(0, -24), 56.0, Color(0.55, 0.94, 1.0), 0.28, 3.0)
			fx_mgr.spawn_float_text(global_position + Vector2(0, -20), "冰封！", Color(0.58, 0.95, 1.0), true, 0.95)
		if is_instance_valid(src) and bool(src.get("is_player")):
			fx_mgr.trigger_hitstop(0.04)


func apply_thunder_mark(duration := 6.0) -> void:
	if is_dead:
		return
	thunder_mark_timer = maxf(thunder_mark_timer, duration)


func apply_chill(duration: float) -> void:
	if is_player and GameState.has_constitution("frost_bone"):
		return
	chill_timer = maxf(chill_timer, duration)


func grant_shield(amount: float, kind: String, duration := 6.5) -> void:
	shield_hp = maxf(shield_hp, amount)
	shield_max = maxf(shield_max, shield_hp)
	shield_kind = kind
	shield_timer = maxf(shield_timer, duration)
	AssetDB.play_sfx("shield_up", 0.05)


# 物理插值用：上一/本次物理帧位置，镜头据此按渲染帧平滑跟随
var _ip_prev := Vector2.INF
var _ip_cur := Vector2.ZERO


func interp_pos() -> Vector2:
	if _ip_prev == Vector2.INF:
		return global_position
	return _ip_prev.lerp(_ip_cur, Engine.get_physics_interpolation_fraction())


func _physics_process(delta: float) -> void:
	var _pp := Time.get_ticks_usec()
	_ip_prev = global_position
	_physics_impl(delta)
	_ip_cur = global_position
	PerfProbe.add("修士逻辑", _pp)


func _physics_impl(delta: float) -> void:
	if is_dead:
		return
	if is_player and GameState.is_dead:
		return

	# 缓降血条尾迹
	hp_trail = lerpf(hp_trail, hp, minf(1.0, delta * 5.5))

	# 自然回灵（青莲剑域内 & 紫霄雷脉体质加速！）
	var in_domain := fx_mgr != null and fx_mgr.is_inside_sword_domain(global_position, team_id)
	var mp_regen := 4.4 if is_player else 5.0
	if is_player and GameState.concealing():
		mp_regen *= 0.75
	if is_player and GameState.has_constitution("thunder_vein"):
		mp_regen *= 1.30
	if in_domain:
		mp_regen *= 1.85
	mp = minf(max_mp, mp + mp_regen * delta)

	if regen_hot_timer > 0.0:
		regen_hot_timer = maxf(0.0, regen_hot_timer - delta)
		heal_hp(regen_hot_hps * delta, false)

	if is_player:
		GameState.hp = hp
		GameState.mp = mp

	# 韧性恢复
	if poise_regen_delay > 0.0:
		poise_regen_delay -= delta
	elif broken_stun_timer <= 0.0 and poise < max_poise:
		poise = minf(max_poise, poise + (GameData.PLAYER_POISE_REGEN if is_player else 18.0) * delta)

	# 计时器与状态印记衰减
	idle_clock += delta
	if cast_anim_timer > 0.0:
		cast_anim_timer = maxf(0.0, cast_anim_timer - delta)
	if combo_reset_timer > 0.0:
		combo_reset_timer -= delta
		if combo_reset_timer <= 0.0:
			combo_step = 0
	if dash_cd > 0.0:
		dash_cd -= delta * (2.6 if in_domain else 1.0)
	if iframe_timer > 0.0:
		iframe_timer -= delta
	if perfect_dodge_window > 0.0:
		perfect_dodge_window -= delta
	if counter_ready_timer > 0.0:
		counter_ready_timer -= delta
	if _attack_buffer_t > 0.0:
		_attack_buffer_t -= delta
	if stealth_break_cd > 0.0:
		stealth_break_cd -= delta
	if forced_stealth_timer > 0.0:
		forced_stealth_timer = maxf(0.0, forced_stealth_timer - delta)
	if speed_boost_timer > 0.0:
		speed_boost_timer = maxf(0.0, speed_boost_timer - delta)
	if benlei_timer > 0.0:
		benlei_timer = maxf(0.0, benlei_timer - delta)
		if randf() < 0.25 and fx_mgr != null:
			fx_mgr.spawn_sparks(global_position + Vector2(randf_range(-16, 16), randf_range(-42, -10)), 1, Color(0.80, 0.62, 1.0), 55.0, 0.16)
	if hitstun_timer > 0.0:
		hitstun_timer -= delta
	if hurt_flash_timer > 0.0:
		hurt_flash_timer -= delta
	if chill_timer > 0.0:
		chill_timer -= delta
	if broken_stun_timer > 0.0:
		broken_stun_timer -= delta
		if broken_stun_timer <= 0.0:
			poise = max_poise

	# 四系印记衰减与燃烧 Tick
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
			fx_mgr.spawn_sparks(global_position + Vector2(randf_range(-12, 12), randf_range(-38, -10)), 1, Color(1.0, 0.50, 0.18), 38.0, 0.24, -65.0)
		if _burn_tick <= 0.0:
			_burn_tick = 0.60
			var b_mult := 1.20 if (is_instance_valid(_burn_owner) and bool(_burn_owner.get("is_player")) and GameState.has_constitution("yang_body")) else 1.0
			if fx_mgr != null:
				fx_mgr.magic_kind = "fire"
			take_damage(maxf(3.0, burn_dps * 0.6 * b_mult), Vector2.ZERO, _burn_owner if is_instance_valid(_burn_owner) else null, false, 0.0)
			if fx_mgr != null:
				fx_mgr.magic_kind = ""
			if is_dead:
				return

	# 护盾与赤炎护心罡灼烧
	if shield_timer > 0.0:
		shield_timer -= delta
		if shield_kind == "flame":
			_flame_aura_tick -= delta
			if _flame_aura_tick <= 0.0:
				_flame_aura_tick = 0.50
				_pulse_flame_aura()
		if shield_timer <= 0.0 or shield_hp <= 0.0:
			shield_hp = 0.0
			shield_kind = ""
			shield_timer = 0.0

	squash_scale = squash_scale.lerp(Vector2.ONE, minf(1.0, delta * 14.0))
	knockback_vel = knockback_vel.move_toward(Vector2.ZERO, 920.0 * delta)
	attack_lunge_vel = attack_lunge_vel.move_toward(Vector2.ZERO, 780.0 * delta)

	# 神行遁符引导
	if is_player and channel_extract_timer > 0.0:
		channel_extract_timer -= delta
		if randf() < 0.5 and fx_mgr != null:
			fx_mgr.spawn_sparks(global_position + Vector2(0, -24), 1, Color(0.55, 0.95, 0.85), 80.0, 0.25)
		if channel_extract_timer <= 0.0:
			_complete_talisman_extract()
			return

	# 冰封状态：完全冻结成冰雕！
	if frozen_timer > 0.0:
		_charge_time = 0.0
		_ai_windup_timer = 0.0
		attack_timer = 0.0
		velocity = knockback_vel * 0.35
		move_and_slide()
		queue_redraw()
		return

	# 轻功闪身位移
	if dash_timer > 0.0:
		dash_timer -= delta
		_afterimage_tick -= delta
		if _afterimage_tick <= 0.0:
			_afterimage_tick = 0.042
			_emit_current_afterimage(Color(0.52, 0.96, 1.0) if counter_ready_timer > 0.0 else Color(0.45, 0.86, 0.98))
		velocity = dash_vel + knockback_vel
		move_and_slide()
		queue_redraw()
		return

	# 破防眩晕状态
	if broken_stun_timer > 0.0:
		_charge_time = 0.0
		_ai_windup_timer = 0.0
		attack_timer = 0.0
		velocity = knockback_vel
		move_and_slide()
		queue_redraw()
		return

	# 挥砍进行中
	if attack_timer > 0.0:
		attack_timer += delta
		var u := attack_timer / maxf(0.01, attack_duration)
		if not attack_hit_fired and u >= 0.28:
			attack_hit_fired = true
			if attack_is_heavy:
				_perform_charged_heavy_hit()
			else:
				_perform_melee_hit()
		if attack_timer >= attack_duration:
			attack_timer = 0.0
			attack_is_heavy = false
			if is_player:
				_update_facing_from_vec(move_facing_dir)
				if _attack_buffer_t > 0.0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
					_attack_buffer_t = 0.0
					_aim_at_mouse()
					start_melee_combo()

	var move_vec := Vector2.ZERO
	if is_player:
		move_vec = _process_player_control(delta)
		var in_bush := world_ref != null and world_ref.has_method("is_in_bush") and bool(world_ref.call("is_in_bush", global_position))
		is_stealthed = (forced_stealth_timer > 0.0 or (in_bush and stealth_break_cd <= 0.0)) and attack_timer <= 0.0 and _charge_time < 0.14 and dash_timer <= 0.0
	else:
		move_vec = _process_ai_control(delta)

	var spd := move_speed
	if is_player:
		spd *= 1.0 + GameState.dun_val("move")
		if GameState.yujian_on:
			spd *= 2.6 # 御剑飞行
			_yj_trail -= delta
			if _yj_trail <= 0.0 and walk_clock > 0.0:
				_yj_trail = 0.05
				_emit_current_afterimage(Color(0.60, 0.95, 1.0, 0.45))
		if _dun_earth_cd > 0.0:
			_dun_earth_cd -= delta
	if is_player and GameState.has_constitution("thunder_vein"):
		spd *= 1.08
	if speed_boost_timer > 0.0 or forced_stealth_timer > 0.0:
		spd *= 1.20
	if chill_timer > 0.0:
		spd *= 0.62
	if is_stealthed and forced_stealth_timer <= 0.0:
		spd *= 0.80
	if _charge_time >= 0.14:
		spd *= 0.45
		if randf() < 0.35 and fx_mgr != null:
			var c_col := Color(1.0, 0.88, 0.40) if charge_ratio() >= 1.0 else GameState.weapon_tint()
			fx_mgr.spawn_sparks(global_position + Vector2(randf_range(-18, 18), randf_range(-34, -6)), 1, c_col, 42.0, 0.24, -40.0)
	elif attack_timer > 0.0:
		spd *= 0.38
	if channel_extract_timer > 0.0:
		spd *= 0.20

	if hitstun_timer > 0.0 and shield_kind != "flame":
		velocity = knockback_vel
	else:
		velocity = move_vec * spd + attack_lunge_vel + knockback_vel

	move_and_slide()

	if move_vec.length_squared() > 0.01:
		walk_clock += delta * (1.22 if (is_player and GameState.berserk_timer > 0.0) else 1.0)
		# 《紫霄引雷诀》移步蓄雷！
		var zx_lv := _mind_lv("xf_zixiao")
		if zx_lv > 0 and thunder_charge < 100.0:
			thunder_charge = minf(100.0, thunder_charge + delta * (32.0 if zx_lv >= 3 else 18.0))
		_footstep_dust_t -= delta
		if _footstep_dust_t <= 0.0 and fx_mgr != null and not is_stealthed:
			_footstep_dust_t = 0.24
			fx_mgr.spawn_sparks(global_position + Vector2(0, -2), 2, Color(0.72, 0.68, 0.56, 0.7), 34.0, 0.22, 45.0)
	else:
		walk_clock = 0.0
		_footstep_dust_t = 0.06

	queue_redraw()


func _aim_at_mouse() -> void:
	var to_mouse := get_global_mouse_position() - (global_position + Vector2(0, -24))
	aim_dir = to_mouse.normalized() if to_mouse.length_squared() > 4.0 else move_facing_dir


func _process_player_control(delta: float) -> Vector2:
	if world_ref != null and world_ref.has_method("is_ui_blocking") and bool(world_ref.call("is_ui_blocking")):
		_lmb_was_down = false
		_lmb_hold_t = 0.0
		_charge_time = 0.0
		return Vector2.ZERO

	var mv := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		mv.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		mv.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		mv.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		mv.x += 1.0
	if mv.length_squared() > 0.0:
		mv = mv.normalized()
		move_facing_dir = mv
		if attack_timer <= 0.0 and _charge_time < 0.14:
			_update_facing_from_vec(move_facing_dir)

	# 零延迟鼠标左键：按下瞬间立即出招！若持续按住不放则丝滑转入蓄力重击！
	var lmb := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and channel_extract_timer <= 0.0
	if lmb and _city_peace():
		lmb = false
	if lmb:
		if not _lmb_was_down:
			_lmb_was_down = true
			_lmb_hold_t = 0.0
			_charge_time = 0.0
			_charge_ready_pinged = false
			if attack_timer <= 0.0:
				_aim_at_mouse()
				start_melee_combo()
			else:
				_attack_buffer_t = 0.18
		else:
			_lmb_hold_t += delta
			if attack_timer <= 0.0 and _lmb_hold_t >= 0.18:
				_charge_time += delta
				if _charge_time >= 0.14:
					_aim_at_mouse()
					_update_attack_facing_from_vec(aim_dir)
				if _charge_time >= _charge_threshold() and not _charge_ready_pinged:
					_charge_ready_pinged = true
					AssetDB.play_sfx("charge_ready", 0.04)
					if fx_mgr != null:
						fx_mgr.spawn_ring(global_position + Vector2(0, -24), 48.0, Color(1.0, 0.88, 0.42), 0.22, 2.5)
	else:
		if _lmb_was_down:
			_lmb_was_down = false
			if attack_timer <= 0.0 and _charge_time >= _charge_threshold():
				_aim_at_mouse()
				start_charged_heavy()
			_lmb_hold_t = 0.0
			_charge_time = 0.0
			_charge_ready_pinged = false

	return mv


func get_wasd_or_facing_dir() -> Vector2:
	var mv := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		mv.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		mv.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		mv.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		mv.x += 1.0
	return mv.normalized() if mv.length_squared() > 0.01 else move_facing_dir


func _calc_attack_speed() -> float:
	var s := GameState.attack_speed_mult() if is_player else 1.0
	if benlei_timer > 0.0:
		s *= 1.20
	if fx_mgr != null and fx_mgr.is_inside_sword_domain(global_position, team_id):
		s *= 1.28
	return s


func start_melee_combo() -> void:
	if attack_timer > 0.0 or dash_timer > 0.0 or is_dead or broken_stun_timer > 0.0 or frozen_timer > 0.0:
		return
	var wt := _get_wtype()
	var spd_mult := _calc_attack_speed()
	var base_dur := 0.22 if wt == "sword" else (0.30 if wt == "blade" else 0.23)
	if combo_step == 2:
		base_dur += 0.06
	attack_duration = base_dur / spd_mult
	attack_timer = 0.001
	attack_hit_fired = false
	attack_is_heavy = false
	_update_attack_facing_from_vec(aim_dir)
	if wt == "flying":
		attack_anim_act = "cast"
		attack_anim_reverse = false
	elif wt == "blade":
		attack_anim_act = "chop" if combo_step == 2 else "slash"
		attack_anim_reverse = (combo_step == 1)
	else:
		attack_anim_act = "thrust" if combo_step == 2 else "slash"
		attack_anim_reverse = (combo_step == 1)
	var lunge := 175.0 if combo_step == 2 else 105.0
	if wt == "flying":
		lunge = 35.0
	attack_lunge_vel = aim_dir * lunge
	AssetDB.play_sfx("sword_ring" if wt == "flying" else ("heavy_slash" if (wt == "blade" or combo_step == 2) else "slash"), 0.09)


func start_charged_heavy() -> void:
	if attack_timer > 0.0 or dash_timer > 0.0 or is_dead or broken_stun_timer > 0.0 or frozen_timer > 0.0:
		return
	var wt := _get_wtype()
	var spd_mult := _calc_attack_speed()
	attack_duration = (0.36 if wt == "blade" else 0.30) / spd_mult
	attack_timer = 0.001
	attack_hit_fired = false
	attack_is_heavy = true
	combo_step = 0
	_update_attack_facing_from_vec(aim_dir)
	if wt == "flying":
		attack_anim_act = "cast"
	elif wt == "sword":
		attack_anim_act = "thrust"
	else:
		attack_anim_act = "slash"
	attack_anim_reverse = false
	AssetDB.play_sfx("heavy_slash", 0.05)


func start_dash(prefer_dir: Vector2) -> void:
	if dash_cd > 0.0 or dash_timer > 0.0 or is_dead or broken_stun_timer > 0.0 or frozen_timer > 0.0:
		return
	channel_extract_timer = 0.0
	_charge_time = 0.0
	_charge_ready_pinged = false
	_attack_buffer_t = 0.0
	attack_timer = 0.0
	attack_is_heavy = false
	cast_anim_timer = 0.0
	var start_pos := global_position
	var d := prefer_dir.normalized() if prefer_dir.length_squared() > 0.01 else move_facing_dir
	if is_player:
		move_facing_dir = d
	_update_facing_from_vec(d)
	var dash_mult := 1.0 + (GameState.dun_val("dash") if is_player else 0.0)
	dash_vel = d * 545.0 * dash_mult
	dash_duration = 0.17
	dash_timer = dash_duration
	if fx_mgr != null:
		fx_mgr.spawn_vfx("dash", start_pos + Vector2(0, -6), {"ground": true, "rot": d.angle(), "scale": 1.0, "color": Color(1.0, 0.98, 0.92), "life": 0.36})
	var base_cd := 0.55
	if is_player and GameState.has_constitution("crafty_soul"):
		base_cd *= 0.85
	if is_player:
		base_cd = _apply_dun_on_dash(start_pos, d, 545.0 * dash_mult * 0.17, base_cd)
	if fx_mgr != null and fx_mgr.is_inside_sword_domain(global_position, team_id):
		base_cd = 0.20
	dash_cd = base_cd
	iframe_timer = 0.25
	perfect_dodge_window = 0.23
	_perfect_dodge_triggered = false
	_afterimage_tick = 0.0

	# 心法闪身被动触发！
	if _mind_lv("xf_taibai") >= 2 and fx_mgr != null:
		# 太白剑心二重·剑影：起点留一道剑光斩击周围敌人并叠剑印！
		fx_mgr.spawn_slash_arc(start_pos + Vector2(0, -24), d, Color(0.55, 0.96, 0.94), 1.15, false, 20.0, 220.0)
		for target in _get_enemies_in_radius(start_pos, 78.0):
			fx_mgr.apply_hit_with_affixes(self, target, _current_atk() * 0.65, Vector2.ZERO, Color(0.55, 0.96, 0.94), [], 12.0)
			if target.has_method("add_sword_mark"):
				target.call("add_sword_mark", 1)
	if _mind_lv("xf_xuanming") >= 2:
		# 玄冥凝霜二重·冰甲：闪身凝结 24 点护体冰甲！
		grant_shield(24.0, "ice", 5.5)
	if _mind_lv("xf_zixiao") > 0:
		thunder_charge = minf(100.0, thunder_charge + 28.0)

	if fx_mgr != null:
		fx_mgr.spawn_sparks(global_position + Vector2(0, -4), 6, Color(0.68, 0.90, 0.96, 0.85), 95.0, 0.24, 30.0)
	AssetDB.play_sfx("dash", 0.08)


# 遁法闪身被动：御风顺风 / 土行遁地 / 血影连闪 / 紫电雷光
func _apply_dun_on_dash(start_pos: Vector2, d: Vector2, dist: float, base_cd: float) -> float:
	var lv := GameState.dun_lv()
	if lv <= 0:
		return base_cd
	var end_pos := start_pos + d * dist
	match GameState.equipped_dun:
		"dn_yufeng":
			if lv >= 2:
				speed_boost_timer = maxf(speed_boost_timer, 1.0)
			if lv >= 3:
				base_cd *= 0.8
		"dn_tuxing":
			if _dun_earth_cd <= 0.0:
				_dun_earth_cd = 6.0
				forced_stealth_timer = maxf(forced_stealth_timer, [0.8, 1.2, 1.6][lv - 1])
				if fx_mgr != null:
					fx_mgr.spawn_sparks(start_pos, 14, Color(0.70, 0.56, 0.32), 120.0, 0.4, 60.0)
				if lv >= 3:
					counter_ready_timer = maxf(counter_ready_timer, 2.0)
		"dn_xueying":
			base_cd *= [0.7, 0.6, 0.5][lv - 1]
			hp = maxf(1.0, hp - max_hp * 0.02)
			GameState.hp = hp
			if lv >= 3:
				_dash_path_hit(start_pos, end_pos, _current_atk() * 0.5, Color(0.86, 0.16, 0.14), "")
		"dn_zidian":
			if lv >= 2:
				if fx_mgr != null:
					fx_mgr.magic_kind = "thunder"
				_dash_path_hit(start_pos, end_pos, _current_atk() * (0.6 if lv == 2 else 1.2), Color(0.70, 0.52, 1.0), "thunder")
				if fx_mgr != null:
					fx_mgr.magic_kind = ""
	return base_cd


func _dash_path_hit(a: Vector2, b: Vector2, dmg: float, col: Color, kind: String) -> void:
	if fx_mgr == null:
		return
	var seg := b - a
	var l2 := maxf(1.0, seg.length_squared())
	for f in _get_enemies_in_radius((a + b) * 0.5, seg.length() * 0.5 + 60.0):
		var p := (f as Node2D).global_position
		var t := clampf((p - a).dot(seg) / l2, 0.0, 1.0)
		if p.distance_to(a + seg * t) <= 58.0:
			fx_mgr.apply_hit_with_affixes(self, f, dmg, seg.normalized() * 120.0, col, [], 16.0)
			if kind == "thunder" and GameState.dun_lv() >= 3:
				f.set("broken_stun_timer", maxf(float(f.get("broken_stun_timer")), 0.3))
	fx_mgr.spawn_sparks((a + b) * 0.5 + Vector2(0, -20), 10, col, 160.0, 0.3)


func _current_atk() -> float:
	var atk := GameState.attack_power() if is_player else base_atk
	if not is_player and not ai_weapon.is_empty():
		atk += float(GameData.ITEMS.get(ai_weapon.get("id", ""), {}).get("atk", 6))
	if not is_player and Time.get_ticks_msec() < _trump_rage_until:
		atk *= 1.45
	return atk


func _use_trump() -> void:
	trump_used = true
	var tn := String(TRUMPS[trump_id]["name"])
	match trump_id:
		"vajra":
			grant_shield(max_hp * 0.35, "vajra", 8.0)
		"burn_blood":
			_trump_rage_until = Time.get_ticks_msec() + 9000
			hp = minf(max_hp, hp + max_hp * 0.10)
		"xuedun":
			forced_stealth_timer = 2.6
			speed_boost_timer = 3.0
			_trump_flee_until = Time.get_ticks_msec() + 3200
	if fx_mgr != null:
		fx_mgr.spawn_ring(global_position + Vector2(0, -24), 110.0, Color(0.92, 0.22, 0.16), 0.42, 4.5)
		fx_mgr.spawn_float_text(global_position + Vector2(0, -40), "底牌 · %s！" % tn, Color(1.0, 0.36, 0.28), true, 1.2)
		fx_mgr.add_shake(5.0)
	AssetDB.play_sfx("roar", 0.05)


func _get_enemies_in_radius(center: Vector2, rad: float) -> Array:
	var res := []
	if world_ref == null or not world_ref.has_method("get_combatants"):
		return res
	for target in world_ref.call("get_combatants"):
		if not is_instance_valid(target) or target == self or bool(target.get("is_dead")) or int(target.get("team_id")) == team_id:
			continue
		if center.distance_to((target as Node2D).global_position) <= rad + float(target.get("hit_radius")):
			res.append(target)
	return res


func _consume_stealth_and_counter() -> Dictionary:
	var ambush := false
	var counter := false
	if is_player:
		if is_stealthed or forced_stealth_timer > 0.0:
			ambush = true
			is_stealthed = false
			forced_stealth_timer = 0.0
		stealth_break_cd = 2.0
		if counter_ready_timer > 0.0:
			counter = true
			counter_ready_timer = 0.0
	return {"ambush": ambush, "counter": counter}


# 命中触发心法/法器/印记/破罡绝杀统一钩子！
func _on_attack_hit_target(target: Node2D, is_heavy_or_finisher: bool, dmg_base: float, tint: Color) -> void:
	if not is_instance_valid(target) or bool(target.get("is_dead")) or fx_mgr == null:
		return
	var wt := _get_wtype()
	var tpos := target.global_position + Vector2(0, -24)

	# 1. 【破罡绝杀】处决：重击或终结段命中破防单膝跪地的敌人触发金光十字绝杀！
	if is_player and is_heavy_or_finisher and float(target.get("broken_stun_timer")) > 0.0:
		target.set("broken_stun_timer", 0.0)
		target.set("poise", float(target.get("max_poise")))
		fx_mgr.spawn_execute_cross(tpos, Color(1.0, 0.88, 0.36), 64.0)
		fx_mgr.spawn_ring(tpos, 86.0, Color(1.0, 0.86, 0.35), 0.32, 4.0)
		fx_mgr.spawn_float_text(target.global_position + Vector2(0, -26), "破罡绝杀！+15灵力", Color(1.0, 0.88, 0.36), true, 1.05)
		fx_mgr.trigger_hitstop(0.075)
		fx_mgr.add_shake(10.0)
		AssetDB.play_sfx("guard_break", 0.02)
		mp = minf(max_mp, mp + 15.0)
		GameState.mp = mp
		GameState.stats_changed.emit()
		fx_mgr.apply_hit_with_affixes(self, target, dmg_base * 1.15, aim_dir * 300.0, Color(1.0, 0.88, 0.36), [{"id": "realm_pierce", "v": GameData.PIERCE_EXECUTE}], 0.0, true)
		return

	# 2. 【太白剑心诀】叠剑印（满5层三重自动出追踪穿心剑！）
	var tb_lv := _mind_lv("xf_taibai")
	if (tb_lv > 0 or (is_player and GameState.equipped_weapon.get("id") == "wp_gengjin")) and (wt == "sword" or wt == "flying"):
		if target.has_method("add_sword_mark"):
			target.call("add_sword_mark", 1)
			if tb_lv >= 3 and int(target.get("sword_marks")) >= 5:
				target.call("consume_sword_marks")
				fx_mgr.spawn_sky_sword(target.global_position, self, team_id, _current_atk() * 1.55, 32.0, 0.16, true, true)
				fx_mgr.spawn_float_text(target.global_position, "剑心穿云！", Color(0.56, 0.98, 0.95), true)
				mp = minf(max_mp, mp + 15.0)

	# 3. 【血煞燃魂经 / 火刀】灼焚 + 重击爆炎！
	var xs_lv := _mind_lv("xf_xuesha")
	var apply_fire := xs_lv > 0 or (is_player and GameState.weapon_has_burn())
	if apply_fire:
		if is_heavy_or_finisher and float(target.get("burn_timer")) > 0.0:
			_trigger_fire_explosion(target, xs_lv)
		elif target.has_method("apply_burn"):
			target.call("apply_burn", 3.5, _current_atk() * 0.42, self)

	# 4. 【玄冥冰脉 / 寒霜剑】重击碎冰爆裂！
	var xm_lv := _mind_lv("xf_xuanming")
	if is_heavy_or_finisher and float(target.get("frozen_timer")) > 0.0:
		target.set("frozen_timer", 0.0)
		var bonus_m := 0.45 + (0.25 if (is_player and GameState.has_constitution("frost_bone")) else 0.0)
		fx_mgr.spawn_execute_cross(tpos, Color(0.56, 0.94, 1.0), 50.0)
		fx_mgr.spawn_float_text(target.global_position, "碎冰爆裂！", Color(0.58, 0.96, 1.0), true)
		AssetDB.play_sfx("ice_shatter", 0.05)
		fx_mgr.apply_hit_with_affixes(self, target, dmg_base * bonus_m, Vector2.ZERO, Color(0.56, 0.94, 1.0), [], 35.0 if xm_lv >= 3 else 16.0, true)
		if xm_lv >= 3:
			for si in range(4):
				var sd := Vector2.from_angle(si * PI * 0.5 + 0.4)
				fx_mgr.spawn_projectile({
					"pos": tpos, "vel": sd * 410.0, "owner": self, "team": team_id,
					"dmg": _current_atk() * 0.62, "poise_dmg": 12.0, "knock": 90.0,
					"is_ice_shard": true, "add_frost": 1, "color": Color(0.55, 0.94, 1.0), "life": 0.65, "scale": 0.95,
				})

	# 5. 【紫霄引雷诀】满蓄雷必降天雷 + 【奔雷剑影诀】普攻链雷！
	var zx_lv := _mind_lv("xf_zixiao")
	if zx_lv > 0 and thunder_charge >= 100.0:
		thunder_charge = 0.0
		AssetDB.play_sfx("thunder", 0.08)
		fx_mgr.spawn_lightning_bolt(tpos + Vector2(0, -230), tpos, Color(0.80, 0.58, 1.0), 6.5, 0.28)
		var jumps := 4 if zx_lv >= 2 else 2
		fx_mgr.trigger_chain_lightning(tpos, target, self, team_id, _current_atk() * 0.85, 28.0 if zx_lv >= 3 else 14.0, jumps, true)
		if zx_lv >= 2:
			speed_boost_timer = 2.5
	elif benlei_timer > 0.0:
		var jumps_b := 3 if benlei_level >= 2 else 2
		fx_mgr.trigger_chain_lightning(tpos, target, self, team_id, _current_atk() * 0.52, 16.0 if benlei_level >= 3 else 8.0, jumps_b, benlei_level >= 2)

	# 6. 【赤炎护心罡三重】普攻炎爆！
	if shield_kind == "flame" and shield_hp > 0.0 and is_player and GameState.skill_level("sk_chiyan_gang") >= 3:
		fx_mgr.spawn_ring(tpos, 46.0, Color(1.0, 0.46, 0.22), 0.20, 2.5)
		fx_mgr.apply_hit_with_affixes(self, target, _current_atk() * 0.40, Vector2.ZERO, tint, [], 8.0)


func _trigger_fire_explosion(target: Node2D, xs_lv: int) -> void:
	var pos := target.global_position
	var rad := 98.0 if xs_lv >= 3 else 72.0
	var mult := 1.20 if (is_player and GameState.has_constitution("yang_body")) else 1.0
	AssetDB.play_sfx("fire_blast", 0.06)
	fx_mgr.add_shake(7.0)
	fx_mgr.spawn_vfx("fire_burst", pos + Vector2(0, 6), {"scale": rad * 2.0 / 150.0, "life": 0.5})
	fx_mgr.spawn_ring(pos + Vector2(0, -20), rad, Color(1.0, 0.46, 0.20), 0.30, 3.0)
	fx_mgr.spawn_sparks(pos + Vector2(0, -24), 8, Color(1.0, 0.58, 0.22), 210.0, 0.34)
	fx_mgr.spawn_ground_scar(pos, "fire", rad * 0.48, 3.0)
	fx_mgr.spawn_float_text(pos + Vector2(0, -22), "爆炎！", Color(1.0, 0.54, 0.24), true)
	for foe in _get_enemies_in_radius(pos, rad):
		var push: Vector2 = ((foe as Node2D).global_position - pos).normalized()
		fx_mgr.apply_hit_with_affixes(self, foe, _current_atk() * 1.15 * mult, push * 210.0, Color(1.0, 0.46, 0.20), [], 24.0, true)
	if xs_lv >= 3:
		heal_hp(max_hp * 0.08, true)


func _perform_melee_hit() -> void:
	var step := combo_step
	combo_step = (combo_step + 1) % 3
	combo_reset_timer = 0.92

	var bonus := _consume_stealth_and_counter()
	var is_ambush := bool(bonus["ambush"])
	var is_counter := bool(bonus["counter"])

	var wt := _get_wtype()
	var atk := _current_atk()
	var poise_d := GameState.weapon_poise_dmg() if is_player else float(GameData.ITEMS.get(ai_weapon.get("id", ""), {}).get("poise_dmg", 18.0))
	var dmg_mult := 1.0 if step == 0 else (1.14 if step == 1 else 1.50)
	if step == 2:
		poise_d *= 1.6 # 三段终结重击：大幅削韧
	if is_ambush:
		dmg_mult *= 2.15
		poise_d *= 2.5
	if is_counter:
		dmg_mult *= 1.85
		poise_d *= 2.1

	var tint := GameState.weapon_tint() if is_player else Color(0.92, 0.85, 0.72)
	if is_ambush:
		tint = Color(0.98, 0.78, 0.32)
	elif is_counter:
		tint = Color(0.45, 0.96, 1.0)
	elif step == 2:
		tint = tint.lightened(0.22)

	var affixes := []
	if is_player and GameState.weapon_lifesteal() > 0.0:
		affixes.append({"id": "lifesteal"})
	if is_player and GameState.weapon_has_chill():
		affixes.append({"id": "chill"})
	if is_ambush:
		affixes.append({"id": "realm_pierce", "v": GameData.PIERCE_AMBUSH})

	var origin := global_position + Vector2(0, -24)

	# 飞剑模组：弧线回旋双段穿心 + 三段三剑齐发 + 剑印联动！
	if wt == "flying" and fx_mgr != null:
		var wp_icon := "icons/" + String((GameState.equipped_weapon if is_player else ai_weapon).get("icon", "w-liuguang.png"))
		var add_mk := 1 if _mind_lv("xf_taibai") > 0 else 0
		if step < 2:
			var curve_s := 1.0 if step == 0 else -1.0
			fx_mgr.spawn_ring(origin + aim_dir * 12.0, 28.0, tint, 0.16, 2.0)
			fx_mgr.spawn_projectile({
				"pos": origin + aim_dir * 14.0, "vel": aim_dir * 560.0,
				"owner": self, "team": team_id, "dmg": atk * dmg_mult * 0.88,
				"poise_dmg": poise_d * 0.82, "knock": 135.0,
				"pierce": true, "boomerang": true, "curve_sign": curve_s,
				"glow_aura": true, "preserve_tex_color": true, "add_sword_mark": add_mk,
				"radius": 20.0, "icon_tex": wp_icon, "rot_offset": PI * 0.25,
				"color": tint, "affixes": affixes, "life": 0.78, "scale": 1.02,
			})
		else:
			fx_mgr.spawn_ring(origin + aim_dir * 16.0, 42.0, tint.lightened(0.18), 0.22, 2.5)
			for deg in [-16.0, 0.0, 16.0]:
				var d := aim_dir.rotated(deg_to_rad(deg))
				fx_mgr.spawn_projectile({
					"pos": origin + d * 18.0, "vel": d * 600.0,
					"owner": self, "team": team_id, "dmg": atk * dmg_mult * 0.72,
					"poise_dmg": poise_d * 0.75, "knock": 165.0,
					"pierce": true, "glow_aura": true, "preserve_tex_color": true, "add_sword_mark": add_mk,
					"radius": 20.0, "icon_tex": wp_icon, "rot_offset": PI * 0.25,
					"color": tint.lightened(0.15), "affixes": affixes, "life": 0.68, "scale": 1.06,
				})
		if is_ambush:
			_play_ambush_callout()
		elif is_counter:
			_play_counter_callout()
		return

	# 长剑 & 重刀：动态剑弧 + 扇形判定 + 法脉印记与破罡绝杀联动！
	var span_deg := 142.0 if wt == "sword" else 188.0
	var slash_sc := (1.08 if step < 2 else 1.40) * (1.22 if wt == "blade" else 1.0)
	if is_counter or is_ambush:
		slash_sc *= 1.28
	var reach := (78.0 if step < 2 else 98.0) * (1.18 if wt == "blade" else 1.0)
	var cos_limit := 0.14 if wt == "sword" else -0.15

	if fx_mgr != null:
		fx_mgr.spawn_slash_arc(origin + aim_dir * 14.0, aim_dir, tint, slash_sc, step == 1, 145.0 if step == 2 else 65.0, span_deg)
		if wt == "sword" and step == 2:
			fx_mgr.spawn_thrust_beam(origin, origin + aim_dir * 112.0, tint, 12.0)
		elif wt == "blade" and step == 2:
			fx_mgr.spawn_ground_scar(global_position + aim_dir * 52.0, "fire" if (is_player and GameState.weapon_has_burn()) else "slash", 32.0, 2.8)

	var hit_targets := _apply_melee_cone(reach, cos_limit, atk * dmg_mult, poise_d, 250.0 if (step == 2 or wt == "blade") else 145.0, tint, affixes, is_ambush or is_counter)
	for ht in hit_targets:
		_on_attack_hit_target(ht, step == 2, atk * dmg_mult, tint)
	if not hit_targets.is_empty():
		if is_ambush:
			_play_ambush_callout()
		elif is_counter:
			_play_counter_callout()
		elif (step == 2 or wt == "blade") and is_player and fx_mgr != null:
			fx_mgr.trigger_hitstop(0.048)


func _perform_charged_heavy_hit() -> void:
	var bonus := _consume_stealth_and_counter()
	var is_ambush := bool(bonus["ambush"])
	var is_counter := bool(bonus["counter"])
	var wt := _get_wtype()
	var atk := _current_atk()
	var poise_d := (GameState.weapon_poise_dmg() if is_player else 24.0) * 2.5
	var mult := 2.05 * (1.45 if is_ambush else 1.0) * (1.35 if is_counter else 1.0)
	var tint := GameState.weapon_tint() if is_player else Color(1.0, 0.78, 0.35)
	var affixes := []
	if is_player and GameState.weapon_lifesteal() > 0.0:
		affixes.append({"id": "lifesteal"})
	if is_player and GameState.weapon_has_chill():
		affixes.append({"id": "chill"})
	if is_ambush:
		affixes.append({"id": "realm_pierce", "v": GameData.PIERCE_AMBUSH})

	var origin := global_position + Vector2(0, -24)
	if wt == "sword":
		var start_p := global_position
		var dash_vec := aim_dir * 155.0
		for si in range(1, 5):
			_emit_afterimage_at(start_p + dash_vec * (float(si) / 5.0), tint)
		move_and_collide(dash_vec)
		iframe_timer = maxf(iframe_timer, 0.22)
		if fx_mgr != null:
			fx_mgr.spawn_thrust_beam(start_p + Vector2(0, -24), global_position + Vector2(0, -24) + aim_dir * 38.0, tint, 20.0)
			fx_mgr.spawn_ring(global_position + Vector2(0, -24), 60.0, tint, 0.25, 3.0)
			fx_mgr.spawn_float_text(global_position, "惊鸿刺！", Color(1.0, 0.90, 0.48), true)
			if world_ref != null and world_ref.has_method("get_combatants"):
				for target in world_ref.call("get_combatants"):
					if not is_instance_valid(target) or target == self or bool(target.get("is_dead")) or int(target.get("team_id")) == team_id:
						continue
					if _point_to_segment_dist((target as Node2D).global_position, start_p, global_position + aim_dir * 36.0) <= 44.0:
						fx_mgr.apply_hit_with_affixes(self, target, atk * mult, aim_dir * 290.0, tint, affixes, poise_d, true)
						_on_attack_hit_target(target, true, atk * mult, tint)
	elif wt == "blade":
		if fx_mgr != null:
			fx_mgr.spawn_slash_arc(origin, aim_dir, tint, 1.98, false, 15.0, 355.0)
			fx_mgr.spawn_ring(origin, 114.0, tint, 0.30, 4.0)
			fx_mgr.spawn_ground_scar(global_position, "fire", 52.0, 3.2)
			fx_mgr.add_shake(9.0)
			fx_mgr.spawn_float_text(global_position, "断岳旋！", Color(1.0, 0.56, 0.32), true)
		var hts := _apply_melee_cone(114.0, -1.1, atk * mult, poise_d * 1.1, 310.0, tint, affixes, true)
		for ht in hts:
			_on_attack_hit_target(ht, true, atk * mult, tint)
	else:
		if fx_mgr != null:
			var wp_icon := "icons/" + String((GameState.equipped_weapon if is_player else ai_weapon).get("icon", "w-liuguang.png"))
			var add_mk := 2 if _mind_lv("xf_taibai") > 0 else 1
			fx_mgr.spawn_float_text(global_position, "御剑贯日！", Color(0.62, 0.95, 1.0), true)
			fx_mgr.spawn_ring(origin, 64.0, tint.lightened(0.2), 0.26, 3.0)
			fx_mgr.spawn_thrust_beam(origin, origin + aim_dir * 165.0, tint, 14.0)
			fx_mgr.add_shake(6.0)
			for i in range(3):
				var off := aim_dir.orthogonal() * ((i - 1) * 18.0)
				fx_mgr.spawn_projectile({
					"pos": origin + off + aim_dir * 18.0, "vel": aim_dir * 680.0,
					"owner": self, "team": team_id, "dmg": atk * mult * 0.62,
					"poise_dmg": poise_d * 0.62, "knock": 225.0,
					"pierce": true, "glow_aura": true, "preserve_tex_color": true, "add_sword_mark": add_mk,
					"max_trail": 16, "radius": 22.0, "icon_tex": wp_icon, "rot_offset": PI * 0.25,
					"color": tint.lightened(0.25), "affixes": affixes, "life": 0.78, "scale": 1.18,
				})

	if is_ambush:
		_play_ambush_callout()
	elif is_counter:
		_play_counter_callout()


func _apply_melee_cone(reach: float, cos_limit: float, dmg: float, poise_d: float, knock_spd: float, tint: Color, affixes: Array, force_crit: bool) -> Array:
	var hit_list := []
	if fx_mgr == null or world_ref == null or not world_ref.has_method("get_combatants"):
		return hit_list
	for target in world_ref.call("get_combatants"):
		if not is_instance_valid(target) or target == self or bool(target.get("is_dead")) or int(target.get("team_id")) == team_id:
			continue
		var to_t: Vector2 = ((target as Node2D).global_position - global_position)
		var dist := to_t.length()
		if dist <= reach + float(target.get("hit_radius")):
			if dist < 24.0 or aim_dir.dot(to_t.normalized()) >= cos_limit:
				var push_dir := to_t.normalized() if cos_limit < -0.5 else aim_dir
				fx_mgr.apply_hit_with_affixes(self, target, dmg, push_dir * knock_spd, tint, affixes, poise_d, force_crit)
				hit_list.append(target)
	return hit_list


func _play_ambush_callout() -> void:
	AssetDB.play_sfx("ambush", 0.04)
	if fx_mgr != null:
		fx_mgr.trigger_hitstop(0.065)
		fx_mgr.add_shake(9.0)
		fx_mgr.spawn_ring(global_position + Vector2(0, -24), 78.0, Color(1.0, 0.80, 0.32), 0.30, 3.5)
		fx_mgr.spawn_float_text(global_position + Vector2(0, -22), "暗袭破隐！", Color(1.0, 0.82, 0.32), true, 1.0)


func _play_counter_callout() -> void:
	AssetDB.play_sfx("heavy_hit", 0.04)
	if fx_mgr != null:
		fx_mgr.trigger_hitstop(0.060)
		fx_mgr.add_shake(8.0)
		fx_mgr.spawn_ring(global_position + Vector2(0, -24), 74.0, Color(0.45, 0.96, 1.0), 0.28, 3.5)
		fx_mgr.spawn_float_text(global_position + Vector2(0, -22), "破招反击！", Color(0.48, 0.98, 1.0), true, 1.0)


static var _peace_toast_ms := -99999
var _yj_trail := 0.0


# 仙城禁斗：玩家在城中不能出招、施法、催动法宝（闪身赶路照常）
func _city_peace() -> bool:
	if not is_player or (GameState.current_location != "city" and GameState.current_location != "sect"):
		return false
	if Time.get_ticks_msec() - _peace_toast_ms > 2500:
		_peace_toast_ms = Time.get_ticks_msec()
		GameState.toast_requested.emit("城中禁斗 —— 守城卫盯着呢，收起兵刃" if GameState.current_location == "city" else "宗门禁地，不得私斗", Color(0.92, 0.80, 0.55))
	return true


func try_mind_art() -> bool:
	if not is_player or is_dead or GameState.is_dead or fx_mgr == null or not is_instance_valid(world_ref):
		return false
	if _city_peace() or GameState.yujian_on or world_ref.is_ui_blocking():
		return false
	if GameState.current_location == "duel" and world_ref.get("_duel_over"):
		return false
	if frozen_timer > 0.0 or broken_stun_timer > 0.0 or hitstun_timer > 0.0 or channel_extract_timer > 0.0:
		return false
	var id := GameState.equipped_mind_method
	var lv := _mind_lv(id)
	var art: Dictionary = GameData.MIND_ARTS.get(id, {})
	if lv < 1 or art.is_empty() or GameState.mind_art_cd > 0.0:
		return false
	var cost := int(art["mp"])
	if mp < cost:
		GameState.toast_requested.emit("灵力不足，%s需 %d 点灵力" % [art["name"], cost], Color(0.45, 0.72, 0.95))
		return false
	mp -= cost
	GameState.mp = mp
	GameState.mind_art_cd = float(art["cd"])
	is_stealthed = false
	forced_stealth_timer = 0.0
	stealth_break_cd = 2.0
	cast_anim_duration = 0.40
	cast_anim_timer = cast_anim_duration
	fx_mgr.start_mind_art(self, id, lv, _current_atk())
	GameState.stats_changed.emit()
	return true


func use_hotbar_slot(slot_idx: int) -> void:
	if not is_player or is_dead or slot_idx < 0 or slot_idx >= GameState.hotbar.size():
		return
	var item = GameState.hotbar[slot_idx]
	if item == null:
		return
	use_item_instance(item, "hotbar", slot_idx)


func use_item_instance(item: Dictionary, container_name: String, slot_idx: int) -> void:
	var uid := int(item.get("uid", 0))
	if GameState.cooldowns.has(uid):
		return
	var kind := String(item.get("kind", ""))
	if kind == "skill":
		if _city_peace():
			return
		var sk_id := String(item.get("id", ""))
		var sk: Dictionary = GameData.SKILLS.get(sk_id, {})
		if sk.is_empty():
			return
		var mp_cost := int(sk.get("mp", 12))
		if mp < mp_cost:
			GameState.toast_requested.emit("灵力不足（需 %d 灵力）" % mp_cost, Color(0.45, 0.72, 0.95))
			return
		mp -= mp_cost
		GameState.mp = mp
		var cd := float(sk.get("cd", 2.5))
		if sk.get("school") == "taibai" and _mind_lv("xf_taibai") >= 3:
			cd *= 0.80
		GameState.cooldowns[uid] = cd
		GameState.stats_changed.emit()
		if sk_id != "sk_dunying":
			is_stealthed = false
			forced_stealth_timer = 0.0
			stealth_break_cd = 2.0
		var lv := maxi(1, GameState.skill_level(sk_id))
		cast_school_skill(sk_id, lv, _get_facing_skill_target(float(sk.get("range", 240.0))))
	elif kind == "mind_slip" or kind == "skill_slip":
		if GameState.current_location == "cave":
			GameState.comprehend_slip(container_name, slot_idx)
		else:
			GameState.toast_requested.emit("未参悟的法脉玉简需安全带回【洞府蒲团】静心参悟！", Color(0.95, 0.78, 0.45))
	elif kind == "weapon":
		GameState.swap_slots(container_name, slot_idx, "weapon", 0)
		GameState.toast_requested.emit("切换佩剑：【%s】" % item.get("name", ""), Color(0.92, 0.80, 0.45))
	elif kind == "artifact" or kind == "secret":
		if container_name == "artifact" or container_name == "trump":
			# 右键法宝格/底牌格：卸回乾坤袋（洞府内）
			if GameState.current_location == "raid":
				GameState.toast_requested.emit("身处险地，法宝与底牌已封存于身 —— 回洞府方可更换", Color(0.92, 0.70, 0.45))
				return
			for bi in range(GameState.backpack.size()):
				if GameState.backpack[bi] == null:
					GameState.swap_slots(container_name, 0, "backpack", bi)
					return
			return
		# 右键乾坤袋里的法宝/秘法：能驾驭且法宝格空 → 法宝格；否则压作底牌
		var dest := "artifact" if GameData.is_mastered(item) and GameState.artifact_arr[0] == null else "trump"
		GameState.swap_slots(container_name, slot_idx, dest, 0)
		if GameState.current_location != "raid":
			GameState.toast_requested.emit(("【%s】放入法宝格 [G]" if dest == "artifact" else "【%s】压作底牌 [V]") % item.get("name", ""), Color(0.92, 0.80, 0.45))
	elif kind == "consumable":
		_consume_item(item, container_name, slot_idx)
	elif kind == "intel":
		GameState.toast_requested.emit(String(item.get("desc", "")), Color(0.92, 0.82, 0.58))


# ================= 法宝格 [G] 常用 / 底牌 [V] 每趟险地一次 =================
func use_artifact_slot(as_trump: bool) -> void:
	if is_dead or fx_mgr == null or _city_peace():
		return
	var item = (GameState.trump_arr if as_trump else GameState.artifact_arr)[0]
	if item == null:
		GameState.toast_requested.emit("未备底牌" if as_trump else "法宝格空空如也 —— 回洞府放入法宝", Color(0.80, 0.76, 0.68))
		return
	var tpl: Dictionary = GameData.ITEMS.get(String(item.get("id", "")), {})
	var mastered := GameData.is_mastered(item)
	var power := 1.0
	var uid := int(item.get("uid", 0))
	if as_trump:
		if GameState.trump_spent:
			GameState.toast_requested.emit("底牌已出，此行再无后手", Color(0.92, 0.55, 0.45))
			return
		GameState.trump_spent = true
		power = 1.6
		fx_mgr.trigger_slowmo(0.35, 0.22)
		fx_mgr.add_shake(9.0)
		fx_mgr.spawn_ring(global_position + Vector2(0, -24), 150.0, Color(0.92, 0.18, 0.12), 0.5, 5.0)
		fx_mgr.spawn_float_text(global_position + Vector2(0, -56), "底牌 · %s！" % item.get("name", ""), Color(1.0, 0.36, 0.26), true, 1.3)
		if not mastered:
			# 境界未及，强行催动：反噬三成气血
			hp = maxf(1.0, hp - max_hp * 0.30)
			GameState.hp = hp
			fx_mgr.spawn_float_text(global_position + Vector2(0, -20), "强行催动 · 反噬！", Color(0.86, 0.22, 0.20), false, 1.1)
	else:
		if not mastered:
			GameState.toast_requested.emit("境界未及，驾驭不了【%s】" % item.get("name", ""), Color(0.92, 0.55, 0.45))
			return
		if GameState.cooldowns.has(uid):
			return
		GameState.cooldowns[uid] = float(tpl.get("cd", 20.0))
		fx_mgr.spawn_float_text(global_position + Vector2(0, -50), String(item.get("name", "")), Color(0.98, 0.86, 0.52), false, 0.9)
	fx_mgr.magic_kind = ""
	_artifact_effect(String(item.get("id", "")), power)
	GameState.stats_changed.emit()
	GameState.inventory_changed.emit()


func reveal_conceal(victim: Node2D, fooled: bool) -> void:
	GameState.conceal_broken = true
	GameState.stats_changed.emit()
	if fx_mgr == null:
		return
	var c := global_position + Vector2(0, -30)
	fx_mgr.spawn_ring(c, 170.0, Color(1.0, 0.84, 0.40), 0.5, 5.0)
	fx_mgr.spawn_ring(c, 90.0, Color(0.86, 0.20, 0.12), 0.4, 3.0)
	fx_mgr.trigger_slowmo(0.24, 0.3)
	fx_mgr.add_shake(5.0)
	fx_mgr.spawn_float_text(c + Vector2(0, -34), "藏锋 · 真境%s！" % GameData.realm_name(GameState.realm_idx), Color(1.0, 0.86, 0.42), true, 1.4)
	if fooled and victim != null and is_instance_valid(victim):
		fx_mgr.spawn_float_text(victim.global_position + Vector2(0, -62), "藏锋一击", Color(1.0, 0.50, 0.36), true, 1.0)
	# 被瞒过的修士心神一乱（真境不如你的，愣神片刻）
	for f in _get_enemies_in_radius(global_position, 420.0):
		var ri: Variant = f.get("realm_idx")
		if f.get("actor_name") == null or ri == null:
			continue
		if not GameState.sees_through(int(ri)):
			fx_mgr.spawn_float_text((f as Node2D).global_position + Vector2(0, -78), "！", Color(1.0, 0.52, 0.40), true, 0.8)
			if int(ri) < GameState.realm_idx:
				f.set("broken_stun_timer", maxf(float(f.get("broken_stun_timer")), 0.4))


func _nearest_foe(rad: float) -> Node2D:
	var best: Node2D = null
	var bd := 1e9
	for f in _get_enemies_in_radius(global_position, rad):
		var d := global_position.distance_to((f as Node2D).global_position)
		if d < bd:
			bd = d
			best = f
	return best


func _artifact_effect(id: String, power: float) -> void:
	var c := global_position + Vector2(0, -24)
	var atk := _current_atk()
	match id:
		"fb_bagua":
			grant_shield(max_hp * 0.45 * power, "vajra", 6.0)
			fx_mgr.spawn_ring(c, 90.0, Color(0.98, 0.84, 0.40), 0.4, 4.0)
			if power > 1.0:
				iframe_timer = 0.7
				for f in _get_enemies_in_radius(global_position, 170.0):
					fx_mgr.apply_hit_with_affixes(self, f, atk * 0.6, ((f as Node2D).global_position - global_position).normalized() * 420.0, Color(0.98, 0.84, 0.40), [], 40.0)
		"fb_kunxian":
			var foes: Array = []
			if power > 1.0:
				foes = _get_enemies_in_radius(global_position, 330.0)
			else:
				var nf := _nearest_foe(290.0)
				if nf != null:
					foes = [nf]
			for f in foes:
				f.set("broken_stun_timer", 1.7 * power)
				fx_mgr.spawn_ring((f as Node2D).global_position + Vector2(0, -24), 40.0, Color(1.0, 0.82, 0.32), 0.4, 3.0)
				fx_mgr.spawn_float_text((f as Node2D).global_position + Vector2(0, -40), "捆仙！", Color(1.0, 0.84, 0.36), true)
		"fb_zijin":
			var rr := 230.0 * sqrt(power)
			fx_mgr.spawn_ring(c, rr, Color(0.78, 0.48, 0.98), 0.55, 6.0)
			fx_mgr.spawn_sparks(c, 26, Color(0.98, 0.80, 0.40), 260.0, 0.5)
			for f in _get_enemies_in_radius(global_position, rr):
				var pull := (global_position - (f as Node2D).global_position).normalized() * 520.0
				fx_mgr.apply_hit_with_affixes(self, f, atk * 2.4 * power, pull, Color(0.86, 0.60, 1.0), [], 55.0)
		"fb_feidao":
			var tf := _nearest_foe(460.0)
			if tf != null:
				fx_mgr.spawn_execute_cross(tf.global_position + Vector2(0, -24), Color(0.86, 0.96, 1.0), 70.0)
				fx_mgr.add_shake(8.0)
				fx_mgr.apply_hit_with_affixes(self, tf, atk * 6.0 * power, (tf.global_position - global_position).normalized() * 300.0, Color(0.86, 0.96, 1.0), [], 120.0, power > 1.0)
			else:
				fx_mgr.spawn_float_text(c, "刀光无的可取", Color(0.8, 0.8, 0.8))
		"mf_xuedun":
			forced_stealth_timer = 3.0 * power
			speed_boost_timer = 3.5 * power
			iframe_timer = 0.8
			hp = minf(max_hp, hp + max_hp * (0.10 if power <= 1.0 else 0.22))
			GameState.hp = hp
			fx_mgr.spawn_sparks(c, 22, Color(0.86, 0.10, 0.10), 200.0, 0.45)
		"mf_tianmo":
			hp = maxf(1.0, hp - max_hp * 0.20)
			GameState.hp = hp
			GameState.berserk_timer = 10.0 * power
			fx_mgr.spawn_ring(c, 110.0, Color(0.56, 0.20, 0.80), 0.5, 5.0)
			fx_mgr.spawn_float_text(c + Vector2(0, -20), "天魔解体！", Color(0.80, 0.42, 1.0), true)
		"mf_ranshou":
			GameState.life_fire = maxi(1, GameState.life_fire - 3)
			var reach := 380.0 * power
			var dir := aim_dir if aim_dir.length() > 0.1 else move_facing_dir
			for f in _get_enemies_in_radius(global_position, reach):
				var to := ((f as Node2D).global_position - global_position)
				if absf(dir.angle_to(to)) <= deg_to_rad(42.0):
					fx_mgr.apply_hit_with_affixes(self, f, atk * 7.0 * power, to.normalized() * 380.0, Color(1.0, 0.86, 0.40), [], 150.0, true)
			for k in range(5):
				fx_mgr.spawn_execute_cross(c + dir * (60.0 + k * reach / 5.0), Color(1.0, 0.86, 0.40), 46.0 + k * 6.0)
			fx_mgr.add_shake(10.0)
			fx_mgr.spawn_float_text(c + Vector2(0, -24), "燃寿 · 三日命火", Color(1.0, 0.62, 0.30), false, 1.2)


func _consume_item(item: Dictionary, container_name: String, slot_idx: int) -> void:
	if fx_mgr == null:
		__consume_item_kind_impl(item, container_name, slot_idx)
		return
	var _pk: String = fx_mgr.magic_kind
	fx_mgr.magic_kind = "arcane"
	__consume_item_kind_impl(item, container_name, slot_idx)
	fx_mgr.magic_kind = _pk


func __consume_item_kind_impl(item: Dictionary, container_name: String, slot_idx: int) -> void:
	var sub := String(item.get("sub", ""))
	var tali_mult := 1.25 if (is_player and GameState.has_constitution("crafty_soul")) else 1.0
	match sub:
		"heal_hp":
			if hp >= max_hp - 0.5:
				GameState.toast_requested.emit("气血已充盈，无需服丹", Color(0.75, 0.75, 0.72))
				return
			heal_hp(float(item.get("amount", 55)), true)
			AssetDB.play_sfx("pickup", 0.05)
		"heal_mp":
			mp = minf(max_mp, mp + float(item.get("amount", 55)))
			GameState.mp = mp
			if fx_mgr != null:
				fx_mgr.spawn_float_text(global_position, "+%d 灵力" % int(item.get("amount", 55)), Color(0.45, 0.78, 1.0))
			AssetDB.play_sfx("pickup", 0.05)
		"add_life":
			var add_d := int(item.get("amount", 6))
			GameState.life_fire += add_d
			GameState.add_xp(int(item.get("xp", 40)))
			if fx_mgr != null:
				fx_mgr.spawn_float_text(global_position, "命火 +%d天" % add_d, Color(0.98, 0.80, 0.35), true)
			AssetDB.play_sfx("breakthrough", 0.04)
		"berserk":
			if GameState.life_fire <= 2:
				GameState.toast_requested.emit("命火将熄，强服燃血丹必死无疑！", Color(0.95, 0.35, 0.30))
				return
			GameState.life_fire -= 1
			GameState.berserk_timer = float(item.get("amount", 12))
			if fx_mgr != null:
				fx_mgr.spawn_float_text(global_position, "燃血暴走！命火 -1", Color(1.0, 0.38, 0.30), true)
				fx_mgr.spawn_sparks(global_position + Vector2(0, -24), 18, Color(1.0, 0.32, 0.24), 190.0)
			AssetDB.play_sfx("fire_blast", 0.05)
		"shield_vajra":
			# 【金刚护体符】0灵力瞬发金钟罩 + 震退近敌！
			var sh_v := float(item.get("amount", 75)) * tali_mult
			grant_shield(sh_v, "vajra", 7.0)
			poise = max_poise # 金刚罩加身：护体韧性瞬间回满
			broken_stun_timer = 0.0
			if fx_mgr != null:
				fx_mgr.spawn_ring(global_position + Vector2(0, -24), 92.0, Color(1.0, 0.86, 0.36), 0.30, 4.0)
				fx_mgr.spawn_float_text(global_position, "金刚护体！+%d盾" % int(sh_v), Color(1.0, 0.88, 0.38), true)
			for foe in _get_enemies_in_radius(global_position, 92.0):
				var push: Vector2 = ((foe as Node2D).global_position - global_position).normalized()
				fx_mgr.apply_hit_with_affixes(self, foe, 12.0, push * 260.0, Color(1.0, 0.86, 0.36), [{"id": "realm_pierce", "v": GameData.PIERCE_TALISMAN}], 20.0)
		"cast_thunder_talisman":
			# 【九霄天雷符】0灵力瞬发越级轰杀底牌！
			var tpos := _get_facing_skill_target(360.0)
			cast_anim_duration = 0.28
			cast_anim_timer = 0.28
			if fx_mgr != null:
				fx_mgr.spawn_float_text(global_position, "九霄天雷符！", Color(1.0, 0.84, 0.42), true)
				fx_mgr.spawn_sky_strike({
					"pos": tpos, "owner": self, "team": team_id,
					"dmg": float(item.get("amount", 85)) * tali_mult, "poise_dmg": 65.0 * tali_mult,
					"radius": 84.0, "color": Color(1.0, 0.84, 0.42), "kind": "thunder", "delay": 0.26,
					"realm_pierce": GameData.PIERCE_TALISMAN,
				})
			AssetDB.play_sfx("cast", 0.04)
		"stealth_smoke":
			# 【敛息雾隐符】瞬发青烟强制隐身！
			forced_stealth_timer = float(item.get("amount", 3.5))
			is_stealthed = true
			stealth_break_cd = 0.0
			if fx_mgr != null:
				fx_mgr.spawn_sparks(global_position + Vector2(0, -24), 20, Color(0.55, 0.88, 0.78), 130.0, 0.42)
				fx_mgr.spawn_float_text(global_position, "雾隐遁迹！", Color(0.54, 0.96, 0.78), true)
			AssetDB.play_sfx("dash", 0.05)
		"throw_poison":
			# 【碧鳞毒雾符】掷出剧毒青雾封路！
			var tpos_p := _get_facing_skill_target(230.0)
			cast_anim_duration = 0.26
			cast_anim_timer = 0.26
			if fx_mgr != null:
				fx_mgr.spawn_zone("poison", tpos_p, self, team_id, float(item.get("amount", 18)) * tali_mult, 66.0, 5.0, 0.55)
				fx_mgr.spawn_ring(tpos_p, 68.0, Color(0.45, 0.94, 0.38), 0.26, 3.0)
				fx_mgr.spawn_float_text(tpos_p, "碧鳞毒雾！", Color(0.48, 0.95, 0.42), true)
			AssetDB.play_sfx("cast", 0.08)
		"extract":
			if GameState.current_location != "raid":
				GameState.toast_requested.emit("身在洞府安全区，无需损耗神行遁符", Color(0.82, 0.78, 0.65))
				return
			channel_extract_timer = 1.2
			channel_extract_container = container_name
			channel_extract_slot = slot_idx
			AssetDB.play_sfx("cast", 0.04)
			GameState.toast_requested.emit("正在催动千里神行遁符（1.2秒，受击将打断；配金刚符极稳）……", Color(0.50, 0.95, 0.82))
			return

	_deduct_stack(container_name, slot_idx)
	GameState.stats_changed.emit()


func _deduct_stack(container_name: String, slot_idx: int) -> void:
	var arr := GameState.get_container_array(container_name)
	if slot_idx < 0 or slot_idx >= arr.size() or arr[slot_idx] == null:
		return
	arr[slot_idx]["count"] = int(arr[slot_idx].get("count", 1)) - 1
	if int(arr[slot_idx]["count"]) <= 0:
		arr[slot_idx] = null
	GameState.inventory_changed.emit()


func _complete_talisman_extract() -> void:
	_deduct_stack(channel_extract_container, channel_extract_slot)
	channel_extract_timer = 0.0
	if world_ref != null and world_ref.has_method("extract_player"):
		world_ref.call("extract_player", "捏碎千里神行遁符，化光遁回洞府")


func _get_facing_skill_target(max_rg: float) -> Vector2:
	var origin := global_position + Vector2(0, -24)
	var dir := move_facing_dir.normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.DOWN
	if world_ref != null and world_ref.has_method("get_combatants") and max_rg > 20.0:
		var best_pos := Vector2.ZERO
		var best_score := -999.0
		for target in world_ref.call("get_combatants"):
			if not is_instance_valid(target) or target == self or bool(target.get("is_dead")) or int(target.get("team_id")) == team_id:
				continue
			var to_t: Vector2 = (target as Node2D).global_position - global_position
			var dist := to_t.length()
			if dist > 4.0 and dist <= max_rg:
				var align := dir.dot(to_t / dist)
				if align >= 0.45:
					var sc := align * 100.0 - dist * 0.1
					if sc > best_score:
						best_score = sc
						best_pos = (target as Node2D).global_position
		if best_score > -900.0:
			return best_pos
	return origin + dir * clampf(max_rg * 0.65, 130.0, 240.0)


# ================= 14 门手工精制法脉术法执行器 =================

func detonate_target_sword_marks(target: Node2D, lv := 1) -> int:
	if not is_instance_valid(target) or bool(target.get("is_dead")) or fx_mgr == null:
		return 0
	var mk := int(target.call("consume_sword_marks")) if target.has_method("consume_sword_marks") else 0
	if mk <= 0:
		return 0
	var tb_bonus := 1.18 if _mind_lv("xf_taibai") >= 2 else 1.0
	var atk := _current_atk()
	for i in range(mk):
		var off := Vector2(randf_range(-18, 18), randf_range(-10, 10))
		fx_mgr.spawn_sky_sword(target.global_position + off, self, team_id, atk * 0.85 * tb_bonus, 22.0, 0.16 + i * 0.07, lv >= 2 and mk >= 3, lv >= 3)
	# 太白剑心一重 + 万剑三重回灵！
	var mp_back := mk * ((5.0 if _mind_lv("xf_taibai") > 0 else 0.0) + (6.0 if lv >= 3 else 0.0))
	if mp_back > 0.0:
		mp = minf(max_mp, mp + mp_back)
		if is_player:
			GameState.mp = mp
			GameState.stats_changed.emit()
	return mk


func cast_school_skill(sk_id: String, lv: int, target_world_pos: Vector2) -> void:
	if not is_player:
		intel_casts += 1
		if not intel_skills.has(sk_id):
			intel_skills.append(sk_id)
	if fx_mgr == null:
		_cast_school_skill_kind_impl(sk_id, lv, target_world_pos)
		return
	var _pk: String = fx_mgr.magic_kind
	fx_mgr.magic_kind = CombatFX.SCHOOL_KIND.get(String(GameData.SKILLS.get(sk_id, {}).get("school", "")), "arcane")
	_cast_school_skill_kind_impl(sk_id, lv, target_world_pos)
	fx_mgr.magic_kind = _pk


func _cast_school_skill_kind_impl(sk_id: String, lv: int, target_world_pos: Vector2) -> void:
	if fx_mgr == null:
		return
	var origin := global_position + Vector2(0, -26)
	var dir := (target_world_pos - origin).normalized()
	if dir.length_squared() < 0.01:
		dir = move_facing_dir
	aim_dir = dir
	_update_attack_facing_from_vec(dir)
	cast_anim_duration = 0.36
	cast_anim_timer = cast_anim_duration
	var atk := _current_atk()

	match sk_id:
		# -------- 太白剑脉 --------
		"sk_fenghua":
			# 《分光化影剑》：身侧瞬生 3/5 道青光分影剑悬停 0.14s 后穿刺齐射并叠剑印！
			AssetDB.play_sfx("sword_ring", 0.06)
			var cnt := 5 if lv >= 2 else 3
			var perp := dir.orthogonal()
			for i in range(cnt):
				var frac := float(i) - float(cnt - 1) * 0.5
				var sp_pos := origin + perp * (frac * 20.0) - dir * 10.0
				var d := dir.rotated(deg_to_rad(frac * 6.5))
				fx_mgr.spawn_projectile({
					"pos": sp_pos, "vel": d * (650.0 if lv >= 2 else 560.0),
					"hold_t": 0.08 + absf(frac) * 0.03,
					"owner": self, "team": team_id, "dmg": atk * 0.68,
					"poise_dmg": 15.0, "knock": 115.0,
					"pierce": true, "homing": true, "glow_aura": true, "preserve_tex_color": true,
					"add_sword_mark": 1, "icon_tex": "icons/w-liuguang.png", "rot_offset": PI * 0.25,
					"color": Color(0.54, 0.96, 0.94), "life": 0.82, "scale": 0.95,
				})
			fx_mgr.spawn_float_text(global_position, "分光化影！", Color(0.56, 0.98, 0.95))

		"sk_wanjian":
			# 《万剑归宗·引》：引爆全场所有敌人剑印化作实质天降飞剑！（无印记则前方降 3 剑）
			AssetDB.play_sfx("sword_ring", 0.03)
			var total_mk := 0
			for foe in _get_enemies_in_radius(global_position, 440.0):
				total_mk += detonate_target_sword_marks(foe, lv)
			fx_mgr.spawn_wanjian_cast(global_position, total_mk if total_mk > 0 else 3)
			if total_mk > 0:
				fx_mgr.spawn_float_text(global_position, "万剑归宗·%d剑！" % total_mk, Color(0.56, 0.98, 0.95), true, 1.0)
			else:
				fx_mgr.spawn_float_text(global_position, "万剑归宗！", Color(0.56, 0.98, 0.95), true)
				for i in range(3):
					var off := Vector2((i - 1) * 34.0, randf_range(-16, 16))
					fx_mgr.spawn_sky_sword(target_world_pos + off, self, team_id, atk * 0.85, 22.0, 0.18 + i * 0.08, false, lv >= 3)

		"sk_qinglian":
			# 《青莲剑域》：脚下绽放 5 秒水墨青莲剑阵！
			AssetDB.play_sfx("sword_ring", 0.04)
			fx_mgr.spawn_zone("sword_domain", global_position, self, team_id, atk * 0.65, 130.0, 5.2, 0.65, lv)
			fx_mgr.spawn_ring(global_position, 134.0, Color(0.54, 0.96, 0.94), 0.34, 3.5)
			fx_mgr.spawn_float_text(global_position, "青莲剑域！", Color(0.56, 0.98, 0.94), true)

		# -------- 赤阳炎脉 --------
		"sk_fenshan":
			# 《焚山裂地斩》：沿直线撕开 4 段燃烧熔岩地裂！
			attack_duration = 0.30
			attack_timer = 0.001
			attack_hit_fired = true
			attack_anim_act = "chop"
			AssetDB.play_sfx("fire_blast", 0.05)
			fx_mgr.add_shake(7.5)
			fx_mgr.spawn_slash_arc(origin + dir * 18.0, dir, Color(1.0, 0.44, 0.20), 1.55, false, 90.0, 140.0)
			fx_mgr.spawn_float_text(global_position, "焚山裂地！", Color(1.0, 0.50, 0.24), true)
			for i in range(1, 5):
				var p := global_position + dir * (float(i) * 48.0)
				fx_mgr.spawn_vfx("fire_burst", p + Vector2(0, 6), {"scale": 0.62, "life": 0.42, "delay": float(i) * 0.05})
				fx_mgr.spawn_zone("fire_zone", p, self, team_id, atk * 0.45, 42.0 if lv >= 2 else 34.0, 3.8, 0.60, lv)
				fx_mgr.spawn_ground_scar(p, "fire", 26.0, 4.0)
				for foe in _get_enemies_in_radius(p, 44.0):
					var already_burn := float(foe.get("burn_timer")) > 0.0
					fx_mgr.apply_hit_with_affixes(self, foe, atk * 1.35, dir * 190.0, Color(1.0, 0.46, 0.22), [], 30.0 if lv >= 2 else 22.0)
					if foe.has_method("apply_burn"):
						foe.call("apply_burn", 4.0, atk * 0.46, self)
					if lv >= 3 and already_burn:
						_trigger_fire_explosion(foe, _mind_lv("xf_xuesha"))

		"sk_yehuo":
			# 《业火红莲步》：赤焰冲阵留火墙 + 落点引爆一切灼焚！
			AssetDB.play_sfx("fire_blast", 0.04)
			var start_p := global_position
			var dash_v := dir * 205.0
			for si in range(1, 5):
				var wp := start_p + dash_v * (float(si) / 5.0)
				_emit_afterimage_at(wp, Color(1.0, 0.42, 0.18))
				fx_mgr.spawn_zone("fire_zone", wp, self, team_id, atk * 0.38, 34.0, 3.2, 0.65, lv)
			move_and_collide(dash_v)
			iframe_timer = maxf(iframe_timer, 0.28)
			fx_mgr.spawn_ring(global_position + Vector2(0, -20), 96.0, Color(1.0, 0.46, 0.20), 0.30, 3.8)
			fx_mgr.spawn_vfx("fire_burst", global_position + Vector2(0, 6), {"scale": 1.05, "life": 0.5})
			fx_mgr.spawn_float_text(global_position, "业火红莲！", Color(1.0, 0.48, 0.22), true)
			var detonated := 0
			for foe in _get_enemies_in_radius(global_position, 108.0):
				if lv >= 2 and foe.has_method("apply_burn"):
					foe.call("apply_burn", 3.5, atk * 0.45, self)
				if float(foe.get("burn_timer")) > 0.0:
					detonated += 1
					_trigger_fire_explosion(foe, _mind_lv("xf_xuesha"))
				else:
					fx_mgr.apply_hit_with_affixes(self, foe, atk * 1.15, dir * 180.0, Color(1.0, 0.46, 0.22), [], 20.0)
			if lv >= 3 and detonated > 0:
				heal_hp(detonated * 10.0, true)

		"sk_chiyan_gang":
			# 《赤炎护心罡》：霸体 + 赤炎盾 + 持续火环 + 受击反炸！
			var sh_amt := 60.0 if lv >= 3 else 38.0
			grant_shield(sh_amt, "flame", 6.2)
			fx_mgr.spawn_ring(origin, 96.0, Color(1.0, 0.44, 0.20), 0.30, 4.0)
			fx_mgr.spawn_vfx("circle_fire", global_position, {"ground": true, "loop": true, "follow": self, "life": 6.2, "spin": 1.2, "squash": 0.58, "scale": 184.0 / 262.0, "fade": 0.4, "color": Color(1, 1, 1, 0.8)})
			fx_mgr.spawn_float_text(global_position, "赤炎护心罡！", Color(1.0, 0.50, 0.24), true)

		# -------- 玄冥冰脉 --------
		"sk_bingci":
			# 《玄冰刺骨阵》：前方扇形破土刺出 5/7 道锋利像素冰锥！
			AssetDB.play_sfx("cast", 0.08)
			var cnt_i := 7 if lv >= 2 else 5
			fx_mgr.spawn_float_text(global_position, "玄冰刺骨！", Color(0.55, 0.92, 1.0))
			for i in range(cnt_i):
				var frac := float(i) - float(cnt_i - 1) * 0.5
				var d := dir.rotated(deg_to_rad(frac * 13.0))
				var dist_i := 88.0 + absf(frac) * 18.0 + (i % 2) * 32.0
				fx_mgr.spawn_ice_spike(global_position + d * dist_i, self, team_id, atk * 1.25, 22.0, 0.14 + float(i) * 0.04, lv)

		"sk_hanwu":
			# 《沧澜寒雾诀》：向后轻功跃退 + 原地炸开 4.5 秒寒雾！
			AssetDB.play_sfx("dash", 0.06)
			var old_p := global_position
			fx_mgr.spawn_zone("frost_zone", old_p, self, team_id, atk * 0.42, 98.0, 4.5, 0.72, lv)
			fx_mgr.spawn_ring(old_p, 102.0, Color(0.56, 0.92, 1.0), 0.32, 3.2)
			for si in range(1, 4):
				_emit_afterimage_at(old_p - dir * (40.0 * si), Color(0.56, 0.92, 1.0))
			move_and_collide(-dir * 125.0)
			iframe_timer = maxf(iframe_timer, 0.24)
			if lv >= 2:
				grant_shield(22.0, "ice", 5.0)
			fx_mgr.spawn_float_text(global_position, "沧澜寒雾！", Color(0.56, 0.94, 1.0))

		"sk_shuangtian":
			# 《霜天绝灭印》：天降巨型玄冰印，冰雕双倍碎冰处决+飞溅追踪冰棱！
			AssetDB.play_sfx("cast", 0.04)
			fx_mgr.spawn_float_text(global_position, "霜天绝灭印！", Color(0.58, 0.95, 1.0), true)
			fx_mgr.spawn_sky_strike({
				"pos": target_world_pos, "owner": self, "team": team_id,
				"dmg": atk * 1.75, "poise_dmg": 38.0, "radius": 82.0,
				"color": Color(0.55, 0.94, 1.0), "kind": "ice_seal", "level": lv, "delay": 0.42,
			})

		# -------- 紫霄雷脉 --------
		"sk_suodi":
			# 《缩地惊雷步》：化作紫白锯齿闪电穿透敌阵并挂引雷印！
			AssetDB.play_sfx("thunder", 0.06)
			var start_p := global_position
			var dash_v := dir * 215.0
			for si in range(1, 5):
				_emit_afterimage_at(start_p + dash_v * (float(si) / 5.0), Color(0.78, 0.56, 1.0))
			move_and_collide(dash_v)
			iframe_timer = maxf(iframe_timer, 0.26)
			fx_mgr.spawn_lightning_bolt(start_p + Vector2(0, -24), global_position + Vector2(0, -24), Color(0.78, 0.56, 1.0), 6.5, 0.32)
			fx_mgr.spawn_float_text(global_position, "缩地惊雷！", Color(0.80, 0.62, 1.0), true)
			var hit_any := false
			if world_ref != null and world_ref.has_method("get_combatants"):
				for target in world_ref.call("get_combatants"):
					if not is_instance_valid(target) or target == self or bool(target.get("is_dead")) or int(target.get("team_id")) == team_id:
						continue
					if _point_to_segment_dist((target as Node2D).global_position, start_p, global_position) <= 46.0:
						hit_any = true
						fx_mgr.apply_hit_with_affixes(self, target, atk * 1.32, dir * 180.0, Color(0.78, 0.56, 1.0), [], 26.0)
						if target.has_method("apply_thunder_mark"):
							target.call("apply_thunder_mark", 6.5)
						if lv >= 3:
							fx_mgr.trigger_chain_lightning((target as Node2D).global_position + Vector2(0, -24), target, self, team_id, atk * 0.65, 14.0, 3, true)
			if hit_any and lv >= 2:
				mp = minf(max_mp, mp + 10.0)
				if is_player:
					GameState.mp = mp
					GameState.stats_changed.emit()

		"sk_tianjie":
			# 《九霄天劫雷》：向所有带「引雷印」的敌人同时劈落粗壮天劫雷柱！
			AssetDB.play_sfx("cast", 0.03)
			var marked := []
			for foe in _get_enemies_in_radius(global_position, 420.0):
				if float(foe.get("thunder_mark_timer")) > 0.0:
					marked.append(foe)
			if not marked.is_empty():
				fx_mgr.spawn_float_text(global_position, "九霄天劫·%d雷齐落！" % marked.size(), Color(0.82, 0.62, 1.0), true, 1.05)
				for idx in range(marked.size()):
					var m_foe: Node2D = marked[idx]
					m_foe.set("thunder_mark_timer", 0.0)
					fx_mgr.spawn_sky_strike({
						"pos": m_foe.global_position, "owner": self, "team": team_id,
						"dmg": atk * 1.95, "poise_dmg": 48.0, "radius": 78.0,
						"color": Color(0.78, 0.56, 1.0), "kind": "thunder", "level": lv, "delay": 0.28 + idx * 0.08,
					})
			else:
				fx_mgr.spawn_float_text(global_position, "九霄天劫雷！", Color(0.82, 0.62, 1.0), true)
				fx_mgr.spawn_sky_strike({
					"pos": target_world_pos, "owner": self, "team": team_id,
					"dmg": atk * 1.90, "poise_dmg": 46.0, "radius": 78.0,
					"color": Color(0.78, 0.56, 1.0), "kind": "thunder", "level": lv, "delay": 0.36,
				})

		"sk_benlei":
			# 《奔雷剑影诀》：引雷入体 6/7.5 秒，普攻与飞剑自动弹射连锁闪电！
			benlei_timer = 7.5 if lv >= 2 else 6.0
			benlei_level = lv
			AssetDB.play_sfx("thunder", 0.10)
			fx_mgr.spawn_ring(origin, 88.0, Color(0.78, 0.56, 1.0), 0.28, 3.5)
			fx_mgr.spawn_vfx("circle_thunder", global_position, {"ground": true, "loop": true, "follow": self, "life": 0.9, "spin": 3.0, "squash": 0.58, "scale": 190.0 / 262.0, "fade": 0.25})
			fx_mgr.spawn_vfx("thunder", global_position + Vector2(0, 6), {"scale": 0.9, "life": 0.38})
			fx_mgr.spawn_float_text(global_position, "奔雷入体！", Color(0.82, 0.64, 1.0), true)
			if lv >= 3:
				for foe in _get_enemies_in_radius(global_position, 105.0):
					var push: Vector2 = ((foe as Node2D).global_position - global_position).normalized()
					fx_mgr.apply_hit_with_affixes(self, foe, atk * 0.85, push * 260.0, Color(0.78, 0.56, 1.0), [], 28.0)

		# -------- 散修秘术 --------
		"sk_huichun":
			AssetDB.play_sfx("pickup", 0.04)
			heal_hp(max_hp * (0.46 if (lv >= 3 and hp < max_hp * 0.35) else 0.34), true)
			chill_timer = 0.0
			burn_timer = 0.0
			frost_stacks = 0
			if lv >= 2:
				regen_hot_timer = 4.0
				regen_hot_hps = max_hp * 0.045
			if lv >= 3 and hp < max_hp * 0.45:
				iframe_timer = maxf(iframe_timer, 1.0)
			fx_mgr.spawn_ring(origin, 88.0, Color(0.45, 0.96, 0.65), 0.32, 3.2)
			fx_mgr.spawn_vfx("heal", global_position + Vector2(0, 8), {"follow": self, "off": Vector2(0, 8), "scale": 0.95, "life": 0.75})
			fx_mgr.spawn_sparks(origin, 8, Color(0.48, 0.96, 0.68), 165.0)
			for foe in _get_enemies_in_radius(global_position, 88.0):
				var push: Vector2 = ((foe as Node2D).global_position - global_position).normalized()
				fx_mgr.apply_hit_with_affixes(self, foe, 8.0, push * 240.0, Color(0.45, 0.96, 0.65), [], 12.0)

		"sk_dunying":
			AssetDB.play_sfx("dash", 0.04)
			forced_stealth_timer = 4.2 if lv >= 2 else 3.2
			is_stealthed = true
			stealth_break_cd = 0.0
			fx_mgr.spawn_sparks(origin, 18, Color(0.54, 0.92, 0.78), 125.0, 0.38)
			fx_mgr.spawn_float_text(global_position, "敛息遁影！", Color(0.56, 0.96, 0.80), true)


func _pulse_flame_aura() -> void:
	if fx_mgr == null:
		return
	var atk := _current_atk()
	for target in _get_enemies_in_radius(global_position, 92.0):
		fx_mgr.apply_hit_with_affixes(self, target, atk * 0.45, Vector2.ZERO, Color(1.0, 0.46, 0.22), [], 8.0)
		if target.has_method("apply_burn"):
			target.call("apply_burn", 3.0, atk * 0.35, self)


func heal_hp(amount: float, show_text := true) -> void:
	var old := hp
	hp = minf(max_hp, hp + amount)
	if is_player:
		GameState.hp = hp
		GameState.stats_changed.emit()
	if show_text and fx_mgr != null and hp > old + 0.5:
		fx_mgr.spawn_float_text(global_position, "+%d" % int(round(hp - old)), Color(0.45, 0.94, 0.62))


func take_damage(raw_dmg: float, knock_vec: Vector2, attacker: Node2D, is_crit := false, poise_dmg := 18.0) -> float:
	if is_dead:
		return 0.0
	# 擂台比试已分胜负：不再受伤
	if GameState.current_location == "duel" and world_ref != null and bool(world_ref.get("_duel_over")):
		return 0.0

	# 【精准闪身 · 极影破招】
	if iframe_timer > 0.0:
		if is_player and perfect_dodge_window > 0.0 and not _perfect_dodge_triggered and attacker != null:
			_perfect_dodge_triggered = true
			dash_cd = 0.0
			counter_ready_timer = 2.6
			mp = minf(max_mp, mp + 18.0)
			GameState.mp = mp
			GameState.stats_changed.emit()
			AssetDB.play_sfx("perfect_dodge", 0.03)
			if fx_mgr != null:
				fx_mgr.trigger_slowmo(0.28, 0.24)
				fx_mgr.spawn_ring(global_position + Vector2(0, -24), 96.0, Color(0.50, 0.96, 1.0), 0.34, 4.0)
				fx_mgr.spawn_sparks(global_position + Vector2(0, -24), 16, Color(0.60, 0.98, 1.0), 185.0, 0.30)
				fx_mgr.spawn_float_text(global_position + Vector2(0, -18), "极影闪身！+18灵力", Color(0.52, 0.98, 1.0), true, 1.05)
		return 0.0

	if attacker != null and is_instance_valid(attacker):
		if is_player:
			GameState.note_player_hurt(attacker)
			if attacker.get("provoked_player") != null:
				attacker.set("provoked_player", true)
		elif attacker.get("is_player") == true:
			GameState.note_player_hit(self)
			if GameState.concealing():
				# 藏锋：被瞒过的修士吃满一记 ×1.5 伤害、×2 破防，随即真境暴露
				var fooled := not GameState.sees_through(realm_idx)
				if fooled:
					raw_dmg *= 1.5
					poise_dmg *= 2.0
				attacker.call("reveal_conceal", self, fooled)
	var dmg := raw_dmg
	if broken_stun_timer > 0.0:
		dmg *= GameData.PLAYER_BROKEN_DMG_TAKEN if is_player else 1.40
	dmg = maxf(1.0, round(dmg))

	# 护盾吸收（金刚罩 / 赤炎护心罡反炸 / 玄冥冰甲碎裂冰封近敌！）
	if shield_hp > 0.0:
		var was_kind := shield_kind
		if was_kind == "flame" and fx_mgr != null and (not is_player or GameState.skill_level("sk_chiyan_gang") >= 2):
			# 赤炎护心罡受击爆出火浪反烧！
			fx_mgr.spawn_ring(global_position + Vector2(0, -20), 112.0, Color(1.0, 0.44, 0.20), 0.24, 3.2)
			for foe in _get_enemies_in_radius(global_position, 112.0):
				var push: Vector2 = ((foe as Node2D).global_position - global_position).normalized()
				fx_mgr.apply_hit_with_affixes(self, foe, _current_atk() * 0.72, push * 230.0, Color(1.0, 0.46, 0.22), [], 14.0)
				if foe.has_method("apply_burn"):
					foe.call("apply_burn", 3.0, _current_atk() * 0.35, self)
		var absorbed := minf(shield_hp, dmg)
		shield_hp -= absorbed
		dmg -= absorbed
		if shield_hp <= 0.0:
			shield_kind = ""
			shield_timer = 0.0
			if was_kind == "ice" and fx_mgr != null:
				AssetDB.play_sfx("ice_shatter", 0.05)
				fx_mgr.spawn_ring(global_position + Vector2(0, -22), 108.0, Color(0.55, 0.94, 1.0), 0.30, 3.5)
				fx_mgr.spawn_float_text(global_position, "冰甲碎裂·冰封！", Color(0.58, 0.96, 1.0), true)
				for foe in _get_enemies_in_radius(global_position, 108.0):
					if foe.has_method("add_frost_stack"):
						foe.call("add_frost_stack", 3, self)
		if dmg <= 0.5:
			if fx_mgr != null:
				fx_mgr.spawn_float_text(global_position, "抵御 -%d" % int(absorbed), Color(0.98, 0.88, 0.48))
			AssetDB.play_sfx("shield_up", 0.14)
			return absorbed

	hp = maxf(0.0, hp - dmg)
	if shield_kind != "flame":
		knockback_vel = knock_vec
		hitstun_timer = 0.11
	hurt_flash_timer = 0.09
	squash_scale = Vector2(1.14, 0.88)
	AssetDB.play_sfx("heavy_hit" if is_crit else "hit", 0.08)

	# 玩家护体韧性：被重击/围殴削空即破防跪地（赤炎护心罡霸体期间免疫）
	if is_player and poise_dmg > 0.0 and broken_stun_timer <= 0.0 and shield_kind != "flame":
		poise = maxf(0.0, poise - poise_dmg * GameData.PLAYER_POISE_TAKEN)
		poise_regen_delay = GameData.PLAYER_POISE_REGEN_DELAY
		if poise <= 0.0:
			broken_stun_timer = GameData.PLAYER_BROKEN_STUN
			attack_timer = 0.0
			attack_is_heavy = false
			_charge_time = 0.0
			AssetDB.play_sfx("guard_break", 0.04)
			if fx_mgr != null:
				fx_mgr.trigger_hitstop(0.07)
				fx_mgr.add_shake(9.0)
				fx_mgr.spawn_ring(global_position + Vector2(0, -24), 80.0, Color(0.96, 0.36, 0.30), 0.30, 4.0)
				fx_mgr.spawn_float_text(global_position + Vector2(0, -26), "护体灵罡破碎！", Color(0.98, 0.40, 0.34), true, 1.1)

	# 削减护体灵罡
	if not is_player and poise_dmg > 0.0 and broken_stun_timer <= 0.0:
		var mult := 1.45 if _ai_windup_timer > 0.0 else 1.0
		poise = maxf(0.0, poise - poise_dmg * mult)
		poise_regen_delay = 3.2
		if poise <= 0.0:
			broken_stun_timer = 1.65
			_ai_windup_timer = 0.0
			attack_timer = 0.0
			AssetDB.play_sfx("guard_break", 0.04)
			if fx_mgr != null:
				fx_mgr.trigger_hitstop(0.068)
				fx_mgr.add_shake(8.5)
				fx_mgr.spawn_ring(global_position + Vector2(0, -24), 84.0, Color(1.0, 0.82, 0.34), 0.32, 4.0)
				fx_mgr.spawn_float_text(global_position + Vector2(0, -26), "破防！重击触发破罡绝杀", Color(1.0, 0.84, 0.35), true, 1.15)

	if is_player:
		is_stealthed = false
		forced_stealth_timer = 0.0
		stealth_break_cd = 2.0
		if channel_extract_timer > 0.0:
			channel_extract_timer = 0.0
			GameState.toast_requested.emit("受击打断了神行遁符引导！", Color(0.96, 0.42, 0.35))
		GameState.hp = hp
		GameState.stats_changed.emit()
		if fx_mgr != null:
			fx_mgr.add_shake(4.8)

	if fx_mgr != null:
		var col := Color(1.0, 0.86, 0.32) if is_crit else (Color(0.96, 0.38, 0.35) if is_player else Color(0.96, 0.94, 0.90))
		fx_mgr.spawn_float_text(global_position, ("%s%d" % ["暴击 " if is_crit else "-", int(dmg)]), col, is_crit)

	if not is_player and is_instance_valid(attacker) and attacker != self:
		_ai_target = attacker
		if dash_cd <= 0.0 and broken_stun_timer <= 0.0 and randf() < 0.28:
			var side := (global_position - attacker.global_position).normalized().rotated(PI * 0.5 * (1.0 if randf() < 0.5 else -1.0))
			start_dash(side)

	# 擂台点到为止：气血跌破一成五即判负，不会身死
	if GameState.current_location == "duel" and hp <= max_hp * GameData.OUTER_TOURNEY_YIELD:
		hp = maxf(hp, 1.0)
		if is_player:
			GameState.hp = hp
			GameState.stats_changed.emit()
		if world_ref != null and world_ref.has_method("duel_yield"):
			world_ref.call("duel_yield", self)
		return dmg
	if hp <= 0.0:
		_die(attacker)
	return dmg


func _die(killer: Node2D) -> void:
	is_dead = true
	if fx_mgr != null:
		fx_mgr.spawn_sparks(global_position + Vector2(0, -24), 24, Color(0.92, 0.28, 0.24), 205.0, 0.40)
	var killer_label := "黑风林妖物"
	if is_instance_valid(killer):
		if killer.get("actor_name") != null:
			killer_label = "%s（%s）" % [killer.get("actor_name"), killer.get("faction_title") if killer.get("faction_title") != null else "修士"]
		elif killer.get("monster_name") != null:
			killer_label = String(killer.get("monster_name"))

	if is_player:
		GameState.trigger_permadeath("于黑风林力战不敌，道消身陨", killer_label)
	else:
		if is_instance_valid(killer) and bool(killer.get("is_player")):
			GameState.kills_cultivator += 1
			GameState.add_xp(GameData.ai_kill_xp(realm_idx))
			GameState.on_cultivator_killed(actor_name, provoked_player or ai_aggro_all)
		if world_ref != null and world_ref.has_method("spawn_cultivator_corpse"):
			world_ref.call("spawn_cultivator_corpse", self, killer_label)
		queue_free()


# ---------------- 各门派真实法脉 AI 散修 ----------------

func _process_ai_control(delta: float) -> Vector2:
	for k in ai_cd_timers.keys():
		ai_cd_timers[k] = maxf(0.0, float(ai_cd_timers[k]) - delta)

	if _ai_windup_timer > 0.0:
		_ai_windup_timer -= delta
		if _ai_windup_timer <= 0.0:
			if _ai_pending_action == "skill" and not _ai_pending_skill.is_empty():
				var tpos := _ai_target.global_position + Vector2(0, -20) if is_instance_valid(_ai_target) else _ai_pending_pos
				cast_school_skill(_ai_pending_skill, 1, tpos)
			elif _ai_pending_action == "melee":
				start_melee_combo()
			_ai_pending_action = ""
		return Vector2.ZERO

	# 残血嗑药（服后 4 秒内不再服：否则一口回不过 38% 线时会在连续几帧里把整袋丹药吞光）
	if hp < max_hp * 0.38 and float(ai_cd_timers.get("pill", 0.0)) <= 0.0:
		for i in range(ai_bag.size()):
			if ai_bag[i].get("id") == "pill_huiyuan":
				ai_cd_timers["pill"] = 4.0
				heal_hp(48.0, true)
				if fx_mgr != null:
					fx_mgr.spawn_bark(global_position, "先服回元丹！", Color(0.55, 0.94, 0.65))
				ai_bag[i]["count"] = int(ai_bag[i].get("count", 1)) - 1
				if int(ai_bag[i]["count"]) <= 0:
					ai_bag.remove_at(i)
				break

	_ai_think_t -= delta
	if _ai_think_t <= 0.0:
		_ai_think_t = randf_range(0.28, 0.50)
		_ai_pick_target()

	if is_instance_valid(_ai_target) and not bool(_ai_target.get("is_dead")):
		if _ai_target.get("is_stealthed") == true and global_position.distance_to(_ai_target.global_position) > 60.0:
			_ai_target = null
			return Vector2.ZERO
		if not _ai_barked_engage and fx_mgr != null and global_position.distance_to(_ai_target.global_position) < 230.0:
			_ai_barked_engage = true
			if randf() < 0.65:
				fx_mgr.spawn_bark(global_position, AI_BARKS_ENGAGE[randi() % AI_BARKS_ENGAGE.size()])

		var to_t := _ai_target.global_position - global_position
		var dist := to_t.length()
		aim_dir = to_t.normalized() if dist > 1.0 else Vector2.DOWN
		move_facing_dir = aim_dir
		_update_facing_from_vec(aim_dir)

		if not trump_used and trump_id != "" and hp < max_hp * 0.40:
			_use_trump()
		if Time.get_ticks_msec() < _trump_flee_until:
			return -aim_dir
		if hp < max_hp * 0.22 and not ai_aggro_all:
			if not _ai_barked_flee and fx_mgr != null:
				_ai_barked_flee = true
				fx_mgr.spawn_bark(global_position, AI_BARKS_FLEE[randi() % AI_BARKS_FLEE.size()], Color(0.88, 0.78, 0.55))
			return -aim_dir

		# 施放本门法脉真术法（清晰杀气预警留足反应时间！）
		for sk_id in ai_skill_ids:
			var sk: Dictionary = GameData.SKILLS.get(sk_id, {})
			if sk.is_empty():
				continue
			if float(ai_cd_timers.get(sk_id, 0.0)) <= 0.0 and mp >= int(sk.get("mp", 14)):
				var rg := float(sk.get("range", 260.0))
				if rg <= 1.0 or dist <= rg:
					mp -= int(sk.get("mp", 14))
					ai_cd_timers[sk_id] = float(sk.get("cd", 3.5)) * 1.45
					_ai_windup_timer = 0.42
					_ai_pending_action = "skill"
					_ai_pending_skill = sk_id
					_ai_pending_pos = _ai_target.global_position + Vector2(0, -20)
					return Vector2.ZERO

		var melee_rg := 195.0 if _get_wtype() == "flying" else 68.0
		if dist <= melee_rg and attack_timer <= 0.0:
			_ai_windup_timer = 0.28
			_ai_pending_action = "melee"
			return Vector2.ZERO
		elif dist > melee_rg - 12.0:
			return aim_dir
		return Vector2.ZERO

	if _ai_has_goal:
		var to_g := _ai_loot_goal - global_position
		if to_g.length() < 32.0:
			_ai_has_goal = false
		else:
			var d := to_g.normalized()
			move_facing_dir = d
			_update_facing_from_vec(d)
			return d

	if _ai_wander_dir.length_squared() > 0.01:
		move_facing_dir = _ai_wander_dir
		_update_facing_from_vec(_ai_wander_dir)
	return _ai_wander_dir


func _ai_pick_target() -> void:
	if world_ref == null or not world_ref.has_method("get_combatants"):
		return
	# 过路高人：只追打伤过自己的人，否则闲庭信步
	if ai_passive:
		if is_instance_valid(_ai_target) and not bool(_ai_target.get("is_dead")) and global_position.distance_to(_ai_target.global_position) < 520.0:
			return
		_ai_target = null
		_ai_wander_dir = Vector2.from_angle(randf() * TAU) if randf() < 0.5 else Vector2.ZERO
		return
	var best: Node2D = null
	var best_d := 340.0
	for c in world_ref.call("get_combatants"):
		if not is_instance_valid(c) or c == self or bool(c.get("is_dead")):
			continue
		var d := global_position.distance_to((c as Node2D).global_position)
		if c.get("is_stealthed") == true and d > 54.0:
			continue
		if d > best_d:
			continue
		var is_mon := c.get("monster_id") != null
		var other_low := float(c.get("hp")) < float(c.get("max_hp")) * 0.55
		var lure := 0.0
		if c.get("is_player") == true:
			# 敛息示弱：看着越弱，贪心的修士越想劫你；不敛息而真境远高于对方，弱者绕着走
			lure = 45.0 * float(GameState.realm_idx - GameState.perceived_realm(realm_idx))
			if not GameState.concealing() and GameState.realm_idx >= realm_idx + 3 and not ai_aggro_all and not other_low:
				continue
		if is_mon or ai_aggro_all or other_low or d < 155.0 * ai_greed + lure:
			best = c
			best_d = d
	_ai_target = best
	if best == null:
		if randf() < 0.45 and world_ref.has_method("random_point_of_interest"):
			_ai_loot_goal = world_ref.call("random_point_of_interest")
			_ai_has_goal = true
		elif randf() < 0.5:
			_ai_wander_dir = Vector2.from_angle(randf() * TAU)
		else:
			_ai_wander_dir = Vector2.ZERO


# ---------------- 角色绘制（统一新画风 + 护盾 + 四系印记 + 冰雕 + 伴身飞剑） ----------------

func _update_facing_from_vec(v: Vector2) -> void:
	if absf(v.x) > absf(v.y) * 0.85:
		facing = "side"
		flip_side = v.x < 0.0
	elif v.y < 0.0:
		facing = "up"
		flip_side = false
	else:
		facing = "down"
		flip_side = false


func _update_attack_facing_from_vec(v: Vector2) -> void:
	if absf(v.x) >= absf(v.y) * 0.65:
		facing = "side"
		flip_side = v.x < 0.0
	elif v.y < 0.0:
		facing = "up"
		flip_side = false
	else:
		facing = "down"
		flip_side = false


func _current_anim_frame() -> Dictionary:
	var act := "walk"
	var dir := facing
	var fr := 0

	if broken_stun_timer > 0.0:
		act = "hurt"
		dir = "down" if facing == "down" else "side"
		fr = 3 if broken_stun_timer < 0.22 else 2
	elif dash_timer > 0.0:
		act = "dash"
		var u_d := clampf(1.0 - dash_timer / maxf(0.01, dash_duration), 0.0, 0.999)
		fr = clampi(int(u_d * 4.0), 0, 3)
	elif attack_timer > 0.0:
		act = attack_anim_act
		var u := clampf(attack_timer / maxf(0.01, attack_duration), 0.0, 1.0)
		fr = 0 if u < 0.14 else (1 if u < 0.32 else (2 if u < 0.62 else 3))
		if attack_anim_reverse and act == "slash":
			var rev_map := [2, 1, 0, 3]
			fr = rev_map[fr]
	elif cast_anim_timer > 0.0:
		act = "cast"
		var u_c := clampf(1.0 - cast_anim_timer / maxf(0.01, cast_anim_duration), 0.0, 0.999)
		fr = clampi(int(u_c * 4.0), 0, 3)
	elif hitstun_timer > 0.0:
		act = "hurt"
		dir = "down" if facing == "down" else "side"
		fr = 0 if hitstun_timer > 0.05 else 1
	elif _charge_time >= 0.14 or _ai_windup_timer > 0.0:
		var wt := _get_wtype()
		if wt == "flying":
			act = "cast"
			fr = 1
		elif wt == "blade":
			act = "chop"
			fr = 1
		else:
			act = "thrust"
			fr = 0
	elif walk_clock > 0.0 and not (is_player and GameState.yujian_on):
		act = "walk"
		var info_w := AssetDB.char_sheet_info("walk", dir, _sheet_outfit())
		fr = int(walk_clock * 7.5) % maxi(1, int(info_w["n"]))
	else:
		act = "idle"
		fr = int(idle_clock * 2.2) % 4

	var info := AssetDB.char_sheet_info(act, dir, _sheet_outfit())
	fr = clampi(fr, 0, maxi(0, int(info["n"]) - 1))
	return {
		"act": info["act"], "dir": info["dir"], "fr": fr,
		"cw": int(info["cw"]), "ch": int(info["ch"]), "tex": info["tex"],
	}


# 玩家入宗后换外门弟子服（-waimen 整套 23 条动作）；其余角色按自身 outfit_suffix
func _sheet_outfit() -> String:
	if is_player and GameState.sect_joined:
		return "-waimen"
	return outfit_suffix


func _emit_current_afterimage(col: Color) -> void:
	_emit_afterimage_at(global_position, col)


func _emit_afterimage_at(pos: Vector2, col: Color) -> void:
	if fx_mgr == null:
		return
	var af := _current_anim_frame()
	var tex: Texture2D = af["tex"]
	var cw := int(af["cw"])
	var ch := int(af["ch"])
	var reg := Rect2(int(af["fr"]) * cw, 0, cw, ch)
	fx_mgr.spawn_afterimage(tex, reg, pos, String(af["dir"]) == "side" and flip_side, col)


func _draw() -> void:
	var _pp := Time.get_ticks_usec()
	_draw_impl()
	PerfProbe.add("修士绘制", _pp)


func _draw_impl() -> void:
	# 1. 脚底像素影
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 16.0, Color(0.03, 0.04, 0.06, 0.22 if is_stealthed else 0.40))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 1a. 筑基以上修士脚下暗金灵压（缓慢脉动，远远就能看出来不好惹）
	if not is_player and GameData.realm_major(realm_idx) >= 1:
		var pz := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.0035)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 34.0, Color(0.10, 0.06, 0.02, 0.22 * pz))
		draw_arc(Vector2.ZERO, 30.0 + 4.0 * pz, 0.0, TAU, 32, Color(0.86, 0.68, 0.30, 0.55 * pz), 1.6)
		draw_arc(Vector2.ZERO, 40.0 + 6.0 * pz, 0.0, TAU, 32, Color(0.86, 0.68, 0.30, 0.22 * pz), 1.2)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 1b. 玩家脚底战术光环（潜行 / 极影破招 / 脚底蓄力环）
	if is_player:
		if is_stealthed:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
			draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 24, Color(0.45, 0.92, 0.72, 0.58), 1.8)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if counter_ready_timer > 0.0:
			var p := 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.015)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
			draw_arc(Vector2.ZERO, 28.0, 0.0, TAU, 28, Color(0.48, 0.96, 1.0, 0.85 * p), 2.4)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if _charge_time >= 0.14:
			var ratio := charge_ratio()
			var col := Color(1.0, 0.88, 0.36, 0.95) if ratio >= 1.0 else Color(0.86, 0.76, 0.50, 0.78)
			draw_set_transform(Vector2(0, 1.0), 0.0, Vector2(1.0, 0.44))
			draw_circle(Vector2.ZERO, 30.0 * ratio, Color(col.r, col.g, col.b, 0.14 if ratio < 1.0 else 0.24))
			draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 32, Color(0.10, 0.12, 0.14, 0.55), 3.0)
			draw_arc(Vector2.ZERO, 30.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 32, col, 3.2 if ratio >= 1.0 else 2.4)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2. 伴身飞剑 / 后方兵器
	var af := _current_anim_frame()
	var is_flying_wp := _get_wtype() == "flying"
	var has_melee_anchor := AssetDB.HAND_ANCHORS.has(af["act"])
	if is_flying_wp:
		_draw_hovering_flying_swords(true)
	elif has_melee_anchor:
		_draw_held_weapon(af, true)

	# 3. 角色统一高清像素帧
	var tex: Texture2D = af["tex"]
	if tex != null:
		var cw := int(af["cw"])
		var ch := int(af["ch"])
		var reg := Rect2(int(af["fr"]) * cw, 0, cw, ch)
		var bob := -absf(sin(walk_clock * 7.5 * PI * 0.5)) * 1.2 if (walk_clock > 0.0 and af["act"] == "walk") else 0.0
		if is_player and GameState.yujian_on:
			# 御剑：人立于剑上离地而起，剑身横陈脚下、微微起伏
			bob = -18.0 + sin(Time.get_ticks_msec() * 0.004) * 2.5
			var stex := AssetDB.icon_tex("w-liuguang.png")
			if stex != null:
				var face_left := String(af["dir"]) == "side" and flip_side
				draw_set_transform(Vector2(0, bob - 2.0), 0.0, Vector2(1.0, 0.45))
				draw_circle(Vector2.ZERO, 26.0, Color(0.55, 0.95, 1.0, 0.22))
				# 图标剑尖朝右上：朝右转 +45°，朝左镜像后转 -45°，剑身都横平
				draw_set_transform(Vector2(0, bob - 2.0), deg_to_rad(-45.0 if face_left else 45.0), Vector2(-1.1 if face_left else 1.1, 1.1))
				draw_texture(stex, -stex.get_size() * 0.5, Color(1.25, 1.3, 1.4))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var do_flip: bool = (String(af["dir"]) == "side" and flip_side)
		var sx := (-1.0 if do_flip else 1.0) * squash_scale.x
		var sy := squash_scale.y
		var jitter_x := (sin(Time.get_ticks_msec() * 0.055) * 1.2) if (is_player and _charge_time >= _charge_threshold()) else 0.0
		var mod := Color.WHITE
		if hurt_flash_timer > 0.0:
			mod = Color(2.8, 2.8, 2.8, 1.0)
		elif frozen_timer > 0.0:
			mod = Color(0.55, 0.90, 1.15, 1.0)
		elif broken_stun_timer > 0.0:
			mod = Color(1.20, 1.05, 0.70, 1.0)
		elif chill_timer > 0.0:
			mod = Color(0.68, 0.88, 1.0, 1.0)
		elif is_player and GameState.berserk_timer > 0.0:
			mod = Color(1.25, 0.76, 0.72, 1.0)
		if is_stealthed:
			mod.a = 0.42
		elif iframe_timer > 0.0 and int(Time.get_ticks_msec() / 42) % 2 == 0:
			mod.a = 0.52
		draw_set_transform(Vector2(round(jitter_x), round(bob)), 0.0, Vector2(sx, sy))
		draw_texture_rect_region(tex, Rect2(-cw * 0.5, -ch + 2.0, cw, ch), reg, mod)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4. 前方兵器 / 伴身飞剑
	if is_flying_wp:
		_draw_hovering_flying_swords(false)
	elif has_melee_anchor:
		_draw_held_weapon(af, false)

	# 5. 护盾光罩（金刚护体符 / 赤炎护心罡 / 玄冥冰甲）
	if shield_hp > 0.0:
		var t_s := Time.get_ticks_msec() * 0.004
		var sc_c := Color(1.0, 0.86, 0.36) if shield_kind == "vajra" else (Color(1.0, 0.44, 0.20) if shield_kind == "flame" else Color(0.52, 0.92, 1.0))
		draw_circle(Vector2(0, -38), 34.0, Color(sc_c.r, sc_c.g, sc_c.b, 0.12))
		draw_arc(Vector2(0, -38), 34.0, t_s, t_s + TAU, 6 if shield_kind != "flame" else 28, Color(sc_c.r, sc_c.g, sc_c.b, 0.82), 2.2)

	# 5b. 冰封结晶冰雕壳！
	if frozen_timer > 0.0:
		var ice_poly := PackedVector2Array([Vector2(-24, 4), Vector2(-28, -42), Vector2(-12, -82), Vector2(14, -84), Vector2(28, -40), Vector2(22, 4)])
		draw_colored_polygon(ice_poly, Color(0.42, 0.86, 1.0, 0.42))
		draw_polyline(ice_poly, Color(0.88, 0.98, 1.0, 0.92), 2.0)
		draw_line(Vector2(-16, -58), Vector2(4, -74), Color(1.0, 1.0, 1.0, 0.78), 2.5)

	# 5c. 四系印记头顶微标（悬浮剑印 / 引雷印 / 寒霜点）
	_draw_status_marks()

	# 6. 破防金星 / AI 出招预警
	if broken_stun_timer > 0.0:
		var ts := Time.get_ticks_msec() * 0.008
		for si in range(3):
			var a := ts + si * (TAU / 3.0)
			draw_rect(Rect2(cos(a) * 14.0 - 2.0, -90.0 + sin(a) * 5.0 - 2.0, 4.0, 4.0), Color(1.0, 0.88, 0.35))
	elif not is_player and _ai_windup_timer > 0.0 and AssetDB.font_sans != null:
		draw_string_outline(AssetDB.font_sans, Vector2(-12, -110), "！", HORIZONTAL_ALIGNMENT_CENTER, 24, 20, 3, Color(0.15, 0.02, 0.02, 0.95))
		draw_string(AssetDB.font_sans, Vector2(-12, -110), "！", HORIZONTAL_ALIGNMENT_CENTER, 24, 20, Color(1.0, 0.35, 0.25))

	# 6b. 玩家护体韧性条（受损时才显示于脚下；破防时变灰闪烁）
	if is_player and (poise < max_poise - 0.5 or broken_stun_timer > 0.0):
		var pw := 40.0
		var pr := clampf(poise / maxf(1.0, max_poise), 0.0, 1.0)
		draw_rect(Rect2(-pw * 0.5 - 1, 7, pw + 2, 5), Color(0.05, 0.06, 0.08, 0.80))
		var pcol := Color(0.98, 0.80, 0.34) if pr > 0.35 else Color(0.98, 0.44, 0.30)
		if broken_stun_timer > 0.0:
			pcol = Color(0.55, 0.55, 0.55, 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.03))
		draw_rect(Rect2(-pw * 0.5, 8, pw * pr, 3), pcol)

	# 7. 神行遁符引导条
	if is_player and channel_extract_timer > 0.0:
		var u := 1.0 - (channel_extract_timer / 1.2)
		draw_rect(Rect2(-26, -100, 52, 6), Color(0.06, 0.08, 0.10, 0.85))
		draw_rect(Rect2(-25, -99, 50.0 * clampf(u, 0.0, 1.0), 4), Color(0.42, 0.94, 0.78))

	# 8. AI 门派名牌 + 缓降白条血槽 + 韧性条
	if not is_player:
		var bw := 54.0
		var by := -98.0
		draw_rect(Rect2(-bw * 0.5 - 1, by - 1, bw + 2, 10), Color(0.05, 0.06, 0.08, 0.88))
		draw_rect(Rect2(-bw * 0.5, by, bw * clampf(hp_trail / max_hp, 0.0, 1.0), 5), Color(0.95, 0.92, 0.86, 0.85))
		var hp_col := Color(0.88, 0.28, 0.26) if ai_aggro_all else Color(0.86, 0.68, 0.32)
		draw_rect(Rect2(-bw * 0.5, by, bw * clampf(hp / max_hp, 0.0, 1.0), 5), hp_col)
		var p_col := Color(0.96, 0.80, 0.34) if broken_stun_timer <= 0.0 else Color(0.45, 0.45, 0.45)
		draw_rect(Rect2(-bw * 0.5, by + 6, bw * clampf(poise / max_poise, 0.0, 1.0), 2), p_col)
		var fnt := AssetDB.font_sans
		if fnt != null:
			# 神识探不透的高人，连名号也看不清
			var tag := "%s · %s" % [faction_title, "？？？" if GameData.realm_major(realm_idx) > GameData.realm_major(GameState.realm_idx) else actor_name]
			draw_string_outline(fnt, Vector2(-95, by - 5), tag, HORIZONTAL_ALIGNMENT_CENTER, 190, 12, 3, Color(0.04, 0.05, 0.07, 0.92))
			draw_string(fnt, Vector2(-95, by - 5), tag, HORIZONTAL_ALIGNMENT_CENTER, 190, 12, Color(0.95, 0.84, 0.62) if not ai_aggro_all else Color(1.0, 0.55, 0.52))
			# 神识探查：境界按威胁上色（高一个大境界则显示「？？？」）
			var r_lbl := GameData.realm_label_for_player(realm_idx)
			var r_col := GameData.realm_threat_color(realm_idx)
			draw_string_outline(fnt, Vector2(-95, by - 20), r_lbl, HORIZONTAL_ALIGNMENT_CENTER, 190, 12, 3, Color(0.04, 0.05, 0.07, 0.92))
			draw_string(fnt, Vector2(-95, by - 20), r_lbl, HORIZONTAL_ALIGNMENT_CENTER, 190, 12, r_col)


func _draw_status_marks() -> void:
	# 悬浮青光「剑印」（最多5枚并列浮于头顶两侧）
	if sword_marks > 0:
		for i in range(sword_marks):
			var ox := (float(i) - float(sword_marks - 1) * 0.5) * 9.0
			var oy := -88.0 + sin(Time.get_ticks_msec() * 0.008 + i) * 2.0
			var pts := PackedVector2Array([Vector2(ox, oy - 6), Vector2(ox + 3, oy), Vector2(ox, oy + 5), Vector2(ox - 3, oy)])
			draw_colored_polygon(pts, Color(0.56, 0.98, 0.96, 0.95))
	# 「引雷印」紫电闪烁圈
	if thunder_mark_timer > 0.0:
		var p := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.02)
		draw_arc(Vector2(0, -42), 24.0, 0.0, TAU, 16, Color(0.80, 0.58, 1.0, 0.78 * p), 1.8)
	# 「寒霜」未满层冰点提示
	if frost_stacks > 0 and frozen_timer <= 0.0:
		for fi in range(frost_stacks):
			draw_rect(Rect2(-10.0 + fi * 8.0, -82.0, 5.0, 5.0), Color(0.56, 0.94, 1.0, 0.95))


func _draw_hovering_flying_swords(draw_behind: bool) -> void:
	if attack_timer > 0.0 and attack_hit_fired:
		return
	var wp_dict := GameState.equipped_weapon if is_player else ai_weapon
	var icon_name := String(wp_dict.get("icon", "w-liuguang.png"))
	var wp_tex := AssetDB.icon_tex(icon_name)
	if wp_tex == null:
		return
	var tint := GameState.weapon_tint() if is_player else Color(0.62, 0.88, 1.0)
	var t_sec := Time.get_ticks_msec() * 0.004
	var charging_now := is_player and _charge_time >= 0.14
	var behind_flag := (aim_dir.y < -0.35) if attack_timer > 0.0 else (facing != "up")
	if behind_flag != draw_behind:
		return
	var sz := wp_tex.get_size()
	var k := 44.0 / maxf(sz.x, sz.y)
	var dsz := sz * k
	if charging_now:
		var ratio := charge_ratio()
		var spread := lerpf(22.0, 34.0, ratio)
		for i in range(3):
			var idx_off := float(i - 1)
			var hover_p := Vector2(idx_off * spread, -58.0 - (1.0 - absf(idx_off)) * 12.0 + sin(t_sec * 2.2 + i) * 3.0)
			var rot := aim_dir.angle() + PI * 0.25 if ratio >= 0.7 else (idx_off * 0.35 - PI * 0.25)
			draw_circle(hover_p, 13.0, Color(tint.r, tint.g, tint.b, 0.32 + 0.25 * ratio))
			draw_set_transform(hover_p, rot, Vector2(1.05, 1.05))
			draw_texture_rect(wp_tex, Rect2(-dsz * 0.5, dsz), false, Color(1.18, 1.24, 1.28, 1.0))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		var side_sign := 1.0 if (facing == "side" and flip_side) else -1.0
		if facing == "down" or facing == "up":
			side_sign = 1.0
		var hover_p := Vector2(side_sign * 24.0, -52.0 + sin(t_sec) * 4.5)
		var rot := -PI * 0.16 + sin(t_sec * 0.8) * 0.08
		if attack_timer > 0.0:
			hover_p = Vector2(0, -34.0) + aim_dir * 20.0
			rot = aim_dir.angle() + PI * 0.25
		draw_circle(hover_p, 13.0, Color(tint.r, tint.g, tint.b, 0.28))
		draw_arc(hover_p, 15.0, t_sec, t_sec + PI * 1.1, 14, Color(tint.r, tint.g, tint.b, 0.55), 1.5)
		draw_set_transform(hover_p, rot, Vector2(1.0, 1.0))
		draw_texture_rect(wp_tex, Rect2(-dsz * 0.5, dsz), false, Color(1.15, 1.20, 1.24, 1.0))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_held_weapon(af: Dictionary, draw_behind: bool) -> void:
	var act_anchors: Dictionary = AssetDB.HAND_ANCHORS.get(af["act"], {})
	var use_dir := String(af["dir"])
	if not act_anchors.has(use_dir):
		return
	var anchors: Array = act_anchors[use_dir]
	var fr_idx := clampi(int(af["fr"]), 0, anchors.size() - 1)
	var cur: Array = anchors[fr_idx]
	var is_behind := int(cur[3]) == 1
	if is_behind != draw_behind:
		return
	var wp_dict := GameState.equipped_weapon if is_player else ai_weapon
	var icon_name := String(wp_dict.get("icon", "i-sword2.png"))
	var wp_tex := AssetDB.icon_tex(icon_name)
	if wp_tex == null:
		return
	var cw := float(af["cw"])
	var ch := float(af["ch"])
	var fx_flip := -1.0 if (use_dir == "side" and flip_side) else 1.0
	var local_pos := Vector2((-cw * 0.5 + float(cur[0])) * fx_flip, -ch + 2.0 + float(cur[1]))
	var base_ang := float(cur[2])
	if String(af["act"]) == "thrust" and (fr_idx == 1 or fr_idx == 2):
		var target_world_a := aim_dir.angle() + PI * 0.5
		if fx_flip < 0.0:
			target_world_a = -target_world_a
		base_ang += clampf(angle_difference(base_ang, target_world_a), -0.68, 0.68)
	var rot := (base_ang - PI * 0.25) * fx_flip
	draw_set_transform(local_pos, rot, Vector2(fx_flip, 1.0))
	var sz := wp_tex.get_size()
	var k := (46.0 if _get_wtype() == "blade" else 40.0) / maxf(sz.x, sz.y)
	var dsz := sz * k
	var wp_mod := Color(1.25, 1.22, 1.08, 1.0) if (is_player and _charge_time >= _charge_threshold()) else Color.WHITE
	draw_texture_rect(wp_tex, Rect2(-dsz.x * 0.18, -dsz.y * 0.82, dsz.x, dsz.y), false, wp_mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _point_to_segment_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)
