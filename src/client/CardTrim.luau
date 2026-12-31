-- CardTrim: the bought border and seal of a stylist card (Shared.CardStyle), drawn from frames, and the sheet where the owner of the card
-- picks them. Everything can be tried on there before anybody pays. What is earned stays apart: this only touches the rim and the corner.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CardStyle = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CardStyle"))
local PassKeys = require(script.Parent:WaitForChild("PassKeys"))
local Sheet = require(script.Parent:WaitForChild("HudLobby")).sheet
local Ui = require(script.Parent:WaitForChild("Ui"))

local C, F = Ui.C, Ui.F
local ROUND = UDim.new(0.5, 0)
local PASS = "fancyCard"
local CardTrim = {}

local function rgb(t): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

-- Each motif in a unit square: {x, y, w, h, turn, square corners?}, all in one colour; `cut` = in the colour of the wax, over it.
local MOTIFS = {
	heart = { { 0.36, 0.38, 0.36, 0.36, 0 }, { 0.64, 0.38, 0.36, 0.36, 0 }, { 0.5, 0.52, 0.4, 0.4, 45, true } },
	flower = { { 0.5, 0.27, 0.27, 0.27, 0 }, { 0.72, 0.43, 0.27, 0.27, 0 }, { 0.64, 0.7, 0.27, 0.27, 0 }, { 0.36, 0.7, 0.27, 0.27, 0 }, { 0.28, 0.43, 0.27, 0.27, 0 }, { 0.5, 0.5, 0.3, 0.3, 0 }, cut = { 0.5, 0.51, 0.16, 0.16, 0 } },
	paw = { { 0.5, 0.64, 0.44, 0.36, 0 }, { 0.24, 0.46, 0.16, 0.22, -20 }, { 0.41, 0.29, 0.16, 0.24, -6 }, { 0.59, 0.29, 0.16, 0.24, 6 }, { 0.76, 0.46, 0.16, 0.22, 20 } },
	bow = { { 0.29, 0.44, 0.38, 0.3, 24 }, { 0.71, 0.44, 0.38, 0.3, -24 }, { 0.41, 0.68, 0.12, 0.3, 24 }, { 0.59, 0.68, 0.12, 0.3, -24 }, cut = { 0.5, 0.47, 0.16, 0.2, 0 } },
	moon = { { 0.47, 0.5, 0.6, 0.6, 0 }, cut = { 0.62, 0.42, 0.5, 0.5, 0 } },
}

-- A lump of wax with a picture pressed into it. pos = its middle.
function CardTrim.seal(parent: Instance, seal, size: number, pos: UDim2, z: number)
	local wax = rgb(seal.wax)
	local root = Ui.frame({ Name = "Seal", Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = UDim2.fromOffset(size, size), Rotation = -8, ZIndex = z })
	for i = 1, 8 do -- the squeezed-out rim
		local a = i / 8 * 2 * math.pi
		Ui.circle(root, size * 0.36, wax:Lerp(C.ink, 0.22), UDim2.fromScale(0.5 + math.cos(a) * 0.36, 0.5 + math.sin(a) * 0.36), nil, z)
	end
	local disc = Ui.circle(root, size * 0.8, wax, UDim2.fromScale(0.5, 0.5), math.max(1.5, size * 0.03), z + 1)
	local function part(p, color, at)
		Ui.frame({ Parent = disc, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(p[1], p[2]), Size = UDim2.fromScale(p[3], p[4]), Rotation = p[5], BackgroundColor3 = color, ZIndex = at }, { Ui.corner(if p[6] then UDim.new(0.12, 0) else ROUND) })
	end
	local motif = MOTIFS[seal.id]
	for _, p in motif do
		if type(p[1]) == "number" and p ~= motif.cut then
			part(p, C.paper, z + 2)
		end
	end
	if motif.cut then
		part(motif.cut, wax, z + 3)
	end
	return root
end

-- A border inside the rim of a face of w x h with that corner. t = how wide it is: under everything that is printed on the card.
function CardTrim.border(face: Instance, border, w: number, h: number, corner: number, t: number, z: number)
	local colors = {}
	for i, c in border.colors do
		colors[i] = rgb(c)
	end
	local root = Ui.frame({ Name = "Border", Parent = face, Position = UDim2.fromOffset(t, t), Size = UDim2.fromOffset(w - 2 * t, h - 2 * t), ZIndex = z }, { Ui.corner(math.max(2, corner - t)) })
	local band = Ui.stroke(t, C.white)
	band.Parent = root
	if border.kind == "stripes" or border.kind == "band" then
		local keys = {}
		if border.kind == "stripes" then -- hard edges: nine stripes across
			for i = 0, 8 do
				local color = colors[i % #colors + 1]
				table.insert(keys, ColorSequenceKeypoint.new(if i == 0 then 0 else i / 9 + 0.001, color))
				table.insert(keys, ColorSequenceKeypoint.new((i + 1) / 9, color))
			end
		else
			for i, color in colors do
				table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), color))
			end
		end
		Ui.new("UIGradient", { Parent = band, Rotation = 35, Color = ColorSequence.new(keys) })
		return root
	end
	-- beads or stitches along the middle of the band
	band.Color = colors[if border.kind == "pearls" then 2 else 1]
	local pearls = border.kind == "pearls"
	local step = t * (if pearls then 2.2 else 3)
	local function run(length: number, across: boolean, at: number)
		local n = math.floor((length - 2 * corner) / step)
		for i = 0, n do
			local along = corner + (length - 2 * corner) * i / math.max(1, n) - t -- (from root's corner)
			Ui.frame({
				Parent = root, AnchorPoint = Vector2.new(0.5, 0.5), Position = if across then UDim2.fromOffset(along, at) else UDim2.fromOffset(at, along),
				Size = if pearls then UDim2.fromOffset(t * 0.72, t * 0.72) elseif across then UDim2.fromOffset(t * 1.5, t * 0.34) else UDim2.fromOffset(t * 0.34, t * 1.5),
				BackgroundColor3 = colors[if pearls then 1 else 2], ZIndex = z,
			}, { Ui.corner(ROUND) })
		end
	end
	run(w, true, -t / 2)
	run(w, true, h - 1.5 * t)
	run(h, false, -t / 2)
	run(h, false, w - 1.5 * t)
	return root
end

-- The style of a card (CardStyle text, may be nil) on its face. L = StylistCard's box list.
function CardTrim.draw(face: Instance, style: string?, L)
	local border, seal = CardStyle.parse(style)
	if border then
		CardTrim.border(face, border, L.w, L.h, L.corner, L.trim, 2)
	end
	if seal then
		CardTrim.seal(face, seal, L.seal[3], UDim2.fromOffset(L.seal[1], L.seal[2]), 7)
	end
end

----------------------------------------------------------------------------------------------------
-- The sheet. s: {border, seal = ids or "", save(style) -> ok, message; color, who = the name on the card}
local function textOf(s): string?
	return CardStyle.clean(s.border .. "," .. s.seal)
end

local function page(parent, s)
	local owned = PassKeys.has(PASS)
	local price = not owned and PassKeys.price(PASS, function()
		if Sheet.current() == s then
			Sheet.fill()
		end
	end)
	s.side.Text = if owned then "PICK A BORDER AND A SEAL" else "TRY THEM ON"
	local function changed()
		Sheet.fill()
		if not PassKeys.has(PASS) then
			return
		end
		s.turn = (s.turn or 0) + 1
		local turn = s.turn
		task.spawn(function() -- the last choice is the one that stays
			task.wait(0.35)
			if s.turn ~= turn then
				return
			end
			local ok, message = s.save(textOf(s) or "")
			if Sheet.current() == s then
				Sheet.tell(if ok then "" else message or "Couldn't save that. Try again.")
			end
		end)
	end

	-- a small card, as others see it
	local W, H = 214, 146
	local small = Ui.frame({ Name = "Preview", Parent = parent, Position = UDim2.fromOffset(32, 104), Size = UDim2.fromOffset(W, H), BackgroundColor3 = s.color, ZIndex = 4 }, { Ui.corner(14), Ui.stroke(3) })
	CardTrim.draw(small, textOf(s), { w = W, h = H, corner = 14, trim = 9, seal = { 34, 34, 48 } })
	Ui.fitLabel(Ui.text({ Parent = small, Position = UDim2.fromOffset(62, 18), Size = UDim2.fromOffset(136, 34), AutoLocalize = false, Text = s.who, FontFace = F.rubber, TextSize = 24, TextColor3 = C.white, ZIndex = 8 }, { Ui.outline(2) }))
	Ui.frame({ Parent = small, Position = UDim2.fromOffset(22, 66), Size = UDim2.fromOffset(170, 58), BackgroundColor3 = C.paper, ZIndex = 4 }, { Ui.corner(8), Ui.stroke(2) })
	Sheet.words(parent, "Everybody who looks at your card sees them. Stamps and ranks are still earned.", 32, 262, 214, 150, 16, { TextColor3 = C.muted, TextYAlignment = Enum.TextYAlignment.Top })

	local function choice(row: number, i: number, field: string, it)
		local id = if it then it.id else ""
		local k = Sheet.key(parent, field .. (if it then id else "none"), "", 266 + (i - 1) * 79, 104 + (row - 1) * 79, 70, 68, function()
			if s[field] ~= id then
				s[field] = id
				changed()
			end
		end, if s[field] == id then "glove" else "paper")
		if not it then
			Ui.glyph(k.face, "cross", 22, C.muted, nil, 12)
		elseif field == "seal" then
			CardTrim.seal(k.face, it, 48, UDim2.fromScale(0.5, 0.5), 12)
		else
			local swatch = Ui.frame({ Parent = k.face, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(48, 40), BackgroundColor3 = s.color, ZIndex = 12 }, { Ui.corner(8), Ui.stroke(2) })
			CardTrim.border(swatch, it, 48, 40, 8, 7, 13)
		end
		Ui.tip(k.button, if it then it.name elseif field == "seal" then "No seal" else "No border")
		return k
	end
	local first = choice(1, 1, "border", nil)
	s.first = first.button
	for i, it in CardStyle.BORDERS do
		choice(1, i + 1, "border", it)
	end
	choice(2, 1, "seal", nil)
	for i, it in CardStyle.SEALS do
		choice(2, i + 1, "seal", it)
	end
	if price then
		PassKeys.offered(PASS)
		Sheet.words(parent, "One purchase, every border and seal, in all your saves.", 266, 262, 466, 60, 20)
		local buy = Sheet.key(parent, "Buy", Ui.format("BuyFancyCard", "GET FANCY CARD  ·  %s", price), 266, 338, 466, 68, function()
			PassKeys.buy(PASS)
		end, "stamp")
		buy.label.AutoLocalize = false
		Ui.fitLabel(buy.label)
	else
		Sheet.key(parent, "Done", "DONE", 266, 338, 466, 68, Sheet.close, "glove")
	end
end

-- Whether there is anything to decorate with: theirs, or for sale. found() = ask again, the price came in.
function CardTrim.offered(found: () -> ()): boolean
	return PassKeys.has(PASS) or PassKeys.price(PASS, found) ~= nil
end

-- card = our own, as server/Cards sent it; save(style) asks the server; closed() afterwards.
function CardTrim.open(card, color: Color3, save, closed: () -> ())
	local border, seal = CardStyle.parse(card.style)
	local bought
	local s = Sheet.open("FancyCard", "FANCY CARD", page, { wide = 760, high = 446, border = if border then border.id else "", seal = if seal then seal.id else "",
		color = color, who = card.name, save = save, onClose = function()
			bought:Disconnect()
			closed()
		end })
	bought = PassKeys.changed(PASS, function() -- bought with the sheet open: what they were trying on is theirs
		if Sheet.current() == s then
			Sheet.fill()
			if PassKeys.has(PASS) and textOf(s) then
				local ok, message = save(textOf(s))
				if not ok then
					Sheet.tell(message or "Couldn't save that. Try again.")
				end
			end
		end
	end)
end

return CardTrim
