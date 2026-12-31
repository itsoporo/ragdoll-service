-- The crew goal of a shared day (rules: shared/CrewGoal). server/Shift says what happens; the goal is s.crewGoal, and Room key "goal" is
-- what everybody who sees the salon knows of it: {done, need, met, by = {userId}}, nil = none.
-- Off in Compete: there everybody serves their own copy of the customer against the others, so nobody can help. It comes back with Co-op.
-- The cash is as much as the daily bonus, by the tier of the helper's own save, once per account and real day (Save.daily "crewDay").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Orders = require(Shared.Orders)
local Rules = require(Shared.CrewGoal)
local Slots = require(Shared.Slots)
local Stylist = require(Shared.Stylist)
local Analytics = require(script.Parent.Analytics)
local Room = require(script.Parent.Room)
local Save = require(script.Parent.Save)

local CrewGoal = {}

local RETRY = 30 -- seconds between tries to pay somebody who has gone, while the store does not answer

local function today(): number
	return os.time() // 86400
end

local function toast(p: Player, text: string)
	Net.get().Shop:FireClient(p, "toast", text)
end

-- What the goal would still pay them today.
local function worth(p: Player): number
	local prof = Room.profiles[p]
	if not prof or prof.demo or Save.paidDay(p, "crewDay") >= today() then
		return 0
	end
	return Config.dailyBonus(Config.tierFor(prof.unlocked))
end

-- What a helper is owed if the goal is reached, kept from when they helped: they may be gone by then.
local function claimOf(p: Player)
	return { slot = Save.slotOf(p), cash = worth(p) }
end

local function toServe(s): number
	local left = s.shift.size - s.shift.spawned
	for _, c in s.chairs do
		left += if c.done then 0 else 1
	end
	return left
end

local function pay(p: Player, g)
	local prof, cash = Room.profiles[p], worth(p)
	g.paid[p.UserId] = cash -- at once: the write takes a moment, and an outage only delays it (Save.daily)
	if cash == 0 then
		toast(p, "Crew goal done!")
		return
	end
	task.spawn(function()
		if not Save.daily(p, today(), cash, "crewDay") or Room.profiles[p] ~= prof then
			return -- (gone meanwhile: it waits in their slot)
		end
		local due = Save.claim(p, prof)
		Stylist.life(prof).earned += due
		Analytics.cash(p, due, prof.cash, "Gameplay", "crewGoal")
		Room.profile(p)
		toast(p, "Crew goal done: +$" .. cash .. (if Room.face(p) == prof then "!" else " into your own salon's till!"))
		Save.save(p, prof)
	end)
end

-- A helper who has left the game: into the account, for the save they helped with. It is in the till when they load that.
local function send(uid: number, g, claim)
	g.paid[uid] = claim.cash
	if claim.cash == 0 then
		return
	end
	local day = today()
	task.spawn(function()
		-- shortcut: a server that closes during an outage forgets this one, a queue in MemoryStore if that ever matters
		while not Save.account(uid, Players:GetPlayerByUserId(uid), function(acc)
			return Slots.daily(acc, claim.slot, day, claim.cash, "crewDay")
		end) do
			task.wait(RETRY)
		end
	end)
end

-- Everybody who did their part: in this salon, in another one by now, or gone.
local function settle(g)
	if not Rules.met(g) then
		return
	end
	local here = {}
	for p in Room.profiles do
		here[p.UserId] = p
	end
	for uid, claim in g.by do
		if g.paid[uid] then
			continue
		elseif here[uid] then
			pay(here[uid], g)
		else
			send(uid, g, claim)
		end
	end
end

-- Somebody who left has worked on a customer still in the chair: whether two began this is only known at the bell.
local function inHand(s): boolean
	for _, c in s.chairs do
		if c.crewed and not c.done then
			return true
		end
	end
	return false
end

-- The people, the mode or the day changed. newcomer = who just came in.
function CrewGoal.refresh(s, newcomer: Player?)
	local g = s.crewGoal
	local on = s.mode ~= "compete" and (#s.crew > 1 or g ~= nil and (Rules.helpers(g) >= Rules.CREW or inHand(s))) -- the last one here may finish what two began
	local fresh = on and not s.shared.goal and s.shift.open
	if fresh then
		g = g or Rules.new()
		s.crewGoal = g
		g.need = Rules.need(g, toServe(s))
	end
	local shown = on and g ~= nil and g.need > 0
	if shown or s.shared.goal then
		Room.set(s, "goal", if shown then Rules.view(g) else nil)
	end
	if not shown then
		return
	end
	settle(g)
	for p in if fresh then s.present elseif newcomer and s.shift.open then { [newcomer] = true } else {} do
		if not Room.away(s, p) and not g.by[p.UserId] and toServe(s) > 0 then
			local cash = worth(p)
			toast(p, "Crew goal today: " .. Rules.STARS .. "+ stars x" .. g.need .. "." .. (if cash > 0 then " Help with one of them for +$" .. cash .. "!" else ""))
		end
	end
end

-- A day opens. What a crew did on a day that its owner cut short by leaving still counts.
function CrewGoal.start(s)
	local g = s.crewGoal
	if g and g.carry then
		g.carry = nil
	else
		s.crewGoal = nil
	end
	if s.shared.goal then
		Room.set(s, "goal", nil)
	end
	CrewGoal.refresh(s)
end

-- Their fair share of the work on a customer, as the bell asks. Holding the head, or ringing for somebody else, is no work.
local function worked(c, p: Player, here): boolean
	return (c.work[p] or 0) > 0 and Orders.mayFinish(c.work, p, here)
end

-- A customer was served. here = who was there for it.
function CrewGoal.served(s, c, result, here)
	local g = s.crewGoal
	if s.shared.goal and s.shift.open and not result.unpaid and result.stars >= Rules.STARS then
		g.done += 1
		for uid, claim in c.crewed or {} do
			g.by[uid] = claim
		end
		for p in here do
			if worked(c, p, here) then
				g.by[p.UserId] = claimOf(p)
			end
		end
	end
	CrewGoal.refresh(s)
end

-- Somebody is about to stop working here: their part of a customer the others will finish counts.
function CrewGoal.leaving(s, p: Player)
	for _, c in s.chairs do
		if not (c.done or c.only) and worked(c, p, s.present) then
			c.crewed = c.crewed or {}
			c.crewed[p.UserId] = claimOf(p)
		end
	end
end

-- The owner's test salon (server/OwnerTools): `done` customers of a goal that two made-up people worked on. They count as paid, so that
-- nobody's account hears of it; a test profile is worth nothing (worth).
function CrewGoal.test(s, p: Player, done: number)
	local g = Rules.new()
	g.need, g.done = Rules.MOST, done
	g.by, g.paid = { [-1] = {}, [-2] = {} }, { [-1] = 0, [-2] = 0 }
	if done >= g.need then
		g.by[p.UserId] = claimOf(p)
	end
	s.crewGoal = g
	CrewGoal.refresh(s)
end

-- For the closing card (client/HudDay). cash = what they got today for this one, 0 = they had it already.
function CrewGoal.card(s, p: Player)
	local view = s.shared.goal
	return view and { done = view.done, need = view.need, met = view.met, helped = s.crewGoal.by[p.UserId] ~= nil, cash = s.crewGoal.paid[p.UserId] }
end

return CrewGoal
