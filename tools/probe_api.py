import base64
import io
import json
import os
import sys
import urllib.error
import urllib.request
from PIL import Image

ENV_PATH = r"d:\xianxia\xiantu_2d\tools\.env.local"
OUT_DIR = r"d:\xianxia\xiantu_2d\tools\gen_raw"
os.makedirs(OUT_DIR, exist_ok=True)


def load_env():
    env = {}
    with open(ENV_PATH, "r", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if "=" in line and not line.startswith("#"):
                k, v = line.split("=", 1)
                env[k.strip()] = v.strip()
    return env


def inspect_char_grid():
    for fn in ["p-walk-down.png", "p-walk-side.png", "p-walk-up.png", "p-chop-side.png"]:
        im = Image.open(os.path.join(r"d:\xianxia\xiantu_2d\assets\chars", fn)).convert("RGBA")
        w, h = im.size
        # Check if 2x2 blocks are identical (true 2x) or 1x1 native pixel art
        same2 = 0
        tot2 = 0
        px = im.load()
        for y in range(0, h - 1, 2):
            for x in range(0, w - 1, 2):
                a = px[x, y]
                if a[3] > 200:
                    tot2 += 1
                    if px[x + 1, y] == a and px[x, y + 1] == a and px[x + 1, y + 1] == a:
                        same2 += 1
        colors = len(set(im.getdata()))
        print(f"{fn}: size={w}x{h}, unique_rgba={colors}, 2x2_identical_ratio={same2/max(1,tot2):.2f}")


def call_edit(model="gpt-image-2.6"):
    env = load_env()
    key = env["SIXONER_API_KEY"]
    base = env["SIXONER_BASE_URL"].rstrip("/")

    # Build a crisp reference canvas with all 3 original angles of the protagonist
    w_down = Image.open(r"d:\xianxia\xiantu_2d\assets\chars\p-walk-down.png").convert("RGBA").crop((42, 0, 84, 88))
    w_side = Image.open(r"d:\xianxia\xiantu_2d\assets\chars\p-walk-side.png").convert("RGBA").crop((0, 0, 40, 90))
    w_up = Image.open(r"d:\xianxia\xiantu_2d\assets\chars\p-walk-up.png").convert("RGBA").crop((0, 0, 47, 91))
    ref = Image.new("RGBA", (512, 320), (255, 255, 255, 255))
    ref.paste(w_down.resize((126, 264), Image.NEAREST), (20, 28), w_down.resize((126, 264), Image.NEAREST))
    ref.paste(w_side.resize((120, 270), Image.NEAREST), (186, 25), w_side.resize((120, 270), Image.NEAREST))
    ref.paste(w_up.resize((141, 273), Image.NEAREST), (346, 24), w_up.resize((141, 273), Image.NEAREST))
    ref.save(os.path.join(OUT_DIR, "ref_sheet.png"))
    buf = io.BytesIO()
    ref.save(buf, format="PNG")
    img_bytes = buf.getvalue()

    boundary = "----AgvBoundary98765"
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

    prompt = (
        "Create a 4-frame horizontal pixel art sprite sheet (4 equal columns side by side, 1 row) "
        "of the EXACT same young male Xianxia cultivator character shown in the reference image "
        "(same chibi proportions, light sky-blue Taoist robe with white collar trim, grey-blue waist sash with small white waist gourd, "
        "black hair topknot tied with light-blue ribbon, dark boots, crisp dark ink pixel outline). "
        "Action: SIDE VIEW facing RIGHT, performing a classic Xianxia 4-frame sword-seal spell cast (掐剑诀) / flying-sword command: "
        "Frame 1: ready stance holding two right-hand fingers near chest; "
        "Frame 2: leaning back slightly gathering qi with left sleeve back and right fingers glowing faintly; "
        "Frame 3: stepping forward, thrusting right hand forward pointing two sword-fingers horizontally right with flowing robe sleeves; "
        "Frame 4: dynamic follow-through lunge pointing right, robe hem fluttering backward. "
        "Style: 16-bit crisp pixel art matching the reference exactly, transparent background (or pure solid white #FFFFFF background), "
        "all 4 characters aligned on the exact same horizontal ground baseline, equal spacing, no text, no grid lines, no cast shadows, no weapon."
    )

    add_field("model", model)
    add_field("prompt", prompt)
    add_field("size", "1536x1024")
    add_field("background", "transparent")
    add_file("image", "ref_sheet.png", img_bytes)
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
    print(f"Calling /v1/images/edits with model={model}...")
    try:
        with urllib.request.urlopen(req, timeout=120) as resp:
            raw = resp.read().decode("utf-8", errors="replace")
            data = json.loads(raw)
            print("HTTP:", resp.status, "KEYS:", list(data.keys()))
            if "data" in data and data["data"]:
                item = data["data"][0]
                print("ITEM KEYS:", list(item.keys()))
                out_p = os.path.join(OUT_DIR, f"probe_{model}.png")
                if "b64_json" in item and item["b64_json"]:
                    with open(out_p, "wb") as f:
                        f.write(base64.b64decode(item["b64_json"]))
                    im = Image.open(out_p)
                    print("SAVED:", out_p, im.size, im.mode)
                elif "url" in item and item["url"]:
                    req2 = urllib.request.Request(item["url"], headers={"User-Agent": "curl/8.0"})
                    with urllib.request.urlopen(req2, timeout=60) as r2:
                        with open(out_p, "wb") as f:
                            f.write(r2.read())
                    im = Image.open(out_p)
                    print("SAVED VIA URL:", out_p, im.size, im.mode)
                return True
            else:
                print("UNEXPECTED RESPONSE:", raw[:400])
    except urllib.error.HTTPError as e:
        print("HTTP ERROR:", e.code, e.read().decode("utf-8", errors="replace")[:500])
    except Exception as e:
        print("ERROR:", repr(e))
    return False


if __name__ == "__main__":
    inspect_char_grid()
    if not call_edit("gpt-image-2.6"):
        call_edit("gpt-image-2.5")
