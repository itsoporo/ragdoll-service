"""Rigid lofts in the left profile of the approved 1150 x 805 plates.
A point is (along profile, down page, distance toward viewer). All scaling
and the handedness change happen together in export().
"""

import math
import re
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import meshkit  # noqa: E402  (the shared Blender exporter lives one directory up)

ART = HERE.parents[2] / "design/art/pets"
OUT = HERE.parents[2] / "src/shared/meshes/pets"
HEIGHTS = dict(
    biscuit=1.42, miso=1.12, bristle=1.54, truffle=1.49, prism=1.61, suds=0.91, pip=0.61, mousse=0.81, velvet=1.09, gala=1.74
)
PALETTES = re.findall(r"^Base palette in sheet order.*", (ART / "PROMPTS.md").read_text(encoding="utf8"), re.M)
SIDES = [(1, "L"), (-1, "R")]
INK, GLINT = "281D1D", "FFF4DC"


def tint(c, f):
    return "%02X%02X%02X" % tuple(min(255, round(x * f)) for x in meshkit.hex_rgb(c))


def unit(a):
    return a / np.linalg.norm(a)


class Pet:
    def __init__(self, name):
        self.name = name
        self.colors = re.findall(r"#([0-9A-Fa-f]{6})", PALETTES[list(HEIGHTS).index(name)])
        self.pivots, self.points, self.faces, self.colors_at, self.tags = {}, [], [], [], []

    def part(self, name, pivot):
        self.active = name
        self.pivots[name] = pivot

    def loft(self, c, rows, n=10, axis=None, guide=(0, 0, 1), power=1):
        """Each row gives center x/y/z, lateral radius, profile radius and optional paint.
        The default section is perpendicular to the path. Supply axis to keep rings parallel.
        A zero radius at either end forms a pole, otherwise close with a triangle fan.
        """
        centers = np.array([r[:3] for r in rows], float)
        old = []
        for i, row in enumerate(rows):
            tangent = np.array(axis) if axis is not None else centers[min(i + 1, len(rows) - 1)] - centers[max(i - 1, 0)]
            v = unit(np.cross(tangent, guide))
            u = unit(np.cross(v, tangent))
            p, w, h = centers[i], row[3], row[4]
            color = row[5] if len(row) > 5 else c
            ring = []
            for j in range(n if w * h else 1):
                a = 2 * math.pi * j / n
                a1, a2 = math.cos(a), math.sin(a)
                q = p + u * w * math.copysign(abs(a1) ** power, a1) + v * h * math.copysign(abs(a2) ** power, a2)
                ring.append(len(self.points))
                self.points.append(q)
                self.tags.append(self.active)
                self.colors_at.append(color(*q) if callable(color) else color)
            if old:
                for j in range(n):
                    a, b = old[j % len(old)], old[(j + 1) % len(old)]
                    d, e = ring[j % len(ring)], ring[(j + 1) % len(ring)]
                    if a != b:
                        self.faces.append((a, b, d))
                    if d != e:
                        self.faces.append((d, b, e))
            if len(ring) > 1 and i in (0, len(rows) - 1):
                for j in range(1, n - 1):
                    f = ring[0], ring[j], ring[j + 1]
                    self.faces.append(f if i else f[::-1])
            old = ring

    def ball(self, c, p, r, n=8, m=4, tilt=0, yaw=0, power=1):
        x, y, z = p
        a, b, d = r if isinstance(r, tuple) else (r, r, r)
        start = len(self.points)
        rows = []
        for i in range(m + 1):
            t = i * math.pi / m
            k = math.sin(t) ** power if i and i < m else 0
            rows.append((x, y - b * math.copysign(abs(math.cos(t)) ** power, math.cos(t)), z, k * d, k * a))
        self.loft(c, rows, n, power=power)
        if tilt or yaw:
            t, u = math.radians(tilt), math.radians(yaw)
            for j in range(start, len(self.points)):
                X, Y, Z = self.points[j] - p
                X, Y = X * math.cos(t) - Y * math.sin(t), X * math.sin(t) + Y * math.cos(t)
                self.points[j] = np.array(p) + (X * math.cos(u) - Z * math.sin(u), Y, Z * math.cos(u) + X * math.sin(u))

    def surface(self, p, normal):
        """Outermost crossing of the active part along a ray through p."""
        tri = np.array(self.faces)
        tri = tri[np.array(self.tags)[tri[:, 0]] == self.active]
        a, b, c = np.array(self.points)[tri].transpose(1, 0, 2)
        h = np.cross(normal, c - a)
        det = ((b - a) * h).sum(1)
        q = np.cross(p - a, b - a)
        denom = np.where(abs(det) < 1e-8, np.nan, det)
        u, v = ((p - a) * h).sum(1) / denom, (q @ normal) / denom
        t = ((c - a) * q).sum(1) / denom
        return p + normal * t[(u >= 0) & (v >= 0) & (u + v <= 1)].max()

    def eyes(self, x, y, z, r, angle=44, iris="523123", height=0.94, cat=False):
        # Yaw from profile toward the nose. Keep highlights on the outer surface.
        a = math.radians(angle)
        for s, _ in SIDES:
            normal = np.array([-math.sin(a), 0, s * math.cos(a)])
            p = self.surface(np.array([x, y, s * z]), normal) - r * 0.14 * normal
            self.ball(iris, p, (r, r * height, r * 0.5), 10, 5, yaw=s * angle)
            self.ball(
                INK, p + normal * (r * 0.36), (r * (0.25 if cat else 0.72), r * height * 0.83, r * 0.19), 8, 4, yaw=s * angle
            )
            self.ball(GLINT, p + normal * (r * 0.46) + [-0.085 * r, -0.31 * r * height, 0], 0.153 * r, 5, 3)

    def export(self):
        names = ["body", "head"] + (
            ["legFL", "legFR", "legBL", "legBR", "tail"] if "tail" in self.pivots else ["wingL", "wingR", "legL", "legR"]
        )
        points = np.array(self.points)
        floor = points[:, 1].max()
        factor = HEIGHTS[self.name] / np.ptp(points[:, 1])

        def transform(p):
            x, y, z = p
            return np.array([-z, floor - y, x - self.pivots["body"][0]]) * factor

        P = np.array(list(map(transform, points)))
        T = np.array(self.faces)[:, ::-1]
        N = meshkit.smooth_normals(P, T)
        tags = np.array([names.index(t) for t in self.tags])
        # Keep the exact swatches in the lit planes. Warm shaded planes on
        # bellies, toes and feather undersides read clearly at phone scale.
        steps = np.clip(np.rint((N[:, 1] + 0.08) * 4), -4, 2)
        shades = [tint(c, 1 + 0.027 * step) for c, step in zip(self.colors_at, steps)]
        colors, ids = np.unique(shades, return_inverse=True)
        bones = [(k, "body" if k != "body" else None, transform(self.pivots[k])) for k in names]
        n = len(P)
        print(self.name, len(T), "triangles", {k: sum(tags[T[:, 0]] == i).item() for i, k in enumerate(names)})
        assert len(colors) <= 256 and len(T) <= 2500 and n * 22 + len(T) * 6 < 130000
        assert (np.ptp(tags[T], axis=1) == 0).all() and len(set(tags)) == len(names)
        assert np.isfinite(P).all() and np.linalg.norm(N, axis=1).min() > 0.99
        mesh = dict(
            positions=P,
            normals=N,
            tris=T,
            tags=names,
            tag=tags,
            bones=bones,
            colors=["#" + c for c in colors],
            color=ids.ravel(),
            uvs=np.zeros((n, 2)),
            skin_ids=np.column_stack((tags, np.zeros((n, 3), int))),
            skin_w=np.tile([1.0, 0, 0, 0], (n, 1)),
        )
        fields = "\tsize = {%.6f, %.6f, %.6f},\n" % tuple(np.ptp(P, axis=0))
        fields += "\tpivots = {" + ", ".join(k + " = {%.4f, %.4f, %.4f}" % tuple(p) for k, _, p in bones) + "},\n"
        assert not list(OUT.glob(self.name + "_*.luau"))
        meshkit.write_luau(str(OUT), self.name, mesh, "pets/build.py", fields=fields)
        assert (OUT / (self.name + ".luau")).stat().st_size < 190000
