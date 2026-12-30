-- The gift box counter of the builder (client/HudBuild): what each box may hold and how likely, buying one, opening it.
-- Every price and chance is Shared.Furnishings', which the server draws with. The odds come up on a box that is hovered, focused or
-- asked (its info key); ODDS lists every single decoration with its own chance. All of that before anything is bought. Where Roblox
-- does not allow paid random items (server/Gifts, attribute GiftBoxes) nothing can be bought here: only the free boxes.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local F = require(Shared:WaitForChild("Furnishings"))
local Art = require(script.Parent:WaitForChild("HudArt"))
local Reel = require(script.Parent:WaitForChild("HudReel"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local View = require(script.Parent:WaitForChild("DecorView"))

local HudGifts = {}
local C, font = Ui.C, Ui.F
local px, MID = UDim2.fromOffset, Vector2.new(0.5, 0.5)
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
HudGifts.TINT = { C.steel, C.teal, C.glove, C.pink, C.star } -- by rarity
local TINT = HudGifts.TINT
local WRAP = { little = { C.teal, C.paper }, ribbon = { C.pink, C.stamp }, grand = { C.glove, C.star } } -- paper, ribbon

-- May this player buy boxes? Only what Roblox said (nil: not said yet).
function HudGifts.sold(): boolean
	return Players.LocalPlayer:GetAttribute("GiftBoxes") == true
end

local function percent(n: number): string
	return string.format("%g%%", math.round(n * 1000) / 1000)
end

-- A wrapped box: {frame, lid}. Position is its centre. Both pictures are drawn on the same square.
local function wrapped(parent, id: string, x: number, y: number, size: number, z: number)
	local paper, ribbon = WRAP[id][1], WRAP[id][2]
	local frame = Ui.frame({ Name = "Gift", Parent = parent, AnchorPoint = MID, Position = px(x, y), Size = px(size, size), ZIndex = z })
	local function piece(at: Instance, cy, w, h, color, deep)
		Ui.frame({ Parent = at, AnchorPoint = MID, Position = UDim2.fromScale(0.5, cy), Size = UDim2.fromScale(w, h), BackgroundColor3 = color, ZIndex = z + deep }, { Ui.corner(4), Ui.stroke(2) })
	end
	Art.put({ Parent = frame, Size = UDim2.fromScale(1, 1), ZIndex = z + 1 }, "gift_" .. id, function(o)
		piece(o, 0.66, 0.76, 0.56, paper, 1)
		piece(o, 0.66, 0.16, 0.56, ribbon, 2)
	end)
	local lid = Art.put({ Name = "Lid", Parent = frame, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = z + 3 }, "gift_" .. id .. "_lid", function(o)
		piece(o, 0.36, 0.9, 0.2, paper, 4)
		piece(o, 0.36, 0.18, 0.2, ribbon, 5)
	end)
	return { frame = frame, lid = lid }
end
HudGifts.box = wrapped

-- A design's picture on its rarity's colour.
function HudGifts.picture(parent, id: string, position: UDim2, size: UDim2, z: number)
	local tile = Ui.frame({ Parent = parent, Position = position, Size = size, BackgroundColor3 = TINT[F.byId[id].tier]:Lerp(C.white, 0.45), ZIndex = z }, { Ui.corner(10), Ui.stroke(2) })
	View.picture(Ui.new("ViewportFrame", { Parent = tile, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = Color3.fromRGB(180, 178, 190), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-0.4, -1, 0.7), ZIndex = z + 1 }), id)
	return tile
end

-- What is behind a box, design by design.
local function details(face, H)
	local list = Ui.new("ScrollingFrame", {
		Name = "Details", Parent = face, Position = px(16, 74), Size = px(708, 254), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 8, ScrollBarImageColor3 = C.ink, ZIndex = 5,
	}, { Ui.list(6), Ui.pad(4, 4, 14, 8) })
	for tier, rarity in F.rarities do
		local names = {}
		for _, item in F.items do
			if item.tier == tier and not item.retired then
				table.insert(names, Ui.translate(item.name))
			end
		end
		local line = {}
		for _, box in F.boxes do
			table.insert(line, Ui.translate(box.name) .. " " .. percent(F.share(box, tier)))
		end
		local head = Ui.text({ Parent = list, LayoutOrder = tier * 2, Size = px(324, 26), AutoLocalize = false, Text = Ui.format("Rarity", "%s: chance of each one below", Ui.translate(rarity.name)), FontFace = font.print, TextXAlignment = LEFT, ZIndex = 6 })
		head.TextSize = 20
		local odds = Ui.text({ Parent = head, Position = px(330, 0), Size = px(360, 26), AutoLocalize = false, Text = table.concat(line, "   "), FontFace = font.key, TextXAlignment = RIGHT, TextColor3 = C.tealLo, ZIndex = 6 })
		odds.TextSize = 15
		local all = Ui.text({ Parent = list, LayoutOrder = tier * 2 + 1, Size = px(690, 0), AutomaticSize = Enum.AutomaticSize.Y, AutoLocalize = false, Text = table.concat(names, ",  "), TextWrapped = true, TextXAlignment = LEFT, ZIndex = 6 })
		all.TextSize = 16
	end
	return H.key(face, "Back", "BACK", 582, 8, 74, 60, "paper", function() H.go("shop") end)
end

-- The odds of one box, for its tip.
local function odds(box)
	return function(tip)
		for tier, rarity in F.rarities do
			if box.odds[tier] > 0 then
				local row = Ui.frame({ Parent = tip, LayoutOrder = 2 + tier, Size = px(190, 24) })
				Ui.circle(row, 15, TINT[tier], px(9, 12), 2, 2)
				Ui.text({ Parent = row, Position = px(26, 0), Size = px(110, 24), Text = rarity.name, TextSize = 17, TextXAlignment = LEFT })
				Ui.text({ Parent = row, Position = px(130, 0), Size = px(60, 24), Text = percent(box.odds[tier]), FontFace = font.key, TextSize = 17, TextXAlignment = RIGHT })
			end
		end
	end
end

-- Till and stamps, the same wherever the builder shows them.
function HudGifts.purse(parent, profile, x: number, y: number, side: string?)
	Art.count({ Name = "Cash", Parent = parent, Position = px(x, y), Size = px(114, 60), art = "coin", text = Ui.money(profile.cash or 0), title = "Cash", body = "Your till. Customers, tips and goals fill it.", side = side })
	Art.count({ Name = "Stamps", Parent = parent, Position = px(x + 120, y), Size = px(68, 60), art = "stamp", text = tostring(profile.stamps or 0), title = "Stamps",
		body = "One for every customer, every finished goal and every closing time. " .. F.COST .. " open a free Ribbon Box.", side = side })
end

local function shop(face, H)
	local profile, sold = H.profile, HudGifts.sold()
	local free = F.free(profile)
	HudGifts.purse(face, profile, 312, 8)
	local all = H.key(face, "Details", "", 520, 8, 132, 60, "paper", function() H.go("details") end)
	Art.put({ Parent = all.face, Position = px(10, 9), Size = px(36, 36), ZIndex = 12 }, "info")
	all.label.Text, all.label.Position, all.label.Size = "ODDS", px(48, 0), UDim2.new(1, -56, 1, 0)
	local first
	for i, box in F.boxes do
		local card = Ui.frame({ Name = "Card" .. i, Parent = face, Position = px(16 + (i - 1) * 238, 80), Size = px(230, 236), BackgroundColor3 = C.wax, ZIndex = 4 }, { Ui.corner(18), Ui.stroke(3) })
		local present = wrapped(card, box.id, 92, 88, 156, 5)
		local gives = box.id == "ribbon" and free > 0
		local ask = H.key(card, "Info" .. i, "", 164, 6, 60, 60, "paper", function() end)
		local show = Ui.tip(ask.button, box.name, "One decoration, any design:", nil, odds(box))
		ask.button.Activated:Connect(function() show(6) end)
		Art.put({ Parent = ask.face, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = px(36, 36), ZIndex = 12 }, "info")
		local can = gives or (sold and (profile.cash or 0) >= box.price)
		local k = H.key(card, "Box" .. i, if gives then "FREE" elseif sold then Ui.money(box.price) else "NOT SOLD HERE", 12, 168, 206, 60, if can then "glove" else "off", function() H.open(box.id, gives) end)
		if gives or sold then
			k.label.TextSize = 26
			Art.put({ Parent = k.face, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 22, 0.5, 0), Size = px(40, 40), ZIndex = 12 }, if gives then "stamp" else "coin")
			k.label.Position, k.label.Size = px(60, 0), UDim2.new(1, -74, 1, 0)
		end
		-- under the pointer the box tips and its lid comes up: a peek (no card here, it would cover it: the odds are on the i)
		local function peek(on: boolean)
			if GuiService.ReducedMotionEnabled then
				return
			end
			Ui.tw(present.frame, 0.25, { Rotation = if on then 9 else 0 }, Ui.BACK)
			Ui.tw(present.lid, 0.25, { Position = UDim2.fromScale(if on then 0.44 else 0.5, if on then 0.38 else 0.5), Rotation = if on then -16 else 0 }, Ui.BACK)
		end
		for signal, on in { MouseEnter = true, MouseLeave = false, SelectionGained = true, SelectionLost = false } do
			k.button[signal]:Connect(function()
				peek(on)
			end)
		end
		if gives and free > 1 then
			H.label(Ui.circle(k.button, 30, C.stamp, px(200, 6), 2, 14), tostring(free), 0, 0, 30, 30, 17, font.key, C.white).ZIndex = 15
		end
		if H.fresh then
			Ui.pop(card, 0.7, i * 0.06)
		end
		first = first or (can and k.button) or nil
	end
	if H.notice then
		H.label(face, H.notice, 16, 318, 708, 24, 17, font.key, C.stamp)
	end
	return first
end

-- gift = {box, id?, since}: the show (client/HudReel) until it is over, then the prize and what to do with it.
local function opening(shade, width, height, H, gift)
	-- its own size, like the panel: the root's scale is already the screen's
	local root = Ui.frame({ Name = "Opening", Parent = shade, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = px(width, height), ZIndex = 21 })
	if not gift.shown then
		Reel.start(root, width, height, gift, wrapped, TINT)
		local skip = H.key(root, "Skip", "", width / 2 - 45, height - 72, 90, 60, "paper", function() Reel.skip(gift) end)
		Art.on(skip, "skip", 38, "Skip")
		skip.button.ZIndex = 31
		return root, skip.button
	end
	local item = F.byId[gift.id]
	local y = Reel.reveal(root, width, height, gift, TINT)
	local function line(text, at, h, size, face, color)
		local o = H.label(root, text, width / 2 - 310, at, 620, h, size, face, color)
		o.ZIndex = 30
		Ui.outline(3).Parent = o
	end
	line(item.name, y + 40, 32, 27, font.print, C.white)
	line(string.format("%s+%d%% patience", if (H.profile.furniture or {})[gift.id] == 1 then "NEW!   " else "", item.mood), y + 70, 22, 17, font.key, C.star)
	local first
	for i, k in {
		{ "Place", "hands", "Place it", "glove", function() H.place(gift.id) end }, { "Keep", "store", "Keep it for later", "paper", H.leave },
		{ "More", "gift_ribbon", "More boxes", "paper", function() H.go("shop") end },
	} do
		local made = H.key(root, k[1], "", width / 2 + (i - 2) * 124 - 55, y + 98, 110, 62, k[4], k[5])
		made.button.ZIndex = 31
		Art.on(made, k[2], 44, k[3])
		if k[1] == "More" then
			Art.put({ Parent = made.face, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = px(44, 44), ZIndex = 13 }, "gift_ribbon_lid")
		end
		if H.fresh then
			Ui.pop(made.button, 0.5, 0.5 + i * 0.07)
		end
		first = first or made.button
	end
	return root, first
end

-- H = {key, label (HudBuild's), profile, fresh = just opened, page = "shop" | "details", gift, notice, go(page), open(box id, free), place(id), leave()}
-- Returns the panel and where a pad starts.
function HudGifts.draw(root: GuiObject, width: number, height: number, H)
	local shade = Ui.new("TextButton", { Name = "Backdrop", Text = "", AutoButtonColor = false, Selectable = false, Parent = root, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(3, 3), BackgroundColor3 = C.ink, BackgroundTransparency = if H.gift then 0.25 else 0.4, ZIndex = 20 })
	if H.gift then
		shade.Activated:Connect(function() -- a tap anywhere
			Reel.skip(H.gift)
		end)
		return opening(shade, width, height, H, H.gift)
	end
	local holder, face = Ui.card({ Name = "Gifts", Parent = shade, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = px(740, 344), corner = 14, shadow = 8, ZIndex = 21 })
	face.Active = true
	local phone = height < 500 -- (it needs all of a phone; anywhere bigger the salon stays in view round it)
	Ui.scaleOf(holder).Scale = if phone
		then math.clamp(math.min((width - 12) / 746, (height - 4) / 348), 0.5, 1.35)
		else math.clamp(math.min(width * 0.62 / 746, height * 0.6 / 348), 0.5, 1.1)
	H.label(face, if H.page == "details" then "WHAT'S INSIDE" else "GIFT BOXES", 18, 8, 300, 60, 34, font.print, C.ink, LEFT)
	if H.fresh then
		Ui.pop(holder, 0.8)
	end
	local close = H.key(face, "Close", "", 664, 8, 60, 60, "paper", H.leave)
	Ui.glyph(close.face, "cross", 22, C.ink, nil, 12)
	local first
	if H.page == "details" then
		first = details(face, H).button
	else
		first = shop(face, H)
	end
	return holder, first or close.button
end

return HudGifts
