"""Bird profiles. Folded wings carry overlapping coverts and flight feathers."""

from kit import SIDES, INK, GLINT, tint
from paws import X, Y, bow


def feet(g, x, y, width, c, k=1, claws=False, web=False):
    for s, side in SIDES:
        z = s * width
        g.part("leg" + side, (x, y, z))
        g.loft(
            c,
            [
                (x, y - 8, z, 6 * k, 6 * k),
                (x, y + 3, z, 5 * k, 5 * k),
                (x + 1, 270, z, 3.6 * k, 3.6 * k),
                (x - 1, 277, z, 5 * k, 5 * k),
                (x - 3, 282, z, 6 * k, 6 * k),
            ],
            8,
            Y,
        )
        if web:
            g.loft(
                c,
                [
                    (x - 26, 283, z, 10, 1.7),
                    (x - 22, 282, z, 14, 3),
                    (x - 14, 281, z, 11, 3),
                    (x - 3, 280, z, 7, 4),
                    (x + 6, 281, z, 0, 0),
                ],
                10,
                X,
            )
            for d in [-1, 0, 1]:
                g.loft(
                    tint(c, 1.04),
                    [
                        (x - 26, 283, z + d * 10, 0, 0),
                        (x - 23, 282, z + d * 10, 1.9, 2),
                        (x - 9, 279, z + d * 4, 2, 2),
                        (x, 278, z, 0, 0),
                    ],
                    6,
                    X,
                )
        else:
            for d in (-1, 0, 1):
                length = k * (22 - abs(d) * 5)
                dz = d * 10 * k
                g.loft(
                    c,
                    [
                        (x, 279, z, 3 * k, 3 * k),
                        (x - length * 0.51, 279, z + dz * 0.6, 2.9 * k, 3 * k),
                        (x - length, 281, z + dz, 2.5 * k, 2.7 * k),
                        (x - length - 3 * k, 283, z + dz, 1.8 * k, 2 * k, INK if claws else c),
                        (x - length - 4 * k, 285, z + dz, 0, 0, INK if claws else c),
                    ],
                    6,
                    (-1, 0, 0),
                )
            g.loft(c, [(x - 3, 279, z, 4 * k, 3.5 * k), (x + 5 * k, 279, z, 3 * k, 3 * k), (x + 11 * k, 284, z, 0, 0)], 6, X)


def feather(g, c, a, b, w, h, n=8):
    x, y, z = a
    dx, dy, dz = [v - u for u, v in zip(a, b)]
    g.loft(
        c,
        [
            (x + dx * t, y + dy * t, z + dz * t, r * w, r * h)
            for t, r in [(0, 0), (0.14, 0.74), (0.35, 1), (0.64, 0.86), (0.87, 0.49), (1, 0)]
        ],
        n,
        X,
    )


def wings(g, hinge, rows):
    for s, side in SIDES:
        x, y, z = hinge
        g.part("wing" + side, (x, y, z * s))
        for c, x1, y1, z1, x2, y2, z2, w, h in rows:
            feather(g, c, (x1, y1, z1 * s), (x2, y2, z2 * s), w, h, 7 if g.name in ("velvet", "gala") else 8)


def suds(g):
    honey, ochre, cream, orange, foam = g.colors
    g.part("body", (484, 233, 0))
    g.loft(
        lambda x, y, z: cream if y > 239 or x < 452 else honey,
        [
            (423, 227, 0, 0, 0),
            (427, 227, 0, 15, 14),
            (438, 228, 0, 23, 24),
            (456, 231, 0, 29, 30),
            (480, 234, 0, 32, 31),
            (502, 235, 0, 31, 30),
            (524, 234, 0, 25, 24),
            (540, 230, 0, 16, 17),
            (550, 221, 0, 0, 0),
        ],
        14,
        X,
    )
    for z in [-10, 0, 10]:
        feather(g, honey, (503, 233, z), (556 - abs(z) * 0.5, 196 + abs(z) * 0.5, z), 10, 14, 8)
    g.part("head", (450, 210, 0))
    g.loft(
        lambda x, y, z: cream if x < 446 and y > 185 else honey,
        [
            (445, 156, 0, 0, 0),
            (446, 159, 0, 11, 11),
            (445, 165, 0, 16, 16),
            (445, 175, 0, 20, 20),
            (446, 184, 0, 19, 19),
            (450, 192, 0, 14, 14),
            (451, 200, 0, 13, 14),
            (450, 208, 0, 16, 17),
            (449, 218, 0, 21, 21),
            (449, 233, 0, 0, 0),
        ],
        12,
        Y,
    )
    g.eyes(433, 171, 13.8, 3.1, 46)
    g.loft(
        orange,
        [
            (402, 181, 0, 0, 0),
            (404, 182, 0, 9, 3),
            (410, 183, 0, 12, 4),
            (421, 182, 0, 10, 6),
            (427, 179, 0, 10, 9),
            (434, 182, 0, 7, 6),
        ],
        12,
        X,
    )
    g.loft(tint(orange, 0.78), [(404, 183, 0, 0, 0), (411, 185, 0, 11.5, 1.5), (425, 185, 0, 9, 2), (432, 186, 0, 0, 0)], 10, X)
    for s, _ in SIDES:
        g.ball(tint(orange, 0.58), (422, 176, s * 5.4), (1.65, 1, 1.1), 7, 4)
    for z, r in [(-10, 5.8), (0, 9), (10, 5.8)]:
        x, y = (442, 158) if z else (445, 152)
        g.ball(foam, (x, y, z), r, 8, 5)
        g.ball(GLINT, (x - r * 0.65, y - r * 0.68, z + r * 0.23), r * 0.16, 6, 3)
    wings(
        g,
        (473, 224, 25),
        [
            (ochre, 451, 228, 23, 537, 223, 15, 13, 21),
            (tint(ochre, 0.95), 460, 235, 26, 535, 221, 22, 10, 15),
            (tint(ochre, 1.06), 466, 228, 27, 542, 215, 24, 9, 11),
            (tint(honey, 0.96), 455, 220, 25, 529, 214, 27, 10, 10),
            (honey, 451, 218, 23, 503, 235, 35, 10, 11),
        ],
    )
    feet(g, 485, 259, 15, orange, 1.08, web=True)


def pip(g):
    cap, wing, rust, cream, red = g.colors
    g.part("body", (470, 223, 0))
    g.loft(
        lambda x, y, z: cream if x < 444 or y > 222 else cap,
        [
            (409, 216, 0, 0, 0),
            (414, 217, 0, 17, 18),
            (423, 217, 0, 28, 29),
            (439, 219, 0, 35, 37),
            (460, 220, 0, 37, 42),
            (482, 219, 0, 35, 41),
            (503, 221, 0, 28, 30),
            (520, 224, 0, 21, 20),
            (540, 228, 0, 0, 0),
        ],
        12,
        X,
    )
    for z in [-8, 0, 8]:
        g.loft(wing, [(498, 221, z, 4, 5), (520, 224, z, 8, 9), (563, 233, z, 6, 7), (567, 234, z, 4, 5)], 8, X)
    g.part("head", (438, 197, 0))
    g.loft(
        lambda x, y, z: cream if y > 174 and x < 435 else cap,
        [
            (437, 143, 0, 0, 0),
            (438, 146, 0, 14, 14),
            (438, 154, 0, 23, 23),
            (438, 166, 0, 28, 28),
            (439, 178, 0, 30, 30),
            (442, 190, 0, 29, 31),
            (445, 205, 0, 31, 32),
            (446, 216, 0, 0, 0),
        ],
        14,
        Y,
    )
    for s, _ in SIDES:
        g.loft(
            cream,
            [
                (409, 180, s * 8, 0, 0),
                (418, 181, s * 18, 8, 10),
                (430, 178, s * 23, 8, 13),
                (444, 175, s * 24, 6, 9),
                (450, 174, s * 23, 0, 0),
            ],
            10,
            X,
        )
    g.eyes(417, 165, 17, 3.8, 50)
    g.loft(wing, [(392, 171, 0, 0, 0), (405, 169, 0, 9, 7), (413, 169, 0, 12, 10), (416, 170, 0, 0, 0)], 10, X)
    g.loft(tint(wing, 0.75), [(393, 171, 0, 0, 0), (409, 175, 0, 9, 4), (414, 174, 0, 8, 6)], 10, X)
    bow(g, 442, 195, 32, 31, red, 1.23)
    wings(
        g,
        (461, 209, 28),
        [
            (wing, 441, 216, 23, 537, 228, 14, 15, 25),
            (tint(wing, 0.9), 450, 215, 32, 527, 232, 23, 9, 20),
            (tint(wing, 1.1), 451, 213, 32, 539, 224, 17, 10, 18),
            (rust, 448, 208, 32, 518, 211, 33, 11, 14),
            (tint(cap, 1.1), 444, 199, 31, 507, 201, 34, 12, 13),
            (cap, 444, 195, 27, 482, 203, 42, 8, 12),
        ],
    )
    feet(g, 470, 254, 16, wing, 0.92)


def hook(g, x, y, c, size):
    g.loft(
        c,
        [
            (x + dx * size, y + dy * size, 0, w * size, h * size)
            for dx, dy, w, h in [(5, -6, 4, 4), (0, -4, 6, 6), (-4, 0, 6, 5.5), (-6, 5, 4, 4), (-4, 12, 0, 0)]
        ],
        10,
    )
    g.ball(tint(c, 0.76), (x - 1, y + 4, 0), (4 * size, 4 * size, 4 * size), 8, 4)


def mousse(g):
    sage, lemon, teal, gold, milk = g.colors
    g.part("body", (460, 226, 0))
    g.loft(
        sage,
        [
            (403, 222, 0, 0, 0),
            (407, 223, 0, 16, 18),
            (418, 223, 0, 23, 27),
            (435, 224, 0, 28, 36),
            (450, 224, 0, 31, 40),
            (469, 228, 0, 30, 36),
            (490, 235, 0, 23, 26),
            (508, 243, 0, 17, 14),
            (523, 249, 0, 0, 0),
        ],
        14,
        X,
    )
    for z in (-7, 0, 7):
        feather(g, teal, (471, 238, z), (569 - abs(z) * 2, 262, z * 0.38), 9, 9)
    g.part("head", (432, 201, 0))
    g.loft(
        lambda x, y, z: lemon if x < 427 and y < 200 else sage,
        [
            (423, 157, 0, 0, 0),
            (423, 160, 0, 12, 12),
            (423, 167, 0, 20, 20),
            (424, 177, 0, 23, 24),
            (425, 188, 0, 24, 24),
            (429, 199, 0, 24, 24),
            (433, 210, 0, 24, 24),
            (435, 223, 0, 0, 0),
        ],
        14,
        Y,
    )
    g.eyes(412, 176, 19, 3.6, 36)
    hook(g, 402, 181, gold, 1)
    g.loft(
        milk,
        [
            (404, 165, 0, 0, 0),
            (414, 159, 0, 9, 6),
            (426, 157, 0, 14, 8),
            (433, 155, 0, 9, 6),
            (431, 148, 0, 6, 4),
            (423, 143, 0, 0, 0),
        ],
        10,
    )
    g.loft(
        tint(milk, 0.98),
        [(407, 164, 1, 0, 0), (418, 158, 7, 6, 5), (430, 155, 5, 7, 6), (432, 150, 3, 5, 4), (425, 143, 0, 0, 0)],
        8,
    )
    wings(
        g,
        (438, 216, 25),
        [
            (tint(teal, 0.86), 425, 216, 18, 519, 241, 14, 13, 23),
            (tint(teal, 0.94), 432, 223, 27, 512, 248, 20, 9, 18),
            (teal, 438, 211, 27, 526, 238, 17, 10, 16),
            (tint(teal, 1.1), 428, 210, 28, 505, 225, 27, 10, 16),
            (tint(teal, 1.16), 423, 210, 24, 474, 231, 33, 12, 14),
        ],
    )
    feet(g, 452, 259, 13, "86755D", 0.9)


def velvet(g):
    mauve, plum, cream, ochre, coral = g.colors
    g.part("body", (475, 220, 0))
    g.loft(
        lambda x, y, z: cream if x < 459 or y > 244 else mauve,
        [
            (421, 214, 0, 0, 0),
            (426, 214, 0, 19, 23),
            (441, 216, 0, 29, 34),
            (461, 219, 0, 33, 40),
            (482, 223, 0, 33, 40),
            (502, 226, 0, 28, 31),
            (522, 237, 0, 21, 21),
            (539, 248, 0, 0, 0),
        ],
        14,
        X,
    )
    for z in [-9, 0, 9]:
        feather(g, plum, (475, 228, z), (552 - abs(z), 261, z), 11, 12)
    g.part("head", (448, 196, 0))
    g.loft(
        mauve,
        [
            (445, 143, 0, 0, 0),
            (445, 146, 0, 15, 16),
            (445, 153, 0, 24, 25),
            (445, 165, 0, 30, 31),
            (445, 179, 0, 31, 31),
            (448, 192, 0, 29, 28),
            (450, 207, 0, 27, 25),
            (452, 222, 0, 0, 0),
        ],
        14,
        Y,
    )
    # One heart-shaped disk with a medial notch above the bill.
    for s, _ in SIDES:
        g.loft(
            cream,
            [
                (424, 151, s * 13, 0, 0),
                (423, 153, s * 14, 8, 6),
                (422, 161, s * 11, 15, 10),
                (421, 173, s * 11, 17, 11),
                (421, 183, s * 9, 15, 10),
                (423, 195, s * 6, 9, 8),
                (424, 201, 0, 0, 0),
            ],
            10,
            Y,
        )
    g.eyes(411.7, 173, 12, 5.3, 77, "46302B", 1.06)
    hook(g, 415, 184, ochre, 0.82)
    g.loft(coral, [(434, 174, 0, 30, 30), (435, 174, 0, 31, 31), (441, 174, 0, 32, 32), (442, 174, 0, 31.5, 31.5)], 22, X)
    wings(
        g,
        (460, 209, 26),
        [
            (plum, 441, 207, 24, 541, 244, 14, 14, 29),
            (tint(plum, 0.92), 448, 220, 30, 534, 254, 26, 10, 18),
            (plum, 450, 210, 32, 550, 244, 17, 10, 19),
            (tint(plum, 1.07), 449, 206, 31, 533, 230, 29, 11, 17),
            (mauve, 443, 198, 26, 513, 219, 33, 13, 14),
            (tint(mauve, 1.05), 442, 204, 26, 482, 224, 39, 12, 13),
        ],
    )
    feet(g, 467, 252, 15, ochre, 0.99, True)


def ocellus(g, gold, blue):
    import math
    import numpy as np

    # Sample the actual folded feather surface before adding the coloured rings.
    bands = [("163758", 0, 0.34), (blue, 0.34, 0.53), (blue, 0.53, 0.68), (gold, 0.68, 0.84), (gold, 0.84, 1)]
    rings = {}
    n = 18
    for _, inner, outer in bands:
        for r in (inner, outer):
            if r in rings:
                continue
            rings[r] = []
            for i in range(n if r else 1):
                a = math.tau * i / n
                x = 536 + r * 16 * math.cos(a) - 2 * r * r
                z = 13.4 * r * math.sin(a) * (1 - 0.12 * math.cos(a))
                q = g.surface(np.array([x, 0, z]), np.array([0, -1, 0]))
                rings[r].append(q - [0, 1.3 - 0.45 * r**4, 0])
    for c, inner, outer in bands:
        a = len(g.points)
        b = a + len(rings[inner])
        ring = rings[inner] + rings[outer]
        g.points.extend(ring)
        g.colors_at.extend([c] * len(ring))
        g.tags.extend([g.active] * len(ring))
        for i in range(n):
            j = (i + 1) % n
            g.faces.append((a + i if inner else a, b + i, b + j))
            if inner:
                g.faces.append((a + i, b + j, a + j))


def gala(g):
    teal, bronze, gold, blue, ivory = g.colors
    g.part("body", (450, 224, 0))
    g.loft(
        lambda x, y, z: "9E8A5D" if y > 239 else teal,
        [
            (411, 211, 0, 0, 0),
            (415, 213, 0, 11, 15),
            (426, 217, 0, 15, 23),
            (439, 224, 0, 18, 24),
            (455, 225, 0, 19, 24),
            (469, 227, 0, 15, 19),
            (480, 232, 0, 11, 13),
            (494, 238, 0, 0, 0),
        ],
        12,
        X,
    )
    # The closed train tapers to a blunt tip just clear of the ground.
    g.loft(
        tint(teal, 0.8),
        [
            (453, 221, 0, 0, 0),
            (475, 233, 0, 16, 12),
            (494, 250, 0, 18, 15),
            (512, 263, 0, 18, 16),
            (534, 271, 0, 16, 12),
            (550, 275, 0, 10, 7),
            (560, 280, 0, 0, 0),
        ],
        12,
        X,
    )
    for s, _ in SIDES:
        feather(g, tint(teal, 0.91), (462, 224, s * 9), (529, 280, s * 9), 8, 12, 6)
        feather(g, teal, (469, 227, s * 10), (551, 281, s * 9), 8, 10, 6)
    # A single ocellus laid over the sloping top of the train.
    ocellus(g, gold, blue)
    g.part("head", (424, 195, 0))
    g.loft(
        teal,
        [
            (424, 153, 0, 0, 0),
            (424, 155, 0, 6, 7),
            (424, 160, 0, 10, 11),
            (424, 166, 0, 11, 12),
            (426, 172, 0, 9, 10),
            (427, 178, 0, 7, 8),
            (425, 188, 0, 7, 8),
            (423, 198, 0, 10, 11),
            (425, 211, 0, 13, 14),
            (429, 225, 0, 0, 0),
        ],
        10,
        Y,
    )
    for s, _ in SIDES:
        g.loft(
            ivory, [(411, 166, s * 3, 0, 0), (416, 167, s * 7, 3.5, 2.3), (425, 165, s * 9, 3, 4), (431, 161, s * 7, 0, 0)], 8, X
        )
    g.eyes(419, 161.4, 9.1, 2.35, 39)
    g.loft(gold, [(400, 169, 0, 0, 0), (405, 166, 0, 2.4, 2), (412, 164.5, 0, 4.6, 3.5), (416, 166, 0, 3, 2)], 10, X)
    for z in [-5, 0, 5]:
        end = 145 if not z else 147.6
        g.loft(gold, [(422, 155, z * 0.33, 1.35, 1.35), (422, end, z, 1, 1)], 6, (0, -1, 0))
        g.ball(gold, (422, end, z), 2.25, 6, 3)
    wings(
        g,
        (436, 214, 16),
        [
            (tint(bronze, 0.86), 427, 214, 14, 489, 244, 10, 10, 17),
            (tint(teal, 0.89), 443, 224, 18, 504, 247, 13, 8, 12),
            (teal, 445, 217, 19, 495, 237, 16, 8, 12),
            (bronze, 430, 214, 17, 477, 235, 21, 9, 12),
            (tint(bronze, 1.09), 428, 209, 16, 486, 223, 17, 10, 10),
            (tint(bronze, 1.18), 426, 208, 14, 464, 215, 22, 9, 8),
        ],
    )
    feet(g, 450, 241, 9, gold, 0.72)
