-- Gesture: strikes the hand signs of shared/Gestures. The . key or the thumbs-up button opens the wheel, a number key or a
-- click picks one, the glove holds it up for a moment and goes back to what it did. A tool in that glove is tucked away
-- meanwhile. The pointing finger stays up, follows the cursor and pokes the customer. hand.sign = the sign a glove makes now:
-- init.client keeps such a hand off the customer, Reactions has them answer.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Gestures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Gestures"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Hands = require(script.Parent:WaitForChild("Hands"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local Reactions = require(script.Parent:WaitForChild("Reactions"))
local PassKeys = require(script.Parent:WaitForChild("PassKeys"))
local Phone = require(script.Parent:WaitForChild("Phone"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local Gesture = {}

local C = Ui.C
local hooks -- {hands = {right, left}, active() -> hand, view() -> the seated customer | nil, before(id) -> may this sign be made now, tell(text)}
local sign, t, told = nil, 0, false -- what is up, for how long, and whether the customer has seen it
local poke = nil -- {t, zone, landed}: the jab under way
local POKE = { gap = 0.35, deep = -0.12, give = 0.35, out = 0.1, rest = 0.3 } -- studs off the skin and into it; s to get there, to stay in, from poke to poke

function Gesture.stop()
	sign, poke = nil, nil
	for _, h in hooks.hands do
		if h.sign then
			Hands.fadeTool(h, 0, 1)
			Hands.calm(h, 0.8)
			Hands.setTarget(h, CameraRig.eyeCFrame() * h.before, h.shoulder) -- (a hand that works is aimed anew anyway)
			h.sign, h.before = nil, nil
		end
	end
end

local function locked(g): boolean
	return g.paid == true and not PassKeys.has("handSigns")
end

local function strike(id: string)
	if locked(Gestures.BY_ID[id]) then -- offer the pass; nothing is made
		if PassKeys.price("handSigns", function() end) then
			PassKeys.buy("handSigns")
		else
			hooks.tell("Fancy Hand Signs aren't on sale yet.")
		end
		return
	end
	Gesture.stop()
	if CameraRig.revealing() or not hooks.before(id) then
		return
	end
	local g, hands, active = Gestures.BY_ID[id], hooks.hands, hooks.active()
	local other = if active == hands.right then hands.left else hands.right
	local function free(h)
		return not h.grip and not h.held
	end
	local list = if g.both then { active, other }
		elseif g.aims then { active }
		elseif free(other) then { other }
		elseif free(active) then { active }
		else { if other.grip then active else other }
	sign, t, told = g, 0, false
	for _, h in list do
		h.sign, h.before = g, CameraRig.eyeCFrame():ToObjectSpace(h.target)
		Hands.calm(h, Gestures.UP)
	end
	Ui.sfx("whoosh", 0.25, 1.5)
end

-- Every frame, after the hands were aimed and before Hands.step.
function Gesture.frame(dt: number)
	if not sign then
		return
	end
	t += dt
	local camera = workspace.CurrentCamera
	local vp = camera.ViewportSize
	local view = hooks.view()
	for _, h in hooks.hands do
		if h.sign then
			if view then
				view:lookAt(Hands.palmPosition(h))
			end
			h.pose = "sign_" .. sign.id
			h.using, h.jitter, h.squeeze, h.overhead = false, 0, 0, 0
			Hands.fadeTool(h, 1, dt)
			if not sign.aims then
				Hands.setTarget(h, Gestures.place(sign, h.left, camera.CFrame, math.rad(camera.FieldOfView), vp.X / math.max(vp.Y, 1), CameraRig.back(), t), Hands.shoulderFor(CameraRig.eyeCFrame(), h.left))
			end
		end
	end
	if not told and t >= Gestures.UP then
		told = true
		if CameraRig.view() == "front" and view then
			Reactions.sign(CameraRig.chair(), sign.id)
		end
	end
	if t > (if sign.aims then Gestures.AIM_HOLD else Gestures.HOLD) then
		Gesture.stop()
	end
end

-- The pointing finger: hovers over what the cursor is on (hit = view:raycast), and a press jabs it in.
function Gesture.aim(h, view, hit, origin: Vector3, dir: Vector3, pressed: boolean, dt: number)
	local camera = workspace.CurrentCamera
	local shoulder = Hands.shoulderFor(CameraRig.eyeCFrame(), h.left)
	local zone = nil
	if view then
		hit = hit or Gestures.belly(view.cf, origin, dir)
		zone = hit and Gestures.zone(hit.tag, view:_invOf(view.iHead) * hit.pos)
	end
	if pressed then
		t = 0 -- it stays up while there is something to poke
		if zone and not poke then
			poke = { t = 0, zone = zone, landed = nil }
		end
	end
	local gap = POKE.gap
	local tip = Hands.attachment(h, "IndexTip")
	if poke then
		poke.t += dt
		if zone and not poke.landed then
			gap = POKE.deep
			if (tip - hit.pos).Magnitude < 0.12 or poke.t > POKE.give then
				poke.landed, poke.zone = poke.t, zone
				Reactions.poke(CameraRig.chair(), zone, tip)
			end
		elseif zone and poke.t < poke.landed + POKE.out then
			gap = POKE.deep
		elseif poke.t > (poke.landed or 0) + POKE.rest then
			poke = nil
		end
	end
	local point
	if hit then
		point = hit.pos + hit.normal * gap
	else
		local back = CameraRig.back()
		local depth = if view then (view:headPosition() - origin):Dot(camera.CFrame.LookVector) else 3.5 + back
		point = origin + dir.Unit * (math.clamp(depth, 2.6 + back, 8 + back) / math.max(dir.Unit:Dot(camera.CFrame.LookVector), 0.2))
	end
	local rot = CFrame.lookAlong(Vector3.zero, (point - shoulder).Unit, Vector3.yAxis)
	Hands.setTarget(h, CFrame.new(point - rot * Hands.workOffset(h, "IndexTip")) * rot, shoulder)
	if view and view.soft and (tip - view:headPosition()).Magnitude < 1.3 then
		view.soft:touch(tip, 0.1, h.vel, 0.2) -- the jelly face gives under it and springs back
	end
end

----------------------------------------------------------------------------------------------------
-- The wheel
local gui = Ui.new("ScreenGui", { Name = "HandSigns", ResetOnSpawn = false, DisplayOrder = 5, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false })
local OPEN = 7 -- seconds the number keys belong to the wheel
local MID = Vector2.new(0.5, 0.5)
local wheel, mount, away, title, hint, current
local buttons, locks = {}, {}

-- Optical centres and vertical field of view for the posed gloves, including the cuff; a 4th number turns it side-on.
local SHOTS = {
	point = { 0, 0.35, 15 }, peace = { -0.05, 0.37, 16 }, fingerheart = { -0.08, 0.2, 14 },
	heart = { 0, 0.17, 17 }, thumbsup = { -0.25, 0.26, 14, 50 }, ok = { -0.14, 0.38, 16 },
	guns = { -0.24, 0.25, 16 }, rock = { 0, 0.34, 15 }, wave = { -0.19, 0.38, 17 },
}

local function preview(button, g)
	local vf = Ui.new("ViewportFrame", {
		Parent = button, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.94, 0.94), BackgroundTransparency = 1, ZIndex = 2,
		Ambient = Color3.fromRGB(164, 158, 185), LightColor = C.wax, LightDirection = Vector3.new(0.4, -0.7, -1),
	})
	local shot = SHOTS[g.id]
	vf.CurrentCamera = Ui.new("Camera", { Parent = vf, FieldOfView = shot[3], CFrame = CFrame.new(shot[1], shot[2], 6) })
	local world = Ui.new("WorldModel", { Parent = vf })
	for _, h in hooks.hands do
		if g.both then
			-- Zero field of view centres the pair while keeping the wrist spacing of the real heart.
			local at = Gestures.place(g, h.left, CFrame.identity, 0, 1, 0, 0)
			Hands.preview(h, g.pose, at - Vector3.new(0, 0, at.Z), world)
		elseif not h.left then
			Hands.preview(h, g.pose, CFrame.Angles(0, math.rad(shot[4] or 0), 0) * CFrame.lookAlong(Vector3.zero, (g.look or Vector3.yAxis).Unit, g.up or Vector3.zAxis), world)
		end
	end
end

local function highlight(i)
	local previous = current
	current = i
	local g = Gestures.LIST[i]
	title.Text = if g then g.name else "Hand signs"
	local input = UserInputService.PreferredInput
	hint.Text = if g and locked(g) then "Fancy sign" elseif input == Enum.PreferredInput.Gamepad then "A Pick   B Back"
		elseif input == Enum.PreferredInput.Touch then "Tap a sign" else "Click or press 1 to 9"
	for index, b in buttons do
		local paid = locks[index] and locks[index].Visible
		b.BackgroundColor3 = if index == i then C.star elseif paid then C.steel else C.glass
		b.ZIndex = if index == i then 5 else 3
		local scale = Ui.scaleOf(b)
		local size = if index == i then 1.12 else 1
		if GuiService.ReducedMotionEnabled then
			scale.Scale = size
		elseif index == previous or index == i or scale.Scale ~= size then
			Ui.tw(scale, 0.16, { Scale = size }, Ui.BACK)
		end
	end
end

local function layout()
	if not mount then
		return
	end
	local vp = gui.AbsoluteSize
	Phone.signs = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local size = if Phone.signs then math.min(vp.Y - 18, vp.X * 0.44, 480) else math.min(vp.Y * 0.42, vp.X * 0.3, 460)
	Ui.scaleOf(mount).Scale = math.max(1, size) / 480
	mount.Position = if Phone.signs then UDim2.new(0, 10 + size / 2, 0.5, 0) else UDim2.fromScale(0.5, 0.5)
	highlight(current)
end

local function close()
	if mount then
		gui.Enabled, Phone.signs = false, false
		wheel.Parent = nil
		mount:Destroy() -- PadFocus forgets this menu; the nine viewports stay together for next time
		away:Destroy()
		mount, away, current = nil, nil, nil
	end
end

local function draw()
	local CENTER = UDim2.fromScale(0.5, 0.5)
	local face
	wheel, face = Ui.card({ Name = "Wheel", AnchorPoint = MID, Position = CENTER, Size = UDim2.fromScale(1, 1), corner = 240, stroke = 5 })
	Ui.circle(face, 246, C.glove, CENTER, 3)
	local hub = Ui.circle(face, 220, C.ink, CENTER, nil, 2)
	title = Ui.text({ Parent = hub, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(194, 46),
		TextColor3 = C.paper, FontFace = Ui.F.key, TextScaled = true, ZIndex = 3 })
	hint = Ui.text({ Parent = hub, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.65), Size = UDim2.fromOffset(158, 30),
		TextColor3 = C.star, FontFace = Ui.F.key, TextScaled = true, ZIndex = 3 })
	for i, g in Gestures.LIST do
		local angle = 2 * math.pi * (i - 1) / #Gestures.LIST
		local b = Ui.new("TextButton", {
			Name = g.id, Parent = face, Text = "", AutoButtonColor = false, AnchorPoint = MID, Size = UDim2.fromOffset(92, 92),
			Position = UDim2.new(0.5, 181 * math.sin(angle), 0.5, -181 * math.cos(angle)),
		}, { Ui.corner(46), Ui.stroke(3) })
		buttons[i] = b
		preview(b, g)
		local number = Ui.circle(b, 30, C.ink, UDim2.fromScale(0.12, 0.12), nil, 3)
		Ui.text({ Parent = number, AnchorPoint = MID, Position = CENTER, Size = UDim2.fromScale(0.9, 0.9), Text = tostring(i),
			FontFace = Ui.F.key, TextColor3 = C.paper, TextScaled = true, ZIndex = 4 })
		if g.paid then
			local lock = Ui.frame({ Name = "Padlock", Parent = b, Position = UDim2.fromScale(0.71, 0.68), Size = UDim2.fromOffset(26, 30), ZIndex = 3 })
			Ui.frame({ Parent = lock, Position = UDim2.fromOffset(6, 2), Size = UDim2.fromOffset(14, 18) }, { Ui.corner(7), Ui.stroke(4) })
			local body = Ui.frame({ Parent = lock, Position = UDim2.fromOffset(0, 12), Size = UDim2.fromOffset(26, 18), BackgroundColor3 = C.star, ZIndex = 2 }, { Ui.corner(4), Ui.stroke(3) })
			Ui.circle(body, 6, C.ink, CENTER, nil, 3)
			locks[i] = lock
		end
		local function enter()
			highlight(i)
		end
		b.SelectionGained:Connect(enter)
		b.MouseEnter:Connect(enter)
		b.MouseLeave:Connect(function()
			if current == i and GuiService.SelectedObject ~= b then
				highlight(nil)
			end
		end)
		b.Activated:Connect(function()
			Gesture.key(i)
		end)
	end
	for i, b in buttons do
		b.NextSelectionLeft = buttons[(i - 2) % #buttons + 1]
		b.NextSelectionRight = buttons[i % #buttons + 1]
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
end

function Gesture.key(i: number?): boolean
	if not gui.Enabled or not i or not Gestures.LIST[i] then
		return false
	end
	close()
	strike(Gestures.LIST[i].id)
	return true
end

function Gesture.toggle()
	if sign then
		Gesture.stop()
	elseif gui.Enabled then
		close()
	elseif not CameraRig.revealing() then
		if not wheel then
			draw()
		end
		for i, lock in locks do
			lock.Visible = locked(Gestures.LIST[i])
		end
		PassKeys.offered("handSigns")
		-- Active even between signs, so Input.overButton parks the hand over the whole wheel.
		mount = Ui.frame({ Name = "Signs", Parent = gui, Active = true, AnchorPoint = MID, Size = UDim2.fromOffset(480, 480) })
		wheel.Parent = mount
		-- a press anywhere else puts the wheel away, and goes no further (no snip by accident)
		away = Ui.new("TextButton", { Name = "Away", Parent = gui, Size = UDim2.new(1, 400, 1, 400), Position = UDim2.fromOffset(-200, -200), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = false, ZIndex = 0 })
		away.Activated:Connect(close)
		layout()
		gui.Enabled = true
		PadFocus.menu(mount, close, buttons[1])
		Ui.pop(wheel)
		local mine = mount
		local function expire()
			if mount == mine then
				if current then
					task.delay(OPEN, expire) -- a sign under the pointer is still being read
				else
					close()
				end
			end
		end
		task.delay(OPEN, expire)
	end
end

-- The title, a card, the end of a visit: hands down, wheel away.
function Gesture.cancel()
	Gesture.stop()
	close()
end

function Gesture.init(h)
	hooks = h
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return Gesture
