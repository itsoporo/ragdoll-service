-- MetaUI: the "Salon Life" book (regulars, collection, goals + streak, leaderboards, cosmetics shop), visit
-- notes, and the cosmetics themselves (glove colour/pattern/nails via vertex colours, a ring that follows the
-- ring-finger bones, tool skins). Plain and self-contained so a redesign can restyle it; logic stays server-side.
-- MetaUI.init({hands = {right = hand, left = hand}}) after Hands.new and Tools.buildStations.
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
local Ui = require(script.Parent:WaitForChild("Ui"))
local INK, PAPER, ACCENT, MUTED, GOLD = Ui.C.ink, Ui.C.paper, Ui.C.glove, Ui.C.muted, Ui.C.starInk

local state = { meta = nil, cash = 0, served = 0, tab = "goals", board = "global" }
local req -- MetaRequest RemoteFunction
local gui, panel, content, notes, launch
local tabButtons = {}
local hands = {}

local function rgb(t)
	return if t then C(t[1], t[2], t[3]) else nil
end

local function call(kind: string, arg)
	if not req then
		return nil, "Not connected yet"
	end
	local ok, a, b = pcall(req.InvokeServer, req, kind, arg)
	if not ok then
		return nil, "Couldn't reach the salon"
	end
	return a, b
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
	return make(if button then "TextButton" else "TextLabel", props)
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
local function row(label: string, right: string?, onClick, swatch: Color3?, rightColor: Color3?)
	local f = make("Frame", { Parent = content, BackgroundColor3 = Ui.C.white, Size = UDim2.new(1, -6, 0, 44), LayoutOrder = nextOrder() }, { corner(4), Ui.stroke(2) })
	local x = 10
	if swatch then
		make("Frame", { Parent = f, BackgroundColor3 = swatch, Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(10, 10) }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(2) })
		x = 42
	end
	text({ Parent = f, Text = label, Size = UDim2.new(1, -x - 130, 1, 0), Position = UDim2.fromOffset(x, 0), TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, TextScaled = false })
	if right and onClick then
		Ui.key({ Parent = f, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, -1), Size = UDim2.fromOffset(118, 38), text = right, textSize = 15, onClick = onClick })
	elseif right then
		text({
			Parent = f, Text = right, Size = UDim2.new(0, 120, 1, 0), Position = UDim2.new(1, -128, 0, 0), FontFace = Ui.F.till,
			TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = rightColor or INK, TextSize = 17,
		})
	end
	return f
end

local function note(s: string, color: Color3?)
	if not notes then
		return
	end
	-- visit notes are sticky notes (information is paper)
	local l = text({
		Parent = notes, Text = s, TextColor3 = color or INK, BackgroundTransparency = 0, BackgroundColor3 = Ui.C.note,
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder(),
	})
	corner(3).Parent = l
	make("UIPadding", { Parent = l, PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) })
	Ui.stroke(2.5).Parent = l
	task.delay(math.max(6, Reading.seconds(s)), function() -- (they come several at a time)
		l:Destroy()
	end)
end

local function hearts(n: number): string
	return string.rep("♥", n) .. string.rep("♡", MC.HEARTS_MAX - n)
end

local function clock(seconds: number): string
	return string.format("%dh %02dm", seconds // 3600, (seconds % 3600) // 60)
end

----------------------------------------------------------------------------------------------------
-- Tabs
local render = {}

function render.goals(m)
	local now = os.time()
	local day = MC.dayOf(now)
	heading("Daily goals  (new in " .. clock(86400 - now % 86400) .. ")")
	for _, g in m.daily.goals do
		row(MC.goalText(g) .. "  " .. g.c .. "/" .. g.n, if g.done then "Done!" else "$" .. g.r, nil, nil, if g.done then GOLD else nil)
	end
	local s = MC.streakNow(m, day)
	line(string.format("Streak: %d day%s (best %d). Finish all daily goals each day to keep it; +$%d per streak day.",
		s, if s == 1 then "" else "s", m.streak.best, MC.STREAK_BONUS), MUTED)
	heading("Weekly goals  (reset Monday)")
	for _, g in m.weekly.goals do
		row(MC.goalText(g) .. "  " .. g.c .. "/" .. g.n, if g.done then "Done!" else "$" .. g.r, nil, nil, if g.done then GOLD else nil)
	end
end

function render.regulars(m)
	heading("Regulars remember you")
	for _, r in MC.REGULARS do
		local rec = m.regs[r.id]
		if rec then
			local status = "Visits: " .. rec.visits
			if rec.slaps > 0 then
				status ..= "  |  Holds a grudge: you slapped them"
			elseif rec.walked then
				status ..= "  |  Waited too long last time"
			elseif rec.stars > 0 and rec.stars <= 2 then
				status ..= "  |  Wants their haircut fixed"
			elseif rec.hearts >= MC.BEST_FRIEND then
				status ..= "  |  Best friends"
			end
			status ..= "  |  Story " .. rec.beat .. "/" .. #r.beats
			row(r.name, hearts(rec.hearts), nil, rgb(r.look.shirt), C(220, 60, 100))
			line(status, MUTED)
		elseif state.served >= r.minServed then
			row("???  Not met yet", nil)
		else
			row("???  Shows up after " .. r.minServed .. " customers", nil)
		end
	end
	for _, g in m.grudges or {} do
		row(tostring(g.name), "Helmet on", nil, nil, C(200, 60, 60))
		line("You slapped them. They come back armoured until a gentle 4+ star visit.", MUTED)
	end
end

-- Cover wall: a finale's before and after, photographed again from the saved numbers (once per session, off to the side
-- where no chair stands) and printed as a GLOSSIP spread.
local STUDIO = 40 -- a "chair" 800 studs away
local shots = {} -- [regular id] = {of = cover, before = {model}, after = ...}; false while developing

local function develop(reg, cover)
	local CustomerView = require(script.Parent:WaitForChild("CustomerView"))
	local Cover = require(script.Parent:WaitForChild("HudCover"))
	local State = require(Shared:WaitForChild("CustomerState"))
	local head = require(Shared:WaitForChild("MeshData")).decode(require(Shared:WaitForChild("meshes"):WaitForChild("HeadData")))
	local out = { of = cover }
	for _, which in { "before", "after" } do
		local order = { name = reg.name, look = MC.look(reg), personality = reg.personality, services = { { kind = "haircut", style = cover.style } } }
		local s = State.new(head, order, MC.lookSeed(reg))
		s.hair = MC.decodeHair(cover[which], #s.scalp) or s.hair
		if which == "after" and cover.lips then
			for _, cell in s.zones.lips do
				s.makeup.lips[cell] = 1
			end
		end
		local ok, view = pcall(CustomerView.new, STUDIO, { order = order, seed = MC.lookSeed(reg), state = State.snapshot(s) })
		if ok and view then
			view:express(if which == "after" then "happy" else "idle", 60)
			for _ = 1, 40 do -- hair grows in and the face settles
				view:_frame(1 / 30, 4, false)
				task.wait()
			end
			out[which] = { model = Cover.snapshot(view.model) }
			view:destroy()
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
			if got == nil or (got and (got.of.after ~= cover.after or got.of.before ~= cover.before)) then
				shots[reg.id] = false
				task.spawn(function()
					local ok, res = pcall(develop, reg, cover)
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
			text({ Parent = card, Text = "GLOSSIP", FontFace = Ui.F.mast, TextSize = H * 0.215, TextColor3 = PAPER, Position = UDim2.fromOffset(16, 6), Size = UDim2.new(0.42, -16, 0, H * 0.21), TextWrapped = false })
			text({ Parent = card, Text = if reg.finale then select(2, MC.finaleText(reg, cover.stars)) else reg.name, FontFace = Ui.F.print, TextSize = H * 0.1, TextColor3 = PAPER, Position = UDim2.fromOffset(18, H * 0.26), Size = UDim2.new(0.42, -20, 0, H * 0.4), TextYAlignment = Enum.TextYAlignment.Top })
			text({ Parent = card, Text = string.rep("★", cover.stars) .. "\n" .. Orders.STYLES[cover.style] .. (if cover.lips then " and war paint" else ""), TextSize = math.max(H * 0.07, 14), TextColor3 = PAPER, Position = UDim2.new(0, 18, 1, -H * 0.23), Size = UDim2.new(0.42, -20, 0, H * 0.19) })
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
		line("Empty frames. Follow a regular's story to the big day and the cover hangs here.", MUTED)
	end
end

function render.book(m)
	coverWall(m)
	for _, page in MC.BOOK do
		local got, gold = MC.bookCount(m, page, 1), MC.bookCount(m, page, 2)
		heading(string.format("%s  %d/%d  (gold %d)", page.name, got, #page.entries, gold))
		local grid = make("Frame", { Parent = content, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder() })
		make("UIGridLayout", { Parent = grid, CellSize = UDim2.new(0.5, -4, 0, 24), CellPadding = UDim2.fromOffset(6, 4), SortOrder = Enum.SortOrder.LayoutOrder })
		for i, e in page.entries do
			local lv = m.book[e.id] or 0
			local name = if lv == 0 and page.id == "regulars" then "???" else e.name
			text({ Parent = grid, LayoutOrder = i, TextSize = 17, TextColor3 = if lv == 2 then GOLD elseif lv == 1 then INK else MUTED,
				Text = (if lv == 2 then "★ " elseif lv == 1 then "✓ " else "·  ") .. name })
		end
		local function reward(r, level, label)
			local it = MC.ITEM_BY_ID[r.item]
			line(string.format("%s %s: $%d + %s", if m.paid[page.id .. level] then "✓" else "→", label, r.cash, it and it.name or r.item),
				if m.paid[page.id .. level] then GOLD else MUTED)
		end
		reward(page.reward, 1, "Complete the page")
		reward(page.goldReward, 2, "All gold (" .. page.gold .. ")")
	end
end

local boardToken = 0
function render.boards()
	local bar = make("Frame", { Parent = content, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 46), LayoutOrder = nextOrder() })
	make("UIListLayout", { Parent = bar, FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) })
	for _, b in { { "global", "All time" }, { "week", "This week" }, { "friends", "Friends" } } do
		local k = Ui.key({ Parent = bar, Size = UDim2.fromOffset(170, 40), text = string.upper(b[2]), textSize = 15, variant = if state.board == b[1] then "paper" else "glove",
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
		local list, err = call("board", kind)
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
				row(string.format("%d.  %s%s", i, tostring(e.name), if me then "  (you)" else ""), "★ " .. tostring(e.value), nil, nil, if me then GOLD else nil)
			end
		end
	end)
end

function render.style(m)
	line("Cash: $" .. state.cash .. "   (the same cash as in your till)", MUTED)
	for _, slot in MC.SLOTS do
		heading(MC.SLOT_LABEL[slot])
		for _, it in MC.ITEMS do
			if it.slot == slot then
				local owned, worn = MC.owns(m, it.id), m.equip[slot] == it.id
				local label = if worn then "Wearing" elseif owned then "Wear" elseif it.book then "Book reward" else "$" .. it.price
				local swatch = rgb(it.rgb) or rgb(it.base) or rgb(it.gem) or rgb(it.band) or rgb(it.b)
				row(it.name, label, if worn or (it.book and not owned) then nil else function()
					task.spawn(function()
						local ok, msg = call(if owned then "equip" else "buy", it.id)
						note(tostring(msg or (if ok then "Done!" else "Can't do that yet")), if ok then INK else C(200, 60, 60))
						if ok then
							MetaUI.fetch()
						end
					end)
				end, swatch)
			end
		end
	end
end

function MetaUI.refresh()
	if not content or not panel.Visible then
		return
	end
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
end

----------------------------------------------------------------------------------------------------
-- Cosmetics on the local hands
local TIPS = { Vector3.new(-0.53, -0.06, -0.58), Vector3.new(-0.2435, 0.02, -0.9187), Vector3.new(0, 0.02, -0.98), Vector3.new(0.2411, 0.02, -0.8888) }
local RAINBOW = { C(255, 90, 90), C(255, 190, 60), C(80, 200, 255), C(170, 110, 255) }
local appliedKey = MC.equipString(MC.new()) -- defaults: the mesh already has them
local ring = { parts = {} } -- parts[hand] = {band, gem?, item = ring item}

local function hash(i: number): number
	return (i * 2654435761) % 1000 / 1000
end

local function patternColor(pattern, base: Color3, p: Vector3, i: number, finger: number?): Color3
	local kind = pattern.kind
	local accent = rgb(pattern.accent) or C(255, 255, 255)
	if kind == "stripes" then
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

local function applyGlove(h, equip)
	local glove, pattern, nails = MC.ITEM_BY_ID[equip.glove], MC.ITEM_BY_ID[equip.pattern], MC.ITEM_BY_ID[equip.nails]
	local base = rgb(pattern.base) or rgb(glove.rgb) or C(154, 123, 255)
	local mesh = h.mesh
	if mesh and mesh.mesh and mesh.decoded and mesh.decoded.tags and mesh.colorId then
		local d, em = mesh.decoded, mesh.mesh
		local tips = TIPS
		if h.left then
			tips = {}
			for k, t in TIPS do
				tips[k] = Vector3.new(-t.X, t.Y, t.Z)
			end
		end
		pcall(function()
			for i, tag in d.tags do
				local cid = mesh.colorId[i]
				if tag == "glove" and cid then
					local p, n = d.positions[i], d.normals[i]
					local nearest, dist = nil, math.huge
					for k, t in tips do
						local dd = (p - t).Magnitude
						if dd < dist then
							nearest, dist = k, dd
						end
					end
					local col = patternColor(pattern, base, p, i, if dist < 0.42 then nearest else nil)
					if nails.price ~= 0 or nails.book then
						if dist < 0.1 and n.Y > -0.2 then
							col = if nails.rainbow then RAINBOW[nearest] elseif nails.sparkle and hash(i) < 0.3 then C(255, 255, 255) else rgb(nails.rgb)
						end
					end
					em:SetColor(cid, col)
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

local function part(props)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in props do
		p[k] = v
	end
	return p
end

-- One hand's ring (local or a co-op partner's); ps.item = the ring item it shows.
local function setRing(h, equip)
	for _, p in ipairs(ring.parts[h] or {}) do
		p:Destroy()
	end
	ring.parts[h] = nil
	local it = MC.ITEM_BY_ID[equip.ring]
	if not (it and it.band) then
		return
	end
	local parent = h.model or workspace
	local band = part({ Name = "MetaRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.06, 0.21, 0.21), Color = rgb(it.band), Material = Enum.Material.Metal, Parent = parent })
	local ps: { any } = { band }
	if it.gem then
		table.insert(ps, part({ Name = "MetaGem", Shape = Enum.PartType.Ball, Size = Vector3.one * it.gemSize, Color = rgb(it.gem),
			Material = if it.glass then Enum.Material.Glass else Enum.Material.SmoothPlastic, Reflectance = if it.glass then 0.4 else 0, Parent = parent }))
	end
	ps.item = it
	ring.parts[h] = ps
end

local function applyRing(equip)
	for _, h in hands do
		setRing(h, equip)
	end
end

local function updateRing()
	if not next(ring.parts) then
		return
	end
	local list, cfs = {}, {}
	for h, ps in ring.parts do
		local it = ps.item
		if not (h.model and h.model.Parent) then
			ring.parts[h] = nil -- a partner's hands were removed (the parts went with the model)
			continue
		end
		local bones = h.mesh and h.mesh.bones
		local b1, b2 = bones and bones.Ring1, bones and bones.Ring2
		if b1 and b2 then
			local cf1 = b1.TransformedWorldCFrame
			local axis = b2.TransformedWorldCFrame.Position - cf1.Position
			if axis.Magnitude > 1e-3 then
				local cf = CFrame.lookAlong(cf1.Position + axis * 0.45, axis.Unit, cf1.UpVector)
				table.insert(list, ps[1])
				table.insert(cfs, cf * CFrame.Angles(0, math.pi / 2, 0)) -- cylinder axis (X) along the finger
				if ps[2] then
					table.insert(list, ps[2])
					table.insert(cfs, cf * CFrame.new(0, 0.1 + it.gemSize * 0.3, 0))
					if it.mood then
						ps[2].Color = Color3.fromHSV((os.clock() * 0.15) % 1, 0.55, 1)
					end
				end
			end
		end
	end
	if #list > 0 then
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Tool skins: recolour station and held tool models by luminance onto the skin's dark->light ramp.
local SKIP_MATERIAL = { [Enum.Material.Neon] = true, [Enum.Material.Glass] = true, [Enum.Material.ForceField] = true }
local function skinModel(model: Instance, equip)
	local skin = MC.ITEM_BY_ID[equip.tool]
	local locked = model:FindFirstChild("LockTag") ~= nil
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "Pivot" and p.Name ~= "Plug" and not string.find(p.Name, "^guard") then -- clipper guards and what the vacuum caught keep their colours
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

local function applyCosmetics()
	local m = state.meta
	if not m then
		return
	end
	local key = MC.equipString(m)
	if key == appliedKey then
		return
	end
	local old = appliedKey
	appliedKey = key
	local function slot(s)
		return string.split(old, ",")[table.find(MC.SLOTS, s)] ~= m.equip[s]
	end
	if slot("glove") or slot("pattern") or slot("nails") then
		for _, h in hands do
			applyGlove(h, m.equip)
		end
	end
	if slot("ring") then
		applyRing(m.equip)
	end
	if slot("tool") then
		skinAll(m.equip)
	end
end

-- Co-op: partners' glove, pattern, nails and ring from their MetaEquip attribute (Meta.luau sets it).
-- shortcut: tool skins stay local-only (partners' held tools keep the classic look); add if players ask.
local function remoteCosmetics(Hands)
	for _, h in Hands.remoteList() do
		local p = h.userId and Players:GetPlayerByUserId(h.userId)
		local key = p and p:GetAttribute("MetaEquip")
		if type(key) == "string" and key ~= h.metaKey then
			h.metaKey = key
			local ids, equip = string.split(key, ","), {}
			for i, s in MC.SLOTS do
				local it = MC.ITEM_BY_ID[ids[i] or ""]
				equip[s] = if it and it.slot == s then ids[i] else MC.DEFAULT_EQUIP[s] -- attribute is untrusted text
			end
			applyGlove(h, equip)
			setRing(h, equip)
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
			note(string.format("%s  %s  (%s%d)", tostring(r.name), hearts(math.clamp(tonumber(r.hearts) or 0, 0, MC.HEARTS_MAX)), if d >= 0 then "+" else "", d), C(200, 60, 120))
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
		note("Regular: " .. reg.name .. "  " .. hearts(rec.hearts), C(200, 60, 120))
	end
end

local function build()
	gui = make("ScreenGui", {
		Name = "MetaUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 4,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, Parent = player:WaitForChild("PlayerGui"),
	})
	-- same two layouts as the HUD: Counter (1920x1080 design px) and Pocket (phone, 844x390 pt)
	local uiScale = make("UIScale", { Parent = gui })
	local UserInputService = game:GetService("UserInputService")
	local closeKey
	local function layout()
		local vp = workspace.CurrentCamera.ViewportSize
		local pocket = UserInputService.PreferredInput == Enum.PreferredInput.Touch or vp.Y < 500
		uiScale.Scale = if pocket then math.clamp(vp.Y / 390, 1, 1.5) else math.clamp(vp.Y / 1080, 0.75, 1.3)
		-- the book stands left of the HUD's shop and settings
		launch.Position = if pocket then UDim2.new(1, -116, 0, 6) else UDim2.new(1, -188, 0, 70)
		launch.Size = if pocket then UDim2.fromOffset(50, 50) else UDim2.fromOffset(66, 66)
		-- 820x640 ran off every edge of a phone, close key included: fit the screen and let the page scroll
		local room = vp / uiScale.Scale
		panel.Size = UDim2.fromOffset(math.min(820, room.X - 90), math.min(640, room.Y - 34))
		for _, k in tabButtons do
			k.button.Size = UDim2.fromOffset(math.min(146, (panel.Size.X.Offset - 52 - 32) / 5), 48)
			k.label.TextSize = if pocket then 12 else 16
		end
		-- on a phone the panel fills the height: the key goes inside the corner, not over the screen edge
		closeKey.button.Position = if pocket then UDim2.new(1, -34, 0, 30) else UDim2.new(1, -6, 0, 6)
		notes.Position = if pocket then UDim2.new(1, -8, 0, 120) else UDim2.new(1, -340, 0, 170) -- left of the tools, under the chair rail
	end

	launch = Art.button({ Name = "BookKey", Parent = gui, AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(66, 66), art = "book", text = "BOOK" }).button

	notes = make("Frame", { Parent = gui, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -36, 0, 310), Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y })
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
	text({ Parent = face, Text = "SALON LIFE", FontFace = Ui.F.print, TextSize = 34, Position = UDim2.fromOffset(26, 14), Size = UDim2.new(1, -110, 0, 42) })
	make("Frame", { Parent = face, BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.fromOffset(26, 58), Size = UDim2.new(1, -52, 0, 3) })
	local close = Ui.key({ Parent = face, Size = UDim2.fromOffset(56, 56), round = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), ZIndex = 30 })
	Ui.glyph(close.face, "cross", 22, INK, nil, 36)
	closeKey = close

	local tabs = make("Frame", { Parent = face, BackgroundTransparency = 1, Position = UDim2.fromOffset(26, 72), Size = UDim2.new(1, -52, 0, 52) })
	make("UIListLayout", { Parent = tabs, FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
	for i, t in { { "goals", "GOALS" }, { "regulars", "REGULARS" }, { "book", "BOOK" }, { "boards", "BOARDS" }, { "style", "STYLE" } } do
		local k = Ui.key({ Parent = tabs, Size = UDim2.fromOffset(146, 48), text = t[2], textSize = 15, onClick = function()
			state.tab = t[1]
			MetaUI.refresh()
		end })
		k.button.LayoutOrder = i
		tabButtons[t[1]] = k
	end

	content = make("ScrollingFrame", { Parent = face, BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(26, 134), Size = UDim2.new(1, -40, 1, -150),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = INK })
	make("UIListLayout", { Parent = content, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
	make("UIPadding", { Parent = content, PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8) })

	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		backdrop.Visible = panel.Visible
		gui.DisplayOrder = if panel.Visible then 7 else 4 -- over the touch buttons while open, under the tool wheel otherwise
	end)
	layout()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)

	local rest = holder.Position
	launch.Activated:Connect(function()
		panel.Visible = not panel.Visible
		if panel.Visible then
			-- rises from below like the catalogue
			holder.Position = rest + UDim2.fromOffset(0, 700)
			Ui.tw(holder, 0.4, { Position = rest }, Ui.BACK)
			Ui.sfx("whoosh", 0.5, 0.8)
			MetaUI.fetch()
			MetaUI.refresh()
		end
	end)
	close.button.Activated:Connect(function()
		panel.Visible = false
	end)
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
	for _, h in (opts.hands or {}) do
		table.insert(hands, h)
	end
	build()
	RunService:BindToRenderStep("MetaCosmetics", Enum.RenderPriority.Camera.Value + 2, updateRing) -- after SalonClient poses the bones
	task.spawn(function()
		local Hands = require(script.Parent:WaitForChild("Hands"))
		while true do
			pcall(remoteCosmetics, Hands)
			task.wait(1)
		end
	end)

	local net = Net.get()
	net.Shop.OnClientEvent:Connect(function(kind, a, b)
		if kind == "profile" and type(a) == "table" then
			state.cash = tonumber(a.cash) or state.cash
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
