# 主控入口：连接 2D 像素箱庭舞台、高清暗墨 UI 与鼠标瞄准键位体系（亦支持 --preview-shots 自动实机截图自检）
extends Node

var world: WorldStage
var hud: HudUI


func _ready() -> void:
	world = WorldStage.new()
	add_child(world)

	hud = HudUI.new()
	add_child(hud)
	hud.world_ref = world
	world.ui_blocking_checker = Callable(hud, "is_modal_open")
	var fog := VisionFog.new()
	fog.world = world
	fog.hud = hud
	add_child(fog)

	world.request_open_container.connect(hud.open_inventory_with_container)
	world.request_open_meditate.connect(hud.open_meditate_modal)
	world.request_open_map.connect(hud.open_map_modal)

	hud.request_start_raid.connect(_on_start_raid)
	hud.request_meditate_day.connect(_on_meditate_day)
	hud.request_breakthrough.connect(_on_breakthrough)
	hud.request_reincarnate.connect(_on_reincarnate)
	hud.request_use_slot.connect(_on_use_slot)
	hud.m2.request_travel.connect(_on_travel)
	hud.m2.request_leave_city.connect(_on_leave_city)
	world.request_open_city.connect(func(tab: String): hud.open_city(tab))
	world.request_leave_city.connect(_on_leave_city)
	world.request_open_sect.connect(func(tab: String): hud.open_sect(tab))
	world.request_leave_sect.connect(_on_leave_sect)
	hud.request_sect_travel.connect(_on_sect_travel)
	hud.request_tourney_action.connect(_on_tourney_action)
	world.request_duel_end.connect(_on_duel_end)

	world.load_cave()
	hud.refresh_all_slots()
	hud.refresh_stats()

	var args := OS.get_cmdline_user_args()
	if "--preview-shots" in args:
		_run_preview_capture()
	elif "--landscape-review" in args:
		_run_landscape_review()
	elif "--tourney-test" in args:
		_run_tourney_test()
	elif "--sect-shots" in args:
		_run_sect_capture()
	elif "--power-test" in args:
		_run_power_test()
	elif "--art-test" in args:
		_run_art_test()
	elif "--elder-test" in args:
		_run_elder_test()
	elif "--fx-test" in args:
		_run_fx_test()
	elif "--mind-art-test" in args:
		add_child(load("res://tools/mind_art_test.gd").new())
	elif "--mind-art-shots" in args:
		add_child(load("res://tools/mind_art_shots.gd").new())
	elif "--perf-test" in args:
		_run_perf_test()


func _unhandled_input(event: InputEvent) -> void:
	if GameState.is_dead:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if hud.is_modal_open():
					hud.close_all_modals()
					get_viewport().set_input_as_handled()
			KEY_TAB, KEY_B:
				hud.toggle_inventory()
				get_viewport().set_input_as_handled()
			KEY_K:
				if hud.med_panel.visible:
					hud.close_all_modals()
				else:
					hud.open_meditate_modal()
				get_viewport().set_input_as_handled()
			KEY_M:
				if GameState.current_location == "cave":
					if hud.map_panel.visible:
						hud.close_all_modals()
					else:
						hud.open_map_modal()
				elif GameState.current_location == "city":
					GameState.toast_requested.emit("出北城门方可赶路（城门处按 E）", Color(0.92, 0.80, 0.55))
				elif GameState.current_location == "sect":
					GameState.toast_requested.emit("下山须出山门（山门处按 E）", Color(0.70, 0.92, 1.0))
				elif GameState.current_location == "duel":
					GameState.toast_requested.emit("擂台之上，胜负未分，不得离场", Color(0.98, 0.86, 0.50))
				else:
					GameState.toast_requested.emit("身处险地煞气之中，需至古传送阵或捏碎神行遁符撤离！", Color(0.92, 0.76, 0.45))
				get_viewport().set_input_as_handled()
			KEY_SPACE:
				if not hud.is_modal_open():
					_toggle_yujian()
					get_viewport().set_input_as_handled()
			KEY_L:
				if not hud.is_modal_open():
					GameState.toggle_conceal()
					get_viewport().set_input_as_handled()
			KEY_G, KEY_V:
				if not hud.is_modal_open() and is_instance_valid(world.player):
					world.player.use_artifact_slot(event.keycode == KEY_V)
					get_viewport().set_input_as_handled()
			KEY_T:
				if not hud.is_modal_open() and is_instance_valid(world.player):
					world.player.try_mind_art()
					get_viewport().set_input_as_handled()
			KEY_E:
				if not hud.is_modal_open() and world.nearest_target.get("kind", "") != "extract_array":
					world.trigger_interact_once()
					get_viewport().set_input_as_handled()
			# 数字键 1~8 与左手快捷施放键 Q / R / F / C 驱动底部 8 格自由快捷栏！
			KEY_1, KEY_Q:
				_trigger_hotbar(0)
			KEY_2, KEY_R:
				_trigger_hotbar(1)
			KEY_3, KEY_F:
				_trigger_hotbar(2)
			KEY_4, KEY_C:
				_trigger_hotbar(3)
			KEY_5:
				_trigger_hotbar(4)
			KEY_6:
				_trigger_hotbar(5)
			KEY_7:
				_trigger_hotbar(6)
			KEY_8:
				_trigger_hotbar(7)

	# 右键：顺着当前 WASD 移动/人物朝向瞬步残影闪避
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if not hud.is_modal_open() and is_instance_valid(world.player):
			world.player.start_dash(world.player.get_wasd_or_facing_dir())
			get_viewport().set_input_as_handled()


func _trigger_hotbar(idx: int) -> void:
	if hud.is_modal_open() or not is_instance_valid(world.player):
		return
	world.player.use_hotbar_slot(idx)


func _on_use_slot(container_name: String, slot_idx: int) -> void:
	if not is_instance_valid(world.player):
		return
	var arr := GameState.get_container_array(container_name)
	if slot_idx >= 0 and slot_idx < arr.size() and arr[slot_idx] != null:
		world.player.use_item_instance(arr[slot_idx], container_name, slot_idx)


# 舆图启程：赶路天数 = ⌈距离 ÷ 遁速⌉
func _on_travel(loc_id: String) -> void:
	var L: Dictionary = GameData.LOCATIONS[loc_id]
	var days := GameState.travel_days(float(L["dist"]))
	hud.close_all_modals()
	if not GameState.advance_day(days, "遁速 %d 里/日 · 赶路 %d 日抵达%s" % [int(GameState.dun_speed()), days, L["name"]]):
		return
	if String(L["kind"]) == "raid":
		_on_start_raid()
	elif String(L["kind"]) == "sect":
		world.load_sect()
		hud.refresh_stats()
		GameState.toast_requested.emit("凌霄宗 · 云海仙山。山门接引执事处入宗，任务堂领任务，藏经阁换珍藏" + ("（筑基可按空格御剑）" if GameData.realm_major(GameState.realm_idx) >= 1 else ""), Color(0.70, 0.92, 1.0))
	else:
		world.load_city()
		hud.refresh_stats()
		GameState.toast_requested.emit("青阳城 · 城中禁斗。逛万宝楼、揭悬赏榜、去牙行看房，出北门返程", Color(0.95, 0.86, 0.62))


func _on_leave_city() -> void:
	var days := GameState.travel_days(float(GameData.LOCATIONS["qingyang"]["dist"]))
	hud.city_panel.visible = false
	hud.close_all_modals()
	world.load_cave()
	if GameState.advance_day(days, "离开青阳城 · 返程 %d 日回到洞府" % days):
		pass
	hud.refresh_stats()


# 筑基御剑：安全地界（洞府 / 仙城 / 宗门）内按空格起落，赶路快 2.6 倍
func _toggle_yujian() -> void:
	if GameState.yujian_on:
		GameState.yujian_on = false
		GameState.toast_requested.emit("收剑落地", Color(0.70, 0.92, 1.0))
		return
	if GameData.realm_major(GameState.realm_idx) < 1:
		GameState.toast_requested.emit("筑基之后方能御剑飞行", Color(0.80, 0.76, 0.68))
		return
	if not (GameState.current_location in ["cave", "city", "sect"]):
		GameState.toast_requested.emit("险地煞气紊乱，御剑必遭截杀 —— 落地步行", Color(0.92, 0.70, 0.48))
		return
	GameState.yujian_on = true
	AssetDB.play_sfx("dash", 0.05)
	if is_instance_valid(world.player):
		world.fx_mgr.spawn_sparks(world.player.global_position + Vector2(0, -10), 18, Color(0.6, 0.95, 1.0), 160.0, 0.35)
	GameState.toast_requested.emit("御剑而起！再按空格落地", Color(0.70, 0.92, 1.0))


# 接引台：宗门内各区往来（不耗日）；内门弟子首次登次峰即拜入此峰
func _on_sect_travel(area: String) -> void:
	var st: Array = GameState.sect_portal_state(area)
	if not bool(st[0]):
		return
	if GameData.SECT_PEAKS.has(area) and GameState.sect_peak == "":
		GameState.choose_sect_peak(area)
	hud.close_all_modals()
	GameState.yujian_on = false
	world.load_sect(area, true)
	hud.refresh_stats()
	AssetDB.play_sfx("cast", 0.05)
	GameState.toast_requested.emit("御云而至 · " + GameState.sect_area_name(area), Color(0.70, 0.92, 1.0))


# 外门大比：报名 / 下一场 / 静候开赛
func _on_tourney_action(kind: String) -> void:
	if kind == "wait":
		var days := GameState.tourney_next_start() - GameState.day
		if days > 0 and GameState.advance_day(days, "演武场边静坐候赛 %d 日" % days):
			hud.refresh_stats()
		hud.sect.refresh()
		return
	if kind == "enter":
		GameState.tourney_begin()
	elif kind != "next":
		return
	_start_tourney_match()


func _start_tourney_match() -> void:
	var opp := GameState.tourney_opponent()
	if opp < 0:
		return
	var t: Dictionary = GameState.tourney
	hud.close_all_modals()
	GameState.yujian_on = false
	GameState.hp = GameState.max_hp
	GameState.mp = GameState.max_mp
	var stage_name := String(GameState.TOURNEY_STAGE_NAMES[t["stage"]])
	world.load_duel(String(t["names"][opp]), int(t["realms"][opp]), stage_name)
	hud.refresh_stats()
	AssetDB.play_sfx("sword_ring", 0.03)
	GameState.toast_requested.emit("外门大比 · %s：%s（%s）—— 点到为止，气血跌破一成五即判负" % [stage_name, t["names"][opp], GameData.realm_name(int(t["realms"][opp]))], Color(0.98, 0.86, 0.50))


func _on_duel_end(win: bool) -> void:
	GameState.tourney_record(win)
	GameState.hp = GameState.max_hp
	GameState.mp = GameState.max_mp
	world.load_sect("outer")
	world.player.global_position = Vector2(30.0, 37.4) * WorldStage.TS
	world.player.reset_physics_interpolation()
	world.player.sync_from_gamestate()
	world.cam.global_position = world.player.global_position
	world.cam.reset_smoothing()
	hud.refresh_stats()
	hud.open_sect("tourney")


func _on_leave_sect() -> void:
	var days := GameState.travel_days(float(GameData.LOCATIONS["lingxiao"]["dist"]))
	hud.close_all_modals()
	GameState.yujian_on = false
	world.load_cave()
	GameState.advance_day(days, "辞别凌霄宗 · 返程 %d 日回到洞府" % days)
	hud.refresh_stats()


func _on_start_raid() -> void:
	GameState.yujian_on = false
	world.load_black_wind_forest()
	hud.refresh_stats()


func _on_meditate_day() -> void:
	if GameState.advance_day(1, "洞府静坐吐纳一日"):
		GameState.hp = GameState.max_hp
		GameState.mp = GameState.max_mp
		GameState.add_xp(int(round(35.0 * float(GameData.CAVE_TIERS[GameState.cave_tier]["med"]))))
		if is_instance_valid(world.player):
			world.player.sync_from_gamestate()
			world.fx_mgr.spawn_sparks(world.player.global_position + Vector2(0, -24), 18, Color(0.48, 0.94, 0.82), 150.0)
		hud.refresh_stats()


func _on_breakthrough() -> void:
	if GameState.try_breakthrough():
		if is_instance_valid(world.player):
			world.player.sync_from_gamestate()
			world.fx_mgr.spawn_sparks(world.player.global_position + Vector2(0, -28), 32, Color(0.98, 0.84, 0.42), 240.0, 0.45)
			world.fx_mgr.add_shake(6.0)
		hud.refresh_stats()


func _on_reincarnate() -> void:
	GameState.start_new_run()
	world.load_cave()
	hud.refresh_all_slots()
	hud.refresh_stats()


func _run_landscape_review() -> void:
	var out_dir := ProjectSettings.globalize_path("res://preview_shots/landscape")
	DirAccess.make_dir_recursive_absolute(out_dir)

	GameState.cave_tier = 0
	world.load_cave()
	hud.refresh_stats()
	await _landscape_shot(Vector2(15.0, 11.2), out_dir.path_join("garden_after.png"))

	GameState.sin = 3
	world.load_city()
	hud.refresh_stats()
	await _landscape_shot(Vector2(24.0, 17.0), out_dir.path_join("market_after.png"))
	await _landscape_shot(Vector2(12.5, 19.0), out_dir.path_join("canal_after.png"))

	world.load_black_wind_forest()
	hud.refresh_stats()
	for combatant in world.get_combatants():
		if combatant != world.player:
			combatant.process_mode = Node.PROCESS_MODE_DISABLED
	await _landscape_shot(Vector2(28.5, 21.0), out_dir.path_join("heifeng_after.png"))
	print("[landscape-review] Captured cave, city plaza, canal, and forest.")
	get_tree().quit()


func _landscape_shot(tile: Vector2, path: String) -> void:
	world.player.global_position = tile * WorldStage.TS
	world.player.reset_physics_interpolation()
	world.cam.global_position = world.player.global_position
	world.cam.reset_smoothing()
	await get_tree().create_timer(0.65).timeout
	await RenderingServer.frame_post_draw
	var result := get_viewport().get_texture().get_image().save_png(path)
	if result != OK:
		push_error("Could not save landscape preview: %s (%s)" % [path, result])


func _run_preview_capture() -> void:
	var out_dir := ProjectSettings.globalize_path("res://preview_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	await get_tree().create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/01_cave.png")

	# 洞府实测：背面新待机 + 正面满蓄力（验证不压扁、脚底蓄力阵、全统一新画风！）
	if is_instance_valid(world.player):
		world.player.move_facing_dir = Vector2.UP
		world.player.facing = "up"
		world.player.queue_redraw()
	await get_tree().create_timer(0.12).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/06_back_idle.png")

	if is_instance_valid(world.player):
		world.player.aim_dir = Vector2(-0.92, 0.25).normalized()
		world.player.facing = "side"
		world.player.flip_side = true
		world.player._charge_time = 0.50
		world.player.queue_redraw()
	await get_tree().create_timer(0.08).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/07_charge_pose.png")
	if is_instance_valid(world.player):
		world.player._charge_time = 0.0

	# 洞府参悟堂截图（展示主修心法切换 + 已学术法库 + 随身/木箱待参悟玉简！）
	hud.toggle_inventory()
	await get_tree().create_timer(0.14).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/03b_bag.png")
	hud.close_all_modals()
	hud.open_meditate_modal()
	await get_tree().create_timer(0.14).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/08_comprehension_ui.png")
	GameState.set_conceal(true, 1)
	for tab_shot in [["xinfa", "08c_xinfa"], ["shufa", "08d_shufa"], ["canwu", "08e_canwu"], ["lianxi", "08f_lianxi"]]:
		hud._set_med_tab(tab_shot[0])
		await get_tree().create_timer(0.12).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir + "/%s.png" % tab_shot[1])
	hud._set_med_tab("meridian")
	hud.close_all_modals()
	hud.open_map_modal()
	await get_tree().create_timer(0.14).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/08b_map_ui.png")
	hud.m2.select_loc("qingyang")
	await get_tree().create_timer(0.1).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/08g_map_city.png")
	hud.m2.select_loc("heifeng")
	hud.close_all_modals()
	# 仙城坊市三页（不走赶路，直接进城看界面）
	GameState.spirit_stones = 820
	GameState.sin = 3
	world.load_city()
	hud.refresh_stats()
	for cs in [["08l_city_gate", Vector2(24.0, 9.5)], ["08m_city_plaza", Vector2(26.0, 19.0)], ["08n_city_east", Vector2(37.0, 19.2)], ["08o_city_west", Vector2(11.5, 19.0)], ["08p_city_chat", Vector2(33.0, 18.6)]]:
		world.player.global_position = cs[1] * WorldStage.TS
		world.player.reset_physics_interpolation()
		world.cam.global_position = world.player.global_position
		world.cam.reset_smoothing()
		await get_tree().create_timer(2.6 if cs[0] == "08p_city_chat" else 0.6).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir + "/%s.png" % cs[0])
	hud.open_city()
	for ct in [["market", "08h_city_market"], ["bounty", "08i_city_bounty"], ["house", "08j_city_house"]]:
		hud.m2.set_city_tab(ct[0])
		if ct[0] == "bounty" and GameState.bounties.size() > 1:
			GameState.accept_bounty(0)
			GameState.bounties[1]["accepted"] = true
			GameState.bounties[1]["done"] = true
			hud.m2.refresh_city()
		await get_tree().create_timer(0.14).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir + "/%s.png" % ct[1])
	hud.city_panel.visible = false
	hud.close_all_modals()
	# 二阶 / 三阶洞府布景
	for tv in [[1, "08q_cave_t2"], [2, "08r_cave_t3"]]:
		GameState.cave_tier = tv[0]
		world.load_cave()
		hud.refresh_stats()
		await get_tree().create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir + "/%s.png" % tv[1])
	# 凌霄宗：山门到主峰一路取景 + 宗门面板三页
	GameState.cave_tier = 0
	world.load_sect()
	hud.refresh_stats()
	for ss in [["09a_sect_gate", Vector2(30.0, 96.0)], ["09b_sect_stairs", Vector2(30.0, 79.0)], ["09c_sect_plaza", Vector2(30.0, 59.0)],
			["09d_sect_taskhall", Vector2(17.0, 55.0)], ["09e_sect_pavilion", Vector2(43.0, 55.5)], ["09f_sect_arena", Vector2(30.0, 37.0)],
			["09g_sect_lecture", Vector2(30.0, 17.0)]]:
		world.player.global_position = ss[1] * WorldStage.TS
		world.player.reset_physics_interpolation()
		world.cam.global_position = world.player.global_position
		world.cam.reset_smoothing()
		await get_tree().create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir + "/%s.png" % ss[0])
	# 宗门全景俯瞰（隐藏 HUD、拉远镜头）：看整体中轴与五进布局
	hud.visible = false
	var z0 := world.cam.zoom
	var lim := [world.cam.limit_left, world.cam.limit_top, world.cam.limit_right, world.cam.limit_bottom]
	world.cam.limit_left = -10000000
	world.cam.limit_top = -10000000
	world.cam.limit_right = 10000000
	world.cam.limit_bottom = 10000000
	world.cam.zoom = Vector2(0.42, 0.42)
	for ov in [["09n_sect_overview_low", Vector2(30.0, 80.0)], ["09o_sect_overview_high", Vector2(30.0, 30.0)]]:
		world.player.global_position = (ov[1] as Vector2) * WorldStage.TS
		world.player.reset_physics_interpolation()
		world.cam.global_position = world.player.global_position
		world.cam.reset_smoothing()
		await get_tree().create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir + "/" + String(ov[0]) + ".png")
	world.cam.zoom = z0
	world.cam.limit_left = lim[0]
	world.cam.limit_top = lim[1]
	world.cam.limit_right = lim[2]
	world.cam.limit_bottom = lim[3]
	hud.visible = true
	GameState.realm_idx = 10
	GameState.yujian_on = true
	world.player.global_position = Vector2(30.0, 70.0) * WorldStage.TS
	world.player.reset_physics_interpolation()
	world.cam.global_position = world.player.global_position
	world.cam.reset_smoothing()
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/09m_sect_yujian.png")
	GameState.yujian_on = false
	GameState.realm_idx = 1
	hud.open_sect("hall")
	await get_tree().create_timer(0.15).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/09i_sect_join.png")
	GameState.join_sect()
	GameState.contrib = 320
	GameState.contrib_total = 340
	GameState.refresh_sect_tasks(true)
	GameState.accept_sect_task(0)
	for st in [["hall", "09j_sect_rank"], ["task", "09k_sect_task"], ["scripture", "09l_sect_shop"]]:
		hud.sect.set_tab(st[0])
		await get_tree().create_timer(0.15).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir + "/%s.png" % st[1])
	hud.close_all_modals()
	GameState.sect_joined = false
	GameState.contrib = 0
	GameState.contrib_total = 0
	GameState.sect_tasks = []
	GameState.realm_idx = 0
	world.load_cave()
	GameState.sin = 0
	GameState.spirit_stones = 45
	GameState.learned_dun["dn_yufeng"] = 2
	GameState.learned_dun["dn_xueying"] = 1
	GameState.equipped_dun = "dn_yufeng"
	hud.open_meditate_modal()
	hud._set_med_tab("dunfa")
	await get_tree().create_timer(0.14).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/08k_dunfa.png")
	hud._set_med_tab("meridian")
	hud.close_all_modals()

	# 切入黑风林演示四大法脉实机战斗特效 + 妖王顶部 Boss 血条！
	world.load_black_wind_forest()
	hud.refresh_stats()
	await get_tree().create_timer(0.25).timeout
	if is_instance_valid(world.player):
		world.player.global_position = Vector2(28.5 * 48, 22.8 * 48)
		world.cam.global_position = world.player.global_position
		world.cam.reset_smoothing()
		# 1. 太白剑脉：《青莲剑域》+《分光化影剑》+《万剑归宗·引》天降飞剑 + 金刚护体符金罩！
		world.player.aim_dir = Vector2(0.85, -0.45).normalized()
		world.player.move_facing_dir = world.player.aim_dir
		world.player.grant_shield(75.0, "vajra", 7.0)
		world.player.cast_school_skill("sk_qinglian", 2, world.player.global_position)
		world.player.cast_school_skill("sk_fenghua", 2, Vector2(29.5 * 48, 21.5 * 48))
		world.player.cast_school_skill("sk_wanjian", 2, Vector2(29.5 * 48, 21.5 * 48))
	await get_tree().create_timer(0.16).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/02_raid_combat.png")
	# 2b. 交手情报卡：对方出过两门术法、已动用底牌；玩家残血 + 灼焚寒霜（看墨晕与状态图标）
	if is_instance_valid(world.player):
		for c in world.get_combatants():
			if c is CultivatorActor and not c.is_player and not c.ai_passive and GameData.realm_major(c.realm_idx) == 0:
				c.global_position = world.player.global_position + Vector2(130, 10)
				c.reset_physics_interpolation()
				c.max_hp *= 8.0
				c.hp = c.max_hp * 0.7
				c.ai_passive = true
				c.set_physics_process(false)
				c.intel_casts = 3
				for sk in c.ai_skill_ids:
					c.intel_skills.append(sk)
				c.trump_used = true
				GameState.combat_target = null
				GameState.note_player_hit(c)
				break
		world.player.burn_timer = 3.0
		world.player.frost_stacks = 2
		world.player.frost_decay_timer = 4.0
		world.player.counter_ready_timer = 2.0
		var _fb = GameState.artifact_arr[0]
		if _fb != null:
			GameState.cooldowns[int(_fb.get("uid", 0))] = 13.0
		var keep_hp := world.player.hp
		world.player.hp = world.player.max_hp * 0.18
		GameState.hp = world.player.hp
		for k in range(6):
			GameState.note_player_hit(GameState.get_combat_target())
		await get_tree().create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir + "/02b_target_intel.png")
		world.player.hp = keep_hp
		GameState.hp = keep_hp

	# 2. 紫霄雷脉 + 玄冥冰脉 + 赤阳炎脉实战同屏特效（锯齿连锁天雷 + 破土玄冰锥 + 熔岩地裂 + 狼王顶部血条！）
	await get_tree().create_timer(0.22).timeout
	if is_instance_valid(world.player):
		world.player.aim_dir = Vector2(0.8, -0.5).normalized()
		world.player.cast_school_skill("sk_bingci", 2, Vector2(29.5 * 48, 21.3 * 48))
		world.player.cast_school_skill("sk_fenshan", 2, Vector2(27.0 * 48, 21.8 * 48))
		world.player.cast_school_skill("sk_tianjie", 2, Vector2(29.4 * 48, 21.5 * 48))
		world.fx_mgr.spawn_lightning_bolt(Vector2(29.4 * 48, 21.5 * 48 - 260), Vector2(29.4 * 48, 21.5 * 48), Color(0.80, 0.58, 1.0), 8.0, 0.35)
	await get_tree().create_timer(0.20).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/09_schools_fx.png")

	# 3. 打开储物囊/搜刮面板截图（展示真实门派法脉玉简 + 斗法符箓掉落！）
	var demo_loot := {
		"mode": "loot",
		"items": [
			GameData.make_mind_slip("xf_xuesha"),
			GameData.make_skill_slip("sk_qinglian"),
			GameData.make_item("wp_hanshuang", 1),
			GameData.make_item("talisman_thunder", 2),
			GameData.make_secret_letter(),
			GameData.make_item("herb_xuezhi", 2),
			null, null,
		]
	}
	hud.open_inventory_with_container("血煞魔修·周煞 的储物袋", demo_loot)
	await get_tree().create_timer(0.15).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/03_loot_ui.png")
	get_tree().quit()


# 战力 v2.1 自检：同屏摆出不同境界的敌人看神识标识、打印压制倍率、模拟玩家被扑倒破防
func _run_power_test() -> void:
	var out_dir := ProjectSettings.globalize_path("res://preview_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	GameState.realm_idx = 2 # 炼气三层
	GameState.recalc_max_stats(true)
	world.load_black_wind_forest()
	hud.refresh_stats()
	await get_tree().create_timer(0.2).timeout
	var pl: CultivatorActor = world.player
	pl.sync_from_gamestate()
	pl.poise = pl.max_poise
	var base := Vector2(14 * 48, 37 * 48)
	pl.global_position = base
	world.cam.global_position = base + Vector2(0, -24)
	world.cam.reset_smoothing()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var test_realms := [0, 2, 4, 5, 10]
	var dummies: Array = []
	for i in range(test_realms.size()):
		var ai := CultivatorActor.new()
		world.ysort_layer.add_child(ai)
		ai.global_position = base + Vector2(-300 + i * 150, -150)
		ai.setup_ai(world, world.fx_mgr, rng, test_realms[i], true)
		ai.set_physics_process(false)
		ai.trump_id = "" # 战力测试只测倍率，不让底牌干扰
		dummies.append(ai)
	for r in test_realms:
		print("[power] 玩家炼气三层 vs %s：显示=%s 我打它×%.2f 它打我×%.2f 符箓打它×%.2f 背刺打它×%.2f | AI 血%d 攻%.1f 韧%d 击杀修为%d" % [
			GameData.realm_name(r), GameData.realm_label_for_player(r),
			GameData.realm_dmg_mult(2, r), GameData.realm_dmg_mult(r, 2),
			GameData.realm_dmg_mult(2, r, GameData.PIERCE_TALISMAN), GameData.realm_dmg_mult(2, r, GameData.PIERCE_AMBUSH),
			int(GameData.realm_row(r)["hp"] * GameData.AI_HP_SCALE), GameData.realm_row(r)["atk"] * GameData.AI_ATK_SCALE,
			int(GameData.realm_row(r)["poise"]), GameData.ai_kill_xp(r)])
	await get_tree().create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/10_realm_labels.png")

	# 模拟筑基前辈两记重击：应当削空韧性并跪地
	var elder: CultivatorActor = dummies[4]
	var hp0 := pl.hp
	world.fx_mgr.apply_hit_with_affixes(elder, pl, 20.0, Vector2.ZERO, Color.WHITE, [], 60.0)
	print("[power] 筑基前辈打我 raw20 → 实扣 %.0f 血，韧性 %.0f/%.0f" % [hp0 - pl.hp, pl.poise, pl.max_poise])
	world.fx_mgr.apply_hit_with_affixes(elder, pl, 20.0, Vector2.ZERO, Color.WHITE, [], 60.0)
	print("[power] 第二击后 韧性 %.0f，破防跪地剩余 %.2fs" % [pl.poise, pl.broken_stun_timer])
	await get_tree().create_timer(0.1).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/11_player_guard_break.png")
	# 测量前清掉前辈的闪身无敌与破防等瞬时状态，避免读数抖动
	elder.iframe_timer = 0.0
	elder.broken_stun_timer = 0.0
	elder.set_process(false)
	elder.set_physics_process(false)
	var e_hp0 := elder.hp
	world.fx_mgr.apply_hit_with_affixes(pl, elder, 100.0, Vector2.ZERO, Color.WHITE, [], 50.0)
	var e_hp1 := elder.hp
	elder.iframe_timer = 0.0 # 受击闪身会随机给 0.25s 无敌，测量时剔除
	world.fx_mgr.apply_hit_with_affixes(pl, elder, 100.0, Vector2.ZERO, Color.WHITE, [{"id": "realm_pierce", "v": GameData.PIERCE_TALISMAN}], 0.0)
	print("[power] 我打筑基 raw100 普攻实扣 %.0f（含暴击浮动），符箓实扣 %.0f" % [e_hp0 - e_hp1, e_hp1 - elder.hp])
	# M2 经济与遁速规则自检
	var r0 := GameState.realm_idx
	print("[m2] 遁速 %.0f 里/日（轻身术一重）黑风林 %d 日 青阳城 %d 日" % [GameState.dun_speed(), GameState.travel_days(700), GameState.travel_days(420)])
	GameState.learned_dun["dn_yufeng"] = 1
	GameState.equip_dun("dn_yufeng")
	print("[m2] 御风诀一重 遁速 %.0f 黑风林 %d 日" % [GameState.dun_speed(), GameState.travel_days(700)])
	GameState.realm_idx = 10
	print("[m2] 筑基+御风 遁速 %.0f 黑风林 %d 日" % [GameState.dun_speed(), GameState.travel_days(700)])
	GameState.realm_idx = r0
	GameState.refresh_market(true)
	var st0 := GameState.spirit_stones
	GameState.backpack[15] = GameData.make_item("herb_xuezhi", 2)
	var sp := GameState.sell_price(GameState.backpack[15])
	GameState.sell_item("backpack", 15)
	print("[m2] 卖血灵芝×2 估价%d 售得 %d（行情 %s）灵石 %d→%d" % [GameData.ITEMS["herb_xuezhi"]["value"], sp, GameState.market_mods.get("herb_xuezhi", 1.0), st0, GameState.spirit_stones])
	GameState.spirit_stones = 2000
	GameState.buy_stock(0)
	print("[m2] 买 %s 后灵石 %d 货架余 %d" % [GameState.market_stock[0]["key"], GameState.spirit_stones, GameState.market_stock[0]["count"]])
	GameState.refresh_bounties(true)
	GameState.accept_bounty(0)
	var bn := String(GameState.bounties[0]["name"])
	GameState.on_cultivator_killed(bn, false)
	GameState.claim_bounty(0)
	print("[m2] 悬赏 %s 伏诛领赏后灵石 %d 杀孽 %d" % [bn, GameState.spirit_stones, GameState.sin])
	for k in range(3):
		GameState.on_cultivator_killed("路人%d" % k, false)
	GameState.on_cultivator_killed("先动手者", true)
	print("[m2] 杀三名路人+一名先动手者 → 杀孽 %d 通缉 %d" % [GameState.sin, GameState.wanted_reward()])
	GameState.buy_cave(1)
	var d0 := GameState.day
	GameState.advance_day(1)
	print("[m2] 洞府 %s 灵石 %d day %d→%d" % [GameState.cave_name(), GameState.spirit_stones, d0, GameState.day])
	GameState.backpack[15] = GameData.make_dun_slip("dn_tuxing")
	var loc0 := GameState.current_location
	GameState.current_location = "cave"
	GameState.comprehend_slip("backpack", 15)
	GameState.current_location = loc0
	print("[m2] 参悟土行遁法 → 已学 %s 运转 %s" % [GameState.learned_dun, GameState.equipped_dun])
	# 法宝 / 底牌逐一催动一遍（常用 + 底牌），检查不报错
	pl.broken_stun_timer = 0.0
	for fid in ["fb_bagua", "fb_kunxian", "mf_xuedun", "mf_tianmo", "fb_zijin", "fb_feidao", "mf_ranshou"]:
		GameState.artifact_arr[0] = GameData.make_item(fid, 1)
		GameState.trump_arr[0] = GameData.make_item(fid, 1)
		GameState.trump_spent = false
		pl.hp = pl.max_hp
		pl.use_artifact_slot(false)
		var hp_a := pl.hp
		pl.use_artifact_slot(true)
		print("[power] 法宝 %s 驾驭=%s 常用后血 %.0f 底牌后血 %.0f 已出=%s" % [fid, GameData.is_mastered(GameState.trump_arr[0]), hp_a, pl.hp, GameState.trump_spent])
		await get_tree().create_timer(0.05).timeout
	# 青阳城：逐个走到交互点按 E
	world.load_city()
	await get_tree().process_frame
	for it in world.get_interactables():
		world.player.global_position = it["pos"]
		world._update_nearest_interactable(0.0)
		var k := String(world.nearest_target.get("kind", ""))
		if k == "city_gate":
			continue
		world.trigger_interact_once()
		await get_tree().process_frame
		print("[city] %s → 面板=%s 页=%s" % [k, hud.city_panel.visible, hud.m2.city_tab])
		hud.close_all_modals()
	world.player.mp = 999.0
	GameState.cooldowns.clear()
	world.player.use_artifact_slot(false)
	print("[city] 禁斗：法宝格冷却=%s 地点=%s" % [GameState.cooldowns.size(), GameState.current_location])
	var dd := GameState.day
	world.player.global_position = Vector2(24.0, 7.0) * WorldStage.TS
	world._update_nearest_interactable(0.0)
	world.trigger_interact_once()
	await get_tree().process_frame
	print("[city] 出城门 → 地点 %s day %d→%d 场景交互点 %d" % [GameState.current_location, dd, GameState.day, world.get_interactables().size()])
	# 凌霄宗：入门 / 任务 / 交付 / 兑换 / 晋升 / 御剑
	_on_travel("lingxiao")
	await get_tree().process_frame
	print("[sect] 舆图启程凌霄宗 → 地点 %s 交互点 %d" % [GameState.current_location, world.get_interactables().size()])
	for pp in [Vector2(30, 96), Vector2(30, 58), Vector2(30, 25)]:
		world.player.global_position = pp * WorldStage.TS
		world.player.reset_physics_interpolation()
		await get_tree().create_timer(1.0).timeout
		var tp := 0.0
		for k in range(60):
			await get_tree().process_frame
			tp += Performance.get_monitor(Performance.TIME_PROCESS)
		print("[sect] 帧率 %d fps · 逻辑 %.2f ms/帧 · 绘制调用 %d @ %s" % [Engine.get_frames_per_second(), tp / 60.0 * 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), pp])
	for it in world.get_interactables():
		world.player.global_position = it["pos"]
		world._update_nearest_interactable(0.0)
		var sk := String(world.nearest_target.get("kind", ""))
		if sk == "sect_exit":
			continue
		world.trigger_interact_once()
		await get_tree().process_frame
		print("[sect] %s → 面板=%s 页=%s" % [sk, hud.sect_panel.visible, hud.sect.tab])
		hud.close_all_modals()
	GameState.realm_idx = 0
	print("[sect] 炼气一层入宗=%s" % GameState.join_sect())
	GameState.realm_idx = 4
	print("[sect] 炼气五层入宗=%s 身份 %s 贡献 %d" % [GameState.join_sect(), GameState.sect_rank_name(), GameState.contrib])
	GameState.refresh_sect_tasks(true)
	var types := []
	for t in GameState.sect_tasks:
		types.append(t["type"])
	print("[sect] 任务 %s" % [types])
	for i in range(GameState.sect_tasks.size()):
		GameState.accept_sect_task(i)
	print("[sect] 领了 %d 件（上限 2）" % GameState.active_sect_task_count())
	for i in range(GameState.sect_tasks.size()):
		var t: Dictionary = GameState.sect_tasks[i]
		if not t["accepted"]:
			continue
		if t["type"] == "gather":
			GameState.backpack[14] = GameData.make_item(String(t["item"]), int(t["need"]))
		elif t["type"] == "hunt":
			for k in range(int(t["need"])):
				GameState.on_monster_killed()
		else:
			GameState.on_cultivator_killed(String(t["name"]), false)
		var c0 := GameState.contrib
		GameState.submit_sect_task(i)
		print("[sect] 交付 %s：贡献 %d→%d 杀孽 %d" % [t["title"], c0, GameState.contrib, GameState.sin])
	GameState.sect_tasks.append({"type": "slay", "title": "缉杀测试", "name": "测试魔修", "faction": "魔道奸细", "realm": 2, "contrib": 110, "stones": 30,
		"desc": "", "accepted": true, "done": false, "claimed": false, "prog": 0, "need": 1})
	var tg := GameState.active_bounty_targets()
	var sin0 := GameState.sin
	GameState.on_cultivator_killed("测试魔修", false)
	var c1 := GameState.contrib
	GameState.submit_sect_task(GameState.sect_tasks.size() - 1)
	print("[sect] 缉杀：林中目标标签 %s · 杀后杀孽 %d→%d · 贡献 %d→%d" % [tg[tg.size() - 1].get("tag", "?"), sin0, GameState.sin, c1, GameState.contrib])
	GameState.contrib = 2000
	GameState.contrib_total = 1200
	# 内门只经外门大比前三：凭贡献晋升应当失败；这里直接记作大比第三名，再测内门兑换
	print("[sect] 凭贡献晋升内门=%s（应为 false）" % GameState.promote())
	GameState.sect_rank = 1
	print("[sect] 记作大比前三 → 身份 %s" % GameState.sect_rank_name())
	var ct0 := GameState.cave_tier
	for i in range(GameData.SECT_SHOP.size()):
		if String(GameData.SECT_SHOP[i]["key"]) == "cave:3" or String(GameData.SECT_SHOP[i]["key"]) == "dun:dn_zidian":
			GameState.buy_sect_item(i)
	print("[sect] 兑换后 洞府 %d→%d 贡献 %d" % [ct0, GameState.cave_tier, GameState.contrib])
	var sp0 := world.player.global_position
	GameState.realm_idx = 10
	_toggle_yujian()
	print("[sect] 筑基御剑=%s" % GameState.yujian_on)
	_toggle_yujian()
	GameState.realm_idx = 4
	var d1 := GameState.day
	_on_travel("qingyang")
	await get_tree().process_frame
	print("[city] 舆图启程青阳城 → 地点 %s day %d→%d 交互点 %d" % [GameState.current_location, d1, GameState.day, world.get_interactables().size()])
	get_tree().quit()


# 美术接入自检：洞府（新木人桩/蒲团）+ 身死残碑弹窗
func _run_art_test() -> void:
	var out_dir := ProjectSettings.globalize_path("res://preview_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/12_cave_new_props.png")
	GameState.trigger_permadeath("于黑风林力战不敌，道消身陨", "血煞魔修·厉九阴")
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/13_epitaph.png")
	# 撤离传送阵光圈（原先被 z_index=-1 压在地砖下）
	hud.epitaph_panel.visible = false
	hud.modal_backdrop.visible = false
	GameState.is_dead = false
	world.load_black_wind_forest()
	await get_tree().create_timer(0.2).timeout
	world.player.global_position = Vector2(8.5 * 48, 10.5 * 48)
	world.cam.global_position = world.player.global_position
	world.cam.reset_smoothing()
	await get_tree().create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/14_extract_ring.png")
	get_tree().quit()


# 筑基前辈专属帧检阅：3 方向 × 8 种动作定格方阵（检查每张帧与握兵锚点）
func _run_elder_test() -> void:
	var out_dir := ProjectSettings.globalize_path("res://preview_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	world.load_black_wind_forest()
	await get_tree().create_timer(0.2).timeout
	for c in world.get_combatants():
		if c != world.player:
			c.queue_free()
	var origin := Vector2(12 * 48, 14 * 48)
	world.player.global_position = origin + Vector2(437, 190) # 镜头跟随玩家：把隐身玩家放在方阵中心
	world.player.visible = false
	world.player.set_physics_process(false)
	for ch in world.ysort_layer.get_children():
		if not (ch is CultivatorActor):
			ch.visible = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var states := ["idle", "walk", "slash", "chop", "thrust", "cast", "dash", "hurt"]
	var dirs := ["down", "side", "up"]
	for r in range(dirs.size()):
		for c in range(states.size()):
			var e := CultivatorActor.new()
			world.ysort_layer.add_child(e)
			e.global_position = origin + Vector2(c * 125, r * 150)
			e.setup_ai(world, world.fx_mgr, rng, 10, true)
			e.set_physics_process(false)
			e.facing = dirs[r]
			e.ai_weapon = GameData.make_item("wp_chiyan" if states[c] == "chop" else "wp_gengjin", 1)
			match states[c]:
				"walk":
					e.walk_clock = 0.2
				"slash", "chop", "thrust":
					e.attack_anim_act = states[c]
					e.attack_duration = 0.4
					e.attack_timer = 0.2
				"cast":
					e.cast_anim_duration = 0.4
					e.cast_anim_timer = 0.2
				"dash":
					e.dash_duration = 0.4
					e.dash_timer = 0.2
				"hurt":
					e.broken_stun_timer = 0.5
			e.queue_redraw()
	world.cam.reset_smoothing()
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/15_elder_actions.png")
	get_tree().quit()


# 性能实测：黑风林混战 + 玩家每 0.5s 放一个技能，逐秒统计各系统脚本耗时（与窗口是否可见无关）
func _run_perf_test() -> void:
	PerfProbe.enabled = true
	world.load_black_wind_forest()
	await get_tree().create_timer(0.3).timeout
	var pl: CultivatorActor = world.player
	pl.global_position = Vector2(28.5 * 48, 24.5 * 48)
	pl.max_hp = 99999.0
	GameState.max_hp = 99999.0
	var skills := ["sk_qinglian", "sk_fenghua", "sk_wanjian", "sk_bingci", "sk_fenshan", "sk_tianjie", "sk_benlei", "sk_yehuo", "sk_hanwu", "sk_shuangtian"]
	var t := 0.0
	var next_cast := 0.0
	var next_log := 1.0
	var si := 0
	var worst := 0.0
	var worst_detail := ""
	var total := 0.0
	var frames := 0
	var last_us := Time.get_ticks_usec()
	while t < 12.0:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		t += (now - last_us) / 1000000.0
		last_us = now
		pl.hp = 99999.0
		GameState.hp = 99999.0
		var sum := 0.0
		var parts: Array[String] = []
		for k in PerfProbe.frame.keys():
			var ms: float = PerfProbe.frame[k] / 1000.0
			sum += ms
			if ms > 0.2:
				parts.append("%s %.1f" % [k, ms])
		PerfProbe.frame.clear()
		total += sum
		frames += 1
		if sum > worst:
			worst = sum
			worst_detail = ", ".join(parts)
		if t >= next_cast:
			next_cast += 0.5
			pl.mp = 999.0
			var foe := world.fx_mgr._find_nearest_enemy(pl.global_position, pl.team_id, 600.0)
			var tp: Vector2 = foe.global_position if foe != null else pl.global_position + Vector2(120, -60)
			pl.aim_dir = (tp - pl.global_position).normalized()
			var c0 := Time.get_ticks_usec()
			pl.cast_school_skill(skills[si % skills.size()], 3, tp)
			PerfProbe.frame["施法"] = Time.get_ticks_usec() - c0
			si += 1
		if t >= next_log:
			next_log += 1.0
			var fx := world.fx_mgr
			print("[perf] t=%4.1fs 脚本均值 %.2fms/帧 最重一帧 %.2fms (%s) | 顿帧%d次 | 粒子%d 飘字%d 法阵%d" % [t, total / maxf(1, frames), worst, worst_detail, fx.debug_hitstop_count, fx._particles.size(), fx._float_texts.size(), fx._zones.size()])
			fx.debug_hitstop_count = 0
			worst = 0.0
			total = 0.0
			frames = 0
	get_tree().quit()


# 特效实测：黑风林空地，逐个施放技能，在动画峰值截图并拼成对照表 preview_shots/16_fx_*.png
func _run_fx_test() -> void:
	var out_dir := ProjectSettings.globalize_path("res://preview_shots")
	world.load_black_wind_forest()
	await get_tree().create_timer(0.3).timeout
	var pl: CultivatorActor = world.player
	pl.max_hp = 99999.0
	GameState.max_hp = 99999.0
	var base := Vector2(14 * 48, 37 * 48)
	var tgt := base + Vector2(170, -10)
	for ch in world.ysort_layer.get_children():
		if ch is CultivatorActor and ch != pl or ch is MonsterActor:
			ch.queue_free()
	await get_tree().process_frame
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var foes: Array = []
	for i in range(3):
		var ai := CultivatorActor.new()
		world.ysort_layer.add_child(ai)
		ai.global_position = tgt + Vector2(-30 + i * 34, -24 + (i % 2) * 40)
		ai.reset_physics_interpolation()
		ai.setup_ai(world, world.fx_mgr, rng, 0, true)
		ai.max_hp = 99999.0
		ai.hp = 99999.0
		ai.set_physics_process(false)
		foes.append(ai)
	var fx := world.fx_mgr
	var cases := [
		["普攻剑弧", "slash", 0.16], ["突刺剑芒", "thrust", 0.07], ["破罡绝杀", "execute", 0.10],
		["闪身", "dash", 0.08], ["分光化影", "sk_fenghua", 0.22], ["万剑归宗", "sk_wanjian", 0.42], ["万剑归宗·落地", "sk_wanjian", 0.62],
		["剑开天门·天门", "mind_taibai", 0.80], ["剑开天门·巨剑", "mind_taibai", 1.06], ["剑开天门·落地", "mind_taibai", 1.34],
		["青莲剑域", "sk_qinglian", 0.7], ["焚山裂地", "sk_fenshan", 0.2], ["业火红莲", "sk_yehuo", 0.16],
		["赤炎护心罡", "sk_chiyan_gang", 0.7], ["玄冰刺骨", "sk_bingci", 0.42], ["沧澜寒雾", "sk_hanwu", 0.6],
		["霜天绝灭·蓄", "sk_shuangtian", 0.22], ["霜天绝灭·落", "sk_shuangtian", 0.55], ["九霄天劫·蓄", "sk_tianjie", 0.2],
		["九霄天劫·落", "sk_tianjie", 0.47], ["奔雷入体", "sk_benlei", 0.16], ["青玉回春", "sk_huichun", 0.28],
	]
	var shots: Array[Image] = []
	for c in cases:
		fx.clear_all()
		pl.global_position = base
		pl.reset_physics_interpolation()
		pl.mp = 999.0
		pl.hp = 99999.0
		for f in foes:
			f.hp = 99999.0
			f.burn_timer = 0.0
		world.cam.global_position = base + Vector2(0, -24)
		world.cam.reset_smoothing()
		await get_tree().create_timer(0.15).timeout
		var dir := (tgt - base).normalized()
		var o := base + Vector2(0, -26)
		match String(c[1]):
			"slash":
				fx.spawn_slash_arc(o, dir, Color(0.55, 0.96, 0.94), 1.0)
				for fi in range(foes.size()):
					fx.magic_kind = ["", "ice", "fire"][fi % 3]
					fx.apply_hit_with_affixes(pl, foes[fi], 10.0 + fi * 37.0, dir * 50.0, Color(0.55, 0.96, 0.94), [], 0.0, fi == 1)
					fx.magic_kind = ""
			"thrust":
				fx.spawn_thrust_beam(o, o + dir * 150.0, Color(0.55, 0.96, 0.94), 16.0)
			"execute":
				fx.spawn_execute_cross(foes[1].global_position + Vector2(0, -28))
			"mind_taibai":
				fx.start_mind_art(pl, "xf_taibai", 3, 60.0)
			"dash":
				fx.spawn_vfx("dash", base + Vector2(0, -6), {"ground": true, "rot": 0.0, "scale": 0.75, "color": Color(0.92, 0.90, 0.84, 0.85), "life": 0.34})
			_:
				pl.cast_school_skill(String(c[1]), 3, tgt)
		await get_tree().create_timer(float(c[2])).timeout
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var crop := img.get_region(Rect2i(330, 150, 620, 400))
		shots.append(crop)
		await get_tree().create_timer(0.8).timeout
	# 拼图：3 列
	var cols := 3
	var cw := 620
	var chh := 400
	var rows_n := int(ceil(shots.size() / float(cols)))
	var sheet := Image.create(cw * cols + (cols + 1) * 6, chh * rows_n + (rows_n + 1) * 6, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.1, 0.1, 0.12))
	for i in range(shots.size()):
		var sh: Image = shots[i]
		sh.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(sh, Rect2i(0, 0, cw, chh), Vector2i(6 + (i % cols) * (cw + 6), 6 + (i / cols) * (chh + 6)))
	var half := (rows_n / 2) * (chh + 6) + 6
	sheet.get_region(Rect2i(0, 0, sheet.get_width(), half)).save_png(out_dir + "/16_fx_a.png")
	sheet.get_region(Rect2i(0, half - 6, sheet.get_width(), sheet.get_height() - half + 6)).save_png(out_dir + "/16_fx_b.png")
	print("fx test done: ", shots.size(), " shots")
	get_tree().quit()


# 宗门三类场景取景：外门 / 主峰 / 次峰模板（含全景俯瞰）与接引台面板
func _shot(out_dir: String, name: String, tile: Vector2, wait := 1.0) -> void:
	world.player.global_position = tile * WorldStage.TS
	world.player.reset_physics_interpolation()
	world.cam.global_position = world.player.global_position
	world.cam.reset_smoothing()
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/%s.png" % name)


func _overview(out_dir: String, name: String, tile: Vector2, zoom: float) -> void:
	hud.visible = false
	var z0 := world.cam.zoom
	var lim := [world.cam.limit_left, world.cam.limit_top, world.cam.limit_right, world.cam.limit_bottom]
	world.cam.limit_left = -10000000
	world.cam.limit_top = -10000000
	world.cam.limit_right = 10000000
	world.cam.limit_bottom = 10000000
	world.cam.zoom = Vector2(zoom, zoom)
	await _shot(out_dir, name, tile, 0.8)
	world.cam.zoom = z0
	world.cam.limit_left = lim[0]
	world.cam.limit_top = lim[1]
	world.cam.limit_right = lim[2]
	world.cam.limit_bottom = lim[3]
	hud.visible = true


func _run_sect_capture() -> void:
	var out_dir := ProjectSettings.globalize_path("res://preview_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	GameState.realm_idx = 4
	GameState.join_sect()
	GameState.sect_rank = 1
	world.load_sect("outer")
	hud.refresh_stats()
	for s in [["10a_outer_arena", Vector2(30.0, 37.0)], ["10b_outer_lecture", Vector2(30.0, 17.0)],
			["10c_outer_dorms", Vector2(9.0, 31.0)], ["10d_outer_chores", Vector2(51.0, 32.0)],
			["10g_outer_gate", Vector2(30.0, 99.0)], ["10h_outer_notice", Vector2(30.0, 26.5)]]:
		await _shot(out_dir, String(s[0]), s[1])
	await _overview(out_dir, "10e_outer_overview", Vector2(30.0, 30.0), 0.40)
	if "--outer-only" in OS.get_cmdline_user_args():
		print("[sect-shots] done")
		get_tree().quit()
		return
	hud.open_sect("portal")
	await get_tree().create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/10f_portal_panel.png")
	hud.close_all_modals()
	_on_sect_travel("main")
	for s in [["11a_main_portal", Vector2(30.0, 70.0)], ["11b_main_tianshu", Vector2(30.0, 58.0)],
			["11c_main_hall", Vector2(30.0, 34.0)], ["11d_main_ancestral", Vector2(30.0, 15.0)],
			["11e_main_seclusion", Vector2(52.0, 9.0)]]:
		await _shot(out_dir, String(s[0]), s[1])
	await _overview(out_dir, "11f_main_overview_low", Vector2(30.0, 58.0), 0.40)
	await _overview(out_dir, "11g_main_overview_high", Vector2(30.0, 22.0), 0.40)
	_on_sect_travel("outer")
	_on_sect_travel("danxia")
	for s in [["12a_peak_plaza", Vector2(30.0, 51.0)], ["12b_peak_hall", Vector2(30.0, 27.0)],
			["12c_peak_west", Vector2(7.0, 28.0)], ["12d_peak_east", Vector2(52.0, 25.0)], ["12e_peak_cliff", Vector2(30.0, 12.0)]]:
		await _shot(out_dir, String(s[0]), s[1])
	await _overview(out_dir, "12f_peak_overview", Vector2(30.0, 36.0), 0.36)
	# 其余各峰问道坪各一张（模板换色换地标）
	for pid in GameData.SECT_PEAK_ORDER:
		GameState.sect_area = "outer"
		world.load_sect(String(pid), true)
		await _shot(out_dir, "13_peak_" + String(pid), Vector2(30.0, 51.5), 0.7)
	print("[sect-shots] done")
	get_tree().quit()


# 外门大比自测：报名 → 八强实战截图 → 四强（真实伤害触发点到为止）→ 决赛（玩家被打到判负）→ 名次与晋升
func _snap(out_dir: String, name: String, wait := 0.3) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/%s.png" % name)


func _run_tourney_test() -> void:
	var out_dir := ProjectSettings.globalize_path("res://preview_shots")
	GameState.realm_idx = 8
	GameState.join_sect()
	GameState.day = 25
	world.load_sect("outer")
	world.player.global_position = Vector2(30.0, 37.4) * WorldStage.TS
	world.player.reset_physics_interpolation()
	world.cam.global_position = world.player.global_position
	world.cam.reset_smoothing()
	print("[tourney] 炼气九层 第25日 动作=", GameState.tourney_action())
	GameState.realm_idx = 9
	GameState.recalc_max_stats(true)
	world.player.sync_from_gamestate()
	print("[tourney] 炼气圆满 第25日 动作=", GameState.tourney_action())
	hud.open_sect("tourney")
	await _snap(out_dir, "14a_tourney_wait")
	_on_tourney_action("wait")
	print("[tourney] 静候后 第%d日 动作=%s 开放=%s" % [GameState.day, GameState.tourney_action(), GameState.tourney_open_now()])
	_on_tourney_action("enter")
	await _snap(out_dir, "14b_duel_qf", 1.6)
	print("[tourney] 擂台 地点=%s 对手=%s 境界=%d" % [GameState.current_location, world._duel_foe.actor_name, world._duel_foe.realm_idx])
	world.duel_yield(world._duel_foe)
	await get_tree().create_timer(2.6).timeout
	await _snap(out_dir, "14c_tourney_after_qf", 0.4)
	print("[tourney] 八强后 stage=%s qf_w=%s" % [GameState.tourney["stage"], GameState.tourney["qf_w"]])
	# 四强：用真实伤害把对手打到一成五以下，应判负而不身死
	_on_tourney_action("next")
	await get_tree().create_timer(1.0).timeout
	var foe: CultivatorActor = world._duel_foe
	foe.take_damage(foe.max_hp * 0.92, Vector2.ZERO, world.player, false, 0.0)
	print("[tourney] 四强 对手受重创：死亡=%s 气血=%d/%d 比试结束=%s" % [foe.is_dead, int(foe.hp), int(foe.max_hp), world._duel_over])
	foe.take_damage(999.0, Vector2.ZERO, world.player, false, 0.0)
	print("[tourney] 结束后再打：死亡=%s 气血=%d" % [foe.is_dead, int(foe.hp)])
	await get_tree().create_timer(2.6).timeout
	print("[tourney] 四强后 stage=%s sf_w=%s sf_l=%s" % [GameState.tourney["stage"], GameState.tourney["sf_w"], GameState.tourney["sf_l"]])
	# 决赛：玩家被打到一成五以下 → 判负、不身死、第二名、晋升内门
	_on_tourney_action("next")
	await get_tree().create_timer(1.0).timeout
	world.player.take_damage(world.player.max_hp * 0.95, Vector2.ZERO, world._duel_foe, false, 0.0)
	print("[tourney] 决赛 玩家受重创：身死=%s 气血=%d 比试结束=%s" % [GameState.is_dead, int(GameState.hp), world._duel_over])
	await get_tree().create_timer(2.6).timeout
	await _snap(out_dir, "14d_tourney_done", 0.4)
	print("[tourney] 结束 名次=%d 身份=%s 灵石=%d 贡献=%d 动作=%s" % [GameState.tourney["place"], GameState.sect_rank_name(), GameState.spirit_stones, GameState.contrib, GameState.tourney_action()])
	hud.close_all_modals()
	hud.open_sect("hall")
	await _snap(out_dir, "14e_rank_cards")
	print("[tourney-test] done")
	get_tree().quit()
