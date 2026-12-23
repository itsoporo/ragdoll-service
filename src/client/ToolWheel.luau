-- ToolWheel: pick any unlocked tool without turning to its bench (R / R3, or the touch "Tools" button), plus a
-- touch "Hold head" button for the off hand. Own ScreenGui, not scaled down: every target is >= 56 pt.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local ToolWheel = {}

local INK = Color3.fromRGB(70, 40, 70)
local onPick: ((string?) -> ())? = nil
local unlocked = { starter = true }

local gui = Instance.new("ScreenGui")
gui.Name = "HandsTouch"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.IgnoreGuiInset = true -- the wheel centres on the whole screen (under the top bar its lower ring ran off a phone)

local function btn(props)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	b.BackgroundTransparency = 0.1
	b.TextColor3 = INK
	b.Font = Enum.Font.FredokaOne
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

-- a column left of the HUD glove's GUARD finger, above SWAP (bottom-left sat on the ticket and the turn label)
local touchRow = Instance.new("Frame")
touchRow.BackgroundTransparency = 1
touchRow.AnchorPoint = Vector2.new(1, 1)
touchRow.Size = UDim2.fromOffset(64, 140)
touchRow.Parent = gui
local rowScale = Instance.new("UIScale")
rowScale.Parent = touchRow
local toolsBtn = btn({ Name = "Tools", Text = "Tools", Size = UDim2.fromOffset(64, 64), Parent = touchRow })
local steadyBtn = btn({ Name = "Steady", Text = "Hold head", Position = UDim2.fromOffset(0, 76), Size = UDim2.fromOffset(64, 64), Parent = touchRow })

-- the wheel: a full-screen catcher (tap outside closes) with tool buttons on a circle
local wheel = Instance.new("TextButton")
wheel.Name = "Wheel"
wheel.Text = ""
wheel.AutoButtonColor = false
wheel.BackgroundColor3 = Color3.fromRGB(20, 10, 30)
wheel.BackgroundTransparency = 0.55
wheel.Size = UDim2.fromScale(1, 1)
wheel.Visible = false
wheel.ZIndex = 20
wheel.Parent = gui

local function close()
	wheel.Visible = false
end
wheel.Activated:Connect(close)

local function choose(id: string?)
	close()
	if onPick then
		task.spawn(onPick, id)
	end
end

function ToolWheel.open()
	for _, c in wheel:GetChildren() do
		c:Destroy()
	end
	local list = {}
	for _, t in Config.TOOLS do
		if not t.unlock or t.unlock == "" or unlocked[t.unlock] then
			table.insert(list, t)
		end
	end
	local vp = workspace.CurrentCamera.ViewportSize
	local size = 64
	local radius = math.max(size * #list / (2 * math.pi) + 18, 96)
	radius = math.min(radius, vp.Y * 0.5 - size * 0.6) -- fit on a landscape phone
	for i, t in list do
		local a = (i - 1) / #list * 2 * math.pi - math.pi / 2
		local b = btn({
			Text = t.name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, math.cos(a) * radius, 0.5, math.sin(a) * radius),
			Size = UDim2.fromOffset(size, size),
			ZIndex = 21,
			Parent = wheel,
		})
		b.Activated:Connect(function()
			choose(t.id)
		end)
	end
	local bare = btn({ Text = "Hands", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(72, 72), ZIndex = 21, BackgroundColor3 = Color3.fromRGB(255, 200, 225), Parent = wheel })
	bare.Activated:Connect(function()
		choose(nil)
	end)
	wheel.Visible = true
end

function ToolWheel.toggle()
	if wheel.Visible then
		close()
	else
		ToolWheel.open()
	end
end

ToolWheel.close = close

-- Results and title are up: no wheel, no touch buttons over them.
function ToolWheel.setHidden(on: boolean)
	gui.Enabled = not on
	close()
end

function ToolWheel.setUnlocked(map)
	unlocked = map or unlocked
end

-- pick(toolId | nil for bare hands); steady() toggles the off hand on the head
function ToolWheel.init(pick: (string?) -> (), steady: () -> ())
	onPick = pick
	toolsBtn.Activated:Connect(ToolWheel.toggle)
	steadyBtn.Activated:Connect(steady)
	local function layout()
		touchRow.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		-- follow the HUD touch layer's scale so the column keeps clear of the glove
		local s = math.clamp(workspace.CurrentCamera.ViewportSize.Y / 390, 1, 1.3)
		rowScale.Scale = s
		touchRow.Position = UDim2.new(1, -204 * s, 1, -112 * s)
	end
	layout()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function ToolWheel.setSteadyLabel(on: boolean)
	steadyBtn.Text = if on then "Let go" else "Hold head"
end

return ToolWheel
