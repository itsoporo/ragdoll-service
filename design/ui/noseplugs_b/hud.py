"""The shipped phone HUD (src/client, run by tools/analysis/phone.py's shim) as a see-through picture: _work/hud_844.png, 4 dots a point.

    python design/ui/noseplugs_b/hud.py        (writes only in _work)"""
import base64, json, os, re, subprocess, sys
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
WORK = HERE / "_work"
WORK.mkdir(exist_ok=True)
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/art"))
sys.argv = ["preview.py", str(WORK)]
import preview as P

Z = 4
REAL = "HudData1 HudData2 HudData3 Faces Looks"
py = (ROOT / "tools/analysis/phone.py").read_text(encoding="utf-8")
py = py[:py.index("result = subprocess.run")].replace('here / ".gen" / "phone.gen.luau"', 'OUT').replace(" NosePlugs\"", " NosePlugs HudData1 HudData2 HudData3\"").replace(" ReactionRules\"", " ReactionRules Faces Looks\"")
gen = WORK / "hud.gen.luau"
exec(compile(py, "phone.py", "exec"), {"__file__": str(ROOT / "tools/analysis/phone.py"), "__name__": "x", "OUT": gen})
s = gen.read_text(encoding="utf-8")


def sub(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a)
    s = s.replace(a, b)


sub("		Faces = {}, Looks = {}, HudData1 = {}, HudData2 = {}, HudData3 = {},\n", "")
sub("""	art.face = noop
	art.put = function(props, _, fallback)
		local img = loaded.Ui.new("ImageLabel", props)
		if fallback then fallback(img) end
		return img
	end
""", """	local face = art.face
	art.face = function(box, order, ...) if order.look then face(box, order, ...) end end
""")
sub("NextNumber = function(_, lo) return lo end", "NextNumber = function(_, lo) return lo or 0.3 end")
sub("MeshBuilder = {}, Sfx", "MeshBuilder = { freeze = function(c) return c end }, Sfx")
sub('env.ColorSequence, env.ColorSequenceKeypoint = plain("ColorSequence"), plain("ColorSequenceKeypoint")', "")
sub("STYLES = {}, KIND_LABEL = {}, KINDS = {}, kit", "STYLES = { buzz = 'Buzz Cut' }, KIND_LABEL = {}, KINDS = {}, kit")
sub('if job.kind == "wash" then return {"foam", "rinse"}, if state.soapy then 2 else 1 end\n				return {"proscissors"}, 1',
    'if job.kind == "wash" then return {"foam", "rinse"}, 1 end\n				return {"proscissors"}, 1')
a = s.index('	local info = {seed = 10, order = {name = "Flossie Flo"')
b = s.index("	local screens = {ui, pg.SalonTouch, pg.HandsTouch, pg.StylistCard, pg.MetaUI}")
s = s[:a] + """	HUD.spectators(0)
	profile.spraySeen = true
	local rgb = C3.fromRGB
	local info = {seed = 10, order = {name = "Granny Gertrude", price = 36, patience = 100, look = {skin = rgb(238, 196, 140), hair = rgb(240, 110, 90), eyes = rgb(70, 130, 200)},
		services = {{kind = "haircut", style = "buzz", label = "Buzz Cut"}, {kind = "wash", label = "Wash"}}}}
	local view = person()
	HUD.setCustomer(info, view, 1)
	local ctx = {order = info.order, view = view, guard = 3, patience = 0.86, held = {id = "proscissors"}}
	HUD.setDay({open = true, n = 12, size = 6, done = 2, cash = 75, target = 125})
	for _ = 1, 40 do HUD.update(0.1, ctx) run(0.1) end
	print("frame", "hud", d[1], d[2], d[3], d[4], d[5], 0)
	dump(pg, 0)
	error("SHOT")
""" + s[b:]
sub('table.insert(out, \'"\' .. k .. \'":\' .. str(v))', 'local fine, text = pcall(str, v) if fine then table.insert(out, \'"\' .. k .. \'":\' .. text) end')
sub('if k == "ImageContent" and not made[v] then', 'if k == "ImageContent" and images[v] and not made[v] then')
sub("for _, d in devices do audit(d) end", "audit({844, 390, 94, 58, 21})")
# (asserts on what the stand-in people look like are not what this is for)
pics = {}
for n in "123":
    for text in re.findall(r'\w+ = "([^"]{200,})"', (ROOT / f"src/client/HudData{n}.luau").read_text(encoding="utf-8")):
        pics[text[:200]] = subprocess.run(["zstd", "-dcq"], input=base64.b64decode(text), check=True, capture_output=True).stdout.hex()
s = "local PICTURES = " + P.lua(pics) + "\n" + s
for _ in range(25):  # an assert the changed scene trips is not a layout: skip it
    gen.write_text(s, encoding="utf-8", newline="\n")
    r = subprocess.run([str(ROOT / "tools/analysis/bin/luau.exe"), str(gen)], capture_output=True, text=True, encoding="utf-8")
    if "SHOT" in r.stderr:
        break
    n = int(re.findall(r"hud\.gen\.luau:(\d+)", r.stderr)[0]) - 1
    rows = s.split("\n")
    print("skip", rows[n].strip()[:150], "|", r.stderr[:200].replace("\n", " "))
    if not rows[n].strip().startswith("assert("):
        raise SystemExit(r.stderr[:1500])
    rows[n] = "-- skipped"
    s = "\n".join(rows)
images, tree, stack = {}, None, []
for line in r.stdout.split("\n"):
    what, _, rest = line.partition("\t")
    if what == "image":
        n, w, h, x = rest.split("\t")
        images[int(n)] = Image.frombytes("RGBA", (int(float(w)), int(float(h))), bytes.fromhex(x.strip()))
    elif what == "obj":
        dep, _, b = rest.partition("\t")
        o = json.loads(re.sub(r"(?<=[:\[,])-?(?:inf|nan)\b", "99999", b))
        o["kids"] = []
        del stack[int(dep):]
        if stack:
            stack[-1]["kids"].append(o)
        else:
            tree = o
        stack.append(o)


class S(P.Screen):
    def draw(self, im, o, box, s, at=None):
        if o.get("ImageContent") not in self.images:
            o = {k: v for k, v in o.items() if k != "ImageContent"}
        o = {**o, "kids": [{a: b for a, b in k.items() if b is not None and b != 99999} for k in o["kids"] if k["ClassName"] != "UIGradient" or isinstance(k.get("Color"), list) and isinstance(k["Color"][0], list) and k.get("Rotation") != 90]}
        if o.get("Text") and "TextSize" not in o:
            o["TextSize"] = 14
        return super().draw(im, o, box, s, at)


W, H, cx, cy, cb = 844, 390, 94, 58, 21
im = Image.new("RGBA", (W * Z, H * Z))
sc = S(images)
for g in sorted((k for k in tree["kids"] if k["ClassName"] == "ScreenGui"), key=lambda g: g.get("DisplayOrder", 0)):
    print(g["Name"], g.get("DisplayOrder"), g.get("Enabled"))
    if g.get("Enabled") is False or g["Name"] in ("SalonIntro", "SalonModal", "SalonLobby", "SalonVip", "StylistCard", "Tips"):
        continue
    k = next((c.get("Scale", 1) for c in g["kids"] if c["ClassName"] == "UIScale"), 1)
    for c in sorted((c for c in g["kids"] if not c["ClassName"].startswith("UI")), key=lambda c: c.get("ZIndex", 1)):
        im = sc.draw(im, c, (cx / 2 * Z, cy * Z, (W - cx) * Z, (H - cy - cb) * Z), k * Z)
im.save(WORK / "hud_844.png")
bg = Image.new("RGBA", im.size, (120, 150, 160, 255))
Image.alpha_composite(bg, im).resize((W * 2, H * 2)).save(WORK / "hud_look.png")
