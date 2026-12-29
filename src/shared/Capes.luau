-- Capes: what goes round the customer's neck, cheapest first, as data only. The cloth is modelled (meshes/CapeData, one tag per
-- shape); the pattern is painted here into a small image: u runs round the neck (0.5 = front), v from the neck down to the hem.
-- The last tenth of v is a strip of 8 plain colours for the solid pieces: peg, spring or popper, neck band, hem roll, gold, gem.
-- client/Body.luau wears it, tools/blender/render_body.py draws the same pixels. Prices and tips: Config.GEAR.
local Capes = {}

Capes.ORDER = { "towel", "cotton", "striped", "silk", "gold" }
Capes.DEFAULT = "towel"
Capes.WIDTH, Capes.HEIGHT = 256, 128

local C = Color3.fromRGB
local CLOTH = 0.88 -- the cloth's share of v (build_body.py CLOTH_V)
local floor, sin, abs, pi = math.floor, math.sin, math.abs, math.pi
local CREAM, TEAL, BRASS = C(255, 235, 204), C(46, 157, 157), C(255, 196, 89)
local NAVY, RED, WINE = C(48, 57, 85), C(212, 55, 59), C(173, 37, 56)

-- Stagger diamonds on alternate rows. Feather the outline over about a texel.
local function damask(u, h, ground, light)
	local r = h * 5
	local d = abs((u * 16 + 0.5 * (floor(r) % 2)) % 1 - 0.5) * 1.35 + abs(r % 1 - 0.5)
	local c = ground:Lerp(light, math.clamp((0.35 - d) * 16, 0, 1))
	return c:Lerp(CREAM, 0.044 * (1 + sin(u * 20 * pi + h * 1.4)))
end

local PAINT = {
	towel = function(u, h, x, y)
		local band = (h > 0.71 and h < 0.774) or (h > 0.82 and h < 0.875)
		local c = if band then CREAM:Lerp(TEAL, math.clamp(1.5 - abs(u - 0.5) * 3, 0.55, 1)) else CREAM
		return c:Lerp(C(186, 149, 108), (sin(x * 27 + y * 19) + 1) * 0.03)
	end,
	cotton = function(u, h)
		local tape = abs(u - 0.545 - 0.047 * h)
		return if h > 0.964 or tape < 0.007 then CREAM else C(33, 160, 120)
	end,
	striped = function(u, h)
		-- Two-texel minimum on the red pinstripe, one per two navy stripes.
		if h > 0.951 or abs((u * 16) % 1 - 0.5) < 0.085 then
			return NAVY
		end
		return if abs((u * 8) % 1 - 0.5) < 0.035 then RED else C(255, 230, 199)
	end,
	silk = function(u, h)
		return if h > 0.97 then BRASS else damask(u, h, C(201, 43, 69), C(235, 82, 99))
	end,
	gold = function(u, h)
		if h < 0.36 then
			return C(255, 232, 202)
		end
		return if h < 0.41 or h > 0.964 then WINE else damask(u, h, C(245, 180, 53), C(255, 216, 115))
	end,
}

-- shape = CapeData tags. Strip holds the colours of the fastenings and binding.
Capes.BY_ID = {
	towel = { shape = { towel = true }, material = "Fabric", strip = { C(220, 139, 57), C(148, 93, 51), TEAL } },
	cotton = { shape = { cape = true }, material = "Fabric", strip = { CREAM, C(255, 191, 51), CREAM } },
	striped = { shape = { cape = true }, material = "Fabric", strip = { CREAM, RED, NAVY } },
	silk = { shape = { robe = true }, material = "SmoothPlastic", shine = 0.025, strip = { BRASS, BRASS, BRASS } },
	gold = { shape = { robe = true, mantle = true, regal = true }, material = "SmoothPlastic", shine = 0.035, strip = { BRASS, BRASS, WINE, WINE, BRASS } },
}

-- Unknown or missing id = the towel.
function Capes.get(id: string?): string
	return if id and Capes.BY_ID[id] then id else Capes.DEFAULT
end

-- RGBA rows, WIDTH x HEIGHT.
function Capes.pixels(id: string): buffer
	local w, h = Capes.WIDTH, Capes.HEIGHT
	local px, paint, strip = buffer.create(w * h * 4), PAINT[id], Capes.BY_ID[id].strip
	for y = 0, h - 1 do
		local v = (y + 0.5) / h
		for x = 0, w - 1 do
			local c = if v > (1 + CLOTH) / 2 - 0.03 then strip[x * 8 // w + 1] or strip[1] else paint((x + 0.5) / w, math.min(v / CLOTH, 1), x, y)
			local at = (y * w + x) * 4
			buffer.writeu8(px, at, math.round(c.R * 255))
			buffer.writeu8(px, at + 1, math.round(c.G * 255))
			buffer.writeu8(px, at + 2, math.round(c.B * 255))
			buffer.writeu8(px, at + 3, 255)
		end
	end
	return px
end

function Capes.selfTest()
	assert(#Capes.ORDER == 5 and Capes.get(nil) == "towel" and Capes.get("nope") == "towel" and Capes.get("silk") == "silk", "ids")
	local data = require(script.Parent:WaitForChild("meshes"):WaitForChild("CapeData"))
	local tags = {}
	for _, t in data.tags do
		tags[t] = true
	end
	for _, id in Capes.ORDER do
		for tag in Capes.BY_ID[id].shape do
			assert(tags[tag], id .. " wears a shape the mesh does not have: " .. tag)
		end
		assert(buffer.len(Capes.pixels(id)) == Capes.WIDTH * Capes.HEIGHT * 4, "pixels")
	end
	return true
end

return Capes
