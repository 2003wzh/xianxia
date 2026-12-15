# 高清极简新国风 UI 层（非像素：暗墨磨砂底 + 1px 暗金/青玉细线框 + 自由拖拽单排快捷栏 + 搜尸舔包/洞府/舆图/一命碑文）
class_name HudUI
extends CanvasLayer

signal request_start_raid()
signal request_meditate_day()
signal request_breakthrough()
signal request_reincarnate()
signal request_use_slot(container_name: String, slot_idx: int)
signal request_sect_travel(area: String)
signal request_tourney_action(kind: String)

const C_INK := Color(0.07, 0.08, 0.11, 0.90)
const C_INK_DEEP := Color(0.05, 0.06, 0.08, 0.95)
const C_GOLD := Color(0.78, 0.64, 0.39, 0.85)
const C_GOLD_DIM := Color(0.46, 0.39, 0.27, 0.70)
const C_JADE := Color(0.30, 0.62, 0.53, 0.92)
const C_TEXT := Color(0.93, 0.90, 0.83)
const C_SUB := Color(0.66, 0.63, 0.56)
# 纸墨页面配色：浓墨正文 / 淡墨副文 / 朱砂点睛
const INK := Color(0.12, 0.11, 0.10)
const INK_SUB := Color(0.38, 0.35, 0.31)
const CINNABAR := Color(0.68, 0.15, 0.11)

const HOTBAR_KEYS := ["1/Q", "2/R", "3/F", "4/C", "5", "6", "7", "8"]

var root_ctrl: Control
var world_ref: WorldStage

# 左上极简状态面板
var lbl_name_realm: Label
var conceal_badge: HBoxContainer
var conceal_badge_lbl: Label
var lianxi_rows: VBoxContainer
var lbl_lx_state: Label
var lbl_lx_desc: Label
var btn_lx: Button
var lbl_day_place: Label
var bar_hp: ProgressBar
var lbl_hp: Label
var bar_mp: ProgressBar
var lbl_mp: Label
var bar_xp: ProgressBar
var lbl_xp: Label
var lbl_lifefire: Label
var lbl_stones: Label
var lbl_mind_badge: Label
var shield_bar_wrap: Control
var bar_shield: ProgressBar
var lbl_shield: Label

# 顶部黑风林撤离条 + 妖王 Boss 专属大血条
var raid_top_box: PanelContainer
var lbl_raid_timer: Label
var lbl_raid_compass: Label
var boss_bar_box: PanelContainer
var lbl_boss_name: Label
var bar_boss_hp: ProgressBar
var bar_boss_poise: ProgressBar

# 动态新国风战斗准星层
var crosshair_ctrl: Control

# 交互提示、战斗状态胶囊与飘窗提示
var prompt_box: PanelContainer
var lbl_prompt: Label
var state_pill: PanelContainer
var lbl_state_pill: Label
var toast_vbox: VBoxContainer

# 底部单排 8 格自由快捷栏
var hotbar_slots: Array[ItemSlotUI] = []
var page_hotbar_slots: Array[ItemSlotUI] = []
var _hotbar_wrap: Control
var _hotbar_panel: PanelContainer
var _hint_bar: Control
var _action_bits: Array = []
var _combat_layer: Control
var _right_col: Control
var status_row: HudStatusRow
var minimap: HudMinimap
var lbl_sense: Label
var obj_card: PanelContainer
var obj_img: TextureRect
var lbl_obj_title: Label
var lbl_obj_1: Label
var lbl_obj_2: Label
var lbl_obj_loot: Label
var target_card: HudTargetCard
var lbl_combo: Label
var _combo_shown := 0
var _play_t := 0.0
var _hotbar_paper := false

# 模态窗口：储物囊 & 搜尸/储物箱对照面板
var modal_backdrop: ColorRect
var lbl_page_title: Label
var page_nav: HBoxContainer
var meridian_view: MeridianView
var lbl_meridian: Label
var inv_panel: PanelContainer
var weapon_slot_ui: ItemSlotUI
var artifact_slot_ui: ItemSlotUI
var trump_slot_ui: ItemSlotUI
var lbl_stats_detail: Label
var bag_slots: Array[ItemSlotUI] = []
var right_box_panel: VBoxContainer
var lbl_right_title: Label
var btn_take_all: Button
var loot_slots: Array[ItemSlotUI] = []
var active_loot_dict: Dictionary = {}
var inv_char_col: Control       # 左栏：人物立绘 + 佩剑（无外部容器时）
var inv_filter := "all"
var inv_tabs: Array = []
var lbl_inv_count: Label
var lbl_inv_name: Label
var detail_icon: TextureRect
var lbl_detail_name: Label
var lbl_detail_sub: Label
var lbl_detail_body: Label
var _detail_item: Dictionary = {}
const INV_CATS := [
	["all", "全部", "ic_bag"], ["weapon", "法器", "ic_weapon"], ["pill", "丹药", "ic_pill"],
	["talisman", "符箓", "ic_talisman"], ["slip", "玉简", "ic_slip"], ["misc", "杂物", "ic_herb"],
]

# 模态窗口：蒲团调息、功法参悟与主修心法堂
var med_panel: PanelContainer
var lbl_med_info: Label
var btn_breakthrough: Button
var mind_list_vbox: VBoxContainer
var skill_list_vbox: VBoxContainer
var slip_list_vbox: VBoxContainer
var med_tabs: Array = []
var med_pages: Dictionary = {}
var med_tab := "meridian"
var lbl_realm_big: Label
var med_xp_bar: ProgressBar
var med_xp_lbl: Label
var med_active_box: VBoxContainer
var xf_row: HBoxContainer
var sk_chips: Array = []
var sk_filter := "all"
var sk_grid: GridContainer
var slip_grid: GridContainer

# 模态窗口：水墨险地舆图面板
var map_panel: PanelContainer
var city_panel: PanelContainer
var m2: HudM2
var sect: HudSect
var sect_panel: PanelContainer
var lbl_map_rumor: Label
var lbl_map_nemesis: Label

# 模态窗口：身死道消一命碑文
var epitaph_panel: PanelContainer
var lbl_epitaph_title: Label
var lbl_epitaph_body: Label

# 高清悬停详情浮窗
var tooltip_panel: PanelContainer
var lbl_tooltip: Label


func _ready() -> void:
	layer = 10
	root_ctrl = Control.new()
	root_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_PASS
	# 全局文字：细描边 + 轻投影，文字浮在画面上而不是“印在纸上”
	var th := Theme.new()
	for cls in ["Label", "RichTextLabel", "Button"]:
		th.set_color("font_outline_color", cls, Color(0.01, 0.03, 0.04, 0.85))
		th.set_constant("outline_size", cls, 3)
	th.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.45))
	th.set_constant("shadow_offset_x", "Label", 1)
	th.set_constant("shadow_offset_y", "Label", 1)
	root_ctrl.theme = th
	add_child(root_ctrl)

	_build_top_left_status()
	_build_raid_top_bar()
	_build_boss_bar()
	_build_prompt_and_toasts()
	_build_modals()
	_build_bottom_hotbar()
	_build_tooltip()
	_build_crosshair()
	_build_combat_extras()

	_page_roots = [inv_panel, med_panel, map_panel, city_panel, sect_panel, epitaph_panel, tooltip_panel]
	var pth := Theme.new()
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(0.15, 0.14, 0.13, 0.55)
	grab.set_corner_radius_all(2)
	grab.content_margin_left = 3
	grab.content_margin_right = 3
	var grab_h := grab.duplicate() as StyleBoxFlat
	grab_h.bg_color = Color(0.68, 0.15, 0.11, 0.75)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.15, 0.14, 0.13, 0.10)
	track.content_margin_left = 3
	track.content_margin_right = 3
	pth.set_stylebox("grabber", "VScrollBar", grab)
	pth.set_stylebox("grabber_highlight", "VScrollBar", grab_h)
	pth.set_stylebox("grabber_pressed", "VScrollBar", grab_h)
	pth.set_stylebox("scroll", "VScrollBar", track)
	pth.set_color("font_color", "Label", INK)
	pth.set_constant("outline_size", "Label", 0)
	for r in [inv_panel, med_panel, map_panel, city_panel, sect_panel, epitaph_panel]:
		r.theme = pth
	for r in _page_roots:
		_inkify(r)
	get_tree().node_added.connect(_on_node_added)

	GameState.inventory_changed.connect(_mark_ui_dirty.bind(true, false))
	GameState.stats_changed.connect(_mark_ui_dirty.bind(false, true))
	GameState.skills_changed.connect(refresh_comprehension_panel)
	GameState.toast_requested.connect(show_toast)
	GameState.permadeath_triggered.connect(_show_epitaph)

	refresh_all_slots()
	refresh_stats()


# 背包 / 属性变化合并到本帧末尾统一刷新一次：
# 回春持续回血时每个物理帧都会发 stats_changed，一次范围技能也会连发好几次 inventory_changed，
# 逐次直接刷新会在同一帧里重复重建格子、重排文字
var _inv_dirty := false
var _stats_dirty := false


func _mark_ui_dirty(inv: bool, stats: bool) -> void:
	var was_pending := _inv_dirty or _stats_dirty
	_inv_dirty = _inv_dirty or inv
	_stats_dirty = _stats_dirty or stats
	if not was_pending:
		_flush_ui_dirty.call_deferred()


func _flush_ui_dirty() -> void:
	var inv := _inv_dirty
	var stats := _stats_dirty
	_inv_dirty = false
	_stats_dirty = false
	if inv:
		refresh_all_slots()
	if stats:
		refresh_stats()
	if inv or stats:
		m2.refresh_city()
		sect.refresh()


func is_modal_open() -> bool:
	return inv_panel.visible or med_panel.visible or map_panel.visible or city_panel.visible or sect_panel.visible or epitaph_panel.visible


func close_all_modals() -> void:
	if epitaph_panel.visible:
		return # 身死道消不可按 Esc 取消，必须重入轮回！
	if city_panel != null:
		city_panel.visible = false
	if sect_panel != null:
		sect_panel.visible = false
	inv_panel.visible = false
	med_panel.visible = false
	map_panel.visible = false
	modal_backdrop.visible = false
	tooltip_panel.visible = false
	active_loot_dict = {}


func toggle_inventory() -> void:
	if epitaph_panel.visible:
		return
	if inv_panel.visible:
		close_all_modals()
	else:
		open_inventory_with_container("", {})


func open_inventory_with_container(ext_title: String, loot_dict: Dictionary) -> void:
	if epitaph_panel.visible:
		return
	close_all_modals()
	active_loot_dict = loot_dict
	modal_backdrop.visible = true
	inv_panel.visible = true
	if ext_title.is_empty() or loot_dict.is_empty():
		right_box_panel.visible = false
		inv_char_col.visible = true
	else:
		right_box_panel.visible = true
		inv_char_col.visible = false
		lbl_right_title.text = ext_title
		btn_take_all.visible = (loot_dict.get("mode", "") == "loot")
	refresh_all_slots()
	refresh_stats()


func open_meditate_modal() -> void:
	if epitaph_panel.visible:
		return
	close_all_modals()
	modal_backdrop.visible = true
	med_panel.visible = true
	refresh_stats()
	refresh_comprehension_panel()


func open_map_modal() -> void:
	if epitaph_panel.visible:
		return
	close_all_modals()
	modal_backdrop.visible = true
	map_panel.visible = true
	lbl_map_rumor.text = GameState.current_rumor
	lbl_map_nemesis.text = "【身世血仇】%s —— %s" % [GameState.nemesis_name, GameState.nemesis_clue]
	m2.refresh_map()


func open_sect(tab := "hall") -> void:
	close_all_modals()
	modal_backdrop.visible = true
	sect_panel.visible = true
	sect.set_tab(tab)


func open_city(tab := "market") -> void:
	close_all_modals()
	modal_backdrop.visible = true
	city_panel.visible = true
	m2.set_city_tab(tab)


func _process(_delta: float) -> void:
	var _pp := Time.get_ticks_usec()
	_process_impl(_delta)
	PerfProbe.add("HUD逻辑", _pp)


func _process_impl(_delta: float) -> void:
	_sync_page_chrome()
	_update_combat_extras(_delta)
	if world_ref != null:
		var p_txt := world_ref.nearest_prompt
		prompt_box.visible = (not p_txt.is_empty()) and not is_modal_open()
		if prompt_box.visible:
			lbl_prompt.text = p_txt

		# 实时战斗战术状态胶囊（潜行暗袭 / 极影破招 / 满蓄力）
		var st_txt := ""
		var st_col := C_TEXT
		if is_instance_valid(world_ref.player) and not is_modal_open() and not GameState.is_dead:
			var pl := world_ref.player
			if pl.is_charging():
				var full := pl.charge_ratio() >= 1.0
				st_txt = "✦ 蓄力满盈 · 松开左键释放兵器重击！" if full else "蓄力中…… %d%%" % int(pl.charge_ratio() * 100.0)
				st_col = Color(1.0, 0.88, 0.36) if full else Color(0.88, 0.78, 0.56)
			elif pl.counter_ready_timer > 0.0:
				st_txt = "✦ 极影破招就绪（%.1fs）· 下一剑 1.85 倍必暴破防！" % pl.counter_ready_timer
				st_col = Color(0.48, 0.98, 1.0)
			elif pl.is_stealthed:
				st_txt = "✦ 林间隐匿 · 下一击触发 2.2 倍破隐暗袭！"
				st_col = Color(0.50, 0.96, 0.72)
		state_pill.visible = not st_txt.is_empty()
		if state_pill.visible:
			lbl_state_pill.text = st_txt
			_set_font_color(lbl_state_pill, st_col)

		# 实时刷新护盾条 & 妖王 Boss 顶部大血条 & 动态战斗准星
		if is_instance_valid(world_ref.player):
			var pl := world_ref.player
			var has_sh := pl.shield_hp > 0.5
			shield_bar_wrap.visible = has_sh
			if has_sh:
				bar_shield.max_value = maxf(1.0, pl.shield_max)
				bar_shield.value = pl.shield_hp
				var sh_n := "金刚罩" if pl.shield_kind == "vajra" else ("赤炎罡" if pl.shield_kind == "flame" else "玄冥冰甲")
				lbl_shield.text = "%s %d" % [sh_n, int(ceil(pl.shield_hp))]

		var boss: Node2D = world_ref.get_nearby_boss()
		boss_bar_box.visible = boss != null and not epitaph_panel.visible and not is_modal_open()
		if boss_bar_box.visible and boss != null:
			var enr := bool(boss.get("enraged"))
			lbl_boss_name.text = ("【狂暴妖王】%s · 二连扑击" if enr else "【妖王】%s") % String(boss.get("monster_name"))
			_set_font_color(lbl_boss_name, Color(1.0, 0.62, 1.0) if enr else Color.WHITE)
			bar_boss_hp.max_value = maxf(1.0, float(boss.get("max_hp")))
			bar_boss_hp.value = float(boss.get("hp"))
			bar_boss_poise.max_value = maxf(1.0, float(boss.get("max_poise")))
			bar_boss_poise.value = float(boss.get("poise"))

		if crosshair_ctrl != null:
			crosshair_ctrl.visible = not is_modal_open() and not GameState.is_dead
			if crosshair_ctrl.visible:
				crosshair_ctrl.queue_redraw()

		var in_raid := GameState.current_location == "raid"
		raid_top_box.visible = in_raid and not epitaph_panel.visible
		if in_raid:
			var sec := int(ceil(world_ref.raid_time_left))
			var mm := sec / 60
			var ss := sec % 60
			if sec > 0:
				lbl_raid_timer.text = "煞气合围 %02d:%02d" % [mm, ss]
				_set_font_color(lbl_raid_timer, Color(0.96, 0.55, 0.45) if sec < 45 else C_TEXT)
			else:
				lbl_raid_timer.text = "煞气蚀骨中！速撤！"
				_set_font_color(lbl_raid_timer, Color(1.0, 0.32, 0.30))
			lbl_raid_compass.visible = false


# 每帧刷新的标签只在颜色真的变了时才改：add_theme_color_override 每次都会触发主题变更通知，
# 让 Label 重新排版文字、容器重新布局，放在 _process 里等于每帧白白重排一次
func _set_font_color(c: Control, col: Color) -> void:
	if c.has_theme_color_override("font_color") and c.get_theme_color("font_color") == col:
		return
	c.add_theme_color_override("font_color", col)


func _dir_arrow(v: Vector2) -> String:
	var a := rad_to_deg(v.angle())
	if a >= -22.5 and a < 22.5:
		return "→"
	elif a >= 22.5 and a < 67.5:
		return "↘"
	elif a >= 67.5 and a < 112.5:
		return "↓"
	elif a >= 112.5 and a < 157.5:
		return "↙"
	elif a >= -67.5 and a < -22.5:
		return "↗"
	elif a >= -112.5 and a < -67.5:
		return "↑"
	elif a >= -157.5 and a < -112.5:
		return "↖"
	return "←"


# ================= 构建高清极简暗墨细金线组件 =================

# AI 生图 UI 皮肤：黑漆金边九宫格（assets/ui/*_s.png）
func _tex_style(path: String, tm: Array, cm: Array, modulate := Color.WHITE) -> StyleBox:
	var tex := AssetDB.tex(path)
	if tex == null:
		return _make_flat_style()
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = tm[0]
	sb.texture_margin_top = tm[1]
	sb.texture_margin_right = tm[2]
	sb.texture_margin_bottom = tm[3]
	sb.content_margin_left = cm[0]
	sb.content_margin_top = cm[1]
	sb.content_margin_right = cm[2]
	sb.content_margin_bottom = cm[3]
	sb.modulate_color = modulate
	return sb


# 大面板（pad≥10 且圆角≥3）用金边祥云九宫格面板，小药丸/按钮仍用细线扁平风格
func _make_ink_style(bg := C_INK, border := C_GOLD, pad := 12, radius := 3) -> StyleBox:
	# 轻薄风：半透明渐变 + 细金线；大面板带四角细线角饰，小件（药丸/提示）只留细线
	var st := LightPanelStyle.make(pad + 4, pad - 1)
	if pad >= 18:
		# 宣纸页面上的“墨色薄绢”大面板
		st.bg_top = Color(0.15, 0.16, 0.17, 0.80)
		st.bg_bottom = Color(0.08, 0.09, 0.10, 0.88)
		st.border = Color(0.86, 0.80, 0.64, 0.65)
		st.inner_line = Color(0.95, 0.92, 0.85, 0.10)
		st.top_accent = Color(0.95, 0.90, 0.78, 0.35)
	if not (pad >= 10 and radius >= 3):
		st.corner_tex = null
		st.inner_line.a = 0.0
		st.cut = 3.0
		st.border = Color(border.r, border.g, border.b, 0.55)
	return st


# 游戏感标题：金色竖向渐变（逐行）+ 深色描边 + 字距 + 柔光投影
const GILD_SHADER := """
shader_type canvas_item;
uniform vec4 c_top : source_color = vec4(1.0, 0.97, 0.84, 1.0);
uniform vec4 c_mid : source_color = vec4(0.98, 0.80, 0.42, 1.0);
uniform vec4 c_bot : source_color = vec4(0.78, 0.50, 0.22, 1.0);
uniform float y0 = 0.0;
uniform float line_h = 20.0;
varying float ly;
void vertex() { ly = VERTEX.y; }
void fragment() {
	float t = clamp(fract((ly - y0) / line_h) * 1.15 - 0.08, 0.0, 1.0);
	vec3 g = t < 0.5 ? mix(c_top.rgb, c_mid.rgb, t * 2.0) : mix(c_mid.rgb, c_bot.rgb, t * 2.0 - 2.0 * 0.5);
	COLOR.rgb *= g;
}
"""
static var _gild_shader: Shader
static var _title_font: FontVariation


func _gild(l: Label, fsize: int, palette := "gold") -> void:
	if _gild_shader == null:
		_gild_shader = Shader.new()
		_gild_shader.code = GILD_SHADER
	if _title_font == null and AssetDB.font_serif != null:
		_title_font = FontVariation.new()
		_title_font.base_font = AssetDB.font_serif
		_title_font.spacing_glyph = 2
	if _title_font != null:
		l.add_theme_font_override("font", _title_font)
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0.10, 0.05, 0.02, 0.95))
	l.add_theme_constant_override("outline_size", maxi(4, fsize / 4))
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", maxi(4, fsize / 4) + 2)
	var m := ShaderMaterial.new()
	m.shader = _gild_shader
	if palette == "blood":
		m.set_shader_parameter("c_top", Color(1.0, 0.86, 0.78))
		m.set_shader_parameter("c_mid", Color(0.96, 0.40, 0.34))
		m.set_shader_parameter("c_bot", Color(0.62, 0.14, 0.14))
	l.material = m
	l.set_meta("keep_style", true)
	var upd := func() -> void:
		var lh := float(l.get_line_height())
		var lines := maxi(1, l.get_visible_line_count())
		var text_h := lh * lines
		var top := 0.0
		if l.vertical_alignment == VERTICAL_ALIGNMENT_CENTER:
			top = (l.size.y - text_h) * 0.5
		elif l.vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM:
			top = l.size.y - text_h
		m.set_shader_parameter("y0", top)
		m.set_shader_parameter("line_h", lh)
	l.resized.connect(upd)
	l.draw.connect(upd)


# 轻薄风按钮/键帽/横条的统一构造
func _light(kind: String) -> LightPanelStyle:
	var st := LightPanelStyle.make(18, 6)
	st.corner_tex = null
	match kind:
		"btn":
			st.bg_top = Color(0.10, 0.20, 0.21, 0.80)
			st.bg_bottom = Color(0.04, 0.09, 0.10, 0.80)
			st.border = Color(0.92, 0.80, 0.52, 0.75)
			st.inner_line.a = 0.0
			st.cut = 6.0
		"btn_hover":
			st.bg_top = Color(0.16, 0.36, 0.36, 0.90)
			st.bg_bottom = Color(0.06, 0.16, 0.17, 0.90)
			st.border = Color(1.0, 0.92, 0.66, 1.0)
			st.glow = Color(0.55, 1.0, 0.92, 1.0)
			st.inner_line = Color(0.70, 1.0, 0.95, 0.25)
			st.cut = 6.0
		"btn_pressed":
			st.bg_top = Color(0.03, 0.07, 0.08, 0.92)
			st.bg_bottom = Color(0.08, 0.16, 0.16, 0.92)
			st.border = Color(0.78, 0.66, 0.42, 0.85)
			st.top_accent.a = 0.0
			st.inner_line.a = 0.0
			st.cut = 6.0
		"btn_disabled":
			st.bg_top = Color(0.10, 0.11, 0.12, 0.55)
			st.bg_bottom = Color(0.06, 0.07, 0.08, 0.55)
			st.border = Color(0.55, 0.53, 0.50, 0.45)
			st.top_accent.a = 0.0
			st.inner_line.a = 0.0
			st.cut = 6.0
		"key":
			st.content_margin_left = 5
			st.content_margin_right = 5
			st.content_margin_top = 0
			st.content_margin_bottom = 1
			st.bg_top = Color(0.16, 0.22, 0.24, 0.92)
			st.bg_bottom = Color(0.06, 0.09, 0.10, 0.92)
			st.border = Color(0.95, 0.84, 0.58, 0.85)
			st.inner_line.a = 0.0
			st.top_accent.a = 0.0
			st.cut = 3.0
		"ribbon":
			st.content_margin_left = 34
			st.content_margin_right = 34
			st.bg_top = Color(0.05, 0.10, 0.12, 0.70)
			st.bg_bottom = Color(0.02, 0.05, 0.07, 0.50)
			st.cut = 14.0
		"tray":
			st.content_margin_left = 10
			st.content_margin_right = 10
			st.content_margin_top = 6
			st.content_margin_bottom = 6
			st.bg_top = Color(0.04, 0.08, 0.10, 0.30)
			st.bg_bottom = Color(0.02, 0.04, 0.05, 0.42)
			st.border = Color(0.92, 0.80, 0.52, 0.32)
			st.inner_line.a = 0.0
			st.cut = 10.0
	return st


func _make_flat_style(bg := C_INK, border := C_GOLD, pad := 12, radius := 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad - 2
	sb.content_margin_bottom = pad - 2
	sb.shadow_color = Color(0, 0, 0, 0.42)
	sb.shadow_size = 8
	return sb


func _style_button(btn: Button, accent := C_JADE) -> void:
	# 墨笔按钮：AI 生图干笔墨痕；悬停透出朱砂；按下压暗；禁用褪为淡墨
	btn.add_theme_stylebox_override("normal", _pg_tex_style("pg_btn", 30, 22, 6))
	btn.add_theme_stylebox_override("hover", _pg_tex_style("pg_btn_hover", 30, 22, 6))
	btn.add_theme_stylebox_override("pressed", _pg_tex_style("pg_btn", 30, 22, 6, Color(0.7, 0.7, 0.7)))
	btn.add_theme_stylebox_override("disabled", _pg_tex_style("pg_btn", 30, 22, 6, Color(1, 1, 1, 0.32)))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", Color(0.97, 0.95, 0.90))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.80))
	btn.add_theme_color_override("font_pressed_color", Color(0.85, 0.82, 0.76))
	btn.add_theme_color_override("font_disabled_color", Color(0.30, 0.28, 0.26))
	btn.add_theme_constant_override("outline_size", 0)
	var bf := FontVariation.new()
	bf.base_font = AssetDB.font_sans
	bf.variation_embolden = 0.5
	bf.spacing_glyph = 1
	btn.add_theme_font_override("font", bf)
	btn.add_theme_font_size_override("font_size", 13)
	btn.custom_minimum_size = Vector2(maxf(btn.custom_minimum_size.x, 96), 34)


func _make_keycap(key: String) -> Control:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ks := StyleBoxTexture.new()
	ks.texture = AssetDB.tex("ui/hb_key.png")
	ks.texture_margin_left = 8
	ks.texture_margin_right = 8
	ks.texture_margin_top = 8
	ks.texture_margin_bottom = 8
	ks.content_margin_left = 6
	ks.content_margin_right = 6
	ks.content_margin_top = 1
	ks.content_margin_bottom = 2
	pc.add_theme_stylebox_override("panel", ks)
	pc.custom_minimum_size = Vector2(20, 19)
	var l := Label.new()
	l.text = key
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if AssetDB.font_bold != null:
		l.add_theme_font_override("font", AssetDB.font_bold)
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", Color(0.98, 0.96, 0.92))
	l.add_theme_constant_override("outline_size", 0)
	pc.add_child(l)
	return pc


# 战斗 HUD 的水墨横带：干笔墨痕（半透明），白字浮于其上
func _ink_band() -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = AssetDB.tex("ui/title_stroke.png")
	st.texture_margin_left = 60
	st.texture_margin_right = 60
	st.texture_margin_top = 12
	st.texture_margin_bottom = 12
	st.content_margin_left = 44
	st.content_margin_right = 48
	st.content_margin_top = 6
	st.content_margin_bottom = 8
	st.modulate_color = Color(1, 1, 1, 0.82)
	return st


func _hb_tray() -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = AssetDB.tex("ui/hb_tray.png")
	st.texture_margin_left = 120
	st.texture_margin_right = 120
	st.texture_margin_top = 20
	st.texture_margin_bottom = 20
	st.content_margin_left = 46
	st.content_margin_right = 46
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	st.modulate_color = Color(1, 1, 1, 0.92)
	return st


func _make_thin_bar(fill_col: Color, framed := true) -> Array:
	# 毛笔笔触血条：淡墨笔痕作底，白色干笔笔触按色染作填充（起笔重、收笔飞白）
	var wrap := Control.new()
	wrap.custom_minimum_size = Vector2(214, 14) if framed else Vector2(206, 9)
	var pb := ProgressBar.new()
	pb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pb.show_percentage = false
	var bg := StyleBoxTexture.new()
	bg.texture = AssetDB.tex("ui/hb_bar_bg.png")
	bg.texture_margin_left = 24
	bg.texture_margin_right = 40
	bg.modulate_color = Color(1, 1, 1, 0.85)
	var fg := StyleBoxTexture.new()
	fg.texture = AssetDB.tex("ui/hb_bar_fill.png")
	fg.texture_margin_left = 24
	fg.texture_margin_right = 40
	fg.modulate_color = fill_col.lightened(0.12)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fg)
	wrap.add_child(pb)

	var lb := Label.new()
	lb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.add_theme_font_size_override("font_size", 10)
	lb.set_meta("keep_style", true)
	lb.add_theme_color_override("font_color", Color(1.0, 0.99, 0.95))
	lb.add_theme_color_override("font_outline_color", Color(0.0, 0.02, 0.03, 0.95))
	lb.add_theme_constant_override("outline_size", 3)
	wrap.add_child(lb)
	return [wrap, pb, lb]


func _build_top_left_status() -> void:
	# 水墨墨迹打底 + 菱形立绘，不再用面板框（轻薄通透）
	var splash := TextureRect.new()
	splash.texture = AssetDB.tex("ui/ink_splash.png")
	splash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	splash.position = Vector2(-26, -14)
	splash.size = Vector2(500, 194)
	splash.modulate = Color(1, 1, 1, 0.80)
	splash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(splash)
	var por := Control.new()
	por.position = Vector2(8, 10)
	por.size = Vector2(112, 112)
	por.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(por)
	var dia := TextureRect.new()
	dia.texture = AssetDB.tex("ui/diamond.png")
	dia.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dia.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	por.add_child(dia)
	var face := TextureRect.new()
	face.texture = AssetDB.tex("ui/portrait.png")
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fm := ShaderMaterial.new()
	var fsh := Shader.new()
	fsh.code = "shader_type canvas_item;\nvoid fragment(){ vec2 d = abs(UV - vec2(0.5)); float r = d.x + d.y; COLOR.a *= 1.0 - smoothstep(0.405, 0.42, r); }"
	fm.shader = fsh
	face.material = fm
	por.add_child(face)
	var card := PanelContainer.new()
	card.position = Vector2(118, 12)
	var cst := StyleBoxEmpty.new()
	cst.content_margin_left = 4
	cst.content_margin_top = 2
	card.add_theme_stylebox_override("panel", cst)
	root_ctrl.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	card.add_child(vb)

	var top_hb := HBoxContainer.new()
	vb.add_child(top_hb)
	lbl_name_realm = Label.new()
	lbl_name_realm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gild(lbl_name_realm, 16)
	top_hb.add_child(lbl_name_realm)
	# 敛息徽记：朱砂「敛」印 + 外人所见境界
	conceal_badge = HBoxContainer.new()
	conceal_badge.add_theme_constant_override("separation", 3)
	conceal_badge.visible = false
	conceal_badge.add_child(_seal("敛", 18.0))
	conceal_badge_lbl = Label.new()
	conceal_badge_lbl.add_theme_font_size_override("font_size", 12)
	conceal_badge_lbl.add_theme_color_override("font_color", Color(0.62, 0.90, 0.82))
	conceal_badge_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.9))
	conceal_badge_lbl.add_theme_constant_override("outline_size", 3)
	conceal_badge.add_child(conceal_badge_lbl)
	top_hb.add_child(conceal_badge)

	lbl_day_place = Label.new()
	lbl_day_place.add_theme_font_size_override("font_size", 12)
	lbl_day_place.add_theme_color_override("font_color", C_SUB)
	top_hb.add_child(lbl_day_place)

	var hp_arr := _make_thin_bar(Color(0.76, 0.24, 0.24))
	vb.add_child(hp_arr[0])
	bar_hp = hp_arr[1]
	lbl_hp = hp_arr[2]

	var sh_arr := _make_thin_bar(Color(0.92, 0.76, 0.30))
	vb.add_child(sh_arr[0])
	shield_bar_wrap = sh_arr[0]
	bar_shield = sh_arr[1]
	lbl_shield = sh_arr[2]
	shield_bar_wrap.visible = false

	var mp_arr := _make_thin_bar(Color(0.24, 0.54, 0.78))
	vb.add_child(mp_arr[0])
	bar_mp = mp_arr[1]
	lbl_mp = mp_arr[2]

	var xp_arr := _make_thin_bar(Color(0.32, 0.66, 0.56))
	vb.add_child(xp_arr[0])
	bar_xp = xp_arr[1]
	lbl_xp = xp_arr[2]

	var bot_hb := HBoxContainer.new()
	bot_hb.add_theme_constant_override("separation", 14)
	vb.add_child(bot_hb)

	lbl_lifefire = Label.new()
	lbl_lifefire.add_theme_font_size_override("font_size", 13)
	bot_hb.add_child(lbl_lifefire)

	lbl_stones = Label.new()
	lbl_stones.add_theme_font_size_override("font_size", 13)
	lbl_stones.add_theme_color_override("font_color", Color(0.88, 0.78, 0.48))
	bot_hb.add_child(lbl_stones)

	lbl_mind_badge = Label.new()
	lbl_mind_badge.add_theme_font_size_override("font_size", 11)
	lbl_mind_badge.add_theme_color_override("font_color", Color(0.56, 0.92, 0.86))
	vb.add_child(lbl_mind_badge)


func _build_raid_top_bar() -> void:
	raid_top_box = PanelContainer.new()
	raid_top_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	raid_top_box.offset_left = -195
	raid_top_box.offset_right = 195
	raid_top_box.offset_top = 14
	raid_top_box.offset_bottom = 50
	raid_top_box.add_theme_stylebox_override("panel", _ink_band())
	root_ctrl.add_child(raid_top_box)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 20)
	raid_top_box.add_child(hb)

	lbl_raid_timer = Label.new()
	lbl_raid_timer.add_theme_font_size_override("font_size", 14)
	hb.add_child(lbl_raid_timer)

	lbl_raid_compass = Label.new()
	lbl_raid_compass.add_theme_font_size_override("font_size", 13)
	lbl_raid_compass.add_theme_color_override("font_color", Color(0.52, 0.90, 0.80))
	hb.add_child(lbl_raid_compass)


const BOSS_CHANNEL := Rect2(76, 40, 408, 16) # boss_bar_s.png 内凹槽位置


func _build_boss_bar() -> void:
	boss_bar_box = PanelContainer.new()
	boss_bar_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_bar_box.offset_left = -280
	boss_bar_box.offset_right = 280
	boss_bar_box.offset_top = 58
	boss_bar_box.offset_bottom = 146
	boss_bar_box.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	boss_bar_box.visible = false
	root_ctrl.add_child(boss_bar_box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	boss_bar_box.add_child(vb)

	lbl_boss_name = Label.new()
	lbl_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gild(lbl_boss_name, 15, "blood")
	vb.add_child(lbl_boss_name)

	# 轻薄 BOSS 条：上方 AI 细线兽纹 + 两条细光泽条
	var frame_wrap := Control.new()
	frame_wrap.custom_minimum_size = Vector2(560, 62)
	vb.add_child(frame_wrap)
	var fr := TextureRect.new()
	fr.texture = AssetDB.tex("ui/crest.png")
	fr.position = Vector2(180, 0)
	fr.size = Vector2(200, 46)
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bhp := _make_thin_bar(Color(0.86, 0.20, 0.26), true)
	bar_boss_hp = bhp[1]
	frame_wrap.add_child(bhp[0])
	bhp[0].position = Vector2(40, 34)
	bhp[0].size = Vector2(480, 12)
	(bhp[2] as Label).visible = false
	var bp := _make_thin_bar(Color(0.96, 0.80, 0.36), false)
	bar_boss_poise = bp[1]
	frame_wrap.add_child(bp[0])
	bp[0].position = Vector2(70, 50)
	bp[0].size = Vector2(420, 5)
	(bp[2] as Label).visible = false
	frame_wrap.add_child(fr)


func _build_crosshair() -> void:
	crosshair_ctrl = Control.new()
	crosshair_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crosshair_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var scr := GDScript.new()
	scr.source_code = """extends Control
var hud_ref
func _draw() -> void:
	var _pp := Time.get_ticks_usec()
	_draw_impl()
	PerfProbe.add("HUD绘制", _pp)


func _draw_impl() -> void:
	if hud_ref == null or hud_ref.world_ref == null or not is_instance_valid(hud_ref.world_ref.player):
		return
	var pl = hud_ref.world_ref.player
	var mp := get_local_mouse_position()
	var col := Color(0.56, 0.96, 0.88, 0.88)
	if pl.counter_ready_timer > 0.0:
		col = Color(0.45, 0.98, 1.0, 0.98)
	elif pl.is_charging() and pl.charge_ratio() >= 1.0:
		col = Color(1.0, 0.88, 0.38, 0.98)
	# 极简新国风细线菱形准星
	var r := 7.0
	draw_line(mp + Vector2(-r - 4, 0), mp + Vector2(-3, 0), col, 1.5)
	draw_line(mp + Vector2(3, 0), mp + Vector2(r + 4, 0), col, 1.5)
	draw_line(mp + Vector2(0, -r - 4), mp + Vector2(0, -3), col, 1.5)
	draw_line(mp + Vector2(0, 3), mp + Vector2(0, r + 4), col, 1.5)
	draw_circle(mp, 1.6, Color(1.0, 0.96, 0.88, 0.95))
	# 蓄力进度弧
	if pl.is_charging():
		var ratio: float = pl.charge_ratio()
		draw_arc(mp, 15.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 24, col, 2.2)
	# 连招三段指示小点
	for i in range(3):
		var c_dot := Color(0.96, 0.82, 0.42, 0.95) if i < pl.combo_step else Color(0.45, 0.48, 0.52, 0.55)
		draw_rect(Rect2(mp.x - 7.0 + i * 6.0, mp.y + 18.0, 3.0, 3.0), c_dot)
"""
	scr.reload()
	crosshair_ctrl.set_script(scr)
	crosshair_ctrl.set("hud_ref", self)
	root_ctrl.add_child(crosshair_ctrl)


func _build_bottom_hotbar() -> void:
	# 兵刃·闪身 | 术法栏（上有心法资源） | 主修绝技 | 法宝 + 丹符栏
	var wrap := Control.new()
	wrap.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	wrap.offset_left = -640
	wrap.offset_right = 640
	wrap.offset_top = -132
	wrap.offset_bottom = 0
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(wrap)
	_hotbar_wrap = wrap
	var cx := 640.0
	var by := 132.0 # wrap 底边

	var tray := TextureRect.new()
	tray.texture = AssetDB.tex("ui/hb_tray.png")
	tray.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tray.position = Vector2(cx - 330, by - 104)
	tray.size = Vector2(920, 104)
	tray.modulate = Color(1, 1, 1, 0.88)
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(tray)
	_hotbar_panel = PanelContainer.new() # 兼容旧引用（不再显示）

	var wd := HudActionBits.new()
	wd.mode = "weapon_dodge"
	wd.world = world_ref
	wd.position = Vector2(cx - 294, by - 78)
	wrap.add_child(wd)
	_action_bits.append(wd)

	var mg := HudActionBits.new()
	mg.mode = "mind"
	mg.world = world_ref
	mg.position = Vector2(cx - 132, by - 100)
	mg.size = Vector2(264, 20)
	wrap.add_child(mg)
	_action_bits.append(mg)

	var skill_hb := HBoxContainer.new()
	skill_hb.add_theme_constant_override("separation", 8)
	skill_hb.position = Vector2(cx - 132, by - 76)
	wrap.add_child(skill_hb)

	var mind_art := HudActionBits.new()
	mind_art.mode = "mind_art"
	mind_art.world = world_ref
	mind_art.position = Vector2(cx + 140, by - 84)
	wrap.add_child(mind_art)
	_action_bits.append(mind_art)

	var art := HudActionBits.new()
	art.mode = "artifact"
	art.world = world_ref
	art.position = Vector2(cx + 220, by - 84)
	wrap.add_child(art)
	_action_bits.append(art)

	var item_hb := HBoxContainer.new()
	item_hb.add_theme_constant_override("separation", 6)
	item_hb.position = Vector2(cx + 380, by - 66)
	wrap.add_child(item_hb)

	hotbar_slots.clear()
	for i in range(GameState.HOTBAR_SIZE):
		var is_skill := i < GameState.SKILL_SLOTS
		var sl := ItemSlotUI.new()
		sl.setup_slot("hotbar", i, HOTBAR_KEYS[i], 60 if is_skill else 46)
		sl.slot_clicked.connect(_on_slot_clicked)
		sl.slot_hovered.connect(_show_tooltip)
		sl.slot_unhovered.connect(_hide_tooltip)
		(skill_hb if is_skill else item_hb).add_child(sl)
		hotbar_slots.append(sl)

	# 新手键位提示：开局显示一阵后淡去（键位已印在各格上）
	var hint := HBoxContainer.new()
	hint.alignment = BoxContainer.ALIGNMENT_CENTER
	hint.add_theme_constant_override("separation", 3)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.position = Vector2(cx - 300, by - 130)
	hint.size = Vector2(600, 20)
	_hint_bar = hint
	wrap.add_child(hint)
	var keys := [["WASD", "移动"], ["E", "互动"], ["T", "心法绝技"], ["Tab", "乾坤袋"], ["K", "经脉"]]
	for i in range(keys.size()):
		hint.add_child(_make_keycap(String(keys[i][0])))
		var d := Label.new()
		d.text = String(keys[i][1]) + ("   " if i < keys.size() - 1 else "")
		d.add_theme_font_size_override("font_size", 11)
		d.add_theme_color_override("font_color", Color(0.86, 0.82, 0.72, 0.95))
		d.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.06, 0.92))
		d.add_theme_constant_override("outline_size", 3)
		hint.add_child(d)


# 战斗 HUD 外围：状态图标 / 连斩 / 小舆图 + 神识 / 目标与收获 / 交手目标卡
func _build_combat_extras() -> void:
	_combat_layer = Control.new()
	_combat_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_combat_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(_combat_layer)
	root_ctrl.move_child(_combat_layer, modal_backdrop.get_index())

	status_row = HudStatusRow.new()
	status_row.world = world_ref
	status_row.position = Vector2(122, 180)
	status_row.size = Vector2(360, 36)
	_combat_layer.add_child(status_row)

	lbl_combo = Label.new()
	lbl_combo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	lbl_combo.offset_left = -580
	lbl_combo.offset_right = -180
	lbl_combo.offset_top = 236
	lbl_combo.offset_bottom = 316
	lbl_combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if AssetDB.font_wild != null:
		lbl_combo.add_theme_font_override("font", AssetDB.font_wild)
	lbl_combo.add_theme_font_size_override("font_size", 56)
	lbl_combo.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88))
	lbl_combo.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.03, 0.9))
	lbl_combo.add_theme_constant_override("outline_size", 10)
	lbl_combo.pivot_offset = Vector2(200, 40)
	lbl_combo.visible = false
	lbl_combo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combat_layer.add_child(lbl_combo)

	_right_col = Control.new()
	_right_col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combat_layer.add_child(_right_col)

	minimap = HudMinimap.new()
	minimap.world = world_ref
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.offset_left = -190
	minimap.offset_right = -22
	minimap.offset_top = 98
	minimap.offset_bottom = 266
	_right_col.add_child(minimap)

	lbl_sense = Label.new()
	lbl_sense.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	lbl_sense.offset_left = -420
	lbl_sense.offset_right = -22
	lbl_sense.offset_top = 268
	lbl_sense.offset_bottom = 288
	lbl_sense.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_sense.add_theme_font_size_override("font_size", 12)
	lbl_sense.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_col.add_child(lbl_sense)

	obj_card = PanelContainer.new()
	obj_card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	obj_card.offset_left = -372
	obj_card.offset_right = -22
	obj_card.offset_top = 294
	var ost := StyleBoxTexture.new()
	ost.texture = AssetDB.tex("ui/hud_card.png")
	ost.texture_margin_left = 40
	ost.texture_margin_right = 40
	ost.texture_margin_top = 24
	ost.texture_margin_bottom = 24
	ost.content_margin_left = 16
	ost.content_margin_right = 18
	ost.content_margin_top = 10
	ost.content_margin_bottom = 12
	ost.modulate_color = Color(1, 1, 1, 0.9)
	obj_card.add_theme_stylebox_override("panel", ost)
	obj_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_col.add_child(obj_card)
	var ohb := HBoxContainer.new()
	ohb.add_theme_constant_override("separation", 10)
	obj_card.add_child(ohb)
	obj_img = TextureRect.new()
	obj_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	obj_img.custom_minimum_size = Vector2(96, 64)
	obj_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	obj_img.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var om := ShaderMaterial.new()
	var osh := Shader.new()
	osh.code = "shader_type canvas_item;\nvoid fragment(){ vec4 c = texture(TEXTURE, UV); vec2 q = abs(UV - 0.5) * 2.0; float e = max(q.x * 0.9, q.y); c.a *= 1.0 - smoothstep(0.72, 1.0, e); COLOR = c; }"
	om.shader = osh
	obj_img.material = om
	ohb.add_child(obj_img)
	var ovb := VBoxContainer.new()
	ovb.add_theme_constant_override("separation", 1)
	ovb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ohb.add_child(ovb)
	lbl_obj_title = Label.new()
	if AssetDB.font_brush != null:
		lbl_obj_title.add_theme_font_override("font", AssetDB.font_brush)
	lbl_obj_title.add_theme_font_size_override("font_size", 17)
	lbl_obj_title.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	ovb.add_child(lbl_obj_title)
	lbl_obj_1 = Label.new()
	lbl_obj_1.add_theme_font_size_override("font_size", 12)
	lbl_obj_1.add_theme_color_override("font_color", Color(0.90, 0.88, 0.82))
	ovb.add_child(lbl_obj_1)
	lbl_obj_2 = Label.new()
	lbl_obj_2.add_theme_font_size_override("font_size", 12)
	lbl_obj_2.add_theme_color_override("font_color", Color(0.62, 0.90, 0.82))
	ovb.add_child(lbl_obj_2)
	lbl_obj_loot = Label.new()
	lbl_obj_loot.add_theme_font_size_override("font_size", 12)
	lbl_obj_loot.add_theme_color_override("font_color", Color(0.96, 0.80, 0.46))
	ovb.add_child(lbl_obj_loot)

	target_card = HudTargetCard.new()
	# 交手情报卡停靠右栏（与目标卡片同一位置，交手时顶替之）：始终只显示一张 —— 当前交手的那一位
	target_card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	target_card.offset_left = -394
	target_card.offset_right = -22
	target_card.offset_top = 294
	target_card.offset_bottom = 412
	_combat_layer.add_child(target_card)


func _update_combat_extras(delta: float) -> void:
	if _combat_layer == null or world_ref == null:
		return
	if status_row.world == null:
		status_row.world = world_ref
		minimap.world = world_ref
		for ab in _action_bits:
			ab.world = world_ref
	_combat_layer.visible = not modal_backdrop.visible and not GameState.is_dead
	if not _combat_layer.visible:
		return
	var in_raid := GameState.current_location == "raid"
	_play_t += delta
	# 新手键位提示 40 秒后淡去
	if _hint_bar != null:
		_hint_bar.modulate.a = clampf((45.0 - _play_t) / 5.0, 0.0, 1.0)
		_hint_bar.visible = _hint_bar.modulate.a > 0.01
	# 交战时外围信息退成半透明，让出画面
	var fight := GameState.in_combat(3.5)
	_right_col.modulate.a = move_toward(_right_col.modulate.a, 0.42 if fight else 1.0, delta * 2.5)
	minimap.visible = in_raid
	lbl_sense.visible = in_raid
	obj_card.offset_top = 294 if in_raid else 100
	if in_raid:
		lbl_sense.text = minimap.sense_text
		_set_font_color(lbl_sense, minimap.sense_col)
	# 情报卡顶替目标卡片的位置
	target_card.offset_top = 294 if in_raid else 100
	target_card.offset_bottom = target_card.offset_top + 118
	obj_card.modulate.a = move_toward(obj_card.modulate.a, 0.0 if target_card.visible and target_card.modulate.a > 0.2 else 1.0, delta * 5.0)
	# 连斩
	var cc := GameState.combo_count
	var since := GameState.now_s() - GameState.combo_last_t
	if cc >= 3 and since < 2.6:
		if not lbl_combo.visible or cc != _combo_shown:
			lbl_combo.scale = Vector2(1.35, 1.35)
			_combo_shown = cc
		lbl_combo.visible = true
		lbl_combo.text = "连斩 ×%d" % cc
		lbl_combo.scale = lbl_combo.scale.lerp(Vector2.ONE, minf(1.0, delta * 12.0))
		lbl_combo.modulate.a = clampf((2.6 - since) / 0.6, 0.0, 1.0)
		var heat := clampf((cc - 3) / 17.0, 0.0, 1.0)
		_set_font_color(lbl_combo, Color(0.98, 0.95, 0.88).lerp(Color(1.0, 0.36, 0.24), heat))
	else:
		lbl_combo.visible = false
	# 目标与收获
	if in_raid:
		var gained := GameState.gongfa_looted - GameState.raid_start_slips
		var urgent := world_ref.raid_time_left < 45.0
		var ex := _nearest_extract()
		if gained >= 1 or urgent:
			lbl_obj_title.text = "撤离 · 满载归山" if not urgent else "撤离 · 煞气将合！"
			obj_img.texture = AssetDB.tex("ui/obj_array.png")
			lbl_obj_1.text = "前往%s" % String(ex.get("title", "古传送阵")) if not ex.is_empty() else "寻找古传送阵"
		else:
			lbl_obj_title.text = "搜刮功法玉简"
			obj_img.texture = AssetDB.tex("ui/obj_slip.png")
			lbl_obj_1.text = "夺取玉简 %d / 1 · 杀修士或开铁箱" % gained
		if not ex.is_empty() and is_instance_valid(world_ref.player):
			var v: Vector2 = (ex["pos"] as Vector2) - world_ref.player.global_position
			lbl_obj_2.text = "撤离 %s %s %d 步" % [String(ex.get("title", "")), _dir_arrow(v), int(v.length() / 48.0)]
		var gain_v := GameState.carried_value() - GameState.raid_start_value
		lbl_obj_loot.text = "囊中 %+d 灵石 · 功法 %d（身死尽失）" % [gain_v, gained]
		lbl_obj_loot.visible = true
		lbl_obj_2.visible = true
	elif GameState.current_location == "duel":
		var t: Dictionary = GameState.tourney
		lbl_obj_title.text = "外门大比 · " + String(GameState.TOURNEY_STAGE_NAMES.get(t.get("stage", "done"), ""))
		obj_img.texture = AssetDB.tex("ui/ill_outer_tournament.png")
		var opp := GameState.tourney_opponent()
		lbl_obj_1.text = ("对手：%s · %s" % [t["names"][opp], GameData.realm_name(int(t["realms"][opp]))]) if opp >= 0 else "胜负已分"
		lbl_obj_2.text = "点到为止：气血跌破一成五即判负"
		lbl_obj_loot.visible = false
	elif GameState.current_location == "sect":
		var area := GameState.sect_area
		lbl_obj_title.text = GameState.sect_area_name(area) + " · " + GameState.sect_rank_name()
		obj_img.texture = AssetDB.tex("ui/ill_peak_%s.png" % area) if GameData.SECT_PEAKS.has(area) else AssetDB.tex("ui/ill_peak_lingxiao.png" if area == "main" else "ui/ill_sect.png")
		if not GameState.sect_joined:
			lbl_obj_1.text = "山门内接引执事处叩拜入宗"
		else:
			lbl_obj_1.text = "贡献 %d · 宗门任务 %d / 2" % [GameState.contrib, GameState.active_sect_task_count()]
		if area == "outer":
			lbl_obj_2.text = "广场西任务堂、东藏经阁 · 北上演武场 · 讲经堂前接引台"
		elif area == "main":
			lbl_obj_2.text = "天书广场 · 凌霄殿 · 西总榜阁 · 东掌门殿 · 后为祖师堂"
		else:
			lbl_obj_2.text = "西执事殿、东百宝坊 · 北传承殿 · 两翼灵圃、茶寮、灵泉"
		lbl_obj_loot.visible = false
	elif GameState.current_location == "city":
		lbl_obj_title.text = "青阳城 · 坊市"
		obj_img.texture = AssetDB.tex("ui/ill_city.png")
		var nb := GameState.active_bounty_targets().size()
		lbl_obj_1.text = "万宝楼买卖 · 牙行看房 · 茶楼打听" if nb == 0 else "已接悬赏 %d 张 · 目标潜于黑风林" % nb
		lbl_obj_2.text = "北城门出城返程（%d 日）" % GameState.travel_days(float(GameData.LOCATIONS["qingyang"]["dist"]))
		lbl_obj_loot.visible = false
	else:
		lbl_obj_title.text = "洞府清修"
		obj_img.texture = AssetDB.tex("ui/ill_heifeng.png")
		lbl_obj_1.text = "打坐参悟玉简 · 整理乾坤袋与随身丹符"
		lbl_obj_2.text = "备妥后自洞口出发，前往黑风林"
		lbl_obj_loot.visible = false


func _nearest_extract() -> Dictionary:
	var best := {}
	if world_ref == null or not is_instance_valid(world_ref.player):
		return best
	var bd := 1e12
	for it in world_ref.get_interactables():
		if String(it.get("kind", "")) == "extract_array" and not bool(it.get("removed", false)):
			var d := world_ref.player.global_position.distance_squared_to(it["pos"])
			if d < bd:
				bd = d
				best = it
	return best


func _build_prompt_and_toasts() -> void:
	prompt_box = PanelContainer.new()
	prompt_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_box.offset_left = -210
	prompt_box.offset_right = 210
	prompt_box.offset_top = -172
	prompt_box.offset_bottom = -138
	prompt_box.add_theme_stylebox_override("panel", _ink_band())
	prompt_box.visible = false
	root_ctrl.add_child(prompt_box)

	lbl_prompt = Label.new()
	lbl_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_prompt.add_theme_font_size_override("font_size", 14)
	lbl_prompt.add_theme_color_override("font_color", Color(0.68, 0.96, 0.86))
	prompt_box.add_child(lbl_prompt)

	state_pill = PanelContainer.new()
	state_pill.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	state_pill.offset_left = -215
	state_pill.offset_right = 215
	state_pill.offset_top = -208
	state_pill.offset_bottom = -178
	state_pill.add_theme_stylebox_override("panel", _make_ink_style(C_INK_DEEP, C_GOLD, 6, 2))
	state_pill.visible = false
	root_ctrl.add_child(state_pill)

	lbl_state_pill = Label.new()
	lbl_state_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_state_pill.add_theme_font_size_override("font_size", 13)
	state_pill.add_child(lbl_state_pill)

	toast_vbox = VBoxContainer.new()
	toast_vbox.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toast_vbox.offset_left = -420
	toast_vbox.offset_right = -18
	toast_vbox.offset_top = 420
	toast_vbox.offset_bottom = 600
	toast_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_vbox.add_theme_constant_override("separation", 6)
	root_ctrl.add_child(toast_vbox)


func show_toast(msg: String, col := C_TEXT) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _make_ink_style(C_INK_DEEP, C_GOLD_DIM, 8, 2))
	var lb := Label.new()
	lb.text = msg
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lb.add_theme_font_size_override("font_size", 13)
	lb.add_theme_color_override("font_color", col)
	p.add_child(lb)
	toast_vbox.add_child(p)
	var tw := create_tween()
	tw.tween_interval(3.4)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


# ================= 构建四大高清新国风模态窗 =================

func _build_modals() -> void:
	m2 = HudM2.new(self)
	sect = HudSect.new(self)
	modal_backdrop = ColorRect.new()
	modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_backdrop.color = Color(0, 0, 0, 0)
	modal_backdrop.visible = false
	root_ctrl.add_child(modal_backdrop)
	_build_page_chrome()

	_build_inventory_modal()
	_build_meditate_modal()
	_build_map_modal()
	m2.build_map(map_panel)
	city_panel = m2.build_city(root_ctrl)
	sect_panel = sect.build(root_ctrl)
	_build_epitaph_modal()


# 全屏水墨页面：游戏画面高斯虚化 + 宣纸水墨底 + 左上墨迹大标题 + 右上菱形导航
const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 3.2).rgb;
	COLOR = vec4(c * 0.85, 1.0);
}
"""


func _build_page_chrome() -> void:
	var blur := ColorRect.new()
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bm := ShaderMaterial.new()
	var bs := Shader.new()
	bs.code = BLUR_SHADER
	bm.shader = bs
	blur.material = bm
	modal_backdrop.add_child(blur)

	var paper := TextureRect.new()
	paper.texture = AssetDB.tex("ui/backdrop.png")
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	paper.modulate = Color(1, 1, 1, 0.86)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal_backdrop.add_child(paper)

	var splash := TextureRect.new()
	splash.texture = AssetDB.tex("ui/ink_splash.png")
	splash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	splash.position = Vector2(-40, -26)
	splash.size = Vector2(470, 182)
	splash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal_backdrop.add_child(splash)

	lbl_page_title = Label.new()
	lbl_page_title.position = Vector2(34, 12)
	if AssetDB.font_wild != null:
		lbl_page_title.add_theme_font_override("font", AssetDB.font_wild)
	lbl_page_title.add_theme_font_size_override("font_size", 46)
	lbl_page_title.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94))
	lbl_page_title.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.02, 0.6))
	lbl_page_title.add_theme_constant_override("outline_size", 4)
	modal_backdrop.add_child(lbl_page_title)

	# 战斗主界面右上的菱形导航（点击直达，等同快捷键）；打开任一页面时隐去
	page_nav = HBoxContainer.new()
	page_nav.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	page_nav.offset_left = -330
	page_nav.offset_right = -18
	page_nav.offset_top = 8
	page_nav.alignment = BoxContainer.ALIGNMENT_END
	page_nav.add_theme_constant_override("separation", 6)
	root_ctrl.add_child(page_nav)
	var line := ColorRect.new()
	line.color = Color(0.10, 0.10, 0.10, 0.75)
	line.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	line.offset_left = -330
	line.offset_right = -40
	line.offset_top = 41
	line.offset_bottom = 42
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(line)
	root_ctrl.move_child(line, page_nav.get_index())
	page_nav.set_meta("line", line)
	for it in [["ic_bag", "Tab", "乾坤袋", "bag"], ["ic_skill", "K", "经脉", "skill"], ["ic_map", "M", "舆图", "map"]]:
		page_nav.add_child(_make_nav_diamond(it[0], it[1], it[2], it[3]))


func _make_nav_diamond(icon: String, key: String, tip: String, act: String) -> Control:
	var b := Button.new()
	b.flat = true
	b.custom_minimum_size = Vector2(76, 86)
	b.tooltip_text = "%s [%s]" % [tip, key]
	b.focus_mode = Control.FOCUS_NONE
	for st_name in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st_name, StyleBoxEmpty.new())
	var dia := TextureRect.new()
	dia.texture = AssetDB.tex("ui/diamond.png")
	dia.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dia.position = Vector2(4, 0)
	dia.size = Vector2(68, 68)
	dia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(dia)
	var ic := TextureRect.new()
	ic.texture = AssetDB.tex("ui/%s.png" % icon)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.position = Vector2(14, 8)
	ic.size = Vector2(48, 50)
	ic.pivot_offset = Vector2(24, 25)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	var kl := Label.new()
	kl.text = key
	kl.position = Vector2(0, 58)
	kl.size = Vector2(76, 24)
	kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kl.add_theme_font_size_override("font_size", 15)
	kl.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94))
	kl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.05, 0.95))
	kl.add_theme_constant_override("outline_size", 5)
	b.add_child(kl)
	b.mouse_entered.connect(func():
		dia.modulate = Color(1.25, 1.2, 1.05)
		ic.scale = Vector2(1.08, 1.08))
	b.mouse_exited.connect(func():
		dia.modulate = Color.WHITE
		ic.scale = Vector2.ONE)
	b.set_meta("act", act)
	b.pressed.connect(func(): _nav_to(act))
	return b


func _nav_to(act: String) -> void:
	match act:
		"bag":
			if not inv_panel.visible:
				close_all_modals()
				toggle_inventory()
		"skill":
			if not med_panel.visible:
				close_all_modals()
				open_meditate_modal()
		"map":
			if GameState.current_location == "cave":
				if not map_panel.visible:
					close_all_modals()
					open_map_modal()
			else:
				show_toast("身处险地煞气之中，需至古传送阵或捏碎神行遁符撤离！", Color(0.92, 0.76, 0.45))
		"close":
			close_all_modals()


func _sync_page_chrome() -> void:
	if lbl_page_title == null:
		return
	# 页面打开时快捷栏也换成纸墨（同一张纸上不出现暗色块），关闭后恢复战斗用的轻薄暗色
	var want_paper := modal_backdrop.visible
	if want_paper != _hotbar_paper and _hotbar_panel != null:
		_hotbar_paper = want_paper
		# 页面打开时战斗快捷栏整条隐去，由页面内的纸墨「快捷配装」接管
		_hotbar_wrap.visible = not want_paper
	page_nav.visible = not modal_backdrop.visible
	(page_nav.get_meta("line") as Control).visible = page_nav.visible
	if not modal_backdrop.visible:
		return
	var t := ""
	if epitaph_panel.visible:
		t = "墓志"
	elif inv_panel.visible:
		t = "乾坤袋"
	elif med_panel.visible:
		t = "经脉"
	elif map_panel.visible:
		t = "舆图"
	elif city_panel.visible:
		t = "仙城"
	elif sect_panel.visible:
		t = "凌霄宗"
	if lbl_page_title.text != t:
		lbl_page_title.text = t


# 墨笔横条标题（AI 生图干笔墨痕作底 + 金色渐变毛笔字）
func _stroke_box(l: Label, min_w := 220.0) -> PanelContainer:
	var pc := PanelContainer.new()
	var st := StyleBoxTexture.new()
	st.texture = AssetDB.tex("ui/title_stroke.png")
	st.content_margin_left = 46
	st.content_margin_right = 52
	st.content_margin_top = 4
	st.content_margin_bottom = 6
	pc.add_theme_stylebox_override("panel", st)
	pc.custom_minimum_size = Vector2(min_w, 46)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_child(l)
	return pc


func _hint_label(text: String) -> Label:
	var h := Label.new()
	h.text = text
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 12)
	h.add_theme_color_override("font_color", Color(0.80, 0.80, 0.76))
	return h


# ================= 纸墨组件（AI 生图：纸面板 / 墨线卡片 / 墨笔按钮 / 墨框格子 / 朱砂印 / 墨线分隔） =================
const PG_MARGINS := {
	"pg_panel": [64, 64, 56, 56], "pg_card": [18, 18, 16, 16], "pg_card_on": [46, 22, 20, 20],
	"pg_btn": [44, 44, 10, 10], "pg_btn_hover": [44, 44, 12, 18],
}


func _pg_tex_style(name: String, _tm: int, cm_x: int, cm_y: int, mod := Color.WHITE) -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = AssetDB.tex("ui/%s.png" % name)
	var m: Array = PG_MARGINS.get(name, [_tm, _tm, _tm, _tm])
	st.texture_margin_left = m[0]
	st.texture_margin_right = m[1]
	st.texture_margin_top = m[2]
	st.texture_margin_bottom = m[3]
	st.content_margin_left = cm_x
	st.content_margin_right = cm_x
	st.content_margin_top = cm_y
	st.content_margin_bottom = cm_y
	st.modulate_color = mod
	return st


func _pg_panel() -> StyleBoxTexture:
	return _pg_tex_style("pg_panel", 64, 34, 28)


func _pg_card(active := false, pad := 10) -> StyleBoxTexture:
	var st := _pg_tex_style("pg_card_on" if active else "pg_card", 22, pad + 9, maxi(10, pad + 2))
	st.content_margin_right = pad + 12
	st.content_margin_bottom = maxi(14, pad + 6)
	if active:
		st.content_margin_left = pad + 28
		st.content_margin_top = 18
		st.content_margin_bottom = 26
	return st


# 页面内文字统一成“墨”：浓淡分层、无描边无投影
func _ink_color(c: Color) -> Color:
	if c.v < 0.5 or (c.s > 0.5 and c.v < 0.75):
		return c  # 已是深色（墨/朱砂），保持
	if c.s < 0.28:
		return INK if c.v > 0.72 else INK_SUB
	return Color.from_hsv(c.h, clampf(c.s * 1.1, 0.5, 1.0), 0.42)


func _inkify(n: Node) -> void:
	if n == null or n.has_meta("keep_style"):
		return
	if (n is Label or n is RichTextLabel) and not n.has_meta("inked"):
		n.set_meta("inked", true)
		var c: Color = n.get_theme_color("font_color") if (n as Control).has_theme_color_override("font_color") else C_TEXT
		n.add_theme_color_override("font_color", _ink_color(c))
		n.add_theme_constant_override("outline_size", 0)
		n.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	elif n is ItemSlotUI:
		(n as ItemSlotUI).paper = true
		(n as ItemSlotUI).queue_redraw()
	elif n is PanelContainer and not n.has_meta("inked"):
		n.set_meta("inked", true)
		var sb := (n as PanelContainer).get_theme_stylebox("panel")
		if sb is LightPanelStyle:
			var lp := sb as LightPanelStyle
			(n as PanelContainer).add_theme_stylebox_override("panel", _pg_card(lp.border.s > 0.35, int(lp.content_margin_left) - 4))
	for ch in n.get_children():
		_inkify(ch)


var _page_roots: Array = []


func _on_node_added(n: Node) -> void:
	if not (n is Control):
		return
	for r in _page_roots:
		if is_instance_valid(r) and (r as Node).is_ancestor_of(n):
			_inkify.call_deferred(n)
			return


func _section(title: String, hint := "") -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	var t := Label.new()
	t.text = title
	if AssetDB.font_brush != null:
		t.add_theme_font_override("font", AssetDB.font_brush)
	t.add_theme_font_size_override("font_size", 19)
	t.add_theme_color_override("font_color", INK)
	hb.add_child(t)
	if hint != "":
		var h := Label.new()
		h.text = "  " + hint
		h.size_flags_vertical = Control.SIZE_SHRINK_END
		h.add_theme_font_size_override("font_size", 11)
		h.add_theme_color_override("font_color", INK_SUB)
		hb.add_child(h)
	var d := TextureRect.new()
	d.texture = AssetDB.tex("ui/pg_divider.png")
	d.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	d.custom_minimum_size = Vector2(0, 8)
	d.stretch_mode = TextureRect.STRETCH_SCALE
	d.modulate = Color(1, 1, 1, 0.8)
	vb.add_child(d)
	return vb


# 朱砂印：方印 + 白色毛笔字（运转中 / 圆满 等状态）
func _seal(text: String, sz := 40.0, col := Color.WHITE) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(sz, sz)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tr := TextureRect.new()
	tr.texture = AssetDB.tex("ui/pg_seal.png")
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.modulate = col
	c.add_child(tr)
	var l := Label.new()
	l.text = text
	l.set_meta("keep_style", true)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	if AssetDB.font_brush != null:
		l.add_theme_font_override("font", AssetDB.font_brush)
	l.add_theme_font_size_override("font_size", int(sz * (0.36 if text.length() > 1 else 0.6)))
	l.add_theme_constant_override("line_spacing", -4)
	l.add_theme_color_override("font_color", Color(1.0, 0.96, 0.90))
	l.add_theme_constant_override("outline_size", 0)
	c.add_child(l)
	return c


# 法脉小印：五行色圆印 + 白字（剑/炎/冰/雷/秘/心）
func _school_badge(school: String, glyph := "") -> Control:
	var sc: Dictionary = GameData.SCHOOLS.get(school, GameData.SCHOOLS["rogue"])
	var col: Color = sc["color"]
	return _seal(glyph if glyph != "" else String(sc["short"]), 30.0, Color.from_hsv(col.h, clampf(col.s * 1.2, 0.5, 1.0), 0.62).lightened(0.15))


func _item_icon(icon: String, sz := 40.0) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = AssetDB.icon_tex(icon)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.custom_minimum_size = Vector2(sz, sz)
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return tr


func _build_inventory_modal() -> void:
	# 整页三栏：【人物立绘·佩剑 / 对方储物】 | 【分类乾坤袋】 | 【物品详情】
	inv_panel = PanelContainer.new()
	inv_panel.set_anchors_preset(Control.PRESET_CENTER)
	inv_panel.offset_left = -600
	inv_panel.offset_right = 600
	inv_panel.offset_top = -284
	inv_panel.offset_bottom = 248
	inv_panel.add_theme_stylebox_override("panel", _pg_panel())
	inv_panel.visible = false
	root_ctrl.add_child(inv_panel)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 8)
	inv_panel.add_child(main_vb)

	var hdr := HBoxContainer.new()
	main_vb.add_child(hdr)
	var title := Label.new()
	title.text = "乾坤袋"
	_gild(title, 22)
	hdr.add_child(_stroke_box(title))
	hdr.add_child(_hint_label("  丹药符箓拖入右下「随身丹符」 · 右键使用 / 装备 / 存取 · 术法在「经脉」页配置"))
	var btn_x := Button.new()
	btn_x.text = "关闭 [Esc]"
	_style_button(btn_x, C_GOLD_DIM)
	btn_x.custom_minimum_size = Vector2(110, 32)
	btn_x.pressed.connect(close_all_modals)
	hdr.add_child(btn_x)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 22)
	main_vb.add_child(cols)

	# ---- 左栏 A：人物立绘 + 佩剑格 + 属性
	var char_col := VBoxContainer.new()
	char_col.custom_minimum_size = Vector2(330, 0)
	char_col.add_theme_constant_override("separation", 4)
	cols.add_child(char_col)
	inv_char_col = char_col
	char_col.add_child(_section("修士", "一命一身"))
	var art_box := Control.new()
	art_box.custom_minimum_size = Vector2(330, 300)
	art_box.clip_contents = true
	char_col.add_child(art_box)
	var body := TextureRect.new()
	body.texture = AssetDB.tex("ui/body_art.png")
	body.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	body.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	body.position = Vector2(90, 0)
	body.size = Vector2(240, 300)
	art_box.add_child(body)
	lbl_inv_name = Label.new()
	lbl_inv_name.position = Vector2(6, 6)
	if AssetDB.font_brush != null:
		lbl_inv_name.add_theme_font_override("font", AssetDB.font_brush)
	lbl_inv_name.add_theme_font_size_override("font_size", 26)
	lbl_inv_name.add_theme_color_override("font_color", INK)
	art_box.add_child(lbl_inv_name)
	var eq_lbl := Label.new()
	eq_lbl.text = "佩剑"
	eq_lbl.position = Vector2(12, 84)
	if AssetDB.font_brush != null:
		eq_lbl.add_theme_font_override("font", AssetDB.font_brush)
	eq_lbl.add_theme_font_size_override("font_size", 17)
	eq_lbl.add_theme_color_override("font_color", CINNABAR)
	art_box.add_child(eq_lbl)
	weapon_slot_ui = ItemSlotUI.new()
	weapon_slot_ui.setup_slot("weapon", 0, "", 64)
	weapon_slot_ui.position = Vector2(8, 108)
	weapon_slot_ui.slot_hovered.connect(_show_tooltip)
	weapon_slot_ui.slot_unhovered.connect(_hide_tooltip)
	art_box.add_child(weapon_slot_ui)
	# 法宝格（G 常用）与底牌（V 每趟一次）：洞府内配置，入险地后封存
	var specs := [["法宝", "artifact", 8, "G · 常用"], ["底牌", "trump", 70, "V · 一次"]]
	for sp in specs:
		var tl := Label.new()
		tl.text = String(sp[0])
		tl.position = Vector2(int(sp[2]) + 4, 184)
		if AssetDB.font_brush != null:
			tl.add_theme_font_override("font", AssetDB.font_brush)
		tl.add_theme_font_size_override("font_size", 17)
		tl.add_theme_color_override("font_color", CINNABAR if sp[1] == "trump" else INK)
		art_box.add_child(tl)
		var su := ItemSlotUI.new()
		su.setup_slot(String(sp[1]), 0, "", 56)
		su.position = Vector2(int(sp[2]), 208)
		su.slot_clicked.connect(_on_slot_clicked)
		su.slot_hovered.connect(_show_tooltip)
		su.slot_unhovered.connect(_hide_tooltip)
		art_box.add_child(su)
		var hl := Label.new()
		hl.text = String(sp[3])
		hl.position = Vector2(int(sp[2]), 266)
		hl.add_theme_font_size_override("font_size", 11)
		hl.add_theme_color_override("font_color", INK_SUB)
		art_box.add_child(hl)
		if sp[1] == "artifact":
			artifact_slot_ui = su
		else:
			trump_slot_ui = su
	lbl_stats_detail = Label.new()
	lbl_stats_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_stats_detail.custom_minimum_size = Vector2(330, 0)
	lbl_stats_detail.add_theme_font_size_override("font_size", 12)
	lbl_stats_detail.add_theme_color_override("font_color", INK_SUB)
	lbl_stats_detail.add_theme_constant_override("line_spacing", 3)
	char_col.add_child(lbl_stats_detail)

	# ---- 左栏 B：对方储物袋 / 洞府木箱（打开容器时替换立绘栏）
	right_box_panel = VBoxContainer.new()
	right_box_panel.custom_minimum_size = Vector2(330, 0)
	right_box_panel.add_theme_constant_override("separation", 8)
	right_box_panel.visible = false
	cols.add_child(right_box_panel)
	var r_hdr := HBoxContainer.new()
	right_box_panel.add_child(r_hdr)
	lbl_right_title = Label.new()
	lbl_right_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if AssetDB.font_brush != null:
		lbl_right_title.add_theme_font_override("font", AssetDB.font_brush)
	lbl_right_title.add_theme_font_size_override("font_size", 19)
	lbl_right_title.add_theme_color_override("font_color", CINNABAR)
	lbl_right_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r_hdr.add_child(lbl_right_title)
	btn_take_all = Button.new()
	btn_take_all.text = "一键全收"
	_style_button(btn_take_all, C_JADE)
	btn_take_all.custom_minimum_size = Vector2(104, 32)
	btn_take_all.pressed.connect(_on_take_all_loot)
	r_hdr.add_child(btn_take_all)
	var rdiv := TextureRect.new()
	rdiv.texture = AssetDB.tex("ui/pg_divider.png")
	rdiv.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rdiv.custom_minimum_size = Vector2(0, 8)
	right_box_panel.add_child(rdiv)
	var loot_grid := GridContainer.new()
	loot_grid.columns = 5
	loot_grid.add_theme_constant_override("h_separation", 6)
	loot_grid.add_theme_constant_override("v_separation", 6)
	right_box_panel.add_child(loot_grid)
	loot_slots.clear()
	for i in range(24):
		var sl := ItemSlotUI.new()
		sl.setup_slot("loot", i, "", 60)
		sl.slot_clicked.connect(_on_slot_clicked)
		sl.slot_hovered.connect(_show_tooltip)
		sl.slot_unhovered.connect(_hide_tooltip)
		loot_grid.add_child(sl)
		loot_slots.append(sl)
	var lhint := Label.new()
	lhint.text = "右键单件收取；打开木箱时右键乾坤袋物品即可存入"
	lhint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lhint.add_theme_font_size_override("font_size", 11)
	lhint.add_theme_color_override("font_color", INK_SUB)
	right_box_panel.add_child(lhint)

	# ---- 中栏：分类页签 + 大格乾坤袋
	var mid := VBoxContainer.new()
	mid.custom_minimum_size = Vector2(440, 0)
	mid.add_theme_constant_override("separation", 6)
	cols.add_child(mid)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 2)
	mid.add_child(tabs)
	inv_tabs.clear()
	for cat in INV_CATS:
		var tb := _make_cat_tab(String(cat[1]), String(cat[2]))
		var cid := String(cat[0])
		tb.set_meta("cat", cid)
		tb.pressed.connect(func():
			inv_filter = cid
			_apply_inv_filter())
		tabs.add_child(tb)
		inv_tabs.append(tb)
	var bag_grid := GridContainer.new()
	bag_grid.columns = 5
	bag_grid.add_theme_constant_override("h_separation", 8)
	bag_grid.add_theme_constant_override("v_separation", 8)
	bag_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_child(bag_grid)
	bag_slots.clear()
	for i in range(GameState.BACKPACK_SIZE):
		var sl := ItemSlotUI.new()
		sl.setup_slot("backpack", i, "", 80)
		sl.slot_clicked.connect(_on_slot_clicked)
		sl.slot_hovered.connect(_show_tooltip)
		sl.slot_unhovered.connect(_hide_tooltip)
		bag_grid.add_child(sl)
		bag_slots.append(sl)
	lbl_inv_count = Label.new()
	lbl_inv_count.add_theme_font_size_override("font_size", 12)
	lbl_inv_count.add_theme_color_override("font_color", INK_SUB)
	mid.add_child(lbl_inv_count)

	# ---- 右栏：物品详情（悬停即看，不再弹小浮窗）
	var det := PanelContainer.new()
	det.custom_minimum_size = Vector2(330, 0)
	det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det.add_theme_stylebox_override("panel", _pg_card(true, 12))
	det.set_meta("inked", true)
	cols.add_child(det)
	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 6)
	det.add_child(dvb)
	var dtop := HBoxContainer.new()
	dtop.add_theme_constant_override("separation", 10)
	dvb.add_child(dtop)
	var dslot := PanelContainer.new()
	var dss := StyleBoxTexture.new()
	dss.texture = AssetDB.tex("ui/pg_slot.png")
	dslot.add_theme_stylebox_override("panel", dss)
	dslot.custom_minimum_size = Vector2(92, 92)
	dtop.add_child(dslot)
	detail_icon = _item_icon("", 70.0)
	detail_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dslot.add_child(detail_icon)
	var dnv := VBoxContainer.new()
	dnv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dnv.alignment = BoxContainer.ALIGNMENT_CENTER
	dtop.add_child(dnv)
	lbl_detail_name = Label.new()
	lbl_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if AssetDB.font_brush != null:
		lbl_detail_name.add_theme_font_override("font", AssetDB.font_brush)
	lbl_detail_name.add_theme_font_size_override("font_size", 22)
	lbl_detail_name.add_theme_color_override("font_color", INK)
	dnv.add_child(lbl_detail_name)
	lbl_detail_sub = Label.new()
	lbl_detail_sub.add_theme_font_size_override("font_size", 12)
	lbl_detail_sub.add_theme_color_override("font_color", CINNABAR)
	dnv.add_child(lbl_detail_sub)
	var ddiv := TextureRect.new()
	ddiv.texture = AssetDB.tex("ui/pg_divider.png")
	ddiv.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ddiv.custom_minimum_size = Vector2(0, 8)
	dvb.add_child(ddiv)
	lbl_detail_body = Label.new()
	lbl_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_detail_body.custom_minimum_size = Vector2(290, 0)
	lbl_detail_body.add_theme_font_size_override("font_size", 13)
	lbl_detail_body.add_theme_constant_override("line_spacing", 4)
	lbl_detail_body.add_theme_color_override("font_color", INK)
	dvb.add_child(lbl_detail_body)
	var dfill := Control.new()
	dfill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dvb.add_child(dfill)
	dvb.add_child(_section("随身丹符", "拖入即配 · 战斗中按 5-8 使用"))
	dvb.add_child(_make_page_hotbar(4, 64, GameState.SKILL_SLOTS, GameState.HOTBAR_SIZE))
	_show_detail({})


# 页面内的纸墨快捷栏：与战斗快捷栏共用 GameState.hotbar，可拖拽、右键移出
func _make_page_hotbar(cols: int, sz: int, from_i := 0, to_i := 8) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	for i in range(from_i, to_i):
		var sl := ItemSlotUI.new()
		sl.setup_slot("hotbar", i, HOTBAR_KEYS[i], sz)
		sl.paper = true
		sl.set_meta("hb_i", i)
		sl.slot_clicked.connect(_on_slot_clicked)
		sl.slot_hovered.connect(_show_tooltip)
		sl.slot_unhovered.connect(_hide_tooltip)
		g.add_child(sl)
		page_hotbar_slots.append(sl)
	return g


# 分类页签：菱形墨框 + 白描图标 + 下方毛笔字；选中时朱砂点亮
func _make_cat_tab(text: String, icon: String) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(72, 80)
	for st_name in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st_name, StyleBoxEmpty.new())
	var dia := TextureRect.new()
	dia.texture = AssetDB.tex("ui/diamond.png")
	dia.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dia.position = Vector2(10, 0)
	dia.size = Vector2(52, 52)
	dia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(dia)
	var ic := TextureRect.new()
	ic.texture = AssetDB.tex("ui/%s.png" % icon)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.position = Vector2(19, 8)
	ic.size = Vector2(34, 36)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	var l := Label.new()
	l.text = text
	l.position = Vector2(0, 52)
	l.size = Vector2(72, 24)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if AssetDB.font_brush != null:
		l.add_theme_font_override("font", AssetDB.font_brush)
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", INK_SUB)
	l.set_meta("inked", true)
	b.add_child(l)
	b.mouse_entered.connect(func(): dia.modulate = Color(1.2, 1.15, 1.05))
	b.mouse_exited.connect(func(): dia.modulate = Color.WHITE)
	return b


func _item_cat(it) -> String:
	if it == null:
		return ""
	var k := String(it.get("kind", ""))
	var nm := String(it.get("name", ""))
	if k == "weapon":
		return "weapon"
	if k == "consumable":
		return "talisman" if nm.ends_with("符") else "pill"
	if k == "mind_slip" or k == "skill_slip" or k == "dun_slip" or k == "skill" or k == "secret":
		return "slip"
	if k == "artifact":
		return "weapon"
	return "misc"


func _apply_inv_filter() -> void:
	var used := 0
	var shown := 0
	for i in range(bag_slots.size()):
		var it = GameState.backpack[i]
		if it != null:
			used += 1
		var ok := inv_filter == "all" or _item_cat(it) == inv_filter
		bag_slots[i].visible = ok
		if ok and it != null:
			shown += 1
	for tb in inv_tabs:
		var on := String(tb.get_meta("cat")) == inv_filter
		var l := tb.get_child(2) as Label
		l.add_theme_color_override("font_color", CINNABAR if on else INK_SUB)
		(tb.get_child(0) as TextureRect).self_modulate = Color(1.0, 0.78, 0.62) if on else Color.WHITE
	if lbl_inv_count != null:
		lbl_inv_count.text = "乾坤袋 %d / %d    此类 %d 件    灵石 %d" % [used, GameState.BACKPACK_SIZE, shown, GameState.spirit_stones]


func _show_detail(item: Dictionary) -> void:
	if detail_icon == null:
		return
	if item.is_empty():
		item = GameState.equipped_weapon if not GameState.equipped_weapon.is_empty() else {}
	_detail_item = item
	if item.is_empty():
		detail_icon.texture = null
		lbl_detail_name.text = "物品详情"
		lbl_detail_sub.text = "将鼠标移到物品上查看"
		lbl_detail_body.text = "乾坤袋中的丹药、符箓、玉简与法器都可在此查看来历与效用。\n身死则乾坤袋尽失，贵重之物请存入洞府木箱。"
		return
	detail_icon.texture = AssetDB.icon_tex(String(item.get("icon", "")))
	lbl_detail_name.text = String(item.get("name", ""))
	var r_idx := clampi(int(item.get("rarity", 0)), 0, 4)
	var rc: Color = GameData.RARITY_COLORS[r_idx]
	lbl_detail_name.add_theme_color_override("font_color", Color.from_hsv(rc.h, clampf(rc.s * 1.1, 0.0, 1.0), minf(rc.v, 0.45)) if rc.s > 0.2 else INK)
	var cat_n: String = {"weapon": "法器", "pill": "丹药", "talisman": "符箓", "slip": "玉简", "misc": "杂物"}.get(_item_cat(item), "")
	lbl_detail_sub.text = "%s · %s" % [GameData.RARITY_NAMES[r_idx], cat_n]
	var body := GameData.format_tooltip(item)
	var nl := body.find("\n")
	lbl_detail_body.text = body.substr(nl + 1) if nl >= 0 else body


func _build_meditate_modal() -> void:
	# 四页签整页：经脉（周天与破境）/ 心法（四脉图鉴）/ 术法（按法脉分类）/ 参悟（待悟玉简）
	med_panel = PanelContainer.new()
	med_panel.set_anchors_preset(Control.PRESET_CENTER)
	med_panel.offset_left = -600
	med_panel.offset_right = 600
	med_panel.offset_top = -284
	med_panel.offset_bottom = 248
	med_panel.add_theme_stylebox_override("panel", _pg_panel())
	med_panel.visible = false
	root_ctrl.add_child(med_panel)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 6)
	med_panel.add_child(main_vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	main_vb.add_child(hdr)
	var t := Label.new()
	t.text = "经脉 · 心法"
	_gild(t, 22)
	var tb_box := _stroke_box(t)
	tb_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(tb_box)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(16, 0)
	hdr.add_child(sp)
	med_tabs.clear()
	for it in [["meridian", "经脉", "ic_skill"], ["xinfa", "心法", "ic_book"], ["shufa", "术法", "ic_handseal"], ["dunfa", "遁法", "ic_dun"], ["canwu", "参悟", "ic_slip"], ["lianxi", "敛息", "ic_lianxi"]]:
		var tbn := _make_cat_tab(String(it[1]), String(it[2]))
		var tid := String(it[0])
		tbn.set_meta("cat", tid)
		tbn.pressed.connect(func(): _set_med_tab(tid))
		hdr.add_child(tbn)
		med_tabs.append(tbn)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(fill)
	var btn_c := Button.new()
	btn_c.text = "起身离开 [Esc]"
	_style_button(btn_c, C_GOLD_DIM)
	btn_c.custom_minimum_size = Vector2(130, 32)
	btn_c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn_c.pressed.connect(close_all_modals)
	hdr.add_child(btn_c)

	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.custom_minimum_size = Vector2(1120, 400)
	main_vb.add_child(body)

	# ---------- 页 1：经脉 ----------
	var pg1 := HBoxContainer.new()
	pg1.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pg1.add_theme_constant_override("separation", 34)
	body.add_child(pg1)
	med_pages["meridian"] = pg1
	var mv_wrap := Control.new()
	mv_wrap.custom_minimum_size = Vector2(410, 400)
	pg1.add_child(mv_wrap)
	meridian_view = MeridianView.new()
	meridian_view.position = Vector2(10, 0)
	meridian_view.size = Vector2(396, 396)
	mv_wrap.add_child(meridian_view)
	var r1 := VBoxContainer.new()
	r1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r1.add_theme_constant_override("separation", 8)
	pg1.add_child(r1)
	lbl_realm_big = Label.new()
	if AssetDB.font_wild != null:
		lbl_realm_big.add_theme_font_override("font", AssetDB.font_wild)
	lbl_realm_big.add_theme_font_size_override("font_size", 44)
	lbl_realm_big.add_theme_color_override("font_color", INK)
	r1.add_child(lbl_realm_big)
	lbl_meridian = Label.new()
	lbl_meridian.add_theme_font_size_override("font_size", 13)
	lbl_meridian.add_theme_color_override("font_color", CINNABAR)
	r1.add_child(lbl_meridian)
	var xb := _make_thin_bar(Color(0.30, 0.55, 0.50), true)
	med_xp_bar = xb[1]
	med_xp_lbl = xb[2]
	(xb[0] as Control).custom_minimum_size = Vector2(420, 18)
	(xb[0] as Control).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	r1.add_child(xb[0])
	lbl_med_info = Label.new()
	lbl_med_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_med_info.custom_minimum_size = Vector2(560, 0)
	lbl_med_info.add_theme_font_size_override("font_size", 13)
	lbl_med_info.add_theme_constant_override("line_spacing", 4)
	lbl_med_info.add_theme_color_override("font_color", INK_SUB)
	r1.add_child(lbl_med_info)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 14)
	r1.add_child(brow)
	var btn_med := Button.new()
	btn_med.text = "闭关吐纳一日"
	btn_med.tooltip_text = "回满气血灵力 · 修为 +35 · 命火 -1"
	_style_button(btn_med, C_JADE)
	btn_med.custom_minimum_size = Vector2(190, 38)
	btn_med.pressed.connect(func(): request_meditate_day.emit())
	brow.add_child(btn_med)
	btn_breakthrough = Button.new()
	btn_breakthrough.text = "冲击下一层境界"
	btn_breakthrough.tooltip_text = "修为圆满方可破境：洗髓续命"
	_style_button(btn_breakthrough, C_GOLD)
	btn_breakthrough.custom_minimum_size = Vector2(200, 38)
	btn_breakthrough.pressed.connect(func(): request_breakthrough.emit())
	brow.add_child(btn_breakthrough)
	var bhint := Label.new()
	bhint.text = "吐纳：回满 · 修为+35 · 命火-1"
	bhint.add_theme_font_size_override("font_size", 11)
	bhint.add_theme_color_override("font_color", INK_SUB)
	r1.add_child(bhint)
	r1.add_child(_section("运转心法", "心法三重，逐重改写战斗之道"))
	med_active_box = VBoxContainer.new()
	med_active_box.add_theme_constant_override("separation", 4)
	r1.add_child(med_active_box)

	# ---------- 页 2：心法图鉴（四脉全列，未得者褪色） ----------
	var pg2 := HBoxContainer.new()
	pg2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pg2.add_theme_constant_override("separation", 14)
	body.add_child(pg2)
	med_pages["xinfa"] = pg2
	mind_list_vbox = VBoxContainer.new() # 兼容旧引用
	xf_row = pg2

	# ---------- 页 3：术法（按法脉筛选） ----------
	var pg3 := VBoxContainer.new()
	pg3.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pg3.add_theme_constant_override("separation", 6)
	body.add_child(pg3)
	med_pages["shufa"] = pg3
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	pg3.add_child(chips)
	sk_chips.clear()
	for sc_id in ["all", "taibai", "chiyan", "xuanming", "zixiao", "rogue"]:
		var cb := Button.new()
		cb.text = "全部" if sc_id == "all" else String(GameData.SCHOOLS[sc_id]["name"])
		_style_button(cb)
		cb.custom_minimum_size = Vector2(104, 30)
		cb.set_meta("sc", sc_id)
		var cap := String(sc_id)
		cb.pressed.connect(func():
			sk_filter = cap
			refresh_comprehension_panel())
		chips.add_child(cb)
		sk_chips.append(cb)
	var cfill := Control.new()
	cfill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips.add_child(cfill)
	var qlb := _ink_label("术法栏", 17, INK, true)
	qlb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chips.add_child(qlb)
	chips.add_child(_make_page_hotbar(4, 48, 0, GameState.SKILL_SLOTS))
	var sk_scroll := ScrollContainer.new()
	sk_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sk_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pg3.add_child(sk_scroll)
	sk_grid = GridContainer.new()
	sk_grid.columns = 2
	sk_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sk_grid.add_theme_constant_override("h_separation", 12)
	sk_grid.add_theme_constant_override("v_separation", 8)
	sk_scroll.add_child(sk_grid)
	skill_list_vbox = VBoxContainer.new() # 兼容旧引用

	# ---------- 页 4：参悟玉简 ----------
	var pg4 := VBoxContainer.new()
	pg4.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pg4.add_theme_constant_override("separation", 6)
	body.add_child(pg4)
	med_pages["canwu"] = pg4
	pg4.add_child(_section("待悟玉简", "险地夺得的玉简需带回洞府参悟 · 同名残卷可升重 · 身死则尽失"))
	var sl_scroll := ScrollContainer.new()
	sl_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sl_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pg4.add_child(sl_scroll)
	slip_grid = GridContainer.new()
	slip_grid.columns = 2
	slip_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slip_grid.add_theme_constant_override("h_separation", 12)
	slip_grid.add_theme_constant_override("v_separation", 8)
	sl_scroll.add_child(slip_grid)
	slip_list_vbox = VBoxContainer.new() # 兼容旧引用

	med_pages["dunfa"] = m2.build_dun_page(body)

	# ---------- 页 5：敛息藏境 ----------
	var pg5 := HBoxContainer.new()
	pg5.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pg5.add_theme_constant_override("separation", 26)
	body.add_child(pg5)
	med_pages["lianxi"] = pg5
	var lv := LianxiView.new()
	lv.custom_minimum_size = Vector2(280, 400)
	pg5.add_child(lv)
	var mid := VBoxContainer.new()
	mid.custom_minimum_size = Vector2(300, 0)
	mid.add_theme_constant_override("separation", 4)
	pg5.add_child(mid)
	mid.add_child(_section("境界刻度", "点选外人神识所见"))
	lianxi_rows = VBoxContainer.new()
	lianxi_rows.add_theme_constant_override("separation", 1)
	mid.add_child(lianxi_rows)
	var rt := VBoxContainer.new()
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.add_theme_constant_override("separation", 10)
	pg5.add_child(rt)
	rt.add_child(_section("敛息诀", "藏锋于鞘 · 示敌以弱"))
	lbl_lx_state = Label.new()
	if AssetDB.font_brush != null:
		lbl_lx_state.add_theme_font_override("font", AssetDB.font_brush)
	lbl_lx_state.add_theme_font_size_override("font_size", 24)
	lbl_lx_state.add_theme_color_override("font_color", INK)
	rt.add_child(lbl_lx_state)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _pg_card(false, 14))
	rt.add_child(card)
	lbl_lx_desc = Label.new()
	lbl_lx_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_lx_desc.custom_minimum_size = Vector2(420, 0)
	lbl_lx_desc.add_theme_font_size_override("font_size", 13)
	lbl_lx_desc.add_theme_color_override("font_color", INK_SUB)
	lbl_lx_desc.add_theme_constant_override("line_spacing", 6)
	card.add_child(lbl_lx_desc)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 14)
	rt.add_child(bh)
	btn_lx = Button.new()
	btn_lx.custom_minimum_size = Vector2(170, 42)
	_style_button(btn_lx, CINNABAR)
	btn_lx.add_theme_font_size_override("font_size", 17)
	btn_lx.pressed.connect(func():
		GameState.toggle_conceal()
		_refresh_lianxi())
	bh.add_child(btn_lx)
	bh.add_child(_hint_label("[L] 险地中快捷敛息 / 散息\n交战中敛不住气息，散息随时可行"))
	_set_med_tab("meridian")


func _refresh_lianxi() -> void:
	if lianxi_rows == null:
		return
	for ch in lianxi_rows.get_children():
		ch.queue_free()
	var me := GameState.realm_idx
	var mc := GameState.max_conceal()
	var shown := GameState.shown_realm()
	var hiding := GameState.concealing()
	for idx in range(GameData.REALMS.size() - 1, -2, -1):
		var row := Button.new()
		row.custom_minimum_size = Vector2(300, 28)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.focus_mode = Control.FOCUS_NONE
		var nm := GameState.realm_text(idx)
		var sel := hiding and idx == shown
		var can := idx < me and idx >= me - mc
		var st_empty := StyleBoxEmpty.new()
		st_empty.content_margin_left = 16
		var st_sel := StyleBoxFlat.new()
		st_sel.bg_color = Color(0.68, 0.15, 0.11, 0.13)
		st_sel.border_color = CINNABAR
		st_sel.border_width_left = 4
		st_sel.content_margin_left = 16
		var st_hov := StyleBoxFlat.new()
		st_hov.bg_color = Color(0.12, 0.11, 0.10, 0.07)
		st_hov.border_color = Color(0.12, 0.11, 0.10, 0.5)
		st_hov.border_width_left = 2
		st_hov.content_margin_left = 16
		row.add_theme_stylebox_override("normal", st_sel if sel else st_empty)
		row.add_theme_stylebox_override("hover", st_sel if sel else (st_hov if (can or idx == me) else st_empty))
		row.add_theme_stylebox_override("pressed", st_sel)
		row.add_theme_stylebox_override("disabled", st_empty)
		row.add_theme_stylebox_override("focus", st_empty)
		if AssetDB.font_brush != null:
			row.add_theme_font_override("font", AssetDB.font_brush)
		row.add_theme_font_size_override("font_size", 16)
		var tag := ""
		if idx > me:
			tag = "    未至" if idx == me + 1 else ""
			row.disabled = true
		elif idx == me:
			tag = "    真境" + ("" if hiding else " · 外放")
		elif not can:
			tag = "    神识不足"
			row.disabled = true
		row.text = nm + tag
		row.set_meta("keep_style", true)
		var fc := INK
		if idx > me or (idx < me and not can):
			fc = Color(0.64, 0.60, 0.54, 0.75)
		elif idx == me:
			fc = Color(0.58, 0.44, 0.16)
		elif sel:
			fc = CINNABAR
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
			row.add_theme_color_override(k, fc)
		if idx == me:
			var s1 := _seal("真", 24.0, Color(1.0, 0.86, 0.55))
			s1.position = Vector2(266, 2)
			row.add_child(s1)
		elif sel:
			var s2 := _seal("示", 24.0)
			s2.position = Vector2(266, 2)
			row.add_child(s2)
		var ci := idx
		row.pressed.connect(func():
			if ci == GameState.realm_idx:
				if GameState.concealing():
					GameState.toggle_conceal()
			else:
				GameState.set_conceal(true, GameState.realm_idx - ci)
			_refresh_lianxi())
		lianxi_rows.add_child(row)
	if hiding:
		lbl_lx_state.text = "敛息中 · 外人见你：%s" % GameState.realm_text(shown)
		lbl_lx_state.add_theme_color_override("font_color", Color(0.20, 0.42, 0.40))
		btn_lx.text = "散去敛息"
	elif GameState.conceal_on:
		lbl_lx_state.text = "藏锋已露 · 脱战后可重新敛息"
		lbl_lx_state.add_theme_color_override("font_color", CINNABAR)
		btn_lx.text = "重新敛息"
	else:
		lbl_lx_state.text = "气息外放 · 真境示人"
		lbl_lx_state.add_theme_color_override("font_color", INK)
		btn_lx.text = "敛息藏境"
	lbl_lx_desc.text = "\n".join([
		"识破：同阶与低你的修士信以为真；神识高你两层以上、或高你一个大境界者，一眼看穿。",
		"诱敌：看着越弱，贪心的修士越想劫你；不敛息时真境高出对方三层，弱者绕道而行。",
		"藏锋：首次出手打中被瞒过的修士，伤害 ×1.5、破防 ×2，随即真境暴露，周遭被骗者愣神。",
		"代价：敛息期间灵力回复 -25%，神识范围 -30%。",
		"深浅：眼下最多可压低 %d 层（每三层境界多藏一层），最低可伪作凡人。" % mc,
	])


func _set_med_tab(tid: String) -> void:
	med_tab = tid
	if tid == "lianxi":
		_refresh_lianxi()
	for k in med_pages:
		(med_pages[k] as Control).visible = (k == tid)
	for tb in med_tabs:
		var on := String(tb.get_meta("cat")) == tid
		(tb.get_child(2) as Label).add_theme_color_override("font_color", CINNABAR if on else INK_SUB)
		(tb.get_child(0) as TextureRect).self_modulate = Color(1.0, 0.78, 0.62) if on else Color.WHITE


func _build_map_modal() -> void:
	map_panel = PanelContainer.new()
	map_panel.set_anchors_preset(Control.PRESET_CENTER)
	map_panel.offset_left = -360
	map_panel.offset_right = 360
	map_panel.offset_top = -268
	map_panel.offset_bottom = 262
	map_panel.add_theme_stylebox_override("panel", _pg_panel())
	map_panel.visible = false
	root_ctrl.add_child(map_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	map_panel.add_child(vb)

	var t := Label.new()
	t.text = "东洲险地"
	_gild(t, 22)
	var mhdr := HBoxContainer.new()
	mhdr.add_child(_stroke_box(t))
	mhdr.add_child(_hint_label("  择地搜打撤 · 身死则一切归零"))
	vb.add_child(mhdr)

	lbl_map_rumor = Label.new()
	lbl_map_rumor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_map_rumor.add_theme_font_size_override("font_size", 14)
	lbl_map_rumor.add_theme_color_override("font_color", Color(0.62, 0.92, 0.82))
	vb.add_child(lbl_map_rumor)

	lbl_map_nemesis = Label.new()
	lbl_map_nemesis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_map_nemesis.add_theme_font_size_override("font_size", 13)
	lbl_map_nemesis.add_theme_color_override("font_color", Color(0.95, 0.62, 0.56))
	vb.add_child(lbl_map_nemesis)

	var node_card := PanelContainer.new()
	node_card.add_theme_stylebox_override("panel", _make_ink_style(Color(0.09, 0.11, 0.14, 0.95), C_JADE, 14, 3))
	vb.add_child(node_card)

	var nvb := VBoxContainer.new()
	nvb.add_theme_constant_override("separation", 6)
	node_card.add_child(nvb)

	# 险地配图（AI 水墨插画）+ 左下角地名题字
	var art_wrap := Control.new()
	art_wrap.custom_minimum_size = Vector2(0, 210)
	art_wrap.clip_contents = true
	nvb.add_child(art_wrap)
	var art := TextureRect.new()
	art.texture = AssetDB.tex("ui/ill_heifeng.png")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art_wrap.add_child(art)
	var shade := TextureRect.new()
	var sg := Gradient.new()
	sg.set_color(0, Color(0, 0, 0, 0))
	sg.set_color(1, Color(0.05, 0.05, 0.06, 0.85))
	var sgt := GradientTexture2D.new()
	sgt.gradient = sg
	sgt.fill_from = Vector2(0, 0.45)
	sgt.fill_to = Vector2(0, 1)
	shade.texture = sgt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art_wrap.add_child(shade)
	var place := Label.new()
	place.text = "黑风林"
	place.set_meta("keep_style", true)
	place.position = Vector2(16, 140)
	if AssetDB.font_wild != null:
		place.add_theme_font_override("font", AssetDB.font_wild)
	place.add_theme_font_size_override("font_size", 44)
	place.add_theme_color_override("font_color", Color(0.98, 0.96, 0.92))
	place.add_theme_constant_override("outline_size", 6)
	art_wrap.add_child(place)

	var nt := Label.new()
	nt.text = "凶险：炼气一至六层   ·   产出：功法玉简 / 血灵芝 / 妖丹 / 染血密信"
	nt.add_theme_font_size_override("font_size", 14)
	nt.add_theme_color_override("font_color", Color(0.95, 0.88, 0.68))
	nvb.add_child(nt)

	var nd := Label.new()
	nd.text = "古松蔽日、溪谷纵横，中央石坛有啸月狼王盘踞，亦常有各派散修与血煞魔修入内火拼夺宝。\n※ 铁律：身死则一切归零！务必在煞气合围前自【古传送阵】撤离，或捏碎【千里神行遁符】逃生。"
	nd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nd.add_theme_font_size_override("font_size", 12)
	nd.add_theme_color_override("font_color", C_SUB)
	nvb.add_child(nd)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.add_theme_constant_override("separation", 12)
	vb.add_child(hb)

	var btn_cancel := Button.new()
	btn_cancel.text = "暂不出山"
	_style_button(btn_cancel, C_GOLD_DIM)
	btn_cancel.pressed.connect(close_all_modals)
	hb.add_child(btn_cancel)

	var btn_go := Button.new()
	btn_go.text = "踏入黑风林（搜·打·撤）"
	_style_button(btn_go, C_JADE)
	btn_go.pressed.connect(func():
		close_all_modals()
		request_start_raid.emit()
	)
	hb.add_child(btn_go)


func _build_epitaph_modal() -> void:
	epitaph_panel = PanelContainer.new()
	epitaph_panel.set_anchors_preset(Control.PRESET_CENTER)
	epitaph_panel.offset_left = -280
	epitaph_panel.offset_right = 280
	epitaph_panel.offset_top = -272
	epitaph_panel.offset_bottom = 228
	epitaph_panel.add_theme_stylebox_override("panel", _pg_panel())
	epitaph_panel.visible = false
	root_ctrl.add_child(epitaph_panel)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 16)
	epitaph_panel.add_child(vb)

	# 荒山残碑水墨插图（gpt-image 生成）
	var ep_tex := AssetDB.tex("ui/epitaph_banner.png")
	if ep_tex != null:
		var ep_art := TextureRect.new()
		ep_art.texture = ep_tex
		ep_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ep_art.custom_minimum_size = Vector2(520, 210)
		ep_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		ep_art.modulate = Color(0.92, 0.88, 0.86)
		ep_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR # 高清水墨插图，不走像素最近邻
		vb.add_child(ep_art)

	lbl_epitaph_title = Label.new()
	lbl_epitaph_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gild(lbl_epitaph_title, 26, "blood")
	vb.add_child(lbl_epitaph_title)

	lbl_epitaph_body = Label.new()
	lbl_epitaph_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_epitaph_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if AssetDB.font_serif != null:
		lbl_epitaph_body.add_theme_font_override("font", AssetDB.font_serif)
	lbl_epitaph_body.add_theme_font_size_override("font_size", 15)
	lbl_epitaph_body.add_theme_color_override("font_color", C_TEXT)
	vb.add_child(lbl_epitaph_body)

	var btn_re := Button.new()
	btn_re.text = "身死道消 · 重入轮回（开启新局）"
	_style_button(btn_re, Color(0.78, 0.32, 0.28))
	btn_re.pressed.connect(func():
		epitaph_panel.visible = false
		modal_backdrop.visible = false
		request_reincarnate.emit()
	)
	vb.add_child(btn_re)


func _build_tooltip() -> void:
	tooltip_panel = PanelContainer.new()
	tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip_panel.custom_minimum_size = Vector2(240, 60)
	tooltip_panel.add_theme_stylebox_override("panel", _pg_tex_style("pg_card", 22, 14, 10, Color(1, 1, 1, 1)))
	tooltip_panel.set_meta("paper", true)
	tooltip_panel.visible = false
	root_ctrl.add_child(tooltip_panel)

	lbl_tooltip = Label.new()
	lbl_tooltip.custom_minimum_size = Vector2(230, 0)
	lbl_tooltip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_tooltip.add_theme_font_size_override("font_size", 12)
	lbl_tooltip.add_theme_color_override("font_color", C_TEXT)
	tooltip_panel.add_child(lbl_tooltip)


# ================= 刷新与交互回调 =================

func refresh_stats() -> void:
	var ri := GameState.realm_info()
	lbl_name_realm.text = "%s · %s" % [GameState.player_name, ri["name"]]
	if conceal_badge != null:
		conceal_badge.visible = GameState.conceal_on
		if GameState.concealing():
			conceal_badge_lbl.text = "示人 %s  " % GameState.realm_text(GameState.shown_realm())
			_set_font_color(conceal_badge_lbl, Color(0.62, 0.90, 0.82))
		else:
			conceal_badge_lbl.text = "藏锋已露  "
			_set_font_color(conceal_badge_lbl, Color(0.96, 0.52, 0.42))
	if med_panel != null and med_panel.visible and med_tab == "lianxi":
		_refresh_lianxi()
	var loc_txt := GameState.cave_name() if GameState.current_location == "cave" else ("仙城·青阳城" if GameState.current_location == "city" else ("凌霄宗·" + GameState.sect_area_name(GameState.sect_area) if GameState.current_location == "sect" else ("凌霄宗·外门擂台" if GameState.current_location == "duel" else "险地·黑风林")))
	lbl_day_place.text = "第 %d 日 · %s" % [GameState.day, loc_txt]

	bar_hp.max_value = GameState.max_hp
	bar_hp.value = GameState.hp
	lbl_hp.text = "气血 %d / %d" % [int(ceil(GameState.hp)), int(GameState.max_hp)]

	bar_mp.max_value = GameState.max_mp
	bar_mp.value = GameState.mp
	lbl_mp.text = "灵力 %d / %d" % [int(GameState.mp), int(GameState.max_mp)]

	var need_xp := int(ri["need_xp"])
	bar_xp.max_value = need_xp
	bar_xp.value = mini(GameState.xp, need_xp)
	lbl_xp.text = "修为 %d / %d%s" % [GameState.xp, need_xp, "（可破境）" if GameState.can_breakthrough() else ""]

	lbl_lifefire.text = "命火 %d 天" % GameState.life_fire
	_set_font_color(lbl_lifefire, Color(1.0, 0.36, 0.32) if GameState.life_fire <= 15 else Color(0.95, 0.72, 0.38))
	lbl_stones.text = "灵石 %d" % GameState.spirit_stones

	if lbl_mind_badge != null:
		var md_d: Dictionary = GameData.MIND_METHODS.get(GameState.equipped_mind_method, {})
		var md_n := String(md_d.get("name", "未修心法"))
		var md_lv := int(GameState.learned_mind_methods.get(GameState.equipped_mind_method, 0))
		var lv_tag := ("·%s重" % ["一", "二", "三"][clampi(md_lv - 1, 0, 2)]) if md_lv > 0 else ""
		var con_n := String(GameState.constitution.get("name", "凡胎"))
		lbl_mind_badge.text = "心法：%s%s  |  体质：%s" % [md_n, lv_tag, con_n]

	if lbl_stats_detail != null:
		var wp_name := String(GameState.equipped_weapon.get("name", "赤手空拳"))
		var con_desc := String(GameState.constitution.get("desc", ""))
		lbl_stats_detail.text = "佩剑：%s  攻 %.0f  速 ×%.2f\n体质：【%s】%s" % [
			wp_name, GameState.attack_power(), GameState.attack_speed_mult(),
			String(GameState.constitution.get("name", "")), con_desc
		]

	if med_panel != null and med_panel.visible:
		var con_n := String(GameState.constitution.get("name", ""))
		var con_d := String(GameState.constitution.get("desc", ""))
		lbl_med_info.text = "剩余命火  %d 天\n先天体质  【%s】%s" % [GameState.life_fire, con_n, con_d]
		btn_breakthrough.disabled = not GameState.can_breakthrough()
		refresh_comprehension_panel()


func _clear(n: Node) -> void:
	for ch in n.get_children():
		n.remove_child(ch)
		ch.queue_free()


func _ink_label(text: String, fsize: int, col: Color, brush := false, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	if brush and AssetDB.font_brush != null:
		l.add_theme_font_override("font", AssetDB.font_brush)
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func refresh_comprehension_panel() -> void:
	if med_pages.is_empty() or not med_panel.visible:
		return
	var TIER := ["一", "二", "三"]
	var in_cave := (GameState.current_location == "cave")

	# ===== 经脉页 =====
	var ri := GameState.realm_info()
	lbl_realm_big.text = String(ri["name"])
	meridian_view.lit = clampi(GameState.realm_idx + 1, 1, 12) if GameState.realm_idx < 10 else 12
	meridian_view.grand = GameState.realm_idx >= 10
	var need_xp := int(ri["need_xp"])
	med_xp_bar.max_value = need_xp
	med_xp_bar.value = mini(GameState.xp, need_xp)
	med_xp_lbl.text = "修为 %d / %d%s" % [GameState.xp, need_xp, "  可破境！" if GameState.can_breakthrough() else ""]
	var em := GameState.equipped_mind_method
	var emd: Dictionary = GameData.MIND_METHODS.get(em, {})
	_clear(med_active_box)
	if emd.is_empty():
		meridian_view.flow_color = Color(0.55, 0.55, 0.55)
		meridian_view.tier = 0
		lbl_meridian.text = "周天已通 %d / 12 窍 · 尚未运转心法" % meridian_view.lit
		med_active_box.add_child(_ink_label("尚未运转任何心法 —— 前往「心法」页签选择一部运转。", 13, INK_SUB))
	else:
		var elv := int(GameState.learned_mind_methods.get(em, 1))
		meridian_view.flow_color = GameData.SCHOOLS[emd["school"]]["color"]
		meridian_view.tier = elv
		lbl_meridian.text = "周天已通 %d / 12 窍 · 运转%s %s重" % [meridian_view.lit, emd["name"], TIER[clampi(elv - 1, 0, 2)]]
		var nh := HBoxContainer.new()
		nh.add_theme_constant_override("separation", 10)
		med_active_box.add_child(nh)
		nh.add_child(_school_badge(String(emd["school"])))
		nh.add_child(_ink_label(String(emd["name"]), 22, INK, true))
		nh.add_child(_ink_label(String(emd["short_rule"]), 12, CINNABAR))
		for ti in range(3):
			var got := ti < elv
			var tl := _ink_label(("◉ " if got else "○ ") + String(emd["tiers"][ti]), 12, INK if got else Color(INK_SUB, 0.55), false, true)
			tl.custom_minimum_size = Vector2(600, 0)
			med_active_box.add_child(tl)

	# ===== 心法图鉴：四脉全列 =====
	_clear(xf_row)
	for xf_id in GameData.MIND_METHODS.keys():
		var md: Dictionary = GameData.MIND_METHODS[xf_id]
		var lv := int(GameState.learned_mind_methods.get(xf_id, 0))
		var active: bool = (em == String(xf_id))
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _pg_card(active, 8))
		card.set_meta("inked", true)
		xf_row.add_child(card)
		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 3)
		card.add_child(cvb)
		var aw := Control.new()
		# 插画填充剩余高度，给三重说明和绝技保留完整行数。
		aw.custom_minimum_size = Vector2(0, 74)
		aw.size_flags_vertical = Control.SIZE_EXPAND_FILL
		aw.clip_contents = true
		cvb.add_child(aw)
		var art := TextureRect.new()
		art.texture = AssetDB.tex("ui/%s.png" % xf_id)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		if lv == 0:
			var gm := ShaderMaterial.new()
			var gs := Shader.new()
			gs.code = "shader_type canvas_item;\nvoid fragment(){ vec4 c = texture(TEXTURE, UV); float g = dot(c.rgb, vec3(0.3,0.59,0.11)); COLOR = vec4(mix(vec3(g), vec3(0.93,0.91,0.87), 0.45), c.a); }"
			gm.shader = gs
			art.material = gm
		aw.add_child(art)
		var nh := HBoxContainer.new()
		nh.add_theme_constant_override("separation", 6)
		cvb.add_child(nh)
		nh.add_child(_school_badge(String(md["school"])))
		var nm := _ink_label(String(md["name"]).replace("《", "").replace("》", ""), 20, INK if lv > 0 else INK_SUB, true)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nh.add_child(nm)
		if active:
			nh.add_child(_seal("运转", 34.0))
		cvb.add_child(_ink_label(String(md["short_rule"]), 11, CINNABAR if lv > 0 else INK_SUB))
		var art_data: Dictionary = GameData.MIND_ARTS.get(xf_id, {})
		if not art_data.is_empty():
			var art_head := HBoxContainer.new()
			cvb.add_child(art_head)
			var art_name := _ink_label("[T] %s" % art_data["name"], 16, CINNABAR if lv > 0 else INK_SUB, true)
			art_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			art_head.add_child(art_name)
			var costs := _ink_label("灵力 %d · 冷却 %d 秒" % [art_data["mp"], art_data["cd"]], 11, INK_SUB)
			costs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			art_head.add_child(costs)
			cvb.add_child(_ink_label(String(art_data["desc"]), 11, INK if lv > 0 else INK_SUB, false, true))
		for ti in range(3):
			var got := ti < lv
			var tl := _ink_label(String(md["tiers"][ti]), 11, INK if got else Color(INK_SUB, 0.5), false, true)
			tl.add_theme_constant_override("line_spacing", -1)
			cvb.add_child(tl)
		if lv == 0:
			cvb.add_child(_ink_label("未得 · 险地夺取《%s》玉简后参悟" % String(md["name"]).replace("《", "").replace("》", ""), 11, INK_SUB, false, true))
		elif not active:
			var btn := Button.new()
			btn.text = "运转此心法"
			_style_button(btn)
			btn.custom_minimum_size = Vector2(0, 34)
			var cap_id := String(xf_id)
			btn.pressed.connect(func(): GameState.equip_mind_method(cap_id))
			cvb.add_child(btn)

	# ===== 术法：按法脉筛选，未悟者褪色 =====
	for cb in sk_chips:
		var on := String(cb.get_meta("sc")) == sk_filter
		cb.add_theme_stylebox_override("normal", _pg_tex_style("pg_btn_hover" if on else "pg_btn", 30, 22, 6, Color.WHITE if on else Color(1, 1, 1, 0.45)))
	_clear(sk_grid)
	var learned_n := 0
	for sk_id in GameData.SKILLS.keys():
		var sk: Dictionary = GameData.SKILLS[sk_id]
		var lv := int(GameState.learned_skills.get(sk_id, 0))
		if lv > 0:
			learned_n += 1
		if sk_filter != "all" and String(sk["school"]) != sk_filter:
			continue
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _pg_card(false, 8))
		card.set_meta("inked", true)
		card.modulate = Color.WHITE if lv > 0 else Color(1, 1, 1, 0.55)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var ic := _item_icon(String(sk.get("icon", "")), 52.0)
		row.add_child(ic)
		var tvb := VBoxContainer.new()
		tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tvb.add_theme_constant_override("separation", 1)
		row.add_child(tvb)
		var nh := HBoxContainer.new()
		nh.add_theme_constant_override("separation", 8)
		tvb.add_child(nh)
		nh.add_child(_ink_label(String(sk["name"]).replace("《", "").replace("》", ""), 18, INK, true))
		var tg := _ink_label(("%s重 · " % TIER[clampi(lv - 1, 0, 2)] if lv > 0 else "未悟 · ") + String(sk["role"]), 11, CINNABAR if lv > 0 else INK_SUB)
		tg.size_flags_vertical = Control.SIZE_SHRINK_END
		nh.add_child(tg)
		var tier_s := String(sk["tiers"][clampi(lv - 1, 0, 2)])
		tvb.add_child(_ink_label(tier_s.substr(tier_s.find("：") + 1), 11, INK_SUB, false, true))
		row.add_child(_school_badge(String(sk["school"])))
		if lv > 0:
			var in_slot := GameState.skill_slot_of(String(sk_id))
			if in_slot >= 0:
				row.add_child(_seal(HOTBAR_KEYS[in_slot].split("/")[0], 30.0))
			var btn_s := Button.new()
			btn_s.text = "卸下" if in_slot >= 0 else "入栏"
			_style_button(btn_s)
			btn_s.custom_minimum_size = Vector2(80, 32)
			btn_s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var cap_sk := String(sk_id)
			if in_slot >= 0:
				btn_s.pressed.connect(func(): GameState.unassign_skill(cap_sk))
			else:
				btn_s.pressed.connect(func(): GameState.assign_learned_skill_to_hotbar(cap_sk))
			row.add_child(btn_s)
		sk_grid.add_child(card)

	# ===== 参悟：待悟玉简 =====
	_clear(slip_grid)
	var found_slips := 0
	var scan_pairs := [["backpack", GameState.backpack, "乾坤袋"], ["stash", GameState.cave_stash, "木箱"]]
	for pair in scan_pairs:
		var cname: String = pair[0]
		var arr: Array = pair[1]
		var src_lbl: String = pair[2]
		for i in range(arr.size()):
			var it = arr[i]
			if it == null:
				continue
			var k := String(it.get("kind", ""))
			if k != "mind_slip" and k != "skill_slip" and k != "dun_slip":
				continue
			found_slips += 1
			var tid := String(it.get("target_id", ""))
			var cur_lv := int(GameState.learned_mind_methods.get(tid, 0)) if k == "mind_slip" else int(GameState.learned_skills.get(tid, 0))
			if k == "dun_slip":
				cur_lv = int(GameState.learned_dun.get(tid, 0))
			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.add_theme_stylebox_override("panel", _pg_card(cur_lv > 0, 8))
			card.set_meta("inked", true)
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 10)
			card.add_child(hb)
			hb.add_child(_item_icon(String(it.get("icon", "")), 50.0))
			var tvb := VBoxContainer.new()
			tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tvb.add_theme_constant_override("separation", 0)
			hb.add_child(tvb)
			tvb.add_child(_ink_label(String(it.get("name", "")).replace(" · 术法玉简", "").replace(" · 心法玉简", "").replace(" · 遁法玉简", "").replace("《", "").replace("》", ""), 18, INK, true))
			var status_s := "可新参悟" if cur_lv == 0 else ("可升至%s重" % TIER[mini(2, cur_lv)] if cur_lv < 3 else "已圆满")
			tvb.add_child(_ink_label("%s玉简 · 藏于%s · %s" % ["心法" if k == "mind_slip" else ("遁法" if k == "dun_slip" else "术法"), src_lbl, status_s], 11, CINNABAR if cur_lv > 0 else INK_SUB))
			if k == "dun_slip":
				var dcol: Color = GameData.DUN_METHODS[tid]["color"]
				hb.add_child(_seal(String(GameData.DUN_METHODS[tid]["tag"]), 30.0, dcol.lightened(0.25)))
			else:
				hb.add_child(_school_badge(String(it.get("school", "rogue")), "心" if k == "mind_slip" else ""))
			var btn_c := Button.new()
			btn_c.text = "参悟" if in_cave else "需回府"
			btn_c.disabled = (not in_cave) or (cur_lv >= 3)
			_style_button(btn_c)
			btn_c.custom_minimum_size = Vector2(86, 34)
			btn_c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var cap_c := cname
			var cap_i := i
			btn_c.pressed.connect(func():
				if GameState.comprehend_slip(cap_c, cap_i):
					if world_ref != null and is_instance_valid(world_ref.player) and world_ref.fx_mgr != null:
						world_ref.fx_mgr.spawn_ring(world_ref.player.global_position + Vector2(0, -24), 84.0, Color(1.0, 0.88, 0.42), 0.35, 3.5)
			)
			hb.add_child(btn_c)
			slip_grid.add_child(card)
	if found_slips == 0:
		slip_grid.add_child(_ink_label("暂无待参悟玉简。\n前往黑风林击杀各脉修士或开启秘宝铁箱，带回心法 / 术法玉简即可在此参悟。", 13, INK_SUB, false, true))

	# 页签角标计数
	var labels := {"meridian": "经脉", "xinfa": "心法 %d/%d" % [GameState.learned_mind_methods.size(), GameData.MIND_METHODS.size()], "shufa": "术法 %d/%d" % [learned_n, GameData.SKILLS.size()], "canwu": "参悟 %d" % found_slips, "lianxi": "敛息", "dunfa": "遁法 %d/%d" % [GameState.learned_dun.size(), GameData.DUN_METHODS.size()]}
	m2.refresh_dun()
	for tb in med_tabs:
		(tb.get_child(2) as Label).text = labels[String(tb.get_meta("cat"))]


func refresh_all_slots() -> void:
	for i in range(hotbar_slots.size()):
		hotbar_slots[i].set_item_data(GameState.hotbar[i])
	for ps in page_hotbar_slots:
		ps.set_item_data(GameState.hotbar[int(ps.get_meta("hb_i"))])
	if med_panel != null and med_panel.visible:
		refresh_comprehension_panel.call_deferred()
	if weapon_slot_ui != null:
		weapon_slot_ui.set_item_data(null if GameState.equipped_weapon.is_empty() else GameState.equipped_weapon)
	if artifact_slot_ui != null:
		artifact_slot_ui.set_item_data(GameState.artifact_arr[0])
		trump_slot_ui.set_item_data(GameState.trump_arr[0])
	for i in range(bag_slots.size()):
		bag_slots[i].set_item_data(GameState.backpack[i])
	_apply_inv_filter()
	if lbl_inv_name != null:
		lbl_inv_name.text = "%s\n%s" % [GameState.player_name, GameState.realm_info()["name"]]
	if inv_panel != null and inv_panel.visible:
		_show_detail(_detail_item)

	if right_box_panel != null and right_box_panel.visible and not active_loot_dict.is_empty():
		var mode := String(active_loot_dict.get("mode", "loot"))
		var arr: Array = active_loot_dict.get("items", [])
		for i in range(loot_slots.size()):
			if i < arr.size():
				loot_slots[i].visible = true
				loot_slots[i].container_name = "stash" if mode == "stash" else "loot"
				loot_slots[i].set_item_data(arr[i], arr)
			else:
				loot_slots[i].visible = false


func _on_slot_clicked(c_name: String, idx: int, btn_idx: int) -> void:
	if btn_idx != MOUSE_BUTTON_RIGHT:
		return
	_hide_tooltip()
	if c_name == "loot":
		var arr: Array = active_loot_dict.get("items", [])
		if idx >= 0 and idx < arr.size() and arr[idx] != null:
			if GameState.add_item_to_player(arr[idx]):
				arr[idx] = null
				AssetDB.play_sfx("pickup", 0.05)
				GameState.inventory_changed.emit()
	elif c_name == "stash":
		if idx >= 0 and idx < GameState.cave_stash.size() and GameState.cave_stash[idx] != null:
			if GameState.add_item_to_player(GameState.cave_stash[idx]):
				GameState.cave_stash[idx] = null
				AssetDB.play_sfx("pickup", 0.05)
				GameState.inventory_changed.emit()
	elif right_box_panel.visible and active_loot_dict.get("mode") == "stash":
		# 打开洞府木箱时，右键随身物品直接存入木箱
		var src := GameState.get_container_array(c_name)
		if idx >= 0 and idx < src.size() and src[idx] != null:
			for si in range(GameState.cave_stash.size()):
				if GameState.cave_stash[si] == null:
					GameState.cave_stash[si] = src[idx]
					src[idx] = null
					AssetDB.play_sfx("pickup", 0.05)
					GameState.inventory_changed.emit()
					return
	else:
		# 平时右键直接使用丹药/装备武器/施放功法
		request_use_slot.emit(c_name, idx)


func _on_take_all_loot() -> void:
	if active_loot_dict.is_empty():
		return
	var arr: Array = active_loot_dict.get("items", [])
	for i in range(arr.size()):
		if arr[i] != null:
			if GameState.add_item_to_player(arr[i]):
				arr[i] = null
			else:
				break
	AssetDB.play_sfx("pickup", 0.04)
	GameState.inventory_changed.emit()


func _show_tooltip(item: Dictionary, slot_rect: Rect2) -> void:
	if inv_panel.visible:
		_show_detail(item)
		return
	lbl_tooltip.text = GameData.format_tooltip(item)
	tooltip_panel.reset_size()
	tooltip_panel.visible = true
	var vp := root_ctrl.size
	var pos := Vector2(slot_rect.position.x, slot_rect.position.y - tooltip_panel.size.y - 10)
	if pos.y < 12:
		pos.y = slot_rect.end.y + 10
	pos.x = clampf(pos.x, 12.0, maxf(12.0, vp.x - tooltip_panel.size.x - 12.0))
	tooltip_panel.position = pos


func _hide_tooltip() -> void:
	tooltip_panel.visible = false


func _show_epitaph(ep: Dictionary) -> void:
	close_all_modals()
	modal_backdrop.visible = true
	epitaph_panel.visible = true
	lbl_epitaph_title.text = "【 散修 %s 之墓 】" % ep["name"]
	lbl_epitaph_body.text = (
		"出身「%s」，于大争之世苦修凡 %d 日，止步【%s】。\n" % [ep["origin"], int(ep["days"]), ep["realm"]] +
		"血仇「%s」未雪，%s（死因：%s）。\n\n" % [ep["nemesis"], ep["cause"], ep["killer"]] +
		"生前斩敌修 %d 人，诛妖兽 %d 头，自险地全身而退 %d 回，遗灵石 %d 枚。\n" % [int(ep["kills_cult"]), int(ep["kills_mon"]), int(ep["raids"]), int(ep["stones"])] +
		"大道无情，身死则万事皆休，唯余荒山残碑一方。"
	)
