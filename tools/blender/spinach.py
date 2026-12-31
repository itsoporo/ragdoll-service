"""The spinach leaf stuck in a customer's teeth: src/shared/meshes/Spinach.luau (client/CustomerView draws it).

    blender -b --factory-startup -P tools/blender/spinach.py

In studs. The stalk's end, between the two rows of teeth, is the origin; -Z out of the mouth, -Y down: it comes out over the lower lip and hangs
down with its face to the stylist. Lime with a pale rib on a wider ink card: that outline is what parts it from teeth, skin and any beard.
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import gum
import meshkit as mk

LONG, WIDE, STALK, RIM = .52, .215, .028, .034     # length, half widths, how far the ink stands out
LIME, PALE, EDGE, INK = (np.array(mk.hex_rgb(h)) / 255 for h in ("#7FE62E", "#DDFF9A", "#5CC41F", "#2A2140"))
ROWS, COLS = 18, 9


def half(y):                                       # half width of the leaf, y along it from the stalk
    s = np.clip((y / LONG - .2) / .8, 0, 1)
    blade = WIDE * np.sin(np.pi * s ** .62) ** .75 * (1 + .07 * np.sin(s * 19))
    return np.where((y < 0) | (y > LONG), -1, np.maximum(blade, STALK * (y < .5 * LONG)))


def outline(y):                                    # the same, RIM wider all round
    d = np.linspace(-RIM, RIM, 41)
    return max(0, np.max(np.where(half(y + d) < 0, 0, half(y + d) + np.sqrt(RIM ** 2 - d ** 2 + 1e-9))))


STEPS = np.linspace(0, 1, 200)
TURN = np.radians(12 + 62 * mk.smoothstep(0, .55, STEPS))       # out first, then down
WAY = np.stack([-np.sin(TURN), -np.cos(TURN)], 1)               # (y, z)
LINE = np.concatenate([[[0, 0]], np.cumsum(WAY[:-1], 0) * LONG / 199])


def bend(x, y, h):                                 # a point of the flat leaf, h over its face
    k = np.clip(y / LONG, 0, 1) * 199
    at = np.stack([np.interp(k, np.arange(200), LINE[:, i]) for i in (0, 1)], 1) + WAY[np.round(k).astype(int)] * (y - np.clip(y, 0, LONG))[:, None]
    way = WAY[np.round(k).astype(int)]
    return np.stack([x, at[:, 0] - way[:, 1] * h, at[:, 1] + way[:, 0] * h], 1)


def card(lo, hi, width, face, back, colour):       # a closed slab: its face and its back, sewn along the edge
    ys, us = np.linspace(lo, hi, ROWS), np.linspace(-1, 1, COLS)
    y, u = (a.ravel() for a in np.meshgrid(ys, us, indexing="ij"))
    w = np.array([max(float(width(v)), .002) for v in ys]).repeat(COLS)
    front, rear = bend(u * w, y, face(u, y)), bend(u * w, y, np.full(len(y), back))
    P, n, T = np.concatenate([front, rear]), len(y), []
    quad = lambda a, b, c, d: T.extend([(a, b, c), (a, c, d)])
    for r in range(ROWS - 1):
        for c in range(COLS - 1):
            a = r * COLS + c
            quad(a, a + 1, a + COLS + 1, a + COLS)
            quad(n + a, n + a + COLS, n + a + COLS + 1, n + a + 1)
        for a, b in ((r * COLS, (r + 1) * COLS), ((r + 2) * COLS - 1, (r + 1) * COLS - 1)):
            quad(a, b, n + b, n + a)
    for c in range(COLS - 1):
        quad(c + 1, c, n + c, n + c + 1)
        a = (ROWS - 1) * COLS + c
        quad(a, a + 1, n + a + 1, n + a)
    T = np.array(T)
    if np.cross(P[T[0, 1]] - P[T[0, 0]], P[T[0, 2]] - P[T[0, 0]])[2] > 0:       # the face looks out of the mouth
        T = T[:, ::-1]
    N = mk.smooth_normals(P, T)
    return P, N, np.concatenate([colour(u, y), colour(np.ones(n), y)]), T


def green(u, y):
    rib = np.clip(1.25 - np.abs(u) * 5, 0, 1)[:, None] * .9
    edge = np.clip(np.abs(u) * 2 - 1, 0, 1)[:, None]
    C = LIME + (EDGE - LIME) * edge
    return C + (PALE - C) * rib


if __name__ == "__main__":
    leaf = card(0, LONG, half, lambda u, y: .016 + .022 * np.sqrt(np.clip(1 - u ** 2, 0, 1)) - .012 * np.exp(-(u * 7) ** 2), .004, green)
    ink = card(-RIM * .3, LONG + RIM * .95, outline, lambda u, y: np.full(len(y), .008), -.014, lambda u, y: np.tile(INK, (len(y), 1)))
    gum.save("Spinach", [("leaf", *leaf), ("ink", *ink)], "spinach.py")
