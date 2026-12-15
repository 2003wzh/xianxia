// UI 插画 v2（统一为「国风手游赛璐璐」风格 B）：以拜师风格测试图为风格锚点重画全部 ill_*
// 用法：node tools/gen_ill_v2.mjs <all|名,名>     输出 tools/gen_raw/ill_v2/<名>.png（1536×1024 原图）
// 入库：bash tools/ill_v2_finalize.sh（缩到原尺寸覆盖 assets/ui/ill_*.png；旧图备份在 tools/gen_raw/old_ill/）
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { callApi } from "./gen_art.mjs";

const TOOLS = path.dirname(fileURLToPath(import.meta.url));
const OUT = path.join(TOOLS, "gen_raw", "ill_v2");
const REF = path.join(TOOLS, "gen_raw", "style", "raw_B.png");
fs.mkdirSync(OUT, { recursive: true });

const STYLE =
  "Use the reference image ONLY as the STYLE anchor and match its rendering exactly: a polished Chinese mobile xianxia game CEL-SHADED " +
  "anime illustration — clean confident dark lineart with varied line weight, flat cel shading with only 2-3 tones per material and crisp " +
  "shadow edges, saturated colors, strong light/dark contrast, glowing rim light, refined handsome faces rendered slightly softly. Do NOT copy " +
  "its scene, layout, hall or poses. Composition rules: ONE clear focal subject that reads instantly even as a small thumbnail; the " +
  "background is simplified into big clean shapes with much less detail; NEVER repeat identical figures or identical buildings (no clone " +
  "crowds, no copy-paste temples); no watercolor, no beige paper wash, no blur, no mushy edges. No text, letters, seals, UI or border. SCENE: ";

// 峰图构图（v3）：峰主在前景偏一侧，整个人约占画高 1/2–2/3；山与标志物在另一侧同为焦点
const PEAK = (side, master, mountain) =>
  "COMPOSITION with TWO co-focal subjects, balanced: (1) the PEAK MASTER stands in the FOREGROUND OFF-CENTRE on the " + side + " third of " +
  "the frame, the whole figure only about HALF TO TWO-THIRDS of the image height (not filling the frame, not in the middle), clearly " +
  "readable: " + master + " (2) on the opposite side and centre, the ONE dominant MOUNTAIN PEAK, large and fully visible, with its signature " +
  "feature big, lit and instantly readable: " + mountain + " Other mountains are only a few faint simple silhouettes far behind.";

export const ILLS = {
  ill_outer_tournament:
    "the outer-disciple grand contest: on a round white-stone arena platform in the center, TWO young outer disciples in light sky-blue " +
    "robes duel — one lunging with a sword trailing an azure arc, the other blasting a palm of white qi, their clash flaring at the center (the " +
    "focal point). Behind on low stands only five or six spectators as simplified silhouettes, each a different height, pose and robe shade; " +
    "two tall azure sect banners; misty peaks as big simple shapes.",
  ill_alchemy:
    "alchemy: a young cultivator in a white-and-azure robe sits cross-legged before a large bronze pill furnace, hands forming a seal; spirit " +
    "fire roars beneath the furnace and a round glowing golden elixir pill rises from its open lid in a beam of light (the focal point); a few " +
    "glowing herbs drift around; the stone alchemy room behind is simple and dark.",
  ill_furnace_fail:
    "a pill furnace EXPLODING: the bronze furnace bursts apart in a blast of orange fire and thick black smoke, bronze shards flying; a young " +
    "alchemist in a white-and-azure robe is thrown backward shielding his face, flames catching his sleeves. Dramatic orange-versus-black " +
    "contrast, the blast is the focal point, the room behind almost lost in smoke.",
  ill_sect:
    "the mountain gate of the Lingxiao immortal sword sect: a grand white-jade paifang gateway with golden roof tiles (its central plaque is completely BLANK smooth jade with only a simple carved border: no writing, no calligraphy, no strokes) stands at the top of a " +
    "long white stone stairway (the focal point), and behind it one towering white-jade main peak crowned with golden halls rises into " +
    "glowing clouds; two cranes fly past; a single small disciple in a light sky-blue robe climbs the stairs; golden sunrise light.",
  ill_city:
    "Qingyang immortal city at dusk: at the end of a stone market street stands a grand three-storey treasure pavilion with red pillars, " +
    "golden railings and glowing red lanterns (the focal point). In the foreground only three distinct people: a plump merchant behind a " +
    "stall of glowing pill jars, a young cultivator in a light robe browsing, and a hooded passer-by. Warm lantern light against a violet " +
    "evening sky; side buildings simplified.",
  ill_heifeng:
    "the Black Wind Forest at night, but with clear readable values (NOT murky): a huge silver-white WOLF KING stands on a ruined stone altar " +
    "howling at a big blood-red moon, black wind swirling around it. In the left foreground a young cultivator in a light sky-blue robe grips " +
    "his sword and must read clearly even at half size: strong RED-MOON RIM LIGHT outlines his hair, shoulders and blade, and the ground " +
    "around him is a lighter moonlit clearing of pale stone and grass. Overall a brighter night: deep teal-blue sky glowing around the moon, " +
    "mid-tone pines as simple silhouettes only at the frame edges, strong value contrast between the bright hero, the bright wolf and the " +
    "dark forest.",
  ill_peak_qinglian: PEAK("left", "a graceful peak-lady in a flowing jade-green robe holding a slender sword, petals of sword light around her.",
    "the jade-green Azure Lotus Peak rising from a still lotus lake, a GIANT glowing jade LOTUS throne floating on the water at its foot."),
  ill_peak_zixiao: PEAK("right", "an old thunder elder with a long white beard in a violet-and-gold robe, one hand raised crackling with lightning.",
    "the sharp violet Purple Thunder Peak crowned by a tall seven-tier purple THUNDER PAGODA, struck by forked lightning from a swirling storm vortex."),
  ill_peak_shuangtian: PEAK("left", "a cold handsome white-haired man in a frost-white robe, frost mist curling at his sleeves.",
    "the snow-covered Frost Sky Peak with a glittering crystal ICE PALACE glowing ice-blue on its summit under a pale full moon, light snow falling."),
  ill_peak_liuyun: PEAK("right", "a youthful elder in a light sky-blue robe with long ribbons, floating lightly on the wind.",
    "the Flowing Cloud Peak wrapped in long ribbons of moving cloud, with one long ROPE-AND-PLANK BRIDGE swinging out from its cliff to a " +
    "pinnacle, wind chimes and ribbons fluttering on it."),
  ill_peak_tianyan: PEAK("left", "a middle-aged Taoist in an ochre-yellow robe holding a glowing bronze compass.",
    "the golden-ochre Heavenly Derivation Peak with one gigantic glowing GOLDEN FORMATION DISC of rings and runes hovering above its summit, " +
    "array lines glowing down the rock."),
  ill_peak_danxia: PEAK("right", "a red-haired, red-bearded alchemist in a flame-patterned red robe with a gourd at his waist.",
    "the crimson Red Cloud Peak shaped like a volcano, with a giant dragon-handled FURNACE CAULDRON on its summit spouting a column of flame " +
    "into red dusk clouds, lava veins glowing."),
  ill_peak_zhuxing: PEAK("left", "a muscular bearded smith in a grey leather apron resting a big hammer on his shoulder.",
    "the silver-grey Star Forge Peak under a starry night with a STAR FORGE on its shoulder: a glowing furnace and a meteorite anvil with a " +
    "red-hot sword, sparks flying up into the stars."),
  ill_peak_panshi: PEAK("left", "a broad, sturdy, bald, hugely muscular earth-element body cultivator in an earthy bronze-brown vest with bronze " +
    "bracers and prayer beads, planted firmly in a wide stance, a faint golden earth aura and small floating pebbles around him.",
    "the rugged bronze-brown Bedrock Peak with a COLOSSAL SEATED STONE STATUE carved into its cliff face, giant round boulders at its feet."),
  ill_peak_xuanming: PEAK("right", "a mysterious long-haired elder in a hooded black robe with deep-blue trim, a small blue soul flame above his palm.",
    "the gloomy deep-blue Dark Abyss Peak at night with a tall GHOST-FIRE TOWER of blue soul lanterns on it, will-o-wisps drifting in the mist."),
  ill_peak_feihong: PEAK("left", "a swordsman in snow-white robes with a long sword case on his back, sleeves blowing.",
    "the snow-white Flying Swan Peak whose whole upper slope is a FOREST OF ANCIENT CHINESE JIAN swords stuck point-down in snow and rock. " +
    "EVERY sword is a traditional Chinese jian: a straight slim double-edged blade, a SMALL guard shaped like a cloud or ruyi (absolutely NO " +
    "cross-guards, no European swords), a round pommel with a red or white silk TASSEL. The swords vary a lot: different sizes and lengths, " +
    "different tilt angles, some rusty or chipped, some half buried, some tall and bright, so it never looks like one sword repeated. Three " +
    "flying jian with white streaks circle the summit like geese."),
  ill_peak_guanxing: PEAK("right", "a white-haired old stargazer in a navy star-patterned robe pointing up at the sky.",
    "the Star Gazing Peak under a vast starry sky with the milky way, a jade OBSERVATORY with a big golden armillary sphere on its summit."),
  ill_peak_lingxiao:
    "the MAIN PEAK of the Lingxiao sect: ONE colossal white-jade mountain towers alone through the whole frame from bottom to top (the focal " +
    "point), golden palace halls only on its crown, a single long white stairway winding up its face, a radiant floating book of golden light " +
    "above the summit; two cranes; other peaks only as a few faint small silhouettes far below in the sea of clouds; dawn light.",
};

const arg = process.argv[2];
if (!arg) { console.log("名：", Object.keys(ILLS).join(" "), "或 all"); process.exit(0); }
const names = arg === "all" ? Object.keys(ILLS) : arg.split(",");
const jobs = names.map((k) => [k, { kind: "edit", ref: REF, size: "1536x1024", prompt: STYLE + ILLS[k], out: path.join(OUT, `${k}.png`) }]);
const results = new Array(jobs.length);
let next = 0;
async function worker() {
  while (next < jobs.length) {
    const i = next++;
    const [k, j] = jobs[i];
    console.log(`[..] ${k}`);
    try { await callApi(k, j); results[i] = { status: "fulfilled" }; }
    catch (e) { results[i] = { status: "rejected", reason: e }; }
  }
}
await Promise.all(Array.from({ length: 6 }, worker));
results.forEach((r, i) => { if (r.status === "rejected") console.error(`[fail] ${jobs[i][0]}: ${r.reason.message}`); });
process.exit(results.some((r) => r.status === "rejected") ? 1 : 0);
