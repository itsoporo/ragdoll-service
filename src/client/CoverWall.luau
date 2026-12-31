-- Mobile-safe Wall of Fame / Wall of Shame rendered on one SurfaceGui above the reception desk.
-- Pure Frame / UICorner / UIStroke / TextLabel cartoon covers: no EditableMesh, EditableImage, ViewportFrame, or per-frame loop.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("CoverWall"))

local CoverWall = {}

-- Front/reception wall (z = -20), centered above the reception desk (x = 15), facing +Z into the salon.
-- Clear across all 4 shop tiers, decor, furnishings wall spots (x = ±21.5), and the door/sign (x = -5.5..5.5).
local BOARD_SIZE = Vector3.new(6.8, 3.4, 0.14)
local BOARD_CF = CFrame.lookAt(Vector3.new(15, 12.6, -19.8), Vector3.new(15, 12.6, -18.8))

local C = Color3.fromRGB
local INK = C(36, 26, 30)
local GOLD = C(230, 178, 48)
local GOLD_SOFT = C(255, 240, 185)
local RED = C(196, 36, 40)
local RED_DARK = C(142, 22, 26)
local CREAM = C(255, 250, 236)
local NEWSPRINT = C(246, 235, 206)
local WHITE = C(255, 255, 255)
local CYAN = C(90, 205, 255)

local model: Model? = nil
local surface: SurfaceGui? = nil
local lastKey: string? = nil

local function rgb(t): Color3
	if type(t) ~= "table" then
		return C(240, 195, 150)
	end
	return C(
		math.clamp(tonumber(t[1]) or 240, 0, 255),
		math.clamp(tonumber(t[2]) or 195, 0, 255),
		math.clamp(tonumber(t[3]) or 150, 0, 255)
	)
end

local function mk(class: string, parent: Instance, props: { [string]: any })
	local inst = Instance.new(class)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function corner(parent: Instance, px: number)
	mk("UICorner", parent, { CornerRadius = UDim.new(0, px) })
end

local function stroke(parent: Instance, color: Color3, thickness: number, mode: Enum.ApplyStrokeMode?)
	mk("UIStroke", parent, {
		Color = color,
		Thickness = thickness,
		ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border,
	})
end

local function shortName(name: string): string
	local s = string.match(name, "^(%S+)") or name
	return if #s > 12 then string.sub(s, 1, 11) .. "." else s
end

local function sparkle(parent: Instance, x: number, y: number, sz: number, color: Color3)
	local s = mk("Frame", parent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(sz, sz),
		Rotation = 45,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = 6,
	})
	corner(s, 2)
end

local function drawFamePortrait(stage: Frame, entry)
	local skin, hair, eyes = rgb(entry.skin), rgb(entry.hair), rgb(entry.eyes)
	local hairDark = hair:Lerp(INK, 0.25)

	-- Back hair silhouette
	local backHair = mk("Frame", stage, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.44),
		Size = UDim2.fromOffset(74, 68),
		BackgroundColor3 = hairDark,
		BorderSizePixel = 0,
		ZIndex = 2,
	})
	corner(backHair, 32)

	-- Shoulders / royal cape hint
	local cape = mk("Frame", stage, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 8),
		Size = UDim2.fromOffset(88, 34),
		BackgroundColor3 = C(44, 152, 146),
		BorderSizePixel = 0,
		ZIndex = 2,
	})
	corner(cape, 16)
	stroke(cape, GOLD, 2)

	-- Head
	local head = mk("Frame", stage, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.48),
		Size = UDim2.fromOffset(58, 60),
		BackgroundColor3 = skin,
		BorderSizePixel = 0,
		ZIndex = 3,
	})
	corner(head, 28)
	stroke(head, INK, 2)

	-- Hair bangs / swoosh
	local bangs = mk("Frame", stage, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -4),
		Size = UDim2.fromOffset(60, 24),
		BackgroundColor3 = hair,
		BorderSizePixel = 0,
		ZIndex = 4,
	})
	corner(bangs, 12)
	local swoop = mk("Frame", stage, {
		Position = UDim2.fromOffset(10, 4),
		Size = UDim2.fromOffset(30, 14),
		Rotation = -12,
		BackgroundColor3 = hair,
		BorderSizePixel = 0,
		ZIndex = 4,
	})
	corner(swoop, 8)

	-- Eyes with catchlight
	for _, sx in { -12, 12 } do
		local eye = mk("Frame", head, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, sx, 0.52, 0),
			Size = UDim2.fromOffset(10, 11),
			BackgroundColor3 = eyes,
			BorderSizePixel = 0,
			ZIndex = 4,
		})
		corner(eye, 5)
		stroke(eye, INK, 1)
		local glint = mk("Frame", eye, {
			Position = UDim2.fromOffset(2, 2),
			Size = UDim2.fromOffset(4, 4),
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
			ZIndex = 5,
		})
		corner(glint, 2)
	end

	-- Rosy cheeks
	for _, sx in { -18, 18 } do
		local cheek = mk("Frame", head, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, sx, 0.68, 0),
			Size = UDim2.fromOffset(10, 6),
			BackgroundColor3 = C(245, 130, 145),
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			ZIndex = 4,
		})
		corner(cheek, 3)
	end

	-- Happy smile
	local smile = mk("Frame", head, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.75, 0),
		Size = UDim2.fromOffset(22, 10),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		ZIndex = 4,
	})
	corner(smile, 6)
	stroke(smile, C(158, 52, 68), 2)

	-- Crown / star badge
	local badge = mk("TextLabel", stage, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 4),
		Size = UDim2.fromOffset(30, 26),
		BackgroundColor3 = GOLD,
		Text = "★5",
		TextColor3 = INK,
		Font = Enum.Font.GothamBlack,
		TextSize = 13,
		ZIndex = 6,
	})
	corner(badge, 6)
	stroke(badge, INK, 1.5)

	sparkle(stage, 22, 22, 11, GOLD)
	sparkle(stage, 16, 62, 7, WHITE)
	sparkle(stage, 164, 58, 9, GOLD)
end

local function drawShamePortrait(stage: Frame, entry)
	local skin, hair, eyes = rgb(entry.skin), rgb(entry.hair), rgb(entry.eyes)

	-- Messy crooked hair tufts
	for _, spec in {
		{ -28, -22, 34, 18, -28 },
		{ 22, -24, 38, 16, 32 },
		{ 0, -28, 30, 18, -8 },
		{ -34, -2, 22, 28, -20 },
		{ 32, 0, 24, 24, 26 },
	} do
		local tuft = mk("Frame", stage, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, spec[1], 0.48, spec[2]),
			Size = UDim2.fromOffset(spec[3], spec[4]),
			Rotation = spec[5],
			BackgroundColor3 = hair,
			BorderSizePixel = 0,
			ZIndex = 2,
		})
		corner(tuft, 6)
		stroke(tuft, INK, 1.5)
	end

	-- Tilted panicked head
	local head = mk("Frame", stage, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(58, 60),
		Rotation = 5,
		BackgroundColor3 = skin,
		BorderSizePixel = 0,
		ZIndex = 3,
	})
	corner(head, 26)
	stroke(head, INK, 2)

	-- Worried brows
	for _, b in { { -13, -24 }, { 13, 24 } } do
		mk("Frame", head, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, b[1], 0.34, 0),
			Size = UDim2.fromOffset(16, 4),
			Rotation = b[2],
			BackgroundColor3 = hair:Lerp(INK, 0.35),
			BorderSizePixel = 0,
			ZIndex = 5,
		})
	end

	-- Wide terrified eyes with tiny pupils
	for _, sx in { -13, 13 } do
		local sclera = mk("Frame", head, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, sx, 0.5, 0),
			Size = UDim2.fromOffset(15, 16),
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
			ZIndex = 4,
		})
		corner(sclera, 8)
		stroke(sclera, INK, 1.5)
		local pupil = mk("Frame", sclera, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, if sx < 0 then 1 else -1, 0.54, 0),
			Size = UDim2.fromOffset(5, 5),
			BackgroundColor3 = eyes:Lerp(INK, 0.35),
			BorderSizePixel = 0,
			ZIndex = 5,
		})
		corner(pupil, 3)
	end

	-- Crooked grimace lips
	local mouth = mk("Frame", head, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 2, 0.78, 0),
		Size = UDim2.fromOffset(26, 12),
		Rotation = -11,
		BackgroundColor3 = C(90, 20, 28),
		BorderSizePixel = 0,
		ZIndex = 4,
	})
	corner(mouth, 4)
	stroke(mouth, INK, 1.5)
	mk("Frame", mouth, {
		Position = UDim2.fromOffset(4, 2),
		Size = UDim2.fromOffset(18, 4),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		ZIndex = 5,
	})

	-- Sweat drop
	local drop = mk("Frame", head, {
		Position = UDim2.fromOffset(46, 8),
		Size = UDim2.fromOffset(10, 14),
		Rotation = 16,
		BackgroundColor3 = CYAN,
		BorderSizePixel = 0,
		ZIndex = 6,
	})
	corner(drop, 6)
	stroke(drop, INK, 1)

	local badge = mk("TextLabel", stage, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 4),
		Size = UDim2.fromOffset(28, 24),
		BackgroundColor3 = RED,
		Text = "★1",
		TextColor3 = WHITE,
		Font = Enum.Font.GothamBlack,
		TextSize = 12,
		ZIndex = 6,
	})
	corner(badge, 6)
	stroke(badge, INK, 1.5)
end

local function buildFameCard(root: Instance, entry)
	local card = mk("Frame", root, {
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.fromOffset(236, 236),
		BackgroundColor3 = CREAM,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	})
	corner(card, 10)
	stroke(card, GOLD, 5)

	local ribbon = mk("TextLabel", card, {
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundColor3 = GOLD,
		Text = "WALL OF FAME",
		TextColor3 = INK,
		Font = Enum.Font.GothamBlack,
		TextSize = 13,
	})
	ribbon.BorderSizePixel = 0

	mk("TextLabel", card, {
		Position = UDim2.fromOffset(0, 22),
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundTransparency = 1,
		Text = "GLOSSIP",
		TextColor3 = C(196, 44, 114),
		Font = Enum.Font.Bodoni,
		TextScaled = true,
		ZIndex = 3,
	})

	local stage = mk("Frame", card, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 58),
		Size = UDim2.fromOffset(186, 114),
		BackgroundColor3 = GOLD_SOFT,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	})
	corner(stage, 8)
	stroke(stage, GOLD, 2)

	if entry then
		drawFamePortrait(stage, entry)
		if entry.vip then
			local vip = mk("TextLabel", stage, {
				Position = UDim2.fromOffset(6, 5),
				Size = UDim2.fromOffset(38, 18),
				BackgroundColor3 = C(88, 42, 130),
				Text = "VIP",
				TextColor3 = GOLD,
				Font = Enum.Font.GothamBlack,
				TextSize = 11,
				ZIndex = 6,
			})
			corner(vip, 4)
		end

		mk("TextLabel", card, {
			Position = UDim2.fromOffset(10, 178),
			Size = UDim2.new(1, -86, 0, 24),
			BackgroundTransparency = 1,
			Text = shortName(entry.name),
			TextColor3 = INK,
			Font = Enum.Font.GothamBlack,
			TextSize = 20,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		mk("TextLabel", card, {
			Position = UDim2.fromOffset(10, 202),
			Size = UDim2.new(1, -86, 0, 20),
			BackgroundTransparency = 1,
			Text = entry.style,
			TextColor3 = C(110, 82, 56),
			Font = Enum.Font.GothamBold,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		local score = mk("TextLabel", card, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0, 201),
			Size = UDim2.fromOffset(66, 36),
			BackgroundColor3 = GOLD,
			Text = string.format("%d%%", math.round(entry.total)),
			TextColor3 = INK,
			Font = Enum.Font.GothamBlack,
			TextSize = 22,
		})
		corner(score, 8)
		stroke(score, INK, 2)
	else
		mk("TextLabel", stage, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.48),
			Size = UDim2.fromOffset(60, 60),
			BackgroundTransparency = 1,
			Text = "★",
			TextColor3 = GOLD,
			Font = Enum.Font.GothamBlack,
			TextScaled = true,
		})
		mk("TextLabel", card, {
			Position = UDim2.fromOffset(8, 178),
			Size = UDim2.new(1, -16, 0, 28),
			BackgroundTransparency = 1,
			Text = "5-STAR SPOT",
			TextColor3 = INK,
			Font = Enum.Font.GothamBlack,
			TextSize = 20,
		})
		mk("TextLabel", card, {
			Position = UDim2.fromOffset(8, 205),
			Size = UDim2.new(1, -16, 0, 18),
			BackgroundTransparency = 1,
			Text = "PERFECT CUT = COVER STAR",
			TextColor3 = C(120, 92, 60),
			Font = Enum.Font.GothamBold,
			TextSize = 11,
		})
	end
end

local function buildShameCard(root: Instance, entry)
	local card = mk("Frame", root, {
		Position = UDim2.fromOffset(266, 12),
		Size = UDim2.fromOffset(232, 232),
		Rotation = -4,
		BackgroundColor3 = NEWSPRINT,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	})
	corner(card, 6)
	stroke(card, RED, 5)

	local ribbon = mk("TextLabel", card, {
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundColor3 = RED_DARK,
		Text = "WALL OF SHAME",
		TextColor3 = WHITE,
		Font = Enum.Font.GothamBlack,
		TextSize = 13,
	})
	ribbon.BorderSizePixel = 0

	local stage = mk("Frame", card, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 62),
		Size = UDim2.fromOffset(182, 108),
		BackgroundColor3 = C(228, 210, 180),
		BorderSizePixel = 0,
		ClipsDescendants = true,
	})
	corner(stage, 6)
	stroke(stage, INK, 2)

	-- Giant red SALON DISASTER stamp across the top band
	local stamp = mk("TextLabel", card, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 44),
		Size = UDim2.fromOffset(214, 30),
		Rotation = -7,
		BackgroundColor3 = NEWSPRINT,
		BackgroundTransparency = 0.15,
		Text = "SALON DISASTER",
		TextColor3 = RED,
		Font = Enum.Font.GothamBlack,
		TextSize = 20,
		ZIndex = 7,
	})
	corner(stamp, 3)
	stroke(stamp, RED, 3)

	if entry then
		drawShamePortrait(stage, entry)
		mk("TextLabel", card, {
			Position = UDim2.fromOffset(10, 175),
			Size = UDim2.new(1, -84, 0, 24),
			BackgroundTransparency = 1,
			Text = shortName(entry.name),
			TextColor3 = INK,
			Font = Enum.Font.GothamBlack,
			TextSize = 20,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		mk("TextLabel", card, {
			Position = UDim2.fromOffset(10, 199),
			Size = UDim2.new(1, -84, 0, 20),
			BackgroundTransparency = 1,
			Text = entry.style,
			TextColor3 = C(102, 74, 58),
			Font = Enum.Font.GothamBold,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		local score = mk("TextLabel", card, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0, 198),
			Size = UDim2.fromOffset(64, 34),
			BackgroundColor3 = RED,
			Text = string.format("%d%%", math.round(entry.total)),
			TextColor3 = WHITE,
			Font = Enum.Font.GothamBlack,
			TextSize = 21,
		})
		corner(score, 6)
		stroke(score, INK, 2)
	else
		mk("TextLabel", stage, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.52),
			Size = UDim2.fromOffset(58, 58),
			BackgroundTransparency = 1,
			Text = "?!",
			TextColor3 = RED,
			Font = Enum.Font.GothamBlack,
			TextScaled = true,
		})
		mk("TextLabel", card, {
			Position = UDim2.fromOffset(6, 176),
			Size = UDim2.new(1, -12, 0, 26),
			BackgroundTransparency = 1,
			Text = "NO DISASTERS... YET",
			TextColor3 = RED_DARK,
			Font = Enum.Font.GothamBlack,
			TextSize = 15,
		})
		mk("TextLabel", card, {
			Position = UDim2.fromOffset(6, 202),
			Size = UDim2.new(1, -12, 0, 18),
			BackgroundTransparency = 1,
			Text = "1-STAR HALL OF INFAMY",
			TextColor3 = C(102, 74, 58),
			Font = Enum.Font.GothamBold,
			TextSize = 11,
		})
	end
end

local function ensureBoard()
	if model and model.Parent and surface and surface.Parent then
		return
	end
	if model then
		model:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = "CoverWall"
	local board = mk("Part", m, {
		Name = "Board",
		Anchored = true,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
		Size = BOARD_SIZE,
		CFrame = BOARD_CF,
		Color = C(38, 28, 24),
		Material = Enum.Material.SmoothPlastic,
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
	})
	local gui = mk("SurfaceGui", board, {
		Name = "Covers",
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(512, 256),
		AlwaysOnTop = false,
		LightInfluence = 0,
		ClipsDescendants = true,
	})
	m.Parent = workspace
	model, surface, lastKey = m, gui, nil
end

function CoverWall.show(covers: any)
	ensureBoard()
	local key = Rules.key(covers)
	if key == lastKey then
		return
	end
	lastKey = key
	local gui = surface :: SurfaceGui
	gui:ClearAllChildren()

	local bg = mk("Frame", gui, {
		Size = UDim2.fromOffset(512, 256),
		BackgroundColor3 = C(46, 34, 28),
		BorderSizePixel = 0,
	})
	local clean = Rules.clean(covers)
	buildFameCard(bg, clean and clean.fame)
	buildShameCard(bg, clean and clean.shame)
end

function CoverWall.destroy()
	if model then
		model:Destroy()
		model = nil
	end
	surface = nil
	lastKey = nil
end

return CoverWall
