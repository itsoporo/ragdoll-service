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

-- Bald patches of a style, from the bind-pose normal (customer faces -Z). The shapes of the hair itself live in client/Hair.
function Looks.bald(style: string, nrm: Vector3): boolean
	if style == "crown" then
		return nrm:Dot(CROWN) > 0.9
	elseif style == "horseshoe" then
		return nrm.Y > 0.5 or (nrm.Z < -0.3 and nrm.Y > 0.1)
	end
	return false
end

-- Starting hair per scalp cell: 1 = full length, 0 = bald (never grows; excluded from haircut scoring).
function Looks.startHair(head, scalp: { number }, style: string): { number }
	local out = table.create(#scalp, 1)
	for c, v in scalp do
		if Looks.bald(style, head.normals[v]) then
			out[c] = 0
		end
	end
	return out
end

-- How a customer sounds: big nose = nasal, big body or beard = gruff, else wide eyes = squeaky, small ones = bubbly.
-- -> voice set (Config.SFX "<voice>_<kind>"), playback speed (small bodies speak higher).
function Looks.voice(t): (string, number)
	local bulk = t.body.shoulders + t.body.belly
	-- a plain Looks nose has size/width; a Shared.Faces nose has four widths and a depth instead
	local no = t.nose
	local bigNose = if no.size then no.size * no.width > 1.35 else (no.wide[1] + no.wide[2] + no.wide[3] + no.wide[4]) / 4 * no.deep > 1.1
	local voice = if bigNose then "nasal"
		elseif bulk > 1.1 or (t.beard and t.beard ~= "stubble") then "gruff"
		elseif t.eyes.size > 1.03 then "squeaky"
		else "bubbly"
	return voice, math.clamp(1.54 - bulk * 0.5, 0.9, 1.1)
end

function Looks.selfTest()
	local a, b = Looks.get(12345), Looks.get(12345)
	assert(a == b and a.hair == Looks.get(12345).hair, "same seed, same look")
	local seen, voices = {}, {}
	for s = 1, 400 do
		local t = Looks.get(s)
		local voice, pitch = Looks.voice(t)
		voices[voice] = (voices[voice] or 0) + 1
		assert(pitch >= 0.9 and pitch <= 1.1, "voice pitch in range")
		seen[t.hair] = true
		assert(not (t.hat and (t.hair == "spiky" or t.hair == "curly" or t.hair == "quiff")), "no hats on tall hair")
	end
	for _, v in { "squeaky", "bubbly", "gruff", "nasal" } do
		assert((voices[v] or 0) >= 40, "voice too rare: " .. v)
	end
	for _, style in Looks.HAIR do
		assert(seen[style], "style never picked: " .. style)
		local bald, n = 0, 0
		for i = 0, 199 do -- normals spread over a sphere
			local y = 1 - 2 * (i + 0.5) / 200
			local r, a = math.sqrt(1 - y * y), i * 2.39996
			bald += if Looks.bald(style, Vector3.new(r * math.cos(a), y, r * math.sin(a))) then 1 else 0
			n += 1
		end
		assert(bald / n < 0.5, "too bald: " .. style)
	end
	return true
end

return Looks
