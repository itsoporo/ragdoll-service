"""The supply truck that pulls up at closing time: src/shared/meshes/SupplyTruck.luau.

    blender -b --factory-startup --python-exit-code 1 -P tools/blender/supply_truck.py      then: python tools/blender/render_supply_truck.py

Studs. Origin = on the ground under the middle, +X = the way it drives, +Z = the serving window. The design sheets (design/art/truck/sheet.py)
draw from the numbers in this first block, so it imports without Blender.
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import meshkit as mk

PALETTE = dict(violet="#7B5BD6", plum="#4B3A86", cream="#F5E9CE", coral="#EC6A55", steel="#B4BCC8", iron="#79839A", brass="#D9A441", glass="#31456B",
               tyre="#34303F", wood="#C98A52", honey="#F0BE7C", light="#FFF1C2", red="#D64242", blue="#4668BE")
X, Z, FLOOR, ROOF = 11.5, 4.5, 1.3, 12.0             # half length, half width, underside, roof
SILL, HEAD, WIN = 4.45, 10.9, (-10.0, 3.2)           # the opening in the +Z side
MID = sum(WIN) / 2
BACK = -1.2                                          # z of the wall behind the seller
WHEEL, AXLES, TRACK = dict(r=1.5, w=1.1), (-7.2, 7.4), 3.75      # wheel, x of the axles, z of the wheel's middle
TOP = 5.0                                            # counter top; the shutter comes down on it
COUNTER = dict(w=12.6, z=(4.3, 6.1), tuck=-1.8)     # tuck = how far it slides in (z) to stand behind the closed shutter
SLOTS = [(-8.95 + i * 1.6, TOP, 5.15) for i in range(6)]    # to the left: Fringe leans on the right end (Shared.Fringe)
SLOT = (1.54, 3.8, 1.4)                              # room for one thing: wide, high, deep
N, PITCH, BAR, THICK = 10, .47, .35, .14             # slats, their height, the bottom bar's, thickness
TRACKZ, DRUM, R = 4.55, 9.75, .78                    # z the slats hang in, height of the drum's axle, radius they wind on
TRAVEL = 4.45                                        # how far the bar goes up


def on_track(s):
    """(y, z) of the point s studs up the shutter's way: straight up to the axle's height, then round the drum."""
    a = max(0, s - DRUM) / R
    return np.array([min(s, DRUM) + R * math.sin(a), TRACKZ - R + R * math.cos(a)])


def slat(i, up):
    """Slat i = 1 (lowest) .. N at up = 0 shut .. 1 open: its top hinge (y, z) and its turn about +X in radians."""
    s = TOP + BAR + i * PITCH + up * TRAVEL
    a, b = on_track(s), on_track(s - PITCH)
    d = a - b
    return a, math.atan2(d[1], d[0])


def drum_turn(up):
    return -up * TRAVEL / R                          # about +X


# ------------------------------------------------------------------------------------------------ the mesh (inside Blender)
LIMIT = dict(body=9900, glass=160, lights=200, wheel=440, slat=20, bar=100, drum=140, counter=280)      # triangles
SIGN = "FLOPPY GOODS"


def stock():
    """{name: (vertices, triangles, colours)} of the game's own meshes that stand on the shelves; a wig comes on its mannequin."""
    import luau_body
    import render_tools as rt
    out = {}
    os.makedirs(rt.OUT, exist_ok=True)
    for name in ("spray", "foam", "leafblower", "airblower", "fan", "masktub", "creamjar", "stripbox"):
        z = np.load(rt.posed(name, {}))
        out[name] = z["P"], z["T"], z["C"]
    raw = {k: d for k, d in zip(("Mannequin", "Wig_long", "Wig_spiky", "Wig_classic", "Fold"), luau_body.dump("""
        for _, n in { "Mannequin", "Wig_long", "Wig_spiky", "Wig_classic", "HotTowel" } do
            local d = load("shared/MeshData").decode(load("shared/meshes/" .. n))
            emit({ P = d.positions, T = d.tris, C = d.colors })
        end""", ["Mannequin", "Wig", "HotTowel"]))}
    mesh = {k: (np.array(d["P"]), np.array(d["T"]) - 1, np.array(d["C"])) for k, d in raw.items()}
    out["Fold"] = mesh.pop("Fold")
    head = mesh.pop("Mannequin")
    for k, m in mesh.items():
        out[k] = tuple(np.concatenate(q) for q in ((m[0], head[0]), (m[1], head[1] + len(m[0])), (m[2], head[2])))
        out[k] = (out[k][0] * [-1, 1, -1], *out[k][1:])      # they face -Z
    return out


def build():
    """{tag: propkit mesh}. body, glass, lights and counter (slid in) are in truck space; the others stand on their own pivot."""
    from mathutils import Vector
    from mathutils.geometry import tessellate_polygon
    from propkit import Geo, PI, arc, darker, lighter, mix
    c = {k: np.array(mk.hex_rgb(h)) / 255 for k, h in PALETTE.items()}
    groove = darker(c["violet"], .45)
    MZ = lambda s, a, b: dict(z=s * (a + b) / 2, d=abs(b - a))
    arch = lambda cx: [(cx + 1.9 * math.cos(a), 1.5 + 1.9 * math.sin(a)) for a in np.linspace(PI + .1, -.1, 11)]

    def swept(g, path, radius, col, seg=8, flat=1.0):
        """A tube along +-Z with its own radius at every point, flattened in x."""
        P, N, T = [], [], []
        for q, r in zip(path, radius):
            for a in np.arange(seg) * 2 * PI / seg:
                n = np.array([math.cos(a), math.sin(a), 0])
                P.append(np.asarray(q) + n * [r * flat, r, 0])
                N.append(n)
        for i in range(len(path) - 1):
            for k in range(seg):
                a, b = i * seg + k, i * seg + (k + 1) % seg
                T += [(a, b, b + seg), (a, b + seg, a + seg)]
        g.add(P, N, T, col)

    def bar_x(g, section, w, cols):
        """A strip along X with a (y, z) section; one colour per corner."""
        S, n = np.asarray(section, float), len(section)
        e = np.roll(S, -1, 0) - S
        out = np.stack([e[:, 1], -e[:, 0]], 1)
        if sum(S[i - 1][0] * S[i][1] - S[i][0] * S[i - 1][1] for i in range(n)) < 0:
            out = -out
        out /= np.linalg.norm(out, axis=1, keepdims=True)
        for i in range(n):
            j = (i + 1) % n
            m = [out[i] if out[i] @ out[k] < .6 else out[i] + out[k] for k in (i - 1, j)]
            P = [(x, *S[k]) for k in (i, j) for x in (-w / 2, w / 2)]
            g.add(P, [(0, *m[0])] * 2 + [(0, *m[1])] * 2, [(0, 1, 3), (0, 3, 2)], np.array([cols[i], cols[i], cols[j], cols[j]]))
        for s in (-1, 1):
            g.add([(s * w / 2, *q) for q in S], [(s, 0, 0)] * n, [(0, k, k + 1) for k in range(1, n - 1)], np.array(cols))

    out = {}
    # ---------------------------------------------------------------- body
    g = Geo()
    low = [(-11.5, FLOOR), *arch(AXLES[0]), *arch(AXLES[1]), (11.3, FLOOR), (11.5, 1.7), (11.5, 5.0), (11.3, 5.75), (10.8, 6.2), (10, 6.4), (5.4, 6.4), (4.9, 6.1), (4.15, 4.8), (3.6, SILL), (-11.5, SILL)]
    g.ext(low, 2 * Z, col=c["violet"], b=.22)
    up = [(-11.42, 4.1), (9.9, 4.1), (9.95, 6.5), (8.95, 11.0), (8.7, 11.6), (8.1, 11.95), (7.4, ROOF), (-10.9, ROOF), (-11.3, 11.85), (-11.42, 11.4)]
    zu, b = Z - .06, .3
    g.ext(up, 2 * zu, col=c["cream"], b=b)
    g.T[-2] = g.T[-2][:0]                                # its +Z face again, with the window cut out
    rim = g.P[-2][:, :2]
    hole = np.array([(WIN[0], SILL + .02), (WIN[1], SILL + .02), (WIN[1], HEAD), (WIN[0], HEAD)])
    flat = np.concatenate([rim, hole])
    g.add(np.c_[flat, np.full(len(flat), zu)], np.tile([0, 0, 1], (len(flat), 1)), tessellate_polygon([[Vector((*p, 0)) for p in L] for L in (rim, hole)]), c["cream"])
    # the shop inside: back, sides, ceiling, floor
    w, h, d = WIN[1] - WIN[0], HEAD - SILL, zu - BACK
    zm, ym = (zu + BACK) / 2, (HEAD + SILL) / 2
    warm = c["honey"]
    g.box(w + .2, h, .1, MID, ym, BACK - .05, warm, b=0)
    for s in (-1, 1):
        g.box(.1, h, d, MID + s * (w / 2 + .05), ym, zm, darker(warm, .08), b=0)
    g.box(w + .2, .1, d, MID, HEAD + .05, zm, darker(warm, .15), b=0)
    g.box(w + .2, .06, d, MID, SILL + .03, zm, darker(c["wood"], .25), b=0)
    # stock on two shelves, left of the seller's head: the game's own things, thinned out, smaller and dimmer than what is for sale
    kit, goods = stock(), []

    def put(name, x, y, size, tris, turn=0.0, tint=None, z=BACK + .72):
        """One of `kit`, `size` studs high, its foot on y."""
        P, T, C = kit[name]
        P = P - (P.min(0) + P.max(0)) / 2
        ca, sa = math.cos(turn), math.sin(turn)
        P = P @ np.array([[ca, 0, -sa], [0, 1, 0], [sa, 0, ca]]) * size / np.ptp(P[:, 1])
        V, F = P, T
        if len(T) > tris:
            V, F, _ = mk.bl_decimate_regions(P, T, np.zeros(len(P), int), [([0], ("count", tris * .4))])
        near = np.array([((P - v) ** 2).sum(1).argmin() for v in V])
        col = C[near] if tint is None else np.tile(tint, (len(V), 1)) * (.55 + .45 * C[near].mean(1, keepdims=True) / C.mean(1).max())
        grey = col.mean(1, keepdims=True)
        goods.append((V + [x, y - V[:, 1].min(), z], mk.smooth_normals(V, F, 1e-3), np.clip((grey + (col - grey) * .85) * .8, 0, 1), F))
    low, high = 6.85, 8.5
    for y in (low, high):
        g.box(w - .1, .14, 1.15, MID, y - .07, BACK + .62, c["wood"], b=.03)
    for wig, x, turn in (("Wig_long", -8.9, .3), ("Wig_spiky", -4.75, -.1), ("Wig_classic", -.7, -.3)):
        put(wig, x, low, 1.35, 620, turn)
    put("masktub", -7.65, low, .62, 330, .5)
    put("creamjar", -6.75, low, .72, 330, .4); put("creamjar", -6.0, low, .72, 330, -.5, z=BACK + .5)
    towels = [("Fold", c[k]) for k in ("cream", "coral", "blue", "cream")]
    for x, k in ((-3.35, 4), (-2.3, 3)):
        for i, (name, col) in enumerate(towels[:k]):
            put(name, x, low + i * .225, .22, 110, PI / 2 + .06 * (i % 2 * 2 - 1), lighter(col, .1))
    put("spray", .75, low, 1.0, 300, 2.4); put("foam", 1.6, low, .95, 300, 2.6)
    put("airblower", -8.8, high, 1.0, 480, 2.3)
    put("spray", -7.7, high, .85, 260, 2.3); put("spray", -7.1, high, .85, 260, 2.8, z=BACK + .5); put("foam", -6.4, high, .85, 260, 2.5)
    put("fan", -5.35, high, 1.05, 420, 2.8)
    for i, col in enumerate(("coral", "cream", "blue")):
        put("Fold", -4.2, high + i * .225, .22, 110, PI / 2 + .06 * (i % 2), lighter(c[col], .1))
    put("leafblower", -2.9, high, 1.0, 420, 2.2)
    put("stripbox", -1.75, high, .5, 200, .3); put("stripbox", -1.7, high + .5, .5, 200, -.2)
    put("creamjar", -.7, high, .72, 330, .5); put("masktub", .4, high, .6, 300, -.4); put("spray", 1.5, high, .85, 260, 2.6)
    # guide rails, end cheeks of the drum
    for s in (-1, 1):
        x = MID + s * (w / 2 - .11)
        g.box(.2, DRUM - SILL, .34, x, (DRUM + SILL) / 2, 4.6, c["iron"], b=.04)
        g.cyl(R + .16, .1, MID + s * (w / 2 - .06), DRUM, TRACKZ - R, c["steel"], seg=12, r=(0, 0, PI / 2), b=.02)
    # valance: eight stripes, each with a round lip
    n, sw = 8, 13.4 / 8
    for i in range(n):
        col = c["coral"] if i % 2 == 0 else lighter(c["cream"], .25)
        x = MID + (i - (n - 1) / 2) * sw
        with g.at(x, 11.6, 4.4, (.36, 0, 0)):
            g.box(sw, .1, 2.05, 0, 0, 1.0, col, b=0)
        g.ext([(sw / 2 * math.cos(a), .5 * math.sin(a)) for a in np.linspace(PI, 2 * PI, 8)], .1, x, 10.9, 6.33, col, b=0)
    # belt line, following the seam up over the cab
    for s in (-1, 1):
        g.tube([(-11.5, SILL, s * Z), (3.6, SILL, s * Z), (4.15, 4.8, s * Z), (4.9, 6.1, s * Z), (5.4, 6.4, s * Z), (10, 6.4, s * Z)], .1, c["brass"], seg=5)
        # door: its gaps, handle; mirror; wheel arches
        g.box(.07, 2.3, .06, 5.45, 5.15, s * Z, groove, b=0)
        g.box(.07, 4.4, .06, 5.4, 8.7, s * zu, darker(c["cream"], .4), b=0)
        g.box(.85, .22, .2, 6.2, 5.65, s * (Z + .1), c["brass"], b=.05)
        g.rod((9.35, 8.0, s * (zu - .05)), (9.6, 8.0, s * (Z + .75)), .07, c["iron"], seg=5)
        g.box(.28, 1.6, .75, 9.65, 7.85, s * (Z + .75), c["plum"], b=.1)
        g.box(.04, 1.3, .52, 9.5, 7.85, s * (Z + .75), c["steel"], b=0)
        for cx in AXLES:
            g.ring(2.03, .17, cx, 1.5, s * Z, c["plum"], seg=10, side=5, a0=-.05, a1=PI + .05)
    for cx in AXLES:                                     # nothing to see through the arches
        g.box(3.75, 2.1, 6.1, cx, 2.35, 0, c["tyre"], b=0)
    # front: gasket, visor, grille, lamp rings, indicators, moustache
    tilt = math.atan2(1.0, 4.5)
    with g.at(9.45, 8.72, 0, (0, 0, tilt)):
        g.box(.12, 3.95, 7.9, .02, 0, 0, c["tyre"], b=.04)
        for s in (-1, 1):
            g.rod((.16, -1.75, s * .5), (.16, .3, s * 2.3), .045, c["tyre"], seg=4)
    g.box(.3, .16, 8.7, 10.0, 6.47, 0, c["tyre"], b=.05)        # the seal between windscreen and bonnet
    g.ext([(8.75, 11.45), (8.95, 10.75), (10.5, 10.35), (10.55, 10.6)], 8.5, col=c["coral"], b=.07)
    g.box(.16, 2.1, 4.0, 11.5, 4.1, 0, c["tyre"], b=.05)
    for y in (3.45, 3.95, 4.45, 4.95):
        g.box(.14, .15, 3.7, 11.6, y, 0, c["brass"], b=.04)
    for s in (-1, 1):
        g.lathe([(1.0, 0), (1.0, .22), (.8, .34), (.68, .2)], 11.48, 4.1, s * 3.1, c["cream"], seg=14, r=(0, 0, -PI / 2), b=.04)
        g.box(.16, .3, .95, 11.42, 5.4, s * 3.1, c["coral"], b=.06)
        t = np.linspace(0, 1, 9)
        swept(g, np.stack([11.72 - .25 * t ** 3, 2.3 - .42 * np.sin(t * 2.7) + 1.15 * t ** 4, s * 4.25 * t], 1), np.append((.34 + .28 * np.sin(np.minimum(t * 3.6, PI)))[:-1] * (1 - t[:-1] ** 3 * .75), .02), c["cream"], flat=.7)
    # back: doors, handles, tail lamps, bumper, plate
    for s in (-1, 1):
        g.box(.1, 9.1, 3.95, -11.5, 6.6, s * 2.05, lighter(c["cream"], .15), b=.04)
        g.box(.16, 1.3, .22, -11.62, 6.2, s * .4, c["brass"], b=.05)
        for y in (3.4, 9.6):
            g.box(.12, .3, .6, -11.58, y, s * 3.8, c["iron"], b=.03)
        g.box(.14, 1.1, .34, -11.52, 3.2, s * 4.2, c["red"], b=.05)
    g.box(.5, .55, 8.7, -11.65, 1.35, 0, c["iron"], b=.1)
    g.box(.08, .62, 1.9, -11.6, 2.35, -2, c["brass"], b=.02)
    # roof: the comb that is the sign, the barber's pole that is the chimney, a hatch
    g.ext([(-6.2, 12.7), (-5.95, 12.4), (5.95, 12.4), (6.2, 12.7), (6.2, 14.05), (-6.2, 14.05)], .42, MID, 0, 2.8, c["coral"], b=.06)
    g.ext([(-5.9, 14.0), (-6.2, 14.0), (-6.2, 15.05), (-5.9, 15.2), (-5.7, 14.0)], .34, MID, 0, 2.8, c["coral"], b=.04)
    g.ext([(5.9, 14.0), (6.2, 14.0), (6.2, 15.05), (5.9, 15.2), (5.7, 14.0)], .34, MID, 0, 2.8, c["coral"], b=.04)
    for k in range(22):
        g.box(.26, 1.12, .26, MID - 5.36 + k * 10.72 / 21, 14.56, 2.8, c["coral"], b=0, top=.55)
    g.text(SIGN, .98, .095, lighter(c["cream"], .4), x=MID, y=13.24, z=3.03, seg=4, fit=11, flat=1)
    for s in (-1, 1):
        g.box(.3, .55, .9, MID + s * 4.2, 12.2, 2.6, c["iron"], b=.05)
        g.rod((MID + s * 4.2, 12, 1.2), (MID + s * 4.2, 13.6, 2.6), .08, c["iron"], seg=4)
    for i in range(8):
        g.cyl(.42, .3, 5.6, 12.1 + i * .3, -2.6, c[("cream", "red", "cream", "blue")[i % 4]], seg=10, b=0)
    g.cyl(.56, .22, 5.6, 12.02, -2.6, c["brass"], seg=10)
    g.lathe([(.56, 0), (.56, .2), (.4, .34), (.3, .2)], 5.6, 14.45, -2.6, c["brass"], seg=10)
    g.box(3, .28, 2.4, 0, 12.1, -1.6, lighter(c["cream"], .2), b=.1)
    # far side: open scissors on a coral disc; a patch from some earlier life
    zf = -zu
    g.disc(2.5, .1, MID, 8.3, zf, c["coral"], seg=24)
    for s in (-1, 1):
        with g.at(MID, 8.25, zf - .1, (0, 0, s * .4)):
            g.ext([(-.2, -.6), (.2, -.6), (.24, 1.1), (s * .12, 2.05), (-.24, 1.1)], .1, z=s * .03, col=c["cream"], b=.02)
            g.ring(.42, .13, 0, -1.02, 0, c["cream"], seg=10, side=5)
    g.disc(.16, .16, MID, 8.2, zf - .16, c["brass"], seg=8)
    g.box(2.3, 1.5, .06, 2.4, 9.9, zf, mix(c["cream"], c["steel"], .55), b=.02, r=(0, 0, .05))
    for x, y in ((1.45, 9.25), (3.4, 9.35), (1.4, 10.45), (3.3, 10.55)):
        g.disc(.08, .1, x, y, zf - .03, c["iron"], seg=6, b=0)
    body = g.finish(floor=True, ao=.45, levels=10)
    dust = np.clip((2.7 - body["P"][:, 1]) / 1.6, 0, 1)[:, None] * .3        # road dirt along the skirt
    body["C"] = body["C"] * (1 - dust) + np.array([.54, .47, .42]) * dust
    p = body["P"]                                        # inside it is lit: less of the baked shade there
    room = (abs(p[:, 0] - MID) < w / 2 + .12) & (p[:, 1] > SILL + .02) & (p[:, 1] < HEAD + .12) & (p[:, 2] > BACK - .02) & (p[:, 2] < zu - .5)
    body["C"][room] = np.clip(body["C"][room] * 1.45, 0, 1)
    for P, N, C, T in goods:                             # (shaded where they come from)
        body = dict(body, P=np.r_[body["P"], P], N=np.r_[body["N"], N], C=np.r_[body["C"], C], T=np.r_[body["T"], T + len(body["P"])])
    out["body"] = body
    # ---------------------------------------------------------------- glass, lights
    g = Geo()
    sky = lighter(c["glass"], .22)
    for s in (-1, 1):
        z = s * (zu + .02)
        g.ext([(5.75, 6.95), (9.35, 6.95), (8.6, 10.55), (5.75, 10.55)], .1, z=z, col=c["glass"], b=.03)
        g.ext([(6.3, 7.4), (6.8, 7.4), (8.2, 10.2), (7.7, 10.2)], .02, z=z + s * .055, col=sky, b=0)
    with g.at(9.45, 8.72, 0, (0, 0, tilt)):
        g.box(.1, 3.6, 7.5, .08, 0, 0, c["glass"], b=.03)
        for z, k in ((-2.2, .5), (-1.4, .2)):
            with g.at(.14, 0, z, (0, PI / 2, 0)):
                g.ext([(-.6 - k, -1.5), (-.6, -1.5), (.6, 1.5), (.6 - k, 1.5)], .02, col=sky, b=0)
    out["glass"] = g.finish(ao=.1, step=None)
    g = Geo()
    for s in (-1, 1):
        g.lathe([(.78, .1), (.6, .3), (.32, .42), (0, .46)], 11.48, 4.1, s * 3.1, c["light"], "glow", 14, (0, 0, -PI / 2))
    g.box(10.5, .16, .4, MID, HEAD - .1, 2.2, c["light"], "glow", b=.04)
    out["lights"] = g.finish(ao=0, step=None)
    # ---------------------------------------------------------------- the pieces that move
    g = Geo()
    with g.at(r=(PI / 2, 0, 0)):                         # +Y of the lathe = +Z, the side to show
        g.lathe([(.95, -.55), (1.34, -.55), (1.5, -.38), (1.5, .38), (1.34, .55), (.98, .55), (.94, .42)], col=c["tyre"], seg=16, b=0)
        g.lathe([(.98, .44), (.86, .5), (.45, .42), (0, .42)], col=c["cream"], seg=12)
        g.lathe([(.32, .4), (.32, .56), (0, .64)], col=c["brass"], seg=8, b=0)
        for a in np.arange(5) * 2 * PI / 5:
            g.cyl(.14, .12, .64 * math.cos(a), .49, .64 * math.sin(a), c["coral"], seg=5, b=0)
        g.cyl(.95, .1, 0, -.46, 0, c["iron"], seg=10, b=0)
    out["wheel"] = g.finish(ao=.35, step=None)
    g = Geo()                                            # its lower lip hangs over the next slat: no light between them
    s, dk = c["steel"], darker(c["steel"], .4)
    bar_x(g, [(0, -.05), (0, .0), (-.11, .07), (-.35, .07), (-PITCH - .03, .03), (-PITCH + .01, -.05)], SLATW, [dk, dk, lighter(s, .25), s, dk, dk])
    out["slat"] = g.finish(ao=0, step=None)
    g = Geo()
    g.box(SLATW, BAR - .06, .26, 0, BAR / 2 + .03, 0, c["iron"], b=.05)
    g.box(SLATW, .09, .18, 0, .045, 0, c["tyre"], b=0)
    g.box(1.7, .13, .14, 0, .2, .27, c["brass"], b=0)
    for x in (-.7, .7):
        g.box(.14, .13, .2, x, .2, .18, c["brass"], b=0)
    out["bar"] = g.finish(ao=.25, step=None)
    g = Geo()
    with g.at(r=(0, 0, PI / 2)):
        g.cyl(.55, SLATW - .1, col=c["iron"], seg=10, b=0)
        for y in (-1, 1):
            g.cyl(.66, .12, 0, y * (SLATW / 2 - .14), 0, c["brass"], seg=10, b=0)
    g.box(SLATW - .5, .12, .2, 0, .56, 0, c["coral"], b=0)
    out["drum"] = g.finish(ao=.15, step=None)
    g = Geo()                                            # as if slid out, then moved in
    (z0, z1), cw = COUNTER["z"], COUNTER["w"]
    g.box(cw, TOP - 4.72, z1 - z0, MID, (TOP + 4.72) / 2, (z0 + z1) / 2, c["wood"], b=.04)
    for i in range(12):                                  # edge striped like the valance
        g.box(cw / 12, .62, .14, MID + (i - 5.5) * cw / 12, 4.83, z1 + .05, c["coral"] if i % 2 == 0 else lighter(c["cream"], .25), b=0)
    for x, y, z in SLOTS:
        g.box(SLOT[0], .07, SLOT[2], x, y + .015, z, lighter(c["cream"], .1), b=0)
    counter = g.finish(ao=.3, step=None)
    counter["P"][:, 2] += COUNTER["tuck"]
    out["counter"] = counter
    return out


SLATW = 12.7


def check(m):
    """What the drawings promise about the shutter and the counter."""
    for k, v in m.items():
        assert len(v["T"]) <= LIMIT[k], (k, len(v["T"]), LIMIT[k])
    a = (TOP + BAR + N * PITCH + TRAVEL - DRUM) / R
    assert a < 2 * math.pi, "the shutter would wind over itself"
    assert abs(m["wheel"]["P"][:, 1].min() + WHEEL["r"]) < .01
    inner = WIN[1] - WIN[0] - 2 * .21
    assert np.ptp(m["counter"]["P"][:, 0]) < inner + .4 and COUNTER["w"] <= inner + .01, "the counter catches on the rails"
    assert m["counter"]["P"][:, 2].max() < TRACKZ - .09, "the counter slid in reaches the shutter"
    for up in np.linspace(0, 1, 41):
        for i in range(1, N + 1):
            (y, z), t = slat(i, up)
            q = m["slat"]["P"][:, 1:]
            y, z = y + q[:, 0] * math.cos(t) - q[:, 1] * math.sin(t), z + q[:, 0] * math.sin(t) + q[:, 1] * math.cos(t)
            assert y.max() < HEAD and z.max() < TRACKZ + .1 and z.min() > BACK + 1.4, ("slat", i, up)
            if up == 1:
                assert y.min() > TOP + SLOT[1], "a wound slat hangs into the goods"


def save(m):
    from build_seating import save as write           # same data, same writer
    import build_seating
    lua = lambda v: "{ " + ", ".join(("true" if a else "false") if isinstance(a, bool) else "%g" % round(a, 4) for a in v) + " }"
    rows = lambda L: "{ " + ", ".join(lua(v) for v in L) + " }"
    fields = "".join("\t%s = %s,\n" % kv for kv in (
        ("slots", rows(SLOTS)), ("slot", lua(SLOT)), ("counterOut", "%g" % -COUNTER["tuck"]),
        ("wheels", rows([(x, WHEEL["r"], s * TRACK, s < 0) for x in AXLES for s in (1, -1)])), ("wheelRadius", "%g" % WHEEL["r"]),
        ("shutter", "{ count = %d, pitch = %g, radius = %g, top = %g, bottom = %g, x = %g, z = %g, bar = %g, travel = %g }" % (N, PITCH, R, DRUM, TOP, MID, TRACKZ, BAR, TRAVEL)),
        ("seller", lua((1.9, 7.4, 4.75))), ("lamp", lua((MID, HEAD - .3, 2.2))), ("horn", lua((11.8, 3.2, 0))), ("exhaust", lua((5.6, 14.9, -2.6)))))
    every = np.unique(np.round(np.concatenate([v["C"] for v in m.values()]) * 255), axis=0)      # MeshData takes 256 colours: the most different ones
    keep, far = [every[0]], ((every - every[0]) ** 2).sum(1)
    while len(keep) < min(250, len(every)):
        keep.append(every[far.argmax()]); far = np.minimum(far, ((every - keep[-1]) ** 2).sum(1))
    for v in m.values():
        v["C"] = np.array(keep)[((v["C"][:, None] * 255 - np.array(keep)[None]) ** 2).sum(2).argmin(1)] / 255
    real = mk.write_luau
    mk.write_luau = lambda path, name, d, note: real(path, name, d, "supply_truck.py", fields=fields)
    try:
        write("SupplyTruck", m)
    finally:
        mk.write_luau = real


if __name__ == "__main__":
    made = build()
    for k, v in made.items():
        print("PIECE %-8s %5d triangles  %s .. %s" % (k, len(v["T"]), v["P"].min(0).round(2), v["P"].max(0).round(2)))
    check(made)
    copies = dict(wheel=4, slat=N)
    print("DRAWN", sum(len(v["T"]) * copies.get(k, 1) for k, v in made.items()), "triangles in", sum(copies.get(k, 1) for k in made), "parts")
    save(made)
