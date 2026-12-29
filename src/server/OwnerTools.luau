-- The group owner's private, disposable salon. No user ids, amounts, customer data or profile paths from the client.
local GroupService = game:GetService("GroupService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Slots = require(Shared.Slots)
local Room = require(script.Parent.Room)
local Save = require(script.Parent.Save)
local Passes = require(script.Parent.Passes)

local OwnerTools = {}
local sessions = {} -- [Player] = {realSlot, passes, slots}; never part of an account or save
local checking = {}

local function owner(p: Player): boolean
	if checking[p] or game.CreatorType ~= Enum.CreatorType.Group or game.CreatorId <= 0 or p.UserId <= 0 then
		return false
	end
	checking[p] = true
	local ok, group = pcall(GroupService.GetGroupInfoAsync, GroupService, game.CreatorId)
	checking[p] = nil
	return ok and type(group) == "table" and group.Id == game.CreatorId
		and type(group.Owner) == "table" and group.Owner.Id == p.UserId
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
	end
end

local function status(session, prof)
	return {
		slot = prof.testSlot, day = prof.day, cash = prof.cash,
		passes = session and table.clone(session.passes),
	}
end

-- Available only instead of the real save picker, never in addition to it.
local function slots(p: Player, prof)
	local session = sessions[p]
	local list = {}
	for n = 1, Slots.count(session.passes.moreSlots, prof.testSlot) do
		list[n] = if session.slots[n] then Slots.summary(session.slots[n], os.time()) else false
	end
	return { at = prof.testSlot, list = list, test = true }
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
	elseif command == "start" and not session and not prof.demo then
		session = { realSlot = Save.slotOf(p), passes = {}, slots = {} }
		local test = temporary(1, prof.off, false)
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
	elseif Config.PASSES[command] then
		if command == "moreSlots" and prof.testSlot > Slots.FREE then
			return false, "Open test slot 1–4 first."
		end
		session.passes[command] = not session.passes[command]
		Passes.simulate(p, session.passes)
	elseif command == "cash" then
		prof.cash = math.min(1000000, prof.cash + 10000)
	elseif command == "unlock" then
		for _, item in Config.UNLOCKS do
			prof.unlocked[item.id] = true
		end
		prof.noTutorial, prof.served = true, math.max(prof.served, 5)
	elseif command == "tomorrow" or command == "yesterday" or command == "week" then
		prof.day = math.clamp(prof.day + (if command == "week" then 7 elseif command == "tomorrow" then 1 else -1), 1, 999)
		ctx.restart(s)
	elseif command == "customer" or command == "wash" or command == "pores" or command == "pimples" or command == "teeth" then
		if command ~= "customer" then
			if Config.hides(Config.UNLOCK_BY_ID[command], prof.off) then
				return false, "Turn this service on in House Rules first."
			end
			prof.unlocked[command] = true
		end
		prof.noTutorial, prof.served = true, math.max(prof.served, 5)
		prof.fresh = if command == "customer" then nil else { command }
		ctx.customer(s)
	elseif command == "time" or command == "empty" then
		local c = s.chairs[1]
		if not c or c.done then
			return false, "Seat a customer first."
		end
		c.drained = if command == "time" then 0 else c.order.patience * 10
		s.stoneAt = 0
		ctx.mood(s)
	else
		return nil
	end
	ctx.refresh(s, p, prof)
	return status(session, prof)
end

return OwnerTools
