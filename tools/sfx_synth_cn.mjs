// 东方乐器物理建模合成：编钟、磬、古筝拨弦/刮奏、木鱼、剑鸣。
// 不是简单的正弦"哔"声：钟和磬用真实乐器测得的非谐波泛音比例，各泛音独立衰减并带轻微拍频；
// 古筝用 Karplus-Strong 弦振动模型，带拨弦位置和按音滑音。
// 用法：node tools/sfx_synth_cn.mjs <输出目录>
import { writeWav } from "./sfx_cut.mjs";
import path from "node:path";

const R = 44100;
const out = process.argv[2] || "sfx_cn";

function rng(seed) { let s = seed >>> 0; return () => ((s = (s * 1664525 + 1013904223) >>> 0) / 4294967296) * 2 - 1; }

// 模态合成：partials = [频率比, 相对幅度, 衰减时间(秒)]
function modal(f0, partials, dur, opts = {}) {
  const n = Math.floor(dur * R), x = new Float32Array(n), rnd = rng(opts.seed || 1);
  for (const [ratio, amp, t60] of partials) {
    const f = f0 * ratio; if (f > R * 0.45) continue;
    const beat = 1 + (opts.beat || 0.0015) * rnd();   // 每个泛音一对略失谐的分量 → 自然拍频
    const ph1 = Math.random() * 6.28, ph2 = Math.random() * 6.28, k = 6.91 / t60;
    for (let i = 0; i < n; i++) {
      const t = i / R, e = Math.exp(-k * t);
      x[i] += amp * e * 0.5 * (Math.sin(2 * Math.PI * f * t + ph1) + Math.sin(2 * Math.PI * f * beat * t + ph2));
    }
  }
  // 敲击瞬态：一小段滤波噪声
  const strike = opts.strike ?? 0.3, rn = rng(7);
  let lp = 0;
  for (let i = 0; i < Math.min(n, R * 0.012); i++) {
    lp += 0.35 * (rn() - lp);
    x[i] += strike * lp * (1 - i / (R * 0.012));
  }
  for (let i = 0; i < Math.min(n, 88); i++) x[i] *= i / 88;
  return x;
}

// 编钟（青铜钟）泛音比例：低音"哼音"0.5、基音 1、小三度 1.19 …
const BELL = [[0.5, 0.55, 3.2], [1, 1, 2.6], [1.19, 0.6, 2.0], [1.5, 0.45, 1.6], [2, 0.5, 1.3], [2.5, 0.25, 0.9], [2.66, 0.3, 0.8], [3.01, 0.2, 0.6], [4.16, 0.15, 0.45], [5.43, 0.1, 0.3], [6.8, 0.06, 0.2]];
// 石磬 / 剑身（自由振动的板、杆）比例
const BAR = [[1, 1, 1.0], [2.756, 0.5, 0.55], [5.404, 0.28, 0.3], [8.933, 0.14, 0.16]];

function mixInto(dst, src, at, gain = 1) {
  const o = Math.floor(at * R);
  for (let i = 0; i < src.length && o + i < dst.length; i++) dst[o + i] += src[i] * gain;
}

// Karplus-Strong 古筝：pos = 拨弦位置，bend = 结尾按音上滑（半音数）
function zheng(f0, dur, opts = {}) {
  const n = Math.floor(dur * R), x = new Float32Array(n), rnd = rng(opts.seed || 3);
  let period = R / f0, N = Math.ceil(period) + 2;
  const buf = new Float32Array(N + 4);
  const pos = opts.pos || 0.18;
  // 拨弦激励：三角形位移 + 少量噪声
  for (let i = 0; i < N; i++) { const u = i / N; buf[i] = (u < pos ? u / pos : (1 - u) / (1 - pos)) * 0.8 + rnd() * 0.2; }
  let idx = 0, prev = 0;
  const damp = opts.damp || 0.996, bright = opts.bright || 0.5;
  for (let i = 0; i < n; i++) {
    const t = i / R;
    const bend = opts.bend ? Math.pow(2, (opts.bend * Math.min(1, Math.max(0, (t - opts.bendAt) / 0.18))) / 12) : 1;
    const p = period / bend;
    const rd = idx - p;
    const j = Math.floor(rd), f = rd - j;
    const a = buf[((j % N) + N) % N], b = buf[(((j + 1) % N) + N) % N];
    const y = a * (1 - f) + b * f;
    const filt = damp * (bright * y + (1 - bright) * prev);
    prev = y;
    buf[idx % N] = filt;
    idx++;
    x[i] = y;
  }
  // 琴身共鸣：简单的两个共振峰
  let s1 = 0, s2 = 0, v1 = 0, v2 = 0;
  const w1 = 2 * Math.PI * 220 / R, w2 = 2 * Math.PI * 560 / R;
  for (let i = 0; i < n; i++) {
    v1 += w1 * (x[i] - s1) - 0.02 * v1; s1 += w1 * v1;
    v2 += w2 * (x[i] - s2) - 0.03 * v2; s2 += w2 * v2;
    x[i] = x[i] * 0.8 + s1 * 0.12 + s2 * 0.08;
  }
  for (let i = 0; i < n; i++) x[i] *= Math.min(1, (n - i) / (R * 0.05));
  return x;
}

function muyu(f, dur) {
  const n = Math.floor(dur * R), x = new Float32Array(n), rnd = rng(11);
  // 木腔共振：衰减很快的两个模态 + 敲击声
  const parts = [[f, 1, 0.09], [f * 2.3, 0.4, 0.05], [f * 3.9, 0.2, 0.03]];
  for (const [ff, a, t60] of parts) { const k = 6.91 / t60; for (let i = 0; i < n; i++) x[i] += a * Math.exp(-k * i / R) * Math.sin(2 * Math.PI * ff * i / R); }
  let lp = 0; for (let i = 0; i < R * 0.004 && i < n; i++) { lp += 0.6 * (rnd() - lp); x[i] += lp * 0.6; }
  return x;
}

// 五声音阶（宫商角徵羽）D 调
const PENTA = [293.66, 329.63, 369.99, 440.0, 493.88, 587.33, 659.25, 739.99, 880.0, 987.77];
const files = {};

files["cn_bianzhong_low"] = modal(146.8, BELL, 3.2, { seed: 2 });
files["cn_bianzhong_mid"] = modal(293.7, BELL, 2.6, { seed: 4 });
files["cn_bianzhong_high"] = modal(587.3, BELL, 1.8, { seed: 5 });
{ // 编钟三音：突破
  const x = new Float32Array(Math.floor(3.6 * R));
  mixInto(x, modal(293.7, BELL, 3.0, { seed: 6 }), 0, 1);
  mixInto(x, modal(440.0, BELL, 2.6, { seed: 7 }), 0.22, 0.8);
  mixInto(x, modal(587.3, BELL, 2.6, { seed: 8 }), 0.44, 0.75);
  files["cn_bianzhong_chord"] = x;
}
files["cn_qing"] = modal(880, BAR, 1.4, { seed: 9, strike: 0.15 });
files["cn_qing_low"] = modal(523.3, BAR, 1.8, { seed: 10, strike: 0.15 });
files["cn_jianming"] = modal(2093, BAR.map(([r, a, t]) => [r, a, t * 1.6]), 1.6, { seed: 12, strike: 0.05, beat: 0.004 });
files["cn_jianming_low"] = modal(1396, BAR.map(([r, a, t]) => [r, a, t * 1.4]), 1.4, { seed: 13, strike: 0.08, beat: 0.005 });
files["cn_zheng_ding"] = zheng(587.33, 1.4, { seed: 14 });
files["cn_zheng_bend"] = zheng(440.0, 1.6, { seed: 15, bend: 2, bendAt: 0.25 });
{ // 两音：拾取
  const x = new Float32Array(Math.floor(1.3 * R));
  mixInto(x, zheng(659.25, 1.1, { seed: 16 }), 0, 1);
  mixInto(x, zheng(880.0, 1.1, { seed: 17 }), 0.09, 0.9);
  files["cn_zheng_two"] = x;
}
{ // 刮奏：突破/升级
  const x = new Float32Array(Math.floor(2.2 * R));
  PENTA.forEach((f, i) => mixInto(x, zheng(f, 1.4, { seed: 20 + i, damp: 0.995 }), i * 0.045, 0.7));
  files["cn_zheng_gliss"] = x;
}
files["cn_muyu"] = muyu(780, 0.25);
files["cn_muyu_low"] = muyu(520, 0.3);

for (const [k, v] of Object.entries(files)) writeWav(path.join(out, k + ".wav"), v);
console.log("synth", Object.keys(files).length, "->", out);
