"""Writes the pills under the banner of README.md to assets/pills. The version comes from scooterfam.luau.

They are files of our own because GitHub does not always get them from a badge site in time. Needs Pillow, to measure the text.
"""
import re
from pathlib import Path

from PIL import ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT = ImageFont.truetype("verdana.ttf", 110)
version = re.search(r'log\("([\d.]+) ready', (ROOT / "scripts/scooterfam.luau").read_text(encoding="utf8"))[1]
PILLS = {"version": ("version", version, "22e8cd", "#0b0b0f"), "game": ("GTA VI", "1.0.2.1", "7a45c4", "#fff"), "vise": ("VISE", "0.9.8", "2a7fff", "#fff"),
         "mode": ("mode", "story only", "5fae6e", "#fff"), "status": ("status", "early build", "efb73e", "#0b0b0f"), "license": ("license", "MIT", "ff8ab5", "#0b0b0f")}

folder = ROOT / "assets/pills"
folder.mkdir(parents=True, exist_ok=True)
for name, (left, right, color, ink) in PILLS.items():
    a, b = (round(FONT.getlength(t) / 10) for t in (left, right))
    w1, w2 = a + 10, b + 10
    (folder / f"{name}.svg").write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w1 + w2}" height="20" role="img" aria-label="{left}: {right}">'
        f'<rect width="{w1}" height="20" fill="#0b0b0f"/><rect x="{w1}" width="{w2}" height="20" fill="#{color}"/>'
        f'<g font-family="Verdana,Geneva,DejaVu Sans,sans-serif" font-size="11"><text x="5" y="14" fill="#fff" textLength="{a}">{left}</text>'
        f'<text x="{w1 + 5}" y="14" fill="{ink}" textLength="{b}">{right}</text></g></svg>\n', encoding="utf8", newline="\n")
print("pills for", version)
