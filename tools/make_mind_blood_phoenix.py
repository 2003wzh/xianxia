"""Generate the original transparent phoenix sprite used by the blood-sect ultimate."""
from math import cos, pi, sin
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter


OUT = Path(__file__).resolve().parents[1] / "assets" / "fx" / "mind_blood_phoenix.png"
S = 3
W, H = 900, 640
SZ = W * S, H * S


def p(point):
    return round(point[0] * S), round(point[1] * S)


def cubic(a, b, c, d, count=24):
    result = []
    for i in range(count + 1):
        t = i / count
        u = 1.0 - t
        result.append(p((
            u**3 * a[0] + 3 * u**2 * t * b[0] + 3 * u * t**2 * c[0] + t**3 * d[0],
            u**3 * a[1] + 3 * u**2 * t * b[1] + 3 * u * t**2 * c[1] + t**3 * d[1],
        )))
    return result


def trace(draw, segments, fill, width):
    points = []
    for segment in segments:
        curve = cubic(*segment)
        if points and curve and curve[0] == points[-1]:
            curve = curve[1:]
        points.extend(curve)
    draw.line(points, fill=fill, width=width * S, joint="curve")
    return points


def closed_path(*segments):
    result = []
    for segment in segments:
        curve = cubic(*segment)
        if result and curve and curve[0] == result[-1]:
            curve = curve[1:]
        result.extend(curve)
    return result


def feather(base, control_a, control_b, tip, inner_a, inner_b, root, width):
    """An individually swept feather with an amber edge and a light-filled spine."""
    outer = cubic(base, control_a, control_b, tip, 18)
    inner = cubic(tip, inner_a, inner_b, root, 18)[1:]
    shape = outer + inner
    draw.polygon(shape, fill=(117, 20, 15, 225))
    draw.line(shape + shape[:1], fill=(255, 143, 34, 230), width=2 * S, joint="curve")
    draw.line(outer, fill=(255, 214, 105, 235), width=1 * S)
    spine = cubic(base, ((base[0] + tip[0]) / 2, (base[1] + tip[1]) / 2),
                  ((base[0] + tip[0]) / 2, (base[1] + tip[1]) / 2), tip, 10)
    draw.line(spine, fill=(255, 238, 163, 155), width=1 * S)


base = Image.new("RGBA", SZ, (0, 0, 0, 0))
draw = ImageDraw.Draw(base, "RGBA")

# Tapered phoenix-tail ribbons curling backwards from its body.
for idx, (start, cp1, cp2, end, core) in enumerate([
    ((427, 329), (347, 398), (224, 460), (79, 475), True),
    ((439, 349), (345, 447), (226, 507), (129, 509), False),
    ((457, 364), (393, 466), (294, 537), (222, 542), False),
    ((418, 344), (320, 405), (230, 426), (126, 438), False),
]):
    seg = [(start, (368, 380), (215, 463), end)]
    trace(draw, seg, (99, 12, 19, 235), 29 if core else 17)
    trace(draw, seg, (244, 63 + idx * 13, 22, 248), 18 if core else 9)
    trace(draw, seg, [(255, 196, 75, 255), (255, 145, 39, 242),
                      (255, 178, 48, 235), (255, 224, 112, 245)][idx], 5 if core else 3)
    if core:
        trace(draw, seg, (255, 251, 211, 235), 2)

# Rear wing, raised high to the right. Gold-edged feathers keep its fan shape legible.
for i in range(9):
    t = i / 8
    root = (548 + 9 * t, 252 + 17 * t)
    tip = (598 + 156 * t, 53 + 170 * t)
    feather(root, (root[0] + 52, root[1] - 90 - 18 * t),
            (tip[0] - 15, tip[1] + 63), tip,
            (tip[0] - 6, tip[1] + 100), (root[0] - 5, root[1] + 45),
            (root[0] - 9, root[1] + 4), 20)

# Near wing fan, sweeping outward and upward. Long scapular feathers make a clear silhouette.
for i in range(11):
    t = i / 10
    root = (510 - 18 * t, 266 + 4 * t)
    tip = (414 - 31 * i, 80 + 21 * i)
    feather(root, (root[0] - 72 - 19 * t, root[1] - 110),
            (tip[0] + 74, tip[1] + 83), tip,
            (tip[0] + 61, tip[1] + 111), (root[0] + 2, root[1] + 66),
            (root[0] + 11, root[1] + 7), 22)

# Decorative coverts tuck the wing roots together into a single broad form.
for wing in [
    [((525, 265), (433, 193), (303, 137), (164, 101)),
     ((164, 101), (315, 155), (390, 226), (520, 291))],
    [((553, 255), (602, 177), (673, 114), (755, 90)),
     ((755, 90), (697, 178), (640, 242), (550, 290))],
]:
    polygon = closed_path(*wing)
    draw.polygon(polygon, fill=(174, 27, 19, 190))
    draw.line(polygon + polygon[:1], fill=(255, 179, 63, 237), width=3 * S, joint="curve")

# Layered shoulder feathers form the signature sweeping scallop on each wing.
for i in range(8):
    t = i / 7
    for sign in (-1, 1):
        root = (535 + sign * (8 + 9 * i), 265 + 9 * t)
        tip = (535 + sign * (100 + 37 * i), 163 + 25 * i)
        mid = (root[0] * 0.52 + tip[0] * 0.48, root[1] * 0.52 + tip[1] * 0.48)
        feather(root,
                (mid[0] + sign * 7, mid[1] - 58),
                (tip[0] - sign * 15, tip[1] + 27),
                tip,
                (tip[0] - sign * 3, tip[1] + 52),
                (root[0] + sign * 13, root[1] + 50),
                (root[0] + sign * 6, root[1] + 3), 16)

# Plumes stream off the crown, giving the bird the characteristic phoenix crest.
for i, shift in enumerate((-34, -15, 4, 22, 37)):
    start = (564 + shift * 0.22, 170 + abs(shift) * 0.12)
    end = (589 + shift, 42 + abs(shift) * 0.9)
    path = cubic(start, (572 + shift, 126), (621 + shift * 1.3, 90), end)
    draw.line(path, fill=(123, 13, 20, 250), width=16 * S, joint="curve")
    draw.line(path, fill=(248, 75 + i * 12, 23, 255), width=10 * S, joint="curve")
    draw.line(path, fill=(255, 209, 76, 255), width=4 * S, joint="curve")
    draw.line(path, fill=(255, 249, 191, 235), width=1 * S, joint="curve")

# Curved neck and hooked beak. The bird faces up and to the right as it dives past.
neck = closed_path(
    ((522, 287), (541, 233), (559, 194), (592, 163)),
    ((592, 163), (626, 135), (642, 145), (631, 169)),
    ((631, 169), (624, 192), (608, 203), (590, 218)),
    ((590, 218), (580, 251), (596, 277), (628, 294)),
    ((628, 294), (592, 301), (554, 306), (522, 287)),
)
draw.polygon(neck, fill=(103, 15, 21, 250))
draw.line(neck + neck[:1], fill=(255, 163, 54, 250), width=4 * S, joint="curve")
trace(draw, [((547, 280), (553, 243), (589, 207), (620, 171))],
      (255, 220, 107, 255), 7)
trace(draw, [((553, 281), (560, 242), (592, 210), (619, 176))],
      (255, 249, 211, 248), 2)

# Eye, brow, and pointed beak in high contrast against the warm feathers.
draw.ellipse((p((622, 164)), p((638, 180))), fill=(40, 11, 15, 255))
draw.ellipse((p((628, 168)), p((634, 174))), fill=(255, 249, 208, 255))
draw.ellipse((p((630, 169)), p((634, 173))), fill=(53, 16, 14, 255))
beak = closed_path(
    ((630, 183), (645, 175), (659, 177), (675, 177)),
    ((675, 177), (666, 190), (649, 195), (634, 191)),
    ((634, 191), (632, 188), (630, 185), (630, 183)),
)
draw.polygon(beak, fill=(255, 211, 94, 255))
draw.line(beak, fill=(255, 249, 194, 255), width=2 * S)
draw.line(cubic((645, 189), (653, 187), (660, 181), (675, 177)),
          fill=(133, 36, 18, 255), width=2 * S)

# Ember-specks break the outline into a living, painterly trail.
rng_seed = 14831
for i in range(88):
    rng_seed = (rng_seed * 1664525 + 1013904223) & 0xFFFFFFFF
    x = 110 + ((rng_seed >> 8) % 685)
    rng_seed = (rng_seed * 1664525 + 1013904223) & 0xFFFFFFFF
    y = 95 + ((rng_seed >> 8) % 390)
    distance = ((x - 492) / 345) ** 2 + ((y - 253) / 235) ** 2
    if distance < 0.42 or distance > 1.0:
        continue
    size = 1 + (i % 3)
    col = [(255, 101, 30, 200), (255, 199, 74, 225), (255, 238, 164, 195)][i % 3]
    draw.ellipse((p((x - size, y - size)), p((x + size, y + size))), fill=col)

# A soft local aureole only, so the sprite remains transparent and blends with the VFX.
glow_mask = base.getchannel("A").filter(ImageFilter.GaussianBlur(18 * S))
glow = Image.new("RGBA", SZ, (255, 79, 20, 0))
glow.putalpha(glow_mask.point(lambda a: min(85, round(a * 0.20))))
result = Image.alpha_composite(glow, base).resize((W, H), Image.Resampling.LANCZOS)
result.save(OUT, optimize=True)
print(f"Created {OUT} ({W}x{H}, transparent RGBA)")
