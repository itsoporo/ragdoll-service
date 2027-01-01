-- The punch card and the doorstep presents, on the server (rules: shared/Daily). The client may only say "I am punching in" and "open it":
-- the day, the hole and the pay are worked out here, inside the one account write that also marks the day as used. So two devices, a
-- rejoin or a server hop find it used, and a crash after it loses nothing: the slot takes what it is owed at its next load (Daily.collect).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Orders = require(Shared.Orders)
local MetaConfig = require(Shared.MetaConfig)
local Rules = require(Shared.Daily)
local Slots = require(Shared.Slots)
local Stylist = require(Shared.Stylist)
local Analytics = require(script.Parent.Analytics)
local Meta = require(script.Parent.Meta)
local Room = require(script.Parent.Room)
local Save = require(script.Parent.Save)

local Daily = {}

local AGAIN = 15 -- seconds between tries while the store does not answer
local pending = setmetatable({}, { __mode = "k" }) -- [player] = {prof, slot, days, bonus}: punched, not in the store yet
local opening = setmetatable({}, { __mode = "k" }) -- [player] = true while a present is being opened
local buckets = setmetatable({}, { __mode = "k" })
local stays = setmetatable({}, { __mode = "k" }) -- [player] = {day, at = os.time() when their playtime gift is ready, seen = the last second they were here}
local claiming = setmetatable({}, { __mode = "k" }) -- [player] = true while it is being opened

-- The hook for extras: what a punch's cash is multiplied by. server/Shift gives it server/Staff's.
Daily.multiplier = function(_player: Player, _punch: boolean?): (number, number?)
	return 1, nil
end
local function bonusOf(player: Player, punch: boolean?): (number, number?)
	local ok, n, later = pcall(Daily.multiplier, player, punch)
	return if ok and type(n) == "number" and n == n then math.clamp(n, 1, 3) else 1, later
end

local function today(): number
	return os.time() // 86400
end

-- Their own profile and account, when the card is theirs to punch: loaded, not a test salon or a demo, and not in the first lesson.
local function real(player: Player)
	local prof, acc = Room.profiles[player], Save.record(player)
	if not prof or not acc or prof.demo or prof.testSlot or player:GetAttribute("TestingSalon") or Orders.wantsTutorial(prof) then
		return nil
	end
	return prof, acc
end

local function view(player: Player)
	local prof, acc = real(player)
	return prof and Rules.view(acc, player.UserId, today(), prof, Meta.memory(prof), bonusOf(player))
end

-- What the account holds for this slot goes into its profile. Called when a slot is loaded too: the last server may have died in between.
function Daily.collect(player: Player, prof)
	local acc = Save.record(player)
	if acc and not prof.demo and not prof.testSlot then
		Rules.claim(acc, Save.slotOf(player), prof, Meta.memory(prof))
	end
end

-- Booked: into the till and the store room, and on every screen that shows them.
local function land(player: Player, prof, what: string)
	Daily.collect(player, prof)
	local due = Save.claim(player, prof)
	if due > 0 then
		Stylist.life(prof).earned += due
		Analytics.cash(player, due, prof.cash, "Gameplay", what)
	end
	Room.profile(player)
	task.spawn(Save.save, player, prof)
end

-- Every day still owed, into an account that is being written. Safe to run again: a day that is in there is skipped.
local function settle(acc, p)
	local got
	for _, day in p.days do
		local base, meta = Config.dailyBonus(Config.tierFor(p.prof.unlocked)), Meta.memory(p.prof)
		local prize = Rules.punch(acc, p.slot, day, base, p.bonus, meta, p.prof.perks)
		if prize and p.later then -- unknown during an outage: book the base now and reserve just this hole's difference
			local extra = (Rules.prize(prize.hole, day, base, p.later, meta).cash or 0) - (prize.cash or 0)
			local k = tostring(p.slot)
			acc.staffDue = acc.staffDue or {}
			acc.staffDue[k] = (acc.staffDue[k] or 0) + extra
		end
		got = prize or got
	end
	return got
end

-- They clocked in, or began another day in the salon (it may be past midnight UTC by then). Yields; does nothing if today is punched.
function Daily.punch(player: Player)
	local prof, acc = real(player)
	local day = today()
	if not prof or acc.daily.day >= day then
		return
	end
	local p = pending[player]
	if p and p.prof == prof then -- the store is down: today waits behind the day that is waiting already
		if p.days[#p.days] < day then
			table.insert(p.days, day)
		end
		return
	end
	p = { prof = prof, slot = Save.slotOf(player), days = { day } }
	pending[player] = p
	p.bonus, p.later = bonusOf(player, true)
	-- (Left, or in another slot: the save that closes this one books it, Save.settle.)
	while pending[player] == p and Room.profiles[player] == prof do
		local got
		local written = Save.account(player.UserId, player, function(a)
			got = settle(a, p)
			return got ~= nil
		end)
		if written and Room.profiles[player] == prof then
			land(player, prof, "punchCard")
			Net.get().Shop:FireClient(player, "daily", view(player), got, Room.face(player) ~= prof)
		end
		if written and written.daily.day >= p.days[#p.days] then
			pending[player] = nil
		elseif not written then
			task.wait(AGAIN)
		end
	end
end

-- -> what the TODAY sheet shows now, and what was in the present (nil: nothing opened; then maybe why).
local function open(player: Player)
	local prof, acc = real(player)
	if not prof or opening[player] then
		return view(player)
	end
	local day, slot, meta = today(), Save.slotOf(player), Meta.memory(prof)
	local gift = Rules.present(player.UserId, day, acc.daily.gift, prof, meta, Config.dailyBonus(Config.tierFor(prof.unlocked)))
	if not gift then
		return view(player)
	end
	opening[player] = true
	local booked = false
	local written = Save.account(player.UserId, player, function(a)
		booked = Rules.open(a, slot, day, gift, prof.perks)
		return booked
	end)
	opening[player] = nil
	if written and Room.profiles[player] == prof then
		land(player, prof, "doorstep")
	end
	return view(player), if written and booked then gift else nil, if written then nil else "The door is stuck. Try again in a moment!"
end

----------------------------------------------------------------------------------------------------
local function stayCash(prof): number
	return Config.STAY.times * Config.dailyBonus(Config.tierFor(prof.unlocked))
end

-- The playtime gift: Config.STAY.secs in the game on one UTC day, once a day for the account, whatever the slot or the server. The time is
-- kept here; the client only hears when it is ready (player attribute "StayAt", server time; nil = none today) and what is in it ("StayCash"), and may say "open it".
-- shortcut: the time so far goes into the account when they leave, so a server that crashes loses this visit's. Write it now and then if that hurts.
local function stay(player: Player)
	local prof, acc = Room.profiles[player], Save.record(player)
	if not prof or not acc or prof.demo or prof.testSlot then
		return -- (the clock runs on, and is read again back in their own salon)
	end
	local t, now, day = stays[player], os.time(), today()
	if not t or t.day < day and (t.at > t.seen or acc.stayDay >= t.day) then -- (one that was ready at midnight waits)
		t = { day = day, at = now + Config.STAY.secs - Slots.stayed(acc, day), seen = now }
		stays[player] = t
	end
	t.day, t.seen = day, now
	local offered = acc.stayDay < day and real(player) ~= nil
	player:SetAttribute("StayCash", if offered then stayCash(prof) else nil)
	player:SetAttribute("StayAt", if offered then t.at else nil)
end

-- -> the cash that was in it, or nil: not yet, had it, or the store does not answer (then it is booked by the next try or as they leave).
local function openStay(player: Player): number?
	local prof, acc = real(player)
	local t, day = stays[player], today()
	if not prof or not t or claiming[player] or acc.stayDay >= day or os.time() < t.at - 1 then -- (1: the client's clock is not quite ours)
		return nil
	end
	claiming[player] = true
	local cash = stayCash(prof)
	local ok, booked = pcall(Save.daily, player, day, cash, "stayDay")
	claiming[player] = nil
	if not ok or not booked then
		return nil
	end
	player:SetAttribute("StayAt", nil)
	if Room.profiles[player] == prof then
		land(player, prof, "stayGift")
	end
	return cash
end

local function allow(player: Player): boolean
	local t = os.clock()
	local b = buckets[player] or { tokens = 8, t = t }
	buckets[player] = b
	b.tokens, b.t = math.min(8, b.tokens + (t - b.t)), t
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

-- The owner's test salon (server/OwnerTools): a card, a doorstep and a calendar of its own, by the same rules. Only in memory: it never
-- goes near Save.account. Until OwnerTools asks for one there is none.
local tests = setmetatable({}, { __mode = "k" }) -- [test profile] = {day, acc}

-- act = what a player can do ("get", "punch", "open") or "reset", "next" (another day, goals done and punched), "full" (six holes, six days
-- in a row), "present" (on to the next day that somebody leaves one). -> as request
function Daily.test(player: Player, act: string)
	local prof = Room.profiles[player]
	if not prof or not prof.demo or not prof.testSlot then
		return nil
	end
	local t, meta, slot = tests[prof], Meta.memory(prof), prof.testSlot
	if not t or act == "reset" then
		t = { day = today(), acc = Slots.clean(nil) }
		tests[prof] = t
		prof.claimed, prof.perks, meta.streak.n, meta.streak.last = 0, 0, 0, 0
	end
	local d, base = t.acc.daily, Config.dailyBonus(Config.tierFor(prof.unlocked))
	local bonus = if player:GetAttribute("Staff") then 1.1 else 1
	local function waiting()
		return Rules.present(player.UserId, t.day, d.gift, prof, meta, base)
	end
	local hole, gift
	if act == "full" then
		d.day, d.n, meta.streak.n, meta.streak.last = t.day, 6, 6, t.day
	elseif act == "next" then
		t.day += 1
		meta.streak.n, meta.streak.last = meta.streak.n + 1, t.day
	elseif act == "present" then
		MetaConfig.recordVisit(meta, MetaConfig.REGULARS[1], { stars = 5, slaps = 0 })
		for _ = 1, 60 do -- (one day in three)
			if waiting() then
				break
			end
			t.day += 1
		end
	elseif act == "open" then
		gift = waiting()
		if gift then
			Rules.open(t.acc, slot, t.day, gift, prof.perks)
		end
	end
	if act == "next" or act == "punch" then
		hole = Rules.punch(t.acc, slot, t.day, base, bonus, meta, prof.perks)
	end
	if hole or gift then
		Rules.claim(t.acc, slot, prof, meta)
		Slots.claim(t.acc, slot, prof)
		Room.profile(player)
	end
	local shown = Rules.view(t.acc, player.UserId, t.day, prof, meta, bonus)
	if hole then
		Net.get().Shop:FireClient(player, "daily", shown, hole, false)
	end
	return shown, gift
end

-- "get", "punch", "open" or "stay" (the playtime gift: -> its cash). false = too fast; nil = no card for them now.
local function request(player: Player, action)
	if not allow(player) then
		return false
	elseif tests[Room.profiles[player]] and (action == "get" or action == "punch" or action == "open") then
		return Daily.test(player, action)
	elseif action == "punch" then
		task.spawn(Daily.punch, player)
		return false
	end
	if action == "stay" then
		return openStay(player)
	end
	local t0 = os.clock()
	while player.Parent and not Room.profiles[player] and os.clock() - t0 < 60 do -- the title is up before the salon is loaded
		task.wait(0.25)
	end
	if action == "open" then
		return open(player)
	end
	return view(player)
end

function Daily.start()
	Save.awaitPunch = function(player, prof)
		local p = pending[player]
		while p and p.prof == prof and not p.bonus do task.wait(0.1) end
	end
	Save.settle = function(player, acc, slot, prof)
		local p = pending[player]
		if p and p.prof == prof and p.slot == slot then
			settle(acc, p)
		end
	end
	Save.stayed = function(player, acc)
		local t = stays[player]
		if t then
			Slots.stay(acc, t.day, math.clamp(Config.STAY.secs - (t.at - t.seen), 0, Config.STAY.secs))
		end
	end
	Net.get().Daily.OnServerInvoke = request
	task.spawn(function()
		while true do
			for player in Room.profiles do
				stay(player)
			end
			task.wait(1)
		end
	end)
end

return Daily
