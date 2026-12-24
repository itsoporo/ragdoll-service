-- ToolIcon: the one picture of each tool, a photo of the model itself, so the tool panel, the tray and the order slip
-- always show the same thing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ToolDefs = require(script.Parent:WaitForChild("ToolDefs"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local C = Ui.C
local ToolIcon = {}
local TILE = Color3.fromRGB(214, 204, 238) -- white tools vanished on white

-- id: a Config.TOOLS id or "hands". Position is the centre.
function ToolIcon.photo(parent: Instance, id: string, pos: UDim2, size: UDim2, z: number)
	local at = { Name = "Photo", Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size, BackgroundTransparency = 1, ZIndex = z }
	if not ToolDefs.def(id) then
		at.Text, at.TextScaled = "✋", true
		return Ui.new("TextLabel", at)
	end
	at.Ambient, at.LightColor = Color3.fromRGB(190, 190, 200), Color3.new(1, 1, 1)
	local vf = Ui.new("ViewportFrame", at)
	local camera = Ui.new("Camera", { Parent = vf, FieldOfView = 30 })
	vf.CurrentCamera = camera
	local function aim(model: Model)
		local cf, extent = model:GetBoundingBox()
		camera.CFrame = CFrame.lookAt(cf.Position + Vector3.new(1, 0.8, 0.5).Unit * extent.Magnitude * 1.55, cf.Position)
	end
	local model = ToolDefs.build(id, false, aim) -- a modelled tool may be a moment late
	model.Parent = vf
	aim(model)
	return vf
end

local PULSE = TweenInfo.new(0.45, Ui.SINE, Enum.EasingDirection.InOut, -1, true)
-- A square key with the photo and, with `key`, its keyboard key. Position is the centre. tile.set("next" | "held" | nil)
function ToolIcon.tile(parent: Instance, id: string, size: number, pos: UDim2, z: number, key: boolean)
	local edge = Ui.stroke(3)
	local b = Ui.new("TextButton", {
		Name = id, Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = UDim2.fromOffset(size, size), BackgroundColor3 = TILE,
		AutoButtonColor = false, Text = "", ZIndex = z,
	}, { Ui.corner(math.floor(size * 0.2)), edge })
	ToolIcon.photo(b, id, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.86, 0.86), z + 1)
	if key then
		local cap = Ui.frame({ Parent = b, Position = UDim2.fromOffset(-5, -5), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = C.paper, ZIndex = z + 2 }, { Ui.corner(6), Ui.stroke(2) })
		Ui.text({ Parent = cap, Size = UDim2.fromScale(1, 1), Text = Config.TOOL_KEY[id], FontFace = Ui.F.key, TextSize = 17, ZIndex = z + 3 })
	end
	local scale = Ui.scaleOf(b)
	local pulse = TweenService:Create(scale, PULSE, { Scale = 1.08 })
	local tile = { button = b, state = nil }
	function tile.set(state: string?)
		if state == tile.state then
			return
		end
		tile.state = state
		b.BackgroundColor3 = if state == "held" then C.glove else TILE
		edge.Color, edge.Thickness = if state == "next" then C.cuff else C.ink, if state == "next" then 6 else 3
		if state == "next" then
			pulse:Play()
		else
			pulse:Cancel()
			scale.Scale = 1
		end
	end
	return tile
end

return ToolIcon
