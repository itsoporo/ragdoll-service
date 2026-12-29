"""Key poses of walking in, sitting down, getting up and waiting in line, straight from the game's Motion and Street: design/png/14-16 and 18.

    python tools/blender/render_walk.py [keys line pairs title]        (default: all)

    python tools/blender/render_walk.py hips                     waist and hips close up, from four sides: design/png/17_hips.jpg

Same people, tools and paths as render_body.py. The title is drawn with its dirt and posters: run tools/street/art.py first.
"""
import json, os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import render_body as rb
Z = 400

# sheet: (file, columns, tile size, [(caption, view, street?, [(who, plan, time)])]). who = index in CAST.
# time: a number (seconds), "=lua" (at("peek", 3) = 3 s into that act, for everybody in the line), or "walk 3.25" = 3.25 steps into the walk, "sit 0.4" / "rise 0.4" = that share of it.
# view: a name = seen from the person's side / front / quarter / back, turned with them; "title" = the title camera.
CAST = [("classic", "regular", "#F2C6A0", "#5B3A29", "#F2B632"), ("broad", "regular", "#B77B52", "#241C1C", "#3FA7A0"), ("curvy", "regular", "#E9B48C", "#A5452B", "#D8607E")]
IN, OUT = 'M.arrive(1,"%s","%s")', 'M.leave(1,"%s","%s")'
walk = lambda who, style, step, view, cap: (cap, view, 0, [(who, IN % ("wood", style), "walk %g" % step)])
SHEETS = {
    "keys": ("14_walk_keys.jpg", 6, (Z, Z),
        [walk(0, "chatty", 5 + k, "side", "Walk: " + n) for k, n in ((-0.5, "contact"), (-0.25, "down"), (0, "passing"), (0.25, "up"), (0.5, "contact, other foot"))]
        + [walk(0, "chatty", 4.6, "front", "Walk, front")]
        + [walk(w, s, 5.5, "quarter", c) for w, s, c in ((2, "chill", "Chill: leans back"), (0, "sleepy", "Sleepy: shuffles"), (2, "vip", "VIP: prances"), (1, "ticklish", "Ticklish: skips"), (1, "angry", "Walkout: stomps"))]
        + [walk(1, "chatty", 3.5, "back", "Walk, back")]
        + [("Turn behind the chair %d" % (i + 1), "fixed", 0, [(0, IN % ("wood", "chatty"), "walk %g" % s)]) for i, s in enumerate((7, 7.7, 8.4, 9.1, 9.7))]
        + [("Stop, back to the chair", "fixed", 0, [(0, IN % ("wood", "chatty"), "sit 0")])]
        + [("Sit: " + n, "side", 0, [(0, IN % (c, "chatty"), "sit %g" % k)]) for n, c, k in (("dip", "wood", 0.14), ("reach back", "wood", 0.4), ("drop", "wood", 0.58), ("land", "wood", 0.71), ("bounce, feet up", "wood", 0.9), ("settled", "wood", 1.6))]
        + [("Sit: salon chair, drop", "side", 0, [(1, IN % ("salon", "chatty"), "sit 0.55")]), ("feet up to the rest", "side", 0, [(1, IN % ("salon", "chatty"), "sit 0.95")]),
           ("Swung to the front", "side", 0, [(1, IN % ("salon", "chatty"), "sit 2.2")]), ("Stool, drop", "side", 0, [(2, IN % ("stool", "chatty"), "sit 0.55")]),
           ("Throne, drop", "side", 0, [(2, IN % ("throne", "vip"), "sit 0.55")]), ("Throne, feet up", "side", 0, [(2, IN % ("throne", "vip"), "sit 0.95")])]
        + [("Stand: " + n, "side", 0, [(0, OUT % ("salon", "chatty"), "rise %g" % k)]) for n, k in (("rock back", 0.1), ("feet down", 0.24), ("nose over toes", 0.42), ("push", 0.55), ("up", 0.72), ("first step", 1.2))]
        + [("Barber: " + n, "side", 0, [(1, IN % ("barber", "chatty"), "sit %g" % k)]) for n, k in (("drop", 0.55), ("feet up", 0.95), ("swung halfway", 1.45), ("settled", 1.95))]
        + [("Barber: " + n, "side", 0, [(1, OUT % ("barber", "chatty"), "rise %g" % k)]) for n, k in (("feet down", 0.2), ("push", 0.55))]),
    "hips": ("17_hips.jpg", 8, (Z, Z), [(cap + ", " + v, "hip " + v, 0, [(who, plan, when)]) for cap, who, plan, when in (
        ("Contact", 0, IN % ("wood", "chatty"), "walk 4.5"), ("Passing", 0, IN % ("wood", "chatty"), "walk 5"), ("VIP prances", 2, IN % ("wood", "vip"), "walk 5"),
        ("Stomps", 1, IN % ("wood", "angry"), "walk 5.5"), ("Skips", 1, IN % ("wood", "ticklish"), "walk 5"), ("Sit: dip", 0, IN % ("wood", "chatty"), "sit 0.14"),
        ("Squat", 0, IN % ("wood", "chatty"), "sit 0.4"), ("Squat", 1, IN % ("salon", "chatty"), "sit 0.55"), ("Squat", 2, IN % ("stool", "chatty"), "sit 0.55"),
        ("Push", 1, OUT % ("barber", "chatty"), "rise 0.55"), *((c, i % 3, IN % (c, "chatty"), "sit 2.2") for i, c in enumerate(("stool", "wood", "salon", "barber", "throne"))))
        for v in ("side", "quarter", "back", "front")]),
    "line": ("15_waiting_line.jpg", 5, (Z, Z),
        [(n, "quarter", 0, [(s - 1, "M.wait(%d)" % s, '"%s"' % a)]) for s, n, a in ((1, "Fidget: the knee", "fidget"), (1, "Yawn", "yawn"), (2, "Phone", "phone"), (3, "Stretch", "stretch"), (1, "Drums on the knees", "drum 2.2"),
            (2, "A song in the head", "bop 1.8"), (2, "Legs dangling", "swing 1.5"), (1, "Huff, toes tapping", "huff 1.1"), (1, "The time?", "watch 1"), (1, "Taps the watch", "watch 2.2"), (3, "Scratch", "scratch"), (3, "Ah...", "sneeze 1.2"), (3, "...choo", "sneeze 1.9"), (3, "Sniff", "sneeze 3"),
            (2, "Phone, hidden", "peeked 6.5"))]),
    "pairs": ("18_neighbours.jpg", 3, (640, 440),
        [(n, "pair", 1, [(i, "M.wait(%d)" % (i + 1), "=at(\"%s\", %g)" % (a, x)) for i in range(3)]) for n, a, x in (
            ("Yawns are catching", "yawn", 2.3), ("Reading along", "peek", 3.5), ("Caught", "peek", 6.4), ("A chat", "chat", 1.8), ("High five", "chat", 8.2), ("Agreed", "chat", 9),
            ("Nods off", "doze", 1.2), ("On the shoulder", "doze", 3.9), ("Deadpan", "doze", 5.2), ("Shove", "doze", 7.6), ("Achoo", "sneeze", 2.1), ("Offended", "sneeze", 3.4), ("That is why there is a line", "point", 1.2), ("Oh!", "point", 2.6), ("Sold", "point", 4.4))]),
    "title": ("16_title_line.jpg", 2, (960, 540),
        [("Title", "title", 1, [(i, "M.wait(%d)" % (i + 1), "=at(\"peek\", 3.5)") for i in range(3)])]
        + [("Play + %.1f s" % t, "flight %g" % t, 1, [(0, 'M.arrive(1,"wood","chatty",1)', t), (1, "M.wait(2)", '"look"'), (2, "M.wait(3)", '"phone"')]) for t in (0.8, 1.6, 2.15, 5.4, 6.7)]),
}

LUA = rb.MESHES + """
local M, St, Cfg = load("shared/Motion"), load("shared/Street"), load("shared/Config")
local pictures = {}
for i, a in St.art(1) do
	pictures[i] = { art = a.art, w = a.size.X, h = a.size.Y, cf = if a.leaf then St.leaves(0)[a.leaf] * a.cf else a.cf, open = if a.leaf then St.leaves(1)[a.leaf] * a.cf else a.cf }
end
emit({ art = pictures, street = St.parts(1), leaves = { St.leaves(0), St.leaves(1) }, leaf = St.LEAF, phone = M.PHONE, cam = St.CAMERA, fov = St.FOV })
local at = CF.new(V3.new(0, 0.6, 0.05))
local function turn(v) return { math.deg(v.X), math.deg(v.Y), math.deg(v.Z) } end
local function at_(act, x)
	local o = {}
	for t = 0, 200, 0.01 do
		for n in St.SEATS do
			M.wait(n).sample(t, o)
			if o.act == act then return t + x end
		end
	end
	error(act)
end
local function person(sil, build, skin, shirt, seed, plan, when, queue)
	local w, o, t = plan.walk, {}, when
	if type(when) == "string" then
		local kind, k = string.match(when, "^(%a+) ?(.*)$")
		k = tonumber(k)
		if kind == "walk" then
			t = 0
			while true do
				plan.sample(t, o)
				if o.root and o.s and o.s >= math.min(k, w.tr.len / w.step - 0.01) * w.step then break end
				t += 1 / 240
			end
		elseif kind == "sit" then t = plan.total - 0.95 - 0.8 + k * 0.8
		elseif kind == "rise" then t = 0.5 + k * 0.85
		else
			local run = 0
			t = 0
			while run < (k or M.ACTS[kind].time * 0.27) do
				plan.sample(t, o)
				run = if o.act == kind then run + 1 / 60 else 0
				t += 1 / 60
			end
		end
	end
	local b = BP.shape(bodyD, bodyD.bones, sil, build)
	local chair = Chairs.get(plan.chair)
	local rig, chest = BP.new(b.bones, chair, seed, sil, build), nil
	for i = 40, 0, -1 do
		plan.sample(math.max(t - i / 60, 0), o)
		rig.free = o.free
		chest = at * CF.Angles(o.chest.X, o.chest.Y, o.chest.Z) * at:Inverse()
		rig:step(1 / 60, chest, "idle")
	end
	local rest = {}
	for _, x in b.bones do rest[x.name] = x.position end
	local seat = if queue then St.SEATS[queue].at else Cfg.CHAIRS[1]
	emit({ P = b.positions, N = b.normals, W = world(b.bones, rig.out, chest), rest = rest, cape = false, shed = false,
		colors = BP.outfit({ skin = C3.fromHex(skin), shirt = C3.fromHex(shirt) }, seed), phone = o.prop == "phone" and M.phone(rig.arms.R) or false,
		root = o.root or seat * CF.Angles(0, o.spin, 0), chair = plan.chair, seat = seat, spin = if queue then 0 else o.spin or 0,
		turn = { Chest = turn(o.chest), Neck = turn(o.neck), Head = turn(o.head) }, face = o.face or "idle" })
end
"""


def dump(names):
    import luau_body
    lines = [LUA]
    for n in names:
        for _, view, _, people in SHEETS[n][3]:
            for who, plan, when in people:
                sil, build, skin, _, shirt = CAST[who]
                q = plan[plan.index("wait(") + 5] if "wait" in plan else "nil"
                w = when if isinstance(when, (int, float)) or when[0] == '"' else when[1:].replace("at(", "at_(") if when[0] == "=" else '"%s"' % when
                lines.append('person("%s","%s","%s","%s",%d,%s,%s,%s)' % (sil, build, skin, shirt, 4 + who, plan, w, q))
            if view.startswith("flight"):
                lines.append("emit({ St.flight(%s, Cfg.CHAIRS[1]*Cfg.EYE*CF.new(0,0,1), 70) })" % view[7:])
    return luau_body.dump("\n".join(lines))


def pictures(names):
    import numpy as np, meshkit as mk
    D = json.load(open(os.path.join(rb.OUT, "dump.json")))
    prim, person = rb.studio(D)
    chairs, rest = D[1], iter(D[4:]); S = D[3]
    A = np.array
    def move(objs, cf):
        p, *axes = (A(v) for v in cf); R = np.stack(axes, 1)
        return [(o[0] @ R.T + p, o[1], o[2], *(n @ R.T for n in o[3:])) for o in objs]
    box = lambda cf, size, color: prim({"shape": "box", "cf": cf, "size": size, "color": color})
    glow = {}
    for name in names:
        file, _, size, shots = SHEETS[name]
        for i, (cap, view, street, people) in enumerate(shots):
            objs, art = [], None
            for who, plan, _ in people:
                s = next(rest); sil, _, skin, hair, _ = CAST[who]
                face = s["face"]
                body = person(s, skin, hair, face, sil, turn=s["turn"])
                if s["phone"]:
                    body += [box(s["phone"], S["phone"], [0.15, 0.14, 0.2])]
                objs += move(body, s["root"])
                if not street or "arrive" in plan:
                    c, sn = np.cos(s["spin"]), np.sin(s["spin"])
                    p, *ax = (A(v) for v in s["seat"]); R = np.stack(ax, 1) @ A([[c, 0, sn], [0, 1, 0], [-sn, 0, c]])
                    objs += move([prim(q) for q in chairs[s["chair"]]], [p, *R.T])
            if street:
                for q in S["street"]:
                    o = prim(q); objs.append((*o[:2], np.concatenate([o[2], np.full((len(o[2]), 1), 1.8 if q["material"] == "Neon" else 1)], 1)))
                t = float(view[7:]) if view[0] == "f" else 0
                objs += [box(cf, S["leaf"], [0.75, 0.5, 0.35]) for cf in S["leaves"][1 if t > 0.9 else 0]]
                art = []
                for a in S["art"]:
                    p, x, y, z = (A(v) for v in a["open" if t > 0.9 else "cf"]); x, y = x * a["w"] / 2, y * a["h"] / 2
                    art.append((os.path.join(rb.OUT, "art_%s.png" % a["art"]), [p + x + y, p - x + y, p - x - y, p + x - y]))
                objs.append(box([[0, -0.1, -5.5], [1, 0, 0], [0, 1, 0], [0, 0, 1]], [68, 0.2, 31], [0.72, 0.66, 0.6]))
                cam, fov, glow["%s_%02d" % (name, i)] = next(rest) if t else (S["cam"], S["fov"], 0)
                p, x, y, z = (A(v) for v in cam)
                shot = (p, p - z, 1, fov) if view != "pair" else (p + 0.42 * (A([10, 5, -23.6]) - p), A([10, 4.6, -23.6]), 1, 42)
            else:
                objs.append(box([[0, -0.1, 0], [1, 0, 0], [0, 1, 0], [0, 0, 1]], [80, 0.2, 80], [0.72, 0.66, 0.6]))
                p, x, y, z = (A(v) for v in s["root"]); f = A([z[0], 0, z[2]]); f /= np.linalg.norm(f); r = A([f[2], 0, -f[0]])
                near = view.startswith("hip ")
                if near: p = p + A([0, -1.0, 0]); view = view[4:]
                if view == "fixed": f, r, p = A([0, 0, -1.0]), A([-1.0, 0, 0]), A([1.6, 0, 1.5])
                c = p if near else A([p[0], 4.6, p[2]])
                way = {"side": r, "front": -f, "back": f + 0.5 * r, "quarter": -f + 0.55 * r, "fixed": 0.9 * f + 0.5 * r}[view]
                shot = (c + way * 40 + A([0, 6, 0]), c, 3.6) if near else (c + way * 40 + A([0, {"side": 5, "fixed": 22}.get(view, 9), 0]), c, 11.4 if view != "fixed" else 12.5)
            mk.bl_render(objs, os.path.join(rb.OUT, "%s_%02d" % (name, i)), [("x", *shot)], size=(size[0] * 3 // 2, size[1] * 3 // 2), art=art)
    json.dump(glow, open(os.path.join(rb.OUT, "glow.json"), "w"))


def main():
    names = [n for n in sys.argv[1:] if n in SHEETS] or list(SHEETS)
    os.makedirs(rb.OUT, exist_ok=True)
    json.dump(dump(names), open(os.path.join(rb.OUT, "dump.json"), "w"))
    r = subprocess.run([rb.BLENDER, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__), "--", *names], capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])
    from PIL import Image, ImageDraw, ImageEnhance, ImageFont
    glow = json.load(open(os.path.join(rb.OUT, "glow.json")))
    font = ImageFont.truetype("arialbd.ttf", 20)
    for n in names:
        file, cols, (w, h), shots = SHEETS[n]
        im = Image.new("RGB", (cols * w, -(-len(shots) // cols) * h)); d = ImageDraw.Draw(im)
        for i, s in enumerate(shots):
            at = (i % cols * w, i // cols * h)
            shot = ImageEnhance.Brightness(Image.open(os.path.join(rb.OUT, "%s_%02d_x.png" % (n, i))).convert("RGB")).enhance(1 if s[2] else 1.4).resize((w, h), Image.LANCZOS)
            im.paste(Image.blend(shot, Image.new("RGB", (w, h), (255, 240, 206)), glow.get("%s_%02d" % (n, i), 0)), at)
            d.text((at[0] + 10, at[1] + 8), s[0], font=font, fill="white", stroke_width=2, stroke_fill="#2a2140")
        im.save(os.path.join(rb.ROOT, "design", "png", file), quality=88); print("wrote", file)


if __name__ == "__main__":
    try:
        import bpy
    except ImportError:
        main()
    else:
        pictures(sys.argv[sys.argv.index("--") + 1:])
