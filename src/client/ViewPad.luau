-- ViewPad: how you look round the customer without a keyboard. The eye bar at the left edge, on every device: drag the knob up to
-- see the top of the head, down to see the chin; it follows W / S and the sticks. And on a phone a stick beside it: left and
-- right walk round, up and down is the same height. Both stay down in the corner, clear of the face.
--   ViewPad.new(parent, touch, pocket)     lives as long as `parent`
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Input = require(script.Parent:WaitForChild("Input"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local C = Ui.C
local ROUND, MID = UDim.new(0.5, 0), Vector2.new(0.5, 0.5)
local ViewPad = {}

-- An eye that looks up (-1), ahead (0) or down (1).
local function eye(parent: Instance, w: number, pos: UDim2, look: number, z: number)
	local white = Ui.frame({ Name = "Eye", Parent = parent, AnchorPoint = MID, Position = pos, Size = UDim2.fromOffset(w, w * 0.7), BackgroundColor3 = C.white, ClipsDescendants = true, ZIndex = z }, { Ui.corner(ROUND), Ui.stroke(2) })
	Ui.circle(white, w * 0.4, C.ink, UDim2.fromScale(0.5, 0.5 + look * 0.24), 0, z + 1)
end

-- One finger or the mouse on `button`: moved(position) while it is down (GUI pixels), let go = moved(nil).
local function drag(button: GuiButton, conns, moved: (Vector2?) -> ())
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

function ViewPad.new(parent: Instance, touch: boolean, pocket: boolean)
	local conns = {}
	local H = if pocket then 96 else 200
	local frame = Ui.frame({ Name = "ViewPad", Parent = parent, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, if pocket then 6 else 30, 1, if pocket then -8 else -30), Size = UDim2.fromOffset(if touch then 148 else 48, H), ZIndex = 4 })

	-- the eye bar: the whole 48 wide strip can be grabbed
	local bar = Ui.new("TextButton", { Name = "EyeBar", Parent = frame, Size = UDim2.fromOffset(48, H), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = false, ZIndex = 4 })
	local TOP = if pocket then 34 else 40 -- room for the eye at either end
	eye(bar, 26, UDim2.new(0.5, 0, 0, 10), 1, 5) -- from the top you look down
	eye(bar, 26, UDim2.new(0.5, 0, 1, -10), -1, 5)
	local rail = Ui.frame({ Parent = bar, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 10, 1, 24 - 2 * TOP), BackgroundColor3 = C.paper, BackgroundTransparency = 0.35, ZIndex = 5 }, { Ui.corner(ROUND), Ui.stroke(2) })
	local knob = Ui.circle(rail, 30, C.glove, UDim2.fromScale(0.5, 0.5), 3, 6)
	drag(bar, conns, function(p)
		if p then
			CameraRig.setHeight(1 - (p.Y - rail.AbsolutePosition.Y) / math.max(rail.AbsoluteSize.Y, 1))
		end
	end)
	table.insert(conns, RunService.Heartbeat:Connect(function()
		-- Only the stick changes benches. Slide it into the height bar's space, off the first tool.
		local showHeight = CameraRig.view() == "front"
		if bar.Visible ~= showHeight then
			bar.Visible = showHeight
			frame.Size = UDim2.fromOffset(if not touch then 48 elseif showHeight then 148 else H, H)
		end
		knob.Position = UDim2.fromScale(0.5, 1 - CameraRig.height())
	end))

	if touch then
		local base = Ui.new("TextButton", { Name = "Stick", Parent = frame, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(H, H), BackgroundColor3 = C.ink, BackgroundTransparency = 0.72, Text = "", AutoButtonColor = false, Selectable = false, ZIndex = 4 }, { Ui.corner(ROUND), Ui.stroke(3) })
		for _, side in { "left", "right" } do
			Ui.glyph(base, side, 16, C.paper, UDim2.fromScale(if side == "left" then 0.12 else 0.88, 0.5), 5)
		end
		eye(base, 20, UDim2.fromScale(0.5, 0.12), 1, 5)
		eye(base, 20, UDim2.fromScale(0.5, 0.88), -1, 5)
		local cap = Ui.circle(base, 50, C.glove, UDim2.fromScale(0.5, 0.5), 3, 7)
		drag(base, conns, function(p)
			local v = Vector2.zero
			if p then
				v = (p - base.AbsolutePosition - base.AbsoluteSize / 2) / (base.AbsoluteSize.X * 0.36)
				v = if v.Magnitude > 1 then v.Unit else v
			end
			cap.Position = UDim2.fromScale(0.5 + v.X * 0.3, 0.5 + v.Y * 0.3)
			Input.stick = Vector2.new(v.X, -v.Y)
		end)
	end

	frame.Destroying:Connect(function()
		for _, c in conns do
			c:Disconnect()
		end
		Input.stick = Vector2.zero
	end)
end

return ViewPad
