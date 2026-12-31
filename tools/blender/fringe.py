"""Fringe, who sells from the supply truck: a person but for the hair (that is Wig_curly) -> src/shared/meshes/FringeData.luau.

    blender -b --factory-startup --python-exit-code 1 -P tools/blender/fringe.py

Drawn first: design/art/truck/10_fringe_sheet.png. Each piece stands on the origin Shared.Fringe.pieces places; Sleeve and Fore are
1 stud long along Z (-Z = the hand's end) and get stretched. The hands are the player's own glove (HandData) with fewer triangles.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import meshkit as mk
import hand_rig
from propkit import Geo, PI, darker, lighter, smooth_path
from build_seating import color, save as write

BROW, SKIN, WHITE, INK, GLOVE, CUFF, SHIRT, CORAL = map(color, ("5A3E16", "E8AE80", "FFFFFF", "2A2140", "23B5A6", "FBF1DC", "7B5BD6", "FF7A59"))
LIMIT = dict(Torso=1900, Head=1100, Eye=310, Pupil=330, Lid=320, Brow=200, Smirk=380, Sleeve=440, Fore=200, HandR=1700, HandL=1700)


def stroke(g, pts, radii, col, seg=7, flat=1.0):
    """A soft stroke in the XY plane bulging to +Z, its own radius at every point."""
    P = smooth_path(np.array(pts, float), 3)
    r = np.interp(np.linspace(0, 1, len(P)), np.linspace(0, 1, len(radii)), radii)
    t = np.gradient(P, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True)
    side = np.cross([0, 0, 1], t); side /= np.linalg.norm(side, axis=1, keepdims=True)
    up = np.cross(t, side)
    a = np.arange(seg) * 2 * PI / seg
    N = side[:, None] * np.cos(a)[None, :, None] + up[:, None] * np.sin(a)[None, :, None]
    V = P[:, None] + (side[:, None] * np.cos(a)[None, :, None] + up[:, None] * np.sin(a)[None, :, None] * flat) * r[:, None, None]
    n = len(P); T = []
    for i in range(n - 1):
        for k in range(seg):
            b, c = i * seg + k, i * seg + (k + 1) % seg
            T += [(b, c, c + seg), (b, c + seg, b + seg)]
    V, N = V.reshape(-1, 3), N.reshape(-1, 3)
    for e, s in ((0, -1), (n - 1, 1)):                       # a point on each end
        V, N = np.r_[V, [P[e] + t[e] * s * r[e] * .7]], np.r_[N, [t[e] * s]]
        T += [(e * seg + k, e * seg + (k + 1) % seg, len(V) - 1) for k in range(seg)]
    g.add(V, N, T, col)


def blend(parts):
    """One field out of [(field, how softly it joins the ones before)]."""
    f = parts[0][0]
    for g, k in parts[1:]:
        f = (lambda a, b, k: lambda p: mk.smin(a(p), b(p), k))(f, g, k)
    return f


def solid(g, f, lo, hi, count, paint):
    V, Q = mk.surface_nets(f, lo, hi, .05)
    T = mk.quads_to_tris(Q, V, f)
    V, T, _ = mk.bl_decimate_regions(V, T, np.zeros(len(V), int), [([0], ("count", count))])
    V = mk.project(f, V, 3)
    g.add(V, mk.normals_of(f, V), T, paint(V))


def band(g, f, pts, half, col, lift=.012, across=3):
    """A strip of cloth lying on f along pts."""
    P = smooth_path(np.array(pts, float), 3)
    t = np.gradient(P, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True)
    side = np.cross(t, mk.normals_of(f, mk.project(f, P, 6))); side /= np.linalg.norm(side, axis=1, keepdims=True)
    V = mk.project(f, np.concatenate([P + side * half * w for w in np.linspace(-1, 1, across)]), 6)
    N, n, T = mk.normals_of(f, V), len(P), []
    for a in range(across - 1):
        for i in range(n - 1):
            q = a * n + i
            T += [(q, q + 1, q + n + 1), (q, q + n + 1, q + n)]
    g.add(V + N * lift, N, T, col)


def hand(left):
    """The glove, welded and thinned out; weights and colours come from the nearest vertex of the real one."""
    m = hand_rig.glove()
    P, inv = np.unique(np.round(m["P"], 4), axis=0, return_inverse=True)
    T = inv.ravel()[m["T"]]
    T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
    tag = np.zeros(len(P), int); tag[inv.ravel()] = m["tag"]
    V, F, _ = mk.bl_decimate_regions(P, T, tag, [([0], ("count", 560)), ([1], ("count", 230))])
    near = np.array([((m["P"] - v) ** 2).sum(1).argmin() for v in V])
    W = np.zeros((len(V), len(m["bones"])))
    for k in range(4):
        np.add.at(W, (np.arange(len(V)), m["ids"][near, k]), m["w"][near, k])
    base = np.where(m["tag"][near][:, None] == 0, GLOVE, CUFF)
    light = m["C"][near].mean(1); top = np.array([np.percentile(m["C"][m["tag"] == t].mean(1), 90) for t in (0, 1)])[m["tag"][near]]
    C = base * np.round(np.clip(light / top, .7, 1) * 12)[:, None] / 12
    N = mk.smooth_normals(V, F)
    if left:
        V, N, F = V * [-1, 1, 1], N * [-1, 1, 1], F[:, [0, 2, 1]]
    return dict(P=V, N=N, C=C, T=F), W


def build():
    out = {}
    g = Geo()                                                # leaning: y runs up the spine, the counter hides it from about y -.8 down
    body = blend([(mk.ellipsoid((0, .05, -.02), (.86, .85, .46)), 0), (mk.ellipsoid((0, -.55, .06), (.84, .8, .54)), .3), (mk.capsule((-.62, .42, 0), (.62, .42, 0), .3), .22),
                  (mk.ellipsoid((0, -1.1, 0), (.78, .5, .46)), .2)])
    solid(g, body, (-1.15, -1.75, -.75), (1.15, 1.1, .8), 460, lambda V: np.tile(SHIRT, (len(V), 1)))
    for s in (-1, 1):                                        # the bowling stripes, the placket between them
        band(g, body, [(s * .47, y, .6) for y in (.62, .3, 0, -.4, -.8, -1.1)], .1, CUFF)
    band(g, body, [(0, y, .6) for y in (.5, .2, -.1, -.5, -1)], .045, darker(SHIRT, .2))
    for y in (.3, 0, -.3, -.6):
        q = mk.project(body, np.array([[0, y, .6]]), 6)[0]
        g.ball(.1, .1, .06, 0, y, q[2] + .02, CORAL, n=2)
    g.tube([(0, .55, 0), (0, 1.15, .0)], .24, SKIN, seg=12)
    ring = [(.33 * np.cos(a), .76 - .1 * np.sin(a), .3 * np.sin(a) - .02) for a in np.linspace(-PI * 1.4, PI * .4, 13)]
    g.tube(ring, .075, CUFF, seg=6)
    for s in (-1, 1):                                        # the open collar's points
        g.box(.2, .36, .06, s * .2, .55, .4, CUFF, b=.025, r=(-.35, s * .3, s * .5))
    band(g, body, [(0, .72, .3), (0, .6, .4), (0, .44, .5)], .1, SKIN, lift=.016)
    out["Torso"] = g
    g = Geo()                                                # the wig sits on it (Fringe.HAIR); no ears, the curls are there
    head = blend([(mk.ellipsoid((0, .1, -.05), (.66, .64, .67)), 0), (mk.ellipsoid((0, -.3, .1), (.45, .43, .46)), .3), (mk.sphere((0, -.58, .32), .15), .2),
                  (mk.capsule((0, .1, .62), (0, -.1, .74), .06, .115), .07)]
                 + [(mk.sphere((s * .33, -.2, .36), .2), .16) for s in (-1, 1)])

    def face(V):
        rosy = sum(np.exp(-(((V - [s * .36, -.2, .5]) / [.16, .12, .3]) ** 2).sum(1)) for s in (-1, 1)) + np.exp(-(((V - [0, -.1, .82]) / .13) ** 2).sum(1))
        return SKIN + (color("DE7660") - SKIN) * np.round(np.clip(rosy, 0, 1) * 6)[:, None] / 6 * .6
    solid(g, head, (-.85, -.95, -.9), (.85, .9, 1.0), 420, face)
    out["Head"] = g
    eye = .25 / .36                                          # Fringe.EYE; the pieces below are drawn for a bigger one
    g = Geo(); g.ball(.5, n=5, col=WHITE); out["Eye"] = g
    g = Geo()
    with g.at(s=eye):
        g.ball(.4, .4, .12, col=INK, n=4); g.ball(.12, .12, .05, .065, .075, .048, WHITE, n=2)
    out["Pupil"] = g
    g = Geo()                                                # half a shell, open below; its lower edge is the lash line
    ring = [(.425 * np.cos(a), .425 * np.sin(a)) for a in np.linspace(0, PI / 2, 7)]
    with g.at(s=eye):
        g.lathe([(.385, -.012), (.43, -.012), (.436, .03)], col=INK, seg=18, b=0)
        g.lathe([(.43, .02)] + ring[1:], col=darker(SKIN, .1), seg=18, b=0)
    out["Lid"] = g
    g = Geo(); stroke(g, [(-.24, -.05, -.07), (-.12, .03, 0), (0, .05, .02), (.12, .03, 0), (.24, -.05, -.07)], (.035, .065, .075, .065, .035), BROW, flat=.8); out["Brow"] = g
    g = Geo()                                                # one corner up, with a dimple; it lies on the face
    lie = lambda P: (mk.project(head, np.array(P, float) + [.05, -.36, .6], 6) - [.05, -.36, .6] + [0, 0, .004]).tolist()
    stroke(g, lie([(u * .24, .1 * u * u + .07 * u, 0) for u in np.linspace(-1, 1, 7)]), (.012, .024, .028, .028, .026, .022, .016), INK, flat=.7)
    stroke(g, lie([(.235, .235, 0), (.275, .175, 0), (.265, .115, 0)]), (.01, .017, .01), INK, flat=.7); out["Smirk"] = g
    g = Geo()                                                # a short sleeve with a hem, the bare elbow at -Z
    g.lathe([(0, -.68), (.18, -.655), (.28, -.58), (.305, -.48), (.31, -.2), (.325, .02)], col=SHIRT, seg=14, r=(-PI / 2, 0, 0), b=0)
    g.lathe([(.325, .0), (.345, .01), (.35, .12), (.33, .14), (.15, .13)], col=CUFF, seg=14, r=(-PI / 2, 0, 0), b=.01)
    g.lathe([(.175, .08), (.165, .4), (.17, .5), (.15, .57), (.09, .615), (0, .63)], col=SKIN, seg=12, r=(-PI / 2, 0, 0), b=0); out["Sleeve"] = g
    g = Geo()
    g.lathe([(0, -.68), (.09, -.665), (.15, -.61), (.17, -.52), (.165, -.1), (.145, .5), (0, .55)], col=SKIN, seg=12, r=(-PI / 2, 0, 0), b=0); out["Fore"] = g
    return {k: v.finish(ao=.15, step=None) for k, v in out.items()}


def main():
    made = build(); weights = [np.zeros((sum(len(v["P"]) for v in made.values()), 30))]
    weights[0][:, 0] = 1
    names = hand_rig.glove()["bones"]
    bones = []
    for k, (tag, left) in enumerate((("HandR", False), ("HandL", True))):
        made[tag], w = hand(left)
        W = np.zeros((len(w), 30)); W[:, 15 * k:15 * k + 15] = w; weights.append(W)
        pre = "RL"[k] + "_"
        bones += [(pre + b, pre + hand_rig.PARENT[b] if hand_rig.PARENT[b] else None, hand_rig.HEAD[b] * ([-1, 1, 1] if left else 1)) for b in names]
    assert len(bones) == 30
    for k, v in made.items():
        print("PIECE %-7s %5d triangles  %s .. %s" % (k, len(v["T"]), v["P"].min(0).round(2), v["P"].max(0).round(2)))
        assert len(v["T"]) <= LIMIT[k], k
    real = mk.write_luau
    mk.write_luau = lambda path, name, d, note: real(path, name, d, "fringe.py")
    write("FringeData", made, bones, lambda p: np.concatenate(weights))


if __name__ == "__main__":
    main()
