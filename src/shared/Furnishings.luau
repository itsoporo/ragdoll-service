-- Stamp decorations. The server owns the book and the dice. Clients use the same spots,
-- odds and availability rules for previews. No world positions or prices cross the wire.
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

-- Fixed clearances fit the largest design of each kind, including its rotating parts.
-- Keys are save data. Don't renumber them when changing the order in the picker.
F.spots, F.bySpot = {}, {}
F.mounts = { floor = {}, counter = {}, wall = {}, ceiling = {} }
local function spot(key, mount, name, x, y, z, yaw)
	local site = { key = key, mount = mount, name = name, at = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0) }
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

local function whole(n)
	return type(n) == "number" and n >= 0 and n <= 1e9 and n % 1 == 0
end

local function valid(item, site, turn)
	return item and site and item.mount == site.mount and whole(turn) and turn < F.turns(site)
end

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
		for _, site in F.spots do
			local row = data.placed[site.key]
			if type(row) == "table" and valid(F.byId[row.id], site, row.turn) and F.available(p, row.id) > 0 then
				p.placed[site.key] = { id = row.id, turn = row.turn }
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
		for _, site in F.spots do
			local row = placed[site.key]
			if row and not layout.places[site.key] then
				layout.places[site.key] = { uid = player.UserId, id = row.id, turn = row.turn }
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

local function draw(rng)
	local ticket = rng:NextInteger(1, 100)
	for i, tier in F.rarities do
		ticket -= tier.chance
		if ticket <= 0 then
			local group = buckets[i]
			return group[rng:NextInteger(1, #group)]
		end
	end
	error("Decor chances must sum to 100")
end

-- Shared with the editor. The server calls this again against the live layout at commit.
function F.check(p, layout, uid, id, from, to, turn): string?
	local placed = p.placed or {}
	if not F.byId[id] then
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
	if not valid(F.byId[id], F.bySpot[to], turn) then
		return "That spot doesn't fit"
	end
	local other = layout.places[to]
	if (other and (to ~= from or other.uid ~= uid)) or (placed[to] and to ~= from) then
		return "That spot is taken"
	end
	local here = layout.places[from]
	if layout.count >= F.LIMIT and not (here and here.uid == uid) then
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
function F.request(p, layout, uid, arg, rng)
	if type(arg) ~= "table" or arg.revision ~= (p.buildRevision or 0) then
		return false, "Your collection changed. Try again."
	end
	local reply
	if arg.action == "roll" then
		if (p.stamps or 0) < F.COST then
			return false, "Earn more Stamps by serving customers."
		end
		local id = draw(rng)
		local owned = table.clone(p.furniture or {})
		owned[id] = (owned[id] or 0) + 1
		p.stamps, p.furniture, reply = p.stamps - F.COST, owned, id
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

return F
