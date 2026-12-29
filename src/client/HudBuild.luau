-- Pause menu calls HudBuild.open(onClose). One set of keys for mouse, touch and pad.
-- The player previews a piece in the actual room. Only Save/Place/Store changes the room.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local F = require(Shared:WaitForChild("Furnishings"))
local Net = require(Shared:WaitForChild("Net"))
local Input = require(script.Parent:WaitForChild("Input"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local View = require(script.Parent:WaitForChild("DecorView"))

local HudBuild = {}
local player = Players.LocalPlayer
local C, font = Ui.C, Ui.F
local px = UDim2.fromOffset
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local W, H = 820, 402
local ROWS = 3
local TINT = { C.steel, C.teal, C.glass, C.gloveHi, C.star }
local SURFACE = { wall = "Wall", counter = "Counter", floor = "Floor", ceiling = "Ceiling" }
local profile, menu
local draw, submit

local function label(parent, text, x, y, w, h, size, face, color, align)
	local o = Ui.text({
		Parent = parent, Text = text, Position = px(x, y), Size = px(w, h), ZIndex = 8,
		TextColor3 = color or C.ink, FontFace = face or font.body, TextXAlignment = align or Enum.TextXAlignment.Center,
	})
	o.TextSize = size -- has its own scale independent of the HUD
	return o
end

local function key(parent, name, text, x, y, w, h, variant, fn)
	local owner = menu
	local k = Ui.key({
		Parent = parent, Name = name, text = text, Position = px(x, y), Size = px(w, h),
		font = font.key, variant = variant, ZIndex = 5, onClick = function()
			if menu == owner and not owner.pending and parent:IsDescendantOf(owner.root) then
				fn()
			end
		end,
	})
	k.label.TextSize = 21
	return k
end

local function arrow(parent, name, x, y, w, h, dir, fn)
	local k = key(parent, name, "", x, y, w, h, "paper", fn)
	Ui.glyph(k.face, if dir < 0 then "left" else "right", 22, C.ink, nil, 9)
	return k.button
end

local function panel(root, height, anchor, color)
	local holder, face = Ui.card({
		Name = "Decor", Parent = root, Size = px(W, height), AnchorPoint = Vector2.new(0.5, anchor),
		Position = UDim2.new(0.5, 0, anchor, (0.5 - anchor) * 18), corner = 12, color = color, shadow = 5,
	})
	local function resize()
		local area = root.AbsoluteSize
		Ui.scaleOf(holder).Scale = math.clamp(math.min(area.X / (W + 26), area.Y / (H + 26)), 0.1, 1.18)
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()
	return face
end

local function close()
	local m = menu
	if not m then return end
	menu = nil
	View.preview(nil)
	m.gui:Destroy()
	Input.setEnabled(true, "building")
	if m.onClose then m.onClose() end
end

local function back()
	if menu.edit and not menu.pending then
		menu.edit, menu.notice = nil, nil
		draw()
	else
		close()
	end
end

-- Only offer legal destinations. A full room can still inspect a reward or put a saved piece away.
local function options(m, layout)
	local e = m.edit
	local all = F.mounts[F.byId[e.id].mount]
	local choices, reason = {}, nil
	for _, site in all do
		local why = F.check(profile, layout, player.UserId, e.id, e.from, site.key, e.turn)
		if why then
			reason = why
		else
			table.insert(choices, site)
		end
	end
	if #choices == 0 then
		local site = (e.from and F.bySpot[e.from]) or all[1]
		return site, choices, if reason == "That spot is taken" then "No free spots. Store a piece first." else reason
	end
	local selected = F.bySpot[e.to]
	return if table.find(choices, selected) then selected else choices[1], choices, nil
end

local function editor(root, m, layout)
	local e = m.edit
	local item = F.byId[e.id]
	local site, choices, why = options(m, layout)
	e.to = site.key
	local current = layout.places[e.from]
	View.preview({ id = e.id, turn = e.turn, to = e.to, hide = if current and current.uid == player.UserId then e.from else nil })
	local top = panel(root, 88, 0, C.paper)
	key(top, "Back", "Back", 10, 8, 104, 72, "paper", back)
	local title = (if e.reward then "Received   /   " else "") .. item.name
	label(top, title, 128, 7, 539, 38, 27, font.print)
	local details = F.rarities[item.tier].name .. "   /   " .. SURFACE[item.mount] .. "   /   +" .. item.mood .. "% patience"
	label(top, m.notice or why or details, 123, 46, 550, 28, 19, font.body, if why or m.notice then C.stamp else C.tealLo)
	if e.from then
		key(top, "Store", "Remove", 680, 8, 128, 72, "stamp", function()
			submit({ action = "store", id = e.id, from = e.from })
		end)
	else
		label(top, profile.stamps .. " Stamps", 673, 19, 139, 48, 19, font.key)
	end

	local bottom = panel(root, 90, 1, C.paper)
	local function cycle(dir)
		if #choices < 2 then return end
		local idx = table.find(choices, site)
		e.to = choices[(idx - 1 + dir) % #choices + 1].key
		m.notice = nil
		draw(if dir < 0 then "Previous" else "Next")
	end
	local prev = arrow(bottom, "Previous", 12, 10, 74, 72, -1, function() cycle(-1) end)
	local nextKey = arrow(bottom, "Next", 359, 10, 74, 72, 1, function() cycle(1) end)
	prev.Visible, nextKey.Visible = #choices > 1, #choices > 1
	label(bottom, site.name, 89, 12, 267, 36, 22, font.key)
	local position = table.find(choices, site)
	local caption = if position then string.format("Spot %d of %d", position, #choices) else "Preview only"
	label(bottom, caption, 90, 46, 265, 28, 18, font.body, C.muted)
	local rotate = key(bottom, "Rotate", "Rotate", 454, 10, 154, 72, "paper", function()
		e.turn = (e.turn + 1) % F.turns(site)
		m.notice = nil
		draw("Rotate")
	end)
	local place = key(bottom, "Place", if e.from then "Save move" else "Place", 624, 10, 184, 72, if why then "off" else "glove", function()
		submit({ action = "place", id = e.id, from = e.from, turn = e.turn, to = e.to })
	end)
	return if why then rotate.button else place.button
end

local function list(placed, layout)
	local rows = {}
	if placed then
		for _, site in F.spots do
			local row = profile.placed[site.key]
			if row then
				local shown = layout.places[site.key]
				local visible = shown and shown.uid == player.UserId
				table.insert(rows, { id = row.id, from = site.key, to = site.key, turn = row.turn, caption = if visible then site.name else "Hidden here" })
			end
		end
	else
		for _, item in F.items do
			local n = F.available(profile, item.id)
			if n > 0 then
				table.insert(rows, { id = item.id, turn = 0, caption = SURFACE[item.mount] .. "   x" .. n })
			end
		end
	end
	return rows
end

local function inventory(root, m, layout)
	View.preview(nil)
	-- Shade the entire display, including the space outside a phone's safe area.
	-- The inventory and its controls still lay out inside the safe area.
	Ui.frame({
		Name = "Shade", Parent = root, Position = UDim2.fromScale(-1, -1), Size = UDim2.fromScale(3, 3),
		BackgroundColor3 = C.ink, BackgroundTransparency = 0.34, ZIndex = 0,
	})
	local face = panel(root, H, 0.5, C.paper)
	label(face, "SALON DECOR", 20, 3, 205, 53, 31, font.print, C.ink, LEFT)
	local status = string.format("%d/%d on show   +%d%% patience", layout.count, F.LIMIT, layout.mood)
	label(face, status, 218, 11, 272, 38, 19, font.key, C.tealLo, RIGHT)
	local closeKey = key(face, "Close", "", 734, 9, 72, 72, "paper", close)
	Ui.glyph(closeKey.face, "cross", 22, C.ink, nil, 10)
	local function tab(placed)
		m.placed, m.page, m.notice = placed, 1, nil
		draw(if placed then "Placed" else "Storage")
	end
	local rows = list(m.placed, layout)
	local pages = math.max(1, math.ceil(#rows / ROWS))
	-- Even the 568x320 phone has 262 usable pixels. At its scale a 72-point key is 44 px.
	local inset = if pages > 1 then 84 else 0
	key(face, "Storage", "Inventory", 19 + inset, 59, 228 - inset, 72, if m.placed then "paper" else "glove", function() tab(false) end)
	key(face, "Placed", "Placed", 260, 59, 229 - inset, 72, if m.placed then "glove" else "paper", function() tab(true) end)
	m.page = math.min(m.page, pages)
	local first
	for i = 1, ROWS do
		local row = rows[(m.page - 1) * ROWS + i]
		if not row then break end
		local item = F.byId[row.id]
		local k = key(face, "Item" .. i, "", 19, 140 + (i - 1) * 80, 470, 72, "paper", function()
			m.edit, m.notice = row, nil
			draw()
		end)
		first = first or k.button
		local chip = Ui.frame({ Parent = k.face, Position = px(10, 15), Size = px(42, 36), BackgroundColor3 = TINT[item.tier], ZIndex = 7 }, { Ui.corner(8) })
		label(chip, "+" .. item.mood, 0, 0, 42, 36, 19, font.key)
		label(k.face, item.name, 64, 6, 199, 30, 20, font.key, C.ink, LEFT)
		label(k.face, F.rarities[item.tier].name, 64, 34, 197, 23, 18, font.body, C.muted, LEFT)
		label(k.face, row.caption, 258, 0, 176, 66, 17, font.body, C.navy, RIGHT)
		Ui.glyph(k.face, "right", 15, C.ink, px(450, 33), 9)
	end
	if #rows == 0 then
		label(face, if m.placed then "Nothing placed yet" else "No spare decorations", 20, 169, 468, 44, 28, font.print)
		label(face, if m.placed then "Pick a piece in Inventory to place it." else "Use Stamps to add a piece to your collection.", 20, 217, 468, 36, 19)
	end
	if pages > 1 then
		local function page(delta)
			m.page = (m.page - 1 + delta) % pages + 1
			draw(if delta < 0 then "Earlier" else "Later")
		end
		arrow(face, "Earlier", 19, 59, 72, 72, -1, function() page(-1) end)
		arrow(face, "Later", 417, 59, 72, 72, 1, function() page(1) end)
		label(face, string.format("Page %d / %d", m.page, pages), 101, 373, 304, 26, 18, font.key)
	else
		label(face, "Each design adds patience once, up to " .. F.MOOD .. "%.", 14, 373, 481, 26, 18, font.body, C.muted)
	end

	-- The odds and duplicate rule stay beside the button, including when it is disabled.
	Ui.frame({ Parent = face, Position = px(505, 16), Size = px(3, 368), BackgroundColor3 = C.paper2 })
	label(face, tostring(profile.stamps) .. " STAMPS", 524, 12, 200, 55, 30, font.print, C.ink, LEFT)
	local slip = Ui.frame({ Parent = face, Position = px(522, 86), Size = px(282, 134), BackgroundColor3 = C.wax }, { Ui.corner(6), Ui.stroke(2, C.paper2) })
	for i, r in F.rarities do
		local y = 2 + 26 * (i - 1)
		Ui.circle(slip, 17, TINT[i], px(21, y + 13), 1.5, 6)
		label(slip, r.name, 41, y, 164, 26, 19, font.body, C.ink, LEFT)
		label(slip, r.chance .. "%", 205, y, 60, 26, 19, font.key, C.ink, RIGHT)
	end
	label(face, "Equal odds within each rarity.", 517, 222, 293, 26, 18)
	label(face, "One item. Repeats possible.", 517, 245, 293, 26, 18)
	local note = label(face, m.notice or "Earn Stamps from customers, goals and closing shifts.", 520, 271, 286, 46, 17, font.body, if m.notice then C.stamp else C.muted)
	note.TextWrapped = true
	local canRoll = profile.stamps >= F.COST
	local roll = key(face, "Roll", "Roll for " .. F.COST .. " Stamps", 524, 321, 278, 72, if canRoll then "glove" else "off", function()
		submit({ action = "roll" })
	end)
	return first or (if canRoll then roll.button else closeKey.button)
end

draw = function(focus)
	local m = menu
	if not m or m.pending then return end
	local selected = GuiService.SelectedObject
	if m.root then
		if not focus and selected and selected:IsDescendantOf(m.root) then
			focus = selected.Name
		end
		m.root:Destroy()
	end
	local root = Ui.frame({ Name = "Builder", Parent = m.gui, Active = true, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.ink, BackgroundTransparency = 1 })
	m.root = root
	local layout = Lobby.shared.furniture
	local first = if m.edit then editor(root, m, layout) else inventory(root, m, layout)
	local keyToKeep = focus and root:FindFirstChild(focus, true)
	PadFocus.menu(root, back, keyToKeep or first)
end

submit = function(arg)
	local m = menu
	if not m or m.pending then return end
	arg.revision = profile.buildRevision or 0
	local id = Lobby.id
	m.pending = true
	-- Keep the pad in this menu while waiting. Disabling the entire root would
	-- send its next button press through to the pause screen underneath.
	local pending = m.root:FindFirstChild(if arg.action == "roll" then "Roll" elseif arg.action == "store" then "Store" else "Place", true)
	if pending then
		local text = pending:FindFirstChild("Label", true)
		if text then text.Text = "..." end
	end
	task.spawn(function()
		local req = Net.get().Request
		local called, ok, reply = pcall(req.InvokeServer, req, "furnish", arg, id)
		if menu ~= m then return end
		m.pending = false
		if not called or not ok then
			m.notice = if called then reply else "Connection lost. Try again."
		elseif arg.action == "roll" then
			m.placed, m.page, m.notice = false, 1, nil
			m.edit = { id = reply, turn = 0, reward = true }
			Ui.sfx("whoosh", 0.45)
		else
			m.edit, m.notice, m.page = nil, nil, 1
			m.placed = arg.action == "place"
		end
		draw()
	end)
end

function HudBuild.open(onClose): boolean
	if menu or Lobby.watch or not profile or not Lobby.shared.furniture then return false end
	local gui = Ui.new("ScreenGui", {
		Name = "SalonBuilder", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ClipToDeviceSafeArea = false,
		DisplayOrder = 20, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui"),
	})
	menu = { gui = gui, onClose = onClose, page = 1, placed = false }
	Input.setEnabled(false, "building")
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
	if menu and menu.edit then View.camera(menu.root) end
end

HudBuild.close = close
return HudBuild
