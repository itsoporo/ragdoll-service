"""V2 cameras in the same seat frame as render_launch. Positive X is screen left.
Each side of a split and each third of a triptych has its own native-resolution camera.
"""

from render_launch import face, hand, gaze, HANK, WANDA, MARI

scenes = {}
pink = (255, 100, 190)
blue = (90, 140, 255)
gold = (240, 220, 150)
copper = (180, 60, 30)
brown = (90, 55, 30)
lemon = ["FFF490", "FFAC25"]
mint = ["B1FCE8", "25CCC2"]
pinkbg = ["FFD4E2", "FA568C"]
bluebg = ["B5EFFF", "46A6F2"]

W = dict(WANDA, skin=(150, 96, 58))
M = dict(MARI, skin=(255, 220, 185), hair=brown)
H = dict(HANK)
P = dict(W, name="Priya Picklesby", skin=(170, 115, 75), seed=570, hair=gold)
Z = dict(H, name="Ziggy Sprocket", skin=(210, 160, 115), seed=391, hair=copper)
A = dict(W, name="Agnes Noodleman", seed=731, skin=(250, 228, 212), eyes=(60, 120, 200), hair=pink)
B = dict(H, name="Bartholomew Spatula", seed=184, skin=(120, 80, 50), eyes=(60, 150, 80), hair=gold)


def who(
    c,
    style="classic",
    expr="neutral_idle",
    x=0,
    y=0,
    z=0,
    g=0,
    dy=0,
    chair="salon",
    cape="cotton",
    body=None,
    **more,
):
    return dict(
        c,
        style=style,
        chair=chair,
        cape=cape,
        body=body or {"surprised": "surprised", "happy_reveal": "happy", "annoyed": "annoyed"}.get(expr, "idle"),
        face=face(expr, Head={"rot": [x, y, z]}, **gaze(dy, g)),
        **more,
    )


def grip(id, at, to, left=False, roll=0, guard=2, sleeve=None, elbow=None, shoulder=None, amount=0.03):
    p = (
        "grip_scissors"
        if id.endswith("scissors")
        else "grip_clippers"
        if id in ("clippers", "hairbrush", "rinse", "foam")
        else "grip_suction_wand"
    )
    d = -1 if at[0] < 0 else 1
    g = dict(
        left=left,
        pose=hand(p),
        tool=dict(at=at, to=to, roll=roll, id=id, guard=guard, amount=amount),
        shoulder=shoulder or [3.6 * d, -2, -3.8],
        elbow=elbow or [3.8 * d, 2, -2.75],
    )
    if sleeve:
        g.update(sleeve=sleeve)
    return g


def free(at, to, left, pose="rest_open", up=(0, 0, -1), sign=None, sleeve=None, elbow=None, shoulder=None):
    d = -1 if at[0] < 0 else 1
    g = dict(
        left=left,
        at=at,
        to=to,
        up=up,
        pose=hand(pose),
        shoulder=shoulder or [d * 3.1, -1, -3.6],
        elbow=elbow or [d * 2.5, 1, -2.1],
    )
    if sign:
        g.update(sign=sign)
    if sleeve:
        g.update(sleeve=sleeve)
    return g


def icon(n, c, bg, gloves, look=(0, 3.02, 0), eye=(0, 3.7, -8.4), fov=27):
    scenes[n] = dict(
        size=(512, 512), room=0, backdrop=bg, eye=eye, look=look, fov=fov, customers=[c], gloves=gloves
    )


def thumb(n, c, room, gloves, look=(0, 2.92, 0), eye=(0, 3.7, -8.4), fov=30, w=1920):
    scenes[n] = dict(size=(w, 1080), room=room, eye=eye, look=look, fov=fov, customers=[c], gloves=gloves)


clip = "clippers"
snip = "safetyscissors"
thumb(
    "t1",
    who(Z, "curly", "surprised", 5, 6, 8, 23, 8, chair="stool", cape="towel"),
    1,
    [
        grip(snip, (-1.86, 3.5, -1.65), (-0.85, 4.1, -1), True, -85, elbow=(-4.1, 4.1, -2.5)),
        free((2.18, 2.57, -1.3), (1.87, 3.67, -1.33), True, up=(-0.6, 0.4, -1), elbow=(3.6, 0.65, -2)),
    ],
    eye=(-0.4, 3.9, -8.1),
    fov=32,
)
sib = (140, 230, 120)
thumb(
    "t3",
    who(P, "quiff", "relaxed_massage", 5, 4, -7, mask=-0.12, cape="silk"),
    4,
    [grip("maskspreader", (-1.44, 2.46, -1.58), (-0.54, 2.73, -0.97), True, 82)],
    eye=(-1.74, 3.6, -6.9),
    look=(-0.4, 2.88, 0),
    fov=26,
)
for n, room, expr, chair, cape, cut in [
    ("t4a", 1, "annoyed", "stool", "towel", None),
    ("t4b", 4, "happy_reveal", "throne", "gold", "highfade"),
]:
    thumb(
        n,
        who(W, "curly", expr, 3, 0, 0, 0, chair=chair, cape=cape, **(dict(cut=cut) if cut else {})),
        room,
        [],
        eye=(0.1, 3.17, -8.2),
        look=(0, 2.34, 0),
        fov=39.5,
        w=960,
    )
for i, cut in enumerate(["buzz", "mohawk", "lowfade"]):
    thumb(
        "t7" + "abc"[i],
        who(
            M,
            "curly",
            ["neutral_idle", "happy_reveal", "annoyed"][i],
            1,
            [-22, 0, 20][i],
            0,
            [12, 0, -12][i],
            hair=blue,
            cut=cut,
            cape="cotton",
            body="idle",
        ),
        2,
        [],
        eye=(0, 4.45, -8.7),
        look=(0, 2.92, 0),
        fov=29,
        w=640,
    )
icon(
    "i1b",
    who(H, "curly", "surprised", 3, -1, -5, -22, 12, cape="striped"),
    mint,
    [grip(snip, (1.42, 3.58, -1.38), (0.67, 4.47, -1.28), False, 95)],
    look=(0.48, 3.05, 0),
    eye=(0.05, 3.22, -8.45),
    fov=28,
)
icon(
    "i2b",
    who(W, "quiff", "surprised", 4, 4, 6, 15, 12, cape="gold"),
    lemon,
    [grip(clip, (-1.35, 3.52, -1.55), (-0.6, 4.13, -0.98), True, 0, 4)],
    look=(-0.39, 3.06, 0),
)
icon(
    "i3b",
    who(P, "bowl", "relaxed_massage", 4, 1, -6, mask=-0.19),
    pinkbg,
    [grip("maskspreader", (-1.35, 2.45, -1.69), (-0.45, 2.7, -1), True, 80)],
    look=(-0.25, 2.9, 0),
    fov=26,
)
icon(
    "i4b",
    who(M, "spiky", "annoyed", 0, -7, 3, -17, 11, hair=brown, cut="buzz", side=1),
    lemon,
    [grip(clip, (1.32, 3.74, -1.46), (0.4, 4.36, -0.6), False, 12)],
    look=(0.32, 3.07, 0),
    eye=(1.7, 3.6, -8.12),
    fov=27,
)
icon(
    "i5b",
    who(B, "curly", "happy_reveal", 3, 2, 7, 0, 5, cut="mohawk", body="idle"),
    bluebg,
    [
        free((1.19, 1.86, -1.53), (1.31, 3.04, -1.58), True, sign="peace"),
        free((-1.22, 2.10, -1.42), (-1.39, 3.22, -1.41), False, sign="peace"),
    ],
    look=(0, 2.8, 0),
    fov=26,
)
thumb(
    "t2b",
    who(H, "spiky", "surprised", 6, 3, -4, -16, 8, cape="striped", body="idle"),
    3,
    [
        grip(clip, (1.79, 3.74, -1.35), (0.78, 4.17, -0.7), False, 6, 3, elbow=(4.9, 4, -1.9)),
        free((-1.85, 2.17, -1.54), (-1.50, 3.19, -1.19), False, "hover", up=(0.5, 0, -1)),
        free(
            (-1.99, 4.58, -0.64),
            (-1.1, 4.18, -0.42),
            True,
            "massage_knead",
            up=(0, 0.9, -1),
            sleeve=sib,
            elbow=(-3.8, 4.8, -1.4),
            shoulder=(-5.7, 3.2, -1.1),
        ),
        free((1.68, 1.59, -1.77), (1.35, 2.59, -1.4), True, sign="peace", sleeve=sib, elbow=(2.95, 0.5, -1)),
    ],
    eye=(0.1, 4, -8.5),
    look=(0, 2.86, 0),
    fov=33,
)
thumb(
    "t5b",
    who(B, "long", "surprised", 2, -10, 5, -20, 14, body="idle", cut="buzz", side=1, cape="gold"),
    4,
    [grip(clip, (1.60, 4.14, -1.34), (0.53, 4.05, -0.56), False, 18, 2, elbow=(4.4, 2.11, -1.85))],
    eye=(1.82, 5.29, -6.9),
    look=(0.48, 3.3, 0),
    fov=28,
)
thumb(
    "t6b",
    who(A, "quiff", "happy_reveal", 4, 4, 8, 13, 4, body="idle", hair=brown, makeup=dict(lips=1), cape="striped"),
    4,
    [grip("blush", (-1.65, 2.45, -1.44), (-0.68, 2.75, -1.03), True, -85)],
    eye=(-1.39, 3.18, -7.5),
    look=(-0.36, 2.86, 0),
    fov=26,
)
thumb(
    "t8b",
    who(M, "curly", "relaxed_massage", 8, 0, -4, hair=copper, cape="silk", cut="lowfade"),
    4,
    [
        free(
            (1.46, 4.44, -0.60), (0.42, 3.82, -0.39), True, "massage_knead", up=(0.55, 1, 0), elbow=(3.6, 3, -2.2)
        ),
        free(
            (-1.43, 4.37, -0.56),
            (-0.41, 3.71, -0.35),
            False,
            "massage_knead",
            up=(-0.55, 1, 0),
            elbow=(-3.5, 3, -2.2),
        ),
    ],
    eye=(0, 4.29, -7.3),
    look=(0, 3.21, 0),
    fov=32,
)
# Final camera choices.
scenes["t4b"]["customers"][0]["face"].update(gaze(7, 0))


scenes["t7b"]["customers"][0]["face"].update(gaze(9, 0))
scenes["t7a"]["customers"][0]["face"].update(gaze(7, 17))
scenes["t7c"]["customers"][0]["face"].update(gaze(7, -16))
scenes["t5b"]["customers"][0]["face"].update(gaze(20, -20))
scenes["i4b"]["customers"][0]["body"] = "idle"
scenes["i4b"]["fov"] = 28.7
# Campaign pickup shots.
thumb(
    "a1",
    who(dict(H, hair=pink), "curly", "surprised", 7, 1, 9, 17, 10, cape="towel", chair="stool"),
    1,
    [grip(snip, (-1.57, 3.61, -1.5), (-0.68, 4.45, -0.98), True, -86, elbow=(-3.1, 1.5, -2.2))],
    eye=(0, 3.62, -8.1),
    look=(0.81, 2.96, 0),
    fov=31,
)
thumb(
    "a4",
    who(
        dict(W, hair=copper),
        "curly",
        "relaxed_massage",
        7,
        -4,
        6,
        mask=-1.8,
        cut="highfade",
        cape="gold",
        chair="throne",
    ),
    4,
    [grip("maskspreader", (1.58, 2.56, -1.5), (0.62, 2.8, -0.9), False, -82)],
    eye=(1.24, 3.43, -7.55),
    look=(-0.89, 2.95, 0),
    fov=29,
)
for n, cut, expr, rot in [("a5r", "mohawk", "happy_reveal", -14), ("a5l", "buzz", "annoyed", 14)]:
    thumb(
        n,
        who(
            dict(B, hair=pink),
            "spiky",
            expr,
            0,
            rot,
            3 if rot > 0 else -4,
            -rot,
            7,
            body="idle",
            cape="striped",
            cut=cut,
        ),
        3,
        [],
        eye=(0, 4.35, -7.85),
        look=(0, 2.88, 0),
        fov=30,
        w=960,
    )


# Keep one L + R per player, give the two signs distinct co-op sleeves.
scenes["i5b"]["gloves"][1]["sleeve"] = sib
icon(
    "i6b",
    who(A, "long", "mouth_wide_open", 7, 7, -5, 13, -12),
    bluebg,
    [grip("toothbrush", (-1.19, 2.14, -1.65), (-0.15, 2.23, -1.16), True, -90)],
    look=(-0.24, 2.70, 0),
    eye=(-0.14, 3.06, -7.5),
    fov=23.5,
)
scenes["t1"]["gloves"][0]["left"] = False
scenes["t2b"]["gloves"][1]["left"] = True
scenes["t2b"]["gloves"][2]["left"] = False
