-- HudSlip: the order slip, told in pictures: duckbill clip, name, pay and patience candle, the big GOAL portrait over a small
-- NOW one (red dots still need work), a close-up of both brows if they get slits, then a row per service with the tools it takes, in order, and a comb that fills up.
-- The row to do next is lit up and the tool to grab for it pulses orange, like the same tile in the tool panel (HudTools).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Orders = require(Shared:WaitForChild("Orders"))
local BrowCut = require(Shared:WaitForChild("BrowCut"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local ToolIcon = require(script.Parent:WaitForChild("ToolIcon"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local C, F = Ui.C, Ui.F
local Slip = {}
local WATER = { kind = "water", label = "Water" }

-- pocket: phone layout (196 wide, pictures only, front views; tapped open: wider, with side views and names)
-- below: what has to stay free under the slip (phone: TURN / SPIN keys, desktop: the key legend).
-- keys: show each tool's keyboard key. pick(id) takes a tool (desktop: the tiles are buttons).
function Slip.new(parent: Instance, pocket: boolean, topY: number, below: number, keys: boolean, pick: (string) -> ())
	local D = if pocket
		then { w = 196, open = 290, pad = 9, name = 22, nameH = 26, price = 18, goalH = 74, nowH = 0, mark = 12, row = 40, tile = 32, gap = 14, label = 14, combW = 46, combH = 20, teeth = 5, tick = 24, candleW = 14, candleH = 34, shadow = 4 }
		else { w = 420, open = 420, pad = 16, name = 34, nameH = 42, price = 28, goalH = 156, nowH = 92, mark = 18, row = 64, tile = 50, gap = 20, label = 21, combW = 170, combH = 22, teeth = 10, tick = 38, candleW = 26, candleH = 74, shadow = 7 }
	local REST = UDim2.fromOffset(if pocket then 8 else 40, topY)

	local holder, face = Ui.card({
		Name = "Slip", Parent = parent, Size = UDim2.fromOffset(D.w, 0), Position = REST, Rotation = -1.5, auto = true,
		corner = 4, stroke = 3, shadow = D.shadow, Visible = false, ZIndex = 2,
	})
	face.Active = not pocket -- a click on the paper is not a stroke on the customer behind (phone: the tap button below)
	-- duckbill clip: cuff bar with a glove spring, overhanging the top edge
	local clip = Ui.frame({ Name = "Clip", Parent = holder, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.55, 0, 0, if pocket then 12 else 16), Size = UDim2.fromOffset(if pocket then 90 else 160, if pocket then 18 else 30), Rotation = -4, ZIndex = 6 })
	Ui.frame({ Parent = clip, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.cuff, ZIndex = 6 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	Ui.frame({ Parent = clip, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.42, 0, 0, 0), Size = UDim2.fromOffset(if pocket then 26 else 44, if pocket then 12 else 20), BackgroundColor3 = C.glove, ZIndex = 7 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	local clipScale = Ui.scaleOf(clip)

	local body = Ui.frame({ Name = "Body", Parent = face, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 3 }, {
		Ui.list(if pocket then 4 else 8), Ui.pad(D.pad, if pocket then 12 else 18, D.pad, D.pad),
	})

	-- who and what it pays; the patience candle stands beside both lines
	local head = Ui.frame({ Parent = body, LayoutOrder = 1, Size = UDim2.new(1, -D.candleW - 20, 0, D.nameH + D.price + 2), ZIndex = 3 })
	local nameLabel = Ui.text({ Parent = head, Size = UDim2.new(1, 0, 0, D.nameH), Text = "", FontFace = F.pen, TextSize = D.name, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
	local price = Ui.text({ Parent = head, Position = UDim2.fromOffset(0, D.nameH), Size = UDim2.new(1, 0, 0, D.price + 2), Text = "", FontFace = F.till, TextSize = D.price, TextColor3 = C.tealLo, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
	local candle = Ui.candle(face, D.candleW, D.candleH, UDim2.new(1, -D.pad - D.candleW / 2 - 6, 0, if pocket then 22 else 20), Vector2.new(0.5, 0), 6)

	-- franchise neighbourhood and its house rule (phone: only the name until the slip is tapped)
	local hoodRow = Ui.text({
		Parent = body, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false,
		Text = "", TextSize = if pocket then 14 else 18, TextColor3 = C.tealLo, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
	})
	local chart = Ui.frame({ Name = "Chart", Parent = body, LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 0), ZIndex = 3 })
	local browChart = Ui.frame({ Name = "Brows", Parent = body, LayoutOrder = 4, Visible = false, ZIndex = 3 })
	local checklist = Ui.frame({ Parent = body, LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 3 }, { Ui.list(if pocket then 4 else 8) })

	-- phone: tap the slip to show the side views and names too
	local expanded = false
	local tap
	if pocket then
		tap = Ui.new("TextButton", { Name = "Expand", Parent = holder, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 20 })
	end

	----------------------------------------------------------------------------------------------------
	local api = { holder = holder }
	local info, state = nil, nil
	local dots = {} -- the NOW portraits' tufts of hair
	local drawn = nil -- the state they show
	local browNow, browNear, browSeen = nil, nil, nil -- the NOW brows' panel, where cuts are wanted, what it shows
	local rows = {}
	local lastScored = nil
	local lowSince = false
	local wobbleUntil, nextWobble = 0, 0

	local function showHood(o)
		local hood = Config.hoodFor(o.hood)
		hoodRow.Visible = hood ~= nil
		hoodRow.Text = if not hood then "" elseif pocket and not expanded then hood.name else Config.hoodLine(o.hood) :: string
	end

	local function tag(panel, goal: boolean)
		Ui.text({
			Parent = panel, Size = UDim2.fromOffset(0, D.mark + 6), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0, BackgroundColor3 = if goal then C.tealLo else C.stamp,
			Text = if goal then "GOAL" else "NOW", FontFace = F.print, TextSize = D.mark, TextColor3 = C.paper, ZIndex = 12,
		}, { Ui.corner(6), Ui.pad(if pocket then 4 else 8, 0) })
	end

	-- A portrait: head, face and (for the goal) the ordered make-up. The hair goes into the returned head frame.
	local function portrait(goal: boolean, side: boolean, pos: UDim2, size: UDim2, h: number, skin: Color3, paint)
		local panel = Ui.frame({ Parent = chart, Position = pos, Size = size, BackgroundColor3 = C.white, ClipsDescendants = true, ZIndex = 4 }, { Ui.corner(8), Ui.stroke(if goal and not pocket then 3 else 2) })
		local hs = h * 0.68
		local headF = Ui.frame({ Name = "Head", Parent = panel, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -h * 0.07), Size = UDim2.fromOffset(hs * 0.92, hs), BackgroundColor3 = skin, ZIndex = 5 }, {
			Ui.corner(UDim.new(0.5, 0)), Ui.stroke(2),
		})
		local function blob(x, y, w, tall, color, z)
			return Ui.frame({ Parent = headF, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromOffset(w * hs, tall * hs), BackgroundColor3 = color, ZIndex = z }, { Ui.corner(UDim.new(0.5, 0)) })
		end
		local shade = skin:Lerp(C.ink, 0.25)
		for _, x in if side then { 0.8 } else { 0.32, 0.68 } do
			if paint.shadow then
				blob(x, 0.5, 0.2, 0.13, paint.shadow, 9)
			end
			blob(x, 0.54, 0.09, 0.11, C.ink, 10)
			if paint.blush then
				blob(if side then 0.72 else x + (if x < 0.5 then -0.08 else 0.08), 0.7, 0.17, 0.12, paint.blush, 9)
			end
		end
		blob(if side then 1.02 else 0.5, 0.63, 0.15, 0.13, shade, 9) -- nose
		blob(if side then 0.84 else 0.5, 0.82, if side then 0.2 else 0.3, if paint.lips then 0.1 else 0.045, paint.lips or C.ink, 9)
		if side then
			blob(0.46, 0.6, 0.16, 0.2, shade, 8) -- ear
		else
			blob(0, 0.58, 0.14, 0.2, shade, 4)
			blob(1, 0.58, 0.14, 0.2, shade, 4)
		end
		if not side then
			tag(panel, goal)
		end
		return headF, hs
	end

	-- One tuft: a bar from where it grows on the drawn head out to its length, so a mohawk stands up and a fade hugs the skin.
	local function comb(d, len: number, skin: Color3, hair: Color3, good: boolean)
		local out = d.push * len * d.hs * 0.36
		d.frame.Size = UDim2.fromOffset(d.hs * 0.12 + out.Magnitude, d.hs * 0.12)
		d.frame.Position = UDim2.new(d.x, out.X / 2, d.y, out.Y / 2)
		d.frame.Rotation = math.deg(math.atan2(out.Y, out.X))
		d.frame.BackgroundColor3 = if good then skin:Lerp(hair, math.clamp(0.25 + len * 1.6, 0, 1)) else C.sore:Lerp(C.stamp, 0.4)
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
		browChart.Visible = slits ~= nil
		if not slits then
			return
		end
		local h, gap = if pocket then 32 else 58, if pocket then 4 else 8
		browChart.Size = UDim2.new(1, 0, 0, if pocket then h * 2 + gap else h)
		local function panel(i: number)
			local p = Ui.frame({
				Parent = browChart, Position = if pocket then UDim2.fromOffset(0, i * (h + gap)) else UDim2.new(i / 2, i * gap / 2, 0, 0),
				Size = if pocket then UDim2.new(1, 0, 0, h) else UDim2.new(0.5, -gap / 2, 0, h), ZIndex = 4,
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

	local function draw(o)
		chart:ClearAllChildren()
		table.clear(dots)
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
		local st = state
		chart.Visible = st ~= nil and st.head ~= nil and (style ~= nil or next(paint) ~= nil)
		if not chart.Visible then
			chart.Size = UDim2.new(1, 0, 0, 0)
			return
		end
		local skin, hair = o.look and o.look.skin or Color3.fromRGB(245, 190, 150), o.look and o.look.hair or Color3.fromRGB(120, 80, 50)
		local gap = if pocket then 4 else 8
		local views = {} -- {goal, side, head frame, size}
		local function add(goal: boolean, side: boolean, col: number, cols: number, y: number, h: number)
			local w = UDim2.new(1 / cols, -gap * (cols - 1) / cols, 0, h)
			local headF, hs = portrait(goal, side, UDim2.new(col / cols, col * gap / cols, 0, y), w, h, skin, if goal then paint else {})
			table.insert(views, { goal = goal, side = side, head = headF, hs = hs })
		end
		if pocket then
			local cols = (if expanded then 2 else 1) * (if style then 2 else 1)
			local h = if cols == 4 then 62 else D.goalH
			for i = 0, cols - 1 do
				add(not style or i < cols / 2, expanded and i % 2 == 1, i, cols, 0, h)
			end
			chart.Size = UDim2.new(1, 0, 0, h)
		else
			for i = 0, 1 do
				add(true, i == 1, i, 2, 0, D.goalH)
				if style then
					add(false, i == 1, i, 2, D.goalH + gap, D.nowH)
				end
			end
			chart.Size = UDim2.new(1, 0, 0, if style then D.goalH + gap + D.nowH else D.goalH)
		end

		local mesh = st.head
		local minV, maxV = Vector3.one * 1e9, Vector3.one * -1e9
		for _, v in st.scalp do
			minV, maxV = minV:Min(mesh.positions[v]), maxV:Max(mesh.positions[v])
		end
		local size = (maxV - minV):Max(Vector3.one * 1e-3)
		local round = Quality.get("refCorners") ~= false
		for c = 1, #st.scalp, math.max(1, math.floor(#st.scalp / (Quality.get("refDots") or 160))) do
			local v = st.scalp[c]
			local p, n = mesh.positions[v], mesh.normals[v]
			local target = if style then Orders.hairTarget(style, p, n) else st.hair[c] or 1
			for _, view in views do
				if if view.side then n.X > -0.15 else n.Z < 0.15 then -- seen from the front (their right is on your left) and from their +X side, facing right
					local u = if view.side then (maxV.Z - p.Z) / size.Z else (maxV.X - p.X) / size.X
					local d = {
						frame = Ui.frame({ Parent = view.head, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = hair, ZIndex = 7 }, { if round then Ui.corner(UDim.new(0.5, 0)) else nil :: any }),
						x = 0.1 + u * 0.8, y = 0.03 + (maxV.Y - p.Y) / size.Y * 0.6, push = Vector2.new(if view.side then -n.Z else -n.X, -n.Y), hs = view.hs, cell = c, target = target,
					}
					local len = if view.goal then target else st.hair[c] or 1
					comb(d, len, skin, hair, Orders.lengthOff(len, target) == 0)
					if not view.goal then
						table.insert(dots, d)
					end
				end
			end
		end
	end

	local function refreshNow()
		if not (state and info and drawn == state) then
			return
		end
		local look = info.order.look
		for _, d in dots do
			local len = state.hair[d.cell] or 1
			comb(d, len, look.skin, look.hair, Orders.lengthOff(len, d.target) == 0)
		end
	end

	-- One service: its tools in order, the colour if it is make-up, a comb that fills, a big tick when done.
	local function newRow(i: number, s, tools: { string })
		local edge = Ui.stroke(2)
		local f = Ui.frame({ Name = "Row" .. i, Parent = checklist, LayoutOrder = if s.kind == "water" then 0 else i, Size = UDim2.new(1, 0, 0, D.row), BackgroundColor3 = C.white, ZIndex = 3 }, { Ui.corner(10), edge })
		local r = { frame = f, edge = edge, tools = table.concat(tools, " "), tiles = {}, done = false }
		local x = (D.row - D.tile) / 2
		for n, id in tools do
			if n > 1 then
				Ui.glyph(f, "right", D.gap - 4, C.ink, UDim2.new(0, x - D.gap / 2, 0.5, 0), 5)
			end
			local tile = ToolIcon.tile(f, id, D.tile, UDim2.new(0, x + D.tile / 2, 0.5, 0), 5, keys)
			tile.button.Activated:Connect(function()
				pick(id)
			end)
			r.tiles[n] = tile
			x += D.tile + D.gap
		end
		x += if pocket then -6 else -4
		if s.color then
			Ui.circle(f, if pocket then 20 else 26, Orders.MAKEUP[s.color].color, UDim2.new(0, x + (if pocket then 10 else 13), if pocket then 0.5 else 0.3, 0), 2, 5)
		end
		local name = if s.kind == "haircut" then Orders.STYLES[s.style] elseif s.color then Orders.MAKEUP[s.color].name else s.label
		local inset = x + (if s.color then (if pocket then 26 else 34) else 0)
		r.label = Ui.text({
			Parent = f, Position = UDim2.fromOffset(inset, if pocket then 0 else 6), Size = UDim2.new(1, -inset - (if pocket then D.combW + 10 else D.tick + 12), 0, if pocket then D.row else 26), Text = name, TextSize = D.label,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Visible = not pocket or expanded, ZIndex = 5,
		})
		r.comb = Ui.comb(f, D.teeth, D.combW, D.combH, if pocket then UDim2.new(1, -6, 0.5, 0) else UDim2.new(0, x, 1, -8), if pocket then Vector2.new(1, 0.5) else Vector2.new(0, 1), 5)
		r.tick = Ui.glyph(f, "tick", D.tick, C.tealLo, UDim2.new(1, -D.tick / 2 - 8, 0.5, 0), 8)
		r.tick.Visible = false
		r.tickScale = Ui.scaleOf(r.tick)
		rows[i] = r
		return r
	end

	local function setChecklist(steps, animate: boolean, now: number?, held: string)
		local doneCount = 0
		for i, st in steps do
			local s = info.order.services[i] or WATER
			local tools, at = { "hands" }, 1
			if state then
				tools, at = Orders.toolsFor(state, s)
			end
			local r = rows[i]
			if r and r.tools ~= table.concat(tools, " ") then -- the spinach is out: only the brush is left to do
				r.frame:Destroy()
				r = nil
			end
			r = r or newRow(i, s, tools)
			r.comb.set(st.score, animate)
			local done = st.score >= Orders.DONE
			doneCount += if done then 1 else 0
			for n, tile in r.tiles do
				tile.set(if i ~= now or n ~= at then nil elseif held == tools[at] or held == "scissors" and tools[at] == "clippers" then "held" else "next")
			end
			r.edge.Color, r.edge.Thickness = if i == now then C.cuff else C.ink, if i == now then 4 else 2
			r.frame.BackgroundColor3 = if i == now then C.note elseif done then C.paper2 else C.white
			if done ~= r.done then
				r.done = done
				r.tick.Visible = done
				r.comb.frame.Visible = not done or not pocket
				r.label.TextColor3 = if done then C.muted else C.ink
				if done and animate then
					r.tickScale.Scale = 0
					Ui.tw(r.tickScale, 0.25, { Scale = 1 }, Ui.BACK)
					r.comb.flash()
					Ui.sfx("ding", 0.35, ({ 1.0, 1.12, 1.25 })[math.min(doneCount, 3)])
				else
					r.tickScale.Scale = 1
				end
			end
		end
		for i, r in rows do
			if i > #steps then
				r.frame:Destroy()
				rows[i] = nil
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
		if o.thirsty and #rows == #o.services and #rows > 0 then
			Ui.sfx("towel", 0.5, 1.4) -- they just got thirsty
		end
		setChecklist(result.steps, animate, now, held)
		return tool, now == nil
	end

	local function fill()
		local o = info.order
		nameLabel.Text = Ui.short(o.name or "Customer")
		price.Text = Ui.money(o.price or 0)
		showHood(o)
		for i, r in rows do
			r.frame:Destroy()
			rows[i] = nil
		end
		draw(o)
		score(o, 0, false, "hands")
		candle.set(1, true)
		lowSince = false
	end

	-- Drops from above, then the clip pops.
	local function dropIn()
		holder.Visible = true
		holder.Position = REST - UDim2.fromOffset(0, 900)
		holder.Rotation = -10
		Ui.tw(holder, 0.5, { Position = REST, Rotation = 0 }, Ui.BACK)
		Ui.sfx("whoosh", 0.4, 1.3)
		task.delay(0.58, function()
			clipScale.Scale = 1.15
			Ui.tw(clipScale, 0.12, { Scale = 1 })
			Ui.sfx("pick", 0.5)
		end)
	end

	local flying = 0
	local function flyOut(after)
		flying += 1
		local token = flying
		Ui.tw(holder, 0.3, { Position = REST - UDim2.fromOffset(0, 900), Rotation = -12 }, Ui.QUAD, Ui.IN)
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
				draw(newInfo.order)
			end
		elseif not newInfo then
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

	-- the performance tier sets the dot count; rebuild when it changes
	local qconn = Quality.changed:Connect(function()
		if info and state then
			draw(info.order)
		end
	end)
	holder.Destroying:Connect(function()
		qconn:Disconnect()
	end)

	-- a long order shrinks to end above what sits under it (playtest r1)
	local fit = Ui.scaleOf(holder)
	local area = parent :: GuiObject
	local function refit()
		local k = holder.AbsoluteSize.X / fit.Scale / holder.Size.X.Offset
		local natural = holder.AbsoluteSize.Y / fit.Scale
		local room = area.AbsoluteSize.Y - (topY + below) * k -- from where it rests: it is measured while still sliding in
		if natural > 0 then
			fit.Scale = math.clamp(room / natural, 0.57, 1)
		end
	end
	holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	area:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)

	if tap then
		tap.Activated:Connect(function()
			expanded = not expanded
			holder.Size = UDim2.fromOffset(if expanded then D.open else D.w, 0)
			for _, r in rows do
				r.label.Visible = expanded
			end
			if info then
				showHood(info.order)
				draw(info.order)
			end
		end)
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
				draw(ctx.order)
			end
			tool, done = score(ctx.order, ctx.waited or 0, lastScored == info.order, if ctx.held then ctx.held.id else "hands")
			lastScored = info.order
			refreshNow()
			refreshBrows(ctx.order)
		end
		local frac = math.clamp(ctx.patience or 1, 0, 1)
		candle.set(frac)
		if frac < 0.3 and not lowSince then
			lowSince = true
			Ui.sfx("grumble", 0.6)
		elseif frac >= 0.35 then
			lowSince = false
		end
		return tool, done
	end

	-- every frame: a customer about to leave rattles the slip
	function api.frame(t: number)
		if not holder.Visible or not info then
			return
		end
		if candle.frac < 0.3 then
			if t >= nextWobble then
				nextWobble = t + 3
				wobbleUntil = t + 0.4
			end
			holder.Rotation = if t < wobbleUntil then 1.2 * math.sin(t * 4 * 2 * math.pi) else 0
		end
	end

	-- turned away from the chair: slide off to the left, leaving a strip to show it is still there
	local tucked = false
	function api.tuck(on: boolean)
		if on == tucked or not holder.Visible then
			return
		end
		tucked = on
		Ui.tw(holder, 0.25, { Position = if on then REST - UDim2.fromOffset(holder.Size.X.Offset - 40, 0) else REST }, Ui.QUAD)
	end

	return api
end

return Slip
