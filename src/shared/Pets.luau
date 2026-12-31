-- Salon pets: who there is, the Pet Box they come out of, and how they walk. Pure; the server draws and saves (Shared.Furnishings
-- hands it the "open" and "pet" requests), the client shows the same odds and moves them (client/Pet). Art: design/art/pets/PETS.md.
-- Save data: profile.pets = { [id] = true } and profile.pet = the one that is out, or nil.
local Pets = {}

Pets.BOX = { id = "pet", name = "Pet Box", price = 1500 } -- salon cash, so a paid random item (server/Gifts)
-- By rarity (DecorList.rarities), for each of its two pets. Out of all ten that is 50 / 30 / 16 / 3 / 1 %.
Pets.WEIGHT = { 50, 30, 16, 3, 1 }

local function row(id, name, tier, bird, x, y, z)
	return { id = id, name = name, tier = tier, bird = bird, mount = "floor", size = Vector3.new(x, y, z) }
end
Pets.items = { -- in the order of the pets page: one rarity a column, paws over wings
	row("biscuit", "Biscuit", 1, false, 0.7, 1.42, 1.75), row("miso", "Miso", 2, false, 0.4, 1.12, 1.21), row("bristle", "Bristle", 3, false, 0.54, 1.54, 1.99),
	row("truffle", "Truffle", 4, false, 0.65, 1.49, 1.57), row("prism", "Prism", 5, false, 0.66, 1.61, 2.16),
	row("suds", "Suds", 1, true, 0.5, 0.91, 0.99), row("pip", "Pip", 2, true, 0.38, 0.61, 0.75), row("mousse", "Mousse", 3, true, 0.46, 0.81, 1.01),
	row("velvet", "Velvet", 4, true, 0.67, 1.09, 1.11), row("gala", "Gala", 5, true, 0.66, 1.74, 1.96),
}
Pets.byId = {}
for _, item in Pets.items do
	Pets.byId[item.id] = item
end

----------------------------------------------------------------------------------------------------
-- The box: only pets they do not have yet, so what is left shares the whole 100%

local function left(owned): ({ any }, number)
	local list, sum = {}, 0
	for _, item in Pets.items do
		if not (owned or {})[item.id] then
			table.insert(list, item)
			sum += Pets.WEIGHT[item.tier]
		end
	end
	return list, sum
end

-- This player's own chance of each pet they do not have: [id] = %. To two places, rounded so that they always make exactly 100.
function Pets.odds(owned): { [string]: number }
	local list, sum = left(owned)
	local out, rest, spare = {}, {}, if sum > 0 then 10000 else 0
	for i, item in list do
		local exact = Pets.WEIGHT[item.tier] / sum * 10000
		local whole = math.floor(exact + 1e-6)
		out[item.id], rest[i] = whole, { id = item.id, over = exact - whole, i = i }
		spare -= whole
	end
	table.sort(rest, function(a, b)
		return if math.abs(a.over - b.over) > 1e-6 then a.over > b.over else a.i < b.i
	end)
	for i = 1, spare do
		out[rest[i].id] += 1
	end
	for id, n in out do
		out[id] = n / 100
	end
	return out
end

-- nil when they have them all.
function Pets.draw(rng, owned): string?
	local list, sum = left(owned)
	if sum == 0 then
		return nil
	end
	local ticket = rng:NextInteger(1, sum)
	for _, item in list do
		ticket -= Pets.WEIGHT[item.tier]
		if ticket <= 0 then
			return item.id
		end
	end
	error("ticket past the last pet")
end

-- What runs past in the opening show, like Furnishings.strip. owned = theirs before this box.
function Pets.strip(owned, won: string, rng, n: number, at: number): { string }
	local out = {}
	for i = 1, n do
		out[i] = if i == at then won else Pets.draw(rng, owned) or won
	end
	return out
end

function Pets.load(p, data)
	p.pets = {}
	for id, had in if type(data.pets) == "table" then data.pets else {} do
		if Pets.byId[id] and had == true then
			p.pets[id] = true
		end
	end
	p.pet = if type(data.pet) == "string" and p.pets[data.pet] then data.pet else nil
end

-- Opens a box ("open") or lets a pet out ("pet", id nil = put it away). Called by Furnishings.request, which has checked the
-- revision; the same promise: no yields, the price and the pet change together, maps are replaced on write.
function Pets.request(p, arg, rng, buys: boolean?): (boolean, string?, number?)
	local owned = p.pets or {}
	if arg.action == "pet" then
		if arg.id ~= nil and not (type(arg.id) == "string" and owned[arg.id]) then
			return false, "You don't have that pet yet."
		end
		p.pet = arg.id
		return true, arg.id
	elseif not buys then
		return false, "Gift boxes aren't sold here."
	elseif #left(owned) == 0 then
		return false, "You have every pet!"
	elseif (p.cash or 0) < Pets.BOX.price then
		return false, "Not enough cash for the Pet Box.", Pets.BOX.price - (p.cash or 0)
	end
	local won = Pets.draw(rng, owned) :: string
	owned = table.clone(owned)
	owned[won] = true
	p.cash -= Pets.BOX.price
	p.pets = owned
	return true, won
end

----------------------------------------------------------------------------------------------------
-- The walk: a rounded loop along the wall behind the customer the player works on, with a rest at each end. Everything is a function of the server's
-- clock, so everybody at that chair sees the pet in the same place and nothing is sent.
-- F = Shared.Furnishings (it requires this module, so it is handed in).

Pets.RADIUS = 1 -- what the longest pet sweeps outside its path, tail and all
Pets.SPEED, Pets.REST = 1.1, 5 -- studs a second, seconds
local EASE, CORNER = 0.5, 0.6 -- seconds to get going; studs
-- The free strips round each chair (F.blocked keeps the rest for customers and stylists): {x0, x1, z0, z1}, first the wall behind the
-- customer: it shows on both sides of them from where the stylist works. Then the side of the bay, which the counters hide from there.
local BAYS = {
	{ { -5.3, 6.4, 7.2, 9.78 }, { -8.9, -5.2, 0, 5.6 }, { -8.9, -5.2, -7.9, 0 } },
	{ { -25.3, -13.6, 7.2, 9.78 }, { -33.5, -25.2, -4, 5 }, { -33.5, -25.2, -10.5, -3 } },
	{ { 14.7, 26.4, 7.2, 9.78 }, { 25.2, 28.9, 0, 7.6 }, { 25.2, 28.9, -9.2, 0 } },
	{ { 34.7, 46.4, 7.2, 9.78 }, { 45.2, 53.5, -4, 7.6 }, { 45.2, 53.5, -11.2, -3 } },
}
-- Shares of a strip to try in turn: all of it, parts of it round what stands there, then only a place to sit.
local TRIES = { { 0, 1, 0, 1 }, { 0, 1, 0, 0.6 }, { 0, 1, 0.4, 1 }, { 0, 0.45, 0, 1 }, { 0.55, 1, 0, 1 }, { 0, 0, 1, 1 }, { 1, 1, 1, 1 }, { 0, 0, 0, 0 }, { 1, 1, 0, 0 } }

-- Is this rectangle, walked along its edge, clear of everything?
local function clear(F, layout, x0, x1, z0, z1): boolean
	local R = Pets.RADIUS
	local boxes = table.clone(F.blocked.floor)
	for k, piece in layout and layout.places or {} do
		local lo, hi = F.box(F.byId[piece.id], F.site(k), piece.turn)
		table.insert(boxes, { lo = lo, hi = hi })
	end
	for _, e in { { x0, x1, z0, z0 }, { x0, x1, z1, z1 }, { x0, x0, z0, z1 }, { x1, x1, z0, z1 } } do
		if e[1] - R < F.LO.X - 0.01 or e[2] + R > F.HI.X + 0.01 or e[3] - R < F.LO.Z or e[4] + R > F.HI.Z then
			return false
		end
		for _, b in boxes do
			if b.lo.Y < 1.9 and e[1] - R < b.hi.X - 0.02 and b.lo.X + 0.02 < e[2] + R and e[3] - R < b.hi.Z - 0.02 and b.lo.Z + 0.02 < e[4] + R then
				return false
			end
		end
	end
	return true
end

-- Where the pet of this salon walks for whoever stands at `chair`. nil = no safe place there: it stays out of sight.
function Pets.route(F, layout, chair: number)
	for _, strip in BAYS[chair] or {} do
		local x, z = strip[1] + Pets.RADIUS, strip[3] + Pets.RADIUS
		local w, d = strip[2] - Pets.RADIUS - x, strip[4] - Pets.RADIUS - z
		for _, t in TRIES do
			local x0, x1, z0, z1 = x + w * t[1], x + w * t[2], z + d * t[3], z + d * t[4]
			if clear(F, layout, x0, x1, z0, z1) then
				local wide, deep = x1 - x0, z1 - z0
				local r = math.min(CORNER, wide / 2, deep / 2)
				return { x0 = x0, x1 = x1, z0 = z0, z1 = z1, r = r, lap = 2 * (wide + deep) - 8 * r + 2 * math.pi * r }
			end
		end
	end
	return nil
end

local WAYS = { Vector3.xAxis, Vector3.zAxis, -Vector3.xAxis, -Vector3.zAxis }
local function along(route, d: number): (Vector3, Vector3)
	local wide, deep, r = route.x1 - route.x0, route.z1 - route.z0, route.r
	if wide < 0.01 or deep < 0.01 then
		return Vector3.new(route.x0, 0, route.z0 - 0.2), -Vector3.zAxis -- it sits, facing the stylist (tails are longer than noses)
	end
	local arc = math.pi / 2 * r
	local corners = { Vector3.new(route.x0, 0, route.z0), Vector3.new(route.x1, 0, route.z0), Vector3.new(route.x1, 0, route.z1), Vector3.new(route.x0, 0, route.z1) }
	d %= route.lap
	for i, way in WAYS do
		local straight = (if i % 2 == 1 then wide else deep) - 2 * r
		if d <= straight then
			return corners[i] + way * (r + d), way
		end
		d -= straight
		if d <= arc or i == 4 then
			local turn, a = WAYS[i % 4 + 1], math.min(d, arc) / r
			return corners[i % 4 + 1] - way * r + turn * r - turn * (r * math.cos(a)) + way * (r * math.sin(a)), way * math.cos(a) + turn * math.sin(a)
		end
		d -= arc
	end
	error("past the lap")
end

-- At second t (any clock everybody shares): where, facing, how far it has come (studs, only for its legs), how hard it walks
-- (0 = standing) and how far through a rest it is (0..1, nil while it walks).
function Pets.at(route, t: number): (Vector3, Vector3, number, number, number?)
	local half = route.lap / 2
	if half < 0.01 then
		local at, facing = along(route, 0)
		return at, facing, 0, 0, t % Pets.REST / Pets.REST
	end
	local walk = half / Pets.SPEED + EASE
	local lap, n = t % (2 * (Pets.REST + walk)), 0
	if lap >= Pets.REST + walk then
		lap, n = lap - Pets.REST - walk, 1
	end
	if lap < Pets.REST then
		local at, facing = along(route, n * half) -- it rests in two opposite corners
		return at, facing, 0, 0, lap / Pets.REST
	end
	local s = lap - Pets.REST
	local back = walk - s
	local gone = if s < EASE then Pets.SPEED * s * s / (2 * EASE) elseif back < EASE then half - Pets.SPEED * back * back / (2 * EASE) else Pets.SPEED * (s - EASE / 2)
	local at, facing = along(route, n * half + gone)
	return at, facing, gone, math.min(1, s / EASE, back / EASE), nil
end

-- One leg of a walk, u = 0..1 of its stride: the first half its foot stands and the body passes over it, then it swings forward.
-- Returns its angle (positive = foot ahead), how far it is pulled up and how much lower it lets the body.
local function leg(u: number, reach: number, long: number): (number, number, number)
	local x, up = reach * (1 - 4 * u), 0
	if u >= 0.5 then
		local s = math.pi * (2 * u - 1)
		x, up = -reach * math.cos(s), 0.12 * long * math.sin(s)
	end
	return math.asin(x / long), up, long - math.sqrt(long * long - x * x)
end

-- How every part stands to its rest pose: { [part] = CFrame about its own pivot } and how far the body sinks.
-- gone, push, rest = from Pets.at; route = its (whole strides fit between two rests); long = from hip to floor.
function Pets.pose(bird: boolean, long: number, route, gone: number, push: number, rest: number?, t: number): ({ [string]: CFrame }, number)
	local half = route.lap / 2
	local stride = 2 * long * (if bird then 0.9 else 0.8) -- (long before a foot has to slide)
	stride = if half > 0.01 then half / math.max(1, math.round(half / stride)) else 1
	local u, reach = gone / stride, math.min(stride / 4, long * 0.6) * push
	local a, aUp, aDown = leg(u % 1, reach, long)
	local b, bUp, bDown = leg((u + 0.5) % 1, reach, long)
	local one, two = CFrame.new(0, aUp * push, 0) * CFrame.Angles(a, 0, 0), CFrame.new(0, bUp * push, 0) * CFrame.Angles(b, 0, 0)
	local sink = if u % 1 < 0.5 then aDown else bDown -- the feet that stand stay on the floor
	-- resting: one slow dip of the nose, or a shake of the wings
	local calm = if rest then math.sin(math.pi * math.clamp((rest - 0.25) / 0.55, 0, 1)) ^ 2 else 0
	local nod = math.rad(2) * push * math.sin(4 * math.pi * u)
	if bird then
		local open = calm * math.rad(24 + 9 * math.sin(t * 26)) + push * math.rad(3) * math.abs(math.sin(2 * math.pi * u))
		return {
			head = CFrame.Angles(nod + calm * math.rad(6), 0, 0), wingL = CFrame.Angles(0, 0, -open), wingR = CFrame.Angles(0, 0, open), legL = one, legR = two,
		}, sink
	end
	return {
		head = CFrame.Angles(nod - calm * math.rad(20 + 2 * math.sin(t * 14)), 0, 0), tail = CFrame.Angles(0, math.rad(9) * math.sin(t * (3 + 3 * calm)), 0),
		legFL = one, legBR = one, legFR = two, legBL = two,
	}, sink
end

function Pets.selfTest()
	assert(#Pets.items == 10 and Pets.BOX.price > 0)
	-- ten pets, two a rarity, the odds of the sheet
	local all, tiers = Pets.odds({}), {}
	for _, item in Pets.items do
		tiers[item.tier] = (tiers[item.tier] or 0) + all[item.id]
		assert(item.size.Y <= 1.8, item.id)
	end
	assert(table.concat(tiers, " ") == "50 30 16 3 1", table.concat(tiers, " "))
	assert(next(Pets.odds({ biscuit = true, miso = true, bristle = true, truffle = true, prism = true, suds = true, pip = true, mousse = true, velvet = true, gala = true })) == nil)
	-- whatever they own: exactly 100%, never one they have, and the draw goes by those numbers
	for mask = 0, 2 ^ #Pets.items - 2 do
		local owned, sum = {}, 0
		for i, item in Pets.items do
			owned[item.id] = if bit32.btest(mask, 2 ^ (i - 1)) then true else nil
		end
		local odds = Pets.odds(owned)
		for id, chance in odds do
			assert(not owned[id] and chance > 0)
			sum += math.round(chance * 100)
		end
		assert(sum == 10000, "odds of set " .. mask .. " make " .. sum / 100)
		if mask % 37 == 0 then
			local _, tickets = left(owned)
			local got = {}
			for ticket = 1, tickets do
				local id = Pets.draw({ NextInteger = function(_, lo, hi)
					assert(lo == 1 and hi == tickets)
					return ticket
				end }, owned) :: string
				got[id] = (got[id] or 0) + 1
			end
			for id, chance in odds do
				assert(math.abs(got[id] / tickets * 100 - chance) < 0.011, id .. " is drawn as often as it says")
			end
		end
	end
	-- on the way: no jumps, no slipping, back where it began
	local route = { x0 = 0, x1 = 2, z0 = 0, z1 = 5, r = 0.6, lap = 14 - 4.8 + 1.2 * math.pi }
	local period = 2 * (Pets.REST + route.lap / 2 / Pets.SPEED + EASE)
	local was, wasFacing = Pets.at(route, 0)
	local length = 0
	for i = 1, 4000 do
		local at, facing, _, push, rest = Pets.at(route, period * i / 4000)
		local step = (at - was).Magnitude
		length += step
		assert(step <= Pets.SPEED * period / 4000 * 1.01 and facing:Dot(wasFacing) > 0.99 and math.abs(facing.Magnitude - 1) < 1e-6, "a jump")
		assert((rest ~= nil) == (push == 0) or push < 0.01)
		was, wasFacing = at, facing
	end
	assert(math.abs(length - route.lap) < 0.05 and (was - Pets.at(route, 0)).Magnitude < 1e-3, "one lap")
	return true
end

return Pets
