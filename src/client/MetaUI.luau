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

local MetaUI = {}

local player = Players.LocalPlayer
local C = Color3.fromRGB
local INK, PAPER, ACCENT, MUTED, GOLD = C(60, 40, 70), C(255, 248, 236), C(120, 200, 190), C(150, 135, 150), C(230, 170, 30)
local FONT = Enum.Font.FredokaOne

local state = { meta = nil, cash = 0, served = 0, tab = "goals", board = "global" }
local req -- MetaRequest RemoteFunction
local gui, panel, content, notes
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
	props.Font = FONT
	props.TextColor3 = props.TextColor3 or INK
	props.TextSize = props.TextSize or 16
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
	text({ Parent = content, Text = s, TextSize = 19, Size = UDim2.new(1, 0, 0, 26), LayoutOrder = nextOrder() })
end

local function line(s: string, color: Color3?)
	return text({ Parent = content, Text = s, TextColor3 = color, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder() })
end

-- Row: label on the left, optional button (or right-hand label) on the right, optional colour swatch.
local function row(label: string, right: string?, onClick, swatch: Color3?, rightColor: Color3?)
	local f = make("Frame", { Parent = content, BackgroundColor3 = C(255, 255, 255), Size = UDim2.new(1, 0, 0, 34), LayoutOrder = nextOrder() }, { corner(8) })
	local x = 8
	if swatch then
		make("Frame", { Parent = f, BackgroundColor3 = swatch, Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(8, 7) }, { corner(10) })
		x = 34
	end
	text({ Parent = f, Text = label, Size = UDim2.new(1, -x - 120, 1, 0), Position = UDim2.fromOffset(x, 0), TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, TextScaled = false })
	if right then
		local b = text({
			Parent = f, Text = right, Activatable = onClick ~= nil, Size = UDim2.new(0, 108, 1, -8), Position = UDim2.new(1, -112, 0, 4),
			TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = if onClick then 0 else 1,
			BackgroundColor3 = ACCENT, TextColor3 = rightColor or INK, TextSize = 15,
		})
		if onClick then
			corner(8).Parent = b
			b.Activated:Connect(onClick)
		end
	end
	return f
end

local function note(s: string, color: Color3?)
	if not notes then
		return
	end
	local l = text({
		Parent = notes, Text = s, TextColor3 = color or INK, BackgroundTransparency = 0.05, BackgroundColor3 = PAPER,
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder(), TextSize = 15,
	})
	corner(10).Parent = l
	make("UIPadding", { Parent = l, PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) })
	make("UIStroke", { Parent = l, Color = INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	task.delay(6, function()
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
				status ..= "  |  Walked out last time"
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

function render.book(m)
	for _, page in MC.BOOK do
		local got, gold = MC.bookCount(m, page, 1), MC.bookCount(m, page, 2)
		heading(string.format("%s  %d/%d  (gold %d)", page.name, got, #page.entries, gold))
		local grid = make("Frame", { Parent = content, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder() })
		make("UIGridLayout", { Parent = grid, CellSize = UDim2.new(0.5, -4, 0, 24), CellPadding = UDim2.fromOffset(6, 4), SortOrder = Enum.SortOrder.LayoutOrder })
		for i, e in page.entries do
			local lv = m.book[e.id] or 0
			local name = if lv == 0 and page.id == "regulars" then "???" else e.name
			text({ Parent = grid, LayoutOrder = i, TextSize = 15, TextColor3 = if lv == 2 then GOLD elseif lv == 1 then INK else MUTED,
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
	local bar = make("Frame", { Parent = content, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = nextOrder() })
	make("UIListLayout", { Parent = bar, FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) })
	for _, b in { { "global", "All time" }, { "week", "This week" }, { "friends", "Friends" } } do
		local btn = text({ Parent = bar, Activatable = true, Text = b[2], Size = UDim2.new(1 / 3, -4, 1, 0), BackgroundTransparency = 0,
			BackgroundColor3 = if state.board == b[1] then ACCENT else C(255, 255, 255), TextXAlignment = Enum.TextXAlignment.Center })
		corner(8).Parent = btn
		btn.Activated:Connect(function()
			state.board = b[1]
			MetaUI.refresh()
		end)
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
	line("Cash: $" .. state.cash .. "   (earned in the salon; no Robux items)", MUTED)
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
	for id, b in tabButtons do
		b.BackgroundColor3 = if id == state.tab then ACCENT else C(255, 255, 255)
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
		if p:IsA("BasePart") and p.Name ~= "Pivot" then
			if p:GetAttribute("MetaBase") == nil then
				p:SetAttribute("MetaBase", p:GetAttribute("Color0") or p.Color)
				p:SetAttribute("MetaMat", p.Material.Name)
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
				if not locked then
					p.Color = col
				end
				p.Material = if skin.material then Enum.Material[skin.material] else mat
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
	elseif rec.slaps > 0 then
		note(reg.name .. " is back. They remember the slap.", C(200, 60, 60))
	else
		note("Regular: " .. reg.name .. "  " .. hearts(rec.hearts), C(200, 60, 120))
	end
end

local function build()
	gui = make("ScreenGui", { Name = "MetaUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 5, Parent = player:WaitForChild("PlayerGui") })

	local launch = text({ Parent = gui, Activatable = true, Text = "Salon Life", TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0,
		BackgroundColor3 = PAPER, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 64), Size = UDim2.fromOffset(110, 36) })
	corner(12).Parent = launch
	make("UIStroke", { Parent = launch, Color = INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })

	notes = make("Frame", { Parent = gui, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 108), Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y })
	make("UIListLayout", { Parent = notes, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Right })

	panel = make("Frame", { Parent = gui, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.94, 0.86), BackgroundColor3 = PAPER }, {
		corner(16), make("UISizeConstraint", { MaxSize = Vector2.new(640, 500) }),
		make("UIStroke", { Color = INK, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})
	text({ Parent = panel, Text = "Salon Life", TextSize = 22, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -70, 0, 32) })
	local close = text({ Parent = panel, Activatable = true, Text = "X", TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0, BackgroundColor3 = C(255, 255, 255),
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 6), Size = UDim2.fromOffset(44, 32) })
	corner(8).Parent = close

	local tabs = make("Frame", { Parent = panel, BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 44), Size = UDim2.new(1, -20, 0, 34) })
	make("UIListLayout", { Parent = tabs, FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder })
	for i, t in { { "goals", "Goals" }, { "regulars", "Regulars" }, { "book", "Book" }, { "boards", "Boards" }, { "style", "Style" } } do
		local b = text({ Parent = tabs, Activatable = true, Text = t[2], LayoutOrder = i, TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0,
			BackgroundColor3 = C(255, 255, 255), Size = UDim2.new(0.2, -4, 1, 0), TextSize = 15 })
		corner(8).Parent = b
		tabButtons[t[1]] = b
		b.Activated:Connect(function()
			state.tab = t[1]
			MetaUI.refresh()
		end)
	end

	content = make("ScrollingFrame", { Parent = panel, BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(10, 84), Size = UDim2.new(1, -20, 1, -94),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = INK })
	make("UIListLayout", { Parent = content, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	make("UIPadding", { Parent = content, PaddingRight = UDim.new(0, 8) })

	launch.Activated:Connect(function()
		panel.Visible = not panel.Visible
		if panel.Visible then
			MetaUI.fetch()
			MetaUI.refresh()
		end
	end)
	close.Activated:Connect(function()
		panel.Visible = false
	end)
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
