"""Build the fixed Stamp pieces in Blender 4.4, one body per catalogue entry.

    python tools/blender/decor_plates.py --draw
    blender -b --factory-startup --python-exit-code 1 -P tools/blender/build_decor_05_07.py
    python tools/blender/render_decor_05_07.py

The illustrated plans give the measurements. Here we turn the profiles, sweep stems and
brackets, crease the leaves and inlay the artwork. Blender triangulates the model and
computes split normals. The optional -- save flag keeps the editable scene under _out.
"""

import json
import sys
from math import pi, radians, tau
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import meshkit

OUT = HERE.parents[1] / "src/shared/meshes/decor"
DRAFT = json.loads((HERE / "_out/decor_05_07.json").read_text(encoding="utf8"))


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def circle(n):
    t = np.arange(n) * tau / n
    return np.column_stack([np.cos(t), np.sin(t)])


def rot(a):
    if not np.isscalar(a):
        return np.array(a)
    c, s = np.cos(radians(a)), np.sin(radians(a))
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def rgb(key):
    return np.array(list(bytes.fromhex(DRAFT["colors"].get(key, key))), float)


def tint(c, t):
    if isinstance(c, list):
        return rgb(c[0]) * (1 - t) + rgb(c[1]) * t
    return np.broadcast_to(rgb(c), (*t.shape[:-1], 3))


def rounded(w, h, r, steps=2):
    # Straight edges between corner arcs, traversed counterclockwise.
    z = np.linspace(0, pi / 2, steps) + np.arange(4)[:, None] * pi / 2
    anchor = np.array([(1, 1), (-1, 1), (-1, -1), (1, -1)]) * [w / 2 - r, h / 2 - r]
    return np.repeat(anchor, steps, axis=0) + r * np.stack((np.cos(z), np.sin(z)), 2).reshape(-1, 2)


class Model:
    def __init__(self, row):
        self.row = row
        self.item = row["id"]
        self.points, self.normals, self.colors, self.faces = [], [], [], []
        self.card = []  # Polygons, in ink order, for the print's single planar surface.

    def vertices(self, p, col, ns=None):
        start = len(self.points)
        self.points.extend(p)
        self.colors.extend(np.broadcast_to(col, np.shape(p)))
        self.normals.extend(ns if ns is not None else np.zeros_like(p))
        return list(range(start, len(self.points)))

    def loft(self, q, c, origin, a=0, *, reverse=False, caps=(True, True), normals=None, paint=None, close=False):
        """Skin a sequence of sections. Collapse poles and wrap the last torus section."""
        q, R = np.asarray(q, float), rot(a)
        if paint is None:
            v = q[..., 1:2]
            paint = tint(c, (v - v.min()) / max(1e-8, np.ptp(v)))
        sections = []
        for k, p in enumerate(q @ R.T + origin):
            pole = np.ptp(p, axis=0).max() < 1e-6
            n = 1 if pole else len(p)
            ids = self.vertices(p[:n], paint[k, :n], normals[k, :n] @ R.T if normals is not None else None)
            sections.append(ids * len(p) if pole else ids)
        faces = []
        for ring1, ring2 in zip(sections, sections[1:] + sections[: int(close)]):
            for j in range(len(ring1)):
                faces.append(list(dict.fromkeys([ring1[j - 1], ring1[j], ring2[j], ring2[j - 1]])))
        for enabled, ring in zip(caps, (sections[0][::-1], sections[-1])):
            if enabled and ring[0] != ring[1]:
                # Independent vertices give the cap a flat normal, including on a smooth cylinder.
                faces.append(self.vertices([self.points[i] for i in ring], [self.colors[i] for i in ring]))
        self.faces.extend(f[::-1] if reverse else f for f in faces)

    def lathe(self, c, x, y, z, profile, n=16, a=0, *, caps=(True, True), flat=False):
        prof = np.array(profile)
        if prof[-1, 0] == 0 and prof[-2, 1] == prof[-1, 1]:
            prof = prof[:-1]
        q = np.empty((len(prof), n, 3))
        q[..., (0, 2)] = prof[:, :1, None] * circle(n)
        q[..., 1] = prof[:, 1:2]
        if flat:
            ns = None
        else:
            slope = unit(np.gradient(prof, axis=0))
            ns = np.empty_like(q)
            ns[..., (0, 2)] = slope[:, 1:, None] * circle(n)
            ns[..., 1] = -slope[:, :1]
        self.loft(q, c, (x, y, z), a, reverse=True, caps=caps, normals=ns)

    def pot(self, c, x, y, z, r1, r2, h, n=20, a=0):
        # Palm internodes overlap at the heel. Crystal drops have six flat facets.
        if self.item in ("waiting_palm", "honeymoon_isle") and a:
            n, bevel = 8, 0
        elif self.item == "desert_deputy" and a:
            n, bevel = 12, 0.65 if r1 > 20 else 0
        elif self.item == "crystal_rain":
            n, bevel = (6 if r1 < 1 else 10), 0
        else:
            n = 16 if max(r1, r2) >= 16 else 10
            bevel = min(0.12 * min(r1, r2), 0.21 * h, 1.25) if max(r1, r2) > 9 else 0
        profile = [(r1, 0), (r2, h)]
        if bevel:
            profile = [(r1 - bevel, 0), (r1, bevel), (r2, h - bevel), (r2 - bevel, h)]
        self.lathe(c, x, y, z, profile, n, a, flat=r1 < 1)

    def oval(self, c, x, y, z, w, h, d, a=0, n=20):
        if self.printing:
            if self.item == "bubble_school" and z < 14:  # hidden fin and far eye
                return
            n = 28 if w >= 18 else 16 if w >= 5 else 10
            self.ink(c, circle(n) * [w / 2, h / 2] @ rot(a)[:2, :2].T + [x, y])
            return
        n, levels = (14, 8) if w >= 32 else (10, 6)
        if self.item in ("sunny_shelf", "desert_deputy", "prickle_pal") and c in ("lemon", "pink", "fuchsia"):
            # Radial topology preserves the rounded front of each little petal.
            q = np.zeros((3, 12, 3))
            q[0, :, 2], q[2, :, 2] = -1, 1
            q[1, :, :2] = circle(12)
            axes = np.array([w, h, d]) / 2
            self.loft(q * axes, c, (x, y, z), a, normals=unit(q / axes))
            return
        elif w <= 7:
            n, levels = 5, 3
        elif w < 14:
            n, levels = 8, 4
        elif w <= 14 or self.item == "crystal_rain":
            n, levels = 8, 5
        if self.item == "prickle_pal" and c == "leaf" and w == 12:
            n, levels = 10, 6
        if self.item in ("button_cap", "mushroom_mug") and c == "cream":
            n, levels = 10, 4
        if self.item == "honeymoon_isle" and w == 14:
            n, levels = 7, 4
        t = np.linspace(-pi / 2, pi / 2, levels + 1)[:, None]
        q = np.empty((levels + 1, n, 3))
        q[..., (0, 2)] = circle(n) * np.cos(t[..., None])
        q[..., 1] = np.sin(t)
        axes = np.array([w, h, d]) / 2
        ns = unit(q / axes)
        if self.light:
            # Diffuse opal glass. Lift the light-facing normals and warm the lower
            # hemisphere. This remains one opaque body without an extra light.
            ns = unit(ns + [0, 0.74, 0])
            if c[0] == "FFD365":
                c = ["FFED84", "FFFFDE"]
            elif c[0] == "pool":
                c = ["50E4FF", "AEFFFF"]
            elif c[0] == "coral":
                c = ["FF946F", "FFF1E7"]
        self.loft(q * axes, c, (x, y, z), a, reverse=True, normals=ns)

    def disc(self, c, x, y, z, r, d=3, n=20):
        if self.printing:
            self.ink(c, circle(36 if r >= 15 else 20 if r >= 5 else 10) * r + [x, y])
        else:
            n = 24 if r > 15 else 14 if r > 7 else 10
            self.lathe(c, x, y, z - d / 2, [(r, 0), (r, d)], n, [[1, 0, 0], [0, 0, -1], [0, 1, 0]])

    def ring(self, c, x, y, z, r, t=2, n=36, a=0):
        p = circle(26 if self.item == "double_orbit" else 32)
        s = circle(6 if self.item == "double_orbit" else 8)
        ns = np.empty((len(p), len(s), 3))
        ns[..., :2] = p[:, None, :] * s[None, :, :1]
        ns[..., 2] = s[:, 1]
        q = np.column_stack((p * r, np.zeros(len(p))))[:, None, :] + ns * t
        self.loft(q, c, (x, y, z), a, reverse=True, normals=ns, caps=(False, False), close=True)

    def path(self, c, pts, r):
        """Transport one circular section along a bent stem, cord or arm."""
        if self.printing:
            for p, q in zip(pts, pts[1:]):
                self.rod(c, p, q, r)
            for p in pts[1:-1]:
                self.disc(c, *p, r)
            return
        p = np.array(pts, float)
        direction = unit(np.diff(p, axis=0))
        axes = np.vstack((direction[0], unit(direction[1:] + direction[:-1]), direction[-1]))
        side = np.eye(3)[np.argmin(abs(axes[0]))]
        ns = []
        for axis in axes:
            side = unit(side - axis * np.dot(axis, side))
            ns.append(circle(8 if r >= 4 else 5) @ np.stack((side, np.cross(axis, side))))
        ns = np.array(ns)
        self.loft(p[:, None, :] + r * ns, c, (0, 0, 0), normals=ns)

    def rod(self, c, p, q, r):
        if self.printing:
            x, y = unit(np.subtract(q, p)[:2])
            off = np.array([-y, x]) * r
            self.ink(c, np.array([p, q, q, p])[:, :2] + [-off, -off, off, off])
        elif c not in ("lemon", "fuchsia", "pink"):  # flower petals overlap the disc
            self.path(c, [p, q], r)

    def solid(self, rings, c, origin, rotation=0):
        q = np.array(rings)
        if self.printing:
            self.ink(c, q[0, :, :2] + origin[:2])
            return
        if self.row["category"] == "plants":
            # Each leaf has a real underside and a ridge. Close it with pointed ends.
            q[[0, -1]] = q[[0, -1]].mean(axis=1, keepdims=True)
        elif self.light:
            c = ["FFD237", "FFFFAA"]
        self.loft(q, c, origin, rotation)

    def box(self, c, x, y, z, w, h, d, a=0, cut=0.09):
        r = min(w, h) * cut
        path = rounded(w, h, r, 4 if cut > 0.1 else 2)
        if self.printing and z != 36:
            self.ink(c, path @ rot(a)[:2, :2].T + [x, y])
            return
        if self.row["category"] == "prints" and z < 0:
            # Thin fibreboard insert and hanging tab.
            rect = np.array([[-1, -1], [1, -1], [1, 1], [-1, 1]]) * [w / 2, h / 2]
            self.loft([np.column_stack((rect, np.full(4, t))) for t in (-d / 2, d / 2)], c, (x, y, z), a)
            return
        if self.printing:  # tape must continue over the top corners
            z, d = 4.4, 0.8
        board = self.row["category"] == "prints" and z == 3
        bevel = min(r * 0.58, d * 0.21, 1.15)
        sections = []
        for t, b in ((-d / 2, bevel), (-d / 2 + bevel, 0), (d / 2 - bevel, 0), (d / 2, bevel)):
            rim = rounded(w - 2 * b, h - 2 * b, r - b)
            sections.append(np.column_stack([rim, np.full(len(rim), t)]))
        self.loft(sections, c, (x, y, z), a, caps=(True, not board))
        if board:
            self.ink(c, rim)

    def ink(self, c, points):
        # CDT uses polygon winding for membership. The heart outline in the
        # illustration runs clockwise, while its inset and highlights run CCW.
        x, y = np.asarray(points).T
        signed = np.sum(x * np.roll(y, -1) - y * np.roll(x, -1))
        self.card.append((c, np.array(points if signed > 0 else points[::-1])))

    def edge(self, c, x, y, z, w, h, t=1.4):
        ground = self.card[0][0]
        self.ink(c, rounded(w, h, 1.1))
        self.ink(ground, rounded(w - 2 * t, h - 2 * t, 0.65))

    def flat(self, c, x, y, z, points):
        self.ink(c, np.array(points) + [x, y])

    def flatten(self, *_):
        """Constrained triangulation cuts all paint edges into the panel.

        Resolve overlaps in the plate's print order, so these are actual adjoining
        triangles. There are no decals or stacked paint layers to fight at a distance.
        """
        polygons, verts = [], []
        for c, pts in self.card:
            polygons.append(list(range(len(verts), len(verts) + len(pts))))
            verts.extend(map(Vector, pts))
        points, _, tris, _, _, owners = delaunay_2d_cdt(verts, [], polygons, 1, 0.018, True)
        for tri, mask in zip(tris, owners):
            if 0 not in mask:
                continue
            c, bounds = self.card[max(mask)]
            p = np.array([(*points[v], 4) for v in tri])
            dy = (p[:, 1:2] - bounds[:, 1].min()) / max(1e-6, np.ptp(bounds[:, 1]))
            self.faces.append(self.vertices(p, tint(c, dy)))

    def planter(self, calls):
        """One open, stepped earthenware profile with an inset soil surface."""
        _, (c, x, y, z, _), _, _ = calls[0]
        rim, lip = calls[1][1][0], calls[1][1][2]
        trim = c if self.item == "prickle_pal" else calls[4][1][0]
        n = 12 if self.item in ("sunny_shelf", "honeymoon_isle", "desert_deputy") else 16

        # A shelf supports the pot at its surface rather than halfway up the saucer.
        def height(h):
            return 12 + h * (24 / 36) if self.item == "sunny_shelf" else h

        profile = [
            (23, 0),
            (24.5, 1.5),
            (25, 4),
            (24, 4),
            (24, 6.2),
            (27, 19),
            (29, lip),
            (30, lip),
            (31, lip + 1),
            (31, 35),
            (30, 36),
            (27, 36),
            (26.9, 35.6),
        ]
        body = [(0, 3, c), (3, 4, trim), (4, 6, c)]
        if self.item == "sunny_shelf":
            profile[4] = (23.5, 0)
            body = [(4, 6, c)]
        for low, high, key in body + [(6, 12, rim)]:
            self.lathe(
                key,
                x,
                y,
                z,
                [(r, height(h)) for r, h in profile[low : high + 1]],
                n,
                caps=(low == body[0][0], False),
            )
        self.lathe("shadow", x, y, z, [(27, 35.55), (27.1, 36.55)], n, caps=(False, True))

    def model(self):
        skip = 0
        calls = self.row["calls"]
        for j, (method, args, kwargs, finish) in enumerate(calls):
            if j < skip:
                continue
            self.light = finish == 2
            self.printing = self.row["category"] == "prints" and finish is not None
            if method == "lathe" and self.row["category"] == "plants" and args[2] == 0:
                self.planter(calls[j:])
                skip = j + (4 if self.item == "prickle_pal" else 5)
                continue
            if self.item == "double_orbit" and method == "oval" and args[0] == "gold":
                # Fasteners lie on the two tilted hoops.
                args[1] *= np.cos(radians(10))
                args[3] = -36 * np.sin(radians(10))
            if self.item == "prickle_pal" and method == "path" and args[0] == "copper":
                args[1] = [[u, v, w + 1] for u, v, w in args[1]]
            if method == "rod" and args[0] == "cream":
                # Bury each thorn in the plant, including the tapered neck.
                args[1] = (np.array(args[1]) * [0.87, 1, 0.87]).tolist()
            getattr(self, method)(*args, **kwargs)

        # Fit in front-view coordinates. Preserve the mounting plane when changing basis.
        dims = np.array(self.row["sizeStuds"])
        center = np.array(
            {"floor": [0, 0.5, 0], "counter": [0, 0.5, 0], "wall": [0, 0, 0.5], "ceiling": [0, -0.5, 0]}[
                self.row["placement"]
            ]
        )
        q = np.array(self.points)
        scale = dims / np.ptp(q, axis=0)
        p = (q - q.min(0)) * scale + (center - 0.5) * dims
        ns = unit(np.array(self.normals) / scale)
        me = bpy.data.meshes.new(self.item)
        me.from_pydata((p[:, [0, 2, 1]] * [1, -1, 1]).tolist(), [], self.faces)
        assert not me.validate(), self.item
        me.update()
        me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), dtype=bool))
        me.set_sharp_from_angle(angle=radians(50))
        me.normals_split_custom_set_from_vertices((ns[:, [0, 2, 1]] * [1, -1, 1]).tolist())
        col = me.color_attributes.new("Paint", "BYTE_COLOR", "POINT")
        col.data.foreach_set(
            "color_srgb", np.column_stack([np.array(self.colors) / 255, np.ones(len(q))]).astype("f").ravel()
        )
        ob = bpy.data.objects.new(self.item, me)
        bpy.context.collection.objects.link(ob)
        return ob


def export(ob):
    me = ob.data
    me.calc_loop_triangles()
    paint = me.color_attributes["Paint"]
    vertices, indices, palette, tris = [], {}, {}, []
    for tri in me.loop_triangles:
        face = []
        for k in tri.loops:
            idx = me.loops[k].vertex_index
            x, y, z = me.vertices[idx].co
            nx, ny, nz = me.corner_normals[k].vector
            c = tuple(round(a * 255) for a in paint.data[idx].color_srgb[:3])
            # A few narrow warm reflections on brass and gold, baked in the same
            # vertex colors the game uses. Keep the printed page free of shine.
            if ob.name not in PRINTS and c in METALS:
                light = max(0, -0.39 * nx + 0.72 * nz - 0.58 * ny)
                shine = max(0, 1 - abs(nx - 0.5 * ny) * 2.6)
                v = np.array(c) * (0.91 + 0.13 * light) + (46 * shine**2 + 24 * light**6)
                c = tuple(np.clip(np.round(v / 4) * 4, 0, 255).astype(int))
            color = palette.setdefault("#%02X%02X%02X" % c, len(palette))
            key = (-x, z, y, round(-nx, 4), round(nz, 4), round(ny, 4), color)
            if key not in indices:
                indices[key] = len(vertices)
                vertices.append(key)
            face.append(indices[key])
        tris.append(face)
    values = np.array(vertices)
    n = len(values)
    assert len(palette) <= 256, (ob.name, len(palette))
    return dict(
        positions=values[:, :3],
        normals=values[:, 3:6],
        uvs=np.zeros((n, 2)),
        color=values[:, 6].astype(int),
        colors=list(palette),
        tag=np.zeros(n),
        tags=["body"],
        skin_ids=np.zeros((n, 4)),
        skin_w=np.tile([1.0, 0, 0, 0], (n, 1)),
        bones=[("body", None, (0, 0, 0))],
        tris=np.array(tris),
    )


PRINTS = {r["id"] for r in DRAFT["items"] if r["category"] == "prints"}
METALS = {tuple(rgb(c)) for c in ("gold", "brass", "steel")}


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = bpy.data.materials.new("Salon paint")
    mat.use_nodes = True
    c = mat.node_tree.nodes.new("ShaderNodeVertexColor")
    c.layer_name = "Paint"
    shader = mat.node_tree.nodes["Principled BSDF"]
    mat.node_tree.links.new(c.outputs[0], shader.inputs["Base Color"])
    shader.inputs["Roughness"].default_value = 0.75
    models = {}
    for k, row in enumerate(DRAFT["items"]):
        ob = Model(row).model()
        ob.data.materials.append(mat)
        mesh = export(ob)
        models[row["id"]] = mesh
        ob.location = (7 * (k % 10), 0, -9 * (k // 10))
        print(
            "DECOR %-22s %4d tri  %4d vertices  %d colors"
            % (row["id"], len(mesh["tris"]), len(mesh["positions"]), len(mesh["colors"])),
            flush=True,
        )
    assert len(models) == 30
    for name, mesh in models.items():
        assert len(mesh["tris"]) <= 1500, name
    for name, mesh in models.items():
        meshkit.write_luau(OUT, name, mesh, Path(__file__).name)
    if "--" in sys.argv and "save" in sys.argv[sys.argv.index("--") + 1 :]:
        bpy.ops.wm.save_as_mainfile(filepath=str(HERE / "_out/decor_05_07.blend"))


if __name__ == "__main__":
    main()
