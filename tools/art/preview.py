"""Looks at the catalogue, its page turn, the supply truck, the House Rules, the first-visit card and the ticket's portraits without Studio: runs the real client code (preview.luau) and draws the GUI.

    python tools/art/preview.py [out folder [shot ...]]         (default tools/art/_out/preview; also checks that every turn ends clean)

Needs tools/analysis/bin/luau.exe, zstd, numpy, pillow, and Roblox's own fonts from an installed Studio (else plain ones are used).
shortcut: a small stand-in for Roblox's GUI renderer, good for layout and motion; exact text widths and blending need Studio.
"""
import base64, glob, json, os, re, subprocess, sys, time
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "tools", "art", "_out", "preview")
read = lambda *p: open(os.path.join(ROOT, *p), encoding="utf-8").read()
SS = 2                                               # drawn bigger, then shrunk: smooth edges
FONTS = sorted(glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Roblox\Versions\*\content\fonts")))
FILES = {"Oswald": "Oswald-Bold.ttf", "BuilderSansExtraBold": "BuilderSans-ExtraBold.otf", "BuilderSans": "BuilderSans-Medium.otf", "PatrickHand": "PatrickHand-Regular.ttf",
         "PermanentMarker": "PermanentMarker-Regular.ttf", "SpecialElite": "SpecialElite-Regular.ttf", "BuilderExtended": "BuilderExtended-Bold.otf", "LuckiestGuy": "LuckiestGuy-Regular.ttf",
         "AccanthisADFStd": "AccanthisADFStd-Regular.otf", "Merriweather": "Merriweather-Italic.ttf"}

START = dict(closingSeen=True, cash=35, day=2, unlocked=dict(starter=True), decor={}, chair="stool", cape="towel")
WEEK = dict(closingSeen=True, cash=95, day=6, unlocked={k: True for k in "starter pimples mohawk brush pores".split()}, fresh=["pores"], decor={}, chair="stool", cape="towel",
            meta=dict(regs=dict(gertrude=dict(appt=int(time.time()) // 86400 + 1)), daily=dict(goals=[dict(done=True), dict(done=False), dict(done=True)]), streak=dict(n=2, last=int(time.time()) // 86400 - 1)))
DAY = dict(n=5, cash=71, bonus=0, target=60, hit=True, visits=[5, 4, 2, 5], best=dict(name="Backflip Barry", total=93.4, stars=5))
RICH = dict(cash=2400, day=9, unlocked={k: True for k in "starter brush kitchen spray hottowel wash fan pores taper handtrim cooler clay highfade pimples".split()}, decor=dict(plant=True), chair="salon", cape="cotton")
SERVICES = {k: True for k in "starter brush kitchen spray hottowel wash fan pores taper handtrim cooler clay highfade pimples clippers leafblower mohawk tweezers brows mask teeth airblower burstfade skinvac massage makeup curtains strips".split()}
DECOR = {k: True for k in "plant lavalamp luckycat art neon claw jukebox disco fountain piano statue".split()}
ALL = dict(cash=9000, day=30, unlocked=SERVICES, decor=DECOR, chair="throne", cape="gold")
STEPS = [x for _ in range(8) for x in (1 / 24, "frame")]                       # 8 frames, 42 ms apart
PEOPLE = [dict(zip(("name", "skin", "hair", "eyes"), p[:4]), **p[4]) for p in [
    ("Granny G.", (240, 195, 150), (150, 150, 155), (60, 120, 200), dict(own="classic", glasses="round", frame=(60, 120, 220))),
    ("Boris", (120, 80, 50), (90, 55, 30), (60, 120, 200), dict(own="long", glasses="square", frame=(230, 180, 40), beard="full")),
    ("Yuki", (170, 115, 75), (35, 25, 20), (60, 150, 80), dict(own="curly")),
    ("Penelope", (250, 228, 212), (180, 60, 30), (60, 150, 80), dict(own="spiky")),
    ("Rufus", (255, 220, 185), (35, 25, 20), (40, 40, 40), dict(own="horseshoe", beard="handlebar")),
    ("Wanda", (66, 42, 28), (200, 150, 70), (70, 45, 25), dict(own="mullet", glasses="shades", frame=(226, 70, 60))),
    ("Marisol", (232, 178, 138), (180, 60, 30), (70, 45, 25), dict(own="quiff", paint=dict(lips=(194, 40, 70), blush=(242, 121, 123), shadow=(90, 140, 255)))),
    ("Lulu", (224, 170, 150), (240, 220, 150), (60, 150, 80), dict(own="bowl", paint=dict(blush=(242, 121, 123)))),
    ("Clyde", (250, 228, 212), (35, 25, 20), (60, 120, 200), dict(own="crown", beard="stubble")),
    ("Kwame", (85, 55, 35), (35, 25, 20), (40, 40, 40), dict(own="rattail", beard="goatee")),
    ("Priya", (255, 220, 185), (90, 55, 30), (60, 120, 200), dict(cut="trim")),
    ("Agnes", (120, 80, 50), (150, 150, 155), (70, 45, 25), dict(cut="buzz", glasses="round", frame=(60, 120, 220))),
    ("Hector", (240, 195, 150), (90, 55, 30), (60, 120, 200), dict(cut="lowfade", beard="moustache")),
    ("Ignatius", (66, 42, 28), (35, 25, 20), (40, 40, 40), dict(cut="taper", beard="full")),
    ("Lorenzo", (210, 160, 115), (240, 220, 150), (40, 40, 40), dict(cut="highfade", beard="chinstrap")),
    ("Penny", (250, 228, 212), (35, 25, 20), (60, 150, 80), dict(cut="mohawk")),
    ("Desmond", (170, 115, 75), (180, 60, 30), (60, 120, 200), dict(cut="burstfade", beard="stubble")),
    ("Mortimer", (198, 134, 88), (150, 150, 155), (40, 40, 40), dict(cut="curtains", glasses="square", frame=(31, 26, 51), beard="goatee")),
]]
SHOTS = [
    *[dict(name=menu + suffix, menu=menu, phone=phone, safe=phone, scale=False if phone else 0.75, w=w, h=h, profile=START,
           card={"music": "rules", "skin": "ask"}.get(menu, False), scroll=(506 if phone else 747) if menu == "music" else 0)
      for menu in ("slots", "invite", "cash", "catalogue", "music", "skin")
      for suffix, phone, w, h in (("_laptop", False, 1366, 768), ("_pocket", True, 685, 280))],
    dict(name="hq", w=1740, h=1000, profile=RICH, acts=["PageDown", 1] * 9 + ["frame"]),
    dict(name="hq_phone", phone=True, w=812, h=440, profile=RICH, acts=["PageDown", 1] * 60 + ["frame"]),
    *[dict(name=f"after_{game}{n}", after=game, w=w, h=h, phone=bool(n), result=r) for game, r in (("fly", dict(score=28, best=28, was=9)), ("wig", dict(score=11, best=15, was=15)))
      for n, w, h in (("", 1100, 750), ("_phone", 568, 262))],
    *[dict(name=f"after_intro_{game}{n}", after=game, intro=how, w=w, h=h, phone=bool(n), result=dict(score=0, best=9, was=9)) for game, how in (("fly", "play"), ("wig", "buy"))
      for n, w, h in (("", 1100, 750), ("_phone", 568, 262))],
    *[dict(name=f"after_{what}nap{n}", after="nap", w=w, h=h, phone=bool(n), result=dict(score=8, best=12, was=5, ended="They woke up, and half of it fell. Tiptoe out in time!"), **more)
      for what, more in (("", {}), ("intro_", dict(intro="again"))) for n, w, h in (("", 1100, 750), ("_phone", 568, 262))],
    # the round itself, over tools/blender/render_nap_raid.py's picture of it when that is there
    *[dict(name=f"nap_{state}{n}", after="nap", w=w, h=h, phone=phone, behind=f"launch_{behind}.png", result=dict(score=8, best=12, was=5), say=say,
           raid=dict(on=True, state=state, u=.4, breath=.6, stirs=stirs, score=8, side=side, pick=pick, tight=tight))
      for state, say, stirs, tight, n, w, h, phone, behind, side, pick in (("sleep", "", 0, .5, "", 1280, 720, False, "n_pull", 1, 1), ("tell", "STOP!", 1, 1, "", 1280, 720, False, "n_deep", 1, 3),
        ("look", "CAUGHT!", 2, .8, "", 1280, 720, False, "n_peek", 1, 2), ("tell", "STOP!", 1, .9, "_phone", 667, 375, True, "n_phone", 1, 2), ("sleep", "", 1, .3, "_left", 667, 375, True, "n_left", -1, 1))],
    dict(name="after_flight", after="fly", at=2.95, w=1100, h=750, result=dict(score=28, best=28, was=0)),
    dict(name="after_ring_phone", after="fly", at=3.65, w=568, h=262, phone=True, result=dict(score=28, best=28, was=0)),
    dict(name="portraits", portraits=PEOPLE, cols=4, w=1820, h=1716, face=(9, 6, 246)),       # face = HudSlip's box
    dict(name="portraits_phone", portraits=PEOPLE, cols=4, w=1820, h=1716, face=(60, 60, 74)),
    dict(name="truck", truck=True, w=1360, h=800, profile=START),
    dict(name="truck_phone", truck=True, phone=True, w=812, h=375, profile=START),
    dict(name="truck_small", truck=True, phone=True, safe=True, w=568, h=262, profile=START),
    dict(name="catalogue_small", phone=True, safe=True, w=568, h=262, profile=RICH),
    dict(name="ask_small", card="ask", phone=True, safe=True, scroll=0, w=568, h=262),
    dict(name="rules_small", card="rules", phone=True, safe=True, scroll=0, w=568, h=262),
    dict(name="closing", closing=True, truck=True, w=1360, h=800, profile=WEEK, data={**DAY, "bonus": 18}),
    dict(name="closing_phone", closing=True, truck=True, phone=True, w=812, h=375, profile=WEEK, data={**DAY, "cash": 41, "hit": False}, says="$19 short of the goal"),
    *[dict(name=f"tour{n}{step}", closing=True, truck=True, w=w, h=h, phone=bool(n), safe=bool(n), profile={**WEEK, "closingSeen": False}, data={**DAY, "bonus": 18}, tour=step)
      for n, w, h in (("", 1360, 800), ("_phone", 568, 262)) for step in (0, 4, 8, 9)],
    dict(name="closing_free", closing=True, truck=True, w=1360, h=800, profile={**WEEK, "meta": {**WEEK["meta"], "regs": {}}}, data=DAY),
    *[dict(name="duel" + n, duel=True, acts=acts, w=812 if n else 1360, h=375 if n else 800, phone=bool(n), says="CASEY WINS!") for n, acts in (("", [1, "frame", 2, "frame"]), ("_phone", [3, "frame"]))],
    dict(name="truck_fresh", truck=True, w=1360, h=800, profile=WEEK, says="First up next salon day: Pore Care!"),
    dict(name="spread", w=1740, h=1000, profile=RICH),
    dict(name="repairs", w=1740, h=1000, profile={**START, "repairs": dict(sweep=True)}, acts=["PageDown", 1, "PageDown", 1, "PageDown", 1.5, "frame"]),
    dict(name="turn", w=1740, h=1000, profile=RICH, acts=["frame", "PageDown", *STEPS, "settled", "PageUp", 1, "settled", "home"]),
    dict(name="back", w=1740, h=1000, profile=RICH, acts=["PageDown", 1, "PageUp", 0.15, "frame", 1, "settled"]),
    dict(name="fast", w=1740, h=1000, profile=RICH, acts=["PageUp", 1, "PageDown", 0.1, "PageDown", 0.1, "PageDown", 0.05, "frame", 0.05, "PageDown", 0.05, "PageDown", "refresh", 1, "settled"]),
    dict(name="mind", w=1740, h=1000, profile=RICH, acts=["PageDown", 0.15, "PageUp", 0.05, "PageDown", 0.05, "PageUp", 1, "settled", "home", "PageDown", 0.1, "PageDown", 0.1, "PageUp", 0.05, "PageUp", 0.05, "PageUp", 1, "settled"]),
    dict(name="fade", w=1740, h=1000, profile=RICH, reduced=True, acts=["PageDown", 0.07, "frame", "PageDown", 1, "settled"]),
    dict(name="gear_left", w=1740, h=1000, profile={**ALL, "chair": "salon", "cape": "silk"}, says="next up: Barber Chair, $950"),
    dict(name="all_owned", w=1740, h=1000, profile=ALL, says="every page is in your salon!"),
    dict(name="switched_off", w=1740, h=1000, profile={**RICH, "off": dict(pores=True, pimples=True)}, acts=["PageDown", 1, "PageDown", 1, "frame"]),
    dict(name="switched_off_phone", phone=True, w=812, h=440, profile={**START, "unlocked": dict(starter=True, mohawk=True, brush=True), "off": dict(pores=True)}, acts=["PageDown", 1, "frame"]),
    *[dict(name=n + ("_phone" if p else ""), card=n, phone=p, scroll=s, w=844 if p else 1000, h=390 if p else 1080) for n, p, s in
      (("ask", False, 0), ("ask", True, 0), ("rules", False, 0), ("rules", True, 0))],
    dict(name="rules_end", card="rules", scroll=560, w=1000, h=1080),
    dict(name="rules_end_phone", card="rules", phone=True, scroll=460, w=844, h=390),
    dict(name="phone", phone=True, w=812, h=440, profile=RICH, acts=["frame", "PageDown", *STEPS, "settled", "PageUp", 0.12, "frame", 1, "settled", "home"]),
]
SHOTS = [s for s in SHOTS if len(sys.argv) < 3 or s["name"] in sys.argv[2:]]


def lua(v):
    if isinstance(v, dict):
        return "{" + ", ".join('["%s"] = %s' % (k, lua(x)) for k, x in v.items()) + "}"
    if isinstance(v, (list, tuple)):
        return "{" + ", ".join(lua(x) for x in v) + "}"
    return json.dumps(v)


def run():
    src = {n: read("src", "client", n + ".luau") for n in ("Ui", "HudShop", "HudTour", "HudDay", "HudAfter", "HudNap", "Reward", "HudTitle", "PageTurn", "CatalogueArt", "CatalogueData1", "CatalogueData2", "CatalogueData3", "CatalogueDataRepairs", "HudArt", "HudData1", "HudData2", "HudData3", "PlugsData")}
    src["Phone"] = read("src", "client", "Phone.luau")
    src["HudCash"] = read("src", "client", "HudCash.luau")
    for n in ("Config", "Repairs", "MetaConfig", "JewelryList", "Faces", "Vip", "Looks", "Patience", "Reading", "Codes", "Modes", "AfterHours", "NapRaid", "Stylist", "SalonEvents"):
        src[n] = read("src", "shared", n + ".luau")
    src["Orders"] = "return { STYLES = {}, KIND_LABEL = {}, KINDS = {}, nextFresh = function(list) return (list or {})[1] end }"                      # MetaConfig loads it, the day card uses nothing of it
    src["Furnishings"] = "return { free = function() return 0 end }"
    src["ToolIcon"] = "return { photo = function() end }"
    src["Logo"] = "return {}"
    src["Lobby"] = "return { hint = function() end, slot = 1, guests = {}, atDoor = function() end, many = function() return false end, mode = function() return 'compete' end, hosting = function() return true end, crew = function() return {} end }"
    src["HudLobby"] = "return { names = function() return '' end, up = function() return false end }"
    src["HudBoombox"] = "return {}"
    src["HudStarter"] = "return { offered = function() return false end }"
    src["Music"] = "return { pick = function() end }"
    src["PassKeys"] = "return { has = function() return false end, price = function() return 'R$ 99' end, changed = function() return { Disconnect = function() end } end }"
    src["HudLobbyReal"], src["HudCover"] = read("src", "client", "HudLobby.luau"), read("src", "client", "HudCover.luau")
    src["PadFocus"] = "return { menu = function() end, shortcut = function() end }"
    src["PadLayout"] = "return { margin = function() return 0 end }"
    pics = {}
    for text in re.findall(r'\w+ = "([^"]{200,})"', "".join(src[n] for n in src if "Data" in n)):
        pics[text[:200]] = subprocess.run(["zstd", "-dcq"], input=base64.b64decode(text), check=True, capture_output=True).stdout.hex()
    path = os.path.join(OUT, "preview.gen.luau")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("local SOURCES = {\n" + "".join('["%s"] = [====[\n%s]====],\n' % kv for kv in src.items()) + "}\nlocal PICTURES = " + lua(pics) + "\nlocal SHOTS = " + lua(SHOTS) + "\n" + read("tools", "art", "preview.luau"))
    r = subprocess.run([os.path.join(ROOT, "tools", "analysis", "bin", "luau.exe"), path], capture_output=True, text=True, encoding="utf-8")
    if r.returncode or r.stderr:
        raise SystemExit(r.stderr[-3000:] + "\n" + "\n".join(x[:300] for x in r.stdout.split("\n")[-6:]))
    return r.stdout


def font(face, px, memo={}):
    key = (tuple(face or ()), px)
    if key not in memo:
        name = next((f for k, f in FILES.items() if face and k in face[0]), "BuilderSans-Medium.otf")
        if FONTS:
            memo[key] = ImageFont.truetype(os.path.join(FONTS[-1], name), px)
        else:
            memo[key] = ImageFont.truetype("arialbd.ttf", px)
    return memo[key]


rgb = lambda c, a=1.0: (*(int(round(x)) for x in c), int(round(255 * max(0, min(1, a)))))


class Screen:
    """Draws one dumped tree. Rectangles are (x, y, w, h) in real pixels, s = the scale of offsets there."""
    def __init__(self, images):
        self.images = images

    def kids(self, o, name):
        return [k for k in o["kids"] if k["ClassName"] == name]

    def text_width(self, o, s):
        return font(o.get("FontFace"), max(1, int(o["TextSize"] * s))).getlength(o.get("Text", ""))

    def rect(self, o, box, s):
        px, py, pw, ph = box
        k = 1.0
        for c in self.kids(o, "UIScale"):
            k *= c.get("Scale", 1)
        a, b, c, d = o.get("Size", [0] * 4)
        w, h = (a * pw + b * s) * k, (c * ph + d * s) * k
        if "X" in str(o.get("AutomaticSize", "")).split(".")[-1]:
            pad = sum(p.get(q, [0, 0])[1] for p in self.kids(o, "UIPadding") for q in ("PaddingLeft", "PaddingRight")) * s * k
            inner = self.text_width(o, s * k) if o.get("Text") else max([0] + [self.rect(q, (0, 0, 0, 0), s * k)[0][2] for q in o["kids"] if "Size" in q])
            w = max(w, inner + pad)
        a, b, c, d = o.get("Position", [0] * 4)
        ax, ay = o.get("AnchorPoint", [0, 0])
        return (px + a * pw + b * s - ax * w, py + c * ph + d * s - ay * h, w, h), s * k

    def draw(self, im, o, box, s, at=None):
        """Paints o and what is in it on im."""
        if o.get("Visible") is False or o["ClassName"].startswith("UI"):
            return im
        if at is None:
            (x, y, w, h), s = self.rect(o, box, s)
        else:
            x, y, w, h = at
        if o.get("Rotation"):                        # its own sheet, turned round the middle
            layer = Image.new("RGBA", im.size)
            layer = self.body(layer, o, x, y, w, h, s)
            layer = layer.rotate(-o["Rotation"], Image.BICUBIC, center=(x + w / 2, y + h / 2))
            return Image.alpha_composite(im, layer)
        if o["ClassName"] == "CanvasGroup" or o["ClassName"] == "ScrollingFrame" or o.get("ClipsDescendants"):
            if w < 1 or h < 1:
                return im
            layer = self.body(Image.new("RGBA", im.size), o, x, y, w, h, s)
            mask = Image.new("L", im.size)
            ImageDraw.Draw(mask).rectangle((round(x), round(y), round(x + w) - 1, round(y + h) - 1), fill=int(255 * (1 - o.get("GroupTransparency", 0))))
            layer.putalpha(ImageChops.multiply(layer.getchannel("A"), mask))
            return Image.alpha_composite(im, layer)
        return self.body(im, o, x, y, w, h, s)

    def body(self, im, o, x, y, w, h, s):
        corner = self.kids(o, "UICorner")
        r = 0
        if corner:
            a, b = corner[0].get("CornerRadius", [0, 8])
            r = min(a * min(w, h) + b * s, min(w, h) / 2)
        shape = (x, y, x + w - 1, y + h - 1)
        if w >= 1 and h >= 1:
            alpha = 1 - o.get("BackgroundTransparency", 0)
            grad = self.kids(o, "UIGradient")
            fill = o.get("BackgroundColor3", [255] * 3)
            if alpha > 0.004 and grad and "Transparency" in grad[0]:
                keys = np.array(grad[0]["Transparency"])
                size = max(1, round(w)), max(1, round(h))
                down = grad[0].get("Rotation") == 90
                t = (np.arange(size[down]) + 0.5) / size[down]
                band = np.tile(255 * alpha * (1 - np.interp(t, keys[:, 0], keys[:, 1])), (size[not down], 1)).astype(np.uint8)
                band = np.ascontiguousarray(band.T) if down else band
                a = Image.new("L", im.size)
                a.paste(Image.fromarray(band), (round(x), round(y)))
                layer = Image.new("RGBA", im.size, rgb(fill))
                layer.putalpha(a)
                im = Image.alpha_composite(im, layer)
            elif alpha > 0.004 and grad and "Color" in grad[0]:                      # across only
                im = im.copy()
                d = ImageDraw.Draw(im)
                for (t0, c0), (t1, _) in zip(grad[0]["Color"], grad[0]["Color"][1:]):
                    if t1 - t0 > 0.002:
                        d.rectangle((round(x + t0 * w), round(y), round(x + t1 * w) - 1, round(y + h) - 1), fill=rgb(c0))
            elif alpha > 0.004:
                im = self.solid(im, lambda d: d.rounded_rectangle(shape, r, fill=rgb(fill, alpha)), alpha)
            if o.get("ImageContent"):
                pic = self.images[o["ImageContent"]]
                bx, by, bw, bh = x, y, w, h
                if "Fit" in str(o.get("ScaleType", "")):
                    k = min(w / pic.width, h / pic.height)
                    bx, by, bw, bh = x + (w - pic.width * k) / 2, y + (h - pic.height * k) / 2, pic.width * k, pic.height * k
                pic = pic.resize((max(1, round(bw)), max(1, round(bh))), Image.BILINEAR if bw >= pic.width / 2 else Image.NEAREST)
                mask = Image.new("L", pic.size)
                ImageDraw.Draw(mask).rounded_rectangle((0, 0, pic.width - 1, pic.height - 1), r, fill=int(255 * (1 - o.get("ImageTransparency", 0))))
                if o.get("ImageColor3"):
                    pic = ImageChops.multiply(pic, Image.new("RGBA", pic.size, rgb(o["ImageColor3"])))
                im = im.copy()
                layer = Image.new("RGBA", im.size)
                layer.paste(pic, (round(bx), round(by)), mask if "ImageTransparency" in o or r else None)
                im = Image.alpha_composite(im, layer)
            for st in self.kids(o, "UIStroke"):
                if "Border" in str(st.get("ApplyStrokeMode", "")):
                    t = st.get("Thickness", 1) * s
                    im = self.solid(im, lambda d: d.rounded_rectangle((x - t, y - t, x + w - 1 + t, y + h - 1 + t), r + t if r else 0, outline=rgb(st["Color"]), width=max(1, round(t))), 1)
        if o.get("Text"):
            im = self.words(im, o, x, y, w, h, s)
        for p in self.kids(o, "UIPadding"):
            l, t, rr, b = (p.get("Padding" + q, [0, 0])[1] * s for q in ("Left", "Top", "Right", "Bottom"))
            x, y, w, h = x + l, y + t, w - l - rr, h - t - b
        kids = [k for k in o["kids"] if not k["ClassName"].startswith("UI")]
        spots = {}
        for ls in self.kids(o, "UIListLayout"):
            across = "Horizontal" in ls.get("FillDirection", "Vertical").split(".")[-1]
            gap = ls.get("Padding", [0, 0])[1] * s
            rects = [(k, *self.rect(k, (x, y, w, h), s)) for k in sorted(kids, key=lambda k: k.get("LayoutOrder", 0))]
            total = sum(q[1][2 if across else 3] for q in rects) + gap * (len(rects) - 1)
            side = ls.get("HorizontalAlignment", "").split(".")[-1]
            pen = (x + (w - total) * {"Center": 0.5, "Right": 1}.get(side, 0)) if across else y
            for k, (_, _, kw, kh), ks in rects:
                if across:
                    spots[id(k)] = ((pen, y + (h - kh) / 2 if "Center" in ls.get("VerticalAlignment", "") else y, kw, kh), ks)
                    pen += kw + gap
                else:
                    spots[id(k)] = ((x, pen, kw, kh), ks)
                    pen += kh + gap
        for k in sorted(kids, key=lambda k: k.get("ZIndex", 1)):
            if id(k) in spots:
                im = self.draw(im, k, None, spots[id(k)][1], spots[id(k)][0])
            else:
                im = self.draw(im, k, (x, y, w, h), s)
        return im

    @staticmethod
    def solid(im, paint, alpha):
        if alpha >= 0.996:
            im = im.copy() if im.readonly else im
            paint(ImageDraw.Draw(im))
            return im
        layer = Image.new("RGBA", im.size)
        paint(ImageDraw.Draw(layer))
        return Image.alpha_composite(im, layer)

    def words(self, im, o, x, y, w, h, s):
        f = font(o.get("FontFace"), max(1, int(o["TextSize"] * s)))
        lines = o["Text"].split("\n")
        if o.get("TextWrapped"):
            lines = []
            for paragraph in o["Text"].split("\n"):
                lines.append("")
                for word in paragraph.split(" "):
                    if lines[-1] and f.getlength(lines[-1] + " " + word) > w:
                        lines.append(word)
                    else:
                        lines[-1] = (lines[-1] + " " + word).strip()
        elif "AtEnd" in o.get("TextTruncate", "") and f.getlength(lines[0]) > w:
            while lines[0] and f.getlength(lines[0] + "...") > w:
                lines[0] = lines[0][:-1]
            lines[0] += "..."
        up, down = f.getmetrics()
        if o.get("TextScaled") and f.size > 1 and ((up + down) * len(lines) > h or max(map(f.getlength, lines)) > w):
            return self.words(im, {**o, "TextSize": (f.size - 1) / s}, x, y, w, h, s)
        top = y if "Top" in o.get("TextYAlignment", "") else y + (h - (up + down) * len(lines)) / 2
        side = o.get("TextXAlignment", "").split(".")[-1]
        edge = [st for st in self.kids(o, "UIStroke") if "Border" not in str(st.get("ApplyStrokeMode", ""))]
        d = ImageDraw.Draw(im)
        for n, line in enumerate(lines):
            lx = x + (w - f.getlength(line)) * {"Left": 0, "Right": 1}.get(side, 0.5)
            d.text((lx, top + n * (up + down)), line, font=f, fill=rgb(o.get("TextColor3", [0] * 3)), stroke_width=round(edge[0]["Thickness"] * s) if edge else 0, stroke_fill=rgb(edge[0]["Color"]) if edge else None)
        return im


def main():
    os.makedirs(OUT, exist_ok=True)
    frames, images, stack = [], {}, []
    for line in run().split("\n"):
        what, _, rest = line.partition("\t")
        if what == "image":
            n, w, h, hexa = rest.split("\t")
            images[int(n)] = Image.frombytes("RGBA", (int(float(w)), int(float(h))), bytes.fromhex(hexa.strip()))
        elif what == "frame":
            stack = []
            frames.append([rest, None])
        elif what == "obj":
            depth, _, body = rest.partition("\t")
            o = json.loads(body)
            o["kids"] = []
            del stack[int(depth):]
            if stack:
                stack[-1]["kids"].append(o)
            else:
                frames[-1][1] = o
            stack.append(o)
        elif what in ("ok", "warn"):
            print(line)
    seen = {}
    for name, tree in frames:
        seen[name] = seen.get(name, -1) + 1
        w, h = (int(tree["Size"][k]) for k in (1, 3))
        im = Image.new("RGBA", (w * SS, h * SS), (112, 104, 118, 255))
        behind = os.path.join(ROOT, "tools", "blender", "_out", next((s["behind"] for s in SHOTS if s["name"] == name and "behind" in s), "-"))
        if os.path.exists(behind):
            im = Image.open(behind).convert("RGBA").resize(im.size)
        im = Screen(images).draw(im, tree, (0, 0, w * SS, h * SS), SS)
        many = sum(1 for n, _ in frames if n == name) > 1
        im.convert("RGB").resize((w, h), Image.LANCZOS).save(os.path.join(OUT, name + ("_%d" % seen[name] if many else "") + ".png"))
    print(len(frames), "frames in", OUT)


if __name__ == "__main__":
    main()
