# 左上状态图标：圆形墨印，增益青墨圈 / 减益朱砂圈，墨圈随剩余时间褪去，右下标层数
class_name HudStatusRow
extends Control

var world: WorldStage
const D := 30.0
const GAP := 6.0
var _items: Array = []
var _max_seen := {}

# key: [图标, 名称, 说明, 是否减益]
const DEFS := {
	"shield": ["st_shield", "护体罡气", "吸收伤害，破盾或时限到即散", false],
	"stealth": ["st_stealth", "敛息隐匿", "敌人难以察觉；下一击触发破隐暗袭", false],
	"speed": ["st_speed", "身轻如燕", "移动速度提升", false],
	"regen": ["st_regen", "回元", "持续回复气血", false],
	"counter": ["st_counter", "极影破招", "下一剑 1.85 倍必暴破防", false],
	"benlei": ["st_benlei", "奔雷", "紫霄雷意加身，身法迅疾", false],
	"berserk": ["st_berserk", "燃血暴走", "攻势暴涨，气血持续流失", false],
	"burn": ["st_burn", "灼焚", "持续受到火焰伤害", true],
	"frost": ["st_frost", "寒霜", "叠满三层将被冰封", true],
	"frozen": ["st_frost", "冰封", "无法行动", true],
	"mark": ["st_mark", "引雷印", "受到雷法时额外遭雷劫", true],
	"break": ["st_break", "破防", "护体韧性崩溃，受伤加重", true],
	"chill": ["st_frost", "寒气侵体", "移动减缓", true],
}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(10 * (D + GAP), D + 4)


func _process(_d: float) -> void:
	_collect()
	queue_redraw()


func _add(key: String, left: float, stacks := 0, label := "") -> void:
	if left <= 0.0 and stacks <= 0:
		_max_seen.erase(key)
		return
	var m := float(_max_seen.get(key, 0.0))
	if left > m + 0.05:
		m = left
		_max_seen[key] = m
	_items.append({"key": key, "ratio": (left / m) if m > 0.0 else 1.0, "stacks": stacks, "label": label, "left": left})


func _collect() -> void:
	_items.clear()
	if world == null or not is_instance_valid(world.player):
		return
	var p := world.player
	_add("shield", p.shield_timer if p.shield_hp > 0.5 else 0.0, 0, str(int(ceil(p.shield_hp))))
	_add("stealth", maxf(p.forced_stealth_timer, 0.01 if p.is_stealthed else 0.0))
	_add("speed", p.speed_boost_timer)
	_add("regen", p.regen_hot_timer)
	_add("counter", p.counter_ready_timer)
	_add("benlei", p.benlei_timer)
	_add("berserk", GameState.berserk_timer)
	_add("burn", p.burn_timer)
	if p.frozen_timer > 0.0:
		_add("frozen", p.frozen_timer)
	else:
		_add("frost", p.frost_decay_timer if p.frost_stacks > 0 else 0.0, p.frost_stacks)
	_add("mark", p.thunder_mark_timer)
	_add("break", p.broken_stun_timer)
	_add("chill", p.chill_timer)


func _draw() -> void:
	var disc := AssetDB.tex("ui/hud_disc.png")
	var fnt: Font = AssetDB.font_bold if AssetDB.font_bold != null else AssetDB.font_sans
	var x := 0.0
	# 增益在前、减益在后，中间空一格
	var buffs := _items.filter(func(it): return not bool(DEFS[it["key"]][3]))
	var debuffs := _items.filter(func(it): return bool(DEFS[it["key"]][3]))
	var ordered := buffs.duplicate()
	if not buffs.is_empty() and not debuffs.is_empty():
		ordered.append(null)
	ordered.append_array(debuffs)
	for it in ordered:
		if it == null:
			x += 8.0
			continue
		var df: Array = DEFS[it["key"]]
		var bad := bool(df[3])
		var c := Vector2(x + D * 0.5, D * 0.5 + 2)
		var rim := Color(0.86, 0.22, 0.16) if bad else Color(0.36, 0.84, 0.74)
		draw_circle(c, D * 0.5 - 1.0, Color(0.05, 0.06, 0.06, 0.78))
		var ic := AssetDB.tex("ui/%s.png" % df[0])
		if ic != null:
			var s := D * 0.62
			var asp := float(ic.get_width()) / float(ic.get_height())
			var sz := Vector2(s * minf(1.0, asp), s / maxf(1.0, asp))
			draw_texture_rect(ic, Rect2(c - sz * 0.5, sz), false, rim.lightened(0.55) if bad else Color(0.96, 0.98, 0.95))
		# 剩余时长：墨圈按顺时针褪去
		var r := float(it["ratio"])
		draw_arc(c, D * 0.5 - 1.0, -PI * 0.5, -PI * 0.5 + TAU * r, 32, rim, 2.4, true)
		if disc != null:
			draw_texture_rect(disc, Rect2(c - Vector2(D, D) * 0.56, Vector2(D, D) * 1.12), false, Color(1, 1, 1, 0.55))
		var tag := str(it["stacks"]) if int(it["stacks"]) > 0 else String(it["label"])
		if not tag.is_empty() and fnt != null:
			draw_string_outline(fnt, Vector2(x, D + 3), tag, HORIZONTAL_ALIGNMENT_RIGHT, D + 2, 11, 3, Color(0, 0, 0, 0.9))
			draw_string(fnt, Vector2(x, D + 3), tag, HORIZONTAL_ALIGNMENT_RIGHT, D + 2, 11, Color(1, 0.97, 0.9))
		it["x"] = x
		x += D + GAP


func _get_tooltip(at_position: Vector2) -> String:
	for it in _items:
		if it.has("x") and at_position.x >= float(it["x"]) and at_position.x <= float(it["x"]) + D:
			var df: Array = DEFS[it["key"]]
			var s := "%s%s\n%s" % [df[1], "（减益）" if bool(df[3]) else "", df[2]]
			if float(it["left"]) > 0.05:
				s += "\n剩余 %.1f 秒" % float(it["left"])
			return s
	return ""
