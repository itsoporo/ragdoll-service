-- Surprises: now and then something silly happens in the middle of a haircut (contract: design/SURPRISES.md). This is the list of them
-- and the rules both sides go by. server/Surprises decides when one comes, checks every move and pays; client/Surprises shows it.
-- Each surprise's own rules are in Shared.surprises.<Name>, its looks and hands in client/surprises/<Name>.
local defs = script.Parent:WaitForChild("surprises")

local Surprises = {}

Surprises.CHANCE = 0.2 -- of the haircuts that may have one
Surprises.DAY = 4 -- never before this salon day...
Surprises.SURE = { day = 2, id = "property" } -- ...but for this one: once that day, for certain; the VIP has day 3 (server/Surprises)
Surprises.START = { 0.15, 0.55 } -- how much of the haircut is done by then: the server picks a spot in between...
Surprises.LATE = 0.85 -- ...and past this much it stays away
Surprises.CUTTING = 1.5 -- it starts within so many seconds of a snip, never out of nowhere
Surprises.SECS = 60 -- the longest any of them may hold the timer
Surprises.SNACK = 6 -- strokes of the scissors into the very first haircut until the sandwich springs out (Config.SANDWICH)
Surprises.SHARE = 0.35 -- the most any of them may pay, of the order's price

Surprises.LIST = {
	require(defs:WaitForChild("Property")),
	require(defs:WaitForChild("Phone")),
	require(defs:WaitForChild("Gum")),
}
Surprises.BY_ID = {}
for _, def in Surprises.LIST do
	Surprises.BY_ID[def.id] = def
end

-- May this customer have one at all? Only a plain haircut, with no lesson and nothing on loan.
function Surprises.eligible(order, day: number): boolean
	if day < Surprises.DAY or order.tutorial or order.guide or order.lent then
		return false
	end
	for _, s in order.services do
		if s.kind == "haircut" then
			return true
		end
	end
	return false
end

-- roll = 0 to 1. last = the id this salon had before: not the same one twice running, unless it is the only one. Nil: none is ready.
function Surprises.pick(roll: number, last: string?)
	local pool, total, spare = {}, 0, nil
	for _, def in Surprises.LIST do
		if def.ready and def.id == last then
			spare = def
		elseif def.ready then
			table.insert(pool, def)
			total += def.weight
		end
	end
	roll *= total
	for _, def in pool do
		roll -= def.weight
		if roll < 0 then
			return def
		end
	end
	return pool[#pool] or spare
end

-- A move as a client sent it, or nil: {k = what, i = which one, p = 0 to 1, at = a place in the head's own space}. Nothing else gets through.
function Surprises.clean(a)
	if type(a) ~= "table" or type(a.k) ~= "string" or #a.k > 12 then
		return nil
	end
	local i, p, at = a.i, a.p, a.at
	if i ~= nil and not (type(i) == "number" and i % 1 == 0 and i >= 0 and i < 1e4)
		or p ~= nil and not (type(p) == "number" and p >= 0 and p <= 1)
		or at ~= nil and not (typeof(at) == "Vector3" and at.Magnitude <= 20) then -- (nan fails every one of these)
		return nil
	end
	return { k = a.k, i = i, p = p, at = at }
end

-- Whole dollars for an outcome. part = how much of it was done (nil = all).
function Surprises.pay(def, outcome: string, part: number?, price: number): number
	return math.ceil(price * (def.bonus[outcome] or 0) * math.clamp(part or 1, 0, 1) - 1e-6)
end

-- Points off the score for an outcome (the phone: smacked). Taken once, by the server.
function Surprises.cost(def, outcome: string): number
	return def.cost and def.cost[outcome] or 0
end

-- Saved with the slot: {[id] = true} for each one whose lesson this player had. Nil = none.
function Surprises.cleanSeen(saved)
	local out = {}
	for id in if type(saved) == "table" then Surprises.BY_ID else {} do
		out[id] = if saved[id] == true then true else nil
	end
	return if next(out) then out else nil
end

function Surprises.selfTest()
	local cut = { services = { { kind = "pimples" }, { kind = "haircut" } } }
	assert(Surprises.BY_ID[Surprises.SURE.id].sits and Surprises.SURE.day < Surprises.DAY, "the sure one waits for nothing")
	assert(Surprises.eligible(cut, 4) and not Surprises.eligible(cut, 3), "from day 4")
	assert(not Surprises.eligible({ services = { { kind = "pimples" } } }, 9), "only on a haircut")
	for _, k in { "tutorial", "guide", "lent" } do
		assert(not Surprises.eligible({ services = cut.services, [k] = "x" }, 9), "not with a lesson: " .. k)
	end
	assert(Surprises.clean({ k = "pull", p = 0.5, i = 2, at = Vector3.new(0, 3, 0), bonus = 99 }).bonus == nil, "nothing extra")
	for _, bad in { false, {}, { k = 1 }, { k = string.rep("x", 13) }, { k = "a", p = 0 / 0 }, { k = "a", p = 2 }, { k = "a", i = 0.5 }, { k = "a", i = 0 / 0 }, { k = "a", at = 1 }, { k = "a", at = Vector3.new(0 / 0, 0, 0) }, { k = "a", at = Vector3.new(99, 0, 0) } } do
		assert(not Surprises.clean(bad), "junk")
	end
	assert(Surprises.cleanSeen(nil) == nil and Surprises.cleanSeen({ junk = true, gum = 1 }) == nil and Surprises.cleanSeen({ gum = true }).gum)

	local ready = {}
	for i, def in Surprises.LIST do
		local id = def.id
		ready[i] = def.ready
		assert(#id <= 12 and Surprises.BY_ID[id] == def, "one id each: " .. id)
		assert(def.weight > 0 and def.every > 0 and def.secs > 0 and def.secs <= Surprises.SECS, id .. ": numbers")
		for outcome, share in def.bonus do
			assert(share >= 0 and share <= Surprises.SHARE, id .. " pays too much for " .. outcome)
		end
		for outcome, points in def.cost or {} do
			assert(outcome ~= "late" and points % 1 == 0 and points >= 0 and points <= 3, id .. " costs too much for " .. outcome)
		end
		assert(def.bonus.late == nil, id .. ": running out of time pays nothing")
		assert(#def.steps > 0, id .. " needs a lesson")
		for _, s in def.steps do
			assert(s.title and select(2, string.gsub(s.text, "%S+", "")) <= 10, id .. ": keep the note to about eight words")
		end
		for seed = 1, 20 do
			local state = def.new(Random.new(seed))
			assert(type(state) == "table" and def.done(state, 0) == nil, id .. " is over before it starts")
			assert(not def.act(state, { k = "junk" }, 1), id .. " takes any move")
		end
	end
	for _, def in Surprises.LIST do
		def.ready = false
	end
	assert(Surprises.pick(0.5) == nil, "none ready, none comes")
	Surprises.LIST[2].ready = true
	assert(Surprises.pick(0.5, Surprises.LIST[2].id) == Surprises.LIST[2], "the only one")
	for _, def in Surprises.LIST do
		def.ready = true
	end
	local seen = {}
	for n = 0, 99 do
		local def = Surprises.pick(n / 100, "gum")
		assert(def.id ~= "gum", "not twice running")
		seen[def.id] = true
	end
	assert(seen.property and seen.phone, "each of the others gets a turn")
	for i, def in Surprises.LIST do
		def.ready = ready[i]
	end
	assert(Surprises.pay({ bonus = { found = 0.2 } }, "found", nil, 10) == 2 and Surprises.pay({ bonus = { found = 0.2 } }, "found", 0.5, 11) == 2
		and Surprises.pay({ bonus = {} }, "late", nil, 50) == 0, "whole dollars")
end

return Surprises
