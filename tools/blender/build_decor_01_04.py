"""Blender 4.4 production meshes. Invoke via decor_01_04.py to read the 40 dimensioned drawings.

Model in drawing coordinates, X right, Y up, Z towards the viewer. Make a Blender
collection per item, one mesh per rigid group with its origin on the joint. Bake
the object transforms back into the common mount frame for MeshData and rotate
180 degrees about Y to face shop -Z. No engine assets, textures or skeletons.
"""

import json
import math
import sys
from functools import lru_cache
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import meshkit  # noqa: E402
from hand_rig import read_mesh  # noqa: E402

ROOT = HERE.parents[1]
WORK = HERE / "_out/air"
MESH = ROOT / "src/shared/meshes/decor"
SHOP = np.array([-1, 1, -1])
BL = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]])
UP = BL.T
PAINT = {}


def unit(v):
    return v / np.maximum(1e-12, np.linalg.norm(v, axis=-1, keepdims=True))


@lru_cache(None)
def circle(n):
    t = np.arange(n) * (2 * math.pi / n)
    return np.stack([np.cos(t), np.sin(t)], axis=-1)


def rotation(a):
    if not np.isscalar(a):
        return np.asarray(a)
    c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def rgb(key):
    return np.array(list(bytes.fromhex(PAINT.get(key, key))), float)


class Piece:
    """Section lofts share vertices except at hard lips. Blender tessellates the faces."""

    def __init__(self, row, name, recipe):
        self.name = name
        self.tv = row["category"] == "screens"
        self.fan = row["category"] == "fans"
        self.ceiling = row["placement"] == "ceiling"
        self.lotus = row["name"] == "Lotus Draft"
        self.candle = row["category"] == "candles"
        self.positions, self.normals, self.colors, self.faces = [], [], [], []
        for op, self.finish, args, kw in recipe:
            getattr(self, op)(*args, **kw)
        self.p = np.array(self.positions, float)
        self.n = np.array(self.normals, float)
        if name == "rotor" and not self.ceiling:
            # Radius of the four guard posts is 1.45 at a distance of 38.
            # Recess the blade tips while keeping their hub on its shaft.
            center = [0, 109 if row["placement"] == "floor" else 49]
            radial = self.p[:, :2] - center
            self.p[:, :2] = center + radial * (36 / np.linalg.norm(radial, axis=1).max())

    def add(self, p, n, faces, color, at, a=0):
        p = np.reshape(p, (-1, 3))
        R = rotation(a)
        ns = np.broadcast_to(np.reshape(n, (-1, 3)), p.shape) @ R.T
        xyz = p @ R.T + at
        if isinstance(color, list):
            w = p[:, 2:3] if self.name == "flame" else p[:, 1:2]
            f = (w - w.min()) / max(np.ptp(w), 1e-8)
            paint = rgb(color[0]) * (1 - f) + rgb(color[1]) * f
        else:
            paint = np.broadcast_to(rgb(color), p.shape).copy()
        # Brush a pair of broad highlights into turned metal. The runtime has a
        # single matte material on the body, including its trim and fasteners.
        if color in ("steel", "brass", "gold", "copper") and self.finish is None:
            x, y, z = ns.T
            band = np.maximum(0, 1 - np.abs(x + 0.36 * z) * 2.2) ** 2
            gain = 0.88 + 0.13 * y + 0.12 * band + 0.09 * np.maximum(0, z)
            # Quantized luster keeps even an all-brass holder in the 8-bit palette.
            paint = (
                paint * (np.round(gain * 30) / 30)[:, None]
                + (4 * np.round((26 * band + 9 * np.maximum(y, 0)) / 4))[:, None]
            )
        if self.finish == 2:  # brighten glass, globes and the wick under matte lighting
            paint = 1.15 * paint + 7
        if self.finish == 3:
            paint = 1.09 * paint + 2
        base = len(self.positions)
        self.positions.extend(xyz)
        self.normals.extend(ns)
        self.colors.extend(np.uint8(np.clip(np.round(paint), 0, 255)))
        self.faces.extend(tuple(base + int(i) for i in f) for f in faces)

    def loft(self, p, n, c, at, a=0, caps=True, loop=False, sharp=True):
        """Positive section winding around the local axis. Collapse poles to one point."""
        p, n = np.asarray(p), np.asarray(n)
        L, N = p.shape[:2]
        ids = np.arange(L * N).reshape(L, N)
        for i in (0, L - 1):
            if np.max(np.ptp(p[i], axis=0)) < 1e-7:
                ids[i] = ids[i, 0]
        faces = []
        for i in range(L if loop else L - 1):
            j = (i + 1) % L
            for k in range(N):
                h = (k + 1) % N
                faces.append(tuple(dict.fromkeys((ids[i, k], ids[i, h], ids[j, h], ids[j, k]))))
        if caps:
            for i, sign in ((0, -1), (-1, 1)):
                if ids[i, 0] == ids[i, 1]:
                    continue
                if sharp:
                    face = p[i, ::sign]
                    normal = unit(np.cross(face, np.roll(face, -1, axis=0)).sum(0))
                    self.add(face, normal, [range(N)], c, at, a)
                else:
                    faces.append(ids[i, ::sign])
        used = np.unique(ids)
        remap = np.empty(L * N, int)
        remap[used] = np.arange(len(used))
        self.add(p.reshape(-1, 3)[used], n.reshape(-1, 3)[used], [remap[list(f)] for f in faces], c, at, a)

    def print_face(self, c, xy, at, a=0):
        # Paper-thin screen layers and printing. Ensure the front faces the room.
        xy = np.asarray(xy)
        winding = (xy[:, 0] @ np.roll(xy[:, 1], -1)) - (xy[:, 1] @ np.roll(xy[:, 0], -1))
        pts = np.column_stack((xy if winding > 0 else xy[::-1], np.zeros(len(xy))))
        self.add(pts, [0, 0, 1], [range(len(xy))], c, at, a)

    def box(self, c, x, y, z, w, h, d, a=0, cut=0.09):
        if self.name == "meter":
            d = 1.05  # clear the raised redline dot through the full 74-degree arc
        if self.fan and h == 17 and z == 7:
            z = 5  # attach the handle to the rear cage, clear of the rotor
        at = (x, y, z)
        small = min(w, h)
        # A single bevel and two corner segments for appliance silhouettes. Keep
        # the handset's tiny slots and the needle flat sided for legibility.
        radius = small * min(0.49, cut)
        rounded = small > 16 or cut > 0.2
        if rounded:
            arc = circle(8)[[0, 1, 2, 2, 3, 4, 4, 5, 6, 6, 7, 0]]
            centers = np.repeat([[1, 1], [-1, 1], [-1, -1], [1, -1]], 3, 0) * [w / 2 - radius, h / 2 - radius]
            outline = centers + radius * arc
        else:
            outline = np.array([[1, 1], [-1, 1], [-1, -1], [1, -1]]) * [w / 2, h / 2]
        if self.tv and (self.finish == 3 or d < 0.4):
            self.print_face(c, outline, (x, y, z + d / 2), a)
            return
        if self.tv and z < 0 and d == 1:  # dark slots printed on the rear vent
            self.add(np.c_[outline, np.zeros(4)], [0, 0, -1], [(3, 2, 1, 0)], c, (x, y, z - d / 2))
            return
        if rounded and d > 3.1:
            b = min(radius * 0.84, d * 0.23, 2.2)
            rings, normals = [], []
            for sign, inset in [(-1, 1), (-1, 0), (1, 0), (1, 1)]:
                rings.append(
                    np.column_stack((outline - b * inset * arc, np.full(12, sign * (d / 2 - b + b * inset))))
                )
                normals.append(np.column_stack((arc * (1 - inset), np.full(12, sign * inset))))
            self.loft(rings, normals, c, at, a, sharp=False)
            return
        p = [np.column_stack((outline, np.full(len(outline), s * d / 2))) for s in (-1, 1)]
        if rounded:
            self.loft(p, [np.c_[arc, np.zeros(len(arc))]] * 2, c, at, a)
        else:
            P = np.vstack(p)
            for f in ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
                q = P[list(f)]
                self.add(q, unit(np.cross(q[1] - q[0], q[2] - q[0])), [(0, 1, 2, 3)], c, at, a)

    def oval(self, c, x, y, z, w, h, d, a=0, n=20):
        if self.tv and self.finish == 3:
            self.print_face(c, circle(20 if max(w, h) > 10 else 12) * [w / 2, h / 2], (x, y, z + d / 2), a)
            return
        if self.name == "rotor" and w > 6:
            if not self.ceiling or (self.lotus and w == 11):
                # A pressed blade is nearly flat. A lenticular cross section
                # spends its vertices on the outline instead of the two poles.
                n = 12 if self.lotus else 16
                rim = np.c_[circle(n) * [w / 2, h / 2], np.zeros(n)]
                for side in (-1, 1):
                    ns = unit(np.c_[circle(n) * [1, w / h], np.full(n, side * 1.5)])
                    idx = np.arange(n)
                    faces = np.stack((idx, (idx + side) % n, np.full(n, n)), axis=1)
                    self.add(
                        np.vstack((rim, [0, 0, side * d / 2])),
                        np.vstack((ns, [0, 0, side])),
                        faces,
                        c,
                        (x, y, z),
                        a,
                    )
                return
            n, strips = (16, 3) if self.lotus else (20, 5)
        elif self.candle and w == 20 and h == 39:
            # Seat the petal tips in the saucer so the underside rests flat.
            y += 4
            n, strips = 14, 4
        elif self.ceiling and self.finish == 2:
            n, strips = 16, 6
        elif not self.candle and not self.fan and h == 53:
            n, strips = 14, 5
        elif max(w, h) < 9:
            n, strips = (5, 2) if self.lotus else (6, 3)
        else:
            n, strips = (10, 4) if self.candle else (12, 5)
        v = np.linspace(-math.pi / 2, math.pi / 2, strips + 1)
        p = np.empty((strips + 1, n, 3))
        p[:, :, :2] = circle(n) * np.cos(v)[:, None, None]
        p[:, :, 2] = np.sin(v)[:, None]
        radii = np.array([w, h, d]) / 2
        # Preserve the full outline on three-strip ovals.
        if strips == 3:
            p[1:3, :, :2] /= math.cos(math.pi / 6)
        ns = unit(p / radii)
        if self.ceiling and self.finish == 2:
            ns = unit(ns * [0.3, 1, 0.3])
        self.loft(p * radii, ns, c, (x, y, z), a, caps=False)

    def lathe(self, c, x, y, z, profile, n=24, a=0):
        prof = np.asarray(profile, float)
        if self.name == "flame":
            prof[[0, -1], 0] = 0
            n = 12
        else:
            n = (
                18
                if self.ceiling
                else 12
                if self.fan
                else 14
                if len(profile) == 9
                else 16
                if max(prof[:, 0]) < 30
                else 20
            )
        self.turn(c, (x, y, z), prof, n, a)

    def turn(self, c, at, prof, n, a=0, caps=True):
        prof = np.asarray(prof)
        slope = unit(np.diff(prof, axis=0))
        tangent = unit(np.vstack((slope[:1], slope)) + np.vstack((slope, slope[-1:])))
        p = np.empty((len(prof), n, 3))
        p[:, :, :2] = circle(n) * prof[:, None, :1]
        p[:, :, 2] = prof[:, 1:2]
        ns = np.empty_like(p)
        ns[:, :, :2] = circle(n) * tangent[:, None, 1:2]
        ns[:, :, 2] = -tangent[:, 0:1]
        for i in (0, -1):
            if prof[i, 0] == 0:
                ns[i] = [0, 0, np.sign(ns[i, 0, 2])]
        if self.name == "flame":
            # Reduce contrast in the flame's diffuse falloff, retaining a
            # radial component so the light reads from behind and in profile.
            ns[1:-1] = unit(ns[1:-1] + [0, 0, 0.7])
        self.loft(p, ns, c, at, rotation(a) @ UP, caps=caps)

    def pot(self, c, x, y, z, r1, r2, h, n=20, a=0):
        r = max(r1, r2)
        if n > 6:
            n = 6 if r < 4 else 8 if r < 10 else 12 if self.fan or r < 20 else 16 if r < 35 else 20
        if self.ceiling and r >= 12:
            n = 16
        if self.tv and r == 31:
            n = 20
        if self.candle and 20 < r < 35:
            n = 16
        self.turn(c, (x, y, z), [(r1, 0), (r2, h)], n, a)

    def disc(self, c, x, y, z, r, d=3, n=20):
        if self.tv and self.finish == 2:
            # Individual marquee lamps stand proud of the bezel. No floating dots.
            self.turn(c, (x, y, z - 1.2), [(r, 0), (r, 1.7), (0, 2.35)], 6, BL, caps=False)
            return
        if self.tv and self.finish is not None:
            self.print_face(c, circle(10 if r < 5 else 16) * r, (x, y, z + d / 2))
            return
        n = 6 if r < 2 else 10 if r < 5 else 12 if r < 18 else 24
        if self.fan and r < 18:
            n = 8 if r < 5 else 12
        if not self.tv and not self.fan and 3 < r < 10 and r != 4:
            n = 16
        if self.name == "meter":
            n = 8
        self.turn(c, (x, y, z - d / 2), [(r, 0), (r, d)], n, BL)

    def ring(self, c, x, y, z, r, t=2, n=36, a=0):
        # Thin grille wires need lengthwise samples more than radial ones.
        if self.fan:
            n, m = (8, 3) if r < 12 else (20, 3) if r < 30 else (24, 3) if t < 1 else (24, 4)
        else:
            n = 12 if r < 10 else 16 if r < 22 else 28
            m = 3 if t <= 3 else 4 if t < 5 else 6
        axis = np.c_[circle(n), np.zeros(n)]
        ns = axis[None, :, :] * circle(m)[:, None, :1]
        ns[:, :, 2] = circle(m)[:, 1:2]
        self.loft(axis * r + ns * t, ns, c, (x, y, z), a, caps=False, loop=True)

    def rod(self, c, p, q, r):
        self.path(c, [p, q], r)

    def path(self, c, pts, r):
        line = np.asarray(pts)
        v = unit(np.diff(line, axis=0))
        tangent = unit(np.vstack((v[:1], v)) + np.vstack((v, v[-1:])))
        up = [0, 0, 1] if abs(tangent[0, 2]) < 0.9 else [1, 0, 0]
        side = unit(np.cross(tangent, up))
        if self.tv and self.finish == 3:
            strip = np.vstack((line + side * r, (line - side * r)[::-1]))
            self.print_face(c, strip[:, :2], (0, 0, pts[0][2]))
            return
        n = 3 if self.fan and r < 1 else 4 if self.fan or r < 2.4 else 6
        ns = side[:, None, :] * circle(n)[:, :1] + np.cross(tangent, side)[:, None, :] * circle(n)[:, 1:]
        self.loft(line[:, None, :] + ns * r, ns, c, (0, 0, 0), caps=not self.fan)

    def flat(self, c, x, y, z, points, depth=0.25):
        pts = np.asarray(points)
        self.print_face(c, pts[::2] if len(pts) > 32 else pts, (x, y, z + depth / 2))

    def solid(self, rings, c, origin):
        # Die-cut stars on the television, paper label or hanging in the halo.
        p = np.asarray(rings)
        if self.tv:
            self.print_face(c, p[-1, :, :2], np.asarray(origin) + [0, 0, p[-1, 0, 2]])
            return
        ns = np.broadcast_to(np.c_[unit(p[0, :, :2]), np.zeros(p.shape[1])], p.shape)
        self.loft(p, ns, c, origin)

    def flatten(self, start, z, factor=0.04):
        assert start == 0
        # Retain the original paint order, but separate adjacent layers by more
        # than a 16-bit position step, even for the small fish's eyelid.
        levels = sorted(set(p[2] for p in self.positions))
        for p in self.positions:
            p[2] = z + levels.index(p[2]) * max(0.07, factor)


def fit(parts, row, socket):
    """Follow the plate's clearance fit, using the actual low-poly swept envelope."""
    dims = np.array(row["sizeStuds"])
    placement = row["placement"]
    ceiling = placement == "ceiling"
    mount = 2 if placement == "wall" else 1
    lo = -dims / 2
    lo[mount] = -dims[mount] if ceiling else 0
    hi = lo + dims
    body = parts[0].p
    if len(parts) == 1:
        scale = dims / np.ptp(body, axis=0)
        body[:] = lo + (body - body.min(0)) * scale
        parts[0].n = unit(parts[0].n / scale)
        return
    joint = row["joints"][0]
    pivot = np.asarray(joint["pivot"])
    axis = "XYZ".index(joint["axis"])
    socket = np.asarray(socket)
    d = parts[1].p - socket
    rotation_axes = np.arange(3) != axis
    travel = np.zeros(3)
    if joint["motion"] == "slide":
        travel[axis] = joint["amplitude"]
    elif joint["motion"] == "spin":
        r = np.linalg.norm(d[:, rotation_axes], axis=1).max()
        extent = np.where(rotation_axes, r, 0.0)
        d = np.vstack((d, extent, -extent))
    else:
        assert axis == 2
        d = np.vstack([d @ rotation(t).T for t in np.linspace(-joint["amplitude"], joint["amplitude"], 75)])

    def room(distance, extent):
        return np.where(extent > 0, distance / np.maximum(extent, 1e-9), np.inf)

    scale = np.minimum.reduce(
        [
            room(pivot - lo, socket - body.min(0)),
            room(hi - pivot, body.max(0) - socket),
            room(pivot - lo - travel, -d.min(0)),
            room(hi - pivot - travel, d.max(0)),
        ]
    )
    if joint["motion"] != "slide":
        scale[rotation_axes] = scale[rotation_axes].min()
    for part in parts:
        part.p[:] = pivot + (part.p - socket) * scale
        part.n = unit(part.n / scale)
    # Keep the moving group circular. Only stretch the fixed support to its mount.
    v = body[:, mount]
    end, hit = (hi[mount], v.max()) if ceiling else (lo[mount], v.min())
    anchor = pivot[mount]
    mask = v > anchor if ceiling else v < anchor
    k = (end - anchor) / (hit - anchor)
    v[mask] = anchor + (v[mask] - anchor) * k
    parts[0].n[mask, mount] /= k
    parts[0].n = unit(parts[0].n)


def object_for(part, collection, origin):
    """Editable topology in Blender units, with real point colors and split normals."""
    name = collection.name + "." + part.name
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata((part.p - origin) @ BL.T, [], part.faces)
    assert not mesh.validate(verbose=True), name
    mesh.polygons.foreach_set("use_smooth", np.ones(len(part.faces), bool))
    mesh.normals_split_custom_set_from_vertices((part.n @ BL.T).tolist())
    attr = mesh.color_attributes.new("Finish", "BYTE_COLOR", "POINT")
    attr.data.foreach_set(
        "color_srgb", np.c_[np.array(part.colors) / 255, np.ones(len(part.colors))].astype("f").ravel()
    )
    mesh.materials.append(bpy.data.materials["Salon"])
    ob = bpy.data.objects.new(name, mesh)
    collection.objects.link(ob)
    ob.location = BL @ origin
    return ob


def export(collection, row, names, motion):
    """Read back Blender's tessellation and corner attributes to the v1 packer."""
    vertices, normals, colors, tags, tris = [], [], [], [], []
    palette = {}
    for tag, ob in enumerate(collection.objects):
        mesh = ob.data
        mesh.calc_loop_triangles()
        attr = mesh.color_attributes["Finish"].data
        use = {}
        for f in mesh.loop_triangles:
            face = []
            for v, loop_id in zip(f.vertices, f.loops):
                normal = mesh.corner_normals[loop_id].vector
                key = (v, tuple(round(t, 4) for t in normal))
                if key not in use:
                    use[key] = len(vertices)
                    vertices.append(SHOP * (np.array(ob.matrix_world @ mesh.vertices[v].co) @ BL))
                    normals.append(SHOP * (np.array(normal) @ BL))
                    hexcol = "#" + "".join(f"{round(k * 255):02X}" for k in attr[v].color_srgb[:3])
                    colors.append(palette.setdefault(hexcol, len(palette)))
                    tags.append(tag)
                face.append(use[key])
            tris.append(face)
    n = len(vertices)
    assert len(palette) <= 256
    mesh = dict(
        positions=np.array(vertices),
        normals=np.array(normals),
        uvs=np.zeros((n, 2)),
        color=np.array(colors),
        tag=np.array(tags),
        colors=list(palette),
        tags=names,
        tris=np.array(tris),
        skin_ids=np.zeros((n, 4)),
        skin_w=np.tile([1.0, 0.0, 0.0, 0.0], (n, 1)),
        bones=[("body", None, [0, 0, 0])],
    )
    fields = ""
    if motion:
        j = motion
        axis = np.eye(3, dtype=int)["XYZ".index(j["axis"])] * SHOP
        pivot = np.asarray(j["pivot"]) * SHOP
        kind = {"show": "screen", "rotor": "spin", "meter": "swing", "flame": "flicker"}[j["name"]]
        slide = j["motion"] == "slide"
        amplitude = j["amplitude"] if slide else math.radians(j["amplitude"])
        fields = (
            '\tmotion = {piece = "%s", kind = "%s", axis = {%d, %d, %d}, pivot = {%.4f, %.4f, %.4f}, '
            "speed = %.9f, amplitude = %.9f%s},\n"
            % (
                j["name"],
                kind,
                *axis,
                *pivot,
                math.tau / j["seconds"],
                amplitude,
                ", slide = true" if slide else "",
            )
        )
    key = row["name"].lower().replace(" ", "_")
    assert "stamp_" + key == row["id"]
    size, _ = meshkit.write_luau(str(MESH), key, mesh, "build_decor_01_04.py", fields=fields)
    if motion:
        check_clearance(MESH / (key + ".luau"), motion)
    print(f"{key:23} {len(tris):4} tris  {n:4} verts   {size:6} bytes  {len(palette)} colors")
    return len(tris)


def check_clearance(path, joint):
    """Test the quantized geometry against its housing in Blender, including oblique poses."""
    mesh = read_mesh(path.read_text())
    p = mesh["P"] * SHOP
    t = mesh["T"]
    moving = mesh["tag"][t[:, 0]] == 1
    pivot = np.array(joint["pivot"])
    axis = joint["axis"]
    direction = np.eye(3)["XYZ".index(axis)]
    fixed, driven = t[~moving], t[moving]
    if joint["name"] in ("rotor", "flame"):
        # The drive shaft and wick deliberately enter the hub and flame.
        radius = np.linalg.norm(np.cross(p - pivot, direction), axis=1)
        connection = 0.25 * radius[driven].max()
        fixed = fixed[radius[fixed].max(1) > connection]
        driven = driven[radius[driven].max(1) > connection]
    body = BVHTree.FromPolygons(p, fixed, all_triangles=True)
    phases = np.arange(48) / 48 if joint["motion"] == "spin" else np.linspace(-1, 1, 17)
    for phase in phases:
        a = phase * joint["amplitude"]
        if joint["motion"] == "slide":
            q = p + direction * a
        else:
            r = np.array(Matrix.Rotation(math.radians(a), 3, axis))
            q = (p - pivot) @ r.T + pivot
        child = BVHTree.FromPolygons(q, driven, all_triangles=True)
        assert not body.overlap(child), (path.stem, "mover cuts through housing", phase)


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    doc = json.loads((WORK / "drawings.json").read_text())
    PAINT.update(doc["palette"])
    mat = bpy.data.materials.new("Salon")
    mat.use_nodes = True
    node = mat.node_tree.nodes.new("ShaderNodeVertexColor")
    node.layer_name = "Finish"
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.75
    mat.node_tree.links.new(node.outputs[0], bsdf.inputs["Base Color"])
    counts = []
    for index, drawing in enumerate(doc["patterns"]):
        row = drawing["row"]
        motion = row["joints"][0] if row["joints"] else None
        collection = bpy.data.collections.new(row["name"])
        bpy.context.scene.collection.children.link(collection)
        parts = [Piece(row, name, recipe) for name, recipe in drawing["parts"].items()]
        fit(parts, row, drawing["socket"])
        root = object_for(parts[0], collection, np.zeros(3))
        if motion:
            child = object_for(parts[1], collection, np.array(motion["pivot"]))
            child.parent = root
            child["axis"] = motion["axis"]
            child["seconds"] = motion["seconds"]
        bpy.context.view_layer.update()
        counts.append(export(collection, row, list(drawing["parts"]), motion))
        root.location = (index % 10 * 7, index // 10 * 7, 0)
    bpy.ops.wm.save_as_mainfile(filepath=str(WORK / "appliances.blend"), compress=True)
    print(f"Total triangles {sum(counts)}. Largest {max(counts)}.")
    assert len(counts) == 40 and max(counts) <= 1500


if __name__ == "__main__":
    build()
