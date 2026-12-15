# 统一像素贴图缓存、角色切帧配置、动态光效贴图与合成音效（Autoload: AssetDB）
extends Node

# 角色序列帧规格：[动作][方向] = [帧数, 默认单帧宽, 默认单帧高]（实际绘制时优先按贴图真实宽/帧数精确切帧）
const CHAR_SHEET_META := {
	"walk": {
		"down": [4, 52, 92],
		"up": [4, 52, 92],
		"side": [4, 54, 92],
	},
	"idle": {
		"down": [4, 50, 92],
		"up": [4, 52, 92],
		"side": [4, 50, 92],
	},
	"chop": {
		"down": [4, 64, 98],
		"up": [4, 72, 98],
		"side": [4, 72, 98],
	},
	"slash": {
		"down": [4, 68, 92],
		"up": [4, 72, 92],
		"side": [4, 94, 92],
	},
	"thrust": {
		"down": [4, 68, 92],
		"up": [4, 68, 92],
		"side": [4, 96, 92],
	},
	"cast": {
		"down": [4, 62, 92],
		"up": [4, 68, 92],
		"side": [4, 90, 92],
	},
	"dash": {
		"down": [4, 82, 92],
		"up": [4, 72, 92],
		"side": [4, 80, 92],
	},
	"hurt": {
		"down": [4, 66, 92],
		"side": [4, 74, 92],
	},
}

# 各近战动作每帧握兵手部锚点：[cell_x, cell_y, 剑锋弧度(0=朝上, +PI/2=朝右, PI=朝下, -PI/2=朝左), 是否在身体后方(1/0)]
const HAND_ANCHORS := {
	"chop": {
		"side": [[40, 52, 0.55, 0], [26, 12, -1.65, 1], [58, 56, 1.95, 0], [64, 78, 2.35, 0]],
		"down": [[16, 56, 1.25, 0], [32, 14, 0.0, 1], [34, 62, 3.14, 0], [32, 82, 3.14, 0]],
		"up": [[56, 68, 0.45, 1], [36, 14, 0.0, 1], [56, 36, 0.25, 1], [58, 66, 0.55, 1]],
	},
	"slash": {
		"side": [[30, 36, -0.95, 0], [72, 48, 1.35, 0], [86, 46, 1.58, 0], [66, 54, 2.25, 0]],
		"down": [[18, 56, 2.35, 0], [56, 48, 1.75, 0], [34, 54, 2.85, 0], [18, 60, 2.95, 0]],
		"up": [[52, 56, 1.25, 1], [14, 46, -1.35, 1], [10, 40, -1.10, 1], [52, 56, 1.35, 1]],
	},
	"thrust": {
		"side": [[34, 58, 2.10, 0], [78, 54, 1.57, 0], [88, 54, 1.57, 0], [72, 60, 1.95, 0]],
		"down": [[20, 56, 2.55, 0], [24, 62, 3.05, 0], [24, 72, 3.14, 0], [20, 62, 2.80, 0]],
		"up": [[48, 56, 0.45, 1], [58, 26, 0.12, 1], [60, 20, 0.05, 1], [48, 58, 0.65, 1]],
	},
}

var _tex_cache := {}
var light_tex: Texture2D
var font_serif: Font
var font_sans: Font
var font_bold: Font
var font_brush: Font   # 马善政毛笔楷书：大标题/人名/飘字（缺字回退文楷）
var font_wild: Font    # 志莽行书：BOSS 名、境界突破等狂草大字

var _sfx_players: Array[AudioStreamPlayer] = []
const SFX_BASE_DB := -6.0


func _ready() -> void:
	# 随包字体（SIL OFL 开源可分发）：正文 Noto Sans SC，标题/飘字 思源宋体 Heavy；缺字回退系统字体
	var sys_sans: Font = load("res://ui/font_sans.tres")
	var sys_serif: Font = load("res://ui/font_serif.tres")
	# 全部 SIL OFL 免费可商用字体：霞鹜文楷（正文）、马善政毛笔楷书（标题）、志莽行书（狂草）
	font_sans = _load_font("res://ui/fonts/LXGWWenKai-Medium.ttf", sys_sans)
	var fb := FontVariation.new()
	fb.base_font = font_sans
	fb.variation_embolden = 0.55
	font_bold = fb
	font_brush = _load_font("res://ui/fonts/MaShanZheng-Regular.ttf", font_sans)
	font_wild = _load_font("res://ui/fonts/ZhiMangXing-Regular.ttf", font_brush)
	font_serif = font_brush
	_build_light_texture()
	_build_procedural_sfx()
	_request_preload_all()
	for _i in range(14):
		var p := AudioStreamPlayer.new()
		p.volume_db = SFX_BASE_DB
		add_child(p)
		_sfx_players.append(p)


# 开局后台多线程预载全部美术贴图：避免第一次放技能/换装/遇怪时现场读盘造成 100ms+ 卡顿
var _preload_pending := {}


func _request_preload_all() -> void:
	for sub in ["chars", "fx", "icons", "monsters", "tiles", "ui", "world"]:
		var dir_path: String = "res://assets/" + str(sub)
		for f in ResourceLoader.list_directory(dir_path):
			if f.ends_with(".png"):
				var full: String = dir_path + "/" + str(f)
				if ResourceLoader.load_threaded_request(full, "Texture2D") == OK:
					_preload_pending[full] = true
	set_process(true)


func _process(_d: float) -> void:
	if _preload_pending.is_empty():
		set_process(false)
		return
	for full in _preload_pending.keys():
		if ResourceLoader.load_threaded_get_status(full) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var rel: String = str(full).trim_prefix("res://assets/")
			if not _tex_cache.has(rel):
				_tex_cache[rel] = ResourceLoader.load_threaded_get(full)
			else:
				ResourceLoader.load_threaded_get(full)
			_preload_pending.erase(full)


func _load_font(path: String, fallback: Font) -> Font:
	if not ResourceLoader.exists(path):
		return fallback
	var f: FontFile = load(path)
	if fallback != null:
		f.fallbacks = [fallback]
	return f


func tex(rel_path: String) -> Texture2D:
	if _tex_cache.has(rel_path):
		return _tex_cache[rel_path]
	var full := rel_path if rel_path.begins_with("res://") else "res://assets/" + rel_path
	var t: Texture2D = null
	if _preload_pending.has(full):
		t = ResourceLoader.load_threaded_get(full)
		_preload_pending.erase(full)
	elif ResourceLoader.exists(full):
		t = load(full)
	else:
		var abs_p := ProjectSettings.globalize_path(full)
		if FileAccess.file_exists(abs_p):
			var img := Image.load_from_file(abs_p)
			if img != null:
				t = ImageTexture.create_from_image(img)
	_tex_cache[rel_path] = t
	return t


func icon_tex(icon_name: String) -> Texture2D:
	if icon_name.is_empty():
		return null
	if icon_name.contains("/"):
		return tex(icon_name)
	return tex("icons/" + icon_name)


func char_sheet_tex(action: String, dir: String, outfit_suffix := "") -> Texture2D:
	var path := "chars/p-%s-%s%s.png" % [action, dir, outfit_suffix]
	var t := tex(path)
	if t == null and outfit_suffix != "":
		t = tex("chars/p-%s-%s.png" % [action, dir])
	return t


# 每个角色每帧绘制都要查一次切帧信息（残影还会再查），结果只取决于参数和贴图，算一次缓存起来
# 返回的字典是共享的，调用方只读不改
var _sheet_info_cache := {}


func char_sheet_info(action: String, dir: String, outfit_suffix := "") -> Dictionary:
	var key := action + "|" + dir + "|" + outfit_suffix
	var hit: Variant = _sheet_info_cache.get(key)
	if hit != null:
		return hit
	var info := _build_sheet_info(action, dir, outfit_suffix)
	_sheet_info_cache[key] = info
	return info


func _build_sheet_info(action: String, dir: String, outfit_suffix: String) -> Dictionary:
	var act_meta: Dictionary = CHAR_SHEET_META.get(action, {})
	var use_dir := dir
	if not act_meta.has(use_dir):
		if act_meta.has("side"):
			use_dir = "side"
		elif act_meta.has("down"):
			use_dir = "down"
		else:
			action = "walk"
			act_meta = CHAR_SHEET_META["walk"]
			use_dir = dir if act_meta.has(dir) else "down"
	var meta: Array = act_meta[use_dir]
	var n := int(meta[0])
	var t := char_sheet_tex(action, use_dir, outfit_suffix)
	var cw := int(meta[1])
	var ch := int(meta[2])
	if t != null and n > 0:
		cw = int(t.get_width() / n)
		ch = int(t.get_height())
	return {"act": action, "dir": use_dir, "n": n, "cw": cw, "ch": ch, "tex": t}


func _build_light_texture() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.38),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var gt := GradientTexture2D.new()
	gt.width = 192
	gt.height = 192
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.gradient = grad
	light_tex = gt


# ── 音效 ──────────────────────────────────────────────
# 素材在 res://assets/sfx/，文件名 = 音效名_序号.wav（Sonniss GDC 专业录音，用户在试听台亲自挑选）。
# 同一音效有多个文件时每次随机挑一个，再加一点音高浮动，连续触发也不机械。
# 换声音：把新文件按"音效名_序号.wav"放进去即可；调响度：改下表的 dB（0 = 最响，越负越轻）。
const SFX_DIR := "res://assets/sfx/"
const SFX_DB := {
	"slash": -7.0, "heavy_slash": -4.0, "hit": -5.0, "heavy_hit": -3.0, "guard_break": -3.0,
	"perfect_dodge": -5.0, "charge_ready": -7.0, "ambush": -4.0, "roar": -4.0, "dash": -7.0,
	"cast": -6.0, "pickup": -9.0, "breakthrough": -1.0, "death": -6.0, "thunder": -3.0,
	"ice_shatter": -5.0, "fire_blast": -4.0, "sword_ring": -5.0, "shield_up": -6.0,
}

var _sfx_files := {}   # 音效名 -> Array[AudioStream]


func _build_procedural_sfx() -> void:
	var names: PackedStringArray = ResourceLoader.list_directory(SFX_DIR)
	for sfx_name in SFX_DB.keys():
		var group: Array[AudioStream] = []
		var prefix: String = str(sfx_name) + "_"
		for n in names:
			# 前缀后必须紧跟数字，避免 "hit_" 误匹配到别的名字
			if n.begins_with(prefix) and n.ends_with(".wav") and n.substr(prefix.length(), 1).is_valid_int():
				var st := load(SFX_DIR + n) as AudioStream
				if st:
					group.append(st)
		_sfx_files[sfx_name] = group


func play_sfx(sfx_name: String, pitch_jitter := 0.08) -> void:
	var group: Array = _sfx_files.get(sfx_name, [])
	if group.is_empty():
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = group[randi() % group.size()] as AudioStream
			p.volume_db = SFX_BASE_DB + float(SFX_DB.get(sfx_name, -6.0))
			p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
			p.play()
			return
