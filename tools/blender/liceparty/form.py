"""The louse, in body lengths: x its right, y out of the hair, z toward its tail (nose -Z), feet at y = 0. The design sheet draws
these numbers and build.py models them, so the two cannot drift apart."""
import math

LENGTH = 0.20  # studs from nose to tail; about 0.25 with the hat

TAN, SHADE, DARK, INK, WHITE = "#D8BC92", "#A98660", "#8A6040", "#2A2140", "#FFFFFF"  # plates, seams, legs and rim, eyes, glint
CREAM, BANDS = "#FFF6DC", dict(Coral="#FF7A59", Gold="#FFC83D", Pink="#EF5DA8")

HEAD = ((0, 0.090, -0.360), (0.142, 0.080, 0.130))  # middle, radii
THORAX = ((0, 0.095, -0.175), (0.195, 0.088, 0.120))
PLATES = [(-0.030, 0.238), (0.110, 0.272), (0.250, 0.242), (0.375, 0.165)]  # the abdomen: z, half width
PLATE = (0.098, 0.095, 0.098)  # height of the middle, half height, half length
EYE = (0.128, 0.120, -0.385, 0.040)  # x, y, z, radius
FEELER = [(0.070, 0.110, -0.450), (0.135, 0.130, -0.530), (0.200, 0.120, -0.560)]
LEGS = [  # hip, knee, ankle, claw of the right side, front to back: hooked, as if holding on to a hair
    [(0.13, 0.08, -0.240), (0.290, 0.130, -0.300), (0.360, 0.010, -0.410), (0.305, 0.0, -0.470)],
    [(0.15, 0.08, -0.165), (0.340, 0.135, -0.135), (0.435, 0.010, -0.170), (0.425, 0.0, -0.250)],
    [(0.15, 0.08, -0.080), (0.340, 0.130, 0.040), (0.420, 0.010, 0.135), (0.375, 0.0, 0.205)],
]
SWING = 0.055  # how far a foot is ahead or behind in the two steps of its walk
SEAT, TILT = (0, 0.140, -0.375), math.radians(58)  # the hat stands on the head and leans this far forward
HAT = (0.105, 0.310)  # radius, height
STRIPES = (0, 0.30, 0.58, 1)  # colour, cream, colour
POM = 0.050


def leg(k, side, step):
    """Leg k on side -1 or 1 in step 0 or 1: always three feet forward and three back, crosswise."""
    ahead = SWING * (1 if (k + (side > 0) + step) % 2 else -1)
    share = (0, 0.35, 1, 1)
    return [(side * x, y, z - ahead * s) for (x, y, z), s in zip(LEGS[k], share)]


def hat_axis():
    return (0, math.cos(TILT), -math.sin(TILT))


# The party table, in studs, standing at y = 0 with the player at +z. Every piece is a stack of rings:
# x, z, sides, turn (degrees), [(radius, y), ...], [colour of each band, two = by turns], colour of the lid or None
SKY, WOOD, SPONGE, ICING, PLATE_C, COOKIE, CHEESE, SALAMI, FLAME = "#45B8E6", "#7A4B2A", "#F0B45C", "#F27DB5", "#FFFDF4", "#C98236", "#FFD35A", "#E2492F", "#FFB52E"
TOP = 0.17  # height of the table top
PIECES = dict(
    table=[(x, z, 4, 0, [(0.024, 0), (0.024, 0.15)], [WOOD], None) for x in (-0.16, 0.16) for z in (-0.16, 0.16)]
    + [(0, 0, 12, 0, [(0.315, 0.085), (0.285, TOP)], [(SKY, CREAM)], SKY)],
    cake=[(0, 0, 8, 0, [(0.086, 0), (0.086, 0.045)], [SPONGE], None), (0, 0, 8, 0, [(0.096, 0.040), (0.088, 0.095)], [ICING], CREAM),
          (0, 0, 4, 0, [(0.016, 0.095), (0.016, 0.155)], [BANDS["Coral"]], None), (0, 0, 4, 0, [(0.006, 0.152), (0.028, 0.178), (0, 0.235)], [FLAME, CHEESE], None)],
    cup=[(0, 0, 6, 0, [(0.030, 0), (0.037, 0.045), (0.042, 0.080)], ["#FFFFFF", CREAM], "#7A3B2E"), (0.012, -0.010, 3, 0, [(0.007, 0.075), (0.007, 0.125)], ["#FFFFFF"], None)],
    cookies=[(0, 0, 8, 0, [(0.050, 0), (0.078, 0.014)], [PLATE_C], PLATE_C)]
    + [(x, z, 6, t, [(0.031, y), (0.027, y + 0.020)], [COOKIE], "#DDA052") for x, z, t, y in ((-0.030, 0.014, 0, 0.012), (0.032, 0.012, 20, 0.012), (0, -0.018, 40, 0.026))],
    pizza=[(0, 0, 8, 0, [(0.050, 0), (0.078, 0.014)], [PLATE_C], PLATE_C), (0, 0, 3, 90, [(0.072, 0.014), (0.070, 0.032)], [COOKIE], CHEESE)]
    + [(x, z, 5, 0, [(0.015, 0.031), (0.014, 0.036)], [SALAMI], SALAMI) for x, z in ((-0.018, -0.016), (0.020, -0.012), (0, 0.022))],
)
SERVED = [  # piece, x, z on the table, tint
    ("cake", 0, -0.075, None), ("cup", -0.195, -0.055, BANDS["Coral"]), ("cup", 0.195, -0.055, BANDS["Gold"]), ("pizza", -0.115, 0.125, None), ("cookies", 0.115, 0.125, None)]
GUESTS = [(28, 0.46), (-28, 0.46), (72, 0.49), (-72, 0.49), (112, 0.50), (-112, 0.50),  # the places to stand: degrees round the table from the player's side, studs from its middle
          (148, 0.60), (-148, 0.60), (50, 0.48), (-50, 0.48), (92, 0.50), (-92, 0.50), (130, 0.56), (-130, 0.56), (180, 0.66), (82, 0.74), (-82, 0.74), (108, 0.76), (-108, 0.76)]  # and more, where there is no hair at the first six
SMACKED = [  # when it is hit from the left: studs a second to the right, up, toward the player, and radians a second. The table, then SERVED
    (4.2, 2.2, 0.3, 9), (2.6, 3.7, 0.8, 7), (3.2, 3.0, -0.2, 12), (1.7, 3.4, 0.5, -14), (1.1, 2.9, 0.7, -9), (2.1, 2.5, 1.0, 10)]
GRAVITY = 14


def rings(piece):
    """Faces of a piece, each ([corners], colour, the middle of its stack): sides first, lid last."""
    out = []
    for x, z, n, turn, profile, bands, lid in PIECES[piece]:
        ring = lambda r, y: [(x + r * math.sin(a), y, z + r * math.cos(a)) for a in (math.radians(turn) + (i + 0.5) * 2 * math.pi / n for i in range(n))]
        middle = (x, sum(y for _, y in profile) / len(profile), z)
        for (a, b), color in zip(zip(profile, profile[1:]), bands):
            lo, hi = ring(*a), ring(*b)
            for i in range(n):
                j = (i + 1) % n
                out.append(([lo[i], lo[j], hi[j], hi[i]] if b[0] else [lo[i], lo[j], hi[0]], color if isinstance(color, str) else color[i % 2], middle))
        if lid:
            out.append((ring(*profile[-1]), lid, middle))
    return out
