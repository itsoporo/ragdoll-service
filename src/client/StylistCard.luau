-- The stylist card: who you are in this salon. A glossy card in the colour of your title: you in the dressing-room mirror, rank,
-- lifetime numbers and the stamps (the game's badges). Opens from the title and in game; anybody's in the server, and SHOW sends yours round.
-- Art: CardData, CardData2 (tools/card), no uploaded images. Numbers: Shared.Stylist, sent by server/Cards.
-- StylistCard.init() once, then StylistCard.place("title" | "game" | nil) when the screen changes (nil = no key, card shut).
local GuiService = game:GetService("GuiService")
local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Reading = require(Shared:WaitForChild("Reading"))
local Stylist = require(Shared:WaitForChild("Stylist"))
local CardTrim = require(script.Parent:WaitForChild("CardTrim"))
local Sheets = { require(script.Parent:WaitForChild("CardData")), require(script.Parent:WaitForChild("CardData2")) }
local HudPause = require(script.Parent:WaitForChild("HudPause"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local Logo = require(script.Parent:WaitForChild("Logo"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local PadLayout = require(script.Parent:WaitForChild("PadLayout"))
local Phone = require(script.Parent:WaitForChild("Phone"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local C, F = Ui.C, Ui.F
local StylistCard = {}

-- Where the key that opens the card sits: {anchor, position, size}. "pocket" = phone.
local KEYS = {
	title = { Vector2.new(0, 1), UDim2.new(0, 36, 1, -36), Vector2.new(190, 72) },
	titlePocket = { Vector2.new(0, 1), UDim2.new(0, 14, 1, -10), Vector2.new(104, 68) },
	game = { Vector2.new(1, 0), UDim2.new(1, -266, 0, PadLayout.headerY + 6), Vector2.new(84, 56) }, -- left of the book, the shop and settings
	gamePocket = { Vector2.new(1, 0), UDim2.new(1, -156, 0, 6), Vector2.new(44, 44) }, -- left of the book
}

-- Two sizes of the same card. Boxes are {x, y, w, h} in the card's own px; the rail (close, whose card, SHOW) stands right of it.
local DESK = {
	w = 1240, h = 720, corner = 30, stroke = 5, rail = 176, gap = 26, key = 60, keyText = 18,
	mirror = { 62, 22, 306, 335 }, ribbon = { 22, 322, 386, 93 }, title = 23, glove = { 296, 176, 124, 130 },
	rank = { 30, 424, 370, 76 }, rankText = 26, nextText = 16, bar = 11,
	name = { 436, 24, 770, 56 }, nameText = 46, sheet = { 436, 92, 770, 406 }, hero = { 122, 42, 18 }, rows = { 20, 24 }, pad = 18,
	trim = 14, seal = { 62, 60, 92 }, -- the bought border's width, and the seal's middle and size (client/CardTrim)
	stamps = { 30, 518, 1176, 180 }, stamp = 72, stampY = 8, hint = 20, lines = 2,
}
local PHONE = {
	w = 696, h = 356, corner = 18, stroke = 3, rail = 96, gap = 12, key = 66, keyText = 13,
	mirror = { 17, 44, 168, 184 }, ribbon = { 4, 212, 194, 47 }, title = 12, glove = { 142, 134, 62, 65 },
	rank = { 12, 268, 178, 76 }, rankText = 20, nextText = 12, bar = 9,
	name = { 208, 8, 474, 30 }, nameText = 24, sheet = { 208, 44, 474, 186 }, hero = { 56, 22, 12 }, rows = { 12, 14 }, pad = 10,
	trim = 6, seal = { 27, 27, 42 },
	stamps = { 208, 238, 474, 110 }, stamp = 66, stampY = 7, hint = 13, lines = 1,
}

local player = Players.LocalPlayer
local request, gui, scale, area, key, dot
local mode = nil -- "title" | "game" | nil
local pocket = false
local shown = nil -- the open card: {root, box, userId}
local stats = nil -- our own, as last heard
local seen = nil -- stamps we had when we last looked at our card
local note = nil
local release = nil -- the held clock, while their own card is up in the game

----------------------------------------------------------------------------------------------------
-- Art: unpacked the first time a card opens; labels made before that get their picture when it is ready
local content = {} -- [name] = Content
local waiting = {} -- {label, name}
local images = {} -- [name] = an editable one that could not be frozen: raw pixels, kept only while a card is open
local loading = false -- unpacked already, or being unpacked
local unpacking = false

-- The unfrozen pictures go with the last card; the next one unpacks them again.
local function dropArt()
	if shown or unpacking or next(images) == nil then
		return
	end
	for name, img in images do
		content[name] = nil
		img:Destroy()
	end
	table.clear(images)
	loading = false
end

local function loadArt()
	if loading then
		return
	end
	loading, unpacking = true, true
	task.spawn(function()
		local ok, err = pcall(function()
			for _, sheet in Sheets do
				local pixels = Logo.unpack(sheet)
				for _, s in sheet.sprites do
					local px = pixels()
					if content[s.name] then
						continue
					end
					local size = Vector2.new(s.w, s.h)
					local img = AssetService:CreateEditableImage({ Size = size })
					assert(img, "no image memory")
					img:WritePixelsBuffer(Vector2.zero, size, px)
					local live = Content.fromObject(img)
					local frozen = MeshBuilder.freeze(live) -- yields; gives the editable budget back to the customers
					if frozen then
						img:Destroy()
					else
						images[s.name] = img
					end
					content[s.name] = frozen or live
					for k = #waiting, 1, -1 do
						local w = waiting[k]
						if w[2] == s.name then
							w[1].ImageContent = content[s.name]
							table.remove(waiting, k)
						end
					end
				end
			end
		end)
		if not ok then
			warn("[StylistCard] no pictures, the card is text only:", err)
			table.clear(waiting)
			loading = next(images) ~= nil -- nothing made: the next card may try again
		end
		unpacking = false
		dropArt() -- (closed in the meantime)
	end)
end

local function picture(name: string, class: string, props)
	props.BackgroundTransparency, props.BorderSizePixel = 1, 0
	local label = Ui.new(class, props)
	if content[name] then
		label.ImageContent = content[name]
	else
		table.insert(waiting, { label, name })
	end
	return label
end

----------------------------------------------------------------------------------------------------
-- Numbers as the card prints them
local function short(n: number): string -- 1234567 -> "1.2M": a stat cell is narrow
	return if n >= 1e9 then string.format("%.1fB", n / 1e9) elseif n >= 1e6 then string.format("%.1fM", n / 1e6)
		elseif n >= 1e5 then string.format("%dK", n // 1e3) else (string.gsub(Ui.money(n), "%$", ""))
end

local HEROES = {
	{ "Customers", function(s) return short(s.served) end },
	{ "Shop open", function(s) return Stylist.duration(s.time) end },
	{ "Earned", function(s) return "$" .. short(s.earned) end },
	{ "Avg. rating", function(s) return if s.served > 0 then string.format("%.1f★", s.rating) else "-" end },
}
local ROWS = {
	{ "Five-star jobs", function(s) return short(s.fives) end },
	{ "Tips", function(s) return "$" .. short(s.tips) end },
	{ "Slaps", function(s) return short(s.slaps) end },
	{ "Best review", function(s) return if s.best > 0 then string.format("%d%%", s.best) else "-" end },
	{ "Best day", function(s) return "$" .. short(s.bestDay) end },
	{ "Tufts cut", function(s) return short(s.hairs) end },
	{ "Days closed", function(s) return short(s.days) end },
	{ "Franchise", function(s) return if s.franchise > 0 then "Lv " .. s.franchise else "-" end },
	{ "Pimples popped", function(s) return short(s.pops) end },
	{ "Kept waiting", function(s) return short(s.walkouts) end },
	{ "Drinks served", function(s) return short(s.drinks) end },
	{ "Oopsies", function(s) return short(s.oops) end },
}

local function stampCount(s): number
	local n = 0
	for _, b in Config.BADGES do
		n += if Stylist.has(s, b) then 1 else 0
	end
	return n
end

local function refreshDot()
	if dot then
		dot.Visible = stats ~= nil and seen ~= nil and stampCount(stats) > seen
	end
end

----------------------------------------------------------------------------------------------------
-- The card
local function box(b, props)
	props.Position, props.Size = UDim2.fromOffset(b[1], b[2]), UDim2.fromOffset(b[3], b[4])
	return props
end

-- A Roblox Plus player's card, in place of their title's colour: bands of light and dark gold.
local GOLD = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 150)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 193, 36)),
	ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 249, 205)), ColorSequenceKeypoint.new(0.7, Color3.fromRGB(226, 158, 14)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 214, 88)),
})

local function drawFace(parent: Instance, card, L, call)
	local s = card.stats
	local rank = Stylist.rank(s)
	local face = Ui.frame({ Name = "Face", Parent = parent, Size = UDim2.fromOffset(L.w, L.h), BackgroundColor3 = if card.plus then C.white else rank.color, Active = true, ZIndex = 2 }, { Ui.corner(L.corner), Ui.stroke(L.stroke) })
	-- lit from the top left, like everything rubber
	Ui.new("UIGradient", { Parent = face, Rotation = 60, Color = if card.plus then GOLD else ColorSequence.new(C.white, Color3.fromRGB(196, 186, 214)) })
	if card.plus and not GuiService.ReducedMotionEnabled then -- a glint crosses it, over everything (a Frame takes no press)
		local glint = Ui.frame({ Name = "Glint", Parent = face, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, ZIndex = 9 }, { Ui.corner(L.corner) })
		local band = Ui.new("UIGradient", { Parent = glint, Rotation = 20, Offset = Vector2.new(-1, 0), Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1), NumberSequenceKeypoint.new(0.5, 0.4), NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 1),
		}) })
		TweenService:Create(band, TweenInfo.new(1.4, Ui.SINE, Enum.EasingDirection.InOut, -1, false, 1), { Offset = Vector2.new(1, 0) }):Play()
	end
	local pattern = picture("pattern", "ImageLabel", { Parent = face, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, ImageTransparency = 0.82, ZIndex = 1 })
	Ui.corner(L.corner).Parent = pattern
	CardTrim.draw(face, card.style, L)

	-- the mirror: glass, the player, then the frame over both. Its hole is (.21, .18)-(.79, .75) of the sprite.
	local m = L.mirror
	local glass = Ui.frame(box({ m[1] + m[3] * 0.2, m[2] + m[4] * 0.17, m[3] * 0.6, m[4] * 0.6 }, { Parent = face, BackgroundColor3 = C.glass, ZIndex = 2 }), { Ui.corner(math.floor(m[3] * 0.15)) })
	Ui.new("ImageLabel", {
		Parent = glass, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop, ZIndex = 3,
		Image = string.format("rbxthumb://type=AvatarBust&id=%d&w=420&h=420", math.max(1, card.userId)),
	}, { Ui.corner(math.floor(m[3] * 0.15)) })
	picture("mirror", "ImageLabel", box(m, { Parent = face, ZIndex = 4 }))
	picture("glove", "ImageLabel", box(L.glove, { Parent = face, ZIndex = 5 }))
	local ribbon = picture("ribbon", "ImageLabel", box(L.ribbon, { Parent = face, ZIndex = 6 }))
	Ui.text({
		Name = "Title", Parent = ribbon, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.43), Size = UDim2.fromScale(0.68, 0.6), Text = string.upper(rank.name),
		FontFace = F.key, TextSize = L.title, ZIndex = 7,
	})

	local plate = Ui.frame(box(L.rank, { Parent = face, BackgroundColor3 = C.ink, BackgroundTransparency = 0.08, ZIndex = 4 }), { Ui.corner(L.pad) })
	local tall = L.rankText * 1.1
	Ui.text({ Name = "Rank", Parent = plate, Position = UDim2.fromOffset(L.pad, 4), Size = UDim2.new(1, -2 * L.pad, 0, tall), AutoLocalize = false, Text = Ui.format("Rank", "RANK %s", short(rank.n)), FontFace = F.rubber, TextSize = L.rankText, TextColor3 = C.star, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 })
	Ui.text({
		Name = "Next", Parent = plate, Position = UDim2.fromOffset(L.pad, 4 + tall), Size = UDim2.new(1, -2 * L.pad, 0, L.nextText * 1.2),
		AutoLocalize = not rank.next, Text = if rank.next then Ui.format("NextRank", "%s more to %s", short(rank.next - rank.n), Ui.translate(Stylist.RANKS[rank.index + 1].name)) else "Top of the trade!",
		TextSize = L.nextText, TextColor3 = C.paper, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5,
	})
	local track = Ui.frame({ Parent = plate, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, L.pad, 1, -8), Size = UDim2.new(1, -2 * L.pad, 0, L.bar), BackgroundColor3 = C.quote, ZIndex = 5 }, { Ui.corner(UDim.new(0.5, 0)) })
	Ui.frame({ Name = "Fill", Parent = track, Size = UDim2.fromScale(math.max(0.04, rank.frac), 1), BackgroundColor3 = C.star, ZIndex = 6 }, { Ui.corner(UDim.new(0.5, 0)) })

	local name = Ui.text(box(L.name, {
		Name = "Name", Parent = face, AutoLocalize = false, Text = card.name, FontFace = F.rubber, TextSize = L.nameText, TextColor3 = C.white, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4,
	}), { Ui.outline(if L == PHONE then 2 else 4) })

	do
		local w, h = if L == PHONE then 72 else 132, L.name[4] - 6
		local tag = Ui.fitLabel(Ui.text({ Name = "Staff", Parent = face, Text = "Staff", FontFace = F.key, TextSize = L.title,
			Position = UDim2.fromOffset(L.name[1] + L.name[3] - w, L.name[2] + 3), Size = UDim2.fromOffset(w, h),
			BackgroundColor3 = C.ink, BackgroundTransparency = 0, TextColor3 = C.star, ZIndex = 5 }, { Ui.corner(8) }))
		local function show(on)
			tag.Visible = on == true
			name.Size = UDim2.fromOffset(L.name[3] - (if tag.Visible then w + L.pad else 0), L.name[4])
		end
		show(card.staff)
		local owner = Players:GetPlayerByUserId(card.userId)
		if owner then
			local change = owner:GetAttributeChangedSignal("Staff"):Connect(function() show(owner:GetAttribute("Staff")) end)
			face.Destroying:Connect(function() change:Disconnect() end)
		end
	end
	if L == PHONE then
		Ui.fitLabel(name)
		Ui.fitLabel(plate.Rank)
		Ui.fitLabel(plate.Next)
		Ui.fitLabel(ribbon.Title)
	end

	-- the numbers, on paper
	local sheet = Ui.frame(box(L.sheet, { Name = "Sheet", Parent = face, BackgroundColor3 = if card.plus then Color3.fromRGB(255, 241, 188) else C.paper, ZIndex = 4 }), { Ui.corner(L.pad), Ui.stroke(3) })
	local pad, hh = L.pad, L.hero[1]
	local hw = (L.sheet[3] - pad * 5) / 4
	for i, h in HEROES do
		local tile = Ui.frame({ Parent = sheet, Position = UDim2.fromOffset(pad + (i - 1) * (hw + pad), pad), Size = UDim2.fromOffset(hw, hh), BackgroundColor3 = C.note, ZIndex = 5 }, { Ui.corner(pad * 0.7), Ui.stroke(2) })
		local value = Ui.text({ Parent = tile, Position = UDim2.fromScale(0, 0.1), Size = UDim2.fromScale(1, 0.5), Text = h[2](s), FontFace = F.key, TextSize = L.hero[2], ZIndex = 6 })
		if L == PHONE then Ui.fitLabel(value) end
		Ui.text({ Parent = tile, Position = UDim2.fromScale(0, 0.6), Size = UDim2.fromScale(1, 0.3), Text = h[1], TextSize = L.hero[3], TextColor3 = C.muted, ZIndex = 6 })
	end
	local top = hh + pad * 1.6
	local cw, rh = (L.sheet[3] - pad * 4) / 3, (L.sheet[4] - top - pad * 0.4) / 4
	for i, r in ROWS do
		local col, line = (i - 1) % 3, (i - 1) // 3
		local cell = Ui.frame({ Parent = sheet, Position = UDim2.fromOffset(pad + col * (cw + pad), top + line * rh), Size = UDim2.fromOffset(cw, rh), ZIndex = 5 })
		local caption = Ui.text({ Parent = cell, Size = UDim2.fromScale(1, 1), Text = r[1], TextSize = L.rows[1], TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
		local value = Ui.text({ Parent = cell, Size = UDim2.fromScale(1, 1), Text = r[2](s), FontFace = F.key, TextSize = L.rows[2], TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
		if L == PHONE then
			caption.Size = UDim2.new(1, -60, 1, 0)
			value.Position, value.Size = UDim2.new(1, -56, 0, 0), UDim2.new(0, 56, 1, 0)
			Ui.fitLabel(caption)
			Ui.fitLabel(value)
		end
		if line < 3 then
			Ui.frame({ Parent = cell, Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.paper2, ZIndex = 5 })
		end
	end

	-- the stamps; a locked one is the same picture in the dark
	local strip = Ui.frame(box(L.stamps, { Name = "Stamps", Parent = face, BackgroundColor3 = C.wax, ZIndex = 4 }), { Ui.corner(L.pad), Ui.stroke(3) })
	local per = math.ceil(#Config.BADGES / L.lines)
	local hintY = L.stampY + L.lines * L.stamp + (if L == PHONE then 7 else 4)
	local mine, busy, count = card.userId == player.UserId, false, stampCount(s)
	local hint = Ui.text({
		Name = "Hint", Parent = strip, Position = UDim2.fromOffset(pad, hintY), Size = UDim2.new(1, -2 * pad, 1, -hintY),
		AutoLocalize = false, TextSize = L.hint, ZIndex = 5,
		Text = if mine and count < #Config.BADGES then Ui.format("PinStamp", "%d of %d stamps. Select a locked stamp to pin it.", count, #Config.BADGES)
			else Ui.format("Stamps", "%d of %d stamps. Tap one to see how to earn it.", count, #Config.BADGES),
	})
	local illustrated = {}
	local rings, reading, tapped = {}, nil, nil -- reading = the stamp described now; tapped = the last one touched
	card.rings = rings -- (the card may be drawn again while a pin is on its way)
	for _, art in Sheets do
		for _, sprite in art.sprites do illustrated[sprite.name] = true end
	end
	Ui.fitLabel(hint)
	local step = (L.stamps[3] - pad) / per
	local stamps = strip
	if L == PHONE then
		-- Keep the description fixed while the full-size stamps slide past.
		step = L.stamp + 10
		stamps = Ui.new("ScrollingFrame", { Name = "BadgeList", Parent = strip, Position = UDim2.fromOffset(4, 0),
			Size = UDim2.new(1, -8, 0, hintY), CanvasSize = UDim2.fromOffset(step * #Config.BADGES + pad, 0),
			ScrollingDirection = Enum.ScrollingDirection.X, ScrollBarThickness = 3, ScrollBarImageColor3 = C.ink,
			Active = true, BorderSizePixel = 0, BackgroundTransparency = 1, ZIndex = 6 })
	end
	for i, b in Config.BADGES do
		local has = Stylist.has(s, b)
		local stamp = picture(b.id, "ImageButton", {
			Name = b.id, Parent = stamps, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(pad / 2 + ((i - 1) % per + 0.5) * step, L.stampY + L.stamp / 2 + (i - 1) // per * L.stamp), Size = UDim2.fromOffset(L.stamp, L.stamp),
			Rotation = if has then (i * 37) % 13 - 6 else 0, ImageColor3 = if has then C.white else Color3.fromRGB(74, 66, 104), ImageTransparency = if has then 0 else 0.35, AutoButtonColor = false, ZIndex = 6,
		})
		if not illustrated[b.id] then -- new stamps may arrive before their pictures
			Ui.fitLabel(Ui.text({ Parent = stamp, Size = UDim2.fromScale(1, 1), Text = b.name, TextWrapped = true, TextSize = L.hint, TextColor3 = if has then C.tealLo else C.muted, ZIndex = 7 }))
		end
		if mine and not has then -- a frame of its own: a corner on the picture would cut the stamp round
			rings[b.id] = Ui.frame({ Name = "Pinned", Parent = stamp, Size = UDim2.fromScale(1, 1), Visible = card.pin == b.id, ZIndex = 7 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(4, C.stamp) })
		end
		local function describe()
			reading = b.id
			local have = Stylist.progress(s, b)
			local how = if b.id == "grand_opening" then Ui.format("GrandOpening", "Turn %s into the %s.", Ui.translate("The Dump"), "Floppy Grand Spa") else Ui.translate(b.how)
			local name = if card.pin == b.id then Ui.format("PinnedStamp", "%s pinned. Select again to unpin.", Ui.translate(b.name)) else Ui.translate(b.name)
			hint.Text = name .. " · " .. how .. (if has then " " .. Ui.translate("Done!") elseif have then Ui.format("StampProgress", " (%s of %s)", short(have), short(b.n)) else "")
		end
		if card.pin == b.id then describe() end
		stamp.SelectionGained:Connect(describe)
		stamp.MouseEnter:Connect(describe)
		stamp.Activated:Connect(function(input)
			describe()
			Ui.sfx("pick", 0.4)
			local k = Ui.scaleOf(stamp)
			k.Scale = 0.85
			Ui.tw(k, 0.25, { Scale = 1 }, Ui.BACK)
			if not mine or has or busy then return end
			local again = tapped == b.id
			tapped = b.id
			if input and input.UserInputType == Enum.UserInputType.Touch and not again then -- no hover on a phone: the first tap only reads
				if card.pin ~= b.id then
					hint.Text ..= " " .. Ui.translate("Tap again to pin it.")
				end
				return
			end
			busy = true
			local ok, id = call("pin", { edition = card.edition, id = b.id, on = card.pin ~= b.id })
			busy = false
			if ok then
				card.pin = id
				for key, ring in card.rings do ring.Visible = key == id end
			end
			if not stamp.Parent then return end -- closed or viewing another player
			if not ok then
				hint.Text = Ui.translate("Couldn't update the pin. Try again.")
			elseif reading == b.id then
				describe()
			end
		end)
	end
	return face
end

local function hold(on: boolean)
	if on and not release and mode == "game" and not Lobby.many() and Lobby.mode() ~= "compete" then
		release = HudPause.hold()
		-- said on the shade, as the pause sheet says it
		shown.paused = Ui.plate({ Name = "Paused", Parent = shown.root, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 208), Text = "TIMER PAUSED", FontFace = F.rubber, TextSize = 24, ZIndex = 40 })
	elseif not on and release then
		release()
		release = nil
		if shown and shown.paused then
			shown.paused:Destroy()
			shown.paused = nil
		end
	end
end

function StylistCard.close()
	if shown then
		hold(false)
		shown.root:Destroy()
		shown = nil
		for i = #waiting, 1, -1 do -- labels of a card that is gone
			if not waiting[i][1]:IsDescendantOf(gui) then
				table.remove(waiting, i)
			end
		end
		dropArt()
		gui.DisplayOrder = if mode == "title" then 8 else 4
	end
end

local function call(kind: string, arg)
	if not request then
		return nil, "Still loading"
	end
	local ok, a, b = pcall(request.InvokeServer, request, kind, arg)
	if not ok then
		return nil, "Couldn't reach the salon"
	end
	return a, b
end

local open -- (userId, card?)

local function draw(card, L)
	local holder = shown.box
	holder:ClearAllChildren()
	Ui.new("UIScale", { Parent = holder })
	Ui.frame({ Name = "Shadow", Parent = holder, Position = UDim2.fromOffset(L.stroke * 2, L.stroke * 2), Size = UDim2.fromOffset(L.w, L.h), BackgroundColor3 = C.ink, BackgroundTransparency = 0.55, ZIndex = 1 }, { Ui.corner(L.corner) })
	if card then
		drawFace(holder, card, L, call)
		if card.userId == player.UserId then
			stats, seen = card.stats, stampCount(card.stats)
			refreshDot()
		end
	else
		local face = Ui.frame({ Name = "Face", Parent = holder, Size = UDim2.fromOffset(L.w, L.h), BackgroundColor3 = C.paper, Active = true, ZIndex = 2 }, { Ui.corner(L.corner), Ui.stroke(L.stroke) })
		shown.message = Ui.text({ Parent = face, Size = UDim2.fromScale(1, 1), Text = "Finding the card...", TextSize = L.nameText * 0.6, ZIndex = 3 })
	end

	-- the rail
	local x, y = L.w + L.gap, 0
	local railParent = holder
	if pocket then
		railParent = Ui.new("ScrollingFrame", { Parent = holder, Name = "Players", Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(L.rail, L.h),
			AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y, Active = true, BorderSizePixel = 0, BackgroundTransparency = 1, ScrollBarThickness = 3, ZIndex = 5 })
		x, y = 3, 3
	end
	local function rail(p)
		p.Parent, p.Position, p.Size, p.textSize, p.font, p.ZIndex = railParent, UDim2.fromOffset(x, y), UDim2.fromOffset(p.w or (L.rail - x * 2), L.key), L.keyText, F.key, 5
		y += L.key + L.gap * 0.6
		return Ui.key(p)
	end
	Ui.glyph(rail({ Name = "Close", w = L.key, onClick = StylistCard.close }).face, "cross", L.key * 0.38, C.ink, nil, 10)
	local others = 0
	local list = Lobby.crew() -- who works in the salon on screen
	for _, p in list do
		others += if p.id ~= player.UserId then 1 else 0
	end
	for _, p in if others > 0 then list else {} do
		local k = rail({
			Name = "Tab", autoLocalize = p.id == player.UserId, text = if p.id == player.UserId then "YOU" else p.name, variant = if p.id == shown.userId then "glove" else "paper",
			onClick = function()
				open(p.id)
			end,
		})
		if pocket then
			Ui.fitLabel(k.label)
		else
			k.label.TextWrapped, k.label.TextTruncate = false, Enum.TextTruncate.AtEnd
		end
	end
	if card and card.userId == player.UserId then -- bought decoration: only where there is some to have
		local here = shown
		if CardTrim.offered(function()
			if shown == here and here.userId == player.UserId then
				draw(card, L) -- its price came in
			end
		end) then
			rail({ Name = "Trim", text = "DECORATE", onClick = function()
				CardTrim.open(card, Stylist.rank(card.stats).color, function(style)
					return call("style", style)
				end, function()
					if shown == here and here.userId == player.UserId then
						open(player.UserId) -- as the server has it now
					end
				end)
			end })
		end
	end
	if others > 0 and card and card.userId == player.UserId then
		local k
		k = rail({
			Name = "Show", text = "SHOW ALL",
			onClick = function()
				local ok = call("show")
				if k.button.Parent then
					k.label.Text = if ok then "SENT!" else "WAIT..."
					if not ok then
						k.shake()
					end
					task.wait(1.5)
					k.label.Text = "SHOW ALL"
				end
			end,
		})
	end
end

-- Opens the card of `userId`; `card` = already here (somebody showed it to us).
function open(userId: number, card)
	local L = if pocket then PHONE else DESK
	local fresh = shown == nil
	if fresh then
		local root = Ui.new("TextButton", { Name = "Card", Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.ink, BackgroundTransparency = 0.45, Position = UDim2.fromOffset(-200, -200), Text = "", AutoButtonColor = false, Selectable = false, ZIndex = 20 }) -- (the dim runs on past the safe area, like the pause sheet's: stopped there it was a grey box)
		root.Size = UDim2.new(1, 400, 1, 400)
		root.Activated:Connect(StylistCard.close)
		local w = L.w + L.gap + L.rail
		-- the card is centred and its rail hangs off the right, as far as the screen has room for that
		local aside = math.clamp(gui.AbsoluteSize.X / scale.Scale / 2 - w / 2 - 8, 0, (L.gap + L.rail) / 2)
		shown = { root = root, box = Ui.frame({ Parent = root, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, aside, 0.5, 0), Size = UDim2.fromOffset(w, L.h) }) }
		PadFocus.menu(shown.box, StylistCard.close)
		gui.DisplayOrder = 8 -- over the title and the touch buttons
		Ui.sfx("whoosh", 0.35, 1.2)
	end
	loadArt() -- (after `shown`: pictures that cannot be frozen are dropped while no card is up)
	if note then
		note:Destroy()
		note = nil
	end
	local mine = shown
	mine.userId = userId
	hold(userId == player.UserId)
	draw(card, L)
	if fresh and not GuiService.ReducedMotionEnabled then
		local k = Ui.scaleOf(mine.box)
		k.Scale = 0.8
		Ui.tw(k, 0.35, { Scale = 1 }, Ui.BACK)
	end
	local function railIn() -- its keys, one after the other, with the card itself
		if fresh then
			Ui.cascade(mine.box:FindFirstChild("Players") or mine.box, 0.6, "TextButton")
		end
	end
	if card then
		railIn()
	else
		task.spawn(function()
			local got, message = call("get", userId)
			if shown ~= mine or mine.userId ~= userId then
				return -- shut, or turned to somebody else meanwhile
			elseif got then
				draw(got, L)
				railIn()
			else
				mine.message.Text = message or "They just left"
			end
		end)
	end
end

----------------------------------------------------------------------------------------------------
-- Their own card, from the owner's test menu (which cannot require this module: it is required here).
function HudPause.card()
	open(player.UserId)
end

-- The key, and the note when somebody shows theirs
local function layout()
	local vp = workspace.CurrentCamera.ViewportSize
	pocket = UserInputService.PreferredInput == Enum.PreferredInput.Touch or (vp.Y < 500 and PadLayout.margin() == 0)
	local L = if pocket then PHONE else DESK
	gui.ScreenInsets = if pocket then Enum.ScreenInsets.CoreUISafeInsets else Enum.ScreenInsets.DeviceSafeInsets
	local safe = gui.AbsoluteSize
	if safe.X <= 0 or safe.Y <= 0 then
		return
	end
	local size = if pocket then Phone.scale(safe) else math.clamp(vp.Y / 1080, 0.75, 1.3) -- the HUD's
	size = PadLayout.fit(gui, size)
	scale.Scale = math.min(size, safe.X / (L.w + 2 * (L.gap + L.rail) + (if pocket then 16 else 80)), safe.Y / (L.h + (if pocket then 36 else 18)))
	if pocket then -- a stamp is still a 44 pt target on the smallest phone
		scale.Scale = math.max(scale.Scale, math.min(44 / L.stamp, safe.Y / (L.h + 18)))
	end
	StylistCard.close()
	if mode == "title" then -- match the title's layer (HUD modalScale)
		size = if pocket then Phone.paper(safe) else math.min(size, vp.X / 1720, vp.Y / 990)
	elseif not pocket then
		size = PadLayout.fit(gui, PadLayout.desktop(safe))
	end
	if key then
		key.button:Destroy()
		key = nil
	end
	if not mode then
		dot = nil
		return
	end
	local at = KEYS[mode .. (if pocket then "Pocket" else "")]
	key = Ui.key({
		Name = "CardKey", Parent = area, AnchorPoint = at[1], Position = at[2], Size = UDim2.fromOffset(at[3].X, at[3].Y), text = if mode == "title" then "MY CARD" else "CARD",
		textSize = if mode == "title" then (if pocket then 16 else 28) elseif pocket then 13 else 18,
		font = if mode == "title" then F.comic else nil, labelStroke = if mode == "title" then (if pocket then 2 else 3) else nil, -- as PUNCH IN's neighbours
		onClick = function()
			open(player.UserId)
		end,
	})
	PadFocus.shortcut(key.button, mode == "title")
	-- on a squarer window this layer is smaller than the HUD's: the key keeps the HUD's size and place, or it ran under the book
	local k, pos = size / scale.Scale, at[2]
	if pocket and mode == "title" then -- the mirror of INVITE on the title's 390-high picture (HudTitle)
		pos = UDim2.new(0, (safe.X / size - 1920 * 390 / 1080) / 2 + 15, 1, -((safe.Y / size - 390) / 2 + 42))
	end
	key.button.Position = UDim2.new(pos.X.Scale, pos.X.Offset * k, pos.Y.Scale, pos.Y.Offset * k)
	Ui.scaleOf(key.button).Scale = k
	dot = Ui.circle(key.button, if pocket then 16 else 22, C.stamp, UDim2.new(1, -4, 0, 4), 2, 12)
	dot.Name = "NewStamp"
	refreshDot()
end

function StylistCard.place(where: string?)
	mode = where
	gui.DisplayOrder = if mode == "title" then 8 else 4
	layout()
	if note and mode ~= "game" then
		note:Destroy()
		note = nil
	end
end

-- A note beside the face with one key on it: act() when it is pressed, gone by itself otherwise. False if this is no moment for one.
-- short = what a phone's key says (there is no room for the words).
function StylistCard.note(words: string, label: string, short: string, color: Color3, act: () -> ()): boolean
	if mode ~= "game" or shown then
		return false -- not over the title, a result or a card somebody is reading
	end
	if note then
		note:Destroy()
		note = nil
	end
	if pocket then
		Phone.showCard("", act, short)
		return true
	end
	local holder, face = Ui.card({
		Name = "CardNote", Parent = gui, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -216, 0, 210), Size = UDim2.fromOffset(420, 96), -- beside the face
		corner = 12, color = color, ZIndex = 10,
	})
	note = holder
	Ui.text({ Parent = face, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -140, 1, 0), AutoLocalize = false, Text = words, TextSize = 20, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 11 })
	local key = Ui.key({ Parent = face, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(104, 56), text = label, textSize = 18, ZIndex = 12, onClick = function()
		if note == holder then
			note = nil
			holder:Destroy()
		end
		act()
	end })
	PadFocus.shortcut(key.button)
	Ui.sfx("ding", 0.4, 1.3)
	task.delay(math.max(6, Reading.seconds(words)), function() -- (and time to press the key)
		if note == holder then
			note = nil
		end
		holder:Destroy()
	end)
	return true
end

local function onShown(card)
	StylistCard.note(Ui.format("ShowCard", "%s shows you their stylist card!", card.name), "LOOK", Ui.format("Look", "LOOK  %s", card.name), Stylist.rank(card.stats).color:Lerp(C.white, 0.45), function()
		open(card.userId, card)
	end)
end

function StylistCard.init()
	gui = Ui.new("ScreenGui", {
		Name = "StylistCard", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 4,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, Parent = player:WaitForChild("PlayerGui"),
	})
	scale = Ui.new("UIScale", { Parent = gui })
	area = PadLayout.canvas(gui)
	layout()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
	task.spawn(function()
		local remotes = Net.get().Op.Parent
		request = remotes:WaitForChild("CardRequest")
		remotes:WaitForChild("CardEvent").OnClientEvent:Connect(onShown)
		Net.get().Shop.OnClientEvent:Connect(function(kind, prof)
			if kind == "profile" and type(prof) == "table" and type(prof.life) == "table" then
				stats = Stylist.stats(prof)
				refreshDot()
			end
		end)
		while not seen do -- the stamps they came with are no news
			local card = call("get", player.UserId)
			if card then
				seen, stats = seen or stampCount(card.stats), stats or card.stats
			else
				task.wait(3)
			end
		end
		refreshDot()
	end)
end

return StylistCard
