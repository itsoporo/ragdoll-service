-- The builder: HudBuild.open(onClose). A free camera over the salon with a grid on the floor (client/BuildCam), the decorations in a
-- tray along the bottom, gift boxes at the top right (client/HudGifts). A picked piece hangs on the pointer and clicks to the grid,
-- teal where it may stand, red where it may not. Clicking a piece in the room turns, moves or stores it.
-- Everything here is a preview by Shared.Furnishings' rules; the server decides again ("furnish").
-- Modes: tray, free (tray folded), carry (a piece in hand), piece (one picked out), gifts.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local F = require(Shared:WaitForChild("Furnishings"))
local Net = require(Shared:WaitForChild("Net"))
local Cam = require(script.Parent:WaitForChild("BuildCam"))
local Gifts = require(script.Parent:WaitForChild("HudGifts"))
local Input = require(script.Parent:WaitForChild("Input"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local View = require(script.Parent:WaitForChild("DecorView"))

local HudBuild = {}
local player = Players.LocalPlayer
local C, font, TINT = Ui.C, Ui.F, Gifts.TINT
local px = UDim2.fromOffset
local LEFT = Enum.TextXAlignment.Left
local KEY = 60 -- the smallest key: 44 px on the smallest phone (its scale is 0.74)
local CARD, TRAY = 112, 188
local SURFACE = { wall = "Wall", counter = "Counter", floor = "Floor", ceiling = "Ceiling" }
local profile, menu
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
local function hint(mouse: string, touch: string, gamepad: string): string
	local pref = UserInputService.PreferredInput
	return if pref == Enum.PreferredInput.Touch then touch elseif pref == Enum.PreferredInput.Gamepad then gamepad else mouse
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

local function home(mode: string?)
	menu.mode, menu.hand, menu.piece, menu.gift, menu.notice = mode or "tray", nil, nil, nil, nil
	draw()
end

local function back()
	local m = menu
	if m.pending then
		return
	elseif m.mode == "gifts" and m.counter == "details" then
		m.counter = "shop"
		draw()
	elseif m.mode == "carry" and m.hand.from then
		m.mode, m.piece, m.hand = "piece", m.hand.from, nil
		draw()
	elseif m.mode == "tray" then
		close()
	else
		home()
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

-- Where the pointer wants it, and whether it may stand there. Only draws when something changed.
local function follow(m)
	local h = m.hand
	h.ray = Cam.ray() or h.ray or Cam.ray(true)
	local to = (h.ray and F.aim(h.id, h.turn, h.ray.Origin, h.ray.Direction)) or h.to
	if not to or (to == h.to and h.turn == h.shown and not h.stale) then
		return
	end
	local layout = Lobby.shared.furniture
	h.to, h.shown, h.stale = to, h.turn, false
	h.why = F.check(profile, layout, player.UserId, h.id, h.from, to, h.turn)
	local here = layout.places[h.from]
	View.preview({ id = h.id, turn = h.turn, to = to, hide = if here and here.uid == player.UserId then h.from else nil, ok = h.why == nil })
	m.line.Text, m.line.TextColor3 = h.why or m.help, if h.why then C.stamp else C.muted
	m.place.set(if h.why then "off" else "glove")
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

local function topBar(root, m, W)
	local layout = Lobby.shared.furniture
	local _, face = Ui.card({ Name = "Decor", Parent = root, Position = px(12, 10), Size = px(272, 58), corner = 12, shadow = 4 })
	label(face, "DECORATE", 14, 2, 130, 54, 27, font.print, C.ink, LEFT)
	label(face, layout.count .. " / " .. F.LIMIT .. " placed", 144, 7, 122, 24, 17, font.key, C.ink, LEFT)
	label(face, "+" .. layout.mood .. "% patience", 144, 29, 122, 22, 16, font.body, C.tealLo, LEFT)
	cross(root, "Close", W - 12 - KEY, 8, close)
	local free = F.free(profile, Gifts.sold())
	local k = key(root, "GiftBoxes", "GIFT BOXES", W - 280, 8, 200, KEY, "glove", function()
		m.mode, m.counter, m.notice, m.gift = "gifts", "shop", nil, nil
		draw()
	end)
	k.label.Position, k.label.Size = px(54, 0), UDim2.new(1, -58, 1, 0)
	Gifts.box(k.face, "ribbon", 32, 27, 44, 9)
	if free > 0 then
		local dot = Ui.circle(k.button, 26, C.stamp, px(196, 6), 2, 14)
		dot.Name = "Free"
		label(dot, tostring(free), 0, 0, 26, 26, 16, font.key, C.white).ZIndex = 15
	end
	Ui.plate({ Name = "Till", Parent = root, AnchorPoint = Vector2.new(1, 0), Position = px(W - 290, 22), Size = px(0, 32), Text = Ui.money(profile.cash or 0), FontFace = font.key, ZIndex = 5 }).TextSize = 19
end

local function tray(root, m, W, H)
	local rows, cats, tiers, all = stock(m)
	local _, face = Ui.card({ Name = "Tray", Parent = root, Position = px(12, H - TRAY - 12), Size = px(W - 24, TRAY), corner = 14, shadow = 5 })
	face.Active = true -- blank paper is not the room behind it
	local inner = W - 24
	-- categories, rarity, fold
	local names = {}
	for name in cats do
		table.insert(names, name)
	end
	table.sort(names)
	local chips = Ui.new("ScrollingFrame", {
		Name = "Categories", Parent = face, Position = px(8, 3), Size = px(inner - 258, KEY + 6), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X, BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0, ZIndex = 5,
	}, { Ui.list(8, true), Ui.pad(3) }) -- (room for the keys' outlines)
	table.insert(names, 1, "all")
	for i, name in names do
		local cat = if name == "all" then nil else name
		local k = key(chips, "Cat_" .. name, string.upper(name), 0, 0, 30 + #name * 13, KEY, if m.cat == cat then "glove" else "paper", function()
			m.cat, m.page = cat, 1
			draw()
		end)
		k.button.LayoutOrder, k.label.TextSize = i, 17
	end
	local rarity = key(face, "Rarity", if m.tier then string.upper(F.rarities[m.tier].name) else "ANY RARITY", inner - 242, 6, 150, KEY, "paper", function()
		local t = m.tier or 0
		repeat
			t += 1
		until t > #F.rarities or tiers[t]
		m.tier, m.page = if t > #F.rarities then nil else t, 1
		draw()
	end)
	rarity.label.TextSize = 16
	if m.tier then
		rarity.face.BackgroundColor3 = TINT[m.tier]
	end
	key(face, "Fold", "HIDE", inner - 84, 6, 74, KEY, "paper", function() home("free") end).label.TextSize = 16

	if #rows == 0 then
		label(face, if all == 0 then "Nothing in the bag" else "None of those", 20, 82, inner - 40, 40, 27, font.print)
		label(face, if all == 0 then "Open a gift box for a decoration, or click one in the room to move it." else "Try another category.", 20, 120, inner - 40, 28, 18, font.body, C.muted)
		return nil
	end
	local fit = math.floor((inner - 2 * (KEY + 14)) / CARD)
	local pages = math.ceil(#rows / fit)
	m.page = math.clamp(m.page, 1, pages)
	local left = (inner - fit * CARD) / 2
	local first
	for i = 1, fit do
		local row = rows[(m.page - 1) * fit + i]
		if not row then break end
		local item = row.item
		local k = key(face, "Item" .. i, "", left + (i - 1) * CARD + 3, 74, CARD - 6, 106, "paper", function()
			if row.key then
				select(row.key)
			else
				lift(row.id, 0)
			end
		end)
		first = first or k.button
		Gifts.picture(k.face, row.id, px(7, 6), px(CARD - 20, 66), 7)
		label(k.face, item.name, 4, 74, CARD - 14, 22, 15, font.key)
		local tag = if row.key then "HIDDEN" elseif row.n > 1 then "x" .. row.n else nil
		if tag then
			Ui.plate({ Parent = k.face, AnchorPoint = Vector2.new(1, 0), Position = px(CARD - 12, 5), Size = px(0, 22), Text = tag, FontFace = font.key, ZIndex = 11 }).TextSize = 14
		end
	end
	if pages > 1 then
		arrow(face, "Earlier", 8, 92, -1, function()
			m.page = (m.page - 2) % pages + 1
			draw("Earlier")
		end)
		arrow(face, "Later", inner - 8 - KEY, 92, 1, function()
			m.page = m.page % pages + 1
			draw("Later")
		end)
	end
	return first
end

-- The bar under a piece: turn it left and right, and what else can be done with it.
local function bar(root, W, H, name: string, line: string, warn: boolean, keys)
	local wide = 2 * (KEY + 8) + 232 + 8
	for _, k in keys do
		wide += k[3] + 8
	end
	local _, face = Ui.card({ Name = "Bar", Parent = root, Position = px((W - wide) / 2, H - 92), Size = px(wide, 78), corner = 14, shadow = 5 })
	face.Active = true
	arrow(face, "TurnBack", 8, 9, -1, function() turn(-1) end)
	label(face, name, 74, 8, 228, 34, 21, font.key)
	local words = label(face, line, 74, 40, 228, 28, 15, font.body, if warn then C.stamp else C.muted)
	arrow(face, "Turn", 308, 9, 1, function() turn(1) end)
	local x, made = 376, {}
	for _, k in keys do
		made[k[1]] = if k[2] then key(face, k[1], k[2], x, 9, k[3], KEY, k[4], k[5]) else cross(face, k[1], x, 9, k[5])
		x += k[3] + 8
	end
	return words, made
end

draw = function(focus: string?)
	local m = menu
	if not m or m.pending then return end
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
		m.root:Destroy()
	end
	local area = m.gui.AbsoluteSize
	local scale = math.clamp(math.min(area.X / 1000, area.Y / 600), 0.74, 1.3)
	local W, H = area.X / scale, area.Y / scale
	local root = Ui.frame({ Name = "Builder", Parent = m.gui, Size = px(W, H) })
	Ui.scaleOf(root).Scale = scale
	m.root = root

	local menuRoot, first = nil, nil
	if m.mode ~= "carry" then
		View.preview(nil)
	end
	View.mark(if m.mode == "piece" then m.piece else nil)
	Cam.carry(if m.mode == "carry" then F.byId[m.hand.id].mount else nil)
	if m.mode == "carry" then
		local h = m.hand
		m.help = hint("Click to place     Q / R to turn", "Drag it where you want it", "A place   LB / RB turn   B cancel")
		local keys = { { "Place", "PLACE", 124, "glove", put }, { "Cancel", nil, KEY, "paper", back } }
		if h.from then
			table.insert(keys, 2, { "Store", "STORE", 100, "stamp", store })
		end
		local line, made = bar(root, W, H, F.byId[h.id].name, m.help, false, keys)
		m.line, m.place, h.stale = line, made.Place, true
		follow(m)
	elseif m.mode == "piece" then
		local item = F.byId[profile.placed[m.piece].id]
		local shown = Lobby.shared.furniture.places[m.piece]
		local covered = not shown or shown.uid ~= player.UserId
		local line = m.notice or (if covered then "Hidden by a partner's piece" else string.format("%s   /   %s   /   +%d%%", F.rarities[item.tier].name, SURFACE[item.mount], item.mood))
		bar(root, W, H, item.name, line, m.notice ~= nil, {
			{ "Move", if pad() then "A  MOVE" else "MOVE", 112, "glove", function()
				local row = profile.placed[m.piece]
				lift(row.id, row.turn, m.piece)
			end },
			{ "Store", if pad() then "X  STORE" else "STORE", 112, "stamp", store },
			{ "Cancel", nil, KEY, "paper", back },
		})
	elseif m.mode == "gifts" then
		menuRoot, first = Gifts.draw(root, W, H, {
			key = key, label = label, profile = profile, page = m.counter, gift = m.gift, notice = m.notice, leave = home,
			go = function(page)
				m.counter, m.gift, m.notice = page, nil, nil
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
		topBar(root, m, W)
		if m.mode == "tray" then
			first = tray(root, m, W, H) or root:FindFirstChild("GiftBoxes")
			menuRoot = root
		else
			local k = key(root, "Items", if pad() then "Y  DECORATIONS" else "DECORATIONS", (W - 220) / 2, H - 76, 220, KEY, "glove", function() home() end)
			k.label.TextSize = 19
		end
		if m.notice then
			Ui.plate({ Name = "Notice", Parent = root, AnchorPoint = Vector2.new(0.5, 0), Position = px(W / 2, 78), Text = m.notice, FontFace = font.key, ZIndex = 12 }).TextSize = 18
		elseif H > 500 or m.mode == "free" then
			Ui.plate({ Name = "Help", Parent = root, AnchorPoint = Vector2.new(0.5, 1), Position = px(W / 2, H - (if m.mode == "tray" then TRAY + 22 else 88)), Text = hint(
				"WASD move     drag look     wheel zoom     click a piece to change it", "Drag to look     two fingers move and zoom     tap a piece",
				if m.mode == "tray" then "A take it     Y look round     B leave" else "Sticks move and look     LT / RT zoom     A pick a piece     B back"), FontFace = font.body, ZIndex = 4 }).TextSize = 16
		end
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
			if m.mode == "carry" then
				m.line.Text, m.line.TextColor3 = m.notice, C.stamp
			end
		end
	end)
end

function HudBuild.open(onClose): boolean
	if menu or Lobby.watch or not profile or not Lobby.shared.furniture then return false end
	local gui = Ui.new("ScreenGui", {
		Name = "SalonBuilder", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ClipToDeviceSafeArea = false,
		DisplayOrder = 20, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui"),
	})
	menu = { gui = gui, onClose = onClose, page = 1, mode = "tray" }
	Input.setEnabled(false, "building")
	local _, chair = Lobby.station()
	Cam.open({
		click = click, turn = turn, cancel = function()
			if menu.mode ~= "tray" then
				back()
			end
		end, store = store, tray = function()
			if menu.mode == "tray" then
				home("free")
			elseif menu.mode == "free" then
				home()
			end
		end,
	}, Config.CHAIRS[chair or 1].Position)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() draw() end)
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
	if gift and not gift.shown and Gifts.shake(gift) then
		gift.shown = true
		Ui.sfx("ding", 0.5, 0.9 + 0.1 * F.byId[gift.id].tier)
		draw()
	end
	-- a pad that walks the keys of the tray, and anybody at the gift counter, leaves the camera alone
	Cam.listen(m.mode ~= "gifts" and not (m.mode == "tray" and pad()) and not GuiService.MenuIsOpen)
	Cam.update(dt)
	if m.mode == "carry" and not m.pending then
		follow(m)
	end
end

HudBuild.close = close
return HudBuild
