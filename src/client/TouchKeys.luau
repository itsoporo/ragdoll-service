-- TouchKeys: camera-side actions, sharing the HUD grid in Phone.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Input = require(script.Parent:WaitForChild("Input"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Icons = require(script.Parent:WaitForChild("HudIcons"))

local TouchKeys = {}

local INK = Ui.C.ink
local Phone = require(script.Parent:WaitForChild("Phone"))
local Art = require(script.Parent:WaitForChild("HudArt"))

local gui = Instance.new("ScreenGui")
gui.Name = "HandsTouch"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

local function btn(props)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	b.BackgroundTransparency = 0.1
	b.TextColor3 = INK
	b.FontFace = Ui.F.key
	b.TextWrapped = true
	b.TextSize = 14
	for k, v in props do
		b[k] = v
	end
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 16)
	local s = Instance.new("UIStroke", b)
	s.Thickness = 3
	s.Color = INK
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local p = Instance.new("UIPadding", b)
	local inset = if props.Name == "Rewind" then 1 else 6
	p.PaddingLeft, p.PaddingRight = UDim.new(0, inset), UDim.new(0, inset)
	return Ui.fitTranslation(b, { Size = b.Size })
end

local column = Instance.new("Frame")
column.BackgroundTransparency = 1
column.Size = UDim2.fromScale(1, 1)
column.Parent = gui
local columnScale = Instance.new("UIScale")
columnScale.Parent = gui
local steadyBtn = btn({ Name = "Steady", Text = "Hold head", Parent = column })
local signsBtn = btn({ Name = "Signs", Text = "", Parent = column })
Art.put({ Parent = signsBtn, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 0.82), ZIndex = signsBtn.ZIndex + 1 }, "thumb", function()
	signsBtn.Text = "Signs"
end)
local fringeBtn = btn({ Name = "Fringe", Text = "Hold hair", Visible = false, Parent = column })
local toolsBtn = btn({ Name = "Tools", Text = "Tools", BackgroundColor3 = Ui.C.glove, Parent = column })
local back = Icons.back(toolsBtn, 26)
Phone.key(steadyBtn, 1, 2)
Phone.key(fringeBtn, 2, 2)
Phone.key(signsBtn, 2, 0)

local rewindBtn = btn({ Name = "Rewind", Text = "Rewind", Visible = false, BackgroundColor3 = Color3.fromRGB(110, 230, 150), Parent = column })

Phone.key(rewindBtn, 3, 2)
rewindBtn.TextSize = 12

TouchKeys.button = toolsBtn -- the tutorial rings it

function TouchKeys.layout()
	column.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	columnScale.Scale = Phone.scale(gui.AbsoluteSize)
end

-- Results and title are up: no touch buttons over them.
function TouchKeys.setHidden(on: boolean)
	gui.Enabled = not on
end

function TouchKeys.setTwoThumb(on: boolean)
	Phone.key(toolsBtn, if on then 1 else 0, 0)
end

function TouchKeys.init()
	for name, button in { Station = toolsBtn, Steady = steadyBtn, Gesture = signsBtn, Fringe = fringeBtn, Rewind = rewindBtn } do
		button.Activated:Connect(function()
			Input.fire(name)
		end)
	end
	TouchKeys.setTwoThumb(false)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	TouchKeys.layout()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(TouchKeys.layout)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(TouchKeys.layout)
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
	back.Visible = counter
	toolsBtn.Text = if counter then "" else "Tools"
end

return TouchKeys
