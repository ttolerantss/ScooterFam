"""Makes the picture of the app's pages for README.md (assets/ui_app.webp) from the pages the test paints.

    python tests/run_test.py <folder>
    python tools/make_screens.py <folder>
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
W, H, GAP = 396, 694, 28
names = ["off", "job", "damaged", "rated"]
sheet = Image.new("RGBA", (len(names) * (W + GAP) + GAP, H + 2 * GAP), (0, 0, 0, 0))
mask = Image.new("L", (W * 2, H * 2), 0)
ImageDraw.Draw(mask).rounded_rectangle((0, 0, W * 2 - 1, H * 2 - 1), 72, 255)
mask = mask.resize((W, H), Image.LANCZOS)
for i, name in enumerate(names):
    sheet.paste(Image.open(Path(sys.argv[1]) / f"{name}.png").convert("RGB").resize((W, H), Image.LANCZOS), (GAP + i * (W + GAP), GAP), mask)
sheet.save(ROOT / "assets/ui_app.webp", quality=88)
print("assets/ui_app.webp", sheet.size)
