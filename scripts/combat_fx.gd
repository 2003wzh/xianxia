# 2D 像素战斗特效管理器 v2：四大法脉专属程序化像素特效（锯齿连锁天雷、天降实质飞剑、破土玄冰锥、熔岩地裂、水墨青莲剑域、方向性刀花、地面焦痕与破罡十字斩）
class_name CombatFX
extends Node2D

const MindArt = preload("res://scripts/mind_art.gd")
var _mind_art: MindArt
const SwordArtFX = preload("res://scripts/sword_art_fx.gd")
var _sword_art := SwordArtFX.new()   # 万剑归宗剑阵 / 飞剑落地墨溅地裂（剑开天门巨剑落地也用）

var world_root: Node2D
var camera_shake := 0.0
var camera_punch := 0.0   # 镜头瞬间推近量（0.05 = 放大 5%），由 WorldStage 应用到 cam.zoom，按真实时间回弹

# 打击感补充：全屏闪白、压暗背景、冲击波扭曲（见 punch_camera / flash_screen / dim_world / spawn_shockwave）
const SHOCKWAVE_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
void fragment() {
	vec2 c = UV - vec2(0.5);
	float d = length(c) * 2.0;
	float prog = COLOR.r;
	float strength = COLOR.g;
	float band = 0.16;
	float ring = smoothstep(prog - band, prog, d) * (1.0 - smoothstep(prog, prog + band * 0.35, d));
	vec2 dir = d > 0.0001 ? c / (d * 0.5) : vec2(0.0);
	vec2 off = dir * ring * strength * 0.022;
	vec3 col = texture(screen_tex, SCREEN_UV - off).rgb;
	col += vec3(0.35, 0.65, 0.62) * ring * strength * 0.35;
	COLOR = vec4(col, ring > 0.002 ? 1.0 : 0.0);
}
"""
var _waves: Array[Dictionary] = []
var _wave_node: Node2D
var _flash_layer: CanvasLayer
var _flash_rect: ColorRect
var _flash_t := 0.0
var _flash_life := 0.0
var _flash_peak := 0.0
var _flash_color := Color.WHITE
var _dim_node: Node2D
var _dim_t := 0.0
var _dim_life := 0.0
var _dim_peak := 0.0
var _hitstop_left := 0.0
var _slowmo_left := 0.0
var _slowmo_scale := 0.25

var _scars: Array[Dictionary] = []        # 地面焦痕/冰痕/熔岩裂痕
var _zones: Array[Dictionary] = []        # 持续地面法阵：sword_domain / fire_zone / frost_zone / poison
var _particles: Array[Dictionary] = []    # 像素火花/余烬/冰晶/尘土
var _afterimages: Array[Dictionary] = []  # 轻功闪身/雷步残影
var _slashes: Array[Dictionary] = []      # 动态渐细剑弧
var _thrusts: Array[Dictionary] = []      # 穿刺剑芒光束
var _crosses: Array[Dictionary] = []      # 破罡绝杀金光十字斩
var _rings: Array[Dictionary] = []        # 冲击波/时空涟漪环
var _bolts: Array[Dictionary] = []        # 紫白锯齿连锁闪电
var _ice_spikes: Array[Dictionary] = []   # 破土玄冰锥
var _sky_swords: Array[Dictionary] = []   # 万剑归宗天降实质像素飞剑
const SKY_SWORD_LINGER := 0.75            # 飞剑落地后插在地上颤鸣、淡出的时长（只影响画面）
const SKY_SWORD_GATHER := 0.26            # 飞剑先在高空列阵蓄势的时长（落地判定随之推后）
const SKY_SWORD_DIVE := 0.07              # 蓄势结束后极速贯下的时长
var _projectiles: Array[Dictionary] = []  # 回旋飞剑/分光剑影/冰棱/火弹
var _strikes: Array[Dictionary] = []      # 霜天绝灭印 / 预警天降轰击
var _float_texts: Array[Dictionary] = []  # 高清锐利飘字

# ================= AI 生图序列帧特效（assets/fx/v-*.png，横排 n 帧，加色混合） =================
# n 帧数 / ay 锚点纵向比例（0.5 居中，≈1 底部落地）/ gray 白色可染色版（染色后再叠一层白芯）/ fps 循环帧率
const VFX_DEFS := {
	"slash": {"n": 6, "gray": true}, "hit": {"n": 6, "gray": true}, "thrust": {"n": 6, "gray": true},
	"dash": {"n": 6, "gray": true}, "execute": {"n": 6}, "fire_burst": {"n": 6, "ay": 0.86},
	"fire_ring": {"n": 6, "fps": 10.0}, "ice_spike": {"n": 6, "ay": 0.86}, "frost_seal": {"n": 6, "ay": 0.62},
	"thunder": {"n": 6, "ay": 0.94}, "heal": {"n": 6, "ay": 0.86}, "poison": {"n": 6, "fps": 8.0},
	"sword_rain": {"n": 6, "ay": 0.92},
	"circle_sword": {"n": 1}, "circle_frost": {"n": 1}, "circle_thunder": {"n": 1}, "circle_fire": {"n": 1},
}
var _vfx: Array[Dictionary] = []
var _vfx_top: Node2D     # 人物之上（加色）
var _vfx_ground: Node2D  # 贴地层：法阵/火海/毒潭画在人物脚下（加色）
var _text_layer: Node2D  # 最上层：飘字 + 书法伤害数字（线性过滤，缩放不锯齿）

# AI 生图书法数字（assets/ui/dmg_*.png，等宽格子横排 0-9）：每个数字实际宽度
const DMG_WHITE := {"tex": "ui/dmg_white.png", "cell": 29, "h": 40, "w": [25, 19, 28, 26, 26, 28, 26, 25, 26, 29]}
const DMG_MCRIT := {"tex": "ui/dmg_mcrit.png", "cell": 33, "h": 48, "w": [29, 19, 33, 25, 31, 33, 27, 30, 27, 29]}
const DMG_CRIT := {"tex": "ui/dmg_crit.png", "cell": 35, "h": 48, "w": [28, 21, 32, 30, 31, 35, 26, 32, 30, 28]}
static var _dmg_re: RegEx

# 伤害类型：magic_kind 为空 = 物理伤害；非空 = 法术伤害及其五行（决定伤害数字颜色）
var magic_kind := ""
const ZONE_KIND := {"sword_domain": "sword", "fire_zone": "fire", "frost_zone": "ice", "poison": "poison"}
const SCHOOL_KIND := {"taibai": "sword", "chiyan": "fire", "xuanming": "ice", "zixiao": "thunder", "rogue": "arcane"}
const MAGIC_COLORS := {
	"sword": Color(0.50, 0.98, 0.92), "fire": Color(1.0, 0.56, 0.22), "ice": Color(0.52, 0.84, 1.0),
	"thunder": Color(0.80, 0.60, 1.0), "poison": Color(0.62, 0.98, 0.36), "arcane": Color(0.62, 0.74, 1.0),
}


func _init(p_world: Node2D = null) -> void:
	world_root = p_world
	z_index = 20
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded


func clear_all() -> void:
	_mind_art = null
	_sword_art.clear()
	_scars.clear()
	_zones.clear()
	_particles.clear()
	_afterimages.clear()
	_slashes.clear()
	_vfx.clear()
	_thrusts.clear()
	_crosses.clear()
	_rings.clear()
	_bolts.clear()
	_ice_spikes.clear()
	_sky_swords.clear()
	_projectiles.clear()
	_strikes.clear()
	_float_texts.clear()
	_hitstop_left = 0.0
	_slowmo_left = 0.0
	camera_shake = 0.0
	camera_punch = 0.0
	_waves.clear()
	_flash_life = 0.0
	_dim_life = 0.0
	if is_instance_valid(_flash_rect):
		_flash_rect.visible = false
	Engine.time_scale = 1.0
	queue_redraw()
	if is_instance_valid(_vfx_top):
		_vfx_top.queue_redraw()
		_vfx_ground.queue_redraw()
		_text_layer.queue_redraw()


# 万剑归宗起手剑诀阵 + 剑气冲天（swords = 本次落下的飞剑数）
func spawn_wanjian_cast(pos: Vector2, swords: int) -> void:
	_ensure_vfx_layers()
	_sword_art.spawn_wanjian_cast(pos, swords)


# 飞剑落地的地裂、墨溅、冲击环；size 放大即为巨剑落地
func spawn_sword_impact(pos: Vector2, size := 1.0) -> void:
	_ensure_vfx_layers()
	_sword_art.spawn_sword_impact(pos, size)


func start_mind_art(caster: Node2D, id: String, level: int, attack: float) -> void:
	_ensure_vfx_layers()
	_mind_art = MindArt.new(caster, id, level, attack)
	_mind_art.begin(self)


func is_inside_sword_domain(pos: Vector2, team: int) -> bool:
	for zn in _zones:
		if zn["kind"] == "sword_domain" and int(zn["team"]) == team:
			if pos.distance_to(zn["pos"]) <= float(zn["radius"]):
				return true
	return false


func _process(delta: float) -> void:
	var _pp := Time.get_ticks_usec()
	_process_impl(delta)
	PerfProbe.add("fx逻辑", _pp)


func _process_impl(delta: float) -> void:
	var real_dt := get_process_delta_time() / maxf(0.05, Engine.time_scale)
	if _hitstop_cool > 0.0:
		_hitstop_cool = maxf(0.0, _hitstop_cool - real_dt)
	if _hitstop_left > 0.0:
		_hitstop_left = maxf(0.0, _hitstop_left - real_dt)
	if _slowmo_left > 0.0:
		_slowmo_left = maxf(0.0, _slowmo_left - real_dt)

	if _hitstop_left > 0.0:
		Engine.time_scale = 0.06
	elif _slowmo_left > 0.0:
		Engine.time_scale = _slowmo_scale
	elif Engine.time_scale != 1.0:
		Engine.time_scale = 1.0

	camera_shake = maxf(0.0, camera_shake - real_dt * 30.0)
	camera_punch = maxf(0.0, camera_punch - real_dt * maxf(0.12, camera_punch * 7.0))
	_update_juice(delta, real_dt)
	if _mind_art != null and not _mind_art.advance(self, delta):
		_mind_art = null
	if not _sword_art.is_empty():
		_sword_art.advance(delta)

	# 0. 地面焦痕衰减
	for i in range(_scars.size() - 1, -1, -1):
		_scars[i]["t"] = float(_scars[i]["t"]) + delta
		if float(_scars[i]["t"]) >= float(_scars[i]["life"]):
			_scars.remove_at(i)

	# 1. 持续地面法阵（青莲剑域 / 熔岩地裂 / 沧澜寒雾 / 碧鳞毒潭）
	for i in range(_zones.size() - 1, -1, -1):
		var zn := _zones[i]
		zn["t"] = float(zn["t"]) + delta
		if float(zn["t"]) >= float(zn["life"]):
			_finish_zone(zn)
			_zones.remove_at(i)
			continue
		zn["tick"] = float(zn["tick"]) - delta
		if float(zn["tick"]) <= 0.0:
			zn["tick"] = float(zn["tick_interval"])
			_tick_zone(zn)

	# 2. 像素粒子
	for i in range(_particles.size() - 1, -1, -1):
		var p := _particles[i]
		p["t"] = float(p["t"]) + delta
		if float(p["t"]) >= float(p["life"]):
			_particles.remove_at(i)
			continue
		p["pos"] = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
		p["vel"] = (p["vel"] as Vector2) * pow(0.08, delta) + Vector2(0.0, float(p.get("grav", 0.0)) * delta)

	# 3. 残影 / 剑弧 / 光束 / 十字斩 / 涟漪 / 闪电
	_update_vfx(delta)

	for arr in [_afterimages, _thrusts, _crosses, _rings, _bolts]:
		for i in range(arr.size() - 1, -1, -1):
			arr[i]["t"] = float(arr[i]["t"]) + delta
			if float(arr[i]["t"]) >= float(arr[i]["life"]):
				arr.remove_at(i)

	for i in range(_slashes.size() - 1, -1, -1):
		var s := _slashes[i]
		s["t"] = float(s["t"]) + delta
		s["pos"] = (s["pos"] as Vector2) + (s["vel"] as Vector2) * delta
		if float(s["t"]) >= float(s["life"]):
			_slashes.remove_at(i)

	# 4. 破土玄冰锥
	for i in range(_ice_spikes.size() - 1, -1, -1):
		var sp := _ice_spikes[i]
		sp["t"] = float(sp["t"]) + delta
		var dly := float(sp["delay"])
		if not bool(sp["fired"]) and float(sp["t"]) >= dly:
			sp["fired"] = true
			_detonate_ice_spike(sp)
		if float(sp["t"]) >= dly + 0.42:
			_ice_spikes.remove_at(i)

	# 5. 万剑归宗 · 天降实质像素飞剑
	for i in range(_sky_swords.size() - 1, -1, -1):
		var ss := _sky_swords[i]
		ss["t"] = float(ss["t"]) + delta
		var fall_t := float(ss["fall_t"])
		if not bool(ss["landed"]) and float(ss["t"]) >= fall_t:
			ss["landed"] = true
			_land_sky_sword(ss)
		if float(ss["t"]) >= fall_t + SKY_SWORD_LINGER:
			_sky_swords.remove_at(i)

	# 6. 投射物（回旋飞剑 / 分光剑影 / 追踪冰棱 / 妖兽毒弹）
	for i in range(_projectiles.size() - 1, -1, -1):
		var pr := _projectiles[i]
		pr["t"] = float(pr["t"]) + delta
		var t_cur := float(pr["t"])
		var life_max := float(pr["life"])
		if t_cur >= life_max:
			if bool(pr.get("spawn_poison_end", false)):
				var p_owner: Node2D = pr["owner"] if is_instance_valid(pr["owner"]) else null
				spawn_zone("poison", pr["pos"], p_owner, int(pr["team"]), float(pr["dmg"]) * 0.45, 44.0, 3.6, 0.55)
			_projectiles.remove_at(i)
			continue

		var cur_pos: Vector2 = pr["pos"]
		var trail: Array = pr["trail"]
		trail.append(cur_pos)
		var max_trail := int(pr.get("max_trail", 10))
		if trail.size() > max_trail:
			trail.pop_front()

		# 延迟悬停锁敌起飞（分光化影剑质感！）
		var hold_t := float(pr.get("hold_t", 0.0))
		if t_cur < hold_t:
			continue

		# 轻度追踪转向（追踪冰棱 / 分光剑）
		if bool(pr.get("homing", false)):
			var best_t := _find_nearest_enemy(cur_pos, int(pr["team"]), 260.0)
			if best_t != null:
				var desired := ((best_t.global_position + Vector2(0, -24)) - cur_pos).normalized()
				var cur_dir := (pr["vel"] as Vector2).normalized()
				var spd_h := float(pr.get("base_speed", 460.0))
				pr["vel"] = cur_dir.slerp(desired, clampf(delta * 5.5, 0.0, 1.0)).normalized() * spd_h

		# 弧线回旋飞剑
		if bool(pr.get("boomerang", false)):
			var half_life := life_max * 0.48
			var spd := float(pr.get("base_speed", 560.0))
			if t_cur < half_life:
				var u_out := t_cur / maxf(0.01, half_life)
				var curve_ang := float(pr.get("curve_sign", 0.0)) * 1.45 * delta
				var vdir := (pr["vel"] as Vector2).normalized().rotated(curve_ang)
				pr["vel"] = vdir * (spd * lerpf(1.12, 0.36, u_out * u_out))
			else:
				if not bool(pr.get("return_started", false)):
					pr["return_started"] = true
					(pr["hit_ids"] as Dictionary).clear()
					pr["dmg"] = float(pr["dmg"]) * 0.65
				var owner_node: Node2D = pr["owner"] if is_instance_valid(pr["owner"]) else null
				if owner_node != null and not bool(owner_node.get("is_dead")):
					var home_pos := owner_node.global_position + Vector2(0.0, -30.0)
					var to_home := home_pos - cur_pos
					if to_home.length() <= 24.0:
						_projectiles.remove_at(i)
						continue
					pr["vel"] = to_home.normalized() * (spd * 1.25)
				else:
					_projectiles.remove_at(i)
					continue

		pr["pos"] = cur_pos + (pr["vel"] as Vector2) * delta
		if randf() < (0.72 if bool(pr.get("glow_aura", false)) else 0.42):
			spawn_sparks(pr["pos"], 1, pr["color"], 42.0, 0.18)
		_check_projectile_hits(pr, i)

	# 7. 天降法印轰击（霜天绝灭印等）
	for i in range(_strikes.size() - 1, -1, -1):
		var st := _strikes[i]
		st["t"] = float(st["t"]) + delta
		var delay := float(st["delay"])
		if not bool(st["fired"]) and float(st["t"]) >= delay:
			st["fired"] = true
			_detonate_strike(st)
		if float(st["t"]) >= delay + 0.38:
			_strikes.remove_at(i)

	# 8. 高清飘字
	for i in range(_float_texts.size() - 1, -1, -1):
		var ft := _float_texts[i]
		ft["t"] = float(ft["t"]) + delta
		ft["pos"] = (ft["pos"] as Vector2) + Vector2(0.0, float(ft.get("vy", -34.0)) * delta)
		if float(ft["t"]) >= float(ft["life"]):
			_float_texts.remove_at(i)

	queue_redraw()


func _ensure_vfx_layers() -> void:
	if _vfx_top != null and is_instance_valid(_vfx_top):
		return
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_vfx_top = Node2D.new()
	_vfx_top.material = mat
	_vfx_top.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_vfx_top.show_behind_parent = true # 飘字等仍压在特效之上
	add_child(_vfx_top)
	_vfx_top.draw.connect(_draw_vfx_layer.bind(false))
	_vfx_ground = Node2D.new()
	_vfx_ground.material = mat
	_vfx_ground.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var gl: Variant = world_root.get("ground_layer") if world_root != null else null
	if gl is Node2D:
		(gl as Node2D).add_child(_vfx_ground)
	else:
		_vfx_ground.z_index = -10
		add_child(_vfx_ground)
	_vfx_ground.draw.connect(_draw_vfx_layer.bind(true))
	_text_layer = Node2D.new()
	_text_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var tmat := CanvasItemMaterial.new()
	tmat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_text_layer.material = tmat
	add_child(_text_layer)
	_text_layer.draw.connect(_draw_text_layer)
	# 压暗层：压在人物之上、特效之下
	_dim_node = Node2D.new()
	_dim_node.z_as_relative = false
	_dim_node.z_index = 19
	_dim_node.visible = false
	add_child(_dim_node)
	_dim_node.draw.connect(_draw_dim)
	# 冲击波扭曲层：读取屏幕画面做径向偏移
	_wave_node = Node2D.new()
	var wmat := ShaderMaterial.new()
	var wsh := Shader.new()
	wsh.code = SHOCKWAVE_SHADER
	wmat.shader = wsh
	_wave_node.material = wmat
	_wave_node.visible = false
	add_child(_wave_node)
	_wave_node.draw.connect(_draw_waves)
	# 全屏闪白：在迷雾之上、界面之下
	_flash_layer = CanvasLayer.new()
	_flash_layer.layer = 6
	add_child(_flash_layer)
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fmat := CanvasItemMaterial.new()
	fmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_flash_rect.material = fmat
	_flash_rect.visible = false
	_flash_layer.add_child(_flash_rect)


# 播放一段序列帧特效。opts: rot / scale(float|Vector2) / color / life / loop / ground / follow(Node2D) / off / vel /
#   delay / spin(弧度每秒) / from,to(只播部分帧) / fade(循环件淡入淡出秒数)
func spawn_vfx(key: String, pos: Vector2, opts := {}) -> void:
	var def: Dictionary = VFX_DEFS.get(key, {})
	var tex := AssetDB.tex("fx/v-%s.png" % key)
	if def.is_empty() or tex == null:
		return
	_ensure_vfx_layers()
	var n := int(def["n"])
	var f_from := int(opts.get("from", 0))
	var f_to := int(opts.get("to", n - 1))
	var sc_v: Variant = opts.get("scale", 1.0)
	var sc: Vector2 = sc_v if sc_v is Vector2 else Vector2(float(sc_v), float(sc_v))
	var loop := bool(opts.get("loop", false))
	_vfx.append({
		"tex": tex, "n": n, "fw": tex.get_width() / n, "fh": tex.get_height(),
		"from": f_from, "cnt": f_to - f_from + 1,
		"pos": pos, "rot": float(opts.get("rot", 0.0)), "spin": float(opts.get("spin", 0.0)), "sc": sc,
		"ay": float(opts.get("ay", def.get("ay", 0.5))), "squash": float(opts.get("squash", 1.0)),
		"color": opts.get("color", Color.WHITE), "gray": bool(def.get("gray", false)),
		"loop": loop, "fps": float(def.get("fps", 10.0)), "fade": float(opts.get("fade", 0.25)),
		"ground": bool(opts.get("ground", false)),
		"follow": opts.get("follow", null), "off": opts.get("off", Vector2.ZERO), "vel": opts.get("vel", Vector2.ZERO),
		"t": -float(opts.get("delay", 0.0)),
		"life": float(opts.get("life", 0.05 * (f_to - f_from + 1) + 0.04)),
	})


func _update_vfx(delta: float) -> void:
	for i in range(_vfx.size() - 1, -1, -1):
		var v := _vfx[i]
		v["t"] = float(v["t"]) + delta
		if float(v["t"]) >= float(v["life"]):
			_vfx.remove_at(i)
			continue
		var fl: Variant = v["follow"]
		if fl != null:
			if is_instance_valid(fl):
				v["pos"] = (fl as Node2D).global_position + (v["off"] as Vector2)
			else:
				v["follow"] = null
		v["pos"] = (v["pos"] as Vector2) + (v["vel"] as Vector2) * delta
		v["rot"] = float(v["rot"]) + float(v["spin"]) * delta
	if _vfx_top != null and is_instance_valid(_vfx_top):
		_vfx_top.queue_redraw()
		_vfx_ground.queue_redraw()
		_text_layer.queue_redraw()


func _draw_vfx_layer(ground: bool) -> void:
	var ci: Node2D = _vfx_ground if ground else _vfx_top
	if _mind_art != null:
		_mind_art.draw_layer(ci, ground)
	_draw_sky_sword_glow(ci, ground)
	_sword_art.draw_glow(ci, ground)
	for v in _vfx:
		if bool(v["ground"]) != ground or float(v["t"]) < 0.0:
			continue
		var t := float(v["t"])
		var life := float(v["life"])
		var cnt := int(v["cnt"])
		var fi := 0
		var al := 1.0
		if bool(v["loop"]):
			fi = int(t * float(v["fps"])) % cnt
			var fd := float(v["fade"])
			al = clampf(minf(t / fd, (life - t) / fd), 0.0, 1.0)
		else:
			fi = clampi(int(t / life * cnt), 0, cnt - 1)
		fi += int(v["from"])
		var fw := float(v["fw"])
		var fh := float(v["fh"])
		var dst := Rect2(-fw * 0.5, -fh * float(v["ay"]), fw, fh)
		var src := Rect2(fi * fw, 0.0, fw, fh)
		var sq := float(v["squash"])
		if sq != 1.0: # 贴地法阵：先自转再整体压扁成透视椭圆
			ci.draw_set_transform_matrix(Transform2D(0.0, Vector2(1.0, sq), 0.0, v["pos"]) * Transform2D(float(v["rot"]), v["sc"], 0.0, Vector2.ZERO))
		else:
			ci.draw_set_transform(v["pos"], float(v["rot"]), v["sc"])
		var col: Color = v["color"]
		col.a *= al
		ci.draw_texture_rect_region(v["tex"], dst, src, col)
		if bool(v["gray"]):
			ci.draw_texture_rect_region(v["tex"], dst, src, Color(1, 1, 1, 0.42 * al))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func add_shake(amount: float) -> void:
	camera_shake = minf(16.0, camera_shake + amount)


# ================= 打击感：镜头推近 / 闪白 / 压暗 / 冲击波扭曲 =================

func punch_camera(amount: float) -> void:
	camera_punch = minf(0.12, maxf(camera_punch, amount))


# 全屏一闪（加色，按真实时间衰减，不受顿帧影响）
func flash_screen(color: Color, peak := 0.6, life := 0.12) -> void:
	_ensure_vfx_layers()
	_flash_color = color
	_flash_peak = peak
	_flash_life = life
	_flash_t = 0.0


# 人物和地面压暗，特效层不受影响（大招蓄势时用）
func dim_world(peak := 0.45, life := 1.0) -> void:
	_ensure_vfx_layers()
	_dim_peak = peak
	_dim_life = life
	_dim_t = 0.0


# 冲击波：一圈向外扩散的屏幕扭曲环（透视压扁）
func spawn_shockwave(pos: Vector2, radius: float, strength := 1.0, life := 0.4) -> void:
	_ensure_vfx_layers()
	if _waves.size() >= 12:
		return
	_waves.append({"pos": pos, "r": radius, "str": strength, "t": 0.0, "life": life})


func _update_juice(delta: float, real_dt: float) -> void:
	for i in range(_waves.size() - 1, -1, -1):
		var w: Dictionary = _waves[i]
		w["t"] = float(w["t"]) + delta
		if float(w["t"]) >= float(w["life"]):
			_waves.remove_at(i)
	if _flash_life > 0.0:
		_flash_t += real_dt
		var a := _flash_peak * clampf(1.0 - _flash_t / _flash_life, 0.0, 1.0)
		if is_instance_valid(_flash_rect):
			_flash_rect.visible = a > 0.002
			_flash_rect.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, a)
		if _flash_t >= _flash_life:
			_flash_life = 0.0
	if _dim_life > 0.0:
		_dim_t += delta
		if _dim_t >= _dim_life:
			_dim_life = 0.0
	if is_instance_valid(_wave_node):
		_wave_node.visible = not _waves.is_empty()
		if _wave_node.visible:
			_wave_node.queue_redraw()
	if is_instance_valid(_dim_node):
		_dim_node.visible = _dim_life > 0.0
		if _dim_node.visible:
			_dim_node.queue_redraw()


func _draw_waves() -> void:
	for w in _waves:
		var u := clampf(float(w["t"]) / float(w["life"]), 0.0, 1.0)
		var prog := 1.0 - (1.0 - u) * (1.0 - u)
		var r := float(w["r"])
		var p: Vector2 = w["pos"]
		var col := Color(prog, float(w["str"]) * (1.0 - u), 0.0, 1.0)
		var pts := PackedVector2Array([p + Vector2(-r, -r * 0.5), p + Vector2(r, -r * 0.5), p + Vector2(r, r * 0.5), p + Vector2(-r, r * 0.5)])
		var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		_wave_node.draw_polygon(pts, PackedColorArray([col, col, col, col]), uvs)


func _draw_dim() -> void:
	var u := clampf(_dim_t / maxf(0.01, _dim_life), 0.0, 1.0)
	var a := _dim_peak * minf(clampf(u / 0.25, 0.0, 1.0), clampf((1.0 - u) / 0.3, 0.0, 1.0))
	var center := global_position
	var cam: Variant = world_root.get("cam") if world_root != null else null
	if cam is Camera2D:
		center = (cam as Camera2D).get_screen_center_position()
	var half := get_viewport_rect().size
	_dim_node.draw_rect(Rect2(center - half, half * 2.0), Color(0.02, 0.03, 0.06, a))


var debug_hitstop_count := 0
var debug_slowmo_count := 0


# 顿帧节流：两次顿帧之间至少留 HITSTOP_GAP 秒的正常流速，避免 AOE/连击持续冻结画面（体感“卡”）
const HITSTOP_GAP := 0.22
var _hitstop_cool := 0.0


func trigger_hitstop(duration := 0.042) -> void:
	if _hitstop_left > 0.0 or _hitstop_cool > 0.0:
		return
	debug_hitstop_count += 1
	_hitstop_left = duration
	_hitstop_cool = duration + HITSTOP_GAP


func trigger_slowmo(duration := 0.28, scale := 0.25) -> void:
	debug_slowmo_count += 1
	_slowmo_left = maxf(_slowmo_left, duration)
	_slowmo_scale = scale


# 粒子上限：大招叠放、多把飞剑拖尾时火花会成百上千地涨，满了就不再新增，避免逐粒更新/绘制拖垮帧率
const MAX_PARTICLES := 900


func spawn_sparks(pos: Vector2, count: int, color: Color, speed := 140.0, life := 0.28, grav := 0.0) -> void:
	count = mini(count, MAX_PARTICLES - _particles.size())
	for _i in range(count):
		var ang := randf() * TAU
		var spd := randf_range(speed * 0.35, speed)
		_particles.append({
			"pos": pos + Vector2(randf_range(-5, 5), randf_range(-5, 5)),
			"vel": Vector2.from_angle(ang) * spd,
			"color": color,
			"size": 4.0 if randf() < 0.45 else 2.0,
			"grav": grav,
			"t": 0.0,
			"life": randf_range(life * 0.65, life * 1.15),
		})


# 方向性切线刀花（顺着击打方向飞溅，打击质感远胜360度乱炸！）
func spawn_dir_sparks(pos: Vector2, dir: Vector2, count: int, color: Color, speed := 220.0, spread_rad := 0.72) -> void:
	var base_a := dir.angle() if dir.length_squared() > 0.01 else 0.0
	count = mini(count, MAX_PARTICLES - _particles.size())
	for _i in range(count):
		var a := base_a + randf_range(-spread_rad, spread_rad)
		var spd := randf_range(speed * 0.45, speed * 1.15)
		_particles.append({
			"pos": pos + Vector2(randf_range(-4, 4), randf_range(-4, 4)),
			"vel": Vector2.from_angle(a) * spd,
			"color": color if randf() < 0.72 else Color(1.0, 0.99, 0.92),
			"size": 4.0 if randf() < 0.50 else 2.0,
			"grav": 110.0,
			"t": 0.0,
			"life": randf_range(0.18, 0.34),
		})


func spawn_ground_scar(pos: Vector2, kind: String, radius := 28.0, life := 3.2) -> void:
	_scars.append({
		"pos": pos,
		"kind": kind, # "thunder", "fire", "ice", "slash"
		"r": radius,
		"ang": randf() * TAU,
		"t": 0.0,
		"life": life,
	})


func spawn_afterimage(tex: Texture2D, region: Rect2, pos: Vector2, flip_h: bool, tint: Color) -> void:
	if tex == null:
		return
	_afterimages.append({
		"tex": tex,
		"region": region,
		"pos": pos,
		"flip_h": flip_h,
		"tint": tint,
		"t": 0.0,
		"life": 0.22,
	})


func spawn_slash_arc(pos: Vector2, dir: Vector2, color: Color, scale_mult := 1.0, flip_swing := false, forward_speed := 85.0, span_deg := 145.0) -> void:
	var d := dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	var sc := 0.68 * scale_mult * (1.25 if span_deg >= 200.0 else 1.0)
	spawn_vfx("slash", pos + d * (30.0 * scale_mult), {
		"rot": d.angle(), "scale": Vector2(sc, -sc if flip_swing else sc), "color": color,
		"vel": d * forward_speed * 0.6, "life": 0.22 if span_deg < 240.0 else 0.28,
	})
	if span_deg >= 240.0: # 回旋斩：反向再补一道
		spawn_vfx("slash", pos - d * (30.0 * scale_mult), {"rot": d.angle() + PI, "scale": Vector2(sc, sc), "color": color, "life": 0.28, "delay": 0.05})


func spawn_thrust_beam(from_pos: Vector2, to_pos: Vector2, color: Color, width := 16.0) -> void:
	var seg := to_pos - from_pos
	var len_px := maxf(24.0, seg.length())
	spawn_vfx("thrust", (from_pos + to_pos) * 0.5, {
		"rot": seg.angle(), "scale": Vector2(len_px * 1.12 / 224.0, clampf(width / 16.0, 0.6, 1.6) * 0.62),
		"color": color, "life": 0.24,
	})


func spawn_execute_cross(pos: Vector2, color := Color(1.0, 0.86, 0.35), size := 56.0) -> void:
	spawn_vfx("execute", pos, {"scale": size * 2.3 / 160.0, "life": 0.36})
	spawn_vfx("hit", pos, {"scale": 0.9, "color": color, "life": 0.3})


func spawn_ring(pos: Vector2, max_radius: float, color: Color, life := 0.34, line_w := 3.5) -> void:
	_rings.append({"pos": pos, "max_r": max_radius, "color": color, "life": life, "w": line_w, "t": 0.0})


# 锯齿像素闪电（用于缩地惊雷、九霄天劫、奔雷剑影与天雷符！）
func spawn_lightning_bolt(from_pos: Vector2, to_pos: Vector2, color := Color(0.76, 0.56, 1.0), width := 5.0, life := 0.28) -> void:
	var dist := from_pos.distance_to(to_pos)
	var segs := clampi(int(dist / 22.0), 4, 14)
	var pts := PackedVector2Array()
	var perp := (to_pos - from_pos).normalized().orthogonal()
	pts.append(from_pos)
	for i in range(1, segs):
		var frac := float(i) / float(segs)
		var base_p := from_pos.lerp(to_pos, frac)
		var jitter := randf_range(-16.0, 16.0) * (1.0 - absf(frac - 0.5))
		pts.append((base_p + perp * jitter).round())
	pts.append(to_pos)
	_bolts.append({"pts": pts, "color": color, "w": width, "t": 0.0, "life": life})


# 连锁闪电弹射工具（优先锁带有「引雷印」的敌方单位！）
func trigger_chain_lightning(origin_pos: Vector2, first_victim: Node2D, attacker: Node2D, team: int, dmg: float, poise_dmg: float, max_jumps: int, mark_thunder := false) -> void:
	var _pk: String = magic_kind
	magic_kind = "thunder"
	_trigger_chain_lightning_kind_impl(origin_pos, first_victim, attacker, team, dmg, poise_dmg, max_jumps, mark_thunder)
	magic_kind = _pk


func _trigger_chain_lightning_kind_impl(origin_pos: Vector2, first_victim: Node2D, attacker: Node2D, team: int, dmg: float, poise_dmg: float, max_jumps: int, mark_thunder := false) -> void:
	var hit_ids := {}
	var cur_pos := origin_pos
	var cur_target := first_victim
	var atk_safe: Node2D = attacker if is_instance_valid(attacker) else null
	for j in range(max_jumps):
		if cur_target == null or not is_instance_valid(cur_target) or bool(cur_target.get("is_dead")):
			break
		var tid := cur_target.get_instance_id()
		hit_ids[tid] = true
		var t_pos := cur_target.global_position + Vector2(0, -28)
		spawn_lightning_bolt(cur_pos, t_pos, Color(0.78, 0.58, 1.0), 4.5 if j == 0 else 3.2, 0.26)
		spawn_sparks(t_pos, 6, Color(0.84, 0.72, 1.0), 150.0, 0.22)
		apply_hit_with_affixes(atk_safe, cur_target, dmg * pow(0.86, j), Vector2.ZERO, Color(0.78, 0.58, 1.0), [], poise_dmg)
		if mark_thunder and cur_target.has_method("apply_thunder_mark"):
			cur_target.call("apply_thunder_mark", 6.0)
		cur_pos = t_pos
		# 找下一跳目标（优先选带引雷印的敌人！）
		var best_next: Node2D = null
		var best_score := -9999.0
		for cand in _get_combatants():
			if not is_instance_valid(cand) or bool(cand.get("is_dead")) or int(cand.get("team_id")) == team:
				continue
			if hit_ids.has((cand as Node2D).get_instance_id()):
				continue
			var d := cur_pos.distance_to((cand as Node2D).global_position)
			if d <= 220.0:
				var marked_bonus := 160.0 if float(cand.get("thunder_mark_timer")) > 0.0 else 0.0
				var sc := marked_bonus - d
				if sc > best_score:
					best_score = sc
					best_next = cand
		cur_target = best_next


# 持续法阵（青莲剑域 / 熔岩地裂 / 沧澜寒雾 / 碧鳞毒雾）
func spawn_zone(kind: String, pos: Vector2, owner_node: Node2D, team: int, dmg: float, radius := 80.0, life := 4.0, tick_interval := 0.6, level := 1) -> void:
	_zones.append({
		"kind": kind,
		"pos": pos,
		"owner": owner_node,
		"team": team,
		"dmg": dmg,
		"radius": radius,
		"life": life,
		"tick_interval": tick_interval,
		"tick": 0.15,
		"level": level,
		"t": 0.0,
	})
	var circ := 2.0 * radius / 262.0
	match kind:
		"sword_domain":
			spawn_vfx("circle_sword", pos, {"ground": true, "loop": true, "life": life, "spin": 0.55, "squash": 0.58, "scale": circ, "fade": 0.35})
		"fire_zone":
			spawn_vfx("fire_ring", pos, {"ground": true, "loop": true, "life": life, "scale": 2.0 * radius * 1.25 / 192.0, "ay": 0.6, "fade": 0.3})
		"frost_zone":
			spawn_vfx("circle_frost", pos, {"ground": true, "loop": true, "life": life, "spin": -0.45, "squash": 0.58, "scale": circ, "fade": 0.4, "color": Color(1, 1, 1, 0.85)})
		_:
			spawn_vfx("poison", pos, {"ground": true, "loop": true, "life": life, "scale": 2.0 * radius * 1.2 / 192.0, "ay": 0.6, "fade": 0.3})


# 破土玄冰锥（玄冰刺骨阵）
func spawn_ice_spike(pos: Vector2, owner_node: Node2D, team: int, dmg: float, poise_dmg := 18.0, delay := 0.22, level := 1) -> void:
	_ice_spikes.append({
		"pos": pos,
		"owner": owner_node,
		"team": team,
		"dmg": dmg,
		"poise_dmg": poise_dmg,
		"delay": delay,
		"level": level,
		"fired": false,
		"t": 0.0,
	})


# 天降实质像素飞剑（万剑归宗·引！）
func spawn_sky_sword(pos: Vector2, owner_node: Node2D, team: int, dmg: float, poise_dmg := 26.0, delay := 0.24, force_crit := false, return_boomerang := false) -> void:
	# 空中列阵点：目标正上方偏左右，剑尖锁定落点，蓄势后斜贯而下
	var hover := pos + Vector2(randf_range(-70.0, 70.0), -randf_range(230.0, 275.0))
	_sky_swords.append({
		"pos": pos,
		"hover": hover,
		"appear": delay * 0.6,
		"owner": owner_node,
		"team": team,
		"dmg": dmg,
		"poise_dmg": poise_dmg,
		"fall_t": delay + SKY_SWORD_GATHER,
		"force_crit": force_crit,
		"return_boomerang": return_boomerang,
		"tex": AssetDB.tex("icons/w-liuguang.png"),
		"landed": false,
		"t": 0.0,
	})


func spawn_projectile(opts: Dictionary) -> void:
	var vel_v: Vector2 = opts["vel"]
	var icon_path := String(opts.get("icon_tex", ""))
	var is_icon := icon_path.begins_with("icons/")
	_projectiles.append({
		"pos": opts["pos"],
		"vel": vel_v,
		"base_speed": vel_v.length(),
		"owner": opts.get("owner", null),
		"team": opts.get("team", 0),
		"dmg": float(opts.get("dmg", 15.0)),
		"poise_dmg": float(opts.get("poise_dmg", 14.0)),
		"knock": float(opts.get("knock", 150.0)),
		"pierce": bool(opts.get("pierce", false)),
		"boomerang": bool(opts.get("boomerang", false)),
		"homing": bool(opts.get("homing", false)),
		"hold_t": float(opts.get("hold_t", 0.0)),
		"curve_sign": float(opts.get("curve_sign", 0.0)),
		"return_started": false,
		"glow_aura": bool(opts.get("glow_aura", false)),
		"preserve_tex_color": bool(opts.get("preserve_tex_color", is_icon)),
		"add_sword_mark": int(opts.get("add_sword_mark", 0)),
		"add_frost": int(opts.get("add_frost", 0)),
		"add_burn": float(opts.get("add_burn", 0.0)),
		"add_thunder_mark": float(opts.get("add_thunder_mark", 0.0)),
		"is_ice_shard": bool(opts.get("is_ice_shard", false)),
		"trail": [opts["pos"]],
		"max_trail": int(opts.get("max_trail", 12 if bool(opts.get("glow_aura", false)) else 7)),
		"radius": float(opts.get("radius", 18.0)),
		"tex": AssetDB.tex(icon_path) if is_icon else (null if bool(opts.get("is_ice_shard", false)) else AssetDB.tex("fx/" + String(opts.get("fx", "q-zhan.png")))),
		"color": opts.get("color", Color.WHITE),
		"affixes": opts.get("affixes", []),
		"spawn_poison_end": bool(opts.get("spawn_poison_end", false)),
		"hit_ids": {},
		"t": 0.0,
		"life": float(opts.get("life", 0.85)),
		"scale": float(opts.get("scale", 1.15)),
		"rot_offset": float(opts.get("rot_offset", 0.0)),
		"magic": String(opts.get("magic", magic_kind)),
	})


func spawn_sky_strike(opts: Dictionary) -> void:
	_strikes.append({
		"pos": opts["pos"],
		"owner": opts.get("owner", null),
		"team": opts.get("team", 0),
		"dmg": float(opts.get("dmg", 32.0)),
		"poise_dmg": float(opts.get("poise_dmg", 36.0)),
		"radius": float(opts.get("radius", 72.0)),
		"color": opts.get("color", Color(0.78, 0.58, 1.0)),
		"kind": String(opts.get("kind", "thunder")), # "thunder", "ice_seal"
		"level": int(opts.get("level", 1)),
		"realm_pierce": float(opts.get("realm_pierce", 0.0)),
		"delay": float(opts.get("delay", 0.42)),
		"fired": false,
		"t": 0.0,
	})
	var k := String(opts.get("kind", "thunder"))
	var rr := float(opts.get("radius", 72.0))
	spawn_vfx("circle_thunder" if k == "thunder" else "circle_frost", opts["pos"], {
		"ground": true, "loop": true, "life": float(opts.get("delay", 0.42)) + 0.12, "spin": 2.2 if k == "thunder" else -1.4,
		"squash": 0.62, "scale": 2.0 * rr * 1.08 / 262.0, "fade": 0.12,
	})


func spawn_float_text(pos: Vector2, text: String, color: Color, big := false, life := 0.78, vy := -34.0) -> void:
	_ensure_vfx_layers()
	if _dmg_re == null:
		_dmg_re = RegEx.create_from_string("^(暴击 |-)(\\d+)$")
	var m := _dmg_re.search(text)
	if m != null: # 伤害数字 → 书法美术字
		_float_texts.append({
			"pos": pos + Vector2(randf_range(-12.0, 12.0), -50.0),
			"dmg": m.get_string(2), "crit": m.get_string(1) != "-", "magic": magic_kind,
			"color": color, "big": big, "vy": vy * (1.25 if m.get_string(1) != "-" else 1.0),
			"t": 0.0, "life": life + (0.2 if m.get_string(1) != "-" else 0.0),
		})
		return
	_float_texts.append({
		"pos": pos + Vector2(randf_range(-10.0, 10.0), -52.0),
		"text": text,
		"color": color,
		"big": big,
		"vy": vy,
		"t": 0.0,
		"life": life,
	})


func spawn_bark(pos: Vector2, text: String, color := Color(0.95, 0.88, 0.68)) -> void:
	spawn_float_text(pos + Vector2(0, -34), text, color, false, 1.65, -14.0)


func _get_combatants() -> Array:
	if world_root != null and world_root.has_method("get_combatants"):
		return world_root.call("get_combatants")
	return []


func _find_nearest_enemy(pos: Vector2, team: int, max_d: float) -> Node2D:
	var best: Node2D = null
	var bd := max_d
	for c in _get_combatants():
		if not is_instance_valid(c) or bool(c.get("is_dead")) or int(c.get("team_id")) == team:
			continue
		var d := pos.distance_to((c as Node2D).global_position)
		if d < bd:
			bd = d
			best = c
	return best


func _tick_zone(zn: Dictionary) -> void:
	var _pk: String = magic_kind
	magic_kind = ZONE_KIND.get(String(zn["kind"]), "arcane")
	__tick_zone_kind_impl(zn)
	magic_kind = _pk


func __tick_zone_kind_impl(zn: Dictionary) -> void:
	var kind := String(zn["kind"])
	var pos: Vector2 = zn["pos"]
	var rad: float = float(zn["radius"])
	var team: int = int(zn["team"])
	var owner_safe: Node2D = zn["owner"] if is_instance_valid(zn["owner"]) else null

	if kind == "fire_zone":
		spawn_sparks(pos + Vector2(randf_range(-rad * 0.6, rad * 0.6), randf_range(-rad * 0.3, rad * 0.3)), 3, Color(1.0, 0.54, 0.20), 42.0, 0.36, -65.0)
	elif kind == "frost_zone":
		spawn_sparks(pos + Vector2(randf_range(-rad * 0.7, rad * 0.7), randf_range(-rad * 0.4, rad * 0.4)), 3, Color(0.68, 0.94, 1.0), 30.0, 0.40, -20.0)
	elif kind == "poison":
		spawn_sparks(pos + Vector2(randf_range(-rad * 0.6, rad * 0.6), randf_range(-rad * 0.3, rad * 0.3)), 2, Color(0.45, 0.92, 0.35), 28.0, 0.32, -45.0)

	for actor in _get_combatants():
		if not is_instance_valid(actor) or bool(actor.get("is_dead")) or int(actor.get("team_id")) == team:
			continue
		if pos.distance_to((actor as Node2D).global_position) > rad + float(actor.get("hit_radius")):
			continue
		match kind:
			"sword_domain":
				var ap: Vector2 = (actor as Node2D).global_position
				spawn_thrust_beam(ap + Vector2(0, 6), ap + Vector2(0, -68), Color(0.56, 0.96, 0.92), 10.0)
				apply_hit_with_affixes(owner_safe, actor, float(zn["dmg"]), Vector2.ZERO, Color(0.56, 0.96, 0.92), [], 10.0)
				if actor.has_method("add_sword_mark"):
					actor.call("add_sword_mark", 1)
			"fire_zone":
				apply_hit_with_affixes(owner_safe, actor, float(zn["dmg"]), Vector2.ZERO, Color(1.0, 0.46, 0.22), [], 8.0)
				if actor.has_method("apply_burn"):
					actor.call("apply_burn", 3.2, float(zn["dmg"]) * 0.45, owner_safe)
			"frost_zone":
				if actor.has_method("add_frost_stack"):
					actor.call("add_frost_stack", 1, owner_safe)
				if int(zn["level"]) >= 2 and actor.has_method("take_damage"):
					actor.call("take_damage", float(zn["dmg"]) * 0.4, Vector2.ZERO, owner_safe, false, 12.0)
			"poison":
				if actor.has_method("take_damage"):
					actor.call("take_damage", float(zn["dmg"]), Vector2.ZERO, owner_safe, false, 0.0)
				if actor.has_method("apply_chill"):
					actor.call("apply_chill", 1.2)


func _finish_zone(zn: Dictionary) -> void:
	var _pk: String = magic_kind
	magic_kind = ZONE_KIND.get(String(zn["kind"]), "arcane")
	__finish_zone_kind_impl(zn)
	magic_kind = _pk


func __finish_zone_kind_impl(zn: Dictionary) -> void:
	var kind := String(zn["kind"])
	var pos: Vector2 = zn["pos"]
	var rad: float = float(zn["radius"])
	var team: int = int(zn["team"])
	var owner_safe: Node2D = zn["owner"] if is_instance_valid(zn["owner"]) else null
	var lv := int(zn["level"])

	if kind == "sword_domain" and lv >= 3:
		# 三重·青莲怒放：结束时自动引爆阵内一切剑印！
		spawn_ring(pos, rad * 1.1, Color(0.56, 0.98, 0.92), 0.35, 4.0)
		AssetDB.play_sfx("sword_ring", 0.04)
		for actor in _get_combatants():
			if is_instance_valid(actor) and not bool(actor.get("is_dead")) and int(actor.get("team_id")) != team:
				if pos.distance_to((actor as Node2D).global_position) <= rad + 24.0:
					if owner_safe != null and owner_safe.has_method("detonate_target_sword_marks"):
						owner_safe.call("detonate_target_sword_marks", actor, 2)
	elif kind == "frost_zone" and lv >= 3:
		spawn_ring(pos, rad, Color(0.55, 0.92, 1.0), 0.32, 3.5)
		AssetDB.play_sfx("ice_shatter", 0.05)
		for actor in _get_combatants():
			if is_instance_valid(actor) and not bool(actor.get("is_dead")) and int(actor.get("team_id")) != team:
				if pos.distance_to((actor as Node2D).global_position) <= rad + 18.0 and actor.has_method("add_frost_stack"):
					actor.call("add_frost_stack", 3, owner_safe)


func _detonate_ice_spike(sp: Dictionary) -> void:
	var _pk: String = magic_kind
	magic_kind = "ice"
	__detonate_ice_spike_kind_impl(sp)
	magic_kind = _pk


func __detonate_ice_spike_kind_impl(sp: Dictionary) -> void:
	var pos: Vector2 = sp["pos"]
	var team: int = int(sp["team"])
	var lv: int = int(sp["level"])
	var owner_safe: Node2D = sp["owner"] if is_instance_valid(sp["owner"]) else null
	AssetDB.play_sfx("ice_shatter", 0.12)
	spawn_vfx("ice_spike", pos + Vector2(0, 6), {"scale": 0.62, "life": 0.46})
	spawn_sparks(pos + Vector2(0, -16), 5, Color(0.65, 0.94, 1.0), 140.0, 0.28, 160.0)
	spawn_ground_scar(pos, "ice", 22.0, 2.4)
	if lv >= 3:
		spawn_zone("frost_zone", pos, owner_safe, team, float(sp["dmg"]) * 0.25, 42.0, 2.4, 0.85, 1)
	for actor in _get_combatants():
		if not is_instance_valid(actor) or bool(actor.get("is_dead")) or int(actor.get("team_id")) == team:
			continue
		if pos.distance_to((actor as Node2D).global_position) <= 34.0 + float(actor.get("hit_radius")):
			var push: Vector2 = ((actor as Node2D).global_position - pos).normalized()
			apply_hit_with_affixes(owner_safe, actor, float(sp["dmg"]), push * 130.0, Color(0.52, 0.90, 1.0), [], float(sp["poise_dmg"]))
			if actor.has_method("add_frost_stack"):
				var stacks := 3 if (lv >= 2 and int(actor.get("frost_stacks")) >= 1) else 2
				actor.call("add_frost_stack", stacks, owner_safe)


func _land_sky_sword(ss: Dictionary) -> void:
	var _pk: String = magic_kind
	magic_kind = "sword"
	__land_sky_sword_kind_impl(ss)
	magic_kind = _pk


func __land_sky_sword_kind_impl(ss: Dictionary) -> void:
	var pos: Vector2 = ss["pos"]
	var team: int = int(ss["team"])
	var owner_safe: Node2D = ss["owner"] if is_instance_valid(ss["owner"]) else null
	AssetDB.play_sfx("sword_ring", 0.10)
	add_shake(4.5)
	spawn_vfx("sword_rain", pos + Vector2(0, 6), {"from": 2, "to": 5, "scale": 0.78, "life": 0.32})
	spawn_ring(pos, 52.0, Color(0.56, 0.98, 0.95), 0.24, 3.0)
	spawn_dir_sparks(pos + Vector2(0, -12), Vector2.UP, 12, Color(0.62, 0.98, 0.98), 185.0, 1.2)
	spawn_ground_scar(pos, "slash", 22.0, 2.6)
	_sword_art.spawn_sword_impact(pos, 1.0)
	spawn_shockwave(pos, 110.0, 0.8, 0.32)
	punch_camera(0.025)
	trigger_hitstop(0.03)
	for actor in _get_combatants():
		if not is_instance_valid(actor) or bool(actor.get("is_dead")) or int(actor.get("team_id")) == team:
			continue
		if pos.distance_to((actor as Node2D).global_position) <= 50.0 + float(actor.get("hit_radius")):
			apply_hit_with_affixes(owner_safe, actor, float(ss["dmg"]), Vector2.ZERO, Color(0.58, 0.98, 0.96), [], float(ss["poise_dmg"]), bool(ss["force_crit"]))
	# 三重·归宗返元：落地后化作青光飞剑直奔施术者回鞘，沿途再穿心一次！
	if bool(ss["return_boomerang"]) and owner_safe != null and not bool(owner_safe.get("is_dead")):
		var to_owner := (owner_safe.global_position + Vector2(0, -26) - pos).normalized()
		spawn_projectile({
			"pos": pos + Vector2(0, -18),
			"vel": to_owner * 560.0,
			"owner": owner_safe,
			"team": team,
			"dmg": float(ss["dmg"]) * 0.55,
			"poise_dmg": 14.0,
			"knock": 90.0,
			"pierce": true,
			"glow_aura": true,
			"preserve_tex_color": true,
			"icon_tex": "icons/w-liuguang.png",
			"rot_offset": PI * 0.25,
			"color": Color(0.55, 0.98, 0.95),
			"life": 0.45,
			"scale": 0.92,
		})


func _check_projectile_hits(pr: Dictionary, idx: int) -> void:
	var _pk: String = magic_kind
	magic_kind = String(pr.get("magic", ""))
	__check_projectile_hits_kind_impl(pr, idx)
	magic_kind = _pk


func __check_projectile_hits_kind_impl(pr: Dictionary, idx: int) -> void:
	var targets := _get_combatants()
	var pos: Vector2 = pr["pos"]
	var rad: float = float(pr["radius"])
	var pr_owner: Node2D = pr["owner"] if is_instance_valid(pr["owner"]) else null
	for actor in targets:
		if not is_instance_valid(actor) or bool(actor.get("is_dead")):
			continue
		if actor == pr_owner or int(actor.get("team_id")) == int(pr["team"]):
			continue
		var aid: int = (actor as Node2D).get_instance_id()
		if (pr["hit_ids"] as Dictionary).has(aid):
			continue
		var hit_center: Vector2 = (actor as Node2D).global_position + Vector2(0.0, -26.0)
		if pos.distance_to(hit_center) <= rad + float(actor.get("hit_radius")):
			(pr["hit_ids"] as Dictionary)[aid] = true
			var dir := (pr["vel"] as Vector2).normalized()
			apply_hit_with_affixes(pr_owner, actor, float(pr["dmg"]), dir * float(pr["knock"]), pr["color"], pr["affixes"], float(pr.get("poise_dmg", 14.0)))
			if int(pr.get("add_sword_mark", 0)) > 0 and actor.has_method("add_sword_mark"):
				actor.call("add_sword_mark", int(pr["add_sword_mark"]))
			if int(pr.get("add_frost", 0)) > 0 and actor.has_method("add_frost_stack"):
				actor.call("add_frost_stack", int(pr["add_frost"]), pr_owner)
			if float(pr.get("add_burn", 0.0)) > 0.0 and actor.has_method("apply_burn"):
				actor.call("apply_burn", float(pr["add_burn"]), float(pr["dmg"]) * 0.35, pr_owner)
			if float(pr.get("add_thunder_mark", 0.0)) > 0.0 and actor.has_method("apply_thunder_mark"):
				actor.call("apply_thunder_mark", float(pr["add_thunder_mark"]))
			if not bool(pr["pierce"]):
				if bool(pr.get("spawn_poison_end", false)):
					spawn_zone("poison", pos, pr_owner, int(pr["team"]), float(pr["dmg"]) * 0.45, 44.0, 3.6, 0.55)
				_projectiles.remove_at(idx)
				return


func _detonate_strike(st: Dictionary) -> void:
	var _pk: String = magic_kind
	magic_kind = "thunder" if String(st["kind"]) == "thunder" else "ice"
	__detonate_strike_kind_impl(st)
	magic_kind = _pk


func __detonate_strike_kind_impl(st: Dictionary) -> void:
	var pos: Vector2 = st["pos"]
	var rad: float = float(st["radius"])
	var col: Color = st["color"]
	var kind := String(st["kind"])
	var lv := int(st["level"])
	var st_owner: Node2D = st["owner"] if is_instance_valid(st["owner"]) else null
	var team := int(st["team"])

	if kind == "ice_seal":
		AssetDB.play_sfx("ice_shatter", 0.04)
		add_shake(8.5)
		spawn_vfx("frost_seal", pos, {"scale": 2.0 * rad * 1.35 / 208.0, "life": 0.55})
		spawn_ring(pos, rad * 1.25, Color(0.58, 0.94, 1.0), 0.34, 4.0)
		spawn_sparks(pos, 26, Color(0.72, 0.96, 1.0), 230.0, 0.40, 140.0)
		spawn_ground_scar(pos, "ice", rad * 0.65, 3.5)
		var shattered_any := false
		for actor in _get_combatants():
			if not is_instance_valid(actor) or bool(actor.get("is_dead")) or int(actor.get("team_id")) == team:
				continue
			if pos.distance_to((actor as Node2D).global_position) <= rad + float(actor.get("hit_radius")):
				var is_frz := float(actor.get("frozen_timer")) > 0.0
				var mult := 2.2 if is_frz else 1.0
				var push: Vector2 = ((actor as Node2D).global_position - pos).normalized()
				apply_hit_with_affixes(st_owner, actor, float(st["dmg"]) * mult, push * 220.0, col, [], float(st["poise_dmg"]) * (1.8 if is_frz else 1.0), is_frz)
				if is_frz:
					shattered_any = true
					actor.set("frozen_timer", 0.0)
					spawn_execute_cross((actor as Node2D).global_position + Vector2(0, -28), Color(0.55, 0.96, 1.0), 58.0)
					spawn_float_text((actor as Node2D).global_position, "碎冰绝杀！", Color(0.58, 0.96, 1.0), true, 1.0)
				elif actor.has_method("add_frost_stack"):
					actor.call("add_frost_stack", 2, st_owner)
		if shattered_any:
			var shard_n := 8 if lv >= 2 else 6
			for si in range(shard_n):
				var d := Vector2.from_angle(TAU * float(si) / float(shard_n))
				spawn_projectile({
					"pos": pos + Vector2(0, -24) + d * 16.0,
					"vel": d * 430.0,
					"owner": st_owner,
					"team": team,
					"dmg": float(st["dmg"]) * 0.46,
					"poise_dmg": 12.0,
					"knock": 110.0,
					"pierce": lv >= 2,
					"homing": true,
					"is_ice_shard": true,
					"add_frost": 1,
					"color": Color(0.55, 0.94, 1.0),
					"life": 0.85,
					"scale": 1.0,
				})
	else:
		# 九霄天劫雷 / 天雷符
		AssetDB.play_sfx("thunder", 0.05)
		add_shake(9.5)
		spawn_vfx("thunder", pos + Vector2(0, 8), {"scale": 1.2, "life": 0.42})
		spawn_vfx("hit", pos + Vector2(0, -10), {"scale": 1.1, "color": col, "life": 0.3})
		spawn_lightning_bolt(pos + Vector2(randf_range(-34, 34), -240), pos, Color(0.95, 0.92, 1.0), 3.0, 0.18)
		spawn_ring(pos, rad * 1.15, col, 0.30, 4.0)
		spawn_sparks(pos, 12, col, 240.0, 0.36)
		spawn_ground_scar(pos, "thunder", rad * 0.55, 3.8)
		for actor in _get_combatants():
			if not is_instance_valid(actor) or bool(actor.get("is_dead")) or int(actor.get("team_id")) == team:
				continue
			if pos.distance_to((actor as Node2D).global_position) <= rad + float(actor.get("hit_radius")):
				var push: Vector2 = ((actor as Node2D).global_position - pos).normalized()
				apply_hit_with_affixes(st_owner, actor, float(st["dmg"]), push * 220.0, col, [{"id": "realm_pierce", "v": float(st.get("realm_pierce", 0.0))}], float(st["poise_dmg"]), true)


func apply_hit_with_affixes(attacker: Node2D, victim: Node2D, raw_dmg: float, knock_vec: Vector2, fx_color: Color, affixes: Array, poise_dmg := 18.0, force_crit := false) -> float:
	if not is_instance_valid(victim) or bool(victim.get("is_dead")):
		return 0.0
	var dmg := raw_dmg
	var crit_chance := 0.10
	var atk_valid := is_instance_valid(attacker)
	var is_pl := atk_valid and bool(attacker.get("is_player"))
	if is_pl:
		crit_chance += GameState.weapon_crit_bonus()
	var is_crit := force_crit or (randf() < crit_chance)
	var lifesteal := 0.0
	var chill := false
	var realm_pierce := 0.0
	for af in affixes:
		match af.get("id", ""):
			"lifesteal":
				lifesteal += 0.16
			"chill":
				chill = true
			"realm_pierce":
				realm_pierce = maxf(realm_pierce, float(af.get("v", 0.0)))
	if is_crit:
		dmg *= 1.60
		poise_dmg *= 1.30

	# 战力 v2.1：跨大境界压制（符箓/背刺/破罡绝杀可部分或完全无视劣势）
	var att_realm := GameData.realm_of(attacker) if atk_valid else -1
	var vic_realm := GameData.realm_of(victim)
	dmg *= GameData.realm_dmg_mult(att_realm, vic_realm, realm_pierce)
	poise_dmg *= GameData.realm_poise_mult(att_realm, vic_realm, realm_pierce)

	if victim.has_method("take_damage"):
		var dealt: float = victim.call("take_damage", dmg, knock_vec, attacker if atk_valid else null, is_crit, poise_dmg)
		if dealt > 0.0:
			var hit_dir := knock_vec.normalized() if knock_vec.length_squared() > 1.0 else Vector2.RIGHT
			spawn_vfx("hit", victim.global_position + Vector2(randf_range(-6, 6), randf_range(-34, -22)), {"rot": randf() * TAU, "scale": 0.66 if is_crit else 0.44, "color": fx_color, "life": 0.26})
			spawn_dir_sparks(victim.global_position + Vector2(0, -28), hit_dir, 8 if is_crit else 4, fx_color, 225.0 if is_crit else 165.0)
			spawn_sparks(victim.global_position + Vector2(0, -4), 3, Color(0.75, 0.68, 0.56), 70.0, 0.22, 180.0)
			if chill and victim.has_method("add_frost_stack"):
				victim.call("add_frost_stack", 1, attacker if atk_valid else null)
			if lifesteal > 0.0 and atk_valid and attacker.has_method("heal_hp"):
				attacker.call("heal_hp", dealt * lifesteal, false)
			if is_pl:
				add_shake(6.2 if is_crit else 2.8)
				if is_crit or dealt >= 32.0:
					trigger_hitstop(0.045)
		return dealt
	return 0.0


func _draw_tapered_arc(center: Vector2, base_ang: float, span: float, r_outer: float, thickness: float, progress: float, flip_dir: bool, col: Color) -> void:
	var segs := 18 if span < 4.5 else 28
	var start_a := base_ang - span * 0.5 if not flip_dir else base_ang + span * 0.5
	var end_a := base_ang + span * 0.5 if not flip_dir else base_ang - span * 0.5
	var head_u := clampf(progress * 2.1, 0.0, 1.0)
	var tail_u := clampf((progress - 0.16) * 1.35, 0.0, 1.0)
	if head_u <= tail_u + 0.02:
		return

	var outer_pts := PackedVector2Array()
	var inner_pts := PackedVector2Array()
	var core_pts := PackedVector2Array()
	for i in range(segs + 1):
		var frac := float(i) / float(segs)
		var u := lerpf(tail_u, head_u, frac)
		var ang := lerpf(start_a, end_a, u)
		var taper := sin(frac * PI) * pow(frac, 0.45)
		var cur_th := thickness * taper
		var dir_v := Vector2.from_angle(ang)
		outer_pts.append(center + dir_v * r_outer)
		inner_pts.append(center + dir_v * maxf(6.0, r_outer - cur_th))
		core_pts.append(center + dir_v * maxf(6.0, r_outer - cur_th * 0.36))

	var poly := PackedVector2Array()
	for p in outer_pts:
		poly.append(p)
	for i in range(inner_pts.size() - 1, -1, -1):
		poly.append(inner_pts[i])

	var al := clampf(1.0 - progress * progress * 0.85, 0.0, 1.0)
	draw_colored_polygon(poly, Color(col.r, col.g, col.b, al * 0.86))
	draw_polyline(outer_pts, Color(0.06, 0.08, 0.12, al * 0.55), 2.0)

	var core_poly := PackedVector2Array()
	for p in outer_pts:
		core_poly.append(p)
	for i in range(core_pts.size() - 1, -1, -1):
		core_poly.append(core_pts[i])
	draw_colored_polygon(core_poly, Color(1.0, 0.99, 0.94, al * 0.92))


func _draw() -> void:
	var _pp := Time.get_ticks_usec()
	_draw_impl()
	PerfProbe.add("fx绘制", _pp)


# 飞剑当前姿态：位置、朝向、缩放、透明度与所处阶段（gather 列阵 / dive 贯下 / stuck 插地）
func _sky_sword_state(ss: Dictionary) -> Dictionary:
	var pos: Vector2 = ss["pos"]
	var hover: Vector2 = ss["hover"]
	var t := float(ss["t"])
	var ft := float(ss["fall_t"])
	var appear := float(ss["appear"])
	if t < appear:
		return {}
	var dive_start := ft - SKY_SWORD_DIVE
	var aim := (pos - hover).normalized()
	var rot := PI * 0.75 + (aim.angle() - PI * 0.5)
	if t < dive_start:
		var gu := clampf((t - appear) / maxf(0.01, dive_start - appear), 0.0, 1.0)
		return {"phase": "gather", "gu": gu, "at": hover + Vector2(0, sin(t * 18.0) * 2.0) - aim * 10.0 * gu,
			"rot": rot, "scale": Vector2(1.12, 1.12), "alpha": 1.0, "aim": aim}
	if t < ft:
		var du := clampf((t - dive_start) / SKY_SWORD_DIVE, 0.0, 1.0)
		return {"phase": "dive", "du": du, "at": hover.lerp(pos + Vector2(0, -16), du * du),
			"rot": rot, "scale": Vector2(1.12, 1.7), "alpha": 1.0, "aim": aim}
	var lt := t - ft
	var quiver := sin(lt * 46.0) * 0.07 * exp(-lt * 7.0)
	return {"phase": "stuck", "lt": lt, "at": pos + Vector2(0, -16), "rot": rot + quiver, "scale": Vector2(1.12, 1.12),
		"alpha": clampf(1.0 - (lt - 0.30) / (SKY_SWORD_LINGER - 0.30), 0.0, 1.0), "aim": aim}


# 飞剑光效（加色层）：列阵时的剑身光晕与锁定细线、现身闪光；贯下时的柔光剑虹；地面落点光圈
func _draw_sky_sword_glow(ci: CanvasItem, ground: bool) -> void:
	for ss in _sky_swords:
		var st := _sky_sword_state(ss)
		if st.is_empty():
			continue
		var pos: Vector2 = ss["pos"]
		var hover: Vector2 = ss["hover"]
		var phase := String(st["phase"])
		var at: Vector2 = st["at"]
		if ground:
			if phase == "gather":
				var gu := float(st["gu"])
				ci.draw_set_transform(pos, 0.0, Vector2(1.0, 0.5))
				ci.draw_arc(Vector2.ZERO, 36.0 * (1.0 - 0.6 * gu), 0.0, TAU, 32, Color(1.4, 2.3, 2.2, 0.4 + 0.6 * gu), 2.4)
				ci.draw_texture_rect(SwordArtFX.soft_dot(), Rect2(-20, -20, 40, 40), false, Color(0.5, 1.0, 0.95, 0.5 * gu))
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			continue
		var aim: Vector2 = st["aim"]
		var mid := at + aim * 12.0
		match phase:
			"gather":
				var gu := float(st["gu"])
				var pop := clampf(1.0 - (float(ss["t"]) - float(ss["appear"])) / 0.09, 0.0, 1.0)
				SwordArtFX.glow_beam(ci, at, pos, 6.0, Color(0.6, 1.4, 1.35, 0.12 + 0.3 * gu))
				SwordArtFX.glow_dot(ci, mid, 30.0 + 10.0 * gu, Color(0.5, 1.1, 1.05, 0.35 + 0.45 * gu))
				if pop > 0.0:
					SwordArtFX.glow_dot(ci, mid, 50.0 * pop, Color(2.0, 2.6, 2.5, pop))
			"dive":
				SwordArtFX.glow_beam(ci, hover, at, 34.0, Color(0.5, 1.3, 1.25, 0.9))
				SwordArtFX.glow_beam(ci, hover.lerp(at, 0.25), at, 10.0, Color(2.4, 3.0, 2.9, 1.0))
				SwordArtFX.glow_dot(ci, at, 36.0, Color(1.6, 2.4, 2.3, 0.9))
			"stuck":
				var lt := float(st["lt"])
				var trail := clampf(1.0 - lt / 0.18, 0.0, 1.0)
				if trail > 0.0:
					SwordArtFX.glow_beam(ci, hover, at, 34.0 * trail, Color(0.5, 1.3, 1.25, 0.9 * trail))
					SwordArtFX.glow_beam(ci, hover.lerp(at, 0.5), at, 8.0 * trail, Color(2.4, 3.0, 2.9, trail))
				SwordArtFX.glow_dot(ci, mid, 26.0, Color(0.4, 0.9, 0.85, 0.5 * float(st["alpha"])))


func _draw_impl() -> void:
	# 0. 地面焦痕/冰裂/刀痕
	for sc in _scars:
		var al := clampf(1.0 - float(sc["t"]) / float(sc["life"]), 0.0, 1.0) * 0.65
		var p: Vector2 = sc["pos"]
		var r: float = float(sc["r"])
		draw_set_transform(p, 0.0, Vector2(1.0, 0.55))
		match String(sc["kind"]):
			"thunder":
				draw_circle(Vector2.ZERO, r, Color(0.06, 0.04, 0.10, al))
				draw_arc(Vector2.ZERO, r * 0.82, 0.0, TAU, 16, Color(0.68, 0.48, 1.0, al * 0.7), 2.0)
			"fire":
				draw_circle(Vector2.ZERO, r * 0.8, Color(0.14, 0.05, 0.03, al * 0.35))
				draw_arc(Vector2.ZERO, r * 0.7, 0.0, TAU, 14, Color(1.0, 0.42, 0.14, al * 0.4), 1.5)
			"ice":
				draw_circle(Vector2.ZERO, r, Color(0.55, 0.88, 1.0, al * 0.45))
				draw_arc(Vector2.ZERO, r, 0.0, TAU, 6, Color(0.82, 0.96, 1.0, al * 0.9), 1.8)
			_:
				draw_circle(Vector2.ZERO, r * 0.8, Color(0.08, 0.10, 0.12, al * 0.7))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 1. 持续地面法阵（水墨青莲剑域 / 熔岩地裂 / 沧澜寒雾 / 碧鳞毒潭）
	var now_s := Time.get_ticks_msec() * 0.0025
	for zn in _zones:
		var u := float(zn["t"]) / float(zn["life"])
		var al := clampf(minf(u * 6.0, (1.0 - u) * 3.5), 0.0, 1.0)
		var p: Vector2 = zn["pos"]
		var r: float = float(zn["radius"])
		draw_set_transform(p, 0.0, Vector2(1.0, 0.58))
		match String(zn["kind"]):
			# 主体画面由序列帧法阵承担，这里只留一圈淡淡的判定边界，方便看清范围
			"sword_domain":
				draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(0.52, 0.96, 0.92, 0.38 * al), 1.6)
			"fire_zone":
				pass
			"frost_zone":
				draw_circle(Vector2.ZERO, r, Color(0.32, 0.74, 0.96, 0.10 * al))
				draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(0.72, 0.95, 1.0, 0.34 * al), 1.6)
			_:
				pass
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2. 闪身/雷步残影
	for a in _afterimages:
		var al := (1.0 - float(a["t"]) / float(a["life"])) * 0.58
		var reg: Rect2 = a["region"]
		var tex: Texture2D = a["tex"]
		var col: Color = a["tint"]
		col.a = al
		draw_set_transform(a["pos"], 0.0, Vector2(-1.0 if bool(a["flip_h"]) else 1.0, 1.0))
		draw_texture_rect_region(tex, Rect2(-reg.size.x * 0.5, -reg.size.y + 2.0, reg.size.x, reg.size.y), reg, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3. 涟漪环
	for rg in _rings:
		var u := clampf(float(rg["t"]) / float(rg["life"]), 0.0, 1.0)
		var al := 1.0 - u
		var r: float = lerpf(10.0, float(rg["max_r"]), 1.0 - pow(1.0 - u, 2.2))
		var c: Color = rg["color"]
		c.a = al * 0.88
		draw_arc(rg["pos"], r, 0.0, TAU, 36, c, float(rg["w"]) * (1.0 - u * 0.5))
		draw_circle(rg["pos"], r * 0.85, Color(c.r, c.g, c.b, al * 0.12))

	# 4. 破土玄冰锥（玄冰刺骨阵）
	for sp in _ice_spikes:
		var p: Vector2 = sp["pos"]
		var t: float = float(sp["t"])
		var dly: float = float(sp["delay"])
		if t < dly:
			var u := clampf(t / maxf(0.01, dly), 0.0, 1.0)
			draw_set_transform(p, 0.0, Vector2(1.0, 0.55))
			draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 6, Color(0.55, 0.92, 1.0, 0.85 * u), 2.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5. 天降法印轰击（霜天绝灭印 / 预警落雷）
	for st in _strikes:
		var pos: Vector2 = st["pos"]
		var rad: float = float(st["radius"])
		var delay: float = float(st["delay"])
		var t: float = float(st["t"])
		var col: Color = st["color"]
		if t < delay:
			var u := clampf(t / maxf(0.01, delay), 0.0, 1.0)
			draw_set_transform(pos, 0.0, Vector2(1.0, 0.62))
			draw_circle(Vector2.ZERO, rad * u, Color(col.r, col.g, col.b, 0.06 + 0.10 * u))
			draw_arc(Vector2.ZERO, rad, 0.0, TAU, 36, Color(col.r, col.g, col.b, 0.45), 1.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif st["kind"] == "ice_seal":
			var u2 := clampf((t - delay) / 0.38, 0.0, 1.0)
			var al := 1.0 - u2
			draw_set_transform(pos, u2 * 0.6, Vector2(1.0, 0.65))
			draw_arc(Vector2.ZERO, rad * (0.9 + 0.3 * u2), 0.0, TAU, 6, Color(0.75, 0.96, 1.0, al), 4.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			# 巨大冰晶砸落核心

	# 6. 万剑归宗 · 天降飞剑剑身（光效在 _draw_sky_sword_glow 的加色层里画）
	for ss in _sky_swords:
		var tex: Texture2D = ss["tex"]
		if tex == null:
			continue
		var st := _sky_sword_state(ss)
		if st.is_empty():
			continue
		var sz := tex.get_size()
		draw_set_transform(st["at"], float(st["rot"]), st["scale"])
		draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, Color(1.3, 1.5, 1.5, float(st["alpha"])))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 6b. 飞剑落地墨溅（普通混合才画得出墨色）
	_sword_art.draw_ink(self)

	# 7. 动态扫掠剑弧 & 穿刺光束 & 破罡十字绝杀
	for s in _slashes:
		var u := clampf(float(s["t"]) / float(s["life"]), 0.0, 1.0)
		_draw_tapered_arc(s["pos"], float(s["ang"]), float(s["span"]), float(s["radius"]), float(s["thickness"]), u, bool(s["flip"]), s["color"])

	for th in _thrusts:
		var u := clampf(float(th["t"]) / float(th["life"]), 0.0, 1.0)
		var al := 1.0 - u
		var w: float = float(th["width"]) * (1.0 - u * 0.65)
		var col: Color = th["color"]
		draw_line(th["from"], th["to"], Color(col.r, col.g, col.b, al * 0.85), w)
		draw_line(th["from"], th["to"], Color(1.0, 0.99, 0.92, al * 0.95), w * 0.42)

	for cr in _crosses:
		var u := clampf(float(cr["t"]) / float(cr["life"]), 0.0, 1.0)
		var al := 1.0 - u
		var p: Vector2 = cr["pos"]
		var sz: float = float(cr["size"]) * (0.75 + 0.45 * u)
		var w := 10.0 * (1.0 - u * 0.7)
		var col: Color = cr["color"]
		for d in [Vector2(1, 1).normalized(), Vector2(1, -1).normalized()]:
			draw_line(p - d * sz, p + d * sz, Color(col.r, col.g, col.b, al * 0.92), w)
			draw_line(p - d * sz * 0.85, p + d * sz * 0.85, Color(1.0, 1.0, 0.96, al), w * 0.42)

	# 8. 锯齿连锁闪电
	for bt in _bolts:
		var u := clampf(float(bt["t"]) / float(bt["life"]), 0.0, 1.0)
		var al := 1.0 - u
		var pts: PackedVector2Array = bt["pts"]
		var col: Color = bt["color"]
		var w := float(bt["w"]) * (1.0 - u * 0.55)
		if pts.size() >= 2:
			draw_polyline(pts, Color(col.r, col.g, col.b, al * 0.42), w * 2.4)
			draw_polyline(pts, Color(col.r, col.g, col.b, al * 0.92), w)
			draw_polyline(pts, Color(1.0, 0.98, 1.0, al), maxf(1.5, w * 0.42))

	# 9. 投射物拖尾与本体（飞剑 / 分光剑 / 追踪冰棱 / 毒弹）
	for pr in _projectiles:
		var pos: Vector2 = pr["pos"]
		var col: Color = pr["color"]
		var trail: Array = pr.get("trail", [])
		if trail.size() >= 2:
			var t_pts := trail.duplicate()
			t_pts.append(pos)
			var n_seg := t_pts.size() - 1
			var base_w := 11.0 if bool(pr.get("glow_aura", false)) else 5.5
			for si in range(n_seg):
				var frac := float(si + 1) / float(n_seg)
				draw_line(t_pts[si], t_pts[si + 1], Color(col.r, col.g, col.b, frac * 0.72), base_w * frac)
				draw_line(t_pts[si], t_pts[si + 1], Color(0.98, 1.0, 1.0, frac * 0.88), maxf(1.2, base_w * 0.36 * frac))

	for pr in _projectiles:
		var tex: Texture2D = pr["tex"]
		var pos: Vector2 = pr["pos"]
		var ang := (pr["vel"] as Vector2).angle() + float(pr.get("rot_offset", 0.0))
		var sc := float(pr["scale"])
		var col: Color = pr["color"]
		if bool(pr.get("glow_aura", false)):
			draw_set_transform(pos, (pr["vel"] as Vector2).angle(), Vector2(1.0, 1.0))
			draw_circle(Vector2.ZERO, 18.0 * sc, Color(col.r, col.g, col.b, 0.24))
			draw_line(Vector2(-22.0 * sc, 0.0), Vector2(26.0 * sc, 0.0), Color(col.r, col.g, col.b, 0.55), 6.5 * sc)
			draw_line(Vector2(-16.0 * sc, 0.0), Vector2(22.0 * sc, 0.0), Color(1.0, 1.0, 1.0, 0.82), 2.5 * sc)
		if bool(pr.get("is_ice_shard", false)):
			draw_set_transform(pos, (pr["vel"] as Vector2).angle(), Vector2(sc, sc))
			var shard := PackedVector2Array([Vector2(-12, 0), Vector2(0, -5), Vector2(14, 0), Vector2(0, 5)])
			draw_colored_polygon(shard, Color(0.54, 0.92, 1.0, 0.95))
			draw_colored_polygon(PackedVector2Array([Vector2(-6, 0), Vector2(0, -2.5), Vector2(10, 0), Vector2(0, 2.5)]), Color(0.95, 1.0, 1.0, 0.96))
		else:
			draw_set_transform(pos, ang, Vector2(sc, sc))
			if tex != null:
				var sz := tex.get_size()
				var draw_col := Color(1.12, 1.16, 1.20, 1.0) if bool(pr.get("preserve_tex_color", false)) else col
				draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, draw_col)
			else:
				draw_rect(Rect2(-8, -4, 16, 8), col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 10. 萤火与像素粒子
	if world_root != null and world_root.has_method("draw_fireflies_on_fx"):
		world_root.call("draw_fireflies_on_fx")
	for p in _particles:
		var u := float(p["t"]) / float(p["life"])
		var c: Color = p["color"]
		c.a = 1.0 - u
		var sz := float(p["size"])
		var pos: Vector2 = (p["pos"] as Vector2).round()
		draw_rect(Rect2(pos.x - sz * 0.5, pos.y - sz * 0.5, sz, sz), c)

	# 11. 飘字与伤害数字改在 _text_layer 绘制（见 _draw_text_layer）


func _draw_text_layer() -> void:
	var ci := _text_layer
	if _mind_art != null:
		_mind_art.draw_title(ci)
	var fnt: Font = AssetDB.font_serif if AssetDB.font_serif != null else AssetDB.font_sans
	for ft in _float_texts:
		var t := float(ft["t"])
		var u := t / float(ft["life"])
		var al := clampf(1.35 - u * 1.4, 0.0, 1.0)
		var pos: Vector2 = ft["pos"]
		var c: Color = ft["color"]
		# 出现时“砸”出来：放大回弹
		var pop := 1.0 + 0.9 * pow(1.0 - clampf(t / 0.11, 0.0, 1.0), 2.0)
		if ft.has("dmg"):
			_draw_dmg_number(ci, pos, String(ft["dmg"]), bool(ft["crit"]), c, al, pop, String(ft.get("magic", "")))
			continue
		var fsize := 22 if bool(ft["big"]) else 17
		var txt := String(ft["text"])
		var tw := fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var sc := 1.0 + (pop - 1.0) * 0.35
		ci.draw_set_transform(pos, 0.0, Vector2(sc, sc))
		var o := Vector2(-tw * 0.5, 0.0)
		c.a = al
		ci.draw_string_outline(fnt, o, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 5, Color(0.04, 0.03, 0.03, al * 0.9))
		ci.draw_string(fnt, o, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, c)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# 物伤：暖白数字 / 金焰暴击；法伤：按五行染色数字 / 天青灵能暴击；玩家受伤保持红色
const ELEMENT_GLYPH := {"sword": "剑", "fire": "火", "ice": "冰", "thunder": "雷", "poison": "毒", "arcane": "灵"}


# 五行属性印：实色圆印 + 深色描边 + 白色毛笔字，颜色饱和、字形醒目
func _draw_element_badge(ci: CanvasItem, c: Vector2, r: float, magic: String, al: float) -> void:
	var base: Color = MAGIC_COLORS.get(magic, MAGIC_COLORS["arcane"])
	ci.draw_circle(c, r + 2.4, Color(0.02, 0.03, 0.05, 0.85 * al))
	ci.draw_circle(c, r + 4.5, Color(base.r, base.g, base.b, 0.22 * al))
	ci.draw_circle(c, r, Color(base.darkened(0.30), al))
	ci.draw_circle(c + Vector2(0, -r * 0.25), r * 0.72, Color(base.lightened(0.10), 0.55 * al))
	ci.draw_arc(c, r - 0.6, 0, TAU, 24, Color(1.0, 0.96, 0.86, 0.85 * al), 1.2, true)
	var f: Font = AssetDB.font_brush if AssetDB.font_brush != null else AssetDB.font_sans
	var g := String(ELEMENT_GLYPH.get(magic, "灵"))
	var fs := int(r * 1.45)
	var sz := f.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var tp := c + Vector2(-sz.x * 0.5, fs * 0.36)
	ci.draw_string_outline(f, tp, g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0.03, 0.03, 0.05, al))
	ci.draw_string(f, tp, g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, al))


func _draw_dmg_number(ci: CanvasItem, pos: Vector2, digits: String, crit: bool, col: Color, al: float, pop: float, magic := "") -> void:
	var player_hurt := col.r > 0.9 and col.g < 0.5 and col.b < 0.5
	var is_magic := magic != ""
	var d: Dictionary = (DMG_MCRIT if is_magic else DMG_CRIT) if crit else DMG_WHITE
	if not crit and is_magic and not player_hurt:
		# 数字本体保持高亮浅色（只淡淡染色），五行靠前面的属性印区分 → 任何底色上都清楚
		col = (MAGIC_COLORS.get(magic, MAGIC_COLORS["arcane"]) as Color).lerp(Color.WHITE, 0.38)
	elif not crit and not is_magic and not player_hurt:
		col = Color(1.0, 0.97, 0.90)
	var tex := AssetDB.tex(String(d["tex"]))
	if tex == null:
		return
	var disp_h := 30.0 if crit else 23.0
	var sc := disp_h / float(d["h"]) * pop
	var cell := float(d["cell"])
	var ws: Array = d["w"]
	var stamp := AssetDB.tex("ui/crit_stamp_m.png" if is_magic else "ui/crit_stamp.png") if crit else null
	var stamp_w := 0.0
	var stamp_h := disp_h * 0.92 * pop
	if stamp != null:
		stamp_w = stamp.get_width() * stamp_h / stamp.get_height()
	# 斜体书法数字略微叠压
	var total := 0.0
	for ch in digits:
		total += float(ws[int(ch)]) * sc * 0.88
	total += stamp_w + 2.0 if stamp != null else 0.0
	var badge_r := (9.0 if not crit else 10.5) * pop
	var show_badge := is_magic and not player_hurt
	if show_badge:
		total += badge_r * 2.0 + 3.0
	var x := pos.x - total * 0.5
	if show_badge:
		_draw_element_badge(ci, Vector2(x + badge_r, pos.y - 1.0), badge_r, magic, al)
		x += badge_r * 2.0 + 3.0
	var tint := Color(1, 1, 1, al) if crit else Color(col.r, col.g, col.b, al)
	if stamp != null:
		ci.draw_texture_rect(stamp, Rect2(x, pos.y - stamp_h * 0.55, stamp_w, stamp_h), false, Color(1, 1, 1, al))
		x += stamp_w + 2.0
	for ch in digits:
		var di := int(ch)
		var gw := float(ws[di])
		var src := Rect2(di * cell + (cell - gw) * 0.5, 0.0, gw, float(d["h"]))
		var dw := gw * sc
		var dh := float(d["h"]) * sc
		ci.draw_texture_rect_region(tex, Rect2(x, pos.y - dh * 0.55, dw, dh), src, tint)
		x += dw * 0.88
