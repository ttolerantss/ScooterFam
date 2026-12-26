"""Draws the tile of the app. Own art: a stand-up scooter in front of a parked car, on teal."""
from pathlib import Path
from PIL import Image, ImageDraw

S = 1024
im = Image.new("RGBA", (S, S), (34, 232, 205, 255))
d = ImageDraw.Draw(im)
road = (108, 240, 222, 255)
d.polygon([(330, S), (460, 420), (564, 420), (694, S)], fill=road)
for a, b in ((560, 640), (720, 830), (910, S)):
    d.rectangle((500, a, 524, b), fill=(34, 232, 205, 255))
black = (12, 12, 18, 255)
# the car, from behind, with its lid up
d.polygon([(300, 330), (360, 190), (664, 190), (724, 330)], fill=black)
d.rounded_rectangle((240, 320, 784, 560), 60, fill=black)
d.rounded_rectangle((280, 540, 380, 630), 24, fill=black)
d.rounded_rectangle((644, 540, 744, 630), 24, fill=black)
d.polygon([(372, 310), (408, 222), (616, 222), (652, 310)], fill=(34, 232, 205, 255))
d.rounded_rectangle((280, 390, 370, 440), 18, fill=(249, 249, 249, 255))
d.rounded_rectangle((654, 390, 744, 440), 18, fill=(249, 249, 249, 255))
# the scooter
white, w = (249, 249, 249, 255), 44
for width, color in ((w + 36, black), (w, white)):
    d.line([(690, 480), (610, 850)], fill=color, width=width)
    d.line([(620, 850), (330, 850)], fill=color, width=width)
    d.line([(600, 480), (770, 480)], fill=color, width=width)
for x in (330, 640):
    d.ellipse((x - 78, 800, x + 78, 956), fill=black)
    d.ellipse((x - 40, 838, x + 40, 918), fill=white)
out = Path(__file__).resolve().parents[1] / "scripts/scooterbros/tile.png"
im.resize((256, 256), Image.LANCZOS).save(out)
print(out.stat().st_size, "bytes")
