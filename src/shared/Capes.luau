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
local WHITE, GOLD, PALE, DEEP = C(250, 246, 238), C(236, 182, 58), C(255, 224, 134), C(176, 116, 28)

local function noise(x: number, y: number): number -- 0..1, fixed per texel
	local n = sin(x * 127.1 + y * 311.7) * 43758.5453
	return n - floor(n)
end

local function dim(c: Color3, k: number): Color3
	return Color3.new(math.min(c.R * k, 1), math.min(c.G * k, 1), math.min(c.B * k, 1))
end

-- A motif repeated `n` times round, `rows` times down, every other row shifted: offsets from its middle in motif widths.
local function motif(u: number, h: number, n: number, rows: number): (number, number)
	local r = h * rows
	local x = u * n + (floor(r) % 2) * 0.5
	return x - floor(x) - 0.5, r - floor(r) - 0.5
end

local function blossom(x: number, y: number): number -- < 1 inside a five-petal flower of size 1
	local a = math.atan2(y, x)
	return math.sqrt(x * x + y * y) / (0.72 + 0.28 * math.cos(a * 5))
end

-- u, h = place on the cloth, both 0..1; x, y = texel (for the weave)
local PAINT = {
	-- old bath towel: terry loops, two washed-out stripes, a coffee stain nobody mentions
	towel = function(u, h, x, y)
		local c = if (h > 0.72 and h < 0.78) or (h > 0.83 and h < 0.86) then C(150, 176, 186) else C(214, 208, 188)
		local dx, dy = (u - 0.56) * 9, (h - 0.5) * 3.4
		local d = math.sqrt(dx * dx + dy * dy)
		if d < 0.42 then
			c = c:Lerp(C(164, 128, 84), if d > 0.34 then 0.45 else 0.22)
		end
		return dim(c, 0.88 + noise(x, y) * 0.16)
	end,
	-- plain cape: one honest colour, white binding
	cotton = function(_, h, x, y)
		return dim(if h > 0.93 then WHITE else C(35, 181, 166), 0.95 + ((x + y) % 2) * 0.05)
	end,
	-- barber stripes with a navy hem
	striped = function(u, h)
		if h > 0.88 then
			return if h > 0.905 and h < 0.93 then WHITE else C(38, 58, 120)
		end
		local s = u * 22 % 1
		return if s < 0.5 then C(90, 140, 220) elseif s > 0.7 and s < 0.8 then C(214, 60, 66) else WHITE
	end,
	-- silk: long soft highlights, embroidered blossoms, gold piping
	silk = function(u, h)
		if (h > 0.86 and h < 0.885) or h > 0.965 then
			return GOLD
		end
		local c = dim(C(232, 122, 176), 0.95 + 0.13 * sin(u * 2 * pi * 9) + 0.05 * sin(u * 2 * pi * 23 + h * 5))
		if h > 0.885 then
			return dim(c, 0.8)
		end
		local x, y = motif(u, h, 14, 4)
		local b = blossom(x * 3.6, y * 2.6)
		if h > 0.12 and b < 1 then
			return if b < 0.28 then GOLD else c:Lerp(WHITE, 0.72)
		end
		return c
	end,
	-- cloth of gold: damask lattice, crimson border with gold lilies and pearls; the mantle on top is ermine
	gold = function(u, h, x, y)
		if h <= 0.4 then
			local mx, my = motif(u, h, 18, 11)
			local tail = my > -0.3 and my < 0.34 and abs(mx) < 0.05 + (my + 0.3) * 0.13
			return if h > 0.385 then GOLD elseif tail then C(44, 36, 42) else dim(WHITE, 0.93 + noise(x, y) * 0.07)
		end
		if h > 0.8 then
			if h < 0.82 or h > 0.965 then
				return PALE
			end
			local mx = (u * 26) % 1 - 0.5
			local my = (h - 0.892) / 0.07
			local lily = abs(mx) < 0.07 and abs(my) < 0.85 or abs(abs(mx) - 0.2 + my * my * 0.12) < 0.06 and my > -0.7 and my < 0.5 or abs(my - 0.35) < 0.12 and abs(mx) < 0.24
			return if lily then PALE elseif abs(abs(mx) - 0.5) < 0.05 and abs(my) < 0.2 then WHITE else C(150, 24, 48)
		end
		local mx, my = motif(u, h, 20, 7)
		local d = abs(mx) + abs(my)
		local c = if d > 0.44 and d < 0.52 then PALE elseif d < 0.13 then PALE elseif d < 0.3 and d > 0.2 then DEEP else GOLD
		return dim(c, 0.96 + 0.07 * sin(u * 2 * pi * 11))
	end,
}

-- shape = tags of CapeData to draw; strip = the 8 plain colours; shine = part reflectance
Capes.BY_ID = {
	towel = { shape = { towel = true }, material = "Fabric", strip = { C(214, 160, 96), C(150, 154, 160), C(198, 192, 172) } },
	cotton = { shape = { cape = true }, material = "Fabric", strip = { WHITE, WHITE, WHITE } },
	striped = { shape = { cape = true }, material = "Fabric", strip = { WHITE, C(214, 60, 66), C(38, 58, 120) } },
	silk = { shape = { robe = true }, material = "SmoothPlastic", shine = 0.06, strip = { GOLD, GOLD, GOLD } },
	gold = { shape = { robe = true, mantle = true, regal = true }, material = "SmoothPlastic", shine = 0.1, strip = { GOLD, GOLD, C(150, 24, 48), PALE, GOLD, C(214, 30, 70) } },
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
