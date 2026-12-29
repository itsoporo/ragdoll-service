-- The gift box counter of the builder (client/HudBuild): what each box may hold and how likely, buying one, opening it.
-- Every price and chance is Shared.Furnishings', which the server draws with. The odds stand on the boxes; DETAILS lists every
-- single decoration with its own chance before anything is bought. Where Roblox does not allow paid random items
-- (server/Gifts, attribute GiftBoxes) nothing can be bought here: only the free boxes earned by working.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local F = require(Shared:WaitForChild("Furnishings"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local View = require(script.Parent:WaitForChild("DecorView"))

local HudGifts = {}
local C, font = Ui.C, Ui.F
local px, MID = UDim2.fromOffset, Vector2.new(0.5, 0.5)
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
HudGifts.TINT = { C.steel, C.teal, C.glove, C.pink, C.star } -- by rarity
local TINT = HudGifts.TINT
local WRAP = { little = { C.teal, C.paper }, ribbon = { C.pink, C.stamp }, grand = { C.glove, C.star } } -- paper, ribbon
local SHAKE = 0.9 -- seconds a box is shaken at least

-- May this player buy boxes? Only what Roblox said (nil: not said yet).
function HudGifts.sold(): boolean
	return Players.LocalPlayer:GetAttribute("GiftBoxes") == true
end

local function percent(n: number): string
	return string.format("%g%%", math.round(n * 1000) / 1000)
end

-- A wrapped box: {frame, lid}. Position is its centre.
local function wrapped(parent, id: string, x: number, y: number, size: number, z: number)
	local paper, ribbon = WRAP[id][1], WRAP[id][2]
	local frame = Ui.frame({ Name = "Gift", Parent = parent, AnchorPoint = MID, Position = px(x, y), Size = px(size, size), ZIndex = z })
	local function piece(at: Instance, cx, cy, w, h, color, r, turn, deep)
		return Ui.frame({ Parent = at, AnchorPoint = MID, Position = UDim2.fromScale(cx, cy), Size = UDim2.fromScale(w, h), Rotation = turn or 0, BackgroundColor3 = color, ZIndex = z + (deep or 1) }, { Ui.corner(UDim.new(r, 0)), Ui.stroke(math.max(2, size / 34)) })
	end
	local body = piece(frame, 0.5, 0.66, 0.76, 0.56, paper, 0.1)
	Ui.new("UIGradient", { Parent = body, Rotation = 90, Color = ColorSequence.new(C.white, Color3.fromRGB(196, 188, 216)) })
	piece(frame, 0.5, 0.66, 0.16, 0.56, ribbon, 0, 0, 2)
	local lid = Ui.frame({ Name = "Lid", Parent = frame, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = z + 3 })
	piece(lid, 0.37, 0.19, 0.28, 0.18, ribbon, 0.5, 24, 4)
	piece(lid, 0.63, 0.19, 0.28, 0.18, ribbon, 0.5, -24, 4)
	piece(lid, 0.5, 0.36, 0.9, 0.2, paper, 0.18, 0, 5)
	piece(lid, 0.5, 0.36, 0.18, 0.2, ribbon, 0, 0, 6)
	piece(lid, 0.5, 0.22, 0.14, 0.14, ribbon, 0.5, 0, 6)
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
	}, { Ui.list(6) })
	for tier, rarity in F.rarities do
		local names = {}
		for _, item in F.items do
			if item.tier == tier then
				table.insert(names, item.name)
			end
		end
		local line = {}
		for _, box in F.boxes do
			table.insert(line, box.name .. " " .. percent(F.share(box, tier)))
		end
		local head = Ui.text({ Parent = list, LayoutOrder = tier * 2, Size = px(690, 26), Text = string.format("%s: chance of each one below", rarity.name), FontFace = font.print, TextXAlignment = LEFT, ZIndex = 6 })
		head.TextSize = 20
		local odds = Ui.text({ Parent = head, Position = px(330, 0), Size = px(360, 26), Text = table.concat(line, "   "), FontFace = font.key, TextXAlignment = RIGHT, TextColor3 = C.tealLo, ZIndex = 6 })
		odds.TextSize = 15
		local all = Ui.text({ Parent = list, LayoutOrder = tier * 2 + 1, Size = px(690, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = table.concat(names, ",  "), TextWrapped = true, TextXAlignment = LEFT, ZIndex = 6 })
		all.TextSize = 16
	end
	return H.key(face, "Back", "BACK", 582, 8, 74, 60, "paper", function() H.go("shop") end)
end

local function shop(face, H)
	local profile, sold = H.profile, HudGifts.sold()
	local free = F.free(profile, sold)
	H.label(face, Ui.money(profile.cash or 0), 262, 12, 150, 46, 26, font.print, C.tealLo, RIGHT)
	H.key(face, "Details", "DETAILS: ALL ODDS", 424, 8, 232, 60, "paper", function() H.go("details") end)
	local first
	for i, box in F.boxes do
		local card = Ui.frame({ Parent = face, Position = px(16 + (i - 1) * 238, 74), Size = px(230, 242), BackgroundColor3 = C.wax, ZIndex = 4 }, { Ui.corner(12), Ui.stroke(2, C.paper2) })
		wrapped(card, box.id, 48, 40, 68, 5)
		H.label(card, box.name, 92, 10, 132, 40, 25, font.print, C.ink, LEFT)
		H.label(card, "1 decoration", 92, 46, 132, 24, 16, font.body, C.muted, LEFT)
		local gives = box.id == "ribbon" and free > 0
		for tier, rarity in F.rarities do
			local y = 78 + (tier - 1) * 18
			local none = box.odds[tier] == 0
			Ui.circle(card, 13, TINT[tier], px(24, y + 10), 1.5, 6)
			H.label(card, rarity.name, 40, y, 110, 20, 16, font.body, if none then C.dim else C.ink, LEFT)
			H.label(card, percent(box.odds[tier]), 140, y, 74, 20, 16, font.key, if none then C.dim else C.ink, RIGHT)
		end
		local text = if gives then "OPEN FREE  (" .. free .. ")" elseif sold then Ui.money(box.price) else "NOT SOLD HERE"
		local can = gives or (sold and (profile.cash or 0) >= box.price)
		local k = H.key(card, "Box" .. i, text, 12, 176, 206, 60, if can then "glove" else "off", function() H.open(box.id, gives) end)
		first = first or (can and k.button) or nil
	end
	local note = if H.notice then H.notice
		elseif not sold then "Boxes can't be bought here. Customers, goals and closing the shop earn free ones: " .. math.min(profile.stamps or 0, F.COST) .. " / " .. F.COST .. "."
		else "Equal odds within a rarity. You can get the same one again."
	H.label(face, note, 16, 318, 708, 22, 16, font.body, if H.notice then C.stamp else C.muted)
	return first
end

-- gift = {box, id?, since}: shaking until the server has said what is in it and the shake has had its time.
local function opening(face, H, gift)
	local calm = GuiService.ReducedMotionEnabled
	if not gift.shown then
		gift.art = wrapped(face, gift.box, 370, 170, 190, 6)
		H.label(face, "What's inside?", 120, 284, 500, 34, 24, font.print)
		return nil
	end
	local item = F.byId[gift.id]
	local burst = Ui.burst(face, 200, TINT[item.tier], px(370, 118), MID, 4)
	local tile = HudGifts.picture(face, gift.id, px(290, 50), px(160, 136), 8)
	local box = wrapped(face, gift.box, 370, 150, 150, 12)
	local pop = Ui.scaleOf(burst.frame)
	if not calm then
		pop.Scale = 0.2
		Ui.tw(pop, 0.35, { Scale = 1 }, Ui.BACK)
		Ui.tw(burst.frame, 0.5, { Rotation = 20 })
	end
	Ui.tw(box.lid, if calm then 0 else 0.4, { Position = UDim2.fromScale(0.9, -0.7), Rotation = 50 })
	task.delay(if calm then 0 else 0.35, function()
		box.frame:Destroy()
	end)
	tile.Name = "Prize"
	H.label(face, item.name, 60, 216, 620, 36, 28, font.print)
	H.label(face, string.format("%s%s   +%d%% patience", if (H.profile.furniture or {})[gift.id] == 1 then "NEW!   " else "", F.rarities[item.tier].name, item.mood), 60, 250, 620, 22, 17, font.key, C.tealLo)
	local place = H.key(face, "Place", "PLACE IT", 84, 278, 190, 60, "glove", function() H.place(gift.id) end)
	H.key(face, "Keep", "KEEP", 284, 278, 160, 60, "paper", H.leave)
	H.key(face, "More", "MORE BOXES", 454, 278, 202, 60, "paper", function() H.go("shop") end)
	return place.button
end

-- H = {key, label (HudBuild's), profile, page = "shop" | "details", gift, notice, go(page), open(box id, free), place(id), leave()}
-- Returns the panel and where a pad starts.
function HudGifts.draw(root: GuiObject, width: number, height: number, H)
	local shade = Ui.frame({ Name = "Veil", Parent = root, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(3, 3), BackgroundColor3 = C.ink, BackgroundTransparency = 0.4, Active = true, ZIndex = 20 })
	local holder, face = Ui.card({ Name = "Gifts", Parent = shade, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = px(740, 344), corner = 14, shadow = 8, ZIndex = 21 })
	face.Active = true
	Ui.scaleOf(holder).Scale = math.clamp(math.min((width - 12) / 746, (height - 4) / 348), 0.5, 1.35)
	if H.gift then
		return holder, opening(face, H, H.gift)
	end
	H.label(face, if H.page == "details" then "WHAT'S IN THE BOXES" else "GIFT BOXES", 18, 8, 400, 54, 32, font.print, C.ink, LEFT)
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

-- Every frame while a box is shut: it shakes harder and harder. True once it may open.
function HudGifts.shake(gift): boolean
	local t = os.clock() - gift.since
	local calm = GuiService.ReducedMotionEnabled
	if gift.art and gift.art.frame.Parent and not calm then
		local hard = math.min(1, t / SHAKE)
		gift.art.frame.Rotation = math.sin(t * 38) * 7 * hard
		gift.art.lid.Position = UDim2.fromScale(0.5, 0.5 - 0.04 * hard * math.abs(math.sin(t * 19)))
	end
	return gift.id ~= nil and t >= (if calm then 0.2 else SHAKE)
end

return HudGifts
