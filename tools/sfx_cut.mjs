// 音效切割工具：读任意 PCM/浮点 WAV（含 96kHz、24bit、立体声），转成游戏用的 44.1kHz 16bit 单声道短音效。
// 用法：
//   node tools/sfx_cut.mjs auto <in.wav> <out_prefix> [maxHits=4] [maxDur=1.2]
//       自动找出录音里的每一"击"（能量突起），各自裁成一个文件：out_prefix_1.wav ...
//   node tools/sfx_cut.mjs cut <in.wav> <out.wav> <start秒> <时长秒> [fadeOut秒]
//       手动截取一段
// 输出统一：峰值归一到 -1 dBFS，开头 4ms 淡入，结尾按能量自动收尾或淡出。
import fs from "node:fs";
import path from "node:path";

const RATE = 44100;

export function readWav(file) {
  const b = fs.readFileSync(file);
  if (b.toString("ascii", 0, 4) !== "RIFF" || b.toString("ascii", 8, 12) !== "WAVE") throw new Error("not wav: " + file);
  let p = 12, fmt = null, data = null;
  while (p + 8 <= b.length) {
    const id = b.toString("ascii", p, p + 4);
    const sz = b.readUInt32LE(p + 4);
    if (id === "fmt ") {
      let tag = b.readUInt16LE(p + 8);
      const ch = b.readUInt16LE(p + 10), rate = b.readUInt32LE(p + 12), bits = b.readUInt16LE(p + 22);
      if (tag === 0xfffe) tag = b.readUInt16LE(p + 32);
      fmt = { tag, ch, rate, bits };
    } else if (id === "data") {
      data = b.subarray(p + 8, Math.min(b.length, p + 8 + sz));
    }
    p += 8 + sz + (sz & 1);
  }
  if (!fmt || !data) throw new Error("bad wav: " + file);
  const bps = fmt.bits / 8, frames = Math.floor(data.length / (bps * fmt.ch));
  const mono = new Float32Array(frames);
  for (let i = 0; i < frames; i++) {
    let s = 0;
    for (let c = 0; c < fmt.ch; c++) {
      const o = (i * fmt.ch + c) * bps;
      let v;
      if (fmt.tag === 3) v = bps === 4 ? data.readFloatLE(o) : data.readDoubleLE(o);
      else if (bps === 2) v = data.readInt16LE(o) / 32768;
      else if (bps === 3) v = data.readIntLE(o, 3) / 8388608;
      else if (bps === 4) v = data.readInt32LE(o) / 2147483648;
      else v = (data[o] - 128) / 128;
      s += v;
    }
    mono[i] = s / fmt.ch;
  }
  return { rate: fmt.rate, samples: mono };
}

// 抗混叠低通（加窗 sinc）后线性插值重采样
export function resample(x, from, to) {
  if (from === to) return x;
  let src = x;
  if (to < from) {
    const fc = (0.45 * to) / from, taps = 63, h = new Float32Array(taps), m = (taps - 1) / 2;
    let sum = 0;
    for (let i = 0; i < taps; i++) {
      const t = i - m;
      const sinc = t === 0 ? 2 * fc : Math.sin(2 * Math.PI * fc * t) / (Math.PI * t);
      h[i] = sinc * (0.42 - 0.5 * Math.cos((2 * Math.PI * i) / (taps - 1)) + 0.08 * Math.cos((4 * Math.PI * i) / (taps - 1)));
      sum += h[i];
    }
    for (let i = 0; i < taps; i++) h[i] /= sum;
    src = new Float32Array(x.length);
    for (let i = 0; i < x.length; i++) {
      let a = 0;
      for (let k = 0; k < taps; k++) { const j = i + k - m; if (j >= 0 && j < x.length) a += x[j] * h[k]; }
      src[i] = a;
    }
  }
  const n = Math.floor((x.length * to) / from), out = new Float32Array(n), r = from / to;
  for (let i = 0; i < n; i++) {
    const t = i * r, j = Math.floor(t), f = t - j;
    out[i] = (src[j] || 0) * (1 - f) + (src[j + 1] || 0) * f;
  }
  return out;
}

export function writeWav(file, x) {
  let peak = 1e-6;
  for (const v of x) peak = Math.max(peak, Math.abs(v));
  const g = 0.891 / peak; // -1 dBFS
  const b = Buffer.alloc(44 + x.length * 2);
  b.write("RIFF", 0); b.writeUInt32LE(36 + x.length * 2, 4); b.write("WAVE", 8);
  b.write("fmt ", 12); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22);
  b.writeUInt32LE(RATE, 24); b.writeUInt32LE(RATE * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34);
  b.write("data", 36); b.writeUInt32LE(x.length * 2, 40);
  for (let i = 0; i < x.length; i++) b.writeInt16LE(Math.max(-32767, Math.min(32767, Math.round(x[i] * g * 32767))), 44 + i * 2);
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, b);
}

function fade(x, fin, fout) {
  const a = Math.floor(fin * RATE), z = Math.floor(fout * RATE);
  for (let i = 0; i < a && i < x.length; i++) x[i] *= i / a;
  for (let i = 0; i < z && i < x.length; i++) x[x.length - 1 - i] *= i / z;
  return x;
}

function frameDb(x, hop) {
  const n = Math.floor(x.length / hop), db = new Float32Array(n);
  for (let f = 0; f < n; f++) {
    let s = 0;
    for (let i = f * hop; i < (f + 1) * hop; i++) s += x[i] * x[i];
    db[f] = 10 * Math.log10(s / hop + 1e-12);
  }
  return db;
}

export function load44(file) {
  const w = readWav(file);
  return resample(w.samples, w.rate, RATE);
}

// 自动找"击"：能量从安静处跃升 >= 18dB 视为一次起音；结尾在能量跌到峰值 -42dB 或达到 maxDur
export function autoHits(x, maxHits, maxDur) {
  const hop = Math.floor(RATE * 0.01), db = frameDb(x, hop);
  const sorted = Array.from(db).sort((a, b) => a - b);
  const floor = sorted[Math.floor(sorted.length * 0.2)];
  const hits = [];
  let f = 0;
  while (f < db.length) {
    // 录音开头之前视为静音，这样一开头就响的素材也能被识别
    const prevMin = f < 8 ? -120 : Math.min(...db.slice(f - 8, f));
    if (db[f] - prevMin >= 18 && db[f] > floor + 20) {
      let pk = f, end = f;
      const lim = Math.min(db.length, f + Math.floor(maxDur / 0.01));
      for (let g = f; g < lim; g++) { if (db[g] > db[pk]) pk = g; }
      end = pk;
      while (end < lim && db[end] > db[pk] - 42) end++;
      hits.push({ s: Math.max(0, f - 1) * hop, e: end * hop, peak: db[pk] });
      f = end + 5;
    } else f++;
  }
  if (!hits.length) {
    // 渐强类素材（吼叫、蓄力）没有明显起音：从能量首次超过峰值 -30dB 处开始截 maxDur
    let pk = 0;
    for (let g = 0; g < db.length; g++) if (db[g] > db[pk]) pk = g;
    let s = 0;
    while (s < pk && db[s] < db[pk] - 30) s++;
    let e = Math.min(db.length, s + Math.floor(maxDur / 0.01));
    while (e > pk + 1 && db[e - 1] < db[pk] - 42) e--;
    hits.push({ s: s * hop, e: e * hop, peak: db[pk] });
  }
  hits.sort((a, b) => b.peak - a.peak);
  return hits.slice(0, maxHits).sort((a, b) => a.s - b.s).map((h) => {
    const seg = x.slice(h.s, h.e);
    return fade(seg, 0.004, Math.min(0.08, (h.e - h.s) / RATE / 3));
  });
}

export function cut(x, start, dur, fadeOut = 0.15) {
  const s = Math.floor(start * RATE), e = Math.min(x.length, s + Math.floor(dur * RATE));
  return fade(x.slice(s, e), 0.004, fadeOut);
}

if (process.argv[1] && process.argv[1].endsWith("sfx_cut.mjs")) {
  const [mode, inp, out, a, b, c] = process.argv.slice(2);
  if (mode === "cut") {
    // 先在原采样率下截段再重采样，处理几百 MB 的长录音也很快
    const w = readWav(inp);
    const s = Math.max(0, Math.floor(Number(a) * w.rate)), e = Math.min(w.samples.length, s + Math.ceil(Number(b) * w.rate));
    const seg = resample(w.samples.slice(s, e), w.rate, RATE);
    writeWav(out, fade(seg, 0.004, c ? Number(c) : 0.15));
    console.log("cut ->", out);
    process.exit(0);
  }
  const x = load44(inp);
  if (mode === "auto") {
    const segs = autoHits(x, Number(a || 4), Number(b || 1.2));
    segs.forEach((s, i) => writeWav(`${out}_${i + 1}.wav`, s));
    console.log(path.basename(inp), "->", segs.length, "hits");
  } else if (mode === "cut") {
    writeWav(out, cut(x, Number(a), Number(b), c ? Number(c) : 0.15));
    console.log("cut ->", out);
  } else console.log("usage: auto|cut");
}
