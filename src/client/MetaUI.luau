-- MetaUI: the "Salon Life" book (regulars, collection, goals + streak, leaderboards, cosmetics shop), visit
-- notes, and the cosmetics themselves (glove or skin colour and pattern via vertex colours, jewellery (Jewelry), tool skins). Plain and self-contained so a redesign can restyle it; logic stays server-side.
-- MetaUI.init({hands = {right = hand, left = hand}, customers = {[chair] = info}}) after Hands.new and Tools.buildStations.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local MC = require(Shared:WaitForChild("MetaConfig"))
local Net = require(Shared:WaitForChild("Net"))
local Orders = require(Shared:WaitForChild("Orders"))
local Reading = require(Shared:WaitForChild("Reading"))

local MetaUI = {}

local player = Players.LocalPlayer
local C = Color3.fromRGB
-- styled with the HUD's "Paper & Rubber" kit (design/ui/UI_SPEC.md): paper to read, lilac rubber to press
local Art = require(script.Parent:WaitForChild("HudArt"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local PassKeys = require(script.Parent:WaitForChild("PassKeys"))
local PadLayout = require(script.Parent:WaitForChild("PadLayout"))
local CashPrompt = require(script.Parent:WaitForChild("CashPrompt"))
local Phone = require(script.Parent:WaitForChild("Phone"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Jewelry = require(script.Parent:WaitForChild("Jewelry"))
local INK, PAPER, ACCENT, MUTED, GOLD = Ui.C.ink, Ui.C.paper, Ui.C.glove, Ui.C.muted, Ui.C.starInk

local state = { meta = nil, cash = 0, served = 0, tab = "goals", board = "global", section = "hands" }
local req -- MetaRequest RemoteFunction
local gui: ScreenGui
local panel, content, notes, launch
local returnToPause
local head = 134 -- where a page starts, under the tabs (layout)
local opened = nil -- the page that was last sprung open
local counter -- the STYLE page's right-hand side: {frame, view, name, about, left, right, buy}
local tabButtons = {}
local hands = {}
local customers = {} -- [chair] = who is there now (init.client's own table)

local function rgb(t)
	return if t then C(t[1], t[2], t[3]) else nil
end

local function call(kind: string, ...): (any, any, any)
	if not req then
		return nil, "Not connected yet"
	end
	local ok, a, b, c = pcall(req.InvokeServer, req, kind, ...)
	if not ok then
		return nil, "Couldn't reach the salon"
	end
	return a, b, c
end

----------------------------------------------------------------------------------------------------
-- UI helpers
local function make(class: string, props, children)
	local o = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then
			o[k] = v
		end
	end
	for _, ch in children or {} do
		ch.Parent = o
	end
	o.Parent = props.Parent
	return o
end

local function corner(r)
	return make("UICorner", { CornerRadius = UDim.new(0, r or 8) })
end

local function text(props)
	local button = props.Activatable -- our own flag: TextButton instead of TextLabel
	props.Activatable = nil
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.FontFace = props.FontFace or Ui.F.body
	props.TextColor3 = props.TextColor3 or INK
	props.TextSize = math.max(props.TextSize or 18, Ui.floor)
	if props.TextWrapped == nil then
		props.TextWrapped = true
	end
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	return Ui.fitTranslation(make(if button then "TextButton" else "TextLabel", props), props)
end

local order = 0
local function nextOrder()
	order += 1
	return order
end

local function heading(s: string)
	text({ Parent = content, Text = s, TextSize = 22, FontFace = Ui.F.print, TextColor3 = Ui.C.cuffLo, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = nextOrder() })
end

local function line(s: string, color: Color3?)
	return text({ Parent = content, Text = s, TextColor3 = color, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder() })
end

-- Row: label on the left, optional button (or right-hand label) on the right, optional colour swatch.
local function row(label: string, right: string?, onClick, swatch: Color3?, rightColor: Color3?, literal: boolean?)
	local f = make("Frame", { Parent = content, BackgroundColor3 = Ui.C.white, Size = UDim2.new(1, 0, 0, 48), LayoutOrder = nextOrder() }, { corner(4), Ui.stroke(2) })
	local x = 10
	if swatch then
		make("Frame", { Parent = f, BackgroundColor3 = swatch, Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(10, 10) }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(2) })
		x = 42
	end
	local compact = gui.ScreenInsets == Enum.ScreenInsets.CoreUISafeInsets
	text({ Parent = f, AutoLocalize = not literal, Text = label, Size = UDim2.new(1, -x - 130, 1, 0), Position = UDim2.fromOffset(x, 0),
		TextTruncate = if compact then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd, TextWrapped = compact, TextScaled = false })
	local key
	if right and onClick then
		-- the whole row is the key's
		make("TextButton", { Name = "Row", Parent = f, Text = "", BackgroundTransparency = 1, Selectable = false, Size = UDim2.new(1, -130, 1, 0) }).Activated:Connect(onClick)
		key = Ui.key({ Parent = f, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, -1), Size = UDim2.fromOffset(118, 44), text = right, textSize = 15, onClick = onClick })
	elseif right then
		text({
			Parent = f, Text = right, RichText = true, Size = UDim2.new(0, 120, 1, 0), Position = UDim2.new(1, -128, 0, 0), FontFace = Ui.F.till,
			TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = rightColor or INK, TextSize = 17,
		})
	end
	return f, key
end

local function note(s: string, color: Color3?)
	if not notes then
		return
	end
	if notes.Size.X.Offset < 250 then
		Phone.tell(Ui.translate(s))
		return
	end
	local l = Ui.aside({ Parent = notes, Text = s, TextColor3 = if color then color:Lerp(Ui.C.white, 0.5) else nil, TextSize = if notes.Size.X.Offset < 250 then 15 else 25, LayoutOrder = nextOrder() })
	task.delay(math.max(6, Reading.seconds(s)), function() -- (they come several at a time)
		l:Destroy()
	end)
end

-- One glyph, faded for the empty ones: the font's hollow heart is bigger than its filled one. RichText only.
local function hearts(n: number): string
	return string.rep("♥", n) .. '<font transparency="0.7">' .. string.rep("♥", MC.HEARTS_MAX - n) .. "</font>"
end

----------------------------------------------------------------------------------------------------
-- Tabs
local render = {}

function render.goals(m)
	local now = workspace:GetServerTimeNow() // 1 -- (not the device's clock: the server counts the days)
	local day = MC.dayOf(now)
	local left = 86400 - now % 86400
	heading("TODAY  ·  " .. (if left >= 3600 then left // 3600 .. "h" else math.ceil(left / 60) .. "m"))
	for _, g in m.daily.goals do
		row(Ui.translate(MC.goalText(g)) .. "  " .. g.c .. "/" .. g.n, if g.done then "Done!" else "$" .. g.r, nil, nil, if g.done then GOLD else nil, true)
	end
	local s = m.streak.n
	line(if m.streak.last == day then "Streak " .. s else string.format("Streak %d  ·  finish all 3 for +$%d", s, MC.STREAK_BONUS * math.min(s + 1, 7)), MUTED) -- (what MC.updateStreak pays)
	heading("THIS WEEK")
	for _, g in m.weekly.goals do
		row(Ui.translate(MC.goalText(g)) .. "  " .. g.c .. "/" .. g.n, if g.done then "Done!" else "$" .. g.r, nil, nil, if g.done then GOLD else nil, true)
	end
end

function render.regulars(m)
	heading("Regulars remember you")
	for _, r in MC.REGULARS do
		local rec = m.regs[r.id]
		if rec then
			local status = Ui.format("Visits", "Visits: %d", rec.visits)
			if rec.slaps > 0 then
				status ..= "  |  " .. Ui.translate("Holds a grudge: you slapped them")
			elseif rec.walked then
				status ..= "  |  " .. Ui.translate("Waited too long last time")
			elseif rec.stars > 0 and rec.stars <= 2 then
				status ..= "  |  " .. Ui.translate("Wants their haircut fixed")
			elseif rec.hearts >= MC.BEST_FRIEND then
				status ..= "  |  " .. Ui.translate("Best friends")
			end
			status ..= "  |  " .. Ui.format("Story", "Story %d/%d", rec.beat, #r.beats)
			row(r.name, hearts(rec.hearts), nil, rgb(r.look.shirt), C(220, 60, 100))
			line(status, MUTED).AutoLocalize = false
		elseif state.served >= r.minServed then
			row("???  Not met yet", nil)
		else
			row("???  Shows up after " .. r.minServed .. " customers", nil)
		end
	end
	for _, g in m.grudges or {} do
		row(tostring(g.name), "Holds a grudge", nil, nil, C(200, 60, 60))
		line("You slapped them. They come back armoured until a gentle 4+ star visit.", MUTED)
	end
end

-- Cover wall: a finale's before and after, photographed again from the saved numbers (each time the book is opened, off to the side
-- where no chair stands) and printed as a GLOSSIP spread.
local STUDIO = 40 -- a "chair" 800 studs away
local shots = {} -- [regular id] = {of = cover, before = {model}, after = ...}; false while developing
local developing = false -- one at a time: each is a whole customer in memory
local closings = 0 -- times the book was closed: a photo started before that is not for it any more

-- A phone has no memory for a photo's customer beside a real one: the cover stays paper until the salon is empty.
local function paperOnly(): boolean
	return next(customers) ~= nil and game:GetService("UserInputService").PreferredInput == Enum.PreferredInput.Touch
end

local function develop(reg, cover, opening: number)
	local CustomerView = require(script.Parent:WaitForChild("CustomerView"))
	local Cover = require(script.Parent:WaitForChild("HudCover"))
	local State = require(Shared:WaitForChild("CustomerState"))
	local head = require(Shared:WaitForChild("MeshData")).decode(require(Shared:WaitForChild("meshes"):WaitForChild("HeadData")))
	local out = { of = cover }
	for _, which in { "before", "after" } do
		if closings ~= opening or paperOnly() then
			break
		end
		local order = { name = reg.name, look = MC.look(reg), personality = reg.personality, services = { { kind = "haircut", style = cover.style } } }
		local s = State.new(head, order, MC.lookSeed(reg))
		s.hair = MC.decodeHair(cover[which], #s.scalp) or s.hair
		if which == "after" and cover.lips then
			s.makeup.lips[1] = 1
		end
		local ok, view = pcall(CustomerView.new, STUDIO, { order = order, seed = MC.lookSeed(reg), state = State.snapshot(s) })
		if ok and view then
			local posed, err = pcall(function()
				view:express(if which == "after" then "happy" else "idle", 60)
				for _ = 1, 40 do -- hair grows in and the face settles
					view:_frame(1 / 30, 4, false)
					task.wait()
				end
				out[which] = { model = Cover.snapshot(view.model) }
			end)
			view:destroy()
			if not posed then
				warn("[MetaUI] cover photo failed:", err)
			end
		end -- out of mesh budget: the photo shows the paper silhouette
	end
	return out
end

local function coverWall(m)
	heading("Cover wall")
	local any = false
	local H = if panel.Size.Y.Offset < 500 then 162 else 270 -- a phone shows a whole cover without scrolling
	for _, reg in MC.REGULARS do
		local rec = m.regs[reg.id]
		local cover = rec and rec.cover
		if cover then
			any = true
			local got = shots[reg.id]
			if got ~= false and paperOnly() then
				got = got or {}
			elseif got == nil or (got and (got.of.after ~= cover.after or got.of.before ~= cover.before)) then
				shots[reg.id] = false
				local opening = closings
				task.spawn(function()
					while developing do
						task.wait(0.1)
					end
					developing = true
					local ok, res = pcall(develop, reg, cover, opening)
					developing = false
					if closings ~= opening then
						return
					end
					shots[reg.id] = if ok then res else { of = cover }
					if not ok then
						warn("[MetaUI] cover photo failed:", res)
					end
					if panel.Visible and state.tab == "book" then
						MetaUI.refresh()
					end
				end)
				got = false
			end
			local card = make("Frame", { Name = "Cover", Parent = content, BackgroundColor3 = Ui.C.teal, Size = UDim2.new(1, -6, 0, H), LayoutOrder = nextOrder(), ClipsDescendants = true }, { corner(4), Ui.stroke(3) })
			text({ Parent = card, AutoLocalize = false, Text = "GLOSSIP", FontFace = Ui.F.mast, TextSize = H * 0.215, TextColor3 = PAPER, Position = UDim2.fromOffset(16, 6), Size = UDim2.new(0.42, -16, 0, H * 0.21), TextWrapped = false })
			text({ Parent = card, Text = if reg.finale then select(2, MC.finaleText(reg, cover.stars)) else reg.name, FontFace = Ui.F.print, TextSize = H * 0.1, TextColor3 = PAPER, Position = UDim2.fromOffset(18, H * 0.26), Size = UDim2.new(0.42, -20, 0, H * 0.4), TextYAlignment = Enum.TextYAlignment.Top })
			text({ Parent = card, AutoLocalize = false, Text = string.rep("★", cover.stars) .. "\n" .. (if cover.lips then Ui.format("Paint", "%s and war paint", Ui.translate(Orders.STYLES[cover.style])) else Ui.translate(Orders.STYLES[cover.style])), TextSize = math.max(H * 0.07, 14), TextColor3 = PAPER, Position = UDim2.new(0, 18, 1, -H * 0.23), Size = UDim2.new(0.42, -20, 0, H * 0.19) })
			for i, which in { "before", "after" } do
				local pol = make("Frame", { Parent = card, BackgroundColor3 = Ui.C.white, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(if i == 1 then 0.56 else 0.84, 0.5), Size = UDim2.new(0.27, 0, 0, H - 24) }, { Ui.stroke(3) })
				local box = make("Frame", { Parent = pol, BackgroundColor3 = if i == 1 then C(122, 136, 178) else C(44, 196, 180), Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -8 - H * 0.13), ClipsDescendants = true }, { Ui.stroke(2) })
				text({ Parent = pol, Text = which, TextSize = H * 0.09, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, H * 0.115), TextXAlignment = Enum.TextXAlignment.Center })
				if got then
					local s = got[which] or {}
					require(script.Parent:WaitForChild("HudCover")).photo(box, s.model and s.model:Clone(), 2, i == 1)
				else
					text({ Parent = box, Text = "developing...", TextSize = 18, TextColor3 = PAPER, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
				end
			end
		end
	end
	if not any then
		line("No covers yet", MUTED)
	end
end

function render.book(m)
	coverWall(m)
	for _, page in MC.BOOK do
		heading(string.format("%s  %d/%d", page.name, MC.bookCount(m, page, 1), #page.entries))
		local grid = make("Frame", { Parent = content, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder() })
		make("UIGridLayout", { Parent = grid, CellSize = UDim2.new(0.5, -4, 0, 24), CellPadding = UDim2.fromOffset(6, 4), SortOrder = Enum.SortOrder.LayoutOrder })
		for i, e in page.entries do
			local lv = m.book[e.id] or 0
			local name = if lv == 0 and page.id == "regulars" then "???" else e.name
			text({ Parent = grid, LayoutOrder = i, TextSize = 17, TextColor3 = if lv == 2 then GOLD elseif lv == 1 then INK else MUTED,
				AutoLocalize = false, Text = (if lv == 2 then "★ " elseif lv == 1 then "✓ " else "·  ") .. (if page.id == "regulars" then name else Ui.translate(name)) })
		end
		local function reward(r, level, label)
			local it = MC.ITEM_BY_ID[r.item]
			line((if m.paid[page.id .. level] then "✓ " else "") .. Ui.format("PageReward", "%s: $%d + %s", label, r.cash, Ui.translate(it and it.name or r.item)),
				if m.paid[page.id .. level] then GOLD else MUTED).AutoLocalize = false
		end
		reward(page.reward, 1, Ui.translate("All"))
		reward(page.goldReward, 2, Ui.format("AllGold", "All gold (%s)", Ui.translate(page.gold)))
	end
end

local boardToken = 0
function render.boards()
	local bar = make("Frame", { Parent = content, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 46), LayoutOrder = nextOrder() })
	make("UIListLayout", { Parent = bar, FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) })
	for _, b in { { "global", "All time" }, { "week", "This week" }, { "friends", "Friends" } } do
		local k = Ui.key({ Parent = bar, Size = UDim2.new(1 / 3, -6, 0, 44), text = string.upper(b[2]), textSize = 15, variant = if state.board == b[1] then "paper" else "glove",
			onClick = function()
				state.board = b[1]
				MetaUI.refresh()
			end })
		k.button.LayoutOrder = #bar:GetChildren()
	end
	local loading = line("Loading stars leaderboard...", MUTED)
	boardToken += 1
	local token, kind = boardToken, state.board
	task.spawn(function()
		local friends = kind == "friends"
		local list, err = call("board", if friends then "global" else kind, friends)
		if token ~= boardToken or not loading.Parent then
			return -- tab changed or redrawn meanwhile
		end
		loading:Destroy()
		if type(list) ~= "table" then
			line(if err == "offline" then "Leaderboards appear in the published game." else tostring(err or "Unavailable right now."), MUTED)
		elseif #list == 0 then
			line("No one yet. Be the first!", MUTED)
		else
			for i, e in list do
				local me = e.id == player.UserId
				row(string.format("%d.  %s%s", i, tostring(e.name), if me then "  " .. Ui.translate("(you)") else ""), "★ " .. tostring(e.value), nil, nil, if me then GOLD else nil, true)
			end
		end
	end)
end

-- STYLE: one shelf at a time. A row only puts its thing on the counter (right): there it turns, on the hand or the tools it is for,
-- with its price. Nothing is bought or put on anywhere else. Jewellery has a key for each hand.
local SECTIONS = {
	{ id = "hands", name = "HANDS", { "Skin", "skin" }, { "Glove", "glove" }, { "Matching pairs", "pair" }, { "Pattern", "pattern" } },
	{ id = "wrist", name = "WRIST", { "Watches", "watch" }, { "Bracelets", "bracelet" }, { "Hand chains", "handChain" }, { "Mitts", "mitt" } },
	{ id = "rings", name = "RINGS", { "Rings", "ring" } },
	{ id = "tools", name = "TOOLS", { "Tool Skin", "tool" } },
}
local shelf = { shown = nil, keys = {}, rows = {}, piece = nil } -- the section that is laid out, [item id] = its key and row, the piece on the counter
local ABOUT = { glove = "Glove colour", pattern = "Pattern on the glove", tool = "For all your tools" }
local model -- (below) what the counter shows for a colour, a pattern or a tool skin

-- Gloves that come with a pass (MetaConfig `pass`): the attributes server/Passes sets say whose they are.
local function owns(m, id: string): boolean
	if MC.ITEM_BY_ID[id].staff then return player:GetAttribute("Staff") == true end
	local pass = MC.ITEM_BY_ID[id].pass
	return if pass then PassKeys.has(pass) else MC.owns(m, id)
end
-- Is this what is on their hands? A borrowed pair (server/PairGloves) covers their own gloves.
local function wearing(m, it): boolean
	return m.equip[it.slot] == it.id and not (it.id == MC.DEFAULT_EQUIP.glove and not m.pickedLilac) and not (it.slot == "glove" and player:GetAttribute("PairGlove"))
end
-- The shelf has other things on it now, or other words.
local function restock()
	shelf.shown = nil
	if state.tab == "style" then
		MetaUI.refresh()
	end
end

local function handsOf(m, id: string): (boolean, boolean)
	local slot = MC.ITEM_BY_ID[id].slot
	return m.equip[slot .. "L"] == id, m.equip[slot .. "R"] == id
end

-- The open book covers the notes on a phone: a refusal stands in the name's place for a while.
local function refuse(words: string)
	local token = {}
	counter.told = token
	counter.name.Text, counter.name.TextColor3 = Ui.translate(words), C(200, 60, 60)
	task.delay(3, function()
		if counter.told == token then
			counter.name.Text, counter.name.TextColor3 = MC.ITEM_BY_ID[shelf.piece].name, INK
		end
	end)
end

local function ask(kind: string, arg)
	task.spawn(function()
		local ok, msg, short = call(kind, arg)
		msg = if ok then msg else CashPrompt.offer(short) or msg
		note(tostring(msg or (if ok then "Done!" else "Can't do that yet")), if ok then INK else C(200, 60, 60))
		if ok then
			MetaUI.fetch()
		elseif counter.frame.Visible and shelf.piece then
			refuse(tostring(msg or "Can't do that yet"))
		end
	end)
end

local function layCounter(m)
	local id = shelf.piece
	local it = MC.ITEM_BY_ID[id]
	local name, make = id, nil
	if not it.occupies then
		name, make = model(it, m.equip)
	end
	Jewelry.show(counter.view, name, make)
	counter.told, counter.name.Text, counter.name.TextColor3 = nil, it.name, INK
	counter.about.Text = if it.occupies then it.rarity .. ". " .. it.about elseif it.skin then "Bare hands" elseif it.pass or it.staff then "With its own pattern" else ABOUT[it.slot]
	local owned = owns(m, id)
	if not it.occupies and owned then
		local worn = wearing(m, it)
		counter.left.button.Visible, counter.right.button.Visible, counter.buy.button.Visible = false, false, true
		counter.buy.label.Text = if worn then "WEARING" else "WEAR"
		counter.buy.set(if worn then "paper" else "glove")
		return
	end
	local left, right = handsOf(m, id)
	for _, side in { { counter.left, left }, { counter.right, right } } do
		side[1].button.Visible = owned
		side[1].set(if side[2] then "paper" else "glove") -- pressed paper = it is on that hand; press again to take it off
	end
	if owned and GuiService.SelectedObject == counter.buy.button then
		GuiService.SelectedObject = counter.right.button -- a gamepad stays at the counter after paying
	end
	counter.buy.button.Visible = not owned
	local early = not it.book and (it.served or 0) > state.served
	counter.buy.label.Text = if it.staff then "JOIN FROM TITLE" elseif it.pass then PassKeys.price(it.pass, restock) or "..." elseif it.book then "BOOK REWARD" elseif early then "SERVE " .. it.served .. " FIRST" else "BUY $" .. it.price
	counter.buy.set(if it.staff or it.book or early then "off" else "stamp")
end

-- What the keys say. The list itself stays: a purchase must not lose your place in it, nor a gamepad its key.
local function labelShelf(m)
	shelf.cash.Text = Ui.money(state.cash)
	for id, key in shelf.keys do
		local it = MC.ITEM_BY_ID[id]
		local owned, worn = owns(m, id), m.equip[it.slot] == id and not (it.slot == "glove" and player:GetAttribute("PairGlove"))
		if it.occupies then
			local left, right = handsOf(m, id)
			worn = left or right
		end
		key.label.Text = if worn and owned then "Wearing" elseif owned then (if it.occupies then "Yours" else "Wear") elseif it.staff then "Staff" elseif it.pass then PassKeys.price(it.pass, restock) or "..." elseif it.book then "Book reward"
			elseif (it.served or 0) > state.served then "Serve " .. it.served else "$" .. it.price
		key.set(if worn or shelf.piece == id then "paper" else "glove")
		shelf.rows[id].BackgroundColor3 = if shelf.piece == id then Ui.C.note else Ui.C.white
	end
	if shelf.piece then
		layCounter(m)
	end
end

function render.style(m)
	local compact = gui.ScreenInsets == Enum.ScreenInsets.CoreUISafeInsets
	local bar = make("Frame", { Parent = content, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, if compact then 44 else 48), LayoutOrder = nextOrder() })
	make("UIListLayout", { Parent = bar, FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	shelf.shown, shelf.keys, shelf.rows, shelf.piece = state.section, {}, {}, nil
	local _
	-- (on a phone it sits on the counter's picture: a row of its own pushed the shelf off the page)
	local old = counter.frame:FindFirstChild("Cash")
	if old then
		old:Destroy()
	end
	_, shelf.cash = Art.count({ Name = "Cash", Parent = if compact then counter.frame else content, Position = UDim2.fromOffset(4, 0), Size = UDim2.fromOffset(if compact then 110 else 136, 48), art = "coin", text = "", ZIndex = 5, title = "Cash", body = "Your till. Customers, tips and goals fill it." })
	_.LayoutOrder = nextOrder()
	for i, section in SECTIONS do
		local k = Ui.key({ Parent = bar, Size = UDim2.new(0.25, -5, 0, 44), text = section.name, textSize = 15, variant = if state.section == section.id then "paper" else "glove",
			onClick = function()
				state.section = section.id
				MetaUI.refresh()
			end })
		k.button.LayoutOrder = i
		if section.id ~= state.section then
			continue
		end
		if section.id == "wrist" or section.id == "rings" then
			local box = PassKeys.has("jewelryBox")
			local price = not box and PassKeys.price("jewelryBox", function()
				shelf.shown = nil
				MetaUI.refresh()
			end)
			line(if box then "Both hands!" else "One wrist piece, one ring", MUTED)
			if price then
				PassKeys.offered("jewelryBox")
				row("Wear on both hands", price, function()
					PassKeys.buy("jewelryBox")
				end)
			end
		end
		local lent = section.id == "hands" and MC.ITEM_BY_ID[player:GetAttribute("PairOffer") or ""]
		if lent then -- the host's matching gloves (server/PairGloves)
			local on = player:GetAttribute("PairGlove") ~= nil
			line("The host's gloves come in a pair. The other one is yours to wear while you work here.", MUTED)
			row(Ui.format("PairRow", "%s, from %s", Ui.translate(lent.name), player:GetAttribute("PairHost") or "?"), if on then "TAKE OFF" else "WEAR", function()
				ask("pair", not on)
			end, rgb(lent.rgb), nil, true)
		end
		for _, group in section do
			if type(group) ~= "table" then
				continue
			end
			if group[2] == "pair" then
				if not PassKeys.has("matchingGloves") and not PassKeys.price("matchingGloves", restock) then
					continue -- not for sale
				end
				PassKeys.offered("matchingGloves")
			end
			heading(group[1])
			if group[2] == "pair" then
				line("Wear one, and everybody who works in your salon may wear the other. One purchase, every design.", MUTED)
			end
			for _, it in MC.ITEMS do
				if it.pass == Config.STARTER.pass and not PassKeys.has(it.pass) and not PassKeys.price(it.pass, restock) then
					continue
				end
				if (if it.occupies then it.kind elseif it.skin then "skin" elseif it.pass == "matchingGloves" then "pair" else it.slot) == group[2] then
					local swatch = rgb(it.rgb) or rgb(it.base) or rgb(it.b)
					local frame, key = row(it.name, "", function()
						if shelf.piece ~= it.id then
							shelf.piece = it.id
							labelShelf(state.meta)
							Ui.pop(counter.view, 0.85)
							Ui.pop(counter.buy.button, 0.85, 0.05)
						end
					end, swatch)
					shelf.keys[it.id], shelf.rows[it.id] = key, frame
					if not shelf.piece or (not it.occupies and m.equip[it.slot] == it.id and MC.ITEM_BY_ID[shelf.piece].slot == it.slot) then
						shelf.piece = it.id -- something is always on the counter: what is worn, or the first
					end
				end
			end
		end
	end
	labelShelf(m)
end

function MetaUI.refresh()
	if not content or not panel.Visible then
		return
	end
	if state.tab == "style" and shelf.shown == state.section and state.meta then
		labelShelf(state.meta)
		return
	end
	shelf.shown = nil
	-- (the counter stands there for every shelf: the tabs keep their place)
	local style = state.tab == "style"
	counter.frame.Visible = style and state.meta ~= nil
	content.Size = UDim2.new(1, if style then -36 - counter.frame.Size.X.Offset - 10 else -36, 1, -head - 16)
	content.CanvasPosition = Vector2.zero
	for _, ch in content:GetChildren() do
		if not ch:IsA("UIListLayout") and not ch:IsA("UIPadding") then
			ch:Destroy()
		end
	end
	for id, k in tabButtons do
		k.set(if id == state.tab then "paper" else "glove") -- the open tab is pressed paper, the rest push-me rubber
	end
	if not state.meta then
		line("Loading your salon book...", MUTED)
		return
	end
	render[state.tab](state.meta)
	local page = state.tab .. state.section .. state.board
	if page ~= opened then -- (a page that is only brought up to date stays still)
		opened = page
		Ui.cascade(content, 0.9)
	end
end

----------------------------------------------------------------------------------------------------
-- Cosmetics on the local hands
local TIPS = { Vector3.new(-0.53, -0.06, -0.58), Vector3.new(-0.2435, 0.02, -0.9187), Vector3.new(0, 0.02, -0.98), Vector3.new(0.2411, 0.02, -0.8888) }
local RAINBOW = { C(255, 90, 90), C(255, 190, 60), C(80, 200, 255), C(170, 110, 255) }
local appliedKey = MC.equipString(MC.new()) -- defaults: the mesh already has them

local function hash(i: number): number
	return (i * 2654435761) % 1000 / 1000
end

local function patternColor(pattern, base: Color3, p: Vector3, i: number, finger: number?): Color3
	local kind = pattern.kind
	local accent = rgb(pattern.accent) or C(255, 255, 255)
	if kind == "barber" then -- slanting: white, red, white, blue
		local band = math.floor((p.Z + p.X * 0.7 + 4) / 0.11) % 4
		return if band == 1 then accent elseif band == 3 then rgb(pattern.accent2) else base
	elseif kind == "stripes" then
		return if math.floor((p.Z + 4) / 0.14) % 2 == 0 then accent else base
	elseif kind == "polka" then
		local q = Vector3.new(p.X % 0.2 - 0.1, p.Y % 0.2 - 0.1, p.Z % 0.2 - 0.1)
		return if q.Magnitude < 0.055 then accent else base
	elseif kind == "checker" then
		return if (math.floor(p.X / 0.16) + math.floor(p.Y / 0.16) + math.floor(p.Z / 0.16)) % 2 == 0 then accent else base
	elseif kind == "flames" then
		local edge = -0.32 + 0.12 * math.sin(p.X * 28) + 0.05 * math.sin(p.Y * 40)
		return if p.Z > edge then accent:Lerp(C(255, 230, 60), math.clamp((p.Z - edge) * 3, 0, 1)) else base
	elseif kind == "sparkle" then
		return if hash(i) < 0.07 then accent else base
	elseif kind == "rainbow" then
		return if finger then RAINBOW[finger] else base
	end
	return base
end

-- What colour each vertex of a glove has. P = its vertices, as decoded.
local function painter(equip, P, left: boolean?, partnerRGB)
	local glove, pattern = MC.ITEM_BY_ID[equip.glove], MC.ITEM_BY_ID[equip.pattern]
	if glove.skin then
		pattern = MC.ITEM_BY_ID[MC.DEFAULT_EQUIP.pattern] -- bare hands are bare
	elseif glove.kind then
		pattern = glove -- its own
	end
	local base = rgb(pattern.base) or rgb(partnerRGB) or rgb(glove.rgb) or C(154, 123, 255)
	return function(i: number): Color3
		local p = P[i]
		local nearest, dist = nil, math.huge
		for k, t in TIPS do
			local dd = (p - (if left then Vector3.new(-t.X, t.Y, t.Z) else t)).Magnitude
			if dd < dist then
				nearest, dist = k, dd
			end
		end
		return patternColor(pattern, base, p, i, if dist < 0.42 then nearest else nil)
	end, base
end

local function applyGlove(h, equip, partnerRGB)
	local mesh = h.mesh
	local paint, base = painter(equip, mesh and mesh.decoded and mesh.decoded.positions, h.left, partnerRGB)
	if mesh and mesh.mesh and mesh.decoded and mesh.decoded.tags and mesh.colorId then
		pcall(function()
			for i, tag in mesh.decoded.tags do
				local cid = mesh.colorId[i]
				if tag == "glove" and cid then
					mesh.mesh:SetColor(cid, paint(i))
				end
			end
		end)
	else
		-- fallback part gloves (no mesh): solid colour only
		if h.palmPart then
			h.palmPart.Color = base
		end
		for _, p in h.parts or {} do
			p.Color = base
		end
	end
end

-- Tool skins: recolour station and held tool models by luminance onto the skin's dark->light ramp.
local SKIP_MATERIAL = { [Enum.Material.Neon] = true, [Enum.Material.Glass] = true, [Enum.Material.ForceField] = true }
local function skinModel(model: Instance, equip)
	local skin = MC.ITEM_BY_ID[equip.tool]
	local locked = model:FindFirstChild("LockTag") ~= nil
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "Pivot" and p.Name ~= "Plug" then -- what the vacuum caught keeps its colours
			if p:GetAttribute("MetaBase") == nil then
				p:SetAttribute("MetaBase", p:GetAttribute("Color0") or p.Color)
				p:SetAttribute("MetaMat", p:GetAttribute("Material0") or p.Material.Name)
			end
			local base: Color3 = p:GetAttribute("MetaBase")
			local mat = Enum.Material[p:GetAttribute("MetaMat")]
			if not SKIP_MATERIAL[mat] and (p:GetAttribute("Transparency0") or p.Transparency) < 0.05 then
				local col = base
				if skin.a then
					local lum = 0.3 * base.R + 0.59 * base.G + 0.11 * base.B
					col = rgb(skin.a):Lerp(rgb(skin.b), lum)
				end
				if p:GetAttribute("Color0") ~= nil then
					p:SetAttribute("Color0", col) -- Tools.setLocked restores this colour when unlocking
				end
				local material = skin.material or mat.Name
				if p:GetAttribute("Material0") ~= nil then
					p:SetAttribute("Material0", material)
				end
				if not locked then
					p.Color, p.Material = col, Enum.Material[material]
				end
			end
		end
	end
end

local function skinAll(equip)
	local folder = workspace:FindFirstChild("SalonTools")
	for _, m in (folder and folder:GetDescendants()) or {} do
		if m:IsA("Model") and Config.TOOL_BY_ID[m.Name] then
			skinModel(m, equip)
		end
	end
end

-- A better tool in a slot, or a mesh that was not ready yet, arrives without the skin.
local skinDue = false
workspace:WaitForChild("SalonTools").DescendantAdded:Connect(function(d)
	if skinDue or not d:IsA("BasePart") or d.Name == "Plug" then
		return
	end
	skinDue = true
	task.defer(function()
		skinDue = false
		if state.meta then
			skinAll(state.meta.equip)
		end
	end)
end)

-- On the counter: a hand as it would look with `it` and whatever else is worn, or a few of the salon's own tools in that skin.
local SHOWN = { "scissors", "safetyscissors", "proscissors", "barberscissors", "hairbrush" }
model = function(it, worn)
	if it.slot == "tool" then
		return it.id, function()
			local folder, out = workspace:FindFirstChild("SalonTools"), {}
			for _, id in SHOWN do
				local tool = folder and folder:FindFirstChild(id, true)
				if tool and tool:IsA("Model") and #out < 3 then
					local copy = tool:Clone()
					local tag = copy:FindFirstChild("LockTag")
					if tag then
						tag:Destroy()
					end
					skinModel(copy, { tool = it.id })
					local _, size = copy:GetBoundingBox()
					copy:ScaleTo(copy:GetScale() * 1.5 / size.Magnitude)
					local at = copy:GetBoundingBox()
					copy:PivotTo(CFrame.new(Vector3.new(#out * 0.9, 0, 0) - at.Position) * copy:GetPivot())
					table.insert(out, copy)
				end
			end
			return out, Vector3.new((#out - 1) * 0.45, 0, 0), Vector3.new(math.max(1, #out) * 0.9, 1.2, 0.6)
		end
	end
	local equip = table.clone(worn)
	local under = MC.ITEM_BY_ID[equip.glove]
	if it.slot == "pattern" and (under.skin or under.kind) then
		equip.glove = MC.DEFAULT_EQUIP.glove -- there is nothing to draw on a bare hand, nor on a glove with its own pattern
	end
	equip[it.slot] = it.id
	return equip.glove .. "/" .. equip.pattern, function()
		local d = require(Shared:WaitForChild("MeshData")).decode(require(Shared:WaitForChild("meshes"):WaitForChild("HandData")))
		local paint = painter(equip, d.positions)
		local bare, tris = MC.ITEM_BY_ID[equip.glove].skin, {}
		for _, t in d.tris do
			if not bare or d.tags[t[1]] == "glove" then
				table.insert(tris, t)
			end
		end
		local built = require(script.Parent:WaitForChild("MeshBuilder")).build(d, { name = "Glove", rigid = true, static = true, tris = tris, colorOverride = function(i, tag)
			return if tag == "glove" then paint(i) else nil
		end })
		if not built then
			return nil -- no memory for it right now: the name and the swatch have to do
		end
		built.part.CFrame = CFrame.new(built.center)
		return { built.part }, built.center, built.part.Size
	end
end

local function applyCosmetics()
	local m = state.meta
	if not m then
		return
	end
	m = MC.dressed(m, player:GetAttribute("PairGlove"), player:GetAttribute("Staff"))
	local key = MC.equipString(m)
	if key == appliedKey then
		return
	end
	local old = appliedKey
	appliedKey = key
	local function slot(s)
		return string.split(old, ",")[table.find(MC.SLOTS, s)] ~= m.equip[s]
	end
	if slot("glove") or slot("pattern") then
		for _, h in hands do
			applyGlove(h, m.equip)
		end
	end
	for _, h in hands do
		Jewelry.apply(h, m.equip)
	end
	if slot("tool") then
		skinAll(m.equip)
	end
end

-- Co-op: partners' glove, pattern and jewellery from their MetaEquip attribute (Meta.luau sets it).
-- shortcut: tool skins stay local-only (partners' held tools keep the classic look); add if players ask.
local function remoteCosmetics(Hands)
	for _, h in Hands.remoteList() do
		local p = h.userId and Players:GetPlayerByUserId(h.userId)
		local key = (p and p:GetAttribute("MetaEquip")) or ""
		if key ~= h.metaKey or h.seat ~= h.metaSeat then
			h.metaKey, h.metaSeat = key, h.seat
			local equip, tint = MC.partnerEquip(key, h.seat)
			applyGlove(h, equip, tint)
			Jewelry.apply(h, equip)
		end
	end
end

----------------------------------------------------------------------------------------------------
local function setMeta(meta)
	if type(meta) == "table" and type(meta.equip) == "table" and type(meta.daily) == "table" then
		state.meta = meta
		applyCosmetics()
		if panel and panel.Visible and state.tab ~= "boards" then
			MetaUI.refresh()
		end
	end
end

function MetaUI.fetch()
	task.spawn(function()
		local data = call("get")
		if type(data) == "table" then
			setMeta(data.meta)
		end
	end)
end

-- The host's gloves come in a pair: said once a visit, on a note that goes away by itself (MetaUI.cardNote = StylistCard.note, set by init). Nothing happens to anybody's hands without WEAR.
local function offerPair(host)
	local words = Ui.format("PairOffer", "%s shares matching gloves with you. Wear them?", tostring(host))
	for _ = 1, 120 do -- (not over a title, a cover or a card: the note waits for a calm moment)
		local lent = MC.ITEM_BY_ID[player:GetAttribute("PairOffer") or ""]
		if not lent or player:GetAttribute("PairGlove") then
			return
		elseif not panel.Visible and MetaUI.cardNote(words, "WEAR", Ui.format("PairWear", "WEAR  %s", Ui.translate(lent.name)), rgb(lent.rgb):Lerp(Ui.C.white, 0.6), function()
			ask("pair", true)
		end) then
			return
		end
		task.wait(1)
	end
end

local function onVisit(s)
	if type(s) ~= "table" then
		return
	end
	local r = s.regular
	if type(r) == "table" then
		if r.first then
			note("New regular: " .. tostring(r.name) .. "! They'll remember this visit.", C(200, 60, 120))
		else
			local d = tonumber(r.delta) or 0
			note(string.format("%s  ♥ %d/%d  (%s%d)", tostring(r.name), math.clamp(tonumber(r.hearts) or 0, 0, MC.HEARTS_MAX), MC.HEARTS_MAX, if d >= 0 then "+" else "", d), C(200, 60, 120))
		end
		if r.cover then
			note("Your before and after is on the cover wall: open the BOOK!", GOLD)
		elseif r.finaleNext then
			note("Next visit is " .. tostring(r.name) .. "'s BIG DAY. Two jobs, one cover.", GOLD)
		end
		if r.booked then
			note(tostring(r.name) .. " booked again: back tomorrow!", GOLD)
		end
		if (tonumber(r.bonus) or 0) > 0 then
			note("Friend tip +$" .. r.bonus, GOLD)
		end
	end
	for _, g in s.goals or {} do
		note(string.format("%s goal done: %s  +$%d", if g.weekly then "Weekly" else "Daily", tostring(g.text), tonumber(g.reward) or 0), GOLD)
	end
	if type(s.streak) == "table" then
		note(string.format("All daily goals done! Streak %d  +$%d", tonumber(s.streak.n) or 0, tonumber(s.streak.bonus) or 0), GOLD)
	end
	local paid = if type(s.streak) == "table" then tonumber(s.streak.bonus) or 0 else 0
	for _, g in s.goals or {} do
		paid += tonumber(g.reward) or 0
	end
	if paid > 0 then
		require(script.Parent:WaitForChild("Reward")).collect("coin", workspace.CurrentCamera.ViewportSize * Vector2.new(0.5, 0.36), paid)
	end
	for _, st in s.stamps or {} do
		note((if st.gold then "Gold stamp: " else "Book stamp: ") .. tostring(st.name))
	end
	for _, rw in s.rewards or {} do
		note(string.format("Book page %s%s complete! +$%d and %s", tostring(rw.page), if rw.gold then " (gold)" else "", tonumber(rw.cash) or 0, tostring(rw.item)), GOLD)
	end
end

local function onArrival(info)
	local m = state.meta
	local id = type(info) == "table" and type(info.order) == "table" and info.order.regular
	local reg = type(id) == "string" and MC.REG_BY_ID[id]
	if not (m and reg) then
		return
	end
	local rec = m.regs[reg.id]
	if not rec then
		note("A new face walks in: " .. reg.name .. ". Looks like the type to come back...", C(200, 60, 120))
	elseif info.order.finale then
		note("RACE DAY! " .. reg.name .. " needs one great cover.", GOLD)
	elseif info.order.booked then
		note(reg.name .. " kept their appointment! +25% pay", GOLD)
	elseif rec.slaps > 0 then
		note(reg.name .. " is back. They remember the slap.", C(200, 60, 60))
	else
		note(string.format("Regular: %s  ♥ %d/%d", reg.name, rec.hearts, MC.HEARTS_MAX), C(200, 60, 120))
	end
end

local function spring()
	opened = nil
	Ui.scaleOf(panel).Scale = Ui.scaleOf(panel):GetAttribute("Rest") or 1
	Ui.pop(panel, 0.75)
	Ui.sfx("whoosh", 0.5, 0.8)
	MetaUI.fetch()
	MetaUI.refresh()
end

local function build()
	gui = make("ScreenGui", {
		Name = "MetaUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 4,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, Parent = player:WaitForChild("PlayerGui"),
	}) :: ScreenGui
	-- same two layouts as the HUD: Counter (1920x1080 design px) and Pocket (phone, 844x390 pt)
	local uiScale = make("UIScale", { Parent = gui })
	local area = PadLayout.canvas(gui)
	local UserInputService = game:GetService("UserInputService")
	local closeKey
	local scrollHint
	local title, rule, tabs
	local function layout()
		local vp = workspace.CurrentCamera.ViewportSize
		local pocket = UserInputService.PreferredInput == Enum.PreferredInput.Touch or (vp.Y < 500 and PadLayout.margin() == 0)
		gui.ScreenInsets = if pocket then Enum.ScreenInsets.CoreUISafeInsets else Enum.ScreenInsets.DeviceSafeInsets
		if gui.AbsoluteSize.Y < 1 then
			return
		end
		uiScale.Scale = if pocket then Phone.scale(gui.AbsoluteSize) else PadLayout.desktop(gui.AbsoluteSize)
		uiScale.Scale = PadLayout.fit(gui, uiScale.Scale)
		scrollHint.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		-- the book stands left of the HUD's shop and settings
		launch.Position = if pocket then UDim2.new(1, -106, 0, 6) else UDim2.new(1, -188, 0, PadLayout.headerY)
		launch.Size = if pocket then UDim2.fromOffset(44, 44) else UDim2.fromOffset(66, 66)
		-- 820x640 ran off every edge of a phone, close key included: fit the screen and let the page scroll
		local room = gui.AbsoluteSize / uiScale.Scale
		panel.Size = UDim2.fromOffset(math.min(820, room.X - (if pocket then 18 else 90)), math.min(640, room.Y - (if pocket then 20 else 34)))
		-- the whole card is zoomed on a desktop: at the HUD's scale its words and keys were too small to read
		local zoom = if pocket then 1 else math.clamp(math.min(room.X / 880, room.Y / 690), 1, 1.3)
		Ui.scaleOf(panel):SetAttribute("Rest", zoom)
		Ui.scaleOf(panel).Scale = zoom
		for _, k in tabButtons do
			k.button.Size = UDim2.fromOffset(math.min(146, (panel.Size.X.Offset - 52 - 32 - (if pocket then 44 else 0)) / 5), if pocket then 44 else 48)
			k.label.TextSize = if pocket then 13 else 19
		end
		-- a phone has no height for the title: the tabs take its place beside the close key
		head = if pocket then 56 else 134
		title.Visible, rule.Visible = not pocket, not pocket
		tabs.Position = UDim2.fromOffset(26, if pocket then 6 else 72)
		content.Position = UDim2.fromOffset(18, head)
		content.Size = UDim2.new(content.Size.X.Scale, content.Size.X.Offset, 1, -head - 16)
		-- the counter: the piece, its name, what it is (where there is room), the keys
		local about = if pocket then 0 else 78
		counter.frame.Size = UDim2.new(0, if pocket then math.min(226, math.floor(panel.Size.X.Offset * 0.32)) else 226, 1, -head - 16)
		counter.frame.Position = UDim2.new(1, -26, 0, head)
		counter.view.Size = UDim2.new(1, 0, 1, -(28 + about + 52))
		counter.name.Position, counter.name.Size = UDim2.new(0, 0, 1, -(28 + about + 50)), UDim2.new(1, 0, 0, 26)
		counter.about.Position, counter.about.Size, counter.about.Visible = UDim2.new(0, 0, 1, -(about + 52)), UDim2.new(1, 0, 0, about), not pocket
		-- on a phone the panel fills the height: the key goes inside the corner, not over the screen edge
		closeKey.button.Position = if pocket then UDim2.new(1, -30, 0, 26) else UDim2.new(1, -6, 0, 6)
		closeKey.button.Size = UDim2.fromOffset(if pocket then 46 else 56, if pocket then 46 else 56)
		-- beside the face, under the toasts (HUD)
		notes.Position, notes.Size = if pocket then UDim2.new(1, -92, 0, 196) else UDim2.new(1, -216, 0, 420), UDim2.fromOffset(if pocket then 190 else 320, 0)
	end

	launch = Art.button({ Name = "BookKey", Parent = area, AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(66, 66), art = "book", text = "BOOK", ZIndex = 3 }).button
	PadFocus.shortcut(launch)

	notes = make("Frame", { Parent = area, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -36, 0, 310), Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y })
	make("UIListLayout", { Parent = notes, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Right })

	-- the book: a paper card with a hard shadow, printed header and ink rule
	local holder, face = Ui.card({ Name = "SalonLife", Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(820, 640), corner = 6, shadow = 8, Visible = false, ZIndex = 20 })
	panel = holder
	-- the salon and its papers go dark behind the open book; a tap there closes it
	local backdrop = make("TextButton", { Name = "Backdrop", Parent = gui, Text = "", AutoButtonColor = false, BackgroundColor3 = INK, BackgroundTransparency = 0.35, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 800, 1, 800), Visible = false, ZIndex = 19 })
	backdrop.Activated:Connect(function()
		holder.Visible = false
	end)
	holder.Active = true -- blank paper must not pass taps through to the ticket behind it
	make("UISizeConstraint", { Parent = holder, MaxSize = Vector2.new(820, 640) })
	title = text({ Parent = face, Text = "SALON LIFE", FontFace = Ui.F.print, TextSize = 34, Position = UDim2.fromOffset(26, 14), Size = UDim2.new(1, -110, 0, 42) })
	scrollHint = Ui.text({ Parent = face, Position = UDim2.fromOffset(316, 16), Size = UDim2.fromOffset(400, 38), Text = "Right stick scrolls     B back", TextSize = 22, TextXAlignment = Enum.TextXAlignment.Right })
	rule = make("Frame", { Parent = face, BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.fromOffset(26, 58), Size = UDim2.new(1, -52, 0, 3) })
	local close = Ui.key({ Parent = face, Size = UDim2.fromOffset(56, 56), round = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), ZIndex = 30 })
	Ui.glyph(close.face, "cross", 22, INK, nil, 36)
	closeKey = close

	tabs = make("Frame", { Parent = face, BackgroundTransparency = 1, Position = UDim2.fromOffset(26, 72), Size = UDim2.new(1, -52, 0, 52) })
	make("UIListLayout", { Parent = tabs, FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
	for i, t in { { "goals", "GOALS" }, { "regulars", "REGULARS" }, { "book", "BOOK" }, { "boards", "BOARDS" }, { "style", "STYLE" } } do
		local k = Ui.key({ Parent = tabs, Size = UDim2.fromOffset(146, 48), text = t[2], textSize = 15, onClick = function()
			state.tab = t[1]
			MetaUI.refresh()
		end })
		k.button.LayoutOrder = i
		tabButtons[t[1]] = k
	end

	content = make("ScrollingFrame", { Parent = face, BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(18, 134), Size = UDim2.new(1, -36, 1, -150),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = INK })
	make("UIListLayout", { Parent = content, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
	make("UIPadding", { Parent = content, PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8) })

	-- the jewellery counter
	local side = make("Frame", { Name = "Counter", Parent = face, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -26, 0, 134), Size = UDim2.new(0, 226, 1, -150), Visible = false })
	counter = { frame = side }
	counter.view = make("ViewportFrame", { Parent = side, BackgroundColor3 = C(52, 46, 66), Size = UDim2.new(1, 0, 1, -96), Ambient = C(150, 150, 160), LightColor = C(255, 250, 240), LightDirection = Vector3.new(-0.4, -1, -0.6) }, { corner(4), Ui.stroke(2) })
	counter.name = Ui.fitLabel(text({ Parent = side, FontFace = Ui.F.print, TextSize = 20, TextWrapped = false }))
	counter.about = text({ Parent = side, TextSize = 15, TextColor3 = MUTED, TextYAlignment = Enum.TextYAlignment.Top })
	local function wear(left: boolean)
		return function()
			local id = shelf.piece
			ask("wear", { id = id, left = left, off = select(if left then 1 else 2, handsOf(state.meta, id)) })
		end
	end
	local low = UDim2.new(0, 0, 1, 0)
	counter.left = Ui.key({ Name = "Left", Parent = side, AnchorPoint = Vector2.new(0, 1), Position = low, Size = UDim2.new(0.5, -4, 0, 44), text = "LEFT", textSize = 15, onClick = wear(true) })
	counter.right = Ui.key({ Name = "Right", Parent = side, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.new(0.5, -4, 0, 44), text = "RIGHT", textSize = 15, onClick = wear(false) })
	counter.buy = Ui.key({ Name = "Buy", Parent = side, AnchorPoint = Vector2.new(0, 1), Position = low, Size = UDim2.new(1, 0, 0, 44), textSize = 17, onClick = function()
		local it, m = MC.ITEM_BY_ID[shelf.piece], state.meta
		if not owns(m, it.id) then
			if it.pass == Config.STARTER.pass then -- all that is in the pack is on its own sheet
				require(script.Parent:WaitForChild("HudStarter")).open()
			elseif it.pass then
				PassKeys.buy(it.pass)
			else
				ask("buy", it.id)
			end
		elseif not wearing(m, it) then
			ask("equip", it.id)
		end
	end })
	for _, pass in { "jewelryBox", "matchingGloves", Config.STARTER.pass } do
		PassKeys.changed(pass, restock)
	end
	for _, name in { "PairOffer", "PairGlove", "Staff" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			applyCosmetics()
			restock()
		end)
	end

	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		backdrop.Visible = panel.Visible
		gui.DisplayOrder = if panel.Visible then 7 else 4 -- over the touch buttons while open, under them otherwise
		if not panel.Visible then -- the photos are taken again next time: whole heads are too much to keep behind a closed book
			closings += 1
			table.clear(shots)
			for _, card in content:GetChildren() do
				if card.Name == "Cover" then
					card:Destroy()
				end
			end
		end
		if not panel.Visible and returnToPause then
			local done = returnToPause
			returnToPause = nil
			task.defer(done)
		end
	end)
	layout()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)

	launch.Activated:Connect(function()
		panel.Visible = not panel.Visible
		if panel.Visible then
			spring()
		end
	end)
	local function shut()
		panel.Visible = false
	end
	close.button.Activated:Connect(shut)
	PadFocus.menu(panel, shut, tabButtons.goals.button)
end

function MetaUI.openHands(done)
	state.tab, state.section, shelf.shown = "style", "hands", nil
	returnToPause = done
	panel.Visible = true
	spring()
end

-- Results, title and time card own the screen (HUD modal). noBook: the key is not there yet for somebody's first customers.
function MetaUI.setHidden(on: boolean, noBook: boolean?)
	if gui then
		gui.Enabled = not on
		launch.Visible = not noBook
	end
end

function MetaUI.init(opts)
	opts = opts or {}
	customers = opts.customers or customers
	for _, h in (opts.hands or {}) do
		table.insert(hands, h)
	end
	build()
	RunService:BindToRenderStep("MetaCosmetics", Enum.RenderPriority.Camera.Value + 2, Jewelry.update) -- after SalonClient poses the bones
	task.spawn(function()
		local Hands = require(script.Parent:WaitForChild("Hands"))
		while true do
			pcall(remoteCosmetics, Hands)
			task.wait(1)
		end
	end)

	local net = Net.get()
	net.Shop.OnClientEvent:Connect(function(kind, a, b)
		if kind == "enter" and not a.watch then
			returnToPause, panel.Visible, state.meta, shelf.shown = nil, false, nil, nil
			state.cash, state.served = a.profile.own or a.profile.cash, a.profile.served -- (cosmetics are paid from your own)
			MetaUI.fetch()
		elseif kind == "profile" and type(a) == "table" then
			state.cash = tonumber(a.own or a.cash) or state.cash
			state.served = tonumber(a.served) or state.served
			setMeta(a.meta)
		elseif kind == "customer" and type(a) == "number" then
			onArrival(b)
		end
	end)

	task.spawn(function()
		local folder = net.Op.Parent
		req = folder:WaitForChild("MetaRequest", 60)
		local ev = folder:WaitForChild("MetaEvent", 60)
		if ev then
			ev.OnClientEvent:Connect(function(kind, payload)
				if kind == "visit" then
					onVisit(payload)
				elseif kind == "pair" then
					offerPair(payload)
				end
			end)
		end
		MetaUI.fetch()
	end)

	-- tool skins follow new station and held tool models
	task.spawn(function()
		local tools = workspace:WaitForChild("SalonTools", 30)
		if not tools then
			return
		end
		tools.DescendantAdded:Connect(function(d)
			if d:IsA("Model") and Config.TOOL_BY_ID[d.Name] and state.meta and state.meta.equip.tool ~= MC.DEFAULT_EQUIP.tool then
				task.defer(skinModel, d, state.meta.equip)
			end
		end)
	end)
end

return MetaUI
