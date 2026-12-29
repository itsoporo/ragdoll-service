"""Draw the salon-finish catalogue and comparison plates. Run with Python from any folder."""

import json
import sys
from pathlib import Path
from math import cos, sin, radians, pi
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from functools import lru_cache

import gen_decor as original
from plates import Drawing, turn, circle, view as old_view, RARITY
from salon_plates import Study, INK, LIGHT, GLASS, PANE, collect, draw_view

OUT = Path(__file__).resolve().parents[1] / "png/art/decor_v2"
CAT = json.loads(Path(__file__).with_name("decor.json").read_text(encoding="utf8"))
assert CAT == original.CATALOG
G, S, A, K, T = "gold", "steel", "cream", "ink", "teal"
F, C, W, H = "floor", "counter", "wall", "ceiling"
pm = (-1, 1)
star = original.star


def pin(d, c, x, y, z, r):
    d.oval(c, x, y, z, 2 * r, 2 * r, 2 * r, n=16)


def chip(d, x, y, z, c="tape", size=1):
    d.flat(
        c,
        x,
        y,
        z,
        [(-4 * size, size), (2 * size, size), (4 * size, 0.25 * size), (size, -0.75 * size), (-2 * size, -size)],
    )


def knob(d, x, y, z, c=G, r=2.5):
    d.disc("shadow", x, y, z, r * 1.17, 1.1)
    pin(d, c, x, y, z + 1.1, r)


def fish(d, c, x, y, z, r, king=False):
    def oval(p, u, v, t, w, h, b, a=0):
        d.oval(p, x + u * r, y + v * r, z + t * r, w * r, h * r, b * r, a)

    fin = {"lemon": "amber", "mint": T, "cream": "oak", "pink": "fuchsia", "lime": "leaf"}.get(c, "clay")
    for a in pm:
        oval(fin, -0.81, 0.21 * a, 0, 0.42, 0.83, 0.19, 37 * a)
    oval(fin, -0.12, 0.38, 0, 0.72, 0.49, 0.2, 12)
    oval((A, c), 0, 0, 0, 1.55, 1.04, 0.72)
    oval(c, 0, 0.07, 0, 1.55, 0.9, 0.73)
    for a in pm:
        oval(fin, -0.16, -0.1, 0.33 * a, 0.46, 0.27, 0.14, 24)
        oval("white", 0.39, 0.094, 0.29 * a, 0.4, 0.41, 0.2)
        oval(K, 0.44, 0.07, 0.37 * a, 0.18, 0.21, 0.09)
        oval(c, 0.385, 0.21, 0.354 * a, 0.45, 0.205, 0.121, -15)
        oval("white", 0.47, 0.1, 0.42 * a, 0.05, 0.05, 0.02)
        if king:
            d.path(
                "copper",
                [(x + r * u, y + r * v, z + 0.375 * r * a) for u, v in ((0.17, 0.26), (0.11, 0.01), (0.16, -0.17))],
                r * 0.018,
            )
    oval(fin, 0.744, -0.059, 0, 0.145, 0.154, 0.186)


def emblem(d, m, x, y, z, r, c):
    if m == "fish":
        fish(d, c, x, y, z, r)
    elif m == "heart":
        pts = [
            (16 * sin(t) ** 3, 13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t) + 2.5)
            for t in np.linspace(0, 2 * pi, 49)[:-1]
        ]
        d.flat(c, x, y, z, np.asarray(pts) * r / 17)
        d.path(
            "white",
            [(x + r * u, y + r * v, z + 0.35) for u, v in ((-0.68, 0.21), (-0.6, 0.51), (-0.43, 0.58))],
            r * 0.055,
        )
    elif m == "toast":
        for fill, s, t in [("copper", 1.1, 0), (c, 1, 0.5)]:
            d.box(fill, x, y - 0.13 * r, z + t, 1.27 * r * s, 1.42 * r * s, 0.4, cut=0.13)
            d.oval(fill, x, y + 0.46 * r, z + t, 1.6 * r * s, 0.78 * r * s, 0.55)
        d.box("lemon", x - 0.09 * r, y + 0.41 * r, z + 1, 0.62 * r, 0.4 * r, 0.3, 13)
        for a in pm:
            d.oval("shadow", x + 0.28 * r * a, y - 0.06 * r, z + 1, 0.15 * r, 0.25 * r, 0.4)
        d.path(
            "shadow",
            [(x + r * u, y + r * v, z + 1) for u, v in ((-0.17, -0.29), (0, -0.38), (0.17, -0.28))],
            r * 0.05,
        )
    else:
        original.emblem(d, m, x, y, z, r, c)


def screen(d, i, p, c, m, actor):
    b = d.box
    small = i < 5
    w, h, z = (100, 66, 29) if small else (142, 77, 8)
    y = h / 2 + (34 if p == F else 8)
    # Keep the original drive point on the glass. The cabinet stands behind it.
    f = z * 0.825
    x = -8 if small else 0
    if p == F:
        if i in (2, 7):
            b("shadow", 0, 17, 0, w * 0.92, 34, z * 1.75)
            for a in pm:
                X = a * w * 0.217
                b("oak", X, 17, z * 0.9, w * 0.4, 27, 3)
                d.edge("cocoa", X, 17, z * 0.9 + 1.6, w * 0.4 - 5, 22)
                knob(d, a * 9, 17, z * 0.9 + 2)
            b("oak", 0, 32, 0, w * 0.95, 4, z * 1.82)
        else:
            d.lathe("jade", 0, 0, 0, [(29, 0), (31, 2), (31, 5), (17, 8), (9, 14), (7, 35)])
            d.pot(G, 0, 3, 0, 31, 31, 2)
            d.pot(G, 0, 21, 0, 9, 9, 5)
    elif p == C:
        for a in pm:
            for k in pm:
                d.rod("shadow", (31 * a, 12, 14 * k), (37 * a, 1, 18 * k), 3.4)
    else:
        b(K, 0, y, -z, 55, 28, 5)
    b(c, 0, y, 0, w, h, z * 1.65, cut=0.109 if small else 0.045)
    b("shadow" if small else K, 0, y, -z * 0.86, w * 0.61, h * 0.54, z * 0.32)
    for k in range(8):
        b(K if small else "slate", k * 6 - 21, y, -z * 1.03, 2.7, 17, 1)
    if small:
        b("cream", 0, y, f, 94, 58, 3)
        d.edge("brass", 0, y, f + 1.7, 95, 59, 1.7)
        for sign in pm:
            v = y + 11 + sign * 7
            d.disc("shadow", 36, v, f + 1, 6.7, 3)
            d.disc(S, 36, v, f + 2, 6, 6)
            b(K, 36, v, f + 5, 2, 8, 1, sign * 38)
        for j in range(4):
            b("shadow", 36, y - 8 - j * 4, f + 2, 14, 1.9, 1)
        if i in (0, 2):
            d.pot(K, 0, y + 32, 0, 7, 5, 4)
            for a in pm:
                d.rod(S, (0, y + 35, 0), (a * 23, y + 55, 0), 1.35)
                pin(d, S, a * 23, y + 55, 0, 2.6)
            if i == 0:
                b("tape", 39, y + 32.9, 13, 7, 1.4, 16, turn(-19, 1))
                chip(d, -31, y - 31.3, f)
        if i == 1:
            b("shadow", 0, y + 40, 0, 43, 6, 7, cut=0.36)
            for a in pm:
                b("brass", 18 * a, y + 36, 0, 5, 10, 5)
        if i == 3:
            for a in pm:
                d.pot(c, 30 * a, y + 31, 0, 15, 1, 22, 4)
                d.flat("fuchsia", a * 30, y + 36, 11, [(-6, 0), (6, 0), (0, 11)])
        if i == 4:
            for a in pm:
                b("night", a * 56, y, 0, 15, 50, 34)
                for v in pm:
                    d.disc(K, a * 56, y + v * 10, 17, 7, 2)
                    d.disc(G, a * 56, y + v * 10, 18, 3, 2)
    if i == 6:
        for a in pm:
            b("pink", a * 73, y, 0, 7, 58, 13, cut=0.42)
    if i >= 8:
        d.edge(G, 0, y, f, 143, 78, 2.4)
        for a in pm:
            for j in pm:
                pin(d, G, a * 70, y + 37 * j, f, 3)
            if i == 8:
                d.finish = LIGHT
                for k in range(13):
                    d.disc("pearl" if k % 2 else "lemon", k * 10 - 60, y + 32 * a, f + 1, 2.34, 2)
                for k in range(6):
                    d.disc("pearl" if k % 2 else "lemon", a * 66, y + k * 11 - 27.5, f + 1, 2.34, 2)
                d.finish = None
    if i == 9:
        for a in (-1, 0, 1):
            d.pot(G, 26 * a, y + 37, 0, 13, 2, 23 - abs(a) * 7, 6)
            pin(d, "cherry", 26 * a, y + 60 - abs(a) * 7, 0, 3.4)
    rw, rh = (62, 46) if small else (119, 53) if i == 8 else (129, 64)
    b("cocoa" if small else G if i >= 8 else K, x, y, f + 2, rw + 6, rh + 6, 4.2)
    skies = [
        ("pool", "254299"),
        ("mint", "2188E9"),
        ("37A3D7", "night"),
        ("fuchsia", "iris"),
        ("iris", "night"),
        ("FF6C70", "4173DD"),
        ("iris", "plum"),
        ("blue", "night"),
        ("C435CF", "44229E"),
        ("teal", "night"),
    ]
    d.finish = LIGHT
    b(skies[i], x, y, f + 3.6, rw, rh, 1.45, cut=0.11 if small else 0.018)
    d.finish = INK
    # Each programme gets its own little set, behind the moving cut-out.
    z = f + 4.6
    if i in (0, 2):
        b("lemon", x, y - 17, z, 52, 4, 0.25)
        for j in range(3):
            b("copper", x + j * 16 - 16, y - 17, z + 0.3, 9 - j % 2 * 4, 1.65, 0.2)
    elif i in (1, 3, 5):
        for a in pm:
            b(A, x + a * rw * 0.32, y - rh * 0.32, z, 13, 2, 0.2)
            b("white", x + a * rw * 0.34, y - rh * 0.23, z, 8, 2, 0.2)
            d.disc("lemon", x + a * rw * 0.34, y + rh * 0.25, z, 3, 0.2)
    elif i == 4:
        for j in range(-6, 7):
            b("mint", x + j * 4, y - 17, z, 2.5, 3 + (j * 5) % 8, 0.25)
    elif i in (8, 9):
        for a in pm:
            d.flat("lilac", 0, y, z, [(a * 7, -14), (a * 14, -15), (a * 55, 24), (a * 39, 24)])
        d.flat(A, 0, y, z + 0.3, [(-32, -25), (32, -25), (10, -8), (-10, -8)])
        d.oval("fuchsia", 0, y - 20, z + 0.6, 22, 4, 0.18)
    else:
        for a in pm:
            for j in range(3):
                star(d, "pearl", a * (32 + 10 * j), y + (-1) ** j * (13 + 2 * j), z, 3, 4)
    d.joint("show", (x, y, f + 4), "X", "slide", 3 + i % 4, 10 if small else 30)
    emblem(d, m, x, y + 1, z + 2, 14 if small else 19, "fuchsia" if i == 8 else actor)
    d.flatten(0, z + 1)
    d.finish = None


def fan(d, i, p, c, blade, count):
    y = 25 if p == H else 109 if p == F else 49
    if p == H:
        d.lathe(G, 0, y + 11, 0, [(5, 0), (4, 4), (4, 27), (9, 29), (17, 33), (18, 38)])
        d.pot(c, 0, y + 4, 0, 15, 12, 12)
        d.pot(G, 0, y - 6, 0, 14, 14, 3)
        if i == 9:
            for u, v in circle(8):
                pin(d, G, u * 13, y + 8, v * 13, 2.3)
        d.finish = LIGHT
        d.oval(("lemon", "pearl"), 0, y - 10, 0, 26, 16, 26)
        d.finish = None
    else:
        if p == W:
            d.box(K, 0, y, -18, 37, 36, 9)
        elif i == 3:
            for a in pm:
                d.box(c, 36 * a, 8, 0, 11, 16, 35)
        else:
            coat = "mint" if i == 0 else c
            d.pot(K, 0, 0, 0, 24, 24, 2.5)
            d.lathe(coat, 0, 2, 0, [(24, 0), (25, 2), (23, 5), (14, 8), (7, 11), (6, 15)])
            d.pot(S, 0, 11, 0, 4.2, 3.6, y - 11)
            if p == F:
                d.pot(c, 0, 44, 0, 6, 6, 8)
                d.pot(G, 0, 3, 0, 25.4, 25.4, 1.7, 24)
                d.rod(G, (4, 48, 0), (10, 48, 0), 1.3)
                pin(d, G, 10, 48, 0, 2.5)
            else:
                pin(d, A, 0, 8, 17, 3.2)
                d.box("cherry", 0, 10, 18, 1.3, 4, 3, -18)
        d.disc(c, 0, y, -6, 16, 20)
        d.disc(S, 0, y, 5, 3, 8)
        d.disc(K, 0, y, -16, 11, 2)
        d.ring(S, 0, y, -17, 9, 1)
        if i == 3:
            d.box(c, 0, y, 0, 88, 83, 13)
            d.disc("night", 0, y, 7, 39, 3)
            chip(d, 30, y + 39, 6.8, "stone")
        else:
            d.ring(c, 0, y, 4, 39, 2.45)
            for k in range(4):
                a = k * pi / 4
                d.rod(S, (-39 * sin(a), y - 39 * cos(a), 2), (39 * sin(a), y + 39 * cos(a), 2), 0.8)
        d.ring(c, 0, y, 19, 38, 2.1)
        d.ring(S, 0, y, 20, 35.7, 0.85)
        d.ring(S, 0, y, 20, 24, 0.7)
        for u, v in circle(12):
            d.rod(S, (38 * u, y + 38 * v, 19), (6 * u, y + 6 * v, 21), 0.64)
        d.disc(G, 0, y, 21, 7, 3)
        for u, v in circle(4):
            d.rod(c, (38 * u, y + 38 * v, 4), (38 * u, y + 38 * v, 19), 1.45)
        if i in (4, 7):
            for a in pm:
                d.box(G if i == 7 else c, a * 19, y + 39, 7, 4, 17, 7)
            d.box("oak" if i == 4 else S, 0, y + 47, 7, 43, 5, 7)
            d.box("shadow", 0, y + 47, 7, 23, 6, 8)
    z = 0 if p == H else 11
    d.joint("rotor", (0, y, z), "Y" if p == H else "Z", "spin", [2, 1.6, 2.2, 2.6, 2, 3.2, 2.9, 2, 2.8, 4][i], 360)
    r = 47 if p == H else 21
    for k in range(count):
        a = k * 360 / count
        x, t = r * sin(radians(a)), r * cos(radians(a))
        R = turn(-a - 10)
        if p == H:
            R = turn(90, 0) @ R
        fn = d.box if i in (1, 3, 5) else d.oval
        if i == 9:
            d.oval(("cherry", "pink"), x, y, t, 22, r * 1.53, 4, R)
            d.oval("pink", x * 0.69, y - 1.3, t * 0.69, 11, r * 0.82, 3, R)
        else:
            fn(blade, x, y if p == H else y + t, t if p == H else z, 19 if count < 5 else 14, r * 1.53, 3, R)
        if p == H:
            d.rod(G, (0, y, 0), (0.45 * x, y, 0.45 * t), 2.2)
            pin(d, G, 0.45 * x, y - 1, 0.45 * t, 2.7)
    if p == H:
        d.pot(c, 0, y - 3, 0, 12, 12, 6)
    else:
        d.disc(G, 0, y, z, 8, 10)


def purifier(d, i, p, c, trim):
    original.purifier(d, i, p, c, trim)
    level = [54, 92, 64, 48, 115, 83, 62, 71, 100, 124][i]
    d.group = "body"
    if i in (1, 4, 8):
        z = 26
        y = level - 7
        d.pot("shadow", 0, 0.2, 0, 31, 31, 4)
        d.pot(trim, 0, 5, 0, 31, 31, 3)
        d.pot(c, 0, level - 3, 0, 28, 27, 3)
        d.pot(K, 0, level, 0, 23, 23, 1.4)
        for r in (19, 13, 7):
            d.ring("slate", 0, level + 1.6, 0, r, 1.1, a=turn(90, 0))
        for s in pm:
            for j in (0, 1):
                pin(d, A, s * (12 + j * 4), y, 23 - j * 2, 1.3)
    elif i in (5, 9):
        y, z = 13, 29
        d.pot(K, 0, 0, 0, 34, 34, 3.5)
        d.pot(trim, 0, 4, 0, 33, 33, 1.8)
        d.ring("spruce" if i == 9 else "iris", 0, level - 15, 2, level - 44, 2)
        if i == 9:
            pin(d, G, 0, level - 15, 4, 7)
            pin(d, "pearl", 0, level - 15, 7, 4.7)
    else:
        z = 24
        y = level * 0.8
        w = 110 if p == W else 68
        for j in range(4):
            d.box(S if i == 7 else c, 0, level * (0.16 + 0.12 * j) - 2, 24, w - 15, 1.1, 1.4)
        for a in pm:
            knob(d, a * (w * 0.5 - 9), level * 0.6, 23, S, 1.5)
        if i == 0:
            d.box("tape", -23, y + 1, 21.4, 18, 5, 1, 19)
            chip(d, 24, level - 2, 21.3)
        if i == 6:
            for a in pm:
                d.box("slate", a * 22, level + 1, 0, 15, 4, 28)
                d.box("pink", a * 20, level + 2, 0, 16, 4, 30, -a * 18)
        if i == 7:
            for k in range(-5, 6):
                d.box("slate", k * 8, level + 4, 0, 4, 1, 21)
        if i in (3, 6, 7):
            for j in range(3):
                d.box(A if i == 3 else "mint", -23 + j * 4, y, 21.4, 2.3, 2.3, 1)
    if i >= 4:
        d.disc("shadow", 0, y, z + 1.8, 7.5, 3.4)
        d.disc(A, 0, y, z + 3, 6.5, 1.6)
        for j in range(-2, 3):
            a = j * 0.44
            d.disc("cherry" if j == 2 else K, 5 * sin(a), y + 5 * cos(a), z + 4, 0.69, 0.55)
        d.parts["meter"].clear()
        d.group = "meter"
        d.box("cherry", 0, y + 2, z + 5, 1.65, 8, 1.7)
        d.disc(G, 0, y, z + 6, 1.9, 1.2)
    else:
        d.finish = LIGHT
        d.disc("mint", 0, y, z + 4, 3.4, 1.2)
        d.finish = None


def candle(d, i, p, c, trim):
    radius = [25, 31, 19, 29, 25, 24, 15, 23, 24, 20][i]
    wax = [51, 23, 80, 36, 49, 27, 71, 47, 33, 51][i]
    level = 56 if i in (6, 9) else 0
    y = level + wax + 6
    d.lathe(trim, 0, 0, 0, [(30, 0), (32, 1), (35, 4), (35, 5.5), (34, 6), (26, 5)])
    d.pot("brass" if i < 4 else G, 0, 3.3, 0, 35.45, 35.45, 1.3, 24)
    if p == W:
        d.disc(trim, 0, 41, -35, 35, 7)
        d.ring("brass", 0, 41, -31, 30, 1.7)
        d.box(trim, 0, 8, -25, 15, 9, 23)
    if i in (5, 8):
        for a, b in circle(8 if i == 8 else 5):
            d.oval(
                (trim, "mint" if i == 8 else "white"),
                26 * a,
                12,
                26 * b,
                20,
                39,
                15,
                turn(-np.degrees(np.arctan2(b, a)), 1) @ turn(-44),
            )
    if level:
        d.lathe(
            trim, 0, 4, 0, [(25, 0), (22, 5), (12, 10), (7, 17), (6, 42), (9, 46), (22, 50), (29, 57), (26, 59)]
        )
        pin(d, c, 0, 34, 0, 11.7)
        for j in (21, 44):
            d.pot(G, 0, j, 0, 9, 10, 3)
    if i == 4:
        d.ring(trim, 0, 45, -25, 40, 4)
        d.ring(G, 0, 45, -24, 35, 1.5)
    r = radius
    d.lathe(
        c,
        0,
        level + 5,
        0,
        [(r - 2, 0), (r, 2), (r, wax - 2), (r - 1, wax + 0.5), (r - 4, wax + 1), (r - 9, wax - 1), (0, wax - 2)],
    )
    if i in (0, 3, 7):
        d.pot(trim, 0, level + 10, 0, r + 1, r + 1, wax * 0.46)
        for j in (10, 10 + wax * 0.46):
            d.pot("copper" if i == 3 else trim, 0, level + j, 0, r + 1.5, r + 1.5, 1.9)
        v = level + 10 + wax * 0.23
        d.disc(A, 0, v, r + 1, 7, 3)
        if i == 3:
            d.ring("stone", 0, v, r + 2.7, 5, 0.62)
            for a in pm:
                for b in pm:
                    d.disc("cherry", a * 1.8, v + b * 1.8, r + 2.7, 0.85, 0.4)
        else:
            star(d, G if i == 7 else "brass", 0, v, r + 3, 4.4)
    if i == 9:
        for u, v in circle(6):
            pts = [(u * x, h, v * x) for x, h in ((25, 58), (33, 73), (28, 86), (33, 99))]
            d.path(G, pts, 2.25)
            pin(d, G, *pts[-1], 3.9)
    for k in range(3):
        a = k * 1.19 + 0.47
        drop = min(wax * 0.43, (7 + k * 4) * (1.9 if i == 2 else 1))
        u, v = cos(a), sin(a)
        pts = [((r - 3) * u, y - 1, (r - 3) * v), (r * u, y - 3, r * v), (r * 1.01 * u, y - drop, r * 1.01 * v)]
        d.path(c, pts, 2.27)
        pin(d, c, *pts[-1], 2.86)
    d.pot(K, 0, y - 4, 0, 1.65, 1.65, 12)
    d.joint("flame", (0, y + 6, 0), "Z", "rock", round(1.3 + i * 0.07, 2) if i % 2 == 0 else 1.6, 9)
    d.finish = LIGHT
    d.lathe(
        ("FF8B1F", "FFFFCE"), 0, y + 6, 0, [(0.1, 0), (5, 1), (8, 5), (9, 10), (8, 15), (5, 22), (0.01, 31)], 20, 5
    )


def leaf(d, c, x, y, z, yaw, length, width, rise, fall):
    # Folded blades with a thin spine and drooping tips. The profile bends in the radial plane.
    rings = []
    for t, w in ((0, 0.06), (0.21, 0.73), (0.48, 1), (0.75, 0.7), (1, 0.015)):
        u = length * t
        v = rise * t - fall * t * t
        b = width * w / 2
        rings.append([(u, v + b * 0.24, 0), (u, v, b), (u, v - b * 0.22, 0), (u, v, -b)])
    d.solid(rings, c, (x, y, z), turn(-yaw, 1))


def plant(d, i, p, c, v):
    if p == H:
        for a, b in circle(3):
            d.rod("brass", (28 * a, 33, 28 * b), (0, 122, 0), 1.55)
        d.pot(G, 0, 120, 0, 8, 12, 6)
    if p == W:
        d.box("oak", 0, 27, -28, 72, 60, 8)
        d.box(c, 0, 6, 0, 82, 12, 60)
        for a in pm:
            knob(d, 27 * a, 48, -24)
    rim = G if i >= 7 else c
    d.lathe(c, 0, 0, 0, [(20, 0), (22, 2), (27, 19), (29, 31), (27, 34)])
    d.pot(rim, 0, 29 if i < 7 else 32, 0, 31, 31, 7 if i < 7 else 3)
    d.pot("shadow", 0, 34, 0, 27, 27, 2.55)
    d.pot(c, 0, 0, 0, 24, 25, 4)
    if i > 0:
        d.pot("cream" if i < 7 else G, 0, 4, 0, 24, 24, 2.2, 24)
    for j in range(4):
        pin(d, "stone" if j % 2 else "cocoa", 21 * cos(1.81 * j), 35, 21 * sin(1.81 * j), 2.6)
    if i in (0, 4):
        d.lathe(v, 0, 34, 0, [(9, 0), (13, 10), (15, 38), (11, 61), (6, 68), (1, 70)])
        for a in pm:
            y = 57 + a * 9
            d.path(v, [(0, y, 0), (20 * a, y, 0), (26 * a, y + 6, 0), (26 * a, y + 24, 0)], 6)
            pin(d, v, 26 * a, y + 24, 0, 6)
            for k in range(3):
                d.rod(A, (a * 11, 54 + k * 14, 8), (a * 14, 55 + k * 14, 10), 0.7)
            if i == 4:
                star(d, "pink", a * 25, y + 34, 0, 10, 6)
        if i == 4:
            d.pot("cocoa", 0, 96, 0, 27, 26, 4, 20, -7)
            d.pot("oak", 0, 99, 0, 17, 12, 15, 20, -7)
            d.pot("cocoa", 0, 100, 0, 17.5, 16, 4, 20, -7)
        else:
            star(d, "fuchsia", 0, 104, 1, 11, 6)
            pin(d, "lemon", 0, 104, 4, 3.3)
            d.box("tape", 12, 19, 24, 14, 5, 1, turn(26, 1) @ turn(7))
            d.path("copper", [(-12, 29, 24), (-10, 24, 25), (-13, 20, 23), (-12, 14, 22)], 0.76)
    elif i in (1, 2, 5, 8):
        n = 9 if i == 8 else 6
        for k in range(n):
            length, up, down = {1: (31, 53, 27), 2: (29, 98, 24), 5: (39, 62, 32), 8: (52, 64, 58)}[i]
            leaf(d, v if k % 2 else "lime", 0, 35, 0, 360 * k / n, length, 19, up - (k % 3) * 5, down)
        if i == 5:
            for a in pm:
                d.path("moss", [(23 * a, 36, 6), (32 * a, 33, 9), (32 * a, -11, 13)], 1.3)
                for k in range(5):
                    d.oval(v if k % 2 else "lime", 32 * a, 31 - k * 10, 13, 13, 20, 8, a * 30 * (-1) ** k)
        if i == 8:
            for k in range(5):
                d.oval(("fuchsia", "pink"), 0, 67 + k % 2 * 4, 0, 14, 40, 16, k * 22 - 44)
    elif i == 3:
        for a in (-1, 0, 1):
            h = 75 - abs(a) * 19
            d.rod("jade", (0, 34, 0), (a * 29, h, 0), 2)
            star(d, v, a * 29, h, 0, 21, 6)
            d.disc("cocoa", a * 29, h, 6, 8)
            pin(d, "amber", a * 29 - 2, h + 2, 8, 2)
    elif i == 6:
        d.rod("cocoa", (0, 33, 0), (20, 118, 0), 5)
        for k in range(3):
            x, y = 11 + 5 * k, 72 + 27 * k
            d.oval(("spruce", "leaf"), x, y, 0, 53 - 8 * k, 48 - 6 * k, 52 - 9 * k)
            for s in pm:
                pin(d, "lime", x + s * (19 - 4 * k), y + 4, 14 - k * 2, 3.3)
    else:
        for a in pm if i == 9 else (1,):
            for k in range(6):
                d.pot("cocoa" if k % 2 else "A66538", a * 5.4 * k, 35 + 13 * k, 0, 6.1, 5, 15, 14, -a * 22)
            for k in range(9):
                leaf(
                    d,
                    ("leaf", "lime", "moss")[k % 3],
                    a * 30,
                    114,
                    0,
                    k * 40 + 15 * a,
                    45 + k % 2 * 10,
                    23,
                    46 + k % 2 * 14,
                    67 + k % 3 * 4,
                )
            for k in range(3):
                d.oval("cocoa", a * 30 - 10 + 10 * k, 105, 9, 14, 19, 16)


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
    edge = ["oak", S, A, "clay", T, "pink", "jade", "brass", K, G][i]
    d.box(edge, 0, 0, 0, w, h, 5, cut=0.026)
    d.box("cocoa", 0, 0, -2.6, w - 8, h - 8, 0.5)
    d.box("shadow", 0, h * 0.27, -2.9, 14, 5, 1)
    d.disc(G, 0, h * 0.27, -3.5, 1.6, 0.8)
    d.box(c, 0, 0, 3, w - 8, h - 8, 2, cut=0.018)
    if i >= 5:
        d.edge(G if i >= 7 else A, 0, 0, 4, w - 9, h - 9, 1.3)
    d.finish = INK
    start = len(d.parts["body"])
    if i in (0, 2):
        for a in pm:
            d.box(A, a * (w / 2 - 8), h / 2 - 6, 36, 27, 7, 1, 23 * a)
    if i in (0, 1, 3, 5, 9):
        d.disc(["mint", A, "", "pink", "", "pool", "", "", "", "iris"][i], 0, 3, 5, min(w, h) * 0.334, 1, 36)
    if i == 2:
        for k in range(5):
            d.box("coral", 0, k * 8 - 25, 5, 60, 4, 1, -20)
    if i in (4, 6):
        for k in pm:
            d.disc("mint", k * 33, k * 12, 5, 10, 1)
            d.disc("pool", k * 39, k * -7, 6, 5, 1)
            d.disc(A, k * 33 - 2, k * 12 + 3, 7, 2, 1)
    if i == 7:
        for a in pm:
            d.box("pink", a * 34, 0, 5, 7, 96, 1)
    if i == 8:
        for k in range(4):
            d.box("clay", 0, k * 6 - 25, 5, 103, 3, 1)
    if i in (3, 5, 8, 9):
        for a in pm:
            for b in pm:
                star(d, "lemon" if i == 9 else "white", a * w * 0.32, b * h * 0.25, 6, 6, 4)
    emblem(d, m, 0, 4, 14, 30 if h > 90 else 23, accent)
    d.box("cream" if c in ("blue", T, "night", "lilac") else "cocoa", 0, -h * 0.362, 32, w * 0.4, 2, 1)
    d.flatten(start, 4.2, 0.027)


def lamp(d, i, p, c, stem):
    height = [48, 55, 103, 46, 81, 121, 84, 118, 113, 105][i]
    h = height
    if p == H:
        d.lathe(stem, 0, h - 7, 0, [(5, 0), (7, 6), (16, 10), (16, 13)])
        d.pot(stem, 0, 35, 0, 2, 2, h - 35)
        h = 37
    elif p == W:
        d.disc(stem, 0, 24, -26, 22, 7)
        d.ring(G, 0, 24, -22, 18, 1.5)
        d.path(stem, [(0, 24, -26), (0, 24, 0), (0, h, 0)], 4)
    else:
        end = h - 37 if i == 7 else h - 25 if i == 8 else h - 2
        d.lathe(stem, 0, 0, 0, [(21, 0), (23, 2), (23, 5), (15, 7), (7, 10), (4, 16), (3.8, end)])
        d.pot("brass" if i < 5 else G, 0, 2, 0, 23.5, 23.5, 2)
        d.pot(G, 0, 12, 0, 6, 6, 5)
        d.pot(G, 0, min(h - 21, end - 3), 0, 6, 6, 6)

    def bulb(x, y, z, w, v, col="pearl"):
        d.finish = LIGHT
        d.oval(("FFD365", col), x, y, z, w, v, w)
        d.finish = None

    if i == 1:
        d.oval(c, 0, 27, 0, 41, 43, 41)
        d.pot(stem, 0, 9, 0, 18, 16, 5)
    if i == 5:
        for a in pm:
            d.path(stem, [(0, 73, 0), (a * 28, 82, 0), (a * 31, 94, 0)], 3)
            d.pot(G, a * 31, 80, 0, 5, 10, 6)
            bulb(a * 31, 98, 0, 34, 34)
    if i in (0, 2, 4):
        d.pot(("FFC185" if i != 2 else "A9FFD2", c), 0, h - 17, 0, 35, 18 if i != 4 else 30, 35, 8)
        d.pot(stem, 0, h - 18, 0, 36, 36, 4, 8)
        d.pot(G, 0, h + 16.5, 0, 19 if i != 4 else 31, 19 if i != 4 else 31, 2, 8)
        bulb(0, h - 13, 0, 24, 24)
    elif i in (1, 3):
        bulb(0, h - 6, 0, 43, 28)
        d.lathe(c, 0, h - 6, 0, [(30, 0), (34, 3), (34, 7), (28, 20), (15, 28), (4, 30), (0, 30)])
        for a, b in circle(6):
            pin(d, A, 26 * a, h + 13, 26 * b, 5)
    elif i == 6:
        bulb(0, h, 0, 46, 54)
        for a, b in circle(8):
            d.rod(stem, (23 * a, h - 23, 23 * b), (23 * a, h + 23, 23 * b), 2)
        for y in (h - 27, h + 22):
            d.pot(c, 0, y, 0, 28, 28, 6, 8)
            d.pot(G, 0, y + 2, 0, 28.5, 28.5, 1.5)
        d.pot(c, 0, h - 43, 0, 7, 3, 17)
        pin(d, G, 0, h - 29, 0, 5)
    elif i == 7:
        d.ring(stem, 0, h, 0, 39, 4)
        d.finish = LIGHT
        star(d, ("FFAA1A", "FFFF94"), 0, h, 0, 39)
    elif i == 9:
        for a, b in circle(6):
            d.path(stem, [(0, h, 0), (a * 30, h - 7, 30 * b), (a * 42, h, 42 * b)], 2.7)
            d.pot(G, 42 * a, h - 4, 42 * b, 6, 10, 6)
            bulb(42 * a, h + 11, 42 * b, 20, 25)
            d.finish = GLASS
            d.pot(("B5FFFC", c), 42 * a, h - 30, 42 * b, 0.2, 8, 27, 6)
            d.finish = None
        pin(d, G, 0, h, 0, 11)
    else:
        d.finish = LIGHT
        d.oval((c, "FFDDD3" if i == 5 else "A1FFFF"), 0, h, 0, 48, 48, 48)
        d.finish = None
        if i == 8:
            for a in pm:
                d.ring(stem, 0, h + a * 8, 0, 36, 3, 36, turn(10 * a, 1))
                pin(d, G, 36 * a, h + a * 8, 0, 5.7)


def tank(d, i, p, c, swimmer):
    w = [97, 104, 99, 125, 119, 108, 149, 121, 155, 161][i]
    h = [56, 69, 63, 53, 79, 70, 72, 84, 68, 79][i]
    z = 44 if p != W else 23
    base = 53 if p == F else 6
    f = z / 2
    y = base + h / 2
    trim = G if i >= 5 else "brass" if i == 0 else c
    wood = "jade" if i >= 7 else "oak" if i == 4 else c
    if p == F:
        d.box("shadow", 0, 3, 0, w - 13, 6, z - 2)
        d.box(wood, 0, base / 2 + 2, 0, w - 11, base - 4, z)
        for a in pm:
            x = a * (w - 12) / 4
            d.box(wood, x, base / 2 + 1, f, (w - 19) / 2, base - 12, 3)
            d.edge(G if i >= 7 else "brass", x, base / 2 + 1, f + 2, (w - 31) / 2, base - 19, 1.65)
            knob(d, a * 8, base * 0.61, f + 2)
    # Water, sand, bubble trail and two angled glints across a clear corner.
    back = ("24BCD9", "1B7FC6") if i % 2 == 0 else ("2271CD", "142469")
    d.finish = LIGHT
    d.box(back, 0, y, -f, w - 2, h, 3, cut=0.01)
    d.finish = None
    d.box("cocoa" if i < 4 else wood, 0, y, -f - 1.9, w, h, 0.8)
    for a in pm:
        post = "cocoa" if i == 0 else trim
        d.box(post, a * (w / 2 - 2), y, f, 4.5, h, 3)
        d.box(post, a * (w / 2 - 2), y, -f + 1, 4, h, 3)
        # Blue end panes pick up the light from the back wall.
        d.finish = PANE
        d.box(("62B8CE", "B3EDFA"), a * (w / 2 - 2), y, 0, 2, h, z - 2)
        d.finish = None
        d.box("white", a * (w / 2 - 12), base + h * 0.7, f + 0.35, 2.4, h * 0.235, 1, -24)
        if a < 0:
            d.box("white", a * (w / 2 - 18), base + h * 0.72, f + 0.35, 1.45, h * 0.14, 1, -24)
        for k in range(3):
            x = a * (w * 0.335 + k * 4)
            d.oval("leaf" if a == -1 else "coral", x, base + 12, -4, 6, 15 + k * 5, 5, (k - 1) * -23)
            d.oval("stone" if k % 2 else "oak", a * (w * 0.29 + k * 5), base + 9, f * 0.44, 8, 4 + k, 6)
    for k in (0, h):
        d.box(wood, 0, base + k, 0, w + 4, 9, z + 6, cut=0.18)
        d.box(trim, 0, base + k + (2 if not k else -2), 0, w + 4.5, 1.7, z + 6.7)
        if i == 0:
            chip(d, -w * 0.3, base + k + 3, f + 3.4)
    d.box(("oak", "cream"), 0, base + 6, -1, w - 9, 7, z - 6, cut=0.37)
    for k in range(3):
        pin(d, "pool", w * 0.22 + (-1) ** k * 3, base + h * 0.46 + k * 7, -f + 5, 1.7 + k * 0.58)
        pin(d, "white", w * 0.22 + (-1) ** k * 3 - 0.65, base + h * 0.46 + k * 7 + 0.7, -f + 7, 0.8)
    if i in (1, 6):
        d.box(c, 0, base + h + 6, 0, 34, 8, z * 0.7)
        d.box(G, 0, base + h + 9, 0, 14, 3, 5)
    if i in (2, 7):
        d.ring(G, 0, base + h * 0.49, -z * 0.31, h * 0.34, 3)
        if i == 7:
            d.pot(G, 0, base + h + 4, 0, 6, 3, 2.6)
            pin(d, "white", 0, base + h + 8, 0, 3.5)
            d.finish = LIGHT
            d.disc("pearl", w * 0.34, base + h * 0.78, -f + 3, 9, 1)
            d.finish = None
    if i == 4:
        for a in pm:
            d.pot("oak", a * 29, base + h + 3, 0, 9, 10, 13)
            for j in range(5):
                leaf(d, "leaf" if j % 2 else "lime", 29 * a, base + h + 15, 0, 72 * j, 12, 8, 25, 13)
    if i in (5, 8):
        for a in pm:
            d.box(G, a * (w / 2 - 3), y, f, 7, h, 4)
            pin(d, G, a * (w / 2 - 3), base + h + 7, 0, 6.6)
    if i == 9:
        for a in (-1, 0, 1):
            d.pot(G, 32 * a, base + h + 4, 0, 15, 1, 25 - 8 * abs(a), 6)
            pin(d, "cherry", 32 * a, base + h + 29 - 8 * abs(a), 0, 3.2)
    y = base + h * 0.54
    d.joint("swimmer", (0, y, 2), "X", "slide", round(5 + i * 0.4, 1), w * 0.18)
    fish(d, swimmer, 0, y, 2, 14 if i < 4 else 18)
    if i in (3, 6, 8, 9):
        fish(d, "pink", -w * 0.17, y + 12, 0, 7)
        fish(d, "lemon", w * 0.13, y - 12, 0, 6)


def trophy(d, i, p, c):
    # Keep the four joke prizes recognisable. Give every piece the same engraved base.
    if i not in (0, 3, 4, 7, 9):
        original.trophy(d, i, p, c)
        if i == 1:
            d.pot("brass", 0, 63, 0, 7, 8, 7)
        if i == 2:
            d.oval("pink", -12, 54, 18, 6, 3, 3)
        if i == 6:
            d.ring("brass", 0, 65, 7, 5.5, 1.4)
            d.box("shadow", 0, 65, 7, 6, 1.5, 1, 32)
        if i == 8:
            d.oval("amber", 0, 47, 22, 16, 7, 7)
    else:
        d.box(K, 0, 6, 0, 60, 12, 43)
        d.box("slate", 0, 12, 0, 58, 2, 41)
        d.lathe(G, 0, 13, 0, [(19, 0), (20, 2), (14, 4), (7, 9), (8, 13), (11, 14)])
        if i == 0:
            d.box("brass", 0, 34, 0, 64, 15, 12, cut=0.28)
            d.box("cocoa", 0, 34, 6, 52, 2, 1)
            for j in range(-4, 5):
                x = j * 6.4
                h = 6 if j == 2 else 31 - abs(j)
                d.box(A, x, 39 + h / 2, 0, 4.4, h, 6, j * -1.8, cut=0.4)
            chip(d, 12, 44, 3.3, "oak", 0.64)
        if i == 3:
            d.box(("teal", "mint"), 0, 43, 0, 70, 30, 42, 12, cut=0.46)
            d.oval(T, 0, 43, 21, 37, 14, 2, 12)
            star(d, "mint", 0, 43, 22.5, 6, 4)
            for j in range(3):
                x, y = -19 + j * 16, 57 + 9 * (j % 2)
                pin(d, "pool", x, y, 2, 9)
                pin(d, "white", x - 3, y + 3, 9, 2)
            for j in range(4):
                pin(d, "white", 13 + j * 5, 62 - (j % 2) * 4, 10, 4)
        if i == 4:
            for s in pm:
                d.path(
                    G,
                    [
                        (x * s, y, 0)
                        for x, y in ((27, 59), (35, 63), (42, 60), (44, 53), (43, 46), (39, 40), (33, 38), (20, 38))
                    ],
                    2.7,
                )
                pin(d, G, 33 * s, 36, 0, 2.7)
            d.lathe(G, 0, 26, 0, [(8, 0), (15, 4), (23, 11), (29, 22), (32, 38), (33, 41), (30, 42)])
            d.pot("shadow", 0, 66, 0, 29, 29, 2.5)
            for k in range(7):
                pin(d, "white", 18 * cos(k * 0.9), 69 + k % 2 * 1.5, 18 * sin(k * 0.9), 10.5)
            for a in pm:
                pin(d, "white", a * 9, 80, 0, 12)
            pin(d, "white", 0, 85, 3, 10)
            pin(d, "white", 26, 68, 19, 7.6)
            pin(d, "white", 27, 59, 19, 4)
            star(d, A, 0, 53, 31, 10)
        if i == 7:
            d.pot(G, 0, 24, 0, 18, 28, 9)
            for j in range(9):
                leaf(d, "leaf" if j % 2 else "moss", 0, 33, 0, j * 40, 25, 14, 9, 6)
            fish(d, c, 0, 58, 0, 40, True)
            d.pot(G, 11, 77, 0, 9, 11, 5)
            for u, v in circle(5):
                top = (11 + u * 13, 92, 13 * v)
                d.rod(G, (11 + 9 * u, 81, 9 * v), top, 1.4)
                pin(d, "cherry", *top, 2.1)
        if i == 9:
            d.pot(G, 0, 25, 0, 12, 16, 17)
            d.pot(c, 0, 38, 0, 20, 20, 47)
            for j in range(3):
                d.pot("spruce", 0, 48 + j * 9, 0, 21, 21, 4)
            for h in (37, 81):
                d.pot(G, 0, h, 0, 23, 23, 5)
            for a in pm:
                for k in range(3):
                    d.oval(G, a * (29 + 3 * k), 49 + 12 * k, 0, 11, 33 + 9 * k, 9, -(75 - 13 * k) * a)
                pin(d, "brass", a * 21, 54, 3, 5)
            star(d, G, 0, 62, 22, 19)
            d.ring(G, 0, 98, 0, 19, 4)
    for a in pm:
        d.box("slate", a * 22, 6, 21.55, 1.25, 10, 0.45, -38 * a)
    d.box(G, 0, 6, 22, 27, 7, 1.6)
    for j in range(2):
        d.box("copper", 0, 7 - j * 2, 23, 20 - 6 * j, 0.8, 0.5)


def clock(d, i, p, c, accent):
    original.clock(d, i, p, c, accent)
    y = 122 if p == F else 49
    group = d.group
    d.group = "body"
    d.ring(G if i > 2 else S, 0, y, 15, 36.5, 1.35)
    d.ring("stone", 0, y, 16, 32, 0.74)
    for j in range(4):
        d.box(K, 29 * cos(j * pi / 2), y + 29 * sin(j * pi / 2), 17.7, 6, 2, 1, j * 90)
    d.disc("shadow", 0, y, -11.7, 25, 1.7)
    d.disc("slate", 0, y, -12.7, 22.5, 1)
    for a in pm:
        d.disc(S, 13 * a, y, -13.5, 2.4, 1)
    if i in (0, 6):
        for a in pm:
            d.box(G, a * 29, y + 34, 13, 32, 2, 2, -38 * a)
    if i == 1:
        for a in pm:
            for b in pm:
                knob(d, 35 * a, y + 35 * b, 11, S, 2.25)
        chip(d, -6, y - 42, 11.2)
    if i in (4, 9):
        for a in pm:
            d.box(G if i == 9 else "shadow", a * 26, y + 44, 16, 74, 3, 2, -28 * a)
    if i in (2, 7):
        for a in pm:
            d.oval("fuchsia", 29 * a, y + 44, 13, 7, 15, 3)
            for k in pm:
                d.box(A, a * 38, y - 11 + 4 * k, 15, 12, 1.3, 1, k * a * 14)
    if p == F:
        d.edge(G, 0, 48, 17.4, 43, 65, 2.3)
        d.box(G, 0, 16, 0, 74, 3, 39)
        for a in pm:
            d.pot(G, 23 * a, 18, 17, 2.5, 2.5, 65)
    if group == "pendulum":
        length = 72 if p == F else 31
        d.group = group
        d.ring(G, 0, y - 34 - length, 25, 10, 1.8)
        d.disc("pearl", 0, y - 34 - length, 26, 4, 1)
    if i == 5:
        for a, b in circle(8):
            pin(d, "lemon", 45 * a, y + 45 * b, 10, 3)


DRAW = [screen, fan, purifier, candle, plant, poster, lamp, tank, trophy, clock]
ANGLES = [(0, 0), (-90, 0), (0, 90), (180, 0), (90, 0), (0, -90)]
LABELS = ["FRONT", "LEFT", "TOP", "BACK", "RIGHT", "UNDER"]


def geometry(d, group=None):
    (points, ns, paint), mat = collect(d, group)
    return points, ns, paint, mat


def fit(d, row, units):
    """Anchor each drawing at the catalogue socket and fit the silhouettes to its clearance box."""
    placement = row["placement"]
    dims = np.array(row["sizeStuds"])
    lower = -dims / 2
    mount = 2 if placement == W else 1
    lower[mount] = -dims[mount] if placement == H else 0
    upper = lower + dims
    body = geometry(d, "body")
    pt = body[0].reshape(-1, 3)
    lo, hi = pt.min(0), pt.max(0)
    if not row["animated"]:
        assert not d.joints
        body[0][:] = (body[0] - lo) * (dims / (hi - lo)) + lower
        return body, None, None, None
    fresh = d.joints[0]
    joint = row["joints"][0]
    name = joint["name"]
    assert len(d.joints) == 1 and list(d.parts) == ["body", name]
    assert all(joint[k] == fresh[k] for k in ("motion", "axis", "seconds", "name"))
    socket = np.array(fresh["pivot"])
    target = np.array(joint["pivot"])
    slider = joint["motion"] == "slide"
    assert joint["amplitude"] == round(fresh["amplitude"] * (units if slider else 1), 4)
    mover = geometry(d, name)
    delta = mover[0].reshape(-1, 3) - socket
    axis = "XYZ".index(joint["axis"])
    amplitude = abs(joint["amplitude"])
    travel = np.eye(3)[axis] * amplitude if slider else np.zeros(3)

    def sweep(q):
        low, high = q.min(0), q.max(0)
        if joint["motion"] == "spin":
            axes = np.arange(3) != axis
            r = np.linalg.norm(q[:, axes], axis=1).max()
            low[axes], high[axes] = -r, r
        if joint["motion"] == "rock":
            for a in np.linspace(-amplitude, amplitude, 75):
                rotated = q @ turn(a, axis).T
                low = np.minimum(low, rotated.min(0))
                high = np.maximum(high, rotated.max(0))
        return low, high

    # Leave room on both ends of a slide, and keep the disc of rotation circular.
    neg, pos = sweep(delta)

    def room(margin, extent):
        return np.where(extent > 0, margin / np.maximum(1e-9, extent), np.inf)

    k = np.minimum(room(target - lower, socket - lo), room(upper - target, hi - socket))
    k = np.minimum(k, np.minimum(room(target - lower - travel, -neg), room(upper - target - travel, pos)))
    if not slider:
        mask = np.arange(3) != axis
        k[mask] = k[mask].min()
    assert np.all(np.isfinite(k)) and np.all(k > 0), row["name"]
    body[0][:] = (body[0] - socket) * k + target
    mover[0][:] = (mover[0] - socket) * k + target
    # Extend just the fixed support to the floor, wall or ceiling.
    end = upper[mount] if placement == H else lower[mount]
    a = body[0][:, :, mount]
    b = target[mount]
    hit = a.max() if placement == H else a.min()
    away = a > b if placement == H else a < b
    a[away] = b + (a[away] - b) * (end - b) / (hit - b)
    assert np.isclose(a.max() if placement == H else a.min(), end)
    lo, hi = sweep(mover[0].reshape(-1, 3) - target)
    assert np.all(lo + target - travel >= lower - 1e-6) and np.all(hi + target + travel <= upper + 1e-6), row[
        "name"
    ]
    assert np.all(body[0] >= lower - 1e-6) and np.all(body[0] <= upper + 1e-6), row["name"]
    full = tuple(np.concatenate((a, b)) for a, b in zip(body, mover))
    return full, body, mover, target


def studies(num):
    cat = CAT["categories"][num - 1]
    entries, old = original.COLLECTIONS[cat["id"]]
    for i, (name, p, scale, note, *args) in enumerate(entries):
        row = CAT["items"][(num - 1) * 10 + i]
        assert (row["category"], row["row"], row["name"], row["placement"]) == (cat["id"], i + 1, name, p)
        d = Study()
        DRAW[num - 1](d, i, p, *args)
        data = fit(d, row, scale / 100)
        before = Drawing()
        old(before, i, p, *args)
        angle = (20, 12)
        if p == H:
            angle = (26, -31 if num == 2 else -16)
        if num == 5:
            angle = (21, 16)
        if num == 6:
            angle = (13, 7)
        if num == 8:
            angle = (15, 9)
        yield row, angle, before, data


# Publication design. The name, grade, dimensions and movement wording are read from decor.json.
PAPER = "#FFFAEF"
PINE = "#0D4138"
DEEP = "#142E2C"
BRONZE = "#97621B"
GILT = "#ECC057"
MILK = "#FFF2D8"
MUTED = "#516865"
RULE = "#D6CBB4"
RARITY_INK = ["#585664", "#096858", "#175AAF", "#883D9B", "#9F4B0C"]


@lru_cache(None)
def font(size, face):
    return ImageFont.truetype(
        {"serif": "georgiab", "regular": "segoeui", "bold": "segoeuib", "mono": "consolab", "italic": "georgiai"}[
            face
        ]
        + ".ttf",
        size,
    )


class Plate:
    def __init__(self, w, h):
        self.img = Image.new("RGB", (w, h), PAPER)
        self.g = ImageDraw.Draw(self.img)
        self.w, self.h = w, h

    def text(self, x, y, s, size, fill=DEEP, face="bold", align="lm", width=None):
        while width and self.g.textlength(s, font=font(size, face)) > width:
            size -= 1
        assert size >= 17, s
        self.g.text((x, y), s, font=font(size, face), fill=fill, anchor=align)

    def header(self, no, title, right, sub):
        g = self.g
        g.rectangle((0, 0, self.w, 211), PINE)
        g.rectangle((0, 207, self.w, 213), GILT)
        # The salon shears with a little flash on the tip.
        for s in pm:
            x = 130 + 30 * s
            g.ellipse((x - 20, 128, x + 20, 168), outline=GILT, width=9)
            g.polygon([(x - 6, 131), (x + 6, 131), (130 - 43 * s, 43), (130 - 37 * s, 76)], GILT)
        g.ellipse((123, 92, 137, 106), PAPER)
        for x, y, r in ((184, 88, 15), (76, 53, 9)):
            g.polygon(
                [
                    (x - r, y),
                    (x - 3, y - 3),
                    (x, y - r * 1.5),
                    (x + 3, y - 3),
                    (x + r, y),
                    (x + 3, y + 3),
                    (x, y + r * 1.5),
                    (x - 3, y + 3),
                ],
                PAPER,
            )
        g.line((238, 42, 238, 168), "#659080", 2)
        self.text(286, 57, "RAGDOLL SERVICE   /   STAMP COLLECTION     •     " + no, 29, GILT, "mono")
        self.text(282, 133, title, 77, PAPER, "serif")
        self.text(self.w - 65, 79, right, 40, PAPER, "bold", "rm")
        self.text(self.w - 65, 146, sub, 28, "#DCEDDB", "regular", "rm")

    def note(self, x, y, s, w):
        words = s.split()
        line = ""
        for word in words:
            if self.g.textlength(line + " " + word, font=font(26, "regular")) > w:
                self.text(x, y, line, 26, MUTED, "regular")
                line = ""
                y += 36
            line = (line + " " + word).strip()
        self.text(x, y, line, 26, MUTED, "regular")

    def grade(self, x, y, row, size):
        val = row["rarity"]
        c = RARITY_INK[RARITY.index(val)]
        r = int(0.38 * size)
        self.g.polygon([(x, y - r), (x + r, y), (x, y + r), (x - r, y)], c)
        self.text(x + 2 * r, y, val.upper(), size, c, "mono")

    def footer(self, note):
        y = self.h - 76
        self.g.rectangle((0, y, self.w, self.h), PINE)
        self.text(58, y + 36, "FLOPPY SALON    /    DECOR    •    02", 25, GILT, "mono")
        self.text(self.w - 58, y + 36, note, 25, PAPER, "regular", "rm")


def dimension(row):
    return " × ".join(f"{v:g}" for v in row["sizeStuds"])


def explode(board, x, y, angle, row, body, mover, point):
    g = board.g
    joint = row["joints"][0]
    name, axis, kind, amount, period = [joint[k] for k in ("name", "axis", "motion", "amplitude", "seconds")]
    unit = (" stud" if amount < 1 else " studs") if kind == "slide" else "°"
    travel = ("±" if kind != "spin" else "") + f"{amount:g}" + unit
    board.text(x + 184, y + 51, "FIXED BODY", 25, MUTED, "mono", "mm")
    board.text(x + 552, y + 51, name.upper(), 25, PINE, "mono", "mm")
    # Draw leaders to the actual sockets in both independently fitted views.
    a = draw_view(board.img, body, (x + 30, y + 95, 300, 257), angle, point=point)
    b = draw_view(board.img, mover, (x + 424, y + 107, 249, 226), angle, point=point)

    def cross(u, v):
        for c, w in ((PAPER, 9), ("#B8322A", 4)):
            g.line((u - 12, v, u + 12, v), c, w)
            g.line((u, v - 12, u, v + 12), c, w)

    a, b = np.array(a), np.array(b)
    d = b - a
    steps = max(3, int(np.linalg.norm(d) / 18))
    for j in range(1, steps - 1):
        m, n = a + d * j / steps, a + d * (j + 0.52) / steps
        for c, w in ((PAPER, 6), ("#B23328", 3)):
            g.line((*m, *n), c, w)
    cross(*a)
    cross(*b)
    board.text(x + 360, y + 396, f"{kind.upper()} {axis}    {travel}    /    {period:g} s", 27, PINE, "mono", "mm")


def category(num):
    cat = CAT["categories"][num - 1]
    title, group = cat["name"].split("   /   ")
    rig = any(r["animated"] for r in CAT["items"] if r["category"] == cat["id"])
    board = Plate(3210, 5080)
    g = board.g
    board.header(
        f"PLATE {num:02} / 10",
        group + "    ·    " + title,
        "Width × height × depth in studs",
        "Six views share a scale within each row.  "
        + ("Crosses mark pivots. Parts fit each panel." if rig else "Both comparison views fit their panels."),
    )
    x0, x1, x2, x3 = (492, 938, 1514, 2422) if rig else (492, 1134, 1894, 3154)
    for x, label in (
        (60, "DESIGN   /   MOUNT"),
        ((x0 + x1) // 2, "ORIGINAL"),
        ((x1 + x2) // 2, "SALON FINISH"),
        ((x2 + x3) // 2, "SIX VIEWS"),
    ):
        board.text(x, 260, label, 27, PINE if x != 60 else MUTED, "mono", "lm" if x == 60 else "mm")
    if rig:
        board.text(x3 + 360, 260, "EXPLODED   /   ONE CYCLE", 27, PINE, "mono", "mm")
    for j, (row, angle, before, (full, body, mover, point)) in enumerate(studies(num)):
        y = 298 + j * 468
        g.rectangle((x0, y, x1, y + 467), "#F4EEE3")
        g.rectangle((x1, y, x2, y + 467), "#F9E9CC")
        if rig:
            g.rectangle((x3, y, 3155, y + 467), "#EAF1E7")
        g.line((54, y, 3156, y), RULE, 2)
        board.text(63, y + 63, f"{num:02}.{j + 1:02}", 26, BRONZE, "mono")
        board.grade(195, y + 63, row, 25)
        board.text(61, y + 135, row["name"], 44, DEEP, "serif", width=401)
        board.text(62, y + 205, row["placement"].upper(), 26, MUTED, "mono")
        board.text(62, y + 252, dimension(row), 31, PINE, "mono")
        g.line((62, y + 296, 164, y + 296), GILT, 4)
        board.note(62, y + 347, row["detail"], 391)
        old_view(board.img, before, (x0 + 30, y + 55, x1 - x0 - 60, 358), angle)
        draw_view(board.img, full, (x1 + 30, y + 28, x2 - x1 - 60, 398), angle, shadow=row["placement"])
        cw = (x3 - x2) // 3
        scale = 171 / np.ptp(full[0], axis=(0, 1)).max()
        for k, rot in enumerate(ANGLES):
            left = x2 + cw * (k % 3)
            top = y + (k // 3) * 225
            draw_view(board.img, full, (left + 9, top + 14, cw - 18, 187), rot, scale)
            board.text(left + cw // 2, top + 214, LABELS[k], 20, MUTED, "mono", "mm")
        if rig:
            if row["animated"]:
                explode(board, x3, y, angle, row, body, mover, point)
            else:
                board.text(x3 + 360, y + 227, "FIXED ASSEMBLY", 27, MUTED, "mono", "mm")
    board.footer("Dimensions include movement. The original drawing is shown at left for comparison.")
    filename = OUT / Path(cat["sheet"]).name
    board.img.save(filename, compress_level=5)
    print(filename, flush=True)


def overview():
    board = Plate(4000, 4000)
    g = board.g
    board.header(
        "EDITION 02",
        "Salon decorations",
        "100 designs     /     56 moving parts",
        "Width × height × depth in studs     •     The ten comparison sheets follow this order.",
    )
    for i, cat in enumerate(CAT["categories"]):
        y = 238 + i * 366
        group = cat["name"].split("   /   ")[1]
        g.rectangle((42, y, 3958, y + 365), ("#FFF9ED", "#F8EBD7")[i % 2])
        g.rectangle((42, y, 306, y + 365), PINE if i % 2 == 0 else "#175548")
        board.text(78, y + 110, f"{i + 1:02}", 64, GILT, "serif")
        g.line((78, y + 174, 152, y + 174), GILT, 4)
        board.text(78, y + 227, group, 37, PAPER, "bold", width=201)
        for j, (row, angle, before, (full, _, _, _)) in enumerate(studies(i + 1)):
            left = 306 + j * 365
            cx = left + 182
            draw_view(board.img, full, (left + 30, y + 16, 305, 225), angle, shadow=row["placement"])
            board.text(cx, y + 273, row["name"], 31, DEEP, "bold", "mm", 332)
            val = row["rarity"]
            board.text(
                cx, y + 320, val + "   ·   " + dimension(row), 22, RARITY_INK[RARITY.index(val)], "mono", "mm", 333
            )
        g.line((42, y, 3958, y), RULE, 2)
        print(group, flush=True)
    board.footer("40 Common     /     30 Uncommon     /     20 Rare     /     5 Epic     /     5 Legendary")
    board.img.save(OUT / "00_overview.png", compress_level=5)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    args = sys.argv[1:]
    for i, cat in enumerate(CAT["categories"]):
        if not args or cat["id"] in args:
            category(i + 1)
    if not args or "overview" in args:
        overview()
