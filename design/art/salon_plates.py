"""Smooth cross-section illustration for the second Stamp plates. No Blender or exported models."""

from functools import lru_cache
from math import pi, radians
import numpy as np
from numba import njit
from PIL import Image, ImageDraw, ImageFilter
from plates import Drawing, circle, turn

# Swatches under the salon's warm key light, in display RGB.
PAINT = dict(
    ink="2E2934",
    slate="565865",
    steel="DEDCD5",
    cream="FFEBC4",
    white="FFF9EB",
    gold="EBB72D",
    brass="CC8731",
    oak="E9A65B",
    clay="EB6540",
    cherry="D32638",
    coral="FF7852",
    pink="FF97AB",
    lilac="B19BF1",
    iris="7743A8",
    blue="216ABD",
    pool="39C2E3",
    teal="159C8B",
    mint="6FE6B7",
    jade="238654",
    leaf="4BB450",
    lime="A1D84E",
    cocoa="85492E",
    night="193054",
    lemon="FFD04B",
    amber="FF9E21",
    spruce="125E46",
    shadow="4F3024",
    copper="A04D25",
    fuchsia="F33C80",
    tape="E9C590",
    pearl="FFFACC",
    nickel="87806D",
    plum="50336D",
    stone="CABB9C",
    moss="2B8845",
)
PLASTIC, METAL, LIGHT, INK, GLASS, PANE = range(6)


@lru_cache(None)
def color(name):
    return np.array(list(bytes.fromhex(PAINT.get(name, name))), dtype=float)


def unit(a):
    return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)


def matrix(rot):
    return turn(rot) if np.isscalar(rot) else rot


class Study(Drawing):
    """Use the same X/Y/Z drawing convention as plates.py. Keep parts separate for the pull-outs."""

    def __init__(self):
        super().__init__()
        self.finish = None

    def solid(self, rings, c, origin, rotation=0, normals=None, mat=None):
        R = matrix(rotation)
        q = np.asarray(rings, dtype=float)
        p = q @ R.T + origin
        if normals is None:
            around = np.roll(p, -1, axis=1) - np.roll(p, 1, axis=1)
            along = np.gradient(p, axis=0)
            normals = unit(np.cross(around, along))
            normals *= np.where(((p - p.mean((0, 1))) * normals).sum(-1, keepdims=True) < 0, -1, 1)
        else:
            normals = unit(np.asarray(normals) @ R.T)
        if isinstance(c, tuple):
            a, b = map(color, c)
            frac = q[..., 1:2]
            v = (frac - frac.min()) / max(1e-6, np.ptp(frac))
            paint = a + (b - a) * v
        else:
            paint = np.broadcast_to(color(c), q.shape)
        if mat is None:
            mat = (
                self.finish
                if self.finish is not None
                else METAL
                if c in ("gold", "brass", "steel", "nickel")
                else PLASTIC
            )

        def add(points, norms, col):
            self.parts[self.group].append((points, norms, col, mat))

        # Keep the end caps flat, including the edges of brass bands and the printed page.
        for k in (0, -1):
            face = p[k]
            C = face.mean(0)
            normal = unit(C - p.mean((0, 1)))
            t = np.stack([np.broadcast_to(C, face.shape), face, np.roll(face, -1, axis=0)], axis=1)
            if np.ptp(face, axis=0).max() > 1e-4:
                cap = np.stack(
                    [np.broadcast_to(paint[k].mean(0), face.shape), paint[k], np.roll(paint[k], -1, axis=0)], axis=1
                )
                add(t, np.broadcast_to(normal, t.shape), cap)

        def sides(v):
            a, b = v[:-1], v[1:]
            u, w = np.roll(a, -1, 1), np.roll(b, -1, 1)
            return np.stack((a, b, u, u, b, w), axis=2).reshape(-1, 3, 3)

        add(sides(p), sides(normals), sides(paint))

    def box(self, c, x, y, z, w, h, d, a=0, cut=0.09):
        # Circular corners in elevation and a short, smooth bevel toward each face.
        k = min(w, h) * min(0.49, cut)
        b = min(k * 0.84, d * 0.23, 2.2)
        u = np.array([radians(90 * i + t) for i in range(4) for t in (0, 30, 60, 90)])
        centers = np.repeat([[1, 1], [-1, 1], [-1, -1], [1, -1]], 4, axis=0) * [w / 2 - k, h / 2 - k]
        arc = np.stack([np.cos(u), np.sin(u)], 1)
        rings, ns = [], []
        for sign, offset, nz in [
            (-1, b, 1),
            (-1, b * 0.27, 0.7),
            (-1, 0, 0),
            (1, 0, 0),
            (1, b * 0.27, 0.7),
            (1, b, 1),
        ]:
            t = d / 2 - b + (b if nz == 1 else 0.7 * b if nz else 0)
            rings.append(np.column_stack((centers + arc * (k - offset), np.full(len(u), sign * t))))
            ns.append(np.column_stack((arc * (1 - nz * nz) ** 0.5, np.full(len(u), sign * nz))))
        self.solid(rings, c, (x, y, z), a, ns)

    def oval(self, c, x, y, z, w, h, d, a=0, n=20):
        r = np.linspace(-pi / 2, pi / 2, 13)
        pts = np.empty((len(r), n, 3))
        pts[:, :, :2] = circle(n) * np.cos(r[:, None, None])
        pts[:, :, 2] = np.sin(r[:, None])
        self.solid(pts * [w / 2, h / 2, d / 2], c, (x, y, z), a, pts / [w, h, d])

    def lathe(self, c, x, y, z, profile, n=24, a=0):
        # Rounded lips, turned feet, wax tapers and other revolutions.
        prof = np.array(profile)
        pts = np.empty((len(prof), n, 3))
        pts[:, :, (0, 2)] = circle(n) * prof[:, None, :1]
        pts[:, :, 1] = prof[:, 1:2]
        self.solid(pts, c, (x, y, z), a)

    def pot(self, c, x, y, z, r1, r2, h, n=20, a=0):
        b = min(r1 * 0.13, r2 * 0.13, h * 0.22, 1.6)
        n = max(16, n) if n >= 8 else n
        self.lathe(c, x, y, z, [(r1 - b, 0), (r1, b), (r2, h - b), (r2 - b, h)], n, a)

    def ring(self, c, x, y, z, r, t=2, n=36, a=0):
        p = circle(max(28, n))
        s = circle(10)
        ns = np.empty((len(p), len(s), 3))
        ns[:, :, :2] = p[:, None, :] * s[:, 0:1]
        ns[:, :, 2] = s[:, 1]
        q = np.column_stack((p * r, np.zeros(len(p))))[:, None, :] + ns * t
        self.solid(np.vstack((q, q[:1])), c, (x, y, z), a, np.vstack((ns, ns[:1])))

    def path(self, c, pts, r):
        for p, q in zip(pts, pts[1:]):
            self.rod(c, p, q, r)
        for p in pts[1:-1]:
            self.oval(c, *p, 2 * r, 2 * r, 2 * r, n=12)

    def flat(self, c, x, y, z, points, depth=0.25):
        self.solid([[(u, v, w) for u, v in points] for w in (-depth / 2, depth / 2)], c, (x, y, z))

    def edge(self, c, x, y, z, w, h, t=1.4):
        for s in (-1, 1):
            self.box(c, x + s * (w - t) / 2, y, z, t, h, t)
            self.box(c, x, y + s * (h - t) / 2, z, w, t, t)

    def flatten(self, start, z, factor=0.04):
        # A printed motif or a cut-out on a lit screen. Depth only determines paint order.
        for t, n, col, mat in self.parts[self.group][start:]:
            t[:, :, 2] = z + (t[:, :, 2] - z) * factor


def collect(d, group=None):
    parts = d.parts[group] if group else sum(d.parts.values(), [])
    return (np.concatenate([p[k] for p in parts]) for k in range(3)), np.repeat(
        [p[3] for p in parts], [len(p[0]) for p in parts]
    )


@njit(cache=True)
def raster(p, ns, paint, mat, w, h, span):
    """Interpolated normals, warm key, two broad reflected light strips and local contact shade."""
    buf = np.zeros((h, w, 4), np.uint8)
    depth = np.full((h, w), -1.0e8)
    glow = np.zeros((h, w), np.uint8)
    has_pane = np.any(mat == PANE)
    pane = np.full((h, w), -1.0e8) if has_pane else np.empty((1, 1))
    for i, t in enumerate(p):
        x, y, z = t[0]
        a, b, c = t[1] - t[0]
        d, e, f = t[2] - t[0]
        det = a * e - b * d
        if abs(det) < 1e-8:
            continue
        material = mat[i]
        for v in range(max(0, int(y + min(0.0, b, e))), min(h, int(y + max(0.0, b, e)) + 1)):
            for u in range(max(0, int(x + min(0.0, a, d))), min(w, int(x + max(0.0, a, d)) + 1)):
                r = ((u - x) * e - (v - y) * d) / det
                s = ((v - y) * a - (u - x) * b) / det
                if r < -1.0e-6 or s < -1.0e-6 or r + s > 1.000001:
                    continue
                k = z + r * c + s * f
                if k <= depth[v, u]:
                    continue
                if material == PANE:
                    pane[v, u] = max(k, pane[v, u])
                    continue
                depth[v, u] = k
                weight = 1 - r - s
                nx, ny, nz = ns[i, 0] * weight + ns[i, 1] * r + ns[i, 2] * s
                length = max((nx * nx + ny * ny + nz * nz) ** 0.5, 1e-8)
                nx /= length
                ny /= length
                nz /= length
                if nz < 0:
                    nx, ny, nz = -nx, -ny, -nz
                key = max(0.0, -0.45 * nx + 0.73 * ny + 0.51 * nz)
                top = max(0.0, ny)
                side = max(0.0, 0.94 * nx + 0.22 * ny - 0.2 * nz)
                half = max(0.0, -0.26 * nx + 0.42 * ny + 0.868 * nz)
                diffuse = 0.752 + 0.335 * key + 0.03 * top + 0.065 * side
                spec = 13 * half**18 + 8 * (1 - nz) ** 2 + 10 * top**4
                bloom = 0
                if material == METAL:
                    stripe = abs(nx + 0.44 * nz - 0.05 * ny)
                    strip2 = abs(nx - 0.57 * nz)
                    spec = (
                        61 * half**16
                        + 38 * max(0.0, 1.0 - stripe * 3) ** 2
                        + 24 * max(0.0, 1.0 - strip2 * 6) ** 2
                        + 25 * top**4
                    )
                    diffuse -= 0.145 * max(0.0, 1 - abs(ny + 0.26) * 3)
                    diffuse += 0.085 * key
                    # Broad reflection along flat rails and stamped plates.
                    position = (u - w * 0.5 + 0.45 * (v - h * 0.5)) / span
                    diffuse += 0.09 * np.cos(18 * position + 0.6)
                elif material == LIGHT:
                    diffuse = 1.04
                    spec = 4
                    bloom = 160
                elif material == INK:
                    diffuse = 1.0
                    spec = 0
                elif material == GLASS:
                    diffuse = 0.98 + 0.08 * key
                    spec = 28 * half**6
                glow[v, u] = bloom
                for j in range(3):
                    rgb = paint[i, 0, j] * weight + paint[i, 1, j] * r + paint[i, 2, j] * s
                    buf[v, u, j] = min(255.0, rgb * diffuse + spec + (2 - j) * 2)
                buf[v, u, 3] = 255
    # Ambient shadow from neighbours. Exclude same-plane slopes and distant surfaces.
    for v in range(h):
        for u in range(w):
            if buf[v, u, 3] == 0 or glow[v, u]:
                continue
            shade = 0.0
            for radius in (0.009, 0.028, 0.062, 0.117):
                step = max(1, int(span * radius))
                for dx, dy in ((0, 1), (-1, 0), (1, 0), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                    x = u + step * dx
                    y = v + step * dy
                    if x < 0 or x >= w or y < 0 or y >= h:
                        continue
                    dz = depth[y, x] - depth[v, u]
                    if dz <= step * 0.34 or dz >= span * 0.38:
                        continue
                    shade += min(1.0, dz / step - 0.34) * (1.0 - dz / (span * 0.38)) * (1.15 if dy < 0 else 0.87)
            for j in range(3):
                buf[v, u, j] *= 1.0 - shade * (0.014 + 0.001 * j)
    if has_pane:
        for v in range(h):
            for u in range(w):
                if pane[v, u] <= depth[v, u]:
                    continue
                tint = (100.0, 189.0, 219.0)
                opacity = 0.51 if buf[v, u, 3] else 1.0
                for j in range(3):
                    buf[v, u, j] = buf[v, u, j] * (1 - opacity) + tint[j] * opacity
                if buf[v, u, 3] == 0:
                    buf[v, u, 3] = 136
    return buf, glow


def projection(angle):
    return turn(angle[1], 0) @ turn(-angle[0], 1)


def draw_view(img, data, rect, angle=(24, 14), scale=None, shadow=None, point=None):
    """Fit the view in its box. Return the true projected joint position for the callout."""
    x, y, w, h = rect
    pos, ns, paints, mats = data
    R = projection(angle)
    p = pos @ R.T
    lo, hi = p.min((0, 1)), p.max((0, 1))
    center = (hi + lo) / 2
    k = scale or min((w - 12) / (hi[0] - lo[0]), (h - 14) / (hi[1] - lo[1]))
    ss = 2
    p = (p - center) * [k * ss, -k * ss, k * ss] + [w * ss / 2, h * ss / 2, 0]
    pixels, glow = raster(p, ns @ R.T, paints, mats, w * ss, h * ss, max((hi - lo)[:2]) * k * ss)
    tile = Image.fromarray(pixels).resize((w, h), Image.Resampling.LANCZOS)
    if shadow:
        if shadow == "wall":
            mask = tile.getchannel("A").point(lambda v: v * 0.21).filter(ImageFilter.GaussianBlur(w * 0.019))
            img.paste(
                "#795037",
                (x + int(w * 0.012), y + int(w * 0.02), x + w + int(w * 0.012), y + h + int(w * 0.02)),
                mask,
            )
        elif shadow != "ceiling":
            # Profile at the contact surface, so a tall stem doesn't cast a shade as wide as its top.
            feet = p[pos[:, :, 1] < pos[:, :, 1].min() + 0.046 * np.ptp(pos[:, :, 1])]
            left, right = feet[:, 0].min() / ss, feet[:, 0].max() / ss
            base = y + int(feet[:, 1].max() / ss)
            for width, dy, alpha in [(1.15, 0.075, 44), (0.91, 0.044, 74)]:
                mask = Image.new("L", (w + 80, 160))
                cx = (left + right) * 0.5 + 40
                rx = (right - left) * 0.5 * width
                ry = max(4, dy * (right - left))
                ImageDraw.Draw(mask).ellipse((cx - rx, 80 - 2.3 * ry, cx + rx, 80 + 0.1 * ry), alpha)
                img.paste(
                    "#855433",
                    (x - 40, base - 80, x + w + 40, base + 80),
                    mask.filter(ImageFilter.GaussianBlur(ry * 0.57)),
                )
    img.paste(tile, (x, y), tile)
    if glow.any():
        # A little bloom on the board, without overexposing the show itself.
        mask = Image.fromarray(glow).resize((w, h)).filter(ImageFilter.GaussianBlur(min(w, h) * 0.04))
        halo = mask.point(lambda a: a * 0.78)
        halo.paste(0, (0, 0, w, h), tile.getchannel("A"))
        img.paste("#FFCB63", (x, y, x + w, y + h), halo)
    if point is not None:
        return tuple(((R @ point - center)[:2] * [k, -k] + [x + w * 0.5, y + h * 0.5]).round().astype(int))
