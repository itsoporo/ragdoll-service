-- Faces: who a customer is, from the neck up. Pure. Sheet: design/png/12_faces.png (tools/blender/render_faces.py).
--   Faces.traits(looks, look, name) -> a copy of the Shared.Looks traits with a face picked for this person: woman, age 0..1,
--     face/eyes/ears/mouth/brows (Variety's morph ranges), nose and shape (Faces.warp), marks, freckles and lipTone (paint).
--     Picked from the name and the skin, hair and eye colours, which regulars and helmet grudges keep, so a returning
--     customer has the same face on every client. Own generator: the same person here, in the sheet and in the tests.
--   Faces.hair(looks, look, name) -> the starting hairstyle: the seed's, but women do not go bald. The server grows it too.
--   Faces.warp(traits) -> function(p, tag) -> p on the BASE head, run before Variety's own map.
--   Faces.near / Faces.tint -> the painted marks, in base-head space.
-- Nothing here knows a vertex index: features are found by position (and tag for the loose shells), so HeadData can be rebuilt.
local Faces = {}

local clamp, exp, sqrt, abs, min, max, rad = math.clamp, math.exp, math.sqrt, math.abs, math.min, math.max, math.rad
local sin, cos = math.sin, math.cos
local V = Vector3.new

local function smooth(e0: number, e1: number, x: number): number
	local t = clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function bell(x: number, c: number, s: number): number
	local d = (x - c) / s
	return exp(-d * d)
end

-- First word of the name found here decides; anyone else goes by the beard, then by chance.
local WOMAN = {}
for word in string.gmatch("Granny Madame Gertrude Mabel Priya Dolores Esperanza Yuki Beatrix Wanda Marisol Penelope Tilly Ingrid Sunny Agnes Lulu", "%a+") do
	WOMAN[word] = true
end
for word in string.gmatch("Sir Professor Stranger Kevin Brick Bartholomew Ziggy Thaddeus Ollie Kwame Rufus Fitz Lorenzo Desmond Clyde Ignatius Boris Mortimer Hector Percival", "%a+") do
	WOMAN[word] = false
end

-- Archetypes; missing fields are 0 (or the default in `traits`). m / w = how often a man / a woman gets it.
-- Head: studs the sides move out at the temples, cheekbones and jaw; corner = jaw angle, long = lower face, crown = skull height.
local HEADS = {
	{ m = 2, w = 2, cheek = 0.06, jaw = 0.05, long = -0.05, chinW = 0.15, puff = 0.08 }, -- round
	{ m = 1, w = 3, jaw = -0.06, long = 0.04, chinW = -0.15, crown = 0.05 }, -- oval
	{ m = 3, w = 0.6, jaw = 0.1, corner = 0.12, temple = 0.03, chinW = 0.4, long = -0.02 }, -- square
	{ m = 0.6, w = 2.5, temple = 0.08, cheek = 0.05, jaw = -0.16, chinW = -0.35 }, -- heart
	{ m = 2, w = 1.2, long = 0.13, cheek = -0.07, jaw = -0.05, temple = -0.06, crown = 0.12, gaunt = 0.03 }, -- long
	{ m = 1, w = 1.5, cheek = 0.1, bone = 0.05, temple = -0.07, jaw = -0.13, chinW = -0.25, gaunt = 0.04 }, -- diamond
	{ m = 2, w = 1.2, jaw = 0.17, cheek = 0.05, temple = -0.09, jowl = 0.05, neck = 0.22, chinW = 0.1, puff = 0.05 }, -- pear
	{ m = 1.2, w = 0.8, crown = 0.2, temple = 0.09, jaw = -0.12, chinW = -0.2, long = -0.04 }, -- egg
	{ m = 2, w = 0.3, jaw = 0.05, corner = 0.08, chinW = 0.55, chinDrop = 0.07, jut = 0.12, gaunt = 0.03, long = 0.04 }, -- lantern jaw
}
-- size = all of it; wide / fwd = width factor / studs forward at the root, the bridge, the ball and the base (NOSE_Y below);
-- deep = how far it sticks out, tall = height, turn = tip up (+) or down, drop = tip lower, tip = narrower point,
-- flare = nostrils, lump = knobbly, crook = bent to one side (else now and then a little)
local NOSES = {
	{ name = "button", m = 1, w = 3, wide = { 0.7, 0.75, 0.8, 0.8 }, fwd = { 0, -0.02, 0, 0 }, deep = 0.75, tall = 0.9, turn = 0.2 },
	{ name = "tiny", m = 0.7, w = 2, wide = { 0.4, 0.4, 0.45, 0.5 }, fwd = { -0.02, -0.04, 0, 0 }, deep = 0.45, tall = 0.6, turn = 0.1 },
	{ name = "ball", m = 1.5, w = 1, wide = { 0.8, 0.85, 1.15, 1.05 }, fwd = { 0, 0, 0.02, 0 } },
	{ name = "clown", m = 1.2, w = 0.4, wide = { 0.7, 0.9, 1.6, 1.45 }, fwd = { 0, 0, 0.05, 0.02 }, deep = 1.5, tall = 1.25 },
	{ name = "potato", m = 1.5, w = 0.5, wide = { 1.1, 1.45, 1.6, 1.75 }, fwd = { 0.02, 0.08, 0.05, 0.02 }, deep = 1.05, drop = 0.02, lump = 0.045, flare = 0.03, tip = -0.25 },
	{ name = "long", m = 1.5, w = 0.8, wide = { 0.7, 0.7, 0.7, 0.7 }, fwd = { 0.08, 0.14, 0.14, 0.02 }, deep = 1.05, tall = 1.15, turn = -0.3, drop = 0.2 },
	{ name = "hook", m = 1.5, w = 0.8, wide = { 0.7, 0.75, 0.75, 0.95 }, fwd = { 0.14, 0.27, 0.12, 0 }, deep = 1, turn = -0.3, drop = 0.16, tip = 0.4 },
	{ name = "roman", m = 1.8, w = 1, wide = { 1.3, 1.15, 0.8, 1 }, fwd = { 0.26, 0.18, 0.07, 0 }, deep = 0.95, turn = -0.1, tip = 0.1 },
	{ name = "wide", m = 1.5, w = 1.5, wide = { 1.0, 1.2, 1.55, 1.8 }, fwd = { 0, 0, -0.03, 0 }, deep = 0.65, flare = 0.06 },
	{ name = "ski jump", m = 0.6, w = 2, wide = { 0.6, 0.6, 0.65, 0.8 }, fwd = { 0, -0.03, 0.1, 0.04 }, deep = 1.1, turn = 0.55, tip = 0.3 },
	{ name = "upturned", m = 1, w = 1.5, wide = { 0.8, 0.85, 1.2, 1.4 }, fwd = { 0, -0.04, -0.03, 0.06 }, deep = 0.9, tall = 0.95, turn = 0.64, flare = 0.03 },
	{ name = "triangle", m = 1.5, w = 1, wide = { 0.4, 0.5, 1.05, 1.75 }, fwd = { 0.08, 0.12, 0.07, 0 }, deep = 1, flare = 0.04 },
	{ name = "pointy", m = 0.8, w = 0.8, wide = { 0.7, 0.8, 0.95, 0.95 }, fwd = { 0, 0.02, 0.06, 0 }, deep = 2.2, turn = -0.05, tip = 0.75 },
	{ name = "broken", m = 1.2, w = 0.2, wide = { 1, 1.4, 1, 1.25 }, fwd = { 0.06, 0.13, 0, 0 }, deep = 0.9, crook = 0.1 },
}
Faces.NOSES = NOSES -- the sheets draw one of each
-- hood / low = degrees the upper lid comes down / the lower one up, tilt = slant of the upper lid, + = outer corner up, iris = iris scale
local EYES = {
	{ m = 1, w = 2.5, size = 1.2, iris = 1.18 }, -- big
	{ m = 2, w = 1.5, size = 1.02, hood = 4 }, -- round
	{ m = 2, w = 0.7, size = 0.8, hood = 5, iris = 1.1 }, -- beady
	{ m = 2, w = 0.8, size = 1.04, hood = 20, tilt = -3 }, -- heavy lids
	{ m = 1, w = 2.5, size = 1.03, hood = 13, low = 10, tilt = 11, iris = 1.1 }, -- almond
	{ m = 1.5, w = 1, size = 1.06, hood = 13, tilt = -13 }, -- sad
	{ m = 1.5, w = 1, size = 0.92, hood = 17, low = 15, tilt = 4 }, -- narrow
}
-- upper / lower = lip thickness, corner = up or down at the ends, bow = cupid's bow, pout = forward
local MOUTHS = {
	{ m = 2, w = 1, width = 1, upper = 0.9, lower = 1 },
	{ m = 1, w = 2.5, width = 0.96, upper = 1.35, lower = 1.45, bow = 0.02, pout = 0.03 }, -- full
	{ m = 2, w = 0.7, width = 1.04, upper = 0.5, lower = 0.6 }, -- thin
	{ m = 1.2, w = 1.2, width = 1.14, upper = 0.85, lower = 1.05, corner = 0.045 }, -- grin
	{ m = 0.6, w = 2, width = 0.8, upper = 1.2, lower = 1.25, bow = 0.025, pout = 0.02 }, -- rosebud
	{ m = 2, w = 0.8, width = 0.98, upper = 0.65, lower = 1.1, corner = -0.075 }, -- grump
	{ m = 1.5, w = 0.8, width = 0.92, upper = 0.7, lower = 1.5, pout = 0.05, corner = -0.02 }, -- lower lip out
}
-- What the eyebrow shells are shaped with (thick and len are factors, tilt degrees with + = cross, arch and raise studs).
local BROWS = {
	{ m = 2, w = 1.5, thick = 1, len = 1, arch = 0.02 },
	{ m = 2.5, w = 0.2, thick = 1.85, len = 1.18, arch = 0.01, raise = -0.02 }, -- bushy
	{ m = 0.2, w = 3, thick = 0.5, len = 1, arch = 0.075, tilt = 3, raise = 0.03 }, -- pencilled arch
	{ m = 1.5, w = 1, thick = 1.1, len = 1.1, tilt = 0, arch = -0.01, raise = -0.03 }, -- straight
	{ m = 1.5, w = 0.6, thick = 1.25, len = 1, tilt = 10, raise = -0.03 }, -- cross
	{ m = 1, w = 1, thick = 0.85, len = 0.85, tilt = -16, arch = 0.02, raise = 0.03 }, -- worried
	{ m = 0.8, w = 1, thick = 0.75, len = 0.68, arch = 0.03, raise = 0.04 }, -- short
}

local function rng(key: string)
	local s = 5381
	for i = 1, #key do
		s = (s * 33 + string.byte(key, i)) % 2147483646
	end
	s += 1
	local function n(a: number, b: number): number
		s = s * 48271 % 2147483647
		return a + (b - a) * (s - 1) / 2147483646
	end
	for _ = 1, 3 do -- similar names start close together
		n(0, 1)
	end
	return n
end

local function pick(n, list, woman: boolean)
	local key, total = if woman then "w" else "m", 0
	for _, e in list do
		total += e[key]
	end
	local x = n(0, total)
	for _, e in list do
		x -= e[key]
		if x <= 0 then
			return e
		end
	end
	return list[1]
end

-- Their generator, key and sex.
local function person(looks, look, name: string?)
	local key, woman = name or "", nil
	for word in string.gmatch(key, "%a+") do
		if woman == nil then
			woman = WOMAN[word]
		end
	end
	for _, field in { "skin", "hair", "eyes" } do
		local c = look and look[field]
		if c then
			key ..= string.format("|%d,%d,%d", c.R * 255 + 0.5, c.G * 255 + 0.5, c.B * 255 + 0.5)
		end
	end
	local n = rng(key)
	local coin = n(0, 1) < 0.5
	if woman == nil then
		woman = looks.beard == nil and coin
	end
	return n, key, woman
end

local INSTEAD = { crown = "long", horseshoe = "bowl" } -- both sit under a hat, like the styles they replace

function Faces.hair(looks, look, name: string?): string
	local _, _, woman = person(looks, look, name)
	return woman and INSTEAD[looks.hair] or looks.hair
end

function Faces.traits(looks, look, name: string?)
	local n, key, woman = person(looks, look, name)
	-- grey or white hair is an old face; nobody else gets past sixty
	local age, hair = n(0, 1) * 0.62, look and look.hair
	if string.find(key, "Granny", 1, true) then
		age = 1
	elseif hair and max(hair.R, hair.G, hair.B) - min(hair.R, hair.G, hair.B) < 0.08 and hair.G > 0.45 then
		age = n(0.75, 1)
	end
	local old = smooth(0.45, 1, age)

	local h, no, e, mo, b = pick(n, HEADS, woman), pick(n, NOSES, woman), pick(n, EYES, woman), pick(n, MOUTHS, woman), pick(n, BROWS, woman)
	local function of(from, field: string, jitter: number, default: number?): number
		return (from[field] or default or 0) + n(-jitter, jitter)
	end
	local jaw = of(h, "jaw", 0.025) - (if woman then 0.02 else 0)
	local t = table.clone(looks)
	t.woman, t.age = woman, age
	t.beard = if woman then nil else looks.beard
	t.hair = woman and INSTEAD[looks.hair] or looks.hair
	t.face = {
		jaw = jaw * 0.6, forehead = of(h, "temple", 0.02) * 0.6, cheek = max(0, of(h, "puff", 0.02) * (1 - 0.5 * old)),
		chinDrop = max(0, of(h, "chinDrop", 0.02)), chinJut = of(h, "jut", 0.02),
	}
	local size = n(0.92, 1.08) * (if woman then 0.92 else 1.04) * (1 + 0.1 * old)
	t.nose = {
		name = no.name, wide = {}, fwd = {}, deep = (no.deep or 1) * size, tall = (no.tall or 1) * (1 + (size - 1) * 0.5),
		turn = (no.turn or 0) + n(-0.05, 0.05) - 0.08 * old, drop = no.drop or 0, tip = no.tip or 0, flare = no.flare or 0, lump = no.lump or 0,
		crook = (no.crook or if n(0, 1) < 0.2 then 0.035 else 0) * (if n(0, 1) < 0.5 then -1 else 1),
	}
	for i = 1, 4 do
		t.nose.wide[i], t.nose.fwd[i] = no.wide[i] * size * n(0.95, 1.05), no.fwd[i] * size + n(-0.01, 0.01)
	end
	t.eyes = { size = clamp(of(e, "size", 0.04) * (if woman then 1.03 else 0.98), 0.76, 1.24), spacing = n(-0.035, 0.06) }
	t.eyes.spacing = max(t.eyes.spacing, (t.eyes.size - 1.05) * 0.2) -- big eyes keep clear of the nose
	t.ears = { size = n(0.75, 1.3) * (1 + 0.15 * old) * (if woman then 0.9 else 1), out = if n(0, 1) < 0.3 then n(10, 24) else n(0, 6) }
	t.mouth = of(mo, "width", 0.03)
	t.brows = {
		thick = clamp(of(b, "thick", 0.12) * (if woman then 0.85 else 1 + 0.25 * old), 0.4, 1.4), len = of(b, "len", 0.06),
		tilt = of(b, "tilt", 3), arch = of(b, "arch", 0.008), raise = clamp(of(b, "raise", 0.012), -0.03, 0.01) - 0.012, uni = not woman and n(0, 1) < 0.1,
	}
	local lips = 1 - 0.35 * old
	t.shape = {
		temple = t.face.forehead, cheek = of(h, "cheek", 0.02), jaw = jaw * 0.7, corner = of(h, "corner", 0.01) * (if woman then 0.5 else 1),
		chinW = of(h, "chinW", 0.06), long = of(h, "long", 0.02), crown = of(h, "crown", 0.03),
		gaunt = of(h, "gaunt", 0.01) + 0.035 * old * n(0.3, 1), bone = of(h, "bone", 0.01) + 0.02 * old, jowl = of(h, "jowl", 0.01) + 0.05 * old * n(0.4, 1),
		neck = of(h, "neck", 0.03) + (if woman then -0.12 else 0.04), ridge = if woman then 0 else n(0, 0.045), cleft = if not woman and n(0, 1) < 0.25 then 0.035 else 0,
		hood = clamp(of(e, "hood", 3) + 7 * old, 0, 26), low = clamp(of(e, "low", 1.5), 0, 17), tilt = of(e, "tilt", 2.5) - 4 * old, iris = of(e, "iris", 0.05, 1),
		eyeY = n(-0.035, 0.035), bags = 0.04 * smooth(0.35, 0.9, age) * n(0.3, 1), lash = if woman then n(0.05, 0.09) else 0,
		upper = of(mo, "upper", 0.07) * lips, lower = of(mo, "lower", 0.07) * lips, corner2 = of(mo, "corner", 0.012) - 0.015 * old, smirk = n(-0.4, 0.4),
		bow = mo.bow or 0, pout = mo.pout or 0, lipY = n(-0.035, 0.02), lobe = (if n(0, 1) < 0.35 then n(0.03, 0.1) else 0) + 0.06 * old,
	}
	local s, slack = t.shape, t.shape.hood + t.shape.low + 1 -- more slant than this and the closed eye would not cover a corner
	s.tilt = clamp(s.tilt * 1.6, -slack, slack)
	t.lipTone = if woman then n(0.5, 0.85) else n(0.3, 0.5) -- how far the lips are from the skin's own colour (Skin)
	t.freckles = if n(0, 1) < 0.28 * (1 - old) then n(0.6, 1.1) else 0

	-- marks = strokes {x1, y1, x2, y2, bend, width, strength, both sides?, brown?} seen from the front; a dot has no length
	local marks = {}
	local function mark(x1, y1, x2, y2, bend, w, k, both, brown)
		table.insert(marks, { x1, y1, x2, y2, bend, w, k, both, brown })
	end
	local function dot(x, y, r, k)
		mark(x, y, x, y, 0, r, k, false, true)
	end
	if woman and n(0, 1) < 0.25 then -- beauty spot
		dot((if n(0, 1) < 0.5 then -1 else 1) * n(0.4, 0.5), n(2.58, 2.68), 0.02, 0.8)
	end
	for _ = 1, if n(0, 1) < 0.3 then 1 + math.floor(n(0, 2.99)) else 0 do
		local s = if n(0, 1) < 0.5 then -1 else 1
		dot(s * n(0.36, 0.72), n(2.15, 2.7), n(0.016, 0.032), n(0.5, 0.8))
	end
	local lines = smooth(0.3, 0.9, age)
	if lines > 0.05 then
		local ey = t.shape.eyeY
		mark(0.25, 2.73, 0.52, 2.4, 0.05, 0.016, 0.42 * lines, true) -- nose to mouth
		mark(0.2, 2.77 + ey, 0.56, 2.79 + ey, -0.05, 0.014, 0.38 * lines, true) -- under the eyes
		if age > 0.5 then
			for i = -1, 1 do -- crow's feet
				mark(0.7, 3.04 + ey + 0.04 * i, 0.82, 3.04 + ey + 0.1 * i, 0, 0.011, 0.45 * lines, true)
			end
			mark(0.05, 3.36, 0.045, 3.5, 0, 0.013, 0.35 * lines, true) -- frown
			mark(-0.42, 3.66, 0.42, 3.66, 0.03, 0.013, 0.35 * lines)
		end
		if age > 0.7 then
			mark(0.47, 2.36, 0.44, 2.16, 0.02, 0.014, 0.4 * lines, true) -- mouth to chin
			mark(0.28, 2.71 + ey, 0.5, 2.72 + ey, -0.035, 0.012, 0.3 * lines, true)
			for _ = 1, 4 do
				local s = if n(0, 1) < 0.5 then -1 else 1
				dot(s * n(0.5, 0.8), n(2.5, 2.9), n(0.025, 0.045), 0.22) -- age spots
			end
		end
	end
	if t.shape.cleft > 0 then
		mark(0, 2.13, 0, 1.99, 0, 0.014, 0.4)
	end
	t.marks = marks
	return t
end

----------------------------------------------------------------------------------------------------
-- Shape. x is mirrored to the customer's left (+X) half as `ax`; landmarks are those of the base head (rig.json).

local EX, EY, EZ = 0.36, 3.06, -0.83 -- eye centre
local LID_EDGE = 48 -- degrees above and below the forward axis where the resting lids end
local NOSE_Y, FACE_Z = { 3.08, 2.95, 2.8, 2.64 }, -0.97 -- root, bridge, ball, base; the nose is what sticks out past FACE_Z
local EYE_TAGS = { eye = true, eyewhite = true, pupil = true }

function Faces.warp(t)
	local f, o = t.shape, t.nose
	-- How far a point of the nose moves. Its rim, the lip below and the eye sockets beside it stay put.
	local function nose(X: number, Y: number, Z: number, eye: number): (number, number, number)
		local rx, ry, rz = X / 0.34, (Y - 2.8) / 0.4, max(0, Z + 1.02) / 0.36
		local w = (1 - smooth(0.65, 1.1, sqrt(rx * rx + ry * ry + rz * rz))) * smooth(2.49, 2.6, Y) * smooth(0.27, 0.4, eye)
		local ax, s = abs(X), if X < 0 then -1 else 1
		-- a wide nose pushes the cheeks aside, less and less out to 0.6: ending it any sooner folded the skin
		local spread = min(ax, 0.2, max(0, 0.6 - ax) * 0.5) * smooth(2.46, 2.64, Y) * (1 - smooth(2.9, 3.12, Y)) * smooth(0.18, 0.5, eye) * smooth(-0.78, -0.92, Z)
		if w == 0 and spread == 0 then
			return 0, 0, 0
		end
		local wide, fwd, sum = 0, 0, 0
		for i, y in NOSE_Y do
			local k = bell(Y, y, 0.09) + 1e-6
			wide, fwd, sum = wide + o.wide[i] * k, fwd + o.fwd[i] * k, sum + k
		end
		wide, fwd = wide / sum, fwd / sum
		local out = max(0, FACE_Z - Z)
		local q = min(out / 0.3, 1) -- 0 at the face, 1 at the tip
		local ridge = bell(X, 0, 0.11) * smooth(2.78, 2.9, Y) -- the bridge hardly sticks out by itself
		fwd = fwd * (q + ridge * (1 - q)) + out * (o.deep - 1) + (if o.turn > 0 then o.turn else 0.3 * o.turn) * (2.85 - Y) * q
		local lump = o.lump * q * sin(X * 12 + 1) * sin(Y * 15)
		local dx = if wide > 1 then spread * (wide - 1) else w * ax * (wide - 1)
		dx += w * (o.flare * exp(-((ax - 0.15) ^ 2 + (Y - 2.66) ^ 2 + (Z + 1) ^ 2) / 0.011) * min(ax * 5, 1) - ax * wide * o.tip * q * q)
		local dy = w * ((Y - 2.64) * (o.tall - 1) * q + o.turn * out - o.drop * smooth(0.35, 1, q))
		return s * dx + w * (o.crook * bell(Y, 2.86, 0.13) * (q + ridge * (1 - q)) + lump),
			if dy > 0 then dy else dy * smooth(2.48, 2.92, Y), -- the underside stays over the lips: they are worked on
			-w * (fwd + lump)
	end
	-- Lids and eyeballs turn on their own sphere, so lids never cut into the eye and still close when their bone turns.
	local function shell(ex: number, ey: number, ez: number, tag: string): (number, number, number)
		local r = sqrt(ex * ex + ey * ey + ez * ez)
		if tag == "lid" then
			local a, flat = math.deg(math.atan2(ey, -ez)), sqrt(ey * ey + ez * ez)
			local upper = if a > 0 then a < 175 else a < -170 -- the last rows wrap round the back: upper's to -172, lower's to +177
			local b = math.deg(math.asin(clamp(ex / r, -1, 1))) -- across the lid, + = outer corner
			local turn = if upper then f.tilt * clamp(b / 60, -1, 1) - f.hood else f.low
			if a > 0 and f.lash > 0 then -- the edge flares into one solid lash, swept up at the outer corner (separate points looked torn)
				local out = f.lash * smooth(0.272, 0.28, r) * (1 - smooth(LID_EDGE + 0.5, LID_EDGE + 4.5, a)) * (0.15 + 1.0 * smooth(-30, 60, b) ^ 2)
				ex += ex / r * out
				flat += flat / r * out
				a += math.deg(out * 1.1)
			end
			a = rad(a + turn)
			return ex, flat * sin(a), -flat * cos(a)
		end
		local psi = math.acos(clamp(-ez / r, -1, 1))
		local side = sqrt(ex * ex + ey * ey)
		if side < 1e-6 then
			return ex, ey, ez
		end
		psi *= 1 + (f.iris - 1) * (1 - smooth(0.5, 1.1, psi))
		local k = r * sin(psi) / side
		return ex * k, ey * k, -r * cos(psi)
	end

	return function(p: Vector3, tag: string?): Vector3
		local X, Y, Z = p.X, p.Y, p.Z
		if Y < 1.5 or tag == "torso" or tag == "collar" then
			return p
		end
		local s = if X < 0 then -1 else 1
		local ax = X * s
		local ex, ey, ez = ax - EX, Y - EY, Z - EZ
		if tag == "lid" or EYE_TAGS[tag] then
			ex, ey, ez = shell(ex, ey, ez, tag :: string)
			return V((EX + ex) * s, EY + ey + f.eyeY, EZ + ez)
		end
		-- the socket moves with the eye; everything else fades out round it
		local eye = sqrt(ex * ex + ey * ey + ez * ez)
		local free = smooth(0.3, 0.55, eye)
		if free == 0 then
			return V(X, Y + f.eyeY, Z)
		end
		local dx, dy, dz = 0, 0, 0
		local off = min(ax * 5, 1) -- nothing sideways on the midline
		local function lump(x, y, z, r): number
			return exp(-((ax - x) ^ 2 + (Y - y) ^ 2 + (Z - z) ^ 2) / (r * r)) * off
		end
		local front = smooth(-0.2, -0.6, Z)

		-- skull and jaw: only the sides move, so the features keep their places
		local side = smooth(0.3, 0.8, ax)
		dx += side * (f.temple * bell(Y, 3.3, 0.3) + f.cheek * bell(Y, 2.75, 0.25) + f.jaw * bell(Y, 2.22, 0.28) * smooth(1.75, 2.05, Y))
		dy += f.crown * smooth(3.15, 3.95, Y) - f.long * smooth(2.95, 2.15, Y) * smooth(1.55, 2.0, Y)
		if Y < 3.1 then
			local g = f.corner * lump(0.68, 2.14, -0.2, 0.26)
			dx, dy = dx + g, dy - 0.3 * g
			dx += ax * f.chinW * bell(Y, 2.0, 0.2) * (1 - smooth(0.3, 0.7, ax)) * front
			g = f.gaunt * lump(0.68, 2.5, -0.55, 0.2)
			dx, dz = dx - g, dz + 0.6 * g
			g = f.bone * lump(0.62, 2.78, -0.62, 0.17)
			dx, dz = dx + 0.7 * g, dz - 0.7 * g
			g = f.jowl * lump(0.6, 2.14, -0.42, 0.2)
			dx, dy, dz = dx + 0.7 * g, dy - 0.7 * g, dz - 0.5 * g
			if f.cleft > 0 then
				dz += f.cleft * bell(ax, 0, 0.05) * bell(Y, 2.06, 0.08) * front
			end
		end
		if Y < 2.2 then
			local w = f.neck * smooth(1.52, 1.72, Y) * smooth(2.2, 1.95, Y) * (1 - smooth(0.45, 0.72, sqrt(X * X + (Z - 0.05) ^ 2)))
			dx += ax * w
			dz += (Z - 0.05) * w
		end
		dz -= f.ridge * bell(Y, 3.42, 0.1) * (1 - smooth(0.5, 0.75, ax)) * front
		if tag == "ear" then
			dy -= f.lobe * smooth(2.92, 2.74, Y)
		end

		if Z < -0.5 then
			-- bags under the eyes
			dz -= f.bags * bell(sqrt(ex * ex + ey * ey), 0.37, 0.055) * smooth(-0.1, -0.25, ey)
			-- mouth: d = height above the lip line, which smiles and wraps back with the face
			local d, zm = Y - 2.48 - 0.25 * X * X, Z - 0.55 * X * X
			if abs(d) < 0.6 and ax < 0.75 then
				dy += f.lipY * (1 - smooth(0.2, 0.42, abs(d))) * (1 - smooth(0.45, 0.7, ax)) * front
				dy += f.corner2 * (1 + f.smirk * s) * smooth(0.12, 0.42, ax) * (1 - smooth(0.46, 0.7, ax)) * bell(d, 0, 0.22) * front
				local lip = smooth(-0.85, -0.91, zm) * (1 - smooth(0.36, 0.5, ax)) -- in front of the teeth
				if lip > 0 then
					local k = (if d > 0 then f.upper else f.lower) - 1
					local grow = min(abs(d), 0.09) * k * (1 - smooth(0.09, 0.27, abs(d)))
					dy += lip * (if d > 0 then grow else -grow)
					dy += lip * f.bow * (bell(ax, 0.09, 0.05) - 0.9 * bell(ax, 0, 0.045)) * bell(d, 0.075, 0.04)
					dz -= lip * f.pout * bell(d, if f.lower > f.upper + 0.3 then -0.05 else 0, 0.1) * (1 - smooth(0.15, 0.42, ax))
				end
			end
		end
		local nx, ny, nz = 0, 0, 0
		if Z < -0.75 and tag ~= "brow" then
			nx, ny, nz = nose(X, Y, Z, eye)
		end
		return V((ax + dx * free) * s + nx, Y + dy * free + f.eyeY * (1 - free) + ny, Z + dz * free + nz)
	end
end

----------------------------------------------------------------------------------------------------
-- Paint

local function stroke(m, x: number, y: number): number -- distance to the mark's edge, in studs
	if m[8] then
		x = abs(x)
	end
	local x1, y1 = m[1], m[2]
	local ux, uy = m[3] - x1, m[4] - y1
	local l2 = ux * ux + uy * uy
	if l2 == 0 then
		return sqrt((x - x1) ^ 2 + (y - y1) ^ 2) - m[6]
	end
	local u = clamp(((x - x1) * ux + (y - y1) * uy) / l2, 0, 1)
	local lift = m[5] * 4 * u * (1 - u) / sqrt(l2)
	local px, py = x1 + ux * u - uy * lift, y1 + uy * u + ux * lift
	return sqrt((x - px) ^ 2 + (y - py) ^ 2) - m[6] * (0.35 + 2.6 * u * (1 - u)) -- tapers at both ends
end

-- Could a triangle with this corner carry paint? (cells are up to 0.11 apart)
function Faces.near(t, p: Vector3, tag: string): boolean
	if tag == "lid" then
		return true
	elseif p.Z > -0.25 or (tag ~= "face" and tag ~= "nose" and tag ~= "scalp") then
		return false
	end
	for _, m in t.marks do
		if stroke(m, p.X, p.Y) < 0.12 then
			return true
		end
	end
	return false
end

-- Colour at a point of the base head. The fourth result is true on the lash line, which eyeshadow must not tint.
function Faces.tint(t, p: Vector3, tag: string, r: number, g: number, b: number): (number, number, number, boolean)
	if tag == "lid" then
		local a = math.deg(math.atan2(p.Y - EY, EZ - p.Z))
		if a > 0 and a < LID_EDGE + (if t.woman then 7 else 3) then
			return 0.09, 0.06, 0.07, true
		end
		return r, g, b, false
	end
	for _, m in t.marks do
		local k = m[7] * smooth(0.006, -0.006, stroke(m, p.X, p.Y))
		if k > 0 then
			if m[9] then
				r, g, b = r + (0.2 - r) * k, g + (0.1 - g) * k, b + (0.07 - b) * k
			else -- a crease: the skin's own colour, deeper and warmer
				r, g, b = r * (1 - 0.55 * k), g * (1 - 0.75 * k), b * (1 - 0.8 * k)
			end
		end
	end
	return r, g, b, false
end

----------------------------------------------------------------------------------------------------

local MOST, MOST_NOSE = 0.3, 0.65 -- studs any point of the head, or of the nose, may move here

-- Checks one face on a decoded head (selfTest uses a grid, tools/analysis/selftest.luau the real HeadData).
function Faces.check(t, points: { Vector3 }, tags: { string }?)
	local warp = Faces.warp(t)
	for i, p in points do
		local tag = tags and tags[i]
		local q = warp(p, tag)
		local moved = (q - p).Magnitude
		assert(moved == moved and moved < (if p.Z < -0.75 and abs(p.X) < 0.61 and p.Y > 2.49 then MOST_NOSE else MOST), `face point {p} ({tag}) moved {moved}`)
		assert(tag or (warp(V(-p.X, p.Y, p.Z)) - q * V(-1, 1, 1)).Magnitude < 0.24, "a face is nearly symmetrical")
	end
end

function Faces.selfTest()
	local looks = { beard = "full", nose = {}, hair = "long" }
	local function look(i: number)
		return { skin = Color3.fromRGB(240, 195, 150), hair = if i % 4 == 0 then Color3.fromRGB(150, 150, 155) else Color3.fromRGB(90, 55, 30), eyes = Color3.fromRGB(60, i % 200, 200) }
	end
	local function flat(v): string
		if type(v) ~= "table" then
			assert(v == v and v ~= math.huge and v ~= -math.huge, "a trait is not a number")
			return tostring(v)
		end
		local keys, out = {}, {}
		for k in v do
			table.insert(keys, k)
		end
		table.sort(keys, function(x, y)
			return tostring(x) < tostring(y)
		end)
		for _, k in keys do
			table.insert(out, tostring(k) .. "=" .. flat(v[k]))
		end
		return table.concat(out, ";")
	end
	local grid = {}
	for x = -10, 10 do
		for y = 15, 41 do
			for z = -13, 11, 2 do
				table.insert(grid, V(x / 10, y / 10, z / 10))
			end
		end
	end
	local seen, women, oldest, noses, voices = {}, 0, 0, {}, {}
	for i = 1, 300 do
		local t = Faces.traits(looks, look(i), "Somebody " .. i)
		local id = flat(t)
		assert(id == flat(Faces.traits(looks, look(i), "Somebody " .. i)), "same person, same face")
		assert(not seen[id], "two people, two faces")
		seen[id] = true
		-- resting lids meet when they close (CustomerView: 78 degrees down, 17.6 up)
		assert(abs(t.shape.tilt) <= t.shape.hood + t.shape.low + 1.001 and t.shape.hood >= 0 and t.shape.low >= -1 and LID_EDGE * 2 - t.shape.hood - t.shape.low > 45, "eyes open and shut")
		noses[t.nose.name] = true
		assert(t.eyes.size >= 0.76 and t.eyes.size <= 1.24, "eye size in range")
		assert(t.brows.thick >= 0.4 and t.brows.thick <= 1.95 and t.shape.upper > 0.25 and t.shape.lower > 0.3, "brows and lips are there")
		oldest = max(oldest, t.age)
		if i % 15 == 0 then
			Faces.check(t, grid)
		end
		local plain = Faces.traits({ nose = {} }, look(i), "Somebody " .. i)
		women += if plain.woman then 1 else 0
		plain.body = { shoulders = 0.5, belly = 0.5 } -- beardless, so the nose and eyes pick the voice
		voices[(require(script.Parent.Looks).voice(plain))] = true
	end
	assert(women > 100 and women < 200, "as many women as men")
	assert(voices.nasal and voices.squeaky, "shaped faces still get voices")
	assert(oldest > 0.9, "old faces turn up")
	for _, no in NOSES do
		assert(noses[no.name], "nobody has the nose: " .. no.name)
	end
	assert(looks.beard == "full" and looks.shape == nil, "Looks' own table is left alone")
	assert(Faces.traits(looks, look(1), "Boris Pinecone").beard == "full" and Faces.traits(looks, look(1), "Agnes Pinecone").beard == nil, "beards")
	for _, bald in { "crown", "horseshoe" } do
		assert(Faces.hair({ hair = bald }, look(1), "Boris Pinecone") == bald and INSTEAD[Faces.hair({ hair = bald }, look(1), "Agnes Pinecone")] == nil, "women keep their hair")
		assert(Faces.traits({ hair = bald, nose = {} }, look(1), "Agnes").hair == Faces.hair({ hair = bald }, look(1), "Agnes"), "drawn as grown")
	end
	assert(Faces.traits(looks, look(1), "Granny Gertrude").age == 1, "Gertrude is ninety-one")
	return true
end

return Faces
