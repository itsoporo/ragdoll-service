-- The gift box counter of the builder (client/HudBuild): what each box may hold and how likely, buying one, opening it.
-- Every price and chance is Shared.Furnishings', which the server draws with. The odds come up on a box that is hovered, focused or
-- asked (its info key); ODDS lists every single decoration with its own chance. All of that before anything is bought. Where Roblox
-- does not allow paid random items (server/Gifts, attribute GiftBoxes) nothing can be bought here: only the free boxes.
-- The Pet Box (Shared.Pets) is bought on a page of its own, between the pets: this player's own chance is on each one still missing.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local F = require(Shared:WaitForChild("Furnishings"))
local Pets = require(Shared:WaitForChild("Pets"))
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
local WRAP = { little = { C.teal, C.paper }, ribbon = { C.pink, C.stamp }, grand = { C.glove, C.star }, pet = { C.paper, C.teal } } -- paper, ribbon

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

-- A design's picture on its rarity's colour. dark = only its shape.
function HudGifts.picture(parent, id: string, position: UDim2, size: UDim2, z: number, dark: boolean?)
	local tier = F.find(id).tier
	local back = if tier == 1 then C.steel:Lerp(C.ink, 0.2) else TINT[tier]:Lerp(C.white, 0.45) -- (steel made lighter is a white square)
	local tile = Ui.frame({ Parent = parent, Position = position, Size = size, BackgroundColor3 = back, ZIndex = z }, { Ui.corner(10), Ui.stroke(2) })
	View.picture(Ui.new("ViewportFrame", { Parent = tile, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ImageColor3 = if dark then C.ink else C.white, Ambient = Color3.fromRGB(180, 178, 190), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-0.4, -1, 0.7), ZIndex = z + 1 }), id)
	return tile
end

-- What is behind a box, design by design: its picture on its rarity's colour, the name on its tip. A page at a time: every picture is a model.
-- The models stay until the builder closes: a page seen before is there at once.
local oddsAt = 1 -- the page
local ACROSS, DOWN, TILE = 9, 3, 62 -- (a tile is a target: over 44 px on the smallest phone)
local function oddsPages(owned)
	local pages = {}
	for tier, rarity in F.rarities do
		local line, held = {}, {}
		for _, box in F.boxes do
			table.insert(line, Ui.translate(box.name) .. " " .. percent(F.share(box, tier)))
		end
		for _, item in F.items do
			if item.tier == tier and not item.retired then
				table.insert(held, item)
			end
		end
		for from = 1, #held, ACROSS * DOWN do
			table.insert(pages, { head = Ui.format("Rarity", "%s: chance of each one below", Ui.translate(rarity.name)), odds = table.concat(line, "   "),
				items = table.move(held, from, math.min(#held, from + ACROSS * DOWN - 1), 1, {}) })
		end
	end
	local chances, left = Pets.odds(owned), {}
	for _, pet in Pets.items do
		if chances[pet.id] then
			table.insert(left, pet)
		end
	end
	if #left > 0 then
		table.insert(pages, { head = Ui.translate("Pet Box: one pet you don't have yet"), odds = "", items = left, chances = chances })
	end
	oddsAt = math.clamp(oddsAt, 1, #pages)
	return pages
end

local function details(face, H)
	local pages = oddsPages(H.profile.pets)
	local grid = Ui.frame({ Name = "Details", Parent = face, Position = px(16, 74), Size = px(708, 254), ZIndex = 5 })
	-- (a line each: side by side the last box's chance was cut off)
	local head = H.label(grid, "", 0, -2, 708, 26, 20, font.print, C.ink, LEFT)
	local odds = H.label(grid, "", 0, 24, 708, 22, 17, font.key, C.tealLo, LEFT)
	local count = H.label(face, "", 414, 20, 84, 36, 18, font.key)
	head.AutoLocalize, odds.AutoLocalize, count.AutoLocalize = false, false, false
	head.Name, odds.Name, count.Name = "Head", "Odds", "Count"
	local tiles
	local function draw()
		if tiles then
			tiles:Destroy()
		end
		local page = pages[oddsAt]
		head.Text, odds.Text, count.Text = page.head, page.odds, oddsAt .. "/" .. #pages
		tiles = Ui.frame({ Parent = grid, Position = px(0, 50), Size = px(708, 204), ZIndex = 5 })
		for i, item in page.items do
			local tile = HudGifts.picture(tiles, item.id, px((i - 1) % ACROSS * (TILE + 18), (i - 1) // ACROSS * (TILE + 8)), px(TILE, TILE), 6)
			local chance = page.chances and percent(page.chances[item.id])
			if chance then
				H.label(tile, chance, 2, TILE - 20, TILE - 4, 18, 14, font.key).ZIndex = 9
			end
			local touch = Ui.new("TextButton", { Name = "Design" .. i, Parent = tile, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 10 })
			local show = Ui.tip(touch, item.name, F.rarities[item.tier].name)
			touch.Activated:Connect(function() show(4) end) -- (a finger has no hover)
		end
		View.prepare(pages[oddsAt % #pages + 1].items) -- the next page, while this one is looked at
	end
	local function turn(by: number)
		oddsAt = (oddsAt - 1 + by) % #pages + 1
		draw()
	end
	H.key(face, "Prev", "<", 340, 8, 70, 60, "paper", function() turn(-1) end)
	H.key(face, "Next", ">", 502, 8, 70, 60, "paper", function() turn(1) end)
	draw()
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

-- Everybody they have or could have. A pet that is theirs goes out into the salon, or back; the others show how likely the next box has them.
local function pets(face, H)
	local profile, sold = H.profile, HudGifts.sold()
	local owned, chances = profile.pets or {}, Pets.odds(profile.pets)
	local all, short = next(chances) == nil, Pets.BOX.price - (profile.cash or 0)
	HudGifts.purse(face, profile, 126, 8)
	local can = sold and not all and short <= 0
	local buy = H.key(face, "PetBox", if all then "ALL YOURS!" elseif sold then Ui.money(Pets.BOX.price) else "NOT SOLD HERE", 322, 8, 252, 60, if can then "glove" elseif sold and not all then "short" else "off", function() H.open(Pets.BOX.id) end)
	if sold and not all then
		buy.label.TextSize = 26
		local present = wrapped(buy.face, "pet", 48, 25, 58, 12)
		present.frame.Name = "Present"
		Art.put({ Parent = buy.face, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 84, 0.5, 0), Size = px(40, 40), ZIndex = 12 }, "coin")
		buy.label.Position, buy.label.Size = px(124, 0), UDim2.new(1, -134, 1, 0)
	end
	local back = H.key(face, "Back", "BACK", 582, 8, 74, 60, "paper", function() H.go("shop") end)
	local first = can and buy.button or nil
	Ui.beckon(buy)
	for i, pet in Pets.items do
		local mine, out = owned[pet.id], profile.pet == pet.id
		local k = H.key(face, "Pet_" .. pet.id, "", 16 + (i - 1) % 5 * 143, 74 + (i - 1) // 5 * 120, 135, 116, if out then "glove" else "paper", function()
			if mine then
				H.pet(if out then nil else pet.id)
			end
		end)
		HudGifts.picture(k.face, pet.id, px(6, 5), px(123, 62), 7, not mine)
		H.label(k.face, pet.name, 4, 68, 127, 20, 16, font.key).ZIndex = 9
		local state = H.label(k.face, if out then "PUT AWAY" elseif mine then "LET OUT" elseif sold then percent(chances[pet.id]) else F.rarities[pet.tier].name, 4, 87, 127, 19, 15, font.key, if out then C.ink elseif mine then C.tealLo else C.muted)
		state.ZIndex = 9
		Ui.tip(k.button, pet.name, F.rarities[pet.tier].name)
		first = first or (mine and k.button) or nil
		if H.fresh then
			Ui.pop(k.button, 0.7, i * 0.03)
		end
	end
	if H.notice then
		H.label(face, H.notice, 16, 315, 708, 22, 16, font.key, C.stamp)
	elseif sold and not all and short > 0 then
		local need = H.label(face, "", 16, 315, 708, 22, 16, font.key, C.stamp)
		need.AutoLocalize, need.Text = false, Ui.format("Short", "%s short", Ui.money(short))
	elseif sold and not all then
		H.label(face, "Each box has one pet you don't have yet. These are your chances.", 16, 315, 708, 22, 16, font.key)
	end
	return first or back.button
end

-- Every free box at once: beside the counter's title, and under a prize.
local function openAll(H, parent, free: number, x: number, y: number, w: number, h: number, size: number)
	local made = H.key(parent, "OpenAll", "", x, y, w, h, "glove", H.openAll)
	made.label.AutoLocalize, made.label.Text, made.label.TextSize = false, Ui.format("OpenAll", "OPEN ALL (%d)", math.min(free, F.ALL)), size
	Ui.fitLabel(made.label)
	Ui.tip(made.button, "Open all free boxes")
	return made
end

local function shop(face, H)
	local profile, sold = H.profile, HudGifts.sold()
	local free = F.free(profile)
	View.prepare(oddsPages(profile.pets)[oddsAt].items) -- ODDS is a tap away
	HudGifts.purse(face, profile, 312, 8)
	if free > 1 then -- (in the header: the smallest phone has no height left for a row of its own)
		openAll(H, face, free, 160, 8, 144, 60, 20)
	end
	local all = H.key(face, "Details", "", 520, 8, 132, 60, "paper", function() H.go("details") end)
	Art.put({ Parent = all.face, Position = px(10, 9), Size = px(36, 36), ZIndex = 12 }, "info")
	all.label.Text, all.label.Position, all.label.Size = "ODDS", px(48, 0), UDim2.new(1, -56, 1, 0)
	local first
	local boxes = table.clone(F.boxes)
	table.insert(boxes, Pets.BOX :: any)
	for i, box in boxes do
		local card = Ui.frame({ Name = "Card" .. i, Parent = face, Position = px(16 + (i - 1) * 179, 80), Size = px(171, 236), BackgroundColor3 = C.wax, ZIndex = 4 }, { Ui.corner(18), Ui.stroke(3) })
		local pet = box == Pets.BOX
		local gives = box.id == "ribbon" and free > 0
		local present = wrapped(card, box.id, if pet then 86 else 64, if pet then 86 else 104, if pet then 150 else 124, 5)
		if not pet then
			local ask = H.key(card, "Info" .. i, "", 105, 6, 60, 60, "paper", function() end)
			local show = Ui.tip(ask.button, box.name, "One decoration, any design:", nil, odds(box))
			ask.button.Activated:Connect(function() show(6) end)
			Art.put({ Parent = ask.face, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = px(36, 36), ZIndex = 12 }, "info")
		end
		-- (the pets have a page: theirs, the ones to come with their chances, and the box)
		local can = pet or gives or (sold and (profile.cash or 0) >= box.price)
		local k = H.key(card, if pet then "Pets" else "Box" .. i, if pet then "PETS" elseif gives then "FREE" elseif sold then Ui.money(box.price) else "NOT SOLD HERE", 10, 168, 151, 60, if can then "glove" elseif sold then "short" else "off", function()
			if pet then
				H.go("pets")
			else
				H.open(box.id, gives)
			end
		end)
		if pet or gives or sold then
			k.label.TextSize = 24
			Art.put({ Parent = k.face, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = px(38, 38), ZIndex = 12 }, if pet then "paw" elseif gives then "stamp" else "coin")
			k.label.Position, k.label.Size = px(48, 0), UDim2.new(1, -54, 1, 0)
		end
		local short = box.price - (profile.cash or 0)
		if pet and sold then
			H.label(face, if next(Pets.odds(profile.pets)) then Ui.money(box.price) else "ALL YOURS!", 16 + (i - 1) * 179, 318, 171, 24, 17, font.key) -- no price on a box with nothing left in it
		elseif sold and not gives and short > 0 and not H.notice then
			local need = H.label(face, "", 16 + (i - 1) * 179, 318, 171, 24, 17, font.key, C.stamp)
			need.AutoLocalize, need.Text = false, Ui.format("Short", "%s short", Ui.money(short))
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
		if H.fresh then
			Ui.pop(card, 0.7, i * 0.06)
		end
		if can and not pet and not first then
			Ui.beckon(k)
		end
		first = first or (can and k.button) or nil
	end
	if H.notice then
		H.label(face, H.notice, 16, 318, 529, 24, 17, font.key, C.stamp)
	end
	return first
end

-- OPEN ALL's next prize, false on the last one. The keys stay where they are, so pressing the middle one again and again goes through them.
local function onward(H, gift): boolean
	if not gift.all or gift.index >= #gift.all then
		return false
	end
	gift.index += 1
	gift.id, gift.shownAt = gift.all[gift.index], nil
	H.redraw()
	return true
end

-- gift = {box, id?, since, all? = every id OPEN ALL won, index? = which of them is up, had? = the furniture before them}: the show (client/HudReel) until it is over, then the prize and what to do with it.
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
	local item, pet = F.find(gift.id), gift.box == Pets.BOX.id
	local free = F.free(H.profile)
	local more = not gift.all and not pet and free > 0
	local y = Reel.reveal(root, width, height, gift, TINT, if more then 70 else 0)
	local function line(text, at, h, size, face, color)
		local o = H.label(root, text, width / 2 - 310, at, 620, h, size, face, color)
		o.ZIndex = 30
		Ui.outline(3).Parent = o
	end
	line(item.name, y + 40, 32, 27, font.print, C.white)
	local new = not pet and (H.profile.furniture or {})[gift.id] == 1
	if gift.all then -- two of a new one in the same haul: NEW on the first
		new = not gift.had[gift.id] and table.find(gift.all, gift.id) == gift.index
	end
	line(if pet then "NEW PET!" else string.format("%s+%d%% patience", if new then "NEW!   " else "", item.mood), y + 70, 22, 17, font.key, C.star)
	if gift.all then
		line(gift.index .. " / " .. #gift.all, 12, 30, 24, font.key, C.white)
	end
	local first
	local left = width / 2 - 179
	for i, k in {
		if pet then { "LetOut", "paw", "Let it out", "glove", function() H.pet(gift.id) end } else { "Place", "hands", "Place it", "glove", function() H.place(gift.id) end },
		{ "Keep", "store", "Keep it for later", "paper", function()
			if onward(H, gift) then
				return
			end
			local tile = root:FindFirstChild("Prize")
			if tile then -- (the show's frame: the prize is in the middle of it)
				require(script.Parent:WaitForChild("Reward")).collect("gift", tile, 1, { draw = function(icon)
					HudGifts.picture(icon, gift.id, UDim2.new(), UDim2.fromScale(1, 1), 11)
				end })
			end
			H.leave()
		end },
		{ "More", "gift_ribbon", "More boxes", "paper", function() H.go("shop") end },
	} do
		local made = H.key(root, k[1], "", left + (i - 1) * 124, y + 98, 110, 62, k[4], k[5])
		made.button.ZIndex = 31
		Art.on(made, k[2], 44, k[3])
		if k[1] == "More" then
			Art.put({ Parent = made.face, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = px(44, 44), ZIndex = 13 }, "gift_ribbon_lid")
		end
		if H.fresh then
			Ui.pop(made.button, 0.5, 0.5 + i * 0.07)
		end
		if not first then
			Ui.beckon(made)
		end
		first = first or made.button
	end
	if more then
		local made = openAll(H, root, free, width / 2 - 110, y + 168, 220, 62, 24)
		made.button.ZIndex = 31
		if H.fresh then
			Ui.pop(made.button, 0.5, 0.78)
		end
	end
	return root, first
end

-- H = {key, label (HudBuild's), profile, fresh = just opened, page = "shop" | "details" | "pets", gift, notice, go(page), open(box id, free), openAll() = every free box, redraw(), place(id),
-- pet(id or nil: out in the salon), leave()}
-- Returns the panel and where a pad starts.
function HudGifts.draw(root: GuiObject, width: number, height: number, H)
	local shade = Ui.new("TextButton", { Name = "Backdrop", Text = "", AutoButtonColor = false, Selectable = false, Parent = root, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(3, 3), BackgroundColor3 = C.ink, BackgroundTransparency = if H.gift then 0.25 else 0.4, ZIndex = 20 })
	if H.gift then
		shade.Activated:Connect(function() -- a tap anywhere
			if H.gift.shown then
				onward(H, H.gift)
			else
				Reel.skip(H.gift)
			end
		end)
		return opening(shade, width, height, H, H.gift)
	end
	local holder, face = Ui.card({ Name = "Gifts", Parent = shade, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = px(740, 344), corner = 14, shadow = 8, ZIndex = 21 })
	face.Active = true
	local phone = height < 500 -- (it needs all of a phone; anywhere bigger the salon stays in view round it)
	Ui.scaleOf(holder).Scale = if phone
		then math.clamp(math.min((width - 12) / 746, (height - 4) / 348), 0.5, 1.35)
		else math.clamp(math.min(width * 0.62 / 746, height * 0.6 / 348), 0.5, 1.1)
	local many = H.page == "shop" and F.free(H.profile) > 1 -- (OPEN ALL is beside the title)
	Ui.fitLabel(H.label(face, if H.page == "details" then "WHAT'S INSIDE" elseif H.page == "pets" then "PETS" else "GIFT BOXES", 18, 8, if H.page == "pets" then 106 elseif many then 134 else 292, 60, 34, font.print, C.ink, LEFT))
	if H.fresh then
		Ui.pop(holder, 0.8)
	end
	local close = H.key(face, "Close", "", 664, 8, 60, 60, "paper", function()
		H.leave()
	end)
	Ui.glyph(close.face, "cross", 22, C.ink, nil, 12)
	local first
	if H.page == "details" then
		first = details(face, H).button
	elseif H.page == "pets" then
		first = pets(face, H)
	else
		first = shop(face, H)
	end
	return holder, first or close.button
end

return HudGifts
