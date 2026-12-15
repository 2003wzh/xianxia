# 修士战力体系总表：境界、开局体质、四大法脉心法、14门手工精制术法（含三重真意）、兵器法器与凡人流斗法符箓（Autoload: GameData）
extends Node

const TILE_SIZE := 48

# 境界表（玩家与 AI 修士共用同一张表）：血蓝攻 + 护体韧性 + 破境续命火；major 为大境界（0=炼气 1=筑基），跨大境界才触发境界压制
const REALMS := [
	{"name": "炼气一层", "need_xp": 80, "hp": 105, "mp": 65, "atk": 12, "life_gain": 0, "poise": 100, "major": 0},
	{"name": "炼气二层", "need_xp": 130, "hp": 126, "mp": 78, "atk": 15, "life_gain": 6, "poise": 106, "major": 0},
	{"name": "炼气三层", "need_xp": 190, "hp": 152, "mp": 92, "atk": 19, "life_gain": 8, "poise": 112, "major": 0},
	{"name": "炼气四层", "need_xp": 270, "hp": 182, "mp": 108, "atk": 23, "life_gain": 10, "poise": 119, "major": 0},
	{"name": "炼气五层", "need_xp": 380, "hp": 218, "mp": 126, "atk": 28, "life_gain": 12, "poise": 126, "major": 0},
	{"name": "炼气六层", "need_xp": 520, "hp": 260, "mp": 146, "atk": 34, "life_gain": 14, "poise": 134, "major": 0},
	{"name": "炼气七层", "need_xp": 700, "hp": 310, "mp": 168, "atk": 41, "life_gain": 16, "poise": 142, "major": 0},
	{"name": "炼气八层", "need_xp": 940, "hp": 368, "mp": 194, "atk": 49, "life_gain": 18, "poise": 151, "major": 0},
	{"name": "炼气九层", "need_xp": 1250, "hp": 435, "mp": 225, "atk": 58, "life_gain": 20, "poise": 160, "major": 0},
	{"name": "炼气圆满", "need_xp": 1650, "hp": 520, "mp": 260, "atk": 69, "life_gain": 25, "poise": 172, "major": 0},
	{"name": "筑基初期", "need_xp": 2400, "hp": 700, "mp": 350, "atk": 94, "life_gain": 45, "poise": 240, "major": 1},
]

# ================= 战力体系 v2.1：统一境界 · 大境界压制 · 神识探查 =================
# AI 修士直接查上表取数值，再乘以下系数（AI 没有丹药/闪身博弈，攻击略打折保证玩家同阶可胜）
const AI_HP_SCALE := 1.0
const AI_ATK_SCALE := 0.85
const AI_XP_BASE := 26        # 击杀 AI 修士修为 = AI_XP_BASE + 境界序号 × AI_XP_PER_REALM
const AI_XP_PER_REALM := 12
const UPHILL_XP_BONUS := 0.25 # 每越一层额外 +25% 修为（越级斩杀重奖）

# 大境界压制：每差一个大境界，低打高伤害 ×0.5、削韧 ×0.6；高打低伤害 ×1.5、削韧 ×1.3
const SUPPRESS_DMG_DOWN := 0.5
const SUPPRESS_DMG_UP := 1.5
const SUPPRESS_POISE_DOWN := 0.6
const SUPPRESS_POISE_UP := 1.3
# 越级底牌无视压制的比例（只抵消劣势，不放大优势）
const PIERCE_TALISMAN := 1.0  # 斗法符箓：完全无视
const PIERCE_AMBUSH := 0.5    # 潜行背刺：无视一半
const PIERCE_EXECUTE := 0.5   # 破罡绝杀：无视一半

# 玩家护体韧性（被重击削空即「破防跪地」）
const PLAYER_BROKEN_STUN := 0.8
const PLAYER_POISE_TAKEN := 0.8   # 玩家承受削韧系数（调大更硬核）
const PLAYER_BROKEN_DMG_TAKEN := 1.2
const PLAYER_POISE_REGEN_DELAY := 1.6
const PLAYER_POISE_REGEN := 42.0


func realm_row(idx: int) -> Dictionary:
	return REALMS[clampi(idx, 0, REALMS.size() - 1)]


func realm_name(idx: int) -> String:
	return String(realm_row(idx)["name"])


func realm_major(idx: int) -> int:
	return int(realm_row(idx).get("major", 0))


# 读取任意战斗单位的境界序号：玩家取 GameState，AI/妖兽取自身 realm_idx；读不到返回 -1（不参与压制）
func realm_of(node: Object) -> int:
	if node == null or not is_instance_valid(node):
		return -1
	if bool(node.get("is_player")):
		return GameState.realm_idx
	var r = node.get("realm_idx")
	return int(r) if r != null else -1


func _suppress_mult(att_idx: int, vic_idx: int, down: float, up: float, pierce: float) -> float:
	if att_idx < 0 or vic_idx < 0:
		return 1.0
	var diff := realm_major(att_idx) - realm_major(vic_idx)
	if diff == 0:
		return 1.0
	if diff > 0:
		return pow(up, diff)
	return lerpf(pow(down, -diff), 1.0, clampf(pierce, 0.0, 1.0))


func realm_dmg_mult(att_idx: int, vic_idx: int, pierce := 0.0) -> float:
	return _suppress_mult(att_idx, vic_idx, SUPPRESS_DMG_DOWN, SUPPRESS_DMG_UP, pierce)


func realm_poise_mult(att_idx: int, vic_idx: int, pierce := 0.0) -> float:
	return _suppress_mult(att_idx, vic_idx, SUPPRESS_POISE_DOWN, SUPPRESS_POISE_UP, pierce)


# 神识探查：对方境界在玩家眼中的显示文字（高出一个大境界则神识探不透）
func realm_label_for_player(target_idx: int) -> String:
	if target_idx < 0:
		return ""
	if realm_major(target_idx) > realm_major(GameState.realm_idx):
		return "？？？"
	return realm_name(target_idx)


# 威胁色：低 2 层及以上灰 / 上下 1 层白 / 高 2 层黄 / 高 3 层及以上红 / 高一个大境界暗红
func realm_threat_color(target_idx: int) -> Color:
	if target_idx < 0:
		return Color(0.92, 0.90, 0.86)
	var me := GameState.realm_idx
	if realm_major(target_idx) > realm_major(me):
		return Color(0.86, 0.16, 0.20)
	var diff := target_idx - me
	if diff <= -2:
		return Color(0.58, 0.60, 0.62)
	if diff <= 1:
		return Color(0.94, 0.92, 0.88)
	if diff == 2:
		return Color(1.0, 0.82, 0.32)
	return Color(1.0, 0.36, 0.30)


func ai_kill_xp(target_idx: int) -> int:
	var base := AI_XP_BASE + maxi(0, target_idx) * AI_XP_PER_REALM
	var uphill := maxi(0, target_idx - GameState.realm_idx)
	return int(round(base * (1.0 + uphill * UPHILL_XP_BONUS)))


const RARITY_NAMES := ["凡品", "灵品", "玄品", "地品", "天品"]
const RARITY_COLORS := [
	Color(0.68, 0.68, 0.66),
	Color(0.36, 0.76, 0.60),
	Color(0.38, 0.64, 0.92),
	Color(0.76, 0.48, 0.92),
	Color(0.94, 0.74, 0.30),
]

# 四大经典修仙法脉 + 散修秘术
const SCHOOLS := {
	"taibai":   {"name": "太白剑脉", "short": "剑", "color": Color(0.54, 0.94, 0.92)},
	"chiyan":   {"name": "赤阳炎脉", "short": "炎", "color": Color(1.00, 0.46, 0.26)},
	"xuanming": {"name": "玄冥冰脉", "short": "冰", "color": Color(0.46, 0.84, 1.00)},
	"zixiao":   {"name": "紫霄雷脉", "short": "雷", "color": Color(0.78, 0.56, 1.00)},
	"rogue":    {"name": "散修秘术", "short": "秘", "color": Color(0.56, 0.90, 0.66)},
}

# 一命随机先天体质（赋予每局独特底色，不卡死任何流派）
const CONSTITUTIONS := [
	{"id": "sword_heart", "name": "太白剑心", "school": "taibai", "desc": "蓄力耗时 -15%，长剑与飞剑暴击率 +8%"},
	{"id": "yang_body",   "name": "纯阳烈体", "school": "chiyan", "desc": "气血上限 +12%，灼焚与爆炎伤害 +20%"},
	{"id": "frost_bone",  "name": "玄冥冰骨", "school": "xuanming", "desc": "受寒减速免疫，对冰封目标碎冰增伤 +25%"},
	{"id": "thunder_vein","name": "紫霄雷脉", "school": "zixiao", "desc": "移动速度 +8%，灵力自然恢复 +30%"},
	{"id": "crafty_soul", "name": "玄机灵体", "school": "rogue",  "desc": "符箓威力 +25%，闪身冷却缩短 15%"},
]

# ================= 支柱一：四大法脉核心心法（改写底层战斗机制，非堆数值！） =================
# ================= 遁法（M2）：决定遁速 —— 舆图赶路的天数，与战斗中的身法 =================
# bonus = 遁速加成；move = 战斗移速加成；dash = 闪身距离加成（三重逐级）
const DUN_METHODS := {
	"dn_qingshen": {
		"name": "轻身术", "tag": "凡", "color": Color(0.55, 0.52, 0.46), "rarity": 0, "value": 40,
		"bonus": [0.10, 0.15, 0.20], "move": [0.03, 0.05, 0.07], "dash": [0.0, 0.06, 0.12],
		"short_rule": "凡俗轻功 · 踏草而行",
		"tiers": ["【一重】遁速 +10%，战斗移速 +3%。", "【二重】遁速 +15%，移速 +5%，闪身距离 +6%。", "【三重】遁速 +20%，移速 +7%，闪身距离 +12%。"],
	},
	"dn_yufeng": {
		"name": "御风诀", "tag": "风", "color": Color(0.36, 0.66, 0.58), "rarity": 1, "value": 220,
		"bonus": [0.25, 0.35, 0.45], "move": [0.06, 0.09, 0.12], "dash": [0.20, 0.30, 0.40],
		"short_rule": "乘风而行 · 闪身更远",
		"tiers": ["【一重】遁速 +25%，移速 +6%，闪身距离 +20%。", "【二重·顺风】遁速 +35%；闪身后 1 秒内移速再 +30%。", "【三重·风行】遁速 +45%，闪身距离 +40%，闪身冷却 -20%。"],
	},
	"dn_tuxing": {
		"name": "土行遁法", "tag": "土", "color": Color(0.66, 0.52, 0.30), "rarity": 2, "value": 360,
		"bonus": [0.15, 0.22, 0.30], "move": [0.03, 0.05, 0.07], "dash": [0.0, 0.05, 0.10],
		"short_rule": "遁入地中 · 闪身隐形",
		"tiers": ["【一重】遁速 +15%；闪身遁入地下隐身 0.8 秒（6 秒一次）。", "【二重】遁速 +22%；遁地隐身延至 1.2 秒。", "【三重·地脉】遁速 +30%；遁地 1.6 秒，并触发「破招」：下一剑必暴破防。"],
	},
	"dn_xueying": {
		"name": "血影遁", "tag": "血", "color": Color(0.70, 0.18, 0.16), "rarity": 2, "value": 380,
		"bonus": [0.20, 0.30, 0.40], "move": [0.05, 0.07, 0.09], "dash": [0.10, 0.15, 0.20],
		"short_rule": "燃血化影 · 连闪不绝",
		"tiers": ["【一重】遁速 +20%；闪身冷却 -30%，每次闪身耗 2% 气血。", "【二重】遁速 +30%；闪身冷却 -40%。", "【三重·血影】遁速 +40%；闪身冷却 -50%，穿过敌人留下血痕伤害。"],
	},
	"dn_zidian": {
		"name": "紫电雷遁", "tag": "雷", "color": Color(0.56, 0.40, 0.86), "rarity": 3, "value": 720,
		"bonus": [0.40, 0.55, 0.70], "move": [0.08, 0.10, 0.12], "dash": [0.25, 0.30, 0.35],
		"short_rule": "化身雷光 · 所过皆焦",
		"tiers": ["【一重】遁速 +40%，移速 +8%，闪身距离 +25%。", "【二重】遁速 +55%；闪身路径上的敌人遭雷击。", "【三重·雷光】遁速 +70%；雷击加倍并附带麻痹。"],
	},
}

# 舆图地点：距离（里），赶路天数 = ⌈距离 ÷ 遁速⌉
const LOCATIONS := {
	"heifeng": {"name": "黑风林", "dist": 700, "kind": "raid", "pos": Vector2(0.80, 0.63), "art": "ui/ill_heifeng.png",
		"risk": "凶险：炼气一至六层", "yield": "产出：功法玉简 · 遁法残卷 · 血灵芝 · 妖丹 · 法宝",
		"desc": "古松蔽日、溪谷纵横，中央石坛有啸月狼王盘踞，常有各派散修与血煞魔修入内火拼夺宝。身死则一切归零，务必在煞气合围前撤离。"},
	"qingyang": {"name": "青阳城", "dist": 420, "kind": "city", "pos": Vector2(0.56, 0.25), "art": "ui/ill_city.png",
		"risk": "安稳：城内禁斗", "yield": "万宝楼 · 悬赏榜 · 牙行",
		"desc": "东洲散修聚集的仙城。万宝楼收购险地所得、出售凡品丹符；悬赏榜可接取追杀；牙行明码标价出售洞府。好货却轮不到散修 —— 真正的精品都在各大宗门手里。"},
	"lingxiao": {"name": "凌霄宗", "dist": 1050, "kind": "sect", "pos": Vector2(0.82, 0.13), "art": "ui/ill_sect.png",
		"risk": "清净：宗门禁地", "yield": "宗门任务 · 贡献兑换 · 上乘功法法宝",
		"desc": "东洲正道大宗，山门立于云海之上。入门后可接宗门任务攒贡献，换取散修求而不得的上乘功法、遁法与法宝。山高路远，筑基之后御剑方能往来自如。"},
}
const HOME_POS := Vector2(0.15, 0.50)

# 灵脉洞府五阶（蓝图 M2）：打坐倍率 / 每旬返还命火 / 解锁设施
const CAVE_TIERS := [
	{"name": "荒山破屋", "price": 0, "med": 1.0, "life_back": 0, "unlock": "打坐蒲团 · 储物木箱", "how": "开局落脚"},
	{"name": "翠竹小筑", "price": 680, "med": 1.3, "life_back": 0, "unlock": "聚灵药圃（2 垄）· 凡火丹炉", "how": "牙行购置"},
	{"name": "青石丹院", "price": 1800, "med": 1.7, "life_back": 1, "unlock": "药圃 4 垄 · 地火丹房 · 炼器洗炼台", "how": "牙行购置"},
	{"name": "灵峰洞天", "price": -1, "med": 2.3, "life_back": 2, "unlock": "药圃 6 垄 · 护山聚灵阵 · 灵兽栏", "how": "需宗门声望"},
	{"name": "紫府仙宫", "price": -1, "med": 3.2, "life_back": 5, "unlock": "极品器丹双炉 · 灵眼泉 · 金丹护法大阵", "how": "筑基后期 · 夺脉"},
]

# 凌霄宗：身份阶梯（累计贡献 + 境界）/ 任务上交物 / 藏经阁兑换（精品都在这里）
const SECT_JOIN_REALM := 1 # 炼气二层方可入门
const SECT_RANKS := [
	{"name": "外门弟子", "need": 0, "realm": 0},
	{"name": "内门弟子", "need": 300, "realm": 4},
	{"name": "真传弟子", "need": 1000, "realm": 10},
]
const SECT_GATHER := [["herb_qing", 3], ["herb_xuezhi", 1], ["mat_yaodan", 2], ["mat_langpi", 2], ["herb_shen", 1], ["mat_lingjing", 1]]
# 凌霄宗十一次峰（按统一模板搭建，只换主色 / 地砖 / 地标 / 峰主）。详见 docs/宗门设定.md
# col：主色（弟子服色、面板）；amb：环境光；frames：地标帧数；fly：飘浮光点颜色
const SECT_PEAK_ORDER := ["qinglian", "zixiao", "shuangtian", "liuyun", "tianyan", "danxia", "zhuxing", "panshi", "xuanming", "feihong", "guanxing"]
const SECT_PEAKS := {
	"qinglian": {"name": "青莲峰", "art": "《青莲剑典》", "theme": "剑域", "frames": 6,
		"col": Color(0.52, 0.90, 0.66), "amb": Color(0.95, 1.0, 0.96), "fly": Color(0.70, 1.0, 0.78),
		"master": ["剑在心中，莲在剑中。", "入我青莲，先磨三年剑心。"],
		"gossip": ["听说峰主年轻时一剑开过莲台。", "青莲剑域练到深处，周身三丈尽是剑气。"]},
	"zixiao": {"name": "紫霄峰", "art": "《紫霄雷经》", "theme": "雷法", "frames": 6,
		"col": Color(0.74, 0.58, 1.0), "amb": Color(0.88, 0.85, 1.0), "fly": Color(0.80, 0.66, 1.0),
		"master": ["雷霆之下，万邪辟易。", "引雷入体，九死一生，可敢？"],
		"gossip": ["峰顶雷塔每夜都要挨上几道天雷。", "上回有师兄引雷失手，头发到现在还竖着。"]},
	"shuangtian": {"name": "霜天峰", "art": "《霜天印典》", "theme": "冰封", "frames": 6,
		"col": Color(0.76, 0.90, 1.0), "amb": Color(0.90, 0.95, 1.04), "fly": Color(0.86, 0.96, 1.0),
		"master": ["心静如冰，方能封天。", "霜天峰不收心浮气躁之人。"],
		"gossip": ["冰宫里那座塔，据说封着一头上古冰蛟。", "灵泉是峰上唯一不结冰的水。"]},
	"liuyun": {"name": "流云峰", "art": "《流云遁经》", "theme": "遁术", "frames": 6,
		"col": Color(0.60, 0.84, 1.0), "amb": Color(0.96, 0.99, 1.03), "fly": Color(0.80, 0.94, 1.0),
		"master": ["来去如风，方是逍遥。", "打不过？那就跑得过。"],
		"gossip": ["索桥那头的云台，只有遁术入门才走得过去。", "峰主一步十丈，谁也没见过他全力。"]},
	"tianyan": {"name": "天衍峰", "art": "《天衍阵录》", "theme": "阵法", "frames": 6,
		"col": Color(0.96, 0.82, 0.44), "amb": Color(1.0, 0.97, 0.88), "fly": Color(1.0, 0.90, 0.56),
		"master": ["一阵可抵千军。", "阵道，在算不在力。"],
		"gossip": ["峰顶金阵三百年没停过转。", "有人在阵里迷了七天，出来瘦了一圈。"]},
	"danxia": {"name": "丹霞峰", "art": "《丹霞火经》", "theme": "丹道", "frames": 8,
		"col": Color(1.0, 0.56, 0.40), "amb": Color(1.02, 0.93, 0.86), "fly": Color(1.0, 0.70, 0.42),
		"master": ["控火如控心。", "带灵焰来见我，老夫自会另眼相看。"],
		"gossip": ["丹炉底下连着地火，炉火千年不灭。", "上月又炸了一座炉，执事殿正追着要赔。"]},
	"zhuxing": {"name": "铸星峰", "art": "《铸星器典》", "theme": "器道", "frames": 6,
		"col": Color(0.80, 0.86, 0.98), "amb": Color(0.90, 0.92, 1.0), "fly": Color(0.86, 0.92, 1.0),
		"master": ["百炼方成器。", "有好矿？拿来瞧瞧。"],
		"gossip": ["星铸炉里炼过一块天外陨铁。", "峰主打铁的声音，十里外都听得见。"]},
	"panshi": {"name": "磐石峰", "art": "《不动金身经》", "theme": "炼体", "frames": 1,
		"col": Color(0.86, 0.66, 0.42), "amb": Color(1.0, 0.95, 0.88), "fly": Color(1.0, 0.86, 0.56),
		"master": ["身如磐石，心自不动。", "先挨我三拳，再谈拜师。"],
		"gossip": ["那尊石像是开山祖师用一双手凿出来的。", "磐石峰弟子吃饭都比别峰多三碗。"]},
	"xuanming": {"name": "玄冥峰", "art": "《玄冥魂典》", "theme": "神魂", "frames": 6,
		"col": Color(0.46, 0.60, 1.0), "amb": Color(0.80, 0.85, 1.0), "fly": Color(0.56, 0.72, 1.0),
		"master": ["神魂不灭，道途不绝。", "你的魂火……有点意思。"],
		"gossip": ["鬼火塔的灯，据说是历代弟子的魂灯。", "夜里别独自去后山，会听见有人叫你名字。"]},
	"feihong": {"name": "飞鸿峰", "art": "《飞鸿剑经》", "theme": "飞剑", "frames": 6,
		"col": Color(0.90, 0.94, 1.0), "amb": Color(0.98, 0.99, 1.03), "fly": Color(0.94, 0.97, 1.0),
		"master": ["剑出如鸿，一去千里。", "剑林里的剑，每一柄都有主。"],
		"gossip": ["剑林插着历代弟子的佩剑。", "峰主的飞剑能绕凌霄峰飞三圈再回来。"]},
	"guanxing": {"name": "观星峰", "art": "《观星推衍录》", "theme": "天机", "frames": 6,
		"col": Color(0.58, 0.62, 0.96), "amb": Color(0.82, 0.84, 1.0), "fly": Color(0.74, 0.78, 1.0),
		"master": ["天机不可尽泄。", "我算到你今日会来。"],
		"gossip": ["观星台的浑天仪，据说能算出人的死期。", "峰主从不赌钱，赢得太多没人跟他玩了。"]},
}
const OUTER_TOURNEY_PERIOD := 30   # 外门大比：每 30 日一开
const OUTER_TOURNEY_REALM := 9     # 炼气第十层（游戏内称「炼气圆满」）方可报名
const OUTER_TOURNEY_WINDOW := 3    # 开赛当日起 3 日内可报名
const OUTER_TOURNEY_YIELD := 0.15  # 擂台点到为止：气血跌破一成五判负
# 名次奖赏 [灵石, 贡献]：魁首 / 第二 / 第三 / 第四 / 八强
const OUTER_TOURNEY_REWARDS := [[300, 100], [200, 60], [150, 40], [60, 20], [20, 10]]
const ZHENCHUAN_PERIOD := 90       # 各峰每 90 日推举一名真传
const SECT_CHORE_CONTRIB := 6      # 杂役一日：贡献
const SECT_CHORE_STONES := 4       # 杂役一日：灵石
const SECT_SHOP := [
	{"key": "item:pill_xuming", "cost": 40, "rank": 0},
	{"key": "item:talisman_thunder", "cost": 30, "rank": 0},
	{"key": "item:pill_baozou", "cost": 35, "rank": 0},
	{"key": "dun:dn_tuxing", "cost": 120, "rank": 0},
	{"key": "dun:dn_xueying", "cost": 160, "rank": 0},
	{"key": "mind:xf_zixiao", "cost": 200, "rank": 0},
	{"key": "item:wp_gengjin", "cost": 220, "rank": 1},
	{"key": "dun:dn_zidian", "cost": 320, "rank": 1},
	{"key": "skill:sk_qinglian", "cost": 280, "rank": 1},
	{"key": "skill:sk_tianjie", "cost": 280, "rank": 1},
	{"key": "item:fb_zijin", "cost": 300, "rank": 1},
	{"key": "cave:3", "cost": 900, "rank": 1},
	{"key": "skill:sk_shuangtian", "cost": 300, "rank": 2},
	{"key": "item:fb_feidao", "cost": 420, "rank": 2},
	{"key": "item:mf_ranshou", "cost": 460, "rank": 2},
]

# 万宝楼货架：只有凡品（好货在宗门）
const MARKET_GOODS := ["pill_huiyuan", "pill_juqi", "talisman_vajra", "talisman_stealth", "talisman_poison", "talisman_escape", "dun:dn_qingshen", "dun:dn_yufeng"]

const BOUNTY_NAMES := ["厉千魂", "赵无极", "钱不二", "孙阴鹫", "韩血衣", "马屠", "苟三刀", "柳残月", "白骨生", "魏老鬼"]
const BOUNTY_FACTIONS := ["血煞魔修", "劫道散修", "叛宗弃徒", "采花淫贼", "毒宗余孽"]

const MIND_METHODS := {
	"xf_taibai": {
		"id": "xf_taibai", "name": "《太白剑心诀》", "school": "taibai", "icon": "k-feijian.png", "rarity": 2, "value": 160,
		"short_rule": "剑印叠层 · 闪身剑影 · 引爆回灵",
		"tiers": [
			"【一重】长剑/飞剑普攻命中自动叠 1 层「剑印」(上限5层)；引爆每层剑印回复 5 点灵力。",
			"【二重·剑影】右键闪身在起点留下一道剑光斩击周围敌人并叠 1 层剑印；剑印增伤 +18%。",
			"【三重·剑心】叠满 5 层剑印时自动释放一柄追踪穿心剑，且剑脉术法冷却缩减 20%。",
		],
	},
	"xf_xuesha": {
		"id": "xf_xuesha", "name": "《血煞燃魂经》", "school": "chiyan", "icon": "k-lihuo.png", "rarity": 2, "value": 175,
		"short_rule": "灼焚爆炎 · 残血狂暴 · 饮血续航",
		"tiers": [
			"【一重】所有近战与火系命中附带「灼焚」(3秒烧血)；蓄力重击命中灼焚目标触发「爆炎」炸裂！",
			"【二重·血狂】气血低于 65% 时攻速 +22%、攻击 +15%，并获得 12% 普攻饮血。",
			"【三重·燃魂】爆炎炸裂半径扩大 40% 且瞬间回复 8% 最大气血，刀口舔血越战越勇！",
		],
	},
	"xf_xuanming": {
		"id": "xf_xuanming", "name": "《玄冥凝霜典》", "school": "xuanming", "icon": "k-hanbing.png", "rarity": 2, "value": 165,
		"short_rule": "护体冰甲 · 碎冰破盾 · 冰雕控杀",
		"tiers": [
			"【一重】冰脉技与寒霜兵器叠 3 层寒霜直接将敌「冰封」成冰雕 1.6 秒；重击碎冰造成 +45% 额外真伤。",
			"【二重·冰甲】右键闪身凝结 24 点「玄冥冰甲」，冰甲受击破碎时瞬间冰冻周围近身敌人！",
			"【三重·极寒】碎冰爆裂向四周溅射 4 枚穿刺冰棱并令目标护体灵罡额外削减 35%。",
		],
	},
	"xf_zixiao": {
		"id": "xf_zixiao", "name": "《紫霄引雷诀》", "school": "zixiao", "icon": "k-leizhang.png", "rarity": 2, "value": 170,
		"short_rule": "移步蓄雷 · 链雷弹射 · 极速破罡",
		"tiers": [
			"【一重】移动与闪身积攒「蓄雷」；满蓄后下一次普攻或术法必降一道紫霄链雷并挂「引雷印」。",
			"【二重·奔电】引雷印目标受到雷击时，连锁电弧弹射次数 +2 且自身移速提升 18%（持续 2.5 秒）。",
			"【三重·劫威】蓄雷速度翻倍，落雷命中直接对目标造成额外 28 点护体灵罡破防！",
		],
	},
}

# 绝技随主修开放。阵心固定于起手位置，半径与伤害判定均使用世界坐标。
const MIND_ARTS := {
	"xf_taibai": {
		"name": "剑开天门", "mp": 24, "cd": 16.0, "radius": 300.0,
		"desc": "三轮剑雨各叠一层剑印，巨剑落地收势。可接万剑归宗引爆。",
	},
	"xf_xuesha": {
		"name": "焚天血凰", "mp": 24, "cd": 16.0, "radius": 280.0,
		"desc": "火浪灼焚群敌，血凰回卷。击中灼焚目标回复气血，最多三次。",
	},
	"xf_xuanming": {
		"name": "千山暮雪", "mp": 24, "cd": 16.0, "radius": 288.0,
		"desc": "冰棱封住阵中群敌，随后震碎冰封，造成额外伤害。",
	},
	"xf_zixiao": {
		"name": "九霄雷狱", "mp": 24, "cd": 16.0, "radius": 312.0,
		"desc": "三重天雷追击阵中群敌，引雷印额外削罡，末雷命中蓄雷。",
	},
}

# ================= 支柱三：14 门手工精制法脉术法（每门含专属特效、机制联动与三重真意！） =================
const SKILLS := {
	# -------- 太白剑脉（剑印叠层 & 万剑引爆 & 青莲剑域） --------
	"sk_fenghua": {
		"id": "sk_fenghua", "name": "《分光化影剑》", "school": "taibai", "icon": "k-feijian.png", "rarity": 1, "value": 85,
		"mp": 12, "cd": 2.4, "range": 340.0, "role": "叠印起手",
		"desc": "身侧瞬生数道青光分影剑，锁定向前穿刺齐射，每剑为目标叠加 1 层「剑印」。",
		"tiers": [
			"一重：幻化 3 道穿刺分影剑齐射，每剑造成 68% 剑伤并叠 1 层剑印。",
			"二重·剑影重重：分影剑增至 5 道，穿透所有沿途敌人且飞行速度更快。",
			"三重·分光绝影：若命中已带 3 层以上剑印的目标，立即返还 40% 冷却并追加 1 层剑印。",
		],
	},
	"sk_wanjian": {
		"id": "sk_wanjian", "name": "《万剑归宗·引》", "school": "taibai", "icon": "k-bairen.png", "rarity": 2, "value": 145,
		"mp": 20, "cd": 4.2, "range": 400.0, "role": "剑印爆发",
		"desc": "掐剑诀引动全场敌人的全部「剑印」——每层剑印化作实质飞剑从天贯下穿心斩杀！（若无剑印则在前方降下 3 柄剑雨）",
		"tiers": [
			"一重：每层剑印化作 1 柄天降飞剑穿刺，单剑 82% 威力并高额削韧。",
			"二重·万剑穿心：引爆 3 层以上剑印必暴击，且对周身范围造成剑气震荡。",
			"三重·归宗返元：天降飞剑落地后化作青光回旋剑返还，每引爆 1 层额外回复 6 点灵力。",
		],
	},
	"sk_qinglian": {
		"id": "sk_qinglian", "name": "《青莲剑域》", "school": "taibai", "icon": "k-jinmang.png", "rarity": 3, "value": 210,
		"mp": 26, "cd": 8.5, "range": 135.0, "role": "领域控场",
		"desc": "脚下绽放水墨青莲剑阵（持续 5 秒），阵内定时剑气破土叠剑印，身处阵中攻速与回灵暴涨、闪身几乎零冷却！",
		"tiers": [
			"一重：展开半径 128px 青莲剑域 5 秒，每 0.65s 升起剑柱刺伤并叠 1 层剑印。",
			"二重·莲华极影：立于剑域内攻速 +28%，右键闪身冷却缩至 0.18 秒！",
			"三重·青莲怒放：剑域结束时自动绽放绝杀剑浪，引爆阵内一切剑印！",
		],
	},

	# -------- 赤阳炎脉（灼焚焦土 & 业火冲阵 & 霸体护罡） --------
	"sk_fenshan": {
		"id": "sk_fenshan", "name": "《焚山裂地斩》", "school": "chiyan", "icon": "k-dilie.png", "rarity": 1, "value": 95,
		"mp": 15, "cd": 3.0, "range": 230.0, "role": "地裂灼焚",
		"desc": "重劈撕开一条燃烧的熔岩地裂（残留 3.8 秒焦土火径），重创击退沿途敌人并挂满「灼焚」。",
		"tiers": [
			"一重：撕开 210px 灼热熔岩地裂，命中造成 155% 炎伤并附带 4 秒灼焚。",
			"二重·裂岳余烬：熔岩裂痕加宽且每 0.55s 喷发烈焰烧伤踏入敌人，高额破防。",
			"三重·地火焚天：命中已灼焚的敌人立即在其脚下引爆「爆炎」连环轰炸！",
		],
	},
	"sk_yehuo": {
		"id": "sk_yehuo", "name": "《业火红莲步》", "school": "chiyan", "icon": "k-lihuo.png", "rarity": 2, "value": 140,
		"mp": 16, "cd": 3.4, "range": 210.0, "role": "火径突进",
		"desc": "化作赤焰残影高速冲锋 200px，沿途留下一排业火火墙，并在落点强行引爆周围一切「灼焚」目标！",
		"tiers": [
			"一重：无敌烈焰冲阵留 3 段火墙，终点引爆周围灼焚造成 135% 范围炎爆。",
			"二重·红莲炽焰：冲锋沿途直接给穿过敌人挂灼焚，落地立即引爆形成自闭环！",
			"三重·浴火重生：每引爆 1 名灼焚目标回复 10 点气血并缩短冷却 0.6 秒。",
		],
	},
	"sk_chiyan_gang": {
		"id": "sk_chiyan_gang", "name": "《赤炎护心罡》", "school": "chiyan", "icon": "k-yanjia.png", "rarity": 2, "value": 155,
		"mp": 22, "cd": 7.8, "range": 96.0, "role": "霸体反伤",
		"desc": "引烈焰缠身 6 秒，获得护盾与免硬直霸体，周身炽焰持续灼烧近敌，受击时爆出火浪反击！",
		"tiers": [
			"一重：获得 35 点赤炎护盾 + 6 秒霸体，每 0.5s 灼烧近身 92px 内敌人。",
			"二重·烈火反噬：护罡存续期间受击立即炸出 115px 震退火环并挂灼焚。",
			"三重·焚血金刚：护盾增至 60 点，护罡期间普攻全部附带炎刃爆伤！",
		],
	},

	# -------- 玄冥冰脉（破土冰锥 & 寒雾拉扯 & 碎冰处决） --------
	"sk_bingci": {
		"id": "sk_bingci", "name": "《玄冰刺骨阵》", "school": "xuanming", "icon": "k-hanbing.png", "rarity": 1, "value": 90,
		"mp": 14, "cd": 2.8, "range": 240.0, "role": "叠霜冰刺",
		"desc": "前方扇形霜纹瞬间凝结，破土刺出一排锋利像素冰锥，击退敌人并一口气叠加 2 层「寒霜」。",
		"tiers": [
			"一重：前方扇形破土升起 5 道玄冰刺，造成 125% 冰伤并叠 2 层寒霜。",
			"二重·寒彻骨髓：冰锥增至 7 道且范围扩大，命中已带寒霜目标直接冰封！",
			"三重·极冰连刺：冰锥碎裂后留下一片 2.5 秒冻土持续减速追兵。",
		],
	},
	"sk_hanwu": {
		"id": "sk_hanwu", "name": "《沧澜寒雾诀》", "school": "xuanming", "icon": "k-shuimu.png", "rarity": 2, "value": 130,
		"mp": 15, "cd": 4.0, "range": 140.0, "role": "后跃控场",
		"desc": "轻功向后飘逸跃退脱离包围，同时在原位炸开一片 4.5 秒玄冰寒雾，雾中敌人持续减速叠霜直至冰封！",
		"tiers": [
			"一重：无敌后撤 125px 并留下半径 96px 寒雾 4.5 秒，每 0.7s 叠 1 层寒霜。",
			"二重·雾隐冰心：后撤瞬间获得 22 点玄冥冰甲，雾内敌人破防韧性持续流失。",
			"三重·沧澜冻域：寒雾结束时轰然冻结雾内所有敌人 1.8 秒！",
		],
	},
	"sk_shuangtian": {
		"id": "sk_shuangtian", "name": "《霜天绝灭印》", "school": "xuanming", "icon": "k-yinzhang.png", "rarity": 3, "value": 200,
		"mp": 24, "cd": 5.2, "range": 360.0, "role": "碎冰处决",
		"desc": "朝前方强敌降下一枚巨型玄冰法印——若目标处于「冰封」状态，触发 2.2 倍【碎冰绝杀】并向四周飞溅 6 枚追踪冰棱！",
		"tiers": [
			"一重：轰落半径 76px 玄冰印造成 175% 冰伤；命中冰雕触发双倍碎冰与 6 枚冰棱！",
			"二重·冰棱追魂：飞溅冰棱增至 8 枚并自带穿透与叠霜，清群极爽。",
			"三重·绝灭寒潮：碎冰处决直接刷新《沧澜寒雾诀》与闪身冷却！",
		],
	},

	# -------- 紫霄雷脉（瞬雷穿阵 & 九霄天劫 & 普攻雷化） --------
	"sk_suodi": {
		"id": "sk_suodi", "name": "《缩地惊雷步》", "school": "zixiao", "icon": "k-gengjin.png", "rarity": 1, "value": 95,
		"mp": 14, "cd": 2.8, "range": 220.0, "role": "瞬雷挂印",
		"desc": "身化紫白锯齿雷光瞬间穿透前方 210px 敌阵，路径留存电弧并为所有穿过目标打上「引雷印」。",
		"tiers": [
			"一重：化雷突进 210px 造成 130% 雷伤并挂 6 秒「引雷印」，全程无敌。",
			"二重·雷影双闪：命中目标后 2.2 秒内可免费二段折返雷步或立回 10 点灵力。",
			"三重·霹雳穿心：路径上额外拉出连锁电弧电击周围 120px 内所有敌人！",
		],
	},
	"sk_tianjie": {
		"id": "sk_tianjie", "name": "《九霄天劫雷》", "school": "zixiao", "icon": "k-leizhang.png", "rarity": 3, "value": 195,
		"mp": 24, "cd": 5.0, "range": 380.0, "role": "天雷引爆",
		"desc": "引动九霄雷云，向视野内所有带「引雷印」的敌人同时劈落粗壮紫白锯齿天雷柱并焦裂大地！（无印记则劈向前方最强目标）",
		"tiers": [
			"一重：对全部引雷印目标劈落天劫雷（190% 雷伤 + 超强破防削韧）并留下焦黑雷坑。",
			"二重·连环天劫：若天雷击杀或破防任意敌人，立即在周围随机追加 2 道天劫雷！",
			"三重·紫霄灭世：天雷落地后在所有受击目标间额外拉出一轮全域连锁闪电网！",
		],
	},
	"sk_benlei": {
		"id": "sk_benlei", "name": "《奔雷剑影诀》", "school": "zixiao", "icon": "k-zhaixing.png", "rarity": 2, "value": 150,
		"mp": 20, "cd": 7.5, "range": 180.0, "role": "普攻雷化",
		"desc": "引紫霄神雷入体 6 秒，攻速大涨，期间每次普攻与飞剑命中都会在敌群间自动弹射锯齿连锁闪电！",
		"tiers": [
			"一重：6 秒内攻速 +20%，每次普攻/飞剑命中触发弹射 2 次的连锁电弧（52% 雷伤）。",
			"二重·电光火石：持续增至 7.5 秒，连锁电弧增至 3 次并概率附带「引雷印」。",
			"三重·雷霆万钧：状态开启瞬间向四周释放一圈雷暴震退敌人，期间所有雷弧必削韧！",
		],
	},

	# -------- 散修保命秘术（服务黑风林搜打撤） --------
	"sk_huichun": {
		"id": "sk_huichun", "name": "《青玉回春阵》", "school": "rogue", "icon": "k-huichun.png", "rarity": 1, "value": 85,
		"mp": 22, "cd": 8.0, "range": 0.0, "role": "回血驱散",
		"desc": "引青木灵气化作玉环抚身，瞬间回复大量气血并净化寒霜与灼焚，同时震退贴身追兵。",
		"tiers": [
			"一重：瞬间回复 34% 最大气血，驱散负面状态并震退 88px 内敌人。",
			"二重·生生不息：额外在 4 秒内持续缓回 18% 气血，并小幅回复护体韧性。",
			"三重·枯木逢春：受濒死重创时若此术未冷却，回血量提升 40% 并获 1 秒无敌！",
		],
	},
	"sk_dunying": {
		"id": "sk_dunying", "name": "《敛息遁影术》", "school": "rogue", "icon": "k-tengfu.png", "rarity": 2, "value": 125,
		"mp": 16, "cd": 6.5, "range": 0.0, "role": "隐身暗袭",
		"desc": "原地化作一团水墨青烟，哪怕不在草丛也能强行进入 3.2 秒隐匿状态——甩脱魔修追杀，或反手打出 2.2 倍破隐背刺！",
		"tiers": [
			"一重：强制隐匿 3.2 秒，移速 +20%，破隐第一击触发 2.2 倍必暴暗袭！",
			"二重·影杀无踪：隐匿时间延至 4.2 秒，破隐暗袭额外附带超强破防。",
			"三重·杀意遁逃：破隐暗袭若击杀或破防目标，立即返还 50% 冷却！",
		],
	},
}

# ================= 支柱二 & 支柱四：兵器法器、凡人流斗法符箓、丹药与灵材 =================
const ITEMS := {
	# 兵器法器（长剑 / 重刀 / 飞剑三系深度差异化）
	"wp_taomu": {
		"name": "青锋铁剑", "kind": "weapon", "wtype": "sword", "icon": "i-sword2.png", "rarity": 0,
		"atk": 10, "speed": 1.06, "poise_dmg": 22, "tint": Color(0.84, 0.95, 1.0), "value": 25,
		"desc": "【长剑】敏捷三段连斩接突刺；按住左键蓄力「惊鸿穿云刺」，穿透突进高破防。"
	},
	"wp_hanshuang": {
		"name": "寒霜凝玉剑", "kind": "weapon", "wtype": "sword", "icon": "w-hanshuang.png", "rarity": 2,
		"atk": 17, "speed": 1.12, "poise_dmg": 26, "school": "xuanming", "chill": true, "tint": Color(0.46, 0.88, 1.0), "value": 145,
		"desc": "【长剑 · 玄冥】剑锋凝霜，普攻自动叠「寒霜」减速，叠满 3 层直接冰封敌修！"
	},
	"wp_chiyan": {
		"name": "赤炎斩妖刀", "kind": "weapon", "wtype": "blade", "icon": "w-chiyan.png", "rarity": 2,
		"atk": 23, "speed": 0.92, "poise_dmg": 40, "school": "chiyan", "burn": true, "tint": Color(1.0, 0.48, 0.24), "value": 160,
		"desc": "【重刀 · 赤阳】宽幅重劈附带「灼焚」烧血；长按蓄力「烈焰断岳旋」，霸体 360° 引爆灼焚！"
	},
	"wp_gengjin": {
		"name": "太白庚金剑", "kind": "weapon", "wtype": "sword", "icon": "w-gengjin.png", "rarity": 3,
		"atk": 26, "speed": 1.16, "poise_dmg": 34, "school": "taibai", "crit_bonus": 0.18, "tint": Color(1.0, 0.90, 0.48), "value": 270,
		"desc": "【长剑 · 太白】古修佩剑，暴击率+18%，普攻额外叠剑印，蓄力惊鸿刺破罡一击必杀。"
	},
	"wp_xueyin": {
		"name": "血饮狂刀", "kind": "weapon", "wtype": "blade", "icon": "w-xueyin.png", "rarity": 3,
		"atk": 30, "speed": 0.90, "poise_dmg": 46, "school": "chiyan", "lifesteal": 0.16, "burn": true, "tint": Color(0.96, 0.22, 0.30), "value": 300,
		"desc": "【重刀 · 血煞】魔修凶兵，每一刀皆可饮血 16% 并挂灼焚，蓄力旋斩以伤换命反杀围攻。"
	},
	"wp_liuguang": {
		"name": "流光御剑", "kind": "weapon", "wtype": "flying", "icon": "w-liuguang.png", "rarity": 2,
		"atk": 16, "speed": 1.06, "poise_dmg": 22, "school": "taibai", "tint": Color(0.56, 0.94, 0.96), "value": 185,
		"desc": "【飞剑 · 太白】肩后悬空护体；普攻弧线穿透回旋双段穿心、三段三剑齐发，蓄力三剑贯日！"
	},

	# 凡人流斗法符箓（0灵力瞬发、消耗品底牌，拖进快捷栏随手砸人保命！）
	"talisman_vajra": {
		"name": "金刚护体符", "kind": "consumable", "sub": "shield_vajra", "amount": 75,
		"icon": "i-jlf.png", "rarity": 1, "stack": 5, "value": 32,
		"desc": "【斗法符箓 · 0灵力瞬发】瞬间凝结 75 点金光金刚罩（持续 7 秒）并震开贴身之敌，硬吃狼王扑杀的保命神符！"
	},
	"talisman_thunder": {
		"name": "九霄天雷符", "kind": "consumable", "sub": "cast_thunder_talisman", "amount": 85,
		"icon": "i-fengf.png", "rarity": 2, "stack": 5, "value": 55,
		"desc": "【斗法符箓 · 0灵力瞬发】韩老魔式越级阴人底牌！朝前方强敌轰落一道天雷（85高伤 + 65超高破防），专炸高阶散修与狼王！"
	},
	"talisman_stealth": {
		"name": "敛息雾隐符", "kind": "consumable", "sub": "stealth_smoke", "amount": 3.5,
		"icon": "f-scroll.png", "rarity": 1, "stack": 5, "value": 30,
		"desc": "【斗法符箓 · 0灵力瞬发】原地炸开遮目青烟强制隐身 3.5 秒，脱离魔修追杀或立刻打出一记 2.2 倍背刺！"
	},
	"talisman_poison": {
		"name": "碧鳞毒雾符", "kind": "consumable", "sub": "throw_poison", "amount": 18,
		"icon": "p-pozhang.png", "rarity": 1, "stack": 5, "value": 28,
		"desc": "【斗法符箓 · 0灵力瞬发】朝前方掷出一片剧毒青雾（持续 5 秒），持续蚀血减速并封锁路口。"
	},
	"talisman_escape": {
		"name": "千里神行遁符", "kind": "consumable", "sub": "extract", "amount": 1,
		"icon": "i-qsf.png", "rarity": 2, "stack": 5, "value": 65,
		"desc": "【保命遁符】险地最后底牌！引导 1.2 秒强行破空遁回洞府（引导期间受击会打断，配金刚符极稳）。"
	},

	# 法宝与秘法：有「驾驭境界」。境界够了放法宝格常用；境界不够只能压作底牌，每趟险地强行催动一次
	"fb_bagua": {
		"name": "八卦护心镜", "kind": "artifact", "icon": "ui/it_bagua.png", "rarity": 1, "value": 120, "master": 0, "cd": 22.0,
		"use_desc": "镜光护体，凝成一层罡气护盾",
		"trump_desc": "护盾大增，并震开周身之敌、片刻不侵",
		"desc": "青铜古镜，背铸八卦。散修最常见的护身法宝，胜在好驱使。"
	},
	"fb_kunxian": {
		"name": "捆仙索", "kind": "artifact", "icon": "ui/it_kunxian.png", "rarity": 2, "value": 260, "master": 3, "cd": 24.0,
		"use_desc": "金索飞出，缚住身前一敌",
		"trump_desc": "金索分化，缚住周身所有敌人",
		"desc": "以金蛟筋炼就的缚灵之索，被缚者真元滞涩、动弹不得。"
	},
	"mf_xuedun": {
		"name": "血遁秘术", "kind": "secret", "icon": "ui/it_xuedun.png", "rarity": 2, "value": 300, "master": 6, "cd": 50.0,
		"use_desc": "燃血化遁光，隐去身形疾走",
		"trump_desc": "遁光更久，并回复一截气血",
		"desc": "魔道保命秘术。燃一口精血，化作血光遁走，追兵只见一地残红。"
	},
	"mf_tianmo": {
		"name": "天魔解体大法", "kind": "secret", "icon": "ui/it_tianmo.png", "rarity": 3, "value": 480, "master": 8, "cd": 90.0,
		"use_desc": "自损气血，换取一段攻势暴涨",
		"trump_desc": "暴涨更久更烈",
		"desc": "以自身肉身为祭的禁术，片刻间战力倍增，事后元气大伤。"
	},
	"fb_zijin": {
		"name": "紫金葫芦", "kind": "artifact", "icon": "ui/it_zijin.png", "rarity": 3, "value": 650, "master": 10, "cd": 30.0,
		"use_desc": "葫芦口紫金霞光吞吐，摄住周身敌人并重创",
		"trump_desc": "霞光更盛，摄取范围与伤害大增",
		"desc": "筑基修士的本命级法宝。炼气弟子勉强催动，必遭反噬。"
	},
	"fb_feidao": {
		"name": "斩仙飞刀", "kind": "artifact", "icon": "ui/it_feidao.png", "rarity": 4, "value": 900, "master": 10, "cd": 35.0,
		"use_desc": "一道白光取敌首级，单体极重创",
		"trump_desc": "白光所至，必暴必破防",
		"desc": "传说中的斩仙之器，刀光一闪，同阶修士难有活口。"
	},
	"mf_ranshou": {
		"name": "燃寿一剑", "kind": "secret", "icon": "ui/it_ranshou.png", "rarity": 4, "value": 820, "master": 10, "cd": 120.0,
		"use_desc": "燃去三日命火，斩出贯穿前方的一剑",
		"trump_desc": "剑势更长更重",
		"desc": "以寿元为薪的剑道禁术。一剑之后，镜中鬓角便白了几分。"
	},

	# 战斗丹药
	"pill_huiyuan": {
		"name": "回元丹", "kind": "consumable", "sub": "heal_hp", "amount": 55,
		"icon": "p-huiyuan.png", "rarity": 1, "stack": 10, "value": 18,
		"desc": "瞬间恢复 55 点气血，刀口舔血必备良药。"
	},
	"pill_juqi": {
		"name": "聚灵丹", "kind": "consumable", "sub": "heal_mp", "amount": 55,
		"icon": "p-juqi.png", "rarity": 1, "stack": 10, "value": 16,
		"desc": "瞬间恢复 55 点灵力，久战不竭。"
	},
	"pill_xuming": {
		"name": "续命培元丹", "kind": "consumable", "sub": "add_life", "amount": 6, "xp": 40,
		"icon": "p-peiyuan.png", "rarity": 2, "stack": 5, "value": 90,
		"desc": "固本培元，服下立添 6 天命火，并增进 40 点修为。"
	},
	"pill_baozou": {
		"name": "燃血暴走丹", "kind": "consumable", "sub": "berserk", "amount": 12,
		"icon": "p-baozou.png", "rarity": 2, "stack": 5, "value": 65,
		"desc": "折损 1 天命火，12 秒内攻击与攻速暴涨 40%！绝境反杀凶药。"
	},

	# 搜刮灵草与妖兽材料
	"herb_qing": {"name": "青灵草", "kind": "material", "icon": "herb-qing.png", "rarity": 0, "stack": 99, "value": 12, "desc": "林间灵气汇聚处伴生的基础灵草。"},
	"herb_xuezhi": {"name": "百年血灵芝", "kind": "material", "icon": "herb-xuezhi.png", "rarity": 2, "stack": 99, "value": 68, "desc": "色如凝血的珍稀灵芝，散修火拼死斗的祸根。"},
	"herb_shen": {"name": "九转灵参", "kind": "material", "icon": "herb-shen.png", "rarity": 3, "stack": 99, "value": 150, "desc": "黑风林古坛罕见天材地宝，坊市高价收购。"},
	"mat_yaodan": {"name": "妖兽内丹", "kind": "material", "icon": "i-yd.png", "rarity": 1, "stack": 99, "value": 36, "desc": "成形妖兽体内凝结的妖力结晶。"},
	"mat_lingjing": {"name": "上品灵晶", "kind": "material", "icon": "i-jing.png", "rarity": 3, "stack": 99, "value": 120, "desc": "精纯灵脉伴生晶石，购置高阶洞府的硬通货。"},
	"mat_langpi": {"name": "幽冥狼皮", "kind": "material", "icon": "vm-pi.png", "rarity": 0, "stack": 99, "value": 15, "desc": "坚韧带煞气的妖狼皮毛。"},
}

# AI 门派配置：每个门派真正修对应法脉的心法与术法，且死后掉落同脉玉简！
const SURNAMES := ["周", "赵", "沈", "陆", "韩", "厉", "萧", "柳", "莫", "顾", "秦", "叶", "陈", "严"]
const GIVEN_NAMES := ["煞", "魁", "寒", "青", "玄", "无涯", "铁衣", "九阴", "长风", "破军", "赤心", "残阳", "如晦", "断山"]
const FACTIONS := [
	{
		"id": "sword", "name": "天剑弃徒", "outfit": "-mosui", "school": "taibai",
		"mind": "xf_taibai", "weapons": ["wp_taomu", "wp_liuguang", "wp_gengjin"],
		"skills": ["sk_fenghua", "sk_wanjian", "sk_qinglian"],
		"aggro_all": false, "greed": 0.65,
	},
	{
		"id": "blood", "name": "血煞魔修", "outfit": "-xuejin", "school": "chiyan",
		"mind": "xf_xuesha", "weapons": ["wp_chiyan", "wp_xueyin"],
		"skills": ["sk_fenshan", "sk_yehuo", "sk_chiyan_gang"],
		"aggro_all": true, "greed": 1.0,
	},
	{
		"id": "zixiao", "name": "紫霄游修", "outfit": "-zixiao", "school": "zixiao",
		"mind": "xf_zixiao", "weapons": ["wp_liuguang", "wp_taomu", "wp_gengjin"],
		"skills": ["sk_suodi", "sk_tianjie", "sk_benlei"],
		"aggro_all": false, "greed": 0.65,
	},
	{
		"id": "herb", "name": "百草冰客", "outfit": "-qingnang", "school": "xuanming",
		"mind": "xf_xuanming", "weapons": ["wp_hanshuang", "wp_taomu"],
		"skills": ["sk_bingci", "sk_hanwu", "sk_shuangtian", "sk_huichun"],
		"aggro_all": false, "greed": 0.45,
	},
	{
		"id": "rogue", "name": "独行散修", "outfit": "-xuan", "school": "rogue",
		"mind": "xf_taibai", "weapons": ["wp_taomu", "wp_chiyan", "wp_hanshuang"],
		"skills": ["sk_fenghua", "sk_dunying", "sk_huichun", "sk_suodi"],
		"aggro_all": false, "greed": 0.72,
	},
]

const SECRET_LETTERS := [
	{"title": "染血密信 · 假丹内鬼", "body": "「三日后子时，将黑风林采得的血灵芝送入仙城西巷。丹堂柳执事已备好掺煞废丹流入坊市，切莫走漏风声。」"},
	{"title": "残破手札 · 古坛剑冢", "body": "「林中石坛底下镇着一柄太白庚金剑，奈何那头啸月狼王寸步不离。待那姓周的蠢货先去拼个两败俱伤，我再丢两张天雷符截胡……」"},
	{"title": "暗花悬赏令", "body": "「血煞宗暗令：凡在黑风林截杀落单修士、凑足五枚生魂妖丹者，可去断魂谷换取筑基灵物与《血煞燃魂经》残卷！」"},
	{"title": "求救玉简残片", "body": "「吾乃紫霄外门弃徒，身怀《九霄天劫雷》遭同门追杀至此，命火将熄。后来者若得此简，小心坊市茶楼那个独眼说书人！」"},
]

var _uid_counter := 1000


func next_uid() -> int:
	_uid_counter += 1
	return _uid_counter


func make_item(item_id: String, count := 1) -> Dictionary:
	var tpl: Dictionary = ITEMS[item_id]
	var d := _make_item_base(item_id, tpl, count)
	if tpl.has("cd"):
		d["cd"] = float(tpl["cd"])
	return d


func _make_item_base(item_id: String, tpl: Dictionary, count: int) -> Dictionary:
	return {
		"uid": next_uid(),
		"id": item_id,
		"name": tpl["name"],
		"kind": tpl["kind"],
		"sub": tpl.get("sub", ""),
		"amount": tpl.get("amount", 0),
		"xp": tpl.get("xp", 0),
		"icon": tpl["icon"],
		"rarity": int(tpl.get("rarity", 0)),
		"count": count,
		"max_stack": int(tpl.get("stack", 1)),
		"value": int(tpl.get("value", 10)),
		"desc": tpl["desc"],
	}


# 创建「未参悟心法玉简」（搜打撤掉落，带回洞府蒲团参悟即可学会或升阶！）
func make_mind_slip(xf_id: String) -> Dictionary:
	var md: Dictionary = MIND_METHODS[xf_id]
	var sc: Dictionary = SCHOOLS[md["school"]]
	return {
		"uid": next_uid(),
		"id": "slip_" + xf_id,
		"target_id": xf_id,
		"name": "%s · 心法玉简" % md["name"],
		"kind": "mind_slip",
		"school": md["school"],
		"school_short": sc["short"],
		"icon": "i-book.png",
		"rarity": int(md["rarity"]),
		"count": 1,
		"max_stack": 1,
		"value": int(md["value"]),
		"desc": "【%s · 未参悟心法】\n带回洞府蒲团参悟即可学会（已学会则融会贯通升重！）。\n核心规则：%s\n%s" % [sc["name"], md["short_rule"], md["tiers"][0]],
	}


# 创建「未参悟术法玉简」（搜打撤掉落，带回洞府蒲团参悟学会或升重解锁真意！）
func make_skill_slip(sk_id: String) -> Dictionary:
	var sk: Dictionary = SKILLS[sk_id]
	var sc: Dictionary = SCHOOLS[sk["school"]]
	return {
		"uid": next_uid(),
		"id": "slip_" + sk_id,
		"target_id": sk_id,
		"name": "%s · 术法玉简" % sk["name"],
		"kind": "skill_slip",
		"school": sk["school"],
		"school_short": sc["short"],
		"icon": sk["icon"],
		"rarity": int(sk["rarity"]),
		"count": 1,
		"max_stack": 1,
		"value": int(sk["value"]),
		"desc": "【%s · %s · 未参悟玉简】\n带回洞府蒲团参悟学会（已学会则升重解锁真意质变！）。\n灵力：%d  冷却：%.1fs\n%s" % [
			sc["name"], sk["role"], int(sk["mp"]), float(sk["cd"]), sk["desc"]
		],
	}


# 创建「已参悟术法」快捷栏图标（已刻入识海，可自由拖入底部 1-8 快捷栏！）
func make_learned_skill_item(sk_id: String, level := 1) -> Dictionary:
	var sk: Dictionary = SKILLS[sk_id]
	var sc: Dictionary = SCHOOLS[sk["school"]]
	var lv := clampi(level, 1, 3)
	return {
		"uid": 900000 + SKILLS.keys().find(sk_id), # 固定 uid 保证同技能冷却唯一！
		"id": sk_id,
		"name": "%s（%s重）" % [sk["name"], ["一", "二", "三"][lv - 1]],
		"kind": "skill",
		"school": sk["school"],
		"school_short": sc["short"],
		"level": lv,
		"mp_cost": int(sk["mp"]),
		"cd": float(sk["cd"]),
		"range": float(sk["range"]),
		"icon": sk["icon"],
		"rarity": clampi(int(sk["rarity"]) + (lv - 1), 0, 4),
		"count": 1,
		"max_stack": 1,
		"value": 0,
		"desc": sk["desc"],
	}


func pick_random_school_slip(school_filter := "", rng: RandomNumberGenerator = null, allow_mind := true) -> Dictionary:
	var r := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	if allow_mind and r.randf() < 0.24:
		var m_keys := []
		for k in MIND_METHODS.keys():
			if school_filter.is_empty() or MIND_METHODS[k]["school"] == school_filter:
				m_keys.append(k)
		if not m_keys.is_empty():
			return make_mind_slip(m_keys[r.randi() % m_keys.size()])
	var s_keys := []
	for k in SKILLS.keys():
		if school_filter.is_empty() or SKILLS[k]["school"] == school_filter:
			s_keys.append(k)
	if s_keys.is_empty():
		s_keys = SKILLS.keys()
	return make_skill_slip(s_keys[r.randi() % s_keys.size()])


func make_secret_letter(rng: RandomNumberGenerator = null) -> Dictionary:
	var r := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var sc: Dictionary = SECRET_LETTERS[r.randi() % SECRET_LETTERS.size()]
	return {
		"uid": next_uid(),
		"id": "secret_letter",
		"name": sc["title"],
		"kind": "intel",
		"icon": "f-scroll.png",
		"rarity": 2,
		"count": 1,
		"max_stack": 1,
		"value": 45,
		"desc": sc["body"],
	}


func make_sect_reward(key: String) -> Dictionary:
	var parts := key.split(":")
	match parts[0]:
		"dun":
			return make_dun_slip(parts[1])
		"skill":
			return make_skill_slip(parts[1])
		"mind":
			return make_mind_slip(parts[1])
	return make_item(parts[1], 1)


func sect_reward_name(key: String) -> String:
	var parts := key.split(":")
	match parts[0]:
		"dun":
			return String(DUN_METHODS[parts[1]]["name"])
		"skill":
			return String(SKILLS[parts[1]]["name"])
		"mind":
			return String(MIND_METHODS[parts[1]]["name"])
		"cave":
			return "洞府地契 · " + String(CAVE_TIERS[int(parts[1])]["name"])
	return String(ITEMS[parts[1]]["name"])


func make_dun_slip(dn_id: String) -> Dictionary:
	var dm: Dictionary = DUN_METHODS[dn_id]
	return {
		"uid": next_uid(),
		"id": "slip_" + dn_id,
		"target_id": dn_id,
		"name": "%s · 遁法玉简" % dm["name"],
		"kind": "dun_slip",
		"school_short": "遁",
		"icon": "f-scroll.png",
		"rarity": int(dm["rarity"]),
		"count": 1,
		"max_stack": 1,
		"value": int(dm["value"]),
		"desc": "【遁法 · %s · 未参悟】
带回洞府蒲团参悟即可学会（已学会则升重）。
%s
%s" % [dm["tag"], dm["short_rule"], dm["tiers"][0]],
	}


func is_mastered(item) -> bool:
	if item == null:
		return false
	return int(ITEMS.get(String(item.get("id", "")), {}).get("master", 0)) <= GameState.realm_idx


func pick_treasure(rng: RandomNumberGenerator, high: bool) -> Dictionary:
	var pool: Array = ["fb_zijin", "fb_feidao", "mf_ranshou", "mf_tianmo", "fb_kunxian"] if high else ["fb_bagua", "fb_kunxian", "mf_xuedun"]
	return make_item(String(pool[rng.randi() % pool.size()]), 1)


func format_tooltip(item: Dictionary) -> String:
	if item.is_empty():
		return ""
	var r_idx := clampi(int(item.get("rarity", 0)), 0, 4)
	var lines: Array[String] = []
	lines.append("%s  [%s]" % [item.get("name", "未知"), RARITY_NAMES[r_idx]])
	var kind := String(item.get("kind", ""))
	if kind == "skill":
		var sk_id := String(item.get("id", ""))
		var sk: Dictionary = SKILLS.get(sk_id, {})
		var sc: Dictionary = SCHOOLS.get(sk.get("school", "rogue"), SCHOOLS["rogue"])
		var lv := clampi(int(item.get("level", 1)), 1, 3)
		lines.append("法脉：%s · %s  |  灵力：%d  冷却：%.1fs" % [sc["name"], sk.get("role", ""), int(sk.get("mp", 12)), float(sk.get("cd", 2.0))])
		lines.append(String(sk.get("desc", "")))
		var tiers: Array = sk.get("tiers", [])
		for ti in range(tiers.size()):
			var mark := "✦ " if ti < lv else "◇ [未参悟] "
			lines.append(mark + String(tiers[ti]))
		lines.append("操作：按对应快捷栏键施放（可自由拖拽换位）")
	elif kind == "mind_slip" or kind == "skill_slip" or kind == "dun_slip":
		lines.append(String(item.get("desc", "")))
		lines.append("※ 需安全带回【洞府蒲团】参悟学会，身死则会遗失！")
	elif kind == "artifact" or kind == "secret":
		var tp: Dictionary = ITEMS.get(String(item.get("id", "")), {})
		var mi := int(tp.get("master", 0))
		var ok := mi <= GameState.realm_idx
		lines.append("%s · 驾驭境界：%s（%s）" % ["法宝" if kind == "artifact" else "秘法", realm_name(mi), "已能驾驭" if ok else "境界未及"])
		lines.append(String(item.get("desc", "")))
		lines.append("常用：%s · 冷却 %ds" % [String(tp.get("use_desc", "")), int(tp.get("cd", 20))])
		lines.append("底牌：%s（每趟险地一次）" % String(tp.get("trump_desc", "")))
		if ok:
			lines.append("可放入法宝格 [G] 常用，或压作底牌 [V] 全力催动")
		else:
			lines.append("境界未及，只能压作底牌 [V] 强行催动，并遭反噬")
		lines.append("※ 法宝格与底牌只能在洞府中更换，入险地后封存于身")
	elif kind == "weapon":
		var tpl: Dictionary = ITEMS.get(item.get("id", ""), {})
		var wt_lbl := "长剑" if tpl.get("wtype") == "sword" else ("重刀" if tpl.get("wtype") == "blade" else "飞剑")
		lines.append("法器：%s  攻击 +%d  攻速 ×%.2f  破防 %d" % [wt_lbl, int(tpl.get("atk", 0)), float(tpl.get("speed", 1.0)), int(tpl.get("poise_dmg", 20))])
		lines.append(String(item.get("desc", "")))
		lines.append("操作：右键装备，或拖入佩剑槽")
	else:
		lines.append(String(item.get("desc", "")))
		if kind == "consumable":
			lines.append("操作：拖入底部快捷栏按数字键/QRFC 瞬发使用，或右键立即使用")
	var val := int(item.get("value", 0))
	if val > 0:
		lines.append("坊市估价：%d 灵石" % val)
	return "\n".join(lines)
