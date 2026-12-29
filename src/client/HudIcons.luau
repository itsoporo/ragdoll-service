-- Small HUD drawings. The head doubles as the height slider's moving thumb.
local Art = require(script.Parent:WaitForChild("HudArt"))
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

-- The drawn glove of the tool panel, mirrored for the right. The working one is raised as well as lit, so colour isn't the only cue.
function Icons.hands(parent)
	local last
	local function hand(left)
		local glove = Art.put({ Name = if left then "Left" else "Right", Parent = parent, AnchorPoint = MID, Size = UDim2.fromScale(0.52, 0.96), ZIndex = 8 }, "hands", function(label)
			Ui.text({ Parent = label, Size = UDim2.fromScale(1, 1), Text = if left then "L" else "R", FontFace = Ui.F.key, TextSize = 18, TextColor3 = C.paper, ZIndex = 9 })
		end)
		if not left then -- the picture is 83 x 128, thumb to the right: a left hand seen from behind
			glove.ImageRectOffset, glove.ImageRectSize = Vector2.new(83, 0), Vector2.new(-83, 128)
		end
		return function(on)
			local pos = UDim2.fromScale(if left then 0.26 else 0.74, if on then 0.46 else 0.58)
			if last == nil then
				glove.Position = pos
			else
				Ui.tw(glove, 0.18, { Position = pos }, Ui.BACK)
			end
			glove.ImageColor3 = if on then Color3.new(1, 1, 1) else Color3.fromRGB(215, 215, 230)
			glove.ImageTransparency = if on then 0 else 0.5
		end
	end
	local left, right = hand(true), hand(false)
	return function(isLeft: boolean)
		if last ~= isLeft then
			left(isLeft)
			right(not isLeft)
			last = isLeft
		end
	end
end

return Icons
