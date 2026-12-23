-- Looks: every per-customer trait (face morphs, hairstyle, facial hair, accessories, shirt pattern) picked
-- deterministically from the order seed. Pure; the server uses startHair (bald cells are authoritative state),
-- the client draws the rest (Variety, Accessories, Hair). Sheet: design/png/05_variety.png.
local Looks = {}

local C = Color3.fromRGB

Looks.HAIR = { "classic", "long", "curly", "spiky", "crown", "horseshoe", "rattail", "mullet", "quiff", "bowl" }
local HAIR_W = { classic = 3, long = 2, curly = 2, spiky = 2, crown = 1.2, horseshoe = 1, rattail = 1, mullet = 1.2, quiff = 1.5, bowl = 1.2 }
-- Hats only on styles whose hair lies flat enough to sit under one.
local HAT_OK = { classic = true, long = true, bowl = true, crown = true, horseshoe = true, mullet = true, rattail = true }
local BEARDS = { "moustache", "handlebar", "goatee", "full", "chinstrap", "stubble" }
local PATTERNS = { "solid", "solid", "stripes", "pinstripe", "dots", "plaid", "hawaiian", "zigzag" }
local SECOND = { C(255, 255, 255), C(255, 216, 74), C(43, 43, 51), C(255, 100, 190), C(90, 140, 255), C(30, 80, 45), C(194, 59, 59) }
local FRAMES = { C(31, 26, 51), C(226, 70, 60), C(120, 70, 35), C(230, 180, 40), C(60, 120, 220) }
local GEMS = { C(230, 180, 40), C(127, 216, 255), C(255, 100, 190), C(240, 240, 250), C(110, 225, 170) }
local HATS = { C(226, 70, 60), C(61, 123, 224), C(43, 43, 51), C(232, 198, 106), C(90, 200, 140), C(150, 110, 255) }
local DYES = { C(255, 100, 190), C(90, 140, 255), C(255, 216, 74), C(110, 225, 170) }

local cache = setmetatable({}, { __mode = "v" })

local function pick(r: Random, list)
	return list[r:NextInteger(1, #list)]
end

local function weighted(r: Random, list, w)
	local total = 0
	for _, k in list do
		total += w[k]
	end
	local x = r:NextNumber() * total
	for _, k in list do
		x -= w[k]
		if x <= 0 then
			return k
		end
	end
	return list[1]
end

-- Fields are drawn in a fixed order: append new traits at the end so old seeds keep their faces.
function Looks.get(seed: number)
	seed = tonumber(seed) or 1
	local hit = cache[seed]
	if hit then
		return hit
	end
	-- own stream (never disturbs State/Orders draws); the hash spreads neighbouring seeds for LCG-like RNGs
	local r = Random.new((seed * 40503 + 7919) % 2147483647)
	local function n(a, b)
		return r:NextNumber(a, b)
	end
	local function chance(p)
		return r:NextNumber() < p
	end
	local hair = weighted(r, Looks.HAIR, HAIR_W)
	local t = {
		hair = hair,
		face = { jaw = n(-0.18, 0.22), forehead = n(-0.12, 0.15), chinDrop = n(0, 1) ^ 2 * 0.14, chinJut = n(-0.04, 0.1),
			cheek = if chance(0.35) then n(0.03, 0.1) else 0 },
		nose = { size = 0.8 + n(0, 1) ^ 1.6 * 0.8, width = n(0.85, 1.4), len = n(0, 0.18), droop = n(0, 0.04) },
		eyes = { size = n(0.88, 1.18), spacing = n(-0.03, 0.04) },
		ears = { size = n(0.8, 1.45), out = if chance(0.3) then n(10, 24) else n(0, 6) },
		mouth = n(0.93, 1.1),
		body = { shoulders = n(0.88, 1.15), belly = if chance(0.3) then n(0.04, 0.15) else 0 },
		brows = { thick = n(0.6, 1.9), len = n(0.85, 1.25), tilt = n(-18, 18), arch = n(0, 0.05), raise = n(-0.02, 0.05), uni = chance(0.08) },
		beard = if chance(0.45) then pick(r, BEARDS) else nil,
		glasses = if chance(0.3) then { kind = pick(r, { "round", "square", "shades" }), color = pick(r, FRAMES) } else nil,
		earrings = if chance(0.28) then { kind = pick(r, { "studs", "drops" }), color = pick(r, GEMS) } else nil,
		hat = nil,
		shirt = { pattern = pick(r, PATTERNS), color2 = pick(r, SECOND) },
		tips = nil,
	}
	local hatRoll, hatKind, hatColor = r:NextNumber(), pick(r, { "beanie", "cap", "tophat", "bucket" }), pick(r, HATS)
	if HAT_OK[hair] and hatRoll < 0.3 then
		t.hat = { kind = hatKind, color = hatColor }
	end
	local dyeRoll, dye = r:NextNumber(), pick(r, DYES)
	if (hair == "spiky" or hair == "rattail" or hair == "mullet" or hair == "quiff") and dyeRoll < 0.35 then
		t.tips = dye
	end
	cache[seed] = t
	return t
end

local CROWN = Vector3.new(0, 0.8, 0.6).Unit

-- Per scalp cell of `style` from the bind-pose normal (customer faces -Z):
-- bald, S (visual length at hair = 1, >= 0.72 so short cuts look identical across styles), stiff 0..1
-- (1 = no droop), curl 0..1, lift 0..1 (1 = grows along the normal), comb (direction or nil = default).
function Looks.hairCell(style: string, _pos: Vector3, nrm: Vector3)
	local top, front, back, side = nrm.Y, -nrm.Z, nrm.Z, math.abs(nrm.X)
	if style == "long" then
		local fringe = front > 0.15 and top < 0.8
		return false, if fringe then 1.15 elseif top > 0.6 then 1.4 else 2.1, 0, 0, if fringe then 0.45 else 0.25,
			Vector3.new(if nrm.X < 0 then -0.45 else 0.45, -1, 0.35)
	elseif style == "curly" then
		return false, 1.5, 0.7, 1, 0.9, nil
	elseif style == "spiky" then
		return false, 1.25, 1, 0, 1, nil
	elseif style == "crown" then
		return nrm:Dot(CROWN) > 0.9, 1, 0, 0, 0.55, nil
	elseif style == "horseshoe" then
		return top > 0.5 or (front > 0.3 and top > 0.1), 1.1, 0, 0, 0.4, nil
	elseif style == "rattail" then
		if back > 0.5 and top < 0.1 and side < 0.2 then
			return false, 4, 0.15, 0, 0.2, Vector3.new(0, -1, 0.4)
		end
		return false, 0.75, 0.4, 0, 0.55, nil
	elseif style == "mullet" then
		if back > 0.3 and top < 0.55 then
			return false, 2.3, 0, 0, 0.2, Vector3.new(0, -1, 0.3)
		end
		return false, 0.8, 0.5, 0, 0.55, nil
	elseif style == "quiff" then
		if front > 0.1 and top > 0.35 then
			return false, 2, 0.9, 0.3, 0.8, Vector3.new(0, 0.7, 0.7)
		end
		return false, 0.8, 0.4, 0, 0.5, nil
	elseif style == "bowl" then
		return false, if front > 0.2 then 0.75 else 1.25, 0.1, 0, 0.3, Vector3.new(0, -1, -0.2)
	end
	return false, 1, 0, 0, 0.55, nil -- classic (the original look)
end

-- Starting hair per scalp cell: 1 = full length, 0 = bald (never grows; excluded from haircut scoring).
function Looks.startHair(head, scalp: { number }, seed: number): { number }
	local style = Looks.get(seed).hair
	local out = table.create(#scalp, 1)
	for c, v in scalp do
		if Looks.hairCell(style, head.positions[v], head.normals[v]) then
			out[c] = 0
		end
	end
	return out
end

function Looks.selfTest()
	local a, b = Looks.get(12345), Looks.get(12345)
	assert(a == b and a.hair == Looks.get(12345).hair, "same seed, same look")
	local seen = {}
	for s = 1, 400 do
		local t = Looks.get(s)
		seen[t.hair] = true
		assert(not (t.hat and (t.hair == "spiky" or t.hair == "curly" or t.hair == "quiff")), "no hats on tall hair")
	end
	for _, style in Looks.HAIR do
		assert(seen[style], "style never picked: " .. style)
		local bald, n = 0, 0
		for i = 0, 199 do -- normals spread over a sphere
			local y = 1 - 2 * (i + 0.5) / 200
			local r, a = math.sqrt(1 - y * y), i * 2.39996
			local isBald, S = Looks.hairCell(style, Vector3.zero, Vector3.new(r * math.cos(a), y, r * math.sin(a)))
			bald += if isBald then 1 else 0
			n += 1
			assert(S >= 0.72, "short cuts must look the same in every style")
		end
		assert(bald / n < 0.5, "too bald: " .. style)
	end
	return true
end

return Looks
