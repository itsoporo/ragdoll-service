-- The group owner's private, disposable salon. No user ids, amounts, customer data or profile paths from the client.
local GroupService = game:GetService("GroupService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Furnishings = require(Shared.Furnishings)
local MetaConfig = require(Shared.MetaConfig)
local Orders = require(Shared.Orders)
local Pets = require(Shared.Pets)
local Slots = require(Shared.Slots)
local Stylist = require(Shared.Stylist)
local SurpriseList = require(Shared.Surprises).LIST
local CallList = require(Shared.Callers).LIST
local Room = require(script.Parent.Room)
local Save = require(script.Parent.Save)
local Passes = require(script.Parent.Passes)
local CrewGoal = require(script.Parent.CrewGoal)
local Daily = require(script.Parent.Daily)
local Meta = require(script.Parent.Meta)
local Staff = require(script.Parent.Staff)
local Surprises = require(script.Parent.Surprises)
local Vip = require(script.Parent.Vip)

local OwnerTools = {}
local sessions = {} -- [Player] = {realSlot, passes, slots}; never part of an account or save
local checking = {}
local LESSONS = {} -- every unlock with a how-to (client/HUD GUIDES), in buying order; hair styles have none
for _, u in Config.UNLOCKS do
	if u.id ~= "starter" and (u.job or not Orders.STYLES[u.services[1]]) then
		table.insert(LESSONS, u)
	end
end

-- The user id of the group's owner; nil = not a group's game, or Roblox does not answer. Yields.
function OwnerTools.ownerId(): number?
	if game.CreatorType ~= Enum.CreatorType.Group or game.CreatorId <= 0 then
		return nil
	end
	local ok, group = pcall(GroupService.GetGroupInfoAsync, GroupService, game.CreatorId)
	return if ok and type(group) == "table" and group.Id == game.CreatorId and type(group.Owner) == "table" then group.Owner.Id else nil
end

local function owner(p: Player): boolean
	if checking[p] or p.UserId <= 0 then
		return false
	end
	checking[p] = true
	local id = OwnerTools.ownerId()
	checking[p] = nil
	return id == p.UserId
end

local function temporary(slot, off, blank)
	local prof = Save.default()
	-- Enough earned decorations to exercise placement. This profile can never be written.
	prof.demo, prof.testSlot, prof.stamps = true, slot, 30
	prof.off = table.clone(off or {})
	prof.served = if blank then 0 else 5
	return prof
end

function OwnerTools.clear(p: Player)
	if sessions[p] then
		sessions[p] = nil
		Passes.simulate(p, nil)
		p:SetAttribute("Staff", nil) -- (Staff.test: the real answer is asked for again)
	end
end

local function status(session, prof)
	return {
		slot = prof.testSlot, day = prof.day, cash = prof.cash,
		passes = session and table.clone(session.passes),
		lesson = session and LESSONS[(session.lesson or 0) % #LESSONS + 1].name, -- the one NEXT shows
	}
end

-- Available only instead of the real save picker, never in addition to it.
local function slots(p: Player, prof)
	local session = sessions[p]
	local list, coop = {}, {}
	local function line(n)
		return if session.slots[n] then Slots.summary(session.slots[n], os.time()) else false
	end
	for n = 1, Slots.count(session.passes.moreSlots, prof.testSlot) do
		list[n] = line(n)
	end
	for i = 1, Slots.COOP do
		coop[i] = line(Slots.ALL + i)
	end
	return { at = prof.testSlot, list = list, coop = coop, test = true }
end

-- Chair 1 gets somebody who wants just `u`, in the salon as it is the day `u` was bought (a better tool would take its place).
local function newest(p: Player, s, prof, ctx, u): string?
	if Config.hides(u, prof.off) then
		return "Turn this service on in House Rules first."
	end
	prof.unlocked, prof.early = {}, nil
	for _, item in Config.UNLOCKS do
		prof.unlocked[item.id] = true
		if item == u then
			break
		end
	end
	prof.noTutorial, prof.served = true, math.max(prof.served, 5)
	prof.fresh = { u.id }
	s.lastChair[p] = 1 -- the fresh customer comes to chair 1
	ctx.customer(s)
	return nil
end

-- Closing time after a good day's work. Like the first lesson, the card's tour is skipped: CLOSE DAY NOW in a reset test slot shows it.
-- after = the minigame dealt before the one to try: the day's event must not deal its own.
local function closing(p: Player, s, prof, ctx, after: string?)
	prof.noTutorial, prof.closingSeen, prof.served = true, true, math.max(prof.served, 5)
	ctx.restart(s)
	if after then
		prof.afterLast = after
		Room.set(s, "event", nil)
		Room.profile(p) -- (before the card: NAP RAID goes straight on to the game)
	end
	s.tally[p] = { cash = 140, served = 3, stars = 14, visits = { 5, 4, 5 }, best = { name = "Gertrude", total = 97, stars = 5 } }
	ctx.evening(s)
end

local function mask(p: Player, s, prof, ctx, dry: boolean): string?
	local why = newest(p, s, prof, ctx, Config.UNLOCK_BY_ID.mask)
	if why then
		return why
	end
	local function coat(c)
		ctx.coat(s, c)
	end
	if dry then
		local c = s.chairs[1]
		coat(c)
		c.maskAt -= 60
		ctx.redraw(s) -- (a customer who comes with a mask on: client/CustomerView has it set)
	else
		ctx.seated(s, p, coat)
	end
	return nil
end

local function vip(s, prof, ctx, session)
	prof.noTutorial, prof.served, prof.fresh = true, math.max(prof.served, 5), nil
	Vip.call(s, prof, session.vip or 0)
	session.vip = (session.vip or 0) + 1
	ctx.customer(s)
end

local function crew(p: Player, s, prof, ctx, done: number)
	if not s.shift.open then
		prof.noTutorial, prof.served = true, math.max(prof.served, 5)
		ctx.customer(s)
	end
	CrewGoal.test(s, p, done)
end

-- One of each new thing to look at (client/HudPause has a key for every one). Reached only through request's checks, with a test profile.
-- (p, s, prof, ctx, session) -> why not
OwnerTools.actions = {
	["kit:pores"] = true, ["kit:strips"] = true, ["kit:handtrim"] = true, ["kit:clippers"] = true, -- (newest)
	["kit:spray"] = function(p, s, prof, ctx) -- (not sold: everybody has it from the start)
		local why = newest(p, s, prof, ctx, Config.UNLOCK_BY_ID.brush)
		if not why then
			s.chairs[1].order.guide = "spray"
			ctx.redraw(s)
		end
		return why
	end,
	vipPay = function(p, s, prof, ctx, session) -- the VIP goes home happy: the receipt that pays double
		local c = s.chairs[1]
		if not (s.shift.open and c and c.order.vip and not c.done) then
			vip(s, prof, ctx, session)
		end
		ctx.seated(s, p, function(sat)
			ctx.serve(s, p, sat)
		end)
	end,
	maskWet = function(p, s, prof, ctx) return mask(p, s, prof, ctx, false) end,
	maskDry = function(p, s, prof, ctx) return mask(p, s, prof, ctx, true) end,
	cream = function(p, s, prof, ctx)
		local why = newest(p, s, prof, ctx, Config.UNLOCK_BY_ID.mask) -- (sells the face cream too)
		if not why then
			local order = s.chairs[1].order
			order.services = { { kind = "moisturize", label = Orders.KIND_LABEL.moisturize } }
			order.line, order.guide = "Just the face cream today, please!", nil
			ctx.redraw(s)
		end
		return why
	end,
	crewNear = function(p, s, prof, ctx) crew(p, s, prof, ctx, 2) end,
	crewDone = function(p, s, prof, ctx) crew(p, s, prof, ctx, 3) end,
	month = function(_, s, prof, ctx)
		prof.day, prof.tasted = math.min(prof.day + 30, 999), nil
		ctx.restart(s)
	end,
	dailyNext = function(p) Daily.test(p, "next") end,
	dailyFull = function(p) Daily.test(p, "full") end,
	dailyReset = function(p) Daily.test(p, "reset") end,
	present = function(p) Daily.test(p, "present") end,
	staffIn = function(p) Staff.test(p, true) end,
	staffOut = function(p) Staff.test(p, false) end,
	card = function(p, _, prof, _, session)
		session.passes.fancyCard = true
		prof.card = prof.card or "candy,heart"
		Passes.simulate(p, session.passes)
	end,
	gloves = function(p, _, prof, _, session) -- the next design each time
		session.passes.matchingGloves = true
		Passes.simulate(p, session.passes)
		local at = table.find(MetaConfig.PAIRS, Meta.memory(prof).equip.glove) or 0
		Meta.dress(p, MetaConfig.PAIRS[at % #MetaConfig.PAIRS + 1])
	end,
	pin = function(_, _, prof) -- the next stamp they have not earned
		local stats, open, at = Stylist.stats(prof), {}, 0
		for _, b in Config.BADGES do
			if not Stylist.has(stats, b) then
				table.insert(open, b.id)
				at = if b.id == prof.pin then #open else at
			end
		end
		prof.pin = open[at % math.max(#open, 1) + 1]
		return if prof.pin then nil else "Every stamp is earned."
	end,
	closing = function(p, s, prof, ctx) closing(p, s, prof, ctx) end,
	truckFirst = function(p, s, prof, ctx)
		prof.truckSeen = nil
		Room.profile(p) -- (before the card, which loads the truck)
		closing(p, s, prof, ctx)
	end,
	truckAgain = function(p, s, prof, ctx)
		prof.truckSeen = true
		Room.profile(p)
		closing(p, s, prof, ctx)
	end,
	choices = function(p, s, prof, ctx) -- early enough for two offers, on a day that sells them
		prof.unlocked, prof.early, prof.fresh = {}, nil, nil
		for _, item in Config.UNLOCKS do
			prof.unlocked[item.id] = true
			if item.id == "pores" then
				break
			end
		end
		prof.cash, prof.day = math.max(prof.cash, 5000), math.max(Config.saleDay(prof), 1)
		closing(p, s, prof, ctx)
	end,
	fly = function(p, s, prof, ctx)
		closing(p, s, prof, ctx, if Config.AFTER.nap then "nap" else "wig")
	end,
	wig = function(p, s, prof, ctx)
		closing(p, s, prof, ctx, "fly")
	end,
	nap = function(p, s, prof, ctx) -- (client/HudPause goes straight to its card)
		closing(p, s, prof, ctx, "wig")
	end,
	top = function(_, _, prof) -- the Grand Spa with everything the shop sells, and one of every decoration to place
		for _, item in Config.UNLOCKS do
			prof.unlocked[item.id] = true
		end
		prof.early, prof.decor = nil, {}
		for _, d in Config.DECOR do
			prof.decor[d.id] = true
		end
		prof.chair, prof.cape = Config.GEAR.chair[#Config.GEAR.chair].id, Config.GEAR.cape[#Config.GEAR.cape].id
		prof.furniture = table.clone(prof.furniture)
		for _, item in Furnishings.items do
			if not item.retired then
				prof.furniture[item.id] = prof.furniture[item.id] or 1
			end
		end
	end,
	drip = function(_, s, prof, ctx) -- The Dump with its leak
		prof.unlocked, prof.early, prof.fresh, prof.repairs = { starter = true }, nil, nil, {}
		prof.noTutorial, prof.served = true, math.max(prof.served, 5)
		ctx.customer(s)
	end,
	pet = function(_, s, prof, ctx) -- the next one each time
		prof.pets = {}
		local at = 0
		for i, item in Pets.items do
			prof.pets[item.id] = true
			at = if item.id == prof.pet then i else at
		end
		prof.pet = Pets.items[at % #Pets.items + 1].id
		ctx.furnish(s)
	end,
}

-- Two Phones: "call" = whoever would ring, "call:gum" = that one and another.
OwnerTools.actions.call = function(_, s, prof, ctx, _, id)
	prof.noTutorial, prof.served, prof.spraySeen, prof.fresh = true, math.max(prof.served, 5), true, nil
	for _ = 1, 9 do -- (it takes somebody who comes for a haircut, with no lesson)
		ctx.customer(s, id or true)
		if s.chairs[1].call then
			return nil
		end
	end
	return "Nobody rang. Try again!"
end
for _, caller in CallList do
	OwnerTools.actions["call:" .. caller.id] = function(p, s, prof, ctx, session)
		return OwnerTools.actions.call(p, s, prof, ctx, session, caller.id)
	end
end

-- "surprise:gum": a plain haircut with that one at the first snips (the lost property: in their hair already), met for the first time again.
for _, def in SurpriseList do
	OwnerTools.actions["surprise:" .. def.id] = function(p, s, prof, ctx)
		prof.noTutorial, prof.served, prof.spraySeen = true, math.max(prof.served, 5), true
		prof.unlocked.brush, prof.fresh = true, { "brush" } -- (whoever comes for the brush has a haircut)
		if prof.surprises then
			prof.surprises[def.id] = nil
		end
		s.lastChair[p] = 1
		Room.profile(p)
		ctx.customer(s)
		local c = s.chairs[1]
		prof.fresh, c.fresh, c.order.guide, c.order.lent = nil, nil, nil, nil
		Surprises.force(c, def.id)
		ctx.redraw(s)
	end
end
-- Tilly's sandwich, out of anybody's hair.
OwnerTools.actions.sandwich = function(p, s, prof, ctx)
	OwnerTools.actions["surprise:gum"](p, s, prof, ctx)
	s.chairs[1].surprise, s.chairs[1].testSnack = nil, true
	ctx.redraw(s)
end

function OwnerTools.request(p: Player, command, stream, ctx, slot)
	local s, prof = Room.of(p), ctx.profiles[p]
	if type(command) ~= "string" or #command > 24 or not s or not prof or not stream or s.stream[p] ~= stream
		or not owner(p) then
		return nil
	end
	-- The group lookup yields. Recheck the same player, profile, salon and visit to it before every operation.
	if not p.Parent or Room.of(p) ~= s or s.stream[p] ~= stream or ctx.profiles[p] ~= prof
		or s.host ~= p or #s.crew ~= 1 or not s.playing[p] or s.mode == "compete" then
		return nil
	end
	local session = sessions[p]
	if command == "check" then
		return status(session, prof)
	elseif (command == "start" or command == "film") and not session and not prof.demo then -- film: as new, so its PUNCH IN plays the opening
		session = { realSlot = Save.slotOf(p), passes = {}, slots = {} }
		local test = temporary(1, prof.off, command == "film")
		session.slots[1] = test
		ctx.close(p) -- release the real profile with its current checkpoint, before enabling mock passes
		sessions[p] = session
		Passes.simulate(p, session.passes)
		ctx.enter(p, test)
		return status(session, test)
	end
	if not session or not prof.demo or not prof.testSlot or session.slots[prof.testSlot] ~= prof then
		return nil
	end
	if command == "slots" then
		return slots(p, prof)
	elseif command == "exit" then
		ctx.close(p)
		OwnerTools.clear(p)
		ctx.open(p, session.realSlot, true)
		return true
	elseif command == "slot" or command == "reset" then
		local n = if command == "reset" then prof.testSlot else slot
		if type(n) ~= "number" or Slots.pick(n, Slots.count(session.passes.moreSlots, prof.testSlot)) ~= n then
			return nil
		end
		if command == "reset" or not session.slots[n] then
			session.slots[n] = temporary(n, prof.off, command == "reset")
		end
		ctx.close(p)
		ctx.enter(p, session.slots[n])
		return status(session, session.slots[n])
	elseif command == Config.STARTER.pass or command == "friendPair" then -- the Starter Pack, and a made-up friend's gloves (server/PairGloves)
		session.passes[command] = not session.passes[command]
		if command == Config.STARTER.pass and session.passes[command] then
			prof.cash = math.min(1000000, prof.cash + Config.STARTER.cash)
		end
		Passes.simulate(p, session.passes)
	elseif Config.PASSES[command] then
		if command == "moreSlots" and prof.testSlot > Slots.FREE and prof.testSlot <= Slots.ALL then
			return false, "Open test slot 1 to 4 first."
		end
		session.passes[command] = not session.passes[command]
		Passes.simulate(p, session.passes)
	elseif command == "cash" then
		prof.cash = math.min(1000000, prof.cash + 10000)
	elseif command == "unlock" then
		for _, item in Config.UNLOCKS do
			prof.unlocked[item.id] = true
		end
		prof.early = nil
		prof.noTutorial, prof.served = true, math.max(prof.served, 5)
	elseif command == "tomorrow" or command == "yesterday" or command == "week" then
		prof.day = math.clamp(prof.day + (if command == "week" then 7 elseif command == "tomorrow" then 1 else -1), 1, 999)
		prof.tasted = nil -- day 2 lends a late tool again (Shared.Taste)
		ctx.restart(s)
	elseif command == "close" then
		if not s.shift.open then
			return false, "The day is already done."
		end
		ctx.evening(s)
	elseif command == "customer" or command == "wash" or command == "pimples" or command == "teeth" then
		if command ~= "customer" then
			if Config.hides(Config.UNLOCK_BY_ID[command], prof.off) then
				return false, "Turn this service on in House Rules first."
			end
			prof.unlocked[command] = true
		end
		prof.noTutorial, prof.served = true, math.max(prof.served, 5)
		prof.fresh = if command == "customer" then nil else { command }
		ctx.customer(s)
	elseif command == "vip" then -- today's Daily VIP; again: tomorrow's, and so on through the looks
		vip(s, prof, ctx, session)
	elseif command == "lesson" then
		local u
		for _ = 1, #LESSONS do
			session.lesson = (session.lesson or 0) % #LESSONS + 1
			u = LESSONS[session.lesson]
			if not Config.hides(u, prof.off) then
				break
			end
		end
		local why = newest(p, s, prof, ctx, u)
		if why then
			return false, why
		end
	elseif command == "time" or command == "empty" then
		local c = s.chairs[1]
		if not c or c.done then
			return false, "Seat a customer first."
		end
		c.drained = if command == "time" then 0 else c.order.patience * 10
		s.stoneAt = 0
		ctx.mood(s)
	elseif OwnerTools.actions[command] then
		local act = OwnerTools.actions[command]
		local why = if act == true then newest(p, s, prof, ctx, Config.UNLOCK_BY_ID[string.sub(command, 5)]) else act(p, s, prof, ctx, session)
		if why then
			return false, why
		end
	else
		return nil
	end
	ctx.refresh(s, p, prof)
	return status(session, prof)
end

return OwnerTools
