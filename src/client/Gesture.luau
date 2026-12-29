-- Gesture: strikes the hand signs of shared/Gestures. ` or the "Signs" button opens a row of them, a number key or a
-- click picks one, the glove holds it up for a moment and goes back to what it did. A tool in that glove is tucked away
-- meanwhile. The pointing finger stays up, follows the cursor and pokes the customer. hand.sign = the sign a glove makes now:
-- init.client keeps such a hand off the customer, Reactions has them answer.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Gestures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Gestures"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Hands = require(script.Parent:WaitForChild("Hands"))
local Reactions = require(script.Parent:WaitForChild("Reactions"))
local PassKeys = require(script.Parent:WaitForChild("PassKeys"))
local Phone = require(script.Parent:WaitForChild("Phone"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local Gesture = {}

local C = Ui.C
local hooks -- {hands = {right, left}, active() -> hand, view() -> the seated customer | nil, before(id) -> may this sign be made now, tell(text)}
local sign, t, told = nil, 0, false -- what is up, for how long, and whether the customer has seen it
local last = 0 -- the gamepad goes through the signs one by one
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
-- The row
local gui = Ui.new("ScreenGui", { Name = "HandSigns", ResetOnSpawn = false, DisplayOrder = 5, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, Enabled = false })
local OPEN = 7 -- seconds it waits: the number keys belong to it as long as it is there
local openedAt = 0

local function draw()
	gui:ClearAllChildren()
	local vp = gui.AbsoluteSize
	local keys = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local rows = if not touch and vp.X < 520 then 2 else 1
	local cols = math.ceil(#Gestures.LIST / rows)
	local pitch = if touch then 60 else math.min(math.clamp(vp.Y * 0.09, 56, 92), (vp.X - 24) / cols)
	local parent = gui
	if touch then
		Phone.signs = true
		Ui.scaleOf(gui).Scale = Phone.scale(vp)
		parent = Phone.tray(gui, 86)
		parent.CanvasSize, parent.Visible = UDim2.fromOffset(cols * pitch + 18, 0), true
	end
	-- along the bottom edge on a phone, over the guard tray elsewhere: well below the customer's face
	local _, face = Ui.card({
		Name = "Row", Parent = parent, corner = 18, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -(if touch or vp.Y < 500 then 10 else vp.Y * 0.145)),
		Size = UDim2.fromOffset(cols * pitch + 10, rows * pitch + 10),
	})
	face.Active = true -- a click between two tiles is not a click on the salon (Input.overButton)
	for i, g in Gestures.LIST do
		local b = Ui.new("TextButton", {
			Name = g.id, Parent = face, Text = "", BackgroundColor3 = Color3.fromRGB(214, 204, 238), ZIndex = 3,
			Position = UDim2.fromOffset(8 + (i - 1) % cols * pitch, 8 + (i - 1) // cols * pitch), Size = UDim2.fromOffset(pitch - 6, pitch - 6),
		}, { Ui.corner(12), Ui.stroke(3) })
		Ui.text({ Parent = b, Size = UDim2.fromScale(1, 0.68), Text = if locked(g) then "🔒" else g.icon, TextSize = pitch * 0.42, ZIndex = 4 })
		if locked(g) then
			b.BackgroundColor3 = C.steel
		end
		Ui.text({ Parent = b, Position = UDim2.fromScale(0, 0.66), Size = UDim2.fromScale(1, 0.3), Text = g.name, FontFace = Ui.F.key, TextSize = math.max(10, pitch * 0.17), ZIndex = 4 })
		if keys then
			Ui.keycap(b, tostring(i), UDim2.fromOffset(-5, -7), 24, nil, 5)
		end
		b.Activated:Connect(function()
			Gesture.key(i)
		end)
	end
end

local function close()
	if gui.Enabled then
		Phone.signs = false
	end
	gui.Enabled = false
end

-- A number key: true if it picked a sign (the row is up), else it means what it always does.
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
		Gesture.stop() -- the hand goes down
	elseif gui.Enabled then
		close()
	elseif UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		repeat -- shortcut: one sign after the other, a wheel on the stick if pad players want to choose
			last = last % #Gestures.LIST + 1
		until not locked(Gestures.LIST[last])
		strike(Gestures.LIST[last].id)
	elseif not CameraRig.revealing() then
		draw()
		gui.Enabled = true
		local mine = os.clock()
		openedAt = mine
		task.delay(OPEN, function()
			if openedAt == mine then
				close()
			end
		end)
	end
end

-- The title, a card, the end of a visit: hands down, row away.
function Gesture.cancel()
	Gesture.stop()
	close()
end

function Gesture.init(h)
	hooks = h
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return Gesture
