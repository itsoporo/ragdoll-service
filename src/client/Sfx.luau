-- Sfx: Audio API one-shots and loops. Silent no-op for names whose Config.SFX entry is "".
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local MOUTH = require(Shared:WaitForChild("ReactionRules")).VOICE

local Sfx = { voices = true } -- voices: Voice.setOn

local master = 0.8 -- the effects slider (music has its own: client/Music)
local talk = 0.8 -- the voices' slider
-- The room's own noise, switched off on its own (House Rules): the salon's hum, the buzzing tube, flies, a drip.
local ROOM = { ambience = true, flies_loop = true, drip_loop = true, fluorescent_buzz_loop = true }
local hum = true
local hushed = false -- a film is on (Sfx.hush)
local function level(name: string): number
	return if ROOM[name] and (hushed or not hum) then 0 else master
end
local stale = SoundService:FindFirstChild("SalonSfx") -- (a preview in Edit mode can leave one saved in the place)
if stale then
	stale:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "SalonSfx"
folder.Parent = SoundService

local output = Instance.new("AudioDeviceOutput")
output.Parent = folder

-- 3D sounds are heard from the camera (DefaultListenerLocation is not script-writable at runtime)
local listener = Instance.new("AudioListener")
listener.Parent = workspace.CurrentCamera
local listenWire = Instance.new("Wire")
listenWire.SourceInstance = listener
listenWire.TargetInstance = output
listenWire.Parent = listener

local templates = {} -- [name] = AudioPlayer (preloaded, never played)
local loops = {} -- [name] = {player, emitter?, wire, base}

local function assetFor(name)
	local sfx = Config.SFX or {}
	local id = sfx[name]
	if id == nil or id == "" then
		return nil
	end
	id = tostring(id)
	if not string.find(id, "://") then
		id = "rbxassetid://" .. id
	end
	return id
end

function Sfx.has(name: string): boolean
	return assetFor(name) ~= nil
end

local function template(name)
	local t = templates[name]
	if t then
		return t
	end
	local asset = assetFor(name)
	if not asset then
		return nil
	end
	t = Instance.new("AudioPlayer")
	t.Name = name
	t.Asset = asset
	t.Parent = folder
	templates[name] = t
	return t
end

-- Emitters ride on an attachment in Terrain so `at` can be any world point.
local function makeEmitter(at)
	local att = Instance.new("Attachment")
	att.WorldPosition = at
	att.Parent = workspace.Terrain
	local em = Instance.new("AudioEmitter")
	em.DistanceAttenuationMode = Enum.DistanceAttenuationMode.InverseTapered
	em.DistanceAttenuationBounds = NumberRange.new(6, 60)
	em.Parent = att
	return em, att
end

local function wire(src, dst, parent)
	local w = Instance.new("Wire")
	w.SourceInstance = src
	w.TargetInstance = dst
	w.Parent = parent
	return w
end

-- Starts any audio source (AudioPlayer, AudioTextToSpeech) at a point. Destroy the returned attachment to unplug it.
function Sfx.start(source, at: Vector3, volume: number, pitch: number): Attachment
	local em, att = makeEmitter(at)
	source.Volume = if hushed then 0 else volume * talk -- (only client/Voice starts its own sounds)
	source.PlaybackSpeed = pitch
	wire(source, em, att)
	source:Play()
	return att
end

-- A fresh player for a sound the caller starts itself (Voice), or nil while its id is empty.
function Sfx.player(name: string): AudioPlayer?
	local t = template(name)
	return if t then t:Clone() else nil
end

-- Time-critical 2D cues: load and wire the actual player before the effect starts.
-- One reusable player per layer. Return false if it needs a fallback this time.
function Sfx.cue(name: string, volume: number, pitch: number): () -> boolean
	local p = Sfx.player(name)
	if p then
		p.AutoLoad, p.Looping, p.PlaybackSpeed = true, false, pitch
		p.Parent = folder
		wire(p, output, p)
	end
	return function()
		if not p or not p.IsReady then
			return false
		end
		p.Volume, p.TimePosition = volume * master, 0
		p:Play()
		return true
	end
end

-- Returns what to destroy to cut it short; nil if there is nothing to hear. fade = seconds it takes to come up.
function Sfx.play(name: string, at: Vector3?, volume: number?, pitch: number?, fade: number?): Instance?
	if MOUTH[name] and not Sfx.voices or hushed and at then
		return nil -- a cheer or a grumble is a voice too, whoever makes it
	end
	local t = template(name)
	if not t then
		return nil
	end
	local p = t:Clone()
	p.Volume = (volume or 1) * (if MOUTH[name] then talk else master)
	p.PlaybackSpeed = pitch or 1
	p.Looping = false
	local holder: Instance = p
	if at then
		local em, att = makeEmitter(at)
		p.Parent = att
		wire(p, em, att)
		holder = att
	else
		p.Parent = folder
		wire(p, output, p)
	end
	p.Ended:Once(function()
		holder:Destroy()
	end)
	task.delay(12, function()
		if holder.Parent then
			holder:Destroy()
		end
	end)
	if fade then
		local full = p.Volume
		p.Volume = 0
		TweenService:Create(p, TweenInfo.new(fade), { Volume = full }):Play()
	end
	p:Play()
	return holder
end

function Sfx.loop(name: string, on: boolean, at: Vector3?)
	local l = loops[name]
	if not on then
		if l then
			l.player:Stop()
		end
		return
	end
	if not l then
		local t = template(name)
		if not t then
			return
		end
		local p = t:Clone()
		p.Looping = true
		if name == "blower_loop" then
			p.PlaybackRegion = NumberRange.new(10, 45) -- of 57.6 s: not the motor starting or stopping
		end
		p.Parent = folder
		l = { player = p, volume = 1 }
		loops[name] = l
	end
	if at then
		if not l.emitter then
			local em, att = makeEmitter(at)
			l.emitter, l.att = em, att
			if l.wire then
				l.wire:Destroy()
			end
			l.wire = wire(l.player, em, att)
		end
		l.att.WorldPosition = at
	elseif not l.wire then
		l.wire = wire(l.player, output, l.player)
	end
	l.player.Volume = l.volume * level(name)
	if not l.player.IsPlaying then
		l.player:Play()
	end
end

-- Private extras used by Tools/HUD.
function Sfx.loopLevel(name: string, volume: number, pitch: number?)
	local l = loops[name]
	if l then
		l.volume = volume
		l.player.Volume = volume * level(name)
		if pitch then
			l.player.PlaybackSpeed = pitch
		end
	end
end

local function relevel()
	for name, l in loops do
		l.player.Volume = l.volume * level(name)
	end
end

-- room = false: the room's noise is switched off.
function Sfx.setMaster(v: number, room: boolean?, voice: number?)
	master, hum, talk = math.clamp(v, 0, 1), room ~= false, math.clamp(voice or v, 0, 1)
	relevel()
end

-- A film has the sound to itself (client/Montage): no room noise, no voices, nothing that happens anywhere in the salon.
function Sfx.hush(on: boolean)
	hushed = on
	relevel()
end

-- Preload everything so the first play is not late.
task.defer(function()
	for name in Config.SFX or {} do
		template(name)
	end
	Sfx.loop("ambience", true)
	Sfx.loopLevel("ambience", 0.35)
end)

return Sfx
