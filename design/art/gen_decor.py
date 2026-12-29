"""Generate the Stamp collection design contract and technical plates. Run from any folder."""

import json
import sys
from math import sin, cos, radians
from pathlib import Path

import numpy as np

from plates import Drawing, PALETTE, RARITY, ODDS, circle, turn, sheet

CATALOG = dict(
    version=1,
    currency="Stamps",
    sources=["serve", "goal", "closeShift"],
    purchasable=False,
    selection="uniformWithinRarity",
    rarities=[dict(name=r, chancePercent=p) for r, p in zip(RARITY, ODDS)],
    mood=dict(unit="patiencePercent", cap=10, oncePerPlacedId=True),
    sizeOrder="width height depth",
    frame="X right, Y up, Z toward viewer",
    palette=PALETTE,
    categories=[],
    items=[],
)
F, W, C, H = "floor", "wall", "counter", "ceiling"
INK, G, A, S, T = "ink", "gold", "cream", "steel", "teal"
sides = (-1, 1)
COLLECTIONS = {}


def face(d, x, y, z, s):
    for i in sides:
        d.oval(INK, x + i * s * 0.38, y, z, s * 0.22, s * 0.34, s * 0.14)
        d.oval("coral", x + i * s * 0.65, y - s * 0.21, z, s * 0.26, s * 0.13, s * 0.09)
    d.oval(INK, x, y - s * 0.21, z, s * 0.28, s * 0.21, s * 0.13)


def star(d, c, x, y, z, r, n=5):
    if n != 6:
        rays = (circle(n * 2) @ turn(90)[:2, :2].T) * r
        rays[1::2] *= 0.46
        d.solid([[(u, v, w) for u, v in rays] for w in (-r * 0.09, r * 0.09)], c, (x, y, z))
        return
    for i, j in circle(n) @ turn(90)[:2, :2].T:
        d.rod(c, (x, y, z), (x + i * r * 0.67, y + j * r * 0.67, z), r * 0.22)
        d.oval(
            c,
            x + i * r * 0.62,
            y + j * r * 0.62,
            z,
            r * 0.48,
            r * 0.74,
            r * 0.45,
            np.degrees(np.arctan2(j, i)) - 90,
        )
    d.disc(c, x, y, z, r * 0.49, r * 0.44)


def fish(d, c, x, y, z, r):
    d.oval(c, x, y, z, 1.55 * r, r, 0.68 * r)
    for i in sides:
        d.oval(c, x - 0.81 * r, y + i * 0.21 * r, z, 0.41 * r, 0.86 * r, 0.19 * r, i * 38)
    d.oval(A, x + 0.35 * r, y + 0.09 * r, z + 0.27 * r, r * 0.42, r * 0.42, r * 0.21)
    d.disc(INK, x + 0.41 * r, y + 0.1 * r, z + 0.38 * r, r * 0.105, r * 0.06)
    d.oval("coral", x - 0.22 * r, y - 0.09 * r, z + 0.31 * r, r * 0.54, r * 0.29, r * 0.13, 25)


def emblem(d, m, x, y, z, r, c):
    """Shared screen actors, die cuts and trophy toppers."""

    def oval(col, u, v, w, h, a=0, dz=0):
        d.oval(col, x + r * u, y + r * v, z + r * dz, r * w, r * h, 0.25 * r, a)

    if m == "star":
        star(d, c, x, y, z, r)
    elif m == "fish":
        fish(d, c, x, y, z, r)
    elif m == "paw":
        oval(c, 0, -0.31, 1.18, 1)
        for i in [-1, 0, 1]:
            oval(c, i * 0.62, 0.58 - 0.3 * abs(i), 0.48, 0.66, -i * 32)
    elif m == "heart":
        for i in sides:
            oval(c, i * 0.31, 0.01, 0.99, 1.9, -i * 39)
    elif m == "sun":
        for i, j in circle(8):
            d.rod(c, (x + i * 0.69 * r, y + j * 0.69 * r, z), (x + i * r, y + j * r, z), r * 0.09)
        d.disc(c, x, y, z, r * 0.55, 0.2 * r)
        face(d, x, y, z + 0.105 * r, r * 0.51)
    elif m == "ufo":
        oval("pool", 0, 0.27, 1.07, 1.16)
        oval(c, 0, -0.09, 2, 0.76, 0, 0.15)
        for i in [-1, 0, 1]:
            oval("lemon", i * 0.51, -0.1, 0.24, 0.24, 0, 0.27)
    elif m == "bow":
        for i in sides:
            oval(c, i * 0.5, 0.06, 0.81, 1.35, -i * 25)
            oval(c, i * 0.31, -0.45, 0.42, 0.94, i * 33)
        oval(G, 0, 0, 0.62, 0.72, 0, 0.15)
    elif m == "toast":
        d.box("cocoa", x, y, z, 1.46 * r, 1.52 * r, 0.21 * r)
        d.box(c, x, y, z + 0.12 * r, 1.27 * r, 1.32 * r, 0.12 * r)
        oval(c, 0, 0.54, 1.66, 0.75, 0, 0.08)
        face(d, x, y, z + 0.2 * r, r * 0.74)
    elif m == "cloud":
        for i in [-1, 0, 1]:
            oval(c, i * 0.49, 0.18 - 0.27 * abs(i), 1, 1.22 - 0.36 * abs(i))
        face(d, x, y, z + 0.14 * r, r * 0.78)
    elif m == "comet":
        for i in range(3):
            d.box(c, x - r * 0.36, y + r * (0.23 * i - 0.23), z, 1.4 * r, r * 0.14, r * 0.11, 12)
        star(d, "lemon", x + r * 0.37, y + r * 0.14, z + r * 0.2, r * 0.71)
    else:
        raise ValueError(m)


def collection(key, title, entries, draw):
    COLLECTIONS[key] = entries, draw
    num = len(CATALOG["categories"]) + 1
    file = f"{num:02}_{key}.png"
    CATALOG["categories"].append(dict(id=key, name=title, sheet="design/png/art/decor/" + file))
    rows = []
    for i, (name, placement, scale, note, *params) in enumerate(entries):
        d = Drawing()
        draw(d, i, placement, *params)
        assert len(d.joints) <= 1
        if d.joints:
            d.socket = np.array(d.joints[0]["pivot"])
        w, h, z = d.bounds(scale / 100, placement)
        rank = [0, 0, 0, 0, 1, 1, 1, 2, 2, 3 + (num % 2)][i]
        row = dict(
            id="stamp_" + name.lower().replace(" ", "_").replace("-", "_"),
            name=name,
            category=key,
            row=i + 1,
            rarity=RARITY[rank],
            moodBonus=rank + 1,
            placement=placement,
            sizeStuds=[w, h, z],
            footprintStuds=[w, h if placement == W else z],
            colors=d.inks,
            animated=bool(d.joints),
            joints=d.joints,
            detail=note,
        )
        rows.append((row, d))
        CATALOG["items"].append(row)
    assert len(rows) == 10
    if __name__ == "__main__" and (not sys.argv[1:] or key in sys.argv[1:]):
        sheet(num, title, rows, file)
        print(file, flush=True)


def tv(d, i, p, c, m, actor):
    b, o = d.box, d.oval
    w, h, z = (100, 66, 29) if i < 5 else (142, 77, 8)
    y = h / 2 + (34 if p == F else 8)
    if p == F:
        if i in (2, 7):
            b("cocoa", 0, 17, 0, w * 0.91, 34, z * 1.75)
            for a in sides:
                b("oak", a * w * 0.215, 17, z * 0.9, w * 0.4, 27, 3)
                d.disc(G, a * 9, 17, z * 0.9 + 2, 2)
        else:
            d.pot(INK, 0, 0, 0, 31, 26, 5)
            b(S, 0, 17, 0, 13, 34, 10)
    elif p == C:
        for a in sides:
            b(INK, a * 32, 6, 0, 14, 12, 24, a * -11)
    else:
        b(INK, 0, y, -z, 55, 28, 5)
    b(c, 0, y, 0, w, h, z * 1.65, cut=0.064 if i < 5 else 0.018)
    b(INK, 0, y, -z * 0.86, w * 0.6, h * 0.55, z * 0.32)
    for k in range(6):
        b("slate", k * 6 - 15, y, -z * 1.03, 3, 18, 1)
    x = -8 if i < 5 else 0
    screen = z * 0.825
    b(INK, x, y, screen, w - 11 + 2 * x, h - 9, 4)
    b("night" if i % 2 == 0 else "blue", x, y, screen + 2, w - 17 + 2 * x, h - 16, 2)
    for k in range(3):
        b("pool", x - 17 + 12 * k, y - 17, screen + 3.2, 10, 2, 1)
    if i < 5:
        for a in sides:
            d.disc(S, 36, y + a * 10, screen + 2, 6, 6)
            b(INK, 36, y + a * 10, screen + 5, 2, 8, 1, 32 * a)
        if i in (0, 2):
            for a in sides:
                d.rod(INK, (0, y + 32, 0), (a * 23, y + 55, 0), 1.4)
                o(c, a * 23, y + 55, 0, 7, 7, 7)
        elif i == 1:
            b(c, 0, y + 40, 0, 43, 6, 7)
            for a in sides:
                b(INK, a * 18, y + 36, 0, 5, 10, 5)
        elif i == 3:
            for a in sides:
                d.pot("pink", a * 30, y + 32, 0, 14, 2, 21, 4)
        else:
            for a in sides:
                b(INK, a * 56, y, 0, 15, 50, 34)
                d.disc(G, a * 56, y, 17, 6)
    elif i == 6:
        for a in sides:
            b("pink", a * 73, y, 0, 7, 58, 13)
    elif i == 8:
        for a in sides:
            for k in range(6):
                d.disc(A, a * 68, y + k * 11 - 27, 9, 3)
    elif i == 9:
        for a in [-1, 0, 1]:
            d.pot(G, 26 * a, y + 37, 0, 13, 2, 23 - abs(a) * 7, 5)
            o("pink", 26 * a, y + 60 - abs(a) * 7, 0, 7, 7, 7)
    d.joint("show", (x, y, screen + 4), "X", "slide", 3 + i % 4, 10 if i < 5 else 30)
    emblem(d, m, x, y, screen + 5, 14 if i < 5 else 21, actor)


collection(
    "screens",
    "Channel Flop   /   TVs",
    [
        ("Rabbit Block", C, 1.52, "Bent aerials. Butter toast skates across the news ticker.", "clay", "toast", A),
        ("Picnic Portable", C, 1.26, "Suitcase handle. A cloud tries to catch the forecast.", T, "cloud", "white"),
        ("Sideboard Six", F, 2.7, "Walnut cabinet. One fish hosts the evening news.", "oak", "fish", "coral"),
        ("Kitten Cable", C, 1.45, "Two pyramid ears. A paw chases the dial.", "pink", "paw", A),
        ("Twin Woofer", C, 1.39, "Big speakers. A saucer scans the sound bars.", "blue", "ufo", "pink"),
        ("Daybreak Wide", W, 3.55, "Wide breakfast show with a smiling sun.", INK, "sun", G),
        ("Ribbon Replay", W, 2.85, "Candy bumpers. Follow the missing bow.", "iris", "bow", "pink"),
        ("Comet Console", F, 3.1, "Oak lowboy. A comet races its own tail.", "cocoa", "comet", "coral"),
        ("Matinee Giant", W, 4.12, "Pearl edge bulbs. Heart on a runway.", "cherry", "heart", "pink"),
        ("Royal Broadcast", F, 4.22, "Three-point crown. A gold star takes a bow.", "jade", "star", G),
    ],
    tv,
)


def fan(d, i, p, c, blade, count):
    y = 25 if p == H else 109 if p == F else 49
    if p == H:
        d.pot(c, 0, y + 6, 0, 5, 5, 34)
        d.pot(G, 0, y + 40, 0, 11, 18, 9)
        d.pot(INK, 0, y - 2, 0, 15, 13, 17)
        d.oval(A, 0, y - 9, 0, 26, 18, 26)
    else:
        if p == W:
            d.box(INK, 0, y, -18, 37, 36, 9)
        elif i == 3:
            for a in sides:
                d.box(c, 36 * a, 8, 0, 11, 16, 35)
        else:
            d.pot(c, 0, 0, 0, 25, 21, 7)
            d.pot(S, 0, 6, 0, 5, 5, y - 6)
            d.pot(INK, 0, 6, 0, 9, 7, 12)
        d.disc(c, 0, y, -6, 16, 20)
        d.disc(S, 0, y, 5, 3, 7)
        if i == 3:
            d.box(c, 0, y, 0, 88, 83, 13)
            d.disc(INK, 0, y, 7, 39, 3)
        else:
            d.ring(c, 0, y, 5, 39, 2.6)
            for k in range(4):
                a = k * 90 + 45
                d.box(S, 0, y, 0, 2, 79, 2, a)
        # Front guard clears the blades and moving spindle.
        d.ring(c, 0, y, 19, 38, 1.5)
        for k in range(6):
            d.box(S, 0, y, 19, 1.1, 77, 1.1, k * 30)
        for u, v in circle(4):
            d.rod(c, (38 * u, y + 38 * v, 4), (38 * u, y + 38 * v, 19), 1.6)
        if i in (4, 7):
            for a in sides:
                d.box(c, a * 19, y + 39, 7, 4, 17, 7)
            d.box("oak" if i == 4 else S, 0, y + 47, 7, 43, 5, 7)
    z = 0 if p == H else 11
    d.joint("rotor", (0, y, z), "Y" if p == H else "Z", "spin", [2, 1.6, 2.2, 2.6, 2, 3.2, 2.9, 2, 2.8, 4][i], 360)
    r = 47 if p == H else 21
    for k in range(count):
        a = k * 360 / count
        x, t = r * sin(radians(a)), r * cos(radians(a))
        rotation = turn(-a - 12)
        if p == H:
            rotation = turn(90, 0) @ rotation
        fn = d.box if i in [1, 3, 5, 8] else d.oval
        fn(blade, x, y if p == H else y + t, t if p == H else z, 17 if count < 5 else 12, r * 1.53, 3, rotation)
    if p == H:
        d.pot(G, 0, y - 4, z, 11, 11, 8)
    else:
        d.disc(G, 0, y, z, 8, 10)


collection(
    "fans",
    "Good hair day   /   Fans",
    [
        ("Lunch Break", C, 1.34, "Three pressed blades on a mint desk stand.", T, A, 3),
        ("Tin Whisk", W, 2.1, "Squared steel vanes on a navy bracket.", "night", S, 4),
        ("Stilt Breeze", F, 2.55, "Long chrome neck with cherry petals.", "cherry", "coral", 3),
        ("Window Box", C, 1.67, "Square feet and a dark recessed drum.", A, "blue", 4),
        ("Field Fan", C, 1.48, "Wooden carry handle over a wire guard.", "leaf", "lime", 5),
        ("Oak Cross", H, 2.9, "Four broad boards and a milk globe.", "cocoa", "oak", 4),
        ("Sugar Daisy", W, 2.05, "Six pink petals and a yolk hub.", "lilac", "pink", 6),
        ("Studio Stand", F, 2.95, "Steel handle on a telescoping stand.", T, "lemon", 3),
        ("Brass Sweep", H, 3.38, "Three bold brass paddles on dark enamel.", "jade", G, 3),
        ("Lotus Draft", H, 3.85, "Eight rose petals around a pearl drop.", "pink", "coral", 8),
    ],
    fan,
)


def purifier(d, i, p, c, trim):
    y = [54, 92, 64, 48, 115, 83, 62, 71, 100, 124][i]
    if i in (1, 4, 8):
        d.pot(c, 0, 0, 0, 31, 26, y)
        d.pot(trim, 0, y - 13, 0, 27, 27, 12)
        d.pot(INK, 0, y - 2, 0, 23, 23, 3)
        for u, v in circle(12):
            d.rod(INK, (30 * u, 12, 30 * v), (28 * u, y - 21, 28 * v), 2)
        if i == 8:
            for a in sides:
                d.rod(G, (a * 23, 20, 0), (a * 38, y - 18, 0), 4)
                d.oval("leaf", a * 35, y, 0, 17, 53, 13, -a * 26)
    elif i in (5, 9):
        d.pot(c, 0, 0, 0, 34, 26, 30)
        d.pot(trim, 0, 21, 0, 28, 28, 4)
        d.ring(c, 0, y - 15, 0, y - 36, 9, 24)
        d.ring(trim, 0, y - 15, 7, y - 36, 3, 24)
        if i == 9:
            star(d, G, 0, y - 15, 0, 30)
            d.rod(G, (0, y + 8, 0), (0, 2 * y - 50, 0), 2)
        y = 2 * y - 40
    else:
        w = 110 if p == W else 68
        d.box(c, 0, y / 2, 0, w, y, 42, cut=0.075)
        d.box(trim, 0, y * 0.34, 21, w - 7, y * 0.54, 5)
        for k in range(4):
            d.box(INK, 0, y * (0.16 + 0.12 * k), 24, w - 16, 2.35, 1)
        d.disc(INK, 0, y * 0.8, 21, 7, 4)
        if i == 2:
            d.box(trim, 0, y - 2, 0, w + 7, 9, 45)
            for a in sides:
                d.box(trim, a * 22, 0, 0, 13, 8, 33)
        if i == 3:
            for a in sides:
                d.rod(trim, (a * 32, y - 6, 0), (a * 48, y + 14, 0), 3)
                d.rod(trim, (a * 48, y + 14, 0), (a * 7, y + 14, 0), 3)
            d.box(trim, 0, y + 14, 0, 20, 6, 6)
        if i == 6:
            for a in sides:
                d.box(S, a * 19, y + 5, 0, 27, 4, 32, -a * 18)
        if i == 7:
            d.box(S, 0, y, 0, 103, 8, 38)
            for a in sides:
                d.disc(A, a * 29, y * 0.79, 22, 8)
                d.box(INK, a * 29, y * 0.79, 25, 2, 11, 2, 36 * a)
    z = 26 if i in (1, 4, 8) else 29 if i in (5, 9) else 24
    level = y - 7 if i in (1, 4, 8) else 13 if i in (5, 9) else y * 0.8
    d.disc("mint", 0, level, z + 2, 4, 4)
    if i >= 4:
        d.joint("meter", (0, level, z + 4), "Z", "rock", 4, 37)
        d.box("lemon", 0, level + 3, z + 5, 3, 10, 2)


collection(
    "purifiers",
    "Fresh air   /   Purifiers",
    [
        ("Scrap Filter", C, 1.45, "Repaired brick with a seafoam power stud.", "slate", S),
        ("Pipe Cleaner", F, 2.75, "Reeded cylinder with a black outlet.", A, T),
        ("Boot Box", C, 1.57, "Overhanging cover and two rubber feet.", "lemon", "blue"),
        ("Toolbox Breeze", C, 1.64, "Two-piece bent carry handle.", "cherry", INK),
        ("Peppermint Tower", F, 3.48, "Tapered tower with a moving pollen gauge.", T, "mint"),
        ("Bubble Loop", F, 2.63, "Empty hoop on a conical base.", "white", "lilac"),
        ("Twin Louvre", C, 1.68, "Two angled exhaust flaps above the pollen gauge.", "pink", A),
        ("Whale Vent", W, 2.45, "Twin dials and a steel exhaust cap.", T, "blue"),
        ("Sprout Stack", F, 3.23, "Twin leaf outriggers flank the exhaust.", "jade", G),
        ("North Star Halo", F, 2.14, "Suspended compass in an enamel ring.", "jade", G),
    ],
    purifier,
)


def candle(d, i, p, c, trim):
    level = 0
    radius = [25, 31, 19, 29, 25, 24, 15, 23, 24, 20][i]
    wax = [51, 23, 80, 36, 49, 27, 71, 47, 33, 51][i]
    d.pot(trim, 0, 0, 0, 32, 35, 6)
    if p == W:
        d.disc(trim, 0, 41, -35, 35, 7)
        d.box(trim, 0, 8, -25, 15, 9, 23)
    if i in (5, 8):
        for a, b in circle(8 if i == 8 else 5):
            d.oval(trim, 26 * a, 12, 26 * b, 21, 39, 20, turn(-np.degrees(np.arctan2(b, a)), 1) @ turn(-44))
    if i in (6, 9):
        d.pot(trim, 0, 5, 0, 23, 7, 18)
        d.pot(trim, 0, 22, 0, 7, 7, 26)
        d.oval(c, 0, 34, 0, 24, 21, 24)
        d.pot(trim, 0, 48, 0, 8, 29, 14)
        level = 56
    if i == 4:
        d.ring(trim, 0, 45, -25, 40, 4)
    d.pot(c, 0, level + 6, 0, radius, radius, wax)
    if i in (0, 3, 7):
        d.pot(trim, 0, level + 10, 0, radius + 1, radius + 1, wax * 0.46)
        d.disc(A, 0, level + 10 + wax * 0.23, radius + 1, 7)
    if i == 9:
        for a, b in circle(6):
            d.oval(G, 24 * a, 74, 24 * b, 9, 43, 9)
    y = level + wax + 6
    for k in range(3):
        a = k * 1.1 + 0.5
        drop = 9 + k * 4
        d.oval(c, radius * cos(a), y - drop * 0.35, radius * sin(a), 7, drop, 7)
    d.pot(INK, 0, y, 0, 1.7, 1.7, 9)
    d.joint("flame", (0, y + 6, 0), "Z", "rock", round(1.3 + i * 0.07, 2) if i % 2 == 0 else 1.6, 9)
    d.oval("coral", 0, y + 16, 0, 18, 26, 15)
    d.pot("coral", 0, y + 18, 0, 9, 0.5, 19)
    d.oval("lemon", 0, y + 14, 6, 10, 17, 6)


collection(
    "candles",
    "After hours   /   Candles",
    [
        ("Tin Vanilla", C, 1.16, "Reused metal tin with paper seal.", A, S),
        ("Peach Puddle", C, 0.98, "A nearly spent pool of peach wax.", "coral", "clay"),
        ("Blue Drip", C, 0.96, "Three long icicles down a taper.", "pool", "blue"),
        ("Berry Jam", C, 1.32, "Scarlet cuff with a cream button.", "pink", "cherry"),
        ("Orbit Wick", C, 1.35, "Bent halo on an oak tray.", "mint", "oak"),
        ("Petal Melt", C, 1.31, "Five petals hold a honey centre.", "lemon", "pink"),
        ("Tall Tea", C, 1.17, "Thin taper on a turned brass stem.", "lilac", "brass"),
        ("Moon Sconce", W, 1.77, "Round brass reflector behind lilac wax.", "lilac", G),
        ("Water Lily", C, 1.79, "Eight jade leaves around rose wax.", "pink", "jade"),
        ("Crown Light", C, 1.41, "Six gold prongs cradle a green pillar.", "jade", G),
    ],
    candle,
)


def plant(d, i, p, c, v):
    if p == H:
        for a, b in circle(3):
            d.rod("oak", (28 * a, 33, 28 * b), (0, 122, 0), 1.6)
        d.pot(G, 0, 120, 0, 8, 12, 6)
    if p == W:
        d.box("oak", 0, 27, -28, 72, 60, 8)
        d.box(c, 0, 6, 0, 82, 12, 60)
    d.pot(c, 0, 0, 0, 21, 29, 33, 8 if i % 2 else 12)
    d.pot(A if i < 7 else G, 0, 28, 0, 31, 31, 7)
    d.pot("cocoa", 0, 34, 0, 27, 27, 2)
    if i in (0, 3, 6):
        d.pot(c, 0, 0, 0, 24, 25, 4)
    if i in (0, 4):
        d.oval(v, 0, 66, 0, 28, 79, 27)
        for a in sides:
            y = 57 + a * 9
            d.rod(v, (0, y, 0), (a * 26, y, 0), 8)
            d.oval(v, a * 25, y + 12, 0, 18, 39, 17)
            if i == 4:
                star(d, "pink", a * 25, y + 34, 0, 10)
        if i == 4:
            d.box("cocoa", 0, 100, 0, 55, 5, 32, -7)
            d.pot("oak", 0, 100, 0, 17, 12, 15)
    elif i in (1, 2, 5, 8):
        n = 9 if i == 8 else 6
        for k, (a, b) in enumerate(circle(n)):
            tilt = [36, 48, 23, 48, 64, 51, 34, 23, 73, 21][i]
            h = 42 if i == 1 else 83 if i == 2 else 59
            r = sin(radians(tilt)) * h * 0.45
            y = 35 + cos(radians(tilt)) * h * 0.41
            d.oval(
                v if k % 2 else "lime",
                a * r,
                y,
                b * r,
                16,
                h * (1 - 0.08 * (k % 3)),
                7,
                turn(-k * 360 / n, 1) @ turn(-tilt - 4 * (k % 2)),
            )
        if i == 5:
            for a in sides:
                for k in range(5):
                    d.oval(v, 32 * a, 31 - k * 10, 13, 13, 20, 8, a * 30 * (-1) ** k)
        if i == 8:
            for k in range(3):
                d.oval("pink", 0, 71, 0, 16, 37, 16, k * 45 - 45)
    elif i == 3:
        for a in [-1, 0, 1]:
            d.rod("jade", (0, 34, 0), (a * 29, 75 - abs(a) * 19, 0), 2)
            star(d, v, a * 29, 75 - abs(a) * 19, 0, 21, 6)
            d.disc("cocoa", a * 29, 75 - abs(a) * 19, 6, 8)
    else:
        for a in [-1, 1] if i == 9 else [1]:
            d.rod("cocoa", (0, 33, 0), (a * 13, 80, 0), 6)
            d.rod("cocoa", (a * 13, 80, 0), (a * 20, 120, 0), 5)
            if i == 6:
                for k in range(3):
                    d.oval(v, 11 + 5 * k, 72 + 27 * k, 0, 53 - 8 * k, 48 - 6 * k, 52 - 9 * k)
            else:
                for k, (u, w) in enumerate(circle(7)):
                    d.oval(
                        v if k % 2 else "leaf",
                        a * 20 + u * 25,
                        112,
                        25 * w,
                        22,
                        72,
                        13,
                        turn(-k * 360 / 7, 1) @ turn(-108),
                    )
                for k in range(3):
                    d.oval("oak", a * 20 - 10 + 10 * k, 105, 11, 14, 19, 16)


collection(
    "plants",
    "Roots showing   /   Plants",
    [
        ("Prickle Pal", C, 1.24, "A crooked arm over a worn terracotta pot.", "clay", "leaf"),
        ("Soap Aloe", C, 1.14, "Six low blades in a soap dish.", T, "jade"),
        ("Tall Grass", F, 2.86, "Two-tone folded spears.", "oak", "leaf"),
        ("Sunny Shelf", W, 1.98, "Three sunny faces over a wall ledge.", "blue", "lemon"),
        ("Desert Deputy", C, 1.35, "Flowering cactus with a walnut hat.", A, "jade"),
        ("Split Ends", H, 2.22, "Two braids spill from a hanging pot.", "clay", "leaf"),
        ("Bubble Cut", F, 3.05, "Three clipped spheres stagger up the stem.", "pink", "jade"),
        ("Waiting Palm", F, 3.27, "A tilted palm with three nuts.", "jade", "lime"),
        ("Blush Bloom", H, 2.38, "Nine leaves open around a pink torch.", "iris", "jade"),
        ("Honeymoon Isle", F, 3.8, "Two palms share a gilt-rimmed island.", A, "jade"),
    ],
    plant,
)


def poster(d, i, p, c, m, accent):
    w, h = [
        (86, 107),
        (109, 79),
        (90, 119),
        (86, 106),
        (120, 83),
        (100, 110),
        (108, 84),
        (105, 132),
        (136, 91),
        (144, 106),
    ][i]
    edge = ["oak", S, A, "clay", T, "pink", "jade", "brass", INK, G][i]
    d.box(edge, 0, 0, 0, w, h, 5, cut=0.03)
    d.box(c, 0, 0, 3, w - 8, h - 8, 2, cut=0.025)
    if i in (0, 2):
        for a in sides:
            d.box(A, a * (w / 2 - 8), h / 2 - 6, 5, 27, 7, 1, 23 * a)
    if i == 2:
        for k in range(5):
            d.box("coral", 0, k * 8 - 25, 5, 60, 4, 1, -20)
    if i in (4, 6):
        for k in [-1, 1]:
            d.disc("mint", k * 33, k * 12, 5, 11, 1)
            d.disc("pool", k * 39, k * -7, 6, 5, 1)
    if i == 7:
        for j in [-1, 1]:
            d.box("pink", j * 34, 0, 5, 7, 96, 1)
    if i == 8:
        for k in range(4):
            d.box("clay", 0, k * 6 - 25, 5, 103, 3, 1)
    if i == 9:
        for a in sides:
            for b in sides:
                star(d, G, a * 49, b * 30, 6, 9, 4)
        d.disc("iris", 0, 2, 5, 39, 1)
    emblem(d, m, 0, 5, 10, 30 if h > 90 else 23, accent)
    d.box(edge, 0, -h * 0.36, 6, w * 0.49, 3, 1)
    # Compress the artwork into the paper plane, preserving paint order.
    for t, _, _ in d.parts["body"][2:]:
        t[:, :, 2] = 4.25 + (t[:, :, 2] - 3) * 0.03


collection(
    "prints",
    "Pin it up   /   Posters",
    [
        ("Last Crumb", W, 2.25, "A breakfast mascot stuck up with two strips of tape.", T, "toast", A),
        ("Paw Prints", W, 2.3, "Lost salon cat. Only one clue.", "lemon", "paw", "cocoa"),
        ("Fast Fringe", W, 1.92, "Diagonal speed lines behind a shooting star.", "night", "comet", "pink"),
        ("Love Your Roots", W, 2.25, "A single candy heart on blush stock.", A, "heart", "cherry"),
        ("Bubble School", W, 2.76, "One pupil and four bubbles.", "blue", "fish", G),
        ("Sky Shampoo", W, 2.12, "A cloud models the foam treatment.", "lilac", "cloud", A),
        ("Flying Saucer Cut", W, 2.62, "Spaceship surrounded by dots.", "night", "ufo", T),
        ("Best In Bow", W, 2.53, "A pink ribbon between two racing stripes.", A, "bow", "cherry"),
        ("Sunset Strip", W, 3.15, "Laughing sun over a striped horizon.", "pink", "sun", "lemon"),
        ("Star Treatment", W, 3.43, "Five-point star on an iris medallion.", "night", "star", G),
    ],
    poster,
)


def lamp(d, i, p, c, stem):
    height = [48, 55, 103, 46, 81, 121, 84, 118, 113, 105][i]
    if p == H:
        d.pot(stem, 0, height, 0, 12, 16, 6)
        d.pot(stem, 0, 35, 0, 2, 2, height - 35)
        height = 37
    elif p == W:
        d.disc(stem, 0, 24, -26, 22, 7)
        d.rod(stem, (0, 24, -26), (0, height, 0), 5)
    else:
        d.pot(stem, 0, 0, 0, 23, 20, 7)
        d.pot(stem, 0, 7, 0, 4, 4, height - 7)
    if i == 1:
        d.oval(c, 0, 27, 0, 41, 43, 41)
        d.pot(stem, 0, 9, 0, 18, 16, 5)
    if i == 5:
        for a in [-1, 1]:
            d.rod(stem, (0, 73, 0), (a * 31, 94, 0), 3)
            d.oval(A, a * 31, 98, 0, 34, 34, 34)
    if i in (0, 2, 4):
        d.pot(c, 0, height - 17, 0, 35, 18 if i != 4 else 30, 35, 8)
        d.pot(stem, 0, height - 18, 0, 36, 36, 4, 8)
        d.oval("lemon", 0, height - 13, 0, 24, 24, 24)
    elif i in (1, 3):
        d.oval(A, 0, height - 6, 0, 43, 28, 43)
        d.oval(c, 0, height + 8, 0, 68, 34, 68)
        for a, b in circle(6):
            d.oval(A, 25 * a, height + 17, 25 * b, 10, 10, 10)
    elif i == 6:
        d.oval(A, 0, height, 0, 46, 54, 46)
        for a, b in circle(8):
            d.rod(stem, (23 * a, height - 23, 23 * b), (23 * a, height + 23, 23 * b), 2)
        for y in [height - 27, height + 22]:
            d.pot(c, 0, y, 0, 28, 28, 6, 8)
        d.oval(c, 0, height - 34, 0, 15, 19, 15)
    elif i == 7:
        d.ring(stem, 0, height, 0, 39, 4)
        star(d, c, 0, height, 0, 39)
    elif i == 9:
        for a, b in circle(6):
            d.rod(stem, (0, height, 0), (a * 42, height, 42 * b), 3)
            d.oval(A, 42 * a, height + 11, 42 * b, 20, 25, 20)
            d.pot(c, 42 * a, height - 30, 42 * b, 0.2, 8, 27, 5)
        d.oval(G, 0, height, 0, 22, 22, 22)
    else:
        d.oval(c, 0, height, 0, 48, 48, 48)
        if i == 8:
            for a in [-1, 1]:
                d.ring(stem, 0, height + a * 8, 0, 36, 3)


collection(
    "lamps",
    "Golden hour   /   Lamps",
    [
        ("Paper Cone", C, 1.5, "Octagonal card shade with a rolled edge.", "coral", "oak"),
        ("Mushroom Mug", C, 1.61, "Turned ceramic stem under a spotted cap.", "cherry", A),
        ("Reading Light", F, 3.51, "Wide pool of mint above a narrow stand.", "mint", "slate"),
        ("Button Cap", W, 2.12, "A spotted mushroom on a bent bracket.", "lilac", "iris"),
        ("Honey Drum", H, 2.38, "Straight honey shade on a cocoa cord.", "lemon", "cocoa"),
        ("Three Scoops", F, 3.37, "Two side globes and a peach centre.", "coral", "brass"),
        ("Night Market", H, 2.31, "Eight cage rails and a red tassel.", "cherry", G),
        ("Star Struck", F, 3.48, "A star stretched across an upright hoop.", "lemon", "brass"),
        ("Double Orbit", F, 3.57, "Two rings overlap a blue moon.", "pool", G),
        ("Crystal Rain", H, 3.24, "Six pointed drops below warm pearl bulbs.", "pool", G),
    ],
    lamp,
)


def tank(d, i, p, c, swimmer):
    w = [97, 104, 99, 125, 119, 108, 149, 121, 155, 161][i]
    h = [56, 69, 63, 53, 79, 70, 72, 84, 68, 79][i]
    z = 44 if p != W else 23
    base = 53 if p == F else 6
    if p == F:
        d.box(c, 0, base / 2, 0, w - 11, base, z)
        for a in sides:
            d.box("oak" if i < 7 else "jade", a * (w - 12) / 4, base / 2, z / 2, (w - 19) / 2, base - 7, 3)
            d.disc(G, a * 8, base * 0.66, z / 2 + 2, 2.5)
    # False-depth aquarium: just a painted back, end panes, rails and glints.
    d.box("night" if i % 2 else "blue", 0, base + h / 2, -z / 2, w, h, 4)
    for a in sides:
        d.box(T, a * (w / 2 - 3), base + h / 2, 0, 5, h, z)
        for k in [0, h]:
            d.box(c, 0, base + k, 0, w + 4, 9, z + 6)
        d.box("mint", a * (w / 2 - 10), base + h * 0.73, z / 2, 3, h * 0.22, 1, -19)
        for k in range(3):
            d.oval(
                "lime" if a == -1 else "coral",
                a * (w * 0.34 + k * 4),
                base + 11,
                -4,
                6,
                15 + k * 5,
                6,
                (k - 1) * -24,
            )
    d.box("oak", 0, base + 6, -3, w - 11, 7, z - 9)
    for k in range(3):
        d.disc("pool", w * 0.27 + (-1) ** k * 3, base + h * 0.46 + k * 7, -z / 2 + 4, 2 + k)
    if i in (1, 6):
        d.box(c, 0, base + h + 6, 0, 34, 8, z * 0.7)
    if i in (2, 7):
        d.ring(G, 0, base + h * 0.47, -z * 0.31, 21, 3)
    if i == 4:
        for a in sides:
            d.pot("oak", a * 29, base + h + 3, 0, 9, 10, 13)
            d.oval("leaf", a * 29, base + h + 22, 0, 21, 19, 19)
    if i in (5, 8):
        for a in sides:
            d.box(G, a * (w / 2 - 3), base + h / 2, z / 2, 7, h, 4)
            d.oval(G, a * (w / 2 - 3), base + h + 7, 0, 14, 14, 14)
    if i == 9:
        for a in [-1, 0, 1]:
            d.pot(G, 32 * a, base + h + 4, 0, 15, 1, 28 - 8 * abs(a), 6)
    y = base + h * 0.54
    d.joint("swimmer", (0, y, 2), "X", "slide", round(5 + i * 0.4, 1), w * 0.18)
    fish(d, swimmer, 0, y, 2, 14 if i < 4 else 18)
    if i in (3, 6, 8, 9):
        fish(d, "pink", -w * 0.17, y + 12, 0, 7)
        fish(d, "lemon", w * 0.13, y - 12, 0, 6)


collection(
    "tanks",
    "Finishing school   /   Aquariums",
    [
        ("Goldie", C, 1.78, "Single goldfish in a crate with bubble dots.", "oak", "lemon"),
        ("Midnight Snack", C, 1.71, "Orange fish under the feeding hatch.", "slate", "coral"),
        ("Hoop School", C, 1.82, "A training ring behind one pupil.", T, A),
        ("Short Swim", W, 2.39, "Three fish in a shallow horizontal frame.", A, "lime"),
        ("Herb Harbour", F, 2.72, "Twin planters over an oak cabinet.", "jade", "coral"),
        ("Pearl Pool", W, 2.59, "Gold corner posts and a pearl fish.", "iris", A),
        ("Long Division", F, 3.14, "Three pupils and one broad hatch.", "cocoa", "mint"),
        ("Moon Gate", F, 3.08, "Gold circle against midnight water.", G, "pink"),
        ("Gilt Gallery", W, 3.4, "Tall finials over a shoal of three.", "jade", "coral"),
        ("Tidal Palace", F, 3.51, "Three roof spires and a travelling family.", G, "mint"),
    ],
    tank,
)


def trophy(d, i, p, c):
    d.box(INK, 0, 6, 0, 60, 12, 43)
    d.box(c, 0, 14, 0, 54, 6, 38)
    d.box(G, 0, 7, 22, 28, 6, 1)
    d.pot(c, 0, 17, 0, 13, 8, 12)
    if i == 0:
        d.box("oak", 0, 41, 0, 63, 23, 13)
        for k in [-2, -1, 0, 2]:
            d.box(A, k * 12, 60, 0, 9, 21, 11, 9 * k)
    if i == 1:
        d.rod(c, (0, 27, 0), (0, 69, 0), 6)
        d.pot("coral", 0, 69, 0, 12, 25, 26)
        d.pot("cherry", 0, 93, 0, 28, 28, 6)
    if i == 2:
        d.oval(c, 0, 57, 0, 52, 61, 40)
        face(d, 0, 57, 20, 19)
        for a in sides:
            d.oval("pink", a * 11, 35, 0, 16, 25, 26, a * 16)
    if i == 3:
        d.oval(c, 0, 44, 0, 73, 36, 44, 10)
        for k in range(3):
            d.oval("pool", -15 + k * 16, 58 + 9 * (k % 2), 1, 17, 17, 17)
    if i == 4:
        for a in sides:
            d.ring(c, a * 23, 49, 0, 17, 4, 14)
        d.pot(c, 0, 26, 0, 12, 32, 41)
        d.pot(A, 0, 66, 0, 30, 30, 4)
        for k in range(3):
            d.oval(A, k * 17 - 17, 74 + 8 * (k % 2), 0, 24, 24, 24)
    if i == 5:
        d.oval(c, 0, 55, 0, 65, 57, 45)
        for a in sides:
            d.oval(INK, a * 12, 52, 23, 31, 12, 9, 18 * a)
        for a in [-1, 0, 1]:
            d.oval("cocoa", a * 14, 82, 0, 21, 32, 22, -19)
        for a in sides:
            d.disc(INK, a * 10, 66, 21, 3)
    if i == 6:
        d.rod(G, (0, 27, 0), (0, 79, 0), 5)
        for a in sides:
            d.ring(c, 16 * a, 46, 0, 12, 4)
            d.oval(c, 11 * a, 88, 0, 11, 49, 8, -26 * a)
        d.disc(G, 0, 65, 5, 7)
    if i == 7:
        d.pot(G, 0, 24, 0, 18, 28, 9)
        fish(d, c, 0, 58, 0, 42)
        for a in [-1, 0, 1]:
            d.pot(G, a * 10, 76, 0, 7, 0.2, 18 - 5 * abs(a), 5)
    if i == 8:
        d.oval("lemon", 0, 54, 0, 60, 55, 39)
        face(d, 0, 50, 20, 24)
        d.oval(c, 0, 76, 0, 83, 13, 47)
        d.pot(c, 0, 77, 0, 24, 26, 36)
        d.pot(G, 0, 80, 0, 26, 26, 8)
    if i == 9:
        d.pot(G, 0, 25, 0, 12, 16, 17)
        d.oval(c, 0, 63, 0, 46, 49, 33)
        for a in sides:
            for k in range(3):
                d.oval(G, a * (26 + 8 * k), 61 + k * 9, 0, 14, 42, 10, -39 * a)
        star(d, G, 0, 62, 19, 19)
        d.ring(G, 0, 98, 0, 19, 4)


collection(
    "trophies",
    "Questionable honours   /   Trophies",
    [
        ("Missing Tooth", C, 1.32, "The only comb to finish a haircut with fewer teeth.", "brass"),
        ("Best Plunge", C, 1.24, "The drain has been saved. Again.", "oak"),
        ("Good Egg", C, 1.53, "Two pink shoes under a very proud egg.", A),
        ("Slippery Winner", C, 1.36, "Soap caught mid-escape with three bubbles.", T),
        ("Foam Cup", C, 1.67, "Twin handles and a head of shampoo foam.", G),
        ("Best Upper Lip", C, 1.62, "The moustache is bigger than the haircut.", "oak"),
        ("Snip Champion", F, 2.89, "Open silver shears on a brass spindle.", S),
        ("King Kipper", C, 1.61, "A crowned fish on a turned plinth.", "coral"),
        ("Tallest Hat", F, 2.92, "A canary head under a giant stove pipe.", INK),
        ("Winged Roller", F, 3.85, "Six gold feathers lift a haloed hair roller.", "jade"),
    ],
    trophy,
)


def clock(d, i, p, c, accent):
    y = 122 if p == F else 49
    if p == F:
        d.box(c, 0, 53, 0, 55, 106, 28)
        d.box(INK, 0, 54, 15, 41, 73, 4)
        d.box(accent, 0, 9, 0, 73, 18, 38)
    elif p == C:
        for a in sides:
            d.box(c, a * 23, 8, 0, 15, 16, 24, -16 * a)
    if i in (1, 4, 7):
        d.box(c, 0, y, 0, 91, 90, 22, cut=0.075)
    else:
        d.disc(c, 0, y, 0, 44, 23, 24)
    if i in (0, 6):
        for a in sides:
            d.oval(c, a * 29, y + 37, 0, 35, 19, 27, -a * 38)
        d.rod(INK, (0, y + 42, 0), (0, y + 54, 0), 2)
        d.oval(G, 0, y + 55, 0, 14, 8, 9)
    if i in (2, 7):
        for a in sides:
            d.pot(c, a * 29, y + 32, 0, 15, 1, 31, 4)
            d.oval("pink", a * 29, y + 45, 11, 9, 13, 6)
    if i == 3:
        for a, b in circle(10):
            d.rod(c, (a * 39, y + b * 39, 0), (a * 53, y + b * 53, 0), 4)
    if i in (4, 9):
        for a in sides:
            d.box(accent, a * 26, y + 49, 0, 75, 13, 32, -28 * a)
        d.box(c, 0, y + 39, 0, 67, 14, 17)
        if i == 9:
            star(d, G, 0, y + 52, 18, 13)
    if i == 5:
        for a, b in circle(8):
            d.oval("pink", a * 43, y + b * 43, 0, 27, 27, 20)
    if i == 8:
        for a in sides:
            for k in range(3):
                d.oval(G, a * (46 + 6 * k), y + k * 11, 0, 17, 39, 9, -49 * a)
    d.disc(accent, 0, y, 12, 38, 5)
    d.disc(A, 0, y, 15, 34, 3)
    for a, b in circle(12):
        d.disc(INK, 28 * a, y + 28 * b, 17, 2, 1.5, 8)
    d.box(INK, -7, y + 5, 19, 4, 19, 2, 52)
    if i >= 6 and i != 8:
        d.box(INK, 7, y + 10, 19, 3, 26, 2, -34)
        d.disc(G, 0, y, 21, 4, 3)
        length = 72 if p == F else 31
        d.joint("pendulum", (0, y - 34, 23), "Z", "rock", 2.4, 12)
        d.box(G, 0, y - 34 - length / 2, 23, 3, length, 3)
        d.disc(accent, 0, y - 34 - length, 23, 12, 5)
    else:
        d.joint("hand", (0, y, 21), "Z", "spin", 60, -360)
        d.box("cherry", 0, y + 10, 21, 3, 31, 2)
        d.disc(G, 0, y, 23, 5, 3)


collection(
    "clocks",
    "Closing time   /   Clocks",
    [
        ("Five More Minutes", C, 1.3, "Double bells and a cherry hand.", "cherry", G),
        ("Punch In", W, 1.86, "Punched corners like an old time card.", "slate", S),
        ("Kitty Minute", W, 1.76, "Pointed ears above a pink dial.", "pink", "iris"),
        ("Sun Hours", W, 1.8, "Ten stubby rays on an orange case.", "coral", "lemon"),
        ("Chalet Tick", W, 2.08, "A peaked roof shelters the face.", "cocoa", "oak"),
        ("Daisy Days", W, 2.33, "A petal wreath around the minute dots.", "pink", G),
        ("Big Benji", F, 2.75, "A huge alarm clock on a swinging cabinet.", T, "lemon"),
        ("Tail Tock", W, 2.01, "A pink bob swings below two ears.", INK, "pink"),
        ("Time Flies", W, 2.56, "Three gilt feathers on either side.", "jade", G),
        ("Last Appointment", F, 3.02, "Star gable, velvet well and gold pendulum.", "jade", G),
    ],
    clock,
)


items = CATALOG["items"]
assert len(items) == len({r["id"] for r in items}) == 100
assert sum(ODDS) == 100
assert all(r["colors"] and min(r["sizeStuds"]) > 0 for r in items)
assert all(r["placement"] in [F, C, W, H] for r in items)
for row in items:
    w, h, z = row["sizeStuds"]
    mount = row["placement"]
    assert row["footprintStuds"] == [w, h if mount == W else z]
    half = np.array([w, h, z]) / 2
    center = {W: [0, 0, z / 2], C: [0, h / 2, 0], F: [0, h / 2, 0], H: [0, -h / 2, 0]}[mount]
    for joint in row["joints"]:
        assert np.all(abs(np.subtract(joint["pivot"], center)) <= half)
        assert joint["seconds"] > 0 and joint["axis"] in ("X", "Y", "Z")
        assert joint["motion"] in ("rock", "slide", "spin") and joint["amplitude"] != 0
assert [sum(r["rarity"] == k for r in items) for k in RARITY] == [40, 30, 20, 5, 5]
if __name__ == "__main__" and not sys.argv[1:]:
    Path(__file__).with_name("decor.json").write_text(json.dumps(CATALOG, indent=2) + "\n", encoding="utf8")
