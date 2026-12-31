-- Music: the tracks of Config.MUSIC one after another, starting with the shop tier's own ("music_<SHOP_TIERS id>"). Skips what is
-- switched off in the House Rules and what has no asset id yet. Its volume is the House Rules' music slider.
-- A boombox's song (server/Boombox) plays instead of all that, over and over, unless "Boombox songs" is off.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Repairs = require(Shared:WaitForChild("Repairs"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Music = {}

local LEVEL = 0.3 -- sits under the ASMR tool sounds
local EACH, FADE = 150, 3 -- seconds a (looping) track plays before the next, and fades out at the end of that
local LOAD = 15 -- seconds a boombox's song has to load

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

local current, tierTrack = nil, nil -- ids in Config.MUSIC
local endsAt = 0
local off = {} -- [id] = true
local started = false
local volume = 0.8 -- the music slider
local gain = 1 -- Music.rush
local song, refused = nil, nil -- the boombox's: a sound id, and what to call when it does not load
local booming, loadBy = nil, 0 -- the one on the player now
-- Room tone (Sfx loops): flies, a drip and a buzzing tube, each until its repair is done (Salon's "Fixed" attribute).
local ROOM_TONE = { sweep = { "flies_loop", 0.25 }, leak = { "drip_loop", 0.3 }, bulb = { "fluorescent_buzz_loop", 0.15 } }

local function tone()
	local fixed = Repairs.decode(workspace.Salon:GetAttribute("Fixed"))
	for id, loop in ROOM_TONE do
		Sfx.loop(loop[1], not fixed[id])
		Sfx.loopLevel(loop[1], loop[2])
	end
end

local function put(asset: string?)
	player:Stop()
	if asset then
		player.Asset = if string.find(asset, "://") then asset else "rbxassetid://" .. asset
		player.TimePosition = 0
		player:Play()
	end
end

local function play(id: string?)
	endsAt = os.clock() + EACH
	if id == current then
		return
	end
	current = id
	if not booming then
		put(if id then tostring(Config.SFX[id]) else nil)
	end
end

-- id = the sound a boombox plays in the salon we see, nil = none. fail() is called if it won't load here.
-- shortcut: everybody hears it from its start whenever they come in, send the server's start time along if it must be in step.
function Music.song(id: number?, fail: () -> ())
	song, refused = id, fail
	booming = if id then false else booming -- (the same one again: from the start)
end

-- Is it the boombox's turn? Every tick of the loop.
local function boom(): boolean
	local want = if off.boombox then nil else song
	if want and want == booming and os.clock() > loadBy and not player.IsReady then
		song, want = nil, nil
		task.spawn(refused)
	end
	if want ~= booming then
		booming, loadBy = want, os.clock() + LOAD
		if want then
			put(tostring(want))
		else -- the salon's own music again
			put(if current then tostring(Config.SFX[current]) else nil)
			endsAt = os.clock() + EACH
		end
	end
	return want ~= nil
end

local function playable(id: string): boolean
	return not off[id] and (Config.SFX[id] or "") ~= ""
end

function Music.setTier(index: number)
	local tier = Config.SHOP_TIERS[index]
	local id = tier and "music_" .. tier.id
	if id and id ~= tierTrack then
		tierTrack = id
		play(if playable(id) then id else Config.nextTrack(id, off))
	end
end

-- The play key beside a track in the House Rules (the caller has switched it on). Over a boombox's song too, for this player,
-- until the salon's song changes.
function Music.pick(id: string)
	if booming then
		song, booming = nil, nil
	end
	current = nil -- (the one already on: from the start)
	play(id)
end

-- The House Rules' switches ([track id] = false: off) and music volume. A track that is switched on is heard at once.
function Music.set(settings)
	volume = settings.musicVolume or volume
	local on = nil
	for _, m in Config.MUSIC do
		local now = settings[m.id] == false
		on = if off[m.id] and not now then m.id else on
		off[m.id] = now
	end
	if not started then
		return
	elseif on and playable(on) then
		play(on)
	elseif current and off[current] then
		play(Config.nextTrack(current, off))
	end
end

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
			local after = Config.nextTrack(current, off)
			local left = if boom() or after == current then FADE else endsAt - os.clock() -- the only one just goes on
			if left <= 0 then
				play(after)
			end
			player.Volume = LEVEL * volume * gain * math.clamp(left / FADE, 0, 1)
			task.wait(0.1)
		end
	end)
end

-- A film plays over it (client/Montage): so much faster and quieter, until it is called without anything.
function Music.rush(speed: number?, level: number?)
	player.PlaybackSpeed, gain = speed or 1, level or 1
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
