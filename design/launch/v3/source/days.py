"""DAY 1 vs DAY 99 thumbnails: the same customer in the starter salon and in the fully decorated top-tier one.

    python design/launch/v3/source/days.py [--draft] [--compose]     (--compose reuses the last renders)
"""

import sys

from PIL import Image

import plates
from plates import v2, r, WORK
from cast import GERT, THEO, delighted
from shots import who
import compose as c

DRAFT = "--draft" in sys.argv
ALL = "plant lavalamp luckycat art neon claw jukebox disco fountain piano statue".split()


def room(tier, person, eye, look, fov, w=1100, h=1080):
    return dict(size=(w, h), room=tier, backdrop=1, eye=eye, look=look, fov=fov, customers=[person], gloves=[])


def poor(p):
    return who(p, "curly", "annoyed", 3, 0, 0, chair="stool", cape="towel")


def rich(p):
    return delighted(who(p, "curly", "happy_reveal", 3, 0, 0, chair="throne", cape="gold", cut="highfade"))


NEAR = dict(eye=(0.1, 3.3, -8.6), look=(0, 2.55, 0), fov=40)
WIDE = dict(eye=(0, 6.2, -13.5), look=(0, 2.6, 1), fov=50)
SCENES = {
    "near1": room(1, poor(GERT), **NEAR),
    "near99": room(4, rich(GERT), **NEAR),
    "theo1": room(1, poor(THEO), **NEAR),
    "theo99": room(4, rich(THEO), **NEAR),
    "wide1": room(1, poor(THEO), **WIDE),
    "wide99": room(4, rich(THEO), **WIDE),
}


def plate(name):
    im = Image.open(WORK / ("draft" if DRAFT else "full") / f"launch_{name}.png").convert("RGBA")
    return im.resize((1100, 1080), Image.LANCZOS)


def split(a, b, words):
    """Two full-bleed rooms on the slanted ivory bar."""
    left, right = Image.new("RGBA", (c.W, c.H)), Image.new("RGBA", (c.W, c.H))
    left.paste(plate(a), (-70, 0))
    right.paste(plate(b), (890, 0))
    yy, xx = c.np.mgrid[0 : c.H, 0 : c.W].astype(float)
    line = xx - (960 + 62 - 124 * yy / c.H)
    right.paste(left, (0, 0), Image.fromarray((c.np.clip(0.5 - line, 0, 1) * 255).astype(c.np.uint8)))
    right.alpha_composite(c.tint(c.np.clip(19.5 - abs(line), 0, 1), c.INK))
    right.alpha_composite(c.tint(c.np.clip(11.5 - abs(line), 0, 1), c.IVORY))
    right.alpha_composite(c.svg(*words))
    return right


SPARKS = [c.spark(1100, 300, 46), c.spark(1180, 420, 28, c.GOLD), c.spark(1820, 330, 40), c.spark(1790, 700, 30, c.GOLD)]


def near(who_="near"):
    return split(who_ + "1", who_ + "99", [c.text(320, 210, "DAY 1", 196, c.CORAL, -6), c.text(1580, 210, "DAY 99", 204, c.GOLD, 5), *SPARKS])


def wide():
    return split("wide1", "wide99", [c.text(470, 1000, "DAY 1", 210, c.CORAL, -4), c.text(1450, 1000, "DAY 99", 220, c.GOLD, 4), c.spark(1850, 420, 44), c.spark(1080, 420, 34, c.GOLD)])


FINALS = {"V04_day1_vs_day99_close": near, "V05_day1_vs_day99_salon": wide, "V06_day1_vs_day99_kid": lambda: near("theo")}

if __name__ == "__main__":
    if "--compose" not in sys.argv:
        plates.SCENES = r.SCENES = SCENES
        r.DECOR = {4: ALL}
        plates.run(list(SCENES), DRAFT)
    for name, make in FINALS.items():
        im = make().convert("RGB")
        im.save((WORK if DRAFT else plates.HERE.parent) / f"{name}.png")
        print("saved", name)
