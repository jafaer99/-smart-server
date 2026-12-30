"""Draws the paper textures in assets/art (original work). Needs numpy and Pillow.

Most textures are light gray so the game can tint them with theme colors.
Run from the project folder: python3 tools/make_art.py
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = "assets/art/"
rng = np.random.default_rng(5)


def wrap_blur(a, r):
    """Blur that wraps around the edges, so tiles have no seams."""
    k = np.exp(-0.5 * (np.arange(-3 * r, 3 * r + 1) / r) ** 2)
    k /= k.sum()
    for axis in (0, 1):
        a = sum(w * np.roll(a, i - 3 * r, axis) for i, w in enumerate(k))
    return a


def normal(a):
    return (a - a.mean()) / a.std()


def grain(n, strength):
    a = normal(rng.standard_normal((n, n))) * 0.5
    a += normal(wrap_blur(rng.standard_normal((n, n)), 2)) + normal(wrap_blur(rng.standard_normal((n, n)), 12)) * 0.8
    return a * strength


def save_gray(shade, alpha, name):
    g = np.clip(shade * 255, 0, 255).astype(np.uint8)
    al = np.clip(alpha * 255, 0, 255).astype(np.uint8)
    Image.fromarray(np.dstack([g, g, g, al]), "RGBA").save(OUT + name)


def big_mask(size, draw, scale=4):
    img = Image.new("L", (size * scale, size * scale), 0)
    draw(ImageDraw.Draw(img), scale)
    return np.asarray(img.resize((size, size), Image.LANCZOS)) / 255.0


# Kraft paper grain, 256 px tile, with a few short fibers.
n = 256
paper = 0.965 + grain(n, 0.010)
fibers = np.zeros((n, n))
for _ in range(90):
    x, y, ang = rng.uniform(0, n), rng.uniform(0, n), rng.uniform(0, np.pi)
    for t in range(int(rng.uniform(6, 20))):
        fibers[int(y + t * np.sin(ang)) % n, int(x + t * np.cos(ang)) % n] = rng.choice([-1, 1])
        ang += rng.normal(0, 0.08)
save_gray(paper + wrap_blur(fibers, 1) * 0.10, np.ones((n, n)), "grain.png")

# Folded paper square: light upper-left half, darker lower-right half, a crease
# with a bright and a dark side, thin lit and shaded edges.
n = 128
yy, xx = np.mgrid[0:n, 0:n] + 0.5
mask = big_mask(n, lambda d, s: d.rounded_rectangle([4 * s, 4 * s, (n - 4) * s - 1, (n - 4) * s - 1], 7 * s, fill=255))
dist = (xx + yy - n) / np.sqrt(2)
shade = np.where(dist < 0, 0.965 + dist * 0.0006, 0.80 + dist * 0.0009)
shade = np.where(np.abs(dist) < 1.0, 0.885, shade)
shade += 0.05 * np.exp(-((dist + 2.5) / 1.6) ** 2) - 0.05 * np.exp(-((dist - 2.5) / 2.2) ** 2)
edge_l, edge_d = np.minimum(xx, yy) - 4, n - 4 - np.maximum(xx, yy)
shade += 0.06 * np.exp(-(edge_l / 2.0) ** 2) - 0.10 * np.exp(-(edge_d / 2.2) ** 2)
save_gray(shade + grain(n, 0.008), mask, "square.png")

# Soft shadow under a square. The square covers the middle 128 of 176 px.
n = 176
img = Image.new("L", (n, n), 0)
ImageDraw.Draw(img).rounded_rectangle([28, 28, n - 29, n - 29], 8, fill=255)
save_gray(np.zeros((n, n)), np.asarray(img.filter(ImageFilter.GaussianBlur(7))) / 255.0, "shadow.png")

# Paper plane pointing right: four folded facets.
n = 128
facets = [([(122, 62), (8, 18), (34, 56)], 1.0), ([(122, 62), (34, 56), (44, 68)], 0.72),
          ([(122, 62), (44, 68), (40, 100)], 0.60), ([(122, 62), (44, 68), (78, 106)], 0.88)]
shade, alpha = np.zeros((n, n)), np.zeros((n, n))
for points, light in facets:
    m = big_mask(n, lambda d, s: d.polygon([(x * s, y * s) for x, y in points], fill=255))
    shade = shade * (1 - m) + light * m
    alpha = np.maximum(alpha, m)
save_gray(np.where(alpha > 0, shade / np.maximum(alpha, 0.01), 1.0), alpha, "plane.png")

# Color-blind patterns: 6 tiles of 64 px in a row, drawn over the squares.
def pattern(d, s, k):
    ox, c = k * 64 * s, 32 * s
    w = 6 * s
    if k == 0:
        d.ellipse([ox + c - 13 * s, c - 13 * s, ox + c + 13 * s, c + 13 * s], fill=255)
    elif k == 1:
        for y in (20, 32, 44):
            d.rectangle([ox + 14 * s, y * s - w / 2, ox + 50 * s, y * s + w / 2], fill=255)
    elif k == 2:
        d.line([ox + 18 * s, 18 * s, ox + 46 * s, 46 * s], fill=255, width=int(w * 1.2))
        d.line([ox + 46 * s, 18 * s, ox + 18 * s, 46 * s], fill=255, width=int(w * 1.2))
    elif k == 3:
        d.polygon([(ox + c, 14 * s), (ox + 50 * s, 46 * s), (ox + 14 * s, 46 * s)], fill=255)
    elif k == 4:
        d.rectangle([ox + 17 * s, 17 * s, ox + 47 * s, 47 * s], outline=255, width=int(w))
    else:
        for x in (22, 42):
            for y in (22, 42):
                d.ellipse([ox + (x - 6) * s, (y - 6) * s, ox + (x + 6) * s, (y + 6) * s], fill=255)


img = Image.new("L", (6 * 64 * 4, 64 * 4), 0)
for i in range(6):
    pattern(ImageDraw.Draw(img), 4, i)
a = np.asarray(img.resize((384, 64), Image.LANCZOS)) / 255.0
save_gray(np.ones_like(a), a, "patterns.png")


# --- Journey: star and obstacles, in full color ------------------------------
def layer(size, draw, scale=4):
    img = Image.new("RGBA", (size * scale, size * scale), (0, 0, 0, 0))
    draw(ImageDraw.Draw(img), scale)
    return img.resize((size, size), Image.LANCZOS)


def star(name):
    """A folded five-pointed star: each point has a light and a dark half."""
    def draw(d, s):
        c, tips = 64, []
        for i in range(10):
            r, a = (56 if i % 2 == 0 else 25), -np.pi / 2 + i * np.pi / 5
            tips.append(((c + r * np.cos(a)) * s, (c + 3 + r * np.sin(a)) * s))
        for i in range(10):
            d.polygon([(c * s, (c + 3) * s), tips[i], tips[(i + 1) % 10]],
                      fill=(255, 255, 255, 255) if i % 2 == 0 else (205, 205, 205, 255))
    layer(128, draw).save(OUT + name)


def card_base(color):
    a = np.asarray(Image.open(OUT + "square.png").convert("RGBA")).astype(float)
    flat = np.where(dist_128 < 0, 0.95, 0.93) + grain(128, 0.010)
    out = np.dstack([np.clip(flat * ch, 0, 255) for ch in color] + [a[..., 3]])
    return Image.fromarray(out.astype(np.uint8), "RGBA")


yy, xx = np.mgrid[0:128, 0:128] + 0.5
dist_128 = xx + yy - 128


def pin_draw(d, s):
    d.ellipse([44 * s, 78 * s, 100 * s, 94 * s], fill=(0, 0, 0, 60))
    d.polygon([(60 * s, 66 * s), (68 * s, 66 * s), (64 * s, 98 * s)], fill=(120, 120, 125, 255))
    d.ellipse([34 * s, 26 * s, 94 * s, 78 * s], fill=(176, 52, 48, 255))
    d.ellipse([38 * s, 20 * s, 90 * s, 66 * s], fill=(222, 78, 66, 255))
    d.ellipse([48 * s, 26 * s, 68 * s, 40 * s], fill=(255, 255, 255, 120))


def strip(d, s, down):
    a, b = ((14, 34), (94, 114)) if down else ((94, 114), (14, 34))
    pts = [(a[0] * s, 14 * s), (a[1] * s, 14 * s), (b[1] * s, 114 * s), (b[0] * s, 114 * s)]
    pts = [(14 * s, 34 * s), (34 * s, 14 * s), (114 * s, 94 * s), (94 * s, 114 * s)] if down else \
          [(94 * s, 14 * s), (114 * s, 34 * s), (34 * s, 114 * s), (14 * s, 94 * s)]
    d.polygon(pts, fill=(120, 178, 214, 225))
    for t in range(1, 6):
        k = t / 6
        p = [(pts[0][0] + (pts[3][0] - pts[0][0]) * k, pts[0][1] + (pts[3][1] - pts[0][1]) * k),
             (pts[1][0] + (pts[2][0] - pts[1][0]) * k, pts[1][1] + (pts[2][1] - pts[1][1]) * k)]
        d.line(p, fill=(255, 255, 255, 110), width=3 * s)


star("star.png")
base = card_base((236, 228, 212))
Image.alpha_composite(base, layer(128, pin_draw)).save(OUT + "pin.png")
one = Image.alpha_composite(base, layer(128, lambda d, s: strip(d, s, True)))
one.save(OUT + "tape_1.png")
Image.alpha_composite(one, layer(128, lambda d, s: strip(d, s, False))).save(OUT + "tape_2.png")


def box_draw(damage):
    def draw(d, s):
        edge, face, tape = (150, 106, 62, 255), (199, 152, 100, 255), (228, 200, 150, 255)
        d.rounded_rectangle([10 * s, 10 * s, 118 * s, 118 * s], 8 * s, fill=edge)
        d.rounded_rectangle([15 * s, 15 * s, 113 * s, 113 * s], 6 * s, fill=face)
        d.line([(15 * s, 64 * s), (113 * s, 64 * s)], fill=edge, width=3 * s)
        d.rectangle([54 * s, 15 * s, 74 * s, 113 * s], fill=tape)
        # Every hit tears one more corner open.
        if damage >= 1:
            d.polygon([(113 * s, 15 * s), (68 * s, 15 * s), (82 * s, 30 * s), (88 * s, 26 * s), (96 * s, 46 * s), (113 * s, 58 * s)], fill=(74, 52, 34, 255))
        if damage >= 2:
            d.polygon([(15 * s, 113 * s), (62 * s, 113 * s), (50 * s, 96 * s), (40 * s, 98 * s), (32 * s, 78 * s), (15 * s, 70 * s)], fill=(74, 52, 34, 255))
            d.line([(40 * s, 22 * s), (50 * s, 44 * s), (42 * s, 60 * s)], fill=edge, width=4 * s)
    return draw


def weight_draw(d, s):
    d.rounded_rectangle([12 * s, 12 * s, 116 * s, 116 * s], 18 * s, fill=(58, 66, 78, 255))
    d.rounded_rectangle([18 * s, 16 * s, 110 * s, 104 * s], 15 * s, fill=(92, 102, 118, 255))
    d.ellipse([40 * s, 36 * s, 88 * s, 84 * s], fill=(58, 66, 78, 255))
    d.ellipse([44 * s, 34 * s, 84 * s, 74 * s], fill=(150, 160, 176, 255))
    d.ellipse([52 * s, 40 * s, 66 * s, 50 * s], fill=(235, 240, 246, 200))


def lock_draw(d, s):
    d.rounded_rectangle([6 * s, 6 * s, 122 * s, 122 * s], 8 * s, fill=(60, 48, 40, 120))
    d.arc([42 * s, 24 * s, 86 * s, 76 * s], 180, 360, fill=(226, 222, 212, 255), width=10 * s)
    d.line([(47 * s, 48 * s), (47 * s, 62 * s)], fill=(226, 222, 212, 255), width=10 * s)
    d.line([(81 * s, 48 * s), (81 * s, 62 * s)], fill=(226, 222, 212, 255), width=10 * s)
    d.rounded_rectangle([32 * s, 58 * s, 96 * s, 106 * s], 8 * s, fill=(242, 179, 61, 255))
    d.ellipse([57 * s, 70 * s, 71 * s, 84 * s], fill=(90, 62, 24, 255))
    d.polygon([(61 * s, 80 * s), (67 * s, 80 * s), (70 * s, 97 * s), (58 * s, 97 * s)], fill=(90, 62, 24, 255))


def key_draw(d, s):
    for off, color in ((4, (0, 0, 0, 70)), (0, (242, 179, 61, 255))):
        d.ellipse([(18 + 0) * s, (40 + off) * s, 66 * s, (88 + off) * s], fill=color)
        d.rectangle([60 * s, (58 + off) * s, 112 * s, (70 + off) * s], fill=color)
        d.rectangle([84 * s, (68 + off) * s, 93 * s, (84 + off) * s], fill=color)
        d.rectangle([101 * s, (68 + off) * s, 110 * s, (88 + off) * s], fill=color)
    d.ellipse([32 * s, 54 * s, 52 * s, 74 * s], fill=(150, 98, 26, 255))


for left in (1, 2, 3):
    layer(128, box_draw(3 - left)).save(OUT + "box_%d.png" % left)
layer(128, weight_draw).save(OUT + "weight.png")
layer(128, lock_draw).save(OUT + "lock.png")
layer(128, key_draw).save(OUT + "key.png")


# --- White icons for the helper buttons ---------------------------------------
W = (255, 255, 255, 255)


def arrow_head(d, s, x, y, angle, r):
    pts = [((x + r * np.cos(angle + k)) * s, (y + r * np.sin(angle + k)) * s) for k in (0, 2.4, -2.4)]
    d.polygon(pts, fill=W)


def hint_draw(d, s):
    d.ellipse([34 * s, 14 * s, 94 * s, 74 * s], fill=W)
    d.polygon([(44 * s, 62 * s), (84 * s, 62 * s), (78 * s, 86 * s), (50 * s, 86 * s)], fill=W)
    d.rounded_rectangle([50 * s, 91 * s, 78 * s, 99 * s], 4 * s, fill=W)
    d.rounded_rectangle([54 * s, 104 * s, 74 * s, 112 * s], 4 * s, fill=W)


def rotate_draw(d, s):
    d.arc([26 * s, 26 * s, 102 * s, 102 * s], -50, 230, fill=W, width=13 * s)
    arrow_head(d, s, 90, 36, -2.3, 24)


def swap_draw(d, s):
    for y, a, b, angle in ((44, 20, 86, 0), (84, 42, 108, np.pi)):
        d.rounded_rectangle([a * s, (y - 6) * s, b * s, (y + 6) * s], 5 * s, fill=W)
        arrow_head(d, s, 92 if angle == 0 else 36, y, angle, 22)


def scissors_draw(d, s):
    d.line([(48 * s, 80 * s), (92 * s, 14 * s)], fill=W, width=11 * s)
    d.line([(80 * s, 80 * s), (36 * s, 14 * s)], fill=W, width=11 * s)
    d.ellipse([22 * s, 74 * s, 58 * s, 110 * s], outline=W, width=10 * s)
    d.ellipse([70 * s, 74 * s, 106 * s, 110 * s], outline=W, width=10 * s)


for name, draw in (("hint", hint_draw), ("rotate", rotate_draw), ("swap", swap_draw), ("scissors", scissors_draw)):
    layer(128, draw).save(OUT + "icon_" + name + ".png")


# --- Milestone 11: money, menu icons and the squares of the other themes ------
def coin_draw(d, s):
    """A sewing button: rim, face and four holes."""
    d.ellipse([8 * s, 12 * s, 120 * s, 124 * s], fill=(0, 0, 0, 60))
    d.ellipse([8 * s, 6 * s, 120 * s, 118 * s], fill=(201, 134, 34, 255))
    d.ellipse([13 * s, 9 * s, 115 * s, 111 * s], fill=(242, 179, 61, 255))
    d.ellipse([28 * s, 24 * s, 100 * s, 96 * s], fill=(214, 148, 42, 255))
    d.ellipse([30 * s, 28 * s, 98 * s, 96 * s], fill=(249, 200, 96, 255))
    for x in (51, 77):
        for y in (49, 75):
            d.ellipse([(x - 8) * s, (y - 8) * s, (x + 8) * s, (y + 8) * s], fill=(122, 74, 16, 255))


def gift_draw(d, s):
    d.rectangle([22 * s, 58 * s, 106 * s, 110 * s], fill=W)
    d.rounded_rectangle([14 * s, 38 * s, 114 * s, 60 * s], 4 * s, fill=W)
    d.ellipse([34 * s, 14 * s, 64 * s, 40 * s], outline=W, width=8 * s)
    d.ellipse([64 * s, 14 * s, 94 * s, 40 * s], outline=W, width=8 * s)
    d.rectangle([59 * s, 40 * s, 69 * s, 110 * s], fill=(0, 0, 0, 70))
    d.rectangle([22 * s, 60 * s, 106 * s, 64 * s], fill=(0, 0, 0, 70))


def shop_draw(d, s):
    d.rectangle([24 * s, 56 * s, 104 * s, 110 * s], fill=W)
    d.polygon([(26 * s, 18 * s), (102 * s, 18 * s), (116 * s, 52 * s), (12 * s, 52 * s)], fill=W)
    for i in range(4):
        d.pieslice([(12 + i * 26) * s, 38 * s, (38 + i * 26) * s, 66 * s], 0, 180, fill=W)
    d.rectangle([54 * s, 74 * s, 76 * s, 110 * s], fill=(0, 0, 0, 80))


def trophy_draw(d, s):
    d.arc([14 * s, 22 * s, 54 * s, 66 * s], 60, 300, fill=W, width=8 * s)
    d.arc([74 * s, 22 * s, 114 * s, 66 * s], 240, 480, fill=W, width=8 * s)
    d.rectangle([34 * s, 14 * s, 94 * s, 48 * s], fill=W)
    d.pieslice([34 * s, 12 * s, 94 * s, 80 * s], 0, 180, fill=W)
    d.rectangle([58 * s, 76 * s, 70 * s, 98 * s], fill=W)
    d.rounded_rectangle([38 * s, 96 * s, 90 * s, 112 * s], 4 * s, fill=W)


def shield_draw(d, s):
    d.polygon([(64 * s, 10 * s), (110 * s, 26 * s), (106 * s, 72 * s), (64 * s, 118 * s), (22 * s, 72 * s), (18 * s, 26 * s)], fill=W)
    d.line([(44 * s, 60 * s), (60 * s, 78 * s), (88 * s, 42 * s)], fill=(0, 0, 0, 110), width=10 * s)


def no_ads_draw(d, s):
    d.rounded_rectangle([26 * s, 40 * s, 102 * s, 88 * s], 6 * s, outline=W, width=8 * s)
    d.ellipse([8 * s, 8 * s, 120 * s, 120 * s], outline=W, width=11 * s)
    d.line([(28 * s, 28 * s), (100 * s, 100 * s)], fill=W, width=11 * s)


for name, draw in (("coin", coin_draw), ("gift", gift_draw), ("shop", shop_draw), ("trophy", trophy_draw), ("shield", shield_draw), ("no_ads", no_ads_draw)):
    layer(128, draw).save(OUT + "icon_" + name + ".png")


# --- Windows with picture buttons, and the picture that means "watch an ad" ---
NONE = (0, 0, 0, 0)


def ad_draw(d, s):
    """A clapperboard with a play sign."""
    d.rounded_rectangle([10 * s, 50 * s, 118 * s, 114 * s], 8 * s, fill=W)
    d.polygon([(55 * s, 63 * s), (55 * s, 101 * s), (85 * s, 82 * s)], fill=NONE)
    turn = lambda x, y: ((10 + (x - 10) * 0.988 + (y - 47) * 0.156) * s, (47 - (x - 10) * 0.156 + (y - 47) * 0.988) * s)
    d.polygon([turn(10, 26), turn(118, 26), turn(118, 47), turn(10, 47)], fill=W)
    for i in range(4):
        d.polygon([turn(22 + i * 28, 25), turn(34 + i * 28, 25), turn(24 + i * 28, 48), turn(12 + i * 28, 48)], fill=NONE)


def sound_draw(d, s):
    d.polygon([(14 * s, 48 * s), (32 * s, 48 * s), (62 * s, 24 * s), (62 * s, 104 * s), (32 * s, 80 * s), (14 * s, 80 * s)], fill=W)
    d.arc([44 * s, 40 * s, 88 * s, 88 * s], -52, 52, fill=W, width=10 * s)
    d.arc([40 * s, 20 * s, 116 * s, 108 * s], -52, 52, fill=W, width=10 * s)


def music_draw(d, s):
    d.polygon([(44 * s, 30 * s), (104 * s, 16 * s), (104 * s, 40 * s), (44 * s, 54 * s)], fill=W)
    d.rectangle([44 * s, 30 * s, 55 * s, 98 * s], fill=W)
    d.rectangle([93 * s, 18 * s, 104 * s, 86 * s], fill=W)
    d.ellipse([18 * s, 82 * s, 55 * s, 112 * s], fill=W)
    d.ellipse([67 * s, 70 * s, 104 * s, 100 * s], fill=W)


def vibration_draw(d, s):
    d.rounded_rectangle([39 * s, 12 * s, 89 * s, 116 * s], 11 * s, fill=W)
    d.rounded_rectangle([48 * s, 26 * s, 80 * s, 86 * s], 4 * s, fill=NONE)
    d.ellipse([58 * s, 94 * s, 70 * s, 106 * s], fill=NONE)
    for x, way in ((24, -1), (104, 1)):
        pts = [(x + way * (10 if i % 2 else 0), 40 + i * 12) for i in range(5)]
        d.line([(px * s, py * s) for px, py in pts], fill=W, width=9 * s, joint="curve")


def home_draw(d, s):
    d.polygon([(64 * s, 12 * s), (120 * s, 64 * s), (8 * s, 64 * s)], fill=W)
    d.rounded_rectangle([24 * s, 56 * s, 104 * s, 114 * s], 6 * s, fill=W)
    d.rectangle([53 * s, 78 * s, 75 * s, 115 * s], fill=NONE)


def close_draw(d, s):
    for a, b in ((28, 100), (100, 28)):
        d.line([(a * s, 28 * s), (b * s, 100 * s)], fill=W, width=22 * s)
        for x, y in ((a, 28), (b, 100)):
            d.ellipse([(x - 11) * s, (y - 11) * s, (x + 11) * s, (y + 11) * s], fill=W)


def missions_draw(d, s):
    d.rounded_rectangle([20 * s, 18 * s, 108 * s, 118 * s], 10 * s, fill=W)
    d.rounded_rectangle([44 * s, 8 * s, 84 * s, 30 * s], 7 * s, fill=W)
    d.rounded_rectangle([50 * s, 22 * s, 78 * s, 27 * s], 2 * s, fill=NONE)
    for y in (50, 72, 94):
        d.line([(32 * s, y * s), (39 * s, (y + 7) * s), (51 * s, (y - 7) * s)], fill=NONE, width=7 * s)
        d.rounded_rectangle([60 * s, (y - 3) * s, 96 * s, (y + 4) * s], 3 * s, fill=NONE)


def share_draw(d, s):
    d.line([(96 * s, 28 * s), (32 * s, 64 * s), (96 * s, 100 * s)], fill=W, width=11 * s)
    for x, y in ((96, 28), (32, 64), (96, 100)):
        d.ellipse([(x - 19) * s, (y - 19) * s, (x + 19) * s, (y + 19) * s], fill=W)


for name, draw in (("share", share_draw), ("ad", ad_draw), ("sound", sound_draw), ("music", music_draw), ("vibration", vibration_draw),
                   ("home", home_draw), ("close", close_draw), ("missions", missions_draw)):
    layer(128, draw).save(OUT + "icon_" + name + ".png")

n = 128
yy, xx = np.mgrid[0:n, 0:n] + 0.5
u, v = (xx - 64) / 64, (yy - 64) / 64


def rounded(margin, radius):
    return big_mask(n, lambda d, s: d.rounded_rectangle([margin * s, margin * s, (n - margin) * s - 1, (n - margin) * s - 1], radius * s, fill=255))


# Night: four facets folded to the middle.
facet = np.where(np.abs(u) > np.abs(v), np.where(u < 0, 0.93, 0.78), np.where(v < 0, 1.0, 0.68))
for crease in (u - v, u + v):
    facet += 0.05 * np.exp(-(crease * 40 + 1.2) ** 2) - 0.05 * np.exp(-(crease * 40 - 1.2) ** 2)
save_gray(facet + grain(n, 0.008), rounded(4, 5), "square_night.png")

# Newsprint: a flat cutting with a headline and lines of text.
news = np.full((n, n), 0.96)
news[22:36, 18:110] = 0.78
for row in range(48, 112, 11):
    news[row:row + 4, 18:(110 if row < 100 else 74)] = 0.84
save_gray(news + grain(n, 0.02), rounded(4, 2), "square_news.png")

# Pastel: a soft pillow.
bulge = np.clip(1 - (np.abs(u) ** 4 + np.abs(v) ** 4) * 0.55, 0, 1)
save_gray(0.86 + 0.14 * bulge - 0.06 * v + 0.10 * np.exp(-((u + 0.45) ** 2 + (v + 0.5) ** 2) * 18), rounded(4, 26), "square_pastel.png")

# Neon: a bright rim around a dark glowing middle.
edge = 60 - np.maximum(np.abs(xx - 64), np.abs(yy - 64))
save_gray(np.clip(0.42 + 0.65 * np.exp(-((edge - 6) / 4.0) ** 2) + 0.28 * np.exp(-np.abs(edge - 6) / 9.0), 0, 1), rounded(4, 12), "square_neon.png")

# Stamp: a perforated edge and a frame.
holes = rounded(5, 2) * (1 - big_mask(n, lambda d, s: [d.ellipse([(a - 5) * s, (b - 5) * s, (a + 5) * s, (b + 5) * s], fill=255)
    for i in range(6) for a, b in ((14 + i * 20, 4), (14 + i * 20, 124), (4, 14 + i * 20), (124, 14 + i * 20))] and None))
frame = np.maximum(np.abs(xx - 64), np.abs(yy - 64))
stamp = np.where(frame > 46, 1.0, 0.80) + np.where(np.abs(frame - 42) < 1.5, 0.12, 0) + 0.10 * (np.hypot(u, v) < 0.42)
save_gray(stamp + grain(n, 0.008), holes, "square_stamp.png")
