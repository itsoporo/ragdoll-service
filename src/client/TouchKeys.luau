-- TouchKeys: the phone's column of round keys at the bottom right: "Tools" (to the counter and back), "Hold head", "Signs"
-- (client/Gesture) and, beside it, "Hold hair" and the Time Stone's "Rewind". Own ScreenGui, not scaled down: every target is >= 56 pt.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Input = require(script.Parent:WaitForChild("Input"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local TouchKeys = {}

local INK = Ui.C.ink
local twoThumb = false -- House Rules: the full touch glove needs the corner, so this column moves beside it

local gui = Instance.new("ScreenGui")
gui.Name = "HandsTouch"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.IgnoreGuiInset = true

local function btn(props)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	b.BackgroundTransparency = 0.1
	b.TextColor3 = INK
	b.FontFace = Ui.F.key
	b.TextScaled = true
	for k, v in props do
		b[k] = v
	end
	Instance.new("UICorner", b).CornerRadius = UDim.new(0.5, 0)
	local s = Instance.new("UIStroke", b)
	s.Thickness = 3
	s.Color = INK
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local p = Instance.new("UIPadding", b)
	p.PaddingLeft, p.PaddingRight = UDim.new(0, 6), UDim.new(0, 6)
	return b
end

-- a column left of the HUD glove's GUARD finger, above SWAP
local column = Instance.new("Frame")
column.BackgroundTransparency = 1
column.AnchorPoint = Vector2.new(1, 1)
column.Size = UDim2.fromOffset(64, 216)
column.Parent = gui
local columnScale = Instance.new("UIScale")
columnScale.Parent = column
local steadyBtn = btn({ Name = "Steady", Text = "Hold head", Position = UDim2.fromOffset(0, 76), Size = UDim2.fromOffset(64, 64), Parent = column })
local signsBtn = btn({ Name = "Signs", Text = "Signs", Size = UDim2.fromOffset(64, 64), Parent = column })
local fringeBtn = btn({ Name = "Fringe", Text = "Hold hair", Visible = false, Position = UDim2.fromOffset(-76, 76), Size = UDim2.fromOffset(64, 64), Parent = column })
local toolsBtn = btn({ Name = "Tools", Text = "Tools", Position = UDim2.fromOffset(0, 152), Size = UDim2.fromOffset(64, 64), BackgroundColor3 = Color3.fromRGB(154, 123, 255), Parent = column })

local rewindBtn = btn({ Name = "Rewind", Text = "Rewind", Visible = false, Position = UDim2.fromOffset(-76, 0), Size = UDim2.fromOffset(64, 64), BackgroundColor3 = Color3.fromRGB(110, 230, 150), Parent = column })

TouchKeys.button = toolsBtn -- the tutorial rings it

function TouchKeys.layout()
	column.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	-- follow the HUD touch layer's scale so the column keeps clear of the glove
	local s = math.clamp(workspace.CurrentCamera.ViewportSize.Y / 390, 1, 1.3)
	columnScale.Scale = s
	column.Position = if twoThumb then UDim2.new(1, -204 * s, 1, -112 * s) else UDim2.new(1, -12 * s, 1, -10 * s)
end

-- Results and title are up: no touch buttons over them.
function TouchKeys.setHidden(on: boolean)
	gui.Enabled = not on
end

function TouchKeys.setTwoThumb(on: boolean)
	twoThumb = on
	TouchKeys.layout()
end

function TouchKeys.init()
	for name, button in { Station = toolsBtn, Steady = steadyBtn, Gesture = signsBtn, Fringe = fringeBtn, Rewind = rewindBtn } do
		button.Activated:Connect(function()
			Input.fire(name)
		end)
	end
	TouchKeys.layout()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(TouchKeys.layout)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(TouchKeys.layout)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- Every frame. holding = a hand holds the head, hair = it holds the hair, fringe = there is hair in the face to hold back,
-- counter = turned to the counter, stone = seconds until the Time Stone works again (nil = no key for it).
function TouchKeys.set(holding: boolean, hair: boolean, fringe: boolean, counter: boolean, stone: number?)
	rewindBtn.Visible = stone ~= nil and not counter
	rewindBtn.Text = if stone and stone > 0 then tostring(stone) else "Rewind"
	steadyBtn.Text = if holding then "Let go" else "Hold head"
	fringeBtn.Text = if hair then "Let go" else "Hold hair"
	fringeBtn.Visible = (fringe or hair) and not counter
	steadyBtn.Visible, signsBtn.Visible = not counter, not counter
	toolsBtn.Text = if counter then "Back" else "Tools"
end

return TouchKeys
