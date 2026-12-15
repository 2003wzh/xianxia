# 一命轮回全局状态：境界/命火/先天体质 + 洞府功法参悟（主修心法+已学术法库）+ 自由拖拽快捷栏/背包/储物箱（Autoload: GameState）
extends Node

signal inventory_changed
signal stats_changed
signal skills_changed
signal toast_requested(msg: String, color: Color)
signal permadeath_triggered(epitaph: Dictionary)

const HOTBAR_SIZE := 8
const SKILL_SLOTS := 4 # 快捷栏前四格为术法栏，后四格为丹符栏
const BACKPACK_SIZE := 16
const STASH_SIZE := 24

const PLAYER_NAMES := ["顾青", "林岚", "沈砚", "苏白", "陆离", "叶秋", "江寒", "谢珩"]

var player_name := "顾青"
var origin_name := "血海余生"
var constitution: Dictionary = {}
var nemesis_name := "血煞执事·厉九阴"
var nemesis_clue := "腰悬赤铜血令，善使赤阳炎脉重刀，近日曾在黑风林以北截杀药客。"
var current_rumor := "【听雨茶楼传闻】黑风林古石坛昨夜灵光冲霄，已有三四拨各脉修士潜入林中伺机夺宝。"

var realm_idx := 0
var xp := 0
var day := 1
var life_fire := 68
var spirit_stones := 45

var hp := 105.0
var max_hp := 105.0
var mp := 65.0
var max_mp := 65.0

var berserk_timer := 0.0
var is_dead := false
var current_location := "cave" # "cave" or "raid"

# 本局战绩统计（用于身死道消碑文）
var kills_cultivator := 0
var kills_monster := 0
var raids_survived := 0
var gongfa_looted := 0

# ================= 洞府参悟体系（绑定本命，身死归零；未参悟玉简留在乾坤袋中） =================
var learned_mind_methods := {}   # xf_id -> level (1..3)
var equipped_mind_method := ""   # 当前主修心法 xf_id
var learned_skills := {}         # sk_id -> level (1..3)

var equipped_weapon: Dictionary = {}
var hotbar: Array = []
var backpack: Array = []
var cave_stash: Array = []

# 独立冷却计时（按 uid 记录剩余秒数）
var cooldowns := {}
var mind_art_cd := 0.0 # 四脉绝技共用，切换心法和换场都不会重置


func _ready() -> void:
	start_new_run()


# ================= 战斗 HUD 情报：当前交手目标 / 连斩 / 本局收获 =================
# 法宝格（常用，需已驾驭）与底牌（任意法宝/秘法，每趟险地一次）
var artifact_arr: Array = [null]
var trump_arr: Array = [null]
var trump_spent := false
# 敛息藏境：压低外人神识所见的境界（-1 = 凡人）。首次出手打在修士身上即「藏锋」暴露
# ================= M2：遁法 / 洞府品阶 / 坊市 / 悬赏 / 杀孽 =================
var learned_dun := {}
var equipped_dun := ""
var cave_tier := 0
var _life_back_acc := 0
var market_mods := {}       # item_id -> 收购价倍率（行情）
var market_stock := []      # [{key, price, count}]
var market_day := -99
var bounties := []          # [{name, faction, realm, reward, accepted, done, claimed}]
var bounty_day := -99
var sin := 0                # 杀孽：先动手杀人累积，过多则被悬赏通缉
var sect_joined := false     # 凌霄宗
var sect_rank := 0           # 0 外门 / 1 内门 / 2 真传
var contrib := 0             # 可用贡献
var contrib_total := 0       # 累计贡献（晋升看这个）
var sect_tasks: Array = []
var sect_task_day := -99
var sect_area := "outer"     # 宗门内所在：outer 外门区 / main 凌霄主峰 / 次峰 id
var sect_peak := ""          # 入内门后所择本峰（空 = 尚未择峰）
var yujian_on := false       # 筑基御剑飞行中
var conceal_on := false
var conceal_drop := 1
var conceal_broken := false
var combat_target: WeakRef = null
var combat_last_t := -100.0
var combo_count := 0
var combo_last_t := -100.0
var raid_start_value := 0
var raid_start_slips := 0


func now_s() -> float:
	return Time.get_ticks_msec() * 0.001


var _target_hit_t := -100.0


func note_player_hit(target: Node) -> void:
	var t := now_s()
	var cur := get_combat_target()
	# 范围招式扫到旁人时，不抢走正在交手（2 秒内打过）的目标
	if cur == null or cur == target or t - _target_hit_t > 2.0:
		combat_target = weakref(target)
	if get_combat_target() == target:
		_target_hit_t = t
	combat_last_t = t
	if t - combo_last_t > 2.6:
		combo_count = 0
	combo_count += 1
	combo_last_t = t


func note_player_hurt(attacker: Node) -> void:
	combat_last_t = now_s()
	if attacker == null or not is_instance_valid(attacker):
		return
	var cur := get_combat_target()
	if cur == null:
		combat_target = weakref(attacker)


func get_combat_target() -> Node2D:
	if combat_target == null:
		return null
	var n = combat_target.get_ref()
	if n == null or not is_instance_valid(n) or bool(n.get("is_dead")):
		return null
	return n


func in_combat(window := 4.0) -> bool:
	return now_s() - combat_last_t < window


func item_value(it) -> int:
	if it == null:
		return 0
	var v := int(it.get("value", GameData.ITEMS.get(String(it.get("id", "")), {}).get("value", 0)))
	return v * maxi(1, int(it.get("count", 1)))


func carried_value() -> int:
	var v := spirit_stones
	for arr in [backpack, hotbar]:
		for it in arr:
			if it != null and String(it.get("kind", "")) != "skill":
				v += item_value(it)
	return v


func mark_raid_start() -> void:
	trump_spent = false
	conceal_broken = false
	raid_start_value = carried_value()
	raid_start_slips = gongfa_looted
	combo_count = 0
	combat_target = null


func _process(delta: float) -> void:
	mind_art_cd = maxf(0.0, mind_art_cd - delta)
	if berserk_timer > 0.0:
		berserk_timer = maxf(0.0, berserk_timer - delta)
	if not cooldowns.is_empty():
		var expired := []
		for k in cooldowns:
			cooldowns[k] = float(cooldowns[k]) - delta
			if cooldowns[k] <= 0.0:
				expired.append(k)
		for k in expired:
			cooldowns.erase(k)


func start_new_run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	player_name = PLAYER_NAMES[rng.randi() % PLAYER_NAMES.size()]
	constitution = GameData.CONSTITUTIONS[rng.randi() % GameData.CONSTITUTIONS.size()]
	var nem_s: String = GameData.SURNAMES[rng.randi() % GameData.SURNAMES.size()]
	var nem_g: String = GameData.GIVEN_NAMES[rng.randi() % GameData.GIVEN_NAMES.size()]
	nemesis_name = "血煞宗执事·%s%s" % [nem_s, nem_g]
	refresh_rumor(rng)

	realm_idx = 0
	xp = 0
	day = 1
	life_fire = 68
	spirit_stones = 45
	berserk_timer = 0.0
	is_dead = false
	current_location = "cave"

	kills_cultivator = 0
	kills_monster = 0
	raids_survived = 0
	gongfa_looted = 0
	cooldowns.clear()
	mind_art_cd = 0.0

	hotbar.resize(HOTBAR_SIZE)
	hotbar.fill(null)
	backpack.resize(BACKPACK_SIZE)
	backpack.fill(null)
	cave_stash.resize(STASH_SIZE)
	cave_stash.fill(null)

	# 开局自带已参悟入门【太白剑脉】心法与起手+引爆双剑诀（立即可打完整剑印连招！）
	learned_mind_methods = {"xf_taibai": 1}
	equipped_mind_method = "xf_taibai"
	learned_skills = {
		"sk_fenghua": 1,
		"sk_wanjian": 1,
	}

	equipped_weapon = GameData.make_item("wp_taomu", 1)
	# 法宝格：散修常见的八卦护心镜；底牌：祖传紫金葫芦（筑基法宝，炼气只能强行催动一次）
	artifact_arr = [GameData.make_item("fb_bagua", 1)]
	trump_arr = [GameData.make_item("fb_zijin", 1)]
	trump_spent = false
	conceal_on = false
	conceal_broken = false
	conceal_drop = 1
	learned_dun = {"dn_qingshen": 1}
	equipped_dun = "dn_qingshen"
	cave_tier = 0
	_life_back_acc = 0
	market_day = -99
	bounty_day = -99
	bounties = []
	sin = 0
	sect_joined = false
	sect_rank = 0
	contrib = 0
	contrib_total = 0
	sect_tasks = []
	sect_task_day = -99
	sect_area = "outer"
	sect_peak = ""
	tourney = {}
	tourney_done_cycle = -1
	yujian_on = false

	# 底部自由 8 格快捷栏开局示范配装（全可自由拖换！）：
	# 1/Q 分光化影剑(叠剑印) | 2/R 万剑归宗·引(爆剑印) | 3/F 回元丹 | 4/C 金刚护体符 | 5 九霄天雷符 | 6 千里神行遁符
	hotbar[0] = GameData.make_learned_skill_item("sk_fenghua", 1)
	hotbar[1] = GameData.make_learned_skill_item("sk_wanjian", 1)
	hotbar[4] = GameData.make_item("pill_huiyuan", 3)
	hotbar[5] = GameData.make_item("talisman_vajra", 2)
	hotbar[6] = GameData.make_item("talisman_thunder", 2)
	hotbar[7] = GameData.make_item("talisman_escape", 1)

	# 乾坤袋备有三系兵器 + 雾隐符/毒雾符 + 3 枚未参悟法脉玉简（在洞府蒲团即可立刻体验参悟新流派与升重质变！）
	backpack[0] = GameData.make_item("wp_chiyan", 1)
	backpack[1] = GameData.make_item("wp_liuguang", 1)
	backpack[2] = GameData.make_item("wp_hanshuang", 1)
	backpack[3] = GameData.make_item("talisman_stealth", 2)
	backpack[4] = GameData.make_item("talisman_poison", 2)
	backpack[5] = GameData.make_mind_slip("xf_zixiao")
	backpack[6] = GameData.make_skill_slip("sk_tianjie")
	backpack[7] = GameData.make_skill_slip("sk_bingci")
	backpack[8] = GameData.make_skill_slip("sk_fenshan")
	backpack[9] = GameData.make_skill_slip("sk_fenghua") # 同名残卷：洞府参悟立升二重（3剑→5剑）！
	backpack[10] = GameData.make_item("fb_kunxian", 1) # 炼气四层方能驾驭：眼下只能压作底牌
	backpack[11] = GameData.make_item("mf_xuedun", 1)

	cave_stash[0] = GameData.make_item("pill_xuming", 1)
	cave_stash[1] = GameData.make_item("talisman_escape", 1)
	cave_stash[2] = GameData.make_mind_slip("xf_xuesha")
	cave_stash[3] = GameData.make_mind_slip("xf_xuanming")

	recalc_max_stats(true)
	inventory_changed.emit()
	skills_changed.emit()
	stats_changed.emit()


func refresh_rumor(rng: RandomNumberGenerator = null) -> void:
	var r := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var pool := [
		"【听雨茶楼传闻】黑风林古石坛昨夜灵光冲霄，已有数名各脉散修与血煞魔修潜入林中争抢血灵芝。",
		"【坊市暗风】传闻你的血仇「%s」遣门下眼线入黑风林搜集生魂妖丹，林中恐有恶战。" % nemesis_name,
		"【散修口风】天剑门一名弃徒怀揣《青莲剑域》玉简逃入黑风林深处，重伤未愈，正是杀人夺宝之机。",
		"【药客线报】连日阴雨，黑风林溪谷畔生出数株百年血灵芝，连啸月狼王都被药香引出巢穴。",
	]
	current_rumor = pool[r.randi() % pool.size()]


# ================= 遁法与遁速 =================
func dun_lv() -> int:
	return int(learned_dun.get(equipped_dun, 0))


func dun_val(key: String) -> float:
	var lv := dun_lv()
	if lv <= 0:
		return 0.0
	var arr: Array = GameData.DUN_METHODS[equipped_dun].get(key, [0, 0, 0])
	return float(arr[clampi(lv - 1, 0, 2)])


func dun_has(dn_id: String, tier := 1) -> bool:
	return equipped_dun == dn_id and dun_lv() >= tier


func realm_major_mult() -> float:
	return 1.0 + 0.5 * float(GameData.realm_major(realm_idx))


# 遁速（里/日）=（300 + 40 × 境界层数）× 大境界倍率 ×（1 + 遁法加成）
func dun_speed() -> float:
	return (300.0 + 40.0 * float(realm_idx)) * realm_major_mult() * (1.0 + dun_val("bonus"))


func travel_days(dist: float) -> int:
	return maxi(1, ceili(dist / dun_speed()))


func equip_dun(dn_id: String) -> void:
	if not learned_dun.has(dn_id):
		return
	equipped_dun = dn_id
	AssetDB.play_sfx("cast", 0.04)
	toast_requested.emit("运转遁法：%s（%s重）· 遁速 %d 里/日" % [GameData.DUN_METHODS[dn_id]["name"], ["一", "二", "三"][dun_lv() - 1], int(dun_speed())], GameData.DUN_METHODS[dn_id]["color"])
	skills_changed.emit()
	stats_changed.emit()


# ================= 洞府品阶 =================
func cave_name() -> String:
	return "%s阶洞府 · %s" % [["一", "二", "三", "四", "五"][cave_tier], GameData.CAVE_TIERS[cave_tier]["name"]]


func buy_cave(tier: int) -> bool:
	if tier <= cave_tier or tier >= GameData.CAVE_TIERS.size():
		return false
	var price := int(GameData.CAVE_TIERS[tier]["price"])
	if price < 0:
		toast_requested.emit("此等洞府不在牙行出售 —— %s" % GameData.CAVE_TIERS[tier]["how"], Color(0.92, 0.70, 0.48))
		return false
	if spirit_stones < price:
		toast_requested.emit("灵石不足（需 %d）" % price, Color(0.92, 0.55, 0.45))
		return false
	spirit_stones -= price
	cave_tier = tier
	AssetDB.play_sfx("breakthrough", 0.05)
	toast_requested.emit("✦ 购得%s！打坐收益 ×%.1f · 返程回府即可入住" % [cave_name(), float(GameData.CAVE_TIERS[tier]["med"])], Color(0.98, 0.86, 0.50))
	stats_changed.emit()
	return true


# ================= 坊市：行情 / 货架 =================
func refresh_market(force := false) -> void:
	var period := int(day / 3.0)
	if not force and period == market_day:
		return
	market_day = period
	var r := RandomNumberGenerator.new()
	r.seed = hash("market%d" % period)
	market_mods.clear()
	var mats := ["herb_qing", "herb_xuezhi", "herb_shen", "mat_yaodan", "mat_lingjing", "mat_langpi"]
	var ok_mats := []
	for m in mats:
		if GameData.ITEMS.has(m):
			ok_mats.append(m)
	if not ok_mats.is_empty():
		var hot: String = ok_mats[r.randi() % ok_mats.size()]
		market_mods[hot] = snappedf(r.randf_range(1.5, 1.9), 0.1)
		var cold: String = ok_mats[r.randi() % ok_mats.size()]
		if cold != hot:
			market_mods[cold] = snappedf(r.randf_range(0.5, 0.7), 0.1)
	market_stock.clear()
	for key in GameData.MARKET_GOODS:
		var k := String(key)
		var val := 0
		if k.begins_with("dun:"):
			val = int(GameData.DUN_METHODS[k.substr(4)]["value"])
		else:
			val = int(GameData.ITEMS[k]["value"])
		var cnt := r.randi_range(1, 2) if k.begins_with("dun:") or k == "talisman_escape" else r.randi_range(3, 8)
		if k == "dun:dn_yufeng" and r.randf() < 0.5:
			continue # 御风诀玉简时有时无
		market_stock.append({"key": k, "price": int(ceil(val * 1.5)), "count": cnt})


func market_rumor() -> String:
	var parts: Array[String] = []
	for k in market_mods:
		var m := float(market_mods[k])
		parts.append("%s %s（×%.1f）" % [GameData.ITEMS[k]["name"], "紧缺高收" if m > 1.0 else "滞销压价", m])
	return "近日行情：" + ("、".join(parts) if not parts.is_empty() else "平稳")


func sell_price(item: Dictionary) -> int:
	var each := float(item.get("value", 0)) * 0.55 * float(market_mods.get(String(item.get("id", "")), 1.0))
	return maxi(1, int(round(each))) * maxi(1, int(item.get("count", 1)))


func sell_item(container: String, idx: int) -> bool:
	var arr := get_container_array(container)
	if idx < 0 or idx >= arr.size() or arr[idx] == null:
		return false
	var it: Dictionary = arr[idx]
	var k := String(it.get("kind", ""))
	if k == "skill":
		return false
	var p := sell_price(it)
	spirit_stones += p
	arr[idx] = null
	AssetDB.play_sfx("pickup", 0.05)
	toast_requested.emit("售出【%s】×%d · 得 %d 灵石" % [it.get("name", ""), int(it.get("count", 1)), p], Color(0.98, 0.86, 0.50))
	inventory_changed.emit()
	stats_changed.emit()
	return true


func buy_stock(i: int) -> bool:
	if i < 0 or i >= market_stock.size():
		return false
	var st: Dictionary = market_stock[i]
	if int(st["count"]) <= 0:
		return false
	var price := int(st["price"])
	if spirit_stones < price:
		toast_requested.emit("灵石不足（需 %d）" % price, Color(0.92, 0.55, 0.45))
		return false
	var k := String(st["key"])
	var it: Dictionary = GameData.make_dun_slip(k.substr(4)) if k.begins_with("dun:") else GameData.make_item(k, 1)
	if not add_item_to_player(it):
		toast_requested.emit("乾坤袋已满", Color(0.92, 0.55, 0.45))
		return false
	spirit_stones -= price
	st["count"] = int(st["count"]) - 1
	AssetDB.play_sfx("pickup", 0.05)
	toast_requested.emit("购得【%s】· -%d 灵石" % [it.get("name", ""), price], Color(0.98, 0.86, 0.50))
	inventory_changed.emit()
	stats_changed.emit()
	return true


# ================= 悬赏榜 / 杀孽 =================
func refresh_bounties(force := false) -> void:
	var period := int(day / 5.0)
	if not force and period == bounty_day and not bounties.is_empty():
		return
	bounty_day = period
	var keep := []
	for b in bounties:
		if b["accepted"] and not b["claimed"]:
			keep.append(b)
	bounties = keep
	var r := RandomNumberGenerator.new()
	r.seed = hash("bounty%d" % period)
	var used := {}
	for b in bounties:
		used[b["name"]] = true
	while bounties.size() < 4:
		var nm: String = GameData.BOUNTY_NAMES[r.randi() % GameData.BOUNTY_NAMES.size()]
		if used.has(nm):
			continue
		used[nm] = true
		var rl := clampi(realm_idx + r.randi_range(-1, 3), 0, 7)
		bounties.append({"name": nm, "faction": GameData.BOUNTY_FACTIONS[r.randi() % GameData.BOUNTY_FACTIONS.size()],
			"realm": rl, "reward": 60 + rl * 45 + r.randi_range(0, 4) * 10, "accepted": false, "done": false, "claimed": false})


func accept_bounty(i: int) -> void:
	var n := 0
	for b in bounties:
		if b["accepted"] and not b["claimed"]:
			n += 1
	if n >= 2:
		toast_requested.emit("同时最多接两张悬赏", Color(0.92, 0.70, 0.48))
		return
	bounties[i]["accepted"] = true
	toast_requested.emit("接下悬赏：%s · %s —— 此人已潜入黑风林" % [bounties[i]["faction"], bounties[i]["name"]], Color(0.95, 0.62, 0.48))
	stats_changed.emit()


func claim_bounty(i: int) -> void:
	var b: Dictionary = bounties[i]
	if not b["done"] or b["claimed"]:
		return
	b["claimed"] = true
	spirit_stones += int(b["reward"])
	AssetDB.play_sfx("breakthrough", 0.05)
	toast_requested.emit("领取赏银 %d 灵石" % int(b["reward"]), Color(0.98, 0.86, 0.50))
	stats_changed.emit()


func active_bounty_targets() -> Array:
	var res := []
	for t in sect_tasks:
		if t["type"] == "slay" and t["accepted"] and not t["done"]:
			res.append({"name": t["name"], "faction": t["faction"], "realm": t["realm"], "reward": 60, "tag": "宗门缉杀·"})
	for b in bounties:
		if b["accepted"] and not b["done"]:
			res.append(b)
	return res


func on_cultivator_killed(victim_name: String, provoked: bool) -> void:
	for t in sect_tasks:
		if t["type"] == "slay" and t["accepted"] and not t["done"] and t["name"] == victim_name:
			t["done"] = true
			toast_requested.emit("宗门缉杀目标【%s】伏诛 —— 回凌霄宗任务堂交付" % victim_name, Color(0.70, 0.92, 1.0))
			return
	for b in bounties:
		if b["accepted"] and not b["done"] and b["name"] == victim_name:
			b["done"] = true
			toast_requested.emit("悬赏目标【%s】伏诛 —— 回青阳城悬赏榜领赏" % victim_name, Color(0.98, 0.80, 0.42))
			return
	if not provoked:
		sin += 1
		if sin == 3:
			toast_requested.emit("杀孽深重 —— 青阳城悬赏榜贴出了你的通缉令", Color(0.95, 0.40, 0.36))


func wanted_reward() -> int:
	return 0 if sin < 3 else 50 * sin


func clear_sin() -> void:
	var cost := wanted_reward() * 2
	if sin <= 0:
		return
	if spirit_stones < cost:
		toast_requested.emit("疏通需 %d 灵石" % cost, Color(0.92, 0.55, 0.45))
		return
	spirit_stones -= cost
	sin = 0
	toast_requested.emit("花钱消孽 · 通缉令撤下", Color(0.80, 0.86, 0.70))
	stats_changed.emit()


# ================= 敛息藏境 =================
func max_conceal() -> int:
	return 2 + int(realm_idx / 3.0)


func concealing() -> bool:
	return conceal_on and not conceal_broken


func shown_realm() -> int:
	if concealing():
		return maxi(-1, realm_idx - clampi(conceal_drop, 1, max_conceal()))
	return realm_idx


func realm_text(idx: int) -> String:
	return "凡人" if idx < 0 else GameData.realm_name(idx)


# 神识压过你两层以上、或高你一个大境界者，一眼识破敛息
func sees_through(observer_idx: int) -> bool:
	return GameData.realm_major(observer_idx) > GameData.realm_major(realm_idx) or observer_idx >= realm_idx + 2


func perceived_realm(observer_idx: int) -> int:
	return realm_idx if sees_through(observer_idx) else shown_realm()


# 开/关敛息；drop<0 表示不改深度。交战中不能敛息（散息随时可以）
func set_conceal(on: bool, drop := -1) -> bool:
	if on and in_combat(5.0) and (not conceal_on or conceal_broken or drop >= 0):
		toast_requested.emit("交战之中气血翻涌，敛不住气息 —— 先脱战", Color(0.92, 0.60, 0.48))
		return false
	if drop >= 0:
		conceal_drop = clampi(drop, 1, max_conceal())
	conceal_on = on
	if on:
		conceal_broken = false
	stats_changed.emit()
	return true


func toggle_conceal() -> void:
	if concealing():
		set_conceal(false)
		toast_requested.emit("散去敛息 · 真境%s 外放" % realm_text(realm_idx), Color(0.92, 0.80, 0.50))
	elif set_conceal(true):
		toast_requested.emit("敛息藏境 · 外人神识所见：%s" % realm_text(shown_realm()), Color(0.55, 0.85, 0.78))


func realm_info() -> Dictionary:
	return GameData.REALMS[clampi(realm_idx, 0, GameData.REALMS.size() - 1)]


func mind_level(xf_id: String) -> int:
	if equipped_mind_method != xf_id:
		return 0
	return int(learned_mind_methods.get(xf_id, 0))


func skill_level(sk_id: String) -> int:
	return int(learned_skills.get(sk_id, 0))


func has_constitution(cid: String) -> bool:
	return String(constitution.get("id", "")) == cid


func recalc_max_stats(fill := false) -> void:
	var ri := realm_info()
	max_hp = float(ri["hp"]) * (1.12 if has_constitution("yang_body") else 1.0)
	max_mp = float(ri["mp"])
	if fill:
		hp = max_hp
		mp = max_mp
	else:
		hp = minf(hp, max_hp)
		mp = minf(mp, max_mp)
	stats_changed.emit()


func attack_power() -> float:
	var base := float(realm_info()["atk"])
	if not equipped_weapon.is_empty():
		var tpl: Dictionary = GameData.ITEMS.get(equipped_weapon.get("id", ""), {})
		base += float(tpl.get("atk", 0))
	if berserk_timer > 0.0:
		base *= 1.40
	if mind_level("xf_xuesha") >= 2 and hp < max_hp * 0.65:
		base *= 1.15
	return base


func attack_speed_mult() -> float:
	var spd := 1.0
	if not equipped_weapon.is_empty():
		var tpl: Dictionary = GameData.ITEMS.get(equipped_weapon.get("id", ""), {})
		spd *= float(tpl.get("speed", 1.0))
	if berserk_timer > 0.0:
		spd *= 1.35
	if mind_level("xf_xuesha") >= 2 and hp < max_hp * 0.65:
		spd *= 1.22
	return spd


func weapon_tint() -> Color:
	if not equipped_weapon.is_empty():
		var tpl: Dictionary = GameData.ITEMS.get(equipped_weapon.get("id", ""), {})
		return tpl.get("tint", Color.WHITE)
	return Color.WHITE


func weapon_lifesteal() -> float:
	var ls := 0.0
	if not equipped_weapon.is_empty():
		var tpl: Dictionary = GameData.ITEMS.get(equipped_weapon.get("id", ""), {})
		ls += float(tpl.get("lifesteal", 0.0))
	if mind_level("xf_xuesha") >= 2 and hp < max_hp * 0.65:
		ls += 0.12
	return ls


func weapon_type() -> String:
	if not equipped_weapon.is_empty():
		var tpl: Dictionary = GameData.ITEMS.get(equipped_weapon.get("id", ""), {})
		return String(tpl.get("wtype", "sword"))
	return "sword"


func weapon_poise_dmg() -> float:
	if not equipped_weapon.is_empty():
		var tpl: Dictionary = GameData.ITEMS.get(equipped_weapon.get("id", ""), {})
		return float(tpl.get("poise_dmg", 22.0))
	return 22.0


func weapon_crit_bonus() -> float:
	var cb := 0.0
	if not equipped_weapon.is_empty():
		var tpl: Dictionary = GameData.ITEMS.get(equipped_weapon.get("id", ""), {})
		cb += float(tpl.get("crit_bonus", 0.0))
	if has_constitution("sword_heart") and (weapon_type() == "sword" or weapon_type() == "flying"):
		cb += 0.08
	return cb


func weapon_has_chill() -> bool:
	if not equipped_weapon.is_empty():
		var tpl: Dictionary = GameData.ITEMS.get(equipped_weapon.get("id", ""), {})
		return bool(tpl.get("chill", false))
	return false


func weapon_has_burn() -> bool:
	if not equipped_weapon.is_empty():
		var tpl: Dictionary = GameData.ITEMS.get(equipped_weapon.get("id", ""), {})
		return bool(tpl.get("burn", false))
	return false


# ================= 洞府蒲团参悟心法/术法玉简 =================

func equip_mind_method(xf_id: String) -> bool:
	if not learned_mind_methods.has(xf_id):
		return false
	equipped_mind_method = xf_id
	var md: Dictionary = GameData.MIND_METHODS[xf_id]
	AssetDB.play_sfx("cast", 0.04)
	toast_requested.emit("运转主修心法：%s（%s重）" % [md["name"], ["一", "二", "三"][int(learned_mind_methods[xf_id]) - 1]], GameData.SCHOOLS[md["school"]]["color"])
	skills_changed.emit()
	stats_changed.emit()
	return true


func comprehend_slip(container_name: String, slot_idx: int) -> bool:
	if current_location != "cave":
		toast_requested.emit("险地杀机四伏，需带回【洞府蒲团】静心参悟玉简！", Color(0.95, 0.72, 0.42))
		return false
	var arr := get_container_array(container_name)
	if slot_idx < 0 or slot_idx >= arr.size() or arr[slot_idx] == null:
		return false
	var slip: Dictionary = arr[slot_idx]
	var kind := String(slip.get("kind", ""))
	var tid := String(slip.get("target_id", ""))

	if kind == "mind_slip" and GameData.MIND_METHODS.has(tid):
		var cur_lv := int(learned_mind_methods.get(tid, 0))
		if cur_lv >= 3:
			toast_requested.emit("此心法已达三重圆满，玉简可留待坊市变卖！", Color(0.88, 0.78, 0.50))
			return false
		learned_mind_methods[tid] = cur_lv + 1
		if equipped_mind_method.is_empty():
			equipped_mind_method = tid
		arr[slot_idx] = null
		var md: Dictionary = GameData.MIND_METHODS[tid]
		add_xp(30)
		AssetDB.play_sfx("breakthrough", 0.05)
		var verb := "参悟习得" if cur_lv == 0 else "融会贯通升至 %s 重" % ["一", "二", "三"][cur_lv]
		toast_requested.emit("✦ %s心法 %s！" % [verb, md["name"]], GameData.SCHOOLS[md["school"]]["color"])
		inventory_changed.emit()
		skills_changed.emit()
		stats_changed.emit()
		return true

	if kind == "dun_slip" and GameData.DUN_METHODS.has(tid):
		var dlv := int(learned_dun.get(tid, 0))
		if dlv >= 3:
			toast_requested.emit("此遁法已至三重圆满，玉简可去坊市变卖", Color(0.88, 0.78, 0.50))
			return false
		learned_dun[tid] = dlv + 1
		arr[slot_idx] = null
		if equipped_dun.is_empty() or dlv == 0 and float(GameData.DUN_METHODS[tid]["bonus"][0]) > dun_val("bonus"):
			equipped_dun = tid
		add_xp(20)
		AssetDB.play_sfx("breakthrough", 0.05)
		toast_requested.emit("✦ %s遁法 %s！遁速 %d 里/日" % ["参悟习得" if dlv == 0 else "升至%s重" % ["一", "二", "三"][dlv], GameData.DUN_METHODS[tid]["name"], int(dun_speed())], GameData.DUN_METHODS[tid]["color"])
		inventory_changed.emit()
		skills_changed.emit()
		stats_changed.emit()
		return true

	if kind == "skill_slip" and GameData.SKILLS.has(tid):
		var cur_lv := int(learned_skills.get(tid, 0))
		if cur_lv >= 3:
			toast_requested.emit("此术法已参悟至三重圆满，多余残卷可留待坊市售卖！", Color(0.88, 0.78, 0.50))
			return false
		var new_lv := cur_lv + 1
		learned_skills[tid] = new_lv
		arr[slot_idx] = null
		var sk: Dictionary = GameData.SKILLS[tid]
		# 若该术法已在快捷栏中，实时刷新它的重数与品质！否则若有空位自动放入快捷栏方便试招
		var updated_bar := false
		for i in range(hotbar.size()):
			if hotbar[i] != null and hotbar[i].get("kind") == "skill" and hotbar[i].get("id") == tid:
				hotbar[i] = GameData.make_learned_skill_item(tid, new_lv)
				updated_bar = true
		if not updated_bar:
			for i in range(SKILL_SLOTS):
				if hotbar[i] == null:
					hotbar[i] = GameData.make_learned_skill_item(tid, new_lv)
					break
		add_xp(25)
		AssetDB.play_sfx("breakthrough", 0.05)
		var verb := "参悟习得" if cur_lv == 0 else "真意突破至 %s 重" % ["一", "二", "三"][new_lv - 1]
		toast_requested.emit("✦ %s术法 %s！" % [verb, sk["name"]], GameData.SCHOOLS[sk["school"]]["color"])
		inventory_changed.emit()
		skills_changed.emit()
		stats_changed.emit()
		return true

	return false


func unassign_skill(sk_id: String) -> void:
	for i in range(SKILL_SLOTS):
		if hotbar[i] != null and hotbar[i].get("kind") == "skill" and hotbar[i].get("id") == sk_id:
			hotbar[i] = null
	AssetDB.play_sfx("pickup", 0.04)
	inventory_changed.emit()


func skill_slot_of(sk_id: String) -> int:
	for i in range(SKILL_SLOTS):
		if hotbar[i] != null and hotbar[i].get("kind") == "skill" and hotbar[i].get("id") == sk_id:
			return i
	return -1


# 快捷栏分区：0-3（1/Q 2/R 3/F 4/C）只放已悟术法，4-7（5-8）只放丹药符箓
func slot_accepts(container: String, idx: int, item) -> bool:
	if item == null:
		return true
	var k := String(item.get("kind", ""))
	if container == "hotbar":
		return k == "skill" if idx < SKILL_SLOTS else k == "consumable"
	if container == "artifact":
		return (k == "artifact" or k == "secret") and GameData.is_mastered(item)
	if container == "trump":
		return k == "artifact" or k == "secret"
	return k != "skill"


# 将已学会的术法放入快捷栏指定空位或替换位
func assign_learned_skill_to_hotbar(sk_id: String, target_idx := -1) -> bool:
	if not learned_skills.has(sk_id):
		return false
	var lv := int(learned_skills[sk_id])
	# 先清除快捷栏里重复的同术法
	for i in range(hotbar.size()):
		if hotbar[i] != null and hotbar[i].get("kind") == "skill" and hotbar[i].get("id") == sk_id:
			hotbar[i] = null
	var idx := target_idx
	if idx < 0 or idx >= SKILL_SLOTS:
		idx = -1
		for i in range(SKILL_SLOTS):
			if hotbar[i] == null:
				idx = i
				break
	if idx < 0:
		toast_requested.emit("术法栏四格已满：先卸下一门术法，或拖拽替换", Color(0.92, 0.70, 0.45))
		inventory_changed.emit()
		return false
	hotbar[idx] = GameData.make_learned_skill_item(sk_id, lv)
	AssetDB.play_sfx("pickup", 0.04)
	inventory_changed.emit()
	return true


func add_xp(amount: int) -> void:
	xp += amount
	toast_requested.emit("修为 +%d" % amount, Color(0.55, 0.90, 0.85))
	stats_changed.emit()


func can_breakthrough() -> bool:
	if realm_idx >= GameData.REALMS.size() - 1:
		return false
	return xp >= int(realm_info()["need_xp"])


func try_breakthrough() -> bool:
	if not can_breakthrough():
		return false
	xp -= int(realm_info()["need_xp"])
	realm_idx += 1
	var gain_life := int(realm_info()["life_gain"])
	life_fire += gain_life
	recalc_max_stats(true)
	AssetDB.play_sfx("breakthrough", 0.03)
	toast_requested.emit("破境成功！踏入【%s】· 洗髓续命 +%d 天！" % [realm_info()["name"], gain_life], Color(0.95, 0.78, 0.35))
	stats_changed.emit()
	return true


func advance_day(days: int, reason := "") -> bool:
	if is_dead:
		return false
	day += days
	life_fire -= days
	# 高阶洞府灵气滋养：每满 10 日返还命火
	var lb := int(GameData.CAVE_TIERS[cave_tier]["life_back"])
	if lb > 0:
		_life_back_acc += days
		while _life_back_acc >= 10:
			_life_back_acc -= 10
			life_fire += lb
			toast_requested.emit("%s灵气滋养 · 命火 +%d" % [GameData.CAVE_TIERS[cave_tier]["name"], lb], Color(0.62, 0.92, 0.78))
	refresh_rumor()
	stats_changed.emit()
	if life_fire <= 0:
		life_fire = 0
		trigger_permadeath("命火燃尽，枯坐化道", "天道大限")
		return false
	if not reason.is_empty():
		toast_requested.emit("%s（第 %d 日 · 命火余 %d 天）" % [reason, day, life_fire], Color(0.90, 0.78, 0.55))
	return true


func trigger_permadeath(cause: String, killer_name: String) -> void:
	if is_dead:
		return
	is_dead = true
	AssetDB.play_sfx("death", 0.02)
	var epitaph := {
		"name": player_name,
		"origin": origin_name,
		"realm": realm_info()["name"],
		"days": day,
		"cause": cause,
		"killer": killer_name,
		"kills_cult": kills_cultivator,
		"kills_mon": kills_monster,
		"raids": raids_survived,
		"stones": spirit_stones,
		"nemesis": nemesis_name,
	}
	permadeath_triggered.emit(epitaph)


# ---------------- 完全自由背包 / 快捷栏 / 洞府箱 / 搜尸袋操作 ----------------

func get_container_array(cname: String, external_loot: Array = []) -> Array:
	match cname:
		"hotbar":
			return hotbar
		"backpack":
			return backpack
		"stash":
			return cave_stash
		"loot":
			return external_loot
		"artifact":
			return artifact_arr
		"trump":
			return trump_arr
	return []


func add_item_to_player(item: Dictionary) -> bool:
	if item.is_empty():
		return false
	var max_st := int(item.get("max_stack", 1))
	var merged_any := false
	if max_st > 1:
		for arr in [hotbar, backpack]:
			for i in range(arr.size()):
				var sl = arr[i]
				if sl != null and sl.get("id") == item.get("id") and int(sl.get("count", 1)) < max_st:
					var space := max_st - int(sl["count"])
					var take := mini(space, int(item.get("count", 1)))
					sl["count"] = int(sl["count"]) + take
					item["count"] = int(item.get("count", 1)) - take
					merged_any = true
					if int(item["count"]) <= 0:
						inventory_changed.emit()
						return true
	for arr in [backpack, hotbar]:
		for i in range(arr.size()):
			if arr[i] == null:
				if arr == hotbar and not slot_accepts("hotbar", i, item):
					continue
				arr[i] = item.duplicate(true)
				if item.get("kind") in ["mind_slip", "skill_slip"]:
					gongfa_looted += 1
				inventory_changed.emit()
				return true
	# 只并进去一部分、剩下的放不下：已并入的那部分也要让格子刷新出来
	if merged_any:
		inventory_changed.emit()
	toast_requested.emit("储物囊已满！请丢弃杂物或整理快捷栏", Color(0.95, 0.45, 0.38))
	return false


func swap_slots(c_from: String, i_from: int, c_to: String, i_to: int, external_loot: Array = []) -> void:
	if c_from == c_to and i_from == i_to:
		return
	# 已参悟术法仅可存在于快捷栏内部自由换位，拖入背包/箱子则相当于从快捷栏卸下（不会消失，仍在功法堂！）
	if c_from == "hotbar" and c_to != "hotbar" and c_to != "weapon":
		if i_from >= 0 and i_from < hotbar.size() and hotbar[i_from] != null and hotbar[i_from].get("kind") == "skill":
			hotbar[i_from] = null
			AssetDB.play_sfx("pickup", 0.05)
			inventory_changed.emit()
			return

	if c_to == "weapon":
		var arr_f := get_container_array(c_from, external_loot)
		if i_from < 0 or i_from >= arr_f.size() or arr_f[i_from] == null:
			return
		if arr_f[i_from].get("kind") != "weapon":
			toast_requested.emit("此处只能佩挂兵刃", Color(0.92, 0.55, 0.40))
			return
		var old_wp := equipped_weapon
		equipped_weapon = arr_f[i_from]
		arr_f[i_from] = null if old_wp.is_empty() else old_wp
		AssetDB.play_sfx("pickup")
		inventory_changed.emit()
		stats_changed.emit()
		return
	if c_from == "weapon":
		var arr_t := get_container_array(c_to, external_loot)
		if i_to < 0 or i_to >= arr_t.size() or equipped_weapon.is_empty():
			return
		if arr_t[i_to] != null and arr_t[i_to].get("kind") != "weapon":
			return
		var tmp = arr_t[i_to]
		arr_t[i_to] = equipped_weapon
		equipped_weapon = {} if tmp == null else tmp
		AssetDB.play_sfx("pickup")
		inventory_changed.emit()
		stats_changed.emit()
		return

	var a_from := get_container_array(c_from, external_loot)
	var a_to := get_container_array(c_to, external_loot)
	if i_from < 0 or i_from >= a_from.size() or i_to < 0 or i_to >= a_to.size():
		return
	var item_f = a_from[i_from]
	var item_t = a_to[i_to]
	if item_f == null:
		return
	if (c_to in ["artifact", "trump"] or c_from in ["artifact", "trump"]) and current_location == "raid":
		toast_requested.emit("身处险地，法宝与底牌已封存于身 —— 回洞府方可更换", Color(0.92, 0.70, 0.45))
		return
	if not slot_accepts(c_to, i_to, item_f) or not slot_accepts(c_from, i_from, item_t):
		var msg := "1-4 为术法栏，只放已悟术法（在「经脉 · 术法」页配置）"
		if c_to == "hotbar" and i_to >= SKILL_SLOTS or c_from == "hotbar" and i_from >= SKILL_SLOTS:
			msg = "5-8 为丹符栏，只放丹药与符箓"
		if c_to == "artifact" or c_from == "artifact":
			msg = "法宝格只放已能驾驭的法宝或秘法 —— 境界未及者只能压作底牌"
		elif c_to == "trump" or c_from == "trump":
			msg = "底牌只能放法宝或秘法"
		toast_requested.emit(msg, Color(0.92, 0.70, 0.45))
		return
	if item_t != null and item_f.get("id") == item_t.get("id") and int(item_f.get("max_stack", 1)) > 1:
		var max_st := int(item_f["max_stack"])
		var space := max_st - int(item_t["count"])
		if space > 0:
			var move_n := mini(space, int(item_f["count"]))
			item_t["count"] = int(item_t["count"]) + move_n
			item_f["count"] = int(item_f["count"]) - move_n
			if int(item_f["count"]) <= 0:
				a_from[i_from] = null
			AssetDB.play_sfx("pickup", 0.05)
			inventory_changed.emit()
			return
	a_from[i_from] = item_t
	a_to[i_to] = item_f
	AssetDB.play_sfx("pickup", 0.05)
	inventory_changed.emit()


# ================= 凌霄宗：入门 / 宗门任务 / 贡献 / 晋升 / 兑换 =================
func sect_rank_name() -> String:
	return String(GameData.SECT_RANKS[sect_rank]["name"]) if sect_joined else "散修"


func join_sect() -> bool:
	if sect_joined:
		return false
	if realm_idx < GameData.SECT_JOIN_REALM:
		toast_requested.emit("接引执事：根骨尚可，然修为太浅 —— 炼气二层再来叩山门", Color(0.92, 0.80, 0.55))
		return false
	sect_joined = true
	sect_rank = 0
	contrib += 20
	contrib_total += 20
	AssetDB.play_sfx("breakthrough", 0.05)
	toast_requested.emit("✦ 拜入凌霄宗，为外门弟子！赐见面礼贡献 20 · 任务堂可接宗门任务", Color(0.70, 0.92, 1.0))
	stats_changed.emit()
	return true


func next_rank_need() -> Dictionary:
	if not sect_joined or sect_rank + 1 >= GameData.SECT_RANKS.size():
		return {}
	return GameData.SECT_RANKS[sect_rank + 1]


func can_promote() -> bool:
	if sect_rank == 0 or sect_rank == 1:
		return false   # 内门只经外门大比前三；真传只经每 90 日的真传之争
	var nx := next_rank_need()
	return not nx.is_empty() and contrib_total >= int(nx["need"]) and realm_idx >= int(nx["realm"])


func promote() -> bool:
	if not can_promote():
		return false
	sect_rank += 1
	var gift := 120 * sect_rank
	spirit_stones += gift
	AssetDB.play_sfx("breakthrough", 0.05)
	toast_requested.emit("✦ 晋升%s！长老赐灵石 %d · 藏经阁解锁更高阶珍藏" % [sect_rank_name(), gift], Color(0.98, 0.86, 0.50))
	stats_changed.emit()
	return true


# ---- 宗门诸峰往来（接引台）
func sect_area_name(area: String) -> String:
	if area == "outer":
		return "外门"
	if area == "main":
		return "凌霄主峰"
	return String(GameData.SECT_PEAKS[area]["name"]) if GameData.SECT_PEAKS.has(area) else area


# 返回 [能否前往, 按钮文字]
func sect_portal_state(area: String) -> Array:
	if area == sect_area:
		return [false, "身在此处"]
	if area == "outer":
		return [true, "御云前往"]
	if not sect_joined or sect_rank < 1:
		return [false, "内门弟子方可登峰"]
	if area == "main":
		return [true, "御云前往"]
	if sect_peak == "":
		return [true, "择此峰 · 拜入"]
	if sect_peak == area:
		return [true, "回本峰"]
	return [false, "非本峰弟子"]


func choose_sect_peak(area: String) -> bool:
	if sect_peak != "" or sect_rank < 1 or not GameData.SECT_PEAKS.has(area):
		return false
	sect_peak = area
	AssetDB.play_sfx("breakthrough", 0.05)
	toast_requested.emit("✦ 拜入%s！分得中级洞府一座 · 可学本峰%s入门篇" % [sect_area_name(area), GameData.SECT_PEAKS[area]["art"]], Color(0.98, 0.86, 0.50))
	stats_changed.emit()
	return true


func next_period_day(period: int) -> int:
	return int(ceil(float(day) / float(period))) * period


# 杂役堂：干一日苦力，换微薄贡献与灵石
func do_sect_chore() -> void:
	if not sect_joined:
		toast_requested.emit("杂役堂执事：外人莫进，先去山门入宗。", Color(0.92, 0.80, 0.55))
		return
	if sect_rank >= 1:
		toast_requested.emit("杂役堂执事：师兄已是内门，这等粗活不敢劳烦。", Color(0.80, 0.86, 0.92))
		return
	if advance_day(1, "杂役堂劈柴挑水一日"):
		contrib += GameData.SECT_CHORE_CONTRIB
		contrib_total += GameData.SECT_CHORE_CONTRIB
		spirit_stones += GameData.SECT_CHORE_STONES
		toast_requested.emit("苦力一日：贡献 +%d · 灵石 +%d" % [GameData.SECT_CHORE_CONTRIB, GameData.SECT_CHORE_STONES], Color(0.86, 0.80, 0.62))
		stats_changed.emit()


# ================= 外门大比 =================
# 每 30 日一届；开赛当日起 3 日内可报名。八人单败淘汰（八强 → 四强 → 决赛），四强败者打季军战。
# 擂台点到为止：气血跌破一成五即判负，不会身死。前三名晋升内门。
var tourney := {}             # 本届对阵；stage: qf / sf / final / third / done
var tourney_done_cycle := -1  # 已参加过的届数（每届只能参加一次）

const TOURNEY_STAGE_NAMES := {"qf": "八强战", "sf": "四强战", "final": "决赛", "third": "季军战", "done": "已结束"}


func tourney_cycle() -> int:
	return int(floor(float(day) / float(GameData.OUTER_TOURNEY_PERIOD)))


func tourney_open_now() -> bool:
	var k := tourney_cycle()
	return k >= 1 and day - k * GameData.OUTER_TOURNEY_PERIOD < GameData.OUTER_TOURNEY_WINDOW


func tourney_next_start() -> int:
	var k := tourney_cycle()
	if tourney_open_now() and tourney_done_cycle != k:
		return day
	return (k + 1) * GameData.OUTER_TOURNEY_PERIOD


func tourney_active() -> bool:
	return not tourney.is_empty() and String(tourney.get("stage", "done")) != "done"


# 大比面板主按钮：[能否点, 文字, 动作 enter / next / wait / none]
func tourney_action() -> Array:
	if not sect_joined:
		return [false, "须先入宗", "none"]
	if tourney_active():
		return [true, "上擂台 · " + String(TOURNEY_STAGE_NAMES[tourney["stage"]]), "next"]
	if sect_rank >= 1:
		return [false, "已是内门弟子", "none"]
	if realm_idx < GameData.OUTER_TOURNEY_REALM:
		return [false, "须%s方可报名" % GameData.realm_name(GameData.OUTER_TOURNEY_REALM), "none"]
	if tourney_open_now() and tourney_done_cycle != tourney_cycle():
		return [true, "报名参赛 · 上擂台", "enter"]
	var wait := tourney_next_start() - day
	return [true, "静候 %d 日至下届开赛" % wait, "wait"]


func tourney_begin() -> void:
	var k := tourney_cycle()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("outer_tourney_%d_%s" % [k, player_name])
	var names: Array = [player_name]
	var realms: Array = [realm_idx]
	while names.size() < 8:
		var nm := String(GameData.SURNAMES[rng.randi() % GameData.SURNAMES.size()]) + String(GameData.GIVEN_NAMES[rng.randi() % GameData.GIVEN_NAMES.size()])
		if nm in names:
			continue
		names.append(nm)
		realms.append(GameData.OUTER_TOURNEY_REALM - rng.randi_range(0, 2))
	realms[rng.randi_range(4, 7)] = GameData.OUTER_TOURNEY_REALM   # 下半区必有一位与玩家同境（炼气第十层）的对手
	tourney = {"cycle": k, "names": names, "realms": realms, "stage": "qf",
		"qf_w": [], "sf_w": [], "sf_l": [], "final_w": -1, "third_w": -1, "place": 0, "seed": rng.randi()}
	tourney_done_cycle = k
	toast_requested.emit("✦ 外门大比报名！八强战对手：%s（%s）" % [names[1], GameData.realm_name(int(realms[1]))], Color(0.98, 0.86, 0.50))


# 玩家下一场的对手座位（-1 = 没有下一场）
func tourney_opponent() -> int:
	if not tourney_active():
		return -1
	match String(tourney["stage"]):
		"qf":
			return 1
		"sf":
			return int(tourney["qf_w"][1])
		"final":
			return int(tourney["sf_w"][1])
		"third":
			return int(tourney["sf_l"][1])
	return -1


# NPC 对 NPC：境界高者胜面大
func _tourney_sim(a: int, b: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(tourney["seed"]) + a * 31 + b * 7
	var ra := float(tourney["realms"][a])
	var rb := float(tourney["realms"][b])
	var p := 1.0 / (1.0 + exp(-(ra - rb) * 0.9))
	return a if rng.randf() < p else b


func tourney_record(win: bool) -> void:
	if not tourney_active():
		return
	var t := tourney
	match String(t["stage"]):
		"qf":
			t["qf_w"] = [0 if win else 1, _tourney_sim(2, 3), _tourney_sim(4, 5), _tourney_sim(6, 7)]
			if win:
				t["stage"] = "sf"
			else:
				_tourney_sim_rest()
				_tourney_finish(5)
		"sf":
			var b_w := _tourney_sim(int(t["qf_w"][2]), int(t["qf_w"][3]))
			var b_l := int(t["qf_w"][3]) if b_w == int(t["qf_w"][2]) else int(t["qf_w"][2])
			var opp := int(t["qf_w"][1])
			t["sf_w"] = [0 if win else opp, b_w]
			t["sf_l"] = [opp if win else 0, b_l]
			t["stage"] = "final" if win else "third"
		"final":
			t["final_w"] = 0 if win else int(t["sf_w"][1])
			t["third_w"] = _tourney_sim(int(t["sf_l"][0]), int(t["sf_l"][1]))
			_tourney_finish(1 if win else 2)
		"third":
			t["third_w"] = 0 if win else int(t["sf_l"][1])
			t["final_w"] = _tourney_sim(int(t["sf_w"][0]), int(t["sf_w"][1]))
			_tourney_finish(3 if win else 4)


# 玩家八强出局后，其余对阵自动打完
func _tourney_sim_rest() -> void:
	var t := tourney
	var q: Array = t["qf_w"]
	var a_w := _tourney_sim(int(q[0]), int(q[1]))
	var b_w := _tourney_sim(int(q[2]), int(q[3]))
	t["sf_w"] = [a_w, b_w]
	t["sf_l"] = [int(q[1]) if a_w == int(q[0]) else int(q[0]), int(q[3]) if b_w == int(q[2]) else int(q[2])]
	t["final_w"] = _tourney_sim(a_w, b_w)
	t["third_w"] = _tourney_sim(int(t["sf_l"][0]), int(t["sf_l"][1]))


func _tourney_finish(place: int) -> void:
	tourney["stage"] = "done"
	tourney["place"] = place
	var rw: Array = GameData.OUTER_TOURNEY_REWARDS[mini(place, 5) - 1]
	spirit_stones += int(rw[0])
	contrib += int(rw[1])
	contrib_total += int(rw[1])
	var place_txt: String = ["魁首", "第二名", "第三名", "第四名", "八强"][mini(place, 5) - 1]
	if place <= 3 and sect_rank == 0:
		sect_rank = 1
		AssetDB.play_sfx("breakthrough", 0.05)
		toast_requested.emit("✦ 外门大比%s！晋升内门弟子 —— 去讲经堂前的接引台，择一峰拜入" % place_txt, Color(0.98, 0.86, 0.50))
	else:
		toast_requested.emit("外门大比止步%s。三十日后再来。" % place_txt, Color(0.86, 0.80, 0.62))
	toast_requested.emit("大比奖赏：灵石 +%d · 贡献 +%d" % [int(rw[0]), int(rw[1])], Color(0.96, 0.84, 0.42))
	stats_changed.emit()


func refresh_sect_tasks(force := false) -> void:
	var period := int(day / 4.0)
	if not force and period == sect_task_day and not sect_tasks.is_empty():
		return
	sect_task_day = period
	var keep := []
	for t in sect_tasks:
		if t["accepted"] and not t["claimed"]:
			keep.append(t)
	sect_tasks = keep
	var r := RandomNumberGenerator.new()
	r.seed = hash("sect%d" % period)
	var used := {}
	for b in bounties:
		used[b["name"]] = true
	var guard := 0
	while sect_tasks.size() < 4 and guard < 50:
		guard += 1
		var ty: String = ["hunt", "gather", "slay", "gather"][r.randi() % 4]
		var t := {"type": ty, "accepted": false, "done": false, "claimed": false, "prog": 0, "need": 1, "stones": 0}
		if ty == "hunt":
			var n := r.randi_range(4, 9)
			t.merge({"title": "清剿黑风林妖兽", "need": n, "contrib": 24 + n * 6, "stones": 10 + n * 3,
				"desc": "林中妖兽滋扰山下凡人村落，斩杀 %d 头即可。" % n})
		elif ty == "gather":
			var g: Array = GameData.SECT_GATHER[r.randi() % GameData.SECT_GATHER.size()]
			var tpl: Dictionary = GameData.ITEMS[g[0]]
			if used.has(g[0]):
				continue
			used[g[0]] = true
			t.merge({"title": "上交%s ×%d" % [tpl["name"], g[1]], "item": g[0], "need": int(g[1]),
				"contrib": 15 + int(float(tpl["value"]) * float(g[1]) * 0.5), "desc": "丹房缺料，从乾坤袋中上交即可。"})
		else:
			var nm: String = GameData.BOUNTY_NAMES[r.randi() % GameData.BOUNTY_NAMES.size()]
			if used.has(nm):
				continue
			used[nm] = true
			var rl := clampi(realm_idx + r.randi_range(0, 2), 0, 9)
			var fac: String = ["魔道奸细", "叛宗弃徒", "血煞魔修"][r.randi() % 3]
			t.merge({"title": "缉杀%s「%s」" % [fac, nm], "name": nm, "faction": fac, "realm": rl,
				"contrib": 60 + rl * 25, "stones": 30, "desc": "此獠潜入黑风林，%s。斩之。" % GameData.realm_name(rl)})
		sect_tasks.append(t)


func active_sect_task_count() -> int:
	var n := 0
	for t in sect_tasks:
		if t["accepted"] and not t["claimed"]:
			n += 1
	return n


func accept_sect_task(i: int) -> bool:
	if not sect_joined or i < 0 or i >= sect_tasks.size() or sect_tasks[i]["accepted"]:
		return false
	if active_sect_task_count() >= 2:
		toast_requested.emit("同时最多领两件宗门任务", Color(0.92, 0.70, 0.48))
		return false
	sect_tasks[i]["accepted"] = true
	toast_requested.emit("领取宗门任务：%s" % sect_tasks[i]["title"], Color(0.70, 0.92, 1.0))
	stats_changed.emit()
	return true


func _count_in_bag(item_id: String) -> int:
	var n := 0
	for it in backpack:
		if it != null and String(it.get("id", "")) == item_id:
			n += int(it.get("count", 1))
	return n


func submit_sect_task(i: int) -> bool:
	if i < 0 or i >= sect_tasks.size():
		return false
	var t: Dictionary = sect_tasks[i]
	if not t["accepted"] or t["claimed"]:
		return false
	if t["type"] == "gather":
		var need := int(t["need"])
		if _count_in_bag(String(t["item"])) < need:
			toast_requested.emit("乾坤袋里的%s不够（%d / %d）" % [GameData.ITEMS[t["item"]]["name"], _count_in_bag(String(t["item"])), need], Color(0.92, 0.70, 0.48))
			return false
		for k in range(backpack.size()):
			if need <= 0:
				break
			var it = backpack[k]
			if it != null and String(it.get("id", "")) == String(t["item"]):
				var take := mini(need, int(it.get("count", 1)))
				need -= take
				it["count"] = int(it.get("count", 1)) - take
				if int(it["count"]) <= 0:
					backpack[k] = null
		t["done"] = true
	if not t["done"]:
		return false
	t["claimed"] = true
	contrib += int(t["contrib"])
	contrib_total += int(t["contrib"])
	spirit_stones += int(t["stones"])
	AssetDB.play_sfx("pickup", 0.05)
	toast_requested.emit("任务完成：%s · 贡献 +%d%s" % [t["title"], int(t["contrib"]), (" · 灵石 +%d" % int(t["stones"])) if int(t["stones"]) > 0 else ""], Color(0.98, 0.86, 0.50))
	inventory_changed.emit()
	stats_changed.emit()
	return true


func on_monster_killed() -> void:
	for t in sect_tasks:
		if t["type"] == "hunt" and t["accepted"] and not t["done"]:
			t["prog"] = int(t["prog"]) + 1
			if int(t["prog"]) >= int(t["need"]):
				t["done"] = true
				toast_requested.emit("宗门任务【%s】已完成 —— 回凌霄宗任务堂交付" % t["title"], Color(0.70, 0.92, 1.0))


func buy_sect_item(i: int) -> bool:
	if not sect_joined or i < 0 or i >= GameData.SECT_SHOP.size():
		return false
	var e: Dictionary = GameData.SECT_SHOP[i]
	if sect_rank < int(e["rank"]):
		toast_requested.emit("需%s方可兑换" % GameData.SECT_RANKS[int(e["rank"])]["name"], Color(0.92, 0.70, 0.48))
		return false
	var cost := int(e["cost"])
	if contrib < cost:
		toast_requested.emit("贡献不足（需 %d）" % cost, Color(0.92, 0.55, 0.45))
		return false
	var k := String(e["key"])
	if k.begins_with("cave:"):
		var tier := int(k.substr(5))
		if cave_tier >= tier:
			toast_requested.emit("已有更好的洞府", Color(0.80, 0.76, 0.68))
			return false
		cave_tier = tier
		contrib -= cost
		AssetDB.play_sfx("breakthrough", 0.05)
		toast_requested.emit("✦ 宗门赐下%s！打坐收益 ×%.1f · 返程回府即可入住" % [cave_name(), float(GameData.CAVE_TIERS[tier]["med"])], Color(0.98, 0.86, 0.50))
		stats_changed.emit()
		return true
	var it := GameData.make_sect_reward(k)
	if not add_item_to_player(it):
		toast_requested.emit("乾坤袋已满", Color(0.92, 0.55, 0.45))
		return false
	contrib -= cost
	AssetDB.play_sfx("pickup", 0.05)
	toast_requested.emit("兑得【%s】· 贡献 -%d" % [it.get("name", ""), cost], Color(0.98, 0.86, 0.50))
	inventory_changed.emit()
	stats_changed.emit()
	return true
