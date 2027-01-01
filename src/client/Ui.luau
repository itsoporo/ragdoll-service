-- Ui: the "Paper & Rubber" kit (design/ui/UI_SPEC.md). Colour tokens, type faces and the building blocks every HUD
-- screen uses: paper cards with hard shadows, rubber keys, keycaps, bar glyphs, comb meters, candles, starbursts.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Patience = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Patience"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Ui = {}

-- AutoLocalize handles ordinary labels. Format only on the viewing client, before
-- measuring/paging text or inserting identifiers. Never wait for the cloud on a UI path.
local localization = game:GetService("LocalizationService")
local translator
task.spawn(function()
	local ok, result = pcall(function()
		return localization:GetTranslatorForPlayerAsync(Players.LocalPlayer)
	end)
	if ok then
		translator = result
	end
end)

function Ui.translate(source: string): string
	if source == "" or source == "Floppy Grand Spa" then return source end
	if translator then
		local ok, text = pcall(translator.Translate, translator, game, source)
		if ok then return text end
	end
	return source
end

-- English format strings keep the UI usable offline and before the keyed CSV is imported.
function Ui.format(key: string, fallback: string, ...): string
	if translator then
		local ok, text = pcall(translator.FormatByKey, translator, "Salon." .. key, { ... })
		if ok then return text end
	end
	return string.format(fallback, ...)
end

-- A generated greeting may join several independently chosen sentences.
-- Prefer a translation of the complete line, then reuse the individual sources.
function Ui.dialogue(source: string): string
	local whole = Ui.translate(source)
	if not translator or whole ~= source or string.sub(translator.LocaleId, 1, 2) == "en" then return whole end
	local parts = {}
	for sentence in string.gmatch(source, "%S[^.!?]*[.!?]*") do
		table.insert(parts, Ui.translate(sentence))
	end
	return if #parts > 1 then table.concat(parts, " ") else whole
end

local rgb = Color3.fromRGB

Ui.C = {
	ink = rgb(42, 33, 64), paper = rgb(247, 244, 236), paper2 = rgb(233, 225, 204), wax = rgb(255, 248, 230),
	muted = rgb(107, 98, 128), glove = rgb(154, 123, 255), gloveHi = rgb(187, 166, 255), gloveLo = rgb(111, 82, 217),
	cuff = rgb(255, 122, 89), cuffLo = rgb(217, 87, 58), teal = rgb(35, 181, 166), tealLo = rgb(22, 135, 124),
	navy = rgb(74, 90, 140), note = rgb(255, 240, 168), sore = rgb(255, 111, 111), stamp = rgb(217, 87, 107),
	steel = rgb(201, 210, 220), glass = rgb(191, 232, 255), star = rgb(255, 200, 61), white = rgb(255, 255, 255),
	starInk = rgb(201, 138, 0), dim = rgb(140, 134, 166), quote = rgb(74, 64, 96), pink = rgb(242, 159, 192),
}
local C = Ui.C
-- One colour per cutting level (Config.GUARDS): its card, and the hair that glows while it is picked.
Ui.GUARD = { rgb(247, 244, 236), rgb(155, 224, 74), rgb(255, 122, 89), rgb(240, 85, 155), rgb(76, 125, 240) }

-- The customer's timer (Shared.Patience), wherever it is drawn.
Ui.ZONE = { green = rgb(84, 196, 92), yellow = C.star, red = rgb(236, 76, 84) }

Ui.F = {
	print = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold),
	pen = Font.fromEnum(Enum.Font.PatrickHand), -- 24 px and up: below that its thin lines blur into the paper
	body = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold), -- everything smaller you have to read
	marker = Font.fromEnum(Enum.Font.PermanentMarker),
	till = Font.fromEnum(Enum.Font.SpecialElite),
	rubber = Font.new("rbxasset://fonts/families/BuilderExtended.json", Enum.FontWeight.Bold),
	key = Font.fromEnum(Enum.Font.BuilderSansExtraBold),
	mast = Font.new("rbxasset://fonts/families/AccanthisADFStd.json"),
	comic = Font.fromEnum(Enum.Font.LuckiestGuy), -- the few big words and numbers on drawn things, always with Ui.outline
	gloss = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic),
}

Ui.BACK = Enum.EasingStyle.Back
Ui.QUAD = Enum.EasingStyle.Quad
Ui.LIN = Enum.EasingStyle.Linear
Ui.SINE = Enum.EasingStyle.Sine
Ui.OUT = Enum.EasingDirection.Out
Ui.IN = Enum.EasingDirection.In

function Ui.new(class: string, props, children: { Instance }?): any
	local o: any = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then
			o[k] = v
		end
	end
	for _, c in children or {} do
		c.Parent = o
	end
	if props.Parent then
		o.Parent = props.Parent
	end
	return o
end

function Ui.corner(r: any)
	return Ui.new("UICorner", { CornerRadius = if typeof(r) == "UDim" then r else UDim.new(0, r or 4) })
end

function Ui.stroke(t: number?, color: Color3?, transparency: number?)
	return Ui.new("UIStroke", {
		Thickness = t or 3, Color = color or C.ink, Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Round,
	})
end

-- Text outline (Contextual stroke on a TextLabel).
function Ui.outline(t: number?, color: Color3?)
	return Ui.new("UIStroke", { Thickness = t or 2, Color = color or C.ink, LineJoinMode = Enum.LineJoinMode.Round })
end

function Ui.pad(l: number, t: number?, r: number?, b: number?)
	return Ui.new("UIPadding", {
		PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, t or l), PaddingRight = UDim.new(0, r or l), PaddingBottom = UDim.new(0, b or t or l),
	})
end

function Ui.list(padding: number?, horizontal: boolean?, align: any?)
	return Ui.new("UIListLayout", {
		Padding = UDim.new(0, padding or 0), SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		VerticalAlignment = if horizontal then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
	})
end

-- Smallest text size in design px: the HUD sets it so that no label lands under about 14 real pixels.
Ui.floor = 14
Ui.playFloor = 14 -- opt in for instructions on the separately scaled in-play HUD

-- TextLabel with the kit's defaults (transparent, ink, BODY; PEN is asked for by name).
function Ui.text(props, children: { Instance }?)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.FontFace = props.FontFace or Ui.F.body
	props.TextColor3 = props.TextColor3 or C.ink
	props.TextSize = math.max(props.TextSize or 18, Ui.floor)
	props.BorderSizePixel = 0
	local label = Ui.new("TextLabel", props, children)
	return Ui.fitTranslation(label, props)
end

-- Leave auto-sized copy free to grow. Fixed plates can wrap and shrink when
-- translated, preserving the original type size as the ceiling.
function Ui.fitTranslation(label, props)
	local locale = if translator then translator.LocaleId else Players.LocalPlayer.LocaleId or localization.RobloxLocaleId
	if locale and string.sub(locale, 1, 2) ~= "en" and props.Size and not props.AutomaticSize and not props.TextScaled then
		return Ui.fitLabel(label)
	end
	return label
end

-- Fit a variable name or amount into a fixed plate without enlarging short labels.
function Ui.fitLabel(label: TextLabel)
	label.TextTruncate = Enum.TextTruncate.None
	label.TextScaled = true
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint") or Ui.new("UITextSizeConstraint", { Parent = label })
	limit.MaxTextSize = math.ceil(label.TextSize)
	return label
end

function Ui.frame(props, children: { Instance }?)
	props.BorderSizePixel = 0
	if props.BackgroundColor3 == nil and props.BackgroundTransparency == nil then
		props.BackgroundTransparency = 1
	end
	return Ui.new("Frame", props, children)
end

function Ui.circle(parent: Instance, size: number, color: Color3, pos: UDim2, strokeT: number?, z: number?)
	return Ui.frame({
		Parent = parent, Size = UDim2.fromOffset(size, size), Position = pos, AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = color, ZIndex = z or 1,
	}, { Ui.corner(UDim.new(0.5, 0)), if strokeT and strokeT > 0 then Ui.stroke(strokeT) else nil :: any })
end

function Ui.tw(obj: Instance, t: number, goal, style: any?, dir: any?): Tween
	local tween = TweenService:Create(obj, TweenInfo.new(t, style or Ui.QUAD, dir or Ui.OUT), goal)
	tween:Play()
	return tween
end

-- Drive fn(alpha) over t seconds with an easing curve (for counters and MaxVisibleGraphemes).
function Ui.run(t: number, style: any, dir: any, fn: (number) -> ())
	local t0 = os.clock()
	task.spawn(function()
		while true do
			local a = if t <= 0 then 1 else math.min(1, (os.clock() - t0) / t)
			fn(TweenService:GetValue(a, style, dir))
			if a >= 1 then
				break
			end
			RunService.Heartbeat:Wait()
		end
	end)
end

function Ui.scaleOf(obj: Instance): UIScale
	return obj:FindFirstChildOfClass("UIScale") or Ui.new("UIScale", { Parent = obj })
end

-- Springs up to its own size, a little too far on the way. It can be pressed from the first frame. from = where it starts (of that size).
function Ui.pop(obj: Instance, from: number?, wait: number?)
	if GuiService.ReducedMotionEnabled then
		return
	end
	-- (out of its middle, unless a list or its own size places it)
	if obj:IsA("GuiObject") and obj.AnchorPoint == Vector2.zero and obj.AutomaticSize == Enum.AutomaticSize.None and not obj.Parent:FindFirstChildOfClass("UIListLayout") then
		local size = obj.Size
		obj.AnchorPoint = Vector2.new(0.5, 0.5)
		obj.Position += UDim2.new(size.X.Scale / 2, size.X.Offset / 2, size.Y.Scale / 2, size.Y.Offset / 2)
	end
	local scale = Ui.scaleOf(obj)
	local to = scale:GetAttribute("Rest") or scale.Scale -- (sprung again on the way: still the same size)
	scale:SetAttribute("Rest", to)
	scale.Scale = to * (from or 0.8)
	TweenService:Create(scale, TweenInfo.new(0.34, Ui.BACK, Ui.OUT, 0, false, wait or 0), { Scale = to }):Play()
end

-- The key to press next breathes for as long as it is there. (Its face: the key's own scale belongs to Ui.pop.)
function Ui.beckon(k)
	if GuiService.ReducedMotionEnabled or not k.enabled then
		return
	end
	local breath = TweenService:Create(Ui.scaleOf(k.face), TweenInfo.new(0.9, Ui.SINE, Enum.EasingDirection.InOut, -1, true, 0.5), { Scale = 1.03 })
	breath:Play()
	k.face.Destroying:Connect(function()
		breath:Cancel()
	end)
end

-- One after the other, everything in a list or a row (the first dozen; the rest is below the fold). class = only those.
function Ui.cascade(parent: Instance, from: number?, class: string?)
	local i = 0
	for _, o in parent:GetChildren() do
		if o:IsA(class or "GuiObject") and i < 12 then
			Ui.pop(o, from or 0.85, i * 0.025)
			i += 1
		end
	end
end

-- Hover: a card pops out a little and tips right, left, and straight again. over = what is hovered (it stays put), card =
-- what moves, anchored at its centre.
function Ui.lift(over: GuiObject, card: GuiObject)
	local scale, turn = Ui.scaleOf(card), 0
	over.MouseEnter:Connect(function()
		turn += 1
		local mine = turn
		Ui.tw(scale, 0.18, { Scale = 1.05 }, Ui.BACK)
		task.spawn(function()
			for _, step in { { 2.5, 0.08 }, { -2, 0.11 }, { 0, 0.12 } } do
				if turn ~= mine then
					return
				end
				Ui.tw(card, step[2], { Rotation = step[1] }, Ui.SINE)
				task.wait(step[2])
			end
		end)
	end)
	over.MouseLeave:Connect(function()
		turn += 1
		Ui.tw(scale, 0.14, { Scale = 1 })
		Ui.tw(card, 0.14, { Rotation = 0 })
	end)
end

-- UI sound budget: at most 2 UI sounds in any 100 ms (tool sounds stay in charge).
local recent = {}
function Ui.sfx(name: string, volume: number?, pitch: number?)
	local now = os.clock()
	for i = #recent, 1, -1 do
		if now - recent[i] >= 0.1 then
			table.remove(recent, i)
		end
	end
	if #recent >= 2 then
		return
	end
	table.insert(recent, now)
	Sfx.play(name, nil, volume, pitch)
end

-- A skip takes two presses close together, so that a stray one never eats a show. Ask it once per press.
function Ui.twice(): () -> boolean
	local last = -math.huge
	return function()
		local now = os.clock()
		local yes = now - last <= 0.4
		last = now
		return yes
	end
end

function Ui.band(score: number): Color3
	return if score >= 80 then C.teal elseif score >= 40 then C.star else C.sore
end

function Ui.money(n: number): string
	local s = tostring(math.floor(math.abs(n) + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (if n < 0 then "-$" else "$") .. out
end

function Ui.short(name: string?): string
	local first, last = string.match(name or "", "^(%S+)%s+(%S)")
	return if first then first .. " " .. last .. "." else (name or "")
end

----------------------------------------------------------------------------------------------------
-- Paper card: a transparent holder with a hard offset shadow (no blur) and the stroked face on top.
-- Text is only sharp on straight paper (a 1.5 degree tilt smears every letter over 4-5 times as many grey pixels), so
-- Rotation tilts a blank sheet under the face, never the face itself.
-- p: Parent, Size, Position, AnchorPoint, Rotation, Name, color, corner, stroke, shadow (px or Vector2), auto, ZIndex
function Ui.card(p)
	local auto = if p.auto then Enum.AutomaticSize.Y else Enum.AutomaticSize.None
	local holder = Ui.frame({
		Name = p.Name or "Card", Parent = p.Parent, Size = p.Size, Position = p.Position or UDim2.new(),
		AnchorPoint = p.AnchorPoint or Vector2.zero, AutomaticSize = auto, ZIndex = p.ZIndex or 1,
		Visible = p.Visible ~= false,
	})
	local r = p.corner or 4
	local sh = p.shadow or 6
	local shv = if typeof(sh) == "Vector2" then sh else Vector2.new(sh, sh)
	if shv.Magnitude > 0 then
		Ui.frame({
			Name = "Shadow", Parent = holder, Position = UDim2.fromOffset(shv.X, shv.Y), Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.ink, BackgroundTransparency = 0.65, ZIndex = 0,
		}, { Ui.corner(r) })
	end
	if (p.Rotation or 0) ~= 0 then
		Ui.frame({
			Name = "Under", Parent = holder, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
			Rotation = p.Rotation, BackgroundColor3 = (p.color or C.paper):Lerp(C.ink, 0.14), ZIndex = 1,
		}, { Ui.corner(r), Ui.stroke(p.stroke or 3) })
	end
	local face = Ui.frame({
		Name = "Face", Parent = holder, Size = if p.auto then UDim2.new(1, 0, 0, 0) else UDim2.fromScale(1, 1),
		AutomaticSize = auto, BackgroundColor3 = p.color or C.paper, ZIndex = 2,
	}, { Ui.corner(r), if (p.stroke or 3) > 0 then Ui.stroke(p.stroke or 3) else nil :: any })
	return holder, face
end

-- Scalloped tear: a row of stroked paper circles behind the bottom edge (only their lower halves show).
function Ui.scallops(holder: Instance, width: number, d: number?)
	d = d or 22
	local row = Ui.frame({
		Name = "Tear", Parent = holder, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.fromOffset(width, d), ZIndex = 1,
	}, { Ui.list(0, true, Enum.HorizontalAlignment.Center) })
	for i = 1, math.floor(width / d) do
		Ui.frame({ Parent = row, LayoutOrder = i, Size = UDim2.fromOffset(d, d), BackgroundColor3 = C.paper, ZIndex = 1 }, {
			Ui.corner(UDim.new(0.5, 0)), Ui.stroke(2),
		})
	end
	return row
end

-- Dashed border made of 14x3 dashes with 10 px gaps.
function Ui.dashed(parent: Instance, w: number, h: number, color: Color3?)
	local box = Ui.frame({ Name = "Dashes", Parent = parent, Size = UDim2.fromOffset(w, h) })
	local function run(pos, size, horizontal)
		local f = Ui.frame({ Parent = box, Position = pos, Size = size }, { Ui.list(10, horizontal) })
		for i = 1, math.floor((if horizontal then w else h) / 24) + 1 do
			Ui.frame({ Parent = f, LayoutOrder = i, Size = if horizontal then UDim2.fromOffset(14, 3) else UDim2.fromOffset(3, 14), BackgroundColor3 = color or C.ink })
		end
	end
	run(UDim2.new(), UDim2.fromOffset(w, 3), true)
	run(UDim2.fromOffset(0, h - 3), UDim2.fromOffset(w, 3), true)
	run(UDim2.new(), UDim2.fromOffset(3, h), false)
	run(UDim2.fromOffset(w - 3, 0), UDim2.fromOffset(3, h), false)
	return box
end

-- Translucent tape strip for sticky notes.
function Ui.tape(parent: Instance, w: number?)
	return Ui.frame({
		Name = "Tape", Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(w or 90, 22), Rotation = -2, BackgroundColor3 = C.white, BackgroundTransparency = 0.45, ZIndex = 8,
	})
end

----------------------------------------------------------------------------------------------------
-- Glyphs from rotated bars: "cross", "tick", "left", "right", "lines" (a page), "sliders".
function Ui.glyph(parent: Instance, kind: string, size: number, color: Color3?, pos: UDim2?, z: number?)
	local g = Ui.frame({
		Name = "Glyph", Parent = parent, Size = UDim2.fromOffset(size, size), Position = pos or UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = z or 5,
	})
	local t = math.max(3, math.floor(size * 0.17))
	local col = color or C.ink
	local function bar(x, y, len, rot)
		return Ui.frame({
			Parent = g, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.new(len, 0, 0, t),
			Rotation = rot, BackgroundColor3 = col, ZIndex = z or 5,
		}, { Ui.corner(UDim.new(0.5, 0)) })
	end
	if kind == "cross" then
		bar(0.5, 0.5, 1, 45)
		bar(0.5, 0.5, 1, -45)
	elseif kind == "tick" then
		bar(0.3, 0.62, 0.45, 45)
		bar(0.6, 0.47, 0.8, -55)
	elseif kind == "left" then
		bar(0.46, 0.34, 0.55, -40)
		bar(0.46, 0.66, 0.55, 40)
	elseif kind == "right" then
		bar(0.54, 0.34, 0.55, 40)
		bar(0.54, 0.66, 0.55, -40)
	elseif kind == "page" then
		local sheet = Ui.frame({
			Parent = g, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.72, 0.92),
			Rotation = -6, BackgroundColor3 = C.paper, ZIndex = z or 5,
		}, { Ui.corner(3), Ui.stroke(2) })
		for i = 1, 3 do
			Ui.frame({
				Parent = sheet, Position = UDim2.new(0.18, 0, 0.18 + i * 0.17, 0), Size = UDim2.new(if i == 3 then 0.4 else 0.64, 0, 0, 3),
				BackgroundColor3 = C.ink, ZIndex = (z or 5) + 1,
			}, { Ui.corner(2) })
		end
	elseif kind == "eye" then -- paper almond, ink iris, a glint
		Ui.frame({
			Parent = g, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 0.62),
			BackgroundColor3 = C.paper, ZIndex = z or 5,
		}, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(math.max(1.5, size * 0.09), col) })
		Ui.circle(g, math.floor(size * 0.44), col, UDim2.fromScale(0.5, 0.5), nil, (z or 5) + 1)
		Ui.circle(g, math.max(2, math.floor(size * 0.13)), C.paper, UDim2.fromScale(0.57, 0.42), nil, (z or 5) + 2)
	elseif kind == "sliders" then
		for i, x in { 0.68, 0.32, 0.6 } do
			local y = 0.2 + (i - 1) * 0.3
			bar(0.5, y, 0.9, 0)
			Ui.circle(g, math.floor(size * 0.3), C.paper, UDim2.fromScale(x, y), 2, (z or 5) + 1)
		end
	end
	return g
end

-- Rounded-diamond flame with a paper hot core.
function Ui.flame(parent: Instance, size: number, pos: UDim2, z: number?)
	local holder = Ui.frame({ Name = "Flame", Parent = parent, AnchorPoint = Vector2.new(0.5, 1), Position = pos, Size = UDim2.fromOffset(size, size * 1.3), ZIndex = z or 3 })
	local body = Ui.frame({
		Name = "Body", Parent = holder, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.6),
		Size = UDim2.fromOffset(size * 0.78, size * 0.78), Rotation = 45, BackgroundColor3 = C.star, ZIndex = z or 3,
	}, { Ui.corner(UDim.new(0.42, 0)), Ui.stroke(2) })
	Ui.circle(holder, math.max(3, math.floor(size * 0.3)), C.paper, UDim2.fromScale(0.5, 0.66), 0, (z or 3) + 1)
	return holder, body
end

----------------------------------------------------------------------------------------------------
-- Rubber key (every button). p: Parent, Size (offset), Position, AnchorPoint, Rotation, Name, text, textSize, font,
-- variant ("glove"|"stamp"|"paper"|"off"|"short"), round, onClick, silent, ZIndex, labelStroke
local VARIANT = {
	glove = { face = C.glove, base = C.gloveLo, gloss = C.gloveHi, label = C.ink },
	stamp = { face = C.stamp, base = rgb(158, 52, 70), gloss = rgb(236, 140, 155), label = C.paper },
	paper = { face = C.paper, base = rgb(181, 170, 142), label = C.ink },
	off = { face = rgb(201, 196, 214), base = rgb(164, 159, 181), gloss = rgb(222, 219, 232), label = rgb(109, 104, 128) },
}
VARIANT.short = VARIANT.off -- not enough cash: as grey, but it can be pressed and a pad gets to it (client/CashPrompt)

function Ui.key(p)
	local z = p.ZIndex or 3
	local btn = Ui.new("TextButton", {
		Name = p.Name or "Key", Parent = p.Parent, Size = p.Size, Position = p.Position or UDim2.new(),
		AnchorPoint = p.AnchorPoint or Vector2.zero, Rotation = p.Rotation or 0, BackgroundTransparency = 1, Text = "",
		AutoButtonColor = false, ZIndex = z, Selectable = true,
	})
	local h = p.Size.Y.Offset
	local r = if p.round then UDim.new(0.5, 0) else UDim.new(0, math.min(18, h / 2))
	local base = Ui.frame({ Name = "Base", Parent = btn, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 1, -6), BackgroundTransparency = 0, ZIndex = z }, { Ui.corner(r), Ui.stroke(3) })
	local REST = UDim2.fromScale(0.5, 0)
	local SIZE = UDim2.new(1, 0, 1, -6)
	local face = Ui.frame({ Name = "Face", Parent = btn, AnchorPoint = Vector2.new(0.5, 0), Position = REST, Size = SIZE, BackgroundTransparency = 0, ZIndex = z + 1 }, { Ui.corner(r), Ui.stroke(3) })
	local gloss = Ui.frame({
		Name = "Gloss", Parent = face, Position = UDim2.fromScale(0.12, 0.1), Size = UDim2.fromScale(0.58, 0.18),
		BackgroundTransparency = 0.15, ZIndex = z + 2,
	}, { Ui.corner(UDim.new(0.5, 0)) })
	local label = Ui.text({
		Name = "Label", Parent = face, Size = UDim2.fromScale(1, 1), AutoLocalize = p.autoLocalize, Text = p.text or "", TextSize = p.textSize or 20,
		FontFace = p.font or Ui.F.rubber, ZIndex = z + 3, TextWrapped = true,
	})
	label.Rotation = -(p.Rotation or 0) -- a fanned-out finger still has a straight label
	if p.labelStroke then
		Ui.outline(p.labelStroke).Parent = label
	end

	local k = { button = btn, face = face, label = label, base = base, enabled = true, variant = p.variant or "glove" }
	function k.set(variant: string)
		k.variant = variant
		local v = VARIANT[variant] or VARIANT.glove
		face.BackgroundColor3 = v.face
		base.BackgroundColor3 = v.base
		gloss.Visible = v.gloss ~= nil
		if v.gloss then
			gloss.BackgroundColor3 = v.gloss
		end
		if not p.labelStroke then
			label.TextColor3 = v.label
		end
		k.enabled = variant ~= "off"
		btn.Selectable = k.enabled
	end
	k.set(k.variant)
	if p.labelStroke then
		label.TextColor3 = C.paper
	end

	local hovering, down = false, false
	local HOVER = UDim2.new(0.5, 0, 0, -4)
	local function rest(t)
		Ui.tw(face, t or 0.3, { Position = if hovering then HOVER else REST, Size = SIZE }, Ui.BACK)
	end
	local function enter()
		hovering = true
		if not down then
			Ui.tw(face, 0.2, { Position = HOVER }, Ui.BACK)
		end
	end
	local function leave()
		hovering, down = false, false
		rest(0.2)
	end
	btn.MouseEnter:Connect(enter)
	btn.MouseLeave:Connect(leave)
	btn.SelectionGained:Connect(enter)
	btn.SelectionLost:Connect(leave)
	btn.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			down = true
			Ui.tw(face, 0.06, { Position = UDim2.new(0.5, 0, 0, 5), Size = UDim2.new(1.04, 0, 0.94, -6) })
		end
	end)
	btn.InputEnded:Connect(function(input)
		local t = input.UserInputType
		if (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch) and down then
			down = false
			rest()
		end
	end)
	function k.shake()
		local pos = btn.Position
		Ui.sfx("boing", 0.2)
		task.spawn(function()
			for i = 1, 6 do
				btn.Position = pos + UDim2.fromOffset(if i % 2 == 1 then 4 else -4, 0)
				task.wait(0.04)
			end
			btn.Position = pos
		end)
	end
	btn.Activated:Connect(function()
		if btn:GetAttribute("Held") then
			return -- a long press only asked what it is (Ui.tip)
		end
		if not k.enabled then
			k.shake()
			return
		end
		if not p.silent then
			Ui.sfx("grab", 0.25, 1.5)
		end
		if p.onClick then
			p.onClick()
		end
	end)
	return k
end

-- What an icon means: shown while a mouse is over it or a pad is on it, and by a long press of a finger.
-- side = "left" for something at the right edge; otherwise above it, or below where there is no room. draw(frame) adds to it.
-- Returns show(seconds), for a key that is there to be asked.
local tips: ScreenGui? = nil
local tip = nil -- {over, frame}: one at a time
local function untip(over: Instance?)
	if tip and (over == nil or tip.over == over) then
		tip.frame:Destroy()
		tip = nil
	end
end
function Ui.tip(over: GuiObject, title: string, body: string?, side: string?, draw: ((Frame) -> ())?)
	local function show(seconds: number?)
		untip()
		if not tips or not tips.Parent then
			tips = Ui.new("ScreenGui", { Name = "Tips", ResetOnSpawn = false, DisplayOrder = 60, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
		end
		local room = tips.AbsoluteSize
		-- (hopped in by its holder: a UIScale tween re-wraps self-sizing words on every frame of it)
		local hop = Ui.frame({ Name = "Hop", Parent = tips, Size = UDim2.fromScale(1, 1) })
		local f = Ui.frame({ Name = "Tip", Parent = hop, AutomaticSize = Enum.AutomaticSize.XY, BackgroundColor3 = C.wax }, { Ui.corner(12), Ui.stroke(3), Ui.pad(14, 9), Ui.list(3) })
		local wide = Vector2.new(300, math.huge)
		Ui.text({ Parent = f, LayoutOrder = 1, AutomaticSize = Enum.AutomaticSize.XY, Text = title, FontFace = Ui.F.key, TextSize = 19, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left }, { Ui.new("UISizeConstraint", { MaxSize = wide }) })
		if body and body ~= "" then
			Ui.text({ Parent = f, LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.XY, Text = body, TextSize = 17, TextColor3 = C.quote, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left }, { Ui.new("UISizeConstraint", { MaxSize = wide }) })
		end
		if draw then
			draw(f)
		end
		Ui.scaleOf(f).Scale = math.clamp(math.min(room.X / 1000, room.Y / 600), 0.8, 1.3)
		local mine = { over = over, frame = hop }
		tip = mine
		local function place()
			local at, size, own = over.AbsolutePosition - tips.AbsolutePosition, over.AbsoluteSize, f.AbsoluteSize
			local x, y = at.X + (size.X - own.X) / 2, at.Y - own.Y - 12
			if side == "left" then
				x, y = at.X - own.X - 12, at.Y + (size.Y - own.Y) / 2
			elseif y < 4 then
				y = at.Y + size.Y + 12
			end
			f.Position = UDim2.fromOffset(math.clamp(x, 4, math.max(4, room.X - own.X - 4)), math.clamp(y, 4, math.max(4, room.Y - own.Y - 4)))
		end
		place()
		f:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
		if not GuiService.ReducedMotionEnabled then
			hop.Position = UDim2.fromOffset(0, 10)
			Ui.tw(hop, 0.22, { Position = UDim2.new() }, Ui.BACK)
		end
		if seconds then
			task.delay(seconds, function()
				if tip == mine then
					untip()
				end
			end)
		end
	end
	local function hide()
		untip(over)
	end
	over.MouseEnter:Connect(function()
		if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then -- (a finger "enters" what it taps)
			show()
		end
	end)
	over.MouseLeave:Connect(function()
		if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
			hide()
		end
	end)
	over.SelectionGained:Connect(function() show() end)
	over.SelectionLost:Connect(hide)
	over.Destroying:Connect(hide)
	over:GetPropertyChangedSignal("Visible"):Connect(function() -- (a key that goes under a still mouse gets no MouseLeave)
		if not over.Visible then
			hide()
		end
	end)
	over.TouchLongPress:Connect(function(_, state)
		if state == Enum.UserInputState.Begin then
			over:SetAttribute("Held", true)
			show(4)
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			task.delay(0.1, function() -- the release is no press
				over:SetAttribute("Held", nil)
			end)
		end
	end)
	return show
end

-- For a keycap: the button on a gamepad, the key for everybody else.
function Ui.forPad(button: Enum.KeyCode, key: string): string | Enum.KeyCode
	return if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then button else key
end

-- Keycap (input hint): paper, stroke 2, hard shadow 3, KEY 17.
-- key: what is printed on it, or a gamepad button (Ui.forPad, Input.cap): then it is that button's own picture.
function Ui.keycap(parent: Instance, key: string | Enum.KeyCode, pos: UDim2?, w: number?, anchor: Vector2?, z: number?): GuiObject
	local text = if typeof(key) == "EnumItem" then string.gsub(key.Name, "Button", "") else key :: string
	local image = if typeof(key) == "EnumItem" then UserInputService:GetImageForKeyCode(key) else ""
	if image ~= "" then
		return Ui.new("ImageLabel", { Name = "Keycap", Parent = parent, Size = UDim2.fromOffset(38, 38), Position = pos, AnchorPoint = anchor, BackgroundColor3 = C.ink, BorderSizePixel = 0, Image = image, ScaleType = Enum.ScaleType.Fit, ZIndex = z }, { Ui.corner(10) })
	end
	local holder, face = Ui.card({
		Name = "Keycap", Parent = parent, Size = UDim2.fromOffset(w or math.max(34, 16 + #text * 11), 34), Position = pos,
		AnchorPoint = anchor, corner = 6, stroke = 2, shadow = 3, ZIndex = z,
	})
	Ui.text({ Parent = face, Size = UDim2.fromScale(1, 1), AutoLocalize = false, Text = text, FontFace = Ui.F.key, TextSize = 17, ZIndex = 3 })
	return holder
end

-- Ink plate: paper-coloured words over the 3D scene. (An outline round small text clogs its letters; a plate does not.)
-- props: any TextLabel property; the label grows with its text.
function Ui.plate(props)
	props.BackgroundColor3, props.BackgroundTransparency = C.ink, 0.15
	props.TextColor3 = props.TextColor3 or C.paper
	props.AutomaticSize = Enum.AutomaticSize.X
	props.Size = props.Size or UDim2.fromOffset(0, 32)
	return Ui.text(props, { Ui.corner(8), Ui.pad(12, 0) })
end

-- Words beside the customer's face (toasts, visit notes): no paper behind them, only an outline. Right-aligned, as wide as its parent.
function Ui.aside(props): TextLabel
	props.TextColor3, props.FontFace = props.TextColor3 or C.white, Ui.F.key
	props.Size, props.AutomaticSize = UDim2.fromScale(1, 0), Enum.AutomaticSize.Y
	props.TextWrapped, props.TextXAlignment = true, Enum.TextXAlignment.Right
	return Ui.text(props, { Ui.outline(if props.TextSize > 16 then 3 else 2) })
end

-- A big word or number on something drawn: white, fat ink outline.
function Ui.comic(props, outline: number?)
	props.FontFace, props.TextColor3 = Ui.F.comic, props.TextColor3 or C.white
	return Ui.text(props, { Ui.outline(outline or 3) })
end

-- One cutting level: its colour, a comb with teeth of its length, its number.
function Ui.guard(parent: Instance, i: number, w: number, h: number, pos: UDim2?, z: number?)
	z = z or 5
	local f = Ui.frame({ Name = "Guard" .. i, Parent = parent, Size = UDim2.fromOffset(w, h), Position = pos or UDim2.new(), BackgroundColor3 = Ui.GUARD[i], ZIndex = z }, { Ui.corner(math.floor(w * 0.18)), Ui.stroke(if w > 44 then 3 else 2) })
	Ui.new("UIGradient", { Parent = f, Rotation = 90, Color = ColorSequence.new(C.white, rgb(214, 208, 226)) })
	-- Scissors icon (left) + scalp line with increasing hair-distance strands (right)
	local s = math.max(1, math.min(w, h))
	local thick = math.max(2, math.floor(s * 0.055))
	local loop = math.max(5, math.floor(s * 0.15))
	-- Two crossed blades meeting at a pivot dot
	for _, ang in { -28, 28 } do
		Ui.frame({ Parent = f, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.30, 0.27), Size = UDim2.fromOffset(math.max(8, s * 0.34), thick), Rotation = ang, BackgroundColor3 = C.ink, ZIndex = z + 1 }, { Ui.corner(2) })
	end
	for _, dy in { -0.10, 0.10 } do
		Ui.frame({ Parent = f, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.16, 0.27 + dy), Size = UDim2.fromOffset(loop, loop), BackgroundTransparency = 1, ZIndex = z + 1 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(math.max(1.5, thick * 0.75)) })
	end
	-- Scalp baseline + 3 hair strands growing taller from level 1 (short) to 5 (long)
	local baseY = 0.45
	Ui.frame({ Parent = f, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0.52, baseY), Size = UDim2.new(0.38, 0, 0, math.max(2, math.floor(s * 0.05))), BackgroundColor3 = C.ink, ZIndex = z + 1 }, { Ui.corner(2) })
	local strandH = math.max(3, math.floor(h * (0.045 + 0.058 * i)))
	for t = 0, 2 do
		Ui.frame({ Parent = f, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.58 + t * 0.13, baseY - 0.02), Size = UDim2.new(0, math.max(2, math.floor(s * 0.055)), 0, strandH), BackgroundColor3 = C.ink, ZIndex = z + 1 }, { Ui.corner(2) })
	end
	Ui.comic({ Parent = f, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(1, 0.5), Text = tostring(i), TextSize = math.floor(h * 0.42), ZIndex = z + 2 }, if h > 50 then 3 else 2)
	return f
end

-- A progress bar: api.set(0..1, animate, done = already teal: good enough)
function Ui.bar(parent: Instance, size: UDim2, pos: UDim2, z: number)
	local round = UDim.new(0.5, 0)
	local track = Ui.frame({ Name = "Bar", Parent = parent, Position = pos, Size = size, BackgroundColor3 = C.white, ZIndex = z }, { Ui.corner(round), Ui.stroke(2) })
	local fill = Ui.frame({ Parent = track, Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.star, ZIndex = z + 1 }, { Ui.corner(round) })
	return { frame = track, set = function(frac: number, animate: boolean?, done: boolean?)
		frac = math.clamp(frac, 0, 1)
		fill.BackgroundColor3 = if done or frac >= 1 then C.teal else C.star
		local goal = { Size = UDim2.fromScale(frac, 1) }
		if animate then
			Ui.tw(fill, 0.3, goal)
		else
			fill.Size = goal.Size
		end
	end }
end

-- The coral tab that folds a piece of the HUD away and brings it back.
function Ui.foldTab(parent: Instance, pos: UDim2, anchor: Vector2, side: string, z: number, onClick: () -> ())
	local b = Ui.new("TextButton", { Name = "Fold", Parent = parent, AnchorPoint = anchor, Position = pos, Size = UDim2.fromOffset(44, 44), BackgroundColor3 = C.cuff, AutoButtonColor = true, Text = "", ZIndex = z }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	local at = UDim2.fromScale(0.5, 0.5)
	local arrows = { [true] = Ui.glyph(b, if side == "left" then "right" else "left", 20, C.white, at, z + 1), [false] = Ui.glyph(b, side, 20, C.white, at, z + 1) }
	b.Activated:Connect(onClick)
	return { button = b, set = function(folded: boolean)
		arrows[true].Visible, arrows[false].Visible = folded, not folded
	end }
end

----------------------------------------------------------------------------------------------------
-- Comb meter: an ink spine with n teeth under it; tooth i fills when (i - 0.5) / n * 100 <= score.
function Ui.comb(parent: Instance, n: number, w: number, h: number, pos: UDim2?, anchor: Vector2?, z: number?)
	z = z or 3
	local f = Ui.frame({ Name = "Comb", Parent = parent, Size = UDim2.fromOffset(w, h), Position = pos or UDim2.new(), AnchorPoint = anchor or Vector2.zero, ZIndex = z })
	local gap = 2
	local tw = (w - (n - 1) * gap) / n
	local teeth = {}
	for i = 1, n do
		teeth[i] = Ui.frame({
			Parent = f, Position = UDim2.fromOffset((i - 1) * (tw + gap), 3), Size = UDim2.fromOffset(tw, h - 3),
			BackgroundColor3 = C.white, ZIndex = z,
		}, { Ui.corner(UDim.new(0.35, 0)), Ui.stroke(2) })
	end
	Ui.frame({ Name = "Spine", Parent = f, Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = C.ink, ZIndex = z + 1 }, { Ui.corner(2) })
	local filled = {}
	local api = { frame = f }
	function api.set(score: number, animate: boolean?)
		local col = Ui.band(score)
		for i, t in teeth do
			local on = (i - 0.5) / n * 100 <= score
			t.BackgroundColor3 = if on then col else C.white
			if on and not filled[i] and animate then
				t.Size = UDim2.fromOffset(tw, (h - 3) * 0.6)
				Ui.tw(t, 0.12, { Size = UDim2.fromOffset(tw, h - 3) }, Ui.BACK)
			end
			filled[i] = on
		end
	end
	function api.flash()
		for _, t in teeth do
			t.BackgroundColor3 = C.teal
		end
	end
	return api
end

-- How a customer feels: a smile (4+ stars), a shrug, a frown (1 star).
function Ui.mug(parent: Instance, stars: number, px: number, order: number, z: number?)
	z = z or 2
	local f = Ui.frame({ Parent = parent, LayoutOrder = order, Size = UDim2.fromOffset(px, px), BackgroundColor3 = Ui.band(stars * 20), ZIndex = z }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(math.max(2, px // 18)) })
	local function bar(x, y, w, h, rot)
		Ui.frame({ Parent = f, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h), Rotation = rot, BackgroundColor3 = C.ink, ZIndex = z + 1 }, { Ui.corner(UDim.new(0.5, 0)) })
	end
	bar(0.34, 0.4, 0.12, 0.16, 0)
	bar(0.66, 0.4, 0.12, 0.16, 0)
	local bend = if stars >= 4 then 1 elseif stars >= 2 then 0 else -1
	bar(0.5, 0.66 + 0.04 * bend, 0.22, 0.08, 0)
	bar(0.35, 0.66 - 0.01 * bend, 0.18, 0.08, 35 * bend)
	bar(0.65, 0.66 - 0.01 * bend, 0.18, 0.08, -35 * bend)
	return f
end

-- Patience candle: saucer, wax (height = patience), drip, wick and a swaying flame.
local flames = setmetatable({}, { __mode = "k" })
function Ui.candle(parent: Instance, w: number, h: number, pos: UDim2?, anchor: Vector2?, z: number?)
	z = z or 4
	local f = Ui.frame({ Name = "Candle", Parent = parent, Size = UDim2.fromOffset(w, h), Position = pos or UDim2.new(), AnchorPoint = anchor or Vector2.zero, ZIndex = z })
	local saucerH = math.max(5, math.floor(h * 0.09))
	Ui.frame({
		Name = "Saucer", Parent = f, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(w * 1.5, saucerH),
		BackgroundColor3 = C.steel, ZIndex = z + 1,
	}, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(2) })
	local maxWax = h * 0.66
	local wax = Ui.frame({
		Name = "Wax", Parent = f, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -saucerH * 0.6),
		Size = UDim2.fromOffset(w * 0.72, maxWax), BackgroundColor3 = C.wax, ZIndex = z,
	}, { Ui.corner(math.max(2, math.floor(w * 0.12))), Ui.stroke(if w >= 20 then 2.5 else 2) })
	Ui.frame({
		Name = "Drip", Parent = wax, Position = UDim2.new(0.16, 0, 0, 4), Size = UDim2.new(0.26, 0, 0, math.max(6, h * 0.12)),
		BackgroundColor3 = C.wax, ZIndex = z + 1,
	}, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(1.5) })
	local wickH = math.max(4, math.floor(h * 0.06))
	Ui.frame({ Name = "Wick", Parent = wax, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(3, wickH), BackgroundColor3 = C.ink, ZIndex = z })
	local flameSize = math.max(8, math.floor(w * 0.62))
	local flame, body = Ui.flame(wax, flameSize, UDim2.new(0.5, 0, 0, -wickH + 2), z + 2)
	flames[flame] = true
	local api = { frame = f, frac = 1 }
	function api.set(frac: number, instant: boolean?)
		frac = math.clamp(frac, 0, 1)
		api.frac = frac
		local goal = { Size = UDim2.fromOffset(w * 0.72, math.max(4, maxWax * frac)) }
		if instant then
			wax.Size = goal.Size
		else
			Ui.tw(wax, 0.4, goal, Ui.LIN)
		end
		body.BackgroundColor3 = Ui.ZONE[Patience.zone(frac)]
	end
	return api
end

-- Flames sway +-6 degrees on a 0.6 s sine (call once a frame).
function Ui.sway(t: number)
	local r = 6 * math.sin(t * 2 * math.pi / 0.6)
	for f in flames do
		f.Rotation = r
	end
end

-- Starburst: two stroked squares (one at 45 degrees) with two smaller unstroked squares on top to hide the inner lines.
function Ui.burst(parent: Instance, size: number, color: Color3, pos: UDim2?, anchor: Vector2?, z: number?)
	z = z or 3
	local f = Ui.frame({ Name = "Burst", Parent = parent, Size = UDim2.fromOffset(size, size), Position = pos or UDim2.new(), AnchorPoint = anchor or Vector2.zero, ZIndex = z })
	local a = size * 0.72
	local squares = {}
	for i, spec in { { 0, true }, { 45, true }, { 0, false }, { 45, false } } do
		local s = if spec[2] then a else a - 5
		squares[i] = Ui.frame({
			Parent = f, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(s, s),
			Rotation = spec[1], BackgroundColor3 = color, ZIndex = z + (if spec[2] then 0 else 1),
		}, { Ui.corner(4), if spec[2] then Ui.stroke(3) else nil :: any })
	end
	local api = { frame = f }
	function api.color(c: Color3)
		for _, s in squares do
			s.BackgroundColor3 = c
		end
	end
	return api
end

-- Light rays out of the middle, d across. They stay inside that circle however they turn.
function Ui.rays(parent: Instance, d: number, pos: UDim2, z: number)
	local f = Ui.frame({ Name = "Rays", Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = UDim2.fromOffset(d, d), ZIndex = z })
	for i = 0, 5 do
		local bar = Ui.frame({ Parent = f, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.15, 1), Rotation = i * 30, BackgroundColor3 = C.white, ZIndex = z })
		Ui.new("UIGradient", { Parent = bar, Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0.75) }) })
	end
	return f
end

-- Sticky note: note/glass fill, stroke 2.5, shadow 6, tape strip.
function Ui.note(p)
	local holder, face = Ui.card({
		Name = p.Name or "Note", Parent = p.Parent, Size = p.Size, Position = p.Position, AnchorPoint = p.AnchorPoint,
		Rotation = p.Rotation or -3, color = p.color or C.note, corner = 3, stroke = 2.5, shadow = 6, ZIndex = p.ZIndex, auto = p.auto,
	})
	Ui.tape(face, p.tape)
	return holder, face
end

-- Dymo label strip (also the "SALON · SPA · SLAPSTICK" strip on the title).
-- room: the width it may take; longer text wraps and the strip grows down. Also returns how many lines that made.
function Ui.dymo(parent: Instance, text: string, h: number, textSize: number, color: Color3?, room: number?, literal: boolean?): (Frame, TextLabel, number)
	local strip = Ui.frame({
		Name = "Dymo", Parent = parent, Size = UDim2.fromOffset(0, h), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = color or C.ink,
	}, { Ui.corner(3), Ui.pad(math.floor(h * 0.55), 0) })
	local label = Ui.text({
		Parent = strip, Size = UDim2.fromOffset(0, h), AutomaticSize = Enum.AutomaticSize.X, AutoLocalize = not literal, Text = if literal then text else string.upper(text),
		FontFace = Ui.F.key, TextSize = textSize, TextColor3 = C.paper, ZIndex = 2,
	})
	local lines = 1
	if room then
		local inner = room - 2 * math.floor(h * 0.55)
		local function measure(width: number): Vector2
			return TextService:GetTextSize(label.Text, label.TextSize, Enum.Font.BuilderSansExtraBold, Vector2.new(width, 1e4)) -- F.key
		end
		local one = measure(1e4)
		if one.X > inner then
			local all = measure(inner)
			lines = math.max(2, math.round(all.Y / one.Y))
			-- a little slack: at another UIScale the letters are not exactly as wide. AutomaticSize takes a line more if it comes to that
			label.TextWrapped, label.AutomaticSize, label.Size = true, Enum.AutomaticSize.Y, UDim2.fromOffset(math.min(inner, math.ceil(all.X * 1.04)), h)
			Ui.pad(0, math.floor(h * 0.2)).Parent = label
			strip.AutomaticSize = Enum.AutomaticSize.XY
		end
	end
	for _, x in { 0, 1 } do
		Ui.frame({
			Parent = strip, AnchorPoint = Vector2.new(x, 0.5), Position = UDim2.new(x, if x == 0 then -math.floor(h * 0.4) else math.floor(h * 0.4), 0.5, 0),
			Size = UDim2.fromOffset(4, math.floor(h * 0.45)), BackgroundColor3 = C.paper, BackgroundTransparency = 0.8, ZIndex = 2,
		}, { Ui.corner(2) })
	end
	return strip, label, lines
end

return Ui
