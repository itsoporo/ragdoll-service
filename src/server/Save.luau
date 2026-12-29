-- Player profiles in a DataStore keyed "u_"..UserId; silent in-memory fallback in unpublished places.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Lock = require(ReplicatedStorage.Shared.SaveLock)
local Orders = require(ReplicatedStorage.Shared.Orders)
local Repairs = require(ReplicatedStorage.Shared.Repairs)
local Stylist = require(ReplicatedStorage.Shared.Stylist)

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
local memory = {} -- userId -> profile copy (unpublished places only: survives rejoining the same server)
-- [Player] (not userId: a rejoin's new Player is another session) -> lock id, set only when the load succeeded (never
-- overwrite data we failed to read) and cleared by the last save
local canSave = {}
local saving = {} -- userId -> saves in flight or queued; a rejoin waits for them so it never loads a stale profile
local writing = {} -- userId -> true during a write: one at a time, so the last save really is the last
local loading = 0
local closing = false

function Save.default()
	return { cash = 0, unlocked = { starter = true }, stars = 0, served = 0, decor = {}, repairs = {}, chair = "stool", cape = "towel", day = 1, kit = 2, receipts = {} }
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
	p.stars = if type(data.stars) == "number" then data.stars else 0
	p.served = if type(data.served) == "number" then data.served else 0
	p.noTutorial = if data.noTutorial == true then true else nil -- skipped Tilly
	p.franchise = if type(data.franchise) == "number" then math.clamp(math.floor(data.franchise), 0, 99) else 0
	p.unlocked = Orders.newSalon(p.franchise) -- franchises opened before neighbourhoods existed get their kit too
	p.distance = if type(data.distance) == "number" and data.distance >= 0 and data.distance <= 1 then data.distance else nil -- camera (Shared/Orbit); nil = never touched
	p.voices = if data.voices == false then false else nil -- customers' voices switched off (House Rules)
	p.zoomHold = if data.zoomHold == true then true else nil -- zoom only while the button is held (House Rules)
	if type(data.off) == "table" then -- services switched off (Config.SWITCHES); nil = never asked, {} = asked, all on
		p.off = {}
		for kind in Config.SWITCHES do
			p.off[kind] = if data.off[kind] == true then true else nil
		end
	end
	if type(data.tracksOff) == "table" then -- music switched off (Config.MUSIC ids)
		p.tracksOff = {}
		for _, m in Config.MUSIC do
			p.tracksOff[m.id] = if data.tracksOff[m.id] == true then true else nil
		end
	end
	p.meta = if type(data.meta) == "table" then data.meta else nil -- regulars, book, goals, cosmetics; Meta.luau sanitizes it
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
	for _, id in if type(data.receipts) == "table" then data.receipts else {} do -- Robux purchases already paid out (Purchases.luau)
		if type(id) == "string" then
			table.insert(p.receipts, id)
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

-- Returns profile, persistent (false = memory only for this session), or nil when the player left before it loaded.
-- Keeps trying until the profile is ours: playing on defaults would be progress that is never saved. tell(text) = what is going on.
function Save.load(player: Player, tell: (string) -> ())
	-- Filming and testing: in Studio, ServerStorage.DemoProfile (a StringValue of profile JSON) is the salon played.
	-- It gets no save lock, so it is never written, and Meta keeps it off the leaderboards.
	local demo = RunService:IsStudio() and game:GetService("ServerStorage"):FindFirstChild("DemoProfile")
	if demo then
		local profile = sanitize(HttpService:JSONDecode(demo.Value))
		profile.demo = true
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
		return sanitize(memory[uid]), false
	end
	local watch = {} -- the other session's lock as we last saw it (Lock.claim)
	while player.Parent and not closing do
		local held = false
		loading += 1
		local ok, data = retry(function()
			return getStore():UpdateAsync("u_" .. uid, function(old)
				local mine = Lock.claim(old, id, os.time(), watch)
				held = mine == nil
				return mine, { uid }
			end)
		end)
		loading -= 1
		if ok and not held then
			canSave[player] = id
			local profile = sanitize(data)
			if player.Parent and not closing then
				return profile, true
			end
			Save.save(player, profile, true) -- left meanwhile: unchanged, gives the lock back
			return nil
		elseif not ok then
			table.clear(watch) -- the other server probably cannot save either: its time to do so starts when the store answers
			warn("[Save] load failed for", uid, data)
			if RunService:IsStudio() then -- API access is off: a test session on defaults, never saved
				return Save.default(), false
			end
		end
		tell(if held then "Your last visit is still being saved. One moment..." else "Couldn't load your salon. It is safe, trying again...")
		task.wait(LOAD_WAIT)
	end
	return nil
end

-- release = true on the last save of a session (leaving, shutdown): the next server may load right away. Nobody will save
-- this profile again, so it keeps trying for as long as the server lives (after a shutdown starts: Save.close's seconds).
-- Returns true only once this profile, as it was at the call or newer, is in the store.
function Save.save(player: Player, profile, release: boolean?)
	local uid, id = player.UserId, canSave[player]
	if not id or not profile then
		return false
	end
	if release then
		canSave[player] = nil -- saves still queued for this session have nothing left to do
	end
	if not PERSISTENT then
		memory[uid] = table.clone(profile)
		memory[uid].unlocked = table.clone(profile.unlocked)
		memory[uid].decor = table.clone(profile.decor or {})
		memory[uid].repairs = table.clone(profile.repairs or {})
		return true
	end
	saving[uid] = (saving[uid] or 0) + 1
	while writing[uid] do
		task.wait(0.1)
	end
	writing[uid] = true
	local refused, skipped = false, false
	local function write()
		if not release and canSave[player] ~= id then
			skipped = true
			return -- the last save is waiting behind us and writes the same profile
		end
		return getStore():UpdateAsync("u_" .. uid, function(old)
			local data = Lock.write(old, profile, id, os.time(), release)
			refused = data == nil
			return data, { uid }
		end)
	end
	local ok, err = retry(write)
	while release and not ok do
		warn("[Save] last save failed for", uid, err, "- still trying")
		task.wait(LOAD_WAIT)
		ok, err = retry(write)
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
