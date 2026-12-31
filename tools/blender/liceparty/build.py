"""The party louse and its hat (form.py, design/art/surprises/liceparty/01_design_sheet.png) -> src/shared/meshes/Lice.luau

    blender -b --factory-startup --python-exit-code 1 -P tools/blender/liceparty/build.py

One module, taken apart by tag ("Lice:one"): "one" and "two" are the whole body in the two steps of its walk, "coral", "gold" and
"pink" the hat; "table", "cake", "cup" (white: tint it), "pizza" and "cookies" the party. Studs, nose -Z, the table's player side +Z. A body's
origin is between its feet, a hat's is its seat, the food's is its foot. Open shells and flat legs: draw them all DoubleSided."""
import math
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
import form as F  # noqa: E402
import meshkit  # noqa: E402

OUT = HERE.parents[2] / "src/shared/meshes"
TAGS = ["one", "two", "coral", "gold", "pink", *F.PIECES]
MOST = 160  # triangles of a louse with its hat: six of them are no more than the three guests of the first look
P, T, COL, TAG = [], [], [], []


def add(points, faces, color, tag, away):
    """color = one hex or one for each point. Every face is turned to look away from `away`."""
    at = len(P)
    points = [np.asarray(p, float) for p in points]
    for f in faces:
        a, b, c = (points[i] for i in f)
        if np.cross(b - a, c - a) @ ((a + b + c) / 3 - away) < 0:
            f = f[::-1]
        T.append([at + i for i in f])
    P.extend(points)
    COL.extend([color] * len(points) if isinstance(color, str) else color)
    TAG.extend([TAGS.index(tag)] * len(points))


def shell(tag):
    """Head, chest and plates in one skin from nose to tail: a dark rim, pale tops and a darker, narrower seam between two plates."""
    (_, hy, hz), (hw, hh, hl) = F.HEAD
    (_, ty, tz), (tw, th, _) = F.THORAX
    y, high, long_ = F.PLATE
    rows = [(hz - hl * 0.82, hw * 0.66, hy + hh * 0.5, F.TAN), (hz, hw, hy + hh, F.TAN), (hz + hl * 0.78, hw * 0.78, hy + hh * 0.6, F.SHADE),
            (tz, tw, ty + th, F.SHADE), (tz + 0.085, tw * 0.94, ty + th * 0.75, F.DARK)]
    for i, (z, wide) in enumerate(F.PLATES):
        rows.append((z, wide, y + high, F.TAN))
        if i + 1 < len(F.PLATES):
            z2, wide2 = F.PLATES[i + 1]
            rows.append(((z + z2) / 2 + 0.012, min(wide, wide2) * 0.86, y + high * 0.72, F.SHADE))
    points, colors, faces = [], [], []
    for z, w, top, c in rows:
        points += [(-w, 0.055, z), (-w * 0.68, top * 0.93, z), (w * 0.68, top * 0.93, z), (w, 0.055, z)]
        colors += [F.DARK, c, c, F.DARK]
    for i in range(len(rows) - 1):
        for k in range(3):
            a, b, c, d = 4 * i + k, 4 * i + k + 1, 4 * i + k + 4, 4 * i + k + 5
            faces += [[a, b, c], [b, d, c]]
    z, wide = F.PLATES[-1]
    tail = len(points)
    points += [(-wide * 0.5, 0.06, z + long_ * 0.95), (wide * 0.5, 0.06, z + long_ * 0.95)]
    colors += [F.DARK, F.DARK]
    a = tail - 4
    faces += [[a, a + 1, tail], [a + 1, tail + 1, tail], [a + 1, a + 2, tail + 1], [a + 2, a + 3, tail + 1], [0, 1, 3], [1, 2, 3]]
    add(points, faces, colors, tag, np.array([0, -2.0, 0]))


def ribbon(points, widths, color, tag):
    """A flat strip that lies along the hair; a width of 0 ends it in a point."""
    points = [np.asarray(p, float) for p in points]
    out, faces = [], []
    for i, p in enumerate(points):
        way = points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]
        side = np.array([way[2], 0, -way[0]]) / math.hypot(way[0], way[2])
        out += [p + side * widths[i], p - side * widths[i]] if widths[i] else [p]
    for i in range(len(points) - 1):
        a = 2 * i
        faces += [[a, a + 1, a + 2], [a + 1, a + 3, a + 2]] if widths[i + 1] else [[a, a + 1, a + 2]]
    add(out, faces, color, tag, sum(points) / len(points) - [0, 5, 0])


def louse(tag, step):
    shell(tag)
    for side in (-1, 1):
        for k in range(3):
            ribbon(F.leg(k, side, step), [0.040, 0.043, 0.036, 0], F.DARK, tag)
        ribbon([np.array(p) * [side, 1, 1] for p in F.FEELER], [0.022, 0.022, 0], F.DARK, tag)
        x, y, z, r = F.EYE
        out = np.array([side * 0.55, 0.80, -0.25]) / math.sqrt(0.55 ** 2 + 0.80 ** 2 + 0.25 ** 2)
        u = np.cross(out, [0, 0, 1.0])
        u /= np.linalg.norm(u)
        v = np.cross(out, u)
        c = np.array([side * x, y + 0.012, z])
        add([c + r * 1.12 * (u * math.cos(a) + v * math.sin(a)) for a in (i * math.pi / 3 for i in range(6))], [[0, i, i + 1] for i in range(1, 5)], F.INK, tag, c - out)
        g = c + out * 0.008 + np.array([0.010, 0, -0.012])
        add([g + r * 0.42 * (u * math.cos(a) + v * math.sin(a)) for a in (i * 2 * math.pi / 3 for i in range(3))], [[0, 1, 2]], F.WHITE, tag, g - out)


def hat(tag, n=5):
    axis = np.array(F.hat_axis())
    u = np.array([1.0, 0, 0])
    v = np.cross(axis, u)
    r, h = F.HAT
    ring = lambda s: [axis * h * s + (u * math.cos(a) + v * math.sin(a)) * r * (1 - s) for a in ((i + 0.25) * 2 * math.pi / n for i in range(n))]
    middle, color = axis * h * 0.3, F.BANDS[tag.capitalize()]
    for i, (lo, hi) in enumerate(zip(F.STRIPES, F.STRIPES[1:])):
        c = F.CREAM if i % 2 else color
        if hi < 1:
            add(ring(lo) + ring(hi), [f for k in range(n) for f in ([k, (k + 1) % n, n + k], [(k + 1) % n, n + (k + 1) % n, n + k])], c, tag, middle)
        else:
            add(ring(lo) + [axis * h], [[k, (k + 1) % n, n] for k in range(n)], c, tag, middle)
    c = axis * (h + F.POM * 0.3)
    add([c + F.POM * 1.15 * d for d in (axis, -axis, u, v, -u, -v)], [[p, 2 + k, 2 + (k + 1) % 4] for p in (0, 1) for k in range(4)], F.CREAM, tag, c)


def piece(tag):
    for corners, color, middle in F.rings(tag):  # flat shaded, so no point is shared; studs, so out of body lengths first
        add(np.array(corners) / F.LENGTH, [[0, i, i + 1] for i in range(1, len(corners) - 1)], color, tag, np.array(middle) / F.LENGTH)


def main():
    louse("one", 0)
    louse("two", 1)
    for tag in TAGS[2:5]:
        hat(tag)
    for tag in F.PIECES:
        piece(tag)
    p, t, tag = np.array(P) * F.LENGTH, np.array(T), np.array(TAG)
    n = len(p)
    normals = np.zeros_like(p)
    count = {}
    for i, name in enumerate(TAGS):  # each by itself: they lie on top of each other
        use = tag == i
        mine = (use.cumsum() - 1)[t[use[t[:, 0]]]]
        normals[use] = meshkit.smooth_normals(p[use], mine)
        count[name] = len(mine)
        print(name, use.sum(), "vertices", len(mine), "triangles", np.round(np.ptp(p[use], axis=0), 3), "studs, middle", np.round((p[use].min(0) + p[use].max(0)) / 2, 4))
    most = count["one"] + count["coral"]
    party = count["table"] + sum(count[f[0]] for f in F.SERVED)
    print("one louse:", most, "triangles; the table with its food:", party, "; all of it:", party + 6 * most)
    area = np.linalg.norm(np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]), axis=1)
    assert most <= MOST and party + 6 * most < 1400 and count["one"] == count["two"] and area.min() > 1e-7 and (np.ptp(tag[t], axis=1) == 0).all()
    assert np.isfinite(p).all() and np.linalg.norm(normals, axis=1).min() > 0.99 and abs(p[tag < 2, 1].min()) < 1e-6
    colors, ids = np.unique(COL, return_inverse=True)
    mesh = dict(positions=p, normals=normals, tris=t, tags=TAGS, tag=tag, bones=[(k, None, (0, 0, 0)) for k in TAGS], colors=list(colors), color=ids.ravel(),
                uvs=np.zeros((n, 2)), skin_ids=np.column_stack((tag, np.zeros((n, 3), int))), skin_w=np.tile([1.0, 0, 0, 0], (n, 1)))
    v3 = lambda *a: "{%s}" % ", ".join("%.4g" % x for x in a)
    FIELDS = "\tseat = %s,\n\tserved = { -- piece, where on the table, tint, and how it flies: studs a second right, up, toward the player; radians a second\n" % v3(*np.array(F.SEAT) * F.LENGTH)
    for (name, x, z, tint), fly in zip(F.SERVED, F.SMACKED[1:]):
        FIELDS += '\t\t{"%s", %s, %s, %s},\n' % (name, v3(x, F.TOP, z), '"%s"' % tint if tint else "false", v3(*fly))
    FIELDS += "\t},\n\tsmacked = %s,\n\tguests = {%s}, -- degrees round the table from the player's side, studs from its middle\n" % (v3(*F.SMACKED[0]), ", ".join(v3(*g) for g in F.GUESTS))
    print(meshkit.write_luau(str(OUT), "Lice", mesh, "liceparty/build.py", fields=FIELDS))


if __name__ == "__main__":
    main()
