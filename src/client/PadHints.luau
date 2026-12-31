-- The glove trails its target and the 3D contact ring disappears off skin. Always show
-- the exact ray on a controller, including between bench tools and on the way to a brow.
local Input = require(script.Parent:WaitForChild("Input"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local PadHints = {}
local K = Enum.KeyCode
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
	Ui.outline(2).Parent = action
	local nav = Ui.plate({ Parent = root, AnchorPoint = middle, Position = UDim2.new(0.5, 0, 1, -162), Size = UDim2.fromOffset(0, 40), TextSize = 23, Text = "", Visible = false, ZIndex = 27 })
	return function(away: boolean, guard: boolean, colour: boolean, held: boolean, scale: number)
		aim.Visible = Input.inPlay() and not PadFocus.onHud()
		if aim.Visible then
			aim.Position = UDim2.fromOffset(Input.aim.X, Input.aim.Y)
			size.Scale = math.max(0.8, scale)
			pip.BackgroundColor3 = if Input.using then Ui.C.cuff else Ui.C.white
		end
		nav.Visible = PadFocus.onHud()
		if not (nav.Visible or away or held) then
			hint.Text = "R3   menu + tools"
			action.Visible = false
			return
		end
		local a, b, x, rt = Input.label(K.ButtonA), Input.label(K.ButtonB), Input.label(K.ButtonX), Input.label(K.ButtonR2)
		nav.Text = "D-pad or " .. Input.label(K.ButtonL2) .. " / " .. rt .. " to move     " .. a .. " select     " .. b .. " back"
		hint.Text = if nav.Visible then "R3   back" else "R3   menu + tools"
		action.Visible = not nav.Visible and (away or held)
		action.Position = UDim2.new(0.5, if away then 0 else 375, 1, if away then -56 else -150)
		action.BackgroundTransparency = if away then 0.15 else 1 -- "drop" is outlined words, no plate
		action.Text = if away then "D-pad   benches      " .. rt .. "   take      " .. b .. "   back"
			elseif colour then x .. "   colour      " .. b .. "   drop" elseif guard then x .. "   level      " .. b .. "   drop" else b .. "   drop"
	end
end

return PadHints
