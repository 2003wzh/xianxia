# 从项目目录运行 godot --headless --fixed-fps 60 -- --mind-art-test
# 使用真实主控、角色和试剑木桩，失败以非零状态退出。
extends Node

const MINDS := ["xf_taibai", "xf_xuesha", "xf_xuanming", "xf_zixiao"]

var world: WorldStage
var hud: HudUI
var failures := 0


func _ready() -> void:
	get_tree().create_timer(30.0, true, false, true).timeout.connect(func():
		push_error("[mind-art-test] 测试超时")
		get_tree().quit(1)
	)
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("[mind-art-test] " + message)


func _press_t() -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_T
		event.pressed = down
		get_viewport().push_input(event, true)


func _expect_blocked(reason: String) -> void:
	var mp := world.player.mp
	var cd := GameState.mind_art_cd
	_check(not world.player.try_mind_art(), reason + "仍可释放")
	_check(world.player.mp == mp and GameState.mp == mp and GameState.mind_art_cd == cd, reason + "错误扣费或改变冷却")


func _test_gates() -> void:
	var p := world.player
	hud.toggle_inventory()
	_check(hud.is_modal_open(), "背包未打开")
	_press_t()
	_check(GameState.mind_art_cd == 0.0 and p.mp == p.max_mp, "背包打开时 T 仍生效")
	hud.close_all_modals()
	for location in ["city", "sect"]:
		GameState.current_location = location
		_expect_blocked("禁斗区域 " + location)
	GameState.current_location = "cave"
	var equipped := GameState.equipped_mind_method
	GameState.equipped_mind_method = ""
	_expect_blocked("未主修心法时")
	GameState.equipped_mind_method = equipped
	GameState.yujian_on = true
	_expect_blocked("御剑时")
	GameState.yujian_on = false
	p.frozen_timer = 1.0
	_expect_blocked("冰封时")
	p.frozen_timer = 0.0
	p.broken_stun_timer = 1.0
	_expect_blocked("破罡时")
	p.broken_stun_timer = 0.0
	p.hitstun_timer = 1.0
	_expect_blocked("受击僵直时")
	p.hitstun_timer = 0.0
	p.channel_extract_timer = 1.0
	_expect_blocked("遁符引导时")
	p.channel_extract_timer = 0.0
	p.is_dead = true
	_expect_blocked("死亡时")
	p.is_dead = false
	p.mp = 0.0
	GameState.mp = 0.0
	_expect_blocked("缺灵时")
	p.mp = p.max_mp
	GameState.mp = p.mp


func _dummy(offset: Vector2) -> PracticeDummy:
	var dummy := PracticeDummy.new()
	world.ysort_layer.add_child(dummy)
	dummy.setup_dummy(world, world.fx_mgr, world.player.global_position + offset)
	world._combatants.append(dummy)
	return dummy


func _check_effects(id: String, target: PracticeDummy, hp_before: float) -> void:
	# 逐帧观察状态，计时随游戏一起减速，避免顿帧导致漏判中途的冰封或剑印。
	var window := get_tree().create_timer(2.05)
	var first_hit := -1.0
	var previous_damage := 0
	var finisher := false
	var marks: Array[int] = []
	var burned := false
	var frozen_damage := -1
	var shattered := false
	while window.time_left > 0.0:
		await get_tree().process_frame
		if world.fx_mgr._mind_art == null:
			continue
		var t := float(world.fx_mgr._mind_art.elapsed)
		if target.combo_dmg_total > previous_damage:
			if first_hit < 0.0:
				first_hit = t
			if t >= 1.15 and t <= 1.40:
				finisher = true
			previous_damage = target.combo_dmg_total
		match id:
			"xf_taibai":
				if target.sword_marks > 0 and (marks.is_empty() or marks.back() != target.sword_marks):
					marks.append(target.sword_marks)
			"xf_xuesha":
				burned = burned or (target.burn_timer > 0.0 and target.burn_dps > 0.0)
			"xf_xuanming":
				if target.frozen_timer > 0.0:
					frozen_damage = target.combo_dmg_total
				elif frozen_damage >= 0 and target.combo_dmg_total > frozen_damage:
					shattered = true
	_check(first_hit >= 0.25 and first_hit <= 0.5, id + " 首击时间异常 %.3f" % first_hit)
	_check(finisher, id + " 未检测到收势伤害")
	_check(world.fx_mgr._mind_art == null, id + " 绝技未结束")
	match id:
		"xf_taibai":
			_check(marks == [1, 2, 3] and target.sword_marks == 3, "三轮剑雨应依次叠至三印，实际 %s" % [marks])
		"xf_xuesha":
			_check(burned, "血煞未造成灼焚")
			_check(is_equal_approx(world.player.hp - hp_before, 18.0) and world.player.hp == GameState.hp, "一重血煞应回复三次共 18 点气血")
		"xf_xuanming":
			_check(frozen_damage >= 0 and shattered and target.frozen_timer == 0.0, "玄冥未先冰封再碎冰伤敌")
		"xf_zixiao":
			_check(is_equal_approx(world.player.thunder_charge, 40.0), "一重紫霄应蓄雷 40 点")


func _test_cast(id: String, next_id: String) -> void:
	var art: Dictionary = GameData.MIND_ARTS[id]
	var radius := float(art["radius"])
	var p := world.player
	var inside := _dummy(Vector2.LEFT * radius * 0.9)
	var outside := _dummy(Vector2.DOWN * (radius + 96.0))
	var ally := _dummy(Vector2.UP * 130.0)
	ally.team_id = p.team_id
	var near := _dummy(Vector2(90, 100))
	var slots := GameState.hotbar.duplicate(true)
	_check(GameState.equip_mind_method(id), id + " 未成功切换")
	if id == "xf_xuesha":
		p.hp = p.max_hp * 0.5
		GameState.hp = p.hp
	p.thunder_charge = 0.0
	var before := p.mp
	var hp_before := p.hp
	_press_t()
	_check(is_equal_approx(before - p.mp, float(art["mp"])) and GameState.mp == p.mp, id + " 按 T 消耗错误")
	_check(is_equal_approx(GameState.mind_art_cd, float(art["cd"])), id + " 初始冷却错误")
	_check(GameState.hotbar == slots and GameState.cooldowns.is_empty(), id + " 影响普通快捷栏")
	await _check_effects(id, near, hp_before)
	_check(near.combo_dmg_total > 0 and inside.combo_dmg_total > 0, id + " 未命中范围内多个目标")
	_check(outside.combo_dmg_total == 0 and ally.combo_dmg_total == 0, id + " 误伤远处目标或友方")
	_check(GameState.mind_art_cd > 0.0 and GameState.mind_art_cd < float(art["cd"]), id + " 冷却没有正常计时")
	var cd := GameState.mind_art_cd
	_check(GameState.equip_mind_method(next_id) and GameState.mind_art_cd == cd, id + " 换主修重置了冷却")
	_expect_blocked("更换主修且尚在冷却时")
	print("[mind-art-test] %s 近处 %d，边缘 %d，圈外 %d，友方 %d" % [
		art["name"], near.combo_dmg_total, inside.combo_dmg_total, outside.combo_dmg_total, ally.combo_dmg_total])
	# 重新放置木桩以隔离持续伤害，快进至冷却最后一帧。
	GameState.mp = GameState.max_mp
	GameState.hp = GameState.max_hp
	world.load_cave()
	GameState.mind_art_cd = 0.01
	await get_tree().create_timer(0.06).timeout
	_check(GameState.mind_art_cd == 0.0, "冷却未清零")


func _run() -> void:
	world = get_parent().get("world") as WorldStage
	hud = get_parent().get("hud") as HudUI
	await get_tree().process_frame
	_test_gates()
	for bag in ["backpack", "stash"]:
		var items := GameState.get_container_array(bag)
		for i in range(items.size()):
			if items[i] != null and items[i].get("kind") == "mind_slip":
				_check(GameState.comprehend_slip(bag, i), "心法玉简参悟失败")
	for i in range(MINDS.size()):
		await _test_cast(MINDS[i], MINDS[(i + 1) % MINDS.size()])

	# T 发出后立即重载相同地点，旧场地的延时伤害不得落到新木桩。
	_check(world.player.try_mind_art(), "冷却结束仍不能释放")
	world.load_cave()
	var fresh := _dummy(Vector2.LEFT * 130.0)
	await get_tree().create_timer(2.05).timeout
	_check(fresh.combo_dmg_total == 0, "旧绝技跨场景造成伤害")
	GameState.start_new_run()
	_check(GameState.mind_art_cd == 0.0, "轮回后仍在冷却")
	print("[mind-art-test] ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)
