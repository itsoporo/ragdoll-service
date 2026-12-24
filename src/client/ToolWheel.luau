-- ToolWheel: a tray to pick any unlocked tool without turning to its bench (R / R3, or the touch "Tools" button), plus
-- touch "Hold head", "Signs" (client/Gesture) and, beside it, "Hold hair" buttons. Own ScreenGui, not scaled down:
-- every target is >= 56 pt.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ToolIcon = require(script.Parent:WaitForChild("ToolIcon"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local ToolWheel = {}

local INK = Ui.C.ink
local onPick: ((string?) -> ())? = nil
local unlocked = { starter = true }
local twoThumb = false -- House Rules: the full touch glove needs the corner, so this column moves beside it

local gui = Instance.new("ScreenGui")
gui.Name = "HandsTouch"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.IgnoreGuiInset = true -- the backdrop dims the whole screen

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

-- a column left of the HUD glove's GUARD finger, above SWAP (bottom-left sat on the ticket and the turn label)
local touchRow = Instance.new("Frame")
touchRow.BackgroundTransparency = 1
touchRow.AnchorPoint = Vector2.new(1, 1)
touchRow.Size = UDim2.fromOffset(64, 216)
touchRow.Parent = gui
local rowScale = Instance.new("UIScale")
rowScale.Parent = touchRow
local steadyBtn = btn({ Name = "Steady", Text = "Hold head", Position = UDim2.fromOffset(0, 76), Size = UDim2.fromOffset(64, 64), Parent = touchRow })
local signsBtn = btn({ Name = "Signs", Text = "Signs", Size = UDim2.fromOffset(64, 64), Parent = touchRow })
local fringeBtn = btn({ Name = "Fringe", Text = "Hold hair", Visible = false, Position = UDim2.fromOffset(-76, 0), Size = UDim2.fromOffset(64, 64), Parent = touchRow })
local toolsBtn = btn({ Name = "Tools", Text = "Tools", Position = UDim2.fromOffset(0, 152), Size = UDim2.fromOffset(64, 64), BackgroundColor3 = Color3.fromRGB(154, 123, 255), Parent = touchRow })

-- the tray sits on a dimmed full-screen catcher (tap outside closes)
local wheel = Instance.new("TextButton")
wheel.Name = "Wheel"
wheel.Text = ""
wheel.AutoButtonColor = false
wheel.BackgroundColor3 = Color3.fromRGB(20, 10, 30)
wheel.BackgroundTransparency = 0.4
wheel.Size = UDim2.fromScale(1, 1)
wheel.Visible = false
wheel.ZIndex = 20
wheel.Parent = gui

local function close()
	wheel.Visible = false
	gui.DisplayOrder = 5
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
		if Config.usable(t, unlocked) then
			table.insert(list, t)
		end
	end
	-- two rows, bare hands first; on a phone along the bottom edge, over the keys it dims anyway, so the face stays in view
	local vp = workspace.CurrentCamera.ViewportSize
	local count = #list + 1
	local cols = if count > 7 then math.ceil(count / 2) else count
	local rows = math.ceil(count / cols)
	local pitch = math.min(math.clamp(vp.Y * 0.17, 66, 112), (vp.X - 140) / cols)
	local size = pitch - 8
	local tray = Instance.new("TextButton") -- a button, so a tap between two tools does not close it
	tray.Name, tray.Text, tray.AutoButtonColor, tray.ZIndex = "Tray", "", false, 21
	tray.BackgroundColor3 = Ui.C.paper
	tray.AnchorPoint = Vector2.new(0.5, 1)
	tray.Position = UDim2.new(0.5, 0, 1, -(if vp.Y < 500 then 12 else 170))
	tray.Size = UDim2.fromOffset(cols * pitch + 12, rows * pitch + 12)
	Instance.new("UICorner", tray).CornerRadius = UDim.new(0, 20)
	local edge = Instance.new("UIStroke", tray)
	edge.Thickness, edge.Color, edge.ApplyStrokeMode = 3, INK, Enum.ApplyStrokeMode.Border
	tray.Parent = wheel
	local function tile(i: number, props)
		props.Position = UDim2.fromOffset(10 + (i % cols) * pitch, 10 + math.floor(i / cols) * pitch)
		props.Size = UDim2.fromOffset(size, size)
		props.ZIndex = 21
		props.Parent = tray
		local b = btn(props)
		b:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, 14)
		return b
	end
	for i, t in list do
		local b = tile(i, { Text = "", BackgroundColor3 = Color3.fromRGB(214, 204, 238) }) -- white tools vanished on white
		ToolIcon.photo(b, t.id, UDim2.fromScale(0.5, 0.33), UDim2.fromScale(0.72, 0.5), 22)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(0.5, 0.73)
		l.Size = UDim2.new(1, 8, 0, 34)
		l.TextWrapped, l.LineHeight = true, 0.8
		local longest = 1
		for word in string.gmatch(t.name, "%S+") do
			longest = math.max(longest, #word)
		end
		l.FontFace, l.TextColor3, l.Text, l.ZIndex = Ui.F.key, INK, t.name, 23
		l.TextSize = math.min(if size > 80 then 17 else 13, math.floor((size + 4) / longest / 0.58)) -- a word that does not fit the tile breaks in the middle
		l.Parent = b
		b.Activated:Connect(function()
			choose(t.id)
		end)
	end
	local bare = tile(0, { Text = "", BackgroundColor3 = Color3.fromRGB(255, 200, 225) })
	ToolIcon.photo(bare, "hands", UDim2.fromScale(0.5, 0.33), UDim2.fromScale(0.72, 0.5), 22)
	local word = Instance.new("TextLabel")
	word.BackgroundTransparency, word.TextScaled, word.FontFace, word.TextColor3, word.ZIndex = 1, true, Ui.F.key, INK, 23
	word.Text, word.AnchorPoint, word.Position, word.Size = "Hands", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.73), UDim2.fromScale(0.9, 0.22)
	word.Parent = bare
	bare.Activated:Connect(function()
		choose(nil)
	end)
	wheel.Visible = true
	gui.DisplayOrder = 8 -- over the BOOK and SHOP keys too
end

function ToolWheel.toggle()
	if wheel.Visible then
		close()
	else
		ToolWheel.open()
	end
end

ToolWheel.close = close
ToolWheel.button = toolsBtn -- the tutorial rings it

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

-- pick(toolId | nil for bare hands); steady() takes hold of the head or lets go; signs() opens the row of hand signs;
-- fringe() takes hold of the hair over the face or lets it fall
function ToolWheel.init(pick: (string?) -> (), steady: () -> (), signs: () -> (), fringe: () -> ())
	onPick = pick
	toolsBtn.Activated:Connect(ToolWheel.toggle)
	steadyBtn.Activated:Connect(steady)
	signsBtn.Activated:Connect(signs)
	fringeBtn.Activated:Connect(fringe)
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

-- shown = there is a fringe to hold back, and brows to find under it
function ToolWheel.setFringe(shown: boolean, on: boolean)
	fringeBtn.Visible = shown or on
	fringeBtn.Text = if on then "Let go" else "Hold hair"
end

return ToolWheel
