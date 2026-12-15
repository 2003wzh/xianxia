# 交手目标卡：对方的底细在打斗中一点点显露——
# 照面只见名号、境界、兵刃；出手后才知法脉与术法；交手多回合方看破心法；底牌不出则永远是「？」
class_name HudTargetCard
extends Control

const W := 372.0
const H := 118.0
var target: Node2D = null
var _alpha := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var t := GameState.get_combat_target()
	var want: bool = t != null and GameState.in_combat(7.0) and t.get("is_boss") != true and (t.get("actor_name") != null or t.get("monster_name") != null)
	if want:
		target = t
	_alpha = move_toward(_alpha, 1.0 if want else 0.0, delta * (5.0 if want else 2.0))
	modulate.a = _alpha
	visible = _alpha > 0.01 and target != null and is_instance_valid(target)
	if visible:
		queue_redraw()


func _txt(p: Vector2, s: String, sz: int, col: Color, font: Font = null, w := -1.0) -> void:
	var f: Font = font if font != null else AssetDB.font_sans
	if f == null:
		return
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, w, sz, 3, Color(0.02, 0.03, 0.03, 0.85))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, w, sz, col)


func _seal_q(p: Vector2, s: String, col: Color) -> void:
	var f: Font = AssetDB.font_brush if AssetDB.font_brush != null else AssetDB.font_sans
	var key := AssetDB.tex("ui/hb_key.png")
	var w := maxf(22.0, f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 12.0)
	var r := Rect2(p + Vector2(0, -15), Vector2(w, 20))
	if key != null:
		draw_texture_rect(key, r, false, col)
	draw_string(f, Vector2(r.position.x, p.y), s, HORIZONTAL_ALIGNMENT_CENTER, w, 14, Color(1, 0.98, 0.94))


func _draw() -> void:
	if target == null or not is_instance_valid(target):
		return
	var bg := AssetDB.tex("ui/hud_card.png")
	if bg != null:
		draw_texture_rect(bg, Rect2(-14, -10, W + 28, H + 20), false, Color(1, 1, 1, 0.92))
	var sub := Color(0.70, 0.72, 0.70)
	var ink_w := Color(0.96, 0.94, 0.90)
	var brush: Font = AssetDB.font_brush
	var hp := float(target.get("hp"))
	var mhp := maxf(1.0, float(target.get("max_hp")))
	var is_beast: bool = target.get("monster_name") != null
	# 左侧法脉印：未出手前只是一枚墨色「？」
	var badge_c := Vector2(30, 34)
	if is_beast:
		_seal_q(Vector2(8, 40), "妖", Color(0.62, 0.30, 0.24))
		_txt(Vector2(52, 30), String(target.get("monster_name")), 19, ink_w, brush)
		_bar(Vector2(52, 40), 300.0, hp / mhp, Color(0.80, 0.34, 0.26))
		_txt(Vector2(52, 72), "林中妖兽 · 凶性未驯", 12, sub)
		return
	var ri := int(target.get("realm_idx"))
	var unknown := GameData.realm_major(ri) > GameData.realm_major(GameState.realm_idx)
	var casts := int(target.get("intel_casts"))
	var school := String(target.get("faction_school"))
	var sc: Dictionary = GameData.SCHOOLS.get(school, GameData.SCHOOLS["rogue"])
	if casts > 0 and not unknown:
		var col: Color = sc["color"]
		draw_circle(badge_c, 19.0, Color.from_hsv(col.h, clampf(col.s * 1.2, 0.5, 1.0), 0.50))
		draw_arc(badge_c, 19.0, 0.0, TAU, 28, col.lightened(0.2), 1.6, true)
		if brush != null:
			draw_string(brush, badge_c + Vector2(-19, 7), String(sc["short"]), HORIZONTAL_ALIGNMENT_CENTER, 38, 20, Color(1, 0.98, 0.94))
	else:
		draw_circle(badge_c, 19.0, Color(0.08, 0.08, 0.08, 0.92))
		draw_arc(badge_c, 19.0, 0.0, TAU, 28, Color(0.55, 0.55, 0.52), 1.2, true)
		if brush != null:
			draw_string(brush, badge_c + Vector2(-19, 7), "？", HORIZONTAL_ALIGNMENT_CENTER, 38, 20, Color(0.82, 0.80, 0.76))
	# 名号 + 境界
	var nm := "%s · %s" % [String(target.get("faction_title")), "？？？" if unknown else String(target.get("actor_name"))]
	_txt(Vector2(58, 26), nm, 18, ink_w, brush)
	var rl := GameData.realm_label_for_player(ri)
	var rf: Font = AssetDB.font_bold if AssetDB.font_bold != null else AssetDB.font_sans
	_txt(Vector2(W - 96, 26), rl, 13, GameData.realm_threat_color(ri), rf, 90)
	_bar(Vector2(58, 36), 300.0, hp / mhp, Color(0.84, 0.30, 0.24) if bool(target.get("ai_aggro_all")) else Color(0.86, 0.66, 0.30))
	if unknown:
		_txt(Vector2(58, 70), "神识探不透此人深浅 —— 不可轻启战端", 12, Color(0.92, 0.52, 0.48))
		_txt(Vector2(58, 92), "底牌", 12, sub)
		_seal_q(Vector2(92, 96), "？", Color(0.55, 0.12, 0.10))
		return
	# 第一行：兵刃（照面即见）· 法脉（出手方知）
	var wp: Dictionary = target.get("ai_weapon")
	var wn := String(GameData.ITEMS.get(String(wp.get("id", "")), {}).get("name", "赤手空拳")) if not wp.is_empty() else "赤手空拳"
	_txt(Vector2(58, 64), "兵刃  " + wn, 12, ink_w)
	_txt(Vector2(216, 64), "法脉  " + (String(sc["name"]) if casts > 0 else "？"), 12, (sc["color"] as Color).lightened(0.25) if casts > 0 else sub)
	# 第二行：心法（交手三回合方看破）· 底牌（不出不知）
	var mind_known := casts >= 3
	var mind_n := String(GameData.MIND_METHODS.get(String(target.get("ai_mind_id")), {}).get("name", "？"))
	_txt(Vector2(58, 84), "心法  " + (mind_n if mind_known else "？"), 12, ink_w if mind_known else sub)
	_txt(Vector2(216, 84), "底牌", 12, sub)
	if bool(target.get("trump_used")):
		var tid := String(target.get("trump_id"))
		var tn := String(CultivatorActor.TRUMPS.get(tid, {}).get("name", "？"))
		_seal_q(Vector2(250, 88), tn, Color(0.72, 0.14, 0.10))
	else:
		_seal_q(Vector2(250, 88), "？", Color(0.30, 0.08, 0.07))
	# 第三行：已见术法（出过手的才记下）
	var seen: Array = target.get("intel_skills")
	_txt(Vector2(58, 106), "已见术法", 12, sub)
	if seen.is_empty():
		_txt(Vector2(122, 106), "尚未出手", 12, Color(0.58, 0.58, 0.56))
	else:
		var x := 122.0
		for sk_id in seen:
			var sk: Dictionary = GameData.SKILLS.get(String(sk_id), {})
			var ic := AssetDB.icon_tex(String(sk.get("icon", "")))
			if ic != null:
				draw_texture_rect(ic, Rect2(x, 92, 18, 18), false)
			_txt(Vector2(x + 21, 106), String(sk.get("name", "")).replace("《", "").replace("》", ""), 12, ink_w)
			x += 21.0 + AssetDB.font_sans.get_string_size(String(sk.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 6.0


func _bar(p: Vector2, w: float, r: float, col: Color) -> void:
	var bg := AssetDB.tex("ui/hb_bar_bg.png")
	var fg := AssetDB.tex("ui/hb_bar_fill.png")
	if bg != null and fg != null:
		draw_texture_rect(bg, Rect2(p, Vector2(w, 9)), false, Color(1, 1, 1, 0.8))
		var fw := w * clampf(r, 0.0, 1.0)
		if fw > 1.0:
			draw_texture_rect_region(fg, Rect2(p, Vector2(fw, 9)), Rect2(0, 0, fg.get_width() * clampf(r, 0.02, 1.0), fg.get_height()), col)
	else:
		draw_rect(Rect2(p, Vector2(w, 5)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(p, Vector2(w * clampf(r, 0.0, 1.0), 5)), col)
