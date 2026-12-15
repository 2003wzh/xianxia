"""
GPT Pixel-Art Sprite Sheet Generator & Normalizer for 仙途 (xiantu_2d) — Unified Style v2
- Reads API credentials from tools/.env.local (never hardcoded or echoed)
- Calls sixoner.ai /v1/images/edits using unified new-style reference sheet (ref_sheet_v2.png)
- Strips baked checkerboards automatically via border flood-fill
- Isolates the 4 character bodies via 2D connected components (drops floating stray FX sparks)
- Calibrates head/body proportions consistently across upright (88px), crouched (82-84px), and raised-arm (94px) actions
"""

import argparse
import base64
import collections
import concurrent.futures
import json
import os
import urllib.error
import urllib.request
from PIL import Image, ImageFilter

ROOT = r"d:\xianxia\xiantu_2d"
TOOLS_DIR = os.path.join(ROOT, "tools")
ENV_PATH = os.path.join(TOOLS_DIR, ".env.local")
RAW_DIR = os.path.join(TOOLS_DIR, "gen_raw")
CHARS_DIR = os.path.join(ROOT, "assets", "chars")
os.makedirs(RAW_DIR, exist_ok=True)


def load_env():
    env = {}
    with open(ENV_PATH, "r", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if "=" in line and not line.startswith("#"):
                k, v = line.split("=", 1)
                env[k.strip()] = v.strip()
    return env


def ensure_ref_sheet():
    ref_v2 = os.path.join(RAW_DIR, "ref_sheet_v2.png")
    if os.path.exists(ref_v2):
        return ref_v2
    return os.path.join(RAW_DIR, "ref_sheet.png")


def strip_baked_checkerboard(im: Image.Image) -> Image.Image:
    """If corners are opaque (AI baked a fake white/gray checkerboard), flood-fill it away from borders."""
    w, h = im.size
    px = im.load()
    corners = [px[0, 0], px[w - 1, 0], px[0, h - 1], px[w - 1, h - 1]]
    if all(c[3] < 32 for c in corners):
        return im

    print("[BG] Detected opaque/checkerboard background; flood-filling from image borders...")
    out = im.copy()
    opx = out.load()

    def is_bg_pixel(r, g, b, a):
        if a < 40:
            return True
        mx = max(r, g, b)
        mn = min(r, g, b)
        return mn >= 198 and (mx - mn) <= 22

    visited = bytearray(w * h)
    q = collections.deque()

    def try_push(x, y):
        idx = y * w + x
        if visited[idx]:
            return
        r, g, b, a = opx[x, y]
        if is_bg_pixel(r, g, b, a):
            visited[idx] = 1
            q.append((x, y))

    for x in range(w):
        try_push(x, 0)
        try_push(x, h - 1)
    for y in range(h):
        try_push(0, y)
        try_push(w - 1, y)

    while q:
        x, y = q.popleft()
        opx[x, y] = (0, 0, 0, 0)
        if x > 0:
            try_push(x - 1, y)
        if x + 1 < w:
            try_push(x + 1, y)
        if y > 0:
            try_push(x, y - 1)
        if y + 1 < h:
            try_push(x, y + 1)
    return out


def extract_clean_bodies(im: Image.Image, n_frames: int = 4, alpha_thresh: int = 40):
    w, h = im.size
    step = 4
    gw, gh = w // step, h // step
    small_a = im.split()[3].resize((gw, gh), Image.BILINEAR)
    px = small_a.load()

    visited = [[False] * gw for _ in range(gh)]
    comps = []
    for y in range(gh):
        for x in range(gw):
            if not visited[y][x] and px[x, y] >= alpha_thresh:
                q = collections.deque([(x, y)])
                visited[y][x] = True
                cells = []
                minx = maxx = x
                miny = maxy = y
                while q:
                    cx, cy = q.popleft()
                    cells.append((cx, cy))
                    if cx < minx:
                        minx = cx
                    if cx > maxx:
                        maxx = cx
                    if cy < miny:
                        miny = cy
                    if cy > maxy:
                        maxy = cy
                    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < gw and 0 <= ny < gh and not visited[ny][nx] and px[nx, ny] >= alpha_thresh:
                            visited[ny][nx] = True
                            q.append((nx, ny))
                comps.append({
                    "area": len(cells),
                    "bbox": (minx * step, miny * step, min(w, (maxx + 1) * step), min(h, (maxy + 1) * step)),
                    "cells": cells,
                    "cx": ((minx + maxx) * 0.5) * step,
                })

    if not comps:
        raise RuntimeError("No foreground components found in image")

    comps.sort(key=lambda c: c["area"], reverse=True)
    min_body_area = comps[0]["area"] * 0.25
    main_bodies = [c for c in comps if c["area"] >= min_body_area]

    if len(main_bodies) >= n_frames:
        main_bodies = sorted(main_bodies[:n_frames], key=lambda c: c["cx"])
        results = []
        for body in main_bodies:
            mask_small = Image.new("L", (gw, gh), 0)
            mpx = mask_small.load()
            for cx, cy in body["cells"]:
                mpx[cx, cy] = 255
            mask_big = mask_small.filter(ImageFilter.MaxFilter(3)).resize((w, h), Image.NEAREST)
            bx0, by0, bx1, by1 = body["bbox"]
            pad = 8
            x0, y0 = max(0, bx0 - pad), max(0, by0 - pad)
            x1, y1 = min(w, bx1 + pad), min(h, by1 + pad)
            sub = im.crop((x0, y0, x1, y1)).copy()
            sub_m = mask_big.crop((x0, y0, x1, y1))
            sr, sg, sb, sa = sub.split()
            sa_clean = Image.composite(sa, Image.new("L", sa.size, 0), sub_m)
            sub = Image.merge("RGBA", (sr, sg, sb, sa_clean))
            solid_bb = sa_clean.point(lambda v: 255 if v >= 70 else 0).getbbox()
            full_bb = sa_clean.point(lambda v: 255 if v >= 16 else 0).getbbox()
            if solid_bb and full_bb:
                results.append((sub, solid_bb, full_bb))
        return results

    alpha = im.split()[3]
    apx = alpha.load()
    col_counts = [sum(1 for y in range(h) if apx[x, y] >= alpha_thresh) for x in range(w)]
    spans = [[0, w]]
    while len(spans) < n_frames:
        wi = max(range(len(spans)), key=lambda i: spans[i][1] - spans[i][0])
        a, b = spans[wi]
        cut = min(range(a + int((b - a) * 0.35), a + int((b - a) * 0.65)), key=lambda x: col_counts[x])
        spans[wi : wi + 1] = [[a, cut], [cut, b]]
    results = []
    for x0, x1 in spans:
        sub = im.crop((x0, 0, x1, h))
        sa = sub.split()[3]
        solid_bb = sa.point(lambda v: 255 if v >= 70 else 0).getbbox()
        full_bb = sa.point(lambda v: 255 if v >= 16 else 0).getbbox()
        if solid_bb and full_bb:
            results.append((sub, solid_bb, full_bb))
    return results


def normalize_sheet(
    raw_path: str,
    out_path: str,
    n_frames: int = 4,
    target_char_h: int = 88,
    cell_w: int = 56,
    cell_h: int = 92,
    feet_margin: int = 1,
):
    im = strip_baked_checkerboard(Image.open(raw_path).convert("RGBA"))
    crops = extract_clean_bodies(im, n_frames=n_frames)
    if len(crops) != n_frames:
        raise RuntimeError(f"Expected {n_frames} frames in {raw_path}, found {len(crops)}")

    heights = [sb[3] - sb[1] for (_, sb, _) in crops]
    ref_h = max(heights)
    scale = float(target_char_h) / float(max(1, ref_h))

    max_scaled_w = 0
    max_scaled_h = 0
    for sub, sb, fb in crops:
        fw = int(round((fb[2] - fb[0]) * scale)) + 4
        fh = int(round((fb[3] - fb[1]) * scale)) + 2
        max_scaled_w = max(max_scaled_w, fw)
        max_scaled_h = max(max_scaled_h, fh)
    final_cw = max(cell_w, ((max_scaled_w + 3) // 2) * 2)
    final_ch = max(cell_h, ((max_scaled_h + 3) // 2) * 2)

    sheet = Image.new("RGBA", (final_cw * n_frames, final_ch), (0, 0, 0, 0))

    for idx, (sub, sb, fb) in enumerate(crops):
        full_crop = sub.crop(fb)
        nw = max(1, int(round(full_crop.width * scale)))
        nh = max(1, int(round(full_crop.height * scale)))
        resized = full_crop.resize((nw, nh), Image.LANCZOS)

        r, g, b, a = resized.split()
        rgb_sharp = Image.merge("RGB", (r, g, b)).filter(ImageFilter.UnsharpMask(radius=0.8, percent=105, threshold=2))
        r2, g2, b2 = rgb_sharp.split()
        a2 = a.point(lambda v: 0 if v < 40 else (255 if v >= 150 else v))
        cleaned = Image.merge("RGBA", (r2, g2, b2, a2))

        solid_bottom_in_crop = int(round((sb[3] - fb[1]) * scale))
        solid_cx_in_crop = int(round(((sb[0] + sb[2]) * 0.5 - fb[0]) * scale))

        paste_x = idx * final_cw + (final_cw // 2) - solid_cx_in_crop
        cell_left = idx * final_cw
        cell_right = (idx + 1) * final_cw
        paste_x = max(cell_left, min(cell_right - nw, paste_x))
        paste_y = max(0, (final_ch - feet_margin) - solid_bottom_in_crop)

        sheet.paste(cleaned, (paste_x, paste_y), cleaned)

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    sheet.save(out_path)
    print(f"[NORM] {os.path.basename(out_path)} -> {sheet.size} (cell={final_cw}x{final_ch}, frames={n_frames}, target_h={target_char_h}, scale={scale:.4f})")
    return (n_frames, final_cw, final_ch)


STYLE_HEADER = (
    "Create a 4-frame horizontal pixel art sprite sheet (4 equal columns side by side in 1 single row) "
    "of the EXACT same young male Xianxia cultivator character shown in the 3-view reference image "
    "(EXACT same chibi head-to-body ratio, EXACT same bright clear blue eyes & face, EXACT same light sky-blue Taoist robe with white V-collar trim, "
    "grey-blue waist sash with white bow in back and small white gourd on side, black hair topknot with light-blue ribbon, dark boots, crisp 1px dark ink outline). "
)

STYLE_FOOTER = (
    " Style: crisp hi-bit cel-shaded pixel art 100% IDENTICAL to the reference image's art style, palette, eyes, proportions, and dark ink outline. "
    "Transparent background, all 4 frames aligned on the exact same horizontal ground baseline with generous empty gaps between characters. "
    "CRITICAL: Pure character body animation ONLY — NO weapon in hand, NO floating magic sparks, NO glowing energy bolts, NO ground shadows, NO text, NO grid lines."
)

SPRITE_JOBS = {
    # ======== 1. 统一新画风 · 三向行走 ========
    "walk-down": {
        "prompt": STYLE_HEADER
        + "Action: FRONT VIEW facing DOWN toward camera (matching the left front view in reference), smooth 4-frame walking cycle: "
        "Frame 1: left foot stepping forward, right arm swung slightly forward; "
        "Frame 2: neutral passing stride upright; "
        "Frame 3: right foot stepping forward, left arm swung slightly forward; "
        "Frame 4: neutral passing stride upright. Clean classic top-down 2D RPG walk cycle with natural swinging sleeves and boots."
        + STYLE_FOOTER,
        "cell_w": 52,
        "cell_h": 92,
        "target_h": 88,
    },
    "walk-side": {
        "prompt": STYLE_HEADER
        + "Action: SIDE VIEW facing RIGHT (matching the center side view in reference), smooth 4-frame walking cycle: "
        "Frame 1: right leg striding forward, left leg back, arms swinging naturally, robe hem parting cleanly; "
        "Frame 2: upright passing stride with legs together; "
        "Frame 3: left leg striding forward, right leg back, opposite arm swing; "
        "Frame 4: upright passing stride returning smoothly to frame 1."
        + STYLE_FOOTER,
        "cell_w": 54,
        "cell_h": 92,
        "target_h": 88,
    },
    "walk-up": {
        "prompt": STYLE_HEADER
        + "Action: BACK VIEW facing UP away from camera (matching the right back view with white waist bow & hair ribbon in reference), smooth 4-frame walking cycle: "
        "Frame 1: left boot stepping forward away from camera, right arm swinging gently; "
        "Frame 2: upright neutral passing stride seen from behind; "
        "Frame 3: right boot stepping forward away from camera, left arm swinging gently; "
        "Frame 4: upright neutral passing stride seen from behind."
        + STYLE_FOOTER,
        "cell_w": 52,
        "cell_h": 92,
        "target_h": 88,
    },
    # ======== 2. 统一新画风 · 沉稳呼吸待机（绝不抬手踏步！） ========
    "idle-down": {
        "prompt": STYLE_HEADER
        + "Action: FRONT VIEW facing DOWN toward camera (matching the left front view in reference), ultra-calm 4-frame standing breathing idle: "
        "BOTH feet planted completely still and symmetrical, BOTH arms relaxed hanging steadily down at his sides in ALL 4 frames (DO NOT lift either arm or hand!). "
        "Frame 1: calm upright neutral stance; "
        "Frame 2: very gentle chest inhale (+1px), lower robe hem sways subtly 1px right in mountain breeze; "
        "Frame 3: calm upright neutral stance; "
        "Frame 4: gentle exhale, lower robe hem and waist ribbon sway subtly 1px left. Nearly identical calm standing posture across all 4 frames!"
        + STYLE_FOOTER,
        "cell_w": 50,
        "cell_h": 92,
        "target_h": 88,
    },
    "idle-up": {
        "prompt": STYLE_HEADER
        + "Action: BACK VIEW facing UP away from camera (matching the right back view with white waist sash bow & hair ribbon in reference, but with BOTH arms hanging calmly down at sides), ultra-calm 4-frame standing breathing idle: "
        "BOTH feet planted completely still, BOTH arms relaxed down at sides in ALL 4 frames. "
        "Frame 1: upright calm back view; "
        "Frame 2: gentle inhale, hair ribbon tails and lower robe hem flutter very subtly right; "
        "Frame 3: upright calm back view; "
        "Frame 4: gentle breeze fluttering hair ribbon tails and lower robe hem very subtly left."
        + STYLE_FOOTER,
        "cell_w": 52,
        "cell_h": 92,
        "target_h": 88,
    },
    "idle-side": {
        "prompt": STYLE_HEADER
        + "Action: SIDE VIEW facing RIGHT (matching center side view in reference), ultra-calm 4-frame standing breathing idle: "
        "BOTH feet planted still, arms relaxed steadily at sides in all 4 frames, only subtle mountain breeze fluttering hair ribbon and lower robe hem gently."
        + STYLE_FOOTER,
        "cell_w": 50,
        "cell_h": 92,
        "target_h": 88,
    },
    # ======== 3. 统一新画风 · 全方向重刀/突刺/受击补全 ========
    "thrust-down": {
        "prompt": STYLE_HEADER
        + "Action: FRONT VIEW facing DOWN toward camera, 4-frame Xianxia forward sword lunge thrust pose (EMPTY clenched right fist, NO sword drawn): "
        "Frame 1: coiled low ready stance facing front, right fist pulled back near right hip, knees bent; "
        "Frame 2: explosive step forward toward camera, right fist driving forward-down; "
        "Frame 3: full dynamic piercing lunge toward camera, right fist extended forward-down low, left arm swept back for balance, wide blue sleeves and robe flaring outward; "
        "Frame 4: brisk composed recovery stance facing front."
        + STYLE_FOOTER,
        "cell_w": 68,
        "cell_h": 92,
        "target_h": 85,
    },
    "thrust-up": {
        "prompt": STYLE_HEADER
        + "Action: BACK VIEW facing UP away from camera (matching the right back view in reference), 4-frame Xianxia upward sword lunge thrust pose (EMPTY clenched right fist, NO sword drawn): "
        "Frame 1: coiled ready stance seen from behind, right arm pulled back at waist; "
        "Frame 2: fast forward step upward away from camera, right fist driving straight forward-up; "
        "Frame 3: full dynamic piercing lunge away from camera, left arm extended outward for balance, robe coat-tails and hair ribbon flying back; "
        "Frame 4: crisp recovery martial stance seen from behind."
        + STYLE_FOOTER,
        "cell_w": 68,
        "cell_h": 92,
        "target_h": 85,
    },
    "chop-side": {
        "prompt": STYLE_HEADER
        + "Action: SIDE VIEW facing RIGHT (matching center side view in reference), powerful 4-frame heavy two-handed overhead Dao blade cleave body pose (EMPTY clenched hands together, NO weapon drawn): "
        "Frame 1: martial ready stance facing right with both fists gripped at chest; "
        "Frame 2: raising both clenched fists high overhead behind topknot gathering heavy momentum, leaning slightly back; "
        "Frame 3: explosive downward overhead cleave stepping forward right, swinging both fists down in front, sleeves and robe whipping; "
        "Frame 4: low grounded follow-through slam stance facing right with fists low forward."
        + STYLE_FOOTER,
        "cell_w": 72,
        "cell_h": 98,
        "target_h": 94,
    },
    "chop-down": {
        "prompt": STYLE_HEADER
        + "Action: FRONT VIEW facing DOWN toward camera (matching left front view in reference), powerful 4-frame heavy two-handed overhead Dao blade cleave body pose (EMPTY clenched hands, NO weapon drawn): "
        "Frame 1: agile martial ready stance facing front; "
        "Frame 2: raising both clenched fists high above head preparing heavy overhead slam; "
        "Frame 3: powerful downward overhead smash stepping forward, arms driving down across center, robe flaring; "
        "Frame 4: crouched grounded follow-through stance facing front with fists low."
        + STYLE_FOOTER,
        "cell_w": 64,
        "cell_h": 98,
        "target_h": 94,
    },
    "chop-up": {
        "prompt": STYLE_HEADER
        + "Action: BACK VIEW facing UP away from camera (matching right back view in reference), powerful 4-frame heavy two-handed overhead Dao blade cleave body pose (EMPTY clenched hands, NO weapon drawn): "
        "Frame 1: martial ready stance seen from behind; "
        "Frame 2: raising both clenched fists high above head seen from behind; "
        "Frame 3: heavy downward overhead cleave stepping forward away from camera, wide sleeves flaring; "
        "Frame 4: grounded follow-through stance seen from behind."
        + STYLE_FOOTER,
        "cell_w": 64,
        "cell_h": 98,
        "target_h": 94,
    },
    "hurt-down": {
        "prompt": STYLE_HEADER
        + "Action: FRONT VIEW facing DOWN toward camera (matching left front view in reference), 4-frame hit-recoil and guard-break stagger animation: "
        "Frame 1: sudden impact flinch facing front, eyes squeezed shut wincing, arms flung out; "
        "Frame 2: reeling backward off-balance; "
        "Frame 3: kneeling dizzy on one knee (guard-broken stagger facing front), head bowed slightly, hand bracing knee; "
        "Frame 4: pushing back upright into determined combat footing."
        + STYLE_FOOTER,
        "cell_w": 64,
        "cell_h": 92,
        "target_h": 85,
    },
    # ======== 已有优质新画风动作（用于统一头身比二次校准） ========
    "cast-down": {"prompt": "", "cell_w": 62, "cell_h": 92, "target_h": 88},
    "cast-up": {"prompt": "", "cell_w": 68, "cell_h": 92, "target_h": 88},
    "slash-side": {"prompt": "", "cell_w": 92, "cell_h": 92, "target_h": 84},
    "slash-down": {"prompt": "", "cell_w": 68, "cell_h": 92, "target_h": 86},
    "slash-up": {"prompt": "", "cell_w": 72, "cell_h": 92, "target_h": 86},
    "thrust-side": {"prompt": "", "cell_w": 96, "cell_h": 92, "target_h": 82},
    "dash-side": {"prompt": "", "cell_w": 80, "cell_h": 92, "target_h": 83},
    "dash-down": {"prompt": "", "cell_w": 82, "cell_h": 92, "target_h": 84},
    "dash-up": {"prompt": "", "cell_w": 72, "cell_h": 92, "target_h": 84},
    "hurt-side": {"prompt": "", "cell_w": 74, "cell_h": 92, "target_h": 84},
}


def call_sixoner_edit(job_key: str, prompt: str, model: str = "gpt-image-2.6", force: bool = False):
    raw_path = os.path.join(RAW_DIR, f"raw_{job_key}.png")
    if os.path.exists(raw_path) and not force:
        print(f"[CACHE] Using existing {raw_path}")
        return raw_path
    if not prompt:
        raise RuntimeError(f"No prompt defined for {job_key} and raw cache missing")

    env = load_env()
    key = env["SIXONER_API_KEY"]
    base = env["SIXONER_BASE_URL"].rstrip("/")
    ref_path = ensure_ref_sheet()
    with open(ref_path, "rb") as f:
        img_bytes = f.read()

    boundary = "----AgvPixArtBound42"
    parts = []

    def add_field(name, val):
        parts.append(
            f'--{boundary}\r\nContent-Disposition: form-data; name="{name}"\r\n\r\n{val}\r\n'.encode("utf-8")
        )

    def add_file(name, fname, data, mime="image/png"):
        parts.append(
            f'--{boundary}\r\nContent-Disposition: form-data; name="{name}"; filename="{fname}"\r\nContent-Type: {mime}\r\n\r\n'.encode("utf-8")
            + data
            + b"\r\n"
        )

    add_field("model", model)
    add_field("prompt", prompt)
    add_field("size", "1536x1024")
    add_field("background", "transparent")
    add_file("image", "ref_sheet_v2.png", img_bytes)
    parts.append(f"--{boundary}--\r\n".encode("utf-8"))
    body = b"".join(parts)

    req = urllib.request.Request(
        base + "/v1/images/edits",
        data=body,
        headers={
            "Authorization": "Bearer " + key,
            "Content-Type": f"multipart/form-data; boundary={boundary}",
            "User-Agent": "curl/8.0",
        },
        method="POST",
    )
    print(f"[GEN] Requesting {job_key} ({model})...")
    last_err = None
    data = None
    for attempt in range(3):
        try:
            with urllib.request.urlopen(req, timeout=180) as resp:
                data = json.loads(resp.read().decode("utf-8", errors="replace"))
            break
        except Exception as e:
            last_err = e
            print(f"[RETRY] {job_key} attempt {attempt+1} failed: {e}")
    if data is None:
        raise last_err
    item = data["data"][0]
    if item.get("b64_json"):
        with open(raw_path, "wb") as out:
            out.write(base64.b64decode(item["b64_json"]))
    elif item.get("url"):
        r2 = urllib.request.Request(item["url"], headers={"User-Agent": "curl/8.0"})
        with urllib.request.urlopen(r2, timeout=60) as resp2:
            with open(raw_path, "wb") as out:
                out.write(resp2.read())
    else:
        raise RuntimeError(f"No image data returned for {job_key}")
    print(f"[GEN] Saved {raw_path}")
    return raw_path


def run_job(job_key: str, model: str = "gpt-image-2.6", force: bool = False):
    spec = SPRITE_JOBS[job_key]
    raw_p = call_sixoner_edit(job_key, spec["prompt"], model=model, force=force)
    out_p = os.path.join(CHARS_DIR, f"p-{job_key}.png")
    meta = normalize_sheet(
        raw_p,
        out_p,
        n_frames=4,
        target_char_h=spec["target_h"],
        cell_w=spec["cell_w"],
        cell_h=spec["cell_h"],
    )
    return job_key, meta


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("jobs", nargs="*", help="Job keys to run (or 'renorm-existing')")
    parser.add_argument("--model", default="gpt-image-2.6")
    parser.add_argument("--workers", type=int, default=4)
    parser.add_argument("--force", action="store_true")
    args = parser.parse_args()

    if args.jobs == ["renorm-existing"]:
        # Re-normalize already-generated combat sheets with calibrated crouched heights!
        res = {}
        raw_probe = os.path.join(RAW_DIR, "probe_gpt-image-2.6.png")
        if os.path.exists(raw_probe):
            res["cast-side"] = normalize_sheet(raw_probe, os.path.join(CHARS_DIR, "p-cast-side.png"), 4, 88, 86, 92)
        for k in ["cast-down", "cast-up", "slash-side", "slash-down", "slash-up", "thrust-side", "dash-side", "dash-down", "dash-up", "hurt-side", "idle-side"]:
            rp = os.path.join(RAW_DIR, f"raw_{k}.png")
            if os.path.exists(rp):
                sp = SPRITE_JOBS[k]
                res[k] = normalize_sheet(rp, os.path.join(CHARS_DIR, f"p-{k}.png"), 4, sp["target_h"], sp["cell_w"], sp["cell_h"])
        print("RENORM SUMMARY:", json.dumps(res, indent=2))
        return

    keys = args.jobs
    results = {}
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as ex:
        futs = {ex.submit(run_job, k, args.model, args.force): k for k in keys}
        for fut in concurrent.futures.as_completed(futs):
            k = futs[fut]
            try:
                jk, meta = fut.result()
                results[jk] = meta
            except Exception as e:
                print(f"[FAIL] {k}: {e}")
    print("SUMMARY:", json.dumps(results, indent=2))


if __name__ == "__main__":
    main()
