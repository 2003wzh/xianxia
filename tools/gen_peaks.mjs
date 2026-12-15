// 十一次峰专属内容批量出图：地标 / 地标动画图层 / 地砖 / 本峰插画 / 本峰图标
// 用法：node tools/gen_peaks.mjs <峰拼音|all> [landmark layer tile ill ic]   不写种类则全出
// 输出 tools/gen_raw/peaks/<拼音>_<种类>.png；峰主人物走 gen_outfit.mjs（造型名 fengzhu-<拼音>）
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { callApi } from "./gen_art.mjs";

const TOOLS = path.dirname(fileURLToPath(import.meta.url));
const OUT = path.join(TOOLS, "gen_raw", "peaks");
fs.mkdirSync(OUT, { recursive: true });

const LM = (theme) =>
  "Use the reference image ONLY as a style guide: props from the same top-down 3/4-view 2D pixel-art game " +
  "(chunky crisp pixels, dark ink outline, soft top-left lighting). Draw ONE new landmark in that pixel-art style, MAXIMUM detail, " +
  "majestic and luminous, celestial immortal-sect aesthetic with white jade and gold accents and a dominant " + theme + " color theme. " +
  "Single subject centered and fully visible with a little empty margin, seen from the front in top-down 3/4 view, on a fully TRANSPARENT " +
  "background (alpha, no backdrop color), no ground plane, no cast shadow, no text or letters anywhere, no border. Subject: ";
const LAYER =
  "Use the reference image ONLY as a style guide for chunky crisp 2D pixel art with dark ink outline. Draw ONE single object, centered, " +
  "fully visible, on a fully TRANSPARENT background, no shadow, no text, nothing else. Object: ";
const TILE = (s) => "Use the reference image ONLY as a style guide for chunky crisp 2D pixel art. Straight top-down (orthographic, looking " +
  "straight down) seamless tileable texture filling the ENTIRE square edge to edge: " + s +
  " Even, low contrast so characters stay readable on it, repeating evenly so it tiles seamlessly, no objects, no text, no border, no vignette.";
const ILL = (s) => "Chinese ink-wash painting with soft luminous color washes (gongbi line art + watercolor) on pale rice paper: " + s +
  " Majestic and ethereal, wide landscape composition, no text, no seal, no border.";
const IC = (s) => "Game UI menu icon: a crisp WHITE ink-brush silhouette pictogram, bold readable shape with subtle light-gray ink-wash " +
  "shading inside and a few dry-brush flicks, centered, filling about 70% of the canvas, NO frame, NO background, no text. " +
  "Transparent background. Subject: " + s;

// landmark：静态主体；layer：需要单独动起来的部件（旋转/环绕），没有则省略
export const PEAKS = {
  qinglian: { theme: "jade-green and celadon",
    landmark: "a giant jade-green LOTUS THRONE floating above a small round pond: huge layered translucent jade lotus petals around a flat " +
      "golden seed-pod platform, three slender celadon sword-qi crescents circling it, lily pads and white jade pond rim, faint green glow.",
    tile: "celadon-green jade paving slabs in a neat square grid, each slab with a faint carved lotus outline, thin gold-green joints.",
    ill: "a jade-green peak rising from a vast lotus lake, a giant glowing lotus throne on the water, a lone green-robed swordswoman standing on a petal, sword light like falling petals.",
    ic: "a lotus flower with a straight sword rising vertically through its center." },
  zixiao: { theme: "violet-purple and gold",
    landmark: "a tall slender LIGHTNING-CALLING TOWER: a seven-tier purple-roofed pagoda of dark amethyst stone with gold trim, topped by a tall " +
      "golden lightning rod spire with three ring halos, purple rune lanterns hanging from each tier, crackling violet sparks on the spire.",
    tile: "dark violet amethyst crystal rock ground, faceted flat crystal plates with faint glowing purple veins, natural irregular joints.",
    ill: "a violet stormy peak under swirling purple thunderclouds, a tall pagoda tower struck by forked purple lightning, an old purple-robed thunder cultivator raising his hand.",
    ic: "a forked lightning bolt striking down from a small cloud." },
  shuangtian: { theme: "frost-white and ice-blue",
    landmark: "an ICE CRYSTAL PAGODA: a five-tier pagoda carved from translucent pale-blue ice crystal with frosted white roofs, long icicles " +
      "hanging from every eave, snow piled on the white jade base, a pale-blue glowing core visible inside.",
    tile: "pale grey stone paving slabs dusted with soft white snow, frost patterns in the joints, cool blue-white tones.",
    ill: "a snow-covered peak glittering with ice under a pale moon, a crystal pagoda glowing ice-blue, a cold white-robed man standing in the falling snow.",
    ic: "a six-pointed snowflake inside a square seal shape." },
  liuyun: { theme: "sky-blue and white",
    landmark: "a WIND-CHIME PAVILION on a CLOUD BRIDGE: a light airy two-storey pavilion with sky-blue roofs standing on a short arched white " +
      "plank bridge resting on fluffy clouds, many slender bronze wind chimes and long pale-blue ribbons hanging from the eaves.",
    tile: "pale sky-blue stone paving with flowing carved cloud-swirl patterns, light and airy, soft white highlights.",
    ill: "a peak half hidden in drifting clouds, long rope-and-plank bridges between cliffs, wind chimes and ribbons fluttering, a youthful elder gliding on the wind.",
    ic: "a swirl of wind with three trailing cloud lines." },
  tianyan: { theme: "dark-yellow (xuanhuang) and bronze",
    landmark: "an ARRAY ALTAR: a square dark-yellow stone altar terrace with four bronze pillars at the corners and rune-carved steps, its top " +
      "an EMPTY flat circular stone socket (nothing floating on it).",
    layer: "a perfectly round flat FORMATION DISC seen straight from above: concentric bronze-gold rings engraved with abstract trigram bars, " +
      "star points and spokes, a glowing amber core, radially symmetric, flat with no perspective.",
    tile: "ochre-yellow sandstone ground engraved with faint overlapping geometric array lines and circles, warm earthy tones.",
    ill: "a golden-ochre peak where a gigantic glowing formation disc hovers and slowly turns over the summit, array lines spreading across the mountains, a middle-aged Taoist holding a compass.",
    ic: "a round compass disc with an eight-trigram ring." },
  danxia: { theme: "crimson-red and orange",
    landmark: "an EARTH-FIRE CAULDRON: a huge three-legged bronze-red alchemy cauldron with dragon handles standing on a cracked black volcanic " +
      "rock base with glowing lava fissures, a wide open mouth (flames will be added separately, keep a dark empty opening).",
    tile: "dark crimson-red volcanic rock ground with thin glowing orange lava cracks between flat stones.",
    ill: "a crimson peak glowing at dusk with red clouds, fire vents and a giant cauldron spouting flame on the summit, a red-robed alchemist with a gourd at his waist.",
    ic: "a three-legged alchemy cauldron with a flame above it." },
  zhuxing: { theme: "star-silver and steel-blue",
    landmark: "a METEORITE SWORD FORGE: a massive dark-silver meteorite anvil block with an unfinished glowing-hot sword blade lying on it, a " +
      "heavy hammer leaning beside, a silver-roofed open forge canopy on four pillars behind, bellows and a glowing furnace mouth.",
    tile: "silver-grey metal floor plates with riveted seams and faint star-like engraved patterns, cool metallic sheen.",
    ill: "a silver mountain forge under a starry sky, a meteorite anvil with a glowing sword, sparks flying like stars, a muscular bare-chested smith swinging a hammer.",
    ic: "a hammer crossed over a sword." },
  panshi: { theme: "ancient bronze and earthy brown",
    landmark: "a COLOSSAL STONE GUARDIAN: a huge seated stone statue of a muscular warrior in meditation with bronze bracers, weathered moss, " +
      "and in front of it three giant round training boulders with carved handholds on a rough rock base.",
    tile: "rough coarse brown-grey bedrock ground with natural cracks and pebbles, sturdy and earthy.",
    ill: "a rugged bronze-brown mountain with a colossal stone statue carved into the cliff, giant boulders, a bald muscular body-cultivator lifting a boulder.",
    ic: "a clenched fist in front of a mountain." },
  xuanming: { theme: "deep blue and ghostly cyan",
    landmark: "a SOUL LANTERN TOWER: a tall dark ink-blue stone tower of five tiers, each tier ringed with hanging lanterns burning ghostly " +
      "pale-cyan flames, black-tiled roofs, faint blue mist at the base, mysterious.",
    tile: "dark ink-blue stone slabs in a square grid with faint pale-blue runic lines in the joints, gloomy and quiet.",
    ill: "a gloomy deep-blue peak under a dark night, a tower of ghostly blue lanterns, will-o-wisps floating in the mist, a black-robed mysterious elder.",
    ic: "a lantern with a ghostly flame inside." },
  feihong: { theme: "snow-white feather and silver",
    landmark: "a SWORD FOREST hillside: a small rocky white mound with dozens of ancient swords planted point-down in it at many angles, " +
      "white feather-shaped banners, a white jade stele in the middle (no text).",
    layer: "a single slender flying sword pointing to the RIGHT, silver blade with a soft white glow, white hilt with a feather tassel, horizontal.",
    tile: "white stone paving with faint engraved flowing feather patterns, bright and clean.",
    ill: "a snow-white peak bristling with ancient swords, many flying swords streaking through the sky like white geese, a swordsman with a sword case on his back.",
    ic: "three flying swords in a V formation like geese." },
  guanxing: { theme: "starry night-blue and gold",
    landmark: "a STAR-GAZING TERRACE: a round tiered white jade observatory platform with gold railings and steps, and on top a large " +
      "golden ARMILLARY SPHERE of interlocking rings with a glowing blue star orb in the center.",
    tile: "deep navy-blue stone floor inlaid with tiny gold star dots and thin constellation lines, elegant.",
    ill: "a peak under a vast starry sky with the milky way, a jade observatory with a golden armillary sphere, a white-haired old stargazer pointing at the stars.",
    ic: "an armillary sphere of crossing rings with a star." },
};

function jobsFor(py, kinds) {
  const P = PEAKS[py];
  const out = [];
  const add = (k, job) => { if (!kinds.length || kinds.includes(k)) out.push([`${py}_${k}`, { ...job, out: path.join(OUT, `${py}_${k}.png`) }]); };
  add("landmark", { kind: "edit", ref: "ref_props.png", size: "1536x1024", bg: "transparent", prompt: LM(P.theme) + P.landmark });
  if (P.layer) add("layer", { kind: "edit", ref: "ref_props.png", size: "1024x1024", bg: "transparent", prompt: LAYER + P.layer });
  add("tile", { kind: "edit", ref: "ref_props.png", size: "1024x1024", prompt: TILE(P.tile) });
  add("ill", { kind: "gen", size: "1536x1024", prompt: ILL(P.ill) });
  add("ic", { kind: "gen", size: "1024x1024", extra: { background: "transparent" }, prompt: IC(P.ic) });
  return out;
}

const [who, ...kinds] = process.argv.slice(2);
if (!who) { console.log("峰：", Object.keys(PEAKS).join(", "), "或 all"); process.exit(0); }
const pys = who === "all" ? Object.keys(PEAKS) : who.split(",");
const jobs = pys.flatMap((p) => jobsFor(p, kinds));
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
