-- Player profiles in a DataStore, one per save slot, and one account record per player (Shared.Slots has the keys and what goes
-- where); silent in-memory fallback in unpublished places.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Furnishings = require(ReplicatedStorage.Shared.Furnishings)
local Lock = require(ReplicatedStorage.Shared.SaveLock)
local Orders = require(ReplicatedStorage.Shared.Orders)
local Repairs = require(ReplicatedStorage.Shared.Repairs)
local Slots = require(ReplicatedStorage.Shared.Slots)
local Stylist = require(ReplicatedStorage.Shared.Stylist)
local Passes = require(script.Parent.Passes)

local Save = {}

local STORE_NAME = "FloppySalon_v1"
local RETRIES = 4
local LOAD_WAIT = 5 -- seconds between load attempts while the last server still holds the profile, or data stores are down

local PERSISTENT = game.PlaceId ~= 0 -- an unpublished place has no data stores at all
local store
-- Opens the store, again on every use until it works: a server that starts during an outage must not settle for memory.
local function getStore()
	store = store or DataStoreService:GetDataStore(STORE_NAME)
	return store
end
local memory = {} -- key -> copy of a profile or an account (unpublished places only: survives rejoining the same server)
-- [Player] (not userId: a rejoin's new Player is another session) -> lock id, set only when the load succeeded (never
-- overwrite data we failed to read) and cleared by the last save
local canSave = {}
local slotOf = setmetatable({}, { __mode = "k" }) -- [Player] -> the slot they play
local accounts = setmetatable({}, { __mode = "k" }) -- [Player] -> their account record as this server last wrote it
local firstSalon = setmetatable({}, { __mode = "k" }) -- stable across account writes until release
local offline = setmetatable({}, { __mode = "k" }) -- [Player] -> true: their account lives in this server's memory only
local pendingDaily = setmetatable({}, { __mode = "k" }) -- [Player] = unconfirmed bonuses for the open slot
local saving = {} -- userId -> saves in flight or queued; a rejoin waits for them so it never loads a stale profile
local writing = {} -- userId -> true during a write: one at a time, so the last save really is the last
local loading = 0
local closing = false

function Save.default()
	return { cash = 0, unlocked = { starter = true }, stars = 0, served = 0, decor = {}, repairs = {}, chair = "stool", cape = "towel", day = 1, kit = 2, claimed = 0,
		stamps = 0, furniture = {}, placed = {} }
end

-- Before kit 2 a new salon had clippers, kitchen scissors, a spray bottle, buzz cuts and low fades; face wash brought the towel, and pore
-- suction the vacuum and an extractor. Whoever had those keeps them, with the rungs below.
local function keepOldTools(unlocked)
	local had = { "kitchen", "spray", "handtrim", "clippers" }
	if unlocked.wash then
		table.insert(had, "hottowel")
	end
	if unlocked.pores then
		table.move({ "clay", "tweezers", "skinvac" }, 1, 3, #had + 1, had)
	end
	for _, id in had do
		unlocked[id] = true
	end
end

local function sanitize(data)
	local p = Save.default()
	if type(data) ~= "table" then
		return p
	end
	p.cash = if type(data.cash) == "number" then math.max(0, math.floor(data.cash)) else 0
	Furnishings.load(p, data)
	p.stars = if type(data.stars) == "number" then data.stars else 0
	p.served = if type(data.served) == "number" then data.served else 0
	p.noTutorial = if data.noTutorial == true then true else nil -- skipped Tilly
	p.franchise = if type(data.franchise) == "number" then math.clamp(math.floor(data.franchise), 0, 99) else 0
	p.timeStone = if data.timeStone == true then true else nil -- bought with cash; a franchise does not take it (server/Rewind)
	p.unlocked = Orders.newSalon(p.franchise) -- franchises opened before neighbourhoods existed get their kit too
	p.claimed = if type(data.claimed) == "number" then data.claimed else 0 -- bought cash this slot has had (Shared.Slots)
	p.meta = if type(data.meta) == "table" then data.meta else nil -- regulars, book, goals, cosmetics; Meta.luau sanitizes it
	p.resume = if type(data.resume) == "table" then data.resume else nil -- decoded and detached before the first enter
	if type(data.grudges) == "table" then -- slapped customers who come back in a helmet (Reactions.luau)
		p.grudges = {}
		for _, g in data.grudges do
			if type(g) == "table" and type(g.name) == "string" and #g.name <= 40 and #p.grudges < 5 then
				local hex = function(s)
					return if type(s) == "string" and #s <= 8 then s else "ffffff"
				end
				table.insert(p.grudges, { name = g.name, skin = hex(g.skin), hair = hex(g.hair), eyes = hex(g.eyes) })
			end
		end
	end
	if type(data.unlocked) == "table" then
		for id, v in data.unlocked do
			if type(id) == "string" and v == true then
				p.unlocked[id] = true
			end
		end
	end
	p.fresh = Orders.cleanFresh(data.fresh, p.unlocked)
	-- saves from before the campaign have no day
	p.day = if type(data.day) == "number" and data.day >= 1 then math.floor(data.day) else Config.startDay(p.unlocked, p.served)
	local truck = data.truck -- the closing card, never a payment instruction
	if type(truck) == "table" and type(truck.n) == "number" and type(truck.target) == "number" and truck.target > 0
		and type(truck.cash) == "number" and type(truck.bonus) == "number" and type(truck.visits) == "table" then
		p.truck = truck
	end
	if type(data.decor) == "table" then -- bought decorations (Config.DECOR ids)
		for id, v in data.decor do
			if type(id) == "string" and v == true and #id <= 20 then
				p.decor[id] = true
			end
		end
	end
	if type(data.repairs) == "table" then -- bought repairs (Shared.Repairs ids)
		for id in Repairs.BY_ID do
			p.repairs[id] = if data.repairs[id] == true then true else nil
		end
	end
	p.chair, p.cape = Config.gearOf("chair", data.chair).id, Config.gearOf("cape", data.cape).id
	p.life = Stylist.clean(data.life, p) -- a save from before the card gets its numbers from the rest
	-- last: old tools say nothing about the day they got to or what they earned. (Nobody served yet: they start like anybody new.)
	if data.kit ~= 2 and p.served > 0 then
		keepOldTools(p.unlocked)
	end
	return p
end

local function retry(fn)
	local err
	for attempt = 1, RETRIES do
		local ok, a, b = pcall(fn)
		if ok then
			return true, a, b
		end
		err = a
		if attempt < RETRIES then -- no pointless wait after the last try (BindToClose budget)
			task.wait(attempt * 1.5)
		end
	end
	return false, err
end

-- One write to the account record: change(acc) edits it, whatever another server wrote meanwhile stays. Returns the record, or nil
-- when the store would not answer.
local function updateAccount(player: Player, change)
	local uid = player.UserId
	if offline[player] or not PERSISTENT then
		local acc = Slots.clean(accounts[player])
		change(acc, accounts[player] == nil)
		accounts[player], memory[Slots.accountKey(uid)] = acc, acc
		Passes.gifted(player, acc.passes)
		return acc
	end
	local ok, data = retry(function()
		return getStore():UpdateAsync(Slots.accountKey(uid), function(old)
			local acc = Slots.clean(old)
			change(acc, old == nil)
			return acc, { uid }
		end)
	end)
	if not ok then
		warn("[Save] account write failed for", uid, data)
		return nil
	end
	accounts[player] = Slots.clean(data)
	Passes.gifted(player, accounts[player].passes)
	return accounts[player]
end

-- Anybody's account record, by user id (gifts, codes): one UpdateAsync like updateAccount; change returning false writes nothing (a read).
-- player = that person when they are on this server: this server's copy of their record is then the one changed. nil = no answer.
function Save.account(uid: number, player: Player?, change)
	local key = Slots.accountKey(uid)
	if (player and offline[player]) or not PERSISTENT then
		local old = if player and accounts[player] then accounts[player] else memory[key]
		local acc = Slots.clean(old)
		if change(acc, old == nil) ~= false then
			memory[key] = acc
			if player then
				accounts[player] = acc
				Passes.gifted(player, acc.passes)
			end
		end
		return acc
	end
	local ok, data = retry(function()
		local seen
		local written = getStore():UpdateAsync(key, function(old)
			local acc = Slots.clean(old)
			seen = acc
			if change(acc, old == nil) == false then
				return nil
			end
			return acc, { uid }
		end)
		return written or seen
	end)
	if not ok then
		warn("[Save] account write failed for", uid, data)
		return nil
	end
	local acc = Slots.clean(data)
	if player and accounts[player] then
		accounts[player] = acc
		Passes.gifted(player, acc.passes)
	end
	return acc
end

-- 8 slots with the game pass, 4 without (what is in the other four then waits in the store). nil = Roblox does not say. May yield.
function Save.ownsMoreSlots(player: Player): boolean?
	return Passes.owns(player, "moreSlots")
end
function Save.slotCount(player: Player): (number, boolean)
	local more = Save.ownsMoreSlots(player)
	return Slots.count(more, Save.slotOf(player)), more == true
end
function Save.slotOf(player: Player): number
	return slotOf[player] or 1
end
-- [tostring(slot)] = Slots.summary, as of the last time each was closed.
function Save.slots(player: Player)
	return if accounts[player] then accounts[player].slots else {}
end

-- A save thrown away from the picker: a fresh salon goes over it (the store keeps the old version for 30 days). Robux cash
-- booked for that slot is paid out again to the fresh one (Slots.claim). false = it is open or still closing somewhere, or
-- the store did not answer.
function Save.delete(player: Player, n: number): boolean
	local uid = player.UserId
	if n == Save.slotOf(player) or not accounts[player] or (saving[uid] or 0) > 0 then
		return false
	end
	local key = Slots.key(uid, n)
	if offline[player] or not PERSISTENT then
		memory[key] = nil
	else
		local held = false
		local ok = retry(function()
			return getStore():UpdateAsync(key, function(old)
				held = type(old) == "table" and old.lock ~= nil and type(old.lockAt) == "number" and os.time() - old.lockAt < Lock.LEASE
				if held then
					return nil
				end
				return Save.default(), { uid }
			end)
		end)
		if not ok or held then
			return false
		end
	end
	return updateAccount(player, function(acc)
		acc.slots[tostring(n)] = nil
	end) ~= nil
end

-- What the account gives every slot: the settings, and bought cash this slot has not had yet.
local function dress(player: Player, profile)
	local acc = accounts[player]
	for name in Slots.SETTINGS do
		profile[name] = acc.settings[name]
	end
	Slots.claim(acc, slotOf[player], profile)
	return profile
end

-- A Robux purchase: booked in the account for the slot being played, once for all slots and servers. Yields. Returns true once it is
-- booked, now or before. Save.claim then moves what is due into the profile.
function Save.purchase(player: Player, id: string, cash: number, n: number): boolean
	return updateAccount(player, function(acc)
		Slots.grant(acc, id, n, cash)
	end) ~= nil
end
-- The bonus for the first shift of a real day: the same way, once per account and day. True if it was booked now. Yields.
function Save.daily(player: Player, day: number, cash: number): boolean
	local n, booked = Save.slotOf(player), false
	if not accounts[player] or accounts[player].paidDay >= day then
		return false -- (spares a write at every closing time)
	end
	-- Keep the first amount until confirmed. Release also books these under the slot lease,
	-- so an outage or shutdown while this call yields cannot strand a completed day.
	local pending = pendingDaily[player] or {}
	pendingDaily[player] = pending
	if not pending[1] or pending[#pending].day < day then
		table.insert(pending, { day = day, cash = cash })
	end
	local written = updateAccount(player, function(acc)
		booked = false
		for _, reward in pending do
			booked = Slots.daily(acc, n, reward.day, reward.cash) or booked
		end
	end)
	if written and pendingDaily[player] == pending and written.paidDay >= pending[#pending].day then
		pendingDaily[player] = nil
	end
	return written ~= nil and booked
end
function Save.claim(player: Player, profile): number
	if profile.demo then
		return 0
	end
	return Slots.claim(accounts[player], Save.slotOf(player), profile)
end

-- Loads a slot (nil = the one they played last) and makes it theirs.
-- Returns profile, persistent (false = memory only for this session), or nil when the player left before it loaded.
-- Keeps trying until the profile is ours: playing on defaults would be progress that is never saved. tell(text) = what is going on.
function Save.load(player: Player, tell: (string) -> (), slot: number?, firstId: string?)
	slotOf[player] = slot or 1
	-- Filming and testing: in Studio, ServerStorage.DemoProfile (a StringValue of profile JSON) is the salon played.
	-- It gets no save lock, so it is never written, and Meta keeps it off the leaderboards.
	local demo = RunService:IsStudio() and game:GetService("ServerStorage"):FindFirstChild("DemoProfile")
	if demo then
		local profile = sanitize(HttpService:JSONDecode(demo.Value))
		profile.demo = true
		accounts[player], offline[player] = Slots.clean(accounts[player]), true
		return profile, true
	end
	local uid = player.UserId
	local t0 = os.clock()
	while (saving[uid] or 0) > 0 and player.Parent do -- however long: that save holds the newest progress and the lock
		if os.clock() - t0 > LOAD_WAIT then
			t0 = os.clock()
			tell("Your last visit is still being saved. One moment...")
		end
		task.wait(0.2)
	end
	local id = HttpService:GenerateGUID(false)
	if not PERSISTENT then
		canSave[player] = id
		accounts[player] = Slots.clean(memory[Slots.accountKey(uid)])
		local last = accounts[player].last
		slotOf[player] = Slots.pick(slot or last, Slots.count(Save.ownsMoreSlots(player), if slot then 1 else last))
		return dress(player, sanitize(memory[Slots.key(uid, slotOf[player])])), false
	end
	local watch = {} -- the other session's lock as we last saw it (Lock.claim)
	local selected = slot
	while player.Parent and not closing do
		local held = false
		loading += 1
		local ok, data = retry(function()
			-- Only look up the destination and gifted passes here. The previous server may still be saving the account.
			local last, gifted
			getStore():UpdateAsync(Slots.accountKey(uid), function(old)
				last = Slots.pick(if type(old) == "table" then old.last else nil, Slots.ALL)
				gifted = Slots.clean(old).passes
				return nil
			end)
			Passes.gifted(player, gifted) -- (a gifted More Save Slots counts below)
			selected = selected or last or 1
			local more = Save.ownsMoreSlots(player) -- (here: nothing may yield inside the updates below)
			slotOf[player] = Slots.pick(selected, Slots.count(more, if slot then 1 else selected))
			return getStore():UpdateAsync(Slots.key(uid, slotOf[player]), function(old)
				local mine = Lock.claim(old, id, os.time(), watch)
				held = mine == nil
				return mine, { uid }
			end)
		end)
		if ok and not held then
			ok = updateAccount(player, function(acc, new)
				acc.last = slotOf[player]
				if (new or acc.unvisited) and acc.last == 1 then
					Slots.adopt(acc, data)
					if firstId and data.cash == nil then -- a new player, not a pre-slots save
						acc.firstSalon = { id = firstId, step = 0 }
					end
				end
				acc.unvisited = nil
			end) ~= nil -- (failed: the next round claims the slot again, the lock is ours)
		end
		loading -= 1
		if ok and not held then
			canSave[player] = id
			local profile = dress(player, sanitize(data))
			if player.Parent and not closing then
				firstSalon[player] = accounts[player].firstSalon
				return profile, true, firstSalon[player]
			end
			Save.save(player, profile, true) -- left meanwhile: unchanged, gives the lock back
			return nil
		elseif not ok then
			table.clear(watch) -- the other server probably cannot save either: its time to do so starts when the store answers
			warn("[Save] load failed for", uid, data)
			if RunService:IsStudio() then -- API access is off: a test session on defaults, never saved
				accounts[player], offline[player] = Slots.clean(accounts[player]), true
				return dress(player, Save.default()), false
			end
		end
		tell(if held then "Your last visit is still being saved. One moment..." else "Couldn't load your salon. It is safe, trying again...")
		task.wait(LOAD_WAIT)
	end
	return nil
end

-- The account's part of a save: settings that changed, and at the end the slot's line for the picker.
local function saveAccount(player: Player, profile, slot: number, release: boolean?)
	local mine, stored = Slots.settingsOf(profile), accounts[player] and accounts[player].settings or {}
	local changed = release == true
	for name in Slots.SETTINGS do
		changed = changed or not Slots.same(mine[name], stored[name])
	end
	if not changed then
		return true
	end
	local pending = release and pendingDaily[player]
	local written = updateAccount(player, function(acc)
		acc.settings = mine
		if release then
			for _, reward in pending or {} do
				Slots.daily(acc, slot, reward.day, reward.cash)
			end
			acc.slots[tostring(slot)] = Slots.summary(profile, os.time())
			local first = firstSalon[player]
			if first and acc.firstSalon and first.id == acc.firstSalon.id then
				acc.firstSalon.step = math.max(acc.firstSalon.step, first.step)
			end
		end
	end)
	if written and pending then
		pendingDaily[player] = nil
	end
	return written ~= nil
end

-- release = true on the last save of a session (leaving, another slot, shutdown): the next server may load right away. Nobody will save
-- this profile again, so it keeps trying for as long as the server lives (after a shutdown starts: Save.close's seconds).
-- Returns true only once this profile, as it was at the call or newer, is in the store.
function Save.save(player: Player, profile, release: boolean?)
	local uid, id, slot = player.UserId, canSave[player], Save.slotOf(player)
	if not id or not profile or profile.demo then
		return false
	end
	-- The live checkpoint is private. Only the copy going into the store carries it.
	local function snapshot(data)
		if data and not data.resume and Save.checkpoint then
			data.resume = Save.checkpoint(player, profile)
		end
		return data
	end
	local key = Slots.key(uid, slot)
	if release then
		canSave[player] = nil -- saves still queued for this session have nothing left to do
	end
	if not PERSISTENT then
		local copy = table.clone(profile)
		copy.unlocked = table.clone(profile.unlocked)
		copy.decor = table.clone(profile.decor or {})
		copy.repairs = table.clone(profile.repairs or {})
		memory[key] = snapshot(copy)
		saveAccount(player, profile, slot, release)
		return true
	end
	saving[uid] = (saving[uid] or 0) + 1
	while writing[uid] do
		task.wait(0.1)
	end
	writing[uid] = true
	local refused, skipped = false, false
	-- Secure progress first. Keep the lease until the account has caught up, including when leaving.
	local unlock = false
	local function write()
		if not release and canSave[player] ~= id then
			skipped = true
			return -- the last save is waiting behind us and writes the same profile
		end
		return getStore():UpdateAsync(key, function(old)
			local data = snapshot(Lock.write(old, profile, id, os.time(), unlock))
			refused = data == nil
			return data, { uid }
		end)
	end
	local function persist()
		local ok, err = retry(write)
		if ok and not refused and not skipped and not unlock then
			if not saveAccount(player, profile, slot, release) then
				return false, "account unavailable"
			end
			if release then
				unlock = true
				return retry(write)
			end
		end
		return ok, err
	end
	local ok, err = persist()
	while release and not ok do
		warn("[Save] last save failed for", uid, err, "- still trying")
		task.wait(LOAD_WAIT)
		ok, err = persist()
	end
	writing[uid] = nil
	saving[uid] -= 1
	if saving[uid] <= 0 then
		saving[uid] = nil
	end
	if not ok then
		warn("[Save] save failed for", uid, err)
	elseif refused then
		warn("[Save] profile now belongs to another session, save skipped for", uid)
		if not release and canSave[player] == id then
			canSave[player] = nil
			player:Kick("Your salon was opened on another server. Rejoin to keep playing with your latest progress.")
		end
	end
	return ok and not refused and not skipped
end

-- Server shutdown: no new loads, and wait for every save and load in flight (BindToClose allows 30 s).
function Save.close(seconds: number)
	closing = true
	local t0 = os.clock()
	while (next(saving) or loading > 0) and os.clock() - t0 < seconds do
		task.wait(0.1)
	end
end

return Save
