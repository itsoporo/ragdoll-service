"""The barber's pole on the title's shop front, from the game's own Street, poleTurn and mesh: tools/blender/_out/barber_pole/frames.png and title.png.

    python tools/blender/render_barber_pole.py
"""
import json, os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import numpy as np
import render_truck_board as tb
import luau_body
OUT = os.path.join(HERE, "_out", "barber_pole")
A = np.array
TIMES = [k * .35 for k in range(6)]
LUA = """
local St, d = load("shared/Street"), load("shared/MeshData").decode(load("shared/meshes/BarberPole"))
local turns = {}
for i, t in { %s } do turns[i] = CF.Angles(0, St.poleTurn(t, true), 0) end
emit({ P = d.positions, N = d.normals, C = d.colors, T = d.tris, tag = d.tags, parts = St.parts(1), at = St.POLE, turns = turns, cam = St.CAMERA, fov = St.FOV })
""" % ", ".join(map(str, TIMES))


def render():
    import meshkit as mk
    D = json.load(open(os.path.join(OUT, "pole.json")))
    lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
    hexed = lambda c: "#%02x%02x%02x" % tuple(round(v * 255) for v in c)
    P, N, C, T, at = (A(D[k]) for k in ("P", "N", "C", "T", "at"))
    T = T - 1
    glass = A([t == "sheen" for t in D["tag"]])
    street = []
    for p in D["parts"]:
        if p.get("pole"):
            continue
        o, R, size, glow = A(p["cf"][0]), A(p["cf"][1:]).T, A(p["size"]), .8 if p["material"] == "Neon" else 0
        if p["shape"] == "cyl":                                 # round along Y; tb.cyl is along its own z
            street.append(tb.cyl(size[0] / 2, size[1], o, hexed(p["color"]), R @ A([[1, 0, 0], [0, 0, -1], [0, 1, 0]]), glow=glow))
        elif p["shape"] == "ball":
            u, w = np.meshgrid(np.linspace(0, 2 * np.pi, 25), np.linspace(0, np.pi, 13))
            n = np.stack([np.sin(w) * np.cos(u), np.cos(w), np.sin(w) * np.sin(u)], -1).reshape(-1, 3)
            q = [(i * 25 + j, i * 25 + j + 1, i * 25 + j + 26, i * 25 + j + 25) for i in range(12) for j in range(24)]
            street.append((n * size / 2 @ R.T + o, A([t for a, b, c, d in q for t in ((a, b, c), (a, c, d))]), np.tile(np.r_[lin(A(p["color"])), 1 + glow], (len(n), 1)), n))
        else:
            street.append(tb.box(size, o, hexed(p["color"]), R, glow))
    eye, look = A(D["cam"][0]), -A(D["cam"][3])
    for i, cf in enumerate(D["turns"]):
        R = A(cf[1:]).T
        pole = []
        for on, turn in ((~glass, R), (glass, np.eye(3))):
            pole.append((P @ turn.T + at, T[on[T[:, 0]]], np.c_[lin(C), np.ones(len(C))], N @ turn.T))
        views = [("pole", eye, at + A([0, .2, 0]), 1, 11)] + ([("title", eye, eye + look, 1, D["fov"])] if i == 0 else [])
        mk.bl_render(street + pole, os.path.join(OUT, "f%d" % i), views, size=(960, 960), art=[])
        # the sheen is half see-through in the game: drawn again without it, main() mixes the two
        mk.bl_render(street + pole[:1], os.path.join(OUT, "g%d" % i), views, size=(960, 960), art=[])


def main():
    from PIL import Image, ImageDraw, ImageFont
    os.makedirs(OUT, exist_ok=True)
    json.dump(luau_body.dump(LUA, ["BarberPole"])[0], open(os.path.join(OUT, "pole.json"), "w"))
    r = subprocess.run([tb.BLENDER, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__)], capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])
    font = ImageFont.truetype("segoeuib.ttf", 24)
    shot = lambda n, v: Image.blend(*(Image.open(os.path.join(OUT, "%s%d_%s.png" % (k, n, v))).convert("RGB") for k in "fg"), .5)
    page = Image.new("RGB", (len(TIMES) * 330 + 10, 1000), "#FAF8F4"); d = ImageDraw.Draw(page)
    for i, t in enumerate(TIMES):
        page.paste(shot(i, "pole").crop((320, 0, 640, 950)), (10 + i * 330, 10)); d.text((16 + i * 330, 962), "%.2f s" % t, "#2A2140", font)
    page.save(os.path.join(OUT, "frames.png")); shot(0, "title").save(os.path.join(OUT, "title.png"))
    print(os.path.join(OUT, "frames.png")); print(os.path.join(OUT, "title.png"))


if __name__ == "__main__":
    try:
        import bpy
    except ImportError:
        main()
    else:
        render()
