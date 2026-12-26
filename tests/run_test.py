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
    def __init__(self, seed=1):
        self.s = L.luaL_newstate()
        L.luaL_openlibs(self.s)
        self.run((ROOT / "tests/fake_game.lua").read_text(encoding="utf-8"))
        self.run(f'math.randomseed({seed}) start("{(ROOT / "scripts").as_posix()}", "{VISE_LIB.as_posix()}")')

    def run(self, code):
        if L.luaL_loadstring(self.s, code.encode()) or L.lua_pcall(self.s, 0, 1, 0):
            raise RuntimeError(L.lua_tolstring(self.s, -1, None).decode(errors="replace"))
        out = L.lua_tolstring(self.s, -1, None)
        L.lua_settop(self.s, 0)
        return out.decode() if out is not None else None


def paint(lua, path):
    from PIL import Image
    atlas = Image.open(VISE_LIB / "ui_kit_atlas.png").convert("RGBA")
    page = Image.new("RGBA", (1920, 1080), (90, 120, 130, 255))
    for line in lua.run("return dump(G.panel)").splitlines():
        f = line.split()
        x, y, w, h, r, g, b, a = map(float, f[1:9])
        u1, v1, u2, v2 = map(float, f[11:15])
        box = (u1 * atlas.width, v1 * atlas.height, u2 * atlas.width, v2 * atlas.height)
        to = (max(1, round(x + w) - round(x)), max(1, round(y + h) - round(y)))
        alpha = atlas.resize(to, Image.BILINEAR, box=box).getchannel("A").point(lambda v: int(v * a))
        page.paste(Image.new("RGBA", to, (int(r), int(g), int(b), 255)), (round(x), round(y)), alpha)
    page.convert("RGB").crop((1380, 200, 1860, 1020)).save(path)


test = (ROOT / "tests/test_app.lua").read_text(encoding="utf-8")
total, bad = 0, 0
for scene in re.findall(r"^function S\.(\w+)", test, re.M):
    for seed in (range(1, 9) if scene in ("whole", "impound", "busy_bay") else (1, 2)):
        lua = Lua(seed)
        try:
            total += int(float(lua.run(f'SCENE="{scene}" {test}')))
        except RuntimeError as e:
            bad += 1
            print(f"{scene} (seed {seed}): {e}\n")
        L.lua_close(lua.s)
print(f"{total} checks passed, {bad} scenes failed")

own, shared = ROOT / "scripts/lib/cat_and_mouse.luau", ROOT.parent / "CatAndMouse/scripts/lib/cat_and_mouse.luau"
if shared.exists():
    same = hashlib.sha256(own.read_bytes()).digest() == hashlib.sha256(shared.read_bytes()).digest()
    print("the engine is the shared one" if same else "THE ENGINE DIFFERS from CatAndMouse")
    bad += not same
if len(sys.argv) > 1:
    out = Path(sys.argv[1])
    lua = Lua(3)
    for name, code in [("splash", "G.phone=true run(1.5) G.pressed=true run(1.0)"), ("off", "run(1)"), ("waiting", "tap('A') run(1) open_app()"),
                       ("job", "run(9)")]:
        lua.run(code)
        paint(lua, out / f"{name}.png")
sys.exit(bad > 0)
