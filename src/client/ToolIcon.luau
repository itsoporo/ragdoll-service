-- ToolIcon: the one picture of each tool, so the tool panel, the tray and the ticket always show the same thing: drawn from
-- its model (HudArt), or a live photo of the model where the drawing cannot be made.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Art = require(script.Parent:WaitForChild("HudArt"))
local ToolDefs = require(script.Parent:WaitForChild("ToolDefs"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local C = Ui.C
local ToolIcon = {}
local TILE = Color3.fromRGB(214, 204, 238) -- white tools vanished on white

local function live(parent: Instance, id: string, pos: UDim2, size: UDim2, z: number)
	local at: any = { Name = "Photo", Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size, BackgroundTransparency = 1, ZIndex = z }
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

-- id: a Config.TOOLS id or "hands". Position is the centre.
function ToolIcon.photo(parent: Instance, id: string, pos: UDim2, size: UDim2, z: number)
	return Art.put({ Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size, ZIndex = z }, id, function(label)
		live(label, id, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), z)
	end)
end

local PULSE = TweenInfo.new(0.45, Ui.SINE, Enum.EasingDirection.InOut, -1, true)
-- The tool to press, with `key` its keyboard key. Position is the centre. loose: only the drawing, no square key under it;
-- a lilac glow when held, an orange ring when it is the one to take, faded when the order has no use for it. tile.set("next" | "held" | "off" | nil)
function ToolIcon.tile(parent: Instance, id: string, size: number, pos: UDim2, z: number, key: boolean, loose: boolean?)
	local edge = Ui.stroke(3)
	local b = Ui.new("TextButton", {
		Name = id, Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = UDim2.fromOffset(size, size), BackgroundColor3 = TILE,
		AutoButtonColor = false, Text = "", ZIndex = z,
	}, { Ui.corner(if loose then UDim.new(0.5, 0) else math.floor(size * 0.2)), edge })
	local picture = if loose then 0.94 else 0.86
	local photo = ToolIcon.photo(b, id, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(picture, picture), z + 1)
	local off = Ui.plate({ Parent = b, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 24), Text = "not needed", TextSize = 16, Visible = false, ZIndex = z + 4 })
	if key then
		local cap = Ui.frame({ Parent = b, AnchorPoint = Vector2.new(0, if loose then 1 else 0), Position = if loose then UDim2.new(0, -2, 1, 2) else UDim2.fromOffset(-5, -5), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = C.paper, ZIndex = z + 2 }, { Ui.corner(6), Ui.stroke(2) })
		Ui.text({ Parent = cap, Size = UDim2.fromScale(1, 1), AutoLocalize = false, Text = Config.TOOL_KEY[id], FontFace = Ui.F.key, TextSize = 17, ZIndex = z + 3 })
	end
	local scale = Ui.scaleOf(b)
	local pulse = TweenService:Create(scale, PULSE, { Scale = 1.08 })
	local tile = { button = b, state = "" }
	function tile.set(state: string?)
		if state == tile.state then
			return
		end
		tile.state = state
		off.Visible, photo.ImageTransparency = state == "off", if state == "off" then 0.55 else 0
		b.BackgroundColor3 = if state == "held" then C.glove else TILE
		if loose then
			b.BackgroundTransparency = if state == "held" then 0.25 elseif state == "next" then 0.5 else 1
			edge.Transparency = if state == "next" then 0 else 1
		end
		edge.Color, edge.Thickness = if state == "next" then C.cuff else C.ink, if state == "next" then 6 else 3
		if state == "next" then
			pulse:Play()
		else
			pulse:Cancel()
			scale.Scale = 1
		end
	end
	tile.set(nil)
	return tile
end

return ToolIcon
