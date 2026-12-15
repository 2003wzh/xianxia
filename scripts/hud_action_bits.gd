# 底部战斗栏的四个小部件（一个脚本按 mode 区分）：
#   weapon_dodge —— 兵刃菱（左键，蓄力段数）+ 闪身菱（右键，冷却墨晕）
#   mind         —— 心法资源条：太白剑印 / 紫霄蓄雷 / 血煞血怒 / 玄冥寒霜
#   mind_art     —— 当前主修心法的独门绝技（T，四脉共享冷却）
#   artifact     —— 法宝圆格（G，常用有冷却）+ 底牌朱印格（V，每趟险地一次）
class_name HudActionBits
extends Control

var world: WorldStage
var mode := "weapon_dodge"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	match mode:
		"weapon_dodge":
			custom_minimum_size = Vector2(136, 66)
		"mind":
			custom_minimum_size = Vector2(264, 20)
			mouse_filter = Control.MOUSE_FILTER_IGNORE
		"mind_art":
			custom_minimum_size = Vector2(72, 80)
			tooltip_text = " "
		"artifact":
			custom_minimum_size = Vector2(150, 80)
			tooltip_text = " "


func _process(_d: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _key_stamp(p: Vector2, key: String) -> void:
	var kt := AssetDB.tex("ui/hb_key.png")
	var f: Font = AssetDB.font_bold if AssetDB.font_bold != null else AssetDB.font_sans
	var w := maxf(16.0, f.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 8.0)
	var r := Rect2(p, Vector2(w, 15))
	if kt != null:
		draw_texture_rect(kt, r, false, Color(1, 1, 1, 0.95))
	draw_string(f, Vector2(r.position.x, r.position.y + 11), key, HORIZONTAL_ALIGNMENT_CENTER, w, 9, Color(0.98, 0.96, 0.92))


func _diamond_slot(c: Vector2, r: float, icon: Texture2D, cd_ratio: float, glow: Color) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
	var dia := AssetDB.tex("ui/diamond.png")
	if dia != null:
		draw_texture_rect(dia, Rect2(c - Vector2(r, r) * 1.16, Vector2(r, r) * 2.32), false, glow)
	else:
		draw_colored_polygon(pts, Color(0.05, 0.06, 0.06, 0.82))
	if icon != null:
		var s := r * 1.05
		var asp := float(icon.get_width()) / float(icon.get_height())
		var sz := Vector2(s * minf(1.0, asp), s / maxf(1.0, asp))
		draw_texture_rect(icon, Rect2(c - sz * 0.5, sz), false)
	if cd_ratio > 0.0:
		# 冷却：墨色压暗 + 一圈褪去的墨线
		draw_colored_polygon(pts, Color(0.02, 0.02, 0.02, 0.35 + 0.4 * cd_ratio))
		draw_arc(c, r * 0.55, -PI * 0.5, -PI * 0.5 + TAU * cd_ratio, 24, Color(0.9, 0.9, 0.86, 0.8), 2.0, true)


func _draw() -> void:
	if world == null or not is_instance_valid(world.player):
		return
	var p := world.player
	match mode:
		"weapon_dodge":
			# 兵刃：蓄力时菱框逐段点亮（金色），满蓄时脉动
			var wtex: Texture2D = null
			if not GameState.equipped_weapon.is_empty():
				wtex = AssetDB.icon_tex(String(GameState.equipped_weapon.get("icon", "")))
			var glow := Color.WHITE
			var cr := p.charge_ratio() if p.is_charging() else 0.0
			if cr > 0.0:
				glow = Color(1.0, 0.86, 0.45).lerp(Color(1.3, 1.1, 0.6), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02)) if cr >= 1.0 else Color(1.0, 0.92, 0.7)
			_diamond_slot(Vector2(32, 32), 27.0, wtex, 0.0, glow)
			if cr > 0.0:
				draw_arc(Vector2(32, 32), 33.0, PI * 0.5, PI * 0.5 + TAU * cr, 32, Color(1.0, 0.84, 0.38, 0.9), 2.5, true)
			_key_stamp(Vector2(14, 54), "左键")
			# 闪身
			var dash_r := clampf(p.dash_cd / 0.55, 0.0, 1.0)
			_diamond_slot(Vector2(102, 32), 27.0, AssetDB.tex("ui/st_speed.png"), dash_r, Color(0.7, 1.15, 1.1) if p.counter_ready_timer > 0.0 else Color.WHITE)
			_key_stamp(Vector2(84, 54), "右键")
		"mind":
			_draw_mind(p)
		"mind_art":
			_draw_mind_art(p)
		"artifact":
			_draw_artifact()


const ART_C := Vector2(36, 38)
const TRUMP_C := Vector2(110, 38)


func _draw_round(c: Vector2, r: float, item, ring: Color, dim: bool) -> void:
	draw_circle(c, r, Color(0.05, 0.06, 0.06, 0.82))
	if item != null:
		var ic := AssetDB.icon_tex(String(item.get("icon", "")))
		if ic != null:
			var s := r * 1.30
			var asp := float(ic.get_width()) / float(ic.get_height())
			var sz := Vector2(s * minf(1.0, asp), s / maxf(1.0, asp))
			draw_texture_rect(ic, Rect2(c - sz * 0.5, sz), false, Color(0.45, 0.45, 0.45, 0.8) if dim else Color.WHITE)
	var rg := AssetDB.tex("ui/hb_round.png")
	if rg != null:
		draw_texture_rect(rg, Rect2(c - Vector2(r, r) * 1.17, Vector2(r, r) * 2.34), false, ring)


func _label(c: Vector2, txt: String, col: Color) -> void:
	var f: Font = AssetDB.font_brush if AssetDB.font_brush != null else AssetDB.font_sans
	draw_string_outline(f, Vector2(c.x - 30, size.y - 1), txt, HORIZONTAL_ALIGNMENT_CENTER, 60, 12, 3, Color(0, 0, 0, 0.8))
	draw_string(f, Vector2(c.x - 30, size.y - 1), txt, HORIZONTAL_ALIGNMENT_CENTER, 60, 12, col)


func _draw_artifact() -> void:
	var f: Font = AssetDB.font_bold if AssetDB.font_bold != null else AssetDB.font_sans
	# 法宝格 G
	var it = GameState.artifact_arr[0]
	_draw_round(ART_C, 27.0, it, Color(1, 1, 1, 0.85), false)
	if it != null:
		var uid := int(it.get("uid", 0))
		if GameState.cooldowns.has(uid):
			var left := float(GameState.cooldowns[uid])
			var tot := maxf(0.1, float(it.get("cd", 20.0)))
			var rr := clampf(left / tot, 0.0, 1.0)
			draw_circle(ART_C, 26.0, Color(0.02, 0.02, 0.02, 0.35 + 0.35 * rr))
			draw_arc(ART_C, 22.0, -PI * 0.5, -PI * 0.5 + TAU * rr, 28, Color(0.92, 0.9, 0.84, 0.85), 2.0, true)
			draw_string_outline(f, ART_C + Vector2(-20, 5), "%d" % ceili(left), HORIZONTAL_ALIGNMENT_CENTER, 40, 14, 3, Color(0, 0, 0, 0.9))
			draw_string(f, ART_C + Vector2(-20, 5), "%d" % ceili(left), HORIZONTAL_ALIGNMENT_CENTER, 40, 14, Color(0.98, 0.95, 0.88))
	_key_stamp(ART_C + Vector2(-32, -36), "G")
	_label(ART_C, "法宝", Color(0.84, 0.80, 0.72))
	# 底牌 V：朱砂印环；已出则灰
	var tp = GameState.trump_arr[0]
	var spent := GameState.trump_spent
	var t := Time.get_ticks_msec() * 0.001
	var ring := Color(0.55, 0.55, 0.55, 0.7) if spent else Color(1.0, 0.42, 0.34, 0.92)
	if tp != null and not spent:
		var pulse := 0.5 + 0.5 * sin(t * 2.2)
		draw_circle(TRUMP_C, 34.0 + pulse * 2.0, Color(0.86, 0.16, 0.10, 0.10 + 0.08 * pulse))
	_draw_round(TRUMP_C, 30.0, tp, ring, spent)
	if tp != null and not spent and not GameData.is_mastered(tp):
		# 境界未及：角上一枚「逆」字小印 —— 强行催动将遭反噬
		var sc := TRUMP_C + Vector2(22, -22)
		draw_circle(sc, 9.0, Color(0.70, 0.10, 0.08, 0.95))
		draw_string(AssetDB.font_brush if AssetDB.font_brush != null else f, sc + Vector2(-9, 5), "逆", HORIZONTAL_ALIGNMENT_CENTER, 18, 12, Color(1.0, 0.92, 0.84))
	if spent:
		draw_string_outline(AssetDB.font_brush if AssetDB.font_brush != null else f, TRUMP_C + Vector2(-24, 7), "已出", HORIZONTAL_ALIGNMENT_CENTER, 48, 17, 4, Color(0, 0, 0, 0.85))
		draw_string(AssetDB.font_brush if AssetDB.font_brush != null else f, TRUMP_C + Vector2(-24, 7), "已出", HORIZONTAL_ALIGNMENT_CENTER, 48, 17, Color(0.86, 0.40, 0.34))
	_key_stamp(TRUMP_C + Vector2(-36, -38), "V")
	_label(TRUMP_C, "底牌", Color(0.98, 0.52, 0.42) if not spent else Color(0.6, 0.58, 0.55))


func _get_tooltip(at: Vector2) -> String:
	if mode == "mind_art":
		return _mind_art_tooltip()
	if mode != "artifact":
		return tooltip_text
	if at.distance_to(TRUMP_C) < 36.0:
		var tp = GameState.trump_arr[0]
		if tp == null:
			return "底牌 [V]\n未备 —— 在洞府乾坤袋中把法宝或秘法压作底牌"
		var s := "底牌 [V] · %s\n%s" % [tp.get("name", ""), GameData.ITEMS.get(String(tp.get("id", "")), {}).get("trump_desc", "")]
		s += "\n每趟险地只能催动一次；出手前敌人看不到你的底牌"
		if not GameData.is_mastered(tp):
			s += "\n境界未及：强行催动，反噬三成气血"
		if GameState.trump_spent:
			s += "\n—— 此行底牌已出"
		return s
	var it = GameState.artifact_arr[0]
	if it == null:
		return "法宝 [G]\n空 —— 在洞府乾坤袋中放入已能驾驭的法宝或秘法"
	return "法宝 [G] · %s\n%s · 冷却 %ds" % [it.get("name", ""), GameData.ITEMS.get(String(it.get("id", "")), {}).get("use_desc", ""), int(it.get("cd", 20))]


const MIND_SIGILS := {
	"xf_taibai": "sword", "xf_xuesha": "fire", "xf_xuanming": "frost", "xf_zixiao": "thunder",
}


func _mind_art_tooltip() -> String:
	var id := GameState.equipped_mind_method
	var art: Dictionary = GameData.MIND_ARTS.get(id, {})
	if art.is_empty() or GameState.mind_level(id) < 1:
		return "心法绝技 [T]\n按 K 打开心法页，选择主修心法。"
	return "心法绝技 [T] · %s\n%s\n消耗 %d 灵力 · 四脉共享 %d 秒冷却\n在脚下结阵，出招后可自由走位。" % [
		art["name"], art["desc"], art["mp"], art["cd"],
	]


func _draw_mind_art(p: CultivatorActor) -> void:
	var id := GameState.equipped_mind_method
	var art: Dictionary = GameData.MIND_ARTS.get(id, {})
	var center := Vector2(36, 38)
	if art.is_empty() or GameState.mind_level(id) < 1:
		_draw_round(center, 30.0, null, Color.GRAY, true)
		_key_stamp(Vector2(1, 2), "T")
		_label(center, "未修心法", Color.LIGHT_GRAY)
		return
	var col: Color = GameData.SCHOOLS[GameData.MIND_METHODS[id]["school"]]["color"]
	var left := GameState.mind_art_cd
	var status := ""
	if GameState.current_location in ["city", "sect"]:
		status = "禁斗"
	elif GameState.yujian_on:
		status = "御剑"
	elif left > 0.0:
		status = str(ceili(left))
	elif p.mp < float(art["mp"]):
		status = "缺灵"
	var ready := status.is_empty()
	if ready:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.003)
		draw_circle(center, 34.0 + pulse, Color(col, 0.12 + 0.10 * pulse))
	_draw_round(center, 30.0, null, col.lightened(0.2) if ready else Color.GRAY, false)
	var sigil := AssetDB.tex("fx/v-circle_%s.png" % MIND_SIGILS[id])
	if sigil != null:
		draw_texture_rect(sigil, Rect2(center - Vector2(26, 26), Vector2(52, 52)), false, Color.WHITE if ready else Color(1, 1, 1, 0.30))
	if left > 0.0:
		var ratio := clampf(left / float(art["cd"]), 0.0, 1.0)
		draw_arc(center, 26.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 48, col, 2.5, true)
	if not ready:
		var f: Font = AssetDB.font_bold if AssetDB.font_bold != null else AssetDB.font_sans
		var pos := center + Vector2(-23, 5)
		draw_string_outline(f, pos, status, HORIZONTAL_ALIGNMENT_CENTER, 46, 15, 3, Color.BLACK)
		draw_string(f, pos, status, HORIZONTAL_ALIGNMENT_CENTER, 46, 15, Color(1, 0.95, 0.84))
	_key_stamp(Vector2(1, 2), "T")
	_label(center, String(art["name"]), col.lightened(0.3) if ready else Color.LIGHT_GRAY)


func _draw_mind(p: CultivatorActor) -> void:
	var em := GameState.equipped_mind_method
	if em.is_empty():
		return
	var md: Dictionary = GameData.MIND_METHODS.get(em, {})
	var col: Color = GameData.SCHOOLS[md.get("school", "rogue")]["color"]
	var f: Font = AssetDB.font_brush if AssetDB.font_brush != null else AssetDB.font_sans
	var lbl := ""
	var pips := 0
	var pmax := 0
	var gauge := -1.0
	var tgt := GameState.get_combat_target()
	match em:
		"xf_taibai":
			lbl = "剑印"
			pmax = 5
			pips = int(tgt.get("sword_marks")) if tgt != null and tgt.get("sword_marks") != null else 0
		"xf_xuanming":
			lbl = "寒霜"
			pmax = 3
			pips = int(tgt.get("frost_stacks")) if tgt != null and tgt.get("frost_stacks") != null else 0
		"xf_zixiao":
			lbl = "蓄雷"
			gauge = clampf(p.thunder_charge / 100.0, 0.0, 1.0)
		"xf_xuesha":
			lbl = "血怒"
			gauge = clampf((1.0 - GameState.hp / maxf(1.0, GameState.max_hp)) / 0.65, 0.0, 1.0)
	draw_string_outline(f, Vector2(0, 15), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 3, Color(0, 0, 0, 0.85))
	draw_string(f, Vector2(0, 15), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col.lightened(0.25))
	var x0 := 40.0
	if pmax > 0:
		for i in range(pmax):
			var c := Vector2(x0 + i * 22.0 + 8.0, 10)
			var on := i < pips
			var pts := PackedVector2Array([c + Vector2(0, -7), c + Vector2(5, 0), c + Vector2(0, 7), c + Vector2(-5, 0)])
			draw_colored_polygon(pts, Color(col, 0.95) if on else Color(0.05, 0.06, 0.06, 0.75))
			pts.append(pts[0])
			draw_polyline(pts, Color(col.lightened(0.3), 0.9) if on else Color(0.6, 0.6, 0.58, 0.6), 1.2)
		if tgt == null:
			draw_string_outline(AssetDB.font_sans, Vector2(x0 + pmax * 22.0 + 6.0, 15), "（落于目标）", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0, 0.8))
			draw_string(AssetDB.font_sans, Vector2(x0 + pmax * 22.0 + 6.0, 15), "（落于目标）", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.7, 0.7, 0.68))
	elif gauge >= 0.0:
		var bg := AssetDB.tex("ui/hb_bar_bg.png")
		var fg := AssetDB.tex("ui/hb_bar_fill.png")
		var w := size.x - x0 - 4.0
		if bg != null:
			draw_texture_rect(bg, Rect2(x0, 5, w, 10), false, Color(1, 1, 1, 0.8))
		if fg != null and gauge > 0.01:
			draw_texture_rect_region(fg, Rect2(x0, 5, w * gauge, 10), Rect2(0, 0, fg.get_width() * gauge, fg.get_height()), col.lightened(0.1))
