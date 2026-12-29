"""Orthographic construction drawings for gen_decor.py. No Blender or game assets."""

from functools import lru_cache
from math import cos, sin, radians, pi
from pathlib import Path

import numpy as np
from numba import njit
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parents[1] / "png/art/decor"
PALETTE = dict(
    ink="292939",
    slate="515765",
    steel="A5AFB1",
    cream="EADCBD",
    white="F4EEE0",
    gold="D5A450",
    brass="B58952",
    oak="BF8F65",
    clay="AE5A43",
    cherry="BE3E39",
    coral="D77059",
    pink="CE8588",
    lilac="A699BF",
    iris="74618D",
    blue="486F9B",
    pool="65ADB9",
    teal="318C89",
    mint="98C7AF",
    jade="24584B",
    leaf="55875A",
    lime="99B666",
    cocoa="684131",
    night="27394C",
    lemon="EABA50",
)
RGB = {k: tuple(bytes.fromhex(v)) for k, v in PALETTE.items()}
INK = "#" + PALETTE["ink"]
RARITY = ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
ODDS = [50, 30, 16, 3, 1]
BADGES = ["#645870", "#137566", "#345BA9", "#834494", "#A34D17"]


def turn(degrees, axis=2):
    a = radians(degrees)
    m = np.eye(3)
    i, j = (axis + 1) % 3, (axis + 2) % 3
    m[i, i] = m[j, j] = cos(a)
    m[i, j], m[j, i] = -sin(a), sin(a)
    return m


def circle(n):
    return np.array([(cos(i * 2 * pi / n), sin(i * 2 * pi / n)) for i in range(n)])


class Drawing:
    """Cross sections in illustration space (+X page right, +Y up, +Z out)."""

    def __init__(self):
        self.parts = {"body": []}
        self.joints = []
        self.group = "body"
        self.inks = []

    def joint(self, name, pivot, axis, motion, period, travel=0):
        self.group = name
        self.parts[name] = []
        self.joints.append(
            dict(name=name, parent="body", pivot=pivot, axis=axis, motion=motion, seconds=period, amplitude=travel)
        )

    def solid(self, rings, c, origin, rotation=0):
        if c not in self.inks:
            self.inks.append(c)
        r = np.array(rings)
        r = r @ (turn(rotation) if np.isscalar(rotation) else rotation).T + origin
        a, b = r[:-1], r[1:]
        u, v = np.roll(a, -1, 1), np.roll(b, -1, 1)
        triangles = [np.stack(f, 2).reshape(-1, 3, 3) for f in ((a, b, u), (u, b, v))]
        for end in [r[0], r[-1]]:
            triangles.append(np.stack([np.broadcast_to(end.mean(0), end.shape), end, np.roll(end, -1, 0)], 1))
        t = np.concatenate(triangles)
        normal = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        normal /= np.maximum(np.linalg.norm(normal, axis=1)[:, None], 1e-8)
        normal[(normal * (t.mean(1) - r.mean((0, 1)))).sum(1) < 0] *= -1
        self.parts[self.group].append((t, normal, RGB[c]))

    def box(self, c, x, y, z, w, h, d, a=0, cut=0.055):
        k = min(w, h) * cut
        outline = [
            (w / 2 - k, h / 2),
            (-w / 2 + k, h / 2),
            (-w / 2, h / 2 - k),
            (-w / 2, -h / 2 + k),
            (-w / 2 + k, -h / 2),
            (w / 2 - k, -h / 2),
            (w / 2, -h / 2 + k),
            (w / 2, h / 2 - k),
        ]
        # Narrow planed edge with a broken paint line at the outside corners.
        bevel = min(w * 0.028, h * 0.028, d * 0.12, 1.35)
        rings = []
        for sign, lip in [(-1, 1), (-1, 0), (1, 0), (1, 1)]:
            b = bevel * lip
            rings.append(
                [(i * (1 - 2 * b / w), j * (1 - 2 * b / h), sign * (d / 2 - bevel + b)) for i, j in outline]
            )
        self.solid(rings, c, (x, y, z), a)

    def oval(self, c, x, y, z, w, h, d, a=0, n=12):
        ring = circle(n)
        self.solid(
            [
                [(i * w * cos(t) / 2, j * h * cos(t) / 2, d * sin(t) / 2) for i, j in ring]
                for t in np.linspace(-pi / 2, pi / 2, 7)
            ],
            c,
            (x, y, z),
            a,
        )

    def pot(self, c, x, y, z, r1, r2, h, n=12, a=0):
        self.solid([[(r * i, t, r * j) for i, j in circle(n)] for r, t in [(r1, 0), (r2, h)]], c, (x, y, z), a)

    def disc(self, c, x, y, z, r, d=3, n=20):
        self.pot(c, x, y, z - d / 2, r, r, d, n, turn(90, 0))

    def rod(self, c, p, q, r):
        v = np.subtract(q, p)
        h = np.linalg.norm(v)
        axis = v / h
        side = np.cross(axis, [0, 0, 1] if abs(axis[2]) < 0.9 else [1, 0, 0])
        side /= np.linalg.norm(side)
        self.pot(c, *p, r, r, h, 8, np.array([side, axis, np.cross(side, axis)]).T)

    def ring(self, c, x, y, z, r, t=2, n=20):
        pts = [(x + r * i, y + r * j, z) for i, j in circle(n)]
        for p, q in zip(pts, pts[1:] + pts[:1]):
            self.rod(c, p, q, t)

    def bounds(self, scale, placement):
        # Include the complete swept volume. Coordinates below are still in page space.
        points = []
        for name, parts in self.parts.items():
            p = np.concatenate([t for t, _, _ in parts]).reshape(-1, 3)
            if name != "body":
                j = next(j for j in self.joints if j["name"] == name)
                axis = "XYZ".index(j["axis"])
                a = j["amplitude"]
                if j["motion"] == "slide":
                    delta = np.eye(3)[axis] * a
                    p = np.vstack((p + delta, p - delta))
                else:
                    if j["motion"] == "spin":
                        a = 180
                    pivot = np.array(j["pivot"])
                    p = np.vstack([(p - pivot) @ turn(deg, axis).T + pivot for deg in np.linspace(-a, a, 181)])
            points.append(p)
        p = np.vstack(points)
        lo, hi = p.min(0), p.max(0)
        origin = (hi + lo) / 2
        if placement == "wall":
            origin[2] = lo[2]
        else:
            origin[1] = hi[1] if placement == "ceiling" else lo[1]
        for j in self.joints:
            j["pivot"] = ((j["pivot"] - origin) * scale).round(4).tolist()
            if j["motion"] == "slide":
                j["amplitude"] = round(j["amplitude"] * scale, 4)
        return (np.ceil(((hi - lo) * scale + 0.002) * 20) / 20).tolist()


@njit(cache=True)
def raster(tris, colors, ids, w, h):
    depth = np.full((h, w), -1.0e8)
    labels = np.zeros((h, w), np.int32)
    pixels = np.full((h, w, 4), 255, np.uint8)
    pixels[:, :, 3] = 0
    for i, t in enumerate(tris):
        x, y, z = t[0]
        a, b, c = t[1] - t[0]
        d, e, f = t[2] - t[0]
        det = a * e - b * d
        if abs(det) < 1.0e-6:
            continue
        for v in range(max(0, int(y + min(0.0, b, e))), min(h, int(y + max(0.0, b, e)) + 1)):
            for u in range(max(0, int(x + min(0.0, a, d))), min(w, int(x + max(0.0, a, d)) + 1)):
                r, s = ((u - x) * e - (v - y) * d) / det, ((v - y) * a - (u - x) * b) / det
                if r >= -1e-6 and s >= -1e-6 and r + s <= 1.000001:
                    k = z + r * c + s * f
                    if k > depth[v, u]:
                        depth[v, u] = k
                        labels[v, u] = ids[i]
                        for j in range(3):
                            pixels[v, u, j] = colors[i, j]
                        pixels[v, u, 3] = 255
    # Dry, flecked enamel. Wear follows exposed edges, with occasional long scratches.
    for v in range(6, h - 6):
        for u in range(6, w - 6):
            label = labels[v, u]
            if not label:
                continue
            patch = ((u // 11) * 7127 + (v // 4) * 173 + label * 1999) % 97
            grain = ((u * 3719 + v * 173 + u * v * 43) % 101 - 50) * 0.17
            scratch = (u // 29 * 239 + v * 157 + label * 541) % 257 < 2
            rim = (
                label != labels[v - 5, u]
                or label != labels[v, u - 5]
                or label != labels[v + 4, u]
                or label != labels[v, u + 4]
            )
            wear = (rim and patch < 20) or scratch
            for j in range(3):
                value = pixels[v, u, j] + grain
                if wear:
                    value = value * 0.68 + (221 - 14 * j) * 0.32
                pixels[v, u, j] = min(255, max(0, value))
    for v in range(2, h - 2):
        for u in range(2, w - 2):
            label = labels[v, u]
            for dx, dy in [(1, 0), (-1, 0), (0, 1), (0, -1), (2, 0), (-2, 0), (0, 2), (0, -2)]:
                other = labels[v + dy, u + dx]
                if label and label != other and abs(dx + dy) == 1:
                    for j in range(3):
                        pixels[v, u, j] *= 0.61 if other == 0 else 0.76
                    break
    return pixels


def project(d, group, yaw, pitch):
    parts = d.parts[group] if group else sum(d.parts.values(), [])
    rotation = turn(pitch, 0) @ turn(-yaw, 1)
    tris = np.concatenate([t for t, _, _ in parts]) @ rotation.T
    normals = np.concatenate([n for _, n, _ in parts]) @ rotation.T
    labels = np.repeat(np.arange(1, len(parts) + 1), [len(t) for t, _, _ in parts])
    light = normals @ [-0.38, 0.68, 0.62]
    levels = 0.805 + 0.235 * light
    colors = np.array([rgb for _, _, rgb in parts])[labels - 1]
    colors = np.clip(colors * levels[:, None], 0, 255)
    return tris, colors, labels


def view(img, d, rect, angle=(30, 17), group=None, scale=None):
    x, y, w, h = rect
    t, c, labels = project(d, group, *angle)
    lo, hi = t.min((0, 1)), t.max((0, 1))
    k = scale or min((w - 12) / (hi[0] - lo[0]), (h - 12) / (hi[1] - lo[1]))
    t = (t - (lo + hi) / 2) * [2 * k, -2 * k, 2 * k] + [w, h, 0]
    tile = Image.fromarray(raster(t, c, labels, 2 * w, 2 * h)).resize((w, h), Image.Resampling.LANCZOS)
    img.paste(tile, (x, y), tile)


@lru_cache(None)
def font(size, style):
    return ImageFont.truetype({"B": "segoeuib", "M": "consolab", "R": "segoeui"}[style] + ".ttf", size)


def sheet(number, title, rows, path):
    bg, muted = "#FAF7F0", "#70647F"
    img = Image.new("RGB", (2680, 3490), bg)
    g = ImageDraw.Draw(img)

    def label(x, y, s, size=25, color=INK, style="B", anchor="lm", limit=9999):
        while g.textlength(s, font=font(size, style)) > limit:
            size -= 1
        g.text((x, y), s, font=font(size, style), fill=color, anchor=anchor)

    g.rounded_rectangle((36, 30, 156, 144), 24, INK)
    label(96, 83, f"{number:02}", 64, "white", "B", "mm")
    label(187, 50, "RAGDOLL SERVICE   /   STAMP COLLECTION     +     OBJECT STUDIES", 23, muted, "M")
    label(184, 103, title, 58)
    label(2640, 58, "STUDS    W × H × D     /     SIX ORTHOS SHARE SCALE PER ROW", 24, INK, "M", "rm")
    label(
        2640,
        103,
        "Assembly and rig details fit to panel    •    Cross marks the joint pivot",
        25,
        muted,
        "R",
        "rm",
    )
    rig = any(r["animated"] for r, d in rows)
    step = 263 if rig else 324
    for i, text in enumerate(["ITEM   /   MOUNT", "ASSEMBLY", "FRONT", "LEFT", "BACK", "RIGHT", "TOP", "UNDER"]):
        label(
            44 if not i else 373 + (i - 1) * step + step // 2, 194, text, 22, muted, "M", "lm" if not i else "mm"
        )
    if rig:
        label(2408, 194, "EXPLODED   /   JOINT", 22, muted, "M", "mm")
    for idx, (row, d) in enumerate(rows):
        y = 224 + idx * 320
        g.rounded_rectangle((30, y, 2650, y + 308), 19, "white", outline="#E6DDED", width=2)
        rank = RARITY.index(row["rarity"])
        label(53, y + 36, f"{number:02}.{idx + 1:02}  /  {row['rarity'].upper()}", 23, BADGES[rank], "M")
        label(51, y + 89, row["name"], 35, limit=308)
        label(53, y + 145, row["placement"].upper() + f"    +{rank + 1} MOOD", 22, muted, "M")
        label(53, y + 189, " × ".join(f"{n:g}" for n in row["sizeStuds"]), 24, INK, "M")
        for j, c in enumerate(d.inks):
            x = 53 + j * min(36, 292 // len(d.inks))
            g.rounded_rectangle(
                (x, y + 231, x + min(29, 277 // len(d.inks)), y + 261), 7, RGB[c], outline="#CFC4D4"
            )
        angles = [(30, 18), (0, 0), (-90, 0), (180, 0), (90, 0), (0, 90), (0, -90)]
        p = np.concatenate([t for parts in d.parts.values() for t, n, c in parts])
        k = min(step - 31, 262) / np.ptp(p, axis=(0, 1)).max()
        for col, a in enumerate(angles):
            x = 373 + step * col
            g.line((x, y + 27, x, y + 280), "#EEE9F2", 2)
            view(img, d, (x + 6, y + 11, step - 12, 286), a, scale=k if col else None)
        if rig:
            x = 2220
            g.rounded_rectangle((x, y + 8, 2641, y + 299), 15, "#F4F0FD")
            if row["animated"]:
                joint = row["joints"][0]
                label(x + 210, y + 34, joint["name"].upper() + "   /   " + joint["axis"], 22, "#634591", "M", "mm")
                # Side by side pull-out with a leader from the actual mount point.
                angle = (28, 19) if number != 2 or row["placement"] != "ceiling" else (27, -36)
                tris, _, _ = project(d, "body", *angle)
                lo, hi = tris.min((0, 1)), tris.max((0, 1))
                s = min(174 / (hi[0] - lo[0]), 176 / (hi[1] - lo[1]))
                center = turn(angle[1], 0) @ turn(-angle[0], 1) @ d.socket
                u, v = (center - (lo + hi) / 2)[:2] * [s, -s] + [x + 105, y + 147]
                g.line((u, v, x + 310, y + 147), "#9274D7", 3)
                view(img, d, (x + 12, y + 53, 186, 188), angle, "body", s)
                view(img, d, (x + 230, y + 53, 177, 188), angle, joint["name"])
                for col, r in [("white", 5), ("#D33462", 3)]:
                    g.line((u - 9, v, u + 9, v), col, r)
                    g.line((u, v - 9, u, v + 9), col, r)
                label(
                    x + 210,
                    y + 264,
                    f"BODY   +   {joint['motion'].upper()}  /  {joint['seconds']} s",
                    21,
                    "#634591",
                    "M",
                    "mm",
                )
            else:
                label(x + 210, y + 151, "ONE PIECE", 23, muted, "M", "mm")
    label(45, 3453, "SALON OBJECT LIBRARY     /     100 DESIGNS", 22, muted, "M")
    label(
        2640, 3453, "CONTACT FACE AT ORIGIN     •     SEE DECOR.JSON FOR LIMITS AND COLOURS", 22, muted, "M", "rm"
    )
    OUT.mkdir(parents=True, exist_ok=True)
    img.save(OUT / path)
