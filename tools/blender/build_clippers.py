"""The hair clippers and their five snap-on guards, from the measurements of sheets 14 and 15 (design/gen_clippers.py).

    blender -b --factory-startup -P tools/blender/build_clippers.py [-- --render]

Writes src/shared/meshes/ClipperData.luau: MeshData, one vertex tag per piece, plus pieces[tag] = {material, color, shadow?}
like the Shop modules. Tool space of Tools.luau: grip at the origin, teeth to -Z, +Y up. A piece has one colour, on the part;
the vertices only carry its shading, so tool skins, the locked grey and the light tint it as they do a plain Part.
--render also writes design/png/16_clippers_mesh.jpg and 17_clippers_glove.jpg.
"""
import math, os, sys
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "design")]
import numpy as np
import meshkit as mk
from build_props import quantise
from gen_clippers import (BLADE, BODY, COLORS, CORD, CUTTER, DIGIT, DIGITS, DROP, EXP, GUARD, GUARD_COLORS, LIGHT, PLUG, REACH, SEAM, STRIPE, SWITCH)
from propkit import Geo, PI, WHITE, smooth_path, unit

BUDGET = 2500                                    # triangles in the hand: the clippers and one guard
PIECES = [("shell", COLORS["shell"], "SmoothPlastic"), ("trim", COLORS["trim"], "SmoothPlastic"), ("rubber", COLORS["rubber"], "SmoothPlastic"),
          ("steel", COLORS["steel"], "Metal"), ("light", COLORS["light"], "Neon")] + [("guard%d" % (i + 1), c, "SmoothPlastic") for i, c in enumerate(GUARD_COLORS)]
MOVING = [("cutter", COLORS["steel"], "Metal"), ("switch", COLORS["trim"], "SmoothPlastic")]      # joints: ToolDefs.luau, DEFS.clippers
PIECES[5:5] = MOVING
NAMES, BASE = [p[0] for p in PIECES], 5 + len(MOVING)
DARK = WHITE * .17                               # moulded-in marks: a dark shade of the piece's own colour

RINGS = np.array([p for i, p in enumerate(smooth_path(BODY, 2)) if i % 2 == 0 or i in (1, 3, 17)])      # as drawn, with rounder ends


def body(z):
    return [float(np.interp(z, RINGS[:, 0], RINGS[:, k])) for k in (1, 2, 3)]


def outline(z, a, grow=0.0):
    """Point of the body's cross-section at angle a (0 = +X, pi/2 = top)."""
    w, top, bot = body(z)
    x, y = math.cos(a), math.sin(a)
    k = (abs(x) ** EXP + abs(y) ** EXP) ** (-1 / EXP)
    return np.array([x * k * (w + grow), (top + bot) / 2 + y * k * ((top - bot) / 2 + grow), z])


def surface(x, z):
    """Height of the top at (x, z), and the outward normal there."""
    f = lambda x, z: (lambda w, t, b: (t + b) / 2 + (t - b) / 2 * max(1 - abs(x / w) ** EXP, 0) ** (1 / EXP))(*body(z))
    e = 1e-3
    return f(x, z), unit([(f(x - e, z) - f(x + e, z)) / (2 * e), 1, (f(x, z - e) - f(x, z + e)) / (2 * e)])


class Tool(Geo):
    """Geo that remembers which piece each vertex belongs to (kept in M, over the material numbers)."""

    def __init__(self):
        super().__init__()
        self.now = 0

    def on(self, name):
        self.now = 10 + NAMES.index(name)
        return self

    def add(self, P, N, T, col=WHITE, mat="matte"):
        super().add(P, N, T, col)
        self.M[-1][:] = self.now

    def skin(self, rows, col=WHITE, caps=(False, False), out=None):
        """Smooth sheet over a grid of points (rows of equal length). out = a point inside, to tell the front."""
        G = np.array(rows, float)
        n, m = G.shape[:2]
        P = G.reshape(-1, 3)
        T = [t for i in range(n - 1) for j in range(m - 1) for a in [i * m + j] for t in ((a, a + 1, a + m + 1), (a, a + m + 1, a + m))]
        T = np.array(T)
        N = mk.smooth_normals(P, T)
        c = P.mean(0) if out is None else np.array(out, float)
        mid = P[T].mean(1)
        g = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
        if ((mid - c) * g * [1, 1, 0]).sum() < 0:
            N = -N
        self.add(P, N, T, col)
        for on, r, s in ((caps[0], G[0], G[0] - G[1]), (caps[1], G[-1], G[-1] - G[-2])):
            if on:
                q = np.array([0, 0, np.sign(s.mean(0)[2])])
                self.add(np.r_[r, [r.mean(0)]], np.tile(q, (m + 1, 1)), [(m, i, (i + 1) % m) for i in range(m)], col)

    def flat(self, faces, col=WHITE, inside=(0, 0, 0)):
        """Polygons with one normal each."""
        for f in faces:
            f = np.array(f, float)
            g = unit(np.cross(f[1] - f[0], f[2] - f[0]) + np.cross(f[2] - f[0], f[-1] - f[0]))
            g = g if g @ (f.mean(0) - inside) > 0 else -g
            self.add(f, np.tile(g, (len(f), 1)), [(0, i, i + 1) for i in range(1, len(f) - 1)], col)


def shell_rows(n, above, grow=0.0):
    """The body's rings cut along the seam, n points each, evenly spread."""
    rows = []
    for z in RINGS[:, 0]:
        a = np.linspace(-PI / 2, 1.5 * PI, 721) if above else np.linspace(-1.5 * PI, PI / 2, 721)
        R = np.array([outline(z, t, grow) for t in a])
        R = R[R[:, 1] >= SEAM] if above else R[R[:, 1] <= SEAM]
        s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(R, axis=0), axis=1))]
        t = np.linspace(0, s[-1], n)
        rows.append(np.stack([np.interp(t, s, R[:, k]) for k in range(3)], 1))
    return rows


def teeth(g, b):
    """A blade: chamfered plate and pointed teeth, ground flat below."""
    h, y, t, n = b["half"], b["y"], b["thick"] / 2, b["teeth"]
    g.box(h * 2, t * 2, b["back"] - b["root"], 0, y, (b["back"] + b["root"]) / 2, b=.009)
    for k in range(n):
        x, w = ((k + .5) / n * 2 - 1) * (h - .004), h / n * .66
        z0, z1, z2 = b["root"] + .02, b["root"] - (b["root"] - b["tip"]) * .55, b["tip"]
        sec = [[(x - w * q, y - t, z), (x - w * q * .8, y + t * v, z), (x + w * q * .8, y + t * v, z), (x + w * q, y - t, z)] for z, q, v in ((z0, 1, .85), (z1, .86, .7), (z2, .42, -.45))]
        for A, B in zip(sec, sec[1:]):
            g.flat([(A[i], A[(i + 1) % 4], B[(i + 1) % 4], B[i]) for i in range(4)], inside=np.mean(A + B, 0))
        g.flat([sec[-1]], inside=np.mean(sec[0], 0))


def clippers():
    g = Tool()
    g.on("shell").skin(shell_rows(13, True), caps=(True, True), out=(0, SEAM, 0))
    g.on("rubber")
    tray = shell_rows(9, False, .007)
    lip = lambda r, k: r[k] * [.93, 1, 1] + [0, .012, 0]     # its rim folds in under the shell: the seam reads as a line
    g.skin([np.r_[[lip(r, 0)], r, [lip(r, -1)]] for r in tray], caps=(True, True), out=(0, SEAM, 0))

    # racing stripe: a raised band that follows the top, narrower at both ends
    w, z0, z1 = STRIPE
    rows = []
    for z in [z0, z0 + .03] + [z for z in RINGS[:, 0] if z0 + .05 < z < z1 - .05] + [z1 - .03, z1]:
        k, lift = (.6, -.030) if z in (z0, z1) else (1, .016)
        rows.append([(x * k, surface(x * k, z)[0] + y, z) for x, y in ((-w, -.024), (-w + .012, lift), (0, lift), (w - .012, lift), (w, -.024))])
    g.on("trim").skin(rows, out=(0, 0, 0))

    # slide switch in its slot
    x, z, w, l = SWITCH
    y, n = surface(x, z)
    tilt = (math.atan2(n[2], n[1]), 0, -math.atan2(n[0], n[1]))
    with g.at(x, y, z, tilt):
        g.on("rubber").box(w * 1.5, .03, l * 1.75, b=.010)
        g.on("switch").box(w, .045, l * .80, 0, .024, l * .24, b=.011, top=.88)       # off: it slides forward by l * .48
        for s in (-1, 0, 1):
            g.box(w * .72, .006, .008, 0, .047, l * .24 + s * .017, DARK * 2.2, b=0)

    # power light in its bezel
    x, z, r = LIGHT
    y, n = surface(x, z)
    with g.at(x, y - .004, z, (math.atan2(n[2], n[1]), 0, -math.atan2(n[0], n[1]))):
        g.on("rubber").lathe([(r * 1.32, -.01), (r * 1.32, .012), (r * .9, .018)], seg=10, b=.005)
        g.on("light").lathe([(r, .002), (r * .92, .020), (r * .56, .035), (0, .041)], seg=10)

    # cooling slots on both flanks of the heel
    g.on("rubber")
    for s in (-1, 1):
        for z in (.345, .395, .445):
            y, n = surface(s * .118, z)
            with g.at(s * .118, y, z, (math.atan2(n[2], n[1]), 0, -math.atan2(n[0], n[1]))):
                g.box(.062, .008, .020, b=.003, col=WHITE * .8)

    # blades, their clamp and its screws
    g.on("steel")
    teeth(g, BLADE)
    g.on("cutter")
    teeth(g, CUTTER)
    g.on("steel")
    clamp = [(-.540, -.045), (-.540, .064), (-.565, .066), (-.660, -.006), (-.660, -.030)]
    g.ext([(-z, y) for z, y in clamp], .315, r=(0, PI / 2, 0), b=.012)                 # outline in ZY, extruded along X
    n = unit([0, .095, -.072])
    for s in (-1, 1):
        with g.at(s * .085, .031, -.613, (-math.atan2(.072, .095), 0, 0)):
            g.on("rubber").lathe([(.028, -.01), (.028, .014), (0, .019)], seg=8, b=.006)
            g.on("steel").box(.040, .006, .009, 0, .018, 0, b=0, r=(0, s * .7, 0))

    # strain relief and cord
    g.on("rubber")
    prof = [(.062, 0), (.062, .026), (.043, .034), (.055, .042), (.055, .066), (.038, .074), (.048, .082), (.048, .104), (.030, .110)]
    with g.at(0, -.006, .600, (PI / 2 + .16, 0, 0)):
        g.lathe(prof, seg=8, b=0)
    g.tube(CORD, .029, seg=6, sub=2)
    x, y, z, a = PLUG
    with g.at(x, y, z, (0, -math.radians(a) - 1, 0)):
        g.box(.10, .066, .10, 0, 0, -.045, b=.016, top=.9)
        g.on("steel")
        for s in (-1, 1):
            g.box(.012, .026, .060, s * .024, 0, -.12, b=0)
    return g


def guard(i):
    """Band round the neck, two arms, and a comb of curved fins that lifts the blade off the skin."""
    g = Tool()
    g.on("guard%d" % (i + 1))
    z0, z1 = GUARD["band"]
    A = np.linspace(-.22, PI + .22, 13)
    g.skin([[outline(z, a, k) for a in A] for z, k in ((z0, .002), (z0 + .012, .019), (z1 - .012, .019), (z1, .002))], out=(0, 0, 0))
    y = BLADE["y"] - BLADE["thick"] / 2 - .005
    h = GUARD["half"]
    for s in (-1, 1):                            # arms: from the band down past the blade to the comb
        poly = [(z0 + .002, .030), (z1 - .002, .030), (z1 - .008, -.040), (-.462, y - .034), (-.580, y - .034), (-.580, y), (z0 - .036, y + .004), (z0 - .004, -.030)]
        g.ext([(-z, v) for z, v in poly], .030, s * (h - .015), 0, 0, r=(0, PI / 2, 0), b=.006)
    g.box(h * 2 - .02, .034, .085, 0, y - .017, -.530, b=.009)
    n, drop = GUARD["teeth"], DROP[i]
    for k in range(n):
        x, w = (k / (n - 1) - .5) * 2 * (h - .023), .019      # the outer two start inside the arms
        t = np.array([0, .22, .52, .82, 1])
        z = -.52 + (REACH[i] + .52) * t
        low = y - .026 - drop * np.array([0, .72, 1, .84, .34])
        up = y - np.array([0, 0, .002, .008, .020]) - drop * np.array([0, 0, 0, .05, .16])
        L = [[(x - s * w * q, v, zz) for s, v in ((-1, a), (-1, b + .010), (-.45, b), (.45, b), (1, b + .010), (1, a))] for zz, a, b, q in zip(z, up, low, (1, 1, 1, .9, .5))]
        mid = lambda P: np.mean(np.concatenate(P), 0)
        for P, Q in zip(L, L[1:]):
            g.flat([(P[j], P[(j + 1) % 6], Q[(j + 1) % 6], Q[j]) for j in (0, 1, 2, 3, 4, 5)], inside=mid([P, Q]))
        g.flat([L[-1]], inside=mid([L[0]]))
    d = np.array([((u - .35) * DIGIT, 0, (.5 - v) * DIGIT) for u, v in DIGITS[i]])
    zc = (z0 + z1) / 2
    d[:, 2] += zc
    d[:, 1] = [surface(p[0], p[2])[0] + .021 for p in d]
    g.tube(d, .0115, DARK, seg=5)
    return g


def finish(*gs):
    """Shade and cull everything as one object; dict piece -> mesh."""
    g = Tool()
    for o in gs:
        g.P.extend(p * 4 for p in o.P)           # Geo.finish's reach and offsets are made for furniture
        for k in "NCM":
            getattr(g, k).extend(getattr(o, k))
        g.T.extend(t + g.n for t in o.T)
        g.n += o.n
    m = g.finish(ao=.55, step=.03)
    m["P"] /= 4
    out = {}
    for j in np.unique(m["M"]):
        T = m["T"][m["M"][m["T"][:, 0]] == j]
        use, T = np.unique(T, return_inverse=True)
        out[NAMES[j - 10]] = {**{k: m[k][use] for k in "PNC"}, "T": T.reshape(-1, 3)}
    if "light" in out:
        out["light"]["C"][:] = 1                 # Neon: no shading
    return out


def export(pieces):
    P, N, C, tag, T, n = [], [], [], [], [], 0
    for i, name in enumerate(NAMES):
        m = pieces[name]
        P.append(m["P"]); N.append(m["N"]); C.append(m["C"]); T.append(m["T"] + n); tag.append(np.full(len(m["P"]), i))
        n += len(m["P"])
    P, N, C, T, tag = map(np.concatenate, (P, N, C, T, tag))
    pal, idx, _ = quantise(C)
    fields = "\tpieces = {\n" + "".join('\t\t%s = { material = "%s", color = "%s"%s },\n' % (n, mat, c, ", shadow = true" if n == "shell" else "") for n, c, mat in PIECES) + "\t},\n"
    size, _ = mk.write_luau(os.path.join(mk.ROOT, "src", "shared", "meshes"), "ClipperData", dict(
        positions=P, normals=N, uvs=np.zeros((n, 2)), color=idx, tag=tag, skin_ids=np.zeros((n, 4), int), skin_w=np.tile([1.0, 0, 0, 0], (n, 1)),
        tris=T, bones=[("Root", None, (0, 0, 0))], tags=NAMES, colors=pal), "build_clippers.py", fields=fields)
    print("ClipperData: %d verts, %d tris, %d bytes" % (n, len(T), size))


def main():
    base = clippers()
    pieces = finish(base)
    for i in range(5):
        k = "guard%d" % (i + 1)
        pieces[k] = finish(base, guard(i))[k]
    for n in NAMES:
        print("%-8s %5d tris" % (n, len(pieces[n]["T"])))
    hand = sum(len(pieces[n]["T"]) for n in NAMES[:BASE]) + max(len(pieces[n]["T"]) for n in NAMES[BASE:])
    print("in the hand:", hand)
    assert hand <= BUDGET, "over budget"
    export(pieces)
    if "--render" in sys.argv:
        import render_clippers
        render_clippers.sheets({n: dict(pieces[n], color=c, mat={"Metal": "metal", "Neon": "glow"}.get(m, "matte")) for n, c, m in PIECES})


if __name__ == "__main__":
    main()
