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
