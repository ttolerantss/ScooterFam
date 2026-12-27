"""Draws scripts/scooterfam/art.png: the wordmark, the roads of the first screen, the icons and the star.

All of it is drawn here from lines and circles; the mark is the one of our own tile (tile.png, from tile.svg).
Nothing is taken from the game. White on clear, so that the app can color it. Needs Pillow and numpy.
The places of the pictures are written to lib/scooterfam_art.luau.
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
S = 4  # drawn four times as large, then made smaller


def arc(cx, cy, r, a, b, n=48):
    """Points on a circle from angle a to b in degrees, 0 is right and 90 is down."""
    return [(cx + r * math.cos(math.radians(a + (b - a) * i / n)), cy + r * math.sin(math.radians(a + (b - a) * i / n))) for i in range(n + 1)]


def stroke(d, pts, w, fill):
    """A line of even width with flat ends."""
    for i in range(len(pts) - 1):
        (x1, y1), (x2, y2) = pts[i], pts[i + 1]
        n = math.hypot(x2 - x1, y2 - y1) or 1
        ux, uy = (x2 - x1) / n, (y2 - y1) / n
        a, b = (0.6 if i else 0), (0.6 if i < len(pts) - 2 else 0)
        x1, y1, x2, y2 = x1 - ux * a, y1 - uy * a, x2 + ux * b, y2 + uy * b
        px, py = -uy * w / 2, ux * w / 2
        d.polygon([(x * S, y * S) for x, y in ((x1 + px, y1 + py), (x2 + px, y2 + py), (x2 - px, y2 - py), (x1 - px, y1 - py))], fill=fill)


# Letters 100 high as middle lines, with their width. T: the whole stroke, G: the gap that runs inside it.
T, G = 27, 10
h, R = T / 2, 50 - T / 2
q = (100 - T) / 4


def letters():
    top, low = h, 100 - h
    s = [(74, top)] + arc(h + q, top + q, q, 270, 90) + arc(74 - h - q + 2, low - q, q, -90, 90) + [(4, low)]
    return {
        "s": (76, [s]),
        "c": (84, [[(80, top)] + arc(50, 50, R, 270, 90) + [(80, low)]]),
        "o": (100, [arc(50, 50, R, 0, 361, 96)]),
        "t": (66, [[(h, -38), (h, 50)] + arc(h + 37, 50 + low - 87, 37, 180, 90) + [(62, low)], [(h, top), (62, top)]]),
        "e": (100, [[(h + 4, 50), (100 - h, 50)] + arc(50, 50, R, 0, -270, 80) + [(86, low)]]),
        "r": (62, [[(h, 100)] + arc(h + R, 50, R, 180, 270) + [(60, top)]]),
        "f": (66, [[(h, 100), (h, 0)] + arc(h + 30, -8, 30, 180, 270) + [(62, -38)], [(h, top), (62, top)]]),
        "a": (100, [arc(50, 50, R, 0, 360, 96), [(100 - h, 0), (100 - h, 100)]]),
        "m": (158, [[(h, 0), (h, 100)], [(h, 50)] + arc(h + 33, h + 33, 33, 180, 360) + [(h + 66, 100)], [(h + 66, 50)] + arc(h + 99, h + 33, 33, 180, 360) + [(h + 132, 100)]]),
    }


def word(im, text, x, y, k, gap=True):
    global S
    keep, S = S, S * k
    d, L = ImageDraw.Draw(im), letters()
    for c in text:
        w, lines = L[c]
        at = [[(px + x / k, py + y / k) for px, py in l] for l in lines]
        for l in at: stroke(d, l, T, 255)
        if gap:
            for l in at: stroke(d, l, G, 0)
        x += (w + 9) * k
    S = keep
    return x


def icon(name):
    im = Image.new("L", (128 * S, 128 * S), 0)
    d = ImageDraw.Draw(im)
    def disc(x, y, r, f=255): d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=f)
    def box(x1, y1, x2, y2, r, f=255): d.rounded_rectangle([x1 * S, y1 * S, x2 * S, y2 * S], r * S, fill=f)
    def poly(p, f=255): d.polygon([(x * S, y * S) for x, y in p], fill=f)
    if name == "car":  # from the front
        poly([(34, 26), (94, 26), (108, 62), (20, 62)]); disc(34, 32, 6); disc(94, 32, 6); box(28, 26, 100, 40, 6)
        poly([(40, 38), (88, 38), (95, 60), (33, 60)], 0)
        box(10, 58, 118, 94, 12); box(16, 86, 36, 108, 5); box(92, 86, 112, 108, 5)
        disc(30, 75, 7, 0); disc(98, 75, 7, 0); box(48, 72, 80, 79, 3, 0)
    elif name == "pin":
        disc(64, 50, 38); poly([(30, 67), (98, 67), (64, 118)]); disc(64, 50, 15, 0)
    elif name == "flag":
        box(26, 12, 38, 116, 5); poly([(38, 18), (108, 18), (90, 43), (108, 68), (38, 68)])
    elif name == "siren":
        box(18, 92, 110, 112, 6); d.pieslice([30 * S, 38 * S, 98 * S, 146 * S], 180, 360, fill=255); d.rectangle([0, 112 * S, 128 * S, 128 * S], fill=0)
        for a in (-150, -90, -30):
            c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
            stroke(d, [(64 + 42 * c * 1.05, 76 + 46 * s), (64 + 60 * c, 76 + 66 * s)], 9, 255)
    elif name == "back":
        stroke(d, [(80, 24), (40, 64), (80, 104)], 15, 255); disc(80, 24, 7.5); disc(80, 104, 7.5); disc(40, 64, 7.5)
    elif name == "star":
        poly([(64 + (62 if i % 2 == 0 else 27) * math.cos(math.radians(36 * i - 90)), 69 + (62 if i % 2 == 0 else 27) * math.sin(math.radians(36 * i - 90))) for i in range(10)])
    elif name == "scooter":  # from the side
        disc(26, 98, 17); disc(26, 98, 7, 0); disc(102, 98, 17); disc(102, 98, 7, 0)
        stroke(d, [(44, 90), (78, 90)], 11, 255); stroke(d, [(78, 90), (86, 72), (76, 22)], 11, 255); stroke(d, [(85, 70), (100, 92)], 10, 255)
        stroke(d, [(54, 18), (82, 18)], 11, 255); disc(54, 18, 5.5); disc(82, 18, 5.5)
    elif name == "mark":
        t = Image.open(ROOT / "scripts/scooterfam/tile.png").convert("RGBA").resize((1024, 1024), Image.LANCZOS)
        a = np.asarray(t).astype(float)
        y, x = np.mgrid[0:1024, 0:1024]
        m = np.clip(a[..., 1] / 232, 0, 1) * (a[..., 3] / 255) * (np.hypot(x - 512, y - 512) < 472)
        t = Image.fromarray((m * 255).astype("uint8")); t = t.crop(t.getbbox())
        k = 124 * S / max(t.size); t = t.resize((round(t.width * k), round(t.height * k)), Image.LANCZOS)
        im.paste(t, ((128 * S - t.width) // 2, (128 * S - t.height) // 2))
    return im.resize((128, 128), Image.LANCZOS)


def roads(w, tall):
    """Two roads that come up from below and sweep off to the right, fainter at the foot."""
    im = Image.new("L", (w * S, tall * S), 0)
    d = ImageDraw.Draw(im)
    for r, x in ((0.76, 0.24), (0.44, 0.56)):
        rad = r * w
        stroke(d, [(x * w, tall)] + arc(x * w + rad, 0.10 * w + (x - 0.24) * w + rad, rad, 180, 270), 0.16 * w, 255)
    a = np.asarray(im.resize((w, tall), Image.LANCZOS)).astype(float)
    a *= np.linspace(1, 0.15, tall)[:, None]
    return Image.fromarray(a.astype("uint8"))


def main():
    W, H = 1024, 1024
    sheet, places = Image.new("L", (W, H), 0), {}

    def put(name, im, x, y):
        sheet.paste(im, (x, y))
        places[name] = (x, y, im.width, im.height)

    big = Image.new("L", (700 * S, 332 * S), 0)
    word(big, "scooter", 4, 52, 1.0)
    word(big, "fam", 4, 218, 1.0)
    big = big.resize((700, 332), Image.LANCZOS)
    put("wordmark", big.crop(big.getbbox()), 4, 4)
    big = Image.new("L", (700 * S, 332 * S), 0)
    word(big, "scooter", 4, 52, 1.0, False)
    word(big, "fam", 4, 218, 1.0, False)
    big = big.resize((420, 199), Image.LANCZOS)
    put("wordsolid", big.crop(big.getbbox()), 4, 620)
    put("roads", roads(330, 578), 690, 4)
    for i, name in enumerate(("car", "pin", "flag", "siren", "back", "star", "scooter", "mark")):
        put(name, icon(name), 4 + i % 5 * 134, 340 + i // 5 * 134)

    art = Image.new("RGBA", (W, H), (255, 255, 255, 0))
    art.putalpha(sheet)
    art.save(ROOT / "scripts/scooterfam/art.png", optimize=True)
    lines = ["-- Scooter Fam: where each picture is on scooterfam/art.png, and its size. This file belongs in scripts/lib.",
             "-- Made by tools/make_art.py. Do not edit by hand.", "", "return {"]
    for name, (x, y, w, h2) in places.items():
        e = 0.5
        lines.append(f"\t{name} = {{ {(x + e) / W:.6f}, {(y + e) / H:.6f}, {(x + w - e) / W:.6f}, {(y + h2 - e) / H:.6f}, w = {w}, h = {h2} }},")
    (ROOT / "scripts/lib/scooterfam_art.luau").write_text("\n".join(lines + ["}", ""]), encoding="utf8", newline="\n")
    print(places)


if __name__ == "__main__":
    main()
