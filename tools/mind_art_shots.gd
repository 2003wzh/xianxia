# godot --fixed-fps 60 -- --mind-art-shots [--mind-art-frames]
# 关键帧按招式进度取样。连续帧保留顿帧和慢镜，按 30 fps 读取 frames/%04d.png。
extends Node

const MINDS := ["xf_taibai", "xf_xuesha", "xf_xuanming", "xf_zixiao"]
const SHOT_TIMES := [0.48, 1.00, 1.29, 1.49]
const CENTER := Vector2(28.5, 21.0) * WorldStage.TS + Vector2(0, 66)
const FOES := [
	["wolf", Vector2(-216, -72)], ["wolf", Vector2(165, -125)],
	["spider", Vector2(-150, 126)], ["wolf", Vector2(215, 92)],
]

var world: WorldStage
var hud: HudUI
var out_dir := ProjectSettings.globalize_path("res://").path_join("../shots/mind_art").simplify_path()
var frames := false
var frame_number := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	frames = "--mind-art-frames" in OS.get_cmdline_user_args()
	var folder := out_dir.path_join("frames") if frames else out_dir
	if DisplayServer.get_name() == "headless" or DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_error("[mind-art-shots] 需要图形窗口和可写目录 " + folder)
		get_tree().quit(1)
		return
	world = get_parent().get("world") as WorldStage
	hud = get_parent().get("hud") as HudUI
	world.load_black_wind_forest()
	hud.toast_vbox.hide()
	hud._play_t = 46.0
	for id in MINDS:
		_prepare(id)
		for i in range(18):
			await RenderingServer.frame_post_draw
		if not world.player.try_mind_art() or not (await _capture(id)):
			push_error("[mind-art-shots] 未能完成 " + id)
			get_tree().quit(1)
			return
	print("[mind-art-shots] %d 张关键帧，%d 张连续帧，%s" % [MINDS.size() * SHOT_TIMES.size(), frame_number, out_dir])
	get_tree().quit()


func _prepare(id: String) -> void:
	var player := world.player
	world.fx_mgr.clear_all()
	for actor in world.get_combatants():
		if actor != player:
			actor.queue_free()
	world._combatants.clear()
	world._combatants.append(player)
	GameState.mark_raid_start()
	GameState.combat_last_t = -100.0
	GameState.learned_mind_methods[id] = 3
	GameState.equipped_mind_method = id
	GameState.mind_art_cd = 0.0
	GameState.mp = GameState.max_mp
	GameState.hp = floorf(GameState.max_hp * 0.75)
	player.sync_from_gamestate()
	player.hp_trail = player.hp
	player.thunder_charge = 0.0
	player.global_position = CENTER
	player.reset_physics_interpolation()
	world.cam.global_position = CENTER + Vector2(0, -24)
	world.cam.reset_smoothing()
	hud.refresh_stats()
	seed(8361)
	for spec in FOES:
		var foe := MonsterActor.new()
		world.ysort_layer.add_child(foe)
		foe.setup_monster(spec[0], world, world.fx_mgr, CENTER + spec[1])
		# 保留受击、击退、冰封和灼焚动画，只暂停追击和主动攻击。
		foe.move_speed = 0.0
		foe._atk_cd = 10.0
		foe.max_hp = 240.0
		foe.hp = foe.max_hp
		foe.hp_trail = foe.max_hp
		foe.max_poise = 150.0
		foe.poise = foe.max_poise
		world._combatants.append(foe)


func _capture(id: String) -> bool:
	var art := world.fx_mgr._mind_art
	var index := 0
	for tick in range(138):
		await RenderingServer.frame_post_draw
		var still: bool = index < SHOT_TIMES.size() and art.elapsed >= SHOT_TIMES[index]
		var video := frames and tick % 2 == 0
		if not still and not video:
			continue
		var image := get_viewport().get_texture().get_image()
		if still:
			var file := "%s_%03d.png" % [id, roundi(SHOT_TIMES[index] * 100)]
			if image.save_png(out_dir.path_join(file)) != OK:
				return false
			print("[mind-art-shots] %s @ %.3f" % [file, art.elapsed])
			index += 1
			if not frames and index == SHOT_TIMES.size():
				break
		if video:
			if image.save_png(out_dir.path_join("frames/%04d.png" % frame_number)) != OK:
				return false
			frame_number += 1
	return index == SHOT_TIMES.size()
