// 筑基前辈专属形象：定妆三视图 + 23 张动作帧（逐帧照搬主角动作姿势，只换人物造型，保证握兵锚点基本对齐）
// 用法：node tools/gen_elder.mjs design            先出定妆三视图
//       node tools/gen_elder.mjs <动作-方向...>      如 walk-down slash-side；all = 全部 23 张
import path from "node:path";
import { fileURLToPath } from "node:url";
import { callApi } from "./gen_art.mjs";

const TOOLS = path.dirname(fileURLToPath(import.meta.url));
const OUT = path.join(TOOLS, "gen_raw", "elder");

export const ELDER_LOOK =
  "an elderly Zhuji-realm (Foundation Establishment) xianxia cultivator master: long flowing silver-white hair gathered into a tall topknot " +
  "held by an ornate black-and-gold jade crown (玉冠) with a gold hairpin, long silky white beard reaching his chest, bushy white eyebrows, " +
  "calm narrow stern eyes, a deep ink-black layered Taoist robe with gold cloud-pattern embroidery on the collar, wide sleeve cuffs and hem, " +
  "a crimson inner collar, a dark-gold waist sash with a small hanging green jade pendant, black cloud-toe boots";

const KEEP_STYLE =
  "Keep EXACTLY the same chibi head-to-body ratio, body size, crisp hi-bit cel-shaded pixel-art style and 1px dark ink outline as the reference. ";

const ACTIONS = ["walk", "idle", "chop", "slash", "thrust", "cast", "dash"];
const DIRS = ["down", "side", "up"];
export const SHEETS = [...ACTIONS.flatMap((a) => DIRS.map((d) => `${a}-${d}`)), "hurt-down", "hurt-side"];

function sheetJob(key) {
  return {
    kind: "edit", size: "1536x1024",
    ref: path.join(OUT, `in_${key}.png`),
    out: path.join(OUT, `raw_${key}.png`),
    prompt:
      "The reference image has TWO parts. TOP ROW: the character design sheet (front / side / back views) of " + ELDER_LOOK + ". " +
      "BOTTOM ROW: a 4-frame pixel-art animation sprite sheet of a different young cultivator. " +
      "Task: output ONLY the bottom 4-frame sprite sheet, redrawn frame-for-frame with the SAME 4 poses, the SAME facing direction, " +
      "the SAME arm/leg/sleeve positions and the SAME left-to-right order, but with the character replaced by the elder from the top row " +
      "(white hair topknot with jade crown, long white beard, ink-black gold-trimmed robe). " + KEEP_STYLE +
      "4 frames in one horizontal row with generous empty gaps, all standing on the same ground baseline, on a pure flat white #FFFFFF background. " +
      "NO weapon in hand, NO magic effects, NO shadows, NO text, NO grid lines, do NOT include the top design sheet in the output.",
  };
}

const designJob = {
  kind: "edit", size: "1536x1024",
  ref: path.join(OUT, "ref_player_3view.png"),
  out: path.join(OUT, "design_3view.png"),
  prompt:
    "The reference shows a pixel-art character design sheet (front view, side view facing right, back view) of a young cultivator. " +
    "Redraw the SAME 3-view design sheet in the same layout and poses, but change the character into " + ELDER_LOOK + ". " +
    KEEP_STYLE + "Arms relaxed at his sides in all three views. Pure flat white #FFFFFF background, no text, no shadows, no weapon.",
};

const args = process.argv.slice(2);
const keys = args.includes("all") ? SHEETS : args;
const jobs = keys.map((k) => (k === "design" ? ["design", designJob] : [k, sheetJob(k)]));
// 限 6 路并发，避免中转站限流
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
