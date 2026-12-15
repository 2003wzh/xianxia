// 炼丹 · 灵焰美术：丹炉 4 档（场景摆件，图标由摆件缩小）、灵焰火焰 8 帧、灵焰图标、炸炉/自焚/成丹/失败特效
// 用法：node tools/gen_alchemy.mjs <job...|furnace|flame|flameicon|fx|all>
// 特效类是纯黑底网格帧，处理：art_tool fxsheet raw out 列 行 格边长 [color|gray|smoke]
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { callApi } from "./gen_art.mjs";

const TOOLS = path.dirname(fileURLToPath(import.meta.url));
const OUT = path.join(TOOLS, "gen_raw", "alchemy");
fs.mkdirSync(OUT, { recursive: true });

const PROP =
  "Use the reference image ONLY as a style guide: props from the same top-down 3/4-view 2D pixel-art game (chunky crisp pixels, dark ink " +
  "outline, soft top-left lighting). Draw ONE new object in that pixel-art style with rich detail, a single object centered and fully visible, " +
  "seen from the front in top-down 3/4 view, on a fully TRANSPARENT background (alpha, no backdrop color), no cast shadow, no ground, no text. Object: ";
const GRID = (cols, rows, n) =>
  `A 2D game visual-effect animation sprite sheet: exactly ${n} sequential frames laid out in a strict grid of ${cols} columns and ${rows} rows ` +
  "(read left-to-right, top row first), every frame centered inside its own equal cell, each effect kept well inside its cell with generous " +
  "empty margins so nothing touches or crosses into neighbouring cells, and the effect stays at the SAME position and SAME size in every cell. " +
  "Pure solid black #000000 background everywhere, no grid lines, no borders, no text, no numbers, no characters, no ground. Glowing luminous " +
  "energy in a crisp high-quality hand-painted pixel-art anime VFX style (premium 16-bit action RPG), bright saturated core fading to soft glow. Animation: ";
const FLAME = (desc) => GRID(4, 2, 8) +
  "a seamlessly LOOPING burning flame seen from the front, rising from a flat base at the bottom of each cell (as if burning inside a furnace " +
  "mouth), tall teardrop flame with flickering tongues; the 8 frames show one smooth flicker cycle where the tongues sway and lick upward and " +
  "frame 8 flows back into frame 1. Flame colors: " + desc;

export const JOBS = {
  furnace_t1: { size: "1024x1024", bg: "transparent", prompt: PROP +
    "a plain crude IRON alchemy furnace: a squat dark cast-iron round pot furnace on three stubby legs, a simple lid with a knob, a small square " +
    "fire door at the front with a faint orange glow, some rust spots. Humble, low tier." },
  furnace_t2: { size: "1024x1024", bg: "transparent", prompt: PROP +
    "a BRONZE alchemy cauldron: a classic three-legged round bronze ding with two upright handles, green patina, simple cloud relief band, " +
    "a domed lid with a lion knob, orange glow from the vents. Mid tier." },
  furnace_t3: { size: "1024x1024", bg: "transparent", prompt: PROP +
    "a JADE alchemy tripod: an elegant tall three-legged cauldron carved from luminous white-green jade with gold rims and gold dragon handles, " +
    "a tiered pagoda-like lid with a glowing pearl finial, soft cyan spirit glow from the vents. High tier, refined." },
  furnace_t4: { size: "1024x1024", bg: "transparent", prompt: PROP +
    "a DIVINE alchemy cauldron: a magnificent square four-legged golden ding wrapped by two coiling golden dragons, inlaid with glowing azure " +
    "and violet runes (abstract, no letters), a lid crowned by a radiant phoenix, floating golden light motes and a faint halo around it. Supreme tier, dazzling." },
  flame_zhishi: { size: "1536x1024", prompt: FLAME("ordinary warm ORANGE fire with a yellow-white core and red tips, plain and steady.") },
  flame_qingmu: { size: "1536x1024", prompt: FLAME("spirit JADE-GREEN fire with a pale mint-white core and emerald tips, tiny leaf-shaped sparks.") },
  flame_chiyan: { size: "1536x1024", prompt: FLAME("fierce CRIMSON-RED fire with a hot orange-white core, deep red tongues, scattering ember sparks.") },
  flame_jiuyou: { size: "1536x1024", prompt: FLAME("eerie NETHER fire in deep VIOLET and dark purple with a pale lilac core and inky dark-purple edges, ghostly wisps.") },
  flame_zixiao: { size: "1536x1024", prompt: FLAME("bright PURPLE-VIOLET fire with a white core and small crackling lilac-white ELECTRIC ARCS jumping around the tongues.") },
  flame_tiandi: { size: "1536x1024", prompt: FLAME("the most magnificent heavenly fire: brilliant GOLD-WHITE core with shimmering RAINBOW (iridescent) tongues, gold sparkles and a radiant halo.") },
  furnace_explode: { size: "1536x1024", prompt: GRID(4, 2, 8) +
    "an alchemy FURNACE EXPLOSION seen from the front: frame1 cracks of bright orange light, frame2 a white-hot flash, frame3-4 a big round " +
    "fireball of orange and yellow with flying bronze shards and fragments, frame5-6 the fireball expanding into rolling flames and smoke " +
    "rings, frame7 dispersing embers and sparks, frame8 last few glowing embers." },
  self_burn: { size: "1536x1024", prompt: GRID(4, 2, 8) +
    "a LOOPING body-engulfing fire aura meant to be overlaid on a standing person (person NOT drawn): a tall human-height column of " +
    "orange-red flames shaped like a person-sized hollow silhouette, tongues of fire licking upward around where the body would be, embers " +
    "flying; 8 frames of a smooth flicker cycle." },
  alch_success: { size: "1536x1024", prompt: GRID(3, 2, 6) +
    "an alchemy SUCCESS effect: frame1 a small golden glint, frame2 a burst of golden light rays, frame3 a perfectly ROUND SPHERICAL golden elixir pill (a small ball like a pearl, NOT a capsule, NOT oblong) rising " +
    "with a radiant halo, frame4 the round ball-shaped pill at peak with sparkling stars around, frame5 gold sparkles spiraling, frame6 fading sparkles." },
  alch_fail: { size: "1536x1024", prompt: GRID(3, 2, 6) +
    "an alchemy FAILURE puff of thick SMOKE rendered in light grey and white on black: frame1 a small puff, frame2-3 a billowing cloud of " +
    "smoke rising, frame4 large rolling smoke clouds, frame5-6 the smoke thinning and drifting away. No fire, no color, only grey-white smoke." },
};
for (const f of ["zhishi", "qingmu", "chiyan", "jiuyou", "zixiao", "tiandi"]) {
  const desc = {
    zhishi: "a plain bronze oil lamp holding a small ordinary orange flame",
    qingmu: "a small glass lantern with a jade frame holding a green spirit flame",
    chiyan: "a red-glazed porcelain bottle with a crimson flame dancing at its mouth",
    jiuyou: "a black jade bottle with a violet ghostly flame swirling inside",
    zixiao: "a crystal orb lantern holding a purple flame with tiny lightning arcs",
    tiandi: "an exquisite golden lotus lamp holding a radiant gold-white rainbow flame with a halo",
  }[f];
  JOBS[`icon_flame_${f}`] = { size: "1024x1024", bg: "transparent", prompt: PROP + desc + ". Item icon, compact and readable." };
}

const GROUPS = {
  furnace: Object.keys(JOBS).filter((k) => k.startsWith("furnace_t")),
  flame: Object.keys(JOBS).filter((k) => k.startsWith("flame_")),
  flameicon: Object.keys(JOBS).filter((k) => k.startsWith("icon_flame_")),
  fx: ["furnace_explode", "self_burn", "alch_success", "alch_fail"],
  all: Object.keys(JOBS),
};
const args = process.argv.slice(2);
if (!args.length) { console.log(Object.keys(JOBS).join(", ")); process.exit(0); }
const names = args.flatMap((a) => GROUPS[a] || [a]);
const results = new Array(names.length);
let next = 0;
async function worker() {
  while (next < names.length) {
    const i = next++;
    const n = names[i];
    const j = JOBS[n];
    console.log(`[..] ${n}`);
    try {
      const job = j.bg ? { kind: "edit", ref: "ref_props.png", ...j } : { kind: "gen", ...j };
      await callApi(n, { ...job, out: path.join(OUT, `${n}.png`) });
      results[i] = { status: "fulfilled" };
    } catch (e) { results[i] = { status: "rejected", reason: e }; }
  }
}
await Promise.all(Array.from({ length: 6 }, worker));
results.forEach((r, i) => { if (r.status === "rejected") console.error(`[fail] ${names[i]}: ${r.reason.message}`); });
process.exit(results.some((r) => r.status === "rejected") ? 1 : 0);
