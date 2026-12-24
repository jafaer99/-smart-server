#!/usr/bin/env python3
"""Rebuild every export from basra-smoke-logo.svg (the file you edit).

python build.py       -> this folder (first version)
python build.py v2    -> v2/ (simplified redesign)

pip install fonttools uharfbuzz skia-pathops playwright
"""
import os
import re
import sys
from pathlib import Path

import pathops
import uharfbuzz as hb
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from playwright.sync_api import sync_playwright

HERE = Path(__file__).resolve().parent
FONT = HERE / "fonts" / "Cairo-ExtraBold.ttf"
HERE = HERE / (sys.argv[1] if len(sys.argv) > 1 else ".")
tt = TTFont(FONT)
glyphs = tt.getGlyphSet()
hbfont = hb.Font(hb.Face(FONT.read_bytes()))


def outline(text, x, y, size):
    """Shape Arabic text and return one merged path, centred on x."""
    buf = hb.Buffer()
    buf.add_str(text)
    buf.guess_segment_properties()
    if text.isnumeric():
        buf.direction = "ltr"  # numbers read left to right inside Arabic
    hb.shape(hbfont, buf)
    k = size / tt["head"].unitsPerEm
    pos = x - sum(p.x_advance for p in buf.glyph_positions) * k / 2
    merged = pathops.Path()
    for info, p in zip(buf.glyph_infos, buf.glyph_positions):
        pen = TransformPen(merged.getPen(glyphSet=glyphs),
                           (k, 0, 0, -k, pos + p.x_offset * k, y - p.y_offset * k))
        glyphs[hbfont.glyph_to_string(info.codepoint)].draw(pen)
        pos += p.x_advance * k
    merged.simplify(fix_winding=True)
    out = SVGPathPen(None, ntos=lambda v: f"{v:.2f}".rstrip("0").rstrip("."))
    merged.draw(out)
    return out.getCommands()


def to_path(m):
    attrs, text = dict(re.findall(r'([\w-]+)="([^"]*)"', m[1])), m[2]
    d = outline(text, *(float(attrs.pop(a)) for a in ("x", "y", "font-size")))
    attrs["class"] = " ".join(c for c in attrs["class"].split() if c != "t")
    return "<path " + " ".join(f'{k}="{v}"' for k, v in attrs.items()) + f' d="{d}"/>'


svg = (HERE / "basra-smoke-logo.svg").read_text("utf-8")
out = re.sub(r"<text ([^>]*)>([^<]*)</text>", to_path, svg)
out = re.sub(r"/\* TEXT \*/.*?(?=</style>)", "", out, flags=re.S)
assert "<text" not in out and "font" not in out
(HERE / "basra-smoke-logo-outlined.svg").write_text(out, "utf-8")

page_file = HERE / "preview.html"
if page_file.exists():
    html = page_file.read_text("utf-8")
    html = re.sub(r"(<!--LOGO-->).*?(<!--/LOGO-->)", lambda m: m[1] + out + m[2], html, flags=re.S)
    page_file.write_text(html, "utf-8")

with sync_playwright() as p:
    browser = p.chromium.launch(executable_path=os.environ.get("CHROMIUM"))
    # round badge: no teal square, cropped to the ring, transparent corners
    badge = re.sub(r'<g id="background">.*?</g>', "", out, count=1, flags=re.S)
    badge = badge.replace('viewBox="0 0 1080 1080"', 'viewBox="36 36 1008 1008"', 1)
    for px in (1080, 3000):
        page = browser.new_page(viewport={"width": px, "height": px})
        page.set_content(f"<style>body{{margin:0}}svg{{display:block;width:{px}px;height:{px}px}}</style>{out}")
        page.screenshot(path=HERE / f"basra-smoke-logo-{px}.png")
        page.set_content(f"<style>body{{margin:0}}svg{{display:block;width:{px}px;height:{px}px}}</style>{badge}")
        page.screenshot(path=HERE / f"basra-smoke-logo-badge-{px}.png", omit_background=True)
    browser.close()
