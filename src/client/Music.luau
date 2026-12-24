-- Music: one looping background track per shop tier, from Config.SFX["music_<SHOP_TIERS id>"].
-- Silent while that id is "". Follows the settings volume through Sfx's master level.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Repairs = require(Shared:WaitForChild("Repairs"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Music = {}

local LEVEL = 0.3 -- sits under the ASMR tool sounds

local player = Instance.new("AudioPlayer")
player.Name = "SalonMusic"
player.Looping = true
player.Parent = SoundService
local output = Instance.new("AudioDeviceOutput")
output.Parent = player
local wire = Instance.new("Wire")
wire.SourceInstance = player
wire.TargetInstance = output
wire.Parent = player

local current = nil
-- Room tone (Sfx loops): flies, a drip and a buzzing tube, each until its repair is done (Salon's "Fixed" attribute).
local ROOM_TONE = { sweep = { "flies_loop", 0.25 }, leak = { "drip_loop", 0.3 }, bulb = { "fluorescent_buzz_loop", 0.15 } }

local function tone()
	local fixed = Repairs.decode(workspace.Salon:GetAttribute("Fixed"))
	for id, loop in ROOM_TONE do
		Sfx.loop(loop[1], not fixed[id])
		Sfx.loopLevel(loop[1], loop[2])
	end
end

function Music.setTier(index: number)
	local tier = Config.SHOP_TIERS[index]
	local id = tier and Config.SFX["music_" .. tier.id] or ""
	if id == current then
		return
	end
	current = id
	player:Stop()
	if id ~= "" then
		id = tostring(id)
		player.Asset = if string.find(id, "://") then id else "rbxassetid://" .. id
		player.TimePosition = 0
		player:Play()
	end
end

local started = false
local roomTier = nil -- set by the server's renovate message, which wins over the player's own unlocks

local function start()
	started = true
	Net.get().Shop.OnClientEvent:Connect(function(kind, a)
		if kind == "renovate" and type(a) == "number" then
			roomTier = a
			Music.setTier(a)
		end
	end)
	task.spawn(function()
		workspace:WaitForChild("Salon"):GetAttributeChangedSignal("Fixed"):Connect(tone)
		tone()
	end)
	task.spawn(function()
		while true do
			player.Volume = LEVEL * Sfx.getMaster()
			task.wait(0.25)
		end
	end)
end

-- Called with every profile (join sync and updates); the first call starts the player.
-- shortcut: until a renovate arrives, a co-op guest hears their own tier, not the room's union tier.
function Music.profile(p)
	if not started then
		start()
	end
	if not roomTier and type(p) == "table" then
		Music.setTier(Config.tierFor(p.unlocked))
	end
end

return Music
