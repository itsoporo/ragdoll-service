"""The flip phone of the "phone call" surprise: src/shared/meshes/PhoneCall.luau, and pictures of it.

    python tools/blender/surprises/phonecall.py            mesh + self-check (numpy only)
    python tools/blender/surprises/phonecall.py render     + Blender: _out/phonecall/*.png, then phonecall_mesh.png beside the sheet
BLENDER = path to blender.exe. Same file format and use as shared/meshes/pets: one rigid MeshPart per tag, `bones` / `pivots` are the hinges.
"""
import io, json, math, os, subprocess, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..")]
import phonecall_design as D
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(HERE, "..", "_out", "phonecall")
ART = os.path.join(ROOT, "design", "art", "surprises", "phonecall")
BLENDER = os.environ.get("BLENDER", r"C:\Program Files\Blender Foundation\Blender 5.1\blender.exe")
TAGS = ["body", "lid", "light"]
A = lambda v: np.array(v, float)


class Soup:
    def __init__(self):
        self.P, self.C, self.G = [], [], []          # corners (n, 3, 3), colour ids, tags

    def tri(self, tag, col, *p):
        p = A(p) * D.SCALE
        if np.linalg.norm(np.cross(p[1] - p[0], p[2] - p[0])) > 1e-9:
            self.P.append(p); self.C.append(col); self.G.append(tag)

    def loft(self, tag, rings, cols, cap0=None, cap1=None):
        """rings: equal closed loops, counter-clockwise seen from the end they run to. cols[i] = colour between ring i and i + 1."""
        for a, b, c in zip(rings, rings[1:], cols):
            for i in range(len(a)):
                j = (i + 1) % len(a)
                self.tri(tag, c, a[i], a[j], b[j]); self.tri(tag, c, a[i], b[j], b[i])
        for ring, col, flip in ((rings[0], cap0, True), (rings[-1], cap1, False)):
            for i in range(1, len(ring) - 1) if col else ():
                q = (ring[0], ring[i], ring[i + 1])
                self.tri(tag, col, *(q[::-1] if flip else q))

    def mesh(self, crease=42):
        """Corners that share a place and lean within `crease` degrees of each other share a normal."""
        P, C, G = A(self.P), np.array(self.C), np.array(self.G)
        F = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]); U = F / np.linalg.norm(F, axis=1, keepdims=True)
        key = np.unique(np.round(P.reshape(-1, 3), 5), axis=0, return_inverse=True)[1].ravel()
        face = np.repeat(np.arange(len(P)), 3); at = {}
        for corner, k in enumerate(key):
            at.setdefault((k, G[face[corner]]), []).append(face[corner])
        N = np.zeros((len(key), 3)); c = math.cos(math.radians(crease))
        for corner, k in enumerate(key):
            f = face[corner]; near = [g for g in at[(k, G[f])] if U[g] @ U[f] > c]
            N[corner] = F[near].sum(0)
        N /= np.linalg.norm(N, axis=1, keepdims=True)
        rows = {}; P3 = P.reshape(-1, 3); T = []
        for corner in range(len(key)):
            f = face[corner]
            T.append(rows.setdefault((key[corner], C[f], G[f], *np.round(N[corner], 3)), (len(rows), corner))[0])
        pick = [r[1] for r in rows.values()]
        return P3[pick], N[pick], np.array(T).reshape(-1, 3), C[face[pick]], G[face[pick]]


def outline(y0, y1, z, inset=0, w=D.W, r=D.ROUND, n=2, cx=0):
    """Rounded rectangle, counter-clockwise seen from +Z."""
    r = max(r - inset, .012); q = []
    for x, y, a0 in ((w / 2 - inset - r, y1 - inset - r, 0), (-w / 2 + inset + r, y1 - inset - r, 90), (-w / 2 + inset + r, y0 + inset + r, 180), (w / 2 - inset - r, y0 + inset + r, 270)):
        q += [(cx + x + r * math.cos(a), y + r * math.sin(a), z) for a in np.radians(a0 + np.linspace(0, 90, n + 1))]
    return q


def build():
    s, t, b = Soup(), D.T, D.BEVEL
    for tag, (y0, y1) in (("body", D.BODY), ("lid", D.LID)):
        # from the sunk inside face (-Z) round the shell to the back (+Z)
        rings = [outline(y0, y1, z, i) for z, i in ((D.SINK, .062), (0, .05), (.03, 0), (t - b, 0), (t, b))]
        s.loft(tag, rings, ["leaf", "lime", "lime", "lime"], cap0="ink", cap1="lime")
    def pad(tag, col, y0, y1, w, r, cx=0, up=.012, n=1):  # a key: raised from the sunk face, still below the rim
        z = D.SINK - up
        s.loft(tag, [outline(y0, y1, z, .008, w, r, n, cx), outline(y0, y1, D.SINK, 0, w, r, n, cx)], [col], cap0=col)
    for r in range(4):
        for c in range(3):                                # flat: a quad each, in front of the face
            q = outline(-.64 + r * .085, -.58 + r * .085, D.SINK - .005, 0, .1, .012, 0, (c - 1) * .135)
            s.tri("body", "cream", q[2], q[1], q[0]); s.tri("body", "cream", q[3], q[2], q[0])
    pad("body", "mint", -.28, -.17, .14, .04, .135); pad("body", "coral", -.28, -.17, .14, .04, -.135)
    pad("lid", "sky", .17, .50, .36, .04, up=.006); pad("lid", "cream", .565, .605, .2, .018, up=.006)
    x, y, r = D.LIGHT
    a = np.linspace(0, 2 * math.pi, 14, endpoint=False)
    ring = lambda r, z: np.c_[x + r * np.cos(a), y + r * np.sin(a), np.full(len(a), z)]
    s.loft("lid", [ring(r + .03, t - .001), ring(r + .022, t + .014), ring(r, t + .014), ring(r, t + .002)], ["ink"] * 3)
    s.loft("light", [ring(r, t + .004), ring(r * .72, t + .026)], ["sun"], cap1="sun")
    r, l = D.BARREL
    a = np.linspace(0, 2 * math.pi, 12, endpoint=False)
    ring = lambda r, x: np.c_[np.full(12, x), r * np.cos(a), r * np.sin(a)]
    s.loft("body", [ring(r - .016, -l / 2), ring(r, -l / 2 + .016), ring(r, l / 2 - .016), ring(r - .016, l / 2)], ["leaf"] * 3, cap0="leaf", cap1="leaf")
    (x, y0, z), (_, y1, _), r, ball = D.AERIAL
    a = np.linspace(0, 2 * math.pi, 8, endpoint=False)
    ring = lambda r, y: np.c_[x - r * np.cos(a), np.full(8, y), z + r * np.sin(a)]
    s.loft("body", [ring(r * 1.5, y0), ring(r * 1.5, y0 + .1), ring(r, y0 + .12), ring(r * .85, y1 - ball * .8)], ["ink"] * 3, cap0="ink")
    s.loft("body", [ring(ball * math.cos(v), y1 + ball * math.sin(v)) for v in (-1.0, -.35, .35, 1.0)], ["coral"] * 3, cap0="coral", cap1="coral")
    return s.mesh()


def export(P, N, T, C, G):
    import meshkit
    ids = list(D.PALETTE); tag = np.array([TAGS.index(g) for g in G]); n = len(P)
    bones = [("body", None, (0, 0, 0)), ("lid", "body", (0, 0, 0)), ("light", "lid", (0, 0, 0))]
    mesh = dict(positions=P, normals=N, tris=T, tags=TAGS, tag=tag, bones=bones, colors=[D.PALETTE[k][0] for k in ids], color=np.array([ids.index(c) for c in C]),
                uvs=np.zeros((n, 2)), skin_ids=np.c_[tag, np.zeros((n, 3), int)], skin_w=np.tile([1., 0, 0, 0], (n, 1)))
    fields = "\tpivots = {body = {0, 0, 0}, lid = {0, 0, 0}, light = {0, 0, 0}},\n\tlid = {open = %d, ajar = %d, shut = %d}, -- degrees about X; light rides the lid\n" % (D.OPEN, D.AJAR, D.SHUT)
    size, _ = meshkit.write_luau(os.path.join(ROOT, "src", "shared", "meshes"), "PhoneCall", mesh, "surprises/phonecall.py", fields=fields)
    print("PhoneCall:", n, "vertices,", len(T), "triangles", {g: int((G[T[:, 0]] == g).sum()) for g in TAGS}, size, "bytes")


def tilt(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return A([[1, 0, 0], [0, c, -s], [0, s, c]])


def check(P, N, T, G):
    U = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    assert ((U * N[T].sum(1)).sum(1) > 0).all(), "winding against normals"
    for g in ("body", "lid"):                            # outward: positive volume
        t = T[G[T[:, 0]] == g]; assert np.einsum("ij,ij->i", P[t[:, 0]], np.cross(P[t[:, 1]], P[t[:, 2]])).sum() > 0, g + " inside out"
    shut = P[G == "lid"] @ tilt(D.SHUT).T
    assert shut[:, 2].max() < 1e-3 and P[(G == "body") & (P[:, 1] < -.1 * D.SCALE)][:, 2].min() > -1e-3, "the halves cross when shut"
    assert len(T) < 700


# ------------------------------------------------------------------------------------------------ pictures
def scenes():
    """The real customers with the real rig, by way of render_launch.py: its dump, our poses and phone, its renderer."""
    import render_launch as L
    sys.path.insert(0, os.path.join(ROOT, "design"))
    rig = json.load(open(os.path.join(ROOT, "design", "rig.json"), encoding="utf-8"))["poses"]["customer"]
    looks = {"HANK": dict(L.HANK, style="curly", cape="cotton"), "WANDA": dict(L.WANDA, style="spiky", cape="striped"), "MARI": dict(L.MARI, style="long", cape="gold")}
    S = {}
    for who, name, eye in (("HANK", "ring", 0), ("HANK", "answer", 0), ("HANK", "swing", 0), ("HANK", "clear", 0), ("HANK", "still", 0), ("HANK", "hey", 0), ("HANK", "done", 0), ("WANDA", "swing", 0), ("MARI", "swing", 0), ("HANK", "swing_side", 1), ("MARI", "swing_side", 1), ("HANK", "swing_back", 2)):
        p = D.POSES[name]
        f = {b: dict(v) for b, v in rig[p["face"]]["bones"].items()}
        for k in ("chest", "neck", "head"):
            f[k.title()] = {"rot": list(p[k])}
        S["phone_%s_%s_%d" % (who.lower(), name, eye)] = dict(size=(760, 760), room=0, eye=((.5, 4.1, -7.2), (6.6, 3.6, -2.6), (4.6, 4.4, 5.6))[eye], look=(0, 2.35, -.3), fov=39,
            customers=[dict(looks[who], chair="salon", body="idle", face=f, call={k: v for k, v in p.items() if k != "face"})], gloves=[])
    return L, S


def edit(src):
    """launch_dump.luau with the phone arm: what client/Gait does through rig.free.arms."""
    src = src.replace("local function customer(who)", "BP = BP\n" + D.LUA + "\nlocal function customer(who)", 1)
    a = "\tfor _ = 1, 150 do\n\t\trig:step(1 / 60, chest, who.body)"
    assert a in src, "launch_dump.luau changed"
    return src.replace(a, """	local call = who.call
	for _, k in { "chest", "neck", "head" } do call[k] = vec(call[k]) end
	for k, v in call.arm do if type(v) == "table" then call.arm[k] = vec(v) end end
	local arms, on = armOf(call)
	rig.free = { arms = arms }
	out.phone = { at = on * call.arm.hinge, up = turned(on, call.arm.up), face = turned(on, call.arm.face), lid = call.lid }
""" + a, 1)


def placed(M, ph):
    P, N, T, C, G = M
    y = A(ph["up"]); y /= np.linalg.norm(y); z = -A(ph["face"]); z -= y * (z @ y); z /= np.linalg.norm(z)
    R = np.stack([np.cross(y, z), y, z], 1); L = tilt(ph["lid"]); lid = (G != "body")[:, None]
    f = lambda X: np.where(lid, X @ L.T, X) @ R.T
    return dict(P=(f(P) + A(ph["at"])).tolist(), N=f(N).tolist(), T=(T + 1).tolist(), C=[[int(D.PALETTE[c][0][i:i + 2], 16) / 255 for i in (1, 3, 5)] for c in C])


def pictures(M):
    os.makedirs(OUT, exist_ok=True)
    L, S = scenes()
    L.SCENES.update(S)
    def patched(path, *a, **k):                          # render_launch still wants the clippers the game no longer has; nobody holds any here
        if path.endswith("ToolDefs.luau"):
            return io.StringIO("DEFS.clippers = { build = function() end, grip = CF.identity }\nlocal towels = ")
        return open(path, *a, **k)
    L.open = patched
    d = json.loads(L.dump(list(S), edit=edit))
    for s in d["raw"]:
        for c in s["customers"]:
            ph = c.pop("phone")
            if "lid" in ph: c["extras"].append(placed(M, ph))   # (no lid angle: the phone is gone, the hand is empty)
    json.dump(d, open(os.path.join(OUT, "launch.json"), "w"))
    P, N, T, C, G = M
    np.savez(os.path.join(OUT, "mesh.npz"), P=P, N=N, T=T, G=G, C=A([[int(D.PALETTE[c][0][i:i + 2], 16) / 255 for i in (1, 3, 5)] for c in C]))
    r = subprocess.run([BLENDER, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__)], capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])
    contact(list(S))


def in_blender():
    import meshkit
    m = np.load(os.path.join(OUT, "mesh.npz")); lid = (m["G"] != "body")[:, None]
    for name, a, eye in (("inside", D.OPEN, (0, 0, -5)), ("side", D.OPEN, (5, 0, 0)), ("back", D.OPEN, (0, 0, 5)), ("three", D.OPEN, (-2.6, 1.4, -4)), ("half", D.AJAR, (-3.6, 1.6, -3)), ("shut", D.SHUT, (0, 0, -5)), ("shut34", D.SHUT, (2.6, 1.4, -4))):
        f = lambda X: np.where(lid, X @ tilt(a).T, X)
        meshkit.bl_render([(f(m["P"]), m["T"], m["C"] ** 2.2, f(m["N"]))], os.path.join(OUT, "mesh"), [(name, eye, (0, 0, 0), 2.1)], size=(420, 420), art=[])
    import render_launch as L
    L.OUT = OUT
    _, S = scenes()
    L.SCENES.update(S)
    L.render(list(S), False)


def contact(names):
    from PIL import Image, ImageDraw, ImageFont
    font = lambda s: ImageFont.truetype("arialbd.ttf", s)
    mesh = ["inside", "side", "back", "three", "half", "shut", "shut34"]
    c, h = 440, 250
    im = Image.new("RGB", (4 * c, 60 + h + 3 * (c + 26) + 170), "#FAF8F4"); d = ImageDraw.Draw(im)
    d.text((16, 14), "Flip phone: the exported mesh, on the game's own customers and rig (Blender, not Studio)", "#2A2140", font(24))
    for i, n in enumerate(mesh):
        im.paste(Image.open(os.path.join(OUT, "mesh_%s.png" % n)).convert("RGB").resize((h, h), Image.LANCZOS), (i * 251, 56))
    y = 60 + h
    for i, n in enumerate(names):
        s = Image.open(os.path.join(OUT, "launch_%s.png" % n)).convert("RGBA"); back = Image.new("RGBA", s.size, "#CFE0F4"); back.alpha_composite(s)
        x, y1 = i % 4 * c, y + i // 4 * (c + 26)
        im.paste(back.convert("RGB").resize((c - 6, c - 6), Image.LANCZOS), (x + 3, y1 + 22))
        d.text((x + 8, y1 + 2), "%s, %s" % (n.split("_")[2], ("from the front", "stylist at their right", "stylist behind")[int(n[-1])]), "#2A2140", font(15))
        im.paste(back.convert("RGB").resize((134, 134), Image.LANCZOS), (i * 146 + 6, y + 3 * (c + 26) + 28))
    d.text((8, y + 3 * (c + 26) + 6), "The same at 134 px, about a small phone screen's head size", "#2A2140", font(15))
    im.save(os.path.join(ART, "phonecall_mesh.png")); print("wrote phonecall_mesh.png")


if __name__ == "__main__":
    try:
        import bpy
    except ImportError:
        M = build()
        P, N, T, C, G = M
        check(P, N, T, G); export(*M)
        if "render" in sys.argv: pictures(M)
    else:
        in_blender()
