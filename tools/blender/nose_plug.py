"""The golden nose plug (Nose Plugs, design/ui/noseplugs_b): src/shared/meshes/NosePlug.luau. The game puts one in each nostril.

    blender -b --factory-startup -P tools/blender/nose_plug.py

y = 0 is the edge of the nostril, +Y up the nose: the dome and most of the stem are out of sight, the flange stays outside. In studs, for the
nostril of the base head; client/PlugsWear sizes it to the customer's.
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh
import numpy as np
import gum
import meshkit as mk

GOLD, LIGHT, SHADE, DEEP = (np.array(mk.hex_rgb(h)) / 255 for h in ("#FFC83D", "#FFE99A", "#E89A1C", "#B9690F"))
SIDES = 16
# (y, radius, how deep in a groove): from the middle of the flange's outside up to the tip of the dome
PROFILE = [(-.076, 0, 0), (-.076, .040, 0), (-.074, .052, 0), (-.067, .058, 0), (-.060, .058, 0), (-.053, .052, .3), (-.050, .045, 1),
           (-.046, .045, .2), (-.036, .045, 0), (-.032, .040, 1), (-.025, .040, 1), (-.021, .045, 0), (-.004, .046, 0), (.030, .048, 0),
           (.050, .043, 0), (.066, .031, 0), (.075, .015, 0), (.077, 0, 0)]


def plug():
    bm = bmesh.new()
    line = [bm.verts.new((r, y, 0)) for y, r, _ in PROFILE]
    edges = [bm.edges.new(pair) for pair in zip(line, line[1:])]
    bmesh.ops.spin(bm, geom=line + edges, cent=(0, 0, 0), axis=(0, 1, 0), angle=2 * math.pi, steps=SIDES, use_merge=True)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    bm.verts.index_update()
    assert all(len(e.link_faces) == 2 for e in bm.edges), "hole in the plug"
    P, N = (np.array([getattr(v, k)[:] for v in bm.verts]) for k in ("co", "normal"))
    T = np.array([[v.index for v in f.verts] for f in bm.faces])
    groove = np.array([g for *_, g in PROFILE])[np.argmin(np.abs(P[:, 1:2] - [y for y, *_ in PROFILE]), 1)][:, None]
    glow = np.clip((N @ mk.v(-.45, .35, -.82) - .55) / .4, 0, 1)[:, None]      # lit from the upper left, as on the sheet
    dark = np.clip((N @ mk.v(.6, -.35, .5) - .1) / .8, 0, 1)[:, None]
    C = GOLD + (SHADE - GOLD) * dark + (0.5 * (SHADE - GOLD)) * np.clip(-N[:, 1:2] - .6, 0, .4) / .4 + (LIGHT - GOLD) * glow * .8
    return P, N, C + (DEEP - C) * groove * .75, T


if __name__ == "__main__":
    gum.save("NosePlug", [("gold", *plug())], "nose_plug.py")
