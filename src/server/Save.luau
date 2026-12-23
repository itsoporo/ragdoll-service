-- Player profiles in a DataStore keyed "u_"..UserId; silent in-memory fallback in unpublished places.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Lock = require(ReplicatedStorage.Shared.SaveLock)

local Save = {}

local STORE_NAME = "FloppySalon_v1"
local RETRIES = 4
local LOCK_TRIES, LOCK_WAIT = 6, 4 -- a server that crashed never releases its lock: take over after ~20 s

local store
if game.PlaceId ~= 0 then
	local ok, result = pcall(DataStoreService.GetDataStore, DataStoreService, STORE_NAME)
	store = if ok then result else nil
end
local memory = {} -- userId -> profile copy (fallback, survives rejoining the same server)
-- [Player] (not userId: a rejoin's new Player must not be disabled by the old session's forget) -> lock id, set only
-- when the load succeeded; never overwrite data we failed to read
local canSave = {}
local saving = {} -- userId -> saves in flight; a rejoin waits for them so it never loads a stale profile

function Save.default()
	return { cash = 0, unlocked = { starter = true }, stars = 0, served = 0, decor = {} }
end

local function sanitize(data)
	local p = Save.default()
	if type(data) ~= "table" then
		return p
	end
	p.cash = if type(data.cash) == "number" then math.max(0, math.floor(data.cash)) else 0
	p.stars = if type(data.stars) == "number" then data.stars else 0
	p.served = if type(data.served) == "number" then data.served else 0
	p.franchise = if type(data.franchise) == "number" then math.clamp(math.floor(data.franchise), 0, 99) else 0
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
	if type(data.decor) == "table" then -- bought decorations (Config.DECOR ids)
		for id, v in data.decor do
			if type(id) == "string" and v == true and #id <= 20 then
				p.decor[id] = true
			end
		end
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

-- Returns profile, persistent (false = memory only for this session).
function Save.load(player: Player)
	local uid = player.UserId
	local t0 = os.clock()
	while (saving[uid] or 0) > 0 and os.clock() - t0 < 30 do
		task.wait(0.2)
	end
	local id = HttpService:GenerateGUID(false)
	if not store then
		canSave[player] = id
		return sanitize(memory[uid]), false
	end
	local ok, data
	for attempt = 1, LOCK_TRIES do
		local held = false
		ok, data = retry(function()
			return store:UpdateAsync("u_" .. uid, function(old)
				local mine = Lock.claim(old, id, attempt == LOCK_TRIES)
				held = mine == nil
				return mine, { uid }
			end)
		end)
		if not (ok and held) then
			break
		end
		task.wait(LOCK_WAIT) -- the last server is still saving
	end
	if not ok then
		warn("[Save] load failed for", uid, data)
		return Save.default(), false
	end
	canSave[player] = id
	return sanitize(data), true
end

-- release = true on the last save of a session (leaving, shutdown): the next server may load right away.
function Save.save(player: Player, profile, release: boolean?)
	local uid, id = player.UserId, canSave[player]
	if not id or not profile then
		return false
	end
	memory[uid] = table.clone(profile)
	memory[uid].unlocked = table.clone(profile.unlocked)
	memory[uid].decor = table.clone(profile.decor or {})
	if not store then
		return true
	end
	saving[uid] = (saving[uid] or 0) + 1
	local refused = false
	local ok, err = retry(function()
		return store:UpdateAsync("u_" .. uid, function(old)
			local data = Lock.write(old, profile, id, release)
			refused = data == nil
			return data, { uid }
		end)
	end)
	saving[uid] -= 1
	if saving[uid] <= 0 then
		saving[uid] = nil
	end
	if not ok then
		warn("[Save] save failed for", uid, err)
	elseif refused then
		warn("[Save] profile now belongs to another session, save skipped for", uid)
	end
	return ok and not refused
end

function Save.forget(player: Player)
	canSave[player] = nil
end

return Save
