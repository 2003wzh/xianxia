# 凌霄宗面板：宗门（入门 / 身份晋升）· 任务堂 · 藏经阁（贡献兑换）
class_name HudSect
extends RefCounted

var hud # HudUI
var sect_panel: PanelContainer
var tab := "hall"
var tabs: Array = []
var pages := {}
var lbl_contrib: Label
var hall_box: VBoxContainer
var task_row: HBoxContainer
var shop_grid: GridContainer
var lbl_title: Label
var portal_grid: GridContainer
var tourney_box: VBoxContainer


func _init(p_hud) -> void:
	hud = p_hud


func build(root: Control) -> PanelContainer:
	sect_panel = PanelContainer.new()
	sect_panel.set_anchors_preset(Control.PRESET_CENTER)
	sect_panel.offset_left = -600
	sect_panel.offset_right = 600
	sect_panel.offset_top = -284
	sect_panel.offset_bottom = 248
	sect_panel.add_theme_stylebox_override("panel", hud._pg_panel())
	sect_panel.visible = false
	root.add_child(sect_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	sect_panel.add_child(vb)
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)
	lbl_title = Label.new()
	lbl_title.text = "凌霄宗"
	hud._gild(lbl_title, 22)
	var tb: Control = hud._stroke_box(lbl_title)
	tb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(tb)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(12, 0)
	hdr.add_child(sp)
	tabs.clear()
	for it in [["hall", "宗门", "ic_sect"], ["task", "任务堂", "ic_task"], ["scripture", "藏经阁", "ic_scripture"], ["tourney", "外门大比", "ic_task"], ["portal", "接引台", "ic_sect"]]:
		var tbn: Button = hud._make_cat_tab(String(it[1]), String(it[2]))
		var tid := String(it[0])
		tbn.set_meta("cat", tid)
		tbn.pressed.connect(func(): set_tab(tid))
		hdr.add_child(tbn)
		tabs.append(tbn)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(fill)
	lbl_contrib = hud._ink_label("", 18, hud.INK, true)
	lbl_contrib.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(lbl_contrib)
	var back := Button.new()
	back.text = "出门 [Esc]"
	hud._style_button(back, hud.C_GOLD_DIM)
	back.custom_minimum_size = Vector2(140, 34)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): hud.close_all_modals())
	hdr.add_child(back)

	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.custom_minimum_size = Vector2(1120, 410)
	vb.add_child(body)

	# ---- 宗门：左画右身份
	var ph := HBoxContainer.new()
	ph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ph.add_theme_constant_override("separation", 20)
	body.add_child(ph)
	pages["hall"] = ph
	var lcol := VBoxContainer.new()
	lcol.custom_minimum_size = Vector2(380, 0)
	lcol.add_theme_constant_override("separation", 6)
	ph.add_child(lcol)
	var aw := Control.new()
	aw.custom_minimum_size = Vector2(380, 254)
	aw.clip_contents = true
	lcol.add_child(aw)
	var art := TextureRect.new()
	art.texture = AssetDB.tex("ui/ill_sect.png")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	aw.add_child(art)
	lcol.add_child(hud._ink_label("东洲正道大宗，山门立于云海之上。\n宗门任务攒贡献 · 贡献换藏经阁珍藏 · 外门大比前三晋升内门。\n上乘功法、紫电雷遁、法宝与灵峰洞天，散修求而不得，弟子以功换之。", 12, hud.INK_SUB, false, true))
	hall_box = VBoxContainer.new()
	hall_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hall_box.add_theme_constant_override("separation", 8)
	ph.add_child(hall_box)

	# ---- 任务堂
	var pt := VBoxContainer.new()
	pt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pt.add_theme_constant_override("separation", 8)
	body.add_child(pt)
	pages["task"] = pt
	pt.add_child(hud._section("任务堂", "同时最多领两件 · 四日一换 · 猎妖进度在黑风林累计，缉杀目标会潜入黑风林"))
	task_row = HBoxContainer.new()
	task_row.add_theme_constant_override("separation", 12)
	task_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pt.add_child(task_row)

	# ---- 藏经阁
	var ps := VBoxContainer.new()
	ps.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ps.add_theme_constant_override("separation", 6)
	body.add_child(ps)
	pages["scripture"] = ps
	ps.add_child(hud._section("藏经阁 · 贡献兑换", "宗门珍藏：身份越高，可换之物越珍贵（悬停看详情）"))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ps.add_child(sc)
	shop_grid = GridContainer.new()
	shop_grid.columns = 3
	shop_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_grid.add_theme_constant_override("h_separation", 10)
	shop_grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(shop_grid)

	# ---- 接引台：外门 / 主峰 / 十一次峰
	var pp := VBoxContainer.new()
	pp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pp.add_theme_constant_override("separation", 6)
	body.add_child(pp)
	pages["portal"] = pp
	pp.add_child(hud._section("接引台 · 御云往来", "外门弟子只能留在外门；入内门后可登主峰，并择一峰拜入（择定不可改）"))
	var psc := ScrollContainer.new()
	psc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	psc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pp.add_child(psc)
	portal_grid = GridContainer.new()
	portal_grid.columns = 5
	portal_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portal_grid.add_theme_constant_override("h_separation", 8)
	portal_grid.add_theme_constant_override("v_separation", 8)
	psc.add_child(portal_grid)

	# ---- 外门大比：左插画与规矩，右对阵
	var pt2 := HBoxContainer.new()
	pt2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pt2.add_theme_constant_override("separation", 20)
	body.add_child(pt2)
	pages["tourney"] = pt2
	var tl := VBoxContainer.new()
	tl.custom_minimum_size = Vector2(380, 0)
	tl.add_theme_constant_override("separation", 6)
	pt2.add_child(tl)
	var taw := Control.new()
	taw.custom_minimum_size = Vector2(380, 254)
	taw.clip_contents = true
	tl.add_child(taw)
	var tart := TextureRect.new()
	tart.texture = AssetDB.tex("ui/ill_outer_tournament.png")
	tart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tart.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	taw.add_child(tart)
	tl.add_child(hud._ink_label("每 30 日一届，" + GameData.realm_name(GameData.OUTER_TOURNEY_REALM) + "方可报名，前三名晋升内门。\n八人单败淘汰，四强败者再打季军战。\n擂台点到为止：气血跌破一成五即判负，不伤性命；每场之后医修为你疗伤。", 12, hud.INK_SUB, false, true))
	tourney_box = VBoxContainer.new()
	tourney_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tourney_box.add_theme_constant_override("separation", 8)
	pt2.add_child(tourney_box)
	return sect_panel


func set_tab(t: String) -> void:
	tab = t
	for k in pages:
		pages[k].visible = k == t
	for b in tabs:
		var on: bool = String(b.get_meta("cat")) == t
		(b.get_child(2) as Label).add_theme_color_override("font_color", hud.CINNABAR if on else hud.INK_SUB)
		(b.get_child(0) as TextureRect).self_modulate = Color(1.0, 0.78, 0.62) if on else Color.WHITE
	refresh()


func refresh() -> void:
	if sect_panel == null or not sect_panel.visible:
		return
	GameState.refresh_sect_tasks()
	lbl_contrib.text = ("%s · 贡献 %d    " % [GameState.sect_rank_name(), GameState.contrib]) if GameState.sect_joined else "散修 · 尚未入门    "
	match tab:
		"hall":
			_refresh_hall()
		"task":
			_refresh_tasks()
		"scripture":
			_refresh_shop()
		"portal":
			_refresh_portal()
		"tourney":
			_refresh_tourney()


func _refresh_hall() -> void:
	hud._clear(hall_box)
	hall_box.add_child(hud._section("身份", "累计贡献 %d" % GameState.contrib_total if GameState.sect_joined else "炼气二层方可叩山门"))
	if not GameState.sect_joined:
		var jc := PanelContainer.new()
		jc.add_theme_stylebox_override("panel", hud._pg_card(true, 14))
		jc.set_meta("inked", true)
		hall_box.add_child(jc)
		var jv := VBoxContainer.new()
		jv.add_theme_constant_override("separation", 8)
		jc.add_child(jv)
		jv.add_child(hud._ink_label("拜入凌霄宗", 26, hud.INK, true))
		jv.add_child(hud._ink_label("入门即为外门弟子，赐贡献 20。可领宗门任务、在藏经阁以贡献兑换珍藏。\n要求：炼气二层（当前 %s）" % GameData.realm_name(GameState.realm_idx), 13, hud.INK_SUB, false, true))
		var jb := Button.new()
		jb.text = "叩拜山门 · 入宗"
		jb.custom_minimum_size = Vector2(220, 40)
		jb.disabled = GameState.realm_idx < GameData.SECT_JOIN_REALM
		hud._style_button(jb, hud.CINNABAR)
		jb.pressed.connect(func():
			GameState.join_sect()
			refresh())
		jv.add_child(jb)
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hall_box.add_child(row)
	for ri in range(GameData.SECT_RANKS.size()):
		var rk: Dictionary = GameData.SECT_RANKS[ri]
		var own := ri == GameState.sect_rank
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", hud._pg_card(own, 12))
		card.set_meta("inked", true)
		row.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)
		cv.add_child(hud._seal(["外", "内", "真"][ri], 44.0, Color(1, 1, 1) if ri <= GameState.sect_rank else Color(0.66, 0.64, 0.6)))
		cv.add_child(hud._ink_label(String(rk["name"]), 22, hud.INK, true))
		var need_txt: String = ["叩山门入宗\n炼气二层以上", "外门大比前三名\n每 30 日一届", "本峰真传之争\n每 90 日一届（待开放）"][ri]
		cv.add_child(hud._ink_label(String(need_txt), 12, hud.INK_SUB, false, true))
		cv.add_child(hud._ink_label(["领宗门任务 · 兑换基础珍藏", "解锁紫电雷遁、三重剑诀、法宝、灵峰洞天", "解锁斩仙飞刀、燃寿一剑等镇宗之宝"][ri], 12, hud.INK, false, true))
		var f := Control.new()
		f.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(f)
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 34)
		hud._style_button(b)
		if ri < GameState.sect_rank:
			b.text = "已历此阶"
			b.disabled = true
		elif own:
			b.text = "现居此位"
			b.disabled = true
		elif ri == GameState.sect_rank + 1:
			b.text = "大殿晋升" if GameState.can_promote() else String(["", "演武场 · 外门大比", "论剑台 · 真传之争"][ri])
			b.disabled = not GameState.can_promote()
			b.pressed.connect(func():
				GameState.promote()
				refresh())
		else:
			b.text = "未至"
			b.disabled = true
		cv.add_child(b)


func _refresh_tasks() -> void:
	hud._clear(task_row)
	if not GameState.sect_joined:
		task_row.add_child(hud._ink_label("执事：「外人不得领宗门任务。」—— 先在宗门页拜入山门。", 16, hud.INK_SUB, false, true))
		return
	for i in range(GameState.sect_tasks.size()):
		var t: Dictionary = GameState.sect_tasks[i]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", hud._pg_card(bool(t["accepted"]) and not bool(t["claimed"]), 10))
		card.set_meta("inked", true)
		task_row.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 5)
		card.add_child(cv)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		cv.add_child(top)
		top.add_child(hud._seal({"hunt": "猎", "gather": "采", "slay": "缉"}[t["type"]], 40.0))
		var tl: Label = hud._ink_label(String(t["title"]), 16, hud.INK, true)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tl.clip_text = true
		tl.custom_minimum_size = Vector2(80, 0)
		card.tooltip_text = String(t["title"])
		top.add_child(tl)
		cv.add_child(hud._ink_label(String(t["desc"]), 12, hud.INK_SUB, false, true))
		var prog := ""
		match String(t["type"]):
			"hunt":
				prog = "进度 %d / %d" % [int(t["prog"]), int(t["need"])]
			"gather":
				prog = "袋中 %d / %d" % [GameState._count_in_bag(String(t["item"])), int(t["need"])]
			"slay":
				prog = "已伏诛" if t["done"] else "目标潜于黑风林"
		cv.add_child(hud._ink_label(prog, 13, hud.CINNABAR if t["done"] else hud.INK))
		cv.add_child(hud._ink_label("贡献 +%d%s" % [int(t["contrib"]), ("  灵石 +%d" % int(t["stones"])) if int(t["stones"]) > 0 else ""], 19, Color(0.58, 0.42, 0.12), true))
		var f := Control.new()
		f.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(f)
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 34)
		hud._style_button(b)
		var ci := i
		if t["claimed"]:
			b.text = "已交付"
			b.disabled = true
		elif t["accepted"] and (t["done"] or t["type"] == "gather"):
			b.text = "交付任务"
			b.pressed.connect(func():
				GameState.submit_sect_task(ci)
				refresh())
		elif t["accepted"]:
			b.text = "进行中"
			b.disabled = true
		else:
			b.text = "领取"
			b.pressed.connect(func():
				GameState.accept_sect_task(ci)
				refresh())
		cv.add_child(b)


func _refresh_shop() -> void:
	hud._clear(shop_grid)
	for i in range(GameData.SECT_SHOP.size()):
		var e: Dictionary = GameData.SECT_SHOP[i]
		var k := String(e["key"])
		var locked: bool = not GameState.sect_joined or GameState.sect_rank < int(e["rank"])
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(360, 0)
		card.add_theme_stylebox_override("panel", hud._pg_card(int(e["rank"]) >= 1 and not locked, 8))
		card.set_meta("inked", true)
		shop_grid.add_child(card)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		card.add_child(hb)
		var icon := "ui/ic_house.png"
		if not k.begins_with("cave:"):
			var it := GameData.make_sect_reward(k)
			icon = String(it.get("icon", "f-scroll.png"))
			card.tooltip_text = GameData.format_tooltip(it)
		else:
			card.tooltip_text = "宗门赐予的灵脉洞府：打坐收益 ×2.3，每十日返还命火 2 天。"
		var ic: TextureRect = hud._item_icon(icon, 44.0)
		if locked:
			ic.modulate = Color(0.55, 0.55, 0.55)
		hb.add_child(ic)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 0)
		hb.add_child(tv)
		var l1: Label = hud._ink_label(GameData.sect_reward_name(k), 15, hud.INK, true)
		l1.clip_text = true
		l1.custom_minimum_size = Vector2(60, 0)
		tv.add_child(l1)
		var need_txt := "贡献 %d" % int(e["cost"])
		if int(e["rank"]) > 0:
			need_txt += " · 需%s" % GameData.SECT_RANKS[int(e["rank"])]["name"]
		tv.add_child(hud._ink_label(need_txt, 11, hud.CINNABAR if locked else hud.INK_SUB))
		var b := Button.new()
		b.text = "兑换"
		b.disabled = locked or GameState.contrib < int(e["cost"])
		hud._style_button(b)
		b.custom_minimum_size = Vector2(64, 30)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var ci := i
		b.pressed.connect(func():
			GameState.buy_sect_item(ci)
			refresh())
		hb.add_child(b)


func _refresh_portal() -> void:
	hud._clear(portal_grid)
	var areas: Array = ["outer", "main"]
	areas.append_array(GameData.SECT_PEAK_ORDER)
	for area in areas:
		var a := String(area)
		var st: Array = GameState.sect_portal_state(a)
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(212, 0)
		card.add_theme_stylebox_override("panel", hud._pg_card(a == GameState.sect_area or a == GameState.sect_peak, 10))
		card.set_meta("inked", true)
		portal_grid.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)
		var hr := HBoxContainer.new()
		hr.add_theme_constant_override("separation", 6)
		cv.add_child(hr)
		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(34, 34)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture = AssetDB.tex("ui/ic_peak_%s.png" % a) if GameData.SECT_PEAKS.has(a) else AssetDB.tex("ui/ic_sect.png")
		hr.add_child(ic)
		var nm: Label = hud._ink_label(GameState.sect_area_name(a), 18, hud.INK, true)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hr.add_child(nm)
		var sub := "演武场 · 杂役堂 · 里坊"
		if a == "main":
			sub = "凌霄殿 · 祖师堂 · 论剑台"
		elif GameData.SECT_PEAKS.has(a):
			sub = "%s · %s" % [GameData.SECT_PEAKS[a]["theme"], GameData.SECT_PEAKS[a]["art"]]
		if a == GameState.sect_peak:
			sub = "本峰 · " + sub
		var sl: Label = hud._ink_label(sub, 11, hud.INK_SUB, false, false)
		sl.clip_text = true
		cv.add_child(sl)
		var b := Button.new()
		b.text = String(st[1])
		b.disabled = not bool(st[0])
		b.custom_minimum_size = Vector2(0, 30)
		hud._style_button(b, hud.CINNABAR if b.text.begins_with("择") else hud.C_JADE)
		b.pressed.connect(func(): hud.request_sect_travel.emit(a))
		cv.add_child(b)


func _refresh_tourney() -> void:
	hud._clear(tourney_box)
	var t: Dictionary = GameState.tourney
	var cur := not t.is_empty() and int(t.get("cycle", -1)) == GameState.tourney_cycle()
	var hint := "第 %d 届 · %s" % [int(t["cycle"]), GameState.TOURNEY_STAGE_NAMES[t["stage"]]] if cur else "下届开赛：第 %d 日" % GameState.tourney_next_start()
	tourney_box.add_child(hud._section("对阵", hint))
	if not cur:
		var nv: Label = hud._ink_label("本届尚未开赛。\n\n开赛当日起 %d 日内可在此报名，过期不候。\n报名须%s（你：%s）。\n若等不及，可在此静候至开赛 —— 静候的每一日都要烧命火。" % [GameData.OUTER_TOURNEY_WINDOW, GameData.realm_name(GameData.OUTER_TOURNEY_REALM), GameData.realm_name(GameState.realm_idx)], 14, hud.INK, false, true)
		tourney_box.add_child(nv)
	else:
		var names: Array = t["names"]
		var realms: Array = t["realms"]
		var cols := HBoxContainer.new()
		cols.add_theme_constant_override("separation", 14)
		tourney_box.add_child(cols)
		var qf: Array = [0, 1, 2, 3, 4, 5, 6, 7]
		var col_defs := [["八强", qf, t["qf_w"]], ["四强", t["qf_w"], t["sf_w"]],
			["决赛", t["sf_w"], [int(t["final_w"])] if int(t["final_w"]) >= 0 else []],
			["季军战", t["sf_l"], [int(t["third_w"])] if int(t["third_w"]) >= 0 else []]]
		for cd in col_defs:
			var cv := VBoxContainer.new()
			cv.custom_minimum_size = Vector2(150, 0)
			cv.add_theme_constant_override("separation", 3)
			cols.add_child(cv)
			cv.add_child(hud._ink_label(String(cd[0]), 16, hud.CINNABAR, true))
			var seats: Array = cd[1]
			var winners: Array = cd[2]
			for i in range(seats.size()):
				var s := int(seats[i])
				var lost := not winners.is_empty() and not (s in winners)
				var col: Color = hud.INK_SUB if lost else (hud.CINNABAR if s == 0 else hud.INK)
				var nm := ("你 · " if s == 0 else "") + String(names[s]) + "  " + GameData.realm_name(int(realms[s]))
				var lb: Label = hud._ink_label(nm, 13, col, s == 0)
				if lost:
					lb.modulate = Color(1, 1, 1, 0.55)
				cv.add_child(lb)
				if i % 2 == 1:
					var gap := Control.new()
					gap.custom_minimum_size = Vector2(0, 6)
					cv.add_child(gap)
		if String(t["stage"]) == "done":
			var place := int(t["place"])
			var ptxt: String = ["魁首", "第二名", "第三名", "第四名", "八强止步"][mini(place, 5) - 1]
			tourney_box.add_child(hud._ink_label("你的名次：%s%s" % [ptxt, " · 晋升内门！" if place <= 3 else ""], 20, hud.CINNABAR, true))
		else:
			var opp := GameState.tourney_opponent()
			if opp >= 0:
				tourney_box.add_child(hud._ink_label("下一场（%s）对手：%s · %s" % [GameState.TOURNEY_STAGE_NAMES[t["stage"]], names[opp], GameData.realm_name(int(realms[opp]))], 16, hud.INK, true))
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tourney_box.add_child(fill)
	var act: Array = GameState.tourney_action()
	var b := Button.new()
	b.text = String(act[1])
	b.disabled = not bool(act[0])
	b.custom_minimum_size = Vector2(300, 42)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hud._style_button(b, hud.CINNABAR)
	var kind := String(act[2])
	b.pressed.connect(func(): hud.request_tourney_action.emit(kind))
	tourney_box.add_child(b)
