-- ViewPad: how you look round the customer without a keyboard. The height slider at the left edge, on every device: drag the head up to
-- see the top of the head, down to see the chin; it follows W / S and the sticks. And on a phone a stick beside it: left and
-- right walk round, up and down is the same height. Both stay down in the corner, clear of the face.
--   ViewPad.new(parent, touch, pocket)     lives as long as `parent`
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Input = require(script.Parent:WaitForChild("Input"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Icons = require(script.Parent:WaitForChild("HudIcons"))

local C = Ui.C
local ROUND, MID = UDim.new(0.5, 0), Vector2.new(0.5, 0.5)
local ViewPad = {}

local function arrows(parent, size, color, inset)
	for _, sign in { -1, 1 } do
		local pos = UDim2.new(0.5, 0, if sign < 0 then 0 else 1, -sign * inset)
		Ui.glyph(parent, "right", size, color, pos, 5).Rotation = sign * 90
	end
end

-- One finger or the mouse on `button`: moved(position) while it is down (GUI pixels), let go = moved(nil).
function ViewPad.drag(button: GuiObject, conns, moved: (Vector2?) -> ())
	local held: InputObject? = nil
	local function at(io: InputObject): Vector2
		return Vector2.new(io.Position.X, io.Position.Y)
	end
	button.InputBegan:Connect(function(io)
		if not held and (io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1) then
			held = io
			moved(at(io))
		end
	end)
	table.insert(conns, UserInputService.InputChanged:Connect(function(io)
		if held and (io == held or (held.UserInputType == Enum.UserInputType.MouseButton1 and io.UserInputType == Enum.UserInputType.MouseMovement)) then
			moved(at(io))
		end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(io)
		if held and (io == held or (held.UserInputType == Enum.UserInputType.MouseButton1 and io.UserInputType == Enum.UserInputType.MouseButton1)) then
			held = nil
			moved(nil)
		end
	end))
end

-- A thumb stick H across (the builder walks with one too). moved(v): right and forward are +, zero when let go.
function ViewPad.stick(parent: Instance, H: number, conns, moved: (Vector2) -> ()): GuiButton
	local base = Ui.new("TextButton", { Name = "Stick", Parent = parent, Size = UDim2.fromOffset(H, H), BackgroundColor3 = C.ink, BackgroundTransparency = 0.72, Text = "", AutoButtonColor = false, Selectable = false, ZIndex = 4 }, { Ui.corner(ROUND), Ui.stroke(3) })
	for _, side in { "left", "right" } do
		Ui.glyph(base, side, 16, C.paper, UDim2.fromScale(if side == "left" then 0.12 else 0.88, 0.5), 5)
	end
	arrows(base, 16, C.paper, 10)
	local cap = Ui.circle(base, 50, C.glove, UDim2.fromScale(0.5, 0.5), 3, 7)
	ViewPad.drag(base, conns, function(p)
		local v = Vector2.zero
		if p then
			v = (p - base.AbsolutePosition - base.AbsoluteSize / 2) / (base.AbsoluteSize.X * 0.36)
			v = if v.Magnitude > 1 then v.Unit else v
		end
		cap.Position = UDim2.fromScale(0.5 + v.X * 0.3, 0.5 + v.Y * 0.3)
		moved(Vector2.new(v.X, -v.Y))
	end)
	return base
end

function ViewPad.new(parent: Instance, touch: boolean, pocket: boolean)
	local conns = {}
	local H = if pocket then 96 else 200
	local frame = Ui.frame({ Name = "ViewPad", Parent = parent, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, if pocket then 6 else 30, 1, if pocket then -8 else -30), Size = UDim2.fromOffset(if touch then 148 else 48, H), ZIndex = 4 })

	local bar = Ui.new("TextButton", { Name = "Height", Parent = frame, Size = UDim2.fromOffset(48, H), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = false, ZIndex = 4 })
	arrows(bar, if pocket then 14 else 24, C.ink, if pocket then 6 else 10)
	local rail = Ui.frame({ Parent = bar, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 10, 1, if pocket then -56 else -82), BackgroundColor3 = C.paper, BackgroundTransparency = 0.35, ZIndex = 5 }, { Ui.corner(ROUND), Ui.stroke(2) })
	local knob, tilt = Icons.head(rail, if pocket then 26 else 40, UDim2.fromScale(0.5, 0.5))
	ViewPad.drag(bar, conns, function(p)
		if p then
			CameraRig.setHeight(1 - (p.Y - rail.AbsolutePosition.Y) / math.max(rail.AbsoluteSize.Y, 1))
		end
	end)
	local last
	table.insert(conns, RunService.Heartbeat:Connect(function()
		-- Only the stick changes benches. Slide it into the height bar's space, off the first tool.
		local showHeight = CameraRig.view() == "front"
		if bar.Visible ~= showHeight then
			bar.Visible = showHeight
			frame.Size = UDim2.fromOffset(if not touch then 48 elseif showHeight then 148 else H, H)
		end
		local height = CameraRig.height()
		if height ~= last then
			knob.Position = UDim2.fromScale(0.5, 1 - height)
			tilt(height)
			last = height
		end
	end))

	if touch then
		local base = ViewPad.stick(frame, H, conns, function(v)
			Input.stick = v
		end)
		base.AnchorPoint, base.Position = Vector2.new(1, 1), UDim2.fromScale(1, 1)
	end

	frame.Destroying:Connect(function()
		for _, c in conns do
			c:Disconnect()
		end
		Input.stick = Vector2.zero
	end)
end

return ViewPad
