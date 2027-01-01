-- HudDay: the campaign on paper. The pill (money of the day's goal, one dot per customer), the calendar page that drops in when a
-- day opens, and the closing card: page 1 is what the day was worth, then the supply truck: the real one outside (client/Truck,
-- client/TruckShop), or page 2 where that cannot come.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local AfterRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AfterHours"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Furnishings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Furnishings"))
local MetaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MetaConfig"))
local Orders = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Orders"))
local SalonEvents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SalonEvents"))
local Stylist = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Stylist"))
local Vip = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Vip"))
local Art = require(script.Parent:WaitForChild("HudArt"))
local HudLobby = require(script.Parent:WaitForChild("HudLobby"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local Tour = require(script.Parent:WaitForChild("HudTour"))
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
	end, track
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
	local crew = Ui.text({ Name = "Crew", AutoLocalize = false, Parent = bottom, LayoutOrder = 99, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, Text = "", FontFace = F.key, TextSize = 20 * k, Visible = false, ZIndex = 5 })
	local pop = Ui.scaleOf(coin)
	local last
	local api = {}

	function api.crew(text: string?, color: Color3) -- the crew goal, after the day's dots; nil = none
		crew.Visible, crew.Text, crew.TextColor3 = text ~= nil, text or "", color
	end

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
		for i = 1, info.size do -- the day's customers: served (ticked), the one in the chair (lit), still to come (grey)
			local served, now = i <= info.done, i == info.done + 1
			local color = if served then C.teal elseif now then C.star else C.dim
			local one = Ui.frame({ Name = "Customer" .. i, Parent = bottom, LayoutOrder = i, Size = UDim2.fromOffset(24, 26), ZIndex = 5 })
			Ui.frame({ Parent = one, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(22, 12), BackgroundColor3 = color, ZIndex = 5 }, { Ui.corner(6), Ui.stroke(2) })
			Ui.circle(one, 15, color, UDim2.fromOffset(12, 8), 2, 6)
			if served then
				Ui.glyph(one, "tick", 16, C.white, UDim2.fromScale(0.5, 0.55), 7)
			end
		end
		if last and last.n == info.n and last.cash < last.target and info.cash >= info.target then -- goal reached
			Ui.sfx("ding", 0.7, 1.4)
		end
		last = info
	end

	-- A day opens: the event (Day.event), and its page drops in with the number of customers and the goal, then flies up to the strip.
	function api.banner(info)
		Day.event(parent, pocket)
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

-- What is different today, if the server found the salon an event (server/Shift.setEvent): it drops in under the day's page, for as long as it takes to read.
function Day.event(parent: Instance, pocket: boolean)
	local event = SalonEvents.byId(Lobby.shared.event or "")
	if not event then
		return
	end
	local w, h, c = if pocket then 330 else 580, if pocket then 58 else 96, event.color
	local drop = if pocket then 0 else 186
	local box, face = Ui.card({ Name = "EventOpens", Parent = parent, AnchorPoint = MID, Position = UDim2.fromScale(0.5, -0.3), Size = UDim2.fromOffset(w, h),
		color = Color3.fromRGB(c[1], c[2], c[3]), corner = 14, shadow = 4, ZIndex = 25 })
	Ui.fitLabel(Ui.text({ Name = "Event", Parent = face, Position = UDim2.new(0, 10, 0.06, 0), Size = UDim2.new(1, -20, 0.52, 0), Text = event.name, FontFace = F.comic, TextSize = if pocket then 26 else 42, TextColor3 = C.ink, ZIndex = 3 }))
	Ui.fitLabel(Ui.text({ Name = "Hook", Parent = face, Position = UDim2.new(0, 10, 0.58, 0), Size = UDim2.new(1, -20, 0.34, 0), Text = event.hook, FontFace = F.key, TextSize = if pocket then 17 else 26, TextColor3 = C.ink, ZIndex = 3 }))
	Ui.tw(box, 0.45, { Position = UDim2.new(0.5, 0, 0.4, drop) }, Ui.BACK)
	task.delay(4.5, function()
		Ui.tw(box, 0.35, { Position = UDim2.fromScale(0.5, -0.3) }, Ui.QUAD, Ui.IN)
		task.wait(0.4)
		box:Destroy()
	end)
end

----------------------------------------------------------------------------------------------------
-- Closing time. H: {gui, pocket, data = {n, cash, bonus, target, hit, visits, best = {name, total, stars}}, profile(), buy(id), onNext(), onClose(),
-- onDecorate(), onAfter() (After Hours), busy() -> the card waits under something, opensAt() -> os.clock() time at which the next day starts by itself (a partner is waiting) | nil,
-- ready() -> {n, of} of the salon who asked for the next day | nil,
-- onToured() -> the tour of the card was read or skipped (profile.closingSeen), onTruckSeen() -> so was the truck's long arrival (profile.truckSeen),
-- Truck, TruckShop = the modules; nil = the paper page only}
-- The tour: {page, parts of the card it points at, words, key of words that count the gift stamps}. A part that is not on today's card is passed over; the minigame key comes last, and is not there before.
local TOUR = {
	{ 1, { "faces" }, "Happy faces mean good work!" },
	{ 1, { "money", "goal" }, "Today's cash. Fill the bar for a bonus!" },
	{ 1, { "news" }, "Your goals, awards and what comes next." },
	{ 1, { "decorate" }, "Stamps open gifts in DECORATE. You have %d.", "TourStamps" },
	{ 1, { "advance" }, "NEXT goes to the supply truck!" },
	{ 2, { "crates" }, "Buy something new for the salon here!" },
	{ 2, { "advance" }, "NEXT DAY opens the salon again." },
	{ 1, { "invite" }, "INVITE friends to play together!" },
	{ 1, { "decorate" }, "DECORATE: open gifts, then place them." },
	{ 1, { "after" }, "Play a quick minigame to win a stamp!" },
}
-- The minigame key: its name, the line under it (what it pays, or when it is back), and whether it can be pressed.
local function afterWords(profile): (string, string, boolean)
	if AfterRules.ready(profile) then
		return Ui.translate("PLAY MINIGAME"), Ui.translate("Win more stamps!"), true
	elseif AfterRules.again() then -- (client/AfterHours opens that one then)
		return Ui.translate("NAP RAID"), Ui.translate("Free! Beat your best score"), true
	elseif Config.AFTER.product > 0 then
		return Ui.translate("PLAY MINIGAME"), Ui.translate("Get another play"), true
	end
	local wait = profile.afterWait or 1
	return Ui.translate("MINIGAME"), if wait > 1 then Ui.format("AfterFree", "Free again in %d salon days", wait) else Ui.translate("Free again next salon day"), false
end

-- Follow the van to the right. The stagger is in screen rows, so a notch or a
-- UI scale can't leave a slit of the old camera showing during the handoff.
local function departure()
	local order = { 1, 3, 0, 4, 2, 6, 5, 7 }
	local travel, stagger, hold = 0.3, 0.022, 0.5
	local duration = travel + (#order - 1) * stagger
	local screen, rows = nil, {}
	local function cover(left: number)
		if left > duration or GuiService.ReducedMotionEnabled then return end
		if not screen then
			screen = Ui.new("ScreenGui", {
				Name = "TruckWipe", ScreenInsets = Enum.ScreenInsets.None, ClipToDeviceSafeArea = false,
				DisplayOrder = 65, ResetOnSpawn = false, Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui"),
			})
			for i in order do
				local row = Ui.frame({ Name = "Strip", Parent = screen, Size = UDim2.new(1, 4, 1 / #order, 2),
					BackgroundColor3 = if i % 2 == 0 then C.ink else C.quote })
				rows[i] = row
			end
		end
		for i, row in rows do
			local k = math.clamp((duration - left - order[i] * stagger) / travel, 0, 1)
			local x = (1 - (1 - k) ^ 4) - 1 -- (exactly 0 once there) Quart out: thrown in, lands softly
			row.Position = UDim2.new(x, 4 * x - 2, (i - 1) / #order, -1)
		end
	end
	local function finish(reveal: boolean)
		if not screen then return end -- skipped before the strips, or Reduced Motion
		local old = screen
		if reveal and not GuiService.ReducedMotionEnabled then
			cover(0)
			for i, row in rows do
				task.delay(hold + order[i] * stagger, function()
					if row.Parent then
						Ui.tw(row, travel, { Position = UDim2.new(1, 2, (i - 1) / #order, -1) }, Enum.EasingStyle.Quart, Ui.IN) -- winds up and flicks off
					end
				end)
			end
			task.delay(hold + duration + 0.05, function() old:Destroy() end)
		else
			old:Destroy()
		end
		screen = nil
		table.clear(rows)
	end
	return cover, finish
end

function Day.card(H)
	local d, pocket = H.data, H.pocket
	local api = { open = true }
	local W, Hh, pad = if pocket then 780 else 1240, if pocket then 336 else 680, if pocket then 18 else 44
	local shownAt, page, ready = os.clock(), 1, false -- shownAt: when this page came up
	local conns = {}
	local parts = {} -- what the tour points at, as it stands now
	local tour, toured = nil, H.profile().closingSeen == true -- tour = its next step, while it runs
	local Truck, Goods = H.Truck, H.TruckShop
	local cover, finishWipe = departure()
	local out = nil -- the truck outside is up instead of page 2: "coming", "open" or "leaving"
	local calling, visited = false, false -- NEXT was pressed and it is still being built; it was open tonight
	local go -- NEXT on page 1 (below)
	local cash = tonumber(d.cash) or 0
	local target, bonus = tonumber(d.target) or 0, tonumber(d.bonus) or 0
	-- under the toasts (30), which answer a purchase; a button, so nothing behind it takes a tap
	local shade = Ui.new("TextButton", { Name = "DayShade", Parent = H.gui, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 400, 1, 400), Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = C.ink, BackgroundTransparency = 0.45, ZIndex = 19 })
	local REST = UDim2.fromScale(0.5, 0.5)
	local holder, face = Ui.card({ Name = "DayCard", Parent = H.gui, AnchorPoint = MID, Position = REST - UDim2.fromScale(0, 1.3), Size = UDim2.fromOffset(W, Hh), Rotation = -1, corner = 8, shadow = if pocket then 5 else 8, ZIndex = 20 })
	-- Friends stays pinned across both pages. The phone footer reserves a slot for it.
	local invite = Ui.key({ Name = "Invite", Parent = holder, AnchorPoint = Vector2.new(1, 0.5), Position = if pocket then UDim2.new(1, -216, 1, -52) else UDim2.new(1, -pad, 0, 0), Size = if pocket then UDim2.fromOffset(112, 68) else UDim2.fromOffset(240, 72), text = "INVITE", font = F.comic, textSize = if pocket then 16 else 32, labelStroke = if pocket then 2 else 3, ZIndex = 4, onClick = HudLobby.together })
	invite.label.Position, invite.label.Size = UDim2.fromScale(0.32, 0), UDim2.fromScale(0.66, 1)
	Art.put({ Parent = invite.face, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.03, 0.42), Size = UDim2.fromScale(0.33, if pocket then 0.84 else 1.1), ZIndex = 8 }, "friends")
	-- the salon's furniture, between days too
	local decorate = Ui.key({ Name = "Decorate", Parent = holder, AnchorPoint = Vector2.new(1, 0.5), Position = if pocket then UDim2.new(1, -336, 1, -52) else UDim2.new(1, -pad - 256, 0, 0), Size = if pocket then UDim2.fromOffset(126, 68) else UDim2.fromOffset(240, 72), text = "DECORATE", textSize = if pocket then 16 else 26, variant = "paper", ZIndex = 4, onClick = H.onDecorate })
	decorate.label.Position, decorate.label.Size = if pocket then UDim2.fromScale(0, 0.64) else UDim2.fromScale(0.29, 0), if pocket then UDim2.fromScale(1, 0.34) else UDim2.fromScale(0.7, 1)
	Art.put({ Parent = decorate.face, AnchorPoint = MID, Position = if pocket then UDim2.fromScale(0.5, 0.35) else UDim2.fromScale(0.16, 0.44), Size = if pocket then UDim2.fromScale(1, 0.68) else UDim2.fromScale(0.3, 1.2), ZIndex = 8 }, "trowel")
	local freeBadge = Ui.circle(decorate.button, if pocket then 24 else 30, C.stamp, UDim2.new(1, -6, 0, 4), 2, 12)
	freeBadge.Name = "Free"
	local freeCount = Ui.text({ Name = "Number", AutoLocalize = false, Parent = freeBadge, Size = UDim2.fromScale(1, 1), FontFace = F.key, TextSize = if pocket then 13 else 16, TextColor3 = C.white, ZIndex = 13 })
	Ui.fitLabel(freeCount)
	local function freeGifts(p): number
		return if Lobby.hosting() then Furnishings.free(p) else 0
	end
	local function paintDecorate()
		local free = freeGifts(H.profile())
		freeBadge.Visible, freeCount.Text = free > 0, tostring(free)
	end
	paintDecorate()
	parts.invite, parts.decorate = invite.button, decorate.button
	-- After Hours: on phones beside the faces of page 1 (closing)
	local after
	local function paintAfter() -- (looked at again and again: a play may be used up or bought while the card waits)
		local words, note, open = afterWords(H.profile())
		after.button.Visible = toured or tour ~= nil and parts.after ~= nil
		if after.words ~= words .. note then
			after.words, after.label.Text, after.note.Text = words .. note, words, note
			after.set(if open then "glove" else "off")
		end
		local waiting = AfterRules.plays(H.profile())
		after.count.Visible, after.number.Text = waiting > 1, "x" .. waiting
		local free = waiting == 0 and AfterRules.again() -- that one wins no stamp
		after.plus.Visible, after.stamp.Visible, after.zzz.Visible = not free, not free, free
	end
	local function afterKey(parent, props)
		props.Name, props.Parent, props.onClick, props.autoLocalize = "AfterHours", parent, H.onAfter, false
		props.font, props.ZIndex = F.key, 6
		after = Ui.key(props)
		after.label.Position, after.label.Size = UDim2.fromScale(0.03, 0.08), UDim2.fromScale(0.66, 0.52)
		Ui.fitLabel(after.label)
		after.note = Ui.text({ Name = "Note", AutoLocalize = false, Parent = after.face, Position = UDim2.fromScale(0.03, 0.6), Size = UDim2.fromScale(0.66, 0.32), FontFace = F.key, TextSize = if pocket then 14 else 18, ZIndex = 8 })
		Ui.fitLabel(after.note)
		after.zzz = Ui.comic({ Name = "Free", AutoLocalize = false, Parent = after.face, Position = UDim2.fromScale(0.69, 0), Size = UDim2.fromScale(0.3, 1), Text = "Zzz", TextColor3 = C.glass, TextSize = if pocket then 28 else 40, ZIndex = 10 }, if pocket then 2 else 3)
		after.plus = Ui.comic({ AutoLocalize = false, Parent = after.face, Position = UDim2.fromScale(0.69, 0), Size = UDim2.fromScale(0.12, 1), Text = "+", TextColor3 = C.star, TextSize = if pocket then 36 else 50, ZIndex = 10 }, if pocket then 2 else 3)
		after.stamp = Art.put({ Parent = after.face, AnchorPoint = MID, Position = UDim2.fromScale(0.88, 0.5), Size = UDim2.fromScale(0.2, 0.84), ZIndex = 9 }, "stamp")
		local size = if pocket then 30 else 38 -- plays that were not used wait: how many
		after.count = Ui.circle(after.button, size, C.stamp, UDim2.new(1, -8, 0, 4), 2, 12)
		after.number = Ui.text({ Name = "Number", AutoLocalize = false, Parent = after.count, Size = UDim2.fromScale(1, 1), FontFace = F.key, TextSize = if pocket then 15 else 20, TextColor3 = C.white, ZIndex = 13 })
		paintAfter()
	end
	if not pocket then
		afterKey(holder, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -pad - 512, 0, 0), Size = UDim2.fromOffset(384, 72), textSize = 25 })
	end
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
		wait = Ui.text({ AutoLocalize = false, Parent = body, AnchorPoint = Vector2.new(1, 1), Position = pos, Size = if pocket then UDim2.fromOffset(144, 40) else UDim2.fromOffset(520, 84), Text = "", TextSize = if pocket then 14 else 24, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3 })
		advance = Ui.key({ Parent = body, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = if pocket then UDim2.fromOffset(190, 68) else UDim2.fromOffset(310, 86), text = text, textSize = if pocket then 19 else 30, ZIndex = 4, onClick = onClick })
		advance.button.SelectionOrder = -1
		Ui.beckon(advance)
		parts.advance = advance.button
	end

	-- page 2: a row of crates with a picture, what it adds and the price on the key; what is not on the truck yet shows its day
	local seen = {}
	local function goNext()
		if page == 2 and not ready and os.clock() - shownAt >= 0.6 then -- (a double tap on NEXT must not skip the truck)
			ready = true
			holder:SetAttribute("Truck", nil)
			task.delay(4, function()
				ready = false -- still here: the request may have been lost, so the key works again (asking twice is harmless)
			end)
			H.onNext()
		end
	end
	local function supplies()
		if page == 1 and not tour then -- (the tour only looks in)
			shownAt = os.clock()
			holder:SetAttribute("Truck", true) -- on the supply page, and staying there (client/HudStarter)
			if H.marker then H.marker("truck") end
		end
		page = 2
		-- a pad buying one thing after another stays among the crates, not on NEXT DAY
		local at, focus = GuiService.SelectedObject, nil
		local was = at and at:IsDescendantOf(body) and at ~= advance.button and at.Name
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
		parts.crates = if #list > 0 then row else nil
		local first, poor -- the first key they can pay for, and the first they cannot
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
			Shop.newTag(inside, it, UDim2.fromOffset(6, 6), if pocket then 13 else 20, 5)
			local y = side + (if pocket then 6 else 20)
			local itemName = Ui.text({ Parent = inside, Position = UDim2.fromOffset(4, y), Size = UDim2.new(1, -8, 0, if pocket then 20 else 38), Text = it.name, FontFace = F.print, TextSize = if pocket then 16 else 27, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
			if pocket then Ui.fitLabel(itemName) end
			if s.stock then
				Ui.fitLabel(Ui.text({ Parent = inside, Position = UDim2.fromOffset(6, y + (if pocket then 20 else 38)), Size = UDim2.new(1, -12, 0, if pocket then 36 else 78), AutoLocalize = false, Text = Shop.adds(it), TextSize = if pocket then 17 else 24, TextColor3 = C.tealLo, TextWrapped = true, ZIndex = 3 }))
				local short = it.price - money
				local k = Ui.key({ Name = it.id, Parent = inside, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if pocket then -6 else -16), Size = UDim2.fromOffset(w - (if pocket then 16 else 40), if pocket then 68 else 72), text = Ui.money(it.price), textSize = if pocket then 20 else 32, variant = if short > 0 then "short" else "stamp", ZIndex = 4, onClick = function()
					H.buy(it.id, tour ~= nil)
				end })
				first, poor = first or (short <= 0 and k.button), poor or k.button
				focus = if it.id == was then k.button else focus
			else
				calendar(inside, if pocket then 60 else 120, s.day, UDim2.new(0.5, 0, 1, if pocket then -10 else -24), Vector2.new(0.5, 1), 4)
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
			Ui.text({ Parent = body, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = if pocket then UDim2.fromOffset(186, 60) else UDim2.fromOffset(660, 84), TextWrapped = pocket, AutoLocalize = false, Text = Ui.format("NextFirst", "First up next salon day: %s!", Ui.translate(new.name)), TextSize = if pocket then 17 else 30, TextColor3 = C.tealLo, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
		end
		nextKey("NEXT DAY", goNext)
		advance.button.NextSelectionUp = first or poor or invite.button
		if was then
			GuiService.SelectedObject = focus or first or advance.button
		end
	end

	-- The pinned stamp (server/Cards.summary), its badge, the line under it, and whether that line is the instructions. What their own
	-- counters say by now comes first: a minigame from this card may have moved them.
	local repin, regift
	local function pinned(p)
		local pin = d.pin
		local badge = pin and Stylist.badge(pin.id)
		if not badge then
			return nil
		end
		local now = p.life and p.life[badge.stat]
		if now and not pin.earned then
			pin.earned = now >= badge.n
			pin.have = Stylist.progress(p.life, badge)
		end
		return pin, badge, if pin.earned then "Done!" elseif pin.have then pin.have .. "/" .. badge.n else badge.how, not pin.earned and not pin.have
	end

	-- page 1, under the money: who went best, and what there is to come back for. Only what there is something to say about.
	local function news(y: number, pace: number)
		repin, regift = nil, nil
		local p = H.profile()
		local list = {}
		local pin, badge, detail, how = pinned(p)
		if badge then
			table.insert(list, { if pin.earned then "STAMP EARNED!" else "PINNED STAMP", badge.name, detail, pin = true })
		end
		local crew = d.crew -- (server/CrewGoal.card)
		if crew then
			local won = crew.met and crew.helped
			table.insert(list, { "CREW GOAL", if crew.met then "Done!" else crew.done .. " of " .. crew.need .. " done",
				if won and (crew.cash or 0) > 0 then "+" .. Ui.money(crew.cash) .. " for you" elseif won then "paid once a day" elseif crew.met then "help out next time" else "4-star customers" })
		end
		if d.best and not (crew and badge) then -- (four fit)
			table.insert(list, { "BEST CUSTOMER", Ui.short(d.best.name), string.format("%d stars, %d%%", d.best.stars, math.round(d.best.total)) })
		end
		local meta, today = p.meta, MetaConfig.dayOf(workspace:GetServerTimeNow())
		local reg, days = MetaConfig.nextBooking(meta, today)
		local daily = "+" .. Ui.money(Config.dailyBonus(Config.tierFor(p.unlocked or {})))
		if tonumber(d.n) == Vip.FIRST - 1 then -- certain (server/Vip), whoever is booked
			table.insert(list, { "NEXT SALON DAY", "VIP visit!", Ui.short(Vip.guest(today).name) })
		elseif reg and days == 0 then
			table.insert(list, { "BOOKED", Ui.short(reg.name), MetaConfig.bookedText(days) })
		elseif reg then
			table.insert(list, { "COME BACK TOMORROW", Ui.short(reg.name), "is booked, " .. daily .. " bonus" })
		else
			local vip = Vip.guest(today + 1)
			table.insert(list, { "COME BACK TOMORROW", daily .. " + 2x VIP", "Next: " .. Ui.short(vip.name) })
		end
		if meta and #meta.daily.goals > 0 then
			local n, done = meta.streak.n, 0
			for _, g in meta.daily.goals do
				done += if g.done then 1 else 0
			end
			local prize = "+" .. Ui.money(MetaConfig.STREAK_BONUS * math.min(n + 1, 7))
			table.insert(list, if meta.streak.last == today then { "STREAK", n .. (if n == 1 then " day" else " days"), prize .. " tomorrow" }
				else { "DAILY GOALS", done .. " of " .. #meta.daily.goals .. " done", "all of them: " .. prize })
		end
		local free = freeGifts(p)
		if free > 0 and #list < 4 then
			table.insert(list, { "FREE GIFT BOX", free .. (if free == 1 then " box ready" else " boxes ready"), "Open DECORATE!", gift = true })
		end
		local crate = Config.supplies(p)[1]
		if crate and #list < 4 then
			table.insert(list, { "ON THE TRUCK", crate.item.name, if crate.stock then "tonight, " .. Ui.money(crate.item.price) else "on day " .. crate.day, crate.item.id })
		end
		local gap, h = if pocket then 8 else 16, if pocket then 58 else 132
		local w = (W - 2 * pad - 3 * gap) // 4
		local row = Ui.frame({ Name = "News", Parent = body, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, h), ZIndex = 3 }, { Ui.list(gap, true, Enum.HorizontalAlignment.Center) })
		parts.news = row
		for i, t in list do
			local tile, inside = Ui.card({ Parent = row, Size = UDim2.fromOffset(w, h), color = C.white, corner = 8, shadow = if pocket then 2 else 4, stroke = if pocket then 2 else 3, ZIndex = 3 })
			tile.LayoutOrder = i
			if t.pin then
				tile.Name, inside.BackgroundColor3 = "PinnedStamp", C.note
			end
			local x = if pocket then 8 else 14
			if t[4] then
				local side = if pocket then 40 else 64
				Shop.illustrate(Ui.frame({ Parent = inside, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, x, 0.5, 0), Size = UDim2.fromOffset(side * 1.1, side), ZIndex = 2 }), t[4], 2)
				x += side * 1.1 + (if pocket then 6 else 10)
			end
			local function line(top: number, height: number, text: string, size: number, face, color: Color3)
				local label = Ui.text({ Parent = inside, Position = UDim2.new(0, x, top, 0), Size = UDim2.new(1, -x - 6, height, 0), Text = text, FontFace = face, TextSize = size, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
				if pocket or t.pin then Ui.fitLabel(label) end
				return label
			end
			if t.pin and how then -- leave two lines for translated instructions
				line(0.03, 0.22, t[1], if pocket then 11 else 18, F.key, C.muted)
				line(0.25, 0.29, t[2], if pocket then 15 else 26, F.print, C.ink)
				line(0.54, 0.43, t[3], if pocket then 12 else 20, F.key, C.tealLo)
			else
				local title = line(0.06, 0.26, t[1], if pocket then 12 else 18, F.key, C.muted)
				local mid = line(0.32, 0.36, t[2], if pocket then 16 else 26, F.print, C.ink)
				local value = line(0.68, 0.26, t[3], if pocket then 12 else 20, F.key, C.tealLo)
				if t.pin then
					repin = function() -- a minigame was played while the card waited
						local now, _, text = pinned(H.profile())
						title.Text, value.Text = if now.earned then "STAMP EARNED!" else "PINNED STAMP", text
					end
				elseif t.gift then
					regift = function() -- a box was opened or a stamp earned while the card waited
						local now = freeGifts(H.profile())
						if now > 0 then
							title.Text, mid.Text, value.Text = "FREE GIFT BOX", now .. (if now == 1 then " box ready" else " boxes ready"), "Open DECORATE!"
							value.TextColor3 = C.tealLo
						else
							title.Text, mid.Text, value.Text = "GIFT BOXES", "All opened!", "Earn 3 stamps"
							value.TextColor3 = C.muted
						end
					end
				end
			end
			local sc = Ui.scaleOf(tile)
			sc.Scale = 0.01
			task.delay((0.5 + 0.12 * i) * pace, Ui.tw, sc, 0.3 * pace, { Scale = 1 }, Ui.BACK)
		end
	end

	-- again = back from the truck (the tour): it all stands there at once, and silently
	local function closing(again: boolean?)
		local pace = if again then 0 else 1
		page = 1
		fresh()
		local mine = body
		local px = if pocket then 100 else 230
		calendar(body, px, tonumber(d.n) or 1, UDim2.new(), Vector2.zero, 3)
		local x = px + (if pocket then 26 else 54)
		local width = W - 2 * pad - x
		if pocket then
			afterKey(body, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(236, 68), textSize = 19 })
		end
		local visits = d.visits or {}
		local gap = if pocket then 7 else 14
		local size = math.min(if pocket then 52 else 104, (width - (if pocket then 246 else 0)) // math.max(#visits, 1) - gap)
		local faces = Ui.frame({ Parent = body, Position = UDim2.fromOffset(x, if pocket then 4 else 8), Size = UDim2.fromOffset(width, if pocket then 54 else 108), ZIndex = 3 }, { Ui.list(gap, true) })
		parts.faces = if #visits > 0 then faces else nil
		local money = Ui.text({ Parent = body, Position = UDim2.fromOffset(x, if pocket then 74 else 142), Size = UDim2.fromOffset(if pocket then width - 156 else width, if pocket then 52 else 104), Text = "$0", FontFace = F.till, TextSize = if pocket then 46 else 96, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
		if pocket then Ui.fitLabel(money) end
		local setGoal, goal = goalBar(body, UDim2.new(1, 0, 0, if pocket then 30 else 56), UDim2.fromOffset(0, px + (if pocket then 26 else 54)), if pocket then 18 else 32)
		parts.money, parts.goal = money, goal
		setGoal(0, target)
		news(px + (if pocket then 64 else 126), pace)
		local event = SalonEvents.byId(d.event or "")
		if event and not pocket then
			local c = event.color
			local pill = Ui.text({
				Name = "EventPill", Parent = body,
				AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0, -pad),
				Size = UDim2.fromOffset(248, 36),
				BackgroundColor3 = Color3.fromRGB(c[1], c[2], c[3]), BackgroundTransparency = 0,
				Text = event.name, FontFace = F.key, TextSize = 18, TextColor3 = C.ink, ZIndex = 4,
			}, { Ui.corner(ROUND), Ui.stroke(2), Ui.pad(10, 0, 10, 0) })
			Ui.fitLabel(pill)
		end
		nextKey("NEXT", function() go() end)
		task.spawn(function()
			task.wait(0.5 * pace)
			for i, stars in visits do
				if body ~= mine or not mine.Parent then
					return
				end
				local sc = Ui.scaleOf(Ui.mug(faces, stars, size, i))
				sc.Scale = 0.01
				Ui.tw(sc, 0.2 * pace, { Scale = 1 }, Ui.BACK)
				if not again then
					Ui.sfx("pop", 0.4, 0.9 + 0.08 * i)
					task.wait(0.14)
				end
			end
			Ui.run(0.8 * pace, Ui.QUAD, Ui.OUT, function(a)
				money.Text = Ui.money(cash * a)
				setGoal(cash * a, target)
			end)
			task.wait(0.85 * pace)
			if body ~= mine or not api.open then
				return
			elseif d.hit then
				local stamp = Ui.frame({ Name = "GoalStamp", Parent = body, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4, 1, if pocket then -4 else -8), Size = UDim2.fromOffset(if pocket then 182 else 0, if pocket then 44 else 76), AutomaticSize = if pocket then Enum.AutomaticSize.None else Enum.AutomaticSize.X, ZIndex = 5 }, { Ui.corner(6), Ui.stroke(if pocket then 3 else 5, C.tealLo), Ui.pad(if pocket then 14 else 24, 0) })
				local won = Ui.text({ Parent = stamp, Size = UDim2.fromScale(if pocket then 1 else 0, 1), AutomaticSize = if pocket then Enum.AutomaticSize.None else Enum.AutomaticSize.X, AutoLocalize = false, Text = Ui.format("GoalBonus", "GOAL!  +%s", Ui.money(bonus)), FontFace = F.print, TextSize = if pocket then 22 else 46, TextColor3 = C.tealLo, ZIndex = 5 })
				if pocket then Ui.fitLabel(won) end -- (DECORATE is right beside it)
				local sc = Ui.scaleOf(stamp)
				sc.Scale = 2.2
				Ui.tw(sc, 0.16 * pace, { Scale = 1 }, Ui.QUAD, Ui.IN)
				if not again then
					Ui.sfx("register", 0.7)
				end
			elseif cash < target then
				Ui.text({ Parent = body, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = if pocket then UDim2.fromOffset(186, 60) else UDim2.fromOffset(500, 84), TextWrapped = pocket, AutoLocalize = false, Text = Ui.format("GoalShort", "%s short of the goal", Ui.money(target - cash)), TextSize = if pocket then 17 else 30, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
			end
		end)
	end

	-- The first closing time of an account: the card explains itself, one thing at a time. It lives on the card and goes with it when the next
	-- day opens (which waits for nobody's reading): cut short like that, it comes again the next evening.
	local function explain()
		local at, guide = 0, nil
		local function done()
			if not (tour and api.open) then
				return
			end
			tour, toured, shownAt = nil, true, os.clock()
			guide.root:Destroy()
			if page == 2 then
				closing(true)
			end
			paintAfter()
			if H.onToured then
				H.onToured()
			end
		end
		local function step()
			if not (tour and api.open) then
				return
			end
			at += 1
			while TOUR[at] and TOUR[at][1] == 2 and Truck and Truck.ready() do -- (those two are about the paper page: Fringe says it outside)
				at += 1
			end
			local s = TOUR[at]
			if not s then
				done()
				return
			end
			if s[1] ~= page then
				if page == 1 then
					supplies()
				else
					closing(true)
				end
			end
			if at == #TOUR then
				if not AfterRules.ready(H.profile()) then -- nothing to play tonight: nothing to point at
					done()
					return
				end
				parts.after = after.button
				paintAfter()
				Ui.pop(after.button, 0.6)
				guide.skip.button.Visible, guide.next.label.Text = false, "GOT IT!"
			end
			local shown = {}
			for _, name in s[2] do
				if parts[name] then
					table.insert(shown, parts[name])
				end
			end
			if #shown == 0 then
				step()
				return
			end
			shownAt = os.clock()
			guide.show(if s[4] then Ui.format(s[4], s[3], H.profile().stamps or 0) else s[3], shown)
		end
		guide = Tour.new({ parent = holder, w = W, h = Hh, pocket = pocket, bw = if pocket then 720 else 1160, bh = if pocket then 76 else 190, onNext = step, onSkip = done })
		tour = step
		step()
		PadFocus.menu(guide.root, done, guide.next.button)
	end

	-- From the truck to page 1. It stays where it is, open, unless it has just driven off.
	local function toPaper()
		finishWipe(false)
		out, ready, shownAt = nil, false, os.clock()
		holder:SetAttribute("Truck", nil)
		holder.Visible, shade.BackgroundTransparency = true, 0.45
		closing(true)
	end
	local function call() -- build it and load it; costs nothing when it is there
		local ok, why = pcall(function()
			Truck.prepare()
			Goods.stock(H.profile())
		end)
		if not ok then
			warn("[HudDay]", why)
			Truck = nil -- the paper page sells the same
		end
	end
	local function drive()
		local at = H.opensAt()
		local kind = if H.profile().truckSeen or (at and at - os.clock() < 20) then "short" else "full"
		page, out = 2, "coming"
		holder.Visible, shade.BackgroundTransparency = false, 1
		if Truck.open(kind, function()
			out, shownAt = "open", os.clock()
			if kind == "full" and H.onTruckSeen then
				H.onTruckSeen()
			end
			Goods.show(H.profile())
			holder:SetAttribute("Truck", true)
			if not visited and H.marker then
				H.marker("truck")
			end
			visited = true
		end) then
			return
		end
		page, out = 1, nil
		holder.Visible, shade.BackgroundTransparency = true, 0.45
		supplies()
	end
	function go()
		if Truck then
			if calling then
				return
			end
			call()
		end
		if not Truck then
			supplies()
			return
		end
		calling = true
		task.spawn(function()
			local asked = os.clock()
			while api.open and not Truck.ready() and os.clock() - asked < 1.5 do
				task.wait()
			end
			calling = false
			if api.open and page == 1 and not HudLobby.up() and not (H.busy and H.busy()) then -- (else they went on to something else meanwhile)
				drive()
			end
		end)
	end
	local function depart() -- NEXT DAY at the counter
		if out ~= "open" or ready then
			return
		end
		ready = true
		holder:SetAttribute("Truck", nil)
		task.delay(5, function() -- still here: the request may have been lost
			if api.open and out == "leaving" then
				toPaper()
			end
			ready = false
		end)
		if Lobby.many() then -- the others still shop, and so may this one
			H.onNext()
			return
		end
		out = "leaving"
		Goods.hide()
		Truck.leave(function()
			finishWipe(true)
			Goods.stop()
			H.onNext()
		end, cover)
	end

	function api.home() -- the title comes up: its street is where the truck stands
		if Truck then
			Goods.stop()
			Truck.stop()
		end
		if api.open and out then
			toPaper()
		end
	end
	function api.refresh() -- the profile changed: new cash, maybe one crate less
		if api.open then
			paintDecorate()
			if Truck then
				Goods.refresh(H.profile())
			end
		end
		if api.open and page == 2 and not out then
			supplies()
		elseif api.open then
			if repin then repin() end
			if regift then regift() end
		end
	end
	function api.close()
		if not api.open then
			return
		end
		api.open = false
		finishWipe(false)
		holder:SetAttribute("Truck", nil)
		if Truck then
			Goods.stop()
			Truck.stop()
		end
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
		if GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() or HudLobby.up() or os.clock() - shownAt < 0.6 or GuiService.SelectedObject or (H.busy and H.busy()) then
			return -- a pad with a key selected presses that key; decorating or after hours, the card waits underneath
		end
		if kc == Enum.KeyCode.Return or kc == Enum.KeyCode.Space or kc == Enum.KeyCode.ButtonA then
			if tour then
				tour()
			elseif page == 1 then
				go()
			elseif out then
				depart()
			else
				goNext()
			end
		end
	end))
	closing() -- makes `wait`
	if H.marker then H.marker("summary") end
	PadFocus.menu(holder, nil, advance.button)
	if not toured then
		explain()
	end
	if Truck then -- after the card: of two menus on screen the last one has the pad (client/PadFocus)
		Goods.build(H.gui, H, {
			back = function()
				if out == "open" then
					Goods.hide()
					toPaper()
				end
			end,
			next = depart,
		})
		call()
	end
	task.spawn(function()
		while api.open do
			local at = H.opensAt()
			if at and page == 1 and not tour and not visited and at - os.clock() < 30 then
				go() -- the next day is coming: nobody misses the truck
			end
			if after.button.Parent then
				paintAfter()
			end
			local text = if at then Ui.format("Countdown", "next day in %d", math.max(0, math.ceil(at - os.clock()))) else ""
			local ready = H.ready and H.ready()
			if ready then
				local who = Ui.format("ReadyCount", "waiting for %d/%d", ready[1], ready[2])
				text = if at then who .. "\n" .. text else who
			end
			wait.Text = text
			if Truck then
				Goods.waiting(text)
			end
			task.wait(0.25)
		end
	end)
	Ui.tw(holder, 0.5, { Position = REST }, Ui.BACK)
	Ui.sfx("drop", 0.6)
	return api
end

return Day
