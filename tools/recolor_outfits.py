"""
Automatically recolors the sky-blue protagonist robe pixels on newly generated combat sprite sheets
into the 5 AI cultivator faction outfits (-xuan, -xuejin, -zixiao, -qingnang, -mosui),
preserving skin tones, black hair, white collar trim, boots, and dark ink outlines untouched!
"""

import colorsys
import os
from PIL import Image

CHARS_DIR = r"d:\xianxia\xiantu_2d\assets\chars"

# Target HSV remapping for sky-blue robe pixels (hue 0.50..0.64, sat >= 0.18, val >= 0.25)
OUTFIT_MAPS = {
    "-xuan":     {"hue": 0.62, "sat_mult": 0.42, "val_mult": 0.44},  # 玄衣黑袍
    "-xuejin":   {"hue": 0.98, "sat_mult": 1.15, "val_mult": 0.66},  # 血煞赤袍
    "-zixiao":   {"hue": 0.76, "sat_mult": 0.98, "val_mult": 0.92},  # 紫霄道袍
    "-qingnang": {"hue": 0.41, "sat_mult": 0.72, "val_mult": 0.96},  # 百草青衫
    "-mosui":    {"hue": 0.58, "sat_mult": 0.14, "val_mult": 1.06},  # 墨雪白袍
}

NEW_ACTIONS = ["walk", "idle", "chop", "slash", "thrust", "cast", "dash", "hurt"]
DIRS = ["down", "up", "side"]


def recolor_sheet(src_path: str, dst_path: str, spec: dict):
    im = Image.open(src_path).convert("RGBA")
    px = im.load()
    w, h = im.size
    th = spec["hue"]
    sm = spec["sat_mult"]
    vm = spec["val_mult"]

    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 16:
                continue
            rf, gf, bf = r / 255.0, g / 255.0, b / 255.0
            hh, ss, vv = colorsys.rgb_to_hsv(rf, gf, bf)
            # Match sky-blue/cyan robe & pants pixels (exclude warm peach skin 0.02..0.14 and neutral black/white)
            if 0.48 <= hh <= 0.67 and ss >= 0.16 and vv >= 0.22:
                ns = max(0.0, min(1.0, ss * sm))
                nv = max(0.08, min(0.98, vv * vm))
                nr, ng, nb = colorsys.hsv_to_rgb(th, ns, nv)
                px[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
    im.save(dst_path)


def main():
    count = 0
    for act in NEW_ACTIONS:
        for d in DIRS:
            src = os.path.join(CHARS_DIR, f"p-{act}-{d}.png")
            if not os.path.exists(src):
                continue
            for suf, spec in OUTFIT_MAPS.items():
                dst = os.path.join(CHARS_DIR, f"p-{act}-{d}{suf}.png")
                recolor_sheet(src, dst, spec)
                count += 1
    print(f"Generated {count} faction outfit combat sheets.")


if __name__ == "__main__":
    main()
