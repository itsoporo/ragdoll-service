"""Nap Raid (client/NapStage) as the player sees it: the game's own camera, gloves and hair, with the things standing in it and the pile.

    python tools/blender/render_nap_raid.py [moment ...]        -> tools/blender/_out/nap_raid.jpg (draft quality)

Runs on render_hands.py (see there). Seats, sizes, zoom and glove places are read out of NapStage.luau or copied from it: no springs, no
bubble, no screen over it (that is tools/analysis/phone.py and tools/art/preview.py).
"""
import os, re, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import render_hands as rh
import render_launch as rl

STAGE = open(os.path.join(rl.ROOT, "src", "client", "NapStage.luau"), encoding="utf-8").read()
block = lambda name: re.search(r"^local %s = (\{.*?^\})" % name, STAGE, re.S | re.M).group(1)
ASLEEP = {"LidUpperL": {"rot": [-78, 0, 0]}, "LidUpperR": {"rot": [-78, 0, 0]}, "LidLowerL": {"rot": [22, 0, 0]}, "LidLowerR": {"rot": [22, 0, 0]}}
PEEK = {**ASLEEP, "LidUpperL": {"rot": [18, 0, 0]}, "LidLowerL": {"rot": [0, 0, 0]}}


def moment(title, depths, pick=2, p=0, pile=0, lids=ASLEEP, style="curly", hair=(150, 84, 50), left=False, size=(1280, 720)):
    """depths = how deep each of the three slots is, which = which model of a list; pick, p = the slot in hand and how far it is out"""
    who = dict(rh.WHO, style=style, hair=hair, face=rl.face("neutral_idle", **lids))
    hands = [dict(left=left, nap="pull", pose="pinch" if p else "hover"), dict(left=not left, nap="pile", pose="rest_open")]
    return dict(rh.scene(title, hands, size=size, distance=1, nap=dict(depths=depths, pick=pick, p=p, pile=pile, left=left)), customers=[who])


PHONE = (1334, 750)
MOMENTS = {
    "n_start": moment("Asleep, nothing pulled yet", [1, 1, 1]),
    "n_pull": moment("The first one on its way", [1, 1, 1], 1, .6),
    "n_peek": moment("They peek", [2, 1, 2], 2, 0, 2, PEEK),
    "n_deep": moment("The deepest, tight, a full pile", [3, 4, 4], 3, .95, 9),
    "n_phone": moment("Small phone, 667 x 375", [4, 4, 4], 2, .95, 6, size=PHONE),
    "n_left": moment("Left-handed, spiky", [3, 2, 3], 1, .5, 4, style="spiky", left=True, size=PHONE),
    "n_long": moment("Long hair", [2, 3, 2], 3, .3, 3, style="long", hair=(214, 172, 92)),
    "n_tablet": moment("Tablet", [4, 3, 4], 2, .5, 9, style="mullet", size=(1024, 768)),
}
rl.SCENES.update(MOMENTS)

SETUP = """
local NAP_THINGS, NAP_SEATS, NAP_RAYS = %s, %s, { { 0, 0 }, { 0.14, 0.08 }, { -0.14, -0.06 }, { -0.05, 0.16 }, { 0.06, -0.14 } }
local function napStand(at, up)
	local y = up.Unit
	local z = (V3.zAxis - y * y.Z).Unit
	return CF.fromMatrix(at, y:Cross(z), y, z)
end
local napKinds = {}
local function napKind(depth, n)
	local list = NAP_THINGS[depth]
	local name = list[(n - 1) %% (#list - 1) + 2]
	if not napKinds[name] then
		local mesh, tag = string.match(name, "^(.-):(.*)$")
		local d = MD.decode(data(mesh or ("decor/" .. name)))
		local lo, hi, tris = V3.one * math.huge, V3.one * -math.huge, {}
		for _, t in d.tris do
			if not tag or d.tags[t[1]] == tag then
				table.insert(tris, t)
				for _, v in t do lo, hi = lo:Min(d.positions[v]), hi:Max(d.positions[v]) end
			end
		end
		local s = hi - lo
		napKinds[name] = { d = d, tris = tris, foot = V3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2), high = s.Y, k = list[1] / math.max(s.X, s.Y, s.Z) }
	end
	return napKinds[name]
end
local function napDraw(out, kind, cf, k, tint)
	local d, P, N, C, T, new = kind.d, {}, {}, {}, {}, {}
	for _, t in kind.tris do
		local o = {}
		for i, v in t do
			if not new[v] then
				table.insert(P, cf * ((d.positions[v] - kind.foot) * k)) table.insert(N, turned(cf, d.normals[v]))
				table.insert(C, tint or d.colors[v])
				new[v] = #P
			end
			o[i] = new[v]
		end
		table.insert(T, o)
	end
	table.insert(out, { P = P, N = N, C = C, T = T, parts = {}, see = 1 })
end
-- the seat of a slot, in the head's own (bind) space: NapStage.seat
local function napSeat(want, hair)
	local way, best, near = vec(want.at).Unit, nil, -2
	for v, n in headD.normals do
		if headD.tags[v] == "scalp" and n.Unit:Dot(way) > near then best, near = v, n.Unit:Dot(way) end
	end
	local base, outward = headD.positions[best], headD.normals[best].Unit
	local lay, top = napStand(base, outward), 0
	for _, r in NAP_RAYS do
		local at = hair:hit(lay * V3.new(r[1], 1.5, r[2]), -outward)
		top = if at then math.max(top, (at - base):Dot(outward)) else top
	end
	return base + outward * math.min(top, 0.9), vec(want.up).Unit, outward, top
end
local function napPlaces(s, head)
	local all = {}
	for i, want in NAP_SEATS do
		local kind, p = napKind(s.depths[i], i), if i == s.pick then s.p else 0
		local at, up, outward, top = napSeat(want, HAIR.hair)
		local k = kind.k * (want.k or 1) * (0.78 + 0.22 * p)
		local high, mine = kind.high * k, if i == s.pick and s.p > 0 then 1 else 0
		local cf = head * napStand(at, up) * CF.new(0, high * (0.6 + 0.28 * p - 1) + 0.1 * mine, 0)
		all[i] = { kind = kind, cf = cf, k = k, high = high, at = cf * V3.new(0, high * 0.86, 0), way = turned(head, up), root = head * napStand(at, outward), mine = mine, top = top }
	end
	return all
end
""" % (re.sub(r"--.*", "", block("THINGS")), re.sub(r"V\(([^)]*)\)", r"{ \1 }", block("SEATS")))

AIM = """
			if g.nap then
				local eyeCF, middle = camera.CFrame, view.headPosition()
				local tall = math.tan(math.rad(camera.FieldOfView) / 2) * 3.4
				if g.nap == "pull" then
					local spot = napPlaces(pl.nap, seat * h1.head)[pl.nap.pick]
					local tips, rot3 = spot.at + spot.way * (if pl.nap.p > 0 then 0 else 0.35), CF.lookAlong(V3.zero, -spot.way, -eyeCF.LookVector)
					h.keep, h.overhead = 0, 1
					target = CF.new(tips - (rot3 * ((Hands.workOffset(h, "IndexTip") + Hands.workOffset(h, "ThumbTip")) / 2))) * rot3
					shoulder = Hands.overhead(eye, g.left, middle)
				else
					local x = (if g.left then -1 else 1) * math.min(tall * pl.size[1] / pl.size[2] * 0.74, tall * 1.5)
					local rot3 = CF.lookAlong(V3.zero, eyeCF.LookVector, -eyeCF.UpVector)
					h.keep = 0
					target = CF.new(eyeCF * V3.new(x, -0.66 * tall, -3.4) - (rot3 * Hands.workOffset(h, "PalmContact"))) * rot3
				end
			elseif g.parked or g.fringe then"""
DRAW = """
	if pl.nap then
		local s, strand = pl.nap, MD.decode(data("GumStrand"))
		local all = {}
		for _, t in strand.tris do table.insert(all, t) end
		for i, spot in napPlaces(s, seat * h1.head) do
			napDraw(out, spot.kind, home * spot.cf, spot.k)
			if spot.mine > 0 then
				for j, x in { -0.4, -0.2, 0, 0.2, 0.4 } do
					local z = -0.3 + math.abs(x) * 0.5
					local a, b = spot.root * V3.new(x * 1.2, -0.1, z), spot.cf * V3.new(x * 0.7, spot.high * (0.62 - 0.05 * j % 0.1), z)
					local to = home * napStand(a, b - a)
					local P, N, C = {}, {}, {}
					local w, c = 0.13 - 0.05 * s.p, C3.fromRGB(table.unpack(pl.tint)):Lerp(C3.fromRGB(255, 92, 84), s.p * 0.5)
					for v, q in strand.positions do P[v], N[v], C[v] = to * V3.new(q.X * w, q.Y * (b - a).Magnitude, q.Z * w), turned(to, strand.normals[v]), c end
					table.insert(out, { P = P, N = N, C = C, T = all, parts = {}, see = 1 })
				end
			end
			print(string.format("slot %d, hair %.2f", i, spot.top))
		end
		local total, kinds = 0, {}
		for n = 1, s.pile do
			kinds[n] = napKind(math.min(4, 1 + (n - 1) // 3), n)
			total += kinds[n].high * kinds[n].k * 0.42
		end
		local tall = math.tan(math.rad(camera.FieldOfView) / 2) * 3.4
		local squash, up = math.min(1, 1.15 * tall / math.max(total, 1e-3)), 0
		local palm = Hands.palmPosition(list[2])
		local base = CF.new(palm) * (camera.CFrame - camera.CFrame.Position)
		for n, kind in kinds do
			napDraw(out, kind, home * base * CF.new(0, up, 0) * CF.Angles(0, math.pi + n * 0.7, 0), kind.k * 0.42 * (0.6 + 0.4 * squash))
			up += kind.high * kind.k * 0.42 * squash * 0.92
		end
		local function at(name, p)
			local q = camera.CFrame:Inverse() * p
			local t = math.tan(math.rad(camera.FieldOfView) / 2)
			print(string.format("%s %.0f%% of the width, %.0f%% of the height", name, 50 + 50 * q.X / -q.Z / t * pl.size[2] / pl.size[1], 50 - 50 * q.Y / -q.Z / t))
		end
		local middle, right = view.headPosition(), camera.CFrame.RightVector
		at("middle", middle) at("cheek", middle + right * 1.5) at("chin", seat * V3.new(0, 2, -0.9)) at("top", napPlaces(s, seat * h1.head)[2].cf * V3.new(0, napPlaces(s, seat * h1.head)[2].high, 0))
	end
	local eye = home * camera.CFrame
"""


def edit(src):
    src = rh.edit(src)
    for a, b in (("	DEFS.clippers.build(nil)\n", "	if not DEFS.clippers then return {}, CF.identity end\n	DEFS.clippers.build(nil)\n"),  # (a mesh by now, and not in this picture)
                 ("\n			if g.parked or g.fringe then", AIM), ("\n	local eye = home * camera.CFrame\n", DRAW),
                 ("		if pl.field then", "		if pl.nap then CameraRig.setHeight(0.3) CameraRig.setZoom(seat * (HEAD + V3.new(0, 2.55, 0)), 0.45, nil, true) elseif pl.field then"),
                 ("local function playing(s)", SETUP + "local function playing(s)")):
        assert src.count(a) == 1, a
        src = src.replace(a, b)
    return src


def main():
    names = [n for n in MOMENTS if n in sys.argv[1:]] or list(MOMENTS)
    os.makedirs(rl.OUT, exist_ok=True)
    for n in names:
        MOMENTS[n]["play"]["tint"] = MOMENTS[n]["customers"][0]["hair"]
    run = subprocess.run

    def told(*a, **k):          # the numbers the scenes print on the way
        r = run(*a, **k)
        print("\n".join(l for l in (r.stdout or "").splitlines() if not l.startswith("JSON"))[:4000])
        return r
    rl.subprocess.run = told
    text = rl.dump(names, ("Hands", "CameraRig", "PoreStream", "ToolDefs", "ToolModels", "Grip", "Input"), edit, ("customers", "gloves", "play"))
    rl.subprocess.run = run
    with open(os.path.join(rl.OUT, "launch.json"), "w") as f:
        f.write(text)
    r = run([rl.BLENDER, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__), "--", *names], capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])
    from PIL import Image, ImageDraw, ImageFont
    font, W, H, cols = ImageFont.truetype("arialbd.ttf", 20), 800, 482, 2
    big = Image.new("RGB", (cols * W, -(-len(names) // cols) * H), (247, 244, 236))
    d = ImageDraw.Draw(big)
    for i, n in enumerate(names):
        x, y = i % cols * W, i // cols * H
        im = Image.open(os.path.join(rl.OUT, "launch_%s.png" % n)).convert("RGB")
        im.thumbnail((W - 8, H - 32), Image.LANCZOS)
        big.paste(im, (x, y))
        d.text((x + 4, y + H - 28), rl.SCENES[n]["title"], (42, 33, 64), font)
    out = os.path.join(rl.OUT, "nap_raid.jpg")
    big.save(out, quality=88)
    print(out, big.size)


if __name__ == "__main__":
    try:
        import bpy
    except ImportError:
        main()
    else:
        rl.render([a for a in sys.argv[sys.argv.index("--") + 1:] if a in rl.SCENES], True)
