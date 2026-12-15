# M2 页面：东洲舆图（遁速赶路）/ 青阳城坊市（万宝楼 · 悬赏榜 · 牙行）/ 经脉页「遁法」页签
# 复用 HudUI 的纸墨组件（_pg_card / _ink_label / _style_button / _seal …）
class_name HudM2
extends RefCounted

signal request_travel(loc_id: String)
signal request_leave_city()

var hud: HudUI
var sel_loc := "heifeng"
var map_view: MapView
var map_card: VBoxContainer

var city_panel: PanelContainer
var city_tab := "market"
var city_pages := {}
var city_tabs: Array = []
var city_bag_slots: Array = []
var lbl_city_stones: Label
var btn_city_back: Button
var lbl_market_rumor: Label
var shelf_grid: GridContainer
var bounty_row: HBoxContainer
var sin_box: VBoxContainer
var house_row: HBoxContainer

var dun_head: HBoxContainer
var dun_row: HBoxContainer

const TIER := ["一", "二", "三"]


func _init(p_hud: HudUI) -> void:
	hud = p_hud


func _days_txt(loc_id: String) -> String:
	var L: Dictionary = GameData.LOCATIONS[loc_id]
	return "%d 里 · %d 日" % [int(L["dist"]), GameState.travel_days(float(L["dist"]))]


# ======================================================================
# 东洲舆图
# ======================================================================
func build_map(panel: PanelContainer) -> void:
	for ch in panel.get_children():
		ch.queue_free()
	panel.offset_left = -600
	panel.offset_right = 600
	panel.offset_top = -284
	panel.offset_bottom = 248
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)
	var t := Label.new()
	t.text = "东洲舆图"
	hud._gild(t, 22)
	var tb := hud._stroke_box(t)
	tb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(tb)
	hud.lbl_map_rumor = Label.new()
	hud.lbl_map_rumor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.lbl_map_rumor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.lbl_map_rumor.add_theme_font_size_override("font_size", 12)
	hud.lbl_map_rumor.add_theme_color_override("font_color", hud.INK_SUB)
	hdr.add_child(hud.lbl_map_rumor)
	var bx := Button.new()
	bx.text = "合上舆图 [Esc]"
	hud._style_button(bx, hud.C_GOLD_DIM)
	bx.custom_minimum_size = Vector2(130, 32)
	bx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bx.pressed.connect(hud.close_all_modals)
	hdr.add_child(bx)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(body)
	map_view = MapView.new()
	map_view.custom_minimum_size = Vector2(735, 452)
	map_view.m2 = self
	body.add_child(map_view)
	map_card = VBoxContainer.new()
	map_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_card.add_theme_constant_override("separation", 6)
	body.add_child(map_card)
	hud.lbl_map_nemesis = Label.new() # 兼容旧引用（血仇线索放进卡片底部）
	hud.lbl_map_nemesis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func select_loc(loc_id: String) -> void:
	sel_loc = loc_id
	refresh_map()


func refresh_map() -> void:
	if map_card == null:
		return
	hud._clear(map_card)
	var L: Dictionary = GameData.LOCATIONS[sel_loc]
	var aw := Control.new()
	aw.custom_minimum_size = Vector2(0, 150)
	aw.clip_contents = true
	map_card.add_child(aw)
	var art := TextureRect.new()
	art.texture = AssetDB.tex(String(L["art"]))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	aw.add_child(art)
	var nm := hud._ink_label(String(L["name"]), 30, hud.INK, true)
	nm.set_meta("keep_style", true)
	if AssetDB.font_wild != null:
		nm.add_theme_font_override("font", AssetDB.font_wild)
	map_card.add_child(nm)
	map_card.add_child(hud._ink_label(String(L["risk"]) + "    " + String(L["yield"]), 11, hud.CINNABAR, false, true))
	var d := hud._ink_label(String(L["desc"]), 12, hud.INK_SUB, false, true)
	d.custom_minimum_size = Vector2(380, 0)
	map_card.add_child(d)
	# 赶路计算：距离 ÷ 遁速
	var dist := float(L["dist"])
	var v := GameState.dun_speed()
	var days := GameState.travel_days(dist)
	var calc := PanelContainer.new()
	calc.add_theme_stylebox_override("panel", hud._pg_card(true, 10))
	calc.set_meta("inked", true)
	map_card.add_child(calc)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 2)
	calc.add_child(cv)
	cv.add_child(hud._ink_label("赶路  %d 里 ÷ 遁速 %d 里/日 = %d 日" % [int(dist), int(v), days], 15, hud.INK, true))
	var dn := "无遁法" if GameState.equipped_dun.is_empty() else "%s %s重" % [GameData.DUN_METHODS[GameState.equipped_dun]["name"], TIER[GameState.dun_lv() - 1]]
	cv.add_child(hud._ink_label("往返共耗命火 %d 日 · 现余 %d 日 · 运转遁法：%s" % [days * 2, GameState.life_fire, dn], 11, hud.INK_SUB))
	var foot := Control.new()
	foot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_card.add_child(foot)
	if not GameState.nemesis_name.is_empty():
		map_card.add_child(hud._ink_label("【身世血仇】%s —— %s" % [GameState.nemesis_name, GameState.nemesis_clue], 11, Color(0.62, 0.20, 0.16), false, true))
	var go := Button.new()
	go.custom_minimum_size = Vector2(0, 40)
	go.text = ("启程 · 踏入%s（赶路 %d 日）" if L["kind"] == "raid" else "启程 · 前往%s（赶路 %d 日）") % [L["name"], days]
	hud._style_button(go, hud.C_JADE)
	var cap := sel_loc
	go.pressed.connect(func(): request_travel.emit(cap))
	map_card.add_child(go)


# ======================================================================
# 青阳城：万宝楼 / 悬赏榜 / 牙行
# ======================================================================
func build_city(root: Control) -> PanelContainer:
	city_panel = PanelContainer.new()
	city_panel.set_anchors_preset(Control.PRESET_CENTER)
	city_panel.offset_left = -600
	city_panel.offset_right = 600
	city_panel.offset_top = -284
	city_panel.offset_bottom = 248
	city_panel.add_theme_stylebox_override("panel", hud._pg_panel())
	city_panel.visible = false
	root.add_child(city_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	city_panel.add_child(vb)
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)
	var t := Label.new()
	t.text = "青阳城 · 坊市"
	hud._gild(t, 22)
	var tb := hud._stroke_box(t)
	tb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(tb)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(12, 0)
	hdr.add_child(sp)
	city_tabs.clear()
	for it in [["market", "万宝楼", "ic_market"], ["bounty", "悬赏榜", "ic_bounty"], ["house", "牙行", "ic_house"]]:
		var tbn := hud._make_cat_tab(String(it[1]), String(it[2]))
		var tid := String(it[0])
		tbn.set_meta("cat", tid)
		tbn.pressed.connect(func(): set_city_tab(tid))
		hdr.add_child(tbn)
		city_tabs.append(tbn)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(fill)
	lbl_city_stones = hud._ink_label("", 18, hud.INK, true)
	lbl_city_stones.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(lbl_city_stones)
	btn_city_back = Button.new()
	hud._style_button(btn_city_back, hud.C_GOLD_DIM)
	btn_city_back.custom_minimum_size = Vector2(170, 34)
	btn_city_back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn_city_back.pressed.connect(func(): hud.close_all_modals())
	hdr.add_child(btn_city_back)

	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.custom_minimum_size = Vector2(1120, 410)
	vb.add_child(body)

	# ---- 万宝楼
	var pm := HBoxContainer.new()
	pm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pm.add_theme_constant_override("separation", 20)
	body.add_child(pm)
	city_pages["market"] = pm
	var lcol := VBoxContainer.new()
	lcol.custom_minimum_size = Vector2(290, 0)
	lcol.add_theme_constant_override("separation", 6)
	pm.add_child(lcol)
	var aw := Control.new()
	aw.custom_minimum_size = Vector2(290, 190)
	aw.clip_contents = true
	lcol.add_child(aw)
	var art := TextureRect.new()
	art.texture = AssetDB.tex("ui/ill_city.png")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	aw.add_child(art)
	lbl_market_rumor = hud._ink_label("", 12, hud.CINNABAR, false, true)
	lbl_market_rumor.custom_minimum_size = Vector2(290, 0)
	lcol.add_child(lbl_market_rumor)
	lcol.add_child(hud._ink_label("万宝楼只收不问来路：险地所得按估价五成五收购，行情紧缺时溢价。\n货架上却只有凡品丹符 —— 真正的好东西，散修在坊市是买不到的。", 12, hud.INK_SUB, false, true))
	var mcol := VBoxContainer.new()
	mcol.add_theme_constant_override("separation", 4)
	pm.add_child(mcol)
	mcol.add_child(hud._section("出售", "右键乾坤袋中物品即售"))
	var bag_g := GridContainer.new()
	bag_g.columns = 4
	bag_g.add_theme_constant_override("h_separation", 6)
	bag_g.add_theme_constant_override("v_separation", 6)
	mcol.add_child(bag_g)
	city_bag_slots.clear()
	for i in range(GameState.BACKPACK_SIZE):
		var sl := ItemSlotUI.new()
		sl.setup_slot("backpack", i, "", 68)
		sl.paper = true
		sl.slot_clicked.connect(_on_city_slot)
		sl.slot_hovered.connect(hud._show_tooltip)
		sl.slot_unhovered.connect(hud._hide_tooltip)
		bag_g.add_child(sl)
		city_bag_slots.append(sl)
	var rcol := VBoxContainer.new()
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.add_theme_constant_override("separation", 4)
	pm.add_child(rcol)
	rcol.add_child(hud._section("货架", "凡品 · 每三日上新"))
	shelf_grid = GridContainer.new()
	shelf_grid.columns = 2
	shelf_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf_grid.add_theme_constant_override("h_separation", 8)
	shelf_grid.add_theme_constant_override("v_separation", 6)
	rcol.add_child(shelf_grid)

	# ---- 悬赏榜
	var pb := VBoxContainer.new()
	pb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pb.add_theme_constant_override("separation", 8)
	body.add_child(pb)
	city_pages["bounty"] = pb
	pb.add_child(hud._section("悬赏榜", "接下悬赏，目标会潜入黑风林 · 同时最多两张 · 五日一换"))
	bounty_row = HBoxContainer.new()
	bounty_row.add_theme_constant_override("separation", 12)
	pb.add_child(bounty_row)
	sin_box = VBoxContainer.new()
	sin_box.add_theme_constant_override("separation", 4)
	pb.add_child(sin_box)

	# ---- 牙行
	var ph := VBoxContainer.new()
	ph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ph.add_theme_constant_override("separation", 8)
	body.add_child(ph)
	city_pages["house"] = ph
	ph.add_child(hud._section("牙行 · 灵脉洞府", "花钱换房，不搞基建 · 洞府越好，打坐越快、命火越省"))
	house_row = HBoxContainer.new()
	house_row.add_theme_constant_override("separation", 10)
	house_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ph.add_child(house_row)
	set_city_tab("market")
	return city_panel


func _on_city_slot(c_name: String, idx: int, btn: int) -> void:
	if btn == MOUSE_BUTTON_RIGHT and c_name == "backpack":
		hud._hide_tooltip()
		GameState.sell_item(c_name, idx)


func set_city_tab(tid: String) -> void:
	city_tab = tid
	for k in city_pages:
		(city_pages[k] as Control).visible = (k == tid)
	for tb in city_tabs:
		var on := String(tb.get_meta("cat")) == tid
		(tb.get_child(2) as Label).add_theme_color_override("font_color", hud.CINNABAR if on else hud.INK_SUB)
		(tb.get_child(0) as TextureRect).self_modulate = Color(1.0, 0.78, 0.62) if on else Color.WHITE
	refresh_city()


func refresh_city() -> void:
	if city_panel == null or not city_panel.visible:
		return
	GameState.refresh_market()
	GameState.refresh_bounties()
	lbl_city_stones.text = "灵石 %d    " % GameState.spirit_stones
	btn_city_back.text = "出门 [Esc]"
	for i in range(city_bag_slots.size()):
		city_bag_slots[i].set_item_data(GameState.backpack[i])
	match city_tab:
		"market":
			_refresh_market()
		"bounty":
			_refresh_bounty()
		"house":
			_refresh_house()


func _refresh_market() -> void:
	lbl_market_rumor.text = GameState.market_rumor()
	hud._clear(shelf_grid)
	for i in range(GameState.market_stock.size()):
		var st: Dictionary = GameState.market_stock[i]
		var k := String(st["key"])
		var nm := ""
		var icon := ""
		var desc := ""
		if k.begins_with("dun:"):
			var dm: Dictionary = GameData.DUN_METHODS[k.substr(4)]
			nm = "%s · 遁法玉简" % dm["name"]
			icon = "f-scroll.png"
			desc = String(dm["short_rule"])
		else:
			var tp: Dictionary = GameData.ITEMS[k]
			nm = String(tp["name"])
			icon = String(tp["icon"])
			desc = String(tp["desc"])
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", hud._pg_card(false, 8))
		card.set_meta("inked", true)
		shelf_grid.add_child(card)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		card.add_child(hb)
		hb.add_child(hud._item_icon(icon, 42.0))
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 0)
		hb.add_child(tv)
		var l1 := hud._ink_label(nm, 15, hud.INK, true)
		l1.clip_text = true
		l1.custom_minimum_size = Vector2(60, 0)
		tv.add_child(l1)
		var l2 := hud._ink_label("%d 灵石 · 余 %d" % [int(st["price"]), int(st["count"])], 11, hud.INK_SUB)
		l2.clip_text = true
		l2.custom_minimum_size = Vector2(60, 0)
		tv.add_child(l2)
		card.tooltip_text = desc
		var b := Button.new()
		b.text = "购入"
		b.disabled = int(st["count"]) <= 0 or GameState.spirit_stones < int(st["price"])
		hud._style_button(b)
		b.custom_minimum_size = Vector2(64, 30)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var ci := i
		b.pressed.connect(func():
			GameState.buy_stock(ci)
			refresh_city())
		hb.add_child(b)


func _refresh_bounty() -> void:
	hud._clear(bounty_row)
	for i in range(GameState.bounties.size()):
		var b: Dictionary = GameState.bounties[i]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 230)
		card.add_theme_stylebox_override("panel", hud._pg_card(bool(b["accepted"]), 10))
		card.set_meta("inked", true)
		bounty_row.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)
		var top := HBoxContainer.new()
		cv.add_child(top)
		top.add_child(hud._item_icon("ui/ic_bounty.png", 46.0))
		var nmv := VBoxContainer.new()
		nmv.add_theme_constant_override("separation", 0)
		top.add_child(nmv)
		nmv.add_child(hud._ink_label(String(b["name"]), 24, hud.INK, true))
		nmv.add_child(hud._ink_label(String(b["faction"]), 12, hud.CINNABAR))
		var rl := int(b["realm"])
		var rlab := hud._ink_label("境界：%s" % GameData.realm_name(rl), 13, hud.INK)
		rlab.set_meta("keep_style", true)
		rlab.add_theme_color_override("font_color", Color(0.60, 0.16, 0.12) if rl >= GameState.realm_idx + 2 else hud.INK)
		cv.add_child(rlab)
		cv.add_child(hud._ink_label("赏银  %d 灵石" % int(b["reward"]), 20, Color(0.58, 0.42, 0.12), true))
		cv.add_child(hud._ink_label("目击：黑风林一带 · 身上另有财物", 11, hud.INK_SUB))
		var f := Control.new()
		f.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(f)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 34)
		hud._style_button(btn)
		var ci := i
		if b["claimed"]:
			btn.text = "赏银已领"
			btn.disabled = true
		elif b["done"]:
			btn.text = "已伏诛 · 领赏"
			btn.pressed.connect(func():
				GameState.claim_bounty(ci)
				refresh_city())
		elif b["accepted"]:
			btn.text = "已接 · 去黑风林寻他"
			btn.disabled = true
		else:
			btn.text = "揭榜接取"
			btn.pressed.connect(func():
				GameState.accept_bounty(ci)
				refresh_city())
		cv.add_child(btn)
	hud._clear(sin_box)
	var sc := PanelContainer.new()
	sc.add_theme_stylebox_override("panel", hud._pg_card(GameState.sin >= 3, 10))
	sc.set_meta("inked", true)
	sin_box.add_child(sc)
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 14)
	sc.add_child(sh)
	sh.add_child(hud._seal("孽", 44.0, Color(1, 1, 1) if GameState.sin >= 3 else Color(0.6, 0.6, 0.6)))
	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.add_child(sv)
	if GameState.sin >= 3:
		sv.add_child(hud._ink_label("通缉 · %s · 悬赏 %d 灵石" % [GameState.player_name, GameState.wanted_reward()], 20, hud.CINNABAR, true))
		sv.add_child(hud._ink_label("杀孽 %d：你先动手杀了太多人。险地里会撞上冲你来的赏金猎人。花两倍赏银疏通官府可撤下通缉。" % GameState.sin, 12, hud.INK_SUB, false, true))
	else:
		sv.add_child(hud._ink_label("杀孽 %d / 3" % GameState.sin, 18, hud.INK, true))
		sv.add_child(hud._ink_label("杀人敛财自有代价：主动出手杀死修士累积杀孽（对方先动手、悬赏目标与赏金猎人不算），满三则被通缉。", 12, hud.INK_SUB, false, true))
	if GameState.sin > 0:
		var cb := Button.new()
		cb.text = "疏通消孽（%d 灵石）" % (GameState.wanted_reward() * 2) if GameState.sin >= 3 else "无需疏通"
		cb.disabled = GameState.sin < 3
		hud._style_button(cb, hud.CINNABAR)
		cb.custom_minimum_size = Vector2(190, 36)
		cb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cb.pressed.connect(func():
			GameState.clear_sin()
			refresh_city())
		sh.add_child(cb)


func _refresh_house() -> void:
	hud._clear(house_row)
	for ti in range(GameData.CAVE_TIERS.size()):
		var ct: Dictionary = GameData.CAVE_TIERS[ti]
		var own := ti == GameState.cave_tier
		var had := ti < GameState.cave_tier
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", hud._pg_card(own, 10))
		card.set_meta("inked", true)
		card.modulate = Color(1, 1, 1, 0.6) if had else Color.WHITE
		house_row.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		cv.add_child(top)
		top.add_child(hud._seal(["一", "二", "三", "四", "五"][ti] + "阶", 42.0, Color(1, 1, 1) if ti <= GameState.cave_tier else Color(0.70, 0.66, 0.60)))
		top.add_child(hud._ink_label(String(ct["name"]), 22, hud.INK, true))
		cv.add_child(hud._ink_label("打坐收益 ×%.1f" % float(ct["med"]), 14, hud.INK))
		cv.add_child(hud._ink_label("每十日返还命火 %d 天" % int(ct["life_back"]) if int(ct["life_back"]) > 0 else "命火无减耗", 12, hud.INK_SUB))
		cv.add_child(hud._ink_label("解锁：" + String(ct["unlock"]), 12, hud.INK_SUB, false, true))
		if ti >= 1:
			cv.add_child(hud._ink_label("（药圃 / 丹炉 / 洗炼台将于 M2c 开放）", 10, Color(hud.INK_SUB, 0.6), false, true))
		var f := Control.new()
		f.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(f)
		var price := int(ct["price"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 36)
		hud._style_button(btn)
		if own:
			btn.text = "现居于此"
			btn.disabled = true
		elif had:
			btn.text = "已迁出"
			btn.disabled = true
		elif price < 0:
			btn.text = String(ct["how"])
			btn.disabled = true
		else:
			btn.text = "购置 · %d 灵石" % price
			btn.disabled = GameState.spirit_stones < price
			var cti := ti
			btn.pressed.connect(func():
				GameState.buy_cave(cti)
				refresh_city())
		cv.add_child(btn)


# ======================================================================
# 经脉页 · 遁法页签
# ======================================================================
func build_dun_page(body: Control) -> Control:
	var pg := VBoxContainer.new()
	pg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pg.add_theme_constant_override("separation", 8)
	body.add_child(pg)
	dun_head = HBoxContainer.new()
	dun_head.add_theme_constant_override("separation", 22)
	pg.add_child(dun_head)
	dun_row = HBoxContainer.new()
	dun_row.add_theme_constant_override("separation", 10)
	dun_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pg.add_child(dun_row)
	return pg


func refresh_dun() -> void:
	if dun_head == null:
		return
	hud._clear(dun_head)
	var v := GameState.dun_speed()
	var big := hud._ink_label("遁速 %d" % int(v), 40, hud.INK, true)
	big.set_meta("keep_style", true)
	if AssetDB.font_wild != null:
		big.add_theme_font_override("font", AssetDB.font_wild)
	big.add_theme_color_override("font_color", hud.INK)
	dun_head.add_child(big)
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 1)
	fv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dun_head.add_child(fv)
	fv.add_child(hud._ink_label("里/日 =（300 + 40 × 境界 %d 层）× 大境界 %.1f ×（1 + 遁法 %d%%）" % [GameState.realm_idx, GameState.realm_major_mult(), int(round(GameState.dun_val("bonus") * 100.0))], 14, hud.INK))
	fv.add_child(hud._ink_label("赶路：黑风林 %s · 青阳城 %s    （天数 = ⌈距离 ÷ 遁速⌉，境界越高、遁法越精，往返越省命火）" % [_days_txt("heifeng"), _days_txt("qingyang")], 12, hud.INK_SUB))
	fv.add_child(hud._ink_label("身法：战斗移速 +%d%% · 闪身距离 +%d%%" % [int(round(GameState.dun_val("move") * 100.0)), int(round(GameState.dun_val("dash") * 100.0))], 12, hud.CINNABAR))
	hud._clear(dun_row)
	for dn_id in GameData.DUN_METHODS.keys():
		var dm: Dictionary = GameData.DUN_METHODS[dn_id]
		var lv := int(GameState.learned_dun.get(dn_id, 0))
		var active: bool = GameState.equipped_dun == String(dn_id)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", hud._pg_card(active, 8))
		card.set_meta("inked", true)
		dun_row.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 3)
		card.add_child(cv)
		var aw := Control.new()
		aw.custom_minimum_size = Vector2(0, 92)
		aw.clip_contents = true
		cv.add_child(aw)
		var art := TextureRect.new()
		art.texture = AssetDB.tex("ui/%s.png" % dn_id)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if lv == 0:
			var gm := ShaderMaterial.new()
			var gs := Shader.new()
			gs.code = "shader_type canvas_item;\nvoid fragment(){ vec4 c = texture(TEXTURE, UV); float g = dot(c.rgb, vec3(0.3,0.59,0.11)); COLOR = vec4(mix(vec3(g), vec3(0.93,0.91,0.87), 0.45), c.a); }"
			gm.shader = gs
			art.material = gm
		aw.add_child(art)
		var nh := HBoxContainer.new()
		nh.add_theme_constant_override("separation", 6)
		cv.add_child(nh)
		var col: Color = dm["color"]
		nh.add_child(hud._seal(String(dm["tag"]), 28.0, col.lightened(0.25)))
		var nm := hud._ink_label(String(dm["name"]), 19, hud.INK if lv > 0 else hud.INK_SUB, true)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nh.add_child(nm)
		if lv > 0:
			nh.add_child(hud._ink_label("%s重" % TIER[lv - 1], 12, hud.CINNABAR))
		cv.add_child(hud._ink_label(String(dm["short_rule"]), 11, hud.CINNABAR if lv > 0 else hud.INK_SUB))
		for ti in range(3):
			var got := ti < lv
			var tl := hud._ink_label(String(dm["tiers"][ti]), 10, hud.INK if got else Color(hud.INK_SUB, 0.5), false, true)
			tl.custom_minimum_size = Vector2(190, 0)
			cv.add_child(tl)
		var foot := Control.new()
		foot.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(foot)
		if lv == 0:
			var src := "坊市万宝楼有售" if GameData.MARKET_GOODS.has("dun:" + String(dn_id)) else ("宗门秘传（M2b）· 险地偶得" if int(dm["rarity"]) >= 3 else "险地秘宝铁箱偶得")
			cv.add_child(hud._ink_label("未得 · " + src, 10, hud.INK_SUB, false, true))
		elif active:
			cv.add_child(hud._ink_label("—— 运转中 ——", 13, hud.CINNABAR, true))
		else:
			var b := Button.new()
			b.text = "运转此遁法"
			hud._style_button(b)
			b.custom_minimum_size = Vector2(0, 32)
			var cap := String(dn_id)
			b.pressed.connect(func(): GameState.equip_dun(cap))
			cv.add_child(b)


# ======================================================================
# 舆图画布：水墨地图 + 墨线路径 + 地点印记
# ======================================================================
class MapView extends Control:
	var m2: HudM2
	var _art: TextureRect
	var _btns := {}

	func _ready() -> void:
		clip_contents = true
		_art = TextureRect.new()
		_art.texture = AssetDB.tex("ui/map_east.png")
		_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art.show_behind_parent = true
		var sh := Shader.new()
		sh.code = "shader_type canvas_item;\nvoid fragment(){ vec4 c = texture(TEXTURE, UV); vec2 q = abs(UV - 0.5) * 2.0; float e = max(q.x, q.y); c.a *= 1.0 - smoothstep(0.86, 1.0, e); COLOR = c; }"
		var m := ShaderMaterial.new()
		m.shader = sh
		_art.material = m
		add_child(_art)
		for lid in GameData.LOCATIONS.keys():
			var b := Button.new()
			b.flat = true
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(64, 64)
			b.size = Vector2(64, 64)
			var cap := String(lid)
			b.pressed.connect(func(): m2.select_loc(cap))
			b.tooltip_text = String(GameData.LOCATIONS[lid]["name"])
			add_child(b)
			_btns[lid] = b

	func _process(_d: float) -> void:
		if is_visible_in_tree():
			for lid in _btns:
				(_btns[lid] as Button).position = _pt(GameData.LOCATIONS[lid]["pos"]) - Vector2(32, 32)
			queue_redraw()

	func _pt(p: Vector2) -> Vector2:
		return p * size

	func _draw() -> void:
		var t := Time.get_ticks_msec() * 0.001
		var home := _pt(GameData.HOME_POS)
		var f: Font = AssetDB.font_brush if AssetDB.font_brush != null else AssetDB.font_sans
		for lid in GameData.LOCATIONS.keys():
			var L: Dictionary = GameData.LOCATIONS[lid]
			var p := _pt(L["pos"])
			var sel: bool = m2.sel_loc == String(lid)
			# 墨线虚路：从洞府蜿蜒至地点
			var mid := (home + p) * 0.5 + (p - home).orthogonal().normalized() * 26.0
			var pts := PackedVector2Array()
			for i in range(25):
				var u := float(i) / 24.0
				pts.append(home.lerp(mid, u).lerp(mid.lerp(p, u), u))
			var col := Color(0.62, 0.14, 0.10, 0.9) if sel else Color(0.16, 0.13, 0.10, 0.55)
			for i in range(0, pts.size() - 1, 2):
				draw_line(pts[i], pts[i + 1], col, 3.0 if sel else 2.0, true)
			# 路程题字
			var lbl := m2._days_txt(String(lid))
			var lp := mid + Vector2(-60, -8)
			draw_string_outline(f, lp, lbl, HORIZONTAL_ALIGNMENT_CENTER, 120, 15, 5, Color(0.96, 0.93, 0.86, 0.9))
			draw_string(f, lp, lbl, HORIZONTAL_ALIGNMENT_CENTER, 120, 15, col)
		# 洞府印
		_node(home, "洞府", false, t, f, true)
		for lid in GameData.LOCATIONS.keys():
			_node(_pt(GameData.LOCATIONS[lid]["pos"]), String(GameData.LOCATIONS[lid]["name"]), m2.sel_loc == String(lid), t, f, false)

	func _node(p: Vector2, nm: String, sel: bool, t: float, f: Font, home: bool) -> void:
		if sel:
			var pr := 26.0 + 4.0 * sin(t * 3.0)
			draw_arc(p, pr, 0, TAU, 40, Color(0.70, 0.14, 0.10, 0.85), 3.0, true)
			draw_arc(p, pr + 8.0, 0, TAU, 40, Color(0.70, 0.14, 0.10, 0.35), 2.0, true)
		draw_circle(p, 13.0, Color(0.70, 0.14, 0.10, 0.95) if not home else Color(0.16, 0.30, 0.28, 0.95))
		draw_circle(p, 5.0, Color(0.98, 0.94, 0.86))
		var lp := p + Vector2(-70, -22)
		draw_string_outline(f, lp, nm, HORIZONTAL_ALIGNMENT_CENTER, 140, 22, 6, Color(0.97, 0.94, 0.87, 0.95))
		draw_string(f, lp, nm, HORIZONTAL_ALIGNMENT_CENTER, 140, 22, Color(0.12, 0.10, 0.08))
