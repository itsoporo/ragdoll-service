-- Small HUD drawings. The head doubles as the height slider's moving thumb.
local Ui = require(script.Parent:WaitForChild("Ui"))
local C, MID = Ui.C, Vector2.new(0.5, 0.5)
local Icons = {}

local function oval(parent, x, y, w, h, color, angle)
	return Ui.frame({
		Parent = parent, AnchorPoint = MID, Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h),
		BackgroundColor3 = color, Rotation = angle or 0, ZIndex = parent.ZIndex + 1,
	}, { Ui.corner(UDim.new(0.5, 0)) })
end

function Icons.head(parent, size, pos)
	local head = Ui.circle(parent, size, C.gloveLo, pos, 2, 9)
	head.Name = "Head"
	local skin = Color3.fromRGB(255, 206, 153)
	local face = oval(head, 0.5, 0.6, 0.9, 0.75, skin)
	face.Name, face.AnchorPoint, face.Position = "Face", Vector2.new(0.5, 1), UDim2.fromScale(0.5, 0.98)
	local features = Ui.frame({ Parent = face, AnchorPoint = MID, Size = UDim2.fromOffset(size, size), ZIndex = 11 })
	for _, x in { 0.34, 0.66 } do
		oval(features, x, 0.45, 0.09, 0.14, C.ink)
	end
	oval(features, 0.5, 0.6, 0.19, 0.1, C.ink)
	local function tilt(height)
		-- More crown when looking down, more chin when looking up.
		face.Size = UDim2.fromScale(0.94 - height * 0.2, 0.92 - height * 0.48)
		features.Position = UDim2.fromScale(0.5, 0.35 + height * 0.19)
	end
	tilt(0.45)
	return head, tilt
end

function Icons.back(parent, size)
	local group = Ui.frame({ Name = "Customer", Parent = parent, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size * 1.65, size), ZIndex = 8, Visible = false })
	Ui.glyph(group, "left", size * 0.7, C.ink, UDim2.fromScale(0.14, 0.5), 9)
	Icons.head(group, size, UDim2.fromScale(0.69, 0.5))
	return group
end

-- Mirrored gloves. Raise the working one as well as lighting it, so colour isn't the only cue.
function Icons.hands(parent)
	local function hand(left)
		local glove = Ui.frame({ Name = if left then "Left" else "Right", Parent = parent, AnchorPoint = MID,
			Size = UDim2.fromScale(0.43, 0.78), ZIndex = 8 })
		for i, y in { 0.28, 0.18, 0.12, 0.21 } do
			oval(glove, if left then i * 0.2 else 1 - i * 0.2, (y + 0.6) / 2, 0.16, 0.6 - y, C.steel)
		end
		oval(glove, if left then 0.88 else 0.12, 0.59, 0.2, 0.44, C.steel, if left then 36 else -36)
		oval(glove, 0.5, 0.64, 0.76, 0.46, C.steel)
		local cuff = oval(glove, 0.5, 0.93, 0.62, 0.11, C.steel)
		return function(on)
			glove.Position = UDim2.fromScale(if left then 0.26 else 0.74, if on then 0.42 else 0.53)
			for _, part in glove:GetChildren() do
				part.BackgroundColor3 = if on then C.star else C.steel
			end
			cuff.BackgroundColor3 = if on then C.cuff else C.dim
		end
	end
	local left, right = hand(true), hand(false)
	local last
	return function(isLeft: boolean)
		if last ~= isLeft then
			left(isLeft)
			right(not isLeft)
			last = isLeft
		end
	end
end

return Icons
