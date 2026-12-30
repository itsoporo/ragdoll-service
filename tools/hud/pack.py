"""The drawn HUD as Luau data (src/client/HudData*.luau, read by HudArt.luau).

    python tools/hud/pack.py <props dir | -> <heads dir>       (what props.py and heads.py wrote; - keeps the props already packed)
    python tools/hud/pack.py + <props dir>                     (only the props of SIZES found there: new ones go into the last module)

Per sprite, zstd and base64: a palette of COLOURS RGBA colours, then w*h palette indices."""
import base64, importlib.util, io, json, os, re, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy.cluster.vq import kmeans2, vq
from scipy.ndimage import label

HERE = os.path.dirname(os.path.abspath(__file__))
from heads import BEARDS, GLASSES, OWN, STYLES  # noqa: E402
from lines import INK, crop, image, inked, outlined, over  # noqa: E402
spec = importlib.util.spec_from_file_location("art_pack", os.path.join(HERE, "..", "art", "pack.py"))      # by path: three folders have a pack.py
art = importlib.util.module_from_spec(spec)
spec.loader.exec_module(art)
LIMIT, ROOT, zstd = art.LIMIT, art.ROOT, art.zstd

COLOURS = 64
TOOLS = {"hand": "hands"}
TOOLS.update((n, n) for n in "safetyscissors scissors handtrimmer clippers hairbrush fan leafblower airblower spray trimmer browpencil foam rinse towel suction extractor toothbrush maskbrush cream cup lipstick blush shadow".split())
SIZES = dict(clock=440, bell=200, pointer=230, friends=120, shop=112, book=112, gear=112, coin=80, tick=56, thumb=128, clapper=160)      # the longest side
SIZES.update((n, 96) for n in "play skip stamp lamp eye info turnleft turnright store gridfine gridwide everything candle deskfan plant picture purifier screen fishtank trophy couch table bookshelf gamepad palm".split())
SIZES.update((n, 168) for n in "gift_little gift_little_lid gift_ribbon gift_ribbon_lid gift_grand gift_grand_lid".split())
FACE = 224                  # a whole portrait; its layers are cut to what they cover
NECK_SHADE = 0.72           # the neck lies in the shadow of the chin
PIN_CELLS = 44              # a guard with fewer hairs than this is only the blend between two others


def small(im, k):
    """Shrunk by k with the colours weighted by alpha, so no dark or light fringe."""
    a = np.asarray(im, float)
    a[..., :3] *= a[..., 3:] / 255
    size = max(1, round(im.width * k)), max(1, round(im.height * k))
    chans = [np.asarray(Image.fromarray(a[..., c].astype("float32"), "F").resize(size, Image.LANCZOS)) for c in range(4)]
    out = np.clip(np.stack(chans, -1), 0, 255)
    out[..., :3] = np.clip(out[..., :3] * 255 / np.maximum(out[..., 3:], 1), 0, 255)
    return out


def prop(props, name):
    im = inked(os.path.join(props, name + ".png"), 13, 6)
    im = image(im[50:650, 50:650] if name.startswith("gift_") else crop(im))          # a box and its lid keep their places
    return small(im, SIZES[name] / max(im.size))


def cloud():
    """The thought bubble, 500x400 units: a puffy white cloud and the two little ones that lead to the customer."""
    k, over = 0.92, 4
    s = k * over
    lobes = [(150, 88, 82), (262, 78, 80), (352, 112, 66), (372, 196, 62), (290, 232, 78), (176, 238, 84), (88, 200, 78), (80, 130, 66), (220, 160, 120)]
    im = Image.new("RGBA", (round(500 * s), round(400 * s)), tuple(int(c) for c in INK) + (0,))
    d = ImageDraw.Draw(im)
    for grow, col in ((8, tuple(int(c) for c in INK) + (255,)), (0, (255, 255, 255, 255))):
        for x, y, r in lobes + [(424, 296, 27), (466, 334, 17)]:
            r += grow
            d.ellipse([(x - r + 6) * s, (y - r + 6) * s, (x + r + 6) * s, (y + r + 6) * s], fill=col)
    return small(im, 1 / over)


def sprites(props, heads):
    out = {}
    for src, name in TOOLS.items() if props != "-" else ():
        im = image(crop(inked(os.path.join(props, src + ".png"), 16, 7)))
        out[name] = small(im, 128 / max(im.size)), None
    for name in SIZES if props != "-" else ():
        out[name] = prop(props, name), None
    out["cloud"] = cloud(), None

    def layer(name, rim, gain=1.0):
        path = os.path.join(heads, name + ".png")
        if name.startswith(("hair", "own", "beard")):        # loose specks go before they get a rim of their own
            a = np.array(Image.open(path).convert("RGBA"))
            parts, n = label(a[..., 3] > 8)
            for i in range(1, n + 1):
                if (parts == i).sum() < 1000:
                    a[parts == i] = 0
            path = io.BytesIO()
            Image.fromarray(a).save(path, "PNG")
        a = outlined(path, rim)
        if name == "skin_front":                             # the head over its neck, so the jaw gets a line of its own
            a[..., :3] = INK + (a[..., :3] - INK) * NECK_SHADE
            a = over(a, outlined(os.path.join(heads, "chin_front.png"), 9))
        a[..., :3] = np.clip(a[..., :3] * gain, 0, 255)      # these are white in the render and get the customer's colour in the game
        a = small(image(a), FACE / a.shape[0])
        assert max(e.max() for e in (a[0, :, 3], a[-1, :, 3], a[:, 0, 3], a[:, -1, 3])) < 8, name + " is cut off by its picture: see VIEWS in heads.py"
        ys, xs = np.where(a[..., 3] > 2)
        box = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
        out[name] = a[box[1]:box[3], box[0]:box[2]], box[:2]

    for view in ("front", "side"):
        layer("skin_" + view, 14, 1.18)
        layer("eyes_" + view, 5)
    layer("iris_front", 0, 1.3)
    for b in BEARDS:
        layer("beard_%s_front" % b, 0 if b == "stubble" else 7, 1.18)
    layer("lips_front", 0, 1.18)
    layer("lids_front", 0, 1.18)
    layer("brow_front", 5, 1.18)
    for g in GLASSES:
        layer("glasses_%s_front" % g, 5, 1.18)
    for h in ["hair_" + s for s in STYLES] + ["own_" + s for s in OWN]:
        layer(h + "_front", 9, 1.18)
    for h in STYLES:
        layer("map_%s_side" % h, 9)
    return out


def pack(a):
    h, w = a.shape[:2]
    px = a.reshape(-1, 4).copy()
    solid = px[:, 3] > 3
    # weighted by alpha: the see-through edge needs few colours, and they are all ink
    w4 = px[solid] * np.array([1, 1, 1, 1.0])
    w4[:, :3] = INK + (w4[:, :3] - INK) * (w4[:, 3:] / 255)
    pal, _ = kmeans2(w4, COLOURS - 1, 25, minit="++", seed=1)
    pal = np.nan_to_num(pal)[np.lexsort((np.nan_to_num(pal).sum(1),))]
    idx = np.zeros(len(px), np.uint8)
    idx[solid] = vq(w4, pal)[0] + 1
    pal[:, :3] = INK + (pal[:, :3] - INK) * 255 / np.maximum(pal[:, 3:], 1)
    pal[pal[:, 3] > 250, 3] = 255
    table = np.r_[[[*INK, 0]], np.clip(pal, 0, 255)]         # nothing = clear ink, so scaling never mixes in white
    return w, h, np.round(table).astype(np.uint8), idx


def written(name, w, h, spot, table, idx):
    return '\t%s = { w = %d, h = %d%s, data = "%s" },\n' % (name, w, h, spot, base64.b64encode(zstd(table.tobytes() + idx.tobytes())).decode())


def add(props):
    folder = os.path.join(ROOT, "src", "client")
    files = [os.path.join(folder, f) for f in sorted(os.listdir(folder)) if re.fullmatch(r"HudData\d+\.luau", f)]
    text = {f: open(f, encoding="utf-8").read() for f in files}
    for name in SIZES:
        if os.path.exists(os.path.join(props, name + ".png")):
            w, h, table, idx = pack(prop(props, name))
            line = written(name, w, h, "", table, idx)
            had = next((f for f in files if "\n\t%s = {" % name in text[f]), None)
            if had:
                text[had] = re.sub(r"\n\t%s = \{.*\n" % name, lambda _: "\n" + line, text[had])
            else:
                text[files[-1]] = text[files[-1]][:text[files[-1]].rindex("}")] + line + "}\n"
    for f in files:
        assert len(text[f]) < LIMIT + 3000, f + " is full"
        with open(f, "w", encoding="utf-8", newline="\n") as out:
            out.write(text[f])
        print(os.path.basename(f), len(text[f]))


if __name__ == "__main__" and sys.argv[1] == "+":
    add(sys.argv[2])
elif __name__ == "__main__":
    props, heads = sys.argv[1:3]
    modules = [[]]
    total = memory = 0
    shown = {}
    folder = os.path.join(ROOT, "src", "client")
    old = [f for f in sorted(os.listdir(folder)) if re.fullmatch(r"HudData\d+\.luau", f)]
    if props == "-":
        for f in old:
            for line in open(os.path.join(folder, f), encoding="utf-8"):
                name = re.match(r"\t(\w+) = \{ w", line)
                if name and name[1] in (*TOOLS.values(), *SIZES):
                    if sum(map(len, modules[-1])) + len(line) > LIMIT:
                        modules.append([])
                    modules[-1].append(line)
    for name, (a, at) in sprites(props, heads).items():
        w, h, table, idx = pack(a)
        shown[name] = Image.fromarray(table[idx].reshape(h, w, 4), "RGBA")
        spot = ", x = %d, y = %d" % at if at else ""
        line = written(name, w, h, spot, table, idx)
        if sum(map(len, modules[-1])) + len(line) > LIMIT:
            modules.append([])
        modules[-1].append(line)
        total += len(line)
        memory += w * h * 4
    zones = json.load(open(os.path.join(heads, "zones.json")))
    for f in old:
        os.remove(os.path.join(folder, f))
    for n, lines in enumerate(modules, 1):
        with open(os.path.join(folder, "HudData%d.luau" % n), "w", encoding="utf-8", newline="\n") as f:
            f.write("-- GENERATED by tools/hud/pack.py. Do not edit; drawn by HudArt.luau.\n")
            f.write("-- sprite -> size, place in a %d px portrait, zstd + base64: %d RGBA colours, then w*h indices.\nreturn {\n" % (FACE, COLOURS) + "".join(lines))
            if n == 1:
                f.write("\t-- style -> {guard, x, y, thin}: where its number sits on the map, 0-1 of the portrait; thin = a band too narrow to wear it all the time\n\tpins = {\n")
                for h in STYLES:
                    f.write("\t\t%s = { %s },\n" % (h, ", ".join("{ %d, %s, %s%s }" % (*z[:3], ", true" if z[3] < PIN_CELLS else "") for z in zones[h])))
                f.write("\t},\n")
            f.write("}\n")
    if len(sys.argv) > 3:                                    # the sprites as the game shows them, to look at
        os.makedirs(sys.argv[3], exist_ok=True)
        for name, im in shown.items():
            im.save(os.path.join(sys.argv[3], name + ".png"))
        json.dump({n: at and [int(v) for v in at] for n, (_, at) in sprites(props, heads).items()}, open(os.path.join(sys.argv[3], "at.json"), "w"))
    print("%d sprites, %d characters in %d modules, %.1f MB as images" % (len(shown), total, len(modules), memory / 1e6))
