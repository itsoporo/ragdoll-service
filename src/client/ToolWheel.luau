-- ToolWheel: pick any unlocked tool without turning to its bench (R / R3, or the touch "Tools" button), plus a
-- touch "Hold head" button for the off hand. Own ScreenGui, not scaled down: every target is >= 56 pt.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Tools = require(script.Parent:WaitForChild("Tools"))

local ToolWheel = {}

local INK = Color3.fromRGB(70, 40, 70)
local onPick: ((string?) -> ())? = nil
local unlocked = { starter = true }
local twoThumb = false -- House Rules: the full touch glove needs the corner, so this column moves beside it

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
local steadyBtn = btn({ Name = "Steady", Text = "Hold head", Size = UDim2.fromOffset(64, 64), Parent = touchRow })
local toolsBtn = btn({ Name = "Tools", Text = "Tools", Position = UDim2.fromOffset(0, 76), Size = UDim2.fromOffset(64, 64), BackgroundColor3 = Color3.fromRGB(154, 123, 255), Parent = touchRow })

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

-- A little photo of the actual tool.
local function picture(parent: Instance, index: number)
	local model = Tools.factory(index)
	if not model then
		return
	end
	local vf = Instance.new("ViewportFrame")
	vf.BackgroundTransparency = 1
	vf.AnchorPoint = Vector2.new(0.5, 0)
	vf.Position = UDim2.fromScale(0.5, 0.08)
	vf.Size = UDim2.fromScale(0.72, 0.5)
	vf.Ambient, vf.LightColor = Color3.fromRGB(190, 190, 200), Color3.new(1, 1, 1)
	vf.ZIndex = 22
	model.Parent = vf
	local cf, size = model:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(1, 0.8, 0.5).Unit * size.Magnitude * 1.75, cf.Position)
	cam.Parent = vf
	vf.CurrentCamera = cam
	vf.Parent = parent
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
	local size = 70
	local ry = math.min(math.max(size * #list / (2 * math.pi) + 24, 110), vp.Y * 0.5 - size * 0.6) -- fit on a landscape phone
	local rx = math.min(ry * (if #list > 8 then 1.7 else 1.15), vp.X * 0.5 - size * 0.6)
	for i, t in list do
		local a = (i - 1) / #list * 2 * math.pi - math.pi / 2
		local b = btn({
			Text = "",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, math.cos(a) * rx, 0.5, math.sin(a) * ry),
			Size = UDim2.fromOffset(size, size),
			ZIndex = 21,
			Parent = wheel,
		})
		picture(b, Tools.indexOf(t.id))
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(0.5, 0.73)
		l.Size = UDim2.new(1, 8, 0, 24)
		l.TextWrapped, l.LineHeight = true, 0.8
		l.Font, l.TextSize, l.TextColor3, l.Text, l.ZIndex = Enum.Font.FredokaOne, 11, INK, t.name, 23
		l.Parent = b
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

function ToolWheel.setTwoThumb(on: boolean)
	twoThumb = on
	ToolWheel.layout()
end

-- pick(toolId | nil for bare hands); steady() toggles the off hand on the head
function ToolWheel.init(pick: (string?) -> (), steady: () -> ())
	onPick = pick
	toolsBtn.Activated:Connect(ToolWheel.toggle)
	steadyBtn.Activated:Connect(steady)
	function ToolWheel.layout()
		touchRow.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		-- follow the HUD touch layer's scale so the column keeps clear of the glove
		local s = math.clamp(workspace.CurrentCamera.ViewportSize.Y / 390, 1, 1.3)
		rowScale.Scale = s
		touchRow.Position = if twoThumb then UDim2.new(1, -204 * s, 1, -112 * s) else UDim2.new(1, -12 * s, 1, -10 * s)
	end
	ToolWheel.layout()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(ToolWheel.layout)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(ToolWheel.layout)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function ToolWheel.setSteadyLabel(on: boolean)
	steadyBtn.Text = if on then "Let go" else "Hold head"
end

return ToolWheel
