"""Writes docs/places-and-cars.md from scooterfam_places.luau and scooterfam_cars.luau. Run it when one of them changes."""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
lib = ROOT / "scripts/lib"
places = re.findall(r'number = (\d+), kind = "(\w+)", name = "([^"]+)", area = "([^"]*)",(?: theme = "(\w+)",)?',
                    (lib / "scooterfam_places.luau").read_text(encoding="utf8"))
text = (lib / "scooterfam_cars.luau").read_text(encoding="utf8")
KINDS = {"impound": "Police impounds and lots", "gang": "Gang hideouts", "odd": "Odd spots", "easy": "Street pickups", "drop": "Drop-offs"}
THEMES = {"race": "Racing", "rich": "Money", "party": "Night out", "law": "Held by the law", "street": "Street", "beach": "Beach and boats",
          "farm": "Farm", "swamp": "Swamp", "camp": "Out of town", "rough": "Scrap and rough ground"}
out = ["# Places and cars", "", "Made by `tools/make_lists.py`. The number is the one the app shows; it never changes.", ""]
for kind, title in KINDS.items():
    rows = [p for p in places if p[1] == kind]
    out += [f"## {title} ({len(rows)})", "", "| No. | Place | Area | Special cars |" if kind != "drop" else "| No. | Place | Area |",
            "|---|---|---|---|" if kind != "drop" else "|---|---|---|"]
    for number, _, name, area, theme in rows:
        out.append(f"| {number} | {name} | {area} |" + (f" {THEMES.get(theme or {'impound': 'law', 'gang': 'street'}.get(kind), 'now and then')} |" if kind != "drop" else ""))
    out.append("")
cars = re.findall(r'\{ "(\w+)", "([^"]+)", "([a-z ]+)"(, 0x[0-9A-F]+)? \}', text)
out += [f"## Special cars ({len(cars)})", "", "They turn up mostly at places of their own kind. Those with a look wear one of the game's own.", "", "| Car | Found at | Own look |", "|---|---|---|"]
for _, name, themes, look in sorted(cars, key=lambda c: c[1]):
    out.append(f"| {name} | {', '.join(THEMES[t] for t in themes.split())} | {'yes' if look else 'no'} |")
plain = re.findall(r'\{ "\w+", "([^"]+)" \}', text)
out += ["", f"## Everyday cars ({len(plain)})", "", ", ".join(sorted(plain)) + ".", ""]
(ROOT / "docs").mkdir(exist_ok=True)
(ROOT / "docs/places-and-cars.md").write_text("\n".join(out), encoding="utf8", newline="\n")
print({k: sum(p[1] == k for p in places) for k in KINDS}, len(cars), "special,", len(plain), "everyday")
