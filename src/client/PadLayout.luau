-- Keep the HUD, book and card keys on the same design grid, including on a 720p TV.
-- Only inset paper. The aim, tutorial markers and other projected points stay in viewport pixels.
local UserInputService = game:GetService("UserInputService")

local PadLayout = {}

-- At 0.6x the desktop keys need 96 screen pixels above them to clear CoreGui's
-- performance buttons. Keep the card, book, shop and pause on one row.
PadLayout.headerY = 164

function PadLayout.margin(): number
	return if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then 0.05 else 0
end

function PadLayout.fit(gui: ScreenGui, normal: number): number
	local margin = PadLayout.margin()
	if margin == 0 then
		return normal
	end
	local size = gui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		size = workspace.CurrentCamera.ViewportSize
	end
	return math.min(size.X / 1920, size.Y / 1080) * (1 - 2 * margin)
end

-- Play controls share a grid across three screens. Keep room for the face on squarer laptops.
function PadLayout.desktop(size: Vector2): number
	return math.min(size.X / 1760, math.clamp(math.min(size.X / 1920, size.Y / 1320), 0.6, 1.05))
end

-- One persistent layer per ScreenGui. Its UIScale remains on the screen, like the desktop HUD's.
function PadLayout.canvas(gui: ScreenGui): Frame
	local area = Instance.new("Frame")
	area.Name, area.BackgroundTransparency = "SafeArea", 1
	local function place()
		local margin = PadLayout.margin()
		area.Position = UDim2.fromScale(margin, margin)
		area.Size = UDim2.fromScale(1 - 2 * margin, 1 - 2 * margin)
	end
	place()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
	area.Parent = gui
	return area
end

return PadLayout
