"""Film strips of the effects without Studio: runs the real client/Fx and client/FxRewind (fx_fakes.luau) and draws what is on the screen.

    python tools/art/vfx_film.py [sheet folder]      design/png/41_fx_film.png and 41_fx_rewind.jpg; with another artist's folder the
                                                     same effects in their art, written beside their sheets

Needs tools/analysis/bin/luau.exe (check.ps1 fetches it). shortcut: the drawn billboards only, no emitters, no blur; Studio has the last word."""
import json, math, os, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from vfx import OUT, ROOT, table

FOLDER = sys.argv[1] if len(sys.argv) > 1 else OUT
WHERE = os.path.join(ROOT, "design", "png") if FOLDER == OUT else FOLDER
read = lambda *p: open(os.path.join(ROOT, *p), encoding="utf-8").read()
TIMES = [0.05, 0.15, 0.3, 0.5, 0.8, 1.2]
REWIND = [0.03, 0.06, 0.1, 0.16, 0.22, 0.27, 0.31, 0.36]

RUN = """
local T = { Vector3 = V3, Vector2 = V2, CFrame = CF, Color3 = C3 }
local function world() return setfenv(assert(loadstring(S.fakes, "=fakes")), getfenv())()(T, S, {}) end
local function rgb(c) return c and string.format("[%f,%f,%f]", c.R, c.G, c.B) or "[1,1,1]" end
math.randomseed(7)
local w = world()
local kinds = {}
for k in w.Fx.KINDS do table.insert(kinds, k) end
table.sort(kinds)
local TINT = { hair = C3.fromRGB(150, 84, 44), goo = C3.fromRGB(185, 225, 180) }
for _, kind in kinds do
	local dir = if kind == "water" or kind == "wind" then V3.new(1, 0.25, 0) elseif kind == "spray" then V3.new(-0.8, -0.3, 0.3) else nil
	w.Fx.burst(kind, V3.zero, if kind == "hair" then 5 else nil, dir, TINT[kind])
	local t = 0
	for i, at in TIMES do
		while t < at do w.step(1 / 60) t += 1 / 60 end
		for _, g in w.sprites() do
			local l
			for _, o in w.all do if o.Parent == g then l = o end end
			local p = g.Parent.WorldPosition
			print(string.format('{"kind":"%s","i":%d,"art":"%s","k":%d,"p":[%f,%f,%f],"size":%f,"turn":%f,"clear":%f,"tint":%s}', kind, i - 1, l.ImageContent.art, l.ImageContent.k, p.X, p.Y, p.Z + g.StudsOffset.Z, g.Size[1], l.Rotation, l.ImageTransparency, rgb(l.ImageColor3)))
		end
	end
	for _ = 1, 200 do w.step(1 / 60) end
end
w.camera.CFrame = CF.identity
local count = #w.all
w.FxRewind.play(0.4)
local t = 0
for i, at in REWIND do
	while t < at do w.camera.CFrame, w.camera.FieldOfView = CF.identity, 70 w.step(1 / 60) t += 1 / 60 end
	local m = { w.camera.CFrame:GetComponents() }
	local fx, tint
	for j = count + 1, #w.all do
		local o = w.all[j]
		if o.ClassName == "ColorCorrectionEffect" then tint = o end
		if o.ClassName == "ImageLabel" or o.Name == "Flash" then
			local c = if o.Name == "Flash" then o.BackgroundColor3 else o.ImageColor3
			print(string.format('{"rewind":%d,"art":"%s","at":[%f,%f],"size":[%f,%f],"turn":%f,"clear":%f,"tint":%s,"square":%s}', i - 1, o.Name, o.Position and o.Position[1] or 0.5, o.Position and o.Position[2] or 0.5, o.Size[1], o.Size[2], o.Rotation or 0,
				if o.Name == "Flash" then o.BackgroundTransparency else o.ImageTransparency, rgb(c), if o.Parent.Name == "Rewind" then "false" else "true"))
		end
	end
	print(string.format('{"rewind":%d,"m":[%f,%f,%f,%f],"fov":%f,"sat":%f,"contrast":%f,"tint":%s}', i - 1, m[4], m[5], m[7], m[8], w.camera.FieldOfView, tint.Saturation, tint.Contrast, rgb(tint.TintColor)))
end
"""


def run():
    shims = read("tools", "analysis", "selftest.luau").split("local function typeofShim")[0]
    src = {k: read(*p.split("/")) for k, p in dict(Fx="src/client/Fx.luau", FxRewind="src/client/FxRewind.luau", FxData="src/client/FxData.luau", FxArt="src/shared/FxArt.luau", fakes="tools/art/fx_fakes.luau").items()}
    lua = shims + "\nlocal S = {" + ",\n".join("%s = [==[%s]==]" % i for i in src.items()) + "}\nlocal TIMES, REWIND = {%s}, {%s}\n" % (",".join(map(str, TIMES)), ",".join(map(str, REWIND))) + RUN
    os.makedirs(os.path.join(ROOT, "tools", "art", "_out"), exist_ok=True)
    path = os.path.join(ROOT, "tools", "art", "_out", "fx_film.luau")
    open(path, "w", encoding="utf-8", newline="\n").write(lua)
    done = subprocess.run([os.path.join(ROOT, "tools", "analysis", "bin", "luau.exe"), path], capture_output=True, text=True)
    assert done.returncode == 0, done.stdout[-2000:] + done.stderr[-2000:]
    return [json.loads(l) for l in done.stdout.splitlines() if l.startswith("{")]


GRIDS, cache = table(), {}


def picture(art, k=1):
    if (art, k) not in cache:
        im = Image.open(os.path.join(FOLDER, art + ".png")).convert("RGBA")
        g = GRIDS[art][0]
        c = im.width // g
        cache[art, k] = im.crop(((k - 1) % g * c, (k - 1) // g * c, ((k - 1) % g + 1) * c, ((k - 1) // g + 1) * c))
    return cache[art, k]


def put(im, pic, x, y, w, h, turn, clear, tint):
    if w < 1 or h < 1 or clear >= 0.999:
        return
    a = np.asarray(pic.resize((max(1, round(w)), max(1, round(h))), Image.LANCZOS), float) * np.array([*tint, 1 - clear])
    p = Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA").rotate(-turn, Image.BICUBIC, expand=True)
    im.paste(p, (round(x - p.width / 2), round(y - p.height / 2)), p)


def films(rows):
    kinds = sorted({r["kind"] for r in rows})
    W, H, cols = 210, 190, 2
    out = Image.new("RGB", (cols * (len(TIMES) * (W + 4) + 100), -(-len(kinds) // cols) * (H + 8) + 40), "#f7f4ec")
    d, font = ImageDraw.Draw(out), ImageFont.load_default(20)
    for n, kind in enumerate(kinds):
        x0, y0 = n % cols * (len(TIMES) * (W + 4) + 100) + 10, n // cols * (H + 8) + 36
        d.text((x0, y0 + H // 2), kind, "#2a2140", font)
        # the customer's distance; what is seen across the room, from there
        px = H / 2 / math.tan(math.radians(35)) / (9 if kind == "upgrade" else 3.4)
        for i, t in enumerate(TIMES):
            cell = Image.new("RGBA", (W, H), "#d8b79c" if i % 2 else "#cfae94")
            for r in rows:
                if r["kind"] == kind and r["i"] == i:
                    s = r["size"] * px
                    put(cell, picture(r["art"], r["k"]), W / 2 + r["p"][0] * px, H * 0.6 - r["p"][1] * px, s, s, r["turn"], r["clear"], r["tint"])
            out.paste(cell, (x0 + 78 + i * (W + 4), y0))
            if n < cols:
                d.text((x0 + 82 + i * (W + 4), 8), "%.2f s" % t, "#2a2140", font)
    out.save(os.path.join(WHERE, "41_fx_film.png"), optimize=True)


def rewind(rows):
    shot = Image.open(os.path.join(ROOT, "design", "png", "play", "r2-lowfade-haircut.jpg")).convert("RGB")
    W = 900
    H = round(W * shot.height / shot.width)
    big = shot.resize((W, H), Image.LANCZOS)
    out = Image.new("RGB", (2 * (W + 8) + 8, -(-len(REWIND) // 2) * (H + 8) + 8), "#2a2140")
    for i, t in enumerate(REWIND):
        mine = [r for r in rows if r["rewind"] == i]
        cam = next(r for r in mine if "fov" in r)
        # what the bent camera sees: a point (x, y) of the view plane comes from M * (x, y) of the straight one
        z = math.tan(math.radians(cam["fov"] / 2)) / math.tan(math.radians(35))
        a, b, c, e = (v * z for v in cam["m"])
        frame = big.transform((W, H), Image.AFFINE, (a, -b, W / 2 - a * W / 2 + b * H / 2, -c, e, H / 2 + c * W / 2 - e * H / 2), Image.BICUBIC)
        f = np.asarray(frame, float) / 255
        grey = f @ np.array([0.299, 0.587, 0.114])
        f = grey[..., None] + (f - grey[..., None]) * (1 + cam["sat"])
        f = ((f - 0.5) * (1 + cam["contrast"]) + 0.5) * np.array(cam["tint"])
        frame = Image.fromarray((f.clip(0, 1) * 255).astype(np.uint8)).convert("RGBA")
        for r in mine:
            if "fov" in r:
                continue
            if r["art"] == "Flash":
                frame = Image.blend(frame, Image.new("RGBA", (W, H), tuple(round(v * 255) for v in r["tint"]) + (255,)), 1 - r["clear"])
                continue
            bw, bh = (H, H) if r["square"] else (W, H)
            put(frame, picture(r["art"], 1), (W - bw) / 2 + r["at"][0] * bw, r["at"][1] * bh, r["size"][0] * bw, r["size"][1] * bh, r["turn"], r["clear"], r["tint"])
        ImageDraw.Draw(frame).text((14, 10), "%.2f s of 3" % t, "white", ImageFont.load_default(24), stroke_width=2, stroke_fill="#2a2140")
        out.paste(frame.convert("RGB"), (8 + i % 2 * (W + 8), 8 + i // 2 * (H + 8)))
    out.save(os.path.join(WHERE, "41_fx_rewind.jpg"), quality=86)


rows = run()
films([r for r in rows if "kind" in r])
rewind([r for r in rows if "rewind" in r])
print(WHERE)
