-- Loading: the first thing a player sees, on a join and after a teleport alike, until the title behind it is whole.
-- It runs before anything else is here, so it requires nothing but its pictures: colours and fonts are client/Ui's, written out again.
-- The player's attribute "Boot" (client/Boot) says how far the game is, "Skippable" that the title works already;
-- "Loading" is set while this covers it.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local LONGEST = 90 -- seconds until it goes whatever happens
local LOADED_LONGEST = 45 -- the same, counted from when Roblox has sent everything
local TIP = 4.5 -- seconds each
local WIDE, HIGH = 800, 450 -- design px of what is on it

local rgb = Color3.fromRGB
local INK, PAPER, TEAL, GLOVE, STAR = rgb(42, 33, 64), rgb(247, 244, 236), rgb(22, 135, 124), rgb(154, 123, 255), rgb(255, 200, 61)
local RED, BLUE, WHITE = rgb(214, 82, 82), rgb(74, 100, 200), rgb(255, 255, 255)
local COMIC = Font.fromEnum(Enum.Font.LuckiestGuy)
local KEY = Font.fromEnum(Enum.Font.BuilderSansExtraBold)
local BODY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold)

-- What is being waited for: its words, and how full the bar is meanwhile.
local STAGES = {
	{ "Looking for the keys...", 0.08 }, -- Roblox sends the game
	{ "Waking up the stylists...", 0.25 }, -- its scripts start
	{ "Finding your salon...", 0.45 }, -- the save
	{ "Putting up the walls...", 0.62 }, -- the room and the street
	{ "Seating the customers...", 0.82 }, -- the pictures, the line outside
	{ "We're open!", 1 },
}
local TIPS = {
	"Hair grows back. Reviews don't.",
	"Ears are not part of the haircut.",
	"A crooked fringe is just modern art.",
	"Floppy hands are a feature.",
	"Never sneeze while holding the clippers.",
	"If the customer squeaks, stop cutting.",
	"The customer is always right. The haircut leans left.",
	"Nobody has ever asked for a bigger pimple.",
}

local player = Players.LocalPlayer
local calm = GuiService.ReducedMotionEnabled

local function new(class: string, parent: Instance, props): any
	local o: any = Instance.new(class)
	for k, v in props do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function frame(parent: Instance, props): Frame
	props.BorderSizePixel = 0
	return new("Frame", parent, props)
end
local function text(parent: Instance, props): TextLabel
	props.BackgroundTransparency = 1
	return new("TextLabel", parent, props)
end
local function round(parent: Instance, radius: number)
	new("UICorner", parent, { CornerRadius = UDim.new(0, radius) })
end
local function edge(parent: Instance, thick: number)
	new("UIStroke", parent, { Thickness = thick, Color = INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

-- Light, shade and patterns: one frame each, whatever they cover. keys = { at, transparency } pairs.
local function shade(parent: Instance, color: Color3, keys: { { number } }, turn: number, props): any
	local o = frame(parent, props)
	o.BackgroundColor3 = color
	local seq = {}
	for i, k in keys do
		seq[i] = NumberSequenceKeypoint.new(k[1], k[2])
	end
	return new("UIGradient", o, { Rotation = turn, TileMode = Enum.GradientTileMode.Repeat, Transparency = NumberSequence.new(seq) })
end
local function glow(parent: Instance, color: Color3, keys: { { number } }, props)
	local g = shade(parent, color, keys, 0, props)
	g.Type, g.TileMode = Enum.GradientType.Elliptical, Enum.GradientTileMode.Clamp
end
local function ramp(parent: Instance, from: Color3, to: Color3, turn: number?)
	new("UIGradient", parent, { Rotation = turn or 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, from), ColorSequenceKeypoint.new(1, to) }) })
end
local FULL = UDim2.fromScale(1, 1)
local BLACK = rgb(22, 14, 34)

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "LoadingScreen", false, 100 -- (Ui's tips are the highest of ours, at 60)
gui.ScreenInsets, gui.ZIndexBehavior = Enum.ScreenInsets.None, Enum.ZIndexBehavior.Sibling
local back = frame(gui, { Name = "Back", Size = FULL, BackgroundColor3 = rgb(222, 200, 156), Active = true }) -- (no press gets through to the title)

-- the shop's wall, as on the title: papered above, glazed tiles below. A pattern repeats every so many design px (fit)
local patterns = {} -- { gradient, its frame, design px, "X" | "Y" }
local wall = frame(back, { Name = "Wall", Size = FULL, BackgroundTransparency = 1 })
local TILED = 0.57 -- of the height
local paper = shade(wall, rgb(150, 104, 62), { { 0, 0.78 }, { 0.46, 0.78 }, { 0.47, 0.4 }, { 0.5, 0.96 }, { 0.96, 0.96 }, { 0.97, 0.4 }, { 1, 0.78 } }, 0, { Size = UDim2.fromScale(1, TILED) })
table.insert(patterns, { paper, paper.Parent, 64, "X" })
local tiles = frame(wall, { Name = "Tiles", Position = UDim2.fromScale(0, TILED), Size = UDim2.fromScale(1, 1 - TILED), BackgroundColor3 = TEAL })
local BEVEL = { { 0, 0.1 }, { 0.035, 0.1 }, { 0.045, 1 }, { 0.86, 1 }, { 0.97, 0.62 }, { 0.975, 0.1 }, { 1, 0.1 } } -- the joint, and the shade before it
local GLAZE = { { 0, 1 }, { 0.04, 1 }, { 0.045, 0.45 }, { 0.1, 0.72 }, { 0.3, 0.95 }, { 1, 1 } } -- light on the edge behind it
for _, way in { "X", "Y" } do
	for _, coat in { { WHITE, GLAZE }, { rgb(9, 62, 62), BEVEL } } do
		local g = shade(tiles, coat[1], coat[2], if way == "X" then 0 else 90, { Size = FULL })
		table.insert(patterns, { g, tiles, 54, way })
	end
end
shade(tiles, WHITE, { { 0, 1 }, { 0.3, 1 }, { 0.36, 0.86 }, { 0.48, 0.84 }, { 0.54, 1 }, { 0.6, 0.9 }, { 0.64, 1 }, { 1, 1 } }, 24, { Size = FULL }) -- a window's reflection
shade(tiles, BLACK, { { 0, 0.45 }, { 0.16, 0.9 }, { 0.5, 1 }, { 1, 0.45 } }, 90, { Size = FULL })
shade(tiles, BLACK, { { 0, 0.45 }, { 1, 1 } }, 90, { Size = UDim2.fromScale(1, 0.12) }) -- under the rail
local rail = frame(wall, { Name = "Rail", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, TILED), BackgroundColor3 = WHITE })
edge(rail, 2)
ramp(rail, rgb(176, 108, 66), rgb(112, 62, 42))
frame(rail, { Size = UDim2.fromScale(1, 0.36), BackgroundColor3 = rgb(222, 158, 104) }) -- its top, where things stand
glow(wall, rgb(255, 236, 178), { { 0, 0.35 }, { 0.45, 0.68 }, { 1, 1 } }, { Position = UDim2.fromScale(0.08, -0.3), Size = UDim2.fromScale(0.84, 1.3) }) -- the lamps
glow(wall, BLACK, { { 0, 1 }, { 0.55, 1 }, { 1, 0.42 } }, { Position = UDim2.fromScale(-0.2, -0.2), Size = UDim2.fromScale(1.4, 1.4) }) -- and the corners they do not reach

local function slab(parent: Instance, x: number, y: number, w: number, h: number, color: Color3, turn: number?, plain: boolean?): Frame -- x, y = its middle
	local o = frame(parent, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Rotation = turn or 0, BackgroundColor3 = color })
	round(o, math.min(w, h) / 2)
	if not plain then
		ramp(o, WHITE, rgb(150, 140, 170))
		new("UIStroke", o, { Thickness = 2.5, Color = INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	end
	return o
end

-- The tools of the trade in the game's own drawings (LoadingArt), left and right of the mirror: what stands on the rail and
-- what hangs from the pegs under it. spot = how far in from the screen's edge, 1 = the mirror; tall = of the height there is;
-- grip = where in the picture the hook holds it, or its foot stands.
local things = {}
local shelf = frame(back, { Name = "Shelf", Size = FULL, BackgroundTransparency = 1 })
local function thing(name: string, side: number, spot: number, tall: number, grip: Vector2)
	local o = frame(shelf, { Name = name, Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1 }) -- (no size: it swings about its hook)
	local pics = {}
	for i, at in { Vector2.new(9, 8), Vector2.zero } do -- its shadow on the wall first
		pics[i] = new("ImageLabel", o, { AnchorPoint = grip, Position = UDim2.fromOffset(at.X, if grip.Y > 0.5 then 0 else at.Y), BackgroundTransparency = 1, ImageColor3 = if i == 1 then BLACK else WHITE, ImageTransparency = if i == 1 then 0.7 else 0 })
	end
	table.insert(things, { name = name, o = o, zoom = new("UIScale", o, {}), pics = pics, side = side, spot = spot, tall = tall, stands = grip.Y > 0.5, wide = 0 })
	if grip.Y < 0.5 then
		slab(o, 0, 0, 9, 9, STAR)
	end
end
thing("foam", 0, 0.27, 0.82, Vector2.new(0.5, 1))
thing("spray", 0, 0.74, 1, Vector2.new(0.5, 1))
thing("towel", 1, 0.46, 0.76, Vector2.new(0.5, 1))
thing("safetyscissors", 0, 0.38, 0.84, Vector2.new(0.26, 0.15))
thing("hairbrush", 1, 0.7, 1, Vector2.new(0.46, 0.06))

-- the shop's awning: its shadow on the wall, then the cloth, gathered between the ribs
local awning = {}
for _, dark in { true, false } do
	for i = 0, 11 do
		local flap = frame(back, { Name = "Flap", BackgroundColor3 = if dark then BLACK elseif i % 2 == 0 then RED else PAPER, BackgroundTransparency = if dark then 0.62 else 0 })
		round(flap, 24)
		table.insert(awning, { flap, i, dark })
		if not dark then
			ramp(flap, rgb(150, 140, 160), WHITE)
			shade(flap, BLACK, { { 0, 0.68 }, { 0.2, 1 }, { 0.8, 1 }, { 1, 0.68 } }, 0, { Size = UDim2.new(1, 0, 1, -22) })
		end
	end
end
local hem = shade(back, BLACK, { { 0, 1 }, { 1, 0.7 } }, 90, { Name = "Hem" }).Parent -- where the cloth folds over

local canvas = frame(back, { Name = "Canvas", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(WIDE, HIGH), BackgroundTransparency = 1 })
local zoom = new("UIScale", canvas, {})

-- the stylist's mirror, its bulbs lit one after the other
local bulbs = {}
glow(canvas, BLACK, { { 0, 0.3 }, { 0.7, 0.55 }, { 1, 1 } }, { Position = UDim2.fromOffset(96, 8), Size = UDim2.fromOffset(620, 250) })
local mirror = frame(canvas, { Name = "Mirror", Position = UDim2.fromOffset(128, 14), Size = UDim2.fromOffset(544, 212), BackgroundColor3 = WHITE })
round(mirror, 26)
edge(mirror, 4)
ramp(mirror, rgb(214, 144, 88), rgb(122, 70, 46))
local glass = frame(mirror, { Position = UDim2.fromOffset(22, 22), Size = UDim2.new(1, -44, 1, -44), BackgroundColor3 = WHITE })
round(glass, 12)
edge(glass, 3)
ramp(glass, rgb(206, 236, 244), rgb(118, 168, 190))
local shine = shade(glass, WHITE, { { 0, 1 }, { 0.2, 1 }, { 0.21, 0.55 }, { 0.36, 0.7 }, { 0.37, 1 }, { 0.42, 1 }, { 0.43, 0.65 }, { 0.48, 0.75 }, { 0.49, 1 }, { 1, 1 } }, 28, { Size = FULL })
round(shine.Parent, 12)
round(shade(glass, BLACK, { { 0, 0.5 }, { 0.14, 1 }, { 1, 1 } }, 90, { Size = FULL }).Parent, 12)
local function bulb(x: number, y: number)
	glow(mirror, rgb(255, 226, 140), { { 0, 0.25 }, { 0.5, 0.6 }, { 1, 1 } }, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(36, 36) })
	local o = slab(mirror, x, y, 13, 13, WHITE, 0, true)
	new("UIStroke", o, { Thickness = 2, Color = rgb(96, 54, 38), ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	table.insert(bulbs, o)
end
for i = 0, 8 do bulb(24 + i * 62, 11) end
for i = 1, 2 do bulb(533, 11 + i * 63) end
for i = 8, 0, -1 do bulb(24 + i * 62, 201) end
for i = 2, 1, -1 do bulb(11, 11 + i * 63) end

local letters = {}
local function word(name: string, y: number, size: number, color: Color3)
	for _, dark in { true, false } do
		local at = if dark then 6 else 0
		local row = frame(canvas, { Name = name, Position = UDim2.fromOffset(at * 0.6, y + at), Size = UDim2.fromOffset(WIDE, size), BackgroundTransparency = 1 })
		new("UIListLayout", row, { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 5) })
		for i = 1, #name do
			local letter = text(row, { AutoLocalize = false, LayoutOrder = i, Size = UDim2.fromOffset(0, size), AutomaticSize = Enum.AutomaticSize.X, Text = string.sub(name, i, i), FontFace = COMIC, TextSize = size, TextColor3 = if dark then INK else color, TextTransparency = if dark then 0.5 else 0 })
			new("UIStroke", letter, { Thickness = 5, Color = INK, Transparency = if dark then 0.5 else 0, LineJoinMode = Enum.LineJoinMode.Round })
			table.insert(letters, { letter, i + #name })
		end
	end
end
word("RAGDOLL", 40, 92, GLOVE)
word("SERVICE", 130, 66, STAR)

-- the barber's pole, lying down in its glass between two chrome caps: its stripes run, and it fills up
slab(canvas, 404, 272, 580, 34, BLACK, 0, true).BackgroundTransparency = 0.65
local pole = frame(canvas, { Name = "Pole", Position = UDim2.fromOffset(140, 246), Size = UDim2.fromOffset(520, 34), BackgroundColor3 = INK })
round(pole, 17)
edge(pole, 4)
local stripes = {}
for i, color in { WHITE, RED, WHITE, BLUE } do
	table.insert(stripes, ColorSequenceKeypoint.new(if i == 1 then 0 else (i - 1) / 4 + 0.001, color))
	table.insert(stripes, ColorSequenceKeypoint.new(i / 4, color))
end
local fill = new("CanvasGroup", pole, { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundTransparency = 1, BorderSizePixel = 0 }) -- (a plain Frame would not clip to its round end)
round(fill, 17)
local paint = frame(fill, { Name = "Stripes", Size = UDim2.fromOffset(520, 34), BackgroundColor3 = WHITE }) -- as long as the pole: they do not stretch as it fills
local run = new("UIGradient", paint, { Color = ColorSequence.new(stripes), Rotation = 30, Scale = 0.6, TileMode = Enum.GradientTileMode.Repeat })
round(shade(pole, BLACK, { { 0, 0.6 }, { 0.25, 1 }, { 0.55, 1 }, { 1, 0.35 } }, 90, { Size = FULL }).Parent, 17) -- round, not flat
slab(pole, 260, 10, 486, 6, WHITE, 0, true).BackgroundTransparency = 0.45
for _, x in { 134, 666 } do
	local cap = frame(canvas, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, 263), Size = UDim2.fromOffset(24, 50), BackgroundColor3 = WHITE })
	round(cap, 8)
	edge(cap, 3)
	new("UIGradient", cap, { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(150, 162, 180)), ColorSequenceKeypoint.new(0.22, WHITE), ColorSequenceKeypoint.new(0.5, rgb(176, 188, 204)), ColorSequenceKeypoint.new(1, rgb(92, 98, 122)) }) })
end

local status = text(canvas, { Name = "Status", Position = UDim2.fromOffset(100, 298), Size = UDim2.fromOffset(600, 32), Text = "", FontFace = KEY, TextSize = 24, TextColor3 = PAPER })
new("UIStroke", status, { Thickness = 3, Color = INK, LineJoinMode = Enum.LineJoinMode.Round })
local under = frame(canvas, { Position = UDim2.fromOffset(136, 356), Size = UDim2.fromOffset(540, 78), BackgroundColor3 = BLACK, BackgroundTransparency = 0.6, Rotation = 0.6 }) -- (its far corner lifts off the wall)
round(under, 8)
local card = frame(canvas, { Name = "Tip", Position = UDim2.fromOffset(130, 346), Size = UDim2.fromOffset(540, 78), BackgroundColor3 = PAPER, Rotation = -1 })
round(card, 6)
edge(card, 3)
ramp(card, WHITE, rgb(222, 214, 200), 70)
local tape = frame(card, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(92, 20), BackgroundColor3 = rgb(255, 240, 168), BackgroundTransparency = 0.2, Rotation = 2 })
shade(tape, WHITE, { { 0, 0.4 }, { 0.5, 1 }, { 1, 0.6 } }, 90, { Size = FULL })
local tip = text(card, { Position = UDim2.fromOffset(18, 8), Size = UDim2.new(1, -36, 1, -12), Text = "", TextWrapped = true, FontFace = BODY, TextSize = 24, TextColor3 = INK }) -- (room for two lines: translations are longer)

-- SKIP, once the title can be used (client/Boot). In a screen of its own: that one keeps clear of notches.
local corner = Instance.new("ScreenGui")
corner.Name, corner.ResetOnSpawn, corner.DisplayOrder, corner.Enabled = "LoadingSkip", false, 101, false
corner.ScreenInsets, corner.ZIndexBehavior = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling
local skip = new("TextButton", corner, { Name = "Skip", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -14), Size = UDim2.fromOffset(104, 46), BackgroundColor3 = rgb(111, 82, 217), BorderSizePixel = 0, Text = "", AutoButtonColor = false, Selectable = false })
round(skip, 14)
edge(skip, 3)
local face = frame(skip, { Size = UDim2.new(1, 0, 1, -5), BackgroundColor3 = GLOVE })
round(face, 14)
shade(face, WHITE, { { 0, 0.45 }, { 0.4, 1 }, { 1, 1 } }, 90, { Size = UDim2.new(1, -12, 1, 0), Position = UDim2.fromOffset(6, 0) })
local skipWord = text(face, { Name = "Label", Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -12, 1, 0), Text = "SKIP", FontFace = KEY, TextScaled = true, TextColor3 = PAPER })
new("UITextSizeConstraint", skipWord, { MaxTextSize = 22 })
new("UIStroke", skipWord, { Thickness = 2, Color = INK, LineJoinMode = Enum.LineJoinMode.Round })
local cap = text(skip, { Name = "Cap", AutoLocalize = false, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0, -10, 0.5, -2), Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, FontFace = KEY, TextSize = 16, TextColor3 = INK, Text = "" })
cap.BackgroundTransparency, cap.BackgroundColor3 = 0, PAPER
new("UIPadding", cap, { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) })
round(cap, 6)
edge(cap, 2)
local function hint() -- which key does the same
	local with = UserInputService.PreferredInput
	cap.Visible = with ~= Enum.PreferredInput.Touch
	cap.Text = if with == Enum.PreferredInput.Gamepad then "A" else "ENTER"
end

local function swing(t: number)
	for i, a in things do
		if not a.stands then
			a.o.Rotation = 2.2 * math.sin(t * 1.5 + i * 2)
		end
	end
end
local function fit()
	local size, top = gui.AbsoluteSize, GuiService:GetGuiInset().Y
	local k = math.max(0.1, math.min(size.X / WIDE, (size.Y - top) / HIGH)) -- under Roblox's own buttons; far from any notch
	zoom.Scale = k
	canvas.Position = UDim2.new(0.5, 0, 0.5, top / 2)
	for _, p in patterns do
		local long = if p[4] == "X" then size.X else size.Y * p[2].Size.Y.Scale
		p[1].Scale = math.clamp(p[3] * k / math.max(long, 1), 0.001, 1)
	end
	rail.Size = UDim2.new(1, 0, 0, 20 * k)
	local room = size.X / k / 2 - 278 -- beside the mirror and the pole, in design px, as everything below
	local mid = size.Y / k * TILED
	for _, a in things do
		local tall = a.tall * (if a.stands then math.min(120, room * 0.66) else math.min(140, room * 0.92, size.Y / k - mid - 16 - (if a.side == 1 and a.spot * room * k < 150 then 74 / k else 14))) -- (SKIP is on the right)
		a.o.Visible = a.wide > 0 and tall > 60
		a.zoom.Scale = k
		a.o.Position = UDim2.new(a.side, (1 - 2 * a.side) * a.spot * room * k, TILED, (if a.stands then -5 else 14 + a.pics[1].AnchorPoint.Y * tall) * k)
		for _, pic in a.pics do
			pic.Size = UDim2.fromOffset(tall * a.wide, tall)
		end
	end
	local low = math.max(size.Y * 0.09, top + 6 * k)
	for _, a in awning do
		a[1].Position = UDim2.new(a[2] / 12, 0, 0, if a[3] then -30 + 12 * k else -30)
		a[1].Size = UDim2.new(1 / 12, 1, 0, low + 30)
	end
	hem.Size, hem.Position = UDim2.new(1, 0, 0, 10 * k), UDim2.fromOffset(0, low - 24 - 10 * k)
end

player:SetAttribute("Loading", true)
gui.Parent = player:WaitForChild("PlayerGui")
corner.Parent = gui.Parent
fit()
hint()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(hint)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(fit)
ReplicatedFirst:RemoveDefaultLoadingScreen()
-- The pictures, one a frame (as client/HudArt makes them); the wall does without what cannot be made.
local images = {}
task.spawn(function()
	local module = script:WaitForChild("LoadingArt", 20)
	local art = if module then require(module) :: any else {}
	for _, a in things do
		local d = art[a.name]
		if not d or not gui.Parent then
			continue
		end
		local ok, why = pcall(function()
			local raw = EncodingService:DecompressBuffer(EncodingService:Base64Decode(buffer.fromstring(d.data)), Enum.CompressionAlgorithm.Zstd)
			local out = buffer.create(d.w * d.h * 4)
			for i = 0, d.w * d.h - 1 do
				buffer.writeu32(out, i * 4, buffer.readu32(raw, buffer.readu8(raw, 256 + i) * 4))
			end
			local image = assert(AssetService:CreateEditableImage({ Size = Vector2.new(d.w, d.h) }), "no image memory")
			table.insert(images, image)
			image:WritePixelsBuffer(Vector2.zero, image.Size, out)
			for _, pic in a.pics do
				pic.ImageContent = Content.fromObject(image)
			end
			a.wide = d.w / d.h
			fit()
		end)
		if not ok then
			warn("[Loading]", a.name, why)
		end
		task.wait()
	end
end)
local chat = false -- the chat window is Roblox's own and would lie on top
pcall(function()
	chat = StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.Chat)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
end)

local start = os.clock()
local deadline = start + LONGEST
local loaded = false
local stage, shownTip = 0, 0
local first = math.random(#TIPS)
local step: RBXScriptConnection

local leaving = false
local pressed: InputObject? = nil -- the key that skipped

local function fade(o: Instance, secs: number)
	local goal = if o:IsA("TextLabel") then { TextTransparency = 1, BackgroundTransparency = 1 } elseif o:IsA("ImageLabel") then { ImageTransparency = 1 } elseif o:IsA("UIStroke") then { Transparency = 1 } elseif o:IsA("GuiObject") then { BackgroundTransparency = 1 } else nil
	if goal then
		TweenService:Create(o, TweenInfo.new(secs), goal):Play()
	end
end
-- The screen takes every press until it is gone, and the title no key until the one that skipped is up again (HUD's chooseSave).
local function leave()
	leaving = true
	for _, screen in { gui, corner } do
		for _, o in screen:GetDescendants() do
			fade(o, if o == back or o:IsDescendantOf(wall) then 0.6 else 0.3)
		end
	end
	task.delay(0.65, function()
		step:Disconnect()
		gui:Destroy()
		corner:Destroy()
		for _, image in images do
			image:Destroy()
		end
		if chat then
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Chat, true)
		end
		local since = os.clock()
		while pressed and pressed.UserInputState ~= Enum.UserInputState.End and os.clock() - since < 5 do -- (its end can get lost)
			task.wait()
		end
		task.wait() -- (whoever hears of that same release after us)
		player:SetAttribute("Loading", nil)
	end)
end
local function skipNow(input: InputObject?)
	if corner.Enabled and not leaving then
		pressed = input
		leave()
	end
end
skip.Activated:Connect(function()
	skipNow()
end)
local keys
keys = UserInputService.InputBegan:Connect(function(input) -- (heard by us or not: the title has its own key selected behind this)
	local key = input.KeyCode
	if key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter or key == Enum.KeyCode.ButtonA then
		skipNow(input)
	end
	if leaving then
		keys:Disconnect()
	end
end)

local lit = -1
step = RunService.PreRender:Connect(function()
	local now = os.clock()
	if not calm then
		swing(now - start)
		run.Offset = Vector2.new((now - start) * 0.12, 0)
		for _, l in letters do
			l[1].Rotation = 3 * math.sin(now * 2.4 - l[2] * 0.75)
		end
		local on = math.floor((now - start) * 5)
		if on ~= lit then
			lit = on
			for i, o in bulbs do
				o.BackgroundColor3 = if (i - on) % 4 == 0 then WHITE else rgb(255, 206, 112)
			end
		end
	end
	if leaving then
		return
	end
	if not loaded and game:IsLoaded() then
		loaded, deadline = true, math.min(deadline, now + LOADED_LONGEST)
	end
	local at = math.max(player:GetAttribute("Boot") or 0, if not loaded then 1 elseif workspace:FindFirstChild("Salon") then 3 else 2)
	if at > stage then
		stage = at
		status.Text = STAGES[stage][1]
		TweenService:Create(fill, TweenInfo.new(if calm then 0 else 0.35), { Size = UDim2.fromScale(STAGES[stage][2], 1) }):Play()
	end
	local n = (first + math.floor((now - start) / TIP)) % #TIPS + 1
	if n ~= shownTip then
		shownTip, tip.Text = n, TIPS[n]
	end
	if stage == #STAGES or now >= deadline then
		if stage < #STAGES then
			warn("[Loading] gave up waiting at:", STAGES[stage][1])
		end
		leave()
	elseif player:GetAttribute("Skippable") then
		corner.Enabled = true
	end
end)
