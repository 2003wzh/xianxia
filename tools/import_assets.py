import os
import shutil
import random
from PIL import Image

SRC = r"d:\xianxia\仙途种田"
DST = r"d:\xianxia\xiantu_2d\assets"

DIRS = ["chars", "monsters", "world", "fx", "icons", "tiles"]
for d in DIRS:
    os.makedirs(os.path.join(DST, d), exist_ok=True)


def copy_if_exists(filenames, subdir):
    copied = []
    for fn in filenames:
        sp = os.path.join(SRC, fn)
        if os.path.exists(sp):
            shutil.copy2(sp, os.path.join(DST, subdir, fn))
            copied.append(fn)
        else:
            print(f"[WARN] Missing {fn}")
    return copied


# 1. Characters: base + 5 distinct cultivator outfits (all use exact same frame layout)
OUTFITS = ["", "-mosui", "-xuejin", "-zixiao", "-qingnang", "-xuan", "-jianpao"]
char_files = []
for suf in OUTFITS:
    for act in ["walk", "chop"]:
        for d in ["down", "up", "side"]:
            fn = f"p-{act}-{d}{suf}.png"
            if os.path.exists(os.path.join(SRC, fn)):
                char_files.append(fn)
copy_if_exists(char_files, "chars")

# 2. Monsters
mon_files = [
    "v-wolf-0.png", "v-wolf-1.png", "v-wolf-2.png", "v-wolf-3.png",
    "v-spi-0.png", "v-spi-1.png", "v-spi-2.png", "v-spi-3.png",
    "v-wk-0.png", "v-wk-1.png", "v-wk-2.png", "v-wk-3.png",
    "v-fox-0.png", "v-fox-1.png", "v-fox-2.png", "v-fox-3.png",
    "m-cao.png", "m-mogu.png",
]
copy_if_exists(mon_files, "monsters")

# 3. World buildings & props
world_files = [
    "b-cottage-ruin.png", "b-cottage.png", "furnace.png",
    "o-pine.png", "o-bamboo.png", "o-tree2.png",
    "o-rock.png", "o-boulder.png", "o-bush.png", "o-stump.png", "o-weed.png",
    "d-flowers.png", "d-tallgrass.png",
    "o-slamp.png", "o-stele.png", "o-censer.png", "o-table.png", "o-crates.png", "o-jars.png",
    "v-cave.png", "v-chest.png", "v-bones.png", "v-ore.png", "v-fire.png", "v-tent.png",
    "m-map.png",
]
copy_if_exists(world_files, "world")

# 4. Pixel combat FX
fx_files = [
    "q-zhan.png", "q-yu.png", "q-yun.png", "q-lian.png", "q-mo.png",
    "q-lei.png", "q-xing.png", "q-bing.png", "q-huo.png", "q-wu.png",
    "q-bao.png", "q-dan.png", "fx-sword.png",
]
copy_if_exists(fx_files, "fx")

# 5. High-clarity pixel item/skill icons
icon_files = [
    # Weapons
    "i-sword.png", "i-sword2.png", "i-sword3.png",
    "w-hanshuang.png", "w-chiyan.png", "w-qingteng.png", "w-xuantie.png",
    "w-gengjin.png", "w-poshan.png", "w-lihua.png", "w-xueyin.png",
    "w-longdan.png", "w-liuguang.png",
    # Pills
    "p-juqi.png", "p-huiyuan.png", "p-ningqi.png", "p-peiyuan.png",
    "p-cuiti.png", "p-pozhang.png", "p-baozou.png", "p-jingang.png",
    "p-huitian.png", "p-qingshen.png", "p-zhuji.png", "p-zifu.png",
    # Talismans & scrolls
    "i-qsf.png", "i-jlf.png", "i-fengf.png", "i-book.png", "f-scroll.png",
    # Herbs & materials
    "herb-qing.png", "herb-chi.png", "herb-ning.png", "herb-xuezhi.png",
    "herb-shen.png", "herb-huolian.png", "herb-bingpo.png", "herb-yulu.png",
    "i-yd.png", "i-jing.png", "i-stone.png", "i-wood.png", "i-ling.png",
    "vm-pi.png", "vm-gu.png", "vm-du.png", "vm-hj.png", "vm-yp.png",
    # Skill icons
    "k-feijian.png", "k-jinmang.png", "k-bairen.png", "k-lihuo.png",
    "k-hanbing.png", "k-tengfu.png", "k-leizhang.png", "k-dilie.png",
    "k-gangqi.png", "k-huichun.png", "k-zhaixing.png", "k-gengjin.png",
    "k-shuimu.png", "k-yanjia.png", "k-yinzhang.png",
]
copy_if_exists(icon_files, "icons")


# 6. Generate clean 2x-pixel transition tileset (each tile = 24x24 art pixels -> 48x48px nearest-neighbor)
# Matches the exact 2px outline/texel density of p-walk-down.png & o-pine.png!
# Layout:
#   Row 0 (0..3): Grass variants (base, grass tuft A, grass tuft B, tiny clover/pebble)
#   Row 1 (0..15): Dirt path 4-bit NESW mask over grass (bit0=N, bit1=E, bit2=S, bit3=W) + full dirt variants
#   Row 2 (0..15): Deep dark forest moss 4-bit mask over grass
#   Row 3 (0..15): Ancient stone ruin floor tiles (clean pixel masonry with moss cracks)
#   Row 4 (0..15): Forest stream water 4-bit mask over grass (with crisp pixel bank & foam edge)

GW, GH = 24, 24
COLS, ROWS = 16, 5

PAL = {
    "grass0": (74, 114, 64),
    "grass1": (66, 104, 57),
    "grass2": (84, 126, 70),
    "grass_hi": (98, 142, 79),
    "grass_dk": (53, 86, 48),
    "dirt0": (132, 102, 68),
    "dirt1": (120, 91, 60),
    "dirt2": (145, 114, 78),
    "dirt_edge": (92, 69, 46),
    "moss0": (49, 79, 52),
    "moss1": (42, 69, 46),
    "moss2": (58, 91, 58),
    "stone0": (118, 122, 118),
    "stone1": (104, 108, 105),
    "stone_hi": (138, 142, 136),
    "stone_ln": (64, 68, 66),
    "water0": (42, 84, 98),
    "water1": (35, 72, 86),
    "water_hi": (112, 172, 184),
    "bank": (72, 62, 48),
}


def make_grass_cell(seed_val, variant=0):
    rng = random.Random(seed_val)
    px = [[PAL["grass0"] for _ in range(GW)] for _ in range(GH)]
    # Subtle pixel clusters (2x1 or 2x2 patches, never random single-pixel noise!)
    for _ in range(14):
        cx, cy = rng.randrange(0, GW - 1), rng.randrange(0, GH - 1)
        c = PAL["grass1"] if rng.random() < 0.55 else PAL["grass2"]
        px[cy][cx] = c
        px[cy][min(GW - 1, cx + 1)] = c
        if rng.random() < 0.4:
            px[min(GH - 1, cy + 1)][cx] = c
    if variant in (1, 2):
        # Crisp pixel grass blades (3-pixel V tuft)
        spots = [(7, 9), (16, 17)] if variant == 1 else [(13, 7), (6, 18), (18, 14)]
        for bx, by in spots:
            px[by][bx] = PAL["grass_dk"]
            px[by - 1][bx - 1] = PAL["grass_hi"]
            px[by - 1][bx + 1] = PAL["grass_hi"]
            px[by - 2][bx - 1] = PAL["grass2"]
    elif variant == 3:
        # Tiny wildflower dot
        for bx, by, fc in [(9, 11, (224, 210, 138)), (15, 16, (198, 224, 168))]:
            px[by][bx] = fc
            px[by + 1][bx] = PAL["grass_dk"]
    return px


def inside_mask(x, y, mask, margin=4, jitter_seed=0):
    # mask bits: 1=N, 2=E, 4=S, 8=W. If mask==15 -> full interior.
    rng = random.Random(jitter_seed + x * 31 + y * 17)
    j = (1 if (x + y * 3 + jitter_seed) % 5 == 0 else 0) - (1 if (x * 3 + y + jitter_seed) % 7 == 0 else 0)
    m = margin + j
    n = bool(mask & 1)
    e = bool(mask & 2)
    s = bool(mask & 4)
    w = bool(mask & 8)
    in_y_top = True if n else (y >= m)
    in_y_bot = True if s else (y < GH - m)
    in_x_left = True if w else (x >= m)
    in_x_right = True if e else (x < GW - m)
    if not (in_y_top and in_y_bot and in_x_left and in_x_right):
        return False
    # Round outer corners when two adjacent sides are closed
    if not n and not w and (x - m) + (y - m) < 3:
        return False
    if not n and not e and (GW - 1 - m - x) + (y - m) < 3:
        return False
    if not s and not w and (x - m) + (GH - 1 - m - y) < 3:
        return False
    if not s and not e and (GW - 1 - m - x) + (GH - 1 - m - y) < 3:
        return False
    return True


def make_overlay_cell(mask, kind, idx):
    px = make_grass_cell(1000 + idx * 13, idx % 2)
    rng = random.Random(5000 + idx * 29)
    ins = [[inside_mask(x, y, mask, 4 if kind != "water" else 3, idx) for x in range(GW)] for y in range(GH)]
    for y in range(GH):
        for x in range(GW):
            if not ins[y][x]:
                continue
            is_border = False
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < GW and 0 <= ny < GH and not ins[ny][nx]:
                    is_border = True
                    break
            if kind == "dirt":
                if is_border:
                    px[y][x] = PAL["dirt_edge"] if (x + y) % 3 != 0 else PAL["dirt1"]
                else:
                    px[y][x] = PAL["dirt0"]
            elif kind == "moss":
                if is_border:
                    px[y][x] = PAL["grass_dk"]
                else:
                    px[y][x] = PAL["moss0"]
            elif kind == "water":
                if is_border:
                    px[y][x] = PAL["bank"] if y < 12 else PAL["water_hi"]
                else:
                    px[y][x] = PAL["water0"] if (x + y) % 7 != 0 else PAL["water1"]
    # Add clean pixel details inside
    if kind == "dirt":
        for _ in range(10):
            cx, cy = rng.randrange(2, GW - 2), rng.randrange(2, GH - 2)
            if ins[cy][cx]:
                c = PAL["dirt1"] if rng.random() < 0.6 else PAL["dirt2"]
                px[cy][cx] = c
                if ins[cy][min(GW - 1, cx + 1)]:
                    px[cy][min(GW - 1, cx + 1)] = c
    elif kind == "moss":
        for _ in range(12):
            cx, cy = rng.randrange(1, GW - 2), rng.randrange(1, GH - 2)
            if ins[cy][cx]:
                c = PAL["moss1"] if rng.random() < 0.6 else PAL["moss2"]
                px[cy][cx] = c
                px[cy][cx + 1] = c
    elif kind == "water":
        # Horizontal water shimmer bars
        for ry, rx in ((7, 6 + (idx * 3) % 8), (16, 10 + (idx * 5) % 7)):
            if rx + 3 < GW and ins[ry][rx] and ins[ry][rx + 2]:
                px[ry][rx] = PAL["water_hi"]
                px[ry][rx + 1] = PAL["water_hi"]
                px[ry][rx + 2] = PAL["water_hi"]
    return px


def make_stone_cell(idx):
    px = [[PAL["stone0"] for _ in range(GW)] for _ in range(GH)]
    rng = random.Random(8000 + idx * 41)
    # Crisp pixel stone slab joints (staggered masonry)
    for x in range(GW):
        px[0][x] = PAL["stone_ln"]
        px[12][x] = PAL["stone_ln"]
        px[1][x] = PAL["stone_hi"]
        px[13][x] = PAL["stone_hi"]
    split1 = 11 if idx % 2 == 0 else 13
    split2 = (split1 + 12) % GW
    for y in range(0, 12):
        px[y][split1] = PAL["stone_ln"]
        px[y][(split1 + 1) % GW] = PAL["stone_hi"]
    for y in range(12, GH):
        px[y][split2] = PAL["stone_ln"]
        px[y][(split2 + 1) % GW] = PAL["stone_hi"]
    for _ in range(8):
        cx, cy = rng.randrange(2, GW - 2), rng.randrange(2, GH - 2)
        if cy not in (0, 1, 12, 13):
            px[cy][cx] = PAL["stone1"]
    if idx % 3 == 1:
        # Moss creeping in slab joint
        mx = rng.randrange(3, GW - 4)
        for dx in range(3):
            px[12][mx + dx] = PAL["grass_dk"]
            px[11][mx + dx] = PAL["grass1"]
    return px


atlas_small = Image.new("RGBA", (COLS * GW, ROWS * GH), (0, 0, 0, 255))


def blit_cell(col, row, px):
    for y in range(GH):
        for x in range(GW):
            atlas_small.putpixel((col * GW + x, row * GH + y), (*px[y][x], 255))


for c in range(COLS):
    blit_cell(c, 0, make_grass_cell(100 + c * 19, c % 4))
    blit_cell(c, 1, make_overlay_cell(c, "dirt", c))
    blit_cell(c, 2, make_overlay_cell(c, "moss", c))
    blit_cell(c, 3, make_stone_cell(c))
    blit_cell(c, 4, make_overlay_cell(c, "water", c))

# Upscale 2x Nearest Neighbor -> 48x48 per tile (matching character & prop pixel scale!)
atlas = atlas_small.resize((COLS * GW * 2, ROWS * GH * 2), Image.Resampling.NEAREST)
atlas_path = os.path.join(DST, "tiles", "ground_atlas.png")
atlas.save(atlas_path)
print(f"Saved clean 2x pixel ground_atlas.png: {atlas.size}")
