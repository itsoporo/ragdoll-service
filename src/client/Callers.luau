-- Two Phones on this client: the cover of the last customer closes, RING RING, and both gloves come up strangling a flip phone with somebody
-- shouting out of it. Tap one: that glove smacks it to your ear, the other throws its phone over your shoulder, and the chair swings round
-- with whoever you told to come. Rules: Shared.Callers; who moves how: Shared.CallMotion; the words: client/HudCall; server/Callers has the last word.
-- It has the screen to itself meanwhile, like an After Hours game (init.client: isOpen).
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Motion = require(Shared:WaitForChild("CallMotion"))
local Rules = require(Shared:WaitForChild("Callers"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Fx = require(script.Parent:WaitForChild("Fx"))
local Hands = require(script.Parent:WaitForChild("Hands"))
local Hud = require(script.Parent:WaitForChild("HudCall"))
local HudLobby = require(script.Parent:WaitForChild("HudLobby"))
local Input = require(script.Parent:WaitForChild("Input"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Surprises = require(script.Parent:WaitForChild("Surprises"))

local Callers = {}

local K = Enum.KeyCode
local PIECES = { "body", "lid", "light" }
local LIT, DIM = Color3.new(1, 1, 1), Color3.fromRGB(95, 75, 60) -- over the lamp's own yellow
local PATIENCE = 6 -- seconds for the phones to be built; after that nobody rings
-- what the other phone hits back there: {sound, its pitch, the word}; on top of the clatter
local LANDS = { { "phone_clatter", 1.3, "CRASH!" }, { "boing", 0.8, "BOING!" }, { "spill_splash", 1, "SPLASH!" } }

local hooks -- {infos, hands, view(chair), chair() = the one in view, free() = nothing else on the screen, show(on) = the gloves, empty(), send(chair, op, visit), changed(chair)}
local run -- {chair, visit, call, phase, t, i, done, parts, folder, ui, hidden, look}
local hidden = {} -- [chair] = the view we took out of the picture: they are not here yet
local asked = {} -- [info] = when it came, while the phones are built
local landed = 0

local context = Instance.new("InputContext")
context.Name, context.Enabled, context.Priority, context.Sink = "CallContext", false, 2050, true
for i, keys in { { K.One, K.A, K.ButtonL1 }, { K.Two, K.D, K.ButtonR1 } } do
	local a = Instance.new("InputAction")
	a.Name, a.Type = "Phone" .. i, Enum.InputActionType.Bool
	for _, key in keys do
		local b = Instance.new("InputBinding")
		b.KeyCode, b.Parent = key, a
	end
	a.Pressed:Connect(function()
		Callers.answer(i)
	end)
	a.Parent = context
end
context.Parent = ReplicatedStorage:WaitForChild("Inputs")

function Callers.init(h)
	hooks = h
end

function Callers.isOpen(): boolean
	return run ~= nil
end

-- Is the customer of this chair still on their way, as far as the screen goes?
function Callers.hides(chair: number): boolean
	local info = hooks.infos[chair]
	if not info or Lobby.watch then
		return false
	end
	return info.call ~= nil and info.waiting == "cover" or run ~= nil and run.chair == chair and run.visit == info.visit and run.hidden == true
end

local function calm(): boolean
	return GuiService.ReducedMotionEnabled
end

-- Out of the picture, the chair with its back to you; and round it comes again.
local function curtain()
	for chair, view in hidden do
		if hooks.view(chair) ~= view or not Callers.hides(chair) then
			hidden[chair] = nil
			if not view.dead then
				view.resting, view.model.Parent = nil, workspace
				if calm() then
					view.spin, view.spinV = view.state.spin or 0, 0
				end
			end
		end
	end
	for chair in hooks.infos do
		local view = hooks.view(chair)
		if view and not hidden[chair] and Callers.hides(chair) then
			hidden[chair] = view
			view.resting, view.model.Parent = true, nil
			view.spin, view.spinV = math.pi, 0
		end
	end
end

local function phone(folder: Instance)
	local parts = {}
	for _, name in PIECES do
		local part = Surprises.prop("PhoneCall:" .. name):Clone()
		part.Parent = folder
		parts[name] = part
	end
	parts.light.Material = Enum.Material.Neon
	return parts
end

local function phase(r, name: string)
	r.phase, r.t, r.done = name, 0, {}
end

-- Everything of it goes, at once.
function Callers.stop()
	local r = run
	if not r then
		return
	end
	run, context.Enabled = nil, false
	r.ui.close()
	r.folder:Destroy()
	for _, h in hooks.hands do
		h.pose = "rest_open"
	end
	hooks.show(false)
end

local function begin(chair: number, info)
	local folder = Instance.new("Folder")
	folder.Name = "Call"
	local parts = { phone(folder), phone(folder) }
	hooks.empty()
	CameraRig.faceView("front")
	local call = info.call
	local r = { chair = chair, visit = info.visit, call = call, parts = parts, folder = folder, hidden = info.waiting == "cover" }
	r.ui = Hud.open({
		lines = { Rules.BY_ID[call[1]].line, Rules.BY_ID[call[2]].line }, snub = call.snub, secs = Rules.SECS, pick = Callers.answer,
		look = function(i)
			r.look = i
		end,
	})
	phase(r, "ring")
	run = r
	folder.Parent = workspace
	for _, h in hooks.hands do
		h.initialized = false -- (they come up from under the picture, wherever they were)
	end
	hooks.show(true)
	hooks.send(chair, { t = "call", k = "ring" }, info.visit)
end

-- It is over: i = who was told to come, nil = nobody. Yours at once; a partner's, or the server's word, when it comes.
local function settle(i: number?)
	local r = run
	phase(r, if i then "pick" else "off")
	r.i, context.Enabled = i, false
	hooks.infos[r.chair].call = nil -- (the server's word may come later than the last of this: it does not ring twice)
	r.ui.closed()
end

function Callers.answer(i: number)
	local r = run
	if r and r.phase == "ring" and r.t >= Motion.TAP and not (Lobby.shared.paused or HudLobby.up()) then
		settle(i)
		hooks.send(r.chair, { t = "call", k = "pick", i = i }, r.visit)
	end
end

function Callers.onServer(chair: number, m)
	local info = hooks.infos[chair]
	if not info or info.visit ~= m.visit then
		return
	end
	info.call, info.order.call = nil, m.id
	hooks.changed(chair)
	local r = run
	if r and r.visit == m.visit and (r.phase == "ring" or m.i and m.i ~= r.i) then
		settle(m.i) -- (a partner was quicker, or time was up there first)
	end
end

-- Once in this phase, as soon as it is that late.
local function at(r, when: number, name: string): boolean
	if r.t < when or r.done[name] then
		return false
	end
	r.done[name] = true
	return true
end

local function voice(r, i: number): number -- each of them has their own
	return 0.8 + 0.07 * (Rules.BY_ID[r.call[i]].index % 6)
end

local function noises(r)
	local ui, t = r.ui, r.t
	if r.phase == "ring" then
		if at(r, 0, "up") then
			Sfx.play("whoosh", nil, 0.5, 0.9)
			Input.haptic("thud")
		end
		if at(r, 0.05, "ring1") or at(r, 0.85, "ring2") then
			Sfx.play("phone_ring", nil, 0.7, if t < 0.5 then 1 else 1.12)
		end
		for i, open in Motion.OPEN do
			if at(r, open, "open" .. i) then
				Sfx.play("phone_open", nil, 1.1, 0.95 + 0.1 * i)
				Sfx.play("phone_talk", nil, 0.9, voice(r, i))
				Input.haptic("tick")
				ui.says(i)
			end
			for n = 1, 2 do -- a word more, by turns, while you think
				if at(r, open + n * Motion.AGAIN, "more" .. i .. n) then
					Sfx.play("phone_talk", nil, 0.3, voice(r, i) * 1.1)
				end
			end
		end
	elseif r.phase == "off" then
		for i = 1, 2 do
			if at(r, 0.16 * (i - 1) + 0.05, "shut" .. i) then
				Sfx.play("phone_shut", nil, 1, 0.9 + 0.15 * i)
				ui.word(i, "Rude.")
			end
			if at(r, 0.85, "gone" .. i) then
				ui.word(i, nil)
			end
		end
	else
		local other = 3 - r.i
		if at(r, 0, "picked") then
			ui.word(r.i, nil)
		end
		if at(r, Motion.SMACK, "smack") then
			Sfx.play("phone_smack", nil, 0.9)
			Input.haptic("slap")
			CameraRig.shake(0.3)
		end
		if at(r, Motion.COMING, "coming") then
			ui.word(r.i, "Coming NOW.")
			Sfx.play("phone_talk", nil, 0.9, voice(r, r.i) * 1.15)
		end
		if at(r, Motion.WIND - 0.12, "hello") then
			ui.word(other, "Hello? HELLO?!")
			Sfx.play("phone_talk", nil, 0.6, voice(r, other) * 1.3)
		end
		if at(r, Motion.FREE, "free") then
			ui.word(other, nil)
			Sfx.play("whoosh", nil, 1, 1.15)
		end
		if at(r, Motion.CRASH, "crash") then
			landed += 1
			local land = LANDS[landed % #LANDS + 1]
			Sfx.play("phone_clatter", nil, 1)
			Sfx.play(land[1], nil, 0.7, land[2])
			ui.crash(other, land[3])
			Input.haptic("thud")
			CameraRig.shake(0.15)
		end
		if at(r, Motion.SHUT, "shut") then
			Sfx.play("phone_shut", nil, 1)
			ui.word(r.i, nil)
		end
	end
	if r.phase ~= "ring" and r.hidden and at(r, Motion.REVEAL[r.phase], "here") then
		r.hidden = false
		if hooks.view(r.chair) then
			Sfx.play("whoosh", nil, 0.6, 0.7)
			Sfx.play("bell", nil, 0.5)
			Fx.burst("steam", hooks.view(r.chair).cf.Position + Vector3.new(0, 1.2, 0))
		end
	end
end

-- Every frame, right before the hands move.
function Callers.frame(dt: number)
	curtain()
	local chair = hooks.chair()
	local info = hooks.infos[chair]
	local mine = if Lobby.watch or not info then nil else info
	Hands.slip(mine and mine.order and Rules.get(mine.order, "floppyBoost"))
	local r = run
	if not r then
		if not (mine and mine.call) then
			table.clear(asked)
			return
		end
		if not asked[mine] then
			asked[mine] = { t = 0 }
			task.spawn(function() -- (yields the first time)
				local built = true
				for _, name in PIECES do
					built = Surprises.prop("PhoneCall:" .. name) ~= nil and built
				end
				if asked[mine] then
					asked[mine].ready = built
				end
			end)
		end
		local a = asked[mine]
		if not hooks.free() or mine.waiting == "cover" and not hooks.view(chair) then
			return
		end
		a.t += dt
		if a.ready then
			begin(chair, mine)
			r = run
		else
			if a.ready == false or a.t > PATIENCE then -- this device has no room for the phones
				mine.call = nil
				hooks.send(chair, { t = "call", k = "over" }, mine.visit)
			end
			return
		end
	elseif not mine or mine.visit ~= r.visit or chair ~= r.chair then
		Callers.stop()
		return
	end

	local waits = Lobby.shared.paused or HudLobby.up() or GuiService.MenuIsOpen
	r.t += if Lobby.shared.paused then 0 else dt -- (the server's clock stands still, too)
	context.Enabled = r.phase == "ring" and not waits
	if r.phase == "ring" and r.t >= Rules.SECS then
		settle(nil)
		hooks.send(chair, { t = "call", k = "over" }, r.visit)
	end
	noises(r)
	if r.phase ~= "ring" and r.t >= Motion.LENGTH[r.phase] then
		Callers.stop()
		return
	elseif r.phase == "ring" then
		r.ui.time(Rules.SECS - r.t, r.look)
	end

	local cam = workspace.CurrentCamera
	local tall = math.tan(math.rad(cam.FieldOfView) / 2) * Motion.DEPTH
	local wide = tall * cam.ViewportSize.X / math.max(cam.ViewportSize.Y, 1)
	CameraRig.setZoom(nil, 0, nil, true)
	for i, h in hooks.hands do
		local role = if r.phase ~= "pick" then nil elseif i == r.i then "ear" else "throw"
		local to, rot, pose = Motion.glove(r.phase, r.t, i, role, tall, wide, calm(), Rules.SECS - r.t)
		if r.phase == "ring" and r.look == i and r.t > Motion.TAP then
			to += Vector3.new(0, 0.1, 0.2) -- the one you point at comes closer
		end
		Hands.fadeGhost(h, 0, dt)
		h.pose, h.keep, h.jitter, h.squeeze, h.using = pose, 0, 0, 0, false
		Hands.setTarget(h, cam.CFrame * CFrame.new(to - rot * Hands.workOffset(h, "Grip")) * rot, Hands.shoulderFor(CameraRig.eyeCFrame(), h.left))
	end
end

-- And right after they moved: the phones are in them.
function Callers.draw()
	local r = run
	if not r then
		return
	end
	local cam = workspace.CurrentCamera.CFrame
	for i, h in hooks.hands do
		local role = if r.phase ~= "pick" then nil elseif i == r.i then "ear" else "throw"
		local cf: CFrame? = Motion.hold(h, Hands)
		if role == "throw" and r.t >= Motion.FREE then
			r.from = r.from or cam:ToObjectSpace(cf :: CFrame)
			local at = Motion.flight(r.t - Motion.FREE, i, r.from, calm())
			cf = at and cam * at
		end
		for name, part in r.parts[i] do
			part.Parent = if cf then r.folder else nil
			if cf then
				part:PivotTo(if name == "body" then cf else cf * CFrame.Angles(math.rad(Motion.lid(r.phase, r.t, i, role)), 0, 0))
			end
		end
		r.parts[i].light.Color = if Motion.lit(r.phase, r.t, i) then LIT else DIM
	end
end

return Callers
