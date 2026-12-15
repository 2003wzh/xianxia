# 2D 像素箱庭舞台：负责渲染与驱动「一阶·荒山破屋洞府」及「黑风林·搜打撤箱庭」
class_name WorldStage
extends Node2D

signal request_open_container(title: String, loot_ref: Dictionary)
signal request_open_map()
signal request_open_meditate()
signal request_open_city(tab: String)
signal request_leave_city()
signal request_open_sect(tab: String)
signal request_leave_sect()
signal request_duel_end(win: bool)

const TS := 48
const Landscape = preload("res://scripts/landscape.gd")
const ForestDetails = preload("res://scripts/forest_details.gd")
var _landscape: Landscape

var tile_layer: TileMapLayer
var ysort_layer: Node2D
var ground_layer: Node2D # 贴地装饰层（蒲团/传送阵光圈）：画在地砖之上、人物之下
var fx_mgr: CombatFX
var ambient_mod: CanvasModulate
var cam: Camera2D
var _punch_on := false
var player: CultivatorActor

var map_w := 32
var map_h := 24
var _grid: Array = []

var _combatants: Array[Node2D] = []
var _interactables: Array[Dictionary] = []
var _pois: Array[Vector2] = []
var _bushes: Array[Vector2] = []
var _fireflies: Array[Dictionary] = []

# 黑风林搜打撤状态
var raid_time_left := 210.0
var raid_max_time := 210.0
var miasma_tick := 0.0
var extract_hold_progress := 0.0
var active_extract_node: Dictionary = {}
var nearest_prompt := ""
var nearest_target: Dictionary = {}

var ui_blocking_checker: Callable


func _ready() -> void:
	tile_layer = TileMapLayer.new()
	tile_layer.tile_set = _build_tileset()
	add_child(tile_layer)

	ground_layer = Node2D.new()
	add_child(ground_layer)

	ysort_layer = Node2D.new()
	ysort_layer.y_sort_enabled = true
	add_child(ysort_layer)

	fx_mgr = CombatFX.new(self)
	add_child(fx_mgr)

	ambient_mod = CanvasModulate.new()
	add_child(ambient_mod)

	# 2D 泛光：只让亮度超过 1 的部分（叠加的剑光、HDR 特效色）发光，普通贴图不受影响
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_hdr_scale = 2.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.set_glow_level(0, 0.0)
	env.set_glow_level(1, 1.0)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(3, 0.8)
	env.set_glow_level(4, 0.5)
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 9.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # 镜头每渲染帧自己跟随插值后的玩家位置
	add_child(cam)


func is_ui_blocking() -> bool:
	if ui_blocking_checker.is_valid():
		return bool(ui_blocking_checker.call())
	return false


func get_combatants() -> Array:
	var alive := []
	for c in _combatants:
		if is_instance_valid(c) and not bool(c.get("is_dead")):
			alive.append(c)
	return alive


func get_nearby_boss() -> Node2D:
	if not is_instance_valid(player):
		return null
	for c in _combatants:
		if is_instance_valid(c) and c.get("is_dead") != true and c.get("is_boss") == true:
			if player.global_position.distance_to((c as Node2D).global_position) <= 580.0:
				return c
	return null


func random_point_of_interest() -> Vector2:
	if _pois.is_empty():
		return Vector2(map_w * TS * 0.5, map_h * TS * 0.5)
	return _pois[randi() % _pois.size()]


# ================= 视野与神识：林中目力有限，视野外的敌人只能靠神识感知 =================
var minimap_tex: ImageTexture


func _build_minimap_image() -> void:
	var img := Image.create(map_w, map_h, false, Image.FORMAT_RGBA8)
	var pal := {"grass": Color(0.80, 0.79, 0.73), "moss": Color(0.71, 0.72, 0.65), "dirt": Color(0.79, 0.73, 0.61), "stone": Color(0.60, 0.60, 0.58), "water": Color(0.34, 0.44, 0.50)}
	for y in range(map_h):
		for x in range(map_w):
			img.set_pixel(x, y, pal.get(String(_grid[y][x]), Color(0.75, 0.74, 0.68)))
	for b in _bushes:
		var bx := clampi(int(b.x / TS), 0, map_w - 1)
		var by := clampi(int(b.y / TS), 0, map_h - 1)
		img.set_pixel(bx, by, Color(0.45, 0.52, 0.44))
	minimap_tex = ImageTexture.create_from_image(img)


func get_interactables() -> Array:
	return _interactables


func vision_radius() -> float:
	if GameState.current_location != "raid":
		return 99999.0
	var night := 1.0 - clampf(raid_time_left / maxf(1.0, raid_max_time), 0.0, 1.0)
	return lerpf(360.0, 250.0, night)


func sense_radius() -> float:
	# 敛息时神识一并内收（-30%）
	return (560.0 + 40.0 * float(GameState.realm_idx)) * (0.7 if GameState.concealing() else 1.0)


# 神识所及的活物：{node, pos, dist, col, unknown, beast, hostile, visible}
func sensed_combatants() -> Array:
	var res := []
	if not is_instance_valid(player):
		return res
	var pp := player.global_position
	var vr := vision_radius()
	var sr := sense_radius()
	for c in _combatants:
		if not is_instance_valid(c) or c == player or bool(c.get("is_dead")):
			continue
		var cp: Vector2 = (c as Node2D).global_position
		var d := pp.distance_to(cp)
		if d > sr:
			continue
		var stealthy: bool = c.get("is_stealthed") == true
		if stealthy and d > 200.0:
			continue
		var beast: bool = c.get("monster_name") != null
		var unknown := false
		var col := Color(0.78, 0.40, 0.32)
		if beast:
			col = Color(0.86, 0.26, 0.22) if c.get("is_boss") == true else Color(0.80, 0.56, 0.40)
		else:
			var ri := int(c.get("realm_idx"))
			unknown = GameData.realm_major(ri) > GameData.realm_major(GameState.realm_idx)
			col = Color(0.74, 0.30, 0.86) if unknown else GameData.realm_threat_color(ri)
		var hostile := true
		if not beast:
			hostile = c.get("ai_passive") != true
		res.append({"node": c, "pos": cp, "dist": d, "col": col, "unknown": unknown, "beast": beast, "hostile": hostile, "visible": d <= vr})
	return res


func is_in_bush(pos: Vector2) -> bool:
	for b in _bushes:
		if pos.distance_to(b) <= 36.0:
			return true
	return false


func _build_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TS, TS)
	var src := TileSetAtlasSource.new()
	src.texture = AssetDB.tex("tiles/ground_atlas.png")
	src.texture_region_size = Vector2i(TS, TS)
	for r in range(5):
		for c in range(16):
			src.create_tile(Vector2i(c, r))
	ts.add_source(src, 0)
	# 仙城青石板路：384px 贴图切成 8×8 块循环铺
	var pave := TileSetAtlasSource.new()
	pave.texture = AssetDB.tex("tiles/city_pave.png")
	pave.texture_region_size = Vector2i(TS, TS)
	for r in range(8):
		for c in range(8):
			pave.create_tile(Vector2i(c, r))
	ts.add_source(pave, 1)
	# 宗门白玉地砖（8×8）与青云阶（6×9）
	var jade := TileSetAtlasSource.new()
	jade.texture = AssetDB.tex("tiles/sect_jade.png")
	jade.texture_region_size = Vector2i(TS, TS)
	for r in range(8):
		for c in range(8):
			jade.create_tile(Vector2i(c, r))
	ts.add_source(jade, 2)
	var stair := TileSetAtlasSource.new()
	stair.texture = AssetDB.tex("tiles/sect_stairs.png")
	stair.texture_region_size = Vector2i(TS, TS)
	for r in range(9):
		for c in range(6):
			stair.create_tile(Vector2i(c, r))
	ts.add_source(stair, 3)
	# 中轴御道（4×6，竖向无缝）与草坪（8×8）
	var road := TileSetAtlasSource.new()
	road.texture = AssetDB.tex("tiles/sect_road.png")
	road.texture_region_size = Vector2i(TS, TS)
	for r in range(6):
		for c in range(4):
			road.create_tile(Vector2i(c, r))
	ts.add_source(road, 4)
	var lawn := TileSetAtlasSource.new()
	lawn.texture = AssetDB.tex("tiles/sect_lawn.png")
	lawn.texture_region_size = Vector2i(TS, TS)
	for r in range(8):
		for c in range(8):
			lawn.create_tile(Vector2i(c, r))
	ts.add_source(lawn, 5)
	# 外门青石（6）· 灵圃田垄（7）· 夯土（8）· 次峰地砖（9，按峰替换贴图）
	for it in [[6, "tiles/sect_outer.png"], [7, "tiles/sect_field.png"], [8, "tiles/sect_dirt.png"], [9, "tiles/peak_qinglian.png"]]:
		var a := TileSetAtlasSource.new()
		a.texture = AssetDB.tex(String(it[1]))
		a.texture_region_size = Vector2i(TS, TS)
		for r in range(8):
			for c in range(8):
				a.create_tile(Vector2i(c, r))
		ts.add_source(a, int(it[0]))
	return ts


func _clear_stage() -> void:
	tile_layer.clear()
	tile_layer.visible = true
	tile_layer.self_modulate = Color.WHITE
	_landscape = Landscape.new()
	for ch in ysort_layer.get_children():
		ch.queue_free()
	var keep_fx: Variant = fx_mgr.get("_vfx_ground") if fx_mgr != null else null
	for ch in ground_layer.get_children():
		if ch != keep_fx:
			ch.queue_free()
	if fx_mgr != null:
		fx_mgr.clear_all()
	_combatants.clear()
	_interactables.clear()
	_pois.clear()
	_bushes.clear()
	_fireflies.clear()
	extract_hold_progress = 0.0
	active_extract_node = {}
	if _sect_sky != null and is_instance_valid(_sect_sky):
		_sect_sky.queue_free()
	_sect_sky = null
	if _sect_high != null and is_instance_valid(_sect_high):
		_sect_high.queue_free()
	_sect_high = null
	cam.limit_left = -10000000
	cam.limit_top = -10000000
	cam.limit_right = 10000000
	cam.limit_bottom = 10000000
	nearest_prompt = ""
	nearest_target = {}


# ================= 场景一：一阶 · 荒山破屋（洞府安全区） =================

func load_cave() -> void:
	_clear_stage()
	GameState.current_location = "cave"
	map_w = 30
	map_h = 22
	var tier := clampi(GameState.cave_tier, 0, 2) # 四、五阶暂沿用三阶布景
	ambient_mod.color = [Color(0.94, 0.92, 0.88), Color(0.90, 0.94, 0.88), Color(0.88, 0.86, 0.90)][tier]

	_init_grid("grass")
	if tier == 0:
		# 洞府前青石小院与下山泥路
		_fill_rect(11, 7, 19, 12, "stone")
		_fill_rect(14, 12, 16, 21, "dirt")
		_fill_rect(5, 5, 10, 14, "moss")
		_fill_rect(20, 6, 25, 13, "moss")
	elif tier == 1:
		# 竹林深处：苔痕小院、石板小径
		_fill_rect(7, 5, 23, 13, "moss")
		_fill_rect(12, 8, 18, 11, "pave")
		_fill_rect(14, 11, 16, 21, "pave")
	else:
		# 青石满铺的丹院
		_fill_rect(7, 6, 23, 15, "pave")
		_fill_rect(14, 15, 16, 21, "pave")
		_fill_rect(7, 12, 11, 15, "moss")
	# 东侧灵泉小潭
	_fill_rect(21 if tier < 2 else 24, 13 if tier < 2 else 16, 25 if tier < 2 else 27, 16 if tier < 2 else 19, "water")
	_bake_grid_to_tilemap()
	_landscape.plate(self, "garden_%d" % tier)
	_build_border_colliders()

	var med_pos := Vector2(15 * TS, 9.6 * TS)
	var stash_pos := Vector2(12.2 * TS, 8.8 * TS)
	var dummy_pos := Vector2(18.2 * TS, 11.2 * TS)
	var keep_out := Rect2i(10, 4, 11, 16) # 不在这片里随机种树

	if tier == 0:
		# 一阶 · 荒山破屋
		var cot_pos := Vector2(15 * TS, 7.2 * TS)
		_spawn_static_prop("world/b-cottage-ruin.png", cot_pos, 0.78, Vector2(96, 36), true)
		_add_warm_light(cot_pos + Vector2(-42, -32), Color(1.0, 0.72, 0.36), 0.95, 1.8)
		_add_warm_light(cot_pos + Vector2(42, -32), Color(1.0, 0.72, 0.36), 0.95, 1.8)
		# 破旧丹炉（预示二阶洞府置业目标）
		var fur_pos := Vector2(18.0 * TS, 8.9 * TS)
		_spawn_static_prop("world/furnace.png", fur_pos, 0.42, Vector2(34, 20), true)
		_interactables.append({"kind": "furnace_preview", "pos": fur_pos, "radius": 56.0,
			"prompt": "[E] 残裂丹炉（二阶洞府·翠竹小筑解锁地火炼丹）"})
	elif tier == 1:
		# 二阶 · 翠竹小筑：竹舍 + 石灯 + 两垄药圃 + 凡火丹炉
		var hp := Vector2(15 * TS, 7.6 * TS)
		_spawn_static_prop("world/cave/bamboo_house.png", hp, 1.0, Vector2(220, 50), true)
		_add_warm_light(hp + Vector2(0, -110), Color(1.0, 0.76, 0.42), 1.0, 2.0)
		for lx in [12.4, 17.6]:
			_spawn_static_prop("world/cave/stone_lantern.png", Vector2(lx * TS, 11.2 * TS), 1.0, Vector2(30, 16), true)
			_add_warm_light(Vector2(lx * TS, 10.0 * TS), Color(1.0, 0.80, 0.46), 0.85, 1.3)
		for px in [9.0, 11.2]:
			_spawn_static_prop("world/cave/herb_plot.png", Vector2(px * TS, 10.4 * TS), 1.0, Vector2(80, 30), true)
		for fx in [8.6, 10.8]:
			_spawn_static_prop("world/cave/fence.png", Vector2(fx * TS, 12.0 * TS), 1.0, Vector2(100, 14), true)
		_add_warm_light(Vector2(10.1 * TS, 9.8 * TS), Color(0.55, 1.0, 0.70), 0.6, 1.5)
		_interactables.append({"kind": "herb_preview", "pos": Vector2(10.1 * TS, 10.9 * TS), "radius": 70.0,
			"prompt": "[E] 聚灵药圃 · 两垄（播种灵草将于 M2c 开放）"})
		var fur2 := Vector2(19.2 * TS, 9.2 * TS)
		_spawn_static_prop("world/cave/furnace_small.png", fur2, 1.0, Vector2(40, 20), true)
		_add_warm_light(fur2 + Vector2(0, -20), Color(1.0, 0.58, 0.30), 0.9, 1.2)
		_interactables.append({"kind": "furnace_preview", "pos": fur2, "radius": 60.0,
			"prompt": "[E] 凡火丹炉（开炉炼丹将于 M2c 开放）"})
		stash_pos = Vector2(12.0 * TS, 8.9 * TS)
		dummy_pos = Vector2(19.4 * TS, 11.8 * TS)
		keep_out = Rect2i(7, 4, 17, 16)
	else:
		# 三阶 · 青石丹院：粉墙青瓦院落 + 地火丹房 + 洗炼台 + 四垄药圃
		var hp3 := Vector2(15 * TS, 7.8 * TS)
		_spawn_static_prop("world/cave/court_house.png", hp3, 1.0, Vector2(300, 60), true)
		_add_warm_light(hp3 + Vector2(-70, -80), Color(1.0, 0.70, 0.40), 0.9, 1.6)
		_add_warm_light(hp3 + Vector2(70, -80), Color(1.0, 0.70, 0.40), 0.9, 1.6)
		for wx in [6.2, 23.8]:
			_spawn_static_prop("world/cave/wall_white.png", Vector2(wx * TS, 6.6 * TS), 1.0, Vector2(280, 40), true)
		var dan := Vector2(21.0 * TS, 11.6 * TS)
		_spawn_static_prop("world/cave/danfang.png", dan, 1.0, Vector2(150, 40), true)
		_add_warm_light(dan + Vector2(0, -40), Color(1.0, 0.50, 0.24), 1.3, 2.0)
		_interactables.append({"kind": "furnace_preview", "pos": dan + Vector2(0, 20), "radius": 80.0,
			"prompt": "[E] 地火丹房（地火炼丹将于 M2c 开放）"})
		var ref := Vector2(9.0 * TS, 10.0 * TS)
		_spawn_static_prop("world/cave/refine_table.png", ref, 1.0, Vector2(80, 24), true)
		_add_warm_light(ref + Vector2(0, -50), Color(0.45, 0.90, 1.0), 0.9, 1.4)
		_interactables.append({"kind": "refine_preview", "pos": ref + Vector2(0, 16), "radius": 66.0,
			"prompt": "[E] 洗炼台（词条洗炼 · 祭炼将于 M2c 开放）"})
		for pp in [Vector2(8.4, 13.4), Vector2(10.5, 13.4), Vector2(8.4, 15.2), Vector2(10.5, 15.2)]:
			_spawn_static_prop("world/cave/herb_plot.png", pp * TS, 1.0, Vector2(80, 30), true)
		_add_warm_light(Vector2(9.4 * TS, 13.6 * TS), Color(0.55, 1.0, 0.70), 0.7, 1.8)
		_interactables.append({"kind": "herb_preview", "pos": Vector2(12.0 * TS, 14.4 * TS), "radius": 80.0,
			"prompt": "[E] 聚灵药圃 · 四垄（播种灵草将于 M2c 开放）"})
		for lx in [13.4, 16.6]:
			_spawn_static_prop("world/cave/stone_lantern.png", Vector2(lx * TS, 14.6 * TS), 1.0, Vector2(30, 16), true)
			_add_warm_light(Vector2(lx * TS, 13.4 * TS), Color(1.0, 0.80, 0.46), 0.85, 1.3)
		med_pos = Vector2(15 * TS, 10.2 * TS)
		stash_pos = Vector2(12.0 * TS, 9.4 * TS)
		dummy_pos = Vector2(18.0 * TS, 13.2 * TS)
		keep_out = Rect2i(6, 4, 19, 16)

	# 打坐蒲团 / 入定调息点
	_spawn_meditation_mat(med_pos)
	_interactables.append({"kind": "meditate", "pos": med_pos, "radius": 58.0,
		"prompt": "[E] 蒲团打坐 · 功法参悟 / 切心法 / 冲击境界"})
	# 洞府储物箱
	_spawn_static_prop("world/o-crates.png", stash_pos, 1.0, Vector2(30, 18), false)
	_interactables.append({"kind": "stash", "pos": stash_pos, "radius": 56.0,
		"prompt": "[E] 洞府储物木箱（存放功法与灵材）"})
	# 试剑木人桩
	var dummy := PracticeDummy.new()
	ysort_layer.add_child(dummy)
	dummy.setup_dummy(self, fx_mgr, dummy_pos)
	_combatants.append(dummy)

	# 南侧出山石碑路牌（打开水墨舆图）
	var exit_pos := Vector2(15 * TS, 18.2 * TS)
	_spawn_static_prop("world/o-stele.png", exit_pos + Vector2(54, 0), 0.95, Vector2(26, 16), false)
	_spawn_static_prop("world/o-slamp.png", exit_pos + Vector2(-54, 0), 0.90, Vector2(20, 14), true)
	_add_warm_light(exit_pos + Vector2(-54, -52), Color(1.0, 0.78, 0.42), 0.85, 1.6)
	_interactables.append({"kind": "exit_cave", "pos": exit_pos, "radius": 78.0,
		"prompt": "[E] 出门远行 · 展开舆图（或按 M）"})

	# 四周林木：荒山古松 / 翠竹成海 / 丹院松竹相间
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261211
	var bamboo_ratio: float = [0.35, 0.85, 0.5][tier]
	for ty in range(1, map_h - 1):
		for tx in range(1, map_w - 1):
			if keep_out.has_point(Vector2i(tx, ty)):
				continue
			if _grid[ty][tx] == "water":
				continue
			var p := Vector2((tx + 0.5) * TS, (ty + 0.85) * TS)
			var r := rng.randf()
			var tree_tex := "world/o-bamboo.png" if rng.randf() < bamboo_ratio else "world/o-pine.png"
			if tx <= 3 or tx >= map_w - 4 or ty <= 3:
				if r < 0.58:
					_spawn_static_prop(tree_tex, p, rng.randf_range(0.88, 1.05), Vector2(26, 16), true)
			elif r < 0.14:
				_spawn_static_prop(tree_tex, p, 0.92, Vector2(24, 14), true)
			elif r < 0.22:
				_spawn_static_prop("world/o-rock.png" if rng.randf() < 0.7 else "world/o-bush.png", p, 0.95, Vector2(22, 14), false)
			elif tier >= 1 and r < 0.28:
				_spawn_static_prop("world/d-flowers.png", p, 0.9, Vector2.ZERO, false)

	_spawn_player(med_pos + Vector2(0, 1.6 * TS))
	_spawn_fireflies([24, 34, 28][tier], [Color(0.75, 0.95, 0.68), Color(0.70, 1.0, 0.72), Color(1.0, 0.82, 0.50)][tier])


# ================= 场景三：青阳城 · 仙城坊市（城中禁斗） =================

const CITY_WALKER_LINES := [
	"听说万宝楼又压价收妖丹了。", "黑风林最近不太平……", "好东西？都在宗门库里锁着呢。",
	"今年灵谷收成不错。", "城外有位前辈突破筑基，天现异象！", "茶楼说书的又在吹牛了。",
	"悬赏榜换新了，赏银不少。", "御风诀？万宝楼偶尔有卖。",
]


func _city_prop(rel: String, tx: float, ty: float, col_w: float, col_h: float, solid := true, sc := 1.0) -> Node2D:
	return _spawn_static_prop("world/city/" + rel, Vector2(tx * TS, ty * TS), sc, Vector2(col_w, col_h), solid)


func _city_spot(kind: String, tx: float, ty: float, prompt: String, extra := {}) -> void:
	var it := {"kind": kind, "pos": Vector2(tx * TS, ty * TS), "radius": 70.0, "prompt": prompt}
	it.merge(extra)
	_interactables.append(it)


func _city_npc(outfit: String, tint: Color, pts: Array, lines: Array, title := "", spd := 46.0) -> TownNPC:
	var r: Array[Vector2] = []
	for p in pts:
		r.append(Vector2(p) * TS)
	var n := TownNPC.new()
	ysort_layer.add_child(n)
	n.setup(self, outfit, tint, r, lines, title, spd)
	return n


var _tea_idx := 0


# 听雨茶楼：每次打听轮换一条消息（行情 / 悬赏 / 通缉 / 宗门风声）
func _tea_gossip() -> void:
	GameState.refresh_market()
	GameState.refresh_bounties()
	var pool: Array[String] = [GameState.market_rumor().replace("近日行情：", "茶客议论行情：")]
	if not GameState.bounties.is_empty():
		var b: Dictionary = GameState.bounties[randi() % GameState.bounties.size()]
		pool.append("邻桌低语：「%s」%s，在黑风林一带出没，赏银 %d。" % [b["name"], b.get("faction", "散修"), int(b["reward"])])
	if GameState.sin >= 3:
		pool.append("说书人瞥了你一眼：「近来有人在林中滥杀，悬赏已涨到 %d 灵石……」" % GameState.wanted_reward())
	pool.append("老茶客：「真想要好东西？得入宗门，攒贡献换。」")
	pool.append("说书人：「遁法练得精，往返黑风林能省好几日命火。」")
	pool.append("跑堂：「牙行新挂了翠竹小筑，打坐收益高三成。」")
	var msg: String = pool[_tea_idx % pool.size()]
	_tea_idx += 1
	GameState.toast_requested.emit(msg, Color(0.95, 0.86, 0.62))
	if is_instance_valid(player):
		fx_mgr.spawn_float_text(player.global_position + Vector2(0, -60), "品茶一盏", Color(0.80, 0.92, 0.70))

func load_city() -> void:
	_clear_stage()
	GameState.current_location = "city"
	map_w = 48
	map_h = 38
	ambient_mod.color = Color(0.74, 0.72, 0.82) # 暮色，让灯笼的暖光透出来
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = map_w * TS
	cam.limit_bottom = map_h * TS

	# 城内满铺青石板，只在河岸与古树下留几片草地花圃
	_init_grid("pave")
	_fill_rect(0, 0, 47, 5, "moss")         # 城墙外林带
	_fill_rect(5, 7, 11, 37, "grass")       # 玉带河两岸
	_fill_rect(7, 7, 9, 37, "water")        # 城西玉带河
	_fill_rect(5, 17, 11, 20, "pave")       # 长街过河
	_fill_rect(7, 17, 9, 17, "water")       # 桥栏两侧仍是水
	_fill_rect(7, 20, 9, 20, "water")
	_fill_rect(39, 9, 45, 13, "moss")       # 古槐花圃
	_fill_rect(33, 31, 39, 35, "moss")
	_fill_rect(16, 31, 19, 34, "moss")
	_bake_grid_to_tilemap()
	tile_layer.self_modulate = Color(0.83, 0.89, 0.97)
	_build_border_colliders()
	_build_water_colliders()
	var canal := Sprite2D.new()
	canal.name = "PaintedCanal"
	canal.texture = AssetDB.tex("world/land/canal.png")
	canal.position = Vector2(5.0 * TS, 7.0 * TS)
	canal.centered = false
	canal.scale = Vector2(2.0, 2.0)
	canal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var water_mat := ShaderMaterial.new()
	water_mat.shader = preload("res://scripts/land_water.gdshader")
	canal.material = water_mat
	ground_layer.add_child(canal)

	# 北城墙与城门（城门即出城口）
	var wall_base := 6.3
	_city_prop("gate.png", 24.0, wall_base, 380, 90)
	for wx in [-1.4, 7.9, 15.8, 32.2, 40.1, 49.4]:
		_city_prop("wall.png", wx, wall_base, 448, 90)
	_add_warm_light(Vector2(22.0 * TS, 4.2 * TS), Color(1.0, 0.55, 0.32), 1.0, 1.5)
	_add_warm_light(Vector2(26.0 * TS, 4.2 * TS), Color(1.0, 0.55, 0.32), 1.0, 1.5)
	var back_days := GameState.travel_days(float(GameData.LOCATIONS["qingyang"]["dist"]))
	_city_spot("city_gate", 24.0, 7.0, "[E] 出城 · 返程回洞府（%d 日）" % back_days, {"radius": 90.0})
	# 城墙外露出的松林梢
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261212
	for i in range(16):
		var px := rng.randf_range(1.0, 46.0)
		if absf(px - 24.0) < 4.5:
			continue
		_spawn_static_prop("world/o-pine.png", Vector2(px * TS, rng.randf_range(2.6, 3.4) * TS), rng.randf_range(0.9, 1.1), Vector2.ZERO, false)

	# 中心广场：八卦石盘 + 青铜大鼎 + 幡旗
	var plaza := Sprite2D.new()
	plaza.texture = AssetDB.tex("world/city/plaza.png")
	plaza.position = Vector2(24.0 * TS, 17.0 * TS)
	ground_layer.add_child(plaza)
	_city_prop("ding.png", 24.0, 17.6, 60, 26)
	_add_warm_light(Vector2(24.0 * TS, 16.2 * TS), Color(1.0, 0.70, 0.40), 0.7, 1.4)
	_city_prop("banner.png", 20.2, 13.4, 22, 14)
	_city_prop("banner.png", 27.8, 13.4, 22, 14)
	# 悬赏告示板（广场东北角）
	_city_prop("board.png", 29.0, 14.6, 120, 30)
	_city_spot("city_board", 29.0, 15.2, "[E] 悬赏榜 · 揭榜缉凶")

	# 长街北侧三家：听雨茶楼 / 万宝楼 / 牙行
	_city_prop("tea.png", 14.0, 16.4, 250, 70)
	_add_warm_light(Vector2(14.0 * TS, 14.6 * TS), Color(1.0, 0.72, 0.40), 1.0, 2.0)
	_city_spot("city_tea", 14.0, 17.0, "[E] 听雨茶楼 · 打听消息")
	_city_prop("wanbao.png", 34.0, 16.4, 320, 80)
	_add_warm_light(Vector2(34.0 * TS, 15.6 * TS), Color(1.0, 0.76, 0.42), 1.25, 2.4)
	_add_warm_light(Vector2(34.0 * TS, 11.0 * TS), Color(1.0, 0.50, 0.30), 0.8, 2.0)
	_city_spot("city_market", 34.0, 17.0, "[E] 万宝楼 · 买卖灵材丹符", {"radius": 80.0})
	_city_prop("yahang.png", 42.6, 16.4, 240, 60)
	_add_warm_light(Vector2(42.6 * TS, 15.2 * TS), Color(1.0, 0.74, 0.42), 0.9, 1.8)
	_city_spot("city_house", 42.6, 17.0, "[E] 牙行 · 置办洞府")

	# 城西玉带河与石拱桥
	var bridge := Sprite2D.new()
	bridge.texture = AssetDB.tex("world/city/bridge.png")
	bridge.position = Vector2(8.0 * TS, 18.9 * TS)
	ground_layer.add_child(bridge)
	for wy in [10.0, 14.5, 23.5, 28.0, 33.0]:
		_city_prop("willow.png", 10.6, wy, 30, 16)
	for wy in [12.0, 25.5, 31.0]:
		_city_prop("willow.png", 5.6, wy, 30, 16)

	# 御道两侧摊位
	_city_prop("stall_pill.png", 19.4, 24.4, 120, 34)
	_city_prop("stall_tal.png", 28.6, 24.4, 110, 34)
	_city_spot("city_market", 19.4, 25.1, "[E] 丹药摊 · 看看货色")
	_city_spot("city_market", 28.6, 25.1, "[E] 符箓摊 · 看看货色")
	_spawn_static_prop("world/o-table.png", Vector2(19.4 * TS, 30.0 * TS), 1.0, Vector2(70, 26), true)
	_spawn_static_prop("world/o-jars.png", Vector2(18.2 * TS, 30.4 * TS), 1.0, Vector2(50, 20), true)
	_spawn_static_prop("world/o-crates.png", Vector2(29.0 * TS, 30.2 * TS), 1.0, Vector2(60, 24), true)

	# 民宅
	_city_prop("house_b.png", 4.2, 16.4, 230, 60)
	_city_prop("house_a.png", 4.0, 34.6, 270, 60)
	_city_prop("house_a.png", 14.2, 27.6, 270, 60)
	_city_prop("house_b.png", 14.4, 35.8, 230, 60)
	_city_prop("house_b.png", 34.2, 27.4, 230, 60)
	_city_prop("house_a.png", 42.6, 27.6, 270, 60)
	_city_prop("house_b.png", 43.0, 35.8, 230, 60)
	_city_prop("tree.png", 41.6, 11.6, 70, 30)
	_city_prop("tree.png", 36.2, 34.2, 70, 30)
	_city_prop("house_a.png", 14.6, 10.0, 270, 60)

	# 花圃与河岸点缀
	var drng := RandomNumberGenerator.new()
	drng.seed = 77
	for ty in range(7, map_h - 1):
		for tx in range(1, map_w - 1):
			var g: String = _grid[ty][tx]
			if g != "grass" and g != "moss":
				continue
			if ty >= 16 and ty <= 21:
				continue
			var pr := drng.randf()
			var dp := Vector2((tx + drng.randf_range(0.2, 0.8)) * TS, (ty + drng.randf_range(0.5, 0.95)) * TS)
			if pr < 0.16:
				_spawn_static_prop("world/d-flowers.png", dp, 0.9, Vector2.ZERO, false)
			elif pr < 0.22:
				_spawn_static_prop("world/o-bush.png", dp, 0.8, Vector2(20, 12), true)
			elif pr < 0.25:
				_spawn_static_prop("world/o-rock.png", dp, 0.8, Vector2(18, 12), true)

	# 红灯笼沿街
	for ly in [9.0, 12.5, 22.5, 27.0, 31.5, 35.5]:
		for lx in [20.3, 27.7]:
			_city_prop("lantern.png", lx, ly, 14, 10)
			_add_warm_light(Vector2(lx * TS + 12.0, (ly - 1.9) * TS), Color(1.0, 0.52, 0.30), 0.85, 1.1)
	for lx in [3.0, 12.0, 31.0, 39.0, 45.0]:
		_city_prop("lantern.png", lx, 21.2, 14, 10)
		_add_warm_light(Vector2(lx * TS + 12.0, 19.3 * TS), Color(1.0, 0.52, 0.30), 0.85, 1.1)

	# 行人 / 掌柜 / 守卫
	var outfits := ["", "-jianpao", "-mosui", "-qingnang", "-xuan", "-zixiao"]
	var tints := [Color.WHITE, Color(0.92, 0.95, 1.0), Color(1.0, 0.94, 0.88), Color(0.95, 1.0, 0.94)]
	var walker_lines: Array = CITY_WALKER_LINES.duplicate()
	if GameState.sin >= 3:
		walker_lines.append("那人……是不是榜上通缉的那个？")
		walker_lines.append("离他远点，听说手上沾了不少血。")
	var routes := [
		[Vector2(22.4, 8.5), Vector2(22.4, 21.5), Vector2(22.6, 36.0)],
		[Vector2(25.6, 36.0), Vector2(25.6, 22.0), Vector2(25.4, 8.6)],
		[Vector2(2.5, 18.3), Vector2(20.0, 18.3), Vector2(45.5, 18.3)],
		[Vector2(45.0, 19.6), Vector2(30.0, 19.6), Vector2(3.0, 19.6)],
		[Vector2(19.0, 14.5), Vector2(29.0, 14.0), Vector2(29.5, 20.2), Vector2(19.0, 20.4)],
		[Vector2(23.0, 25.0), Vector2(23.4, 32.0)],
		[Vector2(31.0, 18.6), Vector2(40.0, 18.6)],
		[Vector2(12.5, 19.0), Vector2(18.0, 19.0)],
		[Vector2(26.0, 28.0), Vector2(25.0, 34.0)],
		[Vector2(20.5, 16.0), Vector2(27.5, 16.0)],
	]
	for i in range(routes.size()):
		_city_npc(outfits[i % outfits.size()], tints[i % tints.size()], routes[i], walker_lines, "", randf_range(38.0, 56.0))
	_city_npc("-qingnang", Color.WHITE, [Vector2(32.6, 17.6)], ["客官，新到的血灵芝，瞧瞧？", "好东西？好东西都在宗门里头喽。", "收妖丹、收灵草，价钱公道！"], "万宝楼伙计")
	_city_npc("-xuan", Color(1.0, 0.95, 0.88), [Vector2(41.0, 17.6)], ["翠竹小筑，灵脉虽薄胜在清净。", "换个好洞府，打坐都快三分！"], "牙人")
	_city_npc("-mosui", Color(0.95, 0.92, 0.9), [Vector2(15.6, 17.6)], ["话说那黑风林里，夜半古阵自明……", "且听下回分解！", "客官里边请，新茶刚沏。"], "说书先生")
	_city_npc("-zhuji", Color(0.9, 0.9, 0.95), [Vector2(21.6, 7.6)], ["城中禁斗，违者重罚！", "出城往东七百里便是黑风林。"], "守城卫")
	_city_npc("-zhuji", Color(0.9, 0.9, 0.95), [Vector2(26.4, 7.6)], ["城中禁斗，违者重罚！", "近日有魔修出没，多加小心。"], "守城卫")
	_city_npc("-jianpao", Color.WHITE, [Vector2(20.8, 25.2)], ["回元丹、聚灵丹，凡品也是丹！"], "丹药贩")
	_city_npc("-xuan", Color(1.0, 0.97, 0.9), [Vector2(30.0, 25.2)], ["金刚符、敛息符，防身必备。"], "符箓贩")

	_spawn_player(Vector2(24.0 * TS, 8.4 * TS))
	_spawn_fireflies(30, Color(1.0, 0.78, 0.46))


# ================= 场景四：凌霄宗 · 云海仙山（宗门禁斗） =================
var _sect_sky: Node2D   # 云海背景层（压在地砖之下）
var _sect_low: SectFX
var _sect_high: SectFX

const SECT_DISCIPLE_LINES := [
	"今日又是练剑的一天。", "听说真传师兄一剑劈开了云海！", "御剑飞行真快啊……",
	"黑风林的狼王，谁去收拾？", "藏经阁的《青莲剑域》，好想要。", "师妹，一起去喂仙鹤吗？",
	"任务堂又贴新任务了。", "筑基之后就能御剑了，再忍忍。",
]
const CLOUDSEA_SHADER := "shader_type canvas_item;
uniform vec2 drift = vec2(0.010, 0.003);
void fragment() {
	vec4 a = texture(TEXTURE, UV + TIME * drift);
	vec4 b = texture(TEXTURE, UV * 0.61 + vec2(0.37, 0.11) - TIME * drift * 0.55);
	COLOR = mix(a, b, 0.38);
}"


func _sect_prop(rel: String, tx: float, ty: float, col_w: float, col_h: float, solid := true, sc := 1.0) -> Node2D:
	return _spawn_static_prop("world/sect/" + rel, Vector2(tx * TS, ty * TS), sc, Vector2(col_w, col_h), solid)


func _sky_sprite(rel: String, tx: float, ty: float, sc := 1.0, flip := false) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = AssetDB.tex("world/sect/" + rel)
	sp.position = Vector2(tx * TS, ty * TS)
	sp.scale = Vector2(sc, sc)
	sp.flip_h = flip
	_sect_sky.add_child(sp)
	return sp


func _block(px_rect: Rect2) -> void:
	var sb := StaticBody2D.new()
	sb.collision_layer = 1
	sb.position = px_rect.get_center()
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = px_rect.size
	cs.shape = rs
	sb.add_child(cs)
	ysort_layer.add_child(sb)


# 云海虚空不可走：同一行连续的虚空格合并成一个碰撞体
func _build_void_colliders() -> void:
	for y in range(map_h):
		var x := 0
		while x < map_w:
			if _grid[y][x] == "void":
				var x0 := x
				while x < map_w and _grid[y][x] == "void":
					x += 1
				_block(Rect2(x0 * TS + 3, y * TS + 3, (x - x0) * TS - 6, TS - 6))
			else:
				x += 1


# 地台下沿挂一排悬崖山体（参差错落），侧沿与上沿描一道亮边
func _build_terrace_edges() -> void:
	var cliff := AssetDB.tex("world/sect/cliff.png")
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for y in range(map_h - 1):
		var x := 0
		while x < map_w:
			if _grid[y][x] != "void" and _grid[y][x] != "deck" and _grid[y + 1][x] == "void":
				var x0 := x
				while x < map_w and _grid[y][x] != "void" and _grid[y][x] != "deck" and _grid[y + 1][x] == "void":
					x += 1
				var px := x0 * TS + 10.0
				while px < x * TS - 10.0 and cliff != null:
					var sp := Sprite2D.new()
					sp.texture = cliff
					sp.centered = false
					sp.flip_h = rng.randf() < 0.5
					var sc := rng.randf_range(0.8, 1.05)
					sp.scale = Vector2(sc, sc)
					sp.position = Vector2(px - 30.0, (y + 1) * TS - 30.0)
					_sect_sky.add_child(sp)
					px += cliff.get_width() * sc * 0.62
			else:
				x += 1


const SWAY_SHADER := "shader_type canvas_item;
uniform float amp = 1.6;
uniform float speed = 1.2;
uniform bool hang = false;
void vertex() {
	float ph = MODEL_MATRIX[3].x * 0.013 + MODEL_MATRIX[3].y * 0.007;
	float k = hang ? UV.y * 0.6 + 0.4 * (1.0 - UV.y) : (1.0 - UV.y);
	VERTEX.x += sin(TIME * speed + ph) * amp * k * k;
}"
var _sway_mat: ShaderMaterial
var _hang_mat: ShaderMaterial
var _sect_ground: SectFX


# 树木 / 幡旗随风轻摆（顶点着色器按高度错切，相位取自世界坐标）
func _sway(root: Node2D, hang := false) -> void:
	if _sway_mat == null:
		var sh := Shader.new()
		sh.code = SWAY_SHADER
		_sway_mat = ShaderMaterial.new()
		_sway_mat.shader = sh
		_hang_mat = ShaderMaterial.new()
		_hang_mat.shader = sh
		_hang_mat.set_shader_parameter("hang", true)
		_hang_mat.set_shader_parameter("amp", 2.4)
		_hang_mat.set_shader_parameter("speed", 1.9)
	for ch in root.get_children():
		if ch is Sprite2D:
			(ch as Sprite2D).material = _hang_mat if hang else _sway_mat


func _tree(rel: String, tx: float, ty: float, flip := false) -> void:
	var r := _sect_prop(rel, tx, ty, 40, 20)
	_sway(r)
	if flip:
		for ch in r.get_children():
			if ch is Sprite2D:
				(ch as Sprite2D).flip_h = true


func _banner(tx: float, ty: float) -> void:
	_sway(_sect_prop("banner.png", tx, ty, 24, 16), true)


func _lamp(tx: float, ty: float) -> void:
	_sect_prop("lamp.png", tx, ty, 22, 14)
	_add_warm_light(Vector2(tx * TS, (ty - 2.0) * TS), Color(1.0, 0.88, 0.58), 0.75, 1.1)


# 池边立鹤（四帧：站立 / 低头 / 啄食 / 抬头）
func _stand_crane(tx: float, ty: float, flip := false) -> void:
	var tex := AssetDB.tex("world/sect/crane_stand.png")
	if tex == null:
		return
	var root := Node2D.new()
	root.position = Vector2(tx * TS, ty * TS)
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.hframes = 4
	sp.flip_h = flip
	sp.position = Vector2(0, -tex.get_height() * 0.5 + 3.0)
	root.add_child(sp)
	ysort_layer.add_child(root)
	_sect_ground.add_stander(sp)


# 镜像对称摆放：以中轴（默认 x=30）为界，左右各放一个
func _pair(fn: Callable, dx: float, ty: float) -> void:
	fn.call(_axis - dx, ty)
	fn.call(_axis + dx, ty)


func _is_terrace(k: String) -> bool:
	return k == "jade" or k == "road" or k == "lawn" or k == "outer" or k == "field" or k == "sdirt" or k == "peak"


# 汉白玉栏杆：地台临空的前沿 / 后沿铺正面栏板（按望柱间距截取，居中），侧沿画扶手与望柱
func _build_balustrades() -> void:
	var tex := AssetDB.tex("world/sect/balustrade.png")
	if tex == null:
		return
	var tw := float(tex.get_width())
	var post_w := 16.0
	var bay := (tw - post_w) / 4.0
	for y in range(1, map_h - 1):
		for front in [true, false]:
			var x := 0
			while x < map_w:
				var ny: int = y + 1 if front else y - 1
				if _is_terrace(_grid[y][x]) and _grid[ny][x] == "void":
					var x0 := x
					while x < map_w and _is_terrace(_grid[y][x]) and _grid[ny][x] == "void":
						x += 1
					var run := float(x - x0) * TS - 8.0
					var k := int(floor((run - post_w) / bay))
					if k < 1:
						continue
					var seg_len := k * bay + post_w
					var px := x0 * TS + 4.0 + (run - seg_len) * 0.5
					var by := (y + 1) * TS + 2.0 if front else y * TS + 10.0
					var left := seg_len
					while left > 1.0:
						var wseg := minf(left, tw)
						# 截取时保留到最近的望柱
						if wseg < tw:
							wseg = floor((wseg - post_w) / bay) * bay + post_w
						var sp := Sprite2D.new()
						sp.texture = tex
						sp.centered = false
						sp.region_enabled = true
						sp.region_rect = Rect2(0, 0, wseg, tex.get_height())
						sp.offset = Vector2(0, -tex.get_height())
						sp.position = Vector2(round(px), by)
						ysort_layer.add_child(sp)
						px += wseg - post_w
						left -= wseg - post_w
						if left <= post_w + 1.0:
							break
				else:
					x += 1
	# 侧沿（含云阶两侧）
	for x in range(1, map_w - 1):
		for side in [-1, 1]:
			var y := 0
			while y < map_h:
				var k2: String = _grid[y][x]
				if (_is_terrace(k2) or k2 == "stair") and _grid[y][x + side] == "void":
					var y0 := y
					while y < map_h and (_is_terrace(_grid[y][x]) or _grid[y][x] == "stair") and _grid[y][x + side] == "void":
						y += 1
					var rx := x * TS + (5.0 if side < 0 else TS - 5.0)
					_sect_ground.add_rail(rx, y0 * TS, y * TS)
				else:
					y += 1


func _lawn(x0: int, y0: int, x1: int, y1: int) -> void:
	_fill_rect(x0, y0, x1, y1, "lawn")
	_sect_ground.add_curb(Rect2(x0 * TS, y0 * TS, (x1 - x0 + 1) * TS, (y1 - y0 + 1) * TS))


# 宗门三类场景（外门区 / 凌霄主峰 / 十一次峰模板）的具体布置在 sect_scenes.gd；
# 这里只负责分派，以及三者共用的地基、云海、栏杆与动态层。
var _axis := 30.0
var _sect_spinners: Array[Node2D] = []
var _sect_scenes: SectScenes


func load_sect(area := "outer", via_portal := false) -> void:
	if _sect_scenes == null:
		_sect_scenes = SectScenes.new(self)
	if area != "outer" and area != "main" and not GameData.SECT_PEAKS.has(area):
		area = "outer"
	GameState.sect_area = area
	if area == "outer":
		_sect_scenes.load_outer(via_portal)
	elif area == "main":
		_sect_scenes.load_main()
	else:
		_sect_scenes.load_peak(area)


# 第一步：清场、定尺寸、准备地面装饰层，网格全部置为云海虚空
func sect_begin(mw: int, mh: int, ambient: Color) -> Vector2:
	_clear_stage()
	_sect_spinners.clear()
	GameState.current_location = "sect"
	map_w = mw
	map_h = mh
	_axis = 30.0
	var mpx := Vector2(map_w * TS, map_h * TS)
	ambient_mod.color = ambient
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(mpx.x)
	cam.limit_bottom = int(mpx.y)
	_sect_ground = SectFX.new()
	_sect_ground.setup_ground(self, mpx)
	_init_grid("void")
	return mpx


# 第二步（网格填好之后）：铺砖、碰撞、云海背景、悬崖与汉白玉栏杆
func sect_build_base(mpx: Vector2) -> void:
	_bake_grid_to_tilemap()
	tile_layer.self_modulate = Color(0.85, 0.91, 0.96)
	_build_border_colliders()
	_build_void_colliders()
	_sect_sky = Node2D.new()
	add_child(_sect_sky)
	move_child(_sect_sky, 0)
	var sea := Sprite2D.new()
	sea.texture = AssetDB.tex("world/sect/cloudsea.png")
	sea.centered = false
	sea.region_enabled = true
	sea.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	sea.region_rect = Rect2(0, 0, mpx.x + 800.0, mpx.y + 800.0)
	sea.position = Vector2(-400, -400)
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = CLOUDSEA_SHADER
	sm.shader = sh
	sea.material = sm
	_sect_sky.add_child(sea)
	_build_terrace_edges()
	_sect_low = SectFX.new()
	_sect_low.setup(self, mpx, false)
	_sect_sky.add_child(_sect_low)
	ground_layer.add_child(_sect_ground)
	_build_balustrades()


# 第三步（布置完之后）：头顶云团与天光、旋转法阵、玩家与光点
func sect_finish(mpx: Vector2, rays: Array, spawn_tile: Vector2, fly_col: Color) -> void:
	_sect_high = SectFX.new()
	_sect_high.z_index = 50
	_sect_high.setup(self, mpx, true)
	add_child(_sect_high)
	for s in _sect_spinners:
		_sect_high.add_spinner(s, 0.12)
	for r in rays:
		_sect_high.add_ray(Vector2(float(r[0]) * TS, float(r[1]) * TS), float(r[2]), float(r[3]) * TS)
	_spawn_player(spawn_tile * TS)
	_spawn_fireflies(60, fly_col)


# 次峰地砖随峰替换（tileset 第 9 号图源）
func set_peak_tiles(id: String) -> void:
	var src := tile_layer.tile_set.get_source(9) as TileSetAtlasSource
	var tex := AssetDB.tex("tiles/peak_%s.png" % id)
	if src != null and tex != null:
		src.texture = tex


var _peak_tea_idx := 0


func _peak_gossip() -> void:
	var lines: Array = GameData.SECT_PEAKS[GameState.sect_area]["gossip"] if GameData.SECT_PEAKS.has(GameState.sect_area) else []
	if lines.is_empty():
		return
	GameState.toast_requested.emit("茶寮闲谈：" + String(lines[_peak_tea_idx % lines.size()]), Color(0.86, 0.92, 0.80))
	_peak_tea_idx += 1


# ================= 外门大比 · 擂台（一对一，点到为止） =================
var _duel_over := false
var _duel_foe: CultivatorActor

const DUEL_CHEERS := ["好剑！", "上啊！", "稳住！", "这一招漂亮！", "认输吧！", "再来！"]


func load_duel(foe_name: String, foe_realm: int, round_title: String) -> void:
	var mpx := sect_begin(30, 20, Color(1.0, 0.97, 0.93))
	GameState.current_location = "duel"
	_axis = 15.0
	_duel_over = false
	# 规划：中央白玉擂台，东西两座看台以云海隔开，北面裁判长老
	_fill_rect(9, 5, 20, 14, "jade")      # 擂台
	_fill_rect(2, 7, 5, 12, "outer")      # 西看台
	_fill_rect(24, 7, 27, 12, "outer")    # 东看台
	sect_build_base(mpx)
	var arr := Sprite2D.new()
	arr.texture = AssetDB.tex("world/sect/array.png")
	arr.position = Vector2(15.0 * TS, 10.0 * TS)
	arr.scale = Vector2(0.9, 0.9)
	arr.modulate = Color(1, 1, 1, 0.55)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	arr.material = add_mat
	ground_layer.add_child(arr)
	_sect_spinners.append(arr)
	_pair(_banner, 5.2, 5.6)
	_pair(_banner, 5.2, 14.4)
	_pair(_lamp, 3.0, 5.4)
	for sx in [3.0, 4.6, 25.4, 27.0]:
		for sy in [8.0, 9.8, 11.6]:
			_city_npc("-waimen", Color.WHITE, [Vector2(sx, sy)], DUEL_CHEERS, "")
	_city_npc("-zhuji", Color(1.0, 0.95, 0.85), [Vector2(15.0, 5.2)], ["点到为止，不得伤及性命！", "开始！"], "裁判长老")
	# 对手：凌霄外门同门（不带储物袋，不会身死）
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(foe_name + round_title)
	var ai := CultivatorActor.new()
	ysort_layer.add_child(ai)
	ai.global_position = Vector2(15.0 * TS, 7.2 * TS)
	ai.reset_physics_interpolation()
	ai.setup_ai(self, fx_mgr, rng, foe_realm)
	ai.actor_name = foe_name
	ai.faction_title = "凌霄外门 · " + round_title
	ai.outfit_suffix = "-waimen"
	ai.ai_aggro_all = true
	ai.ai_bag.clear()
	ai.ai_stones = 0
	_combatants.append(ai)
	_duel_foe = ai
	sect_finish(mpx, [[15.0, 0.0, 130.0, 14.0]], Vector2(15.0, 12.8), Color(1.0, 0.92, 0.62))


# 任一方气血跌破一成五：判负，比试结束
func duel_yield(loser: Node2D) -> void:
	if _duel_over:
		return
	_duel_over = true
	var win := loser != player
	for c in _combatants:
		if c is CultivatorActor and not (c as CultivatorActor).is_player:
			(c as Node).process_mode = Node.PROCESS_MODE_DISABLED
	if is_instance_valid(loser):
		fx_mgr.spawn_float_text(loser.global_position + Vector2(0, -34), "认输！", Color(0.98, 0.86, 0.50), true, 1.2)
	if is_instance_valid(_duel_foe):
		fx_mgr.spawn_bark(_duel_foe.global_position, "承让……" if win else "师兄，承让了。")
	AssetDB.play_sfx("breakthrough" if win else "death", 0.05)
	GameState.toast_requested.emit("✦ 胜！对手认输" if win else "气血不支，判负", Color(0.98, 0.86, 0.50) if win else Color(0.92, 0.60, 0.50))
	get_tree().create_timer(2.2).timeout.connect(func() -> void: request_duel_end.emit(win))



# ================= 场景二：黑风林 · 搜打撤箱庭 =================

func load_black_wind_forest() -> void:
	_clear_stage()
	GameState.trump_spent = false
	GameState.current_location = "raid"
	map_w = 58
	map_h = 44
	raid_max_time = 210.0
	raid_time_left = raid_max_time
	miasma_tick = 0.0
	ambient_mod.color = Color(0.82, 0.88, 0.86) # 幽林冷青色调，突出刀光与灯火

	var rng := RandomNumberGenerator.new()
	rng.randomize()

	_init_grid("grass")

	# 1. 铺设深林苔藓带与蜿蜒泥路、中央古石坛、东侧幽溪
	for ty in range(map_h):
		for tx in range(map_w):
			var d_center := Vector2(tx - 29, ty - 21).length()
			if d_center > 12.0 and rng.randf() < 0.42:
				_grid[ty][tx] = "moss"

	# 东侧蜿蜒幽溪（留两处浅滩石桥通路）
	for ty in range(3, map_h - 3):
		var wx := 42 + int(round(sin(ty * 0.28) * 2.2))
		if abs(ty - 15) <= 1 or abs(ty - 30) <= 1:
			_fill_rect(wx - 1, ty, wx + 2, ty, "stone")
		else:
			_fill_rect(wx, ty, wx + 1, ty, "water")

	# 十字蜿蜒古道连接南北入口、古石坛与东西撤离阵
	for tx in range(6, map_w - 6):
		var ry := 22 + int(round(sin(tx * 0.22) * 2.0))
		_fill_rect(tx, ry - 1, tx, ry, "dirt")
	for ty in range(5, map_h - 4):
		var rx := 28 + int(round(cos(ty * 0.20) * 2.0))
		_fill_rect(rx - 1, ty, rx, ty, "dirt")

	# 中央黑风古石坛（狼王与高价值宝箱争夺核心）
	_fill_rect(25, 18, 32, 24, "stone")
	var altar_center := Vector2(28.5 * TS, 21.0 * TS)
	_pois.append(altar_center)

	# 两处撤离古传送阵（西北石台 & 东南溪畔石台）
	_fill_rect(7, 7, 10, 10, "stone")
	_fill_rect(48, 33, 51, 36, "stone")
	var ex_nw := Vector2(8.5 * TS, 8.5 * TS)
	var ex_se := Vector2(49.5 * TS, 34.5 * TS)

	_bake_grid_to_tilemap()
	_landscape.plate(self, "heifeng")
	_build_border_colliders()
	_build_water_colliders()

	# 2. 放置两座发光古撤离阵眼
	_spawn_extraction_circle(ex_nw, "西北古传送阵")
	_spawn_extraction_circle(ex_se, "溪南古传送阵")
	ForestDetails.decorate(self)

	# 3. 保留石坛和宝箱，在坛外留出 20×14 格斗法空地。石灯沿两侧布置，避开古道与浅滩。
	var arena_half := Vector2(10, 7) * TS
	var arena := Rect2(altar_center - arena_half, arena_half * 2.0)
	for side in [-1, 1]:
		for y in [-3.25, 4.75]:
			var lamp := altar_center + Vector2(side * (arena_half.x + 32.0), y * TS)
			_spawn_static_prop("world/o-slamp.png", lamp, 0.92, Vector2(20, 14), true)
			_add_warm_light(lamp + Vector2(0, -52), Color(1.0, 0.67, 0.28), 0.73, 1.65)

	_spawn_treasure_chest(altar_center + Vector2(0, -18), rng, true)
	_spawn_monster("wolf_king", altar_center + Vector2(48, 36))

	# 4. 散布森林树木、竹林、山石遮蔽物（制造蹲草丛阴人视野感）
	# 为场边石灯和伏击草丛留两格余量。树冠向上伸展，南侧另留视线，防止遮住角色和地面预警。
	var clear_ground := arena.grow(TS * 2.0)
	var clear_canopy := arena.grow_individual(3 * TS, 0.0, 3 * TS, 5 * TS)
	var clear_points := [
		Vector2(28 * TS, 38 * TS), # 玩家出生点
		ex_nw, ex_se,
		# AI 修士出生点也清出空地，避免卡进树里
		Vector2(12 * TS, 32 * TS), Vector2(10 * TS, 15 * TS), Vector2(16 * TS, 20 * TS),
		Vector2(39 * TS, 27 * TS), Vector2(34 * TS, 17 * TS), altar_center + Vector2(-5.5 * TS, 4.5 * TS),
	]
	for ty in range(2, map_h - 2):
		for tx in range(2, map_w - 2):
			var gkind: String = _grid[ty][tx]
			if gkind == "water" or gkind == "stone" or gkind == "dirt":
				continue
			var p := Vector2((tx + 0.5) * TS, (ty + 0.85) * TS)
			if clear_ground.has_point(p):
				continue
			var too_close := false
			for cp in clear_points:
				if p.distance_to(cp) < 140.0:
					too_close = true
					break
			if too_close:
				continue
			var border := (tx <= 3 or tx >= map_w - 4 or ty <= 3 or ty >= map_h - 4)
			var r := rng.randf()
			if border and r < 0.68:
				var t_img := "world/o-pine.png" if rng.randf() < 0.6 else "world/o-tree2.png"
				_spawn_static_prop(t_img, p, rng.randf_range(0.85, 1.05), Vector2(28, 18), true)
			elif not border:
				if r < 0.065:
					if clear_canopy.has_point(p):
						continue
					var t_img2 := "world/o-pine.png" if rng.randf() < 0.55 else ("world/o-bamboo.png" if rng.randf() < 0.7 else "world/o-tree2.png")
					_spawn_static_prop(t_img2, p, rng.randf_range(0.85, 1.02), Vector2(26, 16), true)
				elif r < 0.095:
					_spawn_static_prop("world/o-boulder.png" if rng.randf() < 0.35 else "world/o-rock.png", p, 0.92, Vector2(26, 16), true)
				elif r < 0.145:
					_spawn_static_prop("world/o-bush.png", p, 0.92, Vector2.ZERO, false)
					_bushes.append(p)

	# 在古石坛外缘与路口特意布置若干「潜行埋伏灌木丛」，方便玩家蹲草偷看散修火拼并 2.2 倍背刺暗袭！
	for ambush_b in [
		altar_center + Vector2(-11.0, 2.0) * TS, altar_center + Vector2(11.0, 0.0) * TS,
		altar_center + Vector2(-4.5, -8.1) * TS, Vector2(26 * TS, 31 * TS), Vector2(31 * TS, 29 * TS)
	]:
		_spawn_static_prop("world/o-bush.png", ambush_b, 0.98, Vector2.ZERO, false)
		_bushes.append(ambush_b)

	# 5. 生成灵草采集株与野外遗宝木箱（吸引 AI 散修前往争抢！）
	var herb_spots := [
		Vector2(15 * TS, 16 * TS), Vector2(18 * TS, 29 * TS), Vector2(38 * TS, 14 * TS),
		Vector2(36 * TS, 29 * TS), Vector2(47 * TS, 18 * TS), Vector2(12 * TS, 34 * TS),
		Vector2(23 * TS, 11 * TS),
	]
	for hp_pos in herb_spots:
		_pois.append(hp_pos)
		var rare := rng.randf() < 0.38
		_spawn_herb_node(hp_pos, "herb_xuezhi" if rare else "herb_qing")

	for chest_pos in [Vector2(14 * TS, 23 * TS), Vector2(46 * TS, 12 * TS), Vector2(35 * TS, 36 * TS)]:
		_pois.append(chest_pos)
		_spawn_treasure_chest(chest_pos, rng, false)

	# 6. 生成妖狼群与毒蛛群
	var mob_spots := [
		["wolf", Vector2(20 * TS, 26 * TS)], ["wolf", Vector2(21.5 * TS, 27 * TS)],
		["spider", Vector2(15 * TS, 15 * TS)], ["spider", Vector2(38 * TS, 15 * TS)],
		["wolf", Vector2(36 * TS, 28 * TS)], ["wolf", Vector2(46 * TS, 21 * TS)],
		["spider", Vector2(13 * TS, 32 * TS)], ["wolf", Vector2(24 * TS, 12 * TS)],
	]
	for ms in mob_spots:
		_spawn_monster(ms[0], ms[1])

	# 7. 生成 5 名各怀鬼胎的 AI 散修/魔修（战力 v2.1：境界由所在区域决定，越靠近古石坛越凶险）
	var ai_spawns := [
		Vector2(12 * TS, 32 * TS),  # 外围林地
		Vector2(10 * TS, 15 * TS),  # 外围林地
		Vector2(16 * TS, 20 * TS),  # 林心草泽
		Vector2(39 * TS, 27 * TS),  # 林心草泽
		Vector2(34 * TS, 17 * TS),  # 古石坛
	]
	for i in range(ai_spawns.size()):
		var ai := CultivatorActor.new()
		ysort_layer.add_child(ai)
		ai.global_position = ai_spawns[i]
		ai.reset_physics_interpolation()
		ai.setup_ai(self, fx_mgr, rng, _realm_for_pos(ai_spawns[i], altar_center, rng))
		_combatants.append(ai)

	# 7a. 悬赏目标潜入林中；杀孽深重者会撞上赏金猎人
	var b_spots := [Vector2(42 * TS, 12 * TS), Vector2(8 * TS, 24 * TS), Vector2(30 * TS, 8 * TS)]
	var bi := 0
	for b in GameState.active_bounty_targets():
		var ba := CultivatorActor.new()
		ysort_layer.add_child(ba)
		ba.global_position = b_spots[bi % b_spots.size()]
		ba.reset_physics_interpolation()
		ba.setup_ai(self, fx_mgr, rng, int(b["realm"]))
		ba.actor_name = String(b["name"])
		ba.faction_title = String(b.get("tag", "悬赏·")) + String(b["faction"])
		ba.ai_stones += int(b["reward"]) / 3
		_combatants.append(ba)
		bi += 1
	if GameState.sin >= 3:
		for c in _combatants:
			if c is CultivatorActor and not (c as CultivatorActor).is_player and rng.randf() < 0.22 + 0.04 * GameState.sin:
				(c as CultivatorActor).ai_aggro_all = true
				(c as CultivatorActor).faction_title = "赏金猎人"

	# 7b. 小概率撞见一位过路的筑基前辈（神识探不透「？？？」，不招惹便相安无事，招惹则九死一生）
	if rng.randf() < ZHUJI_PASSERBY_CHANCE:
		var elder := CultivatorActor.new()
		ysort_layer.add_child(elder)
		elder.global_position = altar_center + Vector2(-5.5 * TS, 4.5 * TS)
		elder.reset_physics_interpolation()
		elder.setup_ai(self, fx_mgr, rng, 10, true)
		_combatants.append(elder)

	# 8. 玩家自南侧林道入场
	_spawn_player(Vector2(28 * TS, 38.5 * TS))
	_spawn_fireflies(46, Color(0.52, 0.94, 0.84))
	GameState.mark_raid_start()
	_build_minimap_image()
	GameState.toast_requested.emit("踏入【黑风林】· 搜刮功法灵材，煞气合围前自古传送阵撤离！", Color(0.92, 0.80, 0.48))


# ================= 每帧推进：镜头跟随、煞气侵蚀、搜尸/采药/撤离交互 =================

func _process(delta: float) -> void:
	var _pp := Time.get_ticks_usec()
	_process_impl(delta)
	PerfProbe.add("场景逻辑", _pp)


func _process_impl(delta: float) -> void:
	if is_instance_valid(player):
		# 物理插值开启后，角色以 60Hz 物理位置为准、按显示器刷新率平滑渲染；镜头跟随插值后的位置，高刷屏不再抖
		var target_cam: Vector2 = player.interp_pos() + Vector2(0, -24)
		if fx_mgr != null and fx_mgr.camera_shake > 0.1:
			var s := fx_mgr.camera_shake
			target_cam += Vector2(randf_range(-s, s), randf_range(-s, s))
		cam.global_position = target_cam
	# 大招落地镜头瞬间推近再回弹
	if fx_mgr != null and (fx_mgr.camera_punch > 0.0 or _punch_on):
		var z := 1.0 + fx_mgr.camera_punch
		cam.zoom = Vector2(z, z)
		_punch_on = fx_mgr.camera_punch > 0.0

	# 更新林间萤火灵尘
	for ff in _fireflies:
		ff["ph"] = float(ff["ph"]) + delta * 1.8
		ff["pos"] = (ff["pos"] as Vector2) + Vector2(cos(float(ff["ph"])) * 12.0, sin(float(ff["ph"]) * 1.3) * 8.0) * delta

	# 黑风林限时煞气夜幕倒计时
	if GameState.current_location == "raid" and not GameState.is_dead:
		raid_time_left = maxf(0.0, raid_time_left - delta)
		var night_ratio := 1.0 - clampf(raid_time_left / raid_max_time, 0.0, 1.0)
		ambient_mod.color = Color(0.84, 0.90, 0.88).lerp(Color(0.46, 0.36, 0.52), night_ratio)
		if raid_time_left <= 0.0 and is_instance_valid(player):
			miasma_tick += delta
			if miasma_tick >= 1.0:
				miasma_tick = 0.0
				player.take_damage(7.0, Vector2.ZERO, null, false, 0.0)
				GameState.toast_requested.emit("煞气蚀骨！速找古传送阵或捏碎神行遁符撤离！", Color(0.96, 0.35, 0.35))

	_update_nearest_interactable(delta)


func _update_nearest_interactable(delta: float) -> void:
	nearest_prompt = ""
	nearest_target = {}
	if not is_instance_valid(player) or GameState.is_dead or is_ui_blocking():
		extract_hold_progress = 0.0
		return

	var best_d := 99999.0
	for it in _interactables:
		if bool(it.get("removed", false)):
			continue
		var d := player.global_position.distance_to(it["pos"])
		if d <= float(it["radius"]) and d < best_d:
			best_d = d
			nearest_target = it
			nearest_prompt = String(it["prompt"])

	# 站在撤离古传送阵按住 E 引导撤离
	if not nearest_target.is_empty() and nearest_target.get("kind") == "extract_array":
		if Input.is_key_pressed(KEY_E):
			extract_hold_progress += delta / 1.4
			nearest_prompt = "正在引动古传送阵…… %d%%" % int(clampf(extract_hold_progress * 100.0, 0.0, 100.0))
			if randf() < 0.5:
				fx_mgr.spawn_sparks(nearest_target["pos"], 2, Color(0.50, 0.96, 0.86), 95.0, 0.25)
			if extract_hold_progress >= 1.0:
				extract_hold_progress = 0.0
				extract_player("自【%s】全身而退，满载归山" % nearest_target.get("title", "古传送阵"))
		else:
			extract_hold_progress = maxf(0.0, extract_hold_progress - delta * 2.0)
	else:
		extract_hold_progress = 0.0


func trigger_interact_once() -> void:
	if nearest_target.is_empty() or GameState.is_dead:
		return
	var kind := String(nearest_target.get("kind", ""))
	match kind:
		"meditate":
			request_open_meditate.emit()
		"stash":
			request_open_container.emit("洞府储物木箱（安全存放）", {"mode": "stash", "items": GameState.cave_stash})
		"furnace_preview":
			if GameState.cave_tier == 0:
				GameState.toast_requested.emit("荒山破屋无地火灵脉。赴青阳城牙行购置【二阶·翠竹小筑】即有丹炉", Color(0.92, 0.80, 0.52))
			else:
				GameState.toast_requested.emit("丹炉已备 —— 炼丹（品质 / 耐药）将在 M2c 开放", Color(0.92, 0.80, 0.52))
		"herb_preview":
			GameState.toast_requested.emit("药圃已开垦 —— 播种灵草、自动生长将在 M2c 开放", Color(0.62, 0.92, 0.66))
		"refine_preview":
			GameState.toast_requested.emit("洗炼台已立 —— 法宝词条洗炼、祭炼将在 M2c 开放", Color(0.55, 0.88, 1.0))
		"exit_cave":
			request_open_map.emit()
		"city_market":
			request_open_city.emit("market")
		"city_board":
			request_open_city.emit("bounty")
		"city_house":
			request_open_city.emit("house")
		"city_gate":
			request_leave_city.emit()
		"city_tea":
			_tea_gossip()
		"sect_exit":
			request_leave_sect.emit()
		"sect_join", "sect_hall":
			request_open_sect.emit("hall")
		"sect_task":
			request_open_sect.emit("task")
		"sect_shop":
			request_open_sect.emit("scripture")
		"sect_portal":
			request_open_sect.emit("portal")
		"sect_tourney":
			request_open_sect.emit("tourney")
		"sect_info":
			GameState.toast_requested.emit(String(nearest_target.get("msg", "")), nearest_target.get("col", Color(0.70, 0.92, 1.0)))
		"sect_chore":
			GameState.do_sect_chore()
		"sect_meditate":
			request_open_meditate.emit()
		"sect_spring":
			GameState.hp = GameState.max_hp
			GameState.mp = GameState.max_mp
			if is_instance_valid(player):
				player.sync_from_gamestate()
				fx_mgr.spawn_sparks(player.global_position + Vector2(0, -20), 16, Color(0.70, 0.95, 1.0), 140.0)
			GameState.stats_changed.emit()
			GameState.toast_requested.emit("灵泉浸身，气血灵力尽复", Color(0.70, 0.95, 1.0))
		"sect_tea":
			_peak_gossip()
		"herb":
			var item := GameData.make_item(String(nearest_target["item_id"]), 1)
			if GameState.add_item_to_player(item):
				nearest_target["removed"] = true
				if is_instance_valid(nearest_target.get("node")):
					nearest_target["node"].queue_free()
				AssetDB.play_sfx("pickup", 0.06)
				fx_mgr.spawn_float_text(player.global_position, "采得 " + item["name"], Color(0.55, 0.94, 0.68))
		"loot_box":
			# 打开尸体储物袋或上古宝箱搜刮面板！
			var stones := int(nearest_target.get("stones", 0))
			if stones > 0:
				GameState.spirit_stones += stones
				nearest_target["stones"] = 0
				GameState.stats_changed.emit()
				fx_mgr.spawn_float_text(player.global_position, "+%d 灵石" % stones, Color(0.96, 0.84, 0.42), true)
			AssetDB.play_sfx("pickup", 0.04)
			request_open_container.emit(String(nearest_target["title"]), nearest_target)


func extract_player(reason: String) -> void:
	if GameState.is_dead:
		return
	GameState.raids_survived += 1
	AssetDB.play_sfx("breakthrough", 0.05)
	# 遁回洞府：赶路天数 = ⌈黑风林距离 ÷ 遁速⌉
	var days := GameState.travel_days(float(GameData.LOCATIONS["heifeng"]["dist"]))
	if GameState.advance_day(days, "%s · 遁回洞府 %d 日" % [reason, days]):
		load_cave()


# ================= 尸体储物袋、怪物掉落与场景构件生成 =================

func spawn_cultivator_corpse(dead_ai: CultivatorActor, killer_label: String) -> void:
	var loot_items: Array = []
	if not dead_ai.ai_weapon.is_empty():
		loot_items.append(dead_ai.ai_weapon)
	for bi in dead_ai.ai_bag:
		loot_items.append(bi)
	loot_items.resize(maxi(loot_items.size(), 8))

	var pos := dead_ai.global_position
	var spr := _spawn_static_prop("world/v-bones.png", pos, 1.0, Vector2.ZERO, false)
	_add_warm_light(pos + Vector2(0, -12), Color(0.95, 0.78, 0.38), 0.65, 0.9)
	_interactables.append({
		"kind": "loot_box",
		"mode": "loot",
		"title": "%s·%s 的储物袋（毙于 %s）" % [dead_ai.faction_title, dead_ai.actor_name, killer_label],
		"pos": pos,
		"radius": 62.0,
		"stones": dead_ai.ai_stones,
		"items": loot_items,
		"node": spr,
		"prompt": "[E] 搜刮【%s·%s】的储物袋（内有功法与遗物！）" % [dead_ai.faction_title, dead_ai.actor_name],
	})
	GameState.toast_requested.emit("【%s·%s】陨落！遗留储物袋可上前搜刮" % [dead_ai.faction_title, dead_ai.actor_name], Color(0.95, 0.76, 0.38))


func spawn_monster_drop(mon: MonsterActor) -> void:
	var pos := mon.global_position
	var stones := 38 if mon.is_boss else randi_range(5, 12)
	GameState.spirit_stones += stones
	GameState.stats_changed.emit()
	fx_mgr.spawn_float_text(pos, "+%d 灵石" % stones, Color(0.95, 0.82, 0.42))

	if mon.is_boss:
		# 狼王爆出顶级法脉心法/术法玉简 + 极品兵器 + 天雷符 + 上品灵晶！
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var items: Array = [
			GameData.pick_random_school_slip("", rng, true),
			GameData.make_skill_slip(["sk_qinglian", "sk_shuangtian", "sk_tianjie", "sk_yehuo"][rng.randi() % 4]),
			GameData.make_item("wp_gengjin" if rng.randf() < 0.5 else "wp_xueyin", 1),
			GameData.make_item("talisman_thunder", 2),
			GameData.make_item("mat_lingjing", 2),
			GameData.make_item("pill_xuming", 1),
			null, null,
		]
		var node := _spawn_static_prop("world/v-chest.png", pos, 1.15, Vector2.ZERO, false)
		_add_warm_light(pos + Vector2(0, -14), Color(0.98, 0.78, 0.32), 1.0, 1.4)
		_interactables.append({
			"kind": "loot_box",
			"mode": "loot",
			"title": "啸月狼王巢穴遗宝",
			"pos": pos,
			"radius": 66.0,
			"stones": 65,
			"items": items,
			"node": node,
			"prompt": "[E] 搜刮狼王遗宝（高阶功法与灵晶！）",
		})
	elif randf() < 0.55:
		var mat_id := "mat_yaodan" if randf() < 0.45 else "mat_langpi"
		var mat := GameData.make_item(mat_id, 1)
		if GameState.add_item_to_player(mat):
			fx_mgr.spawn_float_text(pos + Vector2(0, -18), "获得 " + mat["name"], Color(0.62, 0.90, 0.78))


func _spawn_treasure_chest(pos: Vector2, rng: RandomNumberGenerator, high_tier: bool) -> void:
	var node := _spawn_static_prop("world/v-chest.png", pos, 1.08 if high_tier else 0.96, Vector2(26, 14), false)
	var items: Array = []
	items.append(GameData.pick_random_school_slip("", rng, high_tier))
	if high_tier:
		items.append(GameData.make_item("talisman_thunder", 2))
		items.append(GameData.make_item("herb_shen", 1))
		items.append(GameData.make_item("talisman_escape", 1))
		if rng.randf() < 0.35:
			items.append(GameData.pick_treasure(rng, true))
	else:
		var t_pool: Array[String] = ["talisman_vajra", "talisman_stealth", "talisman_poison", "pill_huiyuan"]
		var t_pick: String = t_pool[rng.randi() % t_pool.size()]
		items.append(GameData.make_item(t_pick, 1))
	if rng.randf() < 0.5:
		items.append(GameData.make_secret_letter(rng))
	if not high_tier and rng.randf() < 0.15:
		items.append(GameData.pick_treasure(rng, false))
	while items.size() < 8:
		items.append(null)
	_interactables.append({
		"kind": "loot_box",
		"mode": "loot",
		"title": "古坛秘宝铁箱" if high_tier else "遗落灵木箱",
		"pos": pos,
		"radius": 58.0,
		"stones": rng.randi_range(25, 55) if high_tier else rng.randi_range(10, 24),
		"items": items,
		"node": node,
		"prompt": "[E] 开启" + ("古坛秘宝铁箱" if high_tier else "遗落灵木箱"),
	})


func _spawn_herb_node(pos: Vector2, item_id: String) -> void:
	var tpl: Dictionary = GameData.ITEMS[item_id]
	var holder := Node2D.new()
	holder.position = pos
	ysort_layer.add_child(holder)
	var spr := Sprite2D.new()
	spr.texture = AssetDB.icon_tex(tpl["icon"])
	spr.position = Vector2(0, -18)
	spr.scale = Vector2(0.82, 0.82)
	holder.add_child(spr)
	_add_warm_light(pos + Vector2(0, -16), Color(0.45, 0.95, 0.68) if item_id == "herb_qing" else Color(1.0, 0.42, 0.45), 0.55, 0.85)
	_interactables.append({
		"kind": "herb",
		"item_id": item_id,
		"pos": pos,
		"radius": 52.0,
		"node": holder,
		"prompt": "[E] 采摘【%s】" % tpl["name"],
	})


func _spawn_extraction_circle(pos: Vector2, title: String) -> void:
	var ring_node := Node2D.new()
	ring_node.position = pos
	var scr := GDScript.new()
	scr.source_code = """extends Node2D
var t := 0.0
func _process(d: float) -> void:
	t += d
	queue_redraw()
func _draw() -> void:
	var pulse := 0.65 + 0.35 * sin(t * 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.62))
	draw_circle(Vector2.ZERO, 52.0, Color(0.20, 0.68, 0.62, 0.16 * pulse))
	draw_arc(Vector2.ZERO, 52.0, 0.0, TAU, 40, Color(0.46, 0.95, 0.84, 0.78 * pulse), 2.5)
	draw_arc(Vector2.ZERO, 36.0, t * 0.9, t * 0.9 + PI * 1.4, 28, Color(0.88, 0.98, 0.94, 0.72), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
"""
	scr.reload()
	ring_node.set_script(scr)
	ground_layer.add_child(ring_node)
	_add_warm_light(pos, Color(0.42, 0.96, 0.84), 1.05, 1.8)
	_interactables.append({
		"kind": "extract_array",
		"title": title,
		"pos": pos,
		"radius": 62.0,
		"prompt": "[按住 E] 引动【%s】撤回洞府" % title,
	})


func _spawn_meditation_mat(pos: Vector2) -> void:
	var mat_node := Node2D.new()
	mat_node.position = pos
	var scr := GDScript.new()
	scr.source_code = """extends Node2D
func _draw() -> void:
	var t: Texture2D = AssetDB.tex("world/o-mat.png")
	if t != null:
		var sz := t.get_size()
		draw_texture(t, Vector2(-sz.x * 0.5, -sz.y * 0.5))
	else:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.56))
		draw_circle(Vector2.ZERO, 22.0, Color(0.46, 0.34, 0.20, 0.95))
"""
	scr.reload()
	mat_node.set_script(scr)
	ground_layer.add_child(mat_node)


func _spawn_player(pos: Vector2) -> void:
	_landscape.finish(ground_layer, GameState.current_location)
	var ground_vfx: Variant = fx_mgr.get("_vfx_ground") if fx_mgr != null else null
	if ground_vfx is Node2D and is_instance_valid(ground_vfx) and ground_vfx.get_parent() == ground_layer:
		ground_layer.move_child(ground_vfx, -1)
	player = CultivatorActor.new()
	ysort_layer.add_child(player)
	player.global_position = pos
	player.reset_physics_interpolation()
	player.setup_player(self, fx_mgr)
	_combatants.append(player)
	cam.global_position = pos
	cam.reset_smoothing()


# 黑风林三圈险地：外围炼气1–3层 / 林心3–5层 / 古石坛5–7层（境界序号 = 层数 - 1）
const RAID_RINGS := [
	{"max_tiles": 9.0, "realm_min": 4, "realm_max": 6},   # 古石坛
	{"max_tiles": 15.5, "realm_min": 2, "realm_max": 4},  # 林心草泽
	{"max_tiles": 999.0, "realm_min": 0, "realm_max": 2}, # 外围林地
]
const ZHUJI_PASSERBY_CHANCE := 0.25


func _realm_for_pos(pos: Vector2, center: Vector2, rng: RandomNumberGenerator) -> int:
	var d_tiles := pos.distance_to(center) / float(TS)
	for ring in RAID_RINGS:
		if d_tiles <= float(ring["max_tiles"]):
			return rng.randi_range(int(ring["realm_min"]), int(ring["realm_max"]))
	return 0


func _spawn_monster(kind: String, pos: Vector2) -> void:
	var m := MonsterActor.new()
	ysort_layer.add_child(m)
	m.setup_monster(kind, self, fx_mgr, pos)
	_combatants.append(m)


func _spawn_static_prop(tex_rel: String, pos: Vector2, sc: float, col_size: Vector2, solid: bool) -> Node2D:
	var root := StaticBody2D.new() if solid else Node2D.new()
	root.position = pos
	if solid:
		(root as StaticBody2D).collision_layer = 1
		(root as StaticBody2D).collision_mask = 0
		if col_size.length_squared() > 1.0:
			var cs := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = col_size
			cs.shape = rect
			cs.position = Vector2(0, -col_size.y * 0.4)
			root.add_child(cs)
	var tex := AssetDB.tex(tex_rel)
	if tex != null:
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.scale = Vector2(sc, sc)
		spr.position = Vector2(0, -tex.get_height() * sc * 0.5 + 4.0)
		root.add_child(spr)
		if _landscape != null:
			_landscape.register_prop(spr, tex_rel, pos)
			if tex_rel in ["world/o-pine.png", "world/o-tree2.png", "world/o-bamboo.png"]:
				_sway(root)
	ysort_layer.add_child(root)
	return root


func _add_warm_light(pos: Vector2, col: Color, energy: float, sc: float) -> void:
	var lt := PointLight2D.new()
	lt.texture = AssetDB.light_tex
	lt.position = pos
	lt.color = col
	lt.energy = energy * (0.60 if GameState.current_location in ["sect", "duel"] else 0.86)
	lt.texture_scale = sc
	ysort_layer.add_child(lt)


func _spawn_fireflies(count: int, col: Color) -> void:
	for _i in range(count):
		_fireflies.append({
			"pos": Vector2(randf_range(96, (map_w - 2) * TS), randf_range(96, (map_h - 2) * TS)),
			"ph": randf() * TAU,
			"col": col,
		})


# ================= 地块烘焙与碰撞边界 =================

func _init_grid(default_kind: String) -> void:
	_grid.clear()
	for _y in range(map_h):
		var row := []
		row.resize(map_w)
		row.fill(default_kind)
		_grid.append(row)


func _fill_rect(x0: int, y0: int, x1: int, y1: int, kind: String) -> void:
	for y in range(maxi(0, y0), mini(map_h, y1 + 1)):
		for x in range(maxi(0, x0), mini(map_w, x1 + 1)):
			_grid[y][x] = kind


func _bake_grid_to_tilemap() -> void:
	for y in range(map_h):
		for x in range(map_w):
			var k: String = _grid[y][x]
			if k == "grass":
				tile_layer.set_cell(Vector2i(x, y), 0, Vector2i((x * 7 + y * 13) % 16, 0))
			elif k == "void" or k == "deck":
				continue
			elif k == "jade":
				tile_layer.set_cell(Vector2i(x, y), 2, Vector2i(x % 8, y % 8))
			elif k == "stair":
				tile_layer.set_cell(Vector2i(x, y), 3, Vector2i((x - 27) % 6 if x >= 27 else x % 6, y % 9))
			elif k == "pave":
				tile_layer.set_cell(Vector2i(x, y), 1, Vector2i(x % 8, y % 8))
			elif k == "road":
				tile_layer.set_cell(Vector2i(x, y), 4, Vector2i(posmod(x - 28, 4), y % 6))
			elif k == "lawn":
				tile_layer.set_cell(Vector2i(x, y), 5, Vector2i(x % 8, y % 8))
			elif k == "outer" or k == "field" or k == "sdirt" or k == "peak":
				var src_id: int = {"outer": 6, "field": 7, "sdirt": 8, "peak": 9}[k]
				tile_layer.set_cell(Vector2i(x, y), src_id, Vector2i(x % 8, y % 8))
			elif k == "stone":
				tile_layer.set_cell(Vector2i(x, y), 0, Vector2i((x * 3 + y * 5) % 16, 3))
			else:
				var row := 1 if k == "dirt" else (2 if k == "moss" else 4)
				var mask := 0
				if y == 0 or _grid[y - 1][x] == k:
					mask |= 1
				if x == map_w - 1 or _grid[y][x + 1] == k:
					mask |= 2
				if y == map_h - 1 or _grid[y + 1][x] == k:
					mask |= 4
				if x == 0 or _grid[y][x - 1] == k:
					mask |= 8
				tile_layer.set_cell(Vector2i(x, y), 0, Vector2i(mask, row))


func _build_border_colliders() -> void:
	var w_px := float(map_w * TS)
	var h_px := float(map_h * TS)
	var m := 56.0
	var walls := [
		[Vector2(w_px * 0.5, m * 0.5), Vector2(w_px, m)],
		[Vector2(w_px * 0.5, h_px - m * 0.5), Vector2(w_px, m)],
		[Vector2(m * 0.5, h_px * 0.5), Vector2(m, h_px)],
		[Vector2(w_px - m * 0.5, h_px * 0.5), Vector2(m, h_px)],
	]
	for wl in walls:
		var sb := StaticBody2D.new()
		sb.collision_layer = 1
		sb.position = wl[0]
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = wl[1]
		cs.shape = rs
		sb.add_child(cs)
		ysort_layer.add_child(sb)


func _build_water_colliders() -> void:
	for y in range(map_h):
		for x in range(map_w):
			if _grid[y][x] == "water":
				var sb := StaticBody2D.new()
				sb.collision_layer = 1
				sb.position = Vector2((x + 0.5) * TS, (y + 0.5) * TS)
				var cs := CollisionShape2D.new()
				var rs := RectangleShape2D.new()
				rs.size = Vector2(TS - 6, TS - 6)
				cs.shape = rs
				sb.add_child(cs)
				ysort_layer.add_child(sb)


func _draw() -> void:
	pass


func draw_fireflies_on_fx() -> void:
	if fx_mgr == null:
		return
	for ff in _fireflies:
		var al := 0.35 + 0.45 * absf(sin(float(ff["ph"])))
		var c: Color = ff["col"]
		c.a = al
		var p: Vector2 = (ff["pos"] as Vector2).round()
		fx_mgr.draw_rect(Rect2(p.x, p.y, 2.0, 2.0), c)
