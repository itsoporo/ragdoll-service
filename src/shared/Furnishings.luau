-- Salon decorations: the gift boxes they come out of, and the grid they stand on. The server owns the book, the till and the dice.
-- Clients use the same prices, odds and placement rules for previews. No world positions or prices cross the wire.
local Book = require(script.Parent.DecorList)
local F = { COST = 3, SERVE = 1, GOAL = 1, CLOSE = 1, LIMIT = 12, MOOD = Book.cap, items = Book.items, rarities = Book.rarities }
F.byId = {}
local buckets = {}
for i in Book.rarities do
	buckets[i] = {}
end
for _, item in F.items do
	F.byId[item.id] = item
	table.insert(buckets[item.tier], item.id)
end

-- odds: whole % per rarity, always 100 together. Within a rarity every design is as likely as the next (F.share).
-- A day-1 goal is about $40, a late one $400.
F.boxes = {
	{ id = "little", name = "Little Box", price = 30, odds = { 75, 21, 4, 0, 0 } },
	{ id = "ribbon", name = "Ribbon Box", price = 90, odds = { 50, 30, 16, 3, 1 } }, -- also the free one: the odds Stamps always had
	{ id = "grand", name = "Grand Box", price = 260, odds = { 0, 39, 46, 12, 3 } },
}
F.boxById = {}
for _, box in F.boxes do
	F.boxById[box.id] = box
end

-- % for one design of that rarity.
function F.share(box, tier: number): number
	return box.odds[tier] / #buckets[tier]
end

-- Free boxes waiting.
function F.free(p): number
	return (p.stamps or 0) // F.COST
end

----------------------------------------------------------------------------------------------------
-- Where things stand. A site's key is save data: the 18 fixed spots of the first builder keep theirs, everything else is
-- "<surface><cell>_<cell>" in half studs: f(loor), c(ounter: a floor piece on its own stand), u(nder the ceiling): x_z;
-- n (front wall): x_y; w, e (side walls): z_y.
F.CELL = 0.5
F.spots, F.bySpot = {}, {}
F.mounts = { floor = {}, counter = {}, wall = {}, ceiling = {} }
local function spot(key, mount, name, x, y, z, yaw)
	local site = { key = key, mount = mount, name = name, fixed = true, at = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0) }
	table.insert(F.spots, site)
	table.insert(F.mounts[mount], site)
	F.bySpot[key] = site
end
for i, x in { 0, -20, 20 } do
	-- Low display counters, beyond the path round the chair. The working benches stay free.
	spot("a" .. i, "counter", "Chair " .. i .. " / Left", x + 1.35, 2.8, 7.7, 0)
	spot("b" .. i, "counter", "Chair " .. i .. " / Right", x - 1.35, 2.8, 7.7, 0)
end
for _, side in { -1, 1 } do
	local label = if side < 0 then "West" else "East"
	spot(label .. "1", "floor", label .. " / Front window", side * 29.4, 0, -5.3, side * 90)
	spot(label .. "2", "floor", label .. " / Rear window", side * 29.4, 0, 1.3, side * 90)
	spot(label .. "3", "wall", label .. " / Lobby", side * 21.5, 9.8, -19.5, 180)
	spot(label .. "4", "wall", label .. " / Corner", side * 29, 9.8, -19.5, 180)
	spot(label .. "5", "ceiling", label .. " / Aisle", side * 10, 14.8, -2, 0)
	spot(label .. "6", "ceiling", label .. " / Back", side * 23, 14.8, 5.5, 0)
end

local LO, HI = Vector3.new(-33.5, 0, -19.5), Vector3.new(33.5, 14.8, 9.8) -- the room a piece has to fit in
F.LO, F.HI = LO, HI
local STAND, COUNTER = 2.44, 2.8 -- a counter piece brings its own little counter: width, height
local SURFACE = {
	f = { mount = "floor", y = 0 }, c = { mount = "counter", y = COUNTER }, u = { mount = "ceiling", y = HI.Y },
	n = { mount = "wall", yaw = 180 }, w = { mount = "wall", yaw = -90 }, e = { mount = "wall", yaw = 90 },
}

local function cell(n: number): number
	return math.round(n / F.CELL)
end
local function key(surface: string, a: number, b: number): string
	return string.format("%s%d_%d", surface, cell(a), cell(b))
end

-- Fixed or on the grid; nil when no such place can exist. Keys may come from a client.
function F.site(k: any)
	if type(k) ~= "string" or #k > 10 then
		return nil
	elseif F.bySpot[k] then
		return F.bySpot[k]
	end
	local surface, a, b = string.match(k, "^([fcunwe])(%-?%d+)_(%-?%d+)$")
	if not surface then
		return nil
	end
	local s = SURFACE[surface]
	a, b = tonumber(a) * F.CELL, tonumber(b) * F.CELL
	if key(surface, a, b) ~= k then
		return nil -- one spelling for each cell ("f01_-0" is not another one)
	end
	local at
	if s.y then
		at = CFrame.new(a, s.y, b)
	elseif surface == "n" then
		at = CFrame.new(a, b, LO.Z)
	else
		at = CFrame.new(if surface == "w" then LO.X else HI.X, b, a)
	end
	return { key = k, mount = s.mount, at = if s.yaw then at * CFrame.Angles(0, math.rad(s.yaw), 0) else at }
end

function F.pose(site, turn)
	-- A wall hanging tilts in its own plane and always faces into the salon.
	if site.mount == "wall" then
		return site.at * CFrame.Angles(0, 0, math.rad(({ 0, 6, -6 })[turn + 1]))
	end
	return site.at * CFrame.Angles(0, math.pi * turn / 2, 0)
end

function F.turns(site)
	return if site.mount == "wall" then 3 else 4
end

-- From the point it is fixed at to the centre of its (swept) box.
function F.offset(item): Vector3
	local size = item.size
	if item.mount == "wall" then
		return Vector3.new(0, 0, -size.Z / 2)
	end
	return Vector3.new(0, if item.mount == "ceiling" then -size.Y / 2 else size.Y / 2, 0)
end

-- The air a piece takes up, corner to corner in the world, with the counter it stands on.
function F.box(item, site, turn): (Vector3, Vector3)
	local cf = F.pose(site, turn) * CFrame.new(F.offset(item))
	local r, u, l, s = cf.RightVector, cf.UpVector, cf.LookVector, item.size
	local half = Vector3.new(
		math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z,
		math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z,
		math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z
	) / 2
	local lo, hi = cf.Position - half, cf.Position + half
	if item.mount == "counter" then
		local at = site.at.Position
		lo = lo:Min(at - Vector3.new(STAND / 2, COUNTER, STAND / 2))
		hi = hi:Max(at + Vector3.new(STAND / 2, 0, STAND / 2))
	end
	return lo, hi
end

-- What the salon itself needs, in any tier: chairs and the way round them, benches, sinks, doors, lamps, the front sign.
-- {x0, x1, y0, y1, z0, z1}. The fixed spots are older than this list and keep their exception.
F.blocked = { floor = {}, wall = {}, ceiling = {} }
F.blocked.counter = F.blocked.floor
do
	local function no(list, x0, x1, z0, z1, y0: number?, y1: number?)
		table.insert(F.blocked[list], { x0, x1, y0 or 0, y1 or 15, z0, z1 })
	end
	for _, b in { -20, 0, 20 } do
		local s = if b == 20 then -1 else 1
		no("floor", b - 5.2, b + 5.2, -9, 7.2) -- the chair, both benches and the stylist's walk
		no("floor", math.min(b + s * 5, b + s * 8), math.max(b + s * 5, b + s * 8), -9, 5.2) -- the customers' way in
		no("floor", b - 9.3, b - 7.4, 5.6, 7.6) -- stool
		no("floor", b + 6.6, b + 9.3, 7.8, 10) -- sink
		no("floor", b - 7.5, b - 5.5, 7.4, 9.4) -- plant
		no("ceiling", b - 2.5, b + 2.5, -16.5, -9.2)
		no("ceiling", b - 7.3, b - 4.7, -14.3, -11.7)
		no("ceiling", b - 1.5, b + 1.5, -3.2, 0)
	end
	for _, s in { -1, 1 } do
		no("floor", s * 10 - 1.1, s * 10 + 1.1, -9.3, 10, 0, 7) -- partition
		no("floor", s * 31 - 3, s * 31 + 3, -20.3, -14.3) -- corner plant
		-- windows, shelves and mirrors on the side walls
		local x0, x1 = s * 32 - 2, s * 32 + 2
		no("wall", x0, x1, -16.5, -7.5, 0, 10.8)
		no("wall", x0, x1, -7.5, -2.5, 0, 8.6)
		no("wall", x0, x1, -2.5, 6.5, 0, 10.8)
		no("wall", x0, x1, 6.5, 10, 0, 6.5)
	end
	no("floor", -15, 15, -20, -8) -- door and lobby
	no("floor", -21, -15, -20, -16.8)
	no("floor", 15, 18.6, -20, -15.2)
	no("floor", -30.6, -22.8, -15, -11) -- piano
	no("floor", 25.4, 28.6, -15, -11.4) -- statue
	no("floor", 23.3, 26.7, -20, -17.7) -- jukebox
	no("floor", -32.8, -29.7, 5, 7.5)
	no("wall", -34, 34, -20, -16.6, 0, 7.4) -- shop front
	no("wall", -15, 19, -20, -16.6)
	no("ceiling", -6.5, 6.5, -20, -18.3)
end

local EDGE = 0.02 -- pieces may touch
local function meet(aLo, aHi, bLo, bHi): boolean
	return aLo.X < bHi.X - EDGE and bLo.X < aHi.X - EDGE and aLo.Y < bHi.Y - EDGE and bLo.Y < aHi.Y - EDGE
		and aLo.Z < bHi.Z - EDGE and bLo.Z < aHi.Z - EDGE
end

-- Does the salon itself leave room for it there? nil = yes.
local function fits(item, site, turn): string?
	if site.fixed then
		return nil
	end
	local lo, hi = F.box(item, site, turn)
	if lo:Max(LO - Vector3.one * EDGE) ~= lo or hi:Min(HI + Vector3.one * EDGE) ~= hi then
		return "It doesn't fit in the room there"
	end
	for _, b in F.blocked[item.mount] do
		if meet(lo, hi, Vector3.new(b[1], b[3], b[5]), Vector3.new(b[2], b[4], b[6])) then
			return "Keep that part of the salon free"
		end
	end
	return nil
end

-- Would it stand in one of `rows` ({[key] = {id, turn}})? skip = the key it is moving from.
local function crowded(rows, item, site, turn, skip: string?): boolean
	local lo, hi = F.box(item, site, turn)
	for k, row in rows do
		local other = k ~= skip and F.site(k)
		-- (two fixed spots never meet, whatever stands there)
		if other and (k == site.key or not (other.fixed and site.fixed)) then
			local oLo, oHi = F.box(F.byId[row.id], other, row.turn)
			if k == site.key or meet(lo, hi, oLo, oHi) then
				return true
			end
		end
	end
	return false
end

-- The cell a ray points at, for a piece of that kind: snapped, and pushed back inside the room. nil = it points at nothing.
-- step = the grid it clicks to (F.CELL, or a multiple of it).
function F.aim(id: string, turn: number, from: Vector3, dir: Vector3, step: number?): string?
	local item = F.byId[id]
	local best, bestT, bestIn
	for surface, s in SURFACE do
		if s.mount ~= item.mount then
			continue
		end
		local p, d, plane
		if s.y then
			p, d, plane = from.Y, dir.Y, if surface == "c" then 0 else s.y
		elseif surface == "n" then
			p, d, plane = from.Z, dir.Z, LO.Z
		else
			p, d, plane = from.X, dir.X, if surface == "w" then LO.X else HI.X
		end
		local t = if math.abs(d) < 1e-4 then -1 else (plane - p) / d
		if t <= 0 then
			continue
		end
		local at = from + dir * t
		local inside = s.y ~= nil or (at.Y > 0 and at.Y < HI.Y + 1 and at.X > LO.X - 1 and at.X < HI.X + 1 and at.Z > LO.Z - 1 and at.Z < HI.Z + 1)
		-- the nearest wall that is really hit; failing that the nearest plane, clamped
		if not best or (inside and not bestIn) or (inside == bestIn and t < bestT) then
			best, bestT, bestIn = surface, t, inside
		end
	end
	if not best then
		return nil
	end
	local at = from + dir * bestT
	-- Its box around the origin of the surface says how close to the edges the middle may come.
	local lo, hi = F.box(item, F.site(best .. "0_0"), turn)
	local function snap(want: number, below: number, above: number, min: number, max: number): number
		local first, last = math.ceil((min + below) / F.CELL - 1e-3), math.floor((max - above) / F.CELL + 1e-3)
		local wide = step or F.CELL
		return math.clamp(cell(math.round(want / wide) * wide), first, math.max(first, last)) * F.CELL
	end
	local x, z = snap(at.X, -lo.X, hi.X, LO.X, HI.X), snap(at.Z, -lo.Z, hi.Z, LO.Z, HI.Z)
	if SURFACE[best].y then
		return key(best, x, z)
	end
	return key(best, if best == "n" then x else z, snap(at.Y, -lo.Y, hi.Y, LO.Y, HI.Y))
end

-- The key of the piece a ray hits first. mine = only this player's.
function F.pick(layout, from: Vector3, dir: Vector3, mine: number?): string?
	local best, bestT = nil, math.huge
	for k, row in layout.places do
		if mine and row.uid ~= mine then
			continue
		end
		local lo, hi = F.box(F.byId[row.id], F.site(k), row.turn)
		local near, far = 0, bestT
		for _, axis in { "X", "Y", "Z" } do
			local p, d = (from :: any)[axis], (dir :: any)[axis]
			local a, b = (lo :: any)[axis], (hi :: any)[axis]
			if math.abs(d) < 1e-6 then
				if p < a or p > b then
					far = -1
				end
			else
				local t0, t1 = (a - p) / d, (b - p) / d
				near, far = math.max(near, math.min(t0, t1)), math.min(far, math.max(t0, t1))
			end
		end
		if near <= far and near < bestT then
			best, bestT = k, near
		end
	end
	return best
end

----------------------------------------------------------------------------------------------------
local function whole(n)
	return type(n) == "number" and n >= 0 and n <= 1e9 and n % 1 == 0
end

local function valid(item, site, turn)
	return item and site and item.mount == site.mount and whole(turn) and turn < F.turns(site)
end

-- The fixed spots in their own order, then the grid by name: everybody walks a layout the same way.
local function ordered(placed): { string }
	local keys = {}
	for _, site in F.spots do
		if placed[site.key] then
			table.insert(keys, site.key)
		end
	end
	local grid = {}
	for k in placed do
		if type(k) == "string" and not F.bySpot[k] then
			table.insert(grid, k)
		end
	end
	table.sort(grid)
	return table.move(grid, 1, #grid, #keys + 1, keys)
end
F.ordered = ordered

-- Inventory counts include installed copies. Placing one never transfers ownership.
function F.available(p, id)
	local left = (p.furniture or {})[id] or 0
	for _, row in p.placed or {} do
		if row.id == id then
			left -= 1
		end
	end
	return left
end

function F.load(p, data)
	p.stamps = if whole(data.stamps) then data.stamps else 0
	p.furniture, p.placed = {}, {}
	if type(data.furniture) == "table" then
		for id, n in data.furniture do
			if F.byId[id] and whole(n) and n > 0 then
				p.furniture[id] = n
			end
		end
	end
	if type(data.placed) == "table" then
		local count = 0
		for _, k in ordered(data.placed) do
			local row, site = data.placed[k], F.site(k)
			if type(row) == "table" and valid(F.byId[row.id], site, row.turn) and F.available(p, row.id) > 0
				and not fits(F.byId[row.id], site, row.turn) then
				p.placed[k] = { id = row.id, turn = row.turn }
				count += 1
				if count == F.LIMIT then
					break
				end
			end
		end
	end
end

-- Crew join order breaks ties. A covered piece is only hidden here, never erased in its owner's save.
function F.layout(crew, profiles)
	local layout = { count = 0, mood = 0, places = {} }
	local seen = {}
	for _, player in crew do
		local placed = profiles[player].placed or {}
		for _, k in ordered(placed) do
			local row, site = placed[k], F.site(k)
			if site and not crowded(layout.places, F.byId[row.id], site, row.turn) then
				layout.places[k] = { uid = player.UserId, id = row.id, turn = row.turn }
				if not seen[row.id] then
					seen[row.id] = true
					layout.mood = math.min(F.MOOD, layout.mood + F.byId[row.id].mood)
				end
				layout.count += 1
				if layout.count == F.LIMIT then
					return layout
				end
			end
		end
	end
	return layout
end

function F.earn(p, n)
	p.stamps = (p.stamps or 0) + n
end

local function draw(rng, odds)
	local ticket = rng:NextInteger(1, 100)
	for tier, chance in odds do
		ticket -= chance
		if ticket <= 0 then
			local group = buckets[tier]
			return group[rng:NextInteger(1, #group)]
		end
	end
	error("Decor chances must sum to 100")
end

-- What runs past in the opening show (client/HudReel): n designs with the box's own odds, the one that was won at `at`.
function F.strip(box, won: string, rng, n: number, at: number): { string }
	local out = {}
	for i = 1, n do
		out[i] = if i == at then won else draw(rng, box.odds)
	end
	return out
end

-- Shared with the editor. The server calls this again against the live layout at commit.
function F.check(p, layout, uid, id, from, to, turn): string?
	local placed = p.placed or {}
	local item, site = F.byId[id], F.site(to)
	if not item then
		return "Unknown decoration"
	end
	if from ~= nil then
		local old = placed[from]
		if not old or old.id ~= id then
			return "That piece moved"
		end
	elseif F.available(p, id) < 1 then
		return "No spare copies"
	end
	if not valid(item, site, turn) then
		return "That spot doesn't fit"
	end
	local why = fits(item, site, turn)
	if why then
		return why
	end
	local here = layout.places[from]
	local own = here and here.uid == uid
	if crowded(layout.places, item, site, turn, if own then from else nil) or crowded(placed, item, site, turn, from) then
		return "Something is in the way"
	end
	if layout.count >= F.LIMIT and not own then
		return "Salon full. Store a piece first."
	end
	if from == nil then
		local n = 0
		for _ in placed do
			n += 1
		end
		if n >= F.LIMIT then
			return "Your layout is full. Store a piece first."
		end
	end
	return nil
end

-- Called under Shift's player, room and rate checks. No yields. Replace maps on write
-- so an earlier save, room snapshot or queued request can't edit this revision.
-- buys = this player may buy random boxes (server/Gifts).
function F.request(p, layout, uid, arg, rng, buys: boolean?)
	if type(arg) ~= "table" or arg.revision ~= (p.buildRevision or 0) then
		return false, "Your collection changed. Try again."
	end
	local reply
	if arg.action == "open" then
		local box = F.boxById[if arg.free == true then "ribbon" else arg.box]
		if not box then
			return false, "Unknown box"
		elseif arg.free == true then
			if F.free(p) < 1 then
				return false, "No free boxes left."
			end
		elseif not buys then
			return false, "Gift boxes aren't sold here."
		elseif (p.cash or 0) < box.price then
			return false, "Not enough cash for the " .. box.name .. "."
		end
		reply = draw(rng, box.odds)
		if arg.free == true then
			p.stamps -= F.COST
		else
			p.cash -= box.price
		end
		local owned = table.clone(p.furniture or {})
		owned[reply] = (owned[reply] or 0) + 1
		p.furniture = owned
	elseif arg.action == "place" or arg.action == "store" then
		local placed = table.clone(p.placed or {})
		if arg.action == "store" then
			local row = placed[arg.from]
			if not row or row.id ~= arg.id then
				return false, "That piece moved"
			end
		else
			local why = F.check(p, layout, uid, arg.id, arg.from, arg.to, arg.turn)
			if why then
				return false, why
			end
		end
		if arg.from ~= nil then
			placed[arg.from] = nil
		end
		if arg.action == "place" then
			placed[arg.to] = { id = arg.id, turn = arg.turn }
		end
		p.placed = placed
	else
		return false, "Unknown action"
	end
	p.buildRevision = arg.revision + 1
	return true, reply
end

function F.selfTest()
	for _, box in F.boxes do
		local sum = 0
		for tier, chance in box.odds do
			sum += chance
			assert(#buckets[tier] > 0 or chance == 0, box.id)
		end
		assert(sum == 100 and #box.odds == #F.rarities and box.price > 0, box.id .. " odds")
	end
	assert(F.site("f-0_0") == nil and F.site("f01_0") == nil and F.site("f0_0 ") == nil and F.site("q1_1") == nil and F.site(5) == nil)
	assert(F.site("w3_20").at.Position == Vector3.new(LO.X, 10, 1.5))
	-- Every design has room somewhere on the grid; what aims there stands there, and is found again by pointing at it.
	for _, item in F.items do
		local free = 0
		for x = LO.X, HI.X, 2 do
			for y = if item.mount == "wall" then 1 else LO.Z, if item.mount == "wall" then HI.Y else HI.Z, 2 do
				local from, dir = Vector3.new(x, 7, -5), nil
				if item.mount == "wall" then
					dir = Vector3.new(x, y, LO.Z) - from
				else
					dir = Vector3.new(x, if item.mount == "ceiling" then HI.Y else 0, y) - from
				end
				local k = F.aim(item.id, 0, from, dir)
				local site = F.site(k)
				assert(site and site.mount == item.mount, item.id .. " aimed at " .. tostring(k))
				local why = fits(item, site, 0)
				assert(why ~= "It doesn't fit in the room there", item.id .. " at " .. k)
				free += if why then 0 else 1
			end
		end
		assert(free >= 6, item.id .. " has room only " .. free .. " times")
	end
	assert(F.aim("rabbit_block", 0, Vector3.new(-18.4, 9, -12.6), Vector3.new(0, -1, 0), 2) == key(string.sub(F.aim("rabbit_block", 0, Vector3.new(-18.4, 9, -12.6), Vector3.new(0, -1, 0)) :: string, 1, 1), -18, -12))
	-- The reel shows the odds on the label: over a long strip every rarity comes as often as it says, and the prize is where it stops.
	for _, box in F.boxes do
		local ticket, seen = 0, {}
		local rng = { NextInteger = function(_, lo, hi)
			if hi == 100 then
				ticket = ticket % 100 + 1
				return ticket
			end
			return lo
		end }
		local strip = F.strip(box, "royal_broadcast", rng, 1001, 501)
		assert(#strip == 1001 and strip[501] == "royal_broadcast")
		table.remove(strip, 501)
		for _, id in strip do
			seen[F.byId[id].tier] = (seen[F.byId[id].tier] or 0) + 1
		end
		for tier, chance in box.odds do
			assert((seen[tier] or 0) == chance * 10, box.id .. " strip")
		end
	end
	for a, site in F.spots do
		for b = a + 1, #F.spots do
			for _, i in F.items do
				for _, j in F.items do
					if i.mount == site.mount and j.mount == F.spots[b].mount and i.tier >= 3 and j.tier >= 3 then
						local aLo, aHi = F.box(i, site, 0)
						local bLo, bHi = F.box(j, F.spots[b], 0)
						assert(not meet(aLo, aHi, bLo, bHi), i.id .. " meets " .. j.id .. " at " .. site.key .. " and " .. F.spots[b].key)
					end
				end
			end
		end
	end
	return true
end

return F
