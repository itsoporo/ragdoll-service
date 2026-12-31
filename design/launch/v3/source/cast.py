"""Who sits in the chair, how they are posed and where the gloves are. Seat frame of render_launch: +X is on the LEFT of the picture."""

import random

from render_launch import HANK, WANDA
from shots import free, grip, who  # v2 poses

COPPER = (205, 66, 28)
SILVER = (206, 204, 226)

# Copper curls and freckles like the winning tile, and the game's own Granny Gertrude (name and seed give her the wrinkles).
THEO = dict(HANK, name="Theo Jellybean", skin=(210, 160, 115), seed=2222, locks=1605, hair=COPPER)
GERT = dict(WANDA, name="Granny Gertrude", seed=1605, skin=(244, 200, 160), hair=SILVER, eyes=(60, 120, 200), shirt=(255, 90, 90))

# Shorn badly: a mown track, bald holes, one side forgotten, and tufts. x, y, z, degrees, length (patches in order).
HACK = [
    (-0.4, 1, -0.65, 52, 0.13),
    (-0.62, 0.66, -0.8, 21, 0.0),
    (0.14, 0.85, -0.66, 18, 0.0),
    (-0.2, 1, 0.0, 16, 0.0),
    (-1, 0.55, -0.2, 17, 0.0),
]
# x, y, z, length, lean, sweep, half width
TUFTS = [
    (-0.32, 0.8, -0.62, 0.62, -0.5, -0.1, 0.13), (-0.27, 0.82, -0.6, 0.78, -0.1, 0.0, 0.15), (-0.22, 0.8, -0.62, 0.55, 0.5, -0.1, 0.13),
    (-0.72, 0.85, -0.35, 0.7, -0.4, 0.1, 0.15), (-0.66, 0.9, -0.35, 0.85, 0, 0.0, 0.16), (-0.78, 0.8, -0.3, 0.55, -0.8, 0.0, 0.13),
    (0.05, 1, -0.3, 1.0, -0.3, 0.0, 0.17), (0.12, 1, -0.3, 0.85, 0.3, 0.1, 0.16), (0, 1, -0.36, 0.7, -0.8, -0.1, 0.13),
    (-0.95, 0.25, -0.3, 0.5, -0.6, -0.1, 0.14), (-0.95, 0.3, -0.22, 0.62, -0.3, 0.1, 0.14),
]


def locks(seed, tone, spots):
    """Clippings in the air, four to a clump: x, y, z, length."""
    rng = random.Random(seed)
    out = []
    for x, y, z, size in spots:
        yaw, roll = rng.uniform(70, 110), rng.uniform(-80, 80)
        tilt = rng.uniform(-60, 60)
        for k in range(4):
            far = size * 0.14
            out.append((x + rng.uniform(-far, far), y + rng.uniform(-far, far), z + 0.05 * k, size * rng.uniform(0.75, 1.1), size * 0.2,
                        tilt + (k - 1.5) * 13, yaw, roll + (k - 1.5) * 8, [v * (0.82 + 0.12 * k) for v in tone]))
    return out


def shot(person, gloves, eye, look, fov, w=1920, **more):
    return dict(size=(w, 1080), room=0, backdrop=1, eye=eye, look=look, fov=fov, customers=[person], gloves=gloves, **more)


BOTCHED = dict(hack=HACK, tufts=TUFTS)
FRAMES = dict(kind="round", color=(30, 110, 235))
OFF = dict(FRAMES, lens=True)
FRIEND = (140, 230, 120)  # the second player's sleeve in v2


def delighted(person):
    """happy_reveal with the eyes properly open."""
    person["face"].update({b: {"rot": [16, 0, 0]} for b in ("LidUpperL", "LidUpperR")}, LidLowerL={"rot": [6, 0, 0]}, LidLowerR={"rot": [6, 0, 0]}, Jaw={"rot": [-19, 0, 0]})
    return person


def noob(person, **more):
    return shot(
        who(person, "curly", "surprised", 0, 3, 7, -17, 10, cape="towel", chair="stool", **BOTCHED, **more.pop("wear", {})),
        [grip("safetyscissors", (1.58, 3.62, -1.6), (0.88, 4.12, -1.05), False, 85, elbow=(3.6, 1.4, -2.4), sleeve=FRIEND)],
        eye=(0, 4.2, -8.4), look=(0.27, 3.2, 0), fov=35.5, w=1100, **more,
    )


def pro(person, **more):
    return shot(
        delighted(who(person, "comb", "happy_reveal", 5, 20, -5, -13, 5, cape="gold", body="idle", strip=0.24, **more)),
        [grip("clippers", (-1.55, 3.0, -1.5), (-0.95, 3.62, -0.8), True, 0, 2, elbow=(-3.2, 1.2, -2.4)),
         free((2.0, 1.75, -1.5), (1.1, 1.95, -1.5), False, sign="thumbsup", elbow=(3, 0.6, -2))],
        eye=(0, 3.7, -8.4), look=(0.0, 3.25, 0), fov=36.5, w=1100,
    )


SCENES = {
    # Clippers from the right, glasses off to the left.
    "granny": shot(
        who(GERT, "curly", "surprised", 0, 6, 8, 20, 8, cape="gold", body="surprised", glasses=OFF, fly=dict(at=(2.0, 3.95, -1.9), rot=(-10, -14, 20)), **BOTCHED),
        [grip("clippers", (-1.62, 3.75, -1.55), (-0.8, 4.1, -0.95), True, -6, 3, elbow=(-4.0, 2.4, -2.2))],
        eye=(0, 4.2, -8.4), look=(0.72, 3.03, 0), fov=31.5,
        locks=locks(3, SILVER, [(-1.75, 4.85, -0.9, 0.6), (0.95, 4.85, -0.7, 0.55), (-1.9, 2.85, -1.1, 0.5), (-2.55, 4.55, -0.9, 0.45)]),
    ),
    "noob": noob(THEO, locks=locks(5, COPPER, [(-1.3, 4.85, -0.8, 0.6), (-1.6, 3.35, -0.9, 0.45)])),
    "pro": pro(THEO),
    "gnoob": noob(GERT, wear=dict(glasses=OFF, fly=dict(at=(-0.74, 4.74, -1.7), rot=(-10, 16, -14))), locks=locks(5, SILVER, [(-1.6, 3.2, -0.9, 0.45)])),
    "gpro": pro(GERT, glasses=FRAMES),
}