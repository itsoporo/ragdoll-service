"""Before and after every repair, from shared/Repairs and shared/Street themselves: design/png/31_repairs.jpg.

    python tools/blender/render_repairs.py [id ...] [--tier2]     (default: all of them; ids also: room title. Run tools/street/art.py first)

The room is the shell of shop_tiers.py, the furniture build_props.py, the filth the pictures of tools/street/art.py. What the server
builds from plain parts (notes, planks, cardboard, tubes' light) is not in the picture. --tier2 draws what is left in the Corner Shop.
"""
import json, os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.environ.get("MESH_SCRATCH", os.path.join(HERE, "_out"))
BLENDER = os.environ.get("BLENDER", r"C:\Program Files\Blender Foundation\Blender 5.1\blender.exe")
W, H = 640, 360

EYE = (0, 6.9, -4.2)                                            # Config.EYE of the first chair, a step back
# id: [(what the picture shows, repairs done in "after" ("all" = everything), eye, look at, vertical fov)]; eye None = the title camera
VIEWS = {
    "room": [("The whole room, as you start", "all", (12, 9.5, -17.5), (-3, 4, 6), 66), ("From the chair", "all", EYE, (0, 5.0, 1), 66), ("The way in", "all", (3, 7.6, 4), (-1.5, 4.6, -20), 66)],
    "title": [("The street, as you start", "all", None, None, 46)],
    "sweep": [("", "sweep", (-1, 8, -7), (7.2, 1.8, -18), 58)],
    "bulb": [("", "bulb", (20, 7.4, -6), (20, 7.4, 10), 62)],
    "potholes": [("", "potholes", (1, 7, -39), (4.5, 1.5, -24), 30)],
    "holes": [("", "holes", (-20, 7, -6), (-21, 7.6, 10), 62)],
    "drain": [("", "drain", (-5.5, 7.5, -9.5), (0.4, 0.4, -14.5), 58), ("Street", "drain", (2, 7, -39), (-7.5, 1.5, -24), 30)],
    "mirror": [("", "mirror", (0.6, 7.1, -3), (0, 6.9, 10), 46)],
    "paint": [("", "paint", (-15, 7, -8), (-28, 6.2, 9), 66), ("Street", "paint", (-1, 8, -44), (-7, 8.4, -21), 34)],
    "leak": [("", "leak", (-3.5, 6, -4.5), (4.4, 9.4, 9), 66)],
    "floor": [("", "floor", (24, 11, -16), (13, 0, 2), 60)],
    "windows": [("", "windows", (21, 7, -7), (34, 7, -3.5), 66), ("Street", "windows", (4, 7, -40), (9, 6, -21), 30)],
    "mold": [("", "mold", (1, 6.6, -3), (-6.5, 9.2, 10), 56), ("Street", "mold", (-3, 8, -44), (-11, 8.4, -21), 34)],
}

LUA = """
local R, St = load("shared/Repairs"), load("shared/Street")
local function pics(list)
	local out = {}
	for i, a in list do
		out[i] = { art = a.art, w = a.size.X, h = a.size.Y, cf = if a.leaf then St.leaves(0)[a.leaf] * a.cf else a.cf }
	end
	return out
end
emit({ list = R.LIST, props = R.PROPS, street = St.parts(TIER), leaves = St.leaves(0), leaf = St.LEAF, door = St.look(TIER).door, cam = St.CAMERA })
for _, ids in SETS do
	local owned = {}
	for _, r in R.LIST do owned[r.id] = if ids == "all" or string.find(ids, r.id) then true else nil end
	local fixed = R.fixed(TIER, owned)
	emit({ room = pics(R.art(TIER, fixed)), street = pics(St.art(TIER, fixed)), fixed = fixed })
end
"""


def pictures(names, tier):
    import math, random
    import numpy as np, bpy
    from mathutils import Vector
    import meshkit as mk, build_shop as bs, build_props as bp, render_props as rp, luau_body
    from shop_geo import hx
    sets = ["none", "all", *(v[1] for n in names for v in VIEWS[n] if v[1] != "all")]
    D = luau_body.dump("local TIER, SETS = %d, { %s }\n" % (tier, ", ".join('"%s"' % s for s in sets)) + LUA)
    S, state = D[0], dict(zip(sets, D[1:]))
    A = np.array
    K, tiers = bs.kit(), [f(random.Random(40 + i)) for i, f in enumerate(bs.TIERS)]
    T = tiers[tier - 1]; cast = bs.room_rays(T, K)
    shell = {}
    for name, *_ in T.place:
        if name not in shell:
            p = T.P.get(name) or K[name]
            V, N, C, F = bs.finish(p, next(a for a in T.place if a[0] == name), cast)
            shell[name] = dict(P=V, N=N, C=C / 255, T=F, M=np.full(len(V), rp.MATS.index({"Metal": "metal", "Neon": "glow"}.get(p.mat, "mirror" if p.reflect else "matte"))), color=hx(p.color or "#FFFFFF"))
    props = {n: dict(p, mesh=p["build"]()) for n, p in bp.PIECES.items() if tier in p["tiers"] and not p["decor"]}

    def quads(sc, pics):
        for i, a in enumerate(pics):
            p, x, y, z = (A(v) for v in a["cf"]); x, y = x * a["w"] / 2, y * a["h"] / 2
            me = bpy.data.meshes.new("a"); me.from_pydata(rp.BL(A([p + x + y, p - x + y, p - x - y, p + x - y])).tolist(), [], [(3, 2, 1, 0)])
            me.uv_layers.new().data.foreach_set("uv", [0, 0, 1, 0, 1, 1, 0, 1])
            m = bpy.data.materials.new("a"); m.use_nodes = True
            n, l = m.node_tree.nodes, m.node_tree.links; b = n["Principled BSDF"]; b.inputs["Roughness"].default_value = 0.8
            t = n.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.join(OUT, "art_%s.png" % a["art"]), check_existing=True); t.image.alpha_mode = "CHANNEL_PACKED"
            l.new(t.outputs[0], b.inputs["Base Color"]); l.new(t.outputs[1], b.inputs["Alpha"]); m.surface_render_method = "BLENDED"
            me.materials.append(m); ob = bpy.data.objects.new("a", me); ob.visible_shadow = False; sc.collection.objects.link(ob)

    def lamp(sc, pos, e, r):
        l = bpy.data.lights.new("l", "POINT"); l.energy, l.shadow_soft_size, l.color = e, r, (1, .95, .8)
        o = bpy.data.objects.new("l", l); o.location = rp.BL(A([pos], float))[0]; sc.collection.objects.link(o)

    def room(st):
        sc, mats = rp.scene((1, .95, .84), sun=0)
        sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 32
        sc.world.node_tree.nodes["Background"].inputs[1].default_value = .45
        for m in mats.values(): m.use_backface_culling = True
        fixed = st["fixed"]
        for name, x, y, z, yaw, tint, on in T.place:
            if "fix" in on and on["fix"] not in fixed or on.get("unless") in fixed:
                continue
            m = shell[name]; t = A(hx((on.get("paint") if "paint" in fixed else None) or tint or m["color"])) / 255
            rp.add(sc, mats, dict(m, C=m["C"] * t), bs.rotY(yaw), (x, y, z))
        for n, p in props.items():
            if S["props"].get(n) not in fixed or n not in S["props"]:
                for a in p["at"]:
                    R, o, s = rp.place(a); rp.add(sc, mats, p["mesh"], R, o, s)
        if tier == 1 and "bulb" in fixed:                       # the third tube works again
            R, o, s = rp.place([20, 10.9, 9.7]); rp.add(sc, mats, props["TubeLight_dump"]["mesh"], R, o, s)
        quads(sc, st["room"])
        for c in (0, -20, 20):
            dim = .45 if "bulb" not in fixed and c == 20 else 1
            lamp(sc, (c, 11, -1.6), 900 * dim, .5); lamp(sc, (c, 13, -12), 1000 * dim, 1.2); lamp(sc, (c, 12.5, 6), 420 * dim, 1)
        return sc

    import render_body as rb
    def street(st, path, view):
        objs = []
        for q in S["street"] + [{"shape": "box", "cf": cf, "size": S["leaf"], "color": S["door"], "material": "Wood"} for cf in S["leaves"]]:
            o = prim(q); objs.append((*o[:2], np.concatenate([o[2], np.full((len(o[2]), 1), 1.8 if q["material"] == "Neon" else 1)], 1)))
        art = []
        for a in st["street"]:
            p, x, y, z = (A(v) for v in a["cf"]); x, y = x * a["w"] / 2, y * a["h"] / 2
            art.append((os.path.join(OUT, "art_%s.png" % a["art"]), [p + x + y, p - x + y, p - x - y, p + x - y]))
        eye, look = view[2:4]
        if eye is None:
            eye = A(S["cam"][0]); look = eye - A(S["cam"][3])
        mk.bl_render(objs, path[:-6], [("x", eye, look, 1, view[4])], size=(W * 3 // 2, H * 3 // 2), art=art)

    prim, _ = rb.studio(luau_body.dump(rb.MESHES))
    for n in names:
        for i, v in enumerate(VIEWS[n]):
            for k, st in enumerate((state["none"], state[v[1]])):
                path = os.path.join(OUT, "repair_%s_%d%d_x.png" % (n, i, k))
                if v[2] is None or v[2][2] < -25:
                    street(st, path, v)
                else:
                    sc = room(st); rp.camera(sc, v[2], v[3], v[4]); sc.camera.data.sensor_fit = "VERTICAL"; sc.camera.data.angle_y = math.radians(v[4]); rp.shot(sc, path, W * 3 // 2, H * 3 // 2)
    json.dump({r["id"]: r for r in S["list"]}, open(os.path.join(OUT, "repairs.json"), "w"))


def main():
    names = [n for n in sys.argv[1:] if n in VIEWS] or list(VIEWS)
    tier = 2 if "--tier2" in sys.argv else 1
    os.makedirs(OUT, exist_ok=True)
    r = subprocess.run([BLENDER, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__), "--", str(tier), *names], capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])
    from PIL import Image, ImageDraw, ImageFont
    info = json.load(open(os.path.join(OUT, "repairs.json")))
    big, small = (ImageFont.truetype("arialbd.ttf", s) for s in (24, 17))
    cells = [(n, i, v) for n in names for i, v in enumerate(VIEWS[n])]
    cols, bar, gap = 2 if len(cells) > 3 else 1, 40, 14
    cw, ch = W * 2 + 4, H + bar + gap
    im = Image.new("RGB", (cols * (cw + gap) + gap, -(-len(cells) // cols) * ch + gap), "#2A2140"); d = ImageDraw.Draw(im)
    for q, (n, i, v) in enumerate(cells):
        x, y = gap + q % cols * (cw + gap), gap + q // cols * ch
        name = "%s   $%d%s" % (info[n]["name"], info[n]["price"], "   (%s)" % v[0].lower() if v[0] else "") if n in info else v[0]
        d.text((x + 4, y + 6), name, font=big, fill="#FFD23F")
        if n in info:
            d.text((x + cw - 6, y + 12), "also done by the renovation to tier %d" % info[n]["covered"], font=small, fill="#B9AEDC", anchor="ra")
        for k, word in enumerate(("before", "after")):
            im.paste(Image.open(os.path.join(OUT, "repair_%s_%d%d_x.png" % (n, i, k))).convert("RGB").resize((W, H), Image.LANCZOS), (x + k * (W + 4), y + bar))
            d.text((x + k * (W + 4) + 8, y + bar + H - 26), word, font=small, fill="white", stroke_width=2, stroke_fill="#2A2140")
    full = len(names) == len(VIEWS) and tier == 1
    path = os.path.join(ROOT, "design", "png", "31_repairs.jpg") if full else os.path.join(OUT, "repairs_part.jpg")
    im.save(path, quality=86); print("wrote", path)


if __name__ == "__main__":
    try:
        import bpy
    except ImportError:
        main()
    else:
        a = sys.argv[sys.argv.index("--") + 1:]
        pictures(a[1:], int(a[0]))
