-- A taste of a late tool: on Day 1's second customer you get a clay mask + peel preview (with Day 2 as fallback if missed).
-- It is lent for that customer only: order.lent = its tool id. Nothing is owned, scored or paid for it, and the timer waits while you play (server/Shift).
-- The owner's profile.tasted = true once they had their turn. Compete, which is about the score, lends nothing.
local Config = require(script.Parent.Config)

local Taste = {}

Taste.FIRST_DAY = 1
Taste.DAY = 2
Taste.LAST = if Config.CALLS then 3 else 2 -- (two phones ring for day 1's second customer, and maybe for day 2's: a day more to have it)
Taste.CLOCK = 3 -- on this customer the timer runs for this many seconds after each bit of ordered work, and stands still otherwise

-- unlock: what is teased. does: the one thing it may do here (no tooth gems: those are worth tips in some neighbourhoods).
-- weight: how often it is picked among unowned tools (the clay mask + peel gets the biggest share).
local TOOLS = {
	{ id = "maskbrush", unlock = "clay", weight = 3, does = function(op)
		return (op.t == "paint" and op.layer == "mask") or op.t == "peel"
	end },
	{ id = "toothbrush", unlock = "teeth", weight = 1, does = function(op)
		return op.t == "brush"
	end },
	{ id = "lipstick", unlock = "makeup", weight = 1, does = function(op)
		return op.t == "makeup" and op.kind == "lips"
	end },
	{ id = "cream", unlock = "mask", weight = 1, does = function(op)
		return op.t == "paint" and op.layer == "cream"
	end },
}
local BY_ID = {}
for _, t in TOOLS do
	BY_ID[t.id] = t
end

-- What to lend the next customer, or nil. Day 1's last customer previews the clay mask; Day 2 stays as fallback if Day 1 was missed.
-- busy: they already come to show what was just bought; that goes first, unless nobody else comes today. owned = what this salon has; pick = any whole number.
function Taste.offer(profile, day: number, busy: boolean, last: boolean, owned, pick: number): string?
	if profile.tasted or (busy and not last) then
		return nil
	end
	if day == Taste.FIRST_DAY then
		if not Config.CALLS and last and not Config.owns(Config.TOOL_BY_ID.maskbrush, owned) then
			return "maskbrush"
		end
		return nil
	elseif day < Taste.DAY or day > Taste.LAST then
		return nil
	end
	local free, total = {}, 0
	for _, t in TOOLS do
		if not Config.owns(Config.TOOL_BY_ID[t.id], owned) then
			table.insert(free, t)
			total += t.weight or 1
		end
	end
	if total == 0 then
		return nil
	end
	local roll = pick % total
	for _, t in free do
		roll -= t.weight or 1
		if roll < 0 then
			return t.id
		end
	end
	return free[#free].id
end

-- Is this op (Shift's sanitized one) somebody playing with the lent tool?
function Taste.allows(order, op): boolean
	local t = BY_ID[order.lent]
	return t ~= nil and t.does(op)
end

-- Does the timer run? workedAt = the last bit of ordered work, nil = none yet.
function Taste.ticks(order, workedAt: number?, now: number): boolean
	return not order.lent or (workedAt ~= nil and now - workedAt < Taste.CLOCK)
end

-- The unlock that brings a lent tool for good.
function Taste.unlock(id: string)
	return Config.UNLOCK_BY_ID[BY_ID[id].unlock]
end

function Taste.selfTest()
	local new = { starter = true, brush = true }
	local seen, counts = {}, {}
	for pick = 1, 12 do
		local id = Taste.offer({}, 2, false, false, new, pick) :: string
		seen[id], counts[id] = true, (counts[id] or 0) + 1
	end
	assert(seen.maskbrush and seen.toothbrush and seen.lipstick and seen.cream, "each of them gets its turn")
	assert(counts.maskbrush > counts.toothbrush and counts.maskbrush > counts.lipstick and counts.maskbrush > counts.cream, "the clay mask is offered most often")
	assert(Taste.offer({}, 1, false, true, new, 1) == (if Config.CALLS then nil else "maskbrush"), "day 1 customer 2 previews the clay mask, unless two phones ring")
	assert(not Taste.offer({}, 1, false, false, new, 1), "day 1 earlier customer waits")
	assert(not Taste.offer({}, 1, false, true, { starter = true, clay = true }, 1), "never lends mask if owned")
	assert(not Taste.offer({ tasted = true }, 1, false, true, new, 1), "once on day 1 too")
	assert(not Taste.offer({}, Taste.LAST + 1, false, true, new, 1), "no later than that")
	assert(not Taste.offer({ tasted = true }, 2, false, true, new, 1), "once")
	assert(not Taste.offer({}, 2, true, false, new, 1) and Taste.offer({}, 2, true, true, new, 1), "a purchase goes first, the day's last customer has both")
	for pick = 1, 12 do
		assert(Taste.offer({}, 2, false, false, { starter = true, teeth = true, pores = true, clay = true }, pick) == "lipstick", "never one the salon has (a franchise kit)")
	end
	local all = {}
	for _, u in Config.UNLOCKS do
		all[u.id] = true
	end
	assert(not Taste.offer({}, 2, false, true, all, 1), "nothing left to lend")
	local order = { lent = "toothbrush" }
	assert(Taste.allows(order, { t = "brush" }) and not Taste.allows(order, { t = "gem" }) and not Taste.allows(order, { t = "makeup", kind = "lips" }), "only what was lent")
	assert(Taste.allows({ lent = "lipstick" }, { t = "makeup", kind = "lips" }) and not Taste.allows({ lent = "lipstick" }, { t = "makeup", kind = "blush" }))
	assert(Taste.allows({ lent = "cream" }, { t = "paint", layer = "cream" }) and not Taste.allows({ lent = "cream" }, { t = "paint", layer = "mask" }))
	assert(Taste.allows({ lent = "maskbrush" }, { t = "paint", layer = "mask" }) and Taste.allows({ lent = "maskbrush" }, { t = "peel", q = 1 }) and not Taste.allows({ lent = "maskbrush" }, { t = "paint", layer = "cream" }))
	assert(not Taste.allows({}, { t = "brush" }) and not Taste.allows({ lent = "junk" }, { t = "brush" }), "nobody else")
	assert(Taste.ticks({}, nil, 10) and not Taste.ticks(order, nil, 10) and Taste.ticks(order, 9, 10) and not Taste.ticks(order, 5, 10), "the timer")
	for _, t in TOOLS do
		assert(Config.TOOL_BY_ID[t.id] and Config.owns(Config.TOOL_BY_ID[t.id], { [t.unlock] = true }), "teases what really brings it: " .. t.id)
	end
end

return Taste
