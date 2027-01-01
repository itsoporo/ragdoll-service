-- HudSlip: the order, as a thought bubble over the customer's name: their face with the goal on it, and beside it the same head as a
-- tools for the job. Under it the NOW strip (tool, place, how far) and the other steps, in order.
-- What does not fit scrolls, with a bar down the left side.
-- Folded away, only the customer's timer (Shared.Patience: a face, three zones, what the tip is worth and for how long) and the NOW strip stay.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Callers = require(Shared:WaitForChild("Callers"))
local Config = require(Shared:WaitForChild("Config"))
local Orders = require(Shared:WaitForChild("Orders"))
local BrowCut = require(Shared:WaitForChild("BrowCut"))
local Patience = require(Shared:WaitForChild("Patience"))
local Art = require(script.Parent:WaitForChild("HudArt"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local ToolIcon = require(script.Parent:WaitForChild("ToolIcon"))
local Input = require(script.Parent:WaitForChild("Input"))
local ViewPad = require(script.Parent:WaitForChild("ViewPad"))

local C, F = Ui.C, Ui.F
local Slip = {}

-- The ticket's lines: a haircut is one per step of it, every other service one. Pure.
-- Scissors without levels (Orders.LEVELLED) stop at the ordered length by themselves: their lines name none.
-- {key, step = index into Orders.jobs, tool, guards, guard, color, text, score = 0..100, done}
-- Second: Orders.guardProgress of the haircut, for the bars under the level cards ({} = no haircut on this ticket).
local function linesOf(state, order, steps, held: string)
	local lines, progress = {}, {}
	for i, s in Orders.jobs(order) do
		local st = steps[i]
		local tools, at = Orders.toolsFor(state, s)
		local tool = if at == 1 and Orders.alsoDoes(held, s.kind) then held else tools[at]
		if s.kind == "haircut" then
			progress = Orders.guardProgress(state, s.style)
			for n, g in Orders.guardSteps(state, s.style, progress) do
				local guarded = Orders.guarded(tool)
				table.insert(lines, { key = "cut" .. n, step = i, tool = tool, extra = "spray", guards = guarded and g.guards or nil, guard = guarded and g.guard or nil, text = g.place, say = if guarded then nil else "Cut the red hair", score = g.score, done = g.done })
			end
		else
			local color = s.color and Orders.MAKEUP[s.color]
			local nextTool = if s.kind == "wash" then tools[at + 1] else nil
			local done, score = st.score >= Orders.DONE, math.min(100, st.score / Orders.DONE * 100)
			if color then -- (with the last stripe)
				done = next(Orders.makeupLeft(state, s.style, s.color)) == nil
				score = if done then 100 else st.score
			end
			table.insert(lines, { key = s.kind .. i, step = i, tool = tool, nextTool = nextTool, color = color and color.color, say = if s.style == "blush" then "Paint the cheeks!" else nil, text = if color then color.name elseif s.kind == "teeth" and state.food then "Pull spinach from teeth!" else s.label, score = score, done = done })
		end
	end
	return lines, progress
end

-- pocket: phone layout. below: what has to stay free under the ticket. keys: show each tool's keyboard key.
-- pick(id, guard) takes a tool, on that level if the job names one. folded / onFold(folded): folded away before, and told when that changes.
function Slip.new(parent: Instance, pocket: boolean, topY: number, below: number, keys: boolean, pick: (string, number?) -> (), folded: boolean, onFold: (boolean) -> ())
	local D = if pocket
		then { w = 188, k = 0.30, name = 14, coin = 14, stripH = 48, icon = 44, guard = Vector2.new(24, 34), text = 15, bar = 11, mark = 12, timer = 24, tip = 14 }
		else { w = 440, k = 1, name = 32, coin = 34, stripH = 92, icon = 78, guard = Vector2.new(60, 74), text = 30, bar = 18, mark = 18, timer = 38, tip = 24 }
	local REST = UDim2.fromOffset(if pocket then 6 else 20, topY - (if pocket then 0 else 4))
	local MID = Vector2.new(0.5, 0.5)
	local LEFT = Enum.TextXAlignment.Left

	local railHeight = 0
	-- What does not fit scrolls. GAP: room round the pieces, or the scrolling frame cuts their outlines (and the desktop cloud) off.
	local GAP = if pocket then { left = 3, top = 4, right = 3, bottom = 6 } else { left = 4, top = 4, right = 64, bottom = 6 }
	local BAR = if pocket then 14 else 24 -- where the scroll bar can be taken, twice as wide as what is drawn; GUTTER: what it pushes the ticket aside by, only while it shows
	local GUTTER, gutter = BAR + 5, 0
	local WIDE = D.w + GAP.left + GAP.right
	local rows = Ui.list(if pocket then 5 else 8)
	local edge = Ui.pad(GAP.left, GAP.top, GAP.right, GAP.bottom)
	-- Natural-sized rows on a phone. Shrinking a seven-job ticket made its tab and tools impossible to tap.
	local holder = Ui.new("ScrollingFrame", {
		Name = "Slip", Parent = parent, Position = REST, BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 2,
		Size = if pocket then UDim2.new(0, WIDE, 1, -topY - below) else UDim2.fromOffset(WIDE, 600), AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 0, ScrollBarImageTransparency = 1 --[[ 0 thick still draws a hairline ]], Active = pocket, Selectable = false,
	}, { rows, edge })
	local fit = Ui.scaleOf(holder)
	local bubble = Ui.frame({ Name = "Bubble", Parent = holder, LayoutOrder = 1, Size = UDim2.fromOffset(D.w, 326 * D.k), Active = not pocket, ZIndex = 3 }) -- Active: a click on it is not a stroke on the customer behind
	local cloud = Art.put({ Parent = bubble, Name = "Cloud", Size = UDim2.fromOffset(500 * D.k, 400 * D.k), ZIndex = 3 }, "cloud", function(label)
		Ui.frame({ Parent = label, Size = UDim2.fromScale(0.88, 0.78), BackgroundColor3 = C.white, ZIndex = 3 }, { Ui.corner(40 * D.k), Ui.stroke(3) })
	end)
	local pictures = Ui.frame({ Name = "Goal", Parent = bubble, Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	local who = Ui.frame({ Name = "Who", Parent = bubble, AnchorPoint = MID, Position = UDim2.fromOffset(232 * D.k, 266 * D.k), Size = UDim2.fromOffset(300 * D.k, D.coin + 4), ZIndex = 6 }, { Ui.list(6, true, Enum.HorizontalAlignment.Center) })
	if pocket then
		-- Fit the name and the tail above the movement stick. Only the cloud
		-- stretches to the width of the slip. Portraits keep their proportions.
		bubble.Size = UDim2.fromOffset(D.w, 110)
		cloud.Size, cloud.ScaleType = UDim2.fromOffset(186, 111), Enum.ScaleType.Stretch
		who.Position, who.Size = UDim2.fromOffset(86, 70), UDim2.fromOffset(154, D.coin + 4)
	end
	local nameLabel = Ui.text({ AutoLocalize = false, Parent = who, LayoutOrder = 1, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, Text = "", FontFace = if pocket then F.body else F.pen, TextSize = D.name, ZIndex = 6 })
	Art.put({ Parent = who, LayoutOrder = 2, Size = UDim2.fromOffset(D.coin, D.coin), ZIndex = 6 }, "coin")
	local price = Ui.text({ Parent = who, LayoutOrder = 3, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, Text = "", FontFace = F.key, TextSize = D.name - 2, TextColor3 = C.tealLo, ZIndex = 6 })

	-- franchise neighbourhood and its house rule (phone: only the name)
	local hoodRow = Ui.plate({ Name = "Hood", Parent = holder, LayoutOrder = 2, Size = UDim2.fromOffset(0, if pocket then 20 else 28), Visible = false, Text = "", TextSize = if pocket then 12 else 16, ZIndex = 3 })
	local browChart = Ui.frame({ Name = "Brows", Parent = holder, LayoutOrder = 3, Visible = false, ZIndex = 3 })
	-- the timer: the zones left to right, red, yellow, green; the fill has a round end and shrinks over the dark track
	local timer = Ui.frame({ Name = "Timer", Parent = holder, LayoutOrder = if pocket then -2 else 4, Size = UDim2.new(1, if pocket then -6 else -44, 0, D.timer), Active = not pocket, ZIndex = 5 })
	local timerScale = Ui.scaleOf(timer)
	local moods = {}
	for zone, stars in { green = 4, yellow = 2, red = 1 } do
		moods[zone] = Ui.mug(timer, stars, D.timer, 1, 6)
		moods[zone].BackgroundColor3 = Ui.ZONE[zone]
	end
	local track = Ui.frame({ Parent = timer, Position = UDim2.fromOffset(D.timer + 6, 0), Size = UDim2.new(1, -D.timer - 6, 1, 0), BackgroundColor3 = C.ink, BackgroundTransparency = 0.25, ZIndex = 5 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(if pocket then 2 else 3) })
	local Z = Ui.ZONE
	local fill = Ui.frame({ Name = "Fill", Parent = track, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, ZIndex = 6 }, { Ui.corner(UDim.new(0.5, 0)) })
	local zones = Ui.new("UIGradient", { Parent = fill })
	local function level(left: number) -- the zones stay where they are on the track, whatever the fill's length
		fill.Visible, fill.Size = left > 0, UDim2.fromScale(left, 1)
		if left <= 0 then
			return
		end
		local keys, color = { ColorSequenceKeypoint.new(0, Z.red) }, Z.red
		for _, zone in { { Patience.YELLOW, Z.yellow }, { Patience.GREEN, Z.green } } do
			local at = zone[1] / left
			if at < 0.999 then
				table.insert(keys, ColorSequenceKeypoint.new(at, color))
				color = zone[2]
				table.insert(keys, ColorSequenceKeypoint.new(at + 0.001, color))
			end
		end
		table.insert(keys, ColorSequenceKeypoint.new(1, color))
		zones.Color = ColorSequence.new(keys)
	end
	local worth = Ui.comic({ Parent = track, Size = UDim2.fromScale(1, 1), Text = "", TextSize = D.tip, ZIndex = 7 }, if pocket then 2 else 3)
	local strip = Ui.frame({ Name = "Now", Parent = holder, LayoutOrder = if pocket then -1 else 5, Size = UDim2.new(1, if pocket then -52 else -44, 0, D.stripH), BackgroundColor3 = C.ink, BackgroundTransparency = 0.1, Active = not pocket, ZIndex = 5 }, { Ui.corner(UDim.new(0.5, 0)) })
	local stripScale = Ui.scaleOf(strip)
	-- under the big line while its tool is not in hand: that it can be clicked
	local grabBox = Ui.new("TextButton", { Name = "Grab", Parent = holder, LayoutOrder = if pocket then 0 else 6, Size = UDim2.new(1, if pocket then -6 else -44, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.star, BorderSizePixel = 0, Text = "", AutoButtonColor = false, Selectable = false, Visible = false, ZIndex = 5 }, { Ui.corner(8), Ui.pad(if pocket then 6 else 12, if pocket then 2 else 4) })
	local grabText = Ui.text({ Parent = grabBox, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = "", TextSize = if pocket then 14 else math.max(19, Ui.playFloor), TextWrapped = true, ZIndex = 6 })
	local grabWanted = false
	local grabTool, grabGuard = "bell", nil
	grabBox.Activated:Connect(function()
		pick(grabTool, grabGuard)
	end)
	local list = Ui.frame({ Name = "Steps", Parent = holder, LayoutOrder = 7, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 3 }, {
		Ui.new("UIListLayout", { Padding = UDim.new(0, if pocket then 4 else 5), SortOrder = Enum.SortOrder.LayoutOrder, Wraps = pocket, FillDirection = if pocket then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical }),
	})


	----------------------------------------------------------------------------------------------------
	local api = { holder = holder, guard = nil, due = nil, progress = nil }
	local info, state = nil, nil
	local drawn = nil -- the state the pictures show
	local browNow, browNear, browSeen = nil, nil, nil -- the NOW brows' panel, where cuts are wanted, what it shows
	local hasBrows = false
	local lines, nowAt, heldTool = {}, nil, "hands"
	local hint: number? = nil -- the level for the hair under the scissors
	local newHint: number?, hintAt = nil, 0 -- what is under them this moment, and since when
	local stripSig, listSig = "", ""
	local stripBar, stripTile, nextTile, stripId, nextId
	local hushed, hushTool = false, nil -- api.quiet
	local ticked = {} -- keys of the lines already done
	local lastScored = nil
	local zoneNow: string? = nil -- the zone the timer shows; nil = a customer it has not shown yet

	local tab
	local tucked = false
	-- The scroll bar down the left side, there whenever some of the ticket is out of sight. (Roblox's own is thin and fades into the salon.)
	local bar = Ui.frame({ Name = "SlipBar", Parent = parent, BackgroundTransparency = 1, Active = true, Visible = false, ZIndex = 20 })
	local groove = Ui.frame({ Name = "Track", Parent = bar, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, BAR / 2, 1, 0), BackgroundColor3 = C.ink, ZIndex = 20 }, { Ui.corner(BAR / 4), Ui.stroke(1, C.paper) })
	local thumb = Ui.frame({ Name = "Thumb", Parent = groove, BackgroundColor3 = C.paper, ZIndex = 21 }, { Ui.corner(BAR / 4) })
	local function showBar()
		local canvas, window = holder.AbsoluteCanvasSize, holder.AbsoluteWindowSize
		if not canvas or not window then
			return
		end
		local over = canvas.Y - window.Y
		local long = over > 6 and not folded
		gutter = if long then GUTTER else 0
		edge.PaddingLeft = UDim.new(0, GAP.left + gutter / fit.Scale)
		holder.Size = UDim2.new(0, WIDE + gutter / fit.Scale, holder.Size.Y.Scale, holder.Size.Y.Offset)
		holder.Active = pocket or long -- a short desktop ticket leaves the salon between its pieces free
		bar.Visible = long and holder.Visible and not tucked
		if long then
			local share = math.max(window.Y / canvas.Y, 0.15)
			bar.Position = holder.Position + UDim2.fromOffset(2, 2)
			bar.Size = UDim2.new(0, BAR, holder.Size.Y.Scale, holder.Size.Y.Offset * fit.Scale - 4)
			thumb.Size = UDim2.new(1, -2, share, -2)
			thumb.Position = UDim2.new(0, 1, math.clamp(holder.CanvasPosition.Y / over, 0, 1) * (1 - share), 1)
		end
	end
	for _, property in { "CanvasPosition", "AbsoluteCanvasSize", "AbsoluteWindowSize", "Visible", "Position" } do
		holder:GetPropertyChangedSignal(property):Connect(showBar)
	end
	local conns, grip = {}, nil -- grip: where on the thumb it is held, 0..1 of the bar
	ViewPad.drag(bar, conns, function(p: Vector2?)
		if not p then
			grip = nil
			return
		end
		local at = (p.Y - bar.AbsolutePosition.Y) / bar.AbsoluteSize.Y
		local share, top = thumb.Size.Y.Scale, thumb.Position.Y.Scale
		grip = grip or if at >= top and at <= top + share then at - top else share / 2 -- beside the thumb: it jumps there
		holder.CanvasPosition = Vector2.new(0, math.clamp((at - grip) / (1 - share), 0, 1) * (holder.AbsoluteCanvasSize.Y - holder.AbsoluteWindowSize.Y))
	end)
	bar.Destroying:Connect(function()
		for _, c in conns do
			c:Disconnect()
		end
	end)
	local function fitPhone()
		holder.Size = if folded then UDim2.fromOffset(WIDE, strip.Size.Y.Offset + (if timer.Visible then 39 else 10))
			else UDim2.new(0, WIDE + gutter, 1, -topY - below - railHeight)
	end
	function api.rail(many)
		local y = if many then 56 else 0
		if railHeight ~= y then
			railHeight = y
			REST = UDim2.fromOffset(6, topY + y)
			Ui.tw(holder, 0.15, { Position = REST }, Ui.QUAD)
			fitPhone()
		end
	end
	local function fold()
		holder.CanvasPosition = Vector2.zero
		if pocket then
			fitPhone()
		end
		bubble.Visible, list.Visible = not folded, not folded
		grabBox.Visible = grabWanted and not folded
		browChart.Visible = hasBrows and not folded
		hoodRow.Visible = hoodRow.Text ~= "" and not folded
		tab.set(folded)
		showBar()
	end
	function api.fold()
		folded = not folded
		fold()
		Ui.sfx(if folded then "towel" else "pick", 0.4)
		stripScale.Scale = 0.94
		Ui.tw(stripScale, 0.2, { Scale = 1 }, Ui.BACK)
		onFold(folded)
	end
	tab = Ui.foldTab(strip, UDim2.new(1, if pocket then 4 else 8, 0.5, 0), Vector2.new(0, 0.5), "left", 6, api.fold)

	local function tag(panel, goal: boolean)
		Ui.text({
			Parent = panel, Size = UDim2.fromOffset(0, D.mark + 6), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0, BackgroundColor3 = if goal then C.tealLo else C.stamp,
			Text = if goal then "GOAL" else "NOW", FontFace = F.print, TextSize = D.mark, TextColor3 = C.paper, ZIndex = 12,
		}, { Ui.corner(6), Ui.pad(if pocket then 4 else 8, 0) })
	end

	-- Both brows as the stylist faces them, bare cells in skin colour, one strip per row; `near` marks what was cut elsewhere in red.
	local function drawBrows(panel, brow, o, near)
		local old = panel:FindFirstChild("Pair")
		if old then
			old:Destroy()
		end
		local skin, hair = o.look.skin, o.look.hair:Lerp(Color3.new(), 0.25)
		if (Vector3.new(skin.R, skin.G, skin.B) - Vector3.new(hair.R, hair.G, hair.B)).Magnitude < 0.5 then
			skin = skin:Lerp(Color3.new(1, 1, 1), 0.5) -- dark hair on dark skin (or grey on pale green): the gap must still show
		end
		panel.BackgroundColor3 = skin
		local top = if pocket then 0 else D.mark
		local pair = Ui.frame({ Name = "Pair", Parent = panel, Position = UDim2.fromOffset(if pocket then 42 else 8, top), Size = UDim2.new(1, if pocket then -48 else -16, 1, -top), ZIndex = 5 })
		for side = 1, 2 do
			local box = Ui.frame({
				Parent = pair, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(if side == 1 then 0.22 else 0.78, 0.5), Size = UDim2.new(0.44, 0, 0, if pocket then 14 else 20),
				Rotation = if side == 1 then -4 else 4, BackgroundColor3 = hair, ZIndex = 6,
			}, { Ui.corner(5) })
			for row = 1, BrowCut.ROWS do
				local col = 1
				while col <= BrowCut.COLS do
					local first, cell = col, BrowCut.cell(side, col, row)
					local value, stray = brow[cell], near ~= nil and not near[cell]
					repeat
						col += 1
						cell = BrowCut.cell(side, col, row)
					until col > BrowCut.COLS or brow[cell] ~= value or (near ~= nil and not near[cell]) ~= stray
					if value ~= 1 then
						local from, to = (first - 1) / BrowCut.COLS, (col - 1) / BrowCut.COLS -- from the nose, which is in the middle
						Ui.frame({
							Parent = box, Position = UDim2.fromScale(if side == 1 then 1 - to else from, 1 - row / BrowCut.ROWS), Size = UDim2.new(to - from, 0, 1 / BrowCut.ROWS, 1),
							BackgroundColor3 = if value == 2 then hair:Lerp(Color3.fromRGB(80, 55, 45), 0.45) elseif stray then skin:Lerp(C.sore, 0.6) else skin, ZIndex = 7,
						})
					end
				end
			end
		end
	end

	-- GOAL and NOW side by side (phone: one above the other, or a slit would be two pixels wide)
	local function buildBrows(o)
		browChart:ClearAllChildren()
		browNow, browSeen = nil, nil
		local slits = BrowCut.slitsOf(o)
		hasBrows = slits ~= nil
		browChart.Visible = hasBrows and not folded
		if not slits then
			return
		end
		local h, gap = if pocket then 32 else 58, if pocket then 4 else 8
		browChart.Size = UDim2.new(1, 0, 0, if pocket then h * 2 + gap else h)
		local function panel(i: number)
			local p = Ui.frame({
				Parent = browChart, Position = if pocket then UDim2.fromOffset(0, i * (h + gap)) else UDim2.new(i / 2, i * gap / 2, 0, 0),
				Size = if pocket then UDim2.new(1, -44, 0, h) else UDim2.new(0.5, -gap / 2, 0, h), ZIndex = 4,
			}, { Ui.corner(8), Ui.stroke(if i == 0 and not pocket then 3 else 2) })
			tag(p, i == 0)
			return p
		end
		local brow = BrowCut.full()
		for cell in BrowCut.target(slits) do
			brow[cell] = 0
		end
		drawBrows(panel(0), brow, o, nil)
		browNow, browNear = panel(1), BrowCut.near(slits)
	end

	local function refreshBrows(o)
		if not browNow then
			return
		end
		local brow = if state then state.brow else BrowCut.full()
		local seen = BrowCut.encode(brow)
		if seen ~= browSeen then
			browSeen = seen
			drawBrows(browNow, brow, o, browNear)
		end
	end

	local function buildPictures(o, seed: number)
		pictures:ClearAllChildren()
		drawn = state
		buildBrows(o)
		refreshBrows(o)
		local style, paint = nil, {}
		for _, s in o.services do
			if s.kind == "haircut" then
				style = s.style
			elseif s.kind == "makeup" then
				paint[s.style] = Orders.MAKEUP[s.color].color
			end
		end
		local px = 186 * D.k
		local function box(x: number, y: number, side: number)
			return Ui.frame({ Parent = pictures, Position = UDim2.fromOffset(x * D.k, y * D.k), Size = UDim2.fromOffset(side, side), ZIndex = 4 })
		end
		local face = if pocket then box(37, -13, 246 * D.k) else box(9, 6, 246 * D.k)
		Art.face(face, o, seed, style, paint, 4, function() -- no pictures: say it
			Ui.text({ Parent = face, Size = UDim2.fromScale(1, 1), Text = if style then Orders.STYLES[style] else "", FontFace = F.print, TextSize = D.name, TextWrapped = true, ZIndex = 6 })
		end)
		local side = if pocket then box(307, 27, px) else box(222, 46, px)
		local shown = math.min(#o.services, 4) -- the tools for what they came for
		local size = px / (if shown > 1 then 2 else 1.4)
		for i = 1, shown do
			local tools = if state then Orders.toolsFor(state, o.services[i]) else { "hands" }
			ToolIcon.photo(side, tools[1], if shown == 1 then UDim2.fromScale(0.5, 0.5) else UDim2.fromScale(0.25 + 0.5 * ((i - 1) % 2), 0.28 + 0.48 * ((i - 1) // 2)), UDim2.fromOffset(size, size), 5)
		end
	end

	-- The big line: what to do now. nil = everything is ticked off, ring the bell.
	local function drawStrip(animate: boolean)
		local line = lines[nowAt]
		if line and line.guards and hint then -- the hair under the scissors says which level
			for _, l in lines do
				if l.guards and table.find(l.guards, hint) then
					line = l
				end
			end
		end
		api.due = lines[nowAt] and lines[nowAt].guard -- the ticket's own step, whatever is under the scissors
		local guard = line and line.guards and (if hint and table.find(line.guards, hint) then hint else line.guard)
		api.guard = guard
		strip.Visible = true
		local sig = if line then line.key .. line.tool .. (guard or "") .. line.text else "bell"
		if sig ~= stripSig then
			stripSig = sig
			for _, c in strip:GetChildren() do
				if c:IsA("GuiObject") and c.Name ~= "Fold" then
					c:Destroy()
				end
			end
			stripBar, stripTile, nextTile, stripId, nextId = nil, nil, nil, nil, nil
			local cut = line and line.extra == "spray"
			local stacked = pocket and cut
			strip.Size = UDim2.new(1, if pocket then -52 else -44, 0, if stacked then 83 else D.stripH)
			if pocket and folded then fitPhone() end
			local toolY = if stacked then 24 else D.stripH / 2
			local x = if pocket then 3 else D.stripH * 0.2
			if not line then
				Art.put({ Parent = strip, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, x, 0.5, 0), Size = UDim2.fromOffset(D.icon, D.icon), ZIndex = 6 }, "bell")
				Ui.comic({ Parent = strip, Position = UDim2.fromOffset(x + D.icon + 10, 0), Size = UDim2.new(1, -x - D.icon - 20, 1, 0), Text = if pocket then "Done!" else "Ring the bell!", TextSize = D.text, TextXAlignment = LEFT, ZIndex = 6 }, if pocket then 2 else 3)
				Ui.new("TextButton", { Name = "Ring", Parent = strip, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Selectable = false, ZIndex = 7 }).Activated:Connect(function()
					pick("bell")
				end)
			else
				stripId = line.tool
				stripTile = ToolIcon.tile(strip, line.tool, D.icon, UDim2.fromOffset(x + D.icon / 2, toolY), 6, keys, true)
				stripTile.button.Selectable = not tucked
				local function take()
					pick(line.tool, guard)
				end
				stripTile.button.Activated:Connect(take)
				-- the rest of the strip (words) takes it too; under them, so nothing above it sinks the click
				Ui.new("TextButton", { Name = "Take", Parent = strip, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Selectable = false, ZIndex = 5 }).Activated:Connect(take)
				x += D.icon + (if pocket then 6 else 12)
				nextId = line.nextTool or line.extra
				if nextId then
					-- On phones the two full-sized tap targets flank the name and progress bar.
					local gap = if cut then 0 else 32
					local pos = if pocket then UDim2.new(1, -3 - D.icon / 2, 0, toolY) else UDim2.fromOffset(x + gap + D.icon / 2, toolY)
					nextTile = ToolIcon.tile(strip, nextId, D.icon, pos, 6, keys, true)
					nextTile.button.Selectable = not tucked
					nextTile.button.Activated:Connect(function()
						pick(line.nextTool or line.extra)
					end)
					if not pocket then
						if not cut then Ui.glyph(strip, "right", 24, C.paper, UDim2.new(0, x + 10, 0.5, 0), 6) end
						x += gap + D.icon + 12
					end
				end
				if guard then
					local pos = if stacked then UDim2.new(0.5, -D.guard.X / 2, 0, toolY - D.guard.Y / 2) else UDim2.fromOffset(x, toolY - D.guard.Y / 2)
					Ui.guard(strip, guard, D.guard.X, D.guard.Y, pos, 6)
					x += D.guard.X + (if pocket then 8 else 16)
				elseif line.color then
					Ui.circle(strip, D.icon * 0.5, line.color, UDim2.new(0, x + D.icon * 0.25, 0.5, 0), 3, 6)
					x += D.icon * 0.5 + (if pocket then 6 else 12)
				end
				local pair = pocket and line.nextTool ~= nil
				local say = line.say or line.text
				if stacked then x = 15 end
				local words = Ui.comic({ Parent = strip, Position = if stacked then UDim2.fromOffset(x, 46) else UDim2.new(0, x, 0.05, 0),
					Size = if stacked then UDim2.new(1, -2 * x, 0, 18) else UDim2.new(1, -x - (if pair then x elseif pocket then 4 else 14), 0.55, 0),
					Text = if pair then "Wash" else say, TextScaled = pocket, TextWrapped = pocket, TextSize = if #say > 11 then math.floor(D.text * 0.8) else D.text,
					TextXAlignment = if stacked then Enum.TextXAlignment.Center else LEFT, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 }, if pocket then 2 else 3)
				if cut then Ui.fitLabel(words) end
				stripBar = Ui.bar(strip, UDim2.new(1, -x - (if pair then x elseif pocket then 18 else 30), 0, D.bar), if stacked then UDim2.fromOffset(x, 66) else UDim2.new(0, x, 0.64, 0), 6)
			end
			if animate and not pocket then
				stripScale.Scale = 0.92
				Ui.tw(stripScale, 0.25, { Scale = 1 }, Ui.BACK)
			end
		end
		local input = game:GetService("UserInputService").PreferredInput
		grabWanted = not hushed and (not line or heldTool ~= line.tool and heldTool ~= line.nextTool)
		if grabWanted then
			local touch = input == Enum.PreferredInput.Touch -- (one line there: a second pushes the goal off the screen)
			grabTool, grabGuard = if line then line.tool else "bell", guard
			grabText.Text = if input == Enum.PreferredInput.Gamepad then (if not line then "Press the " .. Input.label(Enum.KeyCode.ButtonSelect) .. " button to ring the bell!"
					elseif line.tool == "hands" then "Press " .. Input.label(Enum.KeyCode.ButtonB) .. " to empty your hand!"
					else "Press " .. Input.label(Enum.KeyCode.ButtonL1) .. " to get the tool!")
				elseif not line then (if touch then "Ring it!" else "F to ring")
				elseif line.tool == "hands" then (if touch then "Let go!" else "G to drop")
				else (if touch then "Tap it!" else "Click to grab")
		end
		grabBox.Visible = grabWanted and not folded
		if line and stripBar then
			stripBar.set(if line.done then 1 else line.score / 100, animate)
			stripTile.set(if heldTool == line.tool then "held" elseif not hushed or line.tool == hushTool then "next" else nil)
			if nextTile then
				nextTile.set(if heldTool == nextId then "held" elseif nextId == hushTool then "next" else nil)
			end
		end
	end

	-- Every other line, small, in order; ticked when done. Phone: chips without words.
	local function drawList(fresh)
		local sig = tostring(nowAt)
		for _, l in lines do
			sig ..= l.key .. l.tool .. (if l.done then "+" else "-")
		end
		if sig == listSig then
			return
		end
		listSig = sig
		for _, c in list:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local h = 44
		for i, l in lines do
			if i == nowAt then
				continue
			end
			local row = Ui.new("TextButton", {
				Name = l.key, Parent = list, LayoutOrder = i, Size = UDim2.fromOffset(if pocket then h else 0, h), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.ink,
				BackgroundTransparency = if l.done then 0.5 else 0.2, BorderSizePixel = 0, Text = "", AutoButtonColor = false, Selectable = false, ZIndex = 3,
			}, { Ui.corner(UDim.new(0.5, 0)), Ui.list(if pocket then 3 else 8, true), Ui.pad(if pocket then 6 else 12, 0, if pocket then 6 else 16, 0) })
			row.Activated:Connect(function()
				pick(l.tool, l.guard)
			end)
			row.MouseEnter:Connect(function()
				row.BackgroundColor3 = C.tealLo
			end)
			row.MouseLeave:Connect(function()
				row.BackgroundColor3 = C.ink
			end)
			if l.guards then
				for n, g in l.guards do
					Ui.guard(row, g, h * 0.62, h * 0.8, nil, 4).LayoutOrder = n
				end
			else
				local cell = Ui.frame({ Parent = row, LayoutOrder = 1, Size = UDim2.fromOffset(h * 0.84, h * 0.84), ZIndex = 4 })
				ToolIcon.photo(cell, l.tool, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 4)
				if l.color then
					Ui.frame({ Parent = row, LayoutOrder = 2, Size = UDim2.fromOffset(h * 0.42, h * 0.42), BackgroundColor3 = l.color, ZIndex = 4 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(2) })
				end
			end
			if not pocket then
				Ui.text({ Parent = row, LayoutOrder = 8, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, Text = l.text, TextSize = math.max(20, Ui.playFloor), TextColor3 = C.paper, ZIndex = 4 })
			end
			if l.done then
				local cell = Ui.frame({ Parent = row, LayoutOrder = 9, Size = UDim2.fromOffset(h * 0.7, h * 0.7), ZIndex = 5 })
				local tick = Art.put({ Parent = cell, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 5 }, "tick", function(label)
					Ui.glyph(label, "tick", h * 0.6, C.teal, nil, 5)
				end)
				if fresh[l.key] then
					local pop = Ui.scaleOf(tick)
					pop.Scale = 2.4
					Ui.tw(pop, 0.35, { Scale = 1 }, Ui.BACK)
				end
			end
		end
	end

	-- held nil: before the first tick, nothing is pointed at yet
	local function score(o, waited: number, animate: boolean, held: string): (string?, boolean)
		if not state then
			return nil, false
		end
		local ok, result = pcall(Orders.score, state, o, waited)
		if not ok then
			return nil, false
		end
		local now, tool = Orders.nextStep(state, o, result.steps, held)
		local before = #lines
		lines, api.progress = linesOf(state, o, result.steps, held)
		nowAt, heldTool = nil, held
		if animate and #lines > before and before > 0 then
			Ui.sfx("towel", 0.5, 1.4) -- they just got thirsty
		end
		local fresh, count = {}, 0
		for i, l in lines do
			if l.step == now and not l.done and not nowAt then
				nowAt = i
			end
			count += if l.done then 1 else 0
			if l.done and not ticked[l.key] and animate then
				fresh[l.key] = true
				Ui.sfx("ding", 0.35, ({ 1.0, 1.12, 1.25 })[math.min(count, 3)])
			end
			ticked[l.key] = l.done or nil
		end
		drawStrip(animate)
		drawList(fresh)
		return tool, now == nil
	end

	local function setTimer(left: number, patience: number, thirsty: boolean?)
		local zone = Patience.zone(left)
		if zone ~= zoneNow then
			for z, mood in moods do
				mood.Visible = z == zone
			end
			if zoneNow and zone ~= "green" then -- it got worse while we watched
				Ui.sfx("grumble", 0.6)
				timerScale.Scale = if pocket then 1 else 1.15
				Ui.tw(timerScale, 0.4, { Scale = 1 }, Ui.BACK)
			end
		end
		level(left)
		zoneNow = zone
		local secs = Patience.untilNext(left, patience, thirsty)
		worth.Text = Patience.LABEL[zone] .. (if secs then string.format("  %d:%02d", math.ceil(secs) // 60, math.ceil(secs) % 60) else "")
	end

	local function fill()
		local o = info.order
		local name = Ui.short(o.name or "Customer")
		nameLabel.Text = if pocket and #name > 10 then string.match(name, "^%S+") or name else name
		price.Text = Ui.money(o.price or 0)
		local hood = Config.hoodFor(o.hood)
		local said = Callers.get(o, if pocket then "brief" else "slip") -- what they promised on the phone goes before the neighbourhood's rule
		hoodRow.Text = if said then Ui.translate(said) elseif not hood then "" elseif pocket then hood.name else Config.hoodLine(o.hood) :: string
		lines, ticked, stripSig, listSig, hint, grabWanted = {}, {}, "", "", nil, false
		api.progress = nil
		buildPictures(o, info.seed)
		score(o, 0, false, "hands")
		strip.Visible = #lines > 0 -- the head may still be on its way
		timer.Visible = not o.tutorial -- no clock while you learn
		setTimer(1, o.patience or 100)
		zoneNow = nil -- the next tick knows how it really stands, and need not grumble about it
		fold()
	end

	local function dropIn()
		holder.Visible = true
		holder.Position = REST - UDim2.fromOffset(D.w + 80, 0)
		Ui.tw(holder, 0.5, { Position = REST }, Ui.BACK)
		Ui.sfx("whoosh", 0.4, 1.3)
	end

	local flying = 0
	local function flyOut(after)
		flying += 1
		local token = flying
		Ui.tw(holder, 0.3, { Position = REST - UDim2.fromOffset(D.w + 80, 0) }, Ui.QUAD, Ui.IN)
		Ui.sfx("whoosh", 0.3)
		task.delay(0.3, function()
			if token == flying then
				after()
			end
		end)
	end

	-- newInfo = {order, seed, chair} or nil
	function api.set(newInfo, newView)
		local same = newInfo and info and newInfo.seed == info.seed and newInfo.chair == info.chair
		local wasShown = info ~= nil
		info = newInfo
		state = newView and newView.state
		if same then
			-- same visit re-sent: refresh in place
			if drawn ~= state then
				buildPictures(newInfo.order, newInfo.seed)
				fold()
			end
		elseif not newInfo then
			api.guard, api.due, api.progress = nil, nil, nil
			if wasShown then
				flyOut(function()
					holder.Visible = false
				end)
			end
		elseif wasShown then
			flyOut(function()
				fill()
				dropIn()
			end)
		else
			flying += 1
			fill()
			dropIn()
		end
	end

	-- a long order on a desktop shrinks to end above what sits under it (playtest r1), as far as it can still be read; then it scrolls
	local area = parent :: GuiObject
	local function refit()
		local k = holder.AbsoluteSize.X / fit.Scale / holder.Size.X.Offset
		local natural = rows.AbsoluteContentSize.Y / fit.Scale / k + GAP.top + GAP.bottom
		local room = area.AbsoluteSize.Y / k - topY - below
		if k > 0 and room > 0 then
			fit.Scale = math.clamp(room / natural, 0.8, 1)
			holder.Size = UDim2.fromOffset(holder.Size.X.Offset, math.min(math.ceil(natural), room / fit.Scale))
			showBar()
		end
	end
	if not pocket then
		rows:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(refit)
		area:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	end

	-- every frame: the level that fits the hair under the scissors (nil = not over hair)
	-- It has to stay the same for a moment: rubbing over a fade line rebuilt the strip several times a second.
	function api.point(guard: number?)
		if guard ~= newHint then
			newHint, hintAt = guard, os.clock()
		end
		if newHint ~= hint and os.clock() - hintAt > 0.25 then
			hint = newHint
			if info and #lines > 0 then
				drawStrip(false)
			end
		end
	end

	-- every frame. on: a lesson is pointing, so nothing here asks for a press, but the tile of `tool` (the one it points at).
	function api.quiet(on: boolean, tool: string?)
		if on ~= hushed or tool ~= hushTool then
			hushed, hushTool = on, tool
			showBar()
			if info and #lines > 0 then
				drawStrip(false)
			end
		end
	end

	function api.tile(tool: string): GuiButton? -- the ticket's own tile for it, when that is on screen
		local tile = if stripId == tool then stripTile elseif nextId == tool then nextTile else nil
		return if tile and not (pocket and holder.CanvasPosition.Y > 20) and tile.button.Parent then tile.button else nil
	end

	-- every 0.4 s: steps and patience. Returns the tool to grab next and whether everything is ticked off.
	function api.tick(ctx): (string?, boolean)
		if not info or ctx.order ~= info.order then
			return nil, false
		end
		local tool, done = nil, false
		if ctx.view and ctx.view.state then
			state = ctx.view.state
			if drawn ~= state then
				buildPictures(ctx.order, info.seed)
				fold()
			end
			tool, done = score(ctx.order, ctx.waited or 0, lastScored == info.order, if ctx.held then ctx.held.id else "hands")
			if not info.tickSent and next(ticked) and ctx.marker then
				info.tickSent = true
				ctx.marker("tick", ctx.chair, ctx.view.visit)
			end
			lastScored = info.order
			refreshBrows(ctx.order)
		end
		setTimer(math.clamp(ctx.patience or 1, 0, 1), ctx.order.patience or 100, ctx.thirsty)
		return tool, done
	end

	-- The cloud and fold button both overhang the holder. Clear them too at the bench.
	function api.tuck(on: boolean)
		if on == tucked or not holder.Visible then
			return
		end
		tucked = on
		showBar()
		-- The folded-away order is still Visible during a visit to the counter.
		tab.button.Selectable = not on
		if stripTile then
			stripTile.button.Selectable = not on
		end
		if nextTile then
			nextTile.button.Selectable = not on
		end
		Ui.tw(holder, 0.25, { Position = if on then UDim2.fromOffset(-D.w - 80, REST.Y.Offset) else REST }, Ui.QUAD)
	end

	return api
end

return Slip
