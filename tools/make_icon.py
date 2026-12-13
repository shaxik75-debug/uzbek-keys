"""Draws the Uzbek Keys icon (green, four keys: ö ğ ş ç, small "by işax" at the bottom).

SEASON = "newyear" draws the temporary New Year icon (winter-night blue, snowflakes,
Santa hat on the ö key). Set SEASON = "" to go back to the normal green icon.

Usage:
  python tools/make_icon.py android <res-dir>   # Android launcher PNGs (legacy + adaptive foreground)
  python tools/make_icon.py ico <file.ico>      # Windows icon
  python tools/make_icon.py png <file.png> <size>
Needs Pillow (pip install pillow).
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

FONTS = [
    r"C:\Windows\Fonts\seguisb.ttf",
    r"C:\Windows\Fonts\segoeuib.ttf",
    r"C:\Windows\Fonts\arialbd.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/fonts/opentype/inter/Inter-SemiBold.otf",
    "/System/Library/Fonts/SFNS.ttf",
]
# Temporary New Year icon. Set to "" after the holidays to return to the normal green icon.
SEASON = "newyear"

TOP, BOTTOM = (51, 168, 84), (26, 107, 51)
INK, SHADOW, WHITE = (26, 92, 46), (20, 80, 40), (255, 255, 255)
FLAT_BG = (42, 145, 71)  # Android adaptive background (#2A9147)
if SEASON == "newyear":
    TOP, BOTTOM = (40, 104, 190), (10, 34, 92)
    INK, SHADOW = (196, 30, 48), (8, 26, 70)
    FLAT_BG = None  # gradient with snow

# Snowflakes (x, y as a share of the icon, radius in px of a 1024 icon), fixed so every build looks the same.
FLAKES = [
    (0.11, 0.10, 26), (0.30, 0.04, 16), (0.52, 0.06, 20), (0.88, 0.12, 30), (0.75, 0.03, 14),
    (0.05, 0.40, 18), (0.95, 0.42, 20), (0.04, 0.70, 24), (0.96, 0.74, 16), (0.12, 0.90, 16),
    (0.88, 0.91, 22), (0.24, 0.90, 12), (0.77, 0.89, 12), (0.62, 0.02, 10),
]
LETTERS = ["ö", "ğ", "ş", "ç"]
AUTHOR = "by işax"
BIG = 1024


def font(size):
    for path in FONTS:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    raise SystemExit("no suitable font found")


def gradient(size):
    img = Image.new("RGBA", (size, size))
    d = ImageDraw.Draw(img)
    for y in range(size):
        t = y / (size - 1)
        d.line([(0, y), (size, y)], fill=tuple(int(TOP[i] + (BOTTOM[i] - TOP[i]) * t) for i in range(3)))
    return img


def draw_flake(d, cx, cy, r, alpha):
    w = max(2, int(r * 0.16))
    col = (255, 255, 255, alpha)
    for k in range(6):
        a = math.pi / 3 * k + math.pi / 2
        ex, ey = cx + r * math.cos(a), cy - r * math.sin(a)
        d.line([(cx, cy), (ex, ey)], fill=col, width=w)
        for side in (-1, 1):  # small branches
            bx, by = cx + r * 0.6 * math.cos(a), cy - r * 0.6 * math.sin(a)
            b = a + side * math.pi / 4
            d.line([(bx, by), (bx + r * 0.35 * math.cos(b), by - r * 0.35 * math.sin(b))], fill=col, width=w)
    d.ellipse([cx - w, cy - w, cx + w, cy + w], fill=col)


def draw_snow(img, scale=1.0, offset=(0, 0)):
    """Snowflakes; `scale`/`offset` place the 1024 layout on another canvas."""
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for fx, fy, r in FLAKES:
        if r:
            draw_flake(d, offset[0] + fx * BIG * scale, offset[1] + fy * BIG * scale, r * scale, 205)
    img.alpha_composite(layer)


def draw_hat(img, x, y, key):
    """Santa hat sitting on the top-left corner of the key at (x, y) with side `key`."""
    s = key / 330 * 0.72
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cx = x + key * 0.36
    base_y = y + 10 * s
    left, right = cx - 150 * s, cx + 150 * s
    red, dark = (214, 32, 50), (150, 18, 34)
    # cone, bent to the right like a real Santa hat
    cone = [(left + 10 * s, base_y), (cx - 70 * s, base_y - 120 * s), (cx + 10 * s, base_y - 185 * s),
            (cx + 110 * s, base_y - 170 * s), (cx + 175 * s, base_y - 120 * s), (cx + 120 * s, base_y - 95 * s),
            (cx + 60 * s, base_y - 105 * s), (right - 10 * s, base_y)]
    d.polygon([(px, py + 8 * s) for px, py in cone], fill=dark)
    d.polygon(cone, fill=red)
    # fur band
    d.rounded_rectangle([left - 6 * s, base_y - 34 * s, right + 6 * s, base_y + 30 * s], 32 * s, fill=(200, 205, 215))
    d.rounded_rectangle([left - 6 * s, base_y - 40 * s, right + 6 * s, base_y + 22 * s], 32 * s, fill=WHITE)
    # pompom
    px, py, pr = cx + 178 * s, base_y - 112 * s, 36 * s
    d.ellipse([px - pr, py - pr + 6 * s, px + pr, py + pr + 6 * s], fill=(200, 205, 215))
    d.ellipse([px - pr, py - pr, px + pr, py + pr], fill=WHITE)
    img.alpha_composite(layer)


def draw_keys(img, x0, y0, block):
    """Draws the 2x2 keys inside a square of side `block` at (x0, y0)."""
    d = ImageDraw.Draw(img)
    key = block * 330 / 720
    gap = block * 60 / 720
    rad = block * 64 / 720
    drop = block * 14 / 720
    f = font(int(block * 230 / 720))
    for i, ch in enumerate(LETTERS):
        x = x0 + (i % 2) * (key + gap)
        y = y0 + (i // 2) * (key + gap)
        d.rounded_rectangle([x, y + drop, x + key, y + key + drop], rad, fill=SHADOW)
        d.rounded_rectangle([x, y, x + key, y + key], rad, fill=WHITE)
        d.text((x + key / 2, y + key / 2), ch, font=f, fill=INK, anchor="mm")
    if SEASON == "newyear":
        draw_hat(img, x0, y0, key)


def draw_author(img, cx, cy, size):
    """Small "by işax" signature, slightly transparent white."""
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).text((cx, cy), AUTHOR, font=font(int(size)), fill=(255, 255, 255, 220), anchor="mm")
    img.alpha_composite(layer)


def full_icon(rounded):
    img = gradient(BIG)
    if SEASON == "newyear":
        draw_snow(img)
    block = 680
    m = (BIG - block) / 2
    lift = 44
    if SEASON == "newyear":  # smaller and lower to make room for the hat
        block, lift = 610, -6
        m = (BIG - block) / 2
    draw_keys(img, m, m - lift, block)
    draw_author(img, BIG / 2, BIG - 86, 62)
    if rounded:
        mask = Image.new("L", (BIG, BIG), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, BIG - 1, BIG - 1], int(BIG * 0.22), fill=255)
        out = Image.new("RGBA", (BIG, BIG), (0, 0, 0, 0))
        out.paste(img, (0, 0), mask)
        img = out
    return img


def adaptive_foreground():
    """108dp canvas; keys kept inside the 66dp safe zone."""
    img = Image.new("RGBA", (BIG, BIG), (0, 0, 0, 0))
    block = BIG * 0.44
    lift = 30
    if SEASON == "newyear":
        block, lift = BIG * 0.40, -4
    m = (BIG - block) / 2
    draw_keys(img, m, m - lift, block)
    draw_author(img, BIG / 2, BIG / 2 + 250, 44)
    return img


def adaptive_background():
    """108dp background layer: flat brand colour, or the seasonal gradient with snow."""
    if FLAT_BG:
        return Image.new("RGBA", (BIG, BIG), FLAT_BG + (255,))
    img = gradient(BIG)
    # the launcher shows roughly the middle 72dp of 108dp, so pull the flakes inwards
    draw_snow(img, scale=0.72, offset=(BIG * 0.14, BIG * 0.14))
    return img


def android(res_dir):
    legacy = full_icon(rounded=True)
    fg = adaptive_foreground()
    bg = adaptive_background()
    for name, scale in [("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)]:
        folder = os.path.join(res_dir, "mipmap-" + name)
        os.makedirs(folder, exist_ok=True)
        legacy.resize((int(48 * scale), int(48 * scale)), Image.LANCZOS).save(os.path.join(folder, "ic_launcher.png"))
        fg.resize((int(108 * scale), int(108 * scale)), Image.LANCZOS).save(
            os.path.join(folder, "ic_launcher_foreground.png"))
        bg.resize((int(108 * scale), int(108 * scale)), Image.LANCZOS).save(
            os.path.join(folder, "ic_launcher_background.png"))
    print("android icons written to", res_dir)


def ico(path):
    full_icon(rounded=True).resize((256, 256), Image.LANCZOS).save(
        path, sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print("icon written to", path)


def main():
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    kind, target = sys.argv[1], sys.argv[2]
    if kind == "android":
        android(target)
    elif kind == "ico":
        ico(target)
    elif kind == "png":
        size = int(sys.argv[3]) if len(sys.argv) > 3 else BIG
        full_icon(rounded=False).convert("RGB").resize((size, size), Image.LANCZOS).save(target)
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main()
