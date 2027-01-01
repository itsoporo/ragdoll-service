-- Floppy Salon client: wires input, camera, hands, tools, HUD and customer views to the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Motion = require(Shared:WaitForChild("Motion"))
local Orbit = require(Shared:WaitForChild("Orbit"))
local Spectate = require(Shared:WaitForChild("Spectate"))
local Orders = require(Shared:WaitForChild("Orders"))
local Patience = require(Shared:WaitForChild("Patience"))
local Reading = require(Shared:WaitForChild("Reading"))
local Street = require(Shared:WaitForChild("Street"))
local State = require(Shared:WaitForChild("CustomerState"))
local Vip = require(Shared:WaitForChild("Vip"))

local Sfx = require(script:WaitForChild("Sfx"))
local Voice = require(script:WaitForChild("Voice"))
local Input = require(script:WaitForChild("Input"))
local CameraRig = require(script:WaitForChild("CameraRig"))
local Fx = require(script:WaitForChild("Fx"))
local Hands = require(script:WaitForChild("Hands"))
local Tools = require(script:WaitForChild("Tools"))
local Counter = require(script:WaitForChild("Counter"))
local HudVip = require(script:WaitForChild("HudVip"))
local DrinkGauge = require(script:WaitForChild("DrinkGauge"))
local VipEntrance = require(script:WaitForChild("VipEntrance"))
local CashPrompt = require(script:WaitForChild("CashPrompt"))
local Upgrade = require(script:WaitForChild("Upgrade"))
local Truck = require(script:WaitForChild("Truck"))
local TruckShop = require(script:WaitForChild("TruckShop"))
local Ui = require(script:WaitForChild("Ui"))
local HUD = require(script:WaitForChild("HUD"))
local Music = require(script:WaitForChild("Music"))
local PassKeys = require(script:WaitForChild("PassKeys"))
local Prefs = require(script:WaitForChild("Prefs"))
local FxRewind = require(script:WaitForChild("FxRewind"))
local RewindView = require(script:WaitForChild("RewindView"))
local Reactions = require(script:WaitForChild("Reactions"))
local Surprises = require(script:WaitForChild("Surprises"))
local Grip = require(script:WaitForChild("Grip"))
local HandInput = require(script:WaitForChild("HandInput"))
local Gesture = require(script:WaitForChild("Gesture"))
local Reticle = require(script:WaitForChild("Reticle"))
local TouchKeys = require(script:WaitForChild("TouchKeys"))
local Station = require(script:WaitForChild("Station"))
local PadFocus = require(script:WaitForChild("PadFocus"))
local Antics = require(script:WaitForChild("Antics"))
local Gait = require(script:WaitForChild("Gait"))
local Intro = require(script:WaitForChild("Intro"))
local Quality = require(script:WaitForChild("Quality"))
local Lobby = require(script:WaitForChild("Lobby"))
local HudBuild = require(script:WaitForChild("HudBuild"))
local AfterHours = require(script:WaitForChild("AfterHours"))
local Callers = require(script:WaitForChild("Callers"))
local Sandwich = require(script:WaitForChild("Sandwich"))
local DecorView = require(script:WaitForChild("DecorView"))
local Pet = require(script:WaitForChild("Pet"))
local CoverWall = require(script:WaitForChild("CoverWall"))
local HudBoombox = require(script:WaitForChild("HudBoombox"))
local HudLobby = require(script:WaitForChild("HudLobby"))
local HudPause = require(script:WaitForChild("HudPause"))
local World = require(script:WaitForChild("World"))
World.build() -- first: the rest dresses it
local Scenery = require(script:WaitForChild("Scenery"))
Scenery.init()
require(script:WaitForChild("Filth")).init()

local CustomerView
do
	local ok, mod = pcall(require, script:WaitForChild("CustomerView", 15))
	if ok then
		CustomerView = mod
	else
		warn("[Client] CustomerView unavailable:", mod)
	end
end

local player = Players.LocalPlayer
for _, t in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack } do
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, t, false)
end

local net = Net.get()

----------------------------------------------------------------------------------------------------
-- Customers
local views = {} -- [chair] = CustomerView
local sent = {} -- [chair] = the server's info, also if this player must not see that customer (Prefs.hides)
local infos = {} -- [chair] = {order, seed, state, patience, thirsty}
local moods = {} -- [chair] = {patience 0..1, thirsty}
local pendingOps = {} -- [chair] = {{seq, op}}: partners' ops for a customer we have not built yet (replayed after)
local bubbles = {} -- [chair] = {att, label, view, untilT}
local walked = {} -- [chair] = when they set off, if that was heard before the customer themselves
local leavers = {} -- [chair] = the view of whoever is on the way out

-- When a customer set off and when they sit, on this client's clock (nil and never while they wait in line).
local function clocks(chair: number, info)
	info.setOff = if not info.walk or info.walk >= 0 then os.clock() - (info.walk or 1e3) else walked[chair]
	if info.entrance and info.waiting == "cover" then
		info.setOff = os.clock() -- not in the chair yet: they walk in (client/VipEntrance)
	end
	info.seatedAt = if info.setOff then info.setOff + Motion.walkSecs(chair, info.queue) else math.huge
end

-- The customer in a chair, once they are sitting in it: until then there is nobody to work on and no order.
local function seated(chair: number)
	local info = infos[chair]
	return if info and os.clock() >= info.seatedAt then info else nil
end
local function seatedView(chair: number)
	return if seated(chair) then views[chair] else nil
end

local function startMoving(chair: number)
	local info, view = infos[chair], views[chair]
	if not view or seated(chair) then
		return
	elseif info.setOff then
		Gait.arrive(view, os.clock() - info.setOff, if info.queue then chair else nil)
	else
		Gait.wait(view, chair, Intro.waits)
	end
end

-- Whoever is only here to be looked at makes room in memory. True if there was anybody.
local function freeSpare(): boolean
	local any = Intro.free()
	for chair, view in leavers do
		view:destroy()
		leavers[chair], any = nil, true
	end
	return any
end

local still = {} -- [chair] = until when time runs backwards there (the Time Stone): hands off, the server takes nothing
local function standsStill(chair: number): boolean
	return Lobby.shared.paused == true or os.clock() < (still[chair] or 0)
end

local freeSlap, freeSlapAt = true, -10
local function sendOnly(chair: number, op, visit: number?)
	local info = infos[chair]
	if info and not Lobby.watch and not Lobby.shared.paused and (not visit or visit == info.visit) then
		net.Op:FireServer(chair, op, info.visit)
	end
end
Reactions.init(views, sendOnly)

local function send(chair: number, op)
	if standsStill(chair) then
		return
	end
	if op.t == "slap" then
		Hands.hitstop(90)
		Input.haptic("slap")
		if freeSlap then
			-- the first slap of a session is a warning and costs nothing (sent as a bump: same wobble, no penalty; `free` = it still counts on the card)
			freeSlap, freeSlapAt = false, os.clock()
			op = { t = "bump", at = op.at, v = op.v, free = true }
			if views[chair] then
				views[chair]:handprint(op.at) -- the mark is still funny when the slap is free
			end
			HUD.toast("That was a SLAP! Customers hate it. Free this time, the next one costs you.")
		end
	elseif op.t == "pop" then
		Hands.hitstop(if (op.q or 0) > 0.8 then 70 else 40)
		Input.haptic(if (op.q or 0) > 0.8 then "popPerfect" else "pop")
	end
	local view = views[chair]
	if view then
		view:apply(op)
	end
	sendOnly(chair, op)
	Surprises.stroke(chair, op)
end
Surprises.init({ infos = infos, view = seatedView, coming = function(chair) return not Callers.hides(chair) and views[chair] or nil end, send = send, sendOnly = sendOnly })

local function currentChair()
	return CameraRig.chair()
end

local lend -- (below) the tool lent for the customer in view
local function refreshTicket()
	local chair = currentChair()
	lend()
	HUD.setCustomer(seated(chair), seatedView(chair), chair)
end

-- A device whose memory for runtime meshes does not fit every customer draws only the one it looks at (`solo`, for the rest
-- of the session; phones and tablets from the start, they ran out finding out) and, if even that fails, a simpler one (`spare`: no jelly, parts for hair or paint). Fails again: "stuck".
local solo, spare = Input.preferred() == Enum.PreferredInput.Touch, false
local building = {} -- [chair] = the info being built
local meshOff = false -- the experience forbids runtime meshes: the server's "out of memory" would be the wrong advice

-- Take a customer off screen but keep them: the picture goes, their state stays in infos and partners' ops queue up.
local function shelve(chair: number)
	local view = views[chair]
	if view then
		infos[chair].state = State.snapshot(view.state)
		views[chair] = nil
		view:destroy()
	end
end

local function buildView(chair: number)
	local info = infos[chair]
	if not (CustomerView and info) or views[chair] or building[chair] == info then
		return
	end
	building[chair] = info
	-- a phone has no memory for one coming and one going: the new one is built once the old one is out of sight
	local left = leavers[chair]
	while left and leavers[chair] == left and Quality.tier ~= "high" and os.clock() - left.leftAt < 2.8 do
		task.wait(0.1)
	end
	if left and Quality.tier ~= "high" then
		freeSpare()
	end
	local attempt = 0
	while infos[chair] == info and not (solo and chair ~= currentChair()) do
		if solo then
			for i in Config.CHAIRS do
				while i ~= chair and building[i] and chair == currentChair() do -- a half-built customer next door still holds memory
					task.wait(0.1)
				end
			end
			if infos[chair] ~= info or chair ~= currentChair() then
				break
			end
		end
		local wasSolo = solo
		info.hat = not (info.continued or info.doffed or seated(chair) and info.waiting ~= "cover") -- the Daily VIP comes in with it on (client/VipWear)
		local ok, view = pcall(CustomerView.new, chair, info, spare) -- yields (CreateMeshPartAsync)
		if infos[chair] ~= info then
			-- replaced while building (sync and a "customer" message raced): drop this one
			if ok and view then
				view:destroy()
			end
			break
		end
		if ok and view then
			view.visit = info.visit
			views[chair] = view
			for _, e in pendingOps[chair] or {} do -- partners kept working while we built
				if e.seq > (info.seq or 0) then -- older ones are already in the snapshot
					view:apply(e.op)
				end
			end
			pendingOps[chair] = nil
			startMoving(chair)
			if info.queue then
				Intro.take(chair, view)
			end
			if solo and chair ~= currentChair() then
				shelve(chair) -- looked away meanwhile
			end
			break
		end
		-- out of editable memory, usually
		warn("[Client] CustomerView.new failed:", view)
		if freeSpare() then -- the people who are only there to be seen were in the way: that says nothing about the device
			task.wait()
			continue
		end
		attempt += 1
		if attempt == 1 then -- nor does one failure: props or pictures may have been building at that moment
			task.wait(1)
			continue
		end
		if ok or wasSolo then
			Quality.editableFailed("customer")
		end
		if solo and chair ~= currentChair() then
			break
		elseif not solo then
			solo = true
			for i in Config.CHAIRS do
				if i ~= currentChair() then
					shelve(i)
				end
			end
		elseif wasSolo and not spare then
			spare = true
		elseif attempt >= 5 then -- let the server send somebody else, or nobody if that keeps happening
			local off = string.find(tostring(view), "not accessible", 1, true) ~= nil -- not the device: the experience's own setting
			meshOff = off
			task.spawn(function()
				if Lobby.watch then
					return
				end
				local called, _, message = pcall(net.Request.InvokeServer, net.Request, "stuck", chair, info.visit)
				if called and message then
					message = if off then "No customers: turn on Allow Mesh / Image APIs in Experience Settings, Security." else message
					repeat -- kept up while the chair stays empty: an empty salon with no reason given looks broken
						HUD.toast(tostring(message))
						task.wait(6)
					until infos[chair]
				end
			end)
			task.wait(5)
		end
		task.wait(math.min(attempt, 5) * 0.5)
	end
	if building[chair] == info then
		building[chair] = nil
	end
	if views[chair] and chair == currentChair() then
		refreshTicket()
	end
end

local function setCustomer(chair: number, info)
	info = info or nil -- sync sends `false` for empty chairs; HUD tests `~= nil`
	sent[chair] = info
	if info and not info.setOff then
		clocks(chair, info)
	end
	walked[chair] = nil
	if info and Prefs.hides(info.order, HUD.settings) then
		info = nil
	end
	local old = views[chair]
	local was = infos[chair]
	if old and was and ((info and (info.waiting == "cover" or was.seed == info.seed)) or Prefs.hides(was.order, HUD.settings)) then
		-- No walk out for a solo handoff, a hidden order, or the same customer drawn again after an order change.
		views[chair] = nil
		old:destroy()
		old = nil
	end
	if old then
		views[chair] = nil
		if leavers[chair] then
			leavers[chair]:destroy()
		end
		leavers[chair], old.leftAt = old, os.clock()
		Gait.leave(old, old.angry, function()
			old:destroy()
			if leavers[chair] == old then
				leavers[chair] = nil
			end
		end)
	end
	infos[chair] = info
	Intro.take(chair, if info and info.queue and not seated(chair) then true else nil)
	if not info then
		pendingOps[chair] = nil
	end
	if info then
		moods[chair] = { patience = info.patience or 1, thirsty = info.thirsty }
		if not info.queue and info.waiting ~= "cover" and os.clock() - info.setOff < 2 then
			Sfx.play("bell", Street.INSIDE + Vector3.new(0, 8, 0), 0.8)
		end
		buildView(chair)
		if infos[chair] ~= info then
			return
		end
	end
	if chair == currentChair() then
		refreshTicket()
	end
end

-- The switches moved: hide or show the customers in the chairs accordingly.
local function applyPrefs()
	Music.set(HUD.settings)
	for chair, info in sent do
		if (infos[chair] == nil) ~= Prefs.hides(info.order, HUD.settings) then
			task.spawn(setCustomer, chair, info)
		end
	end
end

local function say(chair: number, text: string)
	local view = views[chair]
	if not view or type(text) ~= "string" then
		return
	end
	local words = Ui.dialogue(text)
	if Input.preferred() == Enum.PreferredInput.Touch then
		if chair == currentChair() then
			HUD.toast(words, nil, true)
		end
		Voice.say(view, text, math.clamp(#text / 18, 1, 4))
		return
	end
	local b = bubbles[chair]
	if not b then
		local att = Instance.new("Attachment")
		att.Parent = workspace.Terrain
		local g = Instance.new("BillboardGui")
		g.Size = UDim2.fromOffset(260, 90)
		g.StudsOffset = Vector3.new(0, 1.9, 0)
		g.AlwaysOnTop = true
		g.LightInfluence = 0
		g.MaxDistance = 40
		g.Adornee = att
		local l = Instance.new("TextLabel")
		l.AnchorPoint = Vector2.new(0.5, 1)
		l.Position = UDim2.fromScale(0.5, 1)
		l.Size = UDim2.fromScale(1, 0)
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		l.TextColor3 = Ui.C.ink
		l.FontFace = Ui.F.body
		l.TextSize = 18
		l.AutoLocalize = false
		l.TextWrapped = true
		Instance.new("UICorner", l).CornerRadius = UDim.new(0, 14)
		local s = Instance.new("UIStroke", l)
		s.Thickness = 3
		s.Color = Ui.C.ink
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		local p = Instance.new("UIPadding", l)
		p.PaddingLeft, p.PaddingRight, p.PaddingTop, p.PaddingBottom = UDim.new(0, 10), UDim.new(0, 10), UDim.new(0, 6), UDim.new(0, 6)
		l.Parent = g
		g.Parent = att
		b = { att = att, label = l }
		bubbles[chair] = b
	end
	b.label.Text = words
	b.view, b.untilT = view, os.clock() + Reading.seconds(words)
	b.label.Parent.Enabled = true
	Voice.say(view, text, math.clamp(#text / 18, 1, 4)) -- moves the mouth too
end

----------------------------------------------------------------------------------------------------
-- Player state
local hands = { right = Hands.new(false), left = Hands.new(true) }
local active = hands.right
local holdSpot = nil -- where the empty active hand would take hold of the head with H (a raycast hit)
local workHigh = false -- the cursor was last on the upper half of the head: the other hand holds the chin, out of its way
local colorIndex = 1
local guard = 3 -- the level on the scissors (Orders.LEVELLED): index into Config.GUARDS
local lastUse = false
local lastPressAt = -10
local lastFinishAt, sureAbout, sureAt = 0, setmetatable({}, { __mode = "v" }), -10 -- (weak: it must not keep a customer who has left)
local profile = { cash = 0, unlocked = { starter = true }, stars = 0, served = 0 }
local kit = { starter = true } -- what may be used here: your own unlocks and your partners'

local function makeupDefault()
	local info = infos[currentChair()]
	local held = active.held
	if not (info and held) then
		return
	end
	local kind = if held.id == "lipstick" then "lips" else held.id
	for _, s in info.order.services do
		if s.kind == "makeup" and s.style == kind and s.color then
			colorIndex = s.color
		end
	end
end

-- Scissors with levels start on the one the ticket asks for now (or the one clicked on it); 1-5 changes it.
local rowGuard: number? = nil -- clicked while they were still on the bench
local function guardDefault()
	local info = infos[currentChair()]
	local held = active.held
	if not (info and held and Orders.guarded(held.id)) then
		return
	end
	local clicked = rowGuard
	rowGuard = nil
	if HUD.picking() then
		guard = #Config.GUARDS -- never the one asked for: the lesson wants it picked
	elseif clicked then
		guard = clicked
	else
		for _, s in info.order.services do
			if s.kind == "haircut" and s.style then
				guard = Orders.guardFor(views[currentChair()] and views[currentChair()].state, s.style)
			end
		end
	end
end

Tools.init({
	send = send,
	sendOnly = sendOnly,
	toast = function(text, kind)
		-- the free first slap already explained itself; drop Tools' "(-6)" line for it
		if os.clock() - freeSlapAt < 0.2 and string.find(text, "SLAP", 1, true) then
			return
		end
		HUD.toast(text, kind)
	end,
	meter = HUD.meter,
	event = function(name)
		HUD.event(name)
		if string.sub(name, 1, 5) == "grab:" then
			makeupDefault()
			guardDefault()
			Input.haptic("grab")
		elseif name == "cupdone" then
			local hand, cup = active, active.held
			task.delay(0.6, function() -- a moment to see it empty
				if cup and hand.held == cup then
					Tools.drop(hand)
					Tools.silence()
					if hand == active then
						Input.consumeUse() -- (still pressed: no slap)
					end
				end
			end)
		end
	end,
})

Antics.init({ popText = Tools.popText })

local function isMakeup(): boolean
	return active.held ~= nil and (active.held.id == "lipstick" or active.held.id == "blush" or active.held.id == "shadow")
end
-- 1-7, a click on a card or a swatch: the level of the scissors, or the colour of the make-up
local function setGuard(i)
	if isMakeup() then
		colorIndex = math.clamp(i, 1, 7)
		Sfx.play("ding", nil, 0.3, 1 + i * 0.05)
	elseif active.held and Orders.guarded(active.held.id) and Config.GUARDS[i] then
		guard = i
		Sfx.play("ding", nil, 0.3, 0.8 + i * 0.08)
	end
end

local hinted = {}
local function hintOnce(key: string, text: string)
	if not hinted[key] then
		hinted[key] = true
		HUD.toast(text)
	end
end
local function otherHand()
	return if active == hands.right then hands.left else hands.right
end
local function swapHands()
	Gesture.stop()
	HandInput.reset()
	-- the parked hand stays where it is; one that holds the head goes on holding it, one that holds the hair back is needed now
	if otherHand().grip and otherHand().grip.fringe then
		Grip.release(otherHand())
	end
	Hands.setGhost(active, 0)
	active = otherHand()
	Hands.calm(active) -- it glides to the cursor instead of slapping through the head
	holdSpot = nil
	Tools.silence()
	Sfx.play("whoosh", nil, 0.25, 1.4)
	HUD.swapped(active.left, Input.aim)
	Hands.flash(active)
	if active.left and not active.held and not active.grip and not otherHand().grip and seatedView(currentChair()) then
		hintOnce("empty", "Empty hand: " .. Input.names().click .. " on their head holds it still.")
	end
	makeupDefault() -- both hands share one colour
end
Input.on("Swap", function()
	swapHands()
end)
-- One hand at a time holds the head (Grip) and stays there; the other one works. at = a raycast hit, "chin", or nil = on the crown.
local function holdHead(hand, view, at)
	Gesture.stop()
	Grip.release(hands.left)
	Grip.release(hands.right)
	if Grip.take(hand, view, at) then
		HUD.event("hold")
		local k = Input.names()
		local info = infos[currentChair()]
		if info and info.order.tutorial then
			return -- on a phone these words would cover the lesson's next note for a quarter of a minute
		end
		if hand ~= active then
			hintOnce("holdOff", "Holding still! " .. k.hold .. " lets go, " .. k.swap .. " swaps hands.")
		else
			hintOnce("hold", k.drag .. " to tilt. " .. k.hold .. " lets go.")
		end
	end
end
-- H / HEAD: the left hand takes hold (the right never does), where it points if it is the one working, else out of the way; again lets go.
Input.on("Steady", function()
	local other, view = otherHand(), seatedView(currentChair())
	if other.grip and other.grip.fringe then
		Grip.release(other) -- from the hair to the head
	end
	if active.grip or other.grip then
		Grip.release(active)
		Grip.release(other)
	elseif view and not CameraRig.revealing() then
		local left = hands.left
		if not left.held then
			holdHead(left, view, if left == active then holdSpot elseif workHigh then "chin" else nil)
		else
			HUD.toast("Your left hand is full: put its tool down to hold the head.")
		end
	end
end)
-- Shift / HAIR: the spare hand gathers the fringe and keeps it out of the face; again lets it flop back.
Input.on("Fringe", function()
	if Input.preferred() == Enum.PreferredInput.Gamepad and Reactions.noseUp() then
		return
	end
	local other, view = otherHand(), seatedView(currentChair())
	if other.grip and other.grip.fringe then
		Grip.release(other)
	elseif not view or CameraRig.revealing() or Intro.active() then
		return
	elseif not (view.hair and view.hair:fringe()) then
		HUD.toast("There is no hair in their face to hold back.")
	elseif other.held and active.held then
		HUD.toast("Both hands are full: put a tool down to hold their hair back.")
	else
		if other.held then
			swapHands() -- the one with the tool goes on working
		end
		hinted.fringe = true
		Grip.release(active)
		Grip.release(otherHand())
		Grip.fringe(otherHand(), view)
	end
end)
-- G / B: put down what the hand has, else let go of the head, else back from the counter.
local function dropTool()
	Gesture.stop()
	HandInput.reset()
	if Station.away() and Input.preferred() == Enum.PreferredInput.Gamepad then
		Station.close() -- B backs out of a bench without dropping the tool we brought
	elseif active.grip then
		Grip.release(active)
	elseif active.held then
		Tools.drop(active)
		Input.consumeUse()
		Tools.silence()
	elseif Station.away() then
		Station.close()
	else
		Grip.release(otherHand())
	end
end
-- A tool asked for by name goes straight into the selected hand; the one that is in it already goes back. "hands" releases it.
local function takeTool(id: string?)
	if not id or id == "hands" then
		if active.held or active.grip then
			dropTool()
		end
		return
	end
	Gesture.stop()
	id = if Config.TOOL_BY_ID[id] then Config.rung(id, kit) else id -- the best of its kind lies on the bench
	local entry = Tools.entry(currentChair(), id)
	if not entry or CameraRig.revealing() or Intro.active() then
		return
	elseif active.held == entry then
		dropTool()
	elseif entry.locked then
		Tools.grab(active, entry) -- (only says where to buy it)
	else
		Station.fetch(id)
	end
end
local marker = Lobby.hint
HUD.on("marker", function(key, ...)
	marker(key, ...)
	if key == "truck" then
		require(script:WaitForChild("HudStarter")).afterDay(function() return profile end)
	end
end)

-- A tool changes hands, never the cursor. An explicit choice replaces what this hand held.
local function pickUp(entry)
	if not entry.locked then
		HandInput.reset()
		Grip.release(active)
		if entry.heldBy and entry.heldBy ~= active then
			Tools.drop(entry.heldBy)
		end
	end
	if Tools.grab(active, entry) then
		local c = currentChair()
		if infos[c] then marker("tool", c, infos[c].visit) end
		Station.close()
	end
end
Station.init({
	next = HUD.nextTool,
	grab = function(id: string)
		local entry = Tools.entry(currentChair(), id)
		if entry then
			pickUp(entry)
		end
	end,
})
Input.on("Station", function()
	if not CameraRig.revealing() and not Intro.active() then
		Gesture.cancel()
		Station.toggle()
	end
end)
Input.on("BenchLeft", function()
	Station.step(-1)
end)
Input.on("BenchRight", function()
	Station.step(1)
end)
TouchKeys.init()
Input.on("Gesture", Gesture.toggle)
Gesture.init({
	tell = HUD.toast,
	hands = hands,
	active = function()
		return active
	end,
	view = function()
		return seatedView(currentChair())
	end,
	before = function(id: string): boolean
		if id == "heart" and (active.grip or otherHand().grip) then
			HUD.toast("That one takes both hands: let go of the head first.")
			return false
		elseif id == "point" then
			if active.grip then
				swapHands() -- that hand is busy holding the head
			end
			hintOnce("poke", "Point at them. Give " .. Input.names().click .. " to poke.")
		end
		Tools.silence()
		return true
	end,
})
-- a click on the tool panel or on a job of the ticket (which may name a level)
HUD.on("tool", function(id: string, clicked: number?)
	local had = active.held ~= nil and Orders.guarded(active.held.id)
	rowGuard = if had then nil else clicked -- (guardDefault, once they are in the hand)
	if not (had and clicked and clicked ~= guard and active.held.id == Config.rung(id, kit)) then -- (another level of the scissors in the hand: they stay)
		takeTool(id)
	end
	if had and clicked then
		setGuard(clicked)
	end
end)
for id in Config.TOOL_BY_ID do
	Input.on("Tool_" .. id, function()
		if Gesture.key(tonumber(Config.TOOL_KEY[id])) then
			return
		end
		takeTool(id)
	end)
end
Input.on("Drop", dropTool)
Input.on("FoldTicket", HUD.foldTicket)
for i = 1, 7 do
	Input.on("Guard" .. i, function() -- a click on a level card or a swatch
		setGuard(i)
	end)
	Input.on("Key" .. i, function() -- a sign while the wheel is up, else the level or the makeup swatch
		if not Gesture.key(i) then
			setGuard(i)
		end
	end)
end
Input.on("GuardCycle", function()
	setGuard(if isMakeup() then colorIndex % 7 + 1 else guard % #Config.GUARDS + 1)
end)
local function emptyHands()
	Gesture.cancel()
	for _, hand in { hands.left, hands.right } do
		Grip.release(hand)
		if hand.held then
			Tools.drop(hand)
		end
	end
	Tools.silence()
	Station.close()
end
local function goChair(nextChair: number)
	if nextChair == currentChair() or not Config.CHAIRS[nextChair] then
		return
	end
	local kept = Lobby.station()
	if kept and not Lobby.watch and nextChair ~= kept then
		HUD.toast(if Lobby.mode() == "coop" then "Co-op: everybody works on this customer." else "Compete: you stay at your own chair.")
		return
	end
	emptyHands()
	local last = currentChair()
	if views[last] then
		views[last]:clearGuides() -- no tool will say so any more
	end
	CameraRig.setChair(nextChair)
	if solo then
		shelve(last)
		task.spawn(buildView, nextChair)
	end
	hands.left.initialized, hands.right.initialized = false, false
	refreshTicket()
	if not Lobby.watch then -- (sent to their own chair: only Compete and co-op have something to say about it)
		return
	end
	HUD.toast(if infos[nextChair] then Ui.format("Chair", "Chair %d: %s", nextChair, infos[nextChair].order.name) else Ui.format("Empty", "Chair %d (empty)", nextChair), nil, true)
end
HUD.on("chair", goChair) -- ticket rail chips jump straight to a chair
local flipDir = 1 -- which way round the salons the arrows are going
HUD.on("flip", function(dir: number) -- the watch bar's arrows: the chairs with somebody in them, then on to the next salon
	for chair = currentChair() + dir, if dir > 0 then #Config.CHAIRS else 1, dir do
		if infos[chair] then
			goChair(chair)
			return
		end
	end
	flipDir = dir
	task.spawn(Lobby.ask, "flip", dir)
end)

local function finish()
	if os.clock() - lastFinishAt < 1 then
		return
	end
	lastFinishAt = os.clock()
	local chair = currentChair()
	if not infos[chair] then
		HUD.toast("No customer in this chair.")
		return
	end
	Tools.flush()
	-- one slip of the F key must not send them away: with a job still open it takes a second ring
	local view = views[chair]
	local order = infos[chair].order
	local enough = view and order.tutorial and Orders.score(view.state, order, 0).steps[1].score >= Config.LESSON.cut -- (the server's gate: no second ring)
	if view and not enough and not (sureAbout[1] == view and os.clock() - sureAt < 6) then
		local job, started = Orders.unfinished(view.state, infos[chair].order)
		if job then
			sureAbout[1], sureAt = view, os.clock()
			for _, s in infos[chair].order.services do
				if started and s.kind == "haircut" and s.label == job then
					HUD.toast("Some hair is still red. Look behind them too! Ring again to send them away.", "error")
					return
				end
			end
			HUD.toast(Ui.format(if started then "BellUnfinished" else "BellUnstarted",
				"Are you sure? You haven't " .. (if started then "finished" else "started on") .. " %s. Ring again to send them away.", Ui.translate(job)), "error", true)
			return
		end
	end
	local visit = infos[chair].visit
	task.spawn(function()
		local ok, result, message = pcall(net.Request.InvokeServer, net.Request, "finish", chair, visit)
		if not infos[chair] or infos[chair].visit ~= visit then
			return
		end
		if not ok then
			HUD.toast("Couldn't reach the register. Try again!")
		elseif not result and message then
			HUD.toast(tostring(message))
		end
	end)
end
Input.on("Finish", finish)
HUD.on("finish", finish)
local buying = false -- one at a time: a second press landed before the camera had moved
CashPrompt.lesson = HUD.lesson
-- A refusal: if only cash was missing, Roblox's window for the pack that covers it, and why.
local function refused(message, short: number?)
	local line = CashPrompt.offer(short)
	HUD.toast(line or tostring(message), if line then "error" else nil, line ~= nil)
end
HUD.on("short", function(short: number) -- the licence: nothing is asked of the server
	if Lobby.hosting() then
		task.spawn(refused, "Need $" .. short .. " more", short)
	else
		HUD.toast("Need $" .. short .. " more")
	end
end)
HUD.on("buy", function(id, touring: boolean?)
	if buying then
		return
	end
	buying = true
	task.spawn(function()
		Upgrade.ask(id)
		local tier = workspace.Salon:GetAttribute("Tier")
		local ok, success, message, short = pcall(net.Request.InvokeServer, net.Request, "buy", id)
		if ok and success then
			Sfx.play("register", nil, 0.9)
		end
		local shown = Upgrade.done(id) -- (nobody could read a word before)
		task.delay(0.4, function() -- (the rest of a double tap)
			buying = false
		end)
		if ok and not success then
			refused(message or "Can't buy that yet", if touring then nil else short)
		elseif ok then
			HUD.toast(tostring(message or "Unlocked!"))
			local here = workspace.Salon:GetAttribute("Tier")
			if shown and here ~= tier then
				HUD.toast("Renovated! Welcome to " .. Config.SHOP_TIERS[here].name)
			elseif success and not shown then
				Sfx.play("jingle_unlock", nil, 0.8, 1)
			end
		else
			HUD.toast("Shop is closed right now. Try again!")
		end
	end)
end)
local saved = {} -- House Rules kept in the profile, as it has them; nil = not read yet
HUD.on("settings", function(s)
	Sfx.setMaster(s.volume, s.ambient, s.voiceVolume)
	Voice.setOn(s.voices)
	for _, name in { "volume", "voiceVolume", "musicVolume" } do -- sliders: sent once left alone (the server takes 6 requests a second)
		local v = s[name]
		if saved[name] ~= nil and saved[name] ~= v then
			saved[name] = v
			task.delay(1, function()
				if saved[name] == v then
					pcall(net.Request.InvokeServer, net.Request, name, v)
				end
			end)
		end
	end
	for _, name in { "voices", "ambient", "zoomHold", "cheatClosed" } do
		if saved[name] ~= nil and saved[name] ~= s[name] then
			saved[name] = s[name]
			task.spawn(pcall, net.Request.InvokeServer, net.Request, name, s[name])
		end
	end
	Input.zoomHold = s.zoomHold
	Input.unzoom()
	Input.twoThumb = s.twoThumb
	CameraRig.setDistance(s.distance)
	TouchKeys.setTwoThumb(s.twoThumb)
	Prefs.changed(s)
	applyPrefs()
end)
local modalUp = false
AfterHours.init({
	free = freeSpare,
	profile = function()
		return profile
	end,
	toast = HUD.toast,
	hands = function(playing)
		emptyHands()
		for _, h in hands do
			Hands.show(h, playing or not modalUp)
		end
	end,
})
HUD.on("after", AfterHours.open)
Sandwich.init({ infos = infos, view = seatedView, chair = currentChair, say = say })
Callers.init({
	infos = infos, hands = { hands.left, hands.right }, chair = currentChair, empty = emptyHands, send = sendOnly,
	view = function(chair)
		return views[chair]
	end,
	free = function()
		return not (modalUp or Lobby.shared.paused or Lobby.watch or Intro.active() or Upgrade.showing() or CameraRig.revealing() or Station.away())
	end,
	show = function(on)
		for _, h in hands do
			Hands.show(h, on or not modalUp)
		end
	end,
	changed = function(chair)
		if chair == currentChair() and seated(chair) then
			refreshTicket()
		end
	end,
})
local metaUI = nil
local StylistCard = require(script:WaitForChild("StylistCard"))
HUD.on("modal", function(on)
	modalUp = on
	-- your own gloves stay out of the title, the cover and the time card
	for _, h in hands do
		Hands.show(h, not on or AfterHours.isOpen() or Callers.isOpen())
	end
	TouchKeys.setHidden(on)
	Gesture.cancel()
	if metaUI then
		metaUI.setHidden(on, not HUD.settled())
		StylistCard.place(if on or not HUD.settled() then nil else "game")
	end
end)
-- NEXT CUSTOMER, NEXT DAY, the catalogue's franchise licence and SKIP on the tutorial note
for _, kind in { "nextCustomer", "nextShift", "franchise", "skipTutorial" } do
	local function ask()
		local visit = if kind == "nextCustomer" and infos[1] then infos[1].visit else nil
		task.spawn(function()
			local ok, success, message, short = pcall(net.Request.InvokeServer, net.Request, kind, visit)
			if not ok then
				HUD.toast("Couldn't reach the salon. Try again!")
			elseif message and not success then
				refused(message, short)
			elseif message then
				HUD.toast(tostring(message))
			end
			if ok and success and kind == "skipTutorial" then
				HUD.endTutorial()
			end
			if ok and success and kind == "franchise" then
				Sfx.play("register", nil, 0.9)
				Sfx.play("jingle_unlock", nil, 0.8, 1)
			end
		end)
	end
	HUD.on(kind, if kind == "nextShift" then function()
		task.spawn(Intro.reveal, ask) -- first a look at the front, if the builders were there
	end else ask)
end

-- The Time Stone (server/Rewind has the rules).
local STONE = Config.TIME_STONE
local stoneAt = 0 -- when this salon's works again
-- Seconds until then; nil = no key for it: not ours, or nobody here to use it on.
local function stone(): number?
	local info = seated(currentChair())
	if not info or info.order.tutorial or Lobby.watch or Lobby.shared.paused or Lobby.mode() == "compete" or not (profile.timeStone or PassKeys.has("timeStone")) then
		return nil
	end
	return math.max(0, math.ceil(stoneAt - os.clock()))
end
Input.on("Rewind", function()
	local left = stone()
	if not left or CameraRig.revealing() or Intro.active() then
		return
	elseif left > 0 then
		HUD.toast(Ui.format("Cooldown", "The Time Stone needs %d more seconds.", left), "error", true)
		return
	end
	Tools.flush()
	local ok, done, why = pcall(net.Request.InvokeServer, net.Request, "rewind", currentChair(), infos[currentChair()].visit)
	if not (ok and done) then
		HUD.toast(tostring(ok and why or "Couldn't reach the salon. Try again!"))
	end
end)

-- Somebody used it on the customer in that chair: info is how they are now.
local function rewound(chair: number, info, who: string, userId: number)
	stoneAt, still[chair] = os.clock() + STONE.rest, os.clock() + STONE.show
	if chair == currentChair() and not modalUp and not CameraRig.revealing() and not Intro.active() then
		Tools.silence()
		Gesture.cancel()
		FxRewind.play(STONE.show)
		HUD.toast(if userId == player.UserId then Ui.translate("You turned back time!") else Ui.format("Rewind", "%s turned back time!", who), nil, true)
	end
	local view, now = views[chair], infos[chair]
	if view and now and now.visit == info.visit then
		now.state, now.seq, now.order.thirsty = info.state, info.seq, info.order.thirsty
		moods[chair], view.patience = { patience = info.patience, thirsty = info.thirsty }, info.patience
		RewindView.play(view, info.state, STONE.show)
	else
		setCustomer(chair, info) -- not drawn here (yet)
	end
end

----------------------------------------------------------------------------------------------------
-- Server messages

-- Tools follow what the server allows here (Remotes "Unlocks" = union of present players, set by `look`). Not profile.unlocked: that
-- knows of a purchase before client/Upgrade has shown it.
local function applyUnlocks()
	local u = { starter = true }
	local room = net.Op.Parent:GetAttribute("Unlocks")
	for _, id in string.split(if type(room) == "string" then room else "", ",") do
		if id ~= "" then
			u[id] = true
		end
	end
	for _, item in Config.UNLOCKS do -- not the tools of a service this player switched off
		if Config.hides(item, profile.off) then
			u[item.id] = nil
		end
	end
	local info = seated(currentChair())
	local lent = info and info.order.lent
	u.lent = if lent and not Config.owns(Config.TOOL_BY_ID[lent], u) then lent else nil -- (Shared.Taste)
	kit = u
	Orders.kit = u -- which rung of a ladder the slip and the hints point at
	Tools.setUnlocked(u, profile)
	HUD.setUnlocked(u)
end
net.Op.Parent:GetAttributeChangedSignal("Unlocks"):Connect(applyUnlocks)
lend = function()
	local info = seated(currentChair())
	if (info and info.order.lent) ~= kit.lent then
		applyUnlocks()
	end
end

-- How far back the camera stands is kept in the profile: read once, sent when it has been left alone for a moment.
local savedDistance, lastDistance, distanceAt = nil, nil, 0
local function keepDistance()
	local now = CameraRig.distance()
	if now ~= lastDistance then
		lastDistance, distanceAt = now, os.clock()
		HUD.settings.distance = now -- walked or wheeled: the slider in the House Rules shows it
	end
	if savedDistance and math.abs(now - savedDistance) > 0.01 and os.clock() - distanceAt > 1.5 then
		savedDistance = now
		task.spawn(pcall, net.Request.InvokeServer, net.Request, "distance", now)
	end
end

local function onProfile(p)
	if type(p) ~= "table" then
		return
	end
	if profile.testSlot ~= p.testSlot then
		savedDistance, saved.voices = nil, nil
		Prefs.reset()
	end
	if not savedDistance then
		savedDistance = p.distance or Orbit.START
		CameraRig.setDistance(savedDistance)
	end
	if saved.voices == nil then
		saved.voices, saved.zoomHold = p.voices ~= false, p.zoomHold == true
		HUD.settings.voices, HUD.settings.zoomHold = saved.voices, saved.zoomHold
		saved.cheatClosed = p.cheatClosed == true
		HUD.settings.cheatClosed = saved.cheatClosed
		saved.ambient = p.ambient ~= false
		saved.volume, saved.musicVolume = p.volume or HUD.settings.volume, p.musicVolume or HUD.settings.musicVolume
		HUD.settings.ambient, HUD.settings.volume, HUD.settings.musicVolume = saved.ambient, saved.volume, saved.musicVolume
		saved.voiceVolume = p.voiceVolume or saved.volume -- (never touched: as loud as the effects, as before)
		HUD.settings.voiceVolume = saved.voiceVolume
		Sfx.setMaster(saved.volume, saved.ambient, saved.voiceVolume)
		Voice.setOn(saved.voices)
		Input.zoomHold = saved.zoomHold
		Prefs.load(p, HUD.settings)
		applyPrefs()
	end
	local before = profile.cash
	profile = p
	profile.unlocked = profile.unlocked or {}
	profile.unlocked.starter = true
	HUD.setProfile(profile)
	HudBuild.profile(profile)
	World.setCash(profile.cash or 0)
	Music.profile(profile) -- first call starts the music
	applyUnlocks()
	if (p.cash or 0) > (before or 0) then
		Sfx.play("register", nil, 0.8) -- "cash" is not in the audio manifest
	end
end

local function onResult(chair, result)
	if infos[chair] then
		infos[chair].served = true -- (a VIP who is done is no news: client/HudVip)
	end
	local view = views[chair]
	if view then
		view.angry = (result.stars or 1) <= 2 -- how they walk out
		view.patience = nil -- the wait is over: from here on their face is about the work
	end
	local order = sent[chair] and sent[chair].order -- (also of somebody this player does not see)
	HudLobby.keep(chair, view) -- Compete ends on everybody's side by side
	if Lobby.watch then -- no cover: that is for whoever did it
		if view then
			view:express(if (result.stars or 1) >= 3 then "happy" else "annoyed", 3)
			view:vocal(if (result.stars or 1) >= 3 then "happy" else "grumble", 0.8)
		end
		return
	end
	if HUD.titled() or Intro.active() then -- on the title or in the film: a partner's bell puts no cover over it
		if chair == currentChair() then -- (but nothing of that customer stays in the hands)
			emptyHands()
			if view then
				view:clearGuides()
			end
			HUD.endTutorial()
		end
		return
	end
	if chair == currentChair() then
		Station.close()
		Gesture.cancel()
	end
	if chair == currentChair() and view then
		for _, hand in { hands.left, hands.right } do
			Grip.release(hand)
			if hand.held then
				Tools.drop(hand)
			end
		end
		Tools.silence()
		view:clearGuides()
		view:apply({ t = "spin", angle = 0 }) -- face the camera for the reveal and the cover photo
		view:express(if (result.stars or 1) >= 3 then "happy" else "annoyed", 3)
		Sfx.play("whoosh", view:headPosition(), 0.8, 0.7)
		HUD.reveal()
		if (result.stars or 1) >= 4 then
			task.delay(0.5, Fx.burst, "shine", view:headPosition())
		end
		if (result.cash or 0) > 0 then
			task.delay(1.7, Fx.burst, "money", view:headPosition() - Vector3.new(0, 0.8, 0))
		end
		CameraRig.reveal(view:headPosition(), 3.2, function()
			HUD.showResult(result, order)
			view:vocal(if (result.stars or 1) >= 3 then "happy" else "grumble", 0.8)
			local stars = result.stars or 1
			if stars >= 5 or stars <= 1 then
				Sfx.play(if stars >= 5 then "jingle_five_star" else "jingle_one_star", nil, 0.8, 1)
			end
		end)
		HUD.event("finish")
	elseif chair == currentChair() and not modalUp then -- (joining can finish a partner's visit: no cover over the title)
		HUD.showResult(result, order)
	end
end

local synced = false -- in a salon: there is something to show

-- What the salon looks like and what may be used in it (server/Shift refreshShop). The attributes are this client's own: everything
-- that builds a customer, a walk or a tool panel reads them. instant = another salon, not a change to this one.
local function look(l, instant: boolean?)
	local room = net.Op.Parent
	room:SetAttribute("Chair", l.chair)
	room:SetAttribute("Cape", l.cape)
	room:SetAttribute("Unlocks", table.concat(l.unlocks, ","))
	World.setShop(l.tier, l.decor, l.chair, l.repairs, instant)
end

-- Another salon on screen: our own, a friend's, one we watch, or the one of another save slot. Everything of the last one goes at once.
local function enterSalon(e)
	HudBuild.close()
	AfterHours.stop()
	Callers.stop()
	Sandwich.stop()
	Upgrade.stop()
	HudPause.enter()
	Lobby.enter(e)
	emptyHands()
	CameraRig.endReveal()
	Hands.pruneRemotes()
	Reactions.prune()
	table.clear(pendingOps)
	table.clear(walked)
	for chair in Config.CHAIRS do
		for _, list in { views, leavers } do
			if list[chair] then
				list[chair]:destroy()
				list[chair] = nil
			end
		end
		sent[chair], infos[chair], moods[chair] = nil, nil, nil
	end
	HUD.enter()
	HUD.spectators(#(e.shared.spectators or {}))
	if not e.watch then
		profile.cash = e.profile.cash -- (another save's money is no pay: no till bell)
		onProfile(e.profile)
		HUD.setDay(e.shift)
	end
	HUD.crew(e.shared.goal)
	Hands.event(e.shared.event)
	look(e.shared.look, true)
	HudBuild.layout(e.shared.furniture)
	Pet.layout(e.shared.furniture)
	task.spawn(Pet.show, e.shared.pet)
	CoverWall.show(e.shared.covers)
	HudBoombox.song(e.shared.song)
	local start = select(2, Lobby.station())
	if e.watch then
		local from, to = #Config.CHAIRS, 1 -- the first one with somebody in it, coming from the left: the last, going back
		if flipDir < 0 then
			from, to = 1, #Config.CHAIRS
		end
		for chair = from, to, if from > to then -1 else 1 do
			start = if e.chairs[chair] then chair else start
		end
	end
	CameraRig.setChair(start)
	if start ~= 1 and not e.watch then
		HUD.toast(Ui.format("Station", "You're on chair %d in this salon.", start), nil, true)
	end
	hands.left.initialized, hands.right.initialized = false, false
	stoneAt = os.clock() + (e.stoneRest or 0)
	table.clear(still)
	synced = true
	for chair = 1, #Config.CHAIRS do
		task.spawn(setCustomer, chair, e.chairs[chair]) -- one chair's slow build must not hold up the others
	end
	HudLobby.enter()
	if e.summary then
		HUD.showSummary(e.summary)
	end
end

local function onShop(kind, a, b, c, d)
	if kind == "profile" then
		onProfile(a)
	elseif kind == "enter" then
		enterSalon(a)
	elseif kind == "newSalon" then
		if HUD.titled() or not Intro.active() then -- (else the film or the flight is on)
			HUD.newSalon()
		end
	elseif kind == "room" then
		local before = Lobby.shared[a]
		Lobby.set(a, b)
		if a == "crew" or a == "paused" or a == "plugs" then
			HudPause.refresh()
		end
		if a == "look" then
			Upgrade.look(b, before)
		elseif a == "furniture" then
			HudBuild.layout(b)
			Pet.layout(b)
		elseif a == "pet" then
			task.spawn(Pet.show, b)
		elseif a == "covers" then
			CoverWall.show(b)
		elseif a == "song" then
			HudBoombox.song(b)
		elseif a == "goal" then
			HUD.crew(b)
		elseif a == "event" then -- (the day's banner tells: HudDay)
			Hands.event(b)
		elseif a == "plugs" or a == "idle" then -- (client/NosePlugs and client/HudPause read them)
		elseif a == "inShop" then
			if Lobby.watch then
				HudLobby.refresh()
			end
		elseif a == "after" then -- (client/AfterHours reads the scores as it draws them)
		elseif a == "spectators" then -- who watches us work: their heads go when they do (Hands.spectator)
			Hands.spectators(b)
			HUD.spectators(#b)
		else -- the mode, the people
			local kept = Lobby.station()
			if kept and not Lobby.watch and kept ~= currentChair() then
				goChair(kept)
				if Lobby.mode() ~= "shop" then -- (alone again after a duel: back to the first chair, without a word)
					HUD.toast(if Lobby.mode() == "coop" then "Co-op: everybody moves to chair " .. kept .. "." else "Compete: your station is chair " .. kept .. ".") -- (so being moved is no mystery)
				end
			end
			Hands.pruneRemotes(Lobby.stream)
			Reactions.prune(Lobby.stream)
			refreshTicket()
			HudLobby.refresh()
		end
	elseif kind == "lobby" then
		HudLobby.push(a, b, c, d)
	elseif kind == "duel" then
		HudLobby.duel(a)
	elseif kind == "customer" and type(a) == "number" then
		if b and Lobby.mode() == "compete" and a == Lobby.station() then
			HudLobby.dropDuel() -- the clock runs: no old scores over the new customer
		end
		if b then
			HudVip.heard(b, sent[a])
			b.entrance = Vip.entrance(b, sent[a], Lobby.watch)
		end
		setCustomer(a, b)
	elseif kind == "walk" and type(a) == "number" then -- out of the line
		walked[a] = os.clock()
		local info = infos[a]
		if info then
			if not info.setOff then
				info.news = true
				clocks(a, info)
				startMoving(a)
			end
			walked[a] = nil
		end
	elseif kind == "result" and type(a) == "number" and type(b) == "table" then
		onResult(a, b)
	elseif kind == "toast" and type(a) == "string" and not (meshOff and string.find(tostring(a), "out of memory", 1, true)) then
		HUD.toast(a)
	elseif kind == "admin" and type(a) == "string" then -- the answer to a moderator's chat command (server/Admin)
		local channels = game:GetService("TextChatService"):FindFirstChild("TextChannels")
		local general = channels and channels:FindFirstChild("RBXGeneral")
		if general then
			general:DisplaySystemMessage(a)
		end
	elseif kind == "daily" then
		local text = require(script:WaitForChild("HudDaily")).got(a, b, c)
		if text then
			HUD.toast(text, nil, true)
		end
	elseif kind == "summary" and type(a) == "table" then
		HUD.showSummary(a)
	elseif kind == "renovate" and type(b) == "string" then -- World swaps the room at peak dust (~0.9 s)
		Sfx.play("whoosh", nil, 1, 0.6)
		task.delay(1, function()
			Sfx.play("ding", nil, 0.9)
			Sfx.play("happy", nil, 0.7)
			HUD.toast("Renovated! Welcome to " .. b)
			Fx.burst("upgrade", CameraRig.eyeCFrame() * Vector3.new(0, 1, -10))
		end)
	elseif kind == "decor" and typeof(b) == "Vector3" then
		Sfx.play("ding", b, 0.9, 1.2)
		Fx.burst("upgrade", b)
	elseif kind == "shift" then
		AfterHours.stop()
		Upgrade.stop()
		Sfx.play("jingle_shift_start", nil, 0.8, 1)
		HUD.setDay(a, true)
	elseif kind == "today" then
		HUD.setDay(a)
	elseif kind == "opening" and type(a) == "number" then
		HUD.dayOpening(a)
	elseif kind == "ready" and type(a) == "number" and type(b) == "number" then
		HUD.ready(a, b)
	elseif kind == "bought" and type(a) == "string" then
		Upgrade.partner(a)
	elseif kind == "react" and type(a) == "number" and type(b) == "table" then
		Reactions.onServer(a, b)
	elseif kind == "call" and type(a) == "number" and type(b) == "table" then
		Callers.onServer(a, b)
	elseif kind == "sandwich" and type(a) == "number" and type(b) == "table" then
		Sandwich.onServer(a, b)
	elseif kind == "surprise" and type(a) == "number" and type(b) == "table" then
		Surprises.onServer(a, b)
	elseif kind == "rewind" then
		rewound(a, b, c, d)
	elseif kind == "stoneRest" then
		stoneAt = os.clock() + a
	elseif kind == "say" and type(a) == "number" then
		say(a, b)
	elseif kind == "mood" and type(a) == "number" and type(b) == "table" then
		moods[a] = b
		if views[a] then
			views[a].patience = b.patience
		end
		if infos[a] then
			infos[a].order.thirsty = b.thirsty
		end
	end
end
World.changed = onShop -- "renovate" and "decor"
net.Shop.OnClientEvent:Connect(onShop)

net.Op.OnClientEvent:Connect(function(chair, op, userId, seq, visit)
	if not Lobby.acceptOp(infos[chair], op, userId, seq, visit) then
		return
	end
	local view = views[chair]
	if view and op.t == "react" then
		Reactions.onOp(chair, op, userId)
	elseif view then
		view:apply(op)
	elseif op.t ~= "react" then
		local queue = pendingOps[chair] or {}
		pendingOps[chair] = queue
		table.insert(queue, { seq = seq or 0, op = op })
	end
end)

net.Hands.OnClientEvent:Connect(function(userId, buf, stream)
	-- unreliable packets can land after somebody left: don't respawn ghost hands for whoever does not work here
	local member = Lobby.member(userId)
	if userId ~= player.UserId and stream and member and member.stream == stream then
		Reactions.remoteHands(userId, buf)
		Hands.receive(userId, buf, Tools.factory, member.seat, Lobby.watch)
	end
end)

-- A spectator's camera: only from somebody the server lists as watching (a late packet must not bring a head back).
net.Look.OnClientEvent:Connect(function(userId, buf)
	local chair, pos, look = Spectate.decode(buf)
	if chair and not Lobby.watch and table.find(Lobby.shared.spectators or {}, userId) then
		local who = Players:GetPlayerByUserId(userId)
		Hands.spectator(userId, pos :: Vector3, look :: Vector3, if who then who.DisplayName else Ui.translate("Spectator"))
	end
end)

----------------------------------------------------------------------------------------------------
-- Aim: camera ray -> customer (hover above, touch when using) -> plane at customer depth -> station tools
local workingUntil = 0 -- a tool is on the customer: they hold still for it
local surprised = false -- a surprise has the hand (Surprises.hand)
local lap = false -- a bare hand is rubbing hair off the clothes: the camera bends over
local lastAimAt = -10 -- the title, a cover or a reveal has had the cursor since
local lastAim = Vector2.zero
local mouseSpeed = 0 -- screen heights a second, up at once and down over a moment: a moving mouse keeps the glove off the face
local pinned, pinnedOn = nil, nil -- the player's zoom: the spot from the head's middle, and whose head
local aimRest, restHand, restPoint, restNormal = 0, nil, nil, Vector3.yAxis -- how long the cursor has been still, and where the hand waits
local FINE_TOOLS = { suction = true, extractor = true, toothbrush = true, lipstick = true, blush = true, shadow = true, trimmer = true, browpencil = true }
-- The active hand makes a sign (Gesture): nothing under the cursor is worked on. A press ends it, but the pointing finger's pokes.
local function signFrame(view, chair, origin: Vector3, dir: Vector3, dt: number)
	local pressed = Input.using and not lastUse
	lastUse, lastAimAt, lastAim = Input.using, os.clock(), Input.aim
	HandInput.reset()
	holdSpot, aimRest, lap = nil, 0, false
	active.keep = 0 -- the pointing finger may touch them
	Tools.hover(nil)
	Reticle.update(nil)
	CameraRig.lookDown(false)
	CameraRig.setZoom(nil, 0, nil) -- a sign needs room
	Hands.fadeGhost(active, 0, dt)
	local tip = if active.held then CameraRig.eyeCFrame().Position else Hands.attachment(active, "IndexTip") -- (the tucked tool is nowhere near them)
	Tools.use({ hand = active, view = view, chair = chair, order = infos[chair] and infos[chair].order, tip = tip, rawTip = tip, using = false, pressed = false, guard = guard, color = colorIndex, dt = dt })
	if active.sign.aims then
		Gesture.aim(active, view, if view then view:raycast(origin, dir) else nil, origin, dir, pressed, dt)
	end
end

-- Studs between the cursor's line of sight and a hand's palm.
local function fromPalm(h, origin: Vector3, dir: Vector3): number
	local to = Hands.palmPosition(h) - origin
	return (to - dir.Unit * math.max(0, to:Dot(dir.Unit))).Magnitude
end

-- A glove between the camera and their face hides the work: see-through while it is there. (The sleeves see to themselves: ArmPath.overThem.)
local function overFace(h, head: Vector3): boolean
	local eye = workspace.CurrentCamera.CFrame.Position
	return fromPalm(h, eye, head - eye) < 0.8
end

-- A short press on nothing the hands could work on, let go where it went down: the decor behind it answers.
-- It only watches the press, the hands get it all the same.
local tap = nil
local function tapDecor(pressed: boolean, free: boolean, ray: Ray, height: number)
	if pressed then
		tap = if free then { at = os.clock(), aim = Input.aim } else nil
	elseif tap and not Input.using then
		if os.clock() - tap.at < 0.3 and (Input.aim - tap.aim).Magnitude < height * 0.02 then
			DecorView.pokeAt(ray.Origin, ray.Direction)
		end
		tap = nil
	end
end

local function aimFrame(dt)
	local camera = workspace.CurrentCamera
	local chair = currentChair()
	local view = seatedView(chair)
	local ray = camera:ViewportPointToRay(Input.aim.X, Input.aim.Y)
	local origin, dir = ray.Origin, ray.Direction * 30
	if active.sign and not active.sign.aims and Input.using and not lastUse then
		Gesture.stop() -- back to work
	end
	if active.sign then
		signFrame(view, chair, origin, dir, dt)
		return view, chair
	end

	local away = Station.away()
	local hit = if view and not away then view:raycast(origin, dir) else nil
	if not view or away then
		hit = nil
	elseif active.held and State.CUT[active.held.id] then
		hit = view:hairHit(origin, dir, hit) or hit -- the blades close on the strand under the cursor, wherever it hangs
	elseif active.held and active.held.id == "spray" then
		hit = if hit and hit.tag == "scalp" then hit else view:hairHit(origin, dir, hit) or hit -- the fringe, not the face behind it
	elseif State.SWEEP[if active.held then active.held.id else "hands"] and (active.held or view.shed.lying > 0) then
		local cloth = view.shed:hit(origin, dir)
		-- (with a brush or a blower, hair hanging down over the shoulders does not hide what lies under it)
		if cloth and not (hit and hit.dist < cloth.dist - (if active.held then 0.8 else 0)) then
			hit = cloth
		end
	end
	local sip = if view and not away and active.held and active.held.id == "cup" then Tools.sipHit(view, origin, dir, active.sipping) else nil
	hit, active.sipping = sip or hit, sip ~= nil
	-- the lap is at the bottom edge. Bare hands look down once they rub there: a tool put down must not drop the view
	if not view or away or active.held or active.grip or surprised or view.shed.lying == 0 or (hit and hit.tag ~= "cloth" and not Input.using) then
		lap = false
	elseif hit and hit.tag == "cloth" and Input.using then
		lap = true
	end
	CameraRig.lookDown(view ~= nil and if active.held then State.SWEEP[active.held.id] ~= nil else lap)
	local atBench = Station.open()
	local atStone = atBench and Counter.aim(origin, dir)
	local entry = if atBench and not atStone then Tools.pick(origin, dir, chair) else nil -- (nothing comes off a bench behind your back)
	local wanted = if away and not entry then Tools.entry(chair, HUD.nextTool() or "") else nil
	Tools.hover(entry or (if wanted and not wanted.heldBy then wanted else nil)) -- the one the order needs next stands out by itself
	if hit and view then
		workHigh = hit.pos.Y > view:headPosition().Y + 0.1
	end

	local using = Input.using
	local pressed = using and not lastUse
	lastUse = using
	local near = view and view:headPosition() - origin -- (a press right beside their head is a miss, not a tap)
	tapDecor(pressed, Input.inPlay() and not (hit or entry or atStone or active.grip)
		and not (near and (near - ray.Direction * near:Dot(ray.Direction)).Magnitude < 1.6), ray, camera.ViewportSize.Y)
	if pressed and atStone and Input.inPlay() then
		lastPressAt = -10 -- holding the press as the book opens cannot pick up a tool
		Input.consumeUse()
		HUD.showStone()
	elseif pressed then
		lastPressAt = os.clock()
	end
	holdSpot = if view and not active.held and Grip.canHold(hit) then hit else nil
	-- an empty hand on a nose strip has hold of that, not of the face behind it
	local free = if using and not away and not active.held and not active.grip then ray else nil
	local tug = Tools.tugStrip(view, chair, free, pressed, dt) or Tools.tugMask(view, chair, if surprised then nil else free, dt) -- (a pull across the mask does not peel it)
	surprised = false
	if not tug then
		tug = Surprises.hand(chair, free, pressed, dt, active)
		surprised = tug ~= nil
	end
	Input.pulling = tug ~= nil
	local fresh = os.clock() - lastAimAt > 0.3 -- first frame at the chair: the cursor did not travel here, it was somewhere else
	lastAimAt = os.clock()
	local jumped = Input.jumped or fresh
	if jumped then
		Hands.calm(active, if fresh then 1.2 else nil) -- touch-down far from the hand: glide there, never slap on the way
	end

	local strike
	hit, using, pressed, strike = HandInput.step(active, otherHand(), view, ray, hit, pressed,
		away or tug ~= nil or CameraRig.turning(), jumped, dt, holdHead)
	if Surprises.smack(chair, strike, active, away or tug ~= nil or jumped or CameraRig.turning(), dt) then
		strike = nil
	end
	if tug then
		hit, entry, using, pressed = nil, nil, false, false
	end
	-- A bench press owns the whole stroke, even as the view comes back to the customer.
	if entry and Input.using and not entry.heldBy and (pressed or (not active.held and os.clock() - lastPressAt < 0.4)) then
		pickUp(entry)
		lastPressAt = -10
		Input.consumeUse()
		using, pressed = false, false
	end

	local moved = (Input.aim - lastAim) / camera.ViewportSize.Y
	local flick = moved.Magnitude / math.max(dt, 1e-3)
	lastAim = Input.aim
	mouseSpeed = math.max(if jumped then 0 else flick, mouseSpeed * math.exp(-dt * 4))
	local swinging = os.clock() < (active.swingUntil or 0)
	active.keep = if using or swinging or active.grip or tug then 0 else 1.35 -- a hand that does nothing is not pressed into the face

	local def = if tug and active.lent then Tools.def(active.lent) else active.held and Tools.def(active.held.id) -- (lent: a surprise put its bottle in the glove)
	local point, normal
	local skinPoint, hairGap, rise = nil, 0, 0
	if tug then
		point, normal = tug, -camera.CFrame.LookVector
	elseif hit then
		local gap = if swinging then -0.25 elseif using then (if def then def.gap else 0.02) elseif hit.tag == "cloth" then 0.1
			else 0.5 + 0.6 * math.clamp((mouseSpeed - 0.2) / 1.2, 0, 1) -- the faster the mouse, the farther off
		local out = hit.normal
		if view and (hit.tag == "scalp" or hit.tag == "hair") then -- strands and partings face this way and that: go by the round of the head
			out = (out * 0.3 + (hit.pos - view:headPosition()).Unit).Unit
		end
		skinPoint = hit.pos + out * gap
		hairGap = if hit.tag == "scalp" then view:hairDepth(hit.vertex) else 0 -- ride on top of the hair, not inside it
		rise = math.max(hairGap, if using and def and def.lift then def.lift() else 0)
		point, normal = skinPoint + out * rise, out
	elseif entry then
		point, normal = entry.restCF.Position + Vector3.new(0, 0.35, 0), Vector3.yAxis
	else
		local behind = CameraRig.back() -- everything the hands may reach starts that much farther away
		local depth = if view then (view:headPosition() - origin):Dot(camera.CFrame.LookVector) else 3.5 + behind
		depth = math.clamp(depth, 2.6 + behind, 8 + behind) -- turned to a bench the head is beside us: 1.5 put a screen-filling glove at our nose
		local t = depth / math.max(ray.Direction:Dot(camera.CFrame.LookVector), 0.2)
		point, normal = origin + ray.Direction * t, Vector3.yAxis
	end
	local leaf = view and not active.held and not tug and view:foodPosition() -- (spinach in their teeth, for a bare hand in front of them)
	leaf = if leaf and (origin - leaf):Dot(view:_world(view.iHead).LookVector) > 0 then leaf else nil
	if leaf or view and def and active.held and active.held.id == "toothbrush" then
		-- a big nose or lip hides the teeth from the stylist's eye: a ray passing the mouth reaches in (playtest r1)
		local m = leaf or view:mouthPosition()
		local foot = origin + ray.Direction * (m - origin):Dot(ray.Direction)
		if (foot - m).Magnitude < 0.4 then
			point, skinPoint = foot, foot
		end
	end
	-- A resting cursor gets a resting hand. The spot under it slides about on a lolling head (and jumps from nose to cheek),
	-- so the hand chased it and pushed the head on: once the cursor is still, the hand eases after the spot instead.
	aimRest = if flick < 0.02 and not CameraRig.turning() and not CameraRig.moving() and not jumped and active == restHand then aimRest + dt else 0
	restHand = active
	local ease = math.clamp((aimRest - 0.1) / 0.3, 0, 1)
	if ease > 0 and restPoint and (restPoint - point).Magnitude < 2 then -- (further off: another chair)
		local a = 1 - math.exp(-dt * (60 + ((if using then 8 else 1.5) - 60) * ease))
		point, normal = restPoint:Lerp(point, a), restNormal:Lerp(normal, if using then a else a * 0.15) -- (nose to cheek flips it right round)
		normal = if normal.Magnitude > 0.05 then normal.Unit else Vector3.yAxis
	end
	restPoint, restNormal = point, normal
	-- hand frame: fingers along the reach, back of the hand along the surface normal (palm on the skin)
	local shoulder = Hands.shoulderFor(CameraRig.eyeCFrame(), active.left)
	-- a head rub reaches in from above: from below, the sleeve lay across the customer's face
	-- (goes by where the hand is, not by the hit: the head lolls out from under the cursor mid-rub)
	local fromHead = if view then point - view:headPosition() else Vector3.zero
	local rubbing = using and not active.held and not swinging and fromHead.Y > 0.2 and fromHead.Magnitude < 2.5
	active.overhead = (active.overhead or 0) + ((if rubbing then 1 else 0) - (active.overhead or 0)) * (1 - math.exp(-dt * 6))
	if view and active.overhead > 0.01 then
		shoulder = shoulder:Lerp(Hands.overhead(CameraRig.eyeCFrame(), active.left, view:headPosition()), active.overhead)
	end
	local reach = point - shoulder
	local n = if normal.Y < -0.4 then (normal + Vector3.yAxis).Unit else normal
	local fwd = reach - n * reach:Dot(n)
	-- where the skin faces the arm that flat part is next to nothing and points left or right by a hair: lean it upward
	local up = camera.CFrame.UpVector
	fwd += (up - n * up:Dot(n)) * reach.Magnitude * 0.5
	if fwd.Magnitude < 1e-3 then
		fwd = camera.CFrame.LookVector
	end
	-- (along the skin, the handle of what is held like a pistol would be in the customer)
	local rot = if def and def.points then Hands.level(reach, if def.bottle and hit then normal else nil) else CFrame.lookAlong(Vector3.zero, fwd.Unit, n)
	if def and def.dip then
		rot = Hands.along(active, fwd, n, def.dip)
	elseif view and def and def.aside then
		rot = Hands.pointing(active, def.tip, def.aside(camera.CFrame, active.left, fromHead, if hit then normal else -camera.CFrame.LookVector), camera.CFrame.UpVector)
	end
	-- and turns into place instead of flicking there (cutting down the middle swung it from side to side)
	rot = if active.rot and not jumped then active.rot:Lerp(rot, 1 - math.exp(-dt * 8)) else rot
	active.rot = rot

	-- aim the working point (tool tip or fingertip), not the wrist
	-- (from the goal pose, so the floppy wrist never feeds back into its own target)
	local work = if def
		then Hands.workOffset(active, nil, def.tip)
		else Hands.workOffset(active, if active.pose == "massage_knead" or active.pose == "massage_flat" then "PalmContact" else "IndexTip")
	-- the floppy wrist and a tilting tool leave the tip beside the cursor: while working, lean the hand until the tip
	-- sits on the spot (the glove still flops around it)
	local lastTip = if def then (Hands.toolCFrame(active) * CFrame.new(def.tip)).Position else nil
	local lean = active.lean or Vector3.zero
	if lastTip and using and hit and (lastTip - point).Magnitude < 1 then
		lean += (point - lastTip) * math.min(1, dt * 7)
		active.lean = if lean.Magnitude > 0.6 then lean.Unit * 0.6 else lean
	else
		active.lean = lean * math.exp(-dt * 6)
	end
	local wristTarget = point - rot:VectorToWorldSpace(work) + active.lean
	-- keep the reach believable from the shoulder
	local toWrist = wristTarget - shoulder
	local longest = 7 + CameraRig.back() -- from farther back the corners of the screen are farther apart; the arms are rubber
	if toWrist.Magnitude > longest then
		wristTarget = shoulder + toWrist.Unit * longest
	end
	if not active.grip then -- (Grip.frame places a holding hand)
		Hands.setTarget(active, CFrame.new(wristTarget) * rot, shoulder)
	end

	local tip = if def then (Hands.toolCFrame(active) * CFrame.new(def.tip)).Position else Hands.attachment(active, "IndexTip")

	-- close-up: rest the aim on face detail (or hold RMB); CameraRig debounces and frames the whole face
	-- only for the fine tools: zooming under a broad stroke (foam, towel, scissors) moved the face under the cursor,
	-- and an empty hand opened every customer on a screen-filling eyeball. RMB still zooms anything.
	local fine = active.held and FINE_TOOLS[active.held.id]
	local detail = hit and fine and hit.tag ~= "scalp" and hit.tag ~= "neck" and hit.tag ~= "torso"
	local signing = otherHand().sign ~= nil -- the other hand holds one up: that needs room
	local face, near = view and view:headPosition(), if signing then 0 elseif detail then 0.45 else 0
	local field, nearer = nil, 0
	if not view or (pinned and pinnedOn ~= view) then
		pinned = nil
		Input.unzoom()
	end
	if Input.zooming and face and not away then -- the spot picked stays picked (under the chin, an ear) until the button says otherwise
		pinned, pinnedOn = pinned or (if hit then hit.pos - face else Vector3.zero), view
	else
		pinned = nil
	end
	if detail and not pinned and not signing and (active.held.id == "suction" or active.held.id == "extractor") and view.pores then -- the skin tools' own close-up: framed on the pore field, not chasing the cursor
		field, nearer = view.pores:closeUp(hit.pos)
	end
	if not pinned and view and view.strip and view.pores and not active.held and (hit or tug or view.strip.offAt) and CameraRig.view() == "front" then -- the same for a nose strip, off the skin as well
		field, nearer = view.pores:closeUp(view:headPosition())
	end
	if pinned then
		CameraRig.setZoom(face + pinned, if signing then 0 else 0.85, face, true)
	elseif field then
		CameraRig.setZoom(field, nearer, nil)
	else
		CameraRig.setZoom(if hit then hit.pos else point, near, face)
	end
	-- a tool on the face: the glove and sleeve fade out of the way, the tool itself stays solid
	local working = using and hit ~= nil and active.held ~= nil and (tip - point).Magnitude < 0.7
	if working then
		workingUntil = os.clock() + 0.6
	end
	local close = CameraRig.closeUp() -- there glove and sleeve would fill the picture, and with the zoom held so would the tool (the pore tools have their own close-up)
	-- Follow actual pressure, including when the cursor wanders, without fading a wash over the same spot.
	local spotting = view and view.poppingUntil and view.t < view.poppingUntil
	local ready = Tools.ready(active, view, hit)
	if ready then
		view:holdStill()
	end
	-- a bare hand that presses or hovers over a spot is in the way of it just as a fine tool is
	local glove = if tug then 0.6 elseif not working then (if hit and (if active.held then FINE_TOOLS[active.held.id] else using or ready) then 0.5 else 0) elseif hit.tag == "scalp" or hit.tag == "hair" then 0.5 else 0.85
	local across = view ~= nil and overFace(active, view:headPosition())
	Hands.fadeGhost(active, math.max(glove, 0.85 * close, if across then 0.6 else 0), dt, spotting)
	Hands.fadeTool(active, if spotting then 0.25 elseif pinned then close * (if working then 0.35 else 0.7) else 0, dt)
	-- what the cursor points at is what gets worked: the wobble only scatters a stroke by a few hundredths of a stud
	local workTip = tip
	if working then
		local off, slop = tip - point, if HUD.settings.steady then 0.03 else 0.06
		workTip = (skinPoint or point) + (if off.Magnitude > slop then off.Unit * slop else off)
	end
	Reticle.update(hit and hit.pos + hit.normal * hairGap, hit and hit.normal, tip, using and hit ~= nil and (tip - hit.pos).Magnitude < 0.25 + rise, ready)
	Antics.step({
		active = active,
		parked = if active == hands.right then hands.left else hands.right,
		view = view,
		chair = chair,
		hit = hit,
		using = using,
		pressed = pressed,
	})

	if view and view.lookAt and (tip - view:headPosition()).Magnitude < 3 then
		view:lookAt(tip)
	end

	Tools.use({
		hand = active,
		view = view,
		chair = chair,
		order = infos[chair] and infos[chair].order,
		hit = hit,
		tip = workTip,
		rawTip = tip,
		using = using,
		pressed = pressed,
		tugging = tug ~= nil,
		sipping = active.sipping and hit ~= nil,
		resting = mouseSpeed < 0.05,
		guard = guard,
		color = colorIndex,
		dt = dt,
	})
	return view, chair, strike, if hit then hit.pos elseif entry or away or tug then point else face
end

-- Parked hand: holds the head, or waits at the stylist's side, clear of the customer and of the hand that works. True if it holds.
local function parkedFrame(view, parked, dt): boolean
	-- a holding hand turns see-through while the other works right beside it
	local beside = parked.grip and (os.clock() < workingUntil or (view ~= nil and view:isStill())) and (Hands.palmPosition(active) - Hands.palmPosition(parked)).Magnitude < 1.6
	local across = view ~= nil and not parked.grip and overFace(parked, view:headPosition())
	Hands.fadeGhost(parked, math.max(if beside then 0.55 else 0, 0.85 * CameraRig.closeUp(), if across then 0.6 else 0), dt,
		view and view.poppingUntil and view.t < view.poppingUntil)
	parked.keep = if parked.grip or parked.sign then 0 else 1.6
	if parked.grip then
		return true
	elseif parked.sign then
		return false -- (Gesture.frame places it)
	end
	local eye = CameraRig.eyeCFrame()
	local wide = 1 + CameraRig.distance() * Orbit.FAR * 0.33 -- the camera farther back: farther out too, or it lies across the customer
	Hands.setTarget(parked, CFrame.new((eye * CFrame.new((if parked.left then -1.1 else 1.1) * wide, -1.2 * wide, -2)).Position) * eye.Rotation, Hands.shoulderFor(eye, parked.left))
	parked.jitter, parked.squeeze, parked.using = 0, 0, false
	parked.pose = if parked.held then Tools.def(parked.held.id).pose else "rest_open"
	return false
end

----------------------------------------------------------------------------------------------------
-- Frame loop

-- Chair seats turn with the customer (World's Swivel model; renovation rebuilds it, so look it up by name).
-- [chair] = {sw, base = pivot at spin 0, angle}. Not a weak table keyed by the Swivel: Roblox empties those while the instance
-- lives, and a base read again from a turned chair left every chair back to front.
local swivels = {}
local function spinSwivels()
	local salon = workspace:FindFirstChild("Salon")
	for i, seat in Config.CHAIRS do
		local chair = salon and salon:FindFirstChild("Chair" .. i)
		local sw = chair and chair:FindFirstChild("Swivel")
		if sw and sw:IsA("Model") then
			local s = swivels[i]
			if not s or s.sw ~= sw then
				s = { sw = sw, base = seat:ToObjectSpace(sw:GetPivot()), angle = 0 }
				swivels[i] = s
			end
			-- an empty chair waits with its back to the stylist: people come round behind it (shared/Motion)
			local left = leavers[i]
			local sitter = if left and left.motion and not left.motion.root then left else views[i]
			local angle = if sitter then sitter.spin or 0 else math.pi
			if math.abs(angle - s.angle) > 1e-3 then
				s.angle = angle
				sw:PivotTo(seat * CFrame.Angles(0, angle, 0) * s.base)
			end
		end
	end
end

-- Co-op jelly: partners' fingertips dent the face and their pinch stretches it, driven by the 20 Hz hands
-- stream (already rate-limited and size-checked by the server; only hands near that chair's head count).
local remotePinch = {} -- [remote hand] = SoftBody it holds
local function remoteSoft()
	local seen = {}
	for _, h in Hands.remoteList() do
		local v = h.chair and seatedView(h.chair)
		local soft = v and v.soft
		if soft then
			seen[h] = true
			local tip = Hands.attachment(h, "IndexTip")
			local near = (tip - v:headPosition()).Magnitude < 1.05
			local held = remotePinch[h]
			if held and (not h.pinch or held ~= soft or Tools.pinching() == soft) then
				if Tools.pinching() ~= held then -- our own pinch took over: not ours to release
					held:release()
				end
				remotePinch[h], held = nil, nil
			end
			if not held and h.pinch and near and not soft:isGrabbing() and soft:grab(tip, 0.3) then
				remotePinch[h], held = soft, soft
			end
			if held then
				if held:drag(tip) > 1.4 then
					held:release()
					remotePinch[h] = nil
				end
			elseif near and Tools.pinching() ~= soft then
				soft:touch(tip, 0.1, h.vel, 0.2)
			end
		end
	end
	for h, soft in remotePinch do
		if not seen[h] then -- partner left or switched chairs mid-pinch
			if Tools.pinching() ~= soft then
				soft:release()
			end
			remotePinch[h] = nil
		end
	end
end

local sendAcc = 0
local lastSent, lastSentAt = nil, 0
local lookAcc, lookSent, lookSentAt = 0, nil, 0

local function encodeHands(chair)
	local list = {}
	for _, h in { hands.right, hands.left } do
		table.insert(list, {
			cf = h.target,
			pose = h.pose,
			tool = if h.held and not h.sign then Tools.indexOf(h.held.id) else 0,
			left = h.left,
			using = h == active and Input.using and not h.sign,
			active = h == active,
			pinch = h == active and Tools.pinching(),
			hold = h.grip,
		})
	end
	return Hands.encode(chair, CameraRig.viewIndex(), CameraRig.orbit(), list)
end

CameraRig.init()
PadFocus.init(HUD.gui())
HUD.init()
HUD.bindChairs(infos, moods) -- ticket rail reads every chair
Input.bindButtons(HUD.touchButtons())
Tools.buildStations()
Tools.setUnlocked(profile.unlocked, profile)
metaUI = require(script:WaitForChild("MetaUI"))
metaUI.init({ hands = hands, customers = infos }) -- Salon Life book, visit notes, cosmetics
metaUI.setHidden(true) -- the title is up
StylistCard.init()
metaUI.cardNote = StylistCard.note
StylistCard.place("title")

Upgrade.init({
	chair = currentChair,
	free = function()
		return next(infos) == nil and not Intro.active() and not AfterHours.isOpen()
	end,
	apply = function(l, instant)
		look(l, instant)
		applyUnlocks() -- now, not when the attribute's signal comes
		spinSwivels() -- (a new chair is turned before anybody measures it)
	end,
	stage = function(on)
		if on then
			emptyHands()
		end
		for _, h in hands do
			Hands.show(h, not on and not modalUp)
		end
	end,
})
local function raiseTitle()
	Intro.start(function()
		if not synced or next(infos) == nil or next(building) ~= nil then
			return nil
		end
		local n = 0
		for _ in views do
			n += 1
		end
		return n
	end, function()
		return (profile.served or 0) == 0
	end)
end
raiseTitle()
require(script:WaitForChild("Boot")).run(player, { -- (the loading screen goes once all of this is true)
	synced = function()
		return synced
	end,
	line = function()
		return next(infos) ~= nil and next(building) == nil
	end,
})
HUD.on("title", function(fresh) -- gone back to from House Rules or the closing card
	StylistCard.place("title")
	if fresh then
		raiseTitle() -- the whole opening again (a reset test slot)
	else
		Intro.visit(true)
	end
end)
HUD.on("back", function() -- and left again
	StylistCard.place(nil)
	Intro.visit(false)
end)
HUD.on("ask", function() -- the title's card key would stand over the first-visit question
	StylistCard.place(nil)
end)
HUD.on("play", function(go, held) -- held: lets a held clock run (a reset test slot)
	StylistCard.place(nil)
	local called = false
	local function begin() -- the first in line gets up
		if called then
			return
		end
		called = true
		if held then
			held()
		end
		task.spawn(function()
			while true do -- refused while the server still loads us; until it gets through, everybody stays in line
				local ok, on = pcall(net.Request.InvokeServer, net.Request, "play")
				if ok and on then
					break
				end
				task.wait(1)
			end
		end)
	end
	local function open(skipped: boolean?, flown: number?)
		begin()
		Intro.play(go, skipped, flown)
	end
	if (profile.served or 0) > 0 then
		open()
		return
	end
	for _, h in hands do -- a new salon: first a look at what is falling apart
		Hands.show(h, false)
	end
	local began, over = false, false -- (there may be nothing to show)
	Intro.montage(function(skipped, flown)
		over = true
		if began then
			marker("reel", if skipped then "skipped" else nil)
		end
		for _, h in hands do
			Hands.show(h, not modalUp)
		end
		open(skipped, flown)
	end, begin)
	if not over then
		began = true
		marker("montage")
	end
end)

-- for client/VipEntrance
local function screenFree(): boolean
	return not (modalUp or Lobby.shared.paused or Intro.active() or Upgrade.showing() or HudBuild.isOpen() or AfterHours.isOpen() or Callers.isOpen())
end
require(script:WaitForChild("Idle")).start({
	busy = function()
		return CameraRig.revealing() or Upgrade.showing() or (Intro.active() and not HUD.titled())
	end,
	free = function()
		return not (modalUp or Intro.active() or Upgrade.showing() or HudBuild.isOpen() or AfterHours.isOpen())
	end,
	open = HUD.pause,
	inShop = HUD.inShop,
})
local function showHands(on: boolean)
	for _, h in hands do
		Hands.show(h, on and not modalUp)
	end
end

RunService:BindToRenderStep("SalonClient", Enum.RenderPriority.Camera.Value + 1, function(dt)
	dt = math.min(dt, 0.1)
	HUD.setDecorating(HudBuild.isOpen() or AfterHours.isOpen() or Callers.isOpen())
	local toPop = if active.held or active.grip or CameraRig.view() ~= "front" then nil else seatedView(currentChair())
	Input.popping = toPop ~= nil and toPop:hasPimple()
	Input.direct = active.held ~= nil and active.held.id == "blush"
	Input.update(dt, not (active.held or active.grip or active.sign or Station.away()))
	if not CameraRig.revealing() and not Intro.active() then
		if Station.away() then -- the same keys go along the benches there
			CameraRig.move(0, Input.away, 0)
			Station.step(Input.step)
		else
			CameraRig.move(Input.left, Input.away, Input.up)
			if math.abs(CameraRig.orbit()) > 0.5 then -- a deliberate turn; a whole radian lost people
				HUD.event("walk")
			end
		end
		CameraRig.edge(if modalUp then 0 else Input.edge)
	else
		CameraRig.edge(0)
	end
	local here = currentChair()
	Counter.show(here, if Lobby.watch or modalUp then "front" else CameraRig.view(), kit, profile, HUD.settled())
	CameraRig.setCrowded(leavers[here] ~= nil or (infos[here] ~= nil and not seated(here)))
	CameraRig.update(dt, Surprises.inHair(here))
	keepDistance()
	if Intro.active() then
		Intro.update(dt)
	end
	Upgrade.update()
	if not (HudBuild.isOpen() or AfterHours.isOpen()) then -- (from the closing card, with the truck still outside)
		Truck.update(dt) -- after Upgrade: no frame of the salon between its show and the counter
		if not (Upgrade.showing() or Intro.active()) then -- what is bought hops off once they are back to see it
			TruckShop.update(dt)
		end
	end

	local parked, view, chair, strike, workPoint
	if Intro.active() or Upgrade.showing() or AfterHours.isOpen() or Callers.isOpen() or CameraRig.following() or workspace:FindFirstChild("SupplyTruck") or (modalUp and infos[here] and infos[here].waiting == "cover") then
		chair = currentChair()
		Reticle.update(nil)
	elseif CameraRig.revealing() then
		view, chair = views[currentChair()], currentChair()
		Reticle.update(nil)
	elseif Lobby.watch then -- hands off: those are not our customers
		chair = currentChair()
		Reticle.update(nil)
	elseif standsStill(currentChair()) then -- the hands stop where they are, and the tools forget what they had done here
		chair = currentChair()
		Reticle.update(nil)
		local eye = CameraRig.eyeCFrame().Position
		Tools.use({ hand = active, chair = chair, tip = eye, rawTip = eye, using = false, pressed = false, guard = guard, color = colorIndex, dt = dt })
	else
		view, chair, strike, workPoint = aimFrame(dt)
	end
	parked = otherHand()
	local steadied = parkedFrame(view, parked, dt) or active.grip ~= nil
	Grip.frame(dt, hands, views, seatedView)
	Gesture.frame(dt)
	local hair = parked.grip ~= nil and parked.grip.fringe == true
	local brows = not active.held or active.held.id == "trimmer" or active.held.id == "browpencil" -- (with scissors or make-up the cards stand where that key is)
	TouchKeys.set(active.grip ~= nil or (parked.grip ~= nil and not hair), hair, brows and kit.brows == true and view ~= nil and view.hair ~= nil and view.hair:fringe() ~= nil, Station.away(), stone())
	if view and CameraRig.view() == "front" and not modalUp and not CameraRig.revealing() and not Intro.active() and (profile.served or 0) < 6
		and not (infos[chair] and infos[chair].order.tutorial) then -- (Tilly's lesson has enough to say)
		local pref = Input.preferred()
		hintOnce("zoom", if pref == Enum.PreferredInput.Touch then "ZOOM goes in on the spot you touched and stays there (try under the chin). Tap it again to step back."
			else (if pref == Enum.PreferredInput.Gamepad then Input.label(Enum.KeyCode.ButtonL2) else "Right click") .. " zooms in on a spot and stays there (try under the chin). Press again to step back.")
	end
	if view and view.brows.slits and view.hair and view.hair:fringe() and not hinted.fringe and not hair and not CameraRig.revealing() then
		hintOnce("fringe", "Fringe in the way? " .. Input.names().fringe .. ": your other hand holds it back.")
	end
	if view then
		view:setSteadied(steadied)
		view:setWorking(os.clock() < workingUntil)
	end
	-- customers fight back (squirm, sneeze, chomp, swat...); may pull the active hand's target, so before Hands.step
	Reactions.frame(dt, { chair = chair, active = if CameraRig.revealing() or not view or Surprises.holding(chair) then nil else active, parked = parked, steadied = steadied })

	local steady = HUD.settings.steady
	Hands.setObstacle(view and view:headPosition(), 0.72, seatedView)
	strike = AfterHours.frame(dt, active, parked) or strike
	Callers.frame(dt)
	Sandwich.frame(dt, parked, screenFree() and CameraRig.view() == "front" and not CameraRig.revealing())
	-- a slow mouse (popping, fine work) gets a hand that does not flop; a slapped one still goes limp
	Hands.step(active, dt, steady or (view ~= nil and mouseSpeed < 0.4 and active.t >= active.flopUntil), strike)
	Hands.step(parked, dt, steady)
	Callers.draw()
	Sandwich.draw()
	Hands.updateRemotes(dt, workPoint)
	Scenery.step(dt)
	remoteSoft()
	Grip.squish(hands)
	spinSwivels()

	-- contact: active hand's working points (tool tip or fingers + palm), parked hand only steadies
	if view and not active.grip and not active.sign then
		local def = active.held and Tools.def(active.held.id)
		local points = if def
			then { (Hands.toolCFrame(active) * CFrame.new(def.tip)).Position }
			else { Hands.attachment(active, "IndexTip"), Hands.attachment(active, "MiddleTip"), Hands.palmPosition(active) }
		-- under a resting cursor the hand only follows the face: shoving it back set the two of them shaking
		Tools.contact(active, view, chair, points, steady, true, strike, mouseSpeed < 0.05)
	end
	Tools.step(dt)

	for _, v in views do
		v:update(dt)
	end
	Surprises.frame(dt, here, screenFree() and CameraRig.view() == "front" and not CameraRig.revealing() and not HUD.teaching()
		and (not Input.using or active.held ~= nil and State.CUT[active.held.id] ~= nil))

	for c, info in infos do
		if info.entrance then
			VipEntrance.frame(c, info, views[c], c == here, screenFree, showHands)
		end
		if info.waiting and not modalUp and not Lobby.watch and seatedView(c) then
			local waiting = info.waiting
			info.waiting = nil
			task.spawn(function()
				local ok, ready = pcall(net.Request.InvokeServer, net.Request, "seated", info.visit)
				if not (ok and ready) then
					task.wait(1)
					info.waiting = waiting
				end
			end)
		end
		if info.order.vip and not info.order.disguise and not info.doffed and not modalUp and seatedView(c) then -- (not behind the cover: it is worth seeing)
			info.doffed = true
			if views[c].extras then
				views[c].extras:hat(false)
			end
		end
		if not info.told and seated(c) then -- they sit: now they order
			info.told = true
			marker("seat", c, info.visit)
			local rare = Orders.rare(info.order)
			if rare then
				HUD.toast(Orders.RARE[rare].notice)
			end
			if c == currentChair() then
				refreshTicket()
				makeupDefault()
				guardDefault() -- the scissors may still be in hand from the customer before
			end
		end
	end

	local covered = modalUp or Lobby.watch or Intro.active() or (CameraRig.revealing() and not CameraRig.following()) or HudBuild.isOpen() or AfterHours.isOpen() or Callers.isOpen()
	HudVip.update(dt, if covered then nil else infos)

	DrinkGauge.frame(if covered then nil else seatedView(currentChair()), active.held ~= nil and active.held.id == "cup")

	-- speech bubbles follow heads
	for _, b in bubbles do
		local v = b.view -- (not the chair's: the last word goes out of the door with whoever said it)
		if v and not v.dead and (os.clock() < b.untilT or Voice.speaking(v)) then
			b.att.WorldPosition = v:headPosition()
		else
			b.view = nil
			b.label.Parent.Enabled = false
		end
	end

	local info = seated(currentChair())
	local mood = moods[currentChair()]
	local order = info and info.order
	local waited = if order and mood then Patience.waited(mood.patience or 1, order.patience or 100) else 0
	HUD.update(dt, {
		marker = marker,
		view = seatedView(currentChair()),
		order = order,
		waited = waited,
		patience = mood and mood.patience,
		thirsty = mood and mood.thirsty,
		held = active.held,
		gripping = active.grip ~= nil,
		holding = active.grip ~= nil or parked.grip ~= nil,
		headHeld = (active.grip and not active.grip.fringe or parked.grip and not parked.grip.fringe) == true,
		guard = guard,
		guardHint = Tools.guardHint,
		color = colorIndex,
		chair = currentChair(),
		left = active == hands.left,
		stone = stone(),
	})

	HudBuild.update(dt)
	Pet.update(dt, HudBuild.isOpen() or Intro.active())
	-- 20 Hz hands
	sendAcc += dt
	if sendAcc >= 0.05 and not Lobby.watch and not (AfterHours.isOpen() or Callers.isOpen()) then -- (partners see an empty chair, not somebody slapping it)
		sendAcc = 0
		local buf = encodeHands(currentChair())
		local s = buffer.tostring(buf)
		-- (holding still still has to be repeated: partners let go of a hand they stop hearing from)
		if s ~= lastSent or ((active.grip or parked.grip) and os.clock() - lastSentAt > 0.3)
			or (Lobby.many() and os.clock() - lastSentAt > 2) then -- let new partners see even a motionless stylist
			lastSent, lastSentAt = s, os.clock()
			net.Hands:FireServer(buf, Lobby.stream(player.UserId))
		end
	end
	-- Watching somebody else's salon: our camera, for their heads-up (not when it is our own, peeking)
	lookAcc += dt
	if lookAcc >= 1 / Spectate.RATE and Lobby.watch and not Lobby.member(player.UserId) then
		lookAcc = 0
		local cf = workspace.CurrentCamera.CFrame
		local s = buffer.tostring(Spectate.encode(currentChair(), cf.Position, cf.LookVector))
		if s ~= lookSent or os.clock() - lookSentAt > 1 then -- (repeated now and then for a stylist who just came in)
			lookSent, lookSentAt = s, os.clock()
			net.Look:FireServer(buffer.fromstring(s))
		end
	end
end)

-- Join: we are listening. The salon comes as Shop "enter" (enterSalon), now and whenever we change to another.
task.spawn(function()
	local attempt = 0
	while true do
		local ok, on = pcall(net.Request.InvokeServer, net.Request, "sync") -- (the server itself waits up to 15 s for the save)
		if ok and on then
			return
		end
		attempt += 1
		if attempt > 1 then
			HUD.toast("Still loading your salon...")
		end
		task.wait(math.min(attempt, 5))
	end
end)
