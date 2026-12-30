-- HudDay: the campaign on paper. The pill (money of the day's goal, one dot per customer), the calendar page that drops in when a
-- day opens, and the closing card: page 1 is what the day was worth, page 2 the supply truck.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MetaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MetaConfig"))
local Orders = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Orders"))
local Art = require(script.Parent:WaitForChild("HudArt"))
local HudLobby = require(script.Parent:WaitForChild("HudLobby"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Shop = require(script.Parent:WaitForChild("HudShop"))

local C, F = Ui.C, Ui.F
local MID, ROUND = Vector2.new(0.5, 0.5), UDim.new(0.5, 0)
local Day = {}

-- A tear-off calendar page: coral binding, the day's number.
local function calendar(parent: Instance, px: number, day: number, pos: UDim2, anchor: Vector2, z: number)
	local r = math.max(3, px // 12)
	local page = Ui.frame({ Name = "Calendar", Parent = parent, AnchorPoint = anchor, Position = pos, Size = UDim2.fromOffset(px, px), BackgroundColor3 = C.white, ZIndex = z }, { Ui.corner(r), Ui.stroke(if px > 60 then 4 else 2) })
	local band = Ui.frame({ Parent = page, Size = UDim2.fromScale(1, 0.3), BackgroundColor3 = C.cuff, ZIndex = 1 }, { Ui.corner(r) })
	if px >= 60 then -- smaller, the word would not be readable: the binding alone says calendar
		Ui.text({ Parent = band, Size = UDim2.fromScale(1, 1), Text = "DAY", FontFace = F.print, TextSize = math.floor(px * 0.2), ZIndex = 2 })
	end
	Ui.text({ Parent = page, Position = UDim2.fromScale(0, 0.3), Size = UDim2.fromScale(1, 0.7), Text = tostring(day), FontFace = F.print, TextSize = math.min(100, math.floor(px * (if day < 100 then 0.56 else 0.38))), ZIndex = 2 })
	return page
end

local function goalBar(parent: Instance, size: UDim2, pos: UDim2, textSize: number)
	local track = Ui.frame({ Parent = parent, Position = pos, Size = size, BackgroundColor3 = C.paper2, ZIndex = 2 }, { Ui.corner(ROUND), Ui.stroke(2) })
	local fill = Ui.frame({ Parent = track, Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.star, ZIndex = 3 }, { Ui.corner(ROUND) })
	local label = Ui.text({ Parent = track, Size = UDim2.fromScale(1, 1), Text = "", FontFace = F.key, TextSize = textSize, ZIndex = 4 })
	return function(cash: number, target: number)
		fill.Size = UDim2.fromScale(math.clamp(cash / math.max(target, 1), 0, 1), 1)
		fill.BackgroundColor3 = if cash >= target then C.teal else C.star
		label.Text = Ui.money(cash) .. " / " .. Ui.money(target)
	end
end

----------------------------------------------------------------------------------------------------
-- The pill on the HUD: what the day has earned of its goal, and one dot per customer. info = {n, open, size, done, target, cash} from the server.
function Day.strip(parent: Instance, pocket: boolean)
	local k = if pocket then 0.56 else 1
	-- desktop: top centre, over the chair rail. Phone: left of the shop, book and card keys.
	local holder = Ui.frame({
		Name = "DayStrip", Parent = parent, AnchorPoint = Vector2.new(if pocket then 1 else 0.5, 0), Position = if pocket then UDim2.new(1, -228, 0, 8) else UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(0, 80 * k), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.ink, BackgroundTransparency = 0.12, Visible = false, ZIndex = 3,
	}, { Ui.corner(ROUND), Ui.list(12 * k, true), Ui.pad(10 * k, 0, 30 * k, 0) })
	local coin = Art.put({ Parent = holder, LayoutOrder = 1, Size = UDim2.fromOffset(62 * k, 62 * k), ZIndex = 4 }, "coin")
	local words = Ui.frame({ Parent = holder, LayoutOrder = 2, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 4 })
	local function line(y: number, h: number, gap: number)
		return Ui.frame({ Parent = words, Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(0, h), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 4 }, { Ui.list(gap, true) })
	end
	local function big(row, order: number, size: number, color: Color3)
		return Ui.comic({ Parent = row, LayoutOrder = order, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, Text = "", TextSize = size * k, TextColor3 = color, ZIndex = 5 }, if pocket then 1.5 else 2)
	end
	local top, bottom = line(0.08, 0.5, 8 * k), line(0.58, 0.32, if pocket then 3 else 6)
	local cash, target = big(top, 1, 38, C.white), big(top, 2, 26, C.star)
	local dayName = Ui.text({ AutoLocalize = false, Parent = bottom, LayoutOrder = 0, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, Text = "", FontFace = F.key, TextSize = 20 * k, TextColor3 = C.paper, ZIndex = 5 })
	local pop = Ui.scaleOf(coin)
	local last
	local api = {}

	function api.set(info)
		holder.Visible = info ~= nil and info.open == true
		if not holder.Visible then
			return
		end
		local from = if last and last.n == info.n then last.cash else info.cash
		target.Text, dayName.Text = "/ " .. info.target, Ui.format("Day", "DAY %d", info.n)
		target.TextColor3 = if info.cash >= info.target then Color3.fromRGB(124, 245, 201) else C.star
		if info.cash > from then -- the pay counts up while the coin jumps
			Ui.run(0.7, Ui.QUAD, Ui.OUT, function(a)
				cash.Text = Ui.money(from + (info.cash - from) * a)
			end)
			pop.Scale = 1.5
			Ui.tw(pop, 0.6, { Scale = 1 }, Ui.BACK)
		else
			cash.Text = Ui.money(info.cash)
		end
		for _, p in bottom:GetChildren() do
			if p:IsA("Frame") then
				p:Destroy()
			end
		end
		local px = if pocket then 9 else 18
		for i = 1, info.size do
			Ui.frame({ Parent = bottom, LayoutOrder = i, Size = UDim2.fromOffset(px, px), BackgroundColor3 = if i <= info.done then C.teal elseif i == info.done + 1 then C.star else C.white, ZIndex = 5 }, { Ui.corner(ROUND), Ui.stroke(if pocket then 1 else 2) })
		end
		if last and last.n == info.n and last.cash < last.target and info.cash >= info.target then -- goal reached
			Ui.sfx("ding", 0.7, 1.4)
		end
		last = info
	end

	-- A day opens: its page drops in with the number of customers and the goal, then flies up to the strip.
	function api.banner(info)
		local px = if pocket then 110 else 220
		local box = Ui.frame({ Name = "DayOpens", Parent = parent, AnchorPoint = MID, Position = UDim2.fromScale(0.5, -0.3), Size = UDim2.fromOffset(px * 2, px * 1.6), Rotation = -12, ZIndex = 25 })
		calendar(box, px, info.n, UDim2.fromScale(0.5, 0), Vector2.new(0.5, 0), 1)
		local goal = Ui.dymo(box, "GOAL " .. Ui.money(info.target), if pocket then 30 else 52, if pocket then 18 else 32)
		goal.AnchorPoint, goal.Position, goal.ZIndex = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, px + (if pocket then 10 else 18)), 2
		Ui.tw(box, 0.45, { Position = UDim2.fromScale(0.5, 0.4), Rotation = 0 }, Ui.BACK)
		Ui.sfx("drop", 0.6)
		task.delay(2.2, function()
			Ui.tw(box, 0.35, { Position = UDim2.fromScale(0.5, -0.3) }, Ui.QUAD, Ui.IN)
			Ui.tw(Ui.scaleOf(box), 0.35, { Scale = 0.3 }, Ui.QUAD, Ui.IN)
			task.wait(0.4)
			box:Destroy()
		end)
	end
	return api
end

----------------------------------------------------------------------------------------------------
-- Closing time. H: {gui, pocket, data = {n, cash, bonus, target, hit, visits, best = {name, total, stars}}, profile(), buy(id), onNext(), onClose(),
-- onDecorate(), opensAt() -> os.clock() time at which the next day starts by itself (a partner is waiting) | nil}
function Day.card(H)
	local d, pocket = H.data, H.pocket
	local api = { open = true }
	local W, Hh, pad = if pocket then 780 else 1240, if pocket then 336 else 680, if pocket then 18 else 44
	local shownAt, page, ready = os.clock(), 1, false
	local conns = {}
	local cash = tonumber(d.cash) or 0
	local target, bonus = tonumber(d.target) or 0, tonumber(d.bonus) or 0
	-- under the toasts (30), which answer a purchase; a button, so nothing behind it takes a tap
	local shade = Ui.new("TextButton", { Name = "DayShade", Parent = H.gui, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 400, 1, 400), Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = C.ink, BackgroundTransparency = 0.45, ZIndex = 19 })
	local REST = UDim2.fromScale(0.5, 0.5)
	local holder, face = Ui.card({ Name = "DayCard", Parent = H.gui, AnchorPoint = MID, Position = REST - UDim2.fromScale(0, 1.3), Size = UDim2.fromOffset(W, Hh), Rotation = -1, corner = 8, shadow = if pocket then 5 else 8, ZIndex = 20 })
	-- Friends stays pinned across both pages. The phone footer reserves a slot for it.
	local invite = Ui.key({ Name = "Invite", Parent = holder, AnchorPoint = Vector2.new(1, 0.5), Position = if pocket then UDim2.new(1, -222, 1, -52) else UDim2.new(1, -pad, 0, 0), Size = if pocket then UDim2.fromOffset(130, 68) else UDim2.fromOffset(240, 72), text = "INVITE", font = F.comic, textSize = if pocket then 16 else 32, labelStroke = if pocket then 2 else 3, ZIndex = 4, onClick = HudLobby.together })
	invite.label.Position, invite.label.Size = UDim2.fromScale(0.32, 0), UDim2.fromScale(0.66, 1)
	Art.put({ Parent = invite.face, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.03, 0.42), Size = UDim2.fromScale(0.33, if pocket then 0.84 else 1.1), ZIndex = 8 }, "friends")
	-- the salon's furniture, between days too
	Ui.key({ Name = "Decorate", Parent = holder, AnchorPoint = Vector2.new(1, 0.5), Position = if pocket then UDim2.new(1, -360, 1, -52) else UDim2.new(1, -pad - 256, 0, 0), Size = if pocket then UDim2.fromOffset(150, 68) else UDim2.fromOffset(240, 72), text = "DECORATE", textSize = if pocket then 16 else 30, variant = "paper", ZIndex = 4, onClick = H.onDecorate })
	local body
	local function fresh()
		if body then
			body:Destroy()
		end
		body = Ui.frame({ Name = "Page", Parent = face, Position = UDim2.fromOffset(pad, pad), Size = UDim2.new(1, -2 * pad, 1, -2 * pad), ZIndex = 2 })
	end

	local wait, advance
	local function nextKey(text: string, onClick)
		local pos = if not pocket then UDim2.new(1, -330, 1, 0) elseif page == 2 then UDim2.fromOffset(340, 30) else UDim2.new(1, 0, 0, 116)
		wait = Ui.text({ AutoLocalize = false, Parent = body, AnchorPoint = Vector2.new(1, 1), Position = pos, Size = if pocket then UDim2.fromOffset(144, 30) else UDim2.fromOffset(520, 84), Text = "", TextSize = if pocket then 15 else 24, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3 })
		advance = Ui.key({ Parent = body, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = if pocket then UDim2.fromOffset(190, 68) else UDim2.fromOffset(310, 86), text = text, textSize = if pocket then 19 else 30, ZIndex = 4, onClick = onClick })
		advance.button.SelectionOrder = -1
	end

	-- page 2: a row of crates with a picture, what it adds and the price on the key; what is not on the truck yet shows its day
	local seen = {}
	local function goNext()
		if page == 2 and not ready then
			ready = true
			task.delay(4, function()
				ready = false -- still here: the request may have been lost, so the key works again (asking twice is harmless)
			end)
			H.onNext()
		end
	end
	local function supplies()
		if page == 1 and H.marker then H.marker("truck") end
		page = 2
		fresh()
		local p = H.profile()
		local money = p.cash or 0
		Ui.text({ Parent = body, Size = if pocket then UDim2.fromOffset(190, 30) else UDim2.new(0.6, 0, 0, 60), Text = "SUPPLY TRUCK", FontFace = F.print, TextSize = if pocket then 27 else 54, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
		Ui.text({ Parent = body, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.4, 0, 0, if pocket then 30 else 60), Text = Ui.money(money), FontFace = F.till, TextSize = if pocket then 26 else 56, TextColor3 = C.tealLo, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3 })
		local list = Config.supplies(p)
		local n = math.max(#list, 1)
		local gap = if pocket then 10 else 20
		local w = math.min(if pocket then 170 else 260, (W - 2 * pad - (n - 1) * gap) // n)
		local h = if pocket then 186 else 400
		local row = Ui.frame({ Parent = body, Position = UDim2.fromOffset(0, if pocket then 38 else 78), Size = UDim2.new(1, 0, 0, h), ZIndex = 3 }, { Ui.list(gap, true, Enum.HorizontalAlignment.Center) })
		local first
		local now = {}
		for i, s in list do
			local it = s.item
			now[it.id] = true
			-- the card sits in the middle of a slot of its own, so that it grows and tips about its centre
			local slot = Ui.frame({ Parent = row, LayoutOrder = i, Size = UDim2.fromOffset(w, h), ZIndex = 3 })
			local crate, inside = Ui.card({ Parent = slot, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w, h), color = if s.stock then C.white else C.paper2, corner = 8, shadow = if pocket then 3 else 5, stroke = if pocket then 2 else 3, ZIndex = 3 })
			Ui.lift(slot, crate)
			local side = if pocket then 44 else math.min(170, (w - 20) // 1.1)
			local art = Ui.frame({ Parent = inside, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if pocket then 4 else 16), Size = UDim2.fromOffset(side * 1.1, side), ZIndex = 2 })
			Shop.illustrate(art, it.id, 2, not s.stock)
			local y = side + (if pocket then 6 else 20)
			local itemName = Ui.text({ Parent = inside, Position = UDim2.fromOffset(4, y), Size = UDim2.new(1, -8, 0, if pocket then 20 else 38), Text = it.name, FontFace = F.print, TextSize = if pocket then 16 else 27, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
			if pocket then Ui.fitLabel(itemName) end
			if s.stock then
				Ui.text({ Parent = inside, Position = UDim2.fromOffset(6, y + (if pocket then 20 else 38)), Size = UDim2.new(1, -12, 0, if pocket then 36 else 52), AutoLocalize = false, Text = Shop.adds(it), TextSize = if pocket then 14 else 18, TextColor3 = C.tealLo, TextScaled = pocket, TextWrapped = true, ZIndex = 3 })
				local short = it.price - money
				local k = Ui.key({ Parent = inside, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if pocket then -6 else -16), Size = UDim2.fromOffset(w - (if pocket then 16 else 40), if pocket then 68 else 72), text = Ui.money(it.price), textSize = if pocket then 20 else 32, variant = if short > 0 then "off" else "stamp", ZIndex = 4, onClick = function()
					H.buy(it.id)
				end })
				first = first or (short <= 0 and k.button)
			else
				if Config.inStock(it, p.day, p.off) then -- it only waits for the one before it
					Ui.text({ Parent = inside, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if pocket then -14 else -30), Size = UDim2.new(1, 0, 0, if pocket then 30 else 50), Text = "up next", TextSize = if pocket then 15 else 24, TextColor3 = C.muted, ZIndex = 3 })
				else
					calendar(inside, if pocket then 60 else 120, Config.truckDay(it, p.off), UDim2.new(0.5, 0, 1, if pocket then -10 else -24), Vector2.new(0.5, 1), 4)
				end
			end
			if not seen[it.id] then -- new on the row: pops in, one after another
				local sc = Ui.scaleOf(crate)
				sc.Scale = 0.01
				task.delay(0.08 * i, Ui.tw, sc, 0.3, { Scale = 1 }, Ui.BACK)
			end
		end
		seen = now
		local new = Config.UNLOCK_BY_ID[Orders.nextFresh(p.fresh, p.off)]
		if new then -- what was just bought is what the first customer will ask for (Orders.withFresh)
			Ui.text({ Parent = body, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = if pocket then UDim2.fromOffset(236, 60) else UDim2.fromOffset(660, 84), TextWrapped = pocket, AutoLocalize = false, Text = Ui.format("Tomorrow", "First up tomorrow: %s!", Ui.translate(new.name)), TextSize = if pocket then 17 else 30, TextColor3 = C.tealLo, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
		end
		nextKey("NEXT DAY", goNext)
		advance.button.NextSelectionUp = first or invite.button
	end

	-- page 1, under the money: who went best, and what there is to come back for. Only what there is something to say about.
	local function news(y: number)
		local p = H.profile()
		local list = {}
		if d.best then
			table.insert(list, { "BEST CUSTOMER", Ui.short(d.best.name), string.format("%d stars, %d%%", d.best.stars, math.round(d.best.total)) })
		end
		local meta, today = p.meta, MetaConfig.dayOf(workspace:GetServerTimeNow())
		local reg, days = MetaConfig.nextBooking(meta, today)
		local daily = "+" .. Ui.money(Config.dailyBonus(Config.tierFor(p.unlocked or {})))
		if reg and days == 0 then
			table.insert(list, { "BOOKED", Ui.short(reg.name), MetaConfig.bookedText(days) })
		elseif reg then
			table.insert(list, { "TOMORROW", Ui.short(reg.name), "is booked, " .. daily .. " bonus" })
		else
			table.insert(list, { "TOMORROW", daily .. " bonus", "for your first shift" })
		end
		if meta and #meta.daily.goals > 0 then
			local n, done = MetaConfig.streakNow(meta, today), 0
			for _, g in meta.daily.goals do
				done += if g.done then 1 else 0
			end
			local prize = "+" .. Ui.money(MetaConfig.STREAK_BONUS * math.min(n + 1, 7))
			table.insert(list, if meta.streak.last == today then { "STREAK", n .. (if n == 1 then " day" else " days"), prize .. " tomorrow" }
				else { "DAILY GOALS", done .. " of " .. #meta.daily.goals .. " done", "all of them: " .. prize })
		end
		local crate = Config.supplies(p)[1]
		if crate then
			table.insert(list, { "ON THE TRUCK", crate.item.name, if crate.stock then "tonight, " .. Ui.money(crate.item.price) else "on day " .. Config.truckDay(crate.item, p.off), crate.item.id })
		end
		local gap, h = if pocket then 8 else 16, if pocket then 58 else 132
		local w = (W - 2 * pad - 3 * gap) // 4
		local row = Ui.frame({ Name = "News", Parent = body, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, h), ZIndex = 3 }, { Ui.list(gap, true, Enum.HorizontalAlignment.Center) })
		for i, t in list do
			local tile, inside = Ui.card({ Parent = row, Size = UDim2.fromOffset(w, h), color = C.white, corner = 8, shadow = if pocket then 2 else 4, stroke = if pocket then 2 else 3, ZIndex = 3 })
			tile.LayoutOrder = i
			local x = if pocket then 8 else 14
			if t[4] then
				local side = if pocket then 40 else 64
				Shop.illustrate(Ui.frame({ Parent = inside, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, x, 0.5, 0), Size = UDim2.fromOffset(side * 1.1, side), ZIndex = 2 }), t[4], 2)
				x += side * 1.1 + (if pocket then 6 else 10)
			end
			local function line(top: number, height: number, text: string, size: number, face, color: Color3)
				local label = Ui.text({ Parent = inside, Position = UDim2.new(0, x, top, 0), Size = UDim2.new(1, -x - 6, height, 0), Text = text, FontFace = face, TextSize = size, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
				if pocket then Ui.fitLabel(label) end
			end
			line(0.06, 0.26, t[1], if pocket then 12 else 18, F.key, C.muted)
			line(0.32, 0.36, t[2], if pocket then 16 else 26, F.print, C.ink)
			line(0.68, 0.26, t[3], if pocket then 12 else 20, F.key, C.tealLo)
			local sc = Ui.scaleOf(tile)
			sc.Scale = 0.01
			task.delay(0.5 + 0.12 * i, Ui.tw, sc, 0.3, { Scale = 1 }, Ui.BACK)
		end
	end

	local function closing()
		fresh()
		local px = if pocket then 100 else 230
		calendar(body, px, tonumber(d.n) or 1, UDim2.new(), Vector2.zero, 3)
		local x = px + (if pocket then 26 else 54)
		local width = W - 2 * pad - x
		local visits = d.visits or {}
		local gap = if pocket then 7 else 14
		local size = math.min(if pocket then 52 else 104, width // math.max(#visits, 1) - gap)
		local faces = Ui.frame({ Parent = body, Position = UDim2.fromOffset(x, if pocket then 4 else 8), Size = UDim2.fromOffset(width, if pocket then 54 else 108), ZIndex = 3 }, { Ui.list(gap, true) })
		local money = Ui.text({ Parent = body, Position = UDim2.fromOffset(x, if pocket then 74 else 142), Size = UDim2.fromOffset(if pocket then width - 156 else width, if pocket then 52 else 104), Text = "$0", FontFace = F.till, TextSize = if pocket then 46 else 96, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
		if pocket then Ui.fitLabel(money) end
		local setGoal = goalBar(body, UDim2.new(1, 0, 0, if pocket then 30 else 56), UDim2.fromOffset(0, px + (if pocket then 26 else 54)), if pocket then 18 else 32)
		setGoal(0, target)
		news(px + (if pocket then 64 else 126))
		nextKey("SUPPLIES", supplies)
		task.spawn(function()
			task.wait(0.5)
			for i, stars in visits do
				if not body.Parent or page ~= 1 then
					return
				end
				local sc = Ui.scaleOf(Ui.mug(faces, stars, size, i))
				sc.Scale = 0.01
				Ui.tw(sc, 0.2, { Scale = 1 }, Ui.BACK)
				Ui.sfx("pop", 0.4, 0.9 + 0.08 * i)
				task.wait(0.14)
			end
			Ui.run(0.8, Ui.QUAD, Ui.OUT, function(a)
				money.Text = Ui.money(cash * a)
				setGoal(cash * a, target)
			end)
			task.wait(0.85)
			if d.hit and page == 1 and api.open then
				local stamp = Ui.frame({ Parent = body, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4, 1, if pocket then -4 else -8), Size = UDim2.fromOffset(0, if pocket then 44 else 76), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 5 }, { Ui.corner(6), Ui.stroke(if pocket then 3 else 5, C.tealLo), Ui.pad(if pocket then 14 else 24, 0) })
				Ui.text({ Parent = stamp, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, AutoLocalize = false, Text = Ui.format("GoalBonus", "GOAL!  +%s", Ui.money(bonus)), FontFace = F.print, TextSize = if pocket then 26 else 46, TextColor3 = C.tealLo, ZIndex = 5 })
				local sc = Ui.scaleOf(stamp)
				sc.Scale = 2.2
				Ui.tw(sc, 0.16, { Scale = 1 }, Ui.QUAD, Ui.IN)
				Ui.sfx("register", 0.7)
			elseif cash < target and page == 1 and api.open then
				Ui.text({ Parent = body, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = if pocket then UDim2.fromOffset(236, 60) else UDim2.fromOffset(500, 84), TextWrapped = pocket, AutoLocalize = false, Text = Ui.format("GoalShort", "%s short of the goal", Ui.money(target - cash)), TextSize = if pocket then 17 else 30, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
			end
		end)
	end

	function api.refresh() -- the profile changed: new cash, maybe one crate less
		if api.open and page == 2 then
			supplies()
		end
	end
	function api.close()
		if not api.open then
			return
		end
		api.open = false
		for _, c in conns do
			c:Disconnect()
		end
		GuiService.SelectedObject = nil
		shade:Destroy()
		Ui.tw(holder, 0.3, { Position = REST - UDim2.fromScale(0, 1.3) }, Ui.QUAD, Ui.IN)
		task.delay(0.3, function()
			holder:Destroy()
		end)
		H.onClose()
	end

	table.insert(conns, UserInputService.InputBegan:Connect(function(input)
		local kc = input.KeyCode
		if HudLobby.up() or os.clock() - shownAt < 0.6 or GuiService.SelectedObject then
			return -- a pad with a key selected presses that key
		end
		if kc == Enum.KeyCode.Return or kc == Enum.KeyCode.Space or kc == Enum.KeyCode.ButtonA then
			shownAt = os.clock()
			if page == 1 then
				supplies()
			else
				goNext()
			end
		end
	end))
	closing() -- makes `wait`
	if H.marker then H.marker("summary") end
	PadFocus.menu(holder, nil, advance.button)
	task.spawn(function()
		while api.open do
			local at = H.opensAt()
			if at and page == 1 and at - os.clock() < 30 then
				supplies() -- the next day is coming: nobody misses the truck
			end
			wait.Text = if at then Ui.format("Countdown", "next day in %d", math.max(0, math.ceil(at - os.clock()))) else ""
			task.wait(0.25)
		end
	end)
	Ui.tw(holder, 0.5, { Position = REST }, Ui.BACK)
	Ui.sfx("drop", 0.6)
	return api
end

return Day
