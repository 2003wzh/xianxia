# 凌霄宗动态仙气：低层（云海之上、地台之下）画瀑布水线与水雾、浮岛起伏、低空流云；
# 高层（一切之上）画飘过的云团、仙鹤、御剑弟子、桃花瓣与天光
class_name SectFX
extends Node2D

var high := false
var ground := false         # 地面层：画侧栏杆与草坪玉石路缘（在人物之下）
var rails: Array = []       # {x, y0, y1}
var curbs: Array = []       # Rect2（像素）
var standers: Array = []    # {spr: Sprite2D, t, step}  池边立鹤：站立→低头→啄食→抬头
var flocks: Array = []      # {pos, vel, n, ph, glide}  雁阵仙鹤
var fly_tex: Texture2D
var stage: Node2D
var map_px := Vector2.ZERO

var cloud_tex: Texture2D
var crane_tex: Texture2D
var sword_tex: Texture2D

var clouds: Array = []      # {pos, spd, sc, a}
var cranes: Array = []      # {pos, vel, ph, sc}
var flyers: Array = []      # {pos, vel, outfit, trail: PackedVector2Array}
var petals: Array = []      # {pos, vel, ph, life}
var falls: Array = []       # {rect: Rect2, streaks: Array}
var bobbers: Array = []     # {node, base: Vector2, ph, amp}
var spinners: Array = []    # {node, spd}
var rays: Array = []        # {pos, w, h}
var _t := 0.0


func setup_ground(p_stage: Node2D, p_map_px: Vector2) -> void:
	stage = p_stage
	map_px = p_map_px
	ground = true


func add_rail(x: float, y0: float, y1: float) -> void:
	rails.append({"x": x, "y0": y0, "y1": y1})


func add_curb(r: Rect2) -> void:
	curbs.append(r)


func add_stander(spr: Sprite2D) -> void:
	standers.append({"spr": spr, "t": randf_range(0.5, 4.0), "step": 0})


func setup(p_stage: Node2D, p_map_px: Vector2, p_high: bool) -> void:
	stage = p_stage
	map_px = p_map_px
	high = p_high
	fly_tex = AssetDB.tex("world/sect/crane_fly.png")
	cloud_tex = AssetDB.tex("world/sect/cloud.png")
	crane_tex = AssetDB.tex("world/sect/crane.png")
	sword_tex = AssetDB.icon_tex("w-liuguang.png")
	var rng := RandomNumberGenerator.new()
	rng.seed = 404 if high else 405
	var n_cloud := 16 if high else 22
	for i in range(n_cloud):
		clouds.append({"pos": Vector2(rng.randf() * map_px.x, rng.randf() * map_px.y),
			"spd": rng.randf_range(8.0, 22.0) * (1.0 if high else 0.6),
			"sc": rng.randf_range(0.9, 1.9) if high else rng.randf_range(1.2, 2.6),
			"a": rng.randf_range(0.30, 0.55) if high else rng.randf_range(0.55, 0.85)})
	if high:
		# 仙鹤结成雁阵，领头鹤在前，两翼依次后错；扇翅与滑翔交替
		for i in range(5):
			var dir := 1.0 if i % 2 == 0 else -1.0
			flocks.append({"pos": Vector2(rng.randf() * map_px.x, rng.randf_range(0.08, 0.92) * map_px.y),
				"vel": Vector2(dir * rng.randf_range(52.0, 66.0), rng.randf_range(-6.0, 6.0)),
				"n": [5, 3, 7, 3, 5][i], "ph": rng.randf() * 6.0, "glide": rng.randf_range(2.0, 5.0), "sc": rng.randf_range(1.35, 1.6)})
		var outs := ["-zixiao", "-mosui", "-qingnang", "-zhuji"]
		for i in range(4):
			var dir2 := 1.0 if i % 2 == 0 else -1.0
			flyers.append({"pos": Vector2(rng.randf() * map_px.x, rng.randf_range(0.1, 0.9) * map_px.y),
				"vel": Vector2(dir2 * rng.randf_range(170.0, 240.0), rng.randf_range(-30.0, 30.0)),
				"outfit": outs[i % outs.size()], "trail": PackedVector2Array()})


func add_fall(r: Rect2) -> void:
	var st: Array = []
	for i in range(18):
		st.append({"x": randf(), "y": randf(), "spd": randf_range(0.7, 1.3), "len": randf_range(10.0, 26.0)})
	falls.append({"rect": r, "streaks": st})


func add_bobber(n: Node2D, amp: float) -> void:
	bobbers.append({"node": n, "base": n.position, "ph": randf() * TAU, "amp": amp})


func add_spinner(n: Node2D, spd: float) -> void:
	spinners.append({"node": n, "spd": spd})


func add_ray(p: Vector2, w: float, h: float) -> void:
	rays.append({"pos": p, "w": w, "h": h})


func _process(delta: float) -> void:
	if ground:
		_update_standers(delta)
		return
	_t += delta
	for c in clouds:
		c["pos"] = (c["pos"] as Vector2) + Vector2(float(c["spd"]) * delta, 0.0)
		if (c["pos"] as Vector2).x > map_px.x + 260.0:
			c["pos"] = Vector2(-260.0, (c["pos"] as Vector2).y)
	for fk in flocks:
		fk["pos"] = (fk["pos"] as Vector2) + (fk["vel"] as Vector2) * delta
		fk["glide"] = float(fk["glide"]) - delta
		if float(fk["glide"]) < -1.6:
			fk["glide"] = randf_range(2.5, 5.5)
		if float(fk["glide"]) > 0.0:
			fk["ph"] = float(fk["ph"]) + delta * 9.0
		var p: Vector2 = fk["pos"]
		if p.x > map_px.x + 300.0:
			fk["pos"] = Vector2(-300.0, randf_range(0.08, 0.92) * map_px.y)
		elif p.x < -300.0:
			fk["pos"] = Vector2(map_px.x + 300.0, randf_range(0.08, 0.92) * map_px.y)
	_update_rest(delta)


func _update_standers(delta: float) -> void:
	for sd in standers:
		var spr := sd["spr"] as Sprite2D
		if not is_instance_valid(spr):
			continue
		sd["t"] = float(sd["t"]) - delta
		if float(sd["t"]) <= 0.0:
			var st := (int(sd["step"]) + 1) % 4
			sd["step"] = st
			spr.frame = st
			sd["t"] = [randf_range(2.0, 5.0), 0.22, randf_range(0.8, 1.8), 0.25][st]


func _update_rest(delta: float) -> void:
	for f in flyers:
		f["pos"] = (f["pos"] as Vector2) + (f["vel"] as Vector2) * delta
		var tr: PackedVector2Array = f["trail"]
		tr.insert(0, f["pos"])
		if tr.size() > 22:
			tr.resize(22)
		f["trail"] = tr
		var fp: Vector2 = f["pos"]
		if fp.x > map_px.x + 200.0 or fp.x < -200.0:
			f["pos"] = Vector2(-200.0 if float((f["vel"] as Vector2).x) > 0.0 else map_px.x + 200.0, randf_range(0.1, 0.9) * map_px.y)
			f["trail"] = PackedVector2Array()
	for b in bobbers:
		if is_instance_valid(b["node"]):
			(b["node"] as Node2D).position = (b["base"] as Vector2) + Vector2(0.0, sin(_t * 0.9 + float(b["ph"])) * float(b["amp"]))
	for s in spinners:
		if is_instance_valid(s["node"]):
			var sn := s["node"] as Node2D
			sn.rotation += float(s["spd"]) * delta
			sn.modulate.a = 0.70 + 0.25 * sin(_t * 1.6)
	for fl in falls:
		for st in fl["streaks"]:
			st["y"] = float(st["y"]) + delta * 0.55 * float(st["spd"])
			if float(st["y"]) > 1.0:
				st["y"] = 0.0
				st["x"] = randf()
	if high:
		_update_petals(delta)
	queue_redraw()


func _update_petals(delta: float) -> void:
	var cam_p: Vector2 = stage.cam.get_screen_center_position() if stage != null and stage.get("cam") != null else Vector2.ZERO
	while petals.size() < 46:
		petals.append({"pos": cam_p + Vector2(randf_range(-760.0, 700.0), randf_range(-460.0, 380.0)),
			"vel": Vector2(randf_range(18.0, 40.0), randf_range(22.0, 44.0)), "ph": randf() * TAU, "life": randf_range(6.0, 12.0)})
	for i in range(petals.size() - 1, -1, -1):
		var pt: Dictionary = petals[i]
		pt["life"] = float(pt["life"]) - delta
		pt["ph"] = float(pt["ph"]) + delta * 3.0
		pt["pos"] = (pt["pos"] as Vector2) + ((pt["vel"] as Vector2) + Vector2(sin(float(pt["ph"])) * 16.0, 0.0)) * delta
		if float(pt["life"]) <= 0.0 or (pt["pos"] as Vector2).distance_to(cam_p) > 1000.0:
			petals.remove_at(i)


func _draw() -> void:
	if ground:
		_draw_ground()
	elif not high:
		_draw_low()
	else:
		_draw_high()


func _draw_low() -> void:
	# 低空流云：在云海与地台之间缓缓漂过，制造纵深
	if cloud_tex != null:
		var cs := cloud_tex.get_size()
		for c in clouds:
			var sc: float = c["sc"]
			draw_texture_rect(cloud_tex, Rect2((c["pos"] as Vector2) - cs * sc * 0.5, cs * sc), false, Color(1, 1, 1, float(c["a"])))
	# 瀑布：竖向水线往下流 + 底部水雾翻涌
	for fl in falls:
		var r: Rect2 = fl["rect"]
		for st in fl["streaks"]:
			var x := r.position.x + float(st["x"]) * r.size.x
			var y := r.position.y + float(st["y"]) * r.size.y
			var a := 0.55 * sin(float(st["y"]) * PI)
			draw_rect(Rect2(x, y, 2.0, float(st["len"])), Color(1.0, 1.0, 1.0, a))
		for k in range(5):
			var ph := _t * 1.3 + k * 1.7
			var mp := Vector2(r.position.x + r.size.x * (0.15 + 0.17 * k), r.end.y + sin(ph) * 4.0)
			draw_circle(mp, 14.0 + 5.0 * sin(ph * 0.8), Color(1, 1, 1, 0.22))


func _draw_ground() -> void:
	# 草坪玉石路缘：浅玉色压边 + 深色描线
	for r in curbs:
		var rr: Rect2 = r
		draw_rect(rr.grow(3.0), Color(0.20, 0.26, 0.24, 1.0), false, 2.0)
		draw_rect(rr.grow(1.0), Color(0.86, 0.92, 0.88, 1.0), false, 4.0)
		draw_rect(rr.grow(-2.0), Color(0.42, 0.56, 0.48, 0.55), false, 1.0)
	# 侧栏杆：汉白玉扶手 + 每格一根望柱
	for rl in rails:
		var x: float = rl["x"]
		var y0: float = rl["y0"]
		var y1: float = rl["y1"]
		draw_rect(Rect2(x - 4.0, y0, 8.0, y1 - y0), Color(0.18, 0.22, 0.22, 1.0))
		draw_rect(Rect2(x - 3.0, y0, 6.0, y1 - y0), Color(0.88, 0.93, 0.90, 1.0))
		draw_rect(Rect2(x - 3.0, y0, 2.0, y1 - y0), Color(1.0, 1.0, 1.0, 1.0))
		var py := y0 + 6.0
		while py < y1 - 4.0:
			draw_rect(Rect2(x - 6.0, py - 8.0, 12.0, 14.0), Color(0.18, 0.22, 0.22, 1.0))
			draw_rect(Rect2(x - 5.0, py - 7.0, 10.0, 12.0), Color(0.92, 0.96, 0.93, 1.0))
			draw_rect(Rect2(x - 3.0, py - 5.0, 6.0, 4.0), Color(0.55, 0.80, 0.72, 1.0))
			draw_rect(Rect2(x - 5.0, py + 3.0, 10.0, 2.0), Color(0.80, 0.68, 0.36, 1.0))
			py += 48.0


func _draw_high() -> void:
	# 天光：自上斜照的淡金光柱
	for ry in rays:
		var p: Vector2 = ry["pos"]
		var w: float = ry["w"]
		var h: float = ry["h"]
		var a := 0.07 + 0.03 * sin(_t * 0.7 + p.x)
		var poly := PackedVector2Array([p, p + Vector2(w, 0), p + Vector2(w * 1.8 + h * 0.35, h), p + Vector2(h * 0.35, h)])
		var cols := PackedColorArray([Color(1.0, 0.92, 0.66, a), Color(1.0, 0.92, 0.66, a), Color(1.0, 0.92, 0.66, 0.0), Color(1.0, 0.92, 0.66, 0.0)])
		draw_polygon(poly, cols)
	# 云团从头顶飘过
	if cloud_tex != null:
		var cs := cloud_tex.get_size()
		for c in clouds:
			var sc: float = c["sc"]
			draw_texture_rect(cloud_tex, Rect2((c["pos"] as Vector2) - cs * sc * 0.5, cs * sc), false, Color(1, 1, 1, float(c["a"])))
	# 仙鹤雁阵：六帧扇翅循环，滑翔时双翼平展；每只相位错开，云海上投下淡影
	if fly_tex != null:
		var cw := fly_tex.get_width() / 6.0
		var chh := float(fly_tex.get_height())
		for fk in flocks:
			var right := float((fk["vel"] as Vector2).x) > 0.0
			var dir := 1.0 if right else -1.0
			var sc: float = fk["sc"]
			var n: int = fk["n"]
			for j in range(n):
				var rank := (j + 1) / 2
				var side := -1.0 if j % 2 == 1 else 1.0
				var off := Vector2(-dir * rank * 60.0, side * rank * 34.0)
				var bp: Vector2 = (fk["pos"] as Vector2) + off + Vector2(0, sin(_t * 1.1 + j) * 3.0)
				var fr := 2
				if float(fk["glide"]) > 0.0:
					fr = int(floor(float(fk["ph"]) + j * 0.7)) % 6
				draw_set_transform(bp + Vector2(18, 130), 0.0, Vector2(dir * sc * 0.8, sc * 0.35))
				draw_texture_rect_region(fly_tex, Rect2(-cw * 0.5, -chh * 0.5, cw, chh), Rect2(fr * cw, 0, cw, chh), Color(0.2, 0.3, 0.45, 0.12))
				draw_set_transform(bp, 0.0, Vector2(dir * sc, sc))
				draw_texture_rect_region(fly_tex, Rect2(-cw * 0.5, -chh * 0.5, cw, chh), Rect2(fr * cw, 0, cw, chh))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 御剑弟子：剑光拖尾 + 脚下飞剑 + 人物
	for f in flyers:
		var tr: PackedVector2Array = f["trail"]
		for i in range(tr.size() - 1):
			var a2 := 0.55 * (1.0 - float(i) / tr.size())
			draw_line(tr[i] + Vector2(0, 4), tr[i + 1] + Vector2(0, 4), Color(0.62, 0.95, 1.0, a2), 5.0 * (1.0 - float(i) / tr.size()) + 1.0)
		var fp: Vector2 = f["pos"]
		var right := float((f["vel"] as Vector2).x) > 0.0
		if sword_tex != null:
			var ss := sword_tex.get_size()
			draw_set_transform(fp + Vector2(0, 2), deg_to_rad(45.0 if right else -45.0), Vector2(0.9 if right else -0.9, 0.9))
			draw_texture(sword_tex, -ss * 0.5, Color(1.2, 1.25, 1.35))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var info := AssetDB.char_sheet_info("idle", "side", String(f["outfit"]))
		var tex: Texture2D = info["tex"]
		if tex != null:
			var cw := float(info["cw"])
			var ch := float(info["ch"])
			draw_set_transform(fp, 0.0, Vector2(1.0 if right else -1.0, 1.0))
			draw_texture_rect_region(tex, Rect2(-cw * 0.5, -ch + 4.0, cw, ch), Rect2(0, 0, cw, ch))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 桃花瓣
	for pt in petals:
		var pp: Vector2 = (pt["pos"] as Vector2).round()
		var al := clampf(float(pt["life"]), 0.0, 1.0)
		draw_rect(Rect2(pp, Vector2(3, 2)), Color(1.0, 0.72, 0.82, 0.85 * al))
		draw_rect(Rect2(pp + Vector2(1, 1), Vector2(1, 1)), Color(1.0, 0.92, 0.95, 0.9 * al))
