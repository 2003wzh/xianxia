// P2 批量出图：神通图标 36 / 令牌与推荐信 5 / 身份徽记 4 / UI 插画 5
// 用法：node tools/gen_p2.mjs <sk|tk|badge|ill|all|具体名,具体名>
// 输出 tools/gen_raw/p2/<名>.png；后处理见 tools/p2_finalize.sh
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { callApi } from "./gen_art.mjs";

const TOOLS = path.dirname(fileURLToPath(import.meta.url));
const OUT = path.join(TOOLS, "gen_raw", "p2");
fs.mkdirSync(OUT, { recursive: true });

// 神通图标：参考现有 k-* 技能图标（方形、描边画框、深色底、像素绘画）。篇数越高画框越华丽
const FRAME = {
  1: "a plain dark-BRONZE square frame (simple, thin, slightly worn)",
  2: "a polished SILVER-and-JADE square frame with small carved corner ornaments",
  3: "an ornate radiant GOLD square frame with cloud-scroll corner ornaments and tiny inset gems, faint glow along the frame",
  // 主峰《凌霄天书》三张都用最华丽的白玉金框，篇数越高光越盛
  lx: "a magnificent WHITE-JADE and GOLD square frame with ornate cloud-scroll corners, small sword motifs at the corner ornaments and a soft holy glow along the frame",
};
const SK = (tier, theme, s, py) =>
  "Use the reference image ONLY as a style guide: these are skill icons from the same 2D pixel-art xianxia game " +
  "(square icon, painted pixel art with chunky crisp pixels, dark ink outline, a framed square with a dark atmospheric background). " +
  "Draw ONE new square skill icon in exactly that style. The square icon FILLS THE ENTIRE CANVAS edge to edge (no margin, no outer " +
  "background, no drop shadow), bordered by " + FRAME[py === "lingxiao" ? "lx" : tier] + ". Inside the frame: a dark background tinted " + theme +
  ", and one bold readable central image that stays clear when shrunk to 60 pixels: " + s +
  " No text, no letters, no numbers, no characters.";

const SKILLS = {
  qinglian: ["deep jade-green", [
    "three overlapping crescent sword slashes shaped like jade-green lotus petals.",
    "a straight sword standing upright in the middle of a glowing jade lotus-shaped sword domain circle, petals swirling around it.",
    "a single giant sword cleaving downward while a colossal radiant jade lotus blooms wide open behind it, petals of light bursting out."]],
  zixiao: ["deep violet", [
    "an open palm drawing down a crackling purple lightning bolt from a small storm cloud.",
    "nine purple-and-gold lightning bolts striking down from a swirling thundercloud vortex.",
    "a colossal purple-gold thunder pillar smashing down from a storm vortex, the ground cracking apart, a lightning dragon coiling in it."]],
  shuangtian: ["icy dark blue", [
    "a single pointing fingertip shooting a thin frost beam, sharp ice crystals forming around it.",
    "a hand seal pressing down a huge glowing ice-blue rune seal of hexagonal frost patterns.",
    "a vast frozen land erupting with giant jagged ice spikes under a howling blizzard and a pale cold moon."]],
  liuyun: ["sky-blue twilight", [
    "a light boot stepping on a small swirling white cloud with wind speed lines.",
    "a robed silhouette dissolving into wisps of white cloud, leaving two fading afterimages.",
    "a streak of brilliant sky-blue light shooting across distant mountain peaks in an instant, clouds parting in its wake."]],
  tianyan: ["deep ochre-brown", [
    "a glowing golden square formation diagram on the ground with spirit chains binding a small trapped orb in the center.",
    "an octagonal bagua formation with eight glowing gates around it and golden locking chains between them.",
    "a gigantic multi-layered golden formation disc of concentric rings and runes spreading across the whole sky above tiny mountains."]],
  danxia: ["deep crimson", [
    "an open palm holding a small obedient swirling flame shaped into a neat spiral.",
    "a round glowing elixir pill orbited by nine rings of red-gold fire.",
    "a bronze cauldron erupting a giant pillar of crimson fire that burns the whole sky red, flames swirling outward."]],
  zhuxing: ["dark steel-blue with starry specks", [
    "a red-hot sword blade being quenched, plumes of white steam rising.",
    "a smith's hammer striking a glowing sword on an anvil, star-like silver sparks flying.",
    "a glowing star-silver sword with its sword spirit emerging as a luminous phantom dragon, rings of resonating light around it."]],
  panshi: ["dark bronze-brown", [
    "a muscular bronze-skinned forearm with a metallic sheen blocking, iron-like knuckles.",
    "a sitting meditating muscular figure whose whole body shines like polished gold, a hard diamond-like aura around him.",
    "a colossal golden immortal body silhouette with a blazing halo towering behind a small standing figure, cracked rocks at his feet."]],
  xuanming: ["deep midnight blue", [
    "a calm blue soul flame floating between two cupped hands.",
    "a ghostly blue hand seal pulling a pale wailing soul wisp out of the dark.",
    "a robed figure splitting into three glowing translucent blue spirit copies of himself."]],
  feihong: ["pale sky with soft white", [
    "a single silver flying sword soaring diagonally with a trail of white feathers.",
    "one flying sword splitting into five shining light-swords fanning out.",
    "a thousand tiny swords streaming through the sky together forming a brilliant rainbow arc over the clouds."]],
  guanxing: ["starry night navy", [
    "a wide-open eye with a starry galaxy iris seeing a faint glowing aura.",
    "a golden star compass over a star chart with glowing constellation lines.",
    "a burning candle of life fire shielded by a dome of stars, golden fate threads being rewoven around it."]],
  lingxiao: ["luminous white-gold", [
    "a white-gold straight sword radiating sharp rays of sword intent.",
    "eleven differently colored streams of light converging into one radiant white-gold sword.",
    "a single heaven-splitting white-gold sword strike slicing the sky and clouds in half, blinding light pouring through the rift."]],
};

const PROP =
  "Use the reference image ONLY as a style guide: props from the same top-down 3/4-view 2D pixel-art game (chunky crisp pixels, dark ink " +
  "outline, soft top-left lighting). Luminous celestial immortal-sect aesthetic with jade, gold, azure and white tones, MAXIMUM detail. " +
  "Single object centered and fully visible, seen from the front, on a fully TRANSPARENT background (alpha, no backdrop color), " +
  "no cast shadow, no text, no letters or characters anywhere (carvings are abstract patterns only), no border. Object: ";
const TOKENS = {
  "tk-waimen": "a simple rectangular WOODEN identity token plaque with rounded top, carved cloud-scroll pattern and a small sword emblem, a red cord and tassel tied at the top.",
  "tk-neimen": "a smooth pale-green JADE identity token plaque with rounded top, carved azure cloud-and-peak emblem, a blue silk cord and tassel.",
  "tk-zhenchuan": "a precious white JADE identity token plaque inlaid with GOLD filigree patterns and a gold-rimmed sword-and-peak emblem, a golden cord and tassel.",
  "tk-zongmen": "a majestic PURPLE-GOLD sect command token: a heavy ornate tablet of purple jade framed in gold with a coiling dragon border and a glowing emblem, a purple cord and tassel.",
  "tk-letter": "a folded recommendation letter: an envelope of aged cream paper tied with a thin red string, sealed with a round red wax seal with an abstract cloud pattern.",
};
const BADGE = "Use the reference image ONLY as a style guide for chunky crisp 2D pixel art with dark ink outline. Draw ONE round emblem " +
  "medallion seen straight from the front, centered, filling most of the canvas, on a fully TRANSPARENT background, no shadow, no text, " +
  "no letters or characters. Emblem: ";
const BADGES = {
  "badge_waimen": "a round WOODEN medallion with a carved cloud ring and a simple sword over a mountain peak in the center, warm brown tones.",
  "badge_neimen": "a round pale-green JADE medallion with an azure cloud ring and a sword over twin peaks in the center, soft jade glow.",
  "badge_zhenchuan": "a round white JADE medallion with a GOLD filigree rim, a golden sword over three peaks, small gems around the ring.",
  "badge_zongmen": "a round PURPLE-GOLD medallion with a coiling gold dragon around the rim and a radiant sword over a crown of peaks, glowing.",
};
const ILL = (s) => "Chinese ink-wash painting with soft luminous color washes (gongbi line art + watercolor) on pale rice paper: " + s +
  " Majestic and ethereal, wide landscape composition, no text, no seal, no border.";
const ILLS = {
  ill_outer_tournament: "a grand stone sect arena on a mountain terrace surrounded by cheering disciples in white robes on tiered stands, two young disciples dueling in the center, one with a sword and one with palm qi, banners fluttering, misty peaks behind.",
  ill_apprentice: "inside a solemn ancestral hall with tall pillars and incense smoke, rows of ancestor tablets on an altar, a young disciple kneeling and bowing before a dignified white-haired master seated in front, golden light from the doorway.",
  ill_alchemy: "an alchemist in robes sitting before a great bronze pill furnace, roaring spirit fire under it, glowing herbs floating around, a golden elixir pill rising from the furnace in radiant light.",
  ill_furnace_fail: "a pill furnace exploding in a burst of fire and black smoke inside a stone alchemy room, shards flying, a robed alchemist thrown back with flames wrapping his sleeves, dramatic and dangerous.",
  ill_peak_lingxiao: "a panorama of the main peak of a celestial sword sect: a towering white-jade mountain crowned with golden palaces and halls, a long stone stairway winding up, eleven smaller peaks around it linked by bridges and clouds, cranes flying, a radiant floating book of light above the summit.",
};

const ALL = {};
for (const [py, [theme, arr]] of Object.entries(SKILLS))
  arr.forEach((s, i) => { ALL[`sk-${py}-${i + 1}`] = { group: "sk", kind: "edit", ref: path.join(OUT, "ref_skill.png"), size: "1024x1024", prompt: SK(i + 1, theme, s, py) }; });
for (const [k, s] of Object.entries(TOKENS)) ALL[k] = { group: "tk", kind: "edit", ref: "ref_props.png", size: "1024x1024", bg: "transparent", prompt: PROP + s };
for (const [k, s] of Object.entries(BADGES)) ALL[k] = { group: "badge", kind: "edit", ref: "ref_props.png", size: "1024x1024", bg: "transparent", prompt: BADGE + s };
for (const [k, s] of Object.entries(ILLS)) ALL[k] = { group: "ill", kind: "gen", size: "1536x1024", prompt: ILL(s) };

const arg = process.argv[2];
if (!arg) { console.log("组：sk tk badge ill all，或名字逗号分隔：", Object.keys(ALL).join(" ")); process.exit(0); }
const names = arg === "all" ? Object.keys(ALL) : ["sk", "tk", "badge", "ill"].includes(arg)
  ? Object.keys(ALL).filter((k) => ALL[k].group === arg) : arg.split(",");
const jobs = names.map((k) => { const { group, ...j } = ALL[k]; return [k, { ...j, out: path.join(OUT, `${k}.png`) }]; });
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
