-- Prefs: what this player switched off in the House Rules, kept per account by the server: services (profile.off, Config.SWITCHES) and
-- music (profile.tracksOff, Config.MUSIC). In HUD.settings each of them is a flag that is true while it is on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))

local Prefs = {}

local LISTS = { off = {}, tracksOff = {} } -- [Request kind and profile field] = the settings keys in it
for kind in Config.SWITCHES do
	table.insert(LISTS.off, kind)
end
for _, m in Config.MUSIC do
	table.insert(LISTS.tracksOff, m.id)
end

local saved = nil -- {off, tracksOff} as the server has them; nil = profile not read yet; off = nil: never asked
local asked = false -- the two services were asked about, now or on an earlier visit
local sending = {}

-- Disposable salons do not carry their filters back into the player's real slot.
function Prefs.reset()
	saved, asked, sending = nil, false, {}
end

local function read(kind: string, settings)
	local set = {}
	for _, key in LISTS[kind] do
		set[key] = if settings[key] == false then true else nil
	end
	return set
end

local function differs(kind: string, settings): boolean
	local set, had = read(kind, settings), saved[kind]
	for _, key in LISTS[kind] do
		if not had or set[key] ~= had[key] then
			return true
		end
	end
	return false
end

-- The first profile sets the switches.
function Prefs.load(profile, settings)
	if saved then
		return
	end
	saved, asked = { off = profile.off, tracksOff = profile.tracksOff or {} }, profile.off ~= nil
	for kind, list in LISTS do
		for _, key in list do
			settings[key] = not (saved[kind] and saved[kind][key])
		end
	end
end

-- A switch was moved, or the first-visit card answered. One request at a time, again until the server has taken it.
function Prefs.changed(settings)
	if not saved then
		return
	end
	asked = true
	for kind in LISTS do
		if not sending[kind] and differs(kind, settings) then
			sending[kind] = true
			local account = saved
			task.spawn(function()
				repeat
					local set = read(kind, settings)
					local ok, taken = pcall(Net.get().Request.InvokeServer, Net.get().Request, kind, set)
					if account ~= saved then return end
					if ok and taken then
						saved[kind] = set
					end
					task.wait(0.5) -- (the server takes 6 requests a second)
					if account ~= saved then return end
				until not differs(kind, settings)
				sending[kind] = nil
			end)
		end
	end
end

-- Must this player not see that customer? Until they have been asked, nobody with either service is shown.
function Prefs.hides(order, settings): boolean
	for _, s in order.services do
		if Config.SWITCHES[s.kind] and not (asked and settings[s.kind]) then
			return true
		end
	end
	return false
end

return Prefs
