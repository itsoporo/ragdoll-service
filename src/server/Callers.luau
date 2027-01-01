-- Callers, server side (the rules: Shared.Callers). Once a salon day, before a plain haircut that is not the first, a VIP or somebody who came for a
-- purchase: two phones ring, and whoever is answered comes, with their twist. Called from Shift, which also sees them in.
-- c.call = {two ids} while it rings: till = when both hang up, rang = a screen showed it, snub = which of them was hung up on last time. Once answered: c.order.call = their id.
-- Goes out with the customer (Shift info) and as Shop("call", chair, {visit, i, id}) once it is over; i = nil: nobody was answered.
-- From a client, {t = "call"}: k = "ring" (it is on my screen), "pick" (i = 1 or 2), "over" (I let it ring).
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Rules = require(Shared.Callers)
local Silly = require(Shared.Surprises)
local SalonEvents = require(Shared.SalonEvents)
local Analytics = require(script.Parent.Analytics)
local Reactions = require(script.Parent.Reactions)
local Room = require(script.Parent.Room)
local Surprises = require(script.Parent.Surprises)

local Callers = {}

local rng = Random.new()

-- Shift.spawnCustomer: is the next one somebody who rings first? (s.testCall: the owner's test salon wants it now.)
function Callers.due(s): boolean
	return s.testCall ~= nil or Config.CALLS and s.mode ~= "compete" and next(s.playing) ~= nil and s.shift.spawned >= 1 and not s.shift.had.call
end

local function able(s, order)
	local event = SalonEvents.byId(s.shared.event or "") or {}
	local can = {}
	for _, caller in Rules.LIST do
		local ok = true
		if caller.surprise then
			ok = Silly.BY_ID[caller.surprise].ready
		elseif caller.sneezeBoost then
			ok = not event.sneezeBoost and Reactions.fits(s, caller)
		elseif caller.floppyBoost then
			ok = not event.floppyBoost
		elseif caller.id == "thirsty" then
			ok = order.canThirst == true
		end
		can[caller.id] = ok or nil
	end
	return can
end

-- Shift.seat: who rings for this customer, or nil.
function Callers.offer(s, c)
	local test = s.testCall
	s.testCall = nil
	if not Silly.eligible(c.order, Silly.DAY) then
		return nil
	end
	local owner = Room.owner(s)
	local prof = owner and Room.profiles[owner] or {}
	local last = prof.call
	local snub = last and last.snub
	local a, b = Rules.pair(rng, able(s, c.order), {
		first = last == nil, pick = last and last.pick, snub = snub, sure = Surprises.owed(s), met = prof.surprises,
	})
	if Rules.BY_ID[test or ""] then
		a, b = test, if test == "remote" then "phone" else "remote"
	end
	if not a then
		return nil
	end
	s.shift.had.call = true
	return { a, b, snub = if a == snub then 1 elseif b == snub then 2 else nil, till = if c.waiting == "cover" then math.huge else Room.now(s) + Rules.SECS + Rules.GRACE }
end

local function log(c, what: string, who: string?)
	for p in Room.here(c.salon) do
		if c.salon.playing[p] then
			Analytics.call(p, what, who)
		end
	end
end

-- It is over: i = which one was answered, nil = neither.
function Callers.close(chair: number, c, i: number?)
	local s, call = c.salon, c.call
	local id = i and call[i]
	c.call, c.order.call = nil, id
	Room.tell(s, "call", chair, { visit = c.visit, i = i, id = id })
	if not id then
		if call.rang then
			log(c, "Ignored")
		end
		Surprises.roll(s, chair, c) -- (somebody ordinary, who may still have something in their hair)
		return
	end
	log(c, "Picked", id)
	local owner = Room.owner(s)
	if owner then
		Room.profiles[owner].call = { pick = id, snub = call[3 - i :: number] }
	end
	local caller = Rules.BY_ID[id]
	if caller.surprise then
		Surprises.promise(s, chair, c, caller.surprise, caller.turn)
	elseif id == "thirsty" then
		c.thirstAt = c.order.patience * 0.15
	end
end

-- Shift.onOp: visit and chair have been checked. True = it is over, and which one they answered.
function Callers.onOp(c, op): (boolean, number?)
	local s, call = c.salon, c.call
	if op.k == "ring" then
		if not call.rang then
			call.rang, call.till = true, Room.now(s) + Rules.SECS + Rules.GRACE
			log(c, "Offered")
		end
	elseif op.k == "pick" and (op.i == 1 or op.i == 2) then
		return true, op.i
	elseif op.k == "over" and #s.crew == 1 then
		return true
	end
	return false
end

return Callers
