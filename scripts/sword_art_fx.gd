# 剑诀补充特效：万剑归宗起手剑阵、天降飞剑落地（墨溅、地裂、剑气冲击）。
# 纯代码绘制，不需要新贴图。CombatFX 每帧调用 advance，并在三处绘制：
#   draw_ink(ci)          普通混合，画墨点墨痕（暗色在加色层里会看不见）
#   draw_glow(ci, false)  人物之上的加色发光层
#   draw_glow(ci, true)   贴地的加色发光层（剑阵、裂纹、冲击环）
# 剑开天门的巨剑本体在 mind_art.gd 里画，落地时也调用这里的 spawn_sword_impact（放大版）。
extends RefCounted

const JADE := Color(0.52, 0.97, 0.94)
const GOLD := Color(1.0, 0.91, 0.64)
const INK := Color(0.035, 0.05, 0.065)

var _fx: Array[Dictionary] = []


func clear() -> void:
	_fx.clear()


func is_empty() -> bool:
	return _fx.is_empty()


# ---------------- 生成 ----------------

# 万剑归宗起手：脚下剑诀阵转一圈，剑数道剑气从阵中冲天而起（剑数 = 本次落下的飞剑数）。
func spawn_wanjian_cast(pos: Vector2, swords: int) -> void:
	var n := clampi(swords, 3, 12)
	var streaks: Array[Dictionary] = []
	for i in range(n):
		streaks.append({
			"x": randf_range(-30.0, 30.0),
			"delay": 0.05 + float(i) * 0.035,
			"w": randf_range(2.0, 3.6),
		})
	_fx.append({"kind": "wj_cast", "pos": pos, "t": 0.0, "life": 0.85, "n": n, "rot": randf() * TAU, "streaks": streaks})


# 飞剑落地：地面裂纹、剑气冲击环、墨点四溅、灵光上浮。size 1.0 = 普通飞剑，剑开天门的巨剑约 2.6。
func spawn_sword_impact(pos: Vector2, size := 1.0) -> void:
	var cracks: Array[PackedVector2Array] = []
	var crack_n := 5 if size < 1.5 else 9
	var base_ang := randf() * TAU
	for i in range(crack_n):
		var ang := base_ang + TAU * float(i) / float(crack_n) + randf_range(-0.25, 0.25)
		var length := randf_range(26.0, 40.0) * size
		var pts := PackedVector2Array([Vector2.ZERO])
		var seg := 4
		for s in range(1, seg + 1):
			var d := length * float(s) / float(seg)
			var wobble := randf_range(-0.30, 0.30)
			pts.append(Vector2.from_angle(ang + wobble * 0.5) * d)
		cracks.append(pts)
	var drops: Array[Dictionary] = []
	for i in range(int(10 * minf(size, 2.0))):
		var a := randf_range(PI * 1.05, PI * 1.95) # 主要向上半圈溅起
		drops.append({
			"vel": Vector2.from_angle(a) * randf_range(70.0, 150.0) * sqrt(size),
			"r": randf_range(1.8, 3.6) * sqrt(size),
		})
	var motes: Array[Dictionary] = []
	for i in range(int(8 * size)):
		motes.append({
			"x": randf_range(-16.0, 16.0) * size,
			"spd": randf_range(40.0, 90.0),
			"ph": randf() * TAU,
			"delay": randf_range(0.05, 0.30),
		})
	_fx.append({
		"kind": "impact", "pos": pos, "t": 0.0, "life": 1.0 + 0.25 * size, "size": size,
		"cracks": cracks, "drops": drops, "motes": motes,
	})


# ---------------- 推进 ----------------

func advance(delta: float) -> void:
	for i in range(_fx.size() - 1, -1, -1):
		var e: Dictionary = _fx[i]
		e["t"] = float(e["t"]) + delta
		if float(e["t"]) >= float(e["life"]):
			_fx.remove_at(i)


# ---------------- 绘制 ----------------

func draw_ink(ci: CanvasItem) -> void:
	for e in _fx:
		if String(e["kind"]) == "impact":
			_draw_impact_ink(ci, e)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_glow(ci: CanvasItem, ground: bool) -> void:
	for e in _fx:
		match String(e["kind"]):
			"wj_cast":
				if ground:
					_draw_cast_sigil(ci, e)
				else:
					_draw_cast_streaks(ci, e)
			"impact":
				if ground:
					_draw_impact_ground(ci, e)
				else:
					_draw_impact_motes(ci, e)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# 剑诀阵：外圈细环 + 内圈反转环，圈上一圈小剑剑尖朝外，阵心一点金光。
func _draw_cast_sigil(ci: CanvasItem, e: Dictionary) -> void:
	var t := float(e["t"])
	var life := float(e["life"])
	var grow := _ease_out(clampf(t / 0.22, 0.0, 1.0))
	var fade := clampf((life - t) / 0.30, 0.0, 1.0)
	if fade <= 0.0:
		return
	var r := 58.0 * grow
	var spin := float(e["rot"]) + t * 2.4
	var n := int(e["n"])
	ci.draw_set_transform(e["pos"], 0.0, Vector2(1.0, 0.5))
	ci.draw_circle(Vector2.ZERO, r, Color(JADE.r, JADE.g, JADE.b, 0.10 * fade))
	ci.draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(JADE.r, JADE.g, JADE.b, 0.85 * fade), 2.0)
	ci.draw_arc(Vector2.ZERO, r * 0.62, -spin * 1.5, -spin * 1.5 + TAU * 0.8, 32, Color(GOLD.r, GOLD.g, GOLD.b, 0.65 * fade), 1.4)
	for i in range(n):
		var ang := spin + TAU * float(i) / float(n)
		var dir := Vector2.from_angle(ang)
		var side := dir.orthogonal()
		var base := dir * r * 0.70
		var tip := dir * r * 1.12
		ci.draw_colored_polygon(PackedVector2Array([base - side * 3.0, tip, base + side * 3.0]), Color(0.85, 1.0, 0.97, 0.80 * fade))
		ci.draw_line(base - side * 5.0, base + side * 5.0, Color(GOLD.r, GOLD.g, GOLD.b, 0.75 * fade), 1.6)
	ci.draw_circle(Vector2.ZERO, 5.0 * grow, Color(GOLD.r, GOLD.g, GOLD.b, 0.9 * fade))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# 剑气冲天：从阵中射向天空的细长光束，头亮尾淡，冲出画面上方即是天降飞剑的来处。
func _draw_cast_streaks(ci: CanvasItem, e: Dictionary) -> void:
	var t := float(e["t"])
	var pos: Vector2 = e["pos"]
	for s in e["streaks"]:
		var lt := t - float(s["delay"])
		if lt <= 0.0 or lt > 0.42:
			continue
		var u := lt / 0.42
		var head_y := pos.y - 20.0 - 340.0 * _ease_out(u)
		var tail_y := minf(pos.y - 20.0, head_y + 120.0)
		var x := pos.x + float(s["x"])
		var al := 1.0 - u
		var w := float(s["w"])
		ci.draw_line(Vector2(x, tail_y), Vector2(x, head_y), Color(JADE.r, JADE.g, JADE.b, 0.55 * al), w * 2.6)
		ci.draw_line(Vector2(x, tail_y), Vector2(x, head_y), Color(0.95, 1.0, 1.0, 0.9 * al), w)
		ci.draw_circle(Vector2(x, head_y), w * 1.4, Color(1.0, 1.0, 0.95, al))


# 落地墨痕：墨点抛起再落下，落地后留一圈淡墨晕。
func _draw_impact_ink(ci: CanvasItem, e: Dictionary) -> void:
	var t := float(e["t"])
	var life := float(e["life"])
	var size := float(e["size"])
	var pos: Vector2 = e["pos"]
	var fade := clampf((life - t) / 0.45, 0.0, 1.0)
	var stain := _ease_out(clampf(t / 0.18, 0.0, 1.0))
	ci.draw_set_transform(pos, 0.0, Vector2(1.0, 0.5))
	ci.draw_circle(Vector2.ZERO, 22.0 * size * stain, Color(INK.r, INK.g, INK.b, 0.30 * fade))
	ci.draw_circle(Vector2.ZERO, 12.0 * size * stain, Color(INK.r, INK.g, INK.b, 0.30 * fade))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var fly := minf(t, 0.42)
	for d in e["drops"]:
		var v: Vector2 = d["vel"]
		var p := pos + Vector2(v.x * fly, v.y * 0.55 * fly + 420.0 * fly * fly)
		p.y = minf(p.y, pos.y + absf(v.x) * 0.12)
		ci.draw_circle(p, float(d["r"]), Color(INK.r, INK.g, INK.b, 0.85 * fade))


# 贴地：剑气冲击环（压扁成透视椭圆）+ 放射状裂纹，裂纹先亮后暗。
func _draw_impact_ground(ci: CanvasItem, e: Dictionary) -> void:
	var t := float(e["t"])
	var life := float(e["life"])
	var size := float(e["size"])
	var fade := clampf((life - t) / 0.5, 0.0, 1.0)
	ci.draw_set_transform(e["pos"], 0.0, Vector2(1.0, 0.5))
	var ring_u := clampf(t / 0.32, 0.0, 1.0)
	if ring_u < 1.0:
		var rr := 70.0 * size * _ease_out(ring_u)
		ci.draw_arc(Vector2.ZERO, rr, 0.0, TAU, 48, Color(JADE.r, JADE.g, JADE.b, 0.9 * (1.0 - ring_u)), 5.0 * (1.0 - ring_u) + 1.0)
		ci.draw_arc(Vector2.ZERO, rr * 0.8, 0.0, TAU, 40, Color(GOLD.r, GOLD.g, GOLD.b, 0.6 * (1.0 - ring_u)), 1.5)
	var reach := _ease_out(clampf(t / 0.14, 0.0, 1.0))
	var hot := clampf(1.0 - t / 0.5, 0.25, 1.0)
	for pts in e["cracks"]:
		var line: PackedVector2Array = pts
		var last := maxi(1, int(round(float(line.size() - 1) * reach)))
		for k in range(last):
			var w := (3.0 - 2.0 * float(k) / float(line.size())) * minf(size, 1.8)
			ci.draw_line(line[k], line[k + 1], Color(JADE.r * hot, JADE.g, JADE.b, 0.85 * fade), w)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# 人物之上：灵光碎点从落点缓缓上浮、左右轻摆。
func _draw_impact_motes(ci: CanvasItem, e: Dictionary) -> void:
	var t := float(e["t"])
	var life := float(e["life"])
	var pos: Vector2 = e["pos"]
	var flash := clampf(1.0 - t / 0.12, 0.0, 1.0)
	if flash > 0.0:
		var s := float(e["size"])
		ci.draw_circle(pos + Vector2(0, -8), 18.0 * s * (1.2 - flash * 0.2), Color(0.85, 1.0, 0.98, 0.55 * flash))
	for m in e["motes"]:
		var lt := t - float(m["delay"])
		if lt <= 0.0:
			continue
		var al := clampf((life - t) / 0.4, 0.0, 1.0) * clampf(lt / 0.1, 0.0, 1.0)
		var p := pos + Vector2(float(m["x"]) + sin(lt * 5.0 + float(m["ph"])) * 4.0, -10.0 - float(m["spd"]) * lt)
		ci.draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), Color(0.80, 1.0, 0.96, 0.9 * al))


static func _ease_out(u: float) -> float:
	return 1.0 - (1.0 - u) * (1.0 - u)
