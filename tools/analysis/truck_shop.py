"""Runs truck_shop.luau: the shop at the supply truck (client/TruckShop) on every screen size, without Studio.

    python tools/analysis/truck_shop.py            the checks
tools/blender/render_truck_shop.py uses `run` for the pictures.
"""
import json, os, re, sys
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools", "art"))
argv, sys.argv = sys.argv, [sys.argv[0], os.path.join(ROOT, "tools", "analysis", ".gen", "truck_shop")]        # preview.OUT
import preview
sys.argv = argv
read = preview.read


def boxes():
    """Size and middle of every modelled tool, as ToolData has them."""
    text = read("src", "shared", "meshes", "ToolData.luau")
    three = lambda s: [float(x) for x in s.split(",")]
    return {m[1]: dict(size=three(m[2]), center=three(m[3])) for m in re.finditer(r"\n\t\t(\w+) = \{\s*set.*?size = \{([^}]*)\}, center = \{([^}]*)\}", text, re.S)}


def run(shots=(), more_boxes=None):
    os.makedirs(preview.OUT, exist_ok=True)
    modules = dict(TruckShop=("client",), TruckRide=("shared",))
    for name in os.listdir(os.path.join(ROOT, "src", "shared", "meshes")):
        if re.fullmatch(r"SupplyTruck(?:_\d+)?\.luau", name):
            modules[name[:-5]] = ("shared", "meshes")
    sources = "".join("SOURCES.%s = [====[\n%s]====]\n" % (n, read("src", *p, n + ".luau")) for n, p in modules.items())
    types = read("tools", "analysis", "selftest.luau")
    real = "local REAL = (function()\n" + types[:types.index("local function typeofShim")] + "return { Vector3 = V3, CFrame = CF }\nend)()\n"
    boxed = {**boxes(), **{"Chair_" + i: dict(size=[2.8, 4.4, 2.8], center=[0, 1.6, 0]) for i in ("wood", "salon", "barber", "throne")}, **(more_boxes or {})}
    shim = read("tools", "art", "preview.luau")
    body = sources + real + "local BOXES, PICTURED = %s, %s\n" % (preview.lua(boxed), preview.lua(list(shots))) + shim[:shim.index("for _, shot in SHOTS do")] + read("tools", "analysis", "truck_shop.luau")
    preview.SHOTS, old = [], preview.read
    preview.read = lambda *p: body if p[-1] == "preview.luau" else old(*p)
    try:
        return preview.run()
    finally:
        preview.read = old


def smallest(out):
    """The words on the labels, set as Roblox does (TextScaled): the letters of the longest name must stay readable."""
    worst = {}
    for x in out.split("\n"):
        if x.startswith("text\t"):
            _, screen, name, w, h, px, face, text = x.split("\t")
            w, h, px = float(w), float(h), int(float(px))
            while px > 1:
                f, lines = preview.font([face], px), [""]
                for word in text.split(" "):
                    new = (lines[-1] + " " + word).strip()
                    lines = lines[:-1] + [new] if not lines[-1] or f.getlength(new) <= w else lines + [word]
                if max(map(f.getlength, lines)) <= w and sum(f.getmetrics()) * len(lines) <= h:
                    break
                px -= 1
            worst[screen, name] = min(worst.get((screen, name), (99, "")), (px, text))
    return worst


if __name__ == "__main__":
    out = run()
    small = smallest(out)
    if "-v" in sys.argv:
        for (screen, name), (px, text) in small.items():
            print("%-12s %-9s %2d px  %s" % (screen, name, px, text))
    bad = ["%s: %s is %d px: %s" % (*k, *v) for k, v in small.items() if v[0] < 10]
    assert small and not bad, bad
    print("\n".join(x for x in out.split("\n") if x.startswith(("ok", "warn"))))
