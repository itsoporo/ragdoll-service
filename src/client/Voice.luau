-- Voice: every customer has one mouth. Lines babble while the speech bubble shows, reactions follow events, and nothing
-- ever overlaps on the same customer (ReactionRules.VOICE ranks what may cut in). The voice comes from the look
-- (Looks.voice). Clips are Config.SFX "<voice>_<kind>", then a plain "<kind>"; while both ids are empty, Roblox
-- text-to-speech speaks the words instead (needs no upload, but is rate limited: see TTS_PER_MIN).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Looks = require(Shared:WaitForChild("Looks"))
local Rules = require(Shared:WaitForChild("ReactionRules"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Voice = {}

local TTS = { -- VoiceId list: create.roblox.com/docs/audio/objects (Pitch in semitones)
	squeaky = { id = "4", pitch = 9, speed = 1.25 },
	bubbly = { id = "2", pitch = 4, speed = 1.15 },
	gruff = { id = "1", pitch = -7, speed = 0.95 },
	nasal = { id = "7", pitch = 5, speed = 1.1 },
}
local TTS_PER_MIN = 6 -- Roblox allows 1 + 6 x players a minute for the whole server, so this is one client's share
local LINE_RESERVE = 2 -- requests a minute that reactions leave for spoken lines
local LATE = 5 -- seconds; a line that could not start by then is dropped
local MAX_LEN = 12 -- seconds; nobody holds a note longer, so a lost Ended event cannot mute a customer

local states = setmetatable({}, { __mode = "k" }) -- [view] = { voice, pitch, now, again, lineId, dueBy }
local spoken = {} -- ["voice kind"] = loaded AudioTextToSpeech, replayed for free; false while loading
local asked = {} -- times of the last minute's text-to-speech requests
local lastClip = {} -- [clip name] = the variation (<name>_2 ...) heard last, whoever it was
local lastId -- its asset: two voices may share a clip
local offUntil = 0 -- text-to-speech failed: leave it alone until then

local stale = game:GetService("SoundService"):FindFirstChild("CustomerSpeech") -- (a preview in Edit mode can leave one saved in the place)
if stale then
	stale:Destroy()
end
local ttsFolder = Instance.new("Folder")
ttsFolder.Name = "CustomerSpeech"
ttsFolder.Parent = game:GetService("SoundService")

local function get(view)
	local s = states[view]
	if not s then
		local voice, pitch = Looks.voice(view.decoded.looks)
		s = { voice = voice, pitch = pitch, now = nil, again = {}, lineId = 0, dueBy = 0 }
		states[view] = s
	end
	return s
end

local function hush(s)
	local now = s.now
	if now then
		s.now = nil
		now.ended:Disconnect()
		if now.keep then
			now.source:Pause()
			now.source.TimePosition = 0
		else
			now.source:Destroy()
		end
		now.att:Destroy()
	end
end

-- The House Rules switch. Off = nobody makes a sound with their mouth; the bubbles and the moving mouths stay.
function Voice.setOn(on: boolean)
	Sfx.voices = on
	if not on then
		for _, s in states do
			hush(s)
		end
	end
end

local function current(s)
	if s.now and os.clock() - s.now.t > MAX_LEN then
		hush(s)
	end
	return s.now
end

-- keep = a cached source that is rewound instead of destroyed. onEnd runs only when it finished by itself.
local function begin(view, s, kind: string, source, volume: number, pitch: number, keep: boolean, onEnd)
	hush(s)
	if not source.Parent then
		source.Parent = ttsFolder
	end
	local now = { kind = kind, source = source, keep = keep, t = os.clock(), peak = 0 }
	now.ended = source.Ended:Connect(function()
		if s.now == now then
			hush(s)
			if onEnd then
				onEnd()
			end
		end
	end)
	now.att = Sfx.start(source, view:headPosition(), volume, pitch)
	local meter = Instance.new("AudioAnalyzer")
	meter.SpectrumEnabled = false
	meter.Parent = now.att
	local w = Instance.new("Wire")
	w.SourceInstance, w.TargetInstance = source, meter
	w.Parent = now.att
	now.meter = meter
	s.now = now
end

local function clipName(s, kind: string): string?
	local own = s.voice .. "_" .. kind
	return if Sfx.has(own) then own elseif Sfx.has(kind) then kind else nil
end

-- One of the clips <name>, <name>_2 to _5 that have an id; never the one of last time.
local function vary(name: string): string
	local all = { name }
	for i = 2, 5 do
		if Sfx.has(name .. "_" .. i) then
			table.insert(all, name .. "_" .. i)
		end
	end
	local k = Rules.nextClip(#all, lastClip[name])
	if Config.SFX[all[k]] == lastId then -- another voice just played it
		k = Rules.nextClip(#all, k)
	end
	lastClip[name], lastId = k, Config.SFX[all[k]]
	return all[k]
end

-- Yields while Roblox makes the speech. nil = over budget, or it failed.
local function generate(voice: string, text: string, reserve: number, localize: boolean): AudioTextToSpeech?
	local now = os.clock()
	while asked[1] and now - asked[1] > 60 do
		table.remove(asked, 1)
	end
	if now < offUntil or #asked + reserve >= TTS_PER_MIN or #text > 300 then -- 300 = API limit
		return nil
	end
	table.insert(asked, now)
	local p = TTS[voice]
	local tts = Instance.new("AudioTextToSpeech")
	tts.Text, tts.VoiceId, tts.Pitch, tts.Speed, tts.AutoLocalize = text, p.id, p.pitch, p.speed, localize
	tts.Parent = ttsFolder
	local ok, status = pcall(tts.LoadAsync, tts)
	if ok and status == Enum.AssetFetchStatus.Success then
		return tts
	end
	tts:Destroy()
	offUntil = os.clock() + 60
	return nil
end

-- A reaction in text-to-speech: made once per voice, then replayed.
local function sample(voice: string, kind: string): AudioTextToSpeech?
	if not Rules.VOICE[kind].tts then
		return nil -- a noise it would read out as words ("Honk, shoo."): silent until there is a recording
	end
	local key = voice .. " " .. kind
	if spoken[key] == nil then
		spoken[key] = false
		spoken[key] = generate(voice, Rules.VOICE[kind].tts, LINE_RESERVE, false)
	end
	return spoken[key] or nil
end

-- kind = a ReactionRules.VOICE key. pitch multiplies the customer's own.
function Voice.react(view, kind: string, volume: number?, pitch: number?)
	if view.dead or not Sfx.voices then
		return
	end
	if kind == "scream" then
		kind = "ouch" -- nobody screams: it was disturbing
	end
	local s, t = get(view), os.clock()
	local function free(): boolean
		local now = current(s)
		return Rules.voiceWins(kind, now and now.kind, if now then os.clock() - now.t else 0)
	end
	if t < (s.again[kind] or 0) or not free() then
		return
	end
	s.again[kind] = t + (if Rules.VOICE[kind].rank >= 4 then 0.3 else 1.2)
	local vol, speed = volume or 0.8, s.pitch * (pitch or 1)
	if kind == "ouch" then
		local p = Rules.PAIN_PITCH
		speed = math.min(1, speed) * (p[1] + math.random() * (p[2] - p[1]))
	end
	local name = clipName(s, kind)
	if name then
		begin(view, s, kind, Sfx.player(vary(name)), vol, speed, false)
		return
	end
	task.spawn(function()
		local tts = sample(s.voice, kind)
		-- the first one of its kind has to be made: if that took too long the moment is gone, the next one is instant
		if tts and not tts.IsPlaying and not view.dead and Sfx.voices and os.clock() - t < 0.6 and free() then
			begin(view, s, kind, tts, vol, speed, true)
		end
	end)
end

-- The one scream there is: whoever is woken by Nap Raid (client/NapStage). Lower than it was recorded, never higher: a high one is disturbing.
function Voice.yell(view)
	if view.dead or not Sfx.voices then
		return
	end
	local s = get(view)
	local name = clipName(s, "scream")
	if name then
		begin(view, s, "scream", Sfx.player(vary(name)), 0.7, math.min(1, s.pitch) * 0.9, false)
	else
		Voice.react(view, "ouch")
	end
end

-- A spoken line of about `seconds`: babble clips one after another, or the text itself in text-to-speech. The mouth starts
-- with the sound; with no sound to be had it still moves for a bubble. text nil = idle chatter: dropped if they are busy
-- or there is no sound for it, so nobody mouths silently.
function Voice.say(view, text: string?, seconds: number)
	if view.dead then
		return
	end
	local s, t0 = get(view), os.clock()
	local kind = if text then "line" else "babble"
	if not text and (current(s) or not Sfx.voices) then
		return
	end
	s.lineId += 1
	local id = s.lineId
	if not Sfx.voices then
		view:express("talk", seconds)
		return
	end
	s.dueBy = if text then t0 + LATE else 0
	task.spawn(function()
		local clips = clipName(s, "babble") ~= nil
		local tts
		if not clips then
			tts = if text then generate(s.voice, text, 0, true) else sample(s.voice, "babble")
		end
		-- let an "ow!" or a giggle finish before speaking
		while text and current(s) and Rules.VOICE[s.now.kind].rank ~= 1 and s.now.kind ~= "line" and os.clock() - t0 < 4 do
			task.wait()
		end
		local late = os.clock() - t0 > LATE
		if s.lineId == id then
			s.dueBy = 0
		end
		if view.dead or s.lineId ~= id or late or not Sfx.voices or (not text and current(s)) then
			if tts and text then
				tts:Destroy()
			end
			return
		end
		if clips then
			local till, last = os.clock() + seconds, 0
			local function nextClip()
				if view.dead or s.lineId ~= id then
					return
				elseif last > 0 and os.clock() > till - 0.5 then
					if view.expr == "talk" then
						view:express("idle", 0) -- the mouth stops with the sound
					end
					return
				end
				local k = math.random(1, 3)
				last = if k == last then k % 3 + 1 else k
				local source = Sfx.player(s.voice .. "_babble" .. (if last > 1 then "_" .. last else "")) or Sfx.player(s.voice .. "_babble")
				if source then
					begin(view, s, kind, source, 0.8, s.pitch, false, nextClip)
				end
			end
			view:express("talk", seconds)
			nextClip()
		elseif tts and not tts.IsPlaying then
			local length = if tts.TimeLength > 0 then tts.TimeLength / s.pitch else seconds
			view:express("talk", length)
			begin(view, s, kind, tts, 0.9, s.pitch, text == nil)
			if text and not clipName(s, "ouch") then
				sample(s.voice, "ouch") -- have the likeliest reaction ready
			end
		elseif text then
			view:express("talk", seconds)
		end
	end)
end

-- True while a line is being spoken or waits for an "ow!" to end (the bubble stays up for it).
function Voice.speaking(view): boolean
	local s = states[view]
	return s ~= nil and (os.clock() < s.dueBy or s.now ~= nil and s.now.kind == "line" and os.clock() - s.now.t < MAX_LEN)
end

-- Called every frame by CustomerView: keeps the sound at the head and returns how open the mouth is (0-1) from its
-- loudness. nil = no sound to follow (silent, or muted), so the caller animates a talking mouth itself.
function Voice.mouth(view): number?
	local s = states[view]
	local now = s and current(s)
	if not now then
		return nil
	end
	now.att.WorldPosition = view:headPosition()
	if Rules.VOICE[now.kind].shut then
		return 0
	end
	local rms = now.meter.RmsLevel
	now.peak = math.max(now.peak, rms)
	return if now.peak > 0.001 then math.min(1, rms / now.peak * 1.3) else nil
end

local OUCH = { hot = true, pinch = true, nick = true, eye = true }
-- Reactions to what is done to them (CustomerView:apply, own and co-op ops alike).
function Voice.onOp(view, op)
	local t, st = op.t, view.state
	if t == "slap" then
		Voice.react(view, if (st.slaps or 0) % 2 == 0 then "scream" else "ouch", 1)
	elseif t == "bump" and typeof(op.v) == "Vector3" and op.v.Magnitude > 12 then
		Voice.react(view, if op.v.Magnitude > 18 then "scream" else "gasp", 0.8)
	elseif t == "pop" then
		Voice.react(view, if (tonumber(st.pimples[op.i].popped) or 0.5) > 0.5 then "ooh" else "ouch", 0.7)
	elseif t == "water" then
		Voice.react(view, "drink")
	elseif t == "towel" then
		Voice.react(view, "aah", 0.7)
	elseif t == "mistake" then
		Voice.react(view, if OUCH[op.kind] then "ouch" elseif op.kind == "splash" then "yuck" else "grumble", 0.75)
	end
end

return Voice
