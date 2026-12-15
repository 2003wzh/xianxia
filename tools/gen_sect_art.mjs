// 宗门重构美术（外门区 outer_ / 主峰 main_ / 次峰 peak_ / 炼丹 furnace_ 等）批量出图
// 用法：node tools/gen_sect_art.mjs <job...>   不带参数列出全部；p0outer / p0main 等分组名会展开
// 输出：tools/gen_raw/sect2/<job>.png（高清原图），再用 art_tool pixel / mirror_tile 等处理入库
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { callApi } from "./gen_art.mjs";

const TOOLS = path.dirname(fileURLToPath(import.meta.url));
const OUT = path.join(TOOLS, "gen_raw", "sect2");
fs.mkdirSync(OUT, { recursive: true });

const BASE =
  "Use the reference image ONLY as a style guide: props from the same top-down 3/4-view 2D pixel-art game " +
  "(chunky crisp pixels, dark ink outline, soft top-left lighting). ";
const TAIL =
  " Single subject centered and fully visible with a little empty margin, seen from the front in top-down 3/4 view " +
  "(both the front face and the top/roof visible), on a fully TRANSPARENT background (alpha, no backdrop color), " +
  "no ground plane, no cast shadow, no text or writing anywhere (plaques and signs blank), no border, no other objects. Subject: ";
// 外门：朴素一档，但仍是同一宗门的配色
const OUTER = BASE +
  "Draw ONE new subject in exactly that pixel-art style with rich detail: the humble OUTER COURT of a celestial immortal sect — " +
  "grey-blue glazed tiles, whitewashed walls, weathered natural wood, bluestone, modest and plain but clean, orderly and symmetric, " +
  "one tier simpler than the jade-and-gold inner sect (only tiny touches of azure)." + TAIL;
// 主峰：最高规格
const GRAND = BASE +
  "Draw ONE new subject in that pixel-art style but far grander, MAXIMUM detail and ornament, breathtaking, majestic and luminous, " +
  "a celestial immortal-sect (xianxia) aesthetic with white jade, gold, azure and jade-green tones, strictly symmetric composition." + TAIL;
const TILE = "Use the reference image ONLY as a style guide for chunky crisp 2D pixel art. " +
  "Straight top-down (orthographic, looking straight down) seamless tileable texture filling the ENTIRE square edge to edge: ";
const TILE_TAIL = " Even, low contrast, repeating evenly so it tiles seamlessly, no objects, no text, no border, no vignette.";

// 次峰模板：屋顶统一单一天青色，后续用 tools/recolor_hue.gd 按峰换主题色
const PEAK = BASE +
  "Draw ONE new subject in exactly that pixel-art style with high detail: a building of a SECONDARY PEAK of a celestial immortal sect — " +
  "white jade terraces, gold trim, crimson-brown wooden pillars, and ALL roof tiles in ONE clean uniform AZURE-BLUE glazed color " +
  "(no other blue or teal anywhere else on the building, so the roof can be recolored later); refined and orderly, symmetric, " +
  "clearly one tier simpler than the grand main-peak palaces." + TAIL;
const J = (prefix, size, subject) => ({ kind: "edit", ref: "ref_props.png", size, bg: "transparent", prompt: prefix + subject });
const T = (subject) => ({ kind: "edit", ref: "ref_props.png", size: "1024x1024", prompt: TILE + subject + TILE_TAIL });

export const JOBS = {
  // ---------- P0 外门区 ----------
  outer_dorm: J(OUTER, "1536x1024",
    "a long single-storey row house of three identical small disciple cells joined side by side under one continuous grey-blue tiled roof " +
    "with slightly upturned eave ends, whitewashed walls with dark wooden frame posts, three identical plain wooden doors each with a small " +
    "lattice window beside it, a low bluestone plinth with two short steps in front of every door, simple and perfectly symmetric; " +
    "both ends of the building are clean vertical gable walls so several copies can be placed side by side in a neat row."),
  outer_dorm_single: J(OUTER, "1024x1024",
    "a small single-room disciple dwelling with its own tiny front courtyard: a low whitewashed courtyard wall with grey-blue tile coping " +
    "enclosing a small swept yard, a little tiled gate roof over a wooden double door in the center of the front wall, behind the yard the " +
    "one-room house with grey-blue tiled roof, wooden door and two lattice windows, a small potted pine and a stone water basin in the yard; " +
    "slightly finer than a plain row house, symmetric."),
  outer_choreshall: J(OUTER, "1536x1024",
    "a plain sturdy public CHORES HALL of an outer sect: a wide five-bay single-storey hall with a dark grey-blue tiled hip roof, thick " +
    "unpainted wooden pillars, an open front with a long wooden counter inside, a blank wooden plaque under the eave, on a low bluestone " +
    "platform with wide steps; in front, arranged neatly and symmetrically on both sides of the steps: stacked split firewood, wicker herb " +
    "baskets, wooden water buckets with a carrying pole, a hand cart — clearly a place of hard labor."),
  outer_lecture: J(OUTER, "1536x1024",
    "an open-sided outer-sect LECTURE HALL: a broad grey-blue tiled roof held up by rows of plain wooden pillars, no front walls, " +
    "a raised wooden lecture dais at the back center with a low writing desk, a round meditation cushion and a small bronze incense burner, " +
    "and in front of it on the wooden floor neat rows of round straw meditation cushions (4 rows x 5), a few hanging azure cloth banners, " +
    "low bluestone platform with steps at the front center, strictly symmetric."),
  outer_arena: J(OUTER, "1536x1024",
    "a square outer-sect sparring ARENA: a large flat raised bluestone platform about waist high, its big square top surface clearly " +
    "visible from above and paved with square grey-blue stone slabs with a simple carved border, a wide stone staircase in the center of the " +
    "front side, four tall wooden flagpoles at the four corners each flying a long azure pennant, small stone lanterns beside the stairs; " +
    "plain but solid and imposing, symmetric."),
  // v2：用户嫌旧擂台丑（光秃方台）。前侧只放矮物件（台面上的人会被整张图压住），高的都放后沿
  outer_arena_v2: J(OUTER, "1536x1024",
    "a festive outer-sect tournament ARENA (演武擂台): a large OCTAGONAL raised platform of pale bluestone about knee high, its wide flat top " +
    "clearly visible from above and paved with smooth pale stone slabs, a big circular carved emblem inlaid in the center of the top (a ring of " +
    "cloud scrolls around two crossed swords, inlaid in faint azure), a low carved white stone railing along the BACK and SIDE edges only, the " +
    "front edge open with a broad flight of steps in the middle, two tall slim poles at the two BACK corners flying long vermilion-and-azure " +
    "silk pennants, a round red war drum on a low wooden stand at each FRONT corner, small stone lanterns beside the steps; lively, solid, symmetric."),
  outer_arena_v3: J(OUTER, "1536x1024",
    "a festive outer-sect tournament ARENA (演武擂台): a large SQUARE raised platform of pale bluestone about knee high with chamfered corners, " +
    "its wide flat top clearly visible from above, paved with smooth pale slabs around a large carved round taiji-cloud emblem in the center, " +
    "along the BACK edge stands a red-lacquered wooden memorial archway (pailou) with a grey-blue tiled roof, upturned eaves and a blank " +
    "golden plaque, with a wooden weapon rack of spears and swords at each side of the archway, red lantern strings hanging from the archway, " +
    "the FRONT edge open and low with a broad central flight of steps flanked by two small stone lanterns, two round red war drums on low " +
    "stands at the front corners; lively, solid, symmetric."),
  outer_stands: J(OUTER, "1536x1024",
    "a wooden SPECTATOR STAND for watching tournaments: four tiers of long wooden bench steps rising toward the back, wooden side railings, " +
    "a central aisle of steps, a simple sloped grey-blue tiled canopy roof over the top tier on wooden posts, seats facing the viewer, symmetric."),
  outer_weaponrack: J(OUTER, "1024x1024",
    "a wooden WEAPON RACK for training: a sturdy frame of dark wood with two crossbars, holding upright four wooden practice swords, " +
    "two long spears with red tassels and a wooden staff, tall and narrow."),
  outer_dummy: J(OUTER, "1024x1024",
    "a refined Chinese wooden TRAINING DUMMY (木人桩): a thick upright polished wooden post on a square carved bluestone base, the chest wrapped " +
    "in tied golden straw with an azure cloth sash, three short round wooden arms sticking out (two high, one low), a carved round wooden head, " +
    "small sword nicks on the wood; tall and narrow."),
  outer_noticeboard: J(OUTER, "1536x1024",
    "a tournament NOTICE BOARD: a wide wooden-framed board between two posts on small stone bases, a little grey-blue tiled roof cap on top, " +
    "covered with several pinned sheets of pale paper showing only abstract black ink smudges and blots (absolutely no readable characters), " +
    "a red silk ribbon knot at the top center, symmetric."),
  outer_chores_set: J(OUTER, "1536x1024",
    "SIX separate small chore props standing in one horizontal row with WIDE empty transparent gaps between them, none touching: " +
    "1) a neat stack of split firewood logs with a hand axe stuck in a chopping block, 2) a large glazed brown clay water vat with a wooden lid " +
    "and ladle, 3) a tall wicker herb basket backpack full of green herbs, 4) two wooden water buckets hanging from a bamboo carrying pole, " +
    "5) a bundle of bamboo brooms leaning together, 6) a tied hemp sack of rice. All the same scale and lighting."),
  tile_outer: T("plain grey-blue bluestone paving of an outer sect courtyard: neat rows of large rectangular weathered stone slabs in a running " +
    "bond, thin dark joints, subtle moss in a few joints, muted blue-grey tones, humble and simpler than white jade."),
  tile_dirt: T("a packed earth dirt path: warm light-brown compacted soil, faint footprints and cart ruts, scattered tiny pebbles and a few " +
    "tiny grass tufts, very even."),

  // ---------- P0 主峰 ----------
  main_ancestral: J(GRAND, "1536x1024",
    "the solemn ANCESTRAL HALL of the sect (祖师堂): a dignified double-eaved hall with dark bronze-gold glazed roof tiles and restrained gold " +
    "ridge ornaments, deep crimson pillars, the central doors wide open revealing inside a golden seated statue of the sect founder glowing softly " +
    "with rows of memorial tablets and candles, on a white jade terrace with a central staircase and carved balustrades, in front a huge " +
    "three-legged bronze incense cauldron with thick curling incense smoke rising, two white jade lanterns; reverent and solemn."),
  main_rankhall: J(GRAND, "1536x1024",
    "the sect RANKING PAVILION (宗门总榜阁): a tall slender three-storey tower pavilion with azure-and-gold glazed tiered roofs and a golden " +
    "finial, white jade base; standing in front of it a HUGE upright jade stele board in an ornate gold frame with cloud-carved posts, its pale " +
    "jade surface covered with neat rows of glowing golden and azure dots of light like stars (absolutely no characters), soft light motes."),
  main_seclusion: J(GRAND, "1536x1024",
    "the forbidden SECLUSION CAVE of the grand elder (太上长老闭关洞): a towering grey-green cliff face with an arched cave entrance carved into it, " +
    "framed by an ancient carved stone portal with faded gold, sealed by a shimmering translucent golden-azure barrier of light with a rotating " +
    "magic circle of abstract runes (no letters), an ancient gnarled pine growing out of the cliff above, thick white mist and clouds drifting " +
    "around the base, two old stone guardian lanterns; awe-inspiring forbidden ground."),
  main_masterhall: J(GRAND, "1536x1024",
    "the SECT MASTER'S HALL (掌门殿): an imposing double-eaved palace hall with purple-gold and azure glazed roof tiles, golden dragon ridge " +
    "ornaments, rows of crimson-and-gold pillars, golden lattice doors, a tall white jade terrace with a central stairway and carved balustrades, " +
    "two bronze cranes and two golden incense burners flanking the stairs, purple silk banners; regal and authoritative."),
  main_arena: J(GRAND, "1536x1024",
    "the main-peak SWORD-DISCUSSION ARENA (论剑台): a huge ROUND raised platform of white jade, its wide circular top surface clearly visible from " +
    "above, inlaid with a golden taiji-and-cloud pattern, surrounded at the rim by EIGHT evenly spaced tall carved white jade pillars topped with " +
    "gold ornaments and flying azure-and-gold banners, carved balustrade segments between pillars, a grand staircase at the front center; " +
    "far more magnificent than an ordinary arena."),
  main_alchemy: J(GRAND, "1536x1024",
    "the main-peak ALCHEMY PAVILION (丹鼎阁): a two-storey hall with azure-and-gold roofs, its wide open front revealing inside a GIANT " +
    "three-legged bronze-gold alchemy cauldron sitting over a glowing orange earth-fire pit, a chimney vent on the roof releasing pale smoke, " +
    "shelves of jars, white jade terrace and steps, red lanterns."),
  main_tianshu_base: J(GRAND, "1024x1024",
    "an EMPTY sacred altar pedestal: an octagonal carved white jade platform with three steps, gold inlaid cloud-and-array line patterns " +
    "(no letters), four small gold-capped corner posts, a round shallow jade dais on top with NOTHING on it, a faint azure glow on the dais."),
  main_tianshu_slip: J(GRAND, "1024x1024",
    "a single floating sacred JADE BOOK (玉简): an ancient scroll made of a row of slender translucent pale jade slats bound with gold cords, " +
    "partly unrolled horizontally, gold end-caps, glowing with soft golden-white light, two silk ribbons drifting below; nothing else."),

  // ---------- P1 次峰模板 ----------
  peak_mainhall: J(PEAK, "1536x1024",
    "the peak's INHERITANCE HALL (传承殿) where the peak lord teaches: a broad double-eaved hall with azure roof and gold ridge ornaments, " +
    "crimson pillars, golden lattice doors, a two-tier white jade terrace with central stairs and balustrades, two gold incense burners."),
  peak_affairs: J(PEAK, "1536x1024",
    "the peak's AFFAIRS HALL (执事殿) for tasks: a single-eaved hall with azure roof, an open front with a long counter and shelves of scrolls " +
    "and wooden task tokens hanging on a rack, blank plaque, white jade steps, two potted pines."),
  peak_market: J(PEAK, "1536x1024",
    "the peak's TREASURE MARKET (百宝坊): a small two-storey shop building with azure roofs in the center, flanked symmetrically by two open " +
    "market stalls with azure cloth awnings displaying pill bottles, talismans, swords and jade trinkets on tables, hanging lanterns."),
  peak_rank: J(PEAK, "1024x1024",
    "the peak's RANKING PAVILION (凌云榜阁): a slender two-storey pavilion with azure roofs and in front of it an upright jade ranking board in " +
    "a gold frame whose surface shows rows of glowing light dots (no characters), white jade base and steps."),
  peak_arena: J(PEAK, "1536x1024",
    "the peak's SPARRING PLATFORM (论剑台): a raised OCTAGONAL white jade platform with its wide top surface clearly visible, a gold cloud " +
    "pattern ring inlaid on top, low carved balustrades around the rim, four corner posts with azure pennants, stairs at the front center."),
  peak_alchemy: J(PEAK, "1536x1024",
    "the peak's ALCHEMY HOUSE (丹鼎阁): a compact hall with azure roof and a tall brick chimney releasing white smoke, open front showing a " +
    "bronze alchemy cauldron over a glowing orange fire, shelves of herb jars, white jade steps."),
  peak_herbplot: J(PEAK, "1024x1024",
    "a rectangular SPIRIT HERB GARDEN plot (灵圃) seen from above at 3/4 angle: neat parallel raised soil beds bordered by a low white jade " +
    "curb and a small bamboo fence, rows of glowing spirit herbs (luminous cyan leaves, small gold and violet glowing flowers), a little stone " +
    "water channel along one side. No roof."),
  tile_field: T("tilled dark-brown fertile farm soil in neat straight horizontal furrow rows with a few tiny green sprouts, evenly spaced, " +
    "orderly, rich earthy tones."),
  peak_meditation: J(PEAK, "1536x1024",
    "an ENLIGHTENMENT CLIFF ledge (悟道崖): a flat jutting rocky cliff top with a round smooth white jade meditation platform and a single " +
    "meditation cushion on it, an ancient gnarled pine leaning over it, a small stone incense stand, drifting white clouds around the cliff " +
    "base. No building."),
  peak_teahouse: J(PEAK, "1536x1024",
    "a LISTENING-RAIN TEA PAVILION (听雨茶寮): an open hexagonal-ish wooden tea pavilion with azure roof, rolled bamboo blinds hanging " +
    "from the eaves, a low tea table with cups and a clay teapot, a small charcoal tea stove with a kettle, bamboo groves on both sides."),
  peak_spring: J(PEAK, "1536x1024",
    "a SPIRIT HOT SPRING pool (灵泉): an irregular rounded pool of luminous turquoise water rimmed with smooth grey-white stones and a few " +
    "jade rocks, soft white steam wisps rising, a small stone spout trickling water, a couple of ferns and glowing lotus. No building."),
  peak_cave_mid: J(PEAK, "1536x1024",
    "a mid-grade disciple CAVE DWELLING (中级洞府): a rocky hillside face with a neat arched stone doorway fitted with a wooden double door, " +
    "a small azure-tiled porch roof over the door, a tiny front terrace of white jade with a stone lantern and a potted plant, mossy rocks."),
  peak_plaza_decal: { kind: "edit", ref: "ref_props.png", size: "1024x1024", bg: "transparent", prompt:
    "Use the reference image ONLY as a style guide for chunky crisp 2D pixel art. Straight top-down (orthographic, looking straight down) " +
    "FLAT ground decal: a large circular plaza floor emblem inlaid in pale white jade with gold lines — an eight-trigram (bagua) ring of " +
    "abstract bar symbols around a central swirling cloud medallion, concentric rings of carved cloud patterns, perfectly radially symmetric, " +
    "flat with no perspective, on a fully TRANSPARENT background outside the circle, no text, no shadow." },
};

const GROUPS = {
  p0outer: Object.keys(JOBS).filter((k) => k.startsWith("outer_") || k === "tile_outer" || k === "tile_dirt"),
  p0main: Object.keys(JOBS).filter((k) => k.startsWith("main_")),
  p1peak: Object.keys(JOBS).filter((k) => k.startsWith("peak_") || k === "tile_field"),
};

const args = process.argv.slice(2);
if (!args.length) {
  console.log("job：", Object.keys(JOBS).join(", "), "\n分组：", Object.keys(GROUPS).join(", "));
  process.exit(0);
}
const names = args.flatMap((a) => GROUPS[a] || [a]);
const results = new Array(names.length);
let next = 0;
async function worker() {
  while (next < names.length) {
    const i = next++;
    const n = names[i];
    if (!JOBS[n]) { results[i] = { status: "rejected", reason: new Error("未知 job") }; continue; }
    console.log(`[..] ${n}`);
    try { await callApi(n, { ...JOBS[n], out: path.join(OUT, `${n}.png`) }); results[i] = { status: "fulfilled" }; }
    catch (e) { results[i] = { status: "rejected", reason: e }; }
  }
}
await Promise.all(Array.from({ length: 6 }, worker));
results.forEach((r, i) => { if (r.status === "rejected") console.error(`[fail] ${names[i]}: ${r.reason.message}`); });
process.exit(results.some((r) => r.status === "rejected") ? 1 : 0);
