"""The turning part of the barber's pole on the shop front (shared/Street, client/Intro): src/shared/meshes/BarberPole.luau.

    blender -b --factory-startup --python-exit-code 1 -P tools/blender/barber_pole.py

Two tags. "stripes": four bands winding up a drum; turned about +Y by Street.poleTurn they climb. "sheen": the light on the glass in front of it,
which stands still. In studs, y = 0 is the middle of the glass; both ends of the drum are hidden in the caps.
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import gum

CREAM, RED, BLUE = (np.array(c) / 255 for c in ((250, 242, 222), (214, 62, 66), (70, 104, 190)))
BANDS = [CREAM, RED, CREAM, BLUE]
RADIUS, HALF, PITCH, SIDES = .31, 1.68, 1.6, 18     # PITCH = how far a band climbs in one time round
GLASS, SHINE = .335, 1.42
STREAKS = [(148, 166, 4), (137, 142, 1)]            # degrees from +Z towards +X, columns: up and to the left of whoever stands in the street


def around(r, a, y):
    return (r * math.sin(a), y, r * math.cos(a)), (math.sin(a), 0, math.cos(a))


def mesh(quads):
    """quads = [(four (radius, angle, y), colour)], counter-clockwise from outside."""
    P, N, C, T = [], [], [], []
    for corners, color in quads:
        if all(c[2] == corners[0][2] for c in corners):         # wholly beyond an end
            continue
        o = len(P)
        for c in corners:
            p, n = around(*c)
            P.append(p); N.append(n); C.append(color)
        for t in ((0, 1, 2), (0, 2, 3)):
            a, b, c = (np.array(P[o + i]) for i in t)
            if np.linalg.norm(np.cross(b - a, c - a)) > 1e-6:
                T.append([o + i for i in t])
    return np.array(P), np.array(N), np.array(C), np.array(T)


def stripes():
    step, wide, quads = 2 * math.pi / SIDES, PITCH / len(BANDS), []
    keep = lambda y: min(max(y, -HALF), HALF)
    for i in range(SIDES):
        up = lambda k, b: keep(-HALF - PITCH + b * wide + (i + k) / SIDES * PITCH)
        for b in range(math.ceil((2 * HALF + PITCH) / wide) + 1):
            quads.append(([(RADIUS, (i + k) * step, up(k, b + u)) for k, u in ((0, 0), (1, 0), (1, 1), (0, 1))], BANDS[b % len(BANDS)]))
    return mesh(quads)


def sheen():
    quads = []
    for a, b, n in STREAKS:
        top = lambda k: SHINE - .12 * (2 * k / n - 1) ** 2      # round ends
        at = lambda k: math.radians(a + (b - a) * k / n)
        for k in range(n):
            quads.append(([(GLASS, at(k), -top(k)), (GLASS, at(k + 1), -top(k + 1)), (GLASS, at(k + 1), top(k + 1)), (GLASS, at(k), top(k))], np.ones(3)))
    return mesh(quads)


if __name__ == "__main__":
    gum.save("BarberPole", [("stripes", *stripes()), ("sheen", *sheen())], "barber_pole.py")
