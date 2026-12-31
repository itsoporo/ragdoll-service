"""Pictures of the tool ladders.

    python tools/blender/render_tools.py design     design/png/20-27: palette, all sides, exploded, grip test. Drawn from the blockout in
                                                    tool_design.py, so they exist before any mesh does.
    python tools/blender/render_tools.py mesh       design/png/28-30: the shipped meshes, decoded from Shared.meshes.ToolData by the game's
                                                    own MeshData: all sides, icons as the tool panel photographs them, and in the glove.
    python tools/blender/render_tools.py motion     design/png/31-34: the tools ToolDefs.luau builds from Parts, exploded with their joints, then key
                                                    frames of every tool in use, posed by ToolDefs' own driver.
    python tools/blender/render_tools.py fallback   tools/blender/_out/tools_fallback.png: the parts-only stand-ins, icon view
    python tools/blender/render_tools.py design bench    the same design (or mesh) sheets for the bench tools and the Time Stone
                                                    (tool_design.BENCH), into design/art/bench_tools

Runs itself in Blender (BLENDER = path to blender.exe) for the shots, then lays them out with Pillow.
"""
import json, math, os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import numpy as np
import tool_design as td

ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(HERE, "_out", "tools")
PNG = os.path.join(ROOT, "design", "png")
BLENDER = os.environ.get("BLENDER", r"C:\Program Files\Blender Foundation\Blender 4.4\blender.exe")
SS = 2                                                      # shots are rendered this much bigger, then shrunk

VIEWS = {"left": (-1, 0, 0), "right": (1, 0, 0), "front": (0, 0, -1), "back": (0, 0, 1), "top": (0, 1, 1e-3), "bottom": (0, -1, 1e-3),
         "three": (-1, .55, -.75), "icon": (1, .8, .5), "stylist": (-.35, .75, 1)}      # icon = ToolIcon.photo's camera


def rot_axis(axis, deg):
    x, y, z = np.array(axis, float) / np.linalg.norm(axis)
    a = math.radians(deg)
    c, s, t = math.cos(a), math.sin(a), 1 - math.cos(a)
    return np.array([[t * x * x + c, t * x * y - s * z, t * x * z + s * y], [t * x * y + s * z, t * y * y + c, t * y * z - s * x], [t * x * z - s * y, t * y * z + s * x, t * z * z + c]])


def euler(r):
    """CFrame.Angles."""
    return rot_axis((1, 0, 0), math.degrees(r[0])) @ rot_axis((0, 1, 0), math.degrees(r[1])) @ rot_axis((0, 0, 1), math.degrees(r[2]))


def look_along(at, look, up):
    """CFrame.lookAlong as (R, position)."""
    z = -np.array(look, float) / np.linalg.norm(look)
    x = np.cross(up, z)
    x /= np.linalg.norm(x)
    return np.stack([x, np.cross(z, x), z], 1), np.array(at, float)


def moved(P, part, amount):
    """Where the points of a moving part go; the same rule as ToolModels.move."""
    v = part["range"][0] + (part["range"][1] - part["range"][0]) * amount
    at, axis = np.array(part["at"], float), np.array(part["axis"], float)
    return P + axis * v if part["kind"] == "slide" else (P - at) @ rot_axis(axis, v).T + at


def basis(eye):
    f = -np.array(eye, float) / np.linalg.norm(eye)
    r = np.cross(f, (0, 1, 0))
    r /= np.linalg.norm(r)
    return r, np.cross(r, f), f


# -------------------------------------------------------------------------------------------------- inside Blender
def in_blender(job):
    import bpy
    import propkit, render_props as rp
    from propkit import Geo
    data = json.load(open(job))
    hexc = lambda h: propkit.rgb(*(int(h[i:i + 2], 16) for i in (1, 3, 5)))

    def prim(p):
        g = Geo()
        w, h, d = p["size"]
        c, mat = hexc(td.PALETTE[p["col"]][0]), td.PALETTE[p["col"]][1]
        with g.at(*p["at"], r=p["r"]):
            if p["shape"] == "Block":
                g.box(w, h, d, col=c, mat=mat, b=0)
            elif p["shape"] == "Ball":
                g.ball(w, col=c, mat=mat, n=4)
            else:
                g.cyl(h / 2, w, col=c, mat=mat, seg=20, r=(0, 0, math.pi / 2), b=0)
        return dict(P=np.concatenate(g.P), N=np.concatenate(g.N), C=np.concatenate(g.C), M=np.concatenate(g.M), T=np.concatenate(g.T))

    def ink_scene():
        bpy.ops.wm.read_factory_settings(use_empty=True)
        sc = bpy.context.scene
        sc.render.engine = "BLENDER_WORKBENCH"
        sh = sc.display.shading
        sh.light, sh.color_type, sh.show_object_outline = "STUDIO", "VERTEX", False
        sc.display.render_aa = "16"
        sc.view_settings.view_transform, sc.view_settings.exposure = "Standard", .62
        return sc, {k: rp.material(k) for k in propkit.MATS}

    def cull(m):
        """Roblox does not draw the back of a triangle, so neither may the picture."""
        nt = m.node_tree
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        was = out.inputs["Surface"].links[0].from_socket
        mix, geo, clear = (nt.nodes.new(k) for k in ("ShaderNodeMixShader", "ShaderNodeNewGeometry", "ShaderNodeBsdfTransparent"))
        nt.links.new(geo.outputs["Backfacing"], mix.inputs[0])
        nt.links.new(was, mix.inputs[1])
        nt.links.new(clear.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], out.inputs["Surface"])

    for s in data["shots"]:
        sc, mats = ink_scene() if s["ink"] else rp.scene((.70, .72, .80), 2.5)
        if not s["ink"]:
            sc.cycles.samples, sc.cycles.transparent_max_bounces = s.get("samples", 32), 16
            for m in mats.values():
                cull(m)
        for o in s["objs"]:
            if "tool" in o:                                     # a blockout, one object per primitive so each gets its ink line
                t = td.TOOLS[o["tool"]]
                for p in [dict(piece=k, npz=v) for k, v in o["pieces"].items()] or t["prims"]:
                    m = dict(np.load(p["npz"])) if "npz" in p else prim(p)
                    k = td.part_of(t, p["piece"])
                    if k != "body":
                        m["P"] = moved(m["P"], t["parts"][k], o["state"].get(k, o.get("rest", 0)))
                    m["P"] = m["P"] + np.array(t["explode"][p["piece"]], float) * o.get("explode", 0)
                    m["P"] = m["P"] @ np.array(o["R"]).T + o["t"]
                    rp.add(sc, mats, m)
            elif "parts" in o:                                  # Roblox Parts from ToolDefs, already placed
                for p in o["parts"]:
                    g, (w, h, d) = Geo(), p["size"]
                    c, mat = np.array(p["color"]), p["mat"]
                    if p["shape"] == "Block":
                        g.box(w, h, d, col=c, mat=mat, b=0)
                    elif p["shape"] == "Ball":
                        g.ball(w, col=c, mat=mat, n=4)
                    else:
                        g.cyl(h / 2, w, col=c, mat=mat, seg=20, r=(0, 0, math.pi / 2), b=0)
                    R = np.array(p["R"])
                    rp.add(sc, mats, dict(P=np.concatenate(g.P) @ R.T + p["at"], N=np.concatenate(g.N) @ R.T, C=np.concatenate(g.C), M=np.concatenate(g.M), T=np.concatenate(g.T)))
            else:
                z = np.load(o["npz"])
                rp.add(sc, mats, {k: z[k] for k in "PNCMT"})
        sc.render.film_transparent = True
        sc.render.image_settings.color_mode = "RGBA"
        look = np.array(s["look"], float)
        rp.camera(sc, look + np.array(s["eye"], float) / np.linalg.norm(s["eye"]) * 12, look, ortho=s["scale"])
        rp.shot(sc, s["path"], s["px"] * SS, s["px"] * SS)


# -------------------------------------------------------------------------------------------------- shots
I3 = np.eye(3).tolist()


def corners(p):
    S, R = np.array(p["size"]) / 2, euler(p["r"])
    return np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]) * S @ R.T + p["at"]


def pieces(t):
    """{piece: file} of a bench tool's sculpted design (build_tools.py -- pieces); the ladders were drawn from their blockouts."""
    return {p: os.path.join(OUT, "piece_%s_%s.npz" % (t["id"], p)) for p in t["labels"]} if t["ladder"] == "bench" else {}


def cloud(t, piece, explode=0):
    file = pieces(t).get(piece)
    P = np.load(file)["P"] if file else np.concatenate([corners(p) for p in t["prims"] if p["piece"] == piece])
    return P + np.array(t["explode"][piece], float) * explode


def bounds(t, explode=0):
    P = np.concatenate([cloud(t, p, explode) for p in t["labels"]])
    lo = P.min(0)
    if t["id"] == "timestone" and not explode:                  # its post is 2.5 long; look at the stone
        lo[1] = -.6
    return lo, P.max(0)


def run(shots):
    os.makedirs(OUT, exist_ok=True)
    for i, s in enumerate(shots):
        s["path"] = os.path.join(OUT, "s%03d.png" % i)
    workers, procs = int(os.environ.get("TOOL_WORKERS", "2")), []
    for w in range(workers):
        job = os.path.join(OUT, "job%d.json" % w)
        json.dump({"shots": shots[w::workers]}, open(job, "w"), default=lambda a: a.tolist())
        procs.append(subprocess.Popen([BLENDER, "-b", "-t", "3", "--factory-startup", "--python-exit-code", "1", "-P", os.path.abspath(__file__), "--", job],
                                      stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace"))
    for p in procs:
        log = p.communicate()[0]
        if p.returncode:
            sys.exit(log[-3000:])


GLOVE = {}


def glove(pose, path):
    """The game's own hand in one of rig.json's poses, saved for Blender; returns the frame of the grip (R, position)."""
    if not GLOVE:
        import luau_body
        GLOVE["hand"] = luau_body.dump("""
local d = load("shared/MeshData").decode(load("shared/meshes/HandData"))
local ids, w = {}, {}
for i, s in d.skin do ids[i], w[i] = s.ids, s.weights end
emit({ P = d.positions, N = d.normals, C = d.colors, T = d.tris, ids = ids, w = w, bones = d.bones })""", {"HandData"})[0]
        GLOVE["poses"] = json.load(open(os.path.join(ROOT, "design", "rig.json"), encoding="utf-8"))["poses"]["hand"]
    h = GLOVE["hand"]
    W, head = [], {b["name"]: np.array(b["position"]) for b in h["bones"]}
    index = {b["name"]: i for i, b in enumerate(h["bones"])}
    for b in h["bones"]:
        R = euler([math.radians(v) for v in GLOVE["poses"][pose]["bones"].get(b["name"], {}).get("rot", [0, 0, 0])])
        if b.get("parent"):
            PR, Pt = W[index[b["parent"]]]
            W.append((PR @ R, PR @ (head[b["name"]] - head[b["parent"]]) + Pt))
        else:
            W.append((R, head[b["name"]]))
    P, N = np.array(h["P"]), np.array(h["N"])
    P2, N2 = np.zeros_like(P), np.zeros_like(N)
    for i, (ids, w) in enumerate(zip(h["ids"], h["w"])):
        for b, k in zip(ids, w):
            R, t = W[b - 1]
            P2[i] += k * (R @ (P[i] - head[h["bones"][b - 1]["name"]]) + t)
            N2[i] += k * (R @ N[i])
    np.savez(path, P=P2, N=N2, C=np.array(h["C"]), M=np.zeros(len(P), int), T=np.array(h["T"]) - 1)
    R, t = W[index["Palm"]]
    return R, R @ (np.array([0, -.25, -.42]) - head["Palm"]) + t


HOLD = [("As the stylist sees it", (-.45, .85, 1)), ("Thumb side", (-1, .25, -.35)), ("From the front", (.35, .3, -1))]


def in_glove(id, px, ink, scale=2.7, mesh=None):
    t = td.TOOLS[id]
    path = os.path.join(OUT, "hand_%s.npz" % t["pose"])
    os.makedirs(OUT, exist_ok=True)
    R, o = glove(t["pose"], path)
    G, g = look_along(*t["grip"])
    M, m = R @ G, R @ g + o
    lo, hi = bounds(t)
    P = np.concatenate([np.array([[x, y, z] for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]) @ M.T + m, [[-.35, -.3, -.9], [.35, .2, .3]]])
    mine = dict(npz=mesh(id, rest(id), M, m)) if mesh else dict(tool=id, pieces=pieces(t), state=rest(id), R=M, t=m)
    return [dict(objs=[mine, dict(npz=path)], eye=v, look=(P.min(0) + P.max(0)) / 2, scale=scale, px=px, ink=ink) for _, v in HOLD]


# -------------------------------------------------------------------------------------------------- layout
INK, GREY, PAPER, EDGE, LILAC = "#2A2140", "#6F6A7D", "#FAF8F2", "#E6DFD0", "#9A7BFF"


def font(px, bold=False):
    from PIL import ImageFont
    return ImageFont.truetype("segoeuib.ttf" if bold else "segoeui.ttf", px)


def page(w, h, title, lines):
    from PIL import Image, ImageDraw
    im = Image.new("RGB", (w, h), PAPER)
    d = ImageDraw.Draw(im)
    d.text((28, 18), title, INK, font(27, True))
    for i, l in enumerate(lines):
        d.text((28, 56 + i * 20), l, GREY, font(14))
    return im, d


def panel(d, x, y, w, h, fill="#FFFFFF"):
    d.rounded_rectangle((x, y, x + w, y + h), 12, fill, EDGE, 1)


def paste(im, s, x, y):
    from PIL import Image, ImageFilter
    a = Image.open(s["path"]).convert("RGBA")
    if s["ink"]:                                                # an ink line round the silhouette
        line = Image.new("RGBA", a.size, INK)
        line.putalpha(a.getchannel("A").filter(ImageFilter.MaxFilter(2 * SS + 1)))
        a = Image.alpha_composite(line, a)
    a = a.resize((s["px"], s["px"]), Image.LANCZOS)
    im.paste(a, (int(x), int(y)), a)


def shot(tool, view, scale, px, look, ink=True, **kw):
    return dict(objs=[dict(tool=tool, pieces=pieces(td.TOOLS[tool]), state=kw.pop("state", {}), R=I3, t=[0, 0, 0], **kw)], eye=VIEWS.get(view, view), look=[float(v) for v in look], scale=scale, px=px, ink=ink)


def save(im, name):
    path = os.path.join(PNG, name)
    im.convert("RGB").save(path, quality=90)
    print(path)


# -------------------------------------------------------------------------------------------------- design sheets
ACT = {"hairbrush": ("mid stroke", dict(bristles=1)), "fan": ("spinning", dict(rotor=.12)), "leafblower": ("button in", dict(button=1, impeller=.1)),
       "airblower": ("blast: kick, needle falls", dict(nozzle=1, needle=1, button=1)), "safetyscissors": ("shut", dict(bladeA=1, bladeB=1)), "kitchenscissors": ("shut", dict(bladeA=1, bladeB=1)),
       "barberscissors": ("shut", dict(bladeA=1, bladeB=1)), "proscissors": ("shut", dict(bladeA=1, bladeB=1)), "creamjar": None, "creamdollop": None, "maskspreader": None, "masktub": None, "tweezers": ("pinched", dict(prongA=1, prongB=1)),
       "skinvac": ("turret at the clay pad", dict(turret=1 / 3)), "vacwand": ("spinning", dict(rotor=.2,button=1)),
       "dish": None, "spray": ("trigger pulled", dict(trigger=1)), "foam": ("pumped", dict(pump=1, bubble=1)), "rinse": ("lever squeezed", dict(lever=1)),
       "stripbox": None, "nosestrip": None, "toothbrush": ("scrubbing", dict(bristles=1)), "lipstick": ("twisted down", dict(bullet=0)),
       "blush": ("swept", dict(head=1)), "shadow": ("swept", dict(head=0)), "trimmer": ("blade up", dict(blade=1)), "browpencil": None,
       "cup": ("nearly empty", dict(water=.1)), "timestone": ("turned", dict(gem=.125))}


def rest(id, **over):
    return {k: over.get(k, p.get("rest", 0)) for k, p in td.TOOLS[id]["parts"].items()}


COLS = [("Left side", "left"), ("Front, working end", "front"), ("Back, to the stylist", "back"), ("Top", "top"), ("Underside", "bottom"), ("Three-quarter", "three"), ("Icon view", "icon")]


def ladder_ids(k):
    ids = td.LADDERS[k][1]
    return ids + (["creamdollop", "masktub", "vacwand"] if k == "skin" else [])


def hold_sheet(holds, name, title, lines):
    ids = [i for i in holds if holds[i]]
    px, cols = holds[ids[0]][0]["px"], 2
    CW = 3 * px + 24
    im, d = page(40 + cols * (CW + 8), 100 + math.ceil(len(ids) / cols) * (px + 40), title, lines)
    for n, i in enumerate(ids):
        x, y = 20 + (n % cols) * (CW + 8), 84 + (n // cols) * (px + 40)
        panel(d, x, y, CW, px + 32)
        for c, s in enumerate(holds[i]):
            paste(im, s, x + 8 + c * px, y + 24)
            d.text((x + 14 + c * px, y + px + 10), HOLD[c][0], GREY, font(12))
        d.text((x + 14, y + 6), "%d · %s" % (td.TOOLS[i]["tier"], td.TOOLS[i]["name"]), INK, font(15, True))
    save(im, name)


def design():
    from PIL import Image, ImageDraw, ImageOps
    shots, sides, exploded, icons, holds = [], {}, {}, {}, {}
    CELL, EX = 232, 560
    for k in td.LADDERS:
        ids = ladder_ids(k)
        scale = 1.12 * max(float(np.max(np.subtract(*bounds(td.TOOLS[i])[::-1]))) for i in ids)
        for i in ids:
            t = td.TOOLS[i]
            lo, hi = bounds(t)
            if t["ladder"] == "bench":
                scale = max(1.12 * float(np.max(hi - lo)), .98 * float(np.linalg.norm(hi - lo)))
            row = [shot(i, v, scale, CELL, (lo + hi) / 2, state=rest(i)) for _, v in COLS]
            if ACT[i]:
                row.append(shot(i, "top" if k == "cut" or i == "tweezers" else "three", scale, CELL, (lo + hi) / 2, state=rest(i, **ACT[i][1])))
            sides[i] = (scale, row)
            shots += row
            lo, hi = bounds(t, 1)
            r, u, f = basis(VIEWS["three"])
            P = np.concatenate([cloud(t, p, 1) for p in t["labels"]])
            mid = f * 0 + r * (np.ptp(P @ r) / 2 + (P @ r).min()) + u * (np.ptp(P @ u) / 2 + (P @ u).min()) + f * (P @ f).mean()
            es = max(np.ptp(P @ r), np.ptp(P @ u)) * 1.06
            exploded[i] = (es, mid, shot(i, "three", es, EX, mid, state=rest(i), explode=1), shot(i, "three", scale, 170, np.add(*bounds(t)) / 2, state=rest(i)))
            shots += exploded[i][2:]
            lo, hi = bounds(t)
            holds[i] = in_glove(i, 300, True) if t["grip"] else []
            shots += holds[i]
            icons[i] = shot(i, t["icon"], float(np.linalg.norm(hi - lo)) * .86, 150, (lo + hi) / 2, state=rest(i))
            shots.append(icons[i])
    run(shots)

    # 20: palette, and the ladders side by side at icon size, in colour and in grey
    W = 1400
    top = 112 + math.ceil(len(td.PALETTE) / 6) * 66 + 12
    im, d = page(W, top + 238 * len(td.LADDERS) + 20, "20 · Bench tools: palette and icons" if td.LADDERS.keys() == td.BENCH.keys() else "20 · Tool ladders: palette and steps", [
        "Colour ids are the ones in tools/blender/tool_design.py. The grey bar is the value check.",
        "Make-up heads are white here and take the chosen shade in play; the dish takes the shop's." if td.LADDERS.keys() == td.BENCH.keys() else
        "Each step up is bigger, has more parts and a stronger colour: household thing, gadget, machine, showpiece."])
    for n, (id, (hx, mat, where)) in enumerate(td.PALETTE.items()):
        x, y = 28 + (n % 6) * 226, 112 + (n // 6) * 66
        d.rounded_rectangle((x, y, x + 46, y + 46), 9, hx, INK, 2)
        r_, g_, b_ = (int(hx[i:i + 2], 16) for i in (1, 3, 5))
        v = int(.2126 * r_ + .7152 * g_ + .0722 * b_)
        d.rectangle((x + 50, y, x + 60, y + 46), (v, v, v))
        d.text((x + 68, y - 3), id, INK, font(14, True))
        d.text((x + 68, y + 14), "%s %s" % (hx, mat), GREY, font(12))
        d.text((x + 68, y + 29), where, GREY, font(11))
    y = top
    for k, (title, ids) in td.LADDERS.items():
        d.text((28, y), title, INK, font(18, True))
        for n, i in enumerate(ids):
            x = 28 + n * 340
            panel(d, x, y + 34, 326, 176)
            d.rounded_rectangle((x + 10, y + 44, x + 166, y + 200), 26, "#D6CCEE", INK, 3)     # ToolIcon's tile
            paste(im, icons[i], x + 13, y + 47)
            g = Image.new("RGB", (150, 150), "#D6CCEE")
            paste(g, icons[i], 0, 0)
            im.paste(ImageOps.grayscale(g).convert("RGB").resize((64, 64), Image.LANCZOS), (x + 180, y + 134))
            im.paste(g.resize((40, 40), Image.LANCZOS), (x + 254, y + 158))
            d.text((x + 180, y + 48), "%d  %s" % (n + 1, td.TOOLS[i]["name"]), INK, font(14, True))
            d.text((x + 180, y + 70), "grey 64, phone 40 px", GREY, font(11))
        y += 238
    save(im, "20_tools_palette.png")

    hold_sheet(holds, "27_tools_grip_test.png", "27 · Grip test: the designs in the glove", ["The game's hand mesh in its own poses, tool pinned at the grip in tool_design.py. Checked before modelling, because the grip decides the handle."])
    num = 21
    for k, (title, _) in td.LADDERS.items():
        ids = ladder_ids(k)
        im, d = page(40 + 8 * (CELL + 8), 110 + len(ids) * (CELL + 44), "%d · %s: all sides" % (num, title), [
            "The curves the mesh is lathed and lofted from, drawn before it. Each tool fills its cell; length in studs. The cross is the grip (origin), the ring is the tip point." if k in td.BENCH else
            "Blockout at final size, before any mesh. One scale on the whole sheet: 1 stud = %d px. The cross is the grip (origin), the ring is the tip point." % (CELL / sides[ids[0]][0])])
        for n, i in enumerate(ids):
            t, y = td.TOOLS[i], 96 + n * (CELL + 44)
            d.text((28, y), "%s%s" % ("%d · " % t["tier"], t["name"]) if k not in td.BENCH else "%s · %.2f x %.2f x %.2f" % (t["name"], *np.subtract(*bounds(t)[::-1])), INK, font(16, True))
            for c, s in enumerate(sides[i][1]):
                x = 24 + c * (CELL + 8)
                panel(d, x, y + 26, CELL, CELL)
                paste(im, s, x, y + 26)
                r, u, _ = basis(s["eye"])
                at = lambda p: (x + CELL / 2 + (np.array(p) - s["look"]) @ r / s["scale"] * CELL, y + 26 + CELL / 2 - (np.array(p) - s["look"]) @ u / s["scale"] * CELL)
                if c < 6:
                    if t["grip"]:
                        gx, gy = at((0, 0, 0))
                        d.line((gx - 5, gy, gx + 5, gy), LILAC, 2), d.line((gx, gy - 5, gx, gy + 5), LILAC, 2)
                    gx, gy = at(t["tip"])
                    d.ellipse((gx - 4, gy - 4, gx + 4, gy + 4), None, "#EB3B43", 2)
                d.text((x + 10, y + CELL + 4), COLS[c][0] if c < 7 else "Moving: " + ACT[i][0], INK if c < 7 else "#C22F62", font(12, True))
        save(im, "%d_tools_%s_sides.png" % (num, k))
        num += 1

    for k, (title, _) in td.LADDERS.items():
        ids = ladder_ids(k)
        PW, PH = 960, EX + 60
        rows = math.ceil(len(ids) / 2)
        im, d = page(40 + 2 * PW + 12, 100 + rows * (PH + 12), "%d · %s: exploded" % (num, title), [
            "Same direction as the inset. Purple = a moving part: its axis (dash-dot), pivot (dot) and MeshPart name. Everything else is rigid, one piece called body."])
        for n, i in enumerate(ids):
            t = td.TOOLS[i]
            x0, y0 = 20 + (n % 2) * (PW + 12), 88 + (n // 2) * (PH + 12)
            es, mid, big, small = exploded[i]
            panel(d, x0, y0, PW, PH)
            ox, oy = x0 + (PW - EX) / 2, y0 + 44
            r, u, _ = basis(VIEWS["three"])
            at = lambda p: np.array((ox + EX / 2 + (np.array(p) - mid) @ r / es * EX, oy + EX / 2 - (np.array(p) - mid) @ u / es * EX))
            d.text((x0 + 16, y0 + 10), "%d · %s" % (t["tier"], t["name"]), INK, font(18, True))
            centre = {}
            for p in t["labels"]:
                c = cloud(t, p)
                centre[p] = (c.min(0) + c.max(0)) / 2
                a, b = at(centre[p]), at(centre[p] + np.array(t["explode"][p]))      # the way back to its seat
                L = np.linalg.norm(b - a)
                for q in np.arange(0, L, 8):
                    d.line((*(a + (b - a) * q / L), *(a + (b - a) * min(q + 4, L) / L)), "#B8B2C8", 1)
            paste(im, big, ox, oy)
            for name, m in t["parts"].items():
                ax, pv = np.array(m["axis"], float), np.array(m["at"]) + np.array(t["explode"][m["pieces"][0]])
                reach = min(.42, .17 * es)
                a, b = at(pv - ax * reach), at(pv + ax * reach)
                L = np.linalg.norm(b - a)
                for q in np.arange(0, L, 14):
                    d.line((*(a + (b - a) * q / L), *(a + (b - a) * min(q + 9, L) / L)), LILAC, 2)
                c = at(pv)
                d.ellipse((*(c - 4), *(c + 4)), LILAC, INK, 1)
            order = sorted(t["labels"], key=lambda p: at(centre[p] + np.array(t["explode"][p]))[0])
            half = (len(order) + 1) // 2
            for side, group in ((0, order[:half]), (1, order[half:])):
                group = sorted(group, key=lambda p: at(centre[p] + np.array(t["explode"][p]))[1])
                spots = [at(centre[p] + np.array(t["explode"][p]))[1] - 14 for p in group]
                for j in range(len(spots)):
                    spots[j] = max(spots[j], y0 + 48, spots[j - 1] + 52 if j else 0)
                for j in reversed(range(len(spots))):
                    spots[j] = min(spots[j], y0 + PH - (250 if side else 60) if j == len(spots) - 1 else spots[j + 1] - 50)
                for p, ly in zip(group, spots):
                    q = at(centre[p] + np.array(t["explode"][p]))
                    part = td.part_of(t, p)
                    m = t["parts"].get(part)
                    note = "body" if not m else "%s: %s about %s, %g to %g%s" % (part, m["kind"] + "s", "/".join("XYZ"[a] for a in range(3) if m["axis"][a]), *m["range"], "°" if m["kind"] == "turn" else "")
                    if m and m["kind"] == "slide":
                        note = note.replace("about", "along")
                    lx = x0 + 16 if side == 0 else x0 + PW - 16
                    anchor = "la" if side == 0 else "ra"
                    words, lines_ = t["labels"][p].split(), [""]
                    for w_ in words:
                        if len(lines_[-1]) + len(w_) > 26:
                            lines_.append("")
                        lines_[-1] = (lines_[-1] + " " + w_).strip()
                    d.multiline_text((lx, ly), "\n".join(lines_), INK, font(13, True), anchor, spacing=1, align="left" if side == 0 else "right")
                    d.text((lx, ly + 17 * len(lines_)), note, "#7A4FE0" if m else GREY, font(11), anchor)
                    tw = max(d.textlength(l, font(13, True)) for l in lines_) + 8
                    d.line((lx + tw if side == 0 else lx - tw, ly + 9, q[0], q[1]), "#B9A4FF", 1)
                    d.ellipse((q[0] - 2.5, q[1] - 2.5, q[0] + 2.5, q[1] + 2.5), INK)
            panel(d, x0 + PW - 186, y0 + PH - 190, 176, 180)
            paste(im, small, x0 + PW - 183, y0 + PH - 187)
        save(im, "%d_tools_%s_exploded.png" % (num, k))
        num += 1


# -------------------------------------------------------------------------------------------------- the shipped meshes
SHIPPED = {}
MATS = ["matte", "metal", "glow", "glass", "mirror"]             # propkit.MATS, which needs Blender to import


def shipped():
    """ToolData as the game reads it: catalogue plus the sets, unpacked by MeshData.luau."""
    if "tools" not in SHIPPED:
        import luau_body
        SHIPPED["tools"], SHIPPED["sets"] = luau_body.dump("""
local catalogue = load("shared/meshes/ToolData")
local tools, sets = catalogue.tools, {}
for id, range in catalogue.docks do
	tools["dock_" .. id] = { set = "ToolDataDock", parts = {body = {groups = {{"matte",range[1],range[2]}}}} }
end
for _, t in tools do
	if not sets[t.set] then
		local d = load("shared/MeshData").decode(load("shared/meshes/" .. t.set))
		sets[t.set] = { P = d.positions, N = d.normals, C = d.colors, T = d.tris }
	end
end
emit(tools)
emit(sets)""", {"ToolData", "ToolDataDock", "ToolDataSweep", "ToolDataCut", "ToolDataSkin", "ToolDataBench"})
        SHIPPED["docks"] = {k: SHIPPED["tools"].pop(k) for k in list(SHIPPED["tools"]) if k.startswith("dock_")}
        SHIPPED["sets"] = {k: {a: np.array(v) for a, v in s.items()} for k, s in SHIPPED["sets"].items()}
    return SHIPPED["tools"], SHIPPED["sets"]


def posed(id, state, R=np.eye(3), o=np.zeros(3)):
    """One tool with its moving parts at `state`, saved for Blender. Returns the path."""
    tools, sets = shipped()
    tool = (SHIPPED["docks"] if id.startswith("dock_") else tools)[id]
    s, out, n = sets[tool["set"]], {k: [] for k in "PNCMT"}, 0
    for name, part in tool["parts"].items():
        for mat, first, last in part["groups"]:
            T = s["T"][first - 1:last] - 1
            use, T = np.unique(T, return_inverse=True)
            P, N = s["P"][use], s["N"][use]
            if "kind" in part:
                P0 = moved(P, part, state.get(name, part["rest"]))
                N = moved(P + N, part, state.get(name, part["rest"])) - P0
                P = P0
            for k, v in zip("PNCMT", (P @ R.T + o, N @ R.T, s["C"][use], np.full(len(use), MATS.index(mat)), T.reshape(-1, 3) + n)):
                out[k].append(v)
            n += len(use)
    path = os.path.join(OUT, "mesh_%03d.npz" % len([f for f in os.listdir(OUT) if f.startswith("mesh_")]))
    np.savez(path, **{k: np.concatenate(v) for k, v in out.items()})
    return path


def meshes():
    from PIL import Image, ImageDraw
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        if f.startswith("mesh_"):
            os.remove(os.path.join(OUT, f))
    tools, _ = shipped()
    shots, sides, icons, holds, CELL = [], {}, {}, {}, 250
    for k in td.LADDERS:
        for i in ladder_ids(k):
            t = tools[i]
            m = dict(npz=posed(i, rest(i)))
            scale, look = 1.22 * max(t["size"]), t["center"]
            if i == "timestone":                                # not its post
                scale, look = 1.3, [0, .15, 0]
            view = lambda v, obj=m, sc=scale, px=CELL: dict(objs=[obj], eye=VIEWS[v] if isinstance(v, str) else v, look=look, scale=sc, px=px, ink=False)
            sides[i] = [view(v) for v in ("left", "front", "back", "top", "bottom", "three")]
            if ACT[i]:
                sides[i].append(view("top" if k == "cut" or i == "tweezers" else "three", dict(npz=posed(i, rest(i, **ACT[i][1])))))
            r, u, _ = basis(t["icon"])
            icons[i] = view(t["icon"], sc=scale if i == "timestone" else 1.1 * max(float(np.abs(v * t["size"]).sum()) for v in (r, u)), px=190)
            holds[i] = in_glove(i, 330, False, mesh=posed) if t.get("grip") else []
            shots += sides[i] + [icons[i]] + holds[i]
    run(shots)

    ids = [i for k in td.LADDERS for i in ladder_ids(k)]
    im, d = page(40 + 7 * (CELL + 8), 100 + len(ids) * (CELL + 44), "28 · The meshes, all sides", ["Decoded from Shared.meshes.ToolData by the game's own MeshData. Each tool fills its cell; sizes are in studs."])
    for n, i in enumerate(ids):
        t, y = tools[i], 88 + n * (CELL + 44)
        tris = sum(l - f + 1 for p in t["parts"].values() for _, f, l in p["groups"])
        d.text((28, y), "%s · tier %d · %s" % (t["ladder"], t["tier"], t["name"]), INK, font(16, True))
        d.text((420, y + 3), "%d triangles, %d MeshParts, %.2f x %.2f x %.2f" % (tris, sum(len(p["groups"]) for p in t["parts"].values()), *t["size"]), GREY, font(13))
        for c, s in enumerate(sides[i]):
            x = 20 + c * (CELL + 8)
            panel(d, x, y + 26, CELL, CELL, "#D6CCEE" if k in td.BENCH else "#FFFFFF")      # white tools vanish on white
            paste(im, s, x, y + 26)
            d.text((x + 10, y + CELL + 4), COLS[c][0] if c < 6 else "Moving: " + ACT[i][0], INK if c < 6 else "#C22F62", font(12, True))
    save(im, "28_tools_mesh_sides.png")

    im, d = page(1000, 100 + len(td.LADDERS) * 304, "29 · The meshes as icons", ["ToolIcon's tile. Small ones: 64 and 40 px, the size on a phone."])
    y = 90
    for k, (title, row) in td.LADDERS.items():
        d.text((28, y), title, INK, font(18, True))
        for n, i in enumerate(row):
            x = 28 + n * 240
            tile = Image.new("RGB", (190, 190), "#D6CCEE")
            paste(tile, icons[i], 0, 0)
            d.rounded_rectangle((x - 3, y + 31, x + 193, y + 227), 14, INK)
            im.paste(tile, (x, y + 34))
            for px, dx in ((64, 0), (40, 72)):
                im.paste(tile.resize((px, px), Image.LANCZOS), (x + dx, y + 232))
            d.text((x + 120, y + 236), "%d" % (n + 1), INK, font(14, True))
            d.multiline_text((x + 120, y + 254), tools[i]["name"].replace(" ", "\n", 1), INK, font(12))
        y += 304
    save(im, "29_tools_mesh_icons.png")
    hold_sheet(holds, "30_tools_mesh_in_glove.png", "30 · The meshes in the glove", ["The game's hand mesh in its own poses, tools pinned by ToolData's grip."])


def fallback():
    from PIL import Image, ImageDraw
    ids = [i for k in td.LADDERS for i in ladder_ids(k)]
    icons = {}
    for i in ids:
        lo, hi = bounds(td.TOOLS[i])
        icons[i] = shot(i, td.TOOLS[i]["icon"], float(np.linalg.norm(hi - lo)) * .86, 220, (lo + hi) / 2, ink=False, state=rest(i))
    run(list(icons.values()))
    im = Image.new("RGB", (7 * 230, 2 * 250), "#D6CCEE")
    for n, i in enumerate(ids):
        paste(im, icons[i], n % 7 * 230, n // 7 * 250)
        ImageDraw.Draw(im).text((n % 7 * 230 + 10, n // 7 * 250 + 224), i, INK, font(14))
    im.save(os.path.join(os.path.dirname(OUT), "tools_fallback.png"))


# -------------------------------------------------------------------------------------------------- exploded Parts and key frames, from ToolDefs.luau
# How long each tool is used, when to look, and how close (studs across; 0 = the whole tool), by hand: what tells the motion apart.
KEYS = {
    "trimmer": (1, (0, .06, .1, .14, .18), .5), "toothbrush": (1, (0, .06, .1, .14, .2), .6),
    "spray": (.25, (0, .03, .08, .3, .4), 0), "towel": (1, (0, .15, .3, .5, .7), 0), "foam": (.6, (0, .1, .16, .2, .3), 0), "rinse": (.4, (0, .04, .15, .45, .6), 0),
    "lipstick": (1, (0, .1, .2, .3, .5), 0), "blush": (1, (0, .1, .2, .32, .44), 0), "shadow": (1, (0, .1, .18, .26, .36), 0), "cup": (3, (0, .6, 1.2, 1.8, 2.8), 0),
    "safetyscissors": (.2, (0, .044, .08, .12, .25), 0), "scissors": (.2, (0, .037, .07, .1, .2), 0), "barberscissors": (.2, (0, .031, .058, .083, .167), 0), "proscissors": (.2, (0, .026, .049, .07, .141), 0),
    "hairbrush": (1, (0, .08, .16, .25, .33), 0), "fan": (1, (0, .2, .4, .8, 2), 0), "leafblower": (1, (0, .2, .4, .8, 2), 0), "airblower": (.8, (0, .012, .04, .1, .2), 0),
    "maskbrush": (1, (0, .14, .3, .43, .6), .7), "extractor": (.2, (0, .037, .07, .1, .2), 0), "suction": (.8, (0, .1, .3, .6, 1.1), 0), "skinvac": (.8, (0, .06, .14, .5, 1.1), 0),
}
SHEETS = [("32_tools_motion_parts.png", "32 · Key frames: the tools built from Parts", ["trimmer", "toothbrush", "spray", "foam", "rinse", "towel", "lipstick", "blush", "shadow", "cup"]),
          ("33_tools_motion_cut_skin.png", "33 · Key frames: cutting and skin ladders", ["safetyscissors", "scissors", "barberscissors", "proscissors", "maskbrush", "extractor", "suction", "skinvac"]),
          ("34_tools_motion_sweep.png", "34 · Key frames: sweeping ladder", ["hairbrush", "fan", "leafblower", "airblower"])]


def played():
    """[tool] = its Parts (none if it is modelled), joints and the amounts ToolDefs.advance + play give at each moment of KEYS."""
    import luau_body
    src = {n: open(os.path.join(ROOT, "src", "client", n + ".luau"), encoding="utf-8").read() for n in ("PoreStream", "ToolModels", "ToolDefs")}
    keys = ",".join("%s={%g,{%s}}" % (k, v[0], ",".join("%g" % t for t in v[1])) for k, v in KEYS.items())
    tools = luau_body.dump("local KEYS = {%s}\nlocal SRC = { PoreStream = [==[%s]==], ToolModels = [==[%s]==], ToolDefs = [==[%s]==] }\n" % (keys, *src.values()) + """
local function kids(t) t.WaitForChild = function(s, k) return s[k] end return t end
local shared = kids({ MeshData = load("shared/MeshData"), Towels = load("shared/Towels"), CustomerState = load("shared/CustomerState"), meshes = kids({ ToolData = load("shared/meshes/ToolData") }) })
local siblings = kids({ MeshBuilder = {}, Quality = {} })
local PART = {}
PART.__index = { SetAttribute = function(s, k, v) s.a[k] = v end, GetAttribute = function(s, k) return s.a[k] end, GetChildren = function(s) return s.kids end }
PART.__newindex = function(s, k, v) rawset(s, k, v) if k == "Parent" then table.insert(v.kids, s) end end
local G = setmetatable({
	game = { GetService = function() return kids({ Shared = shared }) end }, script = { Parent = siblings }, require = function(m) return m end,
	Instance = { new = function(class) return setmetatable({ ClassName = class, a = {}, kids = {} }, PART) end },
	Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, k) return k end }) end }),
	Vector3 = V3, CFrame = CF, Color3 = C3, task = { spawn = function() end }, warn = print,
}, { __index = _G })
for _, name in { "PoreStream", "ToolModels", "ToolDefs" } do
	local f = assert(loadstring(SRC[name], "=" .. name))
	setfenv(f, G)
	siblings[name] = f()
end
local D, out = siblings.ToolDefs, {}
D.DEFS.skinvac = D.DEFS.suction.bench
for id, def in D.DEFS do
	local e = { grip = def.grip, pose = def.pose, tip = def.tip, rest = def.rest, model = def.heldModel or def.model or "", parts = {}, joints = def.joints or {}, frames = {}, gap = def.gap }
	if def.build then
		local m = G.Instance.new("Model")
		def.build(m)
		for i, p in m.kids do
			e.parts[i] = { name = p.Name or "", shape = p.Shape, size = p.Size, cf = p.CFrame, color = p.Color, mat = p.Material, clear = p.Transparency or 0 }
		end
	end
	local key, s, t = KEYS[id], D.state({}), 0
	for _, at in if key then key[2] else {} do
		while t < at - 1e-6 do
			D.advance(def, s, t < key[1], 1 / 240)
			t += 1 / 240
		end
		local amounts = {}
		for name, joint in def.joints do amounts[name] = joint.rest end
		if at > 0 then def.play(function(name, amount) amounts[name] = amount end, s) end
		table.insert(e.frames, { t = at, using = at > 0 and at <= key[1], amounts = amounts })
	end
	out[id] = e
end
emit(out)""", {"ToolData"})[0]
    for t in tools.values():
        t["joints"] = t["joints"] or {}                        # (an empty table comes out as a list)
    return tools


ROBLOX = {"SmoothPlastic": "matte", "Metal": "metal", "Neon": "glow", "Glass": "glass"}


def placed(parts, joints, amounts, off=None):
    """The Parts of a tool for in_blender, moving ones at `amounts`; off = [stud offset per part] to pull them apart."""
    out = []
    for i, p in enumerate(parts):
        (o, *axes), j = p["cf"], joints.get(p["name"])
        R, at = np.array(axes, float).T, np.array(o, float)
        if j:
            P = moved(np.vstack([at, at + R.T]), dict(j, range=j["range"]), amounts.get(p["name"], j["rest"]))
            at, R = P[0], (P[1:] - P[0]).T
        size = p["size"] if p["shape"] == "Block" else [min(p["size"])] * 3 if p["shape"] == "Ball" else [p["size"][0], min(p["size"][1:]), min(p["size"][1:])]
        out.append(dict(shape=p["shape"], size=size, at=at + (0 if off is None else off[i]), R=R, color=p["color"], mat="glass" if p["clear"] > 0 else ROBLOX[p["mat"]]))
    return out


def spread(parts):
    """Pull the Parts of a tool apart, away from its middle; what sits in the same place goes up instead, in turn."""
    C = np.array([p["cf"][0] for p in parts], float)
    mid, off, up = (C.min(0) + C.max(0)) / 2, [], 0
    for c in C:
        d = (c - mid) * 1.3
        if np.linalg.norm(c - mid) < .13:
            up += 1
            d = np.array([0, .32 * (up // 2 + 1) * (1 if up % 2 else -1), 0])
        off.append(d)
    return off


def motion():
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        if f.startswith("mesh_"):
            os.remove(os.path.join(OUT, f))
    tools, catalogue = played(), shipped()[0]
    EX, CELL, shots, big, rows = 420, 236, [], {}, {}
    built = [i for i in SHEETS[0][2] if tools[i]["parts"]]
    for i in built:
        t = tools[i]
        off = spread(t["parts"])
        P = np.concatenate([(np.array([[x, y, z] for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)]) * p["size"]) @ np.array(p["cf"][1:]) + p["cf"][0] + o for p, o in zip(t["parts"], off)])
        r, u, f = basis(VIEWS["three"])
        mid = r * (P @ r).min() + r * np.ptp(P @ r) / 2 + u * (P @ u).min() + u * np.ptp(P @ u) / 2 + f * (P @ f).mean()
        scale = max(np.ptp(P @ r), np.ptp(P @ u)) * 1.08
        big[i] = (off, mid, scale, dict(objs=[dict(parts=placed(t["parts"], t["joints"], {}, off))], eye=VIEWS["three"], look=mid, scale=scale, px=EX, ink=True))
        shots.append(big[i][3])
    for _, _, ids in SHEETS:
        for i in ids:
            t, key, rows[i] = tools[i], KEYS[i], []
            if t["parts"]:
                P = np.array([p["cf"][0] for p in t["parts"]], float)
                lo, hi = P.min(0) - .25, P.max(0) + .25
                look, scale = (lo + hi) / 2, 1.1 * float(np.linalg.norm(hi - lo))
            else:
                look, scale = np.array(catalogue[t["model"]]["center"]), 1.2 * max(catalogue[t["model"]]["size"])
            if key[2]:
                look, scale = np.array(t["joints"].get("cutter", next(iter(t["joints"].values())))["at"], float), key[2]
            view = VIEWS["top"] if i in ("safetyscissors", "scissors", "barberscissors", "proscissors", "extractor") else VIEWS["three"]
            for f in t["frames"]:
                obj = dict(parts=placed(t["parts"], t["joints"], f["amounts"])) if t["parts"] else dict(npz=posed(t["model"], f["amounts"]))
                rows[i].append(dict(objs=[obj], eye=view, look=look, scale=scale, px=CELL, ink=False))
            shots += rows[i]
    run(shots)

    PW, PH = 640, EX + 60
    im, d = page(40 + 3 * (PW + 10), 96 + math.ceil(len(built) / 3) * (PH + 10), "31 · The tools built from Parts: exploded", [
        "Drawn from ToolDefs.luau. Purple = a moving part: its axis (dash-dot), pivot (dot) and name. Everything else is rigid."])
    for n, i in enumerate(built):
        t, (off, mid, scale, s) = tools[i], big[i]
        x, y = 20 + n % 3 * (PW + 10), 86 + n // 3 * (PH + 10)
        panel(d, x, y, PW, PH)
        ox, oy = x + PW - EX - 8, y + 44
        r, u, _ = basis(VIEWS["three"])
        at = lambda p: np.array((ox + EX / 2 + (np.array(p) - mid) @ r / scale * EX, oy + EX / 2 - (np.array(p) - mid) @ u / scale * EX))
        d.text((x + 16, y + 10), i, INK, font(18, True))
        for p, o in zip(t["parts"], off):
            a, b = at(p["cf"][0]), at(np.array(p["cf"][0]) + o)
            for q in np.arange(0, 1, .12):
                d.line((*(a + (b - a) * q), *(a + (b - a) * min(1, q + .06))), "#B8B2C8", 1)
        paste(im, s, ox, oy)
        ly = y + 52
        for name, j in t["joints"].items():
            o = next(o for p, o in zip(t["parts"], off) if p["name"] == name)
            ax, pv = np.array(j["axis"], float), np.array(j["at"], float) + o
            a, b = at(pv - ax * .3), at(pv + ax * .3)
            L = max(1, np.linalg.norm(b - a))
            for q in np.arange(0, L, 14):
                d.line((*(a + (b - a) * q / L), *(a + (b - a) * min(q + 9, L) / L)), LILAC, 2)
            c = at(pv)
            d.ellipse((*(c - 4), *(c + 4)), LILAC, INK, 1)
            word = "slides along" if j["kind"] == "slide" else "turns about"
            d.text((x + 16, ly), name, INK, font(14, True))
            d.multiline_text((x + 16, ly + 19), "%s %s\n%g to %g%s, rests at %g" % (word, "/".join("XYZ"[k] for k in range(3) if j["axis"][k]), *j["range"], "°" if j["kind"] == "turn" else "", j["rest"]), "#7A4FE0", font(12))
            d.line((x + 150, ly + 10, *c), "#B9A4FF", 1)
            ly += 70
        if not t["joints"]:
            d.text((x + 16, ly), "no moving parts", GREY, font(13))
    save(im, "31_tools_parts_exploded.png")

    for name, title, ids in SHEETS:
        W = 40 + 5 * (CELL + 8)
        im, d = page(W, 96 + len(ids) * (CELL + 58), title, ["Posed by ToolDefs' own driver. Grey: seconds since the button went down, and how far each joint is through its range.", "The first picture is the tool at rest."])
        for n, i in enumerate(ids):
            y = 100 + n * (CELL + 58)
            d.text((28, y), i, INK, font(16, True))
            for c, (s, f) in enumerate(zip(rows[i], tools[i]["frames"])):
                x = 20 + c * (CELL + 8)
                panel(d, x, y + 24, CELL, CELL, "#D6CCEE")              # white tools vanish on white
                paste(im, s, x, y + 24)
                said = "  ".join("%s %.2f" % (k, v) for k, v in sorted(f["amounts"].items()))
                d.text((x + 8, y + CELL + 26), ("%.2f s" % f["t"] if c else "at rest") + ("" if f["using"] or not c else ", let go"), INK, font(12, True))
                d.text((x + 8, y + CELL + 41), said[:44], GREY, font(10))
        save(im, name)


def bench():
    """Point the sheets at the bench tools: their own folder, groups and colours."""
    global PNG
    PNG = os.path.join(ROOT, "design", "art", "bench_tools")
    os.makedirs(PNG, exist_ok=True)
    if sys.argv[1] == "design":
        subprocess.run([BLENDER, "-b", "--factory-startup", "--python-exit-code", "1", "-P", os.path.join(HERE, "build_tools.py"), "--", "pieces"], check=True, stdout=subprocess.DEVNULL)
    used = {p["col"] for _, ids in td.BENCH.values() for i in ids for p in td.TOOLS[i]["prims"]}
    for k in set(td.PALETTE) - used:
        del td.PALETTE[k]
    td.LADDERS.clear()
    td.LADDERS.update(td.BENCH)


if __name__ == "__main__":
    if "--" in sys.argv:
        in_blender(sys.argv[-1])
    else:
        if sys.argv[2:] == ["bench"]:
            bench()
        {"design": design, "mesh": meshes, "motion": motion, "fallback": fallback}[sys.argv[1]]()
