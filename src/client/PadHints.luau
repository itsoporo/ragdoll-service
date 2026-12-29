-- The glove trails its target and the 3D contact ring disappears off skin. Always show
-- the exact ray on a controller, including between bench tools and on the way to a brow.
local Input = require(script.Parent:WaitForChild("Input"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local PadHints = {}
local middle = Vector2.new(0.5, 0.5)

function PadHints.new(root: Frame, overlay: ScreenGui)
	local aim = Ui.frame({ Parent = overlay, Name = "StickAim", AnchorPoint = middle, Size = UDim2.fromOffset(16, 16), Visible = false, ZIndex = 32 }, {
		Ui.corner(16), Ui.stroke(5), Ui.stroke(2, Ui.C.white),
	})
	root.Destroying:Connect(function()
		aim:Destroy()
	end)
	local pip = Ui.circle(aim, 4, Ui.C.white, UDim2.fromScale(0.5, 0.5), 1, 33)
	local size = Ui.scaleOf(aim)
	local hint = Ui.plate({ Parent = root, AnchorPoint = middle, Position = UDim2.new(0.5, -430, 1, -54), Size = UDim2.fromOffset(0, 44), TextSize = 22, ZIndex = 8 })
	local action = Ui.plate({ Parent = root, AnchorPoint = middle, Position = UDim2.new(0.5, 0, 1, -60), Size = UDim2.fromOffset(0, 42), TextSize = 22, ZIndex = 8 })
	local nav = Ui.plate({ Parent = root, AnchorPoint = middle, Position = UDim2.new(0.5, 0, 1, -162), Size = UDim2.fromOffset(0, 40), TextSize = 23, Text = "D-pad or LT / RT to move     A select     B back", Visible = false, ZIndex = 27 })
	return function(away: boolean, guard: boolean, colour: boolean, held: boolean, scale: number)
		aim.Visible = Input.inPlay() and not PadFocus.onHud()
		if aim.Visible then
			aim.Position = UDim2.fromOffset(Input.aim.X, Input.aim.Y)
			size.Scale = math.max(0.8, scale)
			pip.BackgroundColor3 = if Input.using then Ui.C.cuff else Ui.C.white
		end
		nav.Visible = PadFocus.onHud()
		hint.Text = if nav.Visible then "R3   back" else "R3   menu + tools"
		action.Visible = not nav.Visible and (away or held)
		action.Position = UDim2.new(0.5, if away then 0 else 375, 1, if away then -56 else -150)
		action.Text = if away then "D-pad   benches      RT   take      B   back"
			elseif colour then "X   colour      B   drop" elseif guard then "X   guard      B   drop" else "B   drop"
	end
end

return PadHints
