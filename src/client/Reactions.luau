-- Reactions (client): customers fight back. Server-timed events (squirm, sneeze, dizzy, teamwork, forgive)
-- arrive as Shop("react", chair, ev); local ones (boop, tickle giggle fit, chomp, swat, dodge) are
-- detected here and relayed to co-op partners as cosmetic {t="react"} ops. Each has a wind-up you can read,
-- a counter, and a timeout, so no task is ever blocked. Tuning lives in Shared.ReactionRules.
--   Reactions.init(views, sendOnly)          -- init.client's [chair] = CustomerView table and op relay
--   Reactions.frame(dt, ctx)                 -- ctx = {view, chair, active, parked, steadied}; before Hands.step
--   Reactions.sign(chair, id)  Reactions.poke(chair, zone, at)  -- client/Gesture: a hand sign, the pointing finger
--   Reactions.onServer(chair, ev)  Reactions.onOp(chair, op, userId)  Reactions.remoteHands(userId, buf)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gestures = require(Shared:WaitForChild("Gestures"))
local R = require(Shared:WaitForChild("ReactionRules"))
local Orders = require(Shared:WaitForChild("Orders"))
local G = require(Shared:WaitForChild("HeadGrip"))
local Hands = require(script.Parent:WaitForChild("Hands"))
local Grip = require(script.Parent:WaitForChild("Grip"))
local Input = require(script.Parent:WaitForChild("Input"))
local Tools = require(script.Parent:WaitForChild("Tools"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local HUD = require(script.Parent:WaitForChild("HUD"))
local HudPlugs = require(script.Parent:WaitForChild("HudPlugs"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Reactions = {}

local P = R.POINTS
local C = Color3.fromRGB
local ZERO = Vector3.zero
local sin, cos, abs, clamp = math.sin, math.cos, math.abs, math.clamp

local views = {}
local sendOnly
local me = Players.LocalPlayer.UserId
local remote = {} -- [userId] = {chair, points={Vector3}, t}
local hinted = {}

local function hint(s, key: string, text: string)
	if s.current and not hinted[key] then
		hinted[key] = true
		HUD.toast(text)
	end
end

local function send(chair: number, k: string, id: number?)
	sendOnly(chair, { t = "react", k = k, id = id })
end

local function bone(view, name: string)
	local i = view.boneIndex[name]
	return i and view.bones[i]
end

local function addR(view, name: string, v: Vector3)
	local e = bone(view, name)
	if e and e.anim then
		e.tr += v
	end
end

local function addP(view, name: string, v: Vector3)
	local e = bone(view, name)
	if e and e.anim and e.plim then
		e.tp += v
	end
end

-- World position of a head-data point riding on a bone.
local function at(view, boneName: string, p: Vector3): Vector3
	local i = view.boneIndex[boneName] or view.iHead
	return view:_world(i) * p
end

local function kick(view, worldPoint: Vector3, worldVel: Vector3, scale: number)
	view:_impulse(view.cf:PointToObjectSpace(worldPoint), view.cf:VectorToObjectSpace(worldVel), scale)
end

local function bare(hand)
	return hand and not hand.held
end

local function tipOf(hand): Vector3
	if hand.held then
		local def = Tools.def(hand.held.id)
		if def and def.tip then
			return (Hands.toolCFrame(hand) * CFrame.new(def.tip)).Position
		end
	end
	return Hands.attachment(hand, "IndexTip")
end

----------------------------------------------------------------------------------------------------
-- A returning customer can still be wary, but their scalp always stays clear.
local function relax(s, broadcast: boolean)
	if not s.trust then
		return
	end
	s.trust = nil
	Tools.popText(s.view:headPosition() + Vector3.new(0, 1.6, 0), "Truce!", C(120, 220, 140))
	s.view:express("happy", 1.5)
	if broadcast then
		send(s.view.chair, "trust")
	end
end

----------------------------------------------------------------------------------------------------
-- Per-customer state and the bone-target layer (runs inside CustomerView's PreSimulation)

local function targets(s, _dt)
	local view, now = s.view, os.clock()
	local amp = s.amp

	local sq = s.squirm
	if sq then
		local e = now - sq.t0
		if e < sq.lead then -- wind-up: eyes dart, brows up, a little shiver
			local dart = if sin(now * 7) > 0 then 0.35 else -0.35
			addR(view, "EyeL", Vector3.new(0, dart, 0))
			addR(view, "EyeR", Vector3.new(0, dart, 0))
			addP(view, "BrowL", Vector3.new(0, 0.07, 0))
			addP(view, "BrowR", Vector3.new(0, 0.07, 0))
			addR(view, "Head", Vector3.new(0, 0, sin(now * 40) * 0.02 * e / sq.lead))
		elseif e < sq.lead + sq.dur then -- the squirm: twists to look around unless a hand holds the head
			local u = (e - sq.lead) / sq.dur
			local env = sin(u * math.pi) * sq.amp * (if view:isStill() then 0 elseif view.steady then R.SQUIRM.steadyDamp else 1)
			local yaw = (sin(now * 5.5) * 0.55 + sin(now * 2.3) * 0.25) * env
			addR(view, "Neck", Vector3.new(sin(now * 3.1) * 0.12 * env, yaw * 0.5, yaw * 0.2))
			addR(view, "Head", Vector3.new(0, yaw, -yaw * 0.3))
			addR(view, "Chest", Vector3.new(0, yaw * 0.25, 0))
		else
			s.squirm = nil
		end
	end

	local sn = s.sneeze
	if sn then
		local k = clamp((now - sn.t0) / sn.lead, 0, 1)
		if now - sn.t0 > sn.lead + 1.5 then
			s.sneeze = nil -- lost the resolution message: let it fizzle
			s.settleUntil = now + 0.3
		else
			addR(view, "Head", Vector3.new(0.35 * k, 0, 0))
			addR(view, "Neck", Vector3.new(0.12 * k, 0, 0))
			addP(view, "Nose", Vector3.new(0, 0.05 * k, 0))
			addR(view, "LidUpperL", Vector3.new(-1.1 * k, 0, 0))
			addR(view, "LidUpperR", Vector3.new(-1.1 * k, 0, 0))
			addR(view, "Jaw", Vector3.new(-0.3 * k, 0, 0))
			addP(view, "BrowL", Vector3.new(0, 0.1 * k, 0))
			addP(view, "BrowR", Vector3.new(0, 0.1 * k, 0))
			addP(view, "LipUpper", Vector3.new(0, 0.05 * k, 0))
		end
	end

	if now < s.dizzyUntil then -- eyes circle in opposite phase, head drifts in loops
		local d = clamp(s.dizzyUntil - now, 0, 1)
		local a = now * 9
		addR(view, "EyeL", Vector3.new(sin(a) * 0.35, cos(a) * 0.45, 0) * d)
		addR(view, "EyeR", Vector3.new(-sin(a) * 0.35, -cos(a) * 0.45, 0) * d)
		addR(view, "Head", Vector3.new(sin(now * 2.5) * 0.12, 0, cos(now * 2.5) * 0.15) * d)
		addR(view, "LidUpperL", Vector3.new(-0.4 * d, 0, 0))
		addR(view, "LidUpperR", Vector3.new(-0.4 * d, 0, 0))
	end

	if now < s.fitUntil then -- giggle fit: shakes with laughter (a steadying hand calms it)
		local g = amp * (if view:isStill() then 0 elseif view.steady then 0.3 else 1)
		addR(view, "Head", Vector3.new(sin(now * 14) * 0.06, sin(now * 9) * 0.18, sin(now * 11) * 0.08) * g)
		addR(view, "Jaw", Vector3.new(-abs(sin(now * 16)) * 0.3, 0, 0))
		addR(view, "Chest", Vector3.new(sin(now * 13) * 0.05 * g, 0, 0))
	elseif s.tickle > R.GIGGLE.warn then -- wind-up: holding in a giggle (cheeks up, lips pressed, trembling)
		local w = (s.tickle - R.GIGGLE.warn) / (1 - R.GIGGLE.warn)
		addP(view, "CheekL", Vector3.new(0, 0.07, 0) * w)
		addP(view, "CheekR", Vector3.new(0, 0.07, 0) * w)
		addP(view, "LipLower", Vector3.new(0, 0.03, 0) * w)
		addR(view, "Head", Vector3.new(0, sin(now * 30) * 0.03 * w, 0))
	end

	if now < s.crossUntil then -- booped: cross-eyed at the nose
		addR(view, "EyeL", Vector3.new(-0.25, -0.4, 0))
		addR(view, "EyeR", Vector3.new(-0.25, 0.4, 0))
	end

	if now < s.wriggleUntil and view.heldTilt and not view:isStill() then -- squirming in the hand that holds the head, harder and harder
		local w = 1 - 0.6 * (s.wriggleUntil - now) / G.WRIGGLE
		addR(view, "Head", Vector3.new(sin(now * 13) * 0.08, sin(now * 17) * 0.2, sin(now * 11) * 0.1) * w)
		addR(view, "Chest", Vector3.new(0, sin(now * 9) * 0.12, sin(now * 7) * 0.08) * w)
	end

	local sw = s.swat
	if sw then -- wind-up: rears back, glares
		local k = clamp((now - sw.t0) / sw.lead, 0, 1)
		addR(view, "Head", Vector3.new(0.18 * k, 0, 0))
		addR(view, "Chest", Vector3.new(0.08 * k, 0, 0))
	end

	local ch = s.chomp
	if ch then
		if ch.phase == "warn" then -- jaw creeps shut, eyes narrow: pull out now
			local k = clamp((now - ch.t0) / ch.lead, 0, 1)
			addR(view, "Jaw", Vector3.new(0.35 * k, 0, 0))
			addR(view, "LidUpperL", Vector3.new(-0.5 * k, 0, 0))
			addR(view, "LidUpperR", Vector3.new(-0.5 * k, 0, 0))
		else
			addR(view, "Jaw", Vector3.new(0.7, 0, 0))
		end
	end

	if s.trust then -- suspicious squint
		addR(view, "LidUpperL", Vector3.new(-0.45, 0, 0))
		addR(view, "LidUpperR", Vector3.new(-0.45, 0, 0))
		addP(view, "BrowL", Vector3.new(0, -0.03, 0))
		addP(view, "BrowR", Vector3.new(0, -0.03, 0))
	end
end

local function get(view)
	-- The state points back to the view. A module cache with weak keys would still
	-- keep every departed customer alive through its values.
	local s = view.reaction
	if s then
		return s
	end
	local react = view.order and view.order.react or {}
	local level = react.level or 0
	s = {
		view = view, served = react.served or 0, level = level, amp = R.amp(level),
		dizzyUntil = 0, fitUntil = 0, crossUntil = 0, tickle = 0, tickleRest = 0,
		boopT = -10, boops = 0, noseFar = true, annoy = 0, swatCD = 0, slaps = view.state.slaps or 0,
		wriggleUntil = 0, signT = -10, pokes = 0, pokeT = -10, deepT = 0, chompCD = 0, dodgeCD = 0, wasSteady = false,
	}
	if view.order and view.order.grudge then
		s.trust = 0
	end
	view.reaction = s
	view.onTargets = function(dt)
		targets(s, dt)
	end
	return s
end

----------------------------------------------------------------------------------------------------
-- Reaction beats (shared by local detection and co-op echoes)

local function boop(s, mine: boolean)
	local view = s.view
	local nose = at(view, "Nose", view.decoded.points.noseTip)
	s.boops += 1
	s.boopT, s.crossUntil = os.clock(), os.clock() + 0.6
	local e = bone(view, "Nose")
	if e then
		e.vp += Vector3.new(0, 0, 1.2) -- squash in
	end
	Sfx.play("boing", nose, 0.7, 1.9)
	Tools.popText(nose + Vector3.new(0, 0.4, 0), "boop!", C(255, 150, 200))
	if s.boops > R.BOOP.free then
		s.annoy += 0.3
		view:express("annoyed", 0.8)
		view:vocal("grumble", 0.7)
	else
		view:express("happy", 0.8)
	end
	if mine then
		send(view.chair, "boop")
		HUD.event("boop")
	end
end

local function giggle(s, mine: boolean)
	local view = s.view
	s.fitUntil, s.tickle, s.tickleRest = os.clock() + R.GIGGLE.dur, 0, os.clock() + R.GIGGLE.dur + R.GIGGLE.rest
	view:express("happy", R.GIGGLE.dur)
	view:vocal("giggle", 0.9)
	Tools.popText(view:headPosition() + Vector3.new(0, 1.5, 0), "HEE HEE HEE", C(255, 200, 90))
	if mine then
		send(view.chair, "giggle")
	end
end

local function dodge(s, fromPos: Vector3, mine: boolean)
	local view = s.view
	local head = view:headPosition()
	local away = head - fromPos
	away = Vector3.new(away.X, 0, away.Z)
	away = if away.Magnitude > 1e-3 then away.Unit else view.cf.RightVector
	local side = view.cf.RightVector * (if away:Dot(view.cf.RightVector) >= 0 then 1 else -1)
	kick(view, head + Vector3.new(0, 0.6, 0), side * 28 * s.amp, 1)
	view:express("surprised", 0.5)
	Sfx.play("whoosh", head, 0.6, 1.3)
	view:vocal("gasp", 0.7)
	Tools.popText(head + Vector3.new(0, 1.5, 0), "nope!", C(255, 120, 90))
	if mine then
		send(view.chair, "dodge")
	end
end

-- Held by the head (Grip): "yank" = pulled about, "wriggle" = about to sit up straight whatever the hand wants.
local function grip(s, kind: string, mine: boolean)
	local view = s.view
	local over = view:headPosition() + Vector3.new(0, 1.5, 0)
	if kind == "yank" then
		s.annoy += 0.45 -- (a swat follows if this goes on)
		view:express("wince", 0.4, "annoyed", 1.4)
		view:vocal("ouch", 0.8)
		Tools.popText(over, "OW! My neck!", C(255, 120, 90))
	elseif kind == "wriggle" then
		s.wriggleUntil = os.clock() + G.WRIGGLE
		view:express(if view.personality == "ticklish" then "happy" else "annoyed", G.WRIGGLE)
		view:vocal(if view.personality == "ticklish" then "giggle" else "grumble", 0.8)
		Tools.popText(over, "lemme gooo!", C(255, 200, 90))
		hint(s, "wriggle", "They've been bent long enough! Ease the head back to the middle.")
	end
	if mine then
		send(view.chair, kind)
	end
end

-- What they make of a hand sign: {face, voice, word}. No cash, no score.
local SIGNS = {
	point = { "surprised", "gasp", "who, me?" }, peace = { "happy", "giggle", "peace!" }, fingerheart = { "happy", "ooh", "saranghae ♥" },
	heart = { "melt", "ooh", "awwww ♥" }, thumbsup = { "happy", "happy", "yesss!" }, ok = { "happy", "hum", "okay!" }, guns = { "knocked", "gasp", "got me!" },
	rock = { "openwide", "happy", "ROCK ON!" }, wave = { "happy", "giggle", "hiii!" },
}
local function sign(s, id: string, mine: boolean)
	local view, now = s.view, os.clock()
	if now - s.signT < R.SIGN_REST then
		return
	end
	s.signT = now
	local head, tell = view:headPosition(), SIGNS[id]
	view:express(tell[1], 0.9, "happy", 0.8)
	view:vocal(tell[2], 0.7)
	Tools.popText(head + Vector3.new(0, 1.5, 0), tell[3], if id == "heart" or id == "fingerheart" then C(255, 120, 170) else C(255, 230, 120))
	if id == "guns" then
		kick(view, head, -view.cf.LookVector * 14, 1) -- shot
	elseif id == "rock" then
		kick(view, head, view.cf.LookVector * 16, 1) -- bangs their head
	end
	if mine then
		send(view.chair, id)
	end
end

-- Poked with the pointing finger: fun at first, then not. (The dent is the finger's own: Gesture.aim, init.client remoteSoft.)
local POKED = { cheek = { "squish!", "hee hee!" }, forehead = { "bonk!", "anybody home?" }, belly = { "hoo hoo!", "oof!" } }
local CROSS = { "Hey!", "Quit it!", "Stop poking!", "I'm warning you..." }
local function poke(s, zone: string, spot: Vector3?, mine: boolean)
	local view, now = s.view, os.clock()
	s.pokes = (if now - s.pokeT < R.POKES.forget then s.pokes else 0) + 1
	s.pokeT = now
	local head, inward = view:headPosition(), -view.cf.LookVector
	local where = spot or (if zone == "belly" then view.cf * Vector3.new(0, 0.15, -0.5) elseif zone == "nose" then at(view, "Nose", view.decoded.points.noseTip) else head)
	view:_touched() -- wakes a dozing one, tickles a ticklish one
	Sfx.play("squeeze", where, 0.8, 1.1 + 0.08 * math.min(s.pokes, 8))
	if zone == "belly" then
		if view.body then
			view.body.rig.bellyV += Vector3.new(0, 0, 2.4) -- in, and jiggles back
		end
		kick(view, head, view.cf.LookVector * 7, 0.7) -- folds over it
	else
		kick(view, where, inward * (if zone == "forehead" then 12 else 7), 0.7)
	end
	local over = head + Vector3.new(0, 1.5, 0)
	if s.pokes > R.POKES.cross then
		s.annoy += R.POKES.annoy -- (a swat follows: hands off)
		view:express("annoyed", 1.6)
		view:vocal("grumble", 0.9)
		Tools.popText(over, "THAT'S IT!", C(255, 90, 90))
	elseif s.pokes > R.POKES.sweet then
		view:express("annoyed", 0.9)
		view:vocal("grumble", 0.6)
		Tools.popText(over, CROSS[s.pokes - R.POKES.sweet], C(255, 150, 90))
	elseif zone == "nose" then
		boop(s, false)
	else
		view:express("surprised", 0.3, "happy", 0.8)
		view:vocal(if zone == "forehead" then "gasp" else "giggle", 0.7)
		Tools.popText(over, POKED[zone][s.pokes], C(255, 200, 90))
	end
	if mine then
		send(view.chair, "poke", table.find(Gestures.ZONES, zone))
	end
end

----------------------------------------------------------------------------------------------------
-- The nose tap: a circle on the nose and a ring closing on it. Hit the circle when they meet and the sneeze is plugged.
local NOSE = 96 -- pixels across
local tappedAt = -math.huge
local nose = nil -- { gui, key, ring, stroke, s, sn, chair } once the first sneeze needs it

local function hideNose()
	if nose then
		nose.gui.Enabled, nose.sn = false, nil
	end
end

local function tapNose()
	local sn = nose and nose.sn
	if not sn or sn.sent then
		return
	end
	sn.sent = true -- one try: tapping early and often is no way to time it
	tappedAt = os.clock()
	local verdict = R.sneezeTap(os.clock() - sn.t0, sn.lead)
	local view = nose.s.view
	local over = at(view, "Nose", view.decoded.points.noseTip) + Vector3.new(0, 0.6, 0)
	if verdict == "good" then
		send(nose.chair, "bless", sn.id)
		Tools.popText(over, "nose plugged!", C(120, 220, 140))
	else
		Tools.popText(over, if verdict == "early" then "too soon!" else "too late!", C(255, 150, 90))
	end
	hideNose()
end

-- A pad's A is for the nose now, not for the hair. (A moment longer: the tap may hide the prompt before Input hears the same press.)
function Reactions.noseUp(): boolean
	return (nose ~= nil and nose.sn ~= nil) or os.clock() - tappedAt < 0.2
end

local function newNose()
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.ScreenInsets = "SneezeTap", false, 4, Enum.ScreenInsets.DeviceSafeInsets -- (as camera points are counted)
	local function round(class: string): any
		local o = Instance.new(class)
		o.AnchorPoint, o.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(NOSE, NOSE)
		local c = Instance.new("UICorner")
		c.CornerRadius, c.Parent = UDim.new(0.5, 0), o
		o.Parent = gui
		return o
	end
	local key = round("TextButton")
	key.BackgroundTransparency, key.Text, key.TextSize, key.Font = 0.2, "", 22, Enum.Font.LuckiestGuy
	key.TextColor3, key.TextStrokeTransparency, key.TextWrapped = C(255, 255, 255), 0, true
	local ring = round("Frame")
	ring.BackgroundTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.Parent = 6, ring
	key.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			tapNose()
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.ButtonA then -- (not RT: that is the work button, and wasted the one try)
			tapNose()
		end
	end)
	gui.Parent = Players.LocalPlayer.PlayerGui
	return { gui = gui, key = key, ring = ring, stroke = stroke }
end

local function drawNose(s, sn, chair: number)
	local v, on = workspace.CurrentCamera:WorldToViewportPoint(at(s.view, "Nose", s.view.decoded.points.noseTip))
	local verdict = R.sneezeTap(os.clock() - sn.t0, sn.lead)
	if not on or verdict == "late" then -- (the chance is gone: "WAIT..." again was a lie)
		hideNose()
		return
	end
	nose = nose or newNose()
	nose.gui.Enabled, nose.s, nose.sn, nose.chair = true, s, sn, chair
	local t, peak = os.clock() - sn.t0, sn.lead * R.SNEEZE.hitAt
	local good = verdict == "good"
	local size = NOSE * (1 + 2 * math.max(-0.2, (peak - t) / peak))
	local pref = UserInputService.PreferredInput
	nose.key.Position, nose.ring.Position = UDim2.fromOffset(v.X, v.Y), UDim2.fromOffset(v.X, v.Y)
	nose.ring.Size = UDim2.fromOffset(size, size)
	nose.key.BackgroundColor3 = if good then C(70, 200, 95) else C(255, 122, 89)
	nose.stroke.Color = if good then C(120, 240, 140) else C(255, 255, 255)
	nose.key.Text = if not good then "WAIT..." elseif pref == Enum.PreferredInput.Touch then "TAP!" elseif pref == Enum.PreferredInput.Gamepad then "PRESS " .. string.upper(Input.label(Enum.KeyCode.ButtonA)) .. "!" else "CLICK!"
end

local function achoo(s)
	local view = s.view
	s.sneeze = nil
	hideNose()
	local huge = Orders.rare(view.order) == "green"
	local nose = at(view, "Nose", view.decoded.points.noseTip)
	local fwd = view.cf.LookVector -- customer faces the stylist
	kick(view, nose, (Vector3.new(0, -14, 0) + fwd * 10) * s.amp * (if huge then 2.5 else 1), 1.2)
	view:express("knocked", 0.4, "surprised", 0.6)
	view:_burst("spray", view.decoded.points.noseTip, Vector3.new(0, -0.2, -1).Unit, view.boneIndex.Nose or view.iHead, if huge then 80 else 24)
	view:vocal("sneeze", 1)
	Sfx.play("whoosh", nose, 0.9, 0.6)
	Tools.popText(nose + Vector3.new(0, 0.6, 0), if huge then "AH-CHOOOOO!!!" else "ACHOO!", if huge then C(150, 230, 110) else C(140, 200, 255))
	return nose
end

----------------------------------------------------------------------------------------------------
-- Public

function Reactions.init(viewTable, relay)
	views = viewTable
	sendOnly = relay
	Grip.init(function(view, kind: string)
		grip(get(view), kind, true)
	end)
end

function Reactions.prune(keep)
	for userId in remote do
		if not keep or not keep(userId) then
			remote[userId] = nil
		end
	end
end

-- Server events for any chair (co-op sees every customer react in sync).
function Reactions.onServer(chair: number, ev)
	local view = views[chair]
	if not view or type(ev) ~= "table" then
		return
	end
	local s = get(view)
	local k, now = ev.k, os.clock()
	local head = view:headPosition()
	if k == "sneeze" or k == "achoo" or k == "blessed" then
		HudPlugs.sneeze(k, ev.lead or R.SNEEZE.lead)
	end
	if k == "squirm" then
		s.squirm = { id = ev.id, t0 = now, lead = ev.lead or 1, dur = ev.dur or 2, amp = ev.amp or s.amp, held = 0 }
		view:vocal("hum", 0.6, 1.2)
		Tools.popText(head + Vector3.new(0, 1.5, 0), "?!", C(255, 230, 120))
		if not HUD.teaching() then -- (it would stand in the lesson's place on a phone; the next squirm says it)
			hint(s, "squirm", "Squirmy customer! " .. Input.names().hold .. " holds their head still.")
		end
	elseif k == "sneeze" then
		s.sneeze = { id = ev.id, t0 = now, lead = ev.lead or R.SNEEZE.lead }
		view:vocal("gasp", 0.6, 1.2)
		Tools.popText(at(view, "Nose", view.decoded.points.noseTip) + Vector3.new(0, 0.5, 0), "ah... ahh...", C(140, 200, 255))
		if not HUD.teaching() then
			hint(s, "sneeze", "A sneeze is coming! Hit the nose when the circles meet!")
		end
	elseif k == "achoo" then
		s.settleUntil = now + 0.8 -- keep blades off through the kick and the spring back
		local nose = achoo(s)
		if s.current then
			local huge = Orders.rare(view.order) == "green" -- tears a tool away even from a newcomer, from farther off
			CameraRig.shake(if huge then 1.2 else 0.5)
			local hand = s.lastActive
			-- only a tool that is working: one just held stays in the hand
			if hand and hand.held and hand.using and (huge or s.level >= R.SNEEZE.dropLevel) and (tipOf(hand) - nose).Magnitude < (if huge then 5 else 3) then
				Tools.drop(hand) -- blown out of your hand (it hops back to the bench)
				Hands.impulse(hand, (Vector3.new(0, 10, 0) + view.cf.LookVector * 12) * (if huge then 2 else 1)) -- flung back toward you
			end
			hint(s, "achoo", "Next time hit the nose when the circles meet, for a tip.")
		end
	elseif k == "blessed" then
		s.sneeze, s.settleUntil = nil, now + 0.3
		hideNose()
		view:express("happy", 1.4)
		local e = bone(view, "Nose")
		if e then
			e.vr += Vector3.new(3, 0, 0) -- sniffle
		end
		Sfx.play("ding", head, 0.7, 1.2)
		Tools.popText(head + Vector3.new(0, 1.5, 0), "Bless you!" .. (if (ev.bonus or 0) > 0 then " +$" .. ev.bonus else ""), C(120, 220, 140))
	elseif k == "steadied" or k == "teamwork" then
		Sfx.play("ding", head, 0.6, if k == "teamwork" then 1.5 else 1.2)
		Tools.popText(head + Vector3.new(0, 1.5, 0), (if k == "teamwork" then "TEAMWORK!" else "Held steady!") .. (if (ev.bonus or 0) > 0 then " +$" .. ev.bonus else ""), C(120, 220, 140))
	elseif k == "dizzy" then
		s.dizzyUntil = now + (ev.dur or 4)
		Sfx.play("whoosh", head, 0.6, 0.6)
	elseif k == "forgive" then
		relax(s, false)
	end
end

-- Your own hand sign or poke, once it is there.
function Reactions.sign(chair: number, id: string)
	local s = views[chair] and views[chair].reaction
	if s and s.current then
		sign(s, id, true)
	end
end
function Reactions.poke(chair: number, zone: string, spot: Vector3)
	local s = views[chair] and views[chair].reaction
	if s and s.current then
		poke(s, zone, spot, true)
	end
end

-- Cosmetic echoes of a co-op partner's local reactions.
function Reactions.onOp(chair: number, op, userId: number)
	local view = views[chair]
	if not view or userId == me then
		return
	end
	local s = get(view)
	local k = op.k
	if k == "boop" then
		boop(s, false)
	elseif k == "giggle" then
		giggle(s, false)
	elseif k == "chomp" then
		view:express("bite", 1.5)
		Sfx.play("chomp", view:mouthPosition(), 0.8)
	elseif k == "unchomp" then
		view:express("happy", 0.8)
		Sfx.play("boing", view:mouthPosition(), 0.7)
	elseif k == "swat" then
		view:express("annoyed", 1.2)
		Sfx.play("slap", view:headPosition(), 0.4, 1.5)
	elseif k == "dodge" then
		dodge(s, view:headPosition() + view.cf.RightVector * (if math.random() < 0.5 then 1 else -1), false)
	elseif k == "trust" then
		relax(s, false)
	elseif k == "yank" or k == "wriggle" then
		grip(s, k, false)
	elseif k == "poke" and Gestures.ZONES[op.id] then
		poke(s, Gestures.ZONES[op.id], nil, false)
	elseif SIGNS[k] then
		sign(s, k, false)
	end
end

-- Partner hand positions (for co-op steadying), decoded from the Hands relay.
function Reactions.remoteHands(userId: number, buf)
	local d = Hands.decode(buf)
	if not d then
		return
	end
	local pts, holds = {}, false
	for _, h in d.hands do
		holds = holds or h.hold ~= nil
		if h.tool == 0 then -- only a bare hand holds a head
			table.insert(pts, h.cf.Position + h.cf.LookVector * 0.5)
		end
	end
	remote[userId] = { chair = d.chair, points = pts, holds = holds, t = os.clock() }
end

local function partnerSteadies(view): boolean
	local head, now = view:headPosition(), os.clock()
	for _, r in remote do
		if r.chair == view.chair and now - r.t < 0.6 then
			if r.holds then
				return true
			end
			for _, p in r.points do
				if (p - head).Magnitude < R.STEADY_RADIUS then
					return true
				end
			end
		end
	end
	return false
end

-- Local detection for the camera's chair; co-op steadying for every chair.
local function local_(s, dt: number, ctx)
	local view, now = s.view, os.clock()
	local active, parked = ctx.active, ctx.parked
	local head = view:headPosition()
	local chair = view.chair
	s.lastActive = active

	-- Squirm counter: a hand on the head long enough (yours, or a partner's)
	local sq = s.squirm
	if sq and not sq.sent and now - sq.t0 >= sq.lead then
		local mine = ctx.steadied or (bare(active) and (Hands.palmPosition(active) - head).Magnitude < 1.35)
		if view.steady then
			sq.held += math.min(dt, now - sq.t0 - sq.lead) -- (never ahead of the server's clock: it takes no early claim)
		end
		if mine and sq.held >= sq.dur * R.SQUIRM.holdFrac then
			sq.sent = true
			send(chair, "held", sq.id)
		end
	end

	-- Sneeze counter: time a tap on the ring that closes on their nose
	local sn = s.sneeze
	if HUD.teaching() then
		hideNose() -- (one thing to click at a time: this sneeze just goes off)
	elseif sn and not sn.sent and s.current then
		drawNose(s, sn, chair)
	end

	-- Boop: a slow bare fingertip arriving on the nose tip
	if bare(active) and not active.sign then -- (a pointing finger pokes: that is no tip)
		local tip = Hands.attachment(active, "IndexTip")
		local d = (tip - at(view, "Nose", view.decoded.points.noseTip)).Magnitude
		local speed = active.vel.Magnitude
		if d < R.BOOP.radius and s.noseFar and speed < R.BOOP.maxSpeed and now - s.boopT > R.BOOP.cooldown then
			boop(s, true)
		end
		s.noseFar = d > R.BOOP.radius * 1.6
	end

	-- Tickle: fingers or tools wiggling at the ears or neck build a giggle fit
	if now > s.tickleRest and now >= s.fitUntil then
		local touching = false
		local tip = tipOf(active)
		for _, spot in { at(view, "EarL", P.earL), at(view, "EarR", P.earR), at(view, "Neck", P.neckFront), at(view, "Neck", P.neckL), at(view, "Neck", P.neckR) } do
			if (tip - spot).Magnitude < R.GIGGLE.radius then
				touching = true
				break
			end
		end
		if touching then
			local rate = (R.GIGGLE.rate[view.personality] or 0.5) * s.amp -- newcomers crack up less often
			s.tickle += dt * rate * (if active.vel.Magnitude > 1.5 then 1 else 0.3)
			if s.tickle > R.GIGGLE.warn then
				hint(s, "tickle", "Hee... they're about to crack up! Move away from the ears and neck.")
			end
			if s.tickle >= 1 then
				giggle(s, true)
			end
		else
			s.tickle = math.max(0, s.tickle - dt * R.GIGGLE.decay)
		end
	end

	-- Annoyance -> swat (yanks, extra boops and pokes, slaps; massage and time calm it). Never at a hand that holds the head.
	local slaps = view.state.slaps or 0
	if slaps > s.slaps then
		s.annoy += 0.7 * (slaps - s.slaps)
	end
	s.slaps = slaps
	local hand = Hands.palmPosition(active)
	local near = (hand - head).Magnitude
	s.annoy = math.max(0, s.annoy - dt * R.SWAT.decay * (if view.expr == "relaxed" then 4 else 1))
	local sw = s.swat
	if not sw and s.served >= R.GATE.swat and s.annoy >= 1 and now > s.swatCD and near < 2 and not active.grip and not view:isStill() then
		local lead = R.lead(R.SWAT.lead, s.level)
		s.swat = { t0 = now, lead = lead }
		view:express("annoyed", lead + 0.8)
		view:vocal("grumble", 0.7)
		Tools.popText(head + Vector3.new(0, 1.5, 0), "Hey.", C(255, 120, 90))
		hint(s, "swat", "They've had enough! Pull your hand back.")
	elseif sw then
		view:lookAt(hand)
		if now - sw.t0 >= sw.lead then
			s.swat, s.swatCD = nil, now + R.SWAT.cooldown
			if near < R.SWAT.reach and not active.grip then
				local away = (hand - head)
				away = if away.Magnitude > 1e-3 then away.Unit else -view.cf.LookVector
				Hands.impulse(active, (away + Vector3.new(0, 0.4, 0)) * R.SWAT.force * s.amp)
				Sfx.play("slap", hand, 0.5, 1.5)
				Tools.popText(hand, "swat!", C(255, 120, 90))
				CameraRig.shake(0.2)
				s.annoy = 0.35
				send(chair, "swat")
			else
				view:express("annoyed", 0.6, "idle", 0.5) -- you backed off: "hmph"
				s.annoy = 0.6
			end
		end
	end

	-- Chomp: bare fingers lingering behind the teeth. Never a hand doing its job there (the toothbrush, or pulling the spinach out).
	local ch = s.chomp
	local tip = tipOf(active)
	local okTool = not active.held and not view.state.food
	local p = view:_invOf(view.iHead) * tip
	local front = math.huge
	for _, z in view.toothFront do
		front = math.min(front, z)
	end
	local mc = view.mouthC
	local deep = okTool and abs(p.X - mc.X) < 0.28 and abs(p.Y - mc.Y) < 0.22 and p.Z > front + 0.1
	if not ch then
		s.deepT = if deep then s.deepT + dt else math.max(0, s.deepT - dt * 2)
		if s.served >= R.GATE.chomp and s.deepT > R.CHOMP.after and now > s.chompCD then
			s.chomp = { phase = "warn", t0 = now, lead = R.lead(R.CHOMP.lead, s.level) }
			view:vocal("hum", 0.6, 0.8)
			Tools.popText(view:mouthPosition() + Vector3.new(0, 0.5, 0), "mmm...?", C(255, 200, 90))
			hint(s, "chomp", "Their jaw is closing! Pull out of the mouth.")
		end
	elseif ch.phase == "warn" then
		if not deep then
			s.chomp, s.chompCD, s.deepT = nil, now + 2, 0 -- got out in time
		elseif now - ch.t0 >= ch.lead then
			ch.phase, ch.t0, ch.hand = "bit", now, active
			ch.wrist0, ch.mouth0 = active.target.Position, view:mouthPosition()
			ch.max = R.CHOMP.bite[1] + (R.CHOMP.bite[2] - R.CHOMP.bite[1]) * s.level
			ch.pullT = 0
			view:express("bite", ch.max)
			Sfx.play("chomp", ch.mouth0, 1)
			Tools.popText(ch.mouth0 + Vector3.new(0, 0.5, 0), "CHOMP!", C(255, 120, 90))
			CameraRig.shake(0.3)
			send(chair, "chomp")
			hint(s, "chomped", "CHOMP! Tug your hand away to pull free.")
		end
	else
		-- bitten: the hand is held at the mouth and tugging drags the whole head along
		local mouth = view:mouthPosition()
		local anchor = ch.wrist0 + (mouth - ch.mouth0)
		local pull = ch.hand.target.Position - anchor
		Hands.setTarget(ch.hand, CFrame.new(anchor + pull * 0.2) * ch.hand.target.Rotation, ch.hand.shoulder)
		kick(view, mouth, pull * 6, dt * R.CHOMP.tug)
		ch.pullT = if pull.Magnitude > R.CHOMP.release then ch.pullT + dt else 0
		if ch.pullT > 0.12 or now - ch.t0 > ch.max or ch.hand ~= active then
			local dir = if pull.Magnitude > 1e-3 then pull.Unit else view.cf.LookVector
			kick(view, mouth, -dir * 25, 1) -- lets go: BOING back
			Hands.impulse(ch.hand, dir * 25)
			view:express("happy", 0.8)
			Sfx.play("boing", mouth, 1, 0.9)
			Tools.popText(mouth + Vector3.new(0, 0.5, 0), "BOING!", C(255, 200, 90))
			s.chomp, s.chompCD, s.deepT = nil, now + R.CHOMP.cooldown, 0
			send(chair, "unchomp")
		end
	end

	-- Slow, calm work earns back a wary customer's trust.
	if s.trust then
		local fast = false
		for _, hd in { active, parked } do
			local pos = Hands.palmPosition(hd)
			local v = hd.vel
			local toHead = head - pos
			local speedLimit = R.GRUDGE.dodgeSpeed * (1.3 - 0.3 * s.level)
			if toHead.Magnitude < R.GRUDGE.dodgeRadius and v.Magnitude > speedLimit and v:Dot(toHead) > 0 then
				fast = true
				if now > s.dodgeCD then
					s.dodgeCD = now + R.GRUDGE.dodgeCooldown
					s.trust = math.max(0, s.trust - 0.15)
					dodge(s, pos, true)
					hint(s, "dodge", "They flinch from fast hands. Move slowly to earn their trust.")
				end
			end
		end
		if not fast then
			s.trust += dt / R.GRUDGE.trustSecs
		end
		if s.trust >= 1 then
			relax(s, true)
		end
	end
end

function Reactions.frame(dt: number, ctx)
	-- the ring goes when its sneeze does, however it went: answered, walked away from, or the customer replaced
	if nose and nose.sn and not (nose.s.current and nose.s.sneeze == nose.sn and not nose.s.view.dead) then
		hideNose()
	end
	for chair, view in views do
		local s = get(view)
		s.current = chair == ctx.chair
		if partnerSteadies(view) then
			view:setSteadied(true)
			if s.current and not s.wasSteady then
				hint(s, "coop", "Your partner is holding the head: four hands, double steady!")
			end
			s.wasSteady = true
		elseif not s.current then
			view:setSteadied(false)
			s.wasSteady = false
		else
			s.wasSteady = false
		end
		if s.current and ctx.active and ctx.parked and not view.dead then
			local ok, err = pcall(local_, s, dt, ctx)
			if not ok then
				warn("[Reactions]", err)
			end
		end
	end
	local now = os.clock()
	for uid, r in remote do
		if now - r.t > 5 then
			remote[uid] = nil
		end
	end
end

return Reactions
