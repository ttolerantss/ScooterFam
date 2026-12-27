"""Writes the wordmark as SVG: logo/scooter-fam-lined.svg and logo/scooter-fam-solid.svg.

The letters are those of make_art.py. Each is drawn very large, its edge is followed, and curves are fitted to that edge, so
the files hold plain filled shapes with real gaps, one per letter. Needs Pillow and numpy.
"""
import math

import numpy as np
from PIL import Image, ImageDraw

import make_art as art

K = 20  # pixels for one unit; a letter is 100 units high
PAD, ARM = 4, 24  # units around a letter, and the pixels looked at on both sides to find a corner
CLOSE = 0.08  # units a curve may be off

plain_arc = art.arc
art.arc = lambda cx, cy, r, a, b, n=48: plain_arc(cx, cy, r, a, b, n * 2)
art.S = K


def edges(mask):
    """The closed edges of a mask as lists of pixel corners, the inside always on the same hand."""
    m = np.pad(mask, 1).astype(int)
    to = {}
    down, across = m[1:, :] - m[:-1, :], m[:, 1:] - m[:, :-1]
    for y, x in zip(*np.nonzero(down)):
        a, b = (x - 1, y), (x, y)
        if down[y, x] < 0: a, b = b, a
        to.setdefault(a, []).append(b)
    for y, x in zip(*np.nonzero(across)):
        a, b = (x, y), (x, y - 1)
        if across[y, x] < 0: a, b = b, a
        to.setdefault(a, []).append(b)
    out = []
    while to:
        at = start = next(iter(to))
        line = []
        while True:
            line.append(at)
            ways = to[at]
            at = ways.pop()
            if not ways: del to[line[-1]]
            if at == start: break
        p = np.array(line, float)
        out.append((p + np.roll(p, -1, 0)) / 2)
    return [p for p in out if len(p) > 4 * ARM]


def corners(p):
    back, on = p - np.roll(p, ARM, 0), np.roll(p, -ARM, 0) - p
    turn = np.degrees(np.abs(np.arctan2(back[:, 0] * on[:, 1] - back[:, 1] * on[:, 0], (back * on).sum(1))))
    found = []
    for i in np.argsort(-turn):
        if turn[i] < 40: break
        if all(min(abs(i - j), len(p) - abs(i - j)) > ARM for j in found): found.append(int(i))
    return sorted(found)


def smooth(p, half=6):
    """Takes the pixel steps out of a line and leaves its ends where they are."""
    out, n = p.copy(), len(p)
    for i in range(1, n - 1):
        k = min(half, i, n - 1 - i)
        out[i] = p[i - k : i + k + 1].mean(0)
    return out


def leaving(p):
    """The direction in which a line starts, its bend taken into account."""
    w = min(ARM, (len(p) - 1) // 2) // 2 * 2
    return unit(4 * p[w // 2] - 3 * p[0] - p[w]) if w >= 2 else unit(p[-1] - p[0])


def unit(v): return v / (np.hypot(*v) or 1)


def fit(p, t1, t2):
    """Bezier curves along the points (Schneider, Graphics Gems, 1990)."""
    d = np.hypot(*(p[-1] - p[0]))
    n = np.array([-(p[-1] - p[0])[1], (p[-1] - p[0])[0]]) / (d or 1)
    if len(p) < 4 or np.abs((p - p[0]) @ n).max() < CLOSE: return [(p[-1],)]
    u = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))])
    u /= u[-1]
    for _ in range(12):
        b = [(1 - u) ** 3, 3 * u * (1 - u) ** 2, 3 * u * u * (1 - u), u ** 3]
        A = np.stack([np.outer(b[1], t1), np.outer(b[2], t2)], 2)
        rest = p - np.outer(b[0] + b[1], p[0]) - np.outer(b[2] + b[3], p[-1])
        (a1, a2), *_ = np.linalg.lstsq(A.reshape(-1, 2), rest.reshape(-1), rcond=None)
        if a1 < d * 0.01 or a2 < d * 0.01: a1 = a2 = d / 3
        c = [p[0], p[0] + t1 * a1, p[-1] + t2 * a2, p[-1]]
        q = sum(np.outer(k, v) for k, v in zip(b, c))
        off = np.hypot(*(q - p).T)
        if off.max() < CLOSE: return [(c[1], c[2], c[3])]
        d1 = 3 * sum(np.outer(k, v) for k, v in zip([(1 - u) ** 2, 2 * u * (1 - u), u * u], np.diff(c, axis=0)))
        d2 = 6 * (np.outer(1 - u, c[2] - 2 * c[1] + c[0]) + np.outer(u, c[3] - 2 * c[2] + c[1]))
        down = (d1 * d1).sum(1) + ((q - p) * d2).sum(1)
        u = np.clip(u - np.where(np.abs(down) > 1e-9, ((q - p) * d1).sum(1) / np.where(down == 0, 1, down), 0), 0, 1)
    i = int(np.clip(off.argmax(), 2, len(p) - 3))
    w = min(ARM, i, len(p) - 1 - i)
    mid = unit(p[i - w] - p[i + w])
    return fit(p[: i + 1], t1, mid) + fit(p[i:], -mid, t2)


def straights(p, cut):
    """The level and upright edges: from where, to where, the direction. They start and end in a corner, or a bit before a bend.
    Moves the corners they meet exactly onto them."""
    out, n = [], len(p)
    for axis in (0, 1):
        same = p[:, axis] == np.roll(p[:, axis], -1)
        for i in np.nonzero(same & ~np.roll(same, 1))[0]:
            j = i
            while same[j % n] and j - i < n: j += 1
            if j - i < 4 * K: continue
            level, ends = p[i, axis], []
            for at, step in ((i, 1), (j, -1)):
                near = [c for c in cut if min((c - at) % n, (at - c) % n) <= 6]
                if near: p[near[0], axis] = level
                ends.append((near[0] if near else (at + step * (K if j - i > 6 * K else 0)) % n, bool(near)))
            if not (ends[0][1] or ends[1][1]) and j - i < 6 * K: continue  # the top of a circle
            way = np.zeros(2)
            way[1 - axis] = np.sign(p[(i + 2) % n, 1 - axis] - p[i, 1 - axis])
            out.append((int(ends[0][0]), int(ends[1][0]), way))
    return out


def outline(im, x, y):
    out = []
    num = lambda v: f"{v:.2f}".rstrip("0").rstrip(".")
    at = lambda v: num(v[0] + x) + " " + num(v[1] + y)
    for p in edges(np.asarray(im) > 127):
        n, cut = len(p), corners(p)
        lines = straights(p, cut)
        to, way = {a: b for a, b, _ in lines}, {}
        for a, b, v in lines:
            for k in (a, b):
                if k not in cut: way[k] = v
        marks = sorted(set(cut) | set(way))
        if not marks:  # a circle: cut in four, and joined smoothly
            marks = [n * i // 4 for i in range(4)]
            way = {i: unit(p[(i + ARM) % n] - p[i - ARM]) for i in marks}
        p = p / K - PAD
        d = "M" + at(p[marks[0]])
        for i, a in enumerate(marks):
            b = marks[(i + 1) % len(marks)]
            if to.get(a) == b:
                d += "L" + at(p[b])
                continue
            piece = smooth(p[a : b + 1] if b > a else np.concatenate([p[a:], p[: b + 1]]))
            t1 = way[a] if a in way else leaving(piece)
            t2 = -way[b] if b in way else leaving(piece[::-1])
            for c in fit(piece, t1, t2): d += ("L" if len(c) == 1 else "C") + " ".join(at(v) for v in c)
        out.append(d + "Z")
    return "".join(out)


def logo(lined):
    paths, wide, letters = [], 0, art.letters()
    for text, y in (("scooter", 38), ("fam", 204)):
        x = 0
        for c in text:
            w, lines = letters[c]
            im = Image.new("L", ((w + 2 * PAD) * K, (100 + 60 + 2 * PAD) * K), 0)
            d, up = ImageDraw.Draw(im), 52  # room above for t and f
            lines = [[(px + PAD, py + PAD + up) for px, py in l] for l in lines]
            for l in lines: art.stroke(d, l, art.T, 255)
            if lined:
                for l in lines: art.stroke(d, l, art.G, 0)
            paths.append(f'  <path id="{text}-{len(paths) + 1}-{c}" d="{outline(im, x, y - up)}"/>')
            x += w + 9
            wide = max(wide, x - 9)
    top = -14  # the f of "fam" and the t reach above their line
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="-8 {top - 8} {wide + 16} {304 - top + 16}">\n'
            f'  <title>Scooter Fam</title>\n  <g fill="#000" fill-rule="evenodd">\n' + "\n".join("  " + p for p in paths) + "\n  </g>\n</svg>\n")


if __name__ == "__main__":
    folder = art.ROOT / "logo"
    folder.mkdir(exist_ok=True)
    for name, lined in (("lined", True), ("solid", False)):
        text = logo(lined)
        (folder / f"scooter-fam-{name}.svg").write_text(text, encoding="utf8", newline="\n")
        print(name, len(text), "bytes,", text.count("C"), "curves,", text.count("L"), "lines")
