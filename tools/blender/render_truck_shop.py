"""Pictures of the shop at the counter: design/art/truck/08_shop.png. The goods stand where client/TruckShop puts them and the keys are the
ones it makes (tools/analysis/truck_shop.py runs it); the truck, tools and chairs are the shipped meshes.

    python tools/blender/render_truck_shop.py [name ...]
shortcut: an offline drawing, good for places and sizes; light, materials and glass need Studio.
"""
import json, math, os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
os.environ.setdefault("MESH_SCRATCH", os.path.join(HERE, "_out", "supply_truck"))
os.environ.setdefault("BLENDER", r"C:\Program Files\Blender Foundation\Blender 5.1\blender.exe")
import numpy as np
import render_truck_board as board

ROOT = board.ROOT
OUT = os.path.join(HERE, "_out", "truck_shop")
STOP = np.array([3.4, -.35, -35.5])
SHOTS = [
    dict(name="laptop", w=1366, h=768, top=58, day=9, n=10, cash=360, chair="stool", again=False),
    dict(name="phone", w=844, h=390, top=58, side=47, bottom=21, touch=True, day=4, n=5, cash=130, chair="stool", again=True, wait="waiting for 1/3"),
    dict(name="sold", w=1366, h=768, top=58, day=20, n=18, cash=900, chair="wood", again=True, sold=True),
    dict(name="small", w=568, h=320, top=58, touch=True, day=16, n=16, cash=700, chair="salon", again=True),
    dict(name="tablet", w=1024, h=768, top=58, touch=True, day=2, n=2, cash=40, chair="stool", again=False),
    dict(name="late", w=1366, h=768, top=58, day=24, n=22, cash=3000, chair="barber", again=True),
]
CAPTIONS = dict(laptop="Laptop, 1366 x 768: first visit", phone="Phone, 844 x 390: one player is ready", sold="Laptop: just sold", small="Smallest phone, 568 x 320", tablet="Tablet, 1024 x 768: day 2", late="Laptop, day 24")


def blender():
    import meshkit as mk
    for name in sys.argv[sys.argv.index("--") + 1:]:
        job = json.load(open(os.path.join(OUT, name + ".json")))
        z = np.load(os.path.join(OUT, name + ".npz"))
        objs = [tuple(z["%s%d" % (k, i)] for k in "PTCN" if "%s%d" % (k, i) in z) for i in range(job["n"])]
        mk.bl_render(objs, os.path.join(OUT, name), [("x", board.EYE, board.LOOK, 1, job["fov"])], size=(job["w"], job["h"]), art=[tuple(a) for a in job["art"]])


def main():
    sys.path.insert(0, os.path.join(ROOT, "tools", "analysis"))
    from PIL import Image, ImageDraw, ImageFont
    import truck_shop as ts                                     # (first: tools/art/preview reads sys.argv)
    import luau_body, render_body as rb, render_supply_truck as rs, render_tools as rt
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(rt.OUT, exist_ok=True)
    shots = [s for s in SHOTS if s["name"] in sys.argv[1:]] or SHOTS
    lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
    chairs = {i: board.mesh("Chair_" + i) for i in ("wood", "salon", "barber", "throne")}
    sizes = {"Chair_" + i: dict(size=np.ptp(m[0], 0).tolist(), center=((m[0].min(0) + m[0].max(0)) / 2).tolist()) for i, m in chairs.items()}
    boxes = {**ts.boxes(), **sizes, "towel": dict(size=[.75, .3, .9], center=[0, 0, 0])}

    # what the game made: parts, the drawings on the boards, the keys
    pages, images, parts, info, stack, page = {}, {}, {}, {}, [], None
    for line in ts.run(shots, boxes).split("\n"):
        what, _, rest = line.partition("\t")
        f = rest.split("\t")
        if what == "shot":
            name = f[0]
            info[name], parts[name] = [float(x) for x in f[1:]], []
        elif what == "part":
            parts[name].append((f[0], np.array(f[1].split(","), float), np.array(f[2:5], float), f[5]))
        elif what == "image":
            images[int(f[0])] = Image.frombytes("RGBA", (int(float(f[1])), int(float(f[2]))), bytes.fromhex(f[3].strip()))
        elif what == "frame":
            page, stack = rest, []
        elif what == "obj":
            depth, _, body = rest.partition("\t")
            o = {**json.loads(body), "kids": []}
            if o["ClassName"] == "UIStroke" and o.get("Transparency") == 1:
                continue                                        # (only the picked thing has its frame; preview draws every stroke)
            del stack[int(depth):]
            if stack:
                stack[-1]["kids"].append(o)
            else:
                pages[page] = o
            stack.append(o)
    screen = ts.preview.Screen(images)

    def drawn(tree, w, h, back):
        k = next((c["Scale"] for c in tree["kids"] if c["ClassName"] == "UIScale"), 1)
        tree["Size"], tree["ClassName"] = [0, w / k, 0, h / k], "Frame"
        return screen.draw(Image.new("RGBA", (w * 2, h * 2), back), tree, (0, 0, w * 2, h * 2), 2).resize((w, h), Image.LANCZOS)

    truck = [(p + STOP, t, np.c_[lin(c[:, :3]), c[:, 3]], n) for p, t, c, n in rs.pose(luau_body.dump(rb.MESHES + rs.LUA)[-1], up=1, out=1)]
    import render_truck_ride as ride
    pose = 'local F, R = load("shared/Fringe"), load("shared/TruckRide")\nlocal eye = R.camera("short", 2, 1.7, 1366)\nlocal s = F.state(%s)\nlocal at, long = F.pieces(s, 1, eye - R.stop(load("shared/meshes/SupplyTruck")), nil, 0, 0)\nemit({at = at, long = long, handA = s.fingers, handP = F.FIST, size = F.SIZE})'
    seller = {sold: ride.fringe(luau_body.dump(pose % ("1.6, { sold = .8 }" if sold else "1.6"), ["SupplyTruck", "FringeData"])[0], STOP) for sold in (False, True)}
    names = [s["name"] for s in shots]
    for s in shots:
        name, objs, art = s["name"], board.street() + truck + seller["sold" in s], []
        w, h, side, top, fov = info[name]
        for i, (tag, cf, size, color) in enumerate(parts[name]):
            at, R = cf[:3], cf[3:].reshape(3, 3)
            if tag in boxes:
                k = size[0] / boxes[tag]["size"][0]
                if tag.startswith("Chair_"):
                    p, t, c = chairs[tag[6:]]
                    n = None
                elif tag == "towel":
                    objs.append(board.box(size, at, "#ffebcc", R=R))
                    continue
                else:
                    z = np.load(rt.posed(tag, {}))
                    p, t, n, c = z["P"], z["T"], z["N"], np.c_[lin(z["C"]), np.ones(len(z["P"]))]
                objs.append(((p - boxes[tag]["center"]) * k @ R.T + at, t, c) + (() if n is None else (n @ R.T,)))
            else:
                rgb = [int(round(x)) for x in json.loads(color)]
                objs.append(board.box(size, at, "#%02x%02x%02x" % tuple(rgb), R=R))
        for page, tree in pages.items():
            if page.startswith("pic_" + name + "_"):
                png = os.path.join(OUT, page + ".png")
                drawn(tree, 498, 450, (42, 33, 64, 255)).save(png)
                art.append((page, png))
        boards = [q for q in parts[name] if q[0] == "Board"]
        quads = []
        assert len(boards) == len(art), (name, len(boards), len(art))
        for (_, png), (_, cf, size, _) in zip(art, boards):
            at, R = cf[:3], cf[3:].reshape(3, 3)
            quads.append((png, [(at + R @ (np.array([x, y, 1.1]) * size / 2)).tolist() for x, y in ((-1, 1), (1, 1), (1, -1), (-1, -1))]))
        np.savez(os.path.join(OUT, name + ".npz"), **{"%s%d" % (k, i): a for i, o in enumerate(objs) for k, a in zip("PTCN", o)})
        json.dump(dict(n=len(objs), art=quads, fov=fov, w=int(w), h=int(h)), open(os.path.join(OUT, name + ".json"), "w"))
    r = subprocess.run([os.environ["BLENDER"], "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__), "--", *names], capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])

    font = ImageFont.truetype("segoeuib.ttf", 22)
    for s in shots:
        w, h, side, top, _ = (int(x) for x in info[s["name"]])
        im = Image.open(os.path.join(OUT, s["name"] + "_x.png")).convert("RGBA")
        tree = pages[s["name"]]
        a, b, c, d = tree["Size"]
        keys = Image.new("RGBA", im.size)
        keys.paste(drawn(tree, int(b), int(d), (0, 0, 0, 0)), (side, top))
        s["file"] = os.path.join(OUT, s["name"] + "_shop.png")
        Image.alpha_composite(im, keys).convert("RGB").save(s["file"])
        print(s["file"])
    if len(shots) == len(SHOTS):
        W, y, spots = 1366, 10, []
        for i in range(0, len(shots), 2):
            row = shots[i:i + 2]
            high = max(round(Image.open(q["file"]).height * min(1, W / Image.open(q["file"]).width)) for q in row)
            spots += [(q, 10 + k * (W + 10), y) for k, q in enumerate(row)]
            y += high + 46
        sheet = Image.new("RGB", (2 * W + 30, y), "#FAF8F4")
        for q, x, top in spots:
            pic = Image.open(q["file"])
            sheet.paste(pic, (x, top))
            ImageDraw.Draw(sheet).text((x + 4, top + pic.height + 4), CAPTIONS[q["name"]], "#2A2140", font)
        file = os.path.join(ROOT, "design", "art", "truck", "08_shop.png")
        sheet.save(file, optimize=True)
        print(file)


if __name__ == "__main__":
    blender() if "--" in sys.argv else main()
