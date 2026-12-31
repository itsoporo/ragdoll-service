-- Wall of Fame / Wall of Shame: pure data, validation, and cover selection rules.
-- Tracks each save slot's best 5-star cover and worst 1-star disaster. Never grants rewards.
local CoverWall = {}

local MAX_STR = 32

local function finite(x): boolean
	return type(x) == "number" and x == x and math.abs(x) ~= math.huge
end

local function trimStr(s: any, fallback: string?): string?
	if type(s) ~= "string" then
		return fallback
	end
	local trimmed = string.gsub(s, "^%s*(.-)%s*$", "%1")
	if #trimmed == 0 then
		return fallback
	end
	return if #trimmed > MAX_STR then string.sub(trimmed, 1, MAX_STR) else trimmed
end

local function clampByte(v: any): number?
	if not finite(v) then
		return nil
	end
	return math.clamp(math.floor(v + 0.5), 0, 255)
end

local function cleanRgb(c: any): { number }?
	if typeof(c) == "Color3" then
		return {
			math.clamp(math.floor(c.R * 255 + 0.5), 0, 255),
			math.clamp(math.floor(c.G * 255 + 0.5), 0, 255),
			math.clamp(math.floor(c.B * 255 + 0.5), 0, 255),
		}
	end
	if type(c) ~= "table" then
		return nil
	end
	local r, g, b = clampByte(c[1]), clampByte(c[2]), clampByte(c[3])
	if not (r and g and b) then
		return nil
	end
	return { r, g, b }
end

local function cleanEntry(raw: any, wantStars: number)
	if type(raw) ~= "table" then
		return nil
	end
	if not finite(raw.total) or not finite(raw.stars) or math.floor(raw.stars + 0.5) ~= wantStars then
		return nil
	end
	local name = trimStr(raw.name)
	local style = trimStr(raw.style)
	local skin = cleanRgb(raw.skin)
	local hair = cleanRgb(raw.hair)
	local eyes = cleanRgb(raw.eyes)
	if not (name and style and skin and hair and eyes) then
		return nil
	end
	local vip = if finite(raw.vip) then math.floor(raw.vip) else nil
	local seed = if finite(raw.seed) then math.floor(raw.seed) else 0
	return {
		name = name,
		style = style,
		total = math.clamp(raw.total, 0, 100),
		stars = wantStars,
		vip = vip,
		skin = skin,
		hair = hair,
		eyes = eyes,
		seed = seed,
	}
end

local function styleOf(order): string
	if type(order) == "table" and type(order.services) == "table" then
		local first = order.services[1]
		if type(first) == "table" then
			return trimStr(first.label) or trimStr(first.style) or "Salon Visit"
		end
	end
	return "Salon Visit"
end

local function makeEntry(order, result, seed: number?)
	local look = type(order) == "table" and type(order.look) == "table" and order.look or nil
	local skin = (look and cleanRgb(look.skin)) or { 240, 195, 150 }
	local hair = (look and cleanRgb(look.hair)) or { 90, 55, 30 }
	local eyes = (look and cleanRgb(look.eyes)) or { 60, 120, 200 }
	local raw = {
		name = (type(order) == "table" and order.name) or result.name or "Guest",
		style = styleOf(order),
		total = result.total,
		stars = result.stars,
		vip = type(order) == "table" and order.vip or nil,
		skin = skin,
		hair = hair,
		eyes = eyes,
		seed = if finite(seed) then math.floor(seed :: number) else 0,
	}
	return cleanEntry(raw, result.stars)
end

-- Validates and sanitizes persisted cover data. Returns nil when empty or completely invalid.
function CoverWall.clean(raw: any)
	if type(raw) ~= "table" then
		return nil
	end
	local fame = cleanEntry(raw.fame, 5)
	local shame = cleanEntry(raw.shame, 1)
	if not fame and not shame then
		return nil
	end
	return { fame = fame, shame = shame }
end

-- Updates prof.covers from a finished customer. Returns true only if a cover slot changed.
-- Ties always keep the existing cover.
function CoverWall.record(prof, order, result, seed: number?): boolean
	if type(prof) ~= "table" or type(result) ~= "table" then
		return false
	end
	if not finite(result.stars) or not finite(result.total) then
		return false
	end
	local stars = math.floor(result.stars + 0.5)
	local total = math.clamp(result.total, 0, 100)
	local covers = prof.covers
	if stars == 5 then
		local cur = type(covers) == "table" and covers.fame or nil
		if not cur or total > cur.total then
			local entry = makeEntry(order, result, seed)
			if entry then
				prof.covers = if type(covers) == "table" then covers else {}
				prof.covers.fame = entry
				return true
			end
		end
	elseif stars == 1 then
		local cur = type(covers) == "table" and covers.shame or nil
		if not cur or total < cur.total then
			local entry = makeEntry(order, result, seed)
			if entry then
				prof.covers = if type(covers) == "table" then covers else {}
				prof.covers.shame = entry
				return true
			end
		end
	end
	return false
end

local function entryKey(e): string
	if type(e) ~= "table" then
		return "-"
	end
	local s, h, y = e.skin or {}, e.hair or {}, e.eyes or {}
	return string.format(
		"%s|%s|%.2f|%d|%s|%d,%d,%d|%d,%d,%d|%d,%d,%d|%d",
		tostring(e.name),
		tostring(e.style),
		tonumber(e.total) or 0,
		tonumber(e.stars) or 0,
		tostring(e.vip or ""),
		tonumber(s[1]) or 0, tonumber(s[2]) or 0, tonumber(s[3]) or 0,
		tonumber(h[1]) or 0, tonumber(h[2]) or 0, tonumber(h[3]) or 0,
		tonumber(y[1]) or 0, tonumber(y[2]) or 0, tonumber(y[3]) or 0,
		tonumber(e.seed) or 0
	)
end

-- Stable serialization key for client-side redraw deduplication.
function CoverWall.key(covers: any): string
	if type(covers) ~= "table" then
		return "-/-"
	end
	return entryKey(covers.fame) .. "/" .. entryKey(covers.shame)
end

function CoverWall.selfTest()
	local prof = {}
	local orderA = {
		name = "Tilly",
		services = { { kind = "haircut", style = "trim", label = "Trim" } },
		look = { skin = { 240, 195, 150 }, hair = { 90, 55, 30 }, eyes = { 60, 120, 200 } },
	}
	local orderB = {
		name = "Boris",
		vip = 20801,
		services = { { kind = "haircut", style = "mohawk", label = "Mohawk" } },
		look = { skin = { 190, 130, 90 }, hair = { 20, 20, 25 }, eyes = { 80, 140, 70 } },
	}
	-- 2, 3, 4 stars are ignored
	for _, st in { 2, 3, 4 } do
		assert(not CoverWall.record(prof, orderA, { stars = st, total = 50 }, 11), "ignore stars " .. st)
	end
	assert(prof.covers == nil, "no covers after mid reviews")

	-- 5-star best and tie preservation
	assert(CoverWall.record(prof, orderA, { stars = 5, total = 92 }, 101), "first fame")
	assert(prof.covers.fame.name == "Tilly" and prof.covers.fame.total == 92 and prof.covers.fame.vip == nil, "fame stored")
	assert(not CoverWall.record(prof, orderB, { stars = 5, total = 92 }, 102), "fame tie keeps existing")
	assert(prof.covers.fame.name == "Tilly", "still Tilly after tie")
	assert(not CoverWall.record(prof, orderB, { stars = 5, total = 88 }, 103), "lower 5-star ignored")
	assert(CoverWall.record(prof, orderB, { stars = 5, total = 99 }, 104), "higher 5-star replaces")
	assert(prof.covers.fame.name == "Boris" and prof.covers.fame.vip == 20801 and prof.covers.fame.style == "Mohawk", "new fame stored")

	-- 1-star worst and tie preservation
	assert(CoverWall.record(prof, orderA, { stars = 1, total = 24 }, 201), "first shame")
	assert(prof.covers.shame.name == "Tilly" and prof.covers.shame.total == 24, "shame stored")
	assert(not CoverWall.record(prof, orderB, { stars = 1, total = 24 }, 202), "shame tie keeps existing")
	assert(prof.covers.shame.name == "Tilly", "still Tilly on shame tie")
	assert(not CoverWall.record(prof, orderB, { stars = 1, total = 35 }, 203), "higher 1-star ignored")
	assert(CoverWall.record(prof, orderB, { stars = 1, total = 8 }, 204), "lower 1-star replaces")
	assert(prof.covers.shame.name == "Boris" and prof.covers.shame.total == 8, "new shame stored")

	-- clean() clamps RGB, truncates strings, and rejects junk
	assert(CoverWall.clean(nil) == nil and CoverWall.clean("bad") == nil and CoverWall.clean({}) == nil, "empty rejected")
	assert(CoverWall.clean({ fame = { name = "X", style = "Y", total = 90, stars = 3, skin = { 1, 2, 3 }, hair = { 1, 2, 3 }, eyes = { 1, 2, 3 } } }) == nil, "wrong stars rejected")
	assert(CoverWall.clean({ shame = { name = "", style = "Y", total = 10, stars = 1, skin = { 1, 2, 3 }, hair = { 1, 2, 3 }, eyes = { 1, 2, 3 } } }) == nil, "empty name rejected")
	local cleaned = CoverWall.clean({
		fame = {
			name = string.rep("A", 50),
			style = string.rep("B", 40),
			total = 140,
			stars = 5,
			vip = 99.8,
			skin = { -20, 300, 128.4 },
			hair = { 10, 20, 30 },
			eyes = { 40, 50, 60 },
			seed = 77.9,
		},
		shame = "junk",
	})
	assert(cleaned ~= nil and cleaned.shame == nil, "partial valid kept, junk dropped")
	assert(#cleaned.fame.name == 32 and #cleaned.fame.style == 32, "strings truncated to 32")
	assert(cleaned.fame.total == 100 and cleaned.fame.vip == 99 and cleaned.fame.seed == 77, "numbers clamped/floored")
	assert(cleaned.fame.skin[1] == 0 and cleaned.fame.skin[2] == 255 and cleaned.fame.skin[3] == 128, "RGB clamped 0..255")
	assert(CoverWall.key(cleaned) == CoverWall.key(cleaned), "stable key")
	assert(CoverWall.key(cleaned) ~= CoverWall.key(nil), "different keys")
	return true
end

return CoverWall
