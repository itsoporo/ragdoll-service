-- HudSlip: the salon-pad order slip (UI_SPEC 6.3): duckbill clip, header, name, patience candle, personality stamp,
-- price, quote, the GOAL/NOW style chart (dot plot on head silhouettes) and brow chart (both brows as you face them), checklist with comb meters, thirst note.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Orders = require(Shared:WaitForChild("Orders"))
local BrowCut = require(Shared:WaitForChild("BrowCut"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local C, F = Ui.C, Ui.F
local Slip = {}

-- pocket: phone layout (196 wide, no quote/stamp, front views unless tapped open, then wider with the side views)
function Slip.new(parent: Instance, pocket: boolean, topY: number)
	local D = if pocket
		then { w = 196, pad = 9, head = 15, no = 12, name = 22, nameH = 26, chartTitle = 13, panelH = 74, row = 28, box = 20, label = 16, combW = 46, combH = 20, teeth = 5, candleW = 14, candleH = 34, mark = 12, dot = 0.65, shadow = 4 }
		else { w = 420, pad = 18, head = 19, no = 16, name = 38, nameH = 46, chartTitle = 17, panelH = 102, row = 38, box = 26, label = 23, combW = 136, combH = 26, teeth = 10, candleW = 26, candleH = 112, mark = 15, dot = 1, shadow = 7 }
	local BASE_ROT = -1.5
	local REST = UDim2.fromOffset(if pocket then 8 else 40, topY)

	local holder, face = Ui.card({
		Name = "Slip", Parent = parent, Size = UDim2.fromOffset(D.w, 0), Position = REST, Rotation = BASE_ROT, auto = true,
		corner = 4, stroke = 3, shadow = D.shadow, Visible = false, ZIndex = 2,
	})
	-- duckbill clip: cuff bar with a glove spring, overhanging the top edge
	local clip = Ui.frame({ Name = "Clip", Parent = holder, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.55, 0, 0, if pocket then 12 else 22), Size = UDim2.fromOffset(if pocket then 90 else 160, if pocket then 18 else 30), Rotation = -4, ZIndex = 6 })
	Ui.frame({ Parent = clip, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.cuff, ZIndex = 6 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	Ui.frame({ Parent = clip, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.42, 0, 0, 0), Size = UDim2.fromOffset(if pocket then 26 else 44, if pocket then 12 else 20), BackgroundColor3 = C.glove, ZIndex = 7 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	local clipScale = Ui.scaleOf(clip)

	-- punched holes
	local holes = Ui.frame({ Parent = face, Position = UDim2.fromOffset(D.pad, 6), Size = UDim2.new(1, -D.pad * 2, 0, 6), ZIndex = 3 }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, if pocket then 14 else 26) }),
	})
	for _ = 1, if pocket then 9 else 12 do
		Ui.frame({ Parent = holes, Size = UDim2.fromOffset(6, 6), BackgroundColor3 = C.ink, BackgroundTransparency = 0.78, ZIndex = 3 }, { Ui.corner(UDim.new(0.5, 0)) })
	end

	local body = Ui.frame({ Name = "Body", Parent = face, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 3 }, {
		Ui.list(if pocket then 3 else 6), Ui.pad(D.pad, if pocket then 14 else 20, D.pad, D.pad),
	})
	local order = 0
	local function nextOrder()
		order += 1
		return order
	end

	-- header
	local header = Ui.frame({ Parent = body, LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, D.head + 6), ZIndex = 3 })
	Ui.text({ Parent = header, Size = UDim2.fromScale(0.5, 1), Text = "SALON PAD", FontFace = F.print, TextSize = D.head, TextColor3 = C.tealLo, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
	local number = Ui.text({ Parent = header, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0.6, 1), Text = "", FontFace = F.till, TextSize = D.no, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3 })
	Ui.frame({ Parent = body, LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.ink, ZIndex = 3 })

	-- name (leaves room for the candle on the right)
	local nameRow = Ui.frame({ Parent = body, LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, D.nameH), ZIndex = 3 })
	local nameLabel = Ui.text({ Parent = nameRow, Size = UDim2.new(1, -D.candleW - 30, 1, 0), Text = "", FontFace = F.pen, TextSize = D.name, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })

	-- candle sits top-right, over the name / stamp / quote rows
	local candle = Ui.candle(face, D.candleW, D.candleH, UDim2.new(1, -D.pad - D.candleW / 2 - 6, 0, if pocket then 38 else 56), Vector2.new(0.5, 0), 6)
	local patienceWord = Ui.text({
		Parent = face, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(1, -D.pad - D.candleW / 2 - 6, 0, (if pocket then 38 else 56) + D.candleH + 2),
		Size = UDim2.fromOffset(70, 16), Text = "patience", TextSize = 15, TextColor3 = C.muted, ZIndex = 6, Visible = not pocket,
	})

	-- personality stamp + price, quote (desktop only)
	local stampRow, stampLabel, price, quote
	if not pocket then
		stampRow = Ui.frame({ Parent = body, LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 42), ZIndex = 3 }, { Ui.list(20, true), Ui.pad(4, 0) })
		local stampBox = Ui.frame({ Parent = stampRow, LayoutOrder = 1, Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, Rotation = -5, ZIndex = 3 }, {
			Ui.corner(4), Ui.stroke(3, C.stamp), Ui.pad(12, 0),
		})
		stampLabel = Ui.text({ Parent = stampBox, Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, Text = "", FontFace = F.print, TextSize = 18, TextColor3 = C.stamp, ZIndex = 3 })
		price = Ui.text({ Parent = stampRow, LayoutOrder = 2, Size = UDim2.fromOffset(0, 40), AutomaticSize = Enum.AutomaticSize.X, Text = "", FontFace = F.till, TextSize = 26, TextColor3 = C.tealLo, ZIndex = 3 })
		quote = Ui.text({
			Parent = body, LayoutOrder = nextOrder(), Size = UDim2.new(1, -D.candleW - 34, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			Text = "", TextSize = 19, TextColor3 = C.quote, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
		})
	end

	-- franchise neighbourhood and its house rule (phone: only the name until the slip is tapped)
	local hoodRow = Ui.text({
		Parent = body, LayoutOrder = nextOrder(), Size = UDim2.new(1, -D.candleW - 34, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false,
		Text = "", TextSize = if pocket then 14 else 18, TextColor3 = C.tealLo, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
	})

	-- style chart
	local chart = Ui.frame({ Name = "Chart", Parent = body, LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 3 }, { Ui.list(4) })
	local chartTitle = Ui.text({ Parent = chart, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, D.chartTitle + 4), Text = "", FontFace = F.print, TextSize = D.chartTitle, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
	local grid = Ui.frame({ Parent = chart, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, D.panelH), ZIndex = 3 })
	-- the lesson's stamp has a row of its own: across the heads it hid the haircut it is about
	local stampH = if pocket then 20 else 34
	local onHouse = Ui.frame({ Parent = chart, LayoutOrder = 3, Size = UDim2.new(1, 0, 0, stampH + 10), ZIndex = 3, Visible = false })
	local onHouseBox = Ui.frame({ Parent = onHouse, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, stampH), AutomaticSize = Enum.AutomaticSize.X, Rotation = -3, ZIndex = 9 }, {
		Ui.corner(4), Ui.stroke(3, C.teal), Ui.pad(10, 0),
	})
	Ui.text({ Parent = onHouseBox, Size = UDim2.fromOffset(0, stampH), AutomaticSize = Enum.AutomaticSize.X, Text = "TAKE YOUR TIME", FontFace = F.print, TextSize = if pocket then 14 else 24, TextColor3 = C.teal, ZIndex = 9 })

	-- brow chart: GOAL and NOW, side by side (phone: one above the other, or a slit would be two pixels wide)
	local browChart = Ui.frame({ Name = "Brows", Parent = body, LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false, ZIndex = 3 }, { Ui.list(4) })
	local browTitle = Ui.text({ Parent = browChart, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = "", FontFace = F.print, TextSize = D.chartTitle, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
	local browH = if pocket then 32 else 58
	local browGrid = Ui.frame({ Parent = browChart, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, if pocket then browH * 2 + 4 else browH), ZIndex = 3 })
	local browPanels = {}
	for i, text in { "GOAL", "NOW" } do
		local panel = Ui.frame({
			Parent = browGrid, Position = if pocket then UDim2.fromOffset(0, (i - 1) * (browH + 4)) else UDim2.new((i - 1) * 0.5, (i - 1) * 4, 0, 0),
			Size = if pocket then UDim2.new(1, 0, 0, browH) else UDim2.new(0.5, -4, 0, browH), BackgroundColor3 = C.white, ZIndex = 4,
		}, { Ui.corner(6), Ui.stroke(2) })
		Ui.text({
			Parent = panel, Position = UDim2.fromOffset(5, 2), Size = UDim2.fromOffset(60, D.mark + 4), Text = text, FontFace = F.marker, TextSize = D.mark,
			TextColor3 = if i == 1 then C.tealLo else C.stamp, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9,
		}, { Ui.outline(2, C.white) })
		browPanels[i] = panel
	end

	Ui.frame({ Parent = body, LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.ink, BackgroundTransparency = 0.6, ZIndex = 3 })
	local checklist = Ui.frame({ Parent = body, LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 3 }, { Ui.list(2) })

	-- phone: tap the slip to show the side views too
	local expanded = false
	local tap
	if pocket then
		tap = Ui.new("TextButton", { Name = "Expand", Parent = holder, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 20 })
	end

	-- thirst note: a glass sticky slapped over the right edge
	local thirst, thirstFace = Ui.note({
		Name = "Thirst", Parent = holder, AnchorPoint = Vector2.new(0, 0.5), Position = if pocket then UDim2.new(1, -8, 0, 92) else UDim2.new(1, -46, 0, 250),
		Size = if pocket then UDim2.fromOffset(120, 74) else UDim2.fromOffset(190, 108), color = C.glass, Rotation = 7, ZIndex = 12, tape = if pocket then 50 else 80,
	})
	thirst.Visible = false
	Ui.text({ Parent = thirstFace, Position = UDim2.fromOffset(0, if pocket then 6 else 12), Size = UDim2.new(1, 0, 0, if pocket then 30 else 46), Text = "WATER!", FontFace = F.marker, TextSize = if pocket then 26 else 40, ZIndex = 14 })
	Ui.text({ Parent = thirstFace, Position = UDim2.new(0, 0, 1, if pocket then -30 else -44), Size = UDim2.new(1, 0, 0, if pocket then 24 else 32), Text = "cooler behind you", TextSize = if pocket then 15 else 22, ZIndex = 14 })
	local thirstScale = Ui.scaleOf(thirst)
	local thirstOn = false

	-- tint used to dim the slip during the tutorial (opaque: nothing shows through)
	local tint = Ui.frame({ Name = "Dim", Parent = face, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.dim, BackgroundTransparency = 1, ZIndex = 30 }, { Ui.corner(4) })

	----------------------------------------------------------------------------------------------------
	local api = { holder = holder }
	local info, view, state = nil, nil, nil
	local refDots = { goal = {}, now = {} }
	local refState, refFor = nil, nil
	local rows = {}
	local wasDone = {}
	local lastScored = nil
	local lowSince = false
	local wobbleUntil, nextWobble = 0, 0

	local function hairColor(o)
		return o and o.look and o.look.hair or Color3.fromRGB(120, 80, 50)
	end

	local function showHood(o)
		local hood = Config.hoodFor(o.hood)
		hoodRow.Visible = hood ~= nil
		hoodRow.Text = if not hood then "" elseif pocket and not expanded then hood.name else Config.hoodLine(o.hood) :: string
	end

	local function styleOf(o)
		for _, s in o.services do
			if s.kind == "haircut" then
				return s.style
			end
		end
		return nil
	end

	local function buildPanels(n, skin)
		for _, c in grid:GetChildren() do
			c:Destroy()
		end
		local cols = if pocket then n else 2 -- phone, tapped open: four across, two rows of them ran under the TURN / SPIN keys
		local rowsN, panelH = n / cols, if cols == 4 then 62 else D.panelH
		grid.Size = UDim2.new(1, 0, 0, panelH * rowsN + (rowsN - 1) * 6)
		local panels = {}
		for i = 1, n do
			local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
			local side = n == 4 and i % 2 == 0
			local panel = Ui.frame({
				Parent = grid, Position = UDim2.new(col / cols, col * 4 / (cols - 1), 0, row * (panelH + 6)), Size = UDim2.new(1 / cols, -4, 0, panelH),
				BackgroundColor3 = C.white, ZIndex = 4,
			}, { Ui.corner(6), Ui.stroke(2) })
			local top = if pocket then D.mark + 3 else 6 -- a phone's panels are too narrow for GOAL / NOW beside the head
			local hs = panelH - top - (if pocket then 4 else 6)
			local head = Ui.frame({ Name = "Head", Parent = panel, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, top), Size = UDim2.fromOffset(hs * 0.92, hs), BackgroundColor3 = skin, ZIndex = 6 }, {
				Ui.corner(UDim.new(0.5, 0)), Ui.stroke(2),
			})
			if side then
				Ui.circle(panel, math.floor(hs * 0.2), skin, UDim2.new(0.5, hs * 0.46, 0, top + hs * 0.62), 2, 5) -- nose bump
				Ui.circle(panel, math.floor(hs * 0.2), skin, UDim2.new(0.5, -hs * 0.06, 0, top + hs * 0.5), 2, 7) -- ear
			else
				for _, sx in { -1, 1 } do
					Ui.circle(panel, math.floor(hs * 0.2), skin, UDim2.new(0.5, sx * hs * 0.46, 0, top + hs * 0.52), 2, 5)
				end
			end
			local labelText = if n == 4 then (if i == 1 then "GOAL" elseif i == 3 then "NOW" else "") else (if i == 1 then "GOAL" else "NOW")
			if labelText ~= "" then
				Ui.text({
					Parent = panel, Position = UDim2.fromOffset(5, if pocket then 0 else 2), Size = UDim2.fromOffset(60, D.mark + 4), Text = labelText, FontFace = F.marker,
					TextSize = D.mark, TextColor3 = if labelText == "GOAL" then C.tealLo else C.stamp, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9,
				})
			end
			panels[i] = { panel = panel, head = head, side = side, row = if n == 4 then math.ceil(i / 2) else i }
		end
		return panels
	end

	-- Both brows as the stylist faces them, bare cells in skin colour, one strip per row; `goal` marks what was cut elsewhere.
	local function drawBrows(panel, brow, o, goal)
		local old = panel:FindFirstChild("Pair")
		if old then
			old:Destroy()
		end
		local skin, hair = o.look and o.look.skin or Color3.fromRGB(245, 190, 150), hairColor(o):Lerp(Color3.new(), 0.25)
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
					local value, stray = brow[cell], goal ~= nil and not goal[cell]
					repeat
						col += 1
						cell = BrowCut.cell(side, col, row)
					until col > BrowCut.COLS or brow[cell] ~= value or (goal ~= nil and not goal[cell]) ~= stray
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

	local browSeen, browGoal = nil, nil -- what NOW shows, and {[cell] = true} asked for (two columns of slack each way)
	local function refreshBrows(st, o)
		local seen = BrowCut.encode(st.brow)
		if browGoal and seen ~= browSeen then
			browSeen = seen
			drawBrows(browPanels[2], st.brow, o, browGoal)
		end
	end
	local function buildBrows(st, o)
		browSeen, browGoal = nil, nil
		for _, s in o.services do
			if s.kind == "brows" then
				local goal, brow = BrowCut.target(s.slits), BrowCut.full()
				browGoal = {}
				for cell in goal do
					brow[cell] = 0
					local side, col, row = BrowCut.at(cell)
					for c = math.max(1, col - 2), math.min(BrowCut.COLS, col + 2) do
						browGoal[BrowCut.cell(side, c, row)] = true
					end
				end
				browTitle.Text = (if pocket then "" else "BROWS — ") .. BrowCut.describe(s)
				drawBrows(browPanels[1], brow, o, nil)
				refreshBrows(st or { brow = BrowCut.full() }, o)
			end
		end
		browChart.Visible = browGoal ~= nil
	end

	local function buildReference(st, o)
		buildBrows(st, o)
		refDots = { goal = {}, now = {} }
		refState = nil
		refFor = st
		local style = styleOf(o)
		chart.Visible = style ~= nil and st ~= nil and st.head ~= nil
		if not chart.Visible then
			return
		end
		chartTitle.Text = "CUT — " .. string.upper(Orders.STYLES[style] or style)
		local skin = o.look and o.look.skin or Color3.fromRGB(245, 190, 150)
		local hair = hairColor(o)
		local panels = buildPanels(if pocket and not expanded then 2 else 4, skin)
		local head = st.head
		local minV, maxV = Vector3.one * 1e9, Vector3.one * -1e9
		for _, v in st.scalp do
			local p = head.positions[v]
			minV, maxV = minV:Min(p), maxV:Max(p)
		end
		local size = maxV - minV
		local step = math.max(1, math.floor(#st.scalp / (Quality.get("refDots") or 160)))
		local round = Quality.get("refCorners") ~= false
		for c = 1, #st.scalp, step do
			local v = st.scalp[c]
			local p, n = head.positions[v], head.normals[v]
			local target = Orders.hairTarget(style, p, n)
			for _, pnl in panels do
				local visible = if pnl.side then n.X > -0.15 else n.Z < 0.15
				if visible then
					local u = if pnl.side then (maxV.Z - p.Z) / math.max(size.Z, 1e-3) else (p.X - minV.X) / math.max(size.X, 1e-3)
					local y = 1 - (p.Y - minV.Y) / math.max(size.Y, 1e-3)
					local key = if pnl.row == 1 then "goal" else "now"
					local len = if key == "goal" then target else (st.hair[c] or 1)
					local s = (3 + len * 6) * D.dot
					local d = Ui.frame({
						Parent = pnl.head, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.1 + u * 0.8, 0.03 + y * 0.6),
						Size = UDim2.fromOffset(s, s), BackgroundColor3 = skin:Lerp(hair, math.clamp(len * 1.6, 0, 1)), ZIndex = 7,
					}, { if round then Ui.corner(UDim.new(0.5, 0)) else nil :: any })
					table.insert(refDots[key], { frame = d, cell = c, target = target })
				end
			end
		end
		refState = st
	end

	local function refreshNow()
		if not refState or not info then
			return
		end
		local o = info.order
		local skin = o.look and o.look.skin or Color3.fromRGB(245, 190, 150)
		local hair = hairColor(o)
		for _, d in refDots.now do
			local len = refState.hair[d.cell] or 1
			local s = (3 + len * 6) * D.dot
			d.frame.Size = UDim2.fromOffset(s, s)
			local good = math.abs(len - d.target) < 0.12
			d.frame.BackgroundColor3 = if good then skin:Lerp(hair, math.clamp(len * 1.6, 0, 1)) else C.sore:Lerp(C.stamp, 0.4)
		end
	end

	local function row(i)
		local r = rows[i]
		if r then
			return r
		end
		local f = Ui.frame({ Parent = checklist, LayoutOrder = i, Size = UDim2.new(1, 0, 0, D.row), ZIndex = 3 })
		local box = Ui.frame({ Parent = f, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(D.box, D.box), BackgroundColor3 = C.white, ZIndex = 4 }, {
			Ui.corner(4), Ui.stroke(2),
		})
		local tick = Ui.glyph(box, "tick", D.box + 6, C.tealLo, UDim2.new(0.55, 0, 0.4, 0), 6)
		local tickScale = Ui.scaleOf(tick)
		tick.Visible = false
		local label = Ui.text({
			Parent = f, Position = UDim2.fromOffset(D.box + 8, 0), Size = UDim2.new(1, -(D.box + 8 + D.combW + 6), 1, 0), Text = "", TextSize = D.label,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4,
		})
		local strike = Ui.frame({ Parent = label, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.55), Size = UDim2.fromOffset(0, 2), BackgroundColor3 = C.ink, ZIndex = 5 })
		local comb = Ui.comb(f, D.teeth, D.combW, D.combH, UDim2.new(1, 0, 0.5, 0), Vector2.new(1, 0.5), 4)
		r = { frame = f, box = box, tick = tick, tickScale = tickScale, label = label, strike = strike, comb = comb }
		rows[i] = r
		return r
	end

	local function setChecklist(steps, animate)
		local doneCount = 0
		for i, s in steps do
			local r = row(i)
			r.frame.Visible = true
			r.label.Text = if pocket then string.gsub(string.gsub(string.gsub(s.label, "Lipstick: ", "Lips "), "Eyeshadow: ", "Shadow "), "Brow Slit", "Slit") else s.label -- the shade is the part that matters
			local done = s.score >= 80
			r.comb.set(s.score, animate)
			if done then
				doneCount += 1
			end
			if done ~= (wasDone[i] or false) then
				r.tick.Visible = done
				r.label.TextColor3 = if done then C.muted else C.ink
				local fullW = r.label.TextBounds.X
				if done and animate then
					r.tickScale.Scale = 0
					Ui.tw(r.tickScale, 0.25, { Scale = 1 }, Ui.BACK)
					r.strike.Size = UDim2.fromOffset(0, 2)
					Ui.tw(r.strike, 0.2, { Size = UDim2.fromOffset(fullW, 2) }, Ui.LIN)
					r.comb.flash()
					task.delay(0.15, function()
						r.comb.set(s.score)
					end)
					Ui.sfx("ding", 0.35, ({ 1.0, 1.12, 1.25 })[math.min(doneCount, 3)])
				else
					r.tickScale.Scale = 1
					r.strike.Size = UDim2.fromOffset(if done then fullW else 0, 2)
				end
			end
			wasDone[i] = done
		end
		for i = #steps + 1, #rows do
			rows[i].frame.Visible = false
			wasDone[i] = nil
		end
	end

	local function fill(newInfo, newView)
		local o = newInfo.order
		local served = newInfo.served or 0
		number.Text = string.format("No.%04d · CHAIR %d", served, newInfo.chair or 1)
		nameLabel.Text = if pocket then Ui.short(o.name or "Customer") else (o.name or "Customer")
		if stampLabel then
			stampLabel.Text = string.upper(o.personality or "")
			price.Text = Ui.money(o.price or 0)
			quote.Text = "“" .. (o.line or "") .. "”"
			quote.Visible = #o.services + (if BrowCut.slitsOf(o) then 2 else 0) < 6 -- the brow chart is two rows high; with the house rule, the longest order ran into the key hints; they say it aloud anyway
		end
		showHood(o)
		onHouse.Visible = o.tutorial == true
		wasDone = {}
		for _, r in rows do
			r.frame.Visible = false
			r.tick.Visible = false -- last customer's tick stayed on the new order
			r.strike.Size = UDim2.fromOffset(0, 2)
			r.label.TextColor3 = C.ink
		end
		local steps = {}
		for _, s in o.services do
			table.insert(steps, { label = s.label, score = 0 })
		end
		setChecklist(steps, false)
		buildReference(newView and newView.state, o)
		candle.set(1, true)
		thirstOn = false
		thirst.Visible = false
		lowSince = false
	end

	-- Drops from above, rotation -10 to -1.5, then the clip pops.
	local function dropIn()
		holder.Visible = true
		holder.Position = REST - UDim2.fromOffset(0, 700)
		holder.Rotation = -10
		Ui.tw(holder, 0.5, { Position = REST, Rotation = BASE_ROT }, Ui.BACK)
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
		Ui.tw(holder, 0.3, { Position = REST - UDim2.fromOffset(0, 700), Rotation = -12 }, Ui.QUAD, Ui.IN)
		Ui.sfx("whoosh", 0.3)
		task.delay(0.3, function()
			if token == flying then
				after()
			end
		end)
	end

	-- newInfo = {order, seed, chair, served} or nil
	function api.set(newInfo, newView)
		local same = newInfo and info and newInfo.seed == info.seed and newInfo.chair == info.chair
		local wasShown = info ~= nil
		info, view = newInfo, newView
		state = newView and newView.state
		if same and newInfo then
			-- same visit re-sent: refresh in place
			nameLabel.Text = if pocket then Ui.short(newInfo.order.name) else newInfo.order.name
			if refFor ~= state then
				buildReference(state, newInfo.order)
			end
			return
		end
		if not newInfo then
			if wasShown then
				flyOut(function()
					holder.Visible = false
				end)
			end
			return
		end
		if wasShown then
			flyOut(function()
				fill(newInfo, newView)
				dropIn()
			end)
		else
			flying += 1
			fill(newInfo, newView)
			dropIn()
		end
	end

	-- the performance tier sets the dot count; rebuild when it changes
	local qconn = Quality.changed:Connect(function()
		if info and state then
			buildReference(state, info.order)
		end
	end)
	holder.Destroying:Connect(function()
		qconn:Disconnect()
	end)

	if pocket then
		-- a 3-service ticket ran down over the touch TURN / SPIN row (bottom ~110): shrink it to fit above (playtest r1)
		local fit = Ui.scaleOf(holder)
		local area = parent :: GuiObject
		local function refit()
			local k = holder.AbsoluteSize.X / fit.Scale / holder.Size.X.Offset
			local natural = holder.AbsoluteSize.Y / fit.Scale
			local room = area.AbsoluteSize.Y - (topY + 118) * k -- from where it rests: it is measured while still sliding in
			if natural > 0 then
				fit.Scale = math.clamp(room / natural, 0.57, 1)
			end
		end
		holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
		area:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	end

	if tap then
		tap.Activated:Connect(function()
			expanded = not expanded
			holder.Size = UDim2.fromOffset(if expanded then 290 else D.w, 0)
			if info then
				showHood(info.order)
			end
			if info and state then
				buildReference(state, info.order)
			end
		end)
	end

	-- every 0.4 s: steps, patience, thirst; every frame: wobble
	function api.tick(ctx, sense: boolean)
		if not info or ctx.order ~= info.order then
			return
		end
		local v = ctx.view
		if v and v.state then
			local ok, result = pcall(Orders.score, v.state, ctx.order, ctx.waited or 0)
			if ok and result then
				setChecklist(result.steps, lastScored == info.order)
				lastScored = info.order
			end
			if refFor ~= v.state then
				buildReference(v.state, ctx.order)
			end
			refreshNow()
			refreshBrows(v.state, ctx.order)
			local wantThirst = ctx.order.thirsty == true and not v.state.watered
			if wantThirst ~= thirstOn then
				thirstOn = wantThirst
				if wantThirst then
					thirst.Visible = true
					thirst.Rotation = 20
					thirstScale.Scale = 1.6
					Ui.tw(thirst, 0.22, { Rotation = 7 }, Ui.BACK)
					Ui.tw(thirstScale, 0.22, { Scale = 1 }, Ui.BACK)
					Ui.sfx("towel", 0.5, 1.4)
				else
					Ui.tw(thirst, 0.3, { Rotation = 37 }, Ui.QUAD, Ui.IN)
					Ui.tw(thirstScale, 0.3, { Scale = 0.2 }, Ui.QUAD, Ui.IN)
					task.delay(0.3, function()
						if not thirstOn then
							thirst.Visible = false
						end
					end)
				end
			end
		end
		local frac = math.clamp(ctx.patience or 1, 0, 1)
		candle.set(frac)
		if frac < 0.3 and not lowSince then
			lowSince = true
			Ui.sfx("grumble", 0.6)
		elseif frac >= 0.35 then
			lowSince = false
		end
		patienceWord.Visible = not pocket and sense
	end

	function api.frame(t: number)
		if not holder.Visible or not info then
			return
		end
		if candle.frac < 0.3 then
			if t >= nextWobble then
				nextWobble = t + 3
				wobbleUntil = t + 0.4
			end
			holder.Rotation = if t < wobbleUntil then BASE_ROT + 1.2 * math.sin(t * 4 * 2 * math.pi) else BASE_ROT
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

	function api.dim(on: boolean)
		tint.BackgroundTransparency = if on then 0.45 else 1
	end

	return api
end

return Slip
