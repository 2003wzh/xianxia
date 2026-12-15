// 通用「换装」人物序列帧出图（gen_elder.mjs 的通用版）：定妆三视图 + 逐帧照搬主角动作姿势，只换造型
// 流程：
//   1) node tools/gen_outfit.mjs <造型> design                       出定妆三视图 -> gen_raw/outfit/<造型>/design_3view.png
//   2) Godot art_tool compose 把 design 与主角原序列帧拼成 in_<动作-方向>.png（见 tools/outfit_pipeline.sh）
//   3) node tools/gen_outfit.mjs <造型> all | npc | <动作-方向...>     出 raw_<动作-方向>.png
//   4) Godot art_tool sheet raw 主角原图 -> assets/chars/p-<动作>-<方向>-<造型>.png（与主角帧同尺寸、同锚点）
import path from "node:path";
import fs from "node:fs";
import { fileURLToPath } from "node:url";
import { callApi } from "./gen_art.mjs";

const TOOLS = path.dirname(fileURLToPath(import.meta.url));

// keepFace=true：仍是主角本人（同脸同发型），只换衣服
export const LOOKS = {
  waimen: {
    keepFace: true,
    look:
      "a humble OUTER-SECT disciple uniform of coarse undyed cloth: a short grey-white hemp jacket (短打) crossing left over right, " +
      "sleeves rolled to the forearm and tied with thin grey cord, a plain dark-grey cloth belt sash tied in a simple knot, " +
      "loose grey-white trousers tucked into wrapped grey leg bindings, simple black cloth shoes; a few visible patches and stitches, " +
      "no gold, no embroidery, no jewelry; the hair ribbon on the topknot becomes a plain grey cloth strip",
  },
  zhishi: {
    keepFace: false,
    look:
      "a stern middle-aged sect STEWARD (执事) cultivator: black hair in a neat topknot under a small black gauze cap, short black moustache, " +
      "narrow strict eyes, a long dark-grey (charcoal) official Taoist robe with a lighter grey collar and cuffs, a black leather belt with " +
      "a small brass token plaque hanging at the waist, black cloth boots; plain and practical, no gold embroidery",
  },
  taishang1: {
    keepFace: false,
    look:
      "an ancient Nascent-Soul GRAND ELDER (元婴太上长老), male: very long snow-white hair flowing loose to his waist with a simple white jade hairpin, " +
      "a very long snow-white beard to the belt, long white eyebrows drooping past the eyes, serene but overwhelming gaze, " +
      "a flowing pure-white and pale-azure layered immortal robe with huge wide sleeves, faint silver cloud-and-crane embroidery, " +
      "a pale jade waist sash, a long white horsetail whisk (拂尘) tucked in the crook of his left arm, white cloud boots; " +
      "an aura of immense pressure, otherworldly and dignified",
    must: "He is OLD: his very long snow-white BEARD reaching the belt MUST be clearly visible in EVERY frame, including front-facing frames. ",
  },
  taishang2: {
    keepFace: false,
    look:
      "an ageless Nascent-Soul GRAND ELDER (元婴太上长老), female: silver-white hair in an elegant high bun with a phoenix-shaped white jade crown " +
      "and long hanging pearl tassels, cold beautiful face with sharp eyes, a flowing layered moon-white and deep sky-blue immortal robe, " +
      "translucent pale azure outer gauze shawl drifting around her arms, silver moon-and-cloud embroidery on wide sleeves and hem, " +
      "a white jade belt with a hanging azure jade pendant; icy, aloof, terrifyingly powerful",
  },
  zhangmen: {
    keepFace: false,
    look:
      "the Golden-Core SECT MASTER (掌门): a dignified middle-aged man with long black hair tied up under a tall purple-gold Taoist crown (道冠) " +
      "with a gold hairpin, a neat long black beard, calm commanding eyes, a majestic purple-and-gold Taoist robe with gold cloud-and-dragon " +
      "embroidery on collar, sleeves and hem, a deep-purple inner layer, a gold jade belt with a hanging white jade seal, black-gold cloud boots",
    must: "He is middle-aged: his neat long black BEARD and moustache MUST be clearly visible in EVERY frame, including front-facing frames, and the tall purple-gold crown too. ",
  },
  "neimen-main": {
    keepFace: true,
    look:
      "the most prestigious MAIN-PEAK INNER disciple robe: a pure white long layered robe with fine gold cloud-pattern embroidery on the collar, " +
      "sleeve cuffs and hem, a pale gold inner collar, a white-and-gold waist sash with a small hanging white jade pendant, " +
      "white boots with gold trim; the hair ribbon on the topknot becomes a white silk ribbon with a tiny gold ring; elegant and noble",
  },
  neimen: {
    keepFace: true,
    look:
      "a standard sect INNER disciple robe: a pale sky-azure long robe with white collar and white sleeve cuffs, a darker azure waist sash " +
      "with a small hanging jade pendant, simple cloud-pattern trim on the hem in a slightly darker azure, white-grey boots; " +
      "neat and clean, clearly better than coarse outer-sect clothes but simpler than an elder's",
  },
  // ---- 十一峰峰主（金丹）----
  "fengzhu-qinglian": { keepFace: false, look:
    "a graceful female Golden-Core SWORD CULTIVATOR, peak lord of the Green Lotus Peak: long black hair in a high ponytail with a jade lotus " +
    "hairpin, calm sharp eyes, a flowing jade-green and white layered robe with lotus embroidery, a green waist sash, a sheathed slim sword on her back" },
  "fengzhu-zixiao": { keepFace: false, look:
    "an old THUNDER CULTIVATOR, peak lord of the Purple Empyrean Peak: grey hair in a topknot with a purple-gold crown, long grey beard, fierce " +
    "eyes, a deep-purple Taoist robe with gold lightning-pattern trim, a violet waist sash", must: "His long grey beard MUST be visible in every frame. " },
  "fengzhu-shuangtian": { keepFace: false, look:
    "a cold aloof man, peak lord of the Frost Sky Peak: long straight silver-white hair loose with a thin ice-blue crown, icy pale-blue eyes, " +
    "expressionless face, a pure white robe with pale ice-blue frost-crystal embroidery and a white fur-trimmed collar" },
  "fengzhu-liuyun": { keepFace: false, look:
    "an elder who looks like a cheerful YOUTH, peak lord of the Flowing Cloud Peak: short messy light-brown hair with a sky-blue headband, " +
    "lively eyes, a light sky-blue and white robe with cloud-swirl embroidery and long fluttering ribbons at the waist and sleeves" },
  "fengzhu-tianyan": { keepFace: false, look:
    "a middle-aged ARRAY MASTER Taoist, peak lord of the Heavenly Derivation Peak: black hair in a topknot with a dark-yellow cap, a short goatee, " +
    "thoughtful eyes, a dark-yellow (xuanhuang) Taoist robe with brown trigram-pattern trim, a round bronze compass disc hanging at the waist",
    must: "His goatee MUST be visible in every frame. " },
  "fengzhu-danxia": { keepFace: false, look:
    "a jovial plump ALCHEMIST, peak lord of the Crimson Cloud Peak: reddish-brown hair in a bun, a round face with a short beard, a crimson-red " +
    "robe with orange flame-pattern trim, rolled sleeves, a big brown calabash gourd hanging at his waist" },
  "fengzhu-zhuxing": { keepFace: false, look:
    "a burly muscular BLACKSMITH, peak lord of the Star Forge Peak: bare-chested with huge arms, short spiky dark hair, a thick dark beard, a " +
    "silver-grey leather apron and wide trousers, steel-silver bracers, a silver star-pattern belt", must: "His thick beard MUST be visible in every frame. " },
  "fengzhu-panshi": { keepFace: false, look:
    "a massive BALD BODY-CULTIVATOR, peak lord of the Bedrock Peak: completely bald head, bushy eyebrows, stern face, bronze-tanned skin, a " +
    "sleeveless earthy-brown monk-like vest showing huge muscular arms, bronze arm bracers, a thick rope belt, prayer-bead necklace", must: " The head must be COMPLETELY BALD and shiny in EVERY frame — no hair, no topknot, no bun." },
  "fengzhu-xuanming": { keepFace: false, look:
    "a mysterious elder, peak lord of the Dark Abyss Peak: long black hair partly covering one eye, pale skin, a hooded black robe with deep-blue " +
    "inner layer and pale-cyan soul-rune embroidery, a small lantern with a ghostly cyan flame hanging at the waist" },
  "fengzhu-feihong": { keepFace: false, look:
    "a calm SWORD CULTIVATOR man, peak lord of the Soaring Swan Peak: black hair in a high topknot with a white feather hairpin, sharp eyes, a " +
    "snow-white robe with silver feather embroidery, a long lacquered SWORD CASE (box) strapped on his back with several sword hilts sticking out" },
  "fengzhu-guanxing": { keepFace: false, look:
    "a very old STARGAZER, peak lord of the Star Watching Peak: long white hair and a long white beard, kind wise eyes, a deep night-blue robe " +
    "covered with small gold star and constellation embroidery, a tall star-shaped gold hat", must: "His long white beard MUST be visible in every frame. " },
};

const KEEP_STYLE =
  "Keep EXACTLY the same chibi head-to-body ratio, body size, crisp hi-bit cel-shaded pixel-art style and 1px dark ink outline as the reference. ";
const KEEP_FACE =
  "It is the SAME young man: keep his face, eyes, skin tone and black hair with topknot exactly the same, ONLY replace the clothing. ";

const ACTIONS = ["walk", "idle", "chop", "slash", "thrust", "cast", "dash"];
const DIRS = ["down", "side", "up"];
export const SHEETS = [...ACTIONS.flatMap((a) => DIRS.map((d) => `${a}-${d}`)), "hurt-down", "hurt-side"];
export const NPC_SHEETS = ["walk-down", "walk-side", "walk-up", "idle-down", "idle-side", "idle-up"];

function outDir(name) {
  return path.join(TOOLS, "gen_raw", "outfit", name);
}

function designJob(name) {
  const L = LOOKS[name];
  const who = L.keepFace ? "the same young cultivator now wearing " + L.look : L.look;
  return {
    kind: "edit", size: "1536x1024",
    ref: path.join(TOOLS, "gen_raw", "elder", "ref_player_3view.png"),
    out: path.join(outDir(name), "design_3view.png"),
    prompt:
      "The reference shows a pixel-art character design sheet (front view, side view facing right, back view) of a young cultivator. " +
      "Redraw the SAME 3-view design sheet in the same layout and poses, but change the character into " + who + ". " +
      (L.keepFace ? KEEP_FACE : "") + KEEP_STYLE +
      "Arms relaxed at the sides in all three views. Pure flat white #FFFFFF background, no text, no shadows, no weapon.",
  };
}

function sheetJob(name, key) {
  const L = LOOKS[name];
  const D = outDir(name);
  return {
    kind: "edit", size: "1536x1024",
    ref: path.join(D, `in_${key}.png`),
    out: path.join(D, `raw_${key}.png`),
    prompt:
      "The reference image has TWO parts. TOP ROW: the character design sheet (front / side / back views) of " +
      (L.keepFace ? "a young cultivator wearing " : "") + L.look + ". " +
      "BOTTOM ROW: a 4-frame pixel-art animation sprite sheet of a young cultivator in a light-blue robe. " +
      "Task: output ONLY the bottom 4-frame sprite sheet, redrawn frame-for-frame with the SAME 4 poses, the SAME facing direction, " +
      "the SAME arm/leg positions and the SAME left-to-right order, but with the outfit and look replaced by the design from the top row. " +
      (L.keepFace ? KEEP_FACE : "") + (L.must || "") + KEEP_STYLE +
      "4 frames in one horizontal row with generous empty gaps, all standing on the same ground baseline, on a pure flat white #FFFFFF background. " +
      "NO weapon in hand, NO magic effects, NO shadows, NO text, NO grid lines, do NOT include the top design sheet in the output.",
  };
}

const [name, ...rest] = process.argv.slice(2);
if (!name || !LOOKS[name]) {
  console.log("用法：node tools/gen_outfit.mjs <造型> design|all|npc|<动作-方向...>\n造型：" + Object.keys(LOOKS).join(", "));
  process.exit(0);
}
fs.mkdirSync(outDir(name), { recursive: true });
let keys = rest;
if (rest.includes("all")) keys = SHEETS;
else if (rest.includes("npc")) keys = NPC_SHEETS;
const jobs = keys.map((k) => (k === "design" ? ["design", designJob(name)] : [k, sheetJob(name, k)]));
const results = new Array(jobs.length);
let next = 0;
async function worker() {
  while (next < jobs.length) {
    const i = next++;
    const [k, j] = jobs[i];
    console.log(`[..] ${name} ${k}`);
    try { await callApi(`${name}-${k}`, j); results[i] = { status: "fulfilled" }; }
    catch (e) { results[i] = { status: "rejected", reason: e }; }
  }
}
await Promise.all(Array.from({ length: 6 }, worker));
results.forEach((r, i) => { if (r.status === "rejected") console.error(`[fail] ${jobs[i][0]}: ${r.reason.message}`); });
process.exit(results.some((r) => r.status === "rejected") ? 1 : 0);
