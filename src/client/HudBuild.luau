-- The builder: HudBuild.open(onClose). A free camera over the salon (client/BuildCam) with a drawer of decorations at the right, its
-- kinds as tabs down its edge, and gift boxes (client/HudGifts). A picked piece hangs on the pointer over a patch of grid, teal where
-- it may stand, red where it may not. A piece in the room that is picked out wears its keys: turn, drag, store.
-- Everything here is a preview by Shared.Furnishings' rules; the server decides again ("furnish").
-- Modes: tray, carry (a piece in hand), piece (one picked out), gifts.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local F = require(Shared:WaitForChild("Furnishings"))
local Net = require(Shared:WaitForChild("Net"))
local R = require(Shared:WaitForChild("ReactionRules"))
local Art = require(script.Parent:WaitForChild("HudArt"))
local Cam = require(script.Parent:WaitForChild("BuildCam"))
local Gifts = require(script.Parent:WaitForChild("HudGifts"))
local Input = require(script.Parent:WaitForChild("Input"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local Reel = require(script.Parent:WaitForChild("HudReel"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local View = require(script.Parent:WaitForChild("DecorView"))

local HudBuild = {}
local player = Players.LocalPlayer
local C, font, TINT = Ui.C, Ui.F, Gifts.TINT
local px = UDim2.fromOffset
local LEFT = Enum.TextXAlignment.Left
local MID = Vector2.new(0.5, 0.5)
local KEY = 60 -- the smallest key: 44 px on the smallest phone (its scale is 0.74)
local DRAWER, WIDE, CARD, HEAD = 272, 122, 112, 62
local KINDS = { "seating", "tables", "shelves", "gaming", "trees", "plants", "lamps", "candles", "prints", "clocks", "fans", "purifiers", "screens", "tanks", "trophies" }
local PICTURE = { seating = "couch", tables = "table", shelves = "bookshelf", gaming = "gamepad", trees = "palm", lamps = "lamp", plants = "plant", candles = "candle", prints = "picture", clocks = "clock", fans = "deskfan", purifiers = "purifier", screens = "screen", tanks = "fishtank", trophies = "trophy" }
local STEPS = { F.CELL, 2 } -- the fine grid and the coarse one, studs
local profile, menu
local coarse = false -- the grid in use
local draw, submit

local function label(parent, text, x, y, w, h, size, face, color, align)
	local o = Ui.text({
		Parent = parent, Text = text, Position = px(x, y), Size = px(w, h), ZIndex = 8, TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = color or C.ink, FontFace = face or font.body, TextXAlignment = align or Enum.TextXAlignment.Center,
	})
	o.TextSize = size -- has its own scale independent of the HUD
	return o
end

local function key(parent, name, text, x, y, w, h, variant, fn)
	local owner, page = menu, menu.root
	local k = Ui.key({
		Parent = parent, Name = name, text = text, Position = px(x, y), Size = px(w, h),
		font = font.key, variant = variant, ZIndex = 5, onClick = function()
			if menu == owner and not owner.pending and owner.root == page then
				fn()
			end
		end,
	})
	k.label.TextSize = 20
	return k
end

local function arrow(parent, name, x, y, dir, fn)
	local k = key(parent, name, "", x, y, KEY, KEY, "paper", fn)
	Ui.glyph(k.face, if dir < 0 then "left" else "right", 22, C.ink, nil, 9)
	return k
end

local function cross(parent, name, x, y, fn)
	local k = key(parent, name, "", x, y, KEY, KEY, "paper", fn)
	Ui.glyph(k.face, "cross", 20, C.ink, nil, 9)
	return k
end

local function pad(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end
local function icon(parent, name, x, y, art, variant, title, body, fn, side)
	return Art.on(key(parent, name, "", x, y, KEY, KEY, variant, fn), art, 42, title, body, side, if name == "Move" then "Move" else nil)
end

----------------------------------------------------------------------------------------------------
local function close()
	local m = menu
	if not m then return end
	menu = nil
	View.preview(nil)
	View.mark(nil)
	View.unpictured()
	Cam.close()
	m.gui:Destroy()
	Input.setEnabled(true, "building")
	if m.onClose then m.onClose() end
end

local function home()
	menu.mode, menu.hand, menu.piece, menu.gift, menu.notice = "tray", nil, nil, nil, nil
	draw()
end

local function fold()
	menu.folded = not menu.folded
	draw()
end

-- The how-to card. It comes up by itself the first time only, and leaves by its cross or after 3 s of walking about.
local function shutHelp()
	menu.help, menu.walked = false, nil
	draw()
	if not profile.builderSeen then
		profile.builderSeen = true
		local req = Net.get().Request
		task.spawn(pcall, req.InvokeServer, req, "builderSeen", true)
	end
end

local function back()
	local m = menu
	if m.gift and not m.gift.shown then
		Reel.skip(m.gift)
	elseif m.pending then
		return
	elseif m.mode == "gifts" and m.counter == "details" then
		m.counter = "shop"
		draw()
	elseif m.mode == "carry" and m.hand.from then
		m.mode, m.piece, m.hand = "piece", m.hand.from, nil
		draw()
	elseif m.mode ~= "tray" then
		home()
	elseif m.folded then
		fold()
	else
		close()
	end
end

local function select(k: string)
	menu.mode, menu.piece, menu.hand, menu.notice = "piece", k, nil, nil
	draw()
end

-- Takes a piece in hand: a new one out of the tray, or one that stands (from).
local function lift(id: string, turn: number, from: string?)
	local m = menu
	m.mode, m.piece, m.notice = "carry", nil, nil
	m.hand = { id = id, turn = turn, from = from, to = from, since = os.clock() }
	draw()
end

-- Fresh snapshots can have the same pieces, even when the rest of the profile changed.
local function sameRows(a, b)
	if a == b then return true end
	if not a or not b then return false end
	for k, row in a do
		local other = b[k]
		if not other or row.uid ~= other.uid or row.id ~= other.id or row.turn ~= other.turn then return false end
	end
	for k in b do
		if not a[k] then return false end
	end
	return true
end

local function carry(m, layout, wide)
	local h, lit = m.hand, m.lit
	local owned = (profile.furniture or {})[h.id]
	if lit and lit.id == h.id and lit.from == h.from and lit.turn == h.turn and lit.step == wide
		and lit.count == layout.count and lit.owned == owned and sameRows(lit.places, layout.places) and sameRows(lit.placed, profile.placed) then
		return
	end
	m.lit = { id = h.id, from = h.from, turn = h.turn, step = wide, count = layout.count, owned = owned, places = layout.places, placed = profile.placed }
	Cam.carry(F.byId[h.id].mount, F.zones(profile, layout, player.UserId, h.id, h.from, h.turn, wide))
end

-- Where the pointer wants it, and whether it may stand there. Only draws when something changed.
local function follow(m)
	local h, layout = m.hand, Lobby.shared.furniture
	local wide = STEPS[if coarse then 2 else 1]
	if h.stale or h.turn ~= h.shown then
		carry(m, layout, wide)
	end
	h.ray = Cam.ray() or h.ray or Cam.ray(true)
	local to = (h.ray and F.aim(h.id, h.turn, h.ray.Origin, h.ray.Direction, wide)) or h.to
	if to == h.to and h.turn == h.shown and not h.stale then
		return
	end
	h.to, h.shown, h.stale = to, h.turn, false
	if not to then
		View.preview(nil)
		Cam.grid()
		return
	end
	h.why = F.check(profile, layout, player.UserId, h.id, h.from, to, h.turn)
	local here = layout.places[h.from]
	View.preview({ id = h.id, turn = h.turn, to = to, hide = if here and here.uid == player.UserId then h.from else nil, ok = h.why == nil })
	Cam.grid(h.id, h.turn, to, h.why == nil, wide)
	m.line.Text, m.line.Visible = h.why or "", h.why ~= nil
	if m.place then
		m.place.set(if h.why then "off" else "glove")
	end
end

local function put()
	local h = menu.hand
	if h.to and not h.why and not menu.pending then
		submit({ action = "place", id = h.id, from = h.from, turn = h.turn, to = h.to }, "Place", function()
			select(h.to)
		end)
	end
end

local function turn(dir: number)
	local m = menu
	if m.pending then
		return
	elseif m.mode == "carry" then
		m.hand.turn = (m.hand.turn + dir) % F.turns(F.byId[m.hand.id])
	elseif m.mode == "piece" then
		local row = profile.placed[m.piece]
		local n = F.turns(F.byId[row.id])
		for step = 1, n - 1 do -- the next way round that has room
			local to = (row.turn + dir * step) % n
			if not F.check(profile, Lobby.shared.furniture, player.UserId, row.id, m.piece, m.piece, to) then
				submit({ action = "place", id = row.id, from = m.piece, to = m.piece, turn = to }, "Turn", draw)
				return
			end
		end
		m.notice = "No room to turn it here"
		draw()
	end
end

local function store()
	local m = menu
	local k = if m.mode == "piece" then m.piece elseif m.mode == "carry" then m.hand.from else nil
	if k and not m.pending then
		submit({ action = "store", id = profile.placed[k].id, from = k }, "Store", home)
	end
end

-- The other grid; a piece in hand clicks over to it.
local function step()
	coarse = not coarse
	draw()
end

-- A press on the piece that is picked out takes it along until it is let go.
local function grab(): boolean
	local m = menu
	if m.mode ~= "piece" or m.pending then
		return false
	end
	local ray = Cam.ray()
	local row = profile.placed[m.piece]
	if not row or not ray or F.pick(Lobby.shared.furniture, ray.Origin, ray.Direction) ~= m.piece then
		return false
	end
	lift(row.id, row.turn, m.piece)
	return true
end
local function drop()
	local m = menu
	if m.mode == "carry" and not m.pending then
		follow(m)
		if m.hand.to ~= m.hand.from then -- (let go where it was: it stays in hand, and the next click puts it down)
			put()
		end
	end
end

local function click()
	local m = menu
	if m.pending or m.mode == "gifts" then
		return
	elseif m.mode == "carry" then
		-- (the press that took it out of the tray is not the one that puts it down; a finger has the PLACE key)
		if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch and os.clock() - m.hand.since > 0.25 then
			follow(m)
			put()
		end
		return
	end
	local ray = Cam.ray()
	local layout = Lobby.shared.furniture
	local k = ray and F.pick(layout, ray.Origin, ray.Direction)
	local row = k and layout.places[k]
	if row and row.uid ~= player.UserId then
		m.notice = "That one belongs to somebody else here"
		draw()
	elseif not row then
		if m.mode == "piece" then
			home()
		end
	elseif m.mode == "piece" and m.piece == k then
		lift(row.id, row.turn, k)
	else
		select(k)
		View.poke(k)
	end
end

----------------------------------------------------------------------------------------------------
-- What the tray shows: spare pieces, best first, then own ones that a partner's piece covers in this salon.
local function stock(m)
	local rows, cats, tiers = {}, {}, {}
	local layout = Lobby.shared.furniture
	local function add(row)
		local item = F.byId[row.id]
		cats[item.category], tiers[item.tier] = true, true
		row.item = item
		table.insert(rows, row)
	end
	for _, item in F.items do
		local n = F.available(profile, item.id)
		if n > 0 then
			add({ id = item.id, n = n })
		end
	end
	for _, k in F.ordered(profile.placed or {}) do
		local shown = layout.places[k]
		if not shown or shown.uid ~= player.UserId then
			add({ id = profile.placed[k].id, key = k })
		end
	end
	m.cat, m.tier = if cats[m.cat] then m.cat else nil, if tiers[m.tier] then m.tier else nil
	local out = {}
	for i, row in rows do
		row.i = i
		if (not m.cat or row.item.category == m.cat) and (not m.tier or row.item.tier == m.tier) then
			table.insert(out, row)
		end
	end
	table.sort(out, function(a, b)
		if a.item.tier ~= b.item.tier then
			return a.item.tier > b.item.tier
		end
		return a.i < b.i
	end)
	return out, cats, tiers, #rows
end

local function about(id: string, more: string?): string
	local item = F.byId[id]
	local air = if R.airy(id) then "\n" .. Ui.translate("Fewer sneezes.") else ""
	return Ui.format("Mood", "%s.  +%d%% patience", Ui.translate(F.rarities[item.tier].name), item.mood) .. air .. (if more then "\n" .. Ui.translate(more) else "")
end

local HELP = {
	mouse = "WASD  move\nDrag  look round\nWheel  zoom\nClick a piece  turn, move or store it\nTab  fold the drawer",
	touch = "Drag  look round\nTwo fingers  move, zoom and twist\nTap a piece  turn, move or store it",
	pad = "Sticks  move and look\nLT / RT  zoom\nY  fold the drawer\nA  pick a piece",
}

-- What stands in the salon, and the round keys at the left.
local function corner(root, m, H)
	local layout = Lobby.shared.furniture
	Art.count({ Name = "Placed", Parent = root, Position = px(12, 4), Size = px(112, KEY), art = "everything", text = layout.count .. "/" .. F.LIMIT, title = "Decorations", body = "In this salon now. " .. F.LIMIT .. " fit." })
	Art.count({ Name = "Mood", Parent = root, Position = px(130, 4), Size = px(104, KEY), art = "clock", text = "+" .. layout.mood .. "%", title = "Patience", body = "Customers wait this much longer. Different decorations add up to " .. F.MOOD .. "%." })
	icon(root, "Grid", 12, H - 12 - KEY, if coarse then "gridwide" else "gridfine", "paper", if coarse then "Big steps" else "Small steps", "How far a piece jumps on the grid", step)
	if m.mode ~= "tray" then
		return
	end
	local help = key(root, "Help", "", 12 + KEY + 8, H - 12 - KEY, KEY, KEY, "paper", function()
		if m.help then
			shutHelp()
		else
			m.help = true -- asked for: it stays until crossed out
			draw()
		end
	end)
	Art.put({ Parent = help.face, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = px(38, 38), ZIndex = 12 }, "info")
	if not m.help then
		return
	end
	local pref = UserInputService.PreferredInput
	local text = if pref == Enum.PreferredInput.Touch then HELP.touch elseif pad() then HELP.pad else HELP.mouse
	local touch = pref == Enum.PreferredInput.Touch
	local high = (if touch then 82 else 60) + 24 * #string.split(text, "\n")
	local _, face = Ui.card({ Name = "HowTo", Parent = root, Position = px(12, H - 12 - KEY - 10 - high), Size = px(340, high), corner = 14, shadow = 5, ZIndex = 8 })
	face.Active = true -- blank paper is not the room behind it
	Ui.text({ Parent = face, Position = px(16, 10), Size = px(240, 28), Text = "How to build", FontFace = font.key, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9 })
	Ui.text({ Parent = face, Position = px(16, if touch then 68 else 46), Size = px(308, high - (if touch then 76 else 54)), Text = text, TextSize = 17, TextColor3 = C.quote, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 9 })
	cross(face, "HowToClose", 340 - KEY - 2, 2, shutHelp).ZIndex = 10
end

-- The drawer: till, stamps and Close on top, the pieces, the pages below; its kinds as tabs down the left edge.
local function drawer(root, m, W, H, fresh)
	local out = not m.folded
	local x = if out then W - 12 - DRAWER else W - 12
	local free = F.free(profile)
	-- the two keys that are always there
	local side = x - KEY - 8
	local gifts = key(root, "GiftBoxes", "", side, H - 12 - 2 * KEY - 6, KEY, KEY, "glove", function()
		m.mode, m.counter, m.notice, m.gift = "gifts", "shop", nil, nil
		draw()
	end)
	Gifts.box(gifts.face, "ribbon", KEY / 2, 25, 54, 9)
	Ui.tip(gifts.button, "Gift boxes", if free > 0 then free .. " free to open" else "New decorations", "left")
	if free > 0 then
		local dot = Ui.circle(gifts.button, 26, C.stamp, px(KEY - 6, 6), 2, 14)
		dot.Name = "Free"
		label(dot, tostring(free), 0, 0, 26, 26, 16, font.key, C.white).ZIndex = 15
	end
	local flap = key(root, "Fold", "", side, H - 12 - KEY, KEY, KEY, "paper", fold)
	Ui.glyph(flap.face, if out then "right" else "left", 22, C.ink, nil, 9)
	Ui.tip(flap.button, if out then "Fold away" else "Decorations", nil, "left")
	if not out then
		cross(root, "Close", side, 10, close)
		return nil
	end

	local rows, cats, tiers, all = stock(m)
	local holder, face = Ui.card({ Name = "Drawer", Parent = root, Position = px(x, 10), Size = px(DRAWER, H - 22), corner = 18, shadow = 5 })
	face.Active = true -- blank paper is not the room behind it
	if fresh then
		holder.Position = px(x + 90, 10)
		Ui.tw(holder, if GuiService.ReducedMotionEnabled then 0 else 0.4, { Position = px(x, 10) }, Ui.BACK)
	end
	Gifts.purse(face, profile, 8, 6, "left")
	cross(face, "Close", DRAWER - KEY - 6, 6, close)

	local tabs = Ui.new("ScrollingFrame", {
		Name = "Kinds", Parent = root, Position = px(side - 6, 6), Size = px(KEY + 12, H - 12 - 2 * KEY - 6 - 12), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y, BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0, CanvasPosition = m.scroll or Vector2.zero, ZIndex = 4,
	}, { Ui.list(6), Ui.pad(6) }) -- (room for the keys' outlines)
	local function tab(i, name, art, cat)
		local k = icon(tabs, "Kind_" .. name, 0, 0, art, if m.cat == cat then "glove" else "paper", string.upper(string.sub(name, 1, 1)) .. string.sub(name, 2), nil, function()
			m.cat, m.page, m.scroll = cat, 1, tabs.CanvasPosition
			draw()
		end, "left")
		k.button.LayoutOrder = i
	end
	tab(0, "all", "everything", nil)
	for i, name in KINDS do
		if cats[name] then
			tab(i, name, PICTURE[name], name)
		end
	end

	local inner = H - 22
	local foot = inner - KEY - 8
	local first
	if #rows == 0 then
		Gifts.box(face, "ribbon", DRAWER / 2, HEAD + 70, 110, 5)
		label(face, if all == 0 then "Open a gift box!" else "None of those", 8, HEAD + 126, DRAWER - 16, 30, 21, font.key)
	end
	local deep = math.max(1, math.round((foot - HEAD - 4) / 104))
	local pitch = math.min(CARD, (foot - HEAD - 4) // deep)
	local high, fit = pitch - 6, 2 * deep
	local pages = math.max(1, math.ceil(#rows / fit))
	m.page = math.clamp(m.page, 1, pages)
	for i = 1, fit do
		local row = rows[(m.page - 1) * fit + i]
		if not row then break end
		local k = key(face, "Item" .. i, "", 10 + (i - 1) % 2 * (WIDE + 8), HEAD + 6 + (i - 1) // 2 * pitch, WIDE, high, "paper", function()
			if row.key then
				select(row.key)
			else
				lift(row.id, 0)
			end
		end)
		first = first or k.button
		Gifts.picture(k.face, row.id, px(6, 6), px(WIDE - 12, high - 18), 7)
		Ui.tip(k.button, row.item.name, about(row.id, if row.key then "Hidden here by a partner's piece" else nil), "left")
		if row.key then
			Art.put({ Parent = k.face, Position = px(WIDE - 46, 8), Size = px(36, 36), ZIndex = 12 }, "eye")
		else
			Ui.plate({ Parent = k.face, AnchorPoint = Vector2.new(1, 1), Position = px(WIDE - 10, high - 16), Size = px(0, 24), Text = "x" .. row.n, FontFace = font.key, ZIndex = 11 }).TextSize = 16
		end
		if fresh then
			Ui.pop(k.button, 0.6, i * 0.03)
		end
	end
	local function flip(by, name)
		return function()
			m.page = (m.page - 1 + by) % pages + 1
			draw(name)
		end
	end
	if pages > 1 then
		arrow(face, "Earlier", 10, foot, -1, flip(-1, "Earlier"))
		arrow(face, "Later", DRAWER - 10 - KEY, foot, 1, flip(1, "Later"))
	end
	-- rarity: a dot in its colour, all of them for any
	local rarity = key(face, "Rarity", "", (DRAWER - KEY) / 2, foot, KEY, KEY, "paper", function()
		local t = m.tier or 0
		repeat
			t += 1
		until t > #F.rarities or tiers[t]
		m.tier, m.page = if t > #F.rarities then nil else t, 1
		draw("Rarity")
	end)
	for tier, color in TINT do
		if not m.tier or m.tier == tier then
			local a = tier * 2 * math.pi / #TINT
			Ui.circle(rarity.face, if m.tier then 34 else 15, color, if m.tier then UDim2.fromScale(0.5, 0.5) else UDim2.new(0.5, 15 * math.sin(a), 0.5, -15 * math.cos(a)), 2, 12)
		end
	end
	Ui.tip(rarity.button, if m.tier then F.rarities[m.tier].name else "Any rarity", nil, "left")
	return first
end

-- The keys a piece in the room wears: round it, and with it (beside, every frame).
local RING = { TurnBack = { -98, 0 }, Turn = { 98, 0 }, Low = { 0, 92 }, Store = { 72, -78 }, Cancel = { -72, -78 } }
local function ring(root, m, keys)
	local f = Ui.frame({ Name = "Ring", Parent = root, AnchorPoint = MID, Size = px(260, 250), ZIndex = 6 })
	local made = {}
	for _, k in keys do
		local at = RING[k[1]] or RING.Low
		made[k[1]] = icon(f, k[1], 130 + at[1] - KEY / 2, 125 + at[2] - KEY / 2, k[2], k[3], k[4], k[5], k[6])
	end
	m.ring = { frame = f, half = Vector2.new(134, 130), top = 170 }
	return made
end

-- With a mouse or a pad: what the keys do, beside the piece.
local function hints(root, m, list)
	local f = Ui.frame({ Name = "Hints", Parent = root, AnchorPoint = Vector2.new(0, 0.5), Size = px(120, #list * 40), ZIndex = 6 })
	for i, h in list do
		local mouse, button, art = h[1], h[2], h[3]
		local cap = Ui.keycap(f, if pad() then button else mouse, px(0, (i - 1) * 40), nil, nil, 6)
		local x, y = cap.Size.X.Offset + 24, (i - 1) * 40 + 17
		if art then
			Art.put({ Parent = f, AnchorPoint = MID, Position = px(x, y), Size = px(32, 32), ZIndex = 6 }, art)
		else -- never mind
			Ui.glyph(f, "cross", 28, C.ink, px(x, y), 6)
			Ui.glyph(f, "cross", 18, C.stamp, px(x, y), 7)
		end
	end
	m.ring = { frame = f, half = Vector2.new(0, #list * 20), right = 110, off = 80 }
end

-- Keeps them where the piece is on the screen, inside what is free of the drawer.
local function beside(m, dt: number)
	local r = m.ring
	if not r or not r.frame.Parent then
		return
	end
	local id, turn, k
	if m.mode == "carry" then
		id, turn, k = m.hand.id, m.hand.turn, m.hand.to
	elseif m.mode == "piece" and profile.placed[m.piece] then
		id, turn, k = profile.placed[m.piece].id, profile.placed[m.piece].turn, m.piece
	end
	local site = k and F.site(k)
	local at = nil
	if site then
		local lo, hi = F.box(F.byId[id], site, turn)
		at = Cam.point((lo + hi) / 2)
	end
	r.frame.Visible = at ~= nil
	if at then
		local want = (at - m.gui.AbsolutePosition) / m.scale + Vector2.new(r.off or 0, 0)
		want = Vector2.new(math.clamp(want.X, r.half.X + 4, m.free - (r.right or r.half.X) - 4), math.clamp(want.Y, r.top or r.half.Y + 60, m.high - r.half.Y - 4))
		r.at = if r.at then r.at:Lerp(want, 1 - math.exp(-dt * 20)) else want
		r.frame.Position = px(r.at.X, r.at.Y)
	end
end

draw = function(focus: string?)
	local m = menu
	if not m or m.pending or (m.gift and m.gift.art and not m.gift.shown) then return end -- (nothing breaks into a box being opened)
	if m.mode == "piece" and not (profile.placed or {})[m.piece] then -- it went meanwhile (another device, a new slot)
		m.mode, m.piece = "tray", nil
	elseif m.mode == "carry" and m.hand.from and not (profile.placed or {})[m.hand.from] then
		m.mode, m.hand = "tray", nil
	end
	local selected = GuiService.SelectedObject
	if m.root then
		if type(focus) ~= "string" then
			focus = if selected and selected:IsDescendantOf(m.root) then selected.Name else nil
		end
		m.gui:ClearAllChildren() -- not just m.root: a second copy left behind sat on top of Fold away, its keys dead
	end
	local area = m.gui.AbsoluteSize
	local scale = math.clamp(math.min(area.X / 1000, area.Y / 600), 0.74, 1.3)
	local W, H = area.X / scale, area.Y / scale
	local root = Ui.frame({ Name = "Builder", Parent = m.gui, Size = px(W, H) })
	Ui.scaleOf(root).Scale = scale
	m.root = root

	local page = m.mode .. tostring(m.counter) .. tostring(m.folded) .. tostring(m.gift and m.gift.shown)
	local fresh = m.drawn ~= page -- (a profile that comes in does not make everything jump again)
	m.drawn, m.ring, m.place, m.scale, m.high = page, nil, nil, scale, H
	local menuRoot, first = nil, nil
	if m.mode ~= "carry" then
		m.lit = nil
		View.preview(nil)
		Cam.carry()
	end
	View.mark(m.piece)
	if m.mode == "gifts" then
		menuRoot, first = Gifts.draw(root, W, H, {
			key = key, label = label, profile = profile, page = m.counter, gift = m.gift, notice = m.notice, leave = home, fresh = fresh,
			go = function(to)
				m.counter, m.gift, m.notice = to, nil, nil
				draw()
			end,
			place = function(id) lift(id, 0) end,
			open = function(box, free)
				local gift = { box = box, since = os.clock() }
				m.gift, m.notice = gift, nil
				draw()
				Ui.sfx("whoosh", 0.45)
				submit({ action = "open", box = box, free = free or nil }, nil, function(id)
					gift.id = id
				end)
			end,
		})
	else
		-- A piece in hand gets the whole screen on a phone and on a pad.
		local wide = m.mode ~= "carry" or not (H < 500 or pad())
		m.free = if not wide then W elseif m.folded then W - KEY - 28 else W - DRAWER - KEY - 28
		corner(root, m, H)
		if wide then
			first = drawer(root, m, W, H, fresh and m.mode == "tray" and not m.settled)
			m.settled = not m.folded -- it slides in when it was not there
			if m.mode == "tray" and not m.folded then
				first, menuRoot = first or root:FindFirstChild("GiftBoxes"), root
			end
		else
			m.settled = false
		end
		m.line = Ui.plate({ Name = "Notice", Parent = root, Position = px(246, 14), Size = px(0, 36), Text = m.notice or "", Visible = m.notice ~= nil, FontFace = font.key, ZIndex = 12 })
		m.line.TextSize = 17
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		if touch then
			m.line.AutomaticSize = Enum.AutomaticSize.None
			m.line.Position, m.line.Size = px(246, 6), px(math.min(450, m.free - 254), 50)
			Ui.fitLabel(m.line)
		end
		if m.mode == "carry" then
			local h = m.hand
			if touch then
				local keys = { { "TurnBack", "turnleft", "paper", "Turn left", nil, function() turn(-1) end }, { "Turn", "turnright", "paper", "Turn right", nil, function() turn(1) end },
					{ "Place", "tick", "glove", "Put it here", nil, put } }
				if h.from then
					table.insert(keys, { "Store", "store", "stamp", "Put it away", nil, store })
				end
				m.place = ring(root, m, keys).Place
				cross(m.ring.frame, "Cancel", 130 + RING.Cancel[1] - KEY / 2, 125 + RING.Cancel[2] - KEY / 2, back)
			else
				local list = { { "Q", Enum.KeyCode.ButtonL1, "turnleft" }, { "R", Enum.KeyCode.ButtonR1, "turnright" }, { "LMB", Enum.KeyCode.ButtonA, "tick" }, { "RMB", Enum.KeyCode.ButtonB }, { "G", Enum.KeyCode.ButtonL3, if coarse then "gridfine" else "gridwide" } }
				if h.from then
					table.insert(list, { "X", Enum.KeyCode.ButtonX, "store" })
				end
				hints(root, m, list)
			end
			h.stale = true
			follow(m)
		elseif m.mode == "piece" then
			local row = profile.placed[m.piece]
			local item = F.byId[row.id]
			local shown = Lobby.shared.furniture.places[m.piece]
			if pad() then
				hints(root, m, { { "Q", Enum.KeyCode.ButtonL1, "turnleft" }, { "R", Enum.KeyCode.ButtonR1, "turnright" }, { "", Enum.KeyCode.ButtonA, "hands" }, { "X", Enum.KeyCode.ButtonX, "store" } })
			else
				ring(root, m, {
					{ "TurnBack", "turnleft", "paper", "Turn left", nil, function() turn(-1) end }, { "Turn", "turnright", "paper", "Turn right", nil, function() turn(1) end },
					{ "Move", "hands", "glove", item.name, about(row.id, "Drag it, or press to pick it up"), function() lift(row.id, row.turn, m.piece) end },
					{ "Store", "store", "stamp", "Put it away", nil, store },
				})
			end
			if not m.notice and (not shown or shown.uid ~= player.UserId) then
				m.line.Text, m.line.Visible = "Hidden here by a partner's piece", true
			end
		elseif pad() and m.folded then
			local at = (workspace.CurrentCamera.ViewportSize / 2 - GuiService:GetGuiInset() - m.gui.AbsolutePosition) / scale
			Ui.circle(root, 12, C.white, px(at.X, at.Y), 3, 4).Name = "Middle"
		end
		if fresh and m.ring then
			Ui.pop(m.ring.frame, 0.6)
		end
		beside(m, 1)
	end
	if menuRoot then
		local keep = focus and menuRoot:FindFirstChild(focus, true)
		PadFocus.menu(menuRoot, back, if keep and keep.Selectable then keep else first)
	end
end

-- Asks the server; `which` key says "..." meanwhile. done(reply) when it agreed, otherwise its reason is shown.
submit = function(arg, which: string?, done)
	local m = menu
	if not m or m.pending then return end
	arg.revision = profile.buildRevision or 0
	local id = Lobby.id
	m.pending = true
	local waiting = which and m.root:FindFirstChild(which, true)
	local text = waiting and waiting:FindFirstChild("Label", true)
	if text then
		text.Text = "..."
	end
	task.spawn(function()
		local req = Net.get().Request
		local called, ok, reply = pcall(req.InvokeServer, req, "furnish", arg, id)
		if menu ~= m then return end
		m.pending, m.notice = false, nil
		if called and ok then
			if which == "Place" then
				Ui.sfx("grab", 0.4, 0.8)
			end
			done(reply)
		else
			m.gift = nil
			m.notice = if called and type(reply) == "string" then reply else "Connection lost. Try again."
			draw()
		end
	end)
end

function HudBuild.open(onClose): boolean
	if menu or Lobby.watch or not profile or not Lobby.shared.furniture then return false end
	local screens = player:WaitForChild("PlayerGui")
	local stale = screens:FindFirstChild("SalonBuilder")
	if stale then stale:Destroy() end
	local gui = Ui.new("ScreenGui", {
		Name = "SalonBuilder", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ClipToDeviceSafeArea = false,
		DisplayOrder = 20, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = screens,
	})
	menu = { gui = gui, onClose = onClose, page = 1, mode = "tray", folded = false }
	if not profile.builderSeen then
		menu.help, menu.walked = true, 0 -- walked: seconds of moving about, while it showed itself
	end
	Input.setEnabled(false, "building")
	local _, chair = Lobby.station()
	Cam.open({
		click = click, turn = turn, cancel = function()
			if menu.mode ~= "tray" or menu.folded then
				back()
			end
		end, store = store, step = step, grab = grab, drop = drop, tray = function()
			if menu.mode == "tray" then
				fold()
			end
		end,
	}, Config.CHAIRS[chair or 1].Position)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if menu.gift then
			Reel.skip(menu.gift) -- laid out for the old size
		end
		draw()
	end)
	draw()
	return true
end

function HudBuild.isOpen()
	return menu ~= nil
end

function HudBuild.profile(p)
	profile = p
	if menu then draw() end
end

function HudBuild.layout(layout)
	View.show(layout)
	if menu then draw() end
end

function HudBuild.update(dt)
	View.update(dt)
	local m = menu
	if not m then return end
	local gift = m.gift
	if gift and gift.shown then
		Reel.shine(gift)
	elseif gift and Reel.update(gift) then
		gift.shown = true
		draw()
	end
	-- a pad that walks the keys of the tray, and anybody at the gift counter, leaves the camera alone
	Cam.listen(m.mode ~= "gifts" and not (m.mode == "tray" and not m.folded and pad()) and not GuiService.MenuIsOpen)
	Cam.update(dt)
	if m.walked then
		local now, was = workspace.CurrentCamera.CFrame, m.cf
		m.cf = now
		if was and ((now.Position - was.Position).Magnitude > 0.02 or (now.LookVector - was.LookVector).Magnitude > 0.002) then
			m.walked += dt
			if m.walked >= 3 then
				shutHelp()
			end
		end
	end
	if m.mode == "carry" and not m.pending then
		follow(m)
	elseif m.mode == "tray" or m.mode == "piece" then
		-- white round whatever a click would pick
		local ray = UserInputService.PreferredInput ~= Enum.PreferredInput.Touch and (m.folded or m.mode == "piece" or not pad()) and Cam.ray()
		local k = ray and F.pick(Lobby.shared.furniture, ray.Origin, ray.Direction, player.UserId) or nil
		View.mark(m.piece, k)
	end
	beside(m, dt)
end

HudBuild.close = close
return HudBuild
