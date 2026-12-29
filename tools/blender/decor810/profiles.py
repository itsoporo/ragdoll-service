"""Low-poly profiles for the aquariums, trophies and clocks, in the drawing's right/up/front axes."""
from math import cos, sin, radians, pi

import numpy as np


def unit(x):
    return x / np.maximum(1e-12, np.linalg.norm(x, axis=-1, keepdims=True))


def circle(n):
    t = np.arange(n) * (2 * pi / n)
    return np.column_stack((np.cos(t), np.sin(t)))


def rotation(a):
    if not np.isscalar(a):
        return np.asarray(a)
    s, c = sin(radians(a)), cos(radians(a))
    return np.array(((c, -s, 0), (s, c, 0), (0, 0, 1)))


class Model:
    """Continuous normals on ovals and rolled edges, separate flat normals on the caps."""
    def __init__(self, plan, paint):
        self.id = plan["id"]
        self.tank = plan["spec"]["category"] == "tanks"
        self.clock = plan["spec"]["category"] == "clocks"
        self.paint = paint
        self.parts = {"body": []}
        self.group = "body"
        for self.group, method, args, kwargs in plan["ops"]:
            self.parts.setdefault(self.group, [])
            getattr(self, method)(*args, **kwargs)

    def add(self, xyz, normals, faces, color, center, a=0):
        p = np.asarray(xyz, float).reshape(-1, 3)
        rot = rotation(a)
        n = unit(np.broadcast_to(normals, p.shape) @ rot.T)
        def rgb(key):
            return np.array(list(bytes.fromhex(self.paint.get(key, key))), float)
        if isinstance(color, list):
            low, high = map(rgb, color)
            level = (p[:, 1:2] - p[:, 1].min()) / max(1e-6, np.ptp(p[:, 1]))
            if not np.ptp(p[:, 1]):
                level[:] = float(p[0, 1] > 0)
            if color[0] == "cream":
                level = np.clip((level - .23) * 3.8, .08, 1)
            colors = low + level * (high - low)
        else:
            colors = np.tile(rgb(color), (len(p), 1))
            if color in ("gold", "brass", "steel"):
                # Bake the yellow edge light into the shared vertex palette.
                band = np.exp(-((n[:, 0] + .36 * n[:, 2]) / .32) ** 2)
                gloss = (band + np.maximum(n[:, 1], 0) ** 4)[:, None]
                colors = colors * (.96 + .15 * n[:, 1:2]) + gloss * [40, 36, 26]
        self.parts[self.group].append((p @ rot.T + center, n, faces, colors))

    def loft(self, rings, normals, color, center, a=0, caps=True, loop=False):
        p = np.asarray(rings)
        m, n, _ = p.shape
        faces = []
        for k in range(m if loop else m - 1):
            for j in range(n):
                u, v = k * n, ((k + 1) % m) * n
                after = (j + 1) % n
                faces.append((u+j, u+after, v+after, v+j))
        self.add(p, np.reshape(normals, (-1, 3)), faces, color, center, a)
        if caps:
            for i in (0, -1):
                norm = unit(p[i].mean(0) - p.mean((0, 1)))
                self.add(p[i], norm, [tuple(range(n))], color, center, a)

    def flat(self, c, x, y, z, points, depth=.25):
        self.add([(u, v, depth / 2) for u, v in points], [0, 0, 1],
                 [tuple(range(len(points)))], c, (x, y, z))

    def edge(self, c, x, y, z, w, h, t=1.4):
        # Four joined mitres instead of eight overlapping ends.
        outer = np.array([(1, 1), (-1, 1), (-1, -1), (1, -1)])
        p = np.vstack((outer * [w / 2, h / 2], outer * [w / 2 - t, h / 2 - t]))
        faces = [(i, (i+1) % 4, (i+1) % 4+4, i+4) for i in range(4)]
        self.add(np.c_[p, np.full(8, t / 2)], [0, 0, 1], faces, c, (x, y, z))

    def box(self, c, x, y, z, w, h, d, a=0, cut=.09):
        center = (x, y, z)
        if self.tank and c == "white":  # glass glints
            outline = np.array([[1, 1], [-1, 1], [-1, -1], [1, -1]]) * [w / 2, h / 2]
            self.add(np.c_[outline, np.zeros(4)], [0, 0, 1], [(0, 1, 2, 3)], c, center, a)
            return
        if self.clock and z == 19:
            z = 18.95  # the short hand clears the rotating sweep
            center = (x, y, z)
        if self.group == "pendulum":
            self.disc("gold", x, y + h/2, z, 3.3, 4)
        if self.tank and h > 35 and w == 4.5 and self.id in ("pearl_pool", "gilt_gallery"):
            return  # wider gold corner caps take the place of these two posts
        # Keep the small stripes and the long square stiles hard-edged.
        if min(w, h, d) <= 4 or (self.tank and min(w, h) < 8):
            for axis in range(3):
                for s in (-1, 1):
                    normal = np.eye(3)[axis] * s
                    plane = np.array([[s, 1, 1], [s, -1, 1], [s, -1, -1], [s, 1, -1]])
                    self.add(np.roll(plane, axis, axis=1) * [w/2, h/2, d/2],
                             normal, [(0, 1, 2, 3)], c, center, a)
            return
        # Round the soap and comb, use a short chamfer on the plinths and tank lids.
        segments = 3 if cut > .24 else 2
        arcs = np.radians(np.concatenate([np.linspace(90*i, 90*(i+1), segments) for i in range(4)]))
        arc = np.stack((np.cos(arcs), np.sin(arcs)), axis=1)
        k = min(w, h) * cut
        corners = np.repeat([[1, 1], [-1, 1], [-1, -1], [1, -1]], segments, 0) * [w/2-k, h/2-k]
        b = min(k * .82, d * .22, 2.2)
        rings, ns = [], []
        for s, bevel in ((-1, True), (-1, False), (1, False), (1, True)):
            rings.append(np.c_[corners + arc * (k - b * bevel), np.full(len(arc), s * (d/2 - b * (not bevel)))])
            ns.append(np.c_[arc * (0 if bevel else 1), np.full(len(arc), s * (1 if bevel else .12))])
        self.loft(rings, ns, c, center, a, caps=False)
        # Share the outer ring with the broad, flat front and back.
        self.parts[self.group][-1][2].extend([tuple(range(len(arc))), tuple(range(3*len(arc), 4*len(arc)))])

    def oval(self, c, x, y, z, w, h, d, a=0, n=20):
        fish = self.group == "swimmer" or self.id == "king_kipper"
        longest = max(w, h, d)
        if fish:
            # One continuous belly-to-back gradient replaces the two nested ovals in the study.
            if abs(w / h - 1.55 / .9) < 1e-4:
                return
            if self.tank and z < 0:
                return  # these details always face the solid rear panel
            if isinstance(c, list):
                sides, rows = (18, 5) if not self.tank else (14, 5) if w > 15 else (8, 3)
            elif longest < 1.0 or (c == "white" and longest <= 2):
                points = circle(6) * [w/2, h/2]
                self.add(np.c_[points, np.full(6, np.sign(z)*d/2)], [0, 0, np.sign(z) or 1],
                         [tuple(range(6))], c, (x, y, z), a)
                return
            else:
                sides, rows = (10, 3) if c == "white" and not self.tank else (8, 3) if longest > 9 else (6, 1)
        elif self.tank:
            # Shallow wall cases have less depth for the rear bubbles and lower plants.
            if z in (-6.5, -4.5):
                z -= 1.8
            if self.id in ("short_swim", "gilt_gallery") and z == -4:
                z = -7.3
            if c == "gold" and longest > 10:
                sides, rows = 12, 5
            elif longest > 10:
                sides, rows = 4, 3
            else:
                sides, rows = 8 if c == "pool" else 6, 1
        elif self.id == "foam_cup":
            sides, rows = (10 if y >= 80 else 8, 3) if longest > 10 else (6, 2)
        elif self.id == "slippery_winner" and c == "pool":
            sides, rows = 12, 6
        elif self.clock or self.id == "winged_roller":
            sides, rows = (10, 3) if longest > 24 else (8, 3) if longest > 8 else (6, 1)
        elif self.id == "tallest_hat" and w == 83:
            sides, rows = 16, 5
        elif longest >= 50:
            sides, rows = 18, 9
        elif longest > 24:
            sides, rows = 12, 5
        elif longest > 8:
            sides, rows = 10, 5
        else:
            sides, rows = 8, 3
        # True shared poles, no zero-area polar quads. Normals follow the ellipsoid.
        q = [[0, 0, -1]]
        for angle in np.linspace(-pi/2, pi/2, rows+2)[1:-1]:
            q.extend([(i*cos(angle), j*cos(angle), sin(angle)) for i, j in circle(sides)])
        q.append([0, 0, 1])
        faces = []
        for j in range(sides):
            u, v = 1+j, 1+(j+1) % sides
            faces.append((0, v, u))
            for k in range(rows-1):
                faces.append((u, v, v+sides, u+sides))
                u, v = u+sides, v+sides
            faces.append((u, v, len(q)-1))
        q = np.array(q)
        if self.tank and c in ("coral", "leaf") and not fish:
            # Pointed leaves with a ring around the stem instead of the page normal.
            q = q[:, [0, 2, 1]]
        self.add(q * [w/2, h/2, d/2], q / [w, h, d], faces, c, (x, y, z), a)

    def lathe(self, c, x, y, z, profile, n=16, a=0):
        ring = circle(n)
        radii, levels = np.asarray(profile).T
        slope = unit(np.column_stack((np.gradient(levels), -np.gradient(radii))))
        p = np.empty((len(profile), n, 3))
        ns = np.empty_like(p)
        p[:, :, (0, 2)] = ring * radii[:, None, None]
        p[:, :, 1] = levels[:, None]
        ns[:, :, (0, 2)] = ring * slope[:, None, 0:1]
        ns[:, :, 1] = slope[:, 1:2]
        self.loft(p, ns, c, (x, y, z), a)

    def pot(self, c, x, y, z, r1, r2, h, n=20, a=0):
        if self.id == "foam_cup" and c == "shadow":
            # Only the foam's contact shadow is visible inside the turned bowl.
            p = np.c_[circle(16) * r2, np.full(16, h)][:, [0, 2, 1]]
            self.add(p, [0, 1, 0], [tuple(range(16))], c, (x, y, z))
            return
        if n >= 8:
            n = 8 if self.tank or self.clock else 12 if self.id in ("winged_roller", "king_kipper") else 16
        if self.tank or self.id in ("winged_roller", "king_kipper") or min(r1, r2) < 4:
            profile = [(r1, 0), (r2, h)]
        else:
            b = min(min(r1, r2) * .13, h * .22, 1.6)
            profile = [(r1-b, 0), (r1, b), (r2, h-b), (r2-b, h)]
        self.lathe(c, x, y, z, profile, n, a)

    def disc(self, c, x, y, z, r, d=3, n=20):
        if self.clock and r <= 2.4:
            # Printed hour dots and screws.
            sign = 1 if z > 0 else -1
            self.add(np.c_[circle(8) * r, np.full(8, sign*d/2)], [0, 0, sign],
                     [tuple(range(8))], c, (x, y, z))
            return
        n = 32 if r >= 32 else 16 if r > 15 else 12 if r > 4 else 8
        if self.clock and r in (34, 38):
            # Two nested faces share a raised rim, with no internal discs.
            p = circle(n)
            ns = np.c_[p, np.zeros(n)]
            lo = np.c_[p * r, np.full(n, -d/2)]
            hi = np.c_[p * r, np.full(n, d/2)]
            self.loft([lo, hi], [ns, ns], c, (x, y, z), caps=False)
            if r == 34:
                self.add(hi, [0, 0, 1], [tuple(range(n))], c, (x, y, z))
            return
        profile = [(r, 0), (r, d)]
        if r == 44:
            n = 28
            profile = [(r, 0), (r, d-1.6), (r-1.6, d)]
        self.lathe(c, x, y, z-d/2, profile, n, [[1, 0, 0], [0, 0, -1], [0, 1, 0]])

    def rod(self, c, p, q, r):
        axis = unit(np.subtract(q, p))
        across = unit(np.cross(axis, [0, 0, 1]))
        mat = np.stack((across, axis, np.cross(across, axis)), axis=1)
        self.lathe(c, *p, [(r, 0), (r, np.linalg.norm(np.subtract(q, p)))], 6 if r < 5 else 12, mat)

    def path(self, c, pts, r):
        # One bent tube around each cup handle and gill, including the elbows.
        pts = np.asarray(pts)
        tangent = unit(np.gradient(pts, axis=0))
        across = np.cross(tangent, [0, 0, 1])
        ns = np.stack([across * u + [0, 0, v] for u, v in circle(6)], axis=1)
        self.loft(pts[:, None] + ns * r, ns, c, (0, 0, 0))

    def ring(self, c, x, y, z, r, t=2, n=36, a=0):
        if self.clock and r > 30:
            # Inlaid dial lines. The deep bezel underneath supplies the side wall.
            p = circle(32)
            outer = np.c_[p * (38 if r > 34 else r+t), np.full(32, 14.5 if r > 34 else z+t)]
            inner = np.c_[p * (34 if r > 34 else r-t), np.full(32, z+t)]
            faces = [(i, (i+1) % 32, 32 + (i+1) % 32, 32+i) for i in range(32)]
            ns = np.c_[np.vstack((p, -p)) * (.73 if r > 34 else .08), np.ones(64)]
            self.add(np.vstack((outer, inner)), ns, faces, c, (x, y, 0))
            return
        sides = 20 if r > 10 else 12
        p = np.c_[circle(sides), np.zeros(sides)]
        ns = np.stack([p * u + [0, 0, v] for u, v in circle(6)], axis=1)
        self.loft(p[:, None] * r + ns * t, ns, c, (x, y, z), a, caps=False, loop=True)

    def solid(self, rings, c, center, rotation=0):
        # The drawings supply two cross sections for star medallions, five for folded leaves.
        p = np.array(rings, float)
        if len(p) == 2:
            outline = p[0, :, :2]
            for k, point in enumerate(outline):
                u = outline[(k+1) % len(outline)] - point
                quad = p[:, [k, (k+1) % len(outline)]].reshape(-1, 3)
                self.add(quad, [u[1], -u[0], 0], [(0, 1, 3, 2)], c, center, rotation)
            for i, s in enumerate((-1, 1)):
                self.add(p[i], [0, 0, s], [tuple(range(len(outline)))], c, center, rotation)
        else:
            p = p[[0, 2, 4]]
            ns = p - p.mean(1, keepdims=True)
            self.loft(p, ns, c, center, rotation)
