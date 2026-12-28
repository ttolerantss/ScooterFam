"""Plays the app against a pretend game, with the LuaJIT library that comes with OBS Studio, and paints its pages.

    python tests/run_test.py [folder for the pictures]

It needs VISE's scripts folder (VISE_LIB, or the one of VODKA) for the font the pages are measured with.
"""
import ctypes
import hashlib
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VISE_LIB = Path(os.environ.get("VISE_LIB") or Path(os.environ["LOCALAPPDATA"]) / "VODKA/scripts/lib")
L = ctypes.CDLL(os.environ.get("LUA51") or "C:/Program Files/obs-studio/bin/64bit/lua51.dll")
P, S, I = ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int
L.luaL_newstate.restype = P
for name, args, res in [("luaL_openlibs", [P], None), ("luaL_loadstring", [P, S], I), ("lua_pcall", [P, I, I, I], I),
                        ("lua_tolstring", [P, I, P], S), ("lua_settop", [P, I], None), ("lua_close", [P], None)]:
    f = getattr(L, name)
    f.argtypes, f.restype = args, res


class Lua:
    def __init__(self, seed=1, before=""):
        self.s = L.luaL_newstate()
        L.luaL_openlibs(self.s)
        self.run((ROOT / "tests/fake_game.lua").read_text(encoding="utf-8"))
        self.run(before)
        self.run(f'math.randomseed({seed}) start("{(ROOT / "scripts").as_posix()}", "{VISE_LIB.as_posix()}")')

    def run(self, code):
        if L.luaL_loadstring(self.s, code.encode()) or L.lua_pcall(self.s, 0, 1, 0):
            raise RuntimeError(L.lua_tolstring(self.s, -1, None).decode(errors="replace"))
        out = L.lua_tolstring(self.s, -1, None)
        L.lua_settop(self.s, 0)
        return out.decode() if out is not None else None


def paint(lua, path, what="glass"):
    from PIL import Image
    atlas = Image.open(VISE_LIB / "ui_kit_atlas.png").convert("RGBA")
    art = Image.open(ROOT / "scripts/scooterfam/art.png").convert("RGBA")
    W, H = (660, 1156) if what == "glass" else (1920, 1080)
    page = Image.new("RGBA", (W, H), (90, 120, 130, 255))
    for line in lua.run(f"return dump(G.{what})").splitlines():
        f = line.split()
        x, y, w, h, r, g, b, a = map(float, f[1:9])
        if w < 2 and h < 2 and x < 2:  # shares of the screen
            x, y, w, h = x * W, y * H, w * W, h * H
        u1, v1, u2, v2 = map(float, f[11:15])
        pic = art if f[9] == "LOGO" else atlas
        box = (u1 * pic.width, v1 * pic.height, u2 * pic.width, v2 * pic.height)
        to = (max(1, round(x + w) - round(x)), max(1, round(y + h) - round(y)))
        alpha = pic.resize(to, Image.BILINEAR, box=box).getchannel("A").point(lambda v: int(v * a))
        page.paste(Image.new("RGBA", to, (int(r), int(g), int(b), 255)), (round(x), round(y)), alpha)
    page.convert("RGB").save(path)


test = (ROOT / "tests/test_app.lua").read_text(encoding="utf-8")
total, bad = 0, 0
for scene in re.findall(r"^function S\.(\w+)", test, re.M):
    for seed in (range(1, 9) if scene in ("whole", "impound", "busy_bay") else (1, 2)):
        lua = Lua(seed, "G.stored = { jobs = 7, earned = 100, try_glass = 1, try_paint = 1, try_worker = 1, try_look = 1 }" if scene == "after_crash" else "")
        try:
            total += int(float(lua.run(f'SCENE="{scene}" {test}')))
        except RuntimeError as e:
            bad += 1
            print(f"{scene} (seed {seed}): {e}\n")
        L.lua_close(lua.s)
print(f"{total} checks passed, {bad} scenes failed")

for name in ("cat_and_mouse", "phone_tile"):
    own, shared = ROOT / f"scripts/lib/{name}.luau", ROOT.parent / f"CatAndMouse/scripts/lib/{name}.luau"
    if shared.exists():
        same = hashlib.sha256(own.read_bytes()).digest() == hashlib.sha256(shared.read_bytes()).digest()
        print(f"{name} is the shared one" if same else f"{name} DIFFERS from CatAndMouse")
        bad += not same
if len(sys.argv) > 1:
    out = Path(sys.argv[1])
    lua = Lua(3)
    shots = [
        ("splash", "open_app() close_app() G.phone=true run(1.5) G.pressed=true run(0.6)", "glass"), ("off", "run(1.5)", "glass"),
        ("waiting", "tap('A') run(1) open_app()", "glass"), ("job", "run(9)", "glass"),
        ("trick", "close_app() local i, c = find('scooter') G.ride = i c.speed = 7 run(1) c.air = true run(1.2) c.air = false run(0.6)", "panel"),
        ("car", "G.ride = nil local b = G.blips[1] G.at = { b[1] + 100, b[2], b[3] } run(4) ID, CAR = find('car') G.at = { b[1] + 20, b[2], b[3] } run(0.3) "
                "G.ride = ID run(0.5) open_app()", "panel"),
        ("cops", "G.car_phone, G.stars = true, 1 run(2)", "glass"),
        ("damaged", "G.stars = 0 CAR.health = 500 run(1)", "glass"),
        ("paid", "CAR.health = 1000 local b = G.blips[1] CAR.x, CAR.y, CAR.z, CAR.speed = b[1], b[2], b[3], 0 run(1) G.stars = 0 run(1)", "glass"),
        ("rated", "choose(2) run(1)", "glass"),
    ]
    for name, code, what in shots:
        lua.run(code)
        paint(lua, out / f"{name}.png", what)
sys.exit(bad > 0)
