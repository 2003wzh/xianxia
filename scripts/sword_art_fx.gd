# 剑诀补充特效：万剑归宗起手剑阵、飞剑/巨剑落地的爆点（闪光十字、冲击环、地裂、碎石、尘浪、余烬）。
# 纯代码绘制，不需要新贴图。颜色用超过 1 的 HDR 值，配合 WorldStage 的 2D 泛光自然发光。
# CombatFX 每帧调用 advance，并在三处绘制：
#   draw_ink(ci)          普通混合：碎石、尘浪（暗色在加色层里会看不见）
#   draw_glow(ci, false)  人物之上的加色发光层：闪光、十字光、余烬
#   draw_glow(ci, true)   贴地的加色发光层：剑阵、裂纹、冲击环、地面余辉
# 剑开天门的巨剑本体在 mind_art.gd 里画，落地时调用 spawn_sword_impact（放大版）。
extends RefCounted

const JADE := Color(0.52, 0.97, 0.94)
const GOLD := Color(1.0, 0.86, 0.52)
const HOT := Color(1.6, 2.4, 2.3)        # 发光核心（HDR）
const HOT_GOLD := Color(2.2, 1.8, 1.0)
const ROCK := Color(0.16, 0.15, 0.17)
const DUST := Color(0.20, 0.22, 0.24)
const GRAVITY := 980.0

var _fx: Array[Dictionary] = []

# 柔光贴图（运行时生成，无需美术资源）：圆形光晕与横截面渐隐的光带，用来画有柔和边缘的光。
static var _dot_tex: Texture2D
static var _beam_tex: Texture2D


static func soft_dot() -> Texture2D:
	if _dot_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.width = 128
		gt.height = 128
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		_dot_tex = gt
	return _dot_tex


static func soft_beam() -> Texture2D:
	if _beam_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 0.5, 0.65, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.45), Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.width = 4
		gt.height = 64
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
		_beam_tex = gt
	return _beam_tex


# 一团柔光（在加色层里用）
static func glow_dot(ci: CanvasItem, pos: Vector2, radius: float, color: Color) -> void:
	ci.draw_texture_rect(soft_dot(), Rect2(pos - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, color)


# 一道两侧渐隐的柔光带，从 a 到 b；会重置绘制变换
static func glow_beam(ci: CanvasItem, a: Vector2, b: Vector2, width: float, color: Color) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.5:
		return
	ci.draw_set_transform(a, d.angle(), Vector2.ONE)
	ci.draw_texture_rect(soft_beam(), Rect2(0.0, -width * 0.5, length, width), false, color)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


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
			"x": randf_range(-26.0, 26.0),
			"delay": 0.02 + float(i) * 0.03,
			"w": randf_range(2.4, 4.0),
		})
	_fx.append({"kind": "wj_cast", "pos": pos, "t": 0.0, "life": 0.9, "n": n, "rot": randf() * TAU, "streaks": streaks})


# 落地爆点。size 1.0 = 普通飞剑，剑开天门的巨剑约 2.6。
func spawn_sword_impact(pos: Vector2, size := 1.0) -> void:
	var big := size >= 1.5
	var cracks: Array[PackedVector2Array] = []
	var crack_n := 5 if not big else 11
	var base_ang := randf() * TAU
	for i in range(crack_n):
		var ang := base_ang + TAU * float(i) / float(crack_n) + randf_range(-0.2, 0.2)
		var length := randf_range(30.0, 46.0) * size
		var pts := PackedVector2Array([Vector2.ZERO])
		var cur := Vector2.ZERO
		var seg := 5
		for s in range(seg):
			cur += Vector2.from_angle(ang + randf_range(-0.45, 0.45)) * length / float(seg)
			pts.append(cur)
		cracks.append(pts)
	var rocks: Array[Dictionary] = []
	for i in range(int(7 * size)):
		var a := randf_range(-PI * 0.92, -PI * 0.08)
		var pts := PackedVector2Array()
		var corners := randi_range(4, 6)
		var rad := randf_range(2.4, 5.0) * sqrt(size)
		for k in range(corners):
			pts.append(Vector2.from_angle(TAU * float(k) / float(corners) + randf_range(-0.3, 0.3)) * rad * randf_range(0.7, 1.15))
		rocks.append({
			"p": Vector2(randf_range(-8.0, 8.0) * size, -2.0),
			"v": Vector2.from_angle(a) * randf_range(140.0, 300.0) * sqrt(size),
			"rot": randf() * TAU, "spin": randf_range(-14.0, 14.0),
			"floor": randf_range(-6.0, 10.0) * size * 0.5,
			"pts": pts, "bounced": false,
		})
	var puffs: Array[Dictionary] = []
	var puff_n := int(8 * size)
	for i in range(puff_n):
		var a := TAU * float(i) / float(puff_n) + randf_range(-0.2, 0.2)
		puffs.append({"dir": Vector2.from_angle(a), "spd": randf_range(60.0, 110.0) * size, "r": randf_range(7.0, 12.0) * size})
	var embers: Array[Dictionary] = []
	for i in range(int(12 * size)):
		var a := randf_range(-PI * 0.95, -PI * 0.05)
		embers.append({
			"p": Vector2(randf_range(-10.0, 10.0) * size, -6.0),
			"v": Vector2.from_angle(a) * randf_range(90.0, 320.0) * sqrt(size),
			"gold": randf() < 0.4,
			"ph": randf() * TAU,
			"life": randf_range(0.6, 1.4),
		})
	_fx.append({
		"kind": "impact", "pos": pos, "t": 0.0, "life": 1.5 + 0.2 * size, "size": size,
		"flare_ang": randf_range(-0.08, 0.08),
		"cracks": cracks, "rocks": rocks, "puffs": puffs, "embers": embers,
	})


# ---------------- 推进 ----------------

func advance(delta: float) -> void:
	for i in range(_fx.size() - 1, -1, -1):
		var e: Dictionary = _fx[i]
		e["t"] = float(e["t"]) + delta
		if float(e["t"]) >= float(e["life"]):
			_fx.remove_at(i)
			continue
		if String(e["kind"]) != "impact":
			continue
		for r in e["rocks"]:
			var v: Vector2 = r["v"]
			var p: Vector2 = r["p"]
			v.y += GRAVITY * delta
			p += v * delta
			if p.y > float(r["floor"]) and v.y > 0.0:
				p.y = float(r["floor"])
				if bool(r["bounced"]):
					v = Vector2.ZERO
					r["spin"] = 0.0
				else:
					v = Vector2(v.x * 0.45, -v.y * 0.3)
					r["bounced"] = true
			r["v"] = v
			r["p"] = p
			r["rot"] = float(r["rot"]) + float(r["spin"]) * delta
		for m in e["embers"]:
			var v: Vector2 = m["v"]
			v *= maxf(0.0, 1.0 - 3.2 * delta)   # 空气阻力：先爆射，后悬浮
			v.y -= 30.0 * delta                 # 余烬微微上飘
			m["v"] = v
			m["p"] = (m["p"] as Vector2) + v * delta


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
					_draw_impact_top(ci, e)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# 剑诀阵：外圈亮环 + 内圈反转环，圈上一圈小剑剑尖朝外，阵心一点金光。
func _draw_cast_sigil(ci: CanvasItem, e: Dictionary) -> void:
	var t := float(e["t"])
	var life := float(e["life"])
	var grow := _ease_out(clampf(t / 0.16, 0.0, 1.0))
	var fade := clampf((life - t) / 0.30, 0.0, 1.0)
	if fade <= 0.0:
		return
	var r := 66.0 * grow
	var spin := float(e["rot"]) + t * 3.2
	var n := int(e["n"])
	ci.draw_set_transform(e["pos"], 0.0, Vector2(1.0, 0.5))
	ci.draw_circle(Vector2.ZERO, r, Color(JADE.r, JADE.g, JADE.b, 0.16 * fade))
	ci.draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(HOT.r, HOT.g, HOT.b, 0.9 * fade), 2.6)
	ci.draw_arc(Vector2.ZERO, r * 1.12, -spin, -spin + TAU * 0.35, 24, Color(JADE.r, JADE.g, JADE.b, 0.7 * fade), 1.4)
	ci.draw_arc(Vector2.ZERO, r * 1.12, -spin + PI, -spin + PI + TAU * 0.35, 24, Color(JADE.r, JADE.g, JADE.b, 0.7 * fade), 1.4)
	ci.draw_arc(Vector2.ZERO, r * 0.62, -spin * 1.5, -spin * 1.5 + TAU * 0.8, 32, Color(HOT_GOLD.r, HOT_GOLD.g, HOT_GOLD.b, 0.7 * fade), 1.6)
	for i in range(n):
		var ang := spin + TAU * float(i) / float(n)
		var dir := Vector2.from_angle(ang)
		var side := dir.orthogonal()
		var base := dir * r * 0.70
		var tip := dir * r * 1.18
		ci.draw_colored_polygon(PackedVector2Array([base - side * 3.4, tip, base + side * 3.4]), Color(HOT.r, HOT.g, HOT.b, 0.85 * fade))
		ci.draw_line(base - side * 5.5, base + side * 5.5, Color(HOT_GOLD.r, HOT_GOLD.g, HOT_GOLD.b, 0.8 * fade), 1.8)
	ci.draw_circle(Vector2.ZERO, 7.0 * grow, Color(HOT_GOLD.r, HOT_GOLD.g, HOT_GOLD.b, fade))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# 剑气冲天：从阵中射向天空的光束，头亮尾淡，冲出画面上方即是天降飞剑的来处。
func _draw_cast_streaks(ci: CanvasItem, e: Dictionary) -> void:
	var t := float(e["t"])
	var pos: Vector2 = e["pos"]
	# 起手瞬间脚下一柱白光
	var burst := clampf(1.0 - t / 0.16, 0.0, 1.0)
	if burst > 0.0:
		glow_beam(ci, pos + Vector2(0, -4), pos + Vector2(0, -170.0 * (1.2 - burst)), 40.0 * burst, Color(HOT.r, HOT.g, HOT.b, burst))
		glow_dot(ci, pos + Vector2(0, -20), 60.0 * burst, Color(HOT.r, HOT.g, HOT.b, 0.8 * burst))
	for s in e["streaks"]:
		var lt := t - float(s["delay"])
		if lt <= 0.0 or lt > 0.34:
			continue
		var u := lt / 0.34
		var head_y := pos.y - 20.0 - 420.0 * _ease_out(u)
		var tail_y := minf(pos.y - 20.0, head_y + 150.0)
		var x := pos.x + float(s["x"])
		var al := 1.0 - u
		var w := float(s["w"])
		glow_beam(ci, Vector2(x, tail_y), Vector2(x, head_y), w * 7.0, Color(JADE.r, JADE.g, JADE.b, 0.8 * al))
		ci.draw_line(Vector2(x, tail_y), Vector2(x, head_y), Color(HOT.r, HOT.g, HOT.b, al), w * 0.7)
		glow_dot(ci, Vector2(x, head_y), w * 5.0, Color(2.4, 2.6, 2.5, al))


# 普通混合：碎石（带受光上沿）与贴地尘浪。
func _draw_impact_ink(ci: CanvasItem, e: Dictionary) -> void:
	var t := float(e["t"])
	var life := float(e["life"])
	var size := float(e["size"])
	var pos: Vector2 = e["pos"]
	var fade := clampf((life - t) / 0.5, 0.0, 1.0)
	# 尘浪：从冲击环外缘向外推开的墨色尘团
	var pu := clampf((t - 0.04) / 0.7, 0.0, 1.0)
	if pu > 0.0 and pu < 1.0:
		for p in e["puffs"]:
			var d: Vector2 = p["dir"]
			var off := d * (20.0 * size + float(p["spd"]) * _ease_out(pu))
			off.y *= 0.5
			var rr := float(p["r"]) * (0.6 + pu)
			ci.draw_circle(pos + off, rr, Color(DUST.r, DUST.g, DUST.b, 0.32 * (1.0 - pu)))
	for r in e["rocks"]:
		var at := pos + (r["p"] as Vector2)
		ci.draw_set_transform(at, float(r["rot"]), Vector2.ONE)
		var pts: PackedVector2Array = r["pts"]
		ci.draw_colored_polygon(pts, Color(ROCK.r, ROCK.g, ROCK.b, fade))
		ci.draw_line(pts[0], pts[1], Color(0.55, 0.80, 0.78, 0.8 * fade), 1.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# 贴地：地面余辉 + 两道冲击环（透视压扁）+ 放射状发光裂纹，裂纹由白热冷却成青。
func _draw_impact_ground(ci: CanvasItem, e: Dictionary) -> void:
	var t := float(e["t"])
	var life := float(e["life"])
	var size := float(e["size"])
	var fade := clampf((life - t) / 0.6, 0.0, 1.0)
	ci.draw_set_transform(e["pos"], 0.0, Vector2(1.0, 0.5))
	var glow := clampf(1.0 - t / 0.7, 0.0, 1.0)
	if glow > 0.0:
		ci.draw_texture_rect(soft_dot(), Rect2(Vector2(-60, -60) * size, Vector2(120, 120) * size), false, Color(JADE.r, JADE.g, JADE.b, 0.8 * glow))
		ci.draw_texture_rect(soft_dot(), Rect2(Vector2(-24, -24) * size, Vector2(48, 48) * size), false, Color(HOT.r, HOT.g, HOT.b, glow * glow))
	for k in range(2):
		var ring_u := clampf((t - 0.06 * float(k)) / (0.30 + 0.08 * float(k)), 0.0, 1.0)
		if ring_u <= 0.0 or ring_u >= 1.0:
			continue
		var rr := (80.0 + 30.0 * float(k)) * size * _ease_out(ring_u)
		var ra := 1.0 - ring_u
		ci.draw_arc(Vector2.ZERO, rr, 0.0, TAU, 64, Color(HOT.r, HOT.g, HOT.b, ra), (7.0 - 3.0 * float(k)) * ra + 1.0)
	var reach := _ease_out(clampf(t / 0.10, 0.0, 1.0))
	var heat := clampf(1.0 - t / 0.6, 0.0, 1.0)
	var crack_col := Color(lerpf(JADE.r, HOT.r, heat), lerpf(JADE.g, HOT.g, heat), lerpf(JADE.b, HOT.b, heat), 0.9 * fade)
	for pts in e["cracks"]:
		var line: PackedVector2Array = pts
		var last := maxi(1, int(round(float(line.size() - 1) * reach)))
		for k in range(last):
			var w := (3.4 - 2.4 * float(k) / float(line.size())) * minf(size, 1.8)
			ci.draw_line(line[k], line[k + 1], crack_col, w)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# 人物之上：落点白热闪光、横向十字光芒、爆射后悬浮的余烬。
func _draw_impact_top(ci: CanvasItem, e: Dictionary) -> void:
	var t := float(e["t"])
	var size := float(e["size"])
	var base: Vector2 = e["pos"]
	var pos := base + Vector2(0, -10)
	var flash := clampf(1.0 - t / 0.14, 0.0, 1.0)
	var halo := clampf(1.0 - t / 0.4, 0.0, 1.0)
	if halo > 0.0:
		glow_dot(ci, pos, 70.0 * size * (1.2 - 0.2 * halo), Color(JADE.r, JADE.g, JADE.b, 0.7 * halo * halo))
	if flash > 0.0:
		glow_dot(ci, pos, 40.0 * size, Color(HOT.r, HOT.g, HOT.b, flash))
		ci.draw_circle(pos, 9.0 * size * flash, Color(3.0, 3.0, 2.8, flash))
		var fl := 150.0 * size * (1.4 - 0.4 * flash)
		ci.draw_set_transform(pos, float(e["flare_ang"]), Vector2.ONE)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-fl, 0), Vector2(0, -4.5 * size * flash), Vector2(fl, 0), Vector2(0, 4.5 * size * flash)]), Color(HOT.r, HOT.g, HOT.b, flash))
		ci.draw_colored_polygon(PackedVector2Array([Vector2(0, -fl * 0.5), Vector2(3.0 * size * flash, 0), Vector2(0, fl * 0.35), Vector2(-3.0 * size * flash, 0)]), Color(HOT.r, HOT.g, HOT.b, flash * 0.8))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for m in e["embers"]:
		var ml := float(m["life"])
		if t >= ml:
			continue
		var a := clampf((ml - t) / 0.35, 0.0, 1.0) * (0.75 + 0.25 * sin(t * 30.0 + float(m["ph"])))
		var p := base + (m["p"] as Vector2)
		var v: Vector2 = m["v"]
		var col := HOT_GOLD if bool(m["gold"]) else HOT
		var tail := v * 0.022
		if tail.length() < 2.0:
			tail = Vector2(0, 2.0)
		glow_dot(ci, p, 7.0, Color(col.r, col.g, col.b, 0.35 * a))
		ci.draw_line(p - tail, p, Color(col.r, col.g, col.b, a), 2.0)


static func _ease_out(u: float) -> float:
	return 1.0 - (1.0 - u) * (1.0 - u)
