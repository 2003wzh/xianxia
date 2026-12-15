# 凌霄宗三类场景的布置（规则见 docs/宗门设定.md）：
#   外门区：山门 → 青云阶 → 半山台 → 外门广场 → 外门演武场 → 讲经堂与接引台；西翼外门里坊，东翼杂役堂
#   凌霄主峰（精做）：接引台 → 天书广场 → 凌霄殿庭 → 祖师堂；东西观云台（西为园林，东为太上闭关禁地）
#   十一次峰（统一模板）：接引台 → 问道坪（本峰地标）→ 传承殿 → 悟道崖；西翼灵圃与丹鼎阁，东翼茶寮、灵泉、洞府
# 规划原则：中轴 x=30，一进高过一进，左右成对；只有翼侧园林自由布置。
class_name SectScenes
extends RefCounted

const TS := 48


# 帧动画地标：挂在 Sprite2D 下按帧率轮播
class FrameTicker extends Node:
	var fps := 6.0
	var t := 0.0

	func _process(d: float) -> void:
		t += d
		var s := get_parent() as Sprite2D
		if s != null and s.hframes > 1:
			s.frame = int(t * fps) % s.hframes


var w: WorldStage


func _init(stage: WorldStage) -> void:
	w = stage


# ---------------- 小工具 ----------------
func _prop(rel: String, tx: float, ty: float, cw: float, ch: float, solid := true, sc := 1.0) -> Node2D:
	return w._sect_prop(rel, tx, ty, cw, ch, solid, sc)


func _anim_prop(rel: String, tx: float, ty: float, frames: int, fps: float, cw: float, ch: float, sc := 1.0) -> Node2D:
	var root := _prop(rel, tx, ty, cw, ch, true, sc)
	for c in root.get_children():
		if c is Sprite2D and frames > 1:
			var s := c as Sprite2D
			s.hframes = frames
			var tk := FrameTicker.new()
			tk.fps = fps
			tk.t = randf() * 3.0
			s.add_child(tk)
	return root


# 建筑占地：按瓦片坐标挡住整块台基（贴图本身不设碰撞）
func _footprint(cx: float, bottom: float, wt: float, ht: float) -> void:
	w._block(Rect2((cx - wt * 0.5) * TS, (bottom - ht) * TS, wt * TS, ht * TS))


func _spot(kind: String, tx: float, ty: float, prompt: String, radius := 80.0) -> void:
	w._interactables.append({"kind": kind, "pos": Vector2(tx * TS, ty * TS), "radius": radius, "prompt": prompt})


func _info(tx: float, ty: float, prompt: String, msg: String, col := Color(0.70, 0.92, 1.0), radius := 80.0) -> void:
	w._interactables.append({"kind": "sect_info", "pos": Vector2(tx * TS, ty * TS), "radius": radius,
		"prompt": prompt, "msg": msg, "col": col})


func _npc(outfit: String, tint: Color, pts: Array, lines: Array, title := "", spd := 40.0) -> TownNPC:
	return w._city_npc(outfit, tint, pts, lines, title, spd)


func _light(tx: float, ty: float, col: Color, energy: float, sc: float) -> void:
	w._add_warm_light(Vector2(tx * TS, ty * TS), col, energy, sc)


# 接引台：地面旋转法阵 + 交互点
func _portal(tx: float, ty: float) -> void:
	var arr := Sprite2D.new()
	arr.texture = AssetDB.tex("world/sect/array.png")
	arr.position = Vector2(tx * TS, ty * TS)
	arr.scale = Vector2(0.5, 0.5)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	arr.material = m
	w.ground_layer.add_child(arr)
	w._sect_spinners.append(arr)
	_light(tx, ty - 0.6, Color(0.55, 0.95, 1.0), 1.0, 2.2)
	_spot("sect_portal", tx, ty, "[E] 接引台 · 御云往来诸峰", 84.0)


# 横向云桥（bridge.png 是竖图，转 90° 铺在 deck 格上）
func _hbridge(x0: float, x1: float, cy: float) -> void:
	var tex := AssetDB.tex("world/sect/bridge.png")
	if tex == null:
		return
	var br := Sprite2D.new()
	br.texture = tex
	br.rotation = PI * 0.5
	br.scale = Vector2(0.85, (x1 - x0) * TS / float(tex.get_height()))
	br.position = Vector2((x0 + x1) * 0.5 * TS, cy * TS)
	w.ground_layer.add_child(br)


func _sky(rel: String, tx: float, ty: float, sc := 1.0, flip := false) -> void:
	var s := w._sky_sprite(rel, tx, ty, sc, flip)
	w._sect_low.add_bobber(s, 7.0 + randf() * 5.0)


func _waterfall(tx: float, ty: float, sc: float, flip: bool) -> void:
	var s := w._sky_sprite("waterfall.png", tx, ty, sc, flip)
	var ws: Vector2 = s.texture.get_size() * sc if s.texture != null else Vector2(200, 300)
	w._sect_low.add_fall(Rect2(s.position.x - ws.x * 0.12, s.position.y - ws.y * 0.18, ws.x * 0.24, ws.y * 0.55))


func _disciple_tint(col: Color) -> Color:
	return Color.WHITE.lerp(col, 0.38)


# ================= 外门区 =================
const OUTER_LINES := [
	"今日又是劈柴挑水的一天。", "外门大比还有多少日？", "炼气圆满才能报名，我还差得远……",
	"听说内门师兄一剑劈开了云海！", "黑风林的狼王，谁去收拾？", "任务堂又贴新任务了。",
	"讲经堂今日讲《凌霄引气诀》。", "等我进了内门，第一件事就是挑一座峰。",
]


func load_outer(via_portal: bool) -> void:
	var mpx := w.sect_begin(60, 106, Color(0.97, 0.96, 1.0))
	# ---- 规划：中轴 x=30，自南而北七进
	# 山门台 → 青云阶 → 半山台 → 青云阶 → 外门广场 → 外门演武场 → 讲经堂（接引台）
	# 西翼外门里坊（小洞府排屋），东翼杂役堂；两翼以短廊接演武场
	w._fill_rect(20, 90, 39, 101, "jade")      # 一进：山门台
	w._fill_rect(27, 102, 32, 105, "stair")    # 下山云阶
	w._fill_rect(27, 81, 32, 89, "stair")      # 青云阶（下段）
	w._fill_rect(18, 74, 41, 80, "jade")       # 二进：半山台
	w._fill_rect(27, 64, 32, 73, "stair")      # 青云阶（上段）
	w._fill_rect(6, 44, 53, 63, "jade")        # 三进：外门广场
	w._fill_rect(27, 40, 32, 43, "stair")
	w._fill_rect(14, 22, 45, 39, "outer")      # 四进：外门演武场
	w._fill_rect(23, 27, 36, 37, "jade")       # 擂台四周白玉台基
	w._fill_rect(27, 20, 32, 21, "stair")
	w._fill_rect(18, 6, 41, 19, "jade")        # 五进：讲经堂 · 接引台
	w._fill_rect(1, 20, 12, 41, "outer")       # 西翼：外门里坊
	w._fill_rect(10, 20, 12, 41, "sdirt")      # 里坊巷道
	w._fill_rect(13, 30, 13, 33, "sdirt")      # 西连廊
	w._fill_rect(47, 20, 58, 41, "outer")      # 东翼：杂役堂
	w._fill_rect(48, 33, 57, 40, "sdirt")      # 杂役院
	w._fill_rect(46, 30, 46, 33, "sdirt")      # 东连廊
	# 中轴御道
	w._fill_rect(28, 90, 31, 101, "road")
	w._fill_rect(28, 74, 31, 80, "road")
	w._fill_rect(28, 59, 31, 63, "road")
	w._fill_rect(28, 44, 31, 50, "road")
	w._fill_rect(28, 36, 31, 39, "road")
	w._fill_rect(28, 14, 31, 19, "road")
	w._lawn(8, 56, 20, 62)
	w._lawn(39, 56, 51, 62)
	w.sect_build_base(mpx)

	# 云海中的浮岛与瀑布仙崖：远景左右呼应
	for isl in [["island.png", 11.0, 86.0, 1.0, false], ["island.png", 49.0, 86.0, 1.0, true],
			["island2.png", 8.0, 68.0, 0.85, false], ["island2.png", 52.0, 68.0, 0.85, true],
			["island2.png", 6.0, 10.0, 0.8, false], ["island2.png", 54.0, 10.0, 0.8, true]]:
		_sky(String(isl[0]), float(isl[1]), float(isl[2]), float(isl[3]), bool(isl[4]))
	_waterfall(10.0, 74.0, 0.8, false)
	_waterfall(50.0, 74.0, 0.8, true)

	# ---- 一进：山门台
	_prop("gate.png", 30.0, 95.0, 0, 0, false)
	w._block(Rect2(24.8 * TS, 93.9 * TS, 3.6 * TS, 1.1 * TS))
	w._block(Rect2(31.6 * TS, 93.9 * TS, 3.6 * TS, 1.1 * TS))
	_light(30.0, 90.5, Color(1.0, 0.86, 0.56), 1.0, 3.0)
	w._pair(func(x: float, y: float) -> void: _prop("lion.png", x, y, 70, 30), 3.6, 98.0)
	w._pair(w._lamp, 2.7, 100.6)
	w._pair(w._lamp, 2.7, 92.2)
	w._pair(w._banner, 7.4, 93.4)
	w._pair(w._banner, 7.4, 100.2)
	w._pair(func(x: float, y: float) -> void: w._tree("pine.png", x, y, x > 30.0), 8.6, 97.0)
	var back_days := GameState.travel_days(float(GameData.LOCATIONS["lingxiao"]["dist"]))
	_spot("sect_exit", 30.0, 102.6, "[E] 下山返程 · 回洞府（%d 日）" % back_days, 90.0)
	_spot("sect_join", 32.0, 97.0, "[E] 接引执事 · " + ("宗门事务" if GameState.sect_joined else "叩拜山门入宗"), 70.0)

	# ---- 青云阶 · 二进半山台
	for sy in [88.0, 84.0, 72.0, 68.0]:
		w._pair(w._lamp, 2.75, sy)
	w._pair(func(x: float, y: float) -> void: _prop("rest.png", x, y, 170, 40), 7.6, 79.4)
	w._pair(func(x: float, y: float) -> void: w._tree("peach.png", x, y, x > 30.0), 10.4, 76.0)
	w._pair(func(x: float, y: float) -> void: w._stand_crane(x, y, x > 30.0), 4.6, 76.6)
	w._pair(w._lamp, 2.7, 79.8)
	w._pair(w._lamp, 2.7, 74.8)

	# ---- 三进：外门广场（剑碑法阵居中，西任务堂、东藏经阁）
	var arr := Sprite2D.new()
	arr.texture = AssetDB.tex("world/sect/array.png")
	arr.position = Vector2(30 * TS, 54.6 * TS)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	arr.material = add_mat
	w.ground_layer.add_child(arr)
	w._sect_spinners.append(arr)
	_prop("stele.png", 30.0, 55.6, 150, 50)
	_light(30.0, 51.0, Color(0.55, 0.95, 1.0), 1.2, 3.2)
	w._pair(func(x: float, y: float) -> void: _prop("incense.png", x, y, 70, 28), 3.6, 58.6)
	w._pair(func(x: float, y: float) -> void: _prop("crane_statue.png", x, y, 40, 18), 4.8, 54.6)
	w._pair(w._lamp, 5.2, 51.2)
	w._pair(w._banner, 3.4, 63.4)
	w._pair(w._banner, 3.4, 45.2)
	_prop("taskhall.png", 15.0, 51.6, 420, 70)
	_light(15.0, 49.0, Color(1.0, 0.82, 0.50), 1.0, 2.4)
	_spot("sect_task", 15.0, 52.4, "[E] 任务堂 · 领取 / 交付宗门任务")
	_prop("pavilion.png", 45.0, 51.6, 200, 60)
	_light(45.0, 47.0, Color(1.0, 0.86, 0.56), 1.1, 2.6)
	_spot("sect_shop", 45.0, 52.4, "[E] 藏经阁 · 以贡献兑换珍藏")
	for hx in [9.8, 20.2, 40.8, 49.2]:
		_prop("planter.png", hx, 52.8, 70, 24)
	w._pair(func(x: float, y: float) -> void: _prop("pond.png", x, y, 230, 70), 15.5, 60.8)
	w._pair(func(x: float, y: float) -> void: w._tree("peach.png", x, y, x > 30.0), 20.6, 58.2)
	w._pair(func(x: float, y: float) -> void: w._tree("peach.png", x, y, x > 30.0), 11.0, 58.2)
	w._pair(func(x: float, y: float) -> void: w._stand_crane(x, y, x < 30.0), 12.4, 62.4)
	w._pair(func(x: float, y: float) -> void: _prop("rocks.png", x, y, 60, 24), 19.2, 62.6)
	w._pair(func(x: float, y: float) -> void: w._tree("pine.png", x, y, x > 30.0), 22.0, 46.0)
	w._pair(w._lamp, 2.6, 44.8)

	# ---- 四进：外门演武场（擂台居中，两侧看台，木人桩与兵器架成对）
	_prop("outer_arena.png", 30.0, 35.4, 0, 0, false)
	_footprint(30.0, 35.2, 10.0, 4.4)
	_spot("sect_tourney", 30.0, 36.2, "[E] 外门演武场 · 外门大比（报名 / 对阵）")
	w._pair(func(x: float, y: float) -> void: _prop("outer_stands.png", x, y, 280, 70), 10.6, 33.6)
	w._pair(func(x: float, y: float) -> void: _prop("outer_weaponrack.png", x, y, 60, 20), 13.4, 38.4)
	for dx in [8.0, 11.0]:
		for sgn in [-1.0, 1.0]:
			var d := PracticeDummy.new()
			w.ysort_layer.add_child(d)
			d.setup_dummy(w, w.fx_mgr, Vector2((30.0 + sgn * dx) * TS, 38.0 * TS))
			w._combatants.append(d)
	# 告示板立在演武场北沿、讲经堂阶前两侧，面朝场内
	_prop("outer_noticeboard.png", 36.6, 23.8, 120, 20)
	_spot("sect_tourney", 36.6, 24.4, "[E] 大比榜", 60.0)
	_prop("outer_noticeboard.png", 23.4, 23.8, 120, 20)
	_info(23.4, 24.4, "[E] 门规告示", "凌霄门规：同门禁斗，切磋点到为止；外门弟子不得擅入诸峰；每 30 日外门大比，前三晋升内门。", Color(0.80, 0.90, 1.0), 60.0)
	w._pair(w._lamp, 2.7, 23.0)
	w._pair(w._banner, 15.2, 23.6)

	# ---- 五进：讲经堂与接引台
	_prop("outer_lecture.png", 30.0, 12.0, 380, 90)
	_light(30.0, 9.6, Color(1.0, 0.86, 0.56), 1.0, 2.6)
	_info(30.0, 12.8, "[E] 讲经堂", "讲经长老：外门只授《凌霄引气诀》与凌霄基础剑式。想学诸峰神通？先进内门。", Color(0.92, 0.86, 0.66))
	_portal(30.0, 16.4)
	w._pair(w._lamp, 4.6, 18.8)
	w._pair(w._banner, 9.6, 12.6)
	w._pair(func(x: float, y: float) -> void: w._tree("pine.png", x, y, x > 30.0), 10.2, 8.6)
	w._pair(func(x: float, y: float) -> void: _prop("incense.png", x, y, 70, 28), 4.4, 14.4)

	# ---- 西翼：外门里坊（排屋整齐成列，巷道在东，尽头是自己那间小院）
	for ry in [24.6, 29.0, 33.4]:
		_prop("outer_dorm.png", 5.6, ry, 280, 46)
	_prop("outer_dorm_single.png", 5.6, 40.6, 180, 60)
	_info(5.6, 41.4, "[E] 我的外门小屋", "外门小屋：一床一席，不能炼丹。洞府里的储物箱，往后会随你搬来这里。", Color(0.86, 0.80, 0.62), 60.0)
	for ly in [22.4, 27.0, 31.4, 35.8]:
		w._lamp(9.4, ly)

	# ---- 东翼：杂役堂（堂前空院，杂物分行码放）
	_prop("outer_choreshall.png", 52.5, 27.0, 380, 80)
	_light(52.5, 24.6, Color(1.0, 0.82, 0.50), 0.9, 2.2)
	_spot("sect_chore", 52.5, 27.8, "[E] 杂役堂 · 干一日苦力（贡献 +%d · 灵石 +%d）" % [GameData.SECT_CHORE_CONTRIB, GameData.SECT_CHORE_STONES])
	var row_a := ["outer_chore_firewood.png", "outer_chore_vat.png", "outer_chore_buckets.png", "outer_chore_basket.png"]
	var row_b := ["outer_chore_brooms.png", "outer_chore_sack.png", "outer_chore_firewood.png", "outer_chore_vat.png"]
	for i in range(4):
		_prop(String(row_a[i]), 49.4 + i * 2.4, 35.0, 40, 16)
		_prop(String(row_b[i]), 49.4 + i * 2.4, 39.4, 40, 16)
	w._lamp(48.6, 22.4)
	w._lamp(56.6, 22.4)

	# ---- 动态与人
	var outer_tint := Color.WHITE
	var routes := [
		[[Vector2(28.7, 100.0), Vector2(28.7, 65.0)], 44.0],
		[[Vector2(31.3, 100.0), Vector2(31.3, 65.0)], 44.0],
		[[Vector2(21.0, 77.2), Vector2(39.0, 77.2)], 40.0],
		[[Vector2(22.4, 55.0), Vector2(22.4, 47.6), Vector2(37.6, 47.6), Vector2(37.6, 55.0)], 42.0],
		[[Vector2(7.2, 63.0), Vector2(21.6, 63.0)], 38.0],
		[[Vector2(52.8, 63.0), Vector2(38.4, 63.0)], 38.0],
		[[Vector2(11.0, 22.0), Vector2(11.0, 40.0)], 34.0],
		[[Vector2(29.0, 41.0), Vector2(29.0, 37.0), Vector2(17.0, 37.0)], 40.0],
	]
	for r in routes:
		_npc("-waimen", outer_tint, r[0], OUTER_LINES, "", float(r[1]))
	# 剑碑两侧练剑方阵（各 2 列 × 3 排）
	for col in [22.2, 24.4, 35.6, 37.8]:
		for row in [57.2, 59.2, 61.2]:
			_npc("-waimen", outer_tint, [Vector2(col, row)], [], "")
	# 擂台上一对切磋的弟子、杂役院里干活的弟子
	# 台面上的人压在擂台贴图之上
	_npc("-waimen", outer_tint, [Vector2(28.0, 32.6)], ["看剑！"], "").z_index = 1
	_npc("-waimen", outer_tint, [Vector2(32.0, 32.6)], ["再来！"], "").z_index = 1
	for cx in [50.6, 53.0, 55.4]:
		_npc("-waimen", outer_tint, [Vector2(cx, 37.2)], ["这水缸怎么总也挑不满……"], "")
	_npc("-zhishi", Color(0.95, 0.97, 1.0), [Vector2(32.0, 96.6)], ["入我凌霄，当守门规。", "炼气二层以上，方可叩山门。"] if not GameState.sect_joined else ["师弟回来了？任务堂有新差事。"], "接引执事")
	_npc("-zhishi", Color.WHITE, [Vector2(12.4, 53.0)], ["黑风林妖兽又作乱了。", "丹房缺料，谁去采些？"], "任务堂执事")
	_npc("-xuan", Color(1.0, 0.97, 0.92), [Vector2(47.6, 53.0)], ["功以德换，经以功求。", "紫电雷遁？内门弟子方可一观。"], "藏经阁长老")
	_npc("-zhuji", Color.WHITE, [Vector2(30.0, 57.4)], ["剑随心走，气贯长虹 —— 起势！", "收剑，再来！"], "练剑教习")
	_npc("-zhishi", Color(1.0, 0.95, 0.85), [Vector2(50.2, 28.4)], ["柴劈完了？水挑满了？", "干一天，给一天的贡献。"], "杂役堂执事")
	_npc("-xuan", Color(1.0, 0.97, 0.9), [Vector2(27.6, 13.4)], ["引气入体，先静其心。"], "讲经长老")
	_npc("-zhishi", Color(0.92, 0.97, 1.0), [Vector2(33.4, 17.2)], ["内门诸峰，外门弟子不得擅入。", "进了内门，再来此处择峰。"], "接引台执事")

	var spawn := Vector2(30.0, 18.4) if via_portal else Vector2(30.0, 100.4)
	w.sect_finish(mpx, [[18.0, 0.0, 120.0, 26.0], [33.0, 0.0, 80.0, 30.0], [24.0, 40.0, 100.0, 22.0]], spawn, Color(1.0, 0.92, 0.62))


# ================= 凌霄主峰（精做） =================
const MAIN_LINES := [
	"主峰重地，噤声。", "总榜上那个名字，又往前挪了一位。", "听说掌门今年要收亲传了。",
	"论剑台上次大比，打碎了三根柱子。", "祖师堂的香，三百年没断过。",
]


func load_main() -> void:
	var mpx := w.sect_begin(60, 82, Color(1.0, 0.98, 0.94))
	# ---- 规划：中轴 x=30，自南而北四进
	# 接引台 → 天书广场（西论剑台、东丹鼎阁）→ 凌霄殿庭（西总榜阁、东掌门殿）→ 祖师堂
	# 两侧观云台以云桥相接：西为园林，东为太上长老闭关禁地
	w._fill_rect(22, 72, 37, 79, "jade")       # 一进：接引台
	w._fill_rect(27, 66, 32, 71, "stair")
	w._fill_rect(6, 44, 53, 65, "jade")        # 二进：天书广场
	w._fill_rect(27, 38, 32, 43, "stair")
	w._fill_rect(8, 18, 51, 37, "jade")        # 三进：凌霄殿庭
	w._fill_rect(19, 16, 20, 17, "stair")      # 殿后两侧小阶
	w._fill_rect(39, 16, 40, 17, "stair")
	w._fill_rect(14, 3, 45, 15, "jade")        # 四进：祖师堂
	w._fill_rect(1, 4, 8, 12, "jade")          # 西观云台
	w._fill_rect(9, 7, 13, 8, "deck")
	w._fill_rect(51, 3, 58, 12, "jade")        # 东 · 太上禁地
	w._fill_rect(46, 7, 50, 8, "deck")
	w._fill_rect(28, 72, 31, 79, "road")
	w._fill_rect(28, 58, 31, 65, "road")
	w._fill_rect(28, 44, 31, 49, "road")
	w._fill_rect(28, 30, 31, 37, "road")
	w._lawn(15, 4, 20, 9)
	w._lawn(39, 4, 44, 9)
	w.sect_build_base(mpx)
	_hbridge(9.0, 14.0, 8.0)
	_hbridge(46.0, 51.0, 8.0)
	for isl in [["island.png", 8.0, 74.0, 1.0, false], ["island.png", 52.0, 74.0, 1.0, true],
			["island2.png", 2.0, 30.0, 0.8, false], ["island2.png", 58.0, 30.0, 0.8, true]]:
		_sky(String(isl[0]), float(isl[1]), float(isl[2]), float(isl[3]), bool(isl[4]))
	_waterfall(4.0, 52.0, 0.9, false)
	_waterfall(56.0, 52.0, 0.9, true)

	# ---- 一进：接引台
	_portal(30.0, 75.6)
	w._pair(w._lamp, 4.6, 78.6)
	w._pair(w._lamp, 4.6, 72.8)
	w._pair(func(x: float, y: float) -> void: w._tree("pine.png", x, y, x > 30.0), 6.4, 76.2)

	# ---- 二进：天书广场（天书石台居中，法阵铺地）
	var arr := Sprite2D.new()
	arr.texture = AssetDB.tex("world/sect/array.png")
	arr.position = Vector2(30 * TS, 54.0 * TS)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	arr.material = add_mat
	w.ground_layer.add_child(arr)
	w._sect_spinners.append(arr)
	_anim_prop("main_tianshu.png", 30.0, 55.6, 6, 5.0, 200, 50)
	_light(30.0, 51.0, Color(0.70, 0.95, 1.0), 0.9, 3.0)
	_info(30.0, 56.4, "[E] 天书石台 · 《凌霄天书》", "《凌霄天书》总纲三章：凌霄剑意、万法归宗、凌霄一剑。唯掌门亲传、元婴亲传可参。", Color(0.80, 0.95, 1.0))
	_prop("main_arena.png", 16.0, 61.4, 0, 0, false)
	_footprint(16.0, 61.4, 10.6, 6.0)
	_info(16.0, 62.4, "[E] 主峰论剑台 · 内门大比", "内门大比：不定期鸣钟召集，擂台一对一，点到为止、禁下杀手；认输、落台、失去战力判负。前十名领资源，魁首得秘境名额。", Color(0.98, 0.86, 0.50))
	_prop("main_alchemy.png", 44.0, 60.6, 380, 100)
	_light(44.0, 58.0, Color(1.0, 0.62, 0.36), 1.1, 2.6)
	_info(44.0, 61.4, "[E] 主峰丹鼎阁", "主峰丹鼎阁：地火千年不熄，掌门亲传可借用。", Color(1.0, 0.78, 0.56))
	w._pair(func(x: float, y: float) -> void: _prop("incense.png", x, y, 70, 28), 4.2, 59.4)
	w._pair(func(x: float, y: float) -> void: _prop("crane_statue.png", x, y, 40, 18), 5.2, 51.6)
	w._pair(w._lamp, 2.8, 64.8)
	w._pair(w._lamp, 2.8, 45.6)
	w._pair(w._banner, 4.0, 44.8)
	w._pair(func(x: float, y: float) -> void: w._tree("pine.png", x, y, x > 30.0), 21.6, 47.0)

	# ---- 三进：凌霄殿庭（一正两配：正殿凌霄殿，西总榜阁，东掌门殿）
	_prop("hall.png", 30.0, 29.0, 560, 90)
	_light(30.0, 24.0, Color(1.0, 0.84, 0.50), 1.3, 4.0)
	_info(30.0, 30.0, "[E] 凌霄殿", "凌霄殿：宗门大典、大比开幕、真传授令皆在此殿。", Color(0.98, 0.86, 0.50))
	_prop("main_rankhall.png", 14.0, 31.6, 300, 90)
	_light(14.0, 26.0, Color(0.80, 0.95, 1.0), 1.0, 2.6)
	_info(14.0, 32.4, "[E] 宗门总榜阁", "宗门总榜：全宗弟子按战力与贡献排名。玉榜光点越亮，名次越前。", Color(0.80, 0.95, 1.0))
	_prop("main_masterhall.png", 45.6, 31.0, 420, 90)
	_light(45.6, 27.0, Color(1.0, 0.84, 0.52), 1.0, 2.4)
	_spot("sect_hall", 45.6, 31.8, "[E] 掌门殿 · 拜见掌门（身份）")
	w._pair(func(x: float, y: float) -> void: _prop("lion.png", x, y, 70, 30), 4.4, 33.6)
	w._pair(w._lamp, 2.7, 36.6)
	w._pair(func(x: float, y: float) -> void: _prop("crane_statue.png", x, y, 40, 18), 8.4, 34.6)
	w._pair(w._banner, 6.6, 37.0)
	w._pair(func(x: float, y: float) -> void: _prop("planter.png", x, y, 70, 24), 7.6, 30.4)

	# ---- 四进：祖师堂（拜师之所），堂前两块花圃
	_prop("main_ancestral.png", 30.0, 12.4, 420, 90)
	_light(30.0, 9.0, Color(1.0, 0.80, 0.50), 1.1, 2.8)
	_info(30.0, 13.2, "[E] 祖师堂 · 拜师", "拜师要让长老觉得你是可塑之才：大比名次、本峰功劳、所献之物都会让长老更赏识你。赏识够了，长老自会出题考你。", Color(0.98, 0.86, 0.50))
	w._pair(func(x: float, y: float) -> void: _prop("pond.png", x, y, 230, 70), 12.5, 8.6)
	w._pair(func(x: float, y: float) -> void: w._tree("peach.png", x, y, x > 30.0), 8.6, 14.8)
	w._pair(func(x: float, y: float) -> void: w._tree("pine.png", x, y, x > 30.0), 14.6, 14.8)
	w._pair(w._lamp, 4.4, 15.2)

	# ---- 西观云台（园林，不求对称）
	_prop("rest.png", 4.4, 11.6, 170, 40)
	w._tree("peach.png", 2.4, 7.2)
	_prop("rocks.png", 7.4, 6.4, 60, 24)
	w._stand_crane(6.6, 9.6)
	# ---- 东 · 太上长老闭关洞（禁地，有执事把守）
	_prop("main_seclusion.png", 55.0, 10.6, 360, 90)
	_light(55.0, 7.6, Color(0.70, 0.86, 1.0), 1.0, 2.4)
	_info(55.0, 11.4, "[E] 太上长老闭关洞", "禁地 · 封印光幕。太上长老闭关之所，唯元婴亲传可入。", Color(0.80, 0.80, 0.95))

	# ---- 人
	var inner_tint := Color.WHITE
	for r in [
			[[Vector2(28.7, 64.0), Vector2(28.7, 46.0)], 42.0],
			[[Vector2(31.3, 64.0), Vector2(31.3, 46.0)], 42.0],
			[[Vector2(10.0, 46.6), Vector2(24.0, 46.6)], 38.0],
			[[Vector2(50.0, 46.6), Vector2(36.0, 46.6)], 38.0],
			[[Vector2(22.0, 35.6), Vector2(38.0, 35.6)], 36.0],
			[[Vector2(18.0, 14.0), Vector2(42.0, 14.0)], 34.0]]:
		_npc("-neimen-main", inner_tint, r[0], MAIN_LINES, "", float(r[1]))
	_npc("-zhangmen", Color.WHITE, [Vector2(45.6, 32.6)], ["凌霄立宗三千载，靠的是规矩。", "好好修行，莫负此身。"], "凌霄掌门")
	_npc("-zhishi", Color(0.92, 0.97, 1.0), [Vector2(33.4, 76.4)], ["主峰重地，慎言慎行。"], "接引台执事")
	_npc("-zhishi", Color(0.90, 0.90, 1.0), [Vector2(52.6, 11.6)], ["禁地，止步。"], "守洞执事")
	_npc("-xuan", Color(1.0, 0.97, 0.9), [Vector2(27.4, 13.8)], ["拜师之事，急不得。"], "祖师堂长老")
	_npc("-neimen-main", inner_tint, [Vector2(14.4, 57.0)], ["看招！"], "")
	_npc("-neimen-main", inner_tint, [Vector2(17.6, 57.0)], ["来得好！"], "")
	w.sect_finish(mpx, [[18.0, 0.0, 120.0, 26.0], [40.0, 0.0, 90.0, 30.0], [30.0, 44.0, 110.0, 20.0]], Vector2(30.0, 77.6), Color(1.0, 0.94, 0.70))


# ================= 十一次峰（统一模板） =================
func load_peak(id: String) -> void:
	var P: Dictionary = GameData.SECT_PEAKS[id]
	var col: Color = P["col"]
	var pname := String(P["name"])
	var mpx := w.sect_begin(60, 72, P["amb"])
	w.set_peak_tiles(id)
	# ---- 规划：中轴 x=30，自南而北四进
	# 接引台 → 问道坪（本峰地标居中；西执事殿、东百宝坊；南角凌云榜阁、论剑台）→ 传承殿 → 悟道崖
	# 西翼：丹鼎阁与灵圃；东翼：听雨茶寮、灵泉、本峰洞府
	w._fill_rect(22, 62, 37, 69, "jade")       # 一进：接引台
	w._fill_rect(27, 56, 32, 61, "stair")
	w._fill_rect(8, 36, 51, 55, "jade")        # 二进：问道坪
	w._fill_rect(19, 39, 40, 52, "peak")       # 问道坪中央镶本峰地砖（只在地标四周，不铺满）
	w._fill_rect(27, 30, 32, 35, "stair")
	w._fill_rect(14, 14, 45, 29, "jade")       # 三进：传承殿庭
	w._fill_rect(22, 4, 37, 13, "jade")        # 四进：悟道崖
	w._fill_rect(1, 12, 11, 40, "jade")        # 西翼
	w._fill_rect(12, 14, 13, 29, "jade")
	w._fill_rect(2, 27, 10, 38, "field")       # 灵圃田
	w._fill_rect(48, 12, 58, 40, "jade")       # 东翼
	w._fill_rect(46, 14, 47, 29, "jade")
	w._fill_rect(28, 62, 31, 69, "road")
	w._fill_rect(28, 53, 31, 55, "road")
	w._fill_rect(28, 36, 31, 38, "road")
	w._fill_rect(28, 24, 31, 29, "road")
	w.sect_build_base(mpx)
	w._sect_ground.add_curb(Rect2(19 * TS, 39 * TS, 22 * TS, 14 * TS))
	for isl in [["island.png", 9.0, 64.0, 0.9, false], ["island.png", 51.0, 64.0, 0.9, true],
			["island2.png", 6.0, 4.0, 0.7, false], ["island2.png", 54.0, 4.0, 0.7, true]]:
		_sky(String(isl[0]), float(isl[1]), float(isl[2]), float(isl[3]), bool(isl[4]))

	# ---- 一进：接引台
	_portal(30.0, 65.6)
	w._pair(w._lamp, 4.6, 68.6)
	w._pair(w._lamp, 4.6, 62.8)
	w._pair(func(x: float, y: float) -> void: w._tree("pine.png", x, y, x > 30.0), 6.6, 66.2)

	# ---- 二进：问道坪（地面纹样 + 本峰地标）
	var decal := Sprite2D.new()
	decal.texture = AssetDB.tex("world/sect/peak_plaza_decal.png")
	decal.position = Vector2(30 * TS, 45.6 * TS)
	decal.modulate = Color(1, 1, 1, 0.92)
	w.ground_layer.add_child(decal)
	var lm_rel := "peak_%s_landmark.png" % id
	var lm_tex := AssetDB.tex("world/sect/" + lm_rel)
	var frames := int(P["frames"])
	var lm_sc := 1.0
	if lm_tex != null:
		lm_sc = minf(1.0, 360.0 / float(lm_tex.get_height()))
		var fw := float(lm_tex.get_width()) / float(frames) * lm_sc
		_anim_prop(lm_rel, 30.0, 48.4, frames, 6.0, fw * 0.6, 50, lm_sc)
	_light(30.0, 44.0, col, 1.3, 3.4)
	_info(30.0, 49.2, "[E] %s · 本峰地标" % pname, "%s以%s立峰，传承神通%s。" % [pname, P["theme"], P["art"]], col)
	_prop("peak_affairs.png", 15.4, 41.8, 360, 80)
	_light(15.4, 39.4, Color(1.0, 0.84, 0.54), 0.9, 2.2)
	_spot("sect_task", 15.4, 42.6, "[E] 执事殿 · 本峰任务 / 贡献")
	_prop("peak_market.png", 44.6, 41.8, 360, 80)
	_light(44.6, 39.4, Color(1.0, 0.84, 0.54), 0.9, 2.2)
	_spot("sect_shop", 44.6, 42.6, "[E] 百宝坊 · 以贡献兑换")
	_prop("peak_rank.png", 14.6, 53.8, 260, 80)
	_info(14.6, 54.6, "[E] 凌云榜阁 · 本峰排名", "凌云榜：本峰弟子按战力与贡献排名。名列前茅者，方有资格参加每 %d 日一届的真传之争。" % GameData.ZHENCHUAN_PERIOD, col)
	_prop("peak_arena.png", 45.4, 54.6, 0, 0, false)
	_footprint(45.4, 54.6, 8.0, 5.0)
	_info(45.4, 55.4, "[E] 论剑台 · 真传之争", _zhenchuan_msg(pname), Color(0.98, 0.86, 0.50))
	w._pair(w._lamp, 2.8, 54.8)
	w._pair(w._lamp, 2.8, 37.0)
	w._pair(w._banner, 5.6, 36.8)
	w._pair(func(x: float, y: float) -> void: _prop("incense.png", x, y, 70, 28), 4.6, 51.0)

	# ---- 三进：传承殿（峰主坐镇）
	_prop("peak_mainhall.png", 30.0, 23.2, 480, 100)
	_light(30.0, 19.0, Color(1.0, 0.84, 0.50), 1.2, 3.4)
	_info(30.0, 24.0, "[E] 传承殿 · %s" % P["art"], "%s分三篇：入门篇本峰内门弟子皆可学；精义篇、秘传篇须为峰主亲传。" % P["art"], col)
	w._pair(func(x: float, y: float) -> void: _prop("lion.png", x, y, 70, 30), 4.2, 27.6)
	w._pair(w._lamp, 2.7, 29.4)
	w._pair(func(x: float, y: float) -> void: _prop("planter.png", x, y, 70, 24), 8.6, 24.6)
	w._pair(func(x: float, y: float) -> void: w._tree("pine.png", x, y, x > 30.0), 13.0, 19.4)

	# ---- 四进：悟道崖（殿后临崖打坐）
	_prop("peak_meditation.png", 30.0, 10.6, 220, 60)
	_spot("sect_meditate", 30.0, 11.4, "[E] 悟道崖 · 静坐参悟")
	w._pair(func(x: float, y: float) -> void: w._tree("pine.png", x, y, x > 30.0), 5.4, 8.0)
	w._pair(w._lamp, 5.6, 12.8)

	# ---- 西翼：丹鼎阁与灵圃（田垄 2×2 整齐排开）
	_prop("peak_alchemy.png", 6.2, 20.6, 320, 90)
	_light(6.2, 17.8, Color(1.0, 0.62, 0.36), 1.0, 2.2)
	_info(6.2, 21.4, "[E] 丹鼎阁", "丹鼎阁：用宗门制式火，稳当不炸炉，适合控火生疏的弟子。租用要花贡献或灵石。", Color(1.0, 0.78, 0.56))
	for hp in [[4.0, 30.6], [8.2, 30.6], [4.0, 35.6], [8.2, 35.6]]:
		_prop("peak_herbplot.png", float(hp[0]), float(hp[1]), 0, 0, false)
	_info(6.1, 33.2, "[E] 灵圃", "灵圃：本峰药园，种灵草。真传弟子可分收成一成。", Color(0.62, 0.92, 0.66))
	# ---- 东翼：听雨茶寮 · 灵泉 · 本峰洞府
	_prop("peak_teahouse.png", 53.2, 17.6, 280, 70)
	_spot("sect_tea", 53.2, 18.4, "[E] 听雨茶寮 · 坐下听听闲话")
	_prop("peak_spring.png", 53.2, 26.2, 220, 50)
	_spot("sect_spring", 53.2, 27.0, "[E] 灵泉 · 浸泡疗伤")
	_prop("peak_cave_mid.png", 53.2, 36.6, 300, 80)
	var own := GameState.sect_peak == id
	_info(53.2, 37.4, "[E] 本峰洞府", ("你的中级洞府：入峰时免费分得。想要更好的洞府，要自己买。" if own else "本峰弟子的中级洞府。"), Color(0.86, 0.92, 0.80))

	# ---- 人：峰主、执事、本峰弟子（服色带本峰主色）
	var tint := _disciple_tint(col)
	var lines: Array = [String(P["gossip"][0]), "我们%s的%s，天下无双。" % [pname, P["theme"]], "真传之争还有些日子。"]
	for r in [
			[[Vector2(28.7, 55.0), Vector2(28.7, 37.0)], 40.0],
			[[Vector2(31.3, 55.0), Vector2(31.3, 37.0)], 40.0],
			[[Vector2(10.0, 46.0), Vector2(22.0, 46.0)], 36.0],
			[[Vector2(50.0, 46.0), Vector2(38.0, 46.0)], 36.0],
			[[Vector2(18.0, 27.0), Vector2(42.0, 27.0)], 34.0],
			[[Vector2(6.0, 26.0), Vector2(6.0, 39.0)], 30.0]]:
		_npc("-neimen", tint, r[0], lines, "", float(r[1]))
	_npc("-fengzhu-" + id, Color.WHITE, [Vector2(30.0, 24.8)], P["master"], pname + "主")
	_npc("-zhishi", Color.WHITE, [Vector2(12.8, 43.0)], ["本峰任务，贡献照付。"], "执事殿执事")
	_npc("-neimen", tint, [Vector2(47.2, 43.0)], ["好货不等人，师弟瞧瞧？"], "百宝坊掌柜")
	_npc("-neimen", tint, [Vector2(43.8, 51.8)], ["看剑！"], "")
	_npc("-neimen", tint, [Vector2(47.0, 51.8)], ["再来！"], "")
	_npc("-neimen", tint, [Vector2(55.4, 18.8)], [String(P["gossip"][1])], "")
	_npc("-zhishi", Color(0.92, 0.97, 1.0), [Vector2(33.4, 66.4)], ["接引台往来主峰、外门。"], "接引台执事")
	w.sect_finish(mpx, [[18.0, 0.0, 110.0, 24.0], [40.0, 0.0, 90.0, 28.0]], Vector2(30.0, 67.6), P["fly"])


func _zhenchuan_msg(pname: String) -> String:
	var nd := GameState.next_period_day(GameData.ZHENCHUAN_PERIOD)
	var left := nd - GameState.day
	var when := "今日开擂" if left <= 0 else "第 %d 日开擂（还有 %d 日）" % [nd, left]
	return "%s真传之争 · 每 %d 日一届，%s。真传持本峰令牌，峰主之下本峰资源皆可调度。候选须筑基，且在凌云榜前列；现任真传守擂。" % [pname, GameData.ZHENCHUAN_PERIOD, when]