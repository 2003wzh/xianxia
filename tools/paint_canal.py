"""Paint the west canal at (5, 7) in Qingyang, at 24 pixels per tile."""
from pathlib import Path
from random import Random

import numpy as np
from PIL import Image, ImageDraw

ASSETS = Path(__file__).resolve().parents[1] / "assets"
TILE = 24
W, H = 7 * TILE, 31 * TILE
LEFT, RIGHT = 2 * TILE, 5 * TILE - 1


def mix(a, b, t):
    a = np.asarray(a, dtype="f")
    return a + (np.asarray(b, dtype="f") - a) * np.clip(t, 0, 1)[..., None]


def paint():
    rng = Random(3401)
    nr = np.random.default_rng(809)
    y, x = np.mgrid[:H, :W]

    def noise(w, h):
        samples = nr.random((round(H / h), round(W / w)), dtype="f")
        img = Image.fromarray(samples).resize((W, H), Image.Resampling.BICUBIC)
        return np.asarray(img) * 2 - 1

    # Keep the exposed streets identical to the city's offset, scale and paving tint.
    tiles = Image.open(ASSETS / "tiles/city_pave.png").convert("RGB")
    repeat = 8 * TILE
    atlas = np.asarray(tiles.resize((repeat, repeat), Image.Resampling.BOX))
    paving = atlas[(y + 7*TILE) % repeat, (x + 5*TILE) % repeat] * (.83, .89, .97)
    shore = np.minimum(x - LEFT, RIGHT - x)
    street = np.maximum(10*TILE - y, y - 14*TILE)
    large, mid, fine, grain = noise(35, 49), noise(13, 10), noise(4, 4), noise(1.8, 2)
    edge = np.minimum(shore + 35, street) + 5*mid + 4*fine + 5*large + grain
    edge = np.minimum(edge, shore + 41)
    level = np.floor((.48 + .18*large + .19*mid + .1*fine + .065*grain)*10) / 10
    grass = mix((29, 58, 54), (66, 104, 65), level*2)
    grass = mix(grass, (155, 164, 77), (level - .52)*1.98)
    land = mix(paving, (57, 72, 54), (edge+3)*.21)
    land = mix(land, grass, edge*.35)

    # Narrow bands of sky between the willow canopies and the masonry shadows.
    ripple = .54*noise(13, 2.3) + .39*noise(26, 4.4) + .11*grain
    sun = .58 + .22*large + .11*mid + .17*ripple
    water = mix((18, 52, 79), (51, 144, 151), np.floor(sun*14)/14)
    water = mix(water, (83, 160, 139), np.exp(-abs(shore-9)*.12)*.47)
    drift = np.rint(ripple*5 + np.sin(y*.46)*1.6).astype(int)
    willow = Image.open(ASSETS / "world/city/willow.png").convert("RGBA")
    canopy = np.asarray(willow.resize((95, 62), Image.Resampling.BOX))[::-1]
    # The footprints are the same ones used by _city_prop in world_stage.gd.
    for wx, positions in ((5.6, (12, 25.5, 31)), (10.6, (10, 14.5, 23.5, 28, 33))):
        u = x - round((wx-5)*TILE) + 47 + drift
        for wy in positions:
            v = y - round((wy-7)*TILE) + np.rint(ripple*2).astype(int)
            leaf = canopy[v.clip(0, 61), u.clip(0, 94)]
            opacity = (u >= 0) & (u < 95) & (v >= 0) & (v < 62)
            reflection = leaf[..., :3]*(.47, .54, .42) + (6, 40, 48)
            water = mix(water, reflection, opacity * leaf[..., 3] / 365)

    water = mix(water, (154, 213, 204), (ripple-.47)*1.09)
    water = mix(water, (12, 40, 55), (9-shore+drift*.32)*.096)
    water = mix(water, (117, 183, 152), (1.3-abs(shore-4+fine+ripple))*.41)
    # Arch and abutment shadows. Reflections of the two street lamps break into sparks.
    arch = 308 + .004*(x-72)**2 + drift*.35
    water = mix(water, (8, 28, 43), np.minimum(y-243, arch-y)*.078)
    for px, py in ((61, 331), (108, 349)):
        glow = np.exp(-((x-px+drift)/6)**2 - ((y-py)/22)**2)
        water = mix(water, (250, 140, 63), glow*(.5 + 1.35*ripple))
        water = mix(water, (255, 217, 125), (glow*.87+ripple-1)*2)

    channel = shore >= 0
    img = Image.fromarray(np.where(channel[..., None], water, land).astype("uint8"))
    pen = ImageDraw.Draw(img)

    # Carve two staggered courses of stone, with a narrow vertical face at the water.
    for side, rim in ((-1, LEFT-1), (1, RIGHT+1)):
        def at(n):
            return rim + side*n

        for a, b in ((0, 263), (294, H)):
            pen.rectangle((min(at(0), at(11)), a, max(at(0), at(11)), b), "#283d3b")
            top = a
            while top < b-3:
                end = min(b, top + rng.randint(12, 24))
                tint = rng.choice(("#858a77", "#707d70", "#77837a", "#848978"))
                pen.polygon([(at(2), top+2), (at(4), top+1), (at(9), top+1),
                             (at(11), top+3), (at(10), end-1), (at(3), end-1)], tint)
                pen.line((at(2), top+3, at(2), end-2), "#566b5d" if side == 1 else "#aca888")
                pen.line((at(4), top+1, at(9), top+1), "#b5ae97")
                pen.line((at(3), end, at(9), end), "#425249")
                pen.line((at(1), top+4, at(1), end-2), "#485e57")
                for _ in range(8):
                    u, v = rng.randint(3, 9), rng.randint(top+2, end-2)
                    pen.line((at(u), v, at(u+1), v), rng.choice(("#657063", "#949681")))
                top = end

        # Dense patches of sedge and tiny blossoms, with gaps at each bridge landing.
        for _ in range(1520):
            u, v = rng.randint(6, 45), rng.randrange(H)
            p = at(u)
            if street[v, p] < 3 or edge[v, p] < -1 or mid[v, p] < rng.uniform(-1.9, -.1):
                continue
            pen.line((p-2, v, p+2, v), "#263f36")
            for j in (-1, 0, 1):
                height = rng.randint(2, 6)
                q = p + j*rng.randint(1, 4)
                pen.line((p, v-1, q, v-height), rng.choice(("#5b813f", "#769547", "#8f9f50")))
                if rng.random() < .45:
                    pen.point((q, v-height), "#bfbb6b")
            if rng.random() < .046:
                for _ in range(4):
                    px, py = p+rng.randint(-4, 4), v-rng.randint(2, 7)
                    pen.line((px, py, px+1, py), rng.choice(("#ffda9e", "#ede6b4", "#eeaa72")))
                    pen.point((px, py+1), "#af7646")

    # Let the arch shadow continue onto the two stone faces under the bridge.
    shade = np.minimum(y-251, arch+6-y) * .044
    shade = np.clip(shade, 0, .54) * np.clip((shore+30)/22, 0, 1) * ~channel
    img = Image.fromarray(mix(img, (16, 29, 43), shade).astype("uint8"))
    pen = ImageDraw.Draw(img)
    for _ in range(146):
        px, py = rng.randint(LEFT+8, RIGHT-8), rng.randrange(H)
        if 247 < py < 310:
            continue
        pen.line((px-4, py, px+rng.randrange(4), py), rng.choice(("#71aeb3", "#83c8c4", "#5fa3a4")))
        if rng.random() < .3:
            pen.line((px+2, py+2, px+4, py+2), "#b1d7cd")

    # Small islands of lotus leaves at the quieter stretches.
    for cx, cy in ((58, 64), (108, 155), (59, 218), (58, 385), (106, 484),
                   (65, 564), (107, 676)):
        for i in range(8):
            px, py = cx+rng.randint(-5, 5), cy+rng.randint(-13, 13)
            radius = rng.randint(2, 5)
            box = px-radius, py-radius//2, px+radius, py+radius//2
            pen.ellipse((box[0], box[1]+2, box[2], box[3]+2), "#153e45")
            pen.pieslice(box, 25, 321, rng.choice(("#648b44", "#729b52", "#50875a")))
            pen.arc(box, 165, 288, "#b3bf6a")
            if i == 7:
                pen.polygon([(px-4, py-3), (px-1, py-2), (px, py-5), (px+1, py-2),
                             (px+4, py-3), (px+1, py+1), (px-2, py)], "#f2a99a")
                pen.line((px-1, py-2, px+1, py-2), "#fff0cf")

    # Only this alpha range is animated by land_water.gdshader.
    img.putalpha(Image.fromarray(np.where(channel, 192, 255).astype("uint8")))
    out = ASSETS / "world/land/canal.png"
    img.save(out)
    print(out, img.size, img.mode, img.getchannel("A").getcolors())


if __name__ == "__main__":
    paint()
