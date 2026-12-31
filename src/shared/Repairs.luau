-- Repairs: what is broken about the shop and what it costs to put right, as data only. The damage is a layer of its own over the
-- look of the tier: every bit of it belongs to one repair and goes when that repair is bought. A renovation (Config.SHOP_TIERS)
-- tears out walls, floor, lights and mirrors anyway, so it does the repairs whose `covered` it reaches; the street, the roof, the
-- drains and the windows stay the owner's problem until a repair or the Studio Salon. In co-op the shop has the repairs of everybody
-- present, like decor. A franchise is a new building: all of it is broken again.
-- Read by server/Shift, client/World + Scenery + Filth + Intro and tools/blender/render_repairs.py.
local Repairs = {}

local V = Vector3.new

-- Cheapest first, the order they are offered in. outside = seen from the street (client/Intro shows it being done).
Repairs.LIST = {
	{ id = "sweep", name = "Deep Clean", price = 8, covered = 3 },
	{ id = "bulb", name = "Fix the Wiring", price = 10, covered = 2 },
	{ id = "potholes", name = "Fill Potholes", price = 14, covered = 3, outside = true },
	{ id = "holes", name = "Patch Holes", price = 18, covered = 2, outside = true },
	{ id = "drain", name = "Fix the Pipes", price = 22, covered = 3, outside = true },
	{ id = "graffiti", name = "Cover Graffiti", price = 25, covered = 2, outside = true },
	{ id = "mirror", name = "New Mirrors", price = 28, covered = 2 },
	{ id = "paint", name = "Fresh Paint", price = 35, covered = 2, outside = true },
	{ id = "leak", name = "Fix the Roof", price = 40, covered = 3 },
	{ id = "floor", name = "New Floor", price = 45, covered = 2 },
	{ id = "windows", name = "New Windows", price = 50, covered = 3, outside = true },
	{ id = "mold", name = "Kill the Mold", price = 55, covered = 3, outside = true },
}
Repairs.PATIENCE = 0.01 -- customers wait this much longer per repair somebody paid for
Repairs.LINE = string.format("+%d%% PATIENCE for good", math.round(Repairs.PATIENCE * 100))
Repairs.BY_ID = {}
for _, r in Repairs.LIST do
	Repairs.BY_ID[r.id] = r
end

-- Server parts that are damage, by name (Salon.Dressing, and the mirrors in Salon.Chair<N>), and the prop meshes that stand in for them.
Repairs.PARTS = {
	Bucket = "leak", BucketRim = "leak", BucketWater = "leak", Handle = "leak", Puddle = "leak", WetFloorSign = "leak", Leak = "leak", SaggingTile = "leak",
	Trash = "sweep", TrashRim = "sweep", PaperBall = "sweep", BananaPeel = "sweep", Flies = "sweep",
	Plank = "windows", BrokenPane = "windows", Grime = "windows",
	HoleCover = "holes",
	Crack = "mirror", MissingShard = "mirror", MirrorTape = "mirror",
}
Repairs.PROPS = { Bucket_dump = "leak", WetFloorSign_dump = "leak", Trash_dump = "sweep", TubeLightDead_dump = "bulb" }

-- Everything that is in order in a shop of this tier whose owners bought `owned`.
function Repairs.fixed(tier: number, owned: { [string]: any }?): { [string]: boolean }
	local out = {}
	for _, r in Repairs.LIST do
		if tier >= r.covered or (owned and owned[r.id]) then
			out[r.id] = true
		end
	end
	return out
end

-- The same as text, for an attribute.
function Repairs.encode(fixed: { [string]: boolean }): string
	local ids = {}
	for _, r in Repairs.LIST do
		if fixed[r.id] then
			table.insert(ids, r.id)
		end
	end
	return table.concat(ids, ",")
end

function Repairs.decode(text: string?): { [string]: boolean }
	local out = {}
	for id in string.gmatch(text or "", "%a+") do
		out[id] = true
	end
	return out
end

-- What is still to be bought, cheapest first.
function Repairs.open(tier: number, owned: { [string]: any }?)
	local fixed, out = Repairs.fixed(tier, owned), {}
	for _, r in Repairs.LIST do
		if not fixed[r.id] then
			table.insert(out, r)
		end
	end
	return out
end

-- How much longer customers wait: only for repairs that were paid for, so renovating past them is no loss and no gift.
function Repairs.patience(owned: { [string]: any }?): number
	local n = 0
	for _, r in Repairs.LIST do
		n += if owned and owned[r.id] then 1 else 0
	end
	return 1 + n * Repairs.PATIENCE
end

-- Pays for a repair out of a profile. Returns whether, what to tell the player, and the cash that is missing.
function Repairs.buy(profile, id: string, tier: number): (boolean, string, number?)
	local r = Repairs.BY_ID[id]
	if Repairs.fixed(tier, profile.repairs)[id] then
		return false, "Already fixed"
	end
	if profile.cash < r.price then
		return false, "Need $" .. (r.price - profile.cash) .. " more", r.price - profile.cash
	end
	profile.cash -= r.price
	profile.repairs = profile.repairs or {}
	profile.repairs[id] = true
	return true, r.name .. ": done! " .. Repairs.LINE
end

-- The filth on the room, same entries as Street.art: { art = picture in FilthData, size, cf = its middle, seen from -Z, fix }.
-- Room: x +-34, z -20..10, 15 high; mirror wall z = 10, partitions x = +-10 up to y = 7; chairs at x = -20, 0, 20.
function Repairs.art(tier: number, fixed: { [string]: boolean })
	local out = {}
	local function put(fix: string, art: string, w: number, h: number, cf: CFrame)
		if not fixed[fix] then
			table.insert(out, { art = art, size = Vector2.new(w, h), cf = cf, fix = fix })
		end
	end
	local function roll(a: number?)
		return CFrame.Angles(0, 0, a or 0)
	end
	local function mirror(x, y, a: number?, off: number?) -- on the wall with the mirrors
		return CFrame.new(x, y, 9.93 - (off or 0)) * roll(a)
	end
	local function back(x, y, a: number?)
		return CFrame.new(x, y, -19.92) * CFrame.Angles(0, math.pi, 0) * roll(a)
	end
	local function side(x, z, y, dir, a: number?, off: number?) -- a wall that faces dir (+-1) along x
		return CFrame.new(x + dir * (off or 0.07), y, z) * CFrame.Angles(0, -dir * math.pi / 2, 0) * roll(a)
	end
	local lift = 0
	local function floor(x, z, a: number?) -- each a hair above the last, so they never fight
		lift += 0.0015
		return CFrame.new(x, 0.04 + lift, z) * CFrame.Angles(0, a or 0, 0) * CFrame.Angles(math.pi / 2, 0, 0)
	end
	local function ceiling(x, z, a: number?)
		return CFrame.new(x, 14.9, z) * CFrame.Angles(0, a or 0, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
	end
	local face = 0.52 -- half a partition

	for i, cx in { 0, -20, 20 } do
		local s = if i == 2 then -1 else 1
		put("mold", "mold", 6.6, 4.4, mirror(cx - s * 7.4, 12.75))
		put("mold", "mold", 5.2, 3.2, mirror(cx + s * 8, 5.2, math.pi))
		put("mirror", "mirrorgrime", 5.4, 6.1, mirror(cx, 7, 0, 0.27))
		put("sweep", "hair", 4.4, 3.4, floor(cx - s * 3.4, -5.6, 0.4 * i))
		put("sweep", "hair", 3.6, 2.8, floor(cx + s * 3.7, -1.2, 2.2 + i))
		put("sweep", "hair", 5, 3.8, floor(cx + s * 1.2, 4.6, 0.7 * i))
		put("sweep", "litter", 3.4, 2.8, floor(cx + s * 5.6, -7.2, i))
		put("sweep", "roach", 0.7, 0.8, mirror(cx + s * 4.3, 5.4, 0.7 * s))
		put("sweep", "dye", 2.6, 3.3, side(cx - s * 10 + s * face, -6.4, 4.7, s))
		put("floor", "floorgrime", 9, 9, floor(cx - s * 2, -5, i * 1.3))
		put("floor", "floorgrime", 7.6, 7.6, floor(cx + s * 4.6, 2.6, i * 2 + 1))
		put("paint", "peelpaint", 3.5, 3.5, mirror(cx - 5.9, 12.6, i)) -- clear of the calendar and the note (ShopTiers)
		put("graffiti", if i == 2 then "snip" else "handstyle", 5.8, 3.4, mirror(cx - 6.6, 10.1, 0.08 * s, 0.01))
		put("graffiti", "doodle", 2.9, 3.5, mirror(cx + 3.3, 2.2, -0.1 * s, 0.03))
		if tier <= 1 then -- under the burst pipe (Shop1)
			put("drain", "leakstain", 2.4, 2.7, mirror(cx - 4.3, 1.75, 0, 0.03))
		end
		put("paint", "hands", 3.4, 2.7, mirror(cx + 7.9, 7.2, 0.1 * i))
	end
	-- partitions, both faces
	for _, x in { -10, 10 } do
		for _, dir in { -1, 1 } do
			local at = x + dir * face
			put("mold", "mold", 5, 2.6, side(at, 7.2, 1.35, dir, math.pi))
			put("paint", "hands", 3.4, 2.7, side(at, -3.2, 5, dir, dir * 0.1))
			put("sweep", "roach", 0.7, 0.8, side(at, 4.8, 5.3, dir, 0.9 * dir))
			if x * dir < 0 then -- to the left and to the right of the middle chair; clear of the cardboard at z = 3
				put("graffiti", if dir > 0 then "throwup" else "doodle", if dir > 0 then 7 else 3.6, if dir > 0 then 4 else 4.35, side(at, if dir > 0 then 6 else 6.8, 4.5, dir, 0.05, 0.02))
			else
				put("graffiti", if dir > 0 then "throwup" else "snip", if dir > 0 then 6.6 else 5.8, if dir > 0 then 3.8 else 3.3, side(at, 6.3, 4.6, dir, -0.06, 0.02))
			end
		end
	end
	put("graffiti", "snip", 4.2, 2.4, side(10 - face, -7, 4.9, -1, 0.06, 0.02))
	-- the outer walls: windows at z = -12 and 2, 6 wide and 4.5 high
	for _, dir in { -1, 1 } do
		local x = -dir * 34
		for k, z in { -12, 2 } do
			put("windows", "pane", 6, 4.5, side(x, z, 7.5, dir, if k == 1 then 0 else math.pi, 0.1))
			put("mold", "mold", 5.6, 2.2, side(x, z, 4, dir, 0, 0.12))
		end
		put("paint", "peelpaint", 4, 4, side(x, -5.2, 11.6, dir, dir))
		put("graffiti", if dir > 0 then "throwup" else "handstyle", 7, if dir > 0 then 4 else 4.1, side(x, 7, 11.9, dir, 0.04 * dir, 0.09))
		put("graffiti", "snip", 5.4, 3.1, side(x, -5, 2.2, dir, 0.05, 0.09))
		put("sweep", "cobweb", 3.6, 3.6, side(x, if dir > 0 then 8 else -18, 13.1, dir))
	end
	-- the front wall and what is in front of it
	put("paint", "peelpaint", 4.4, 4.4, back(6.8, 10.4, 0.5))
	put("paint", "peelpaint", 3.6, 3.6, back(-19.4, 6.4, 2))
	put("paint", "hands", 3.4, 2.7, back(5.6, 5.7))
	put("graffiti", "throwup", 8.4, 4.8, back(-19.5, 9.4, 0.05))
	put("graffiti", "handstyle", 6, 3.5, back(9.3, 6.5, -0.05))
	put("graffiti", "doodle", 3.4, 4.1, back(21, 6.4, 0.1))
	put("mold", "mold", 7.4, 4.8, back(-6.6, 12.5))
	put("mold", "mold", 7, 4.4, back(20.5, 12.7))
	put("sweep", "cobweb", 4, 4, back(-31.9, 12.9))
	put("sweep", "dye", 2.6, 3.3, back(9.7, 4.5))
	put("sweep", "litter", 4, 3.3, floor(5.8, -15.4, 2))
	put("drain", "sludge", 6.4, 5, floor(0, -13.6, 0.2))
	put("floor", "floorgrime", 10, 10, floor(-9.5, -13.6, 1))
	put("floor", "floorgrime", 9, 9, floor(13.2, -13.6, 3))
	-- the leak, over the first chair's left shoulder
	put("leak", "leakstain", 5.2, 7, mirror(3.6, 11.3, 0, 0.02))
	put("leak", "ceilstain", 6.4, 6.4, ceiling(3.6, 6.6))
	put("leak", "ceilstain", 7, 7, ceiling(-17, -9, 2))
	if tier <= 1 then
		put("leak", "leakstain", 4.4, 6, back(-15.5, 11.8))
	end
	return out
end

function Repairs.selfTest()
	local last, seen = 0, {}
	for _, r in Repairs.LIST do
		assert(r.price >= last and not seen[r.id] and string.match(r.id, "^%a+$"), "not cheapest first: " .. r.id)
		last, seen[r.id] = r.price, true
	end
	for _, set in { Repairs.PARTS, Repairs.PROPS } do
		for name, id in set do
			assert(seen[id], name .. " belongs to no repair")
		end
	end
	assert(next(Repairs.fixed(1, {})) == nil and Repairs.fixed(1, { leak = true }).leak and Repairs.fixed(2, {}).paint and not Repairs.fixed(2, {}).leak)
	assert(#Repairs.open(1, {}) == #Repairs.LIST and #Repairs.open(4, {}) == 0 and Repairs.open(1, { sweep = true })[1].id == "bulb")
	local f = Repairs.fixed(2, { sweep = true })
	assert(Repairs.encode(Repairs.decode(Repairs.encode(f))) == Repairs.encode(f) and Repairs.encode({}) == "" and next(Repairs.decode(nil)) == nil)
	assert(Repairs.patience({ leak = true, sweep = true }) == 1 + 2 * Repairs.PATIENCE and Repairs.patience({ nonsense = true }) == 1)
	local p = { cash = 20 }
	assert(not Repairs.buy(p, "mold", 1) and not Repairs.buy(p, "paint", 2) and p.cash == 20 and not p.repairs)
	assert(Repairs.buy(p, "sweep", 1) and p.cash == 12 and p.repairs.sweep and not Repairs.buy(p, "sweep", 1) and p.cash == 12)
	for tier = 1, 4 do
		local all = Repairs.art(tier, Repairs.fixed(tier, {}))
		assert(#all <= 115 and (tier < 3) == (#all > 0), "tier " .. tier .. " has " .. #all .. " stains")
		for _, a in all do
			local p = a.cf.Position
			assert(math.abs(p.X) <= 34 and p.Z > -20 and p.Z < 10 and p.Y > 0 and p.Y < 15, a.art .. " is in a wall")
			assert(a.cf.LookVector:Dot(V(20 * math.clamp(math.round(p.X / 20), -1, 1), 7, -4) - p) > 0, a.art .. " faces the wall")
		end
		for _, r in Repairs.LIST do
			local one = Repairs.art(tier, Repairs.fixed(tier, { [r.id] = true }))
			for _, a in one do
				assert(a.fix ~= r.id, r.id .. " leaves something behind")
			end
		end
	end
	return true
end

return Repairs
