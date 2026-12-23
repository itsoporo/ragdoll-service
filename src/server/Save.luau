-- Player profiles in a DataStore keyed "u_"..UserId; silent in-memory fallback in unpublished places.
local DataStoreService = game:GetService("DataStoreService")

local Save = {}

local STORE_NAME = "FloppySalon_v1"
local RETRIES = 4

local store
if game.PlaceId ~= 0 then
	local ok, result = pcall(DataStoreService.GetDataStore, DataStoreService, STORE_NAME)
	store = if ok then result else nil
end
local memory = {} -- userId -> profile copy (fallback, survives rejoining the same server)
local canSave = {} -- userId -> true only when the load succeeded; never overwrite data we failed to read

function Save.default()
	return { cash = 0, unlocked = { starter = true }, stars = 0, served = 0 }
end

local function sanitize(data)
	local p = Save.default()
	if type(data) ~= "table" then
		return p
	end
	p.cash = if type(data.cash) == "number" then math.max(0, math.floor(data.cash)) else 0
	p.stars = if type(data.stars) == "number" then data.stars else 0
	p.served = if type(data.served) == "number" then data.served else 0
	if type(data.unlocked) == "table" then
		for id, v in data.unlocked do
			if type(id) == "string" and v == true then
				p.unlocked[id] = true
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
		task.wait(attempt * 1.5)
	end
	return false, err
end

-- Returns profile, persistent (false = memory only for this session).
function Save.load(player: Player)
	local uid = player.UserId
	if not store then
		canSave[uid] = true
		return sanitize(memory[uid]), false
	end
	local ok, data = retry(function()
		return store:GetAsync("u_" .. uid)
	end)
	if not ok then
		warn("[Save] load failed for", uid, data)
		return Save.default(), false
	end
	canSave[uid] = true
	return sanitize(data), true
end

-- shortcut: no session lock, so two servers saving the same user at once can lose the older write; add one if trading or paid items arrive.
function Save.save(player: Player, profile)
	local uid = player.UserId
	if not canSave[uid] or not profile then
		return false
	end
	memory[uid] = table.clone(profile)
	memory[uid].unlocked = table.clone(profile.unlocked)
	if not store then
		return true
	end
	local ok, err = retry(function()
		return store:UpdateAsync("u_" .. uid, function()
			return profile, { uid }
		end)
	end)
	if not ok then
		warn("[Save] save failed for", uid, err)
	end
	return ok
end

function Save.forget(player: Player)
	canSave[player.UserId] = nil
end

return Save
