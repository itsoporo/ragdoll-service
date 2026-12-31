"""Every HUD screen of tools/analysis/phone.luau as a picture (audit only: reads src/, writes only below this folder).

    python design/ui/audit/shots.py phone|desktop [--after] [scene regex]   (--after: with the edits of after.py)

Same shim and drawing as tools/art/preview.py. shortcut: stand-in renderer; exact text widths, icons from Roblox and 3D need Studio.
"""
import base64, json, os, re, subprocess, sys
from pathlib import Path
from PIL import Image

here = Path(__file__).resolve().parent
root = here.parents[2]
work = here / "_work"
work.mkdir(exist_ok=True)
argv, sys.argv = sys.argv, sys.argv[:1]
sys.path[:0] = [str(root / "tools/art"), str(here)]
import preview
import after

AFTER = "--after" in argv
if AFTER:
    argv.remove("--after")

SNAP = work / "snap"                                         # a copy of src/ and the checks, so that before and after are the same day's code
read = lambda p: ((SNAP if SNAP.exists() else root) / p).read_text(encoding="utf-8")


def source(mode):
    maker = read("tools/analysis/phone.py")
    names = {}
    for folder, first in re.findall(r'"(client|shared)": "([^"]+)"', maker):
        names[folder] = first.split()
    for folder, more in re.findall(r'modules\["(client|shared)"\] \+= "([^"]+)"', maker):
        names[folder] += more.split()
    names["client"] += ["HudData1", "HudData2", "HudData3"]
    src = {n: read(f"src/{folder}/{n}.luau") for folder, all_ in names.items() for n in all_}
    src["Looks"], src["Faces"] = read("src/shared/Looks.luau"), read("src/shared/Faces.luau")
    if AFTER:
        src = {n: after.patch(n, t) for n, t in src.items()}
    src["Loading"] = read("src/first/Loading.client.luau")
    pics = {}
    for text in re.findall(r'\w+ = "([^"]{200,})"', "".join(src[n] for n in src if "Data" in n)):
        pics[text[:200]] = subprocess.run(["zstd", "-dcq"], input=base64.b64decode(text), check=True, capture_output=True).stdout.hex()
    types = read("tools/analysis/selftest.luau")
    shim = read("tools/art/preview.luau")
    test = read("tools/analysis/phone.luau")

    def swap(old, new, count=1):
        nonlocal test
        assert old in test, "phone.luau changed: " + old
        test = test.replace(old, new) if count == 0 else test.replace(old, new, count)

    swap('string.rep("W", 20)', '"CaseyPlays"', 0)
    swap('DisplayName = "CaseyPlays"', 'DisplayName = "Casey"')
    swap('env.ColorSequence, env.ColorSequenceKeypoint = plain("ColorSequence"), plain("ColorSequenceKeypoint")\n', "")
    shim = shim.replace("		for _, k in v do\n			table.insert(out", "		for _, k in v do\n			if type(k) ~= 'table' or type(k[1]) ~= 'number' then return 'null' end\n			table.insert(out")
    shim = shim.replace('if k == "ImageContent" and not made[v] then', 'if k == "ImageContent" and images[v] and images[v].px and not made[v] then')
    swap("HudData1 = {}, HudData2 = {}, HudData3 = {},", "")
    swap("NextNumber = function(_, lo) return lo end", "NextNumber = function(_, lo) return lo or 0.6 end")
    swap("Faces = {}, Looks = {},", "")
    swap("MeshBuilder = {},", "MeshBuilder = { freeze = function(c) return c end },")
    swap("	art.face = noop\n", """	local realPut, realFace = art.put, art.face
	art.face = function(box, order, ...)
		order = table.clone(order)
		order.look = order.look or { skin = C3.fromRGB(240, 195, 150), hair = C3.fromRGB(150, 60, 40), eyes = C3.fromRGB(60, 120, 200) }
		local ok, e = pcall(realFace, box, order, ...)
		if not ok then print("noface", e) end
	end
""")
    swap("		local img = loaded.Ui.new(\"ImageLabel\", props)\n", "		local ok, img = pcall(realPut, props, _, fallback)\n		if ok and img then return img end\n		img = loaded.Ui.new(\"ImageLabel\", props)\n")
    swap('services = table.create(7, {kind = "wash", label = "Wash"})', 'services = {{kind = "wash", label = "Face Wash"}, {}, {kind = "pores", label = "Pore Clean"}, {kind = "teeth", label = "Teeth Cleaning"}}')
    swap('info.order.services[2] = {kind = "haircut"}', 'info.order.services[2] = {kind = "haircut", style = "lowfade", label = "Low Fade"}')
    swap("		run(0.6) -- (what has just sprung open is at its size)\n", "		run(0.6)\n		SNAP(pg, scene, w, h)\n")
    orders = read("src/shared/Orders.luau")
    table = lambda name: re.search(name.replace(".", r"\.") + r" = (\{.*?\})\n(?=\S)", orders + "\n", re.S).group(1)
    swap("STYLES = {}, KIND_LABEL = {}, KINDS = {}", "STYLES = " + table("Orders.STYLES") + ", KIND_LABEL = " + table("Orders.KIND_LABEL") + ", KINDS = " + table("Orders.KINDS"))
    swap('{meta = load("MetaConfig").new(), served = 12, cash = 1200}', '{meta = GOALS(load("MetaConfig").new()), served = 12, cash = 1200}', 0)
    if True:                                                 # only its walk is wanted here: src/ may be half way through a change, and "after" has other words
        test = re.sub(r"(?<![\w.])assert\(", "SOFT(", test)
    head = """local function SOFT(v, ...) return v, ... end
local function GOALS(m)
	m.daily.goals = {{k = "serve", n = 5, c = 3, r = 20}, {k = "serve", n = 8, c = 8, r = 40, done = true}, {k = "serve", n = 12, c = 4, r = 30}}
	m.weekly.goals = {{k = "serve", n = 40, c = 11, r = 150}, {k = "serve", n = 60, c = 11, r = 250}}
	return m
end
""" + "local function SNAP(pg, scene, w, h)\n	if scene:find('shop page %d%d') or scene:find('gift odds .') or scene:find('^test') or scene:find('keyboard') then return end\n	print('frame', scene, w, h)\n	dump(pg, 0)\nend\n"
    ends = test.index("for _, d in devices do audit(d) end")
    if mode == "phone":
        test = test[:ends] + "audit({844, 390, 94, 58, 21})\n"
    else:                                                    # the phone's walk with a mouse, on a laptop; its touch-only checks are let go
        test = test[:ends]
        test = test.replace("	if desktop then\n		run(1)\n", "	if desktop then\n		run(1)\n		SNAP(pg, 'title', w, h)\n", 1)
        test = re.sub(r"(\t\tHUD\.update\(0\.5, ctx\)\n\t\trun\(1\)\n)", r"\1		SNAP(pg, 'play', w, h)\n", test, 1)
        extra = """
		do
			local lines = { {kind = "wash", label = "Face Wash"}, {kind = "haircut", style = "lowfade", label = "Low Fade"}, {kind = "pores", label = "Pore Clean"}, {kind = "teeth", label = "Teeth Cleaning"} }
			local info = { seed = 10, order = { name = "Flossie Flo", patience = 100, price = 64, services = lines } }
			local who = person()
			ctx = { order = info.order, view = who, guard = 3, held = { id = "proscissors" }, stone = 0 }
			HUD.setProfile(profile)
			HUD.setUnlocked({ starter = true, wash = true, pores = true, lowfade = true, teeth = true })
			HUD.setCustomer(info, who, 1)
			HUD.setDay({open = true, n = 12, size = 6, done = 2, cash = 75, target = 125})
			click(find(ui, "ToolPanel"), "Fold")
			HUD.update(0.5, ctx) run(6) HUD.update(0.5, ctx)
			SNAP(pg, "play order", w, h)
			net.Shop.OnClientEvent.fire("profile", {meta = GOALS(load("MetaConfig").new()), served = 12, cash = 1200})
			HUD.toast("Some hair is still red. Look behind them too! Ring again to send them away.", "error")
			HUD.toast("That was a SLAP! Customers hate it. Free this time, the next one costs you.")
			SNAP(pg, "play toasts", w, h)
			run(9)
			local function try(name, f) local ok, e = pcall(f) if ok then run(0.6) SNAP(pg, name, w, h) else print("noface", name, e) end end
			try("pause", function() click(ui, "SettingsKey") end)
			try("rules", function() click(lobby, "Rules") end)
			pcall(function() click(modal, "CloseRules") run(0.6) end)
			pcall(function() click(lobby, "Resume") run(0.6) end)
			try("book", function() click(pg.MetaUI, "BookKey") end)
			for _, tab in {"GOALS", "REGULARS", "BOOK", "STYLE", "WRIST"} do try("book " .. tab, function() tapLabel(find(pg.MetaUI, "SalonLife"), tab) end) end
			pcall(function() find(pg.MetaUI, "SalonLife").Visible = false end)
			try("card", function() click(pg.StylistCard, "CardKey") end)
			pcall(function() Card.close() end)
		end
"""
        if AFTER:
            extra = extra.replace("Some hair is still red. Look behind them too! Ring again to send them away.", "Red hair left! Look behind.").replace("That was a SLAP! Customers hate it. Free this time, the next one costs you.", "No slapping! Next one costs you.")
        mark = '		print(string.format("%dx%d laptop HUD'
        assert mark in test
        test = test.replace(mark, extra + mark, 1)
        test += "audit({1366, 768, 0, 0, 0}, true)\n"
    gen = work / f"{mode}{'_after' * AFTER}.gen.luau"
    with gen.open("w", encoding="utf-8", newline="\n") as f:
        f.write("local PICTURES = " + preview.lua(pics) + "\nlocal MEASURE = false\nlocal SOURCES = {\n" + "".join(f'["{k}"] = [====[{v}]====],\n' for k, v in src.items()) + "}\n")
        f.write("local REAL = (function()\n" + types[:types.index("local function typeofShim")] + "return { Vector3 = V3, CFrame = CF, Random = RandomShim }\nend)()\n")
        f.write(shim[:shim.index("for _, shot in SHOTS do")] + head + test)
    return gen


class Screen(preview.Screen):
    def rect(self, o, box, s):
        if o["ClassName"] in ("ScreenGui", "PlayerGui"):     # a viewport: its scale is for what is in it
            for c in self.kids(o, "UIScale"):
                s *= c.get("Scale", 1)
            return box, s
        (x, y, w, h), s = super().rect(o, box, s)
        across = [l for l in self.kids(o, "UIListLayout") if "Horizontal" in str(l.get("FillDirection", ""))]
        if across and str(o.get("AutomaticSize", "")).split(".")[-1] in ("X", "XY"):   # preview.py takes the widest, a row is their sum
            kids = [self.rect(q, (0, 0, 0, h), s)[0][2] for q in o["kids"] if "Size" in q]
            pad = sum(p.get(q, [0, 0])[1] for p in self.kids(o, "UIPadding") for q in ("PaddingLeft", "PaddingRight")) * s
            wide = max(w, sum(kids) + pad + across[0].get("Padding", [0, 0])[1] * s * max(0, len(kids) - 1))
            x -= o.get("AnchorPoint", [0, 0])[0] * (wide - w)
            w = wide
        if o["ClassName"] != "ScrollingFrame" and str(o.get("AutomaticSize", "")).split(".")[-1] in ("Y", "XY"):
            tall = self.tall(o, w, s)
            if tall > h:
                y -= o.get("AnchorPoint", [0, 0])[1] * (tall - h)
                h = tall
        return (x, y, w, h), s

    def grid(self, o, w, s):
        """A UIGridLayout, written out as plain positions."""
        for g in self.kids(o, "UIGridLayout"):
            a, b, _, ch = g["CellSize"]
            gx, gy = g.get("CellPadding", [0, 5, 0, 5])[1::2]
            cw = a * w / s + b
            cols = max(1, int((w / s + gx + 0.5) // (cw + gx)))
            for i, k in enumerate(sorted((k for k in o["kids"] if not k["ClassName"].startswith("UI")), key=lambda k: k.get("LayoutOrder", 0))):
                k["Size"], k["Position"], k["AnchorPoint"] = [0, cw, 0, ch], [0, i % cols * (cw + gx), 0, i // cols * (ch + gy)], [0, 0]

    def body(self, im, o, x, y, w, h, s):
        self.grid(o, w, s)
        return super().body(im, o, x, y, w, h, s)

    def tall(self, o, w, s):
        self.grid(o, w, s)
        pads = self.kids(o, "UIPadding")
        side = sum(p.get(q, [0, 0])[1] for p in pads for q in ("PaddingLeft", "PaddingRight")) * s
        ends = sum(p.get(q, [0, 0])[1] for p in pads for q in ("PaddingTop", "PaddingBottom")) * s
        if o.get("Text"):
            f = preview.font(o.get("FontFace"), max(1, int(o["TextSize"] * s)))
            n = 0
            for para in o["Text"].split("\n"):
                n, line = n + 1, ""
                for word in para.split(" "):
                    if o.get("TextWrapped") and line and f.getlength(line + " " + word) > w - side:
                        n, line = n + 1, word
                    else:
                        line = (line + " " + word).strip()
            return n * sum(f.getmetrics()) + ends
        rects = [self.rect(k, (0, 0, w - side, 0), s)[0] for k in o["kids"] if "Size" in k]
        lists = self.kids(o, "UIListLayout")
        if lists and "Horizontal" not in str(lists[0].get("FillDirection", "")):
            return sum(r[3] for r in rects) + lists[0].get("Padding", [0, 0])[1] * s * max(0, len(rects) - 1) + ends
        return max([0] + [r[3] if lists else r[1] + r[3] for r in rects]) + ends


known = {}


def tidy(o):
    if o["ClassName"] in ("ScreenGui", "PlayerGui"):
        o["BackgroundTransparency"] = 1
    if o["ClassName"] == "UIGradient":
        for key in ("Transparency", "Color"):
            if not isinstance(o.get(key), list) or not all(isinstance(v, list) for v in o[key]):
                o.pop(key, None)
    if "ImageContent" in o and o["ImageContent"] not in known:
        o.pop("ImageContent")
    o["kids"] = [tidy(k) for k in o["kids"] if k.get("Visible") is not False and k.get("Enabled") is not False]
    return o


def frames(gen):
    out = work / (gen.stem + ".txt")
    with out.open("wb") as f:
        r = subprocess.run([str(root / "tools/analysis/bin/luau.exe"), str(gen)], stdout=f, stderr=subprocess.PIPE)
    if r.returncode:
        print("STOPPED:", r.stderr.decode("utf-8", "replace")[-1500:])
    images, stack, frame = {}, [], None
    for line in out.open(encoding="utf-8", errors="replace"):
        what, _, rest = line.rstrip("\n").partition("\t")
        if what == "image":
            n, w, h, hexa = rest.split("\t")
            images[int(n)] = Image.frombytes("RGBA", (int(float(w)), int(float(h))), bytes.fromhex(hexa.strip()))
        elif what == "noface":
            print(line[:200])
        elif what == "frame":
            if frame:
                yield (*frame, images)
            name, w, h = rest.split("\t")
            frame, stack = [name, int(w), int(h), None], []
        elif what == "obj":
            depth, _, body = rest.partition("\t")
            o = json.loads(re.sub(r'(?<=[:\[,])-?(inf|nan)(?=[,\]}])', '0', body))
            o["kids"] = []
            del stack[int(depth):]
            if stack:
                stack[-1]["kids"].append(o)
            else:
                frame[3] = o
            stack.append(o)
    if frame:
        yield (*frame, images)


def draw(tree, w, h, images, k=2, back=(150, 160, 158, 255)):
    im = Image.new("RGBA", (w * k, h * k), back)
    known.update(images)
    tree = tidy(tree)
    for gui in sorted(tree["kids"], key=lambda g: g.get("DisplayOrder", 0) or 0):
        if gui["ClassName"] == "ScreenGui":
            im = Screen(images).draw(im, gui, (0, 0, w * k, h * k), k)
    return im


def main():
    mode = argv[1]
    want = re.compile(argv[2] if len(argv) > 2 else ".")
    out = work / (mode + ("_after" if AFTER else ""))
    out.mkdir(exist_ok=True)
    count = {}
    for name, w, h, tree, images in frames(source(mode)):
        n = count[name] = count.get(name, 0) + 1
        if not want.search(name):
            continue
        file = re.sub(r"\W+", "_", name) + (f"_{n}" if n > 1 else "")
        try:
            draw(tree, w, h, images).convert("RGB").save(out / (file + ".png"))
        except Exception as e:
            print("not drawn:", name, repr(e)[:200])
    print(sum(count.values()), "frames,", len(count), "scenes in", out)


if __name__ == "__main__":
    main()
