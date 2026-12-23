-- HUD: order ticket with a live haircut reference, checklist, patience/thirst, cash and stars, shop,
-- results card, toasts, tutorial hints, settings and the touch layout.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Orders = require(Shared:WaitForChild("Orders"))

local HUD = {}
HUD.settings = { steady = false, volume = 0.8 }

local C = Color3.fromRGB
local FONT = Enum.Font.FredokaOne
local INK = C(70, 40, 70)
local PAPER = C(255, 250, 238)
local PINK = C(255, 120, 170)
local TEAL = C(40, 180, 170)

local callbacks = { buy = nil, settings = nil, finish = nil }
function HUD.on(name, fn)
	callbacks[name] = fn
end

local gui = Instance.new("ScreenGui")
gui.Name = "SalonHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local scale = Instance.new("UIScale")
scale.Parent = gui

local function new(class, props, children)
	local o = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then
			o[k] = v
		end
	end
	for _, c in children or {} do
		c.Parent = o
	end
	if props.Parent then
		o.Parent = props.Parent
	end
	return o
end
local function corner(r)
	return new("UICorner", { CornerRadius = UDim.new(0, r or 12) })
end
local function stroke(t, color)
	return new("UIStroke", { Thickness = t or 3, Color = color or INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end
local function pad(px)
	return new("UIPadding", {
		PaddingTop = UDim.new(0, px), PaddingBottom = UDim.new(0, px), PaddingLeft = UDim.new(0, px), PaddingRight = UDim.new(0, px),
	})
end
local function label(props, children)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or INK
	props.TextScaled = if props.TextScaled == nil then false else props.TextScaled
	return new("TextLabel", props, children)
end
local function button(props, onClick)
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or C(255, 255, 255)
	props.BackgroundColor3 = props.BackgroundColor3 or PINK
	props.AutoButtonColor = true
	local b = new("TextButton", props, { corner(12), stroke(3) })
	if onClick then
		b.Activated:Connect(onClick)
	end
	return b
end
local function pop(obj)
	local s = obj:FindFirstChildOfClass("UIScale") or new("UIScale", { Parent = obj })
	s.Scale = 0.6
	TweenService:Create(s, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

----------------------------------------------------------------------------------------------------
-- Ticket
local ticket = new("Frame", {
	Name = "Ticket", Parent = gui, Size = UDim2.fromOffset(270, 0), AutomaticSize = Enum.AutomaticSize.Y,
	Position = UDim2.fromOffset(14, 14), BackgroundColor3 = PAPER, Rotation = -1.5, Visible = false,
}, {
	corner(10), stroke(3), pad(10),
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local tName = label({ Parent = ticket, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 26), TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, Text = "" })
local tMood = label({ Parent = ticket, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 16), TextSize = 15, TextColor3 = TEAL, TextXAlignment = Enum.TextXAlignment.Left, Text = "" })
local tLine = label({
	Parent = ticket, LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextSize = 15,
	Font = Enum.Font.GothamMedium, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Text = "",
})
local refBox = new("Frame", { Parent = ticket, LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 158), BackgroundTransparency = 1 })
local refTitle = label({ Parent = refBox, Size = UDim2.new(1, 0, 0, 18), TextSize = 16, Text = "", TextXAlignment = Enum.TextXAlignment.Left })
local panels = {}
for i, spec in { { "GOAL", 0, 0 }, { "", 1, 0 }, { "NOW", 0, 1 }, { "", 1, 1 } } do
	local f = new("Frame", {
		Parent = refBox, Size = UDim2.new(0.5, -4, 0, 66), Position = UDim2.new(spec[2] * 0.5, spec[2] * 4, 0, 22 + spec[3] * 70),
		BackgroundColor3 = C(235, 245, 255), ClipsDescendants = true,
	}, { corner(8) })
	if spec[1] ~= "" then
		label({ Parent = f, Size = UDim2.fromOffset(40, 14), Position = UDim2.fromOffset(4, 2), TextSize = 12, Text = spec[1], TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
	end
	panels[i] = f
end
local checklist = new("Frame", { Parent = ticket, LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, {
	new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local patienceRow = new("Frame", { Parent = ticket, LayoutOrder = 6, Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1 })
label({ Parent = patienceRow, Size = UDim2.fromOffset(70, 20), TextSize = 14, Text = "Patience", TextXAlignment = Enum.TextXAlignment.Left })
local patienceBg = new("Frame", { Parent = patienceRow, Size = UDim2.new(1, -76, 0, 12), Position = UDim2.fromOffset(74, 4), BackgroundColor3 = C(220, 220, 220) }, { corner(6) })
local patienceFill = new("Frame", { Parent = patienceBg, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(120, 220, 120) }, { corner(6) })
local thirst = label({
	Parent = ticket, LayoutOrder = 7, Size = UDim2.new(1, 0, 0, 22), TextSize = 16, BackgroundTransparency = 0,
	BackgroundColor3 = C(170, 220, 255), Text = "THIRSTY! Bring water from the cooler", Visible = false,
}, { corner(8) })

-- Dot plots of the haircut: front (x,y) and right side (z,y) views of the scalp.
local refDots = { goal = {}, now = {} }
local refState = nil
local refFor = nil -- state the reference was last built for

local function hairColor(order)
	return order and order.look and order.look.hair or C(120, 80, 50)
end

local function buildReference(state, order)
	for _, f in panels do
		for _, c in f:GetChildren() do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
	end
	refDots = { goal = {}, now = {} }
	refState = nil
	refFor = state
	local style
	for _, s in order.services do
		if s.kind == "haircut" then
			style = s.style
		end
	end
	refBox.Visible = style ~= nil and state ~= nil and state.head ~= nil
	if not refBox.Visible then
		return
	end
	refTitle.Text = "Cut: " .. (Orders.STYLES[style] or style)
	local head = state.head
	-- bounds for normalising
	local minV, maxV = Vector3.one * 1e9, Vector3.one * -1e9
	for _, v in state.scalp do
		local p = head.positions[v]
		minV, maxV = minV:Min(p), maxV:Max(p)
	end
	local size = maxV - minV
	local skin = order.look and order.look.skin or C(245, 190, 150)
	local hair = hairColor(order)
	local step = math.max(1, math.floor(#state.scalp / 160))
	for c = 1, #state.scalp, step do
		local v = state.scalp[c]
		local p, n = head.positions[v], head.normals[v]
		local target = Orders.hairTarget(style, p, n)
		for view = 1, 2 do
			local visible = if view == 1 then n.Z < 0.15 else n.X > -0.15
			if visible then
				local u = if view == 1 then (p.X - minV.X) / math.max(size.X, 1e-3) else (maxV.Z - p.Z) / math.max(size.Z, 1e-3)
				local y = 1 - (p.Y - minV.Y) / math.max(size.Y, 1e-3)
				for row, key in { "goal", "now" } do
					local panel = panels[view + (row - 1) * 2]
					local len = if key == "goal" then target else (state.hair[c] or 1)
					local d = new("Frame", {
						Parent = panel, AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.new(0.12 + u * 0.76, 0, 0.12 + y * 0.8, 0),
						Size = UDim2.fromOffset(3 + len * 6, 3 + len * 6),
						BackgroundColor3 = skin:Lerp(hair, math.clamp(len * 1.6, 0, 1)), BorderSizePixel = 0,
					}, { corner(6) })
					table.insert(refDots[key], { frame = d, cell = c, target = target })
				end
			end
		end
	end
	refState = state
end

local function refreshNow()
	if not refState then
		return
	end
	local order = HUD.order
	local skin = order and order.look and order.look.skin or C(245, 190, 150)
	local hair = hairColor(order)
	for _, d in refDots.now do
		local len = refState.hair[d.cell] or 1
		d.frame.Size = UDim2.fromOffset(3 + len * 6, 3 + len * 6)
		local good = math.abs(len - d.target) < 0.12
		d.frame.BackgroundColor3 = if good then skin:Lerp(hair, math.clamp(len * 1.6, 0, 1)) else C(255, 90, 90):Lerp(hair, 0.3)
	end
end

local checkRows = {}
local function setChecklist(steps)
	for i, s in steps do
		local row = checkRows[i]
		if not row then
			row = new("Frame", { Parent = checklist, LayoutOrder = i, Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1 })
			row:SetAttribute("i", i)
			label({ Name = "Box", Parent = row, Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 0, BackgroundColor3 = C(255, 255, 255), TextSize = 16, Text = "" }, { corner(5), stroke(2) })
			label({ Name = "Label", Parent = row, Size = UDim2.new(1, -110, 1, 0), Position = UDim2.fromOffset(26, 0), TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
			local bg = new("Frame", { Name = "Bar", Parent = row, Size = UDim2.new(0, 76, 0, 10), Position = UDim2.new(1, -78, 0, 5), BackgroundColor3 = C(225, 225, 225) }, { corner(5) })
			new("Frame", { Name = "Fill", Parent = bg, Size = UDim2.fromScale(0, 1), BackgroundColor3 = TEAL }, { corner(5) })
			checkRows[i] = row
		end
		row.Visible = true
		row.Label.Text = s.label
		local done = s.score >= 80
		row.Box.Text = if done then "✓" else ""
		row.Box.BackgroundColor3 = if done then C(150, 235, 150) else C(255, 255, 255)
		row.Bar.Fill.Size = UDim2.fromScale(math.clamp(s.score / 100, 0, 1), 1)
		row.Bar.Fill.BackgroundColor3 = if done then C(110, 210, 110) elseif s.score > 40 then C(255, 200, 80) else C(255, 130, 130)
	end
	for i = #steps + 1, #checkRows do
		checkRows[i].Visible = false
	end
end

----------------------------------------------------------------------------------------------------
-- Top right: cash / stars / buttons
local stats = new("Frame", {
	Parent = gui, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 14), Size = UDim2.fromOffset(230, 0),
	AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C(255, 255, 255),
}, { corner(14), stroke(3), pad(8), new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }) })
local cashLabel = label({ Parent = stats, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 30), TextSize = 28, Text = "$0", TextColor3 = C(40, 160, 80), TextXAlignment = Enum.TextXAlignment.Right })
local starLabel = label({ Parent = stats, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 20), TextSize = 18, Text = "★ 0.0  ·  0 served", TextColor3 = C(230, 170, 30), TextXAlignment = Enum.TextXAlignment.Right })
local btnRow = new("Frame", { Parent = stats, LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1 }, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 6) }),
})

-- Bottom: tool bar + controls hint
local toolBar = new("Frame", {
	Parent = gui, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(0, 44),
	AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C(255, 255, 255), BackgroundTransparency = 0.1,
}, { corner(14), stroke(3), pad(6), new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Center }) })
local toolName = label({ Parent = toolBar, LayoutOrder = 1, Size = UDim2.fromOffset(0, 32), AutomaticSize = Enum.AutomaticSize.X, TextSize = 20, Text = "Bare hands" })
local slots = {}
for i = 1, 7 do
	slots[i] = label({
		Parent = toolBar, LayoutOrder = 1 + i, Size = UDim2.fromOffset(32, 32), BackgroundTransparency = 0, BackgroundColor3 = C(240, 240, 240),
		TextSize = 14, Text = "", Visible = false,
	}, { corner(8), stroke(2) })
end
local controls = label({
	Parent = gui, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -62), Size = UDim2.fromOffset(700, 18),
	TextSize = 14, TextColor3 = C(255, 255, 255), TextStrokeTransparency = 0.4, Font = Enum.Font.GothamBold,
	Text = "Mouse aim · Hold LMB use/grab · A/D turn · Q/E spin chair · Tab swap hand · 1-5 guard · G drop · F finish · RMB zoom",
})

-- Pressure meter (pimple squeeze)
local meter = new("Frame", {
	Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 150, 0.5, 0), Size = UDim2.fromOffset(34, 200),
	BackgroundColor3 = C(255, 255, 255), Visible = false,
}, { corner(10), stroke(3) })
local sweet = new("Frame", { Parent = meter, BackgroundColor3 = C(130, 230, 130), Size = UDim2.new(1, -8, 0.2, 0), Position = UDim2.new(0, 4, 0.3, 0) }, { corner(6) })
local needle = new("Frame", { Parent = meter, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = C(255, 80, 120), Size = UDim2.new(1, 10, 0, 8), Position = UDim2.fromScale(0.5, 1) }, { corner(4), stroke(2) })
label({ Parent = meter, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -4), Size = UDim2.fromOffset(90, 18), TextSize = 15, Text = "SQUEEZE", TextColor3 = C(255, 255, 255), TextStrokeTransparency = 0 })

-- Toasts
local toasts = new("Frame", {
	Parent = gui, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(460, 0),
	AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
}, { new("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center }) })

function HUD.toast(text: string)
	local t = label({
		Parent = toasts, Size = UDim2.fromOffset(0, 34), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0,
		BackgroundColor3 = C(255, 255, 255), TextSize = 18, Text = text,
	}, { corner(17), stroke(3), new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }) })
	pop(t)
	if #toasts:GetChildren() > 5 then
		for _, c in toasts:GetChildren() do
			if c:IsA("TextLabel") then
				c:Destroy()
				break
			end
		end
	end
	task.delay(3.2, function()
		if t.Parent then
			TweenService:Create(t, TweenInfo.new(0.3), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
			task.wait(0.3)
			t:Destroy()
		end
	end)
end

function HUD.meter(p: number?, lo: number?, hi: number?)
	meter.Visible = p ~= nil
	if p then
		needle.Position = UDim2.fromScale(0.5, 1 - p)
		sweet.Position = UDim2.new(0, 4, 1 - (hi or 0.8), 0)
		sweet.Size = UDim2.new(1, -8, (hi or 0.8) - (lo or 0.6), 0)
		local inside = lo and hi and p >= lo and p <= hi
		needle.BackgroundColor3 = if inside then C(110, 230, 110) else C(255, 80, 120)
	end
end

-- Tutorial hint bubble
local hint = label({
	Parent = gui, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -90), Size = UDim2.fromOffset(0, 40),
	AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0, BackgroundColor3 = C(255, 240, 150), TextSize = 20, Visible = false,
}, { corner(20), stroke(3), new("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16) }) })

----------------------------------------------------------------------------------------------------
-- Modals: shop, settings, results
local function modal(title, w, h)
	local f = new("Frame", {
		Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = PAPER, Visible = false, ZIndex = 10,
	}, { corner(18), stroke(4), pad(14) })
	label({ Parent = f, Size = UDim2.new(1, -40, 0, 34), TextSize = 30, Text = title, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 11 })
	button({ Parent = f, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(34, 34), Text = "X", TextSize = 20, ZIndex = 11 }, function()
		f.Visible = false
	end)
	return f
end

local shop = modal("Salon Upgrades", 460, 420)
local shopList = new("ScrollingFrame", {
	Parent = shop, Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 1, -44), BackgroundTransparency = 1, BorderSizePixel = 0,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 8, ZIndex = 11,
}, { new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })

local profile = { cash = 0, unlocked = {}, stars = 0, served = 0 }
local function refreshShop()
	for _, c in shopList:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	local nextIndex = nil
	for i, u in Config.UNLOCKS do
		if not profile.unlocked[u.id] and not nextIndex then
			nextIndex = i
		end
	end
	for i, u in Config.UNLOCKS do
		local owned = profile.unlocked[u.id]
		local row = new("Frame", { Parent = shopList, LayoutOrder = i, Size = UDim2.new(1, -10, 0, 46), BackgroundColor3 = if owned then C(220, 245, 220) else C(255, 255, 255), ZIndex = 11 }, { corner(10), stroke(2) })
		local what = {}
		for _, t in u.tools do
			table.insert(what, (Config.TOOL_BY_ID[t] or { name = t }).name)
		end
		label({ Parent = row, Position = UDim2.fromOffset(10, 2), Size = UDim2.new(1, -130, 0, 24), TextSize = 19, Text = u.name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12 })
		label({ Parent = row, Position = UDim2.fromOffset(10, 24), Size = UDim2.new(1, -130, 0, 18), TextSize = 13, Font = Enum.Font.GothamMedium, Text = if #what > 0 then table.concat(what, ", ") else "New orders", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 12 })
		if owned then
			label({ Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(100, 30), TextSize = 18, Text = "OWNED", TextColor3 = C(60, 160, 60), ZIndex = 12 })
		else
			local can = i == nextIndex and profile.cash >= u.price
			button({
				Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(104, 34),
				Text = "$" .. u.price, TextSize = 19, ZIndex = 12, BackgroundColor3 = if can then C(70, 190, 100) elseif i == nextIndex then C(200, 160, 90) else C(170, 170, 180),
			}, function()
				if i ~= nextIndex then
					HUD.toast("Buy the upgrades in order!")
				elseif callbacks.buy then
					callbacks.buy(u.id)
				end
			end)
		end
	end
	-- Decorations: any order, need the shop tier (design/SHOP.md)
	local tier = Config.tierFor(profile.unlocked)
	local decor = profile.decor or {}
	for k, d in Config.DECOR do
		local owned, open = decor[d.id], tier >= d.tier
		local row = new("Frame", { Parent = shopList, LayoutOrder = 100 + k, Size = UDim2.new(1, -10, 0, 46), BackgroundColor3 = if owned then C(220, 245, 220) else C(255, 248, 230), ZIndex = 11 }, { corner(10), stroke(2) })
		label({ Parent = row, Position = UDim2.fromOffset(10, 2), Size = UDim2.new(1, -130, 0, 24), TextSize = 19, Text = d.name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12 })
		label({ Parent = row, Position = UDim2.fromOffset(10, 24), Size = UDim2.new(1, -130, 0, 18), TextSize = 13, Font = Enum.Font.GothamMedium, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12,
			Text = "Decor · +$" .. d.tip .. " tips" .. (if open then "" else " · needs " .. Config.SHOP_TIERS[d.tier].name) })
		if owned then
			label({ Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(100, 30), TextSize = 18, Text = "OWNED", TextColor3 = C(60, 160, 60), ZIndex = 12 })
		else
			button({
				Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(104, 34),
				Text = "$" .. d.price, TextSize = 19, ZIndex = 12, BackgroundColor3 = if open and profile.cash >= d.price then C(70, 190, 100) elseif open then C(200, 160, 90) else C(170, 170, 180),
			}, function()
				if callbacks.buy then
					callbacks.buy(d.id)
				end
			end)
		end
	end
end

local settingsPanel = modal("Settings", 360, 220)
local steadyBtn
local volLabel
local function refreshSettings()
	steadyBtn.Text = "Steady hands: " .. (if HUD.settings.steady then "ON" else "OFF")
	steadyBtn.BackgroundColor3 = if HUD.settings.steady then C(70, 190, 100) else C(170, 170, 180)
	volLabel.Text = "Volume " .. math.round(HUD.settings.volume * 100) .. "%"
	if callbacks.settings then
		callbacks.settings(HUD.settings)
	end
end
steadyBtn = button({ Parent = settingsPanel, Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 44), TextSize = 20, ZIndex = 11 }, function()
	HUD.settings.steady = not HUD.settings.steady
	refreshSettings()
end)
volLabel = label({ Parent = settingsPanel, Position = UDim2.fromOffset(60, 110), Size = UDim2.new(1, -120, 0, 44), TextSize = 20, ZIndex = 11 })
button({ Parent = settingsPanel, Position = UDim2.fromOffset(0, 110), Size = UDim2.fromOffset(50, 44), Text = "-", TextSize = 26, ZIndex = 11 }, function()
	HUD.settings.volume = math.max(0, HUD.settings.volume - 0.1)
	refreshSettings()
end)
button({ Parent = settingsPanel, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 110), Size = UDim2.fromOffset(50, 44), Text = "+", TextSize = 26, ZIndex = 11 }, function()
	HUD.settings.volume = math.min(1, HUD.settings.volume + 0.1)
	refreshSettings()
end)

button({ Parent = btnRow, Size = UDim2.fromOffset(70, 30), Text = "Shop", TextSize = 17, BackgroundColor3 = TEAL }, function()
	refreshShop()
	shop.Visible = not shop.Visible
	settingsPanel.Visible = false
	if shop.Visible then
		pop(shop)
	end
end)
button({ Parent = btnRow, Size = UDim2.fromOffset(40, 30), Text = "⚙", TextSize = 18, BackgroundColor3 = C(150, 150, 170) }, function()
	settingsPanel.Visible = not settingsPanel.Visible
	shop.Visible = false
end)
local finishBtn = button({ Parent = btnRow, Size = UDim2.fromOffset(80, 30), Text = "Finish", TextSize = 17, BackgroundColor3 = C(255, 170, 60) }, function()
	if callbacks.finish then
		callbacks.finish()
	end
end)

local results = modal("All done!", 420, 440)
local resultsBody = new("Frame", { Parent = results, Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 1, -100), BackgroundTransparency = 1, ZIndex = 11 }, {
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local resultsStars = label({ Parent = results, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -50), Size = UDim2.new(1, 0, 0, 46), TextSize = 42, TextColor3 = C(240, 180, 30), Text = "", ZIndex = 11 })
button({ Parent = results, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(160, 42), Text = "Next customer!", TextSize = 20, ZIndex = 11, BackgroundColor3 = C(70, 190, 100) }, function()
	results.Visible = false
end)

function HUD.showResult(result, order)
	for _, c in resultsBody:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
	results.Visible = true
	pop(results)
	local function row(i, text, value, color)
		local r = new("Frame", { Parent = resultsBody, LayoutOrder = i, Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, ZIndex = 11 })
		label({ Parent = r, Size = UDim2.new(0.7, 0, 1, 0), TextSize = 18, Text = text, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12 })
		label({ Parent = r, Position = UDim2.fromScale(0.7, 0), Size = UDim2.new(0.3, 0, 1, 0), TextSize = 18, Text = value, TextColor3 = color or INK, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 12 })
		return r
	end
	row(0, order and order.name or "Customer", "", nil)
	for i, s in result.steps or {} do
		row(i, s.label, s.score .. "%", if s.score >= 80 then C(60, 170, 60) elseif s.score >= 50 then C(220, 150, 30) else C(220, 70, 70))
	end
	local n = #(result.steps or {})
	if result.wait then
		row(n + 1, "Speed", result.wait .. "%")
	end
	row(n + 2, "TOTAL", (result.total or 0) .. "%", C(40, 120, 200))
	row(n + 3, "Tip", "$" .. (result.tip or 0), C(40, 160, 80))
	-- count the stars in one at a time
	resultsStars.Text = ""
	task.spawn(function()
		local stars = result.stars or 1
		for i = 1, 5 do
			task.wait(0.25)
			resultsStars.Text = string.rep("★", math.min(i, stars)) .. string.rep("☆", 5 - math.min(i, stars))
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- Touch layout
local touch = new("Frame", { Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
local touchButtons = {}
local function tbtn(name, text, pos, size, color)
	local b = button({ Parent = touch, Name = name, Position = pos, Size = size, Text = text, TextSize = 22, BackgroundColor3 = color or C(255, 255, 255), TextColor3 = INK, BackgroundTransparency = 0.15 })
	touchButtons[name] = b
	return b
end
tbtn("Use", "USE", UDim2.new(1, -150, 1, -170), UDim2.fromOffset(130, 130), C(255, 160, 200))
tbtn("Swap", "Swap", UDim2.new(1, -240, 1, -110), UDim2.fromOffset(80, 54))
tbtn("Drop", "Drop", UDim2.new(1, -240, 1, -175), UDim2.fromOffset(80, 54))
tbtn("TurnLeft", "<", UDim2.new(0, 16, 0.5, -30), UDim2.fromOffset(60, 60))
tbtn("TurnRight", ">", UDim2.new(1, -76, 0.5, -30), UDim2.fromOffset(60, 60))
tbtn("SpinLeft", "↺", UDim2.new(0, 16, 1, -90), UDim2.fromOffset(64, 64))
tbtn("SpinRight", "↻", UDim2.new(0, 90, 1, -90), UDim2.fromOffset(64, 64))
tbtn("GuardCycle", "Guard", UDim2.new(1, -240, 1, -240), UDim2.fromOffset(80, 54))
tbtn("Chair", "Chair", UDim2.new(0, 16, 0.5, 40), UDim2.fromOffset(60, 44))

function HUD.touchButtons()
	return touchButtons
end

local function applyLayout()
	local pref = UserInputService.PreferredInput
	local isTouch = pref == Enum.PreferredInput.Touch
	touch.Visible = isTouch
	controls.Visible = not isTouch
	if pref == Enum.PreferredInput.Gamepad then
		controls.Visible = true
		controls.Text = "Left stick aim · RT use · LB/RB spin · D-pad turn · Y swap · B drop · X guard · Select finish"
	elseif not isTouch then
		controls.Text = "Mouse aim · Hold LMB use/grab · A/D turn · Q/E spin chair · Tab swap hand · 1-5 guard · G drop · F finish · RMB zoom"
	end
	-- phones: lift the tool bar above the thumbs
	toolBar.Position = if isTouch then UDim2.new(0.5, 0, 1, -100) else UDim2.new(0.5, 0, 1, -12)
	hint.Position = if isTouch then UDim2.new(0.5, 0, 1, -150) else UDim2.new(0.5, 0, 1, -90)
end

local function applyScale()
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 760), 0.55, 1.25)
	-- small screens: ticket gets narrower relative space, tuck it a little
	ticket.Size = UDim2.fromOffset(if vp.X < 900 then 240 else 270, 0)
end

----------------------------------------------------------------------------------------------------
-- Tutorial (first customer only)
local TUTORIAL = {
	{ key = "turn", text = "Press A / D to turn. Your tools are on the benches!", touch = "Tap < > to turn. Your tools are on the benches!" },
	{ key = "grab:clippers", text = "Hold click on the clippers to grab them.", touch = "Aim at the clippers and hold USE to grab." },
	{ key = "turnback", text = "Turn back to the customer (A / D).", touch = "Turn back to the customer." },
	{ key = "cut", text = "Hold click on the hair to buzz. 1-5 changes the guard length!", touch = "Hold USE on the hair. Guard changes the length!" },
	{ key = "spin", text = "Q / E spins the chair to reach the back.", touch = "Spin the chair to reach the back." },
	{ key = "check", text = "Match the GOAL picture on the ticket. Red dots still need work.", touch = "Match the GOAL picture. Red dots need work." },
	{ key = "finish", text = "Happy with it? Press F (or Finish) to reveal!", touch = "Happy? Tap Finish to reveal!" },
}
local tutorial = { active = false, step = 1, shownAt = 0 }

function HUD.event(name: string)
	if not tutorial.active then
		return
	end
	local step = TUTORIAL[tutorial.step]
	if step and (step.key == name or (step.key == "check" and os.clock() - tutorial.shownAt > 6)) then
		tutorial.step += 1
		tutorial.shownAt = os.clock()
		local nextStep = TUTORIAL[tutorial.step]
		if nextStep then
			hint.Text = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then nextStep.touch else nextStep.text
			hint.Visible = true
			pop(hint)
		else
			hint.Visible = false
			tutorial.active = false
		end
	end
end

local function startTutorial()
	tutorial.active, tutorial.step, tutorial.shownAt = true, 1, os.clock()
	hint.Text = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then TUTORIAL[1].touch else TUTORIAL[1].text
	hint.Visible = true
	pop(hint)
end

----------------------------------------------------------------------------------------------------
function HUD.init()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	applyLayout()
	applyScale()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(applyLayout)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyScale)
	HUD.settings.steady = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	refreshSettings()
end

function HUD.setProfile(p)
	profile = p or profile
	profile.unlocked = profile.unlocked or {}
	cashLabel.Text = "$" .. tostring(profile.cash or 0)
	starLabel.Text = string.format("★ %.1f  ·  %d served", profile.stars or 0, profile.served or 0)
	if shop.Visible then
		refreshShop()
	end
	if (profile.served or 0) == 0 and not tutorial.active and tutorial.step == 1 then
		startTutorial()
	end
end

-- Current chair's customer (info = {order, seed, state} or nil); view gives the live state.
function HUD.setCustomer(info, view)
	HUD.order = info and info.order
	ticket.Visible = info ~= nil
	refState = nil
	if not info then
		return
	end
	local order = info.order
	tName.Text = order.name or "Customer"
	tMood.Text = string.upper(order.personality or "") .. "  ·  $" .. tostring(order.price or 0)
	tLine.Text = '"' .. (order.line or "") .. '"'
	buildReference(view and view.state, order)
	pop(ticket)
end

local acc = 0
-- ctx = {view, order, waited, patience, held (tool entry), guard, color, chair}
function HUD.update(dt, ctx)
	acc += dt
	finishBtn.Visible = ctx.order ~= nil
	-- tool bar
	local held = ctx.held
	toolName.Text = if held then held.tool.name else "Bare hands"
	local showGuard = held and (held.id == "clippers" or held.id == "scissors")
	local showColor = held and (held.id == "lipstick" or held.id == "blush" or held.id == "shadow")
	for i, s in slots do
		if showGuard and i <= #Config.GUARDS then
			s.Visible = true
			-- length bars instead of digits; the guard that fits the hair under the cursor glows orange
			s.Text = ({ "▁", "▂", "▄", "▆", "█" })[i] or tostring(i)
			s.TextColor3 = if i == ctx.guardHint then C(235, 120, 0) else INK
			s.BackgroundColor3 = if i == ctx.guard then C(255, 220, 90) else C(240, 240, 240)
		elseif showColor and Orders.MAKEUP[i] then
			s.Visible = true
			s.TextColor3 = INK
			s.Text = if i == ctx.color then "●" else ""
			s.BackgroundColor3 = Orders.MAKEUP[i].color
		else
			s.Visible = false
		end
	end
	if acc < 0.4 then
		return
	end
	acc = 0
	local view, order = ctx.view, ctx.order
	if view and order then
		local ok, result = pcall(Orders.score, view.state, order, ctx.waited or 0)
		if ok and result then
			setChecklist(result.steps)
		end
		local frac = math.clamp(ctx.patience or 1, 0, 1) -- server's patience fraction
		patienceFill.Size = UDim2.fromScale(frac, 1)
		patienceFill.BackgroundColor3 = if frac > 0.6 then C(120, 220, 120) elseif frac > 0.3 then C(255, 200, 80) else C(255, 100, 100)
		thirst.Visible = order.thirsty == true and not view.state.watered
		if refFor ~= view.state then
			buildReference(view.state, order)
		end
		refreshNow()
	end
end

function HUD.gui()
	return gui
end

return HUD
