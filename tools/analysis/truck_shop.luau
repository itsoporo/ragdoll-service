-- Run by truck_shop.py: the real client/TruckShop, on tools/art/preview.luau's GUI stand-ins, with the numbers of shared/TruckRide and the
-- truck's mesh. Checks the layout on every screen and the buying with a finger, a mouse and a pad; prints frames and goods for the pictures.
local V3, CF = REAL.Vector3, REAL.CFrame
local TAU = 2 * math.pi

-- what the stand-ins still miss --------------------------------------------------------------------------------------------
v2Mt.__add = function(a, b) return V2.new(a.X + b.X, a.Y + b.Y) end
v2Mt.__eq = function(a, b) return a.X == b.X and a.Y == b.Y end
for _, event in { "DescendantAdded", "AncestryChanged" } do EVENTS[event] = 1 end
local PART = { Part = true, MeshPart = true }
local GUI = { Frame = true, TextLabel = true, TextButton = true, ImageLabel = true }
function Inst:IsA(name)
	return self.ClassName == name or name == "BasePart" and PART[self.ClassName] == true or name == "GuiObject" and GUI[self.ClassName] == true
end
function Inst:GetDescendants()
	local out = {}
	for _, c in rawget(self, "kids") do
		table.insert(out, c)
		table.move(c:GetDescendants(), 1, #c:GetDescendants(), #out + 1, out)
	end
	return out
end
function Inst:GetPivot()
	local p = self.PrimaryPart
	return if p then p.CFrame * (rawget(p, "props").PivotOffset or CF.identity) else CF.identity
end
local function square(cf) -- thousands of small turns: the engine keeps its axes straight too
	local x = cf.RightVector.Unit
	local y = (cf.UpVector - x * x:Dot(cf.UpVector)).Unit
	return CF.fromMatrix(cf.Position, x, y, x:Cross(y))
end
function Inst:PivotTo(to)
	local by = to * self:GetPivot():Inverse()
	for _, p in self:GetDescendants() do
		if PART[p.ClassName] then p.CFrame = square(by * p.CFrame) end
	end
end
function Inst:ScaleTo(k)
	local at = self:GetPivot()
	for _, p in self:GetDescendants() do
		if PART[p.ClassName] then
			local rel = at:Inverse() * p.CFrame
			p.Size, p.CFrame = p.Size * k, at * CF.new(rel.Position * k) * rel.Rotation
		end
	end
end
local corner = V2.new(0, 0) -- of the ScreenGui, from the corner of the area under the top bar
local index = instMt.__index
instMt.__index = function(o, k)
	if k == "AbsolutePosition" then
		local up = o.Parent
		if not up then return corner end
		local s, size, at, anchor = scaleOf(up), up.AbsoluteSize, o.Position, o.AnchorPoint
		local mine, from = o.AbsoluteSize, up.AbsolutePosition
		return V2.new(from.X + at.X.Scale * size.X + at.X.Offset * s - anchor.X * mine.X, from.Y + at.Y.Scale * size.Y + at.Y.Offset * s - anchor.Y * mine.Y)
	end
	if k == "Parent" and o.ClassName == "SurfaceGui" then return nil end -- its size is its own, not the part's
	return index(o, k)
end
env.warn = function(...) error(table.concat({ ... }, " ")) end
env.Vector3, env.CFrame = V3, CF
env.Instance = { new = function(class)
	local o = new(class)
	if PART[class] then o.Transparency, o.CFrame, o.Size = 0, CF.identity, V3.new(4, 1, 2) end
	if class == "SurfaceGui" then o.Size, o.BackgroundTransparency = UD2.fromOffset(498, 450), 1 end
	return o
end }

-- the rest of the client -----------------------------------------------------------------------------------------------------
local world, mesh = new("Folder"), nil
env.workspace = world
local cam = { FieldOfView = 55 }
world.CurrentCamera = cam
function cam.WorldToViewportPoint(_, p) -- counted from the corner of the device-safe area
	local rel = cam.CFrame:Inverse() * p
	local s = cam.full.Y / 2 / math.tan(math.rad(cam.FieldOfView / 2)) / -rel.Z
	return V3.new(cam.full.X / 2 + rel.X * s - cam.side, cam.full.Y / 2 - rel.Y * s, -rel.Z), true
end
local G, U = services.GuiService, services.UserInputService
rawset(G, "GetGuiInset", function() return V2.new(0, cam.top) end)
rawset(G, "TopbarInset", { Max = V2.new(0, 58) })
local said, looked, goodsAt, folder = {}, nil, -1, nil
local slow = false -- the meshes of the tools come later
local late = {}
loaded.PadFocus = { menu = function(root, close, first) loaded.PadFocus.last = { root = root, close = close, first = first } end }
local MODEL = { scissors = "kitchenscissors", cream = "creamjar", maskbrush = "maskspreader", extractor = "tweezers", suction = "skinvac" }
local function boxed(id)
	local part = env.Instance.new("Part")
	local b = BOXES[id] or { size = { 0.75, 0.3, 0.9 }, center = { 0, 0, 0 } }
	part.Name, part.Size, part.CFrame = id, V3.new(table.unpack(b.size)), CF.new(table.unpack(b.center))
	return part
end
loaded.ToolDefs = { build = function(id, held, ready)
	assert(not held)
	local m, pivot = env.Instance.new("Model"), env.Instance.new("Part")
	pivot.Name, pivot.Transparency, pivot.Parent, m.PrimaryPart = "Pivot", 1, m, pivot
	local function fill() boxed(MODEL[id] or id).Parent = m end
	if slow then
		table.insert(late, function() fill() ready(m) end)
	else
		fill()
	end
	return m, {}
end }
loaded.Seat = { at = function(m, id)
	boxed("Chair_" .. id).Parent = m
end }

local function load(name) return requireShim(node(name)) end
mesh = load("SupplyTruck")
local Ride = load("TruckRide")
loaded.Truck = {
	goods = function() return folder end,
	slot = function(i) return CF.new(Ride.stop(mesh) + V3.new(table.unpack(mesh.slots[i]))) end,
	goodsTime = function() return goodsAt end,
	say = function(moment) table.insert(said, moment) return "I braked for you. The boxes didn't." end,
	lookAt = function(p) looked = p end,
}
local Shop, Config, Ui = load("TruckShop"), load("Config"), load("Ui")

-- helpers --------------------------------------------------------------------------------------------------------------------
local bought, backs, nexts = {}, 0, 0
local gui, root, screen
local function step(secs)
	for _ = 1, math.round(secs * 60) do
		advance(1 / 60)
		if goodsAt >= 0 then goodsAt += 1 / 60 end
		Shop.update(1 / 60)
	end
end
local function get(name, from)
	for _, o in (from or root):GetDescendants() do
		if o.Name == name then return o end
	end
end
local function box(o) -- on the glass, from the corner under the top bar
	local a, s = o.AbsolutePosition, o.AbsoluteSize
	return { a.X, a.Y, a.X + s.X, a.Y + s.Y, o.Name }
end
local function apart(a, b, why)
	assert(a[1] >= b[3] - 0.1 or b[1] >= a[3] - 0.1 or a[2] >= b[4] - 0.1 or b[2] >= a[4] - 0.1, string.format("%s: %s (%d,%d,%d,%d) lies over %s (%d,%d,%d,%d) %s", screen, a[5], a[1], a[2], a[3], a[4], b[5], b[1], b[2], b[3], b[4], why or ""))
end
local function select(o)
	local old = G.SelectedObject
	rawset(G, "SelectedObject", o)
	if old and old ~= o then old.SelectionLost.fire() end
	if o then o.SelectionGained.fire() end
end
local function open(d)
	Shop.stop()
	corner = V2.new(0, 0)
	screen = string.format("%dx%d%s", d.w, d.h, if d.pad then " pad" else "")
	touch, reduced = d.touch == true, false
	U.PreferredInput = if d.pad then Enum.PreferredInput.Gamepad elseif touch then Enum.PreferredInput.Touch else Enum.PreferredInput.KeyboardAndMouse
	cam.full, cam.side, cam.top, cam.ViewportSize = V2.new(d.w, d.h), d.side or 0, d.top, V2.new(d.w - 2 * (d.side or 0), d.h)
	local eye, look, fov = Ride.camera("short", 2, cam.ViewportSize.X / d.h, cam.ViewportSize.X)
	cam.CFrame, cam.FieldOfView = CF.lookAt(eye, look), fov
	gui = new("Frame")
	local w, h = d.w - 2 * (d.side or 0), if touch then d.h - d.top - (d.bottom or 0) else d.h
	corner = V2.new(0, if touch then 0 else -d.top)
	local margin, scale = 0, nil
	if touch then
		scale = load("Phone").paper(V2.new(w, h))
	else -- HUD.applyLayout
		scale = math.min(if d.pad then math.min(w / 1920, h / 1080) * 0.9 else math.clamp(h / 1080, 0.75, 1.3), w / 1720, h / 990)
		margin = if d.pad then 0.05 else 0
	end
	gui.Size, gui.BackgroundTransparency = UD2.fromOffset(w, h), 1
	local safe, s = new("Frame"), new("UIScale")
	s.Scale, s.Parent = scale, gui
	-- (this stand-in counts Scale sizes from the parent's real pixels, as Roblox does)
	safe.Name, safe.Size, safe.Position, safe.BackgroundTransparency, safe.Parent = "SafeArea", UD2.fromScale(1 - 2 * margin, 1 - 2 * margin), UD2.fromScale(margin, margin), 1, gui
	Ui.floor = if touch then 12 else math.ceil(14 / scale)
	folder = new("Folder")
	folder.Parent = world
	goodsAt, said, bought, backs, nexts = -1, {}, {}, 0, 0
	rawset(G, "SelectedObject", nil)
	Shop.build(safe, { pocket = touch, buy = function(id) table.insert(bought, id) end }, { back = function() backs += 1 end, next = function() nexts += 1 end })
	root = safe.TruckShop
	assert(loaded.PadFocus.last.root == root and loaded.PadFocus.last.close, "the pad does not know the shop")
end
local function profileOf(day, unlocked, more)
	local p = { day = day, cash = 95, unlocked = { starter = true }, decor = {}, chair = "stool", cape = "towel", repairs = {} }
	for i, u in Config.UNLOCKS do
		if i <= unlocked then p.unlocked[u.id] = true end
	end
	for k, v in more or {} do p[k] = v end
	return p
end
local function arrive(p, kind)
	Shop.stock(p)
	assert(not root.Visible, "keys during the cutscene")
	goodsAt = 0
	step(if kind == "skip" then 0 else 0.85)
	Shop.show(p)
	step(1)
end
local function keys(p)
	local out = {}
	for _, s in Config.supplies(p) do
		local key = assert(get(s.item.id), "no key for " .. s.item.id)
		table.insert(out, key)
	end
	return out
end

-- every screen ----------------------------------------------------------------------------------------------------------------
local SCREENS = {
	{ w = 568, h = 320, top = 58, touch = true }, { w = 667, h = 375, top = 58, touch = true }, { w = 780, h = 360, top = 58, side = 47.5, bottom = 22, touch = true },
	{ w = 812, h = 375, top = 58, side = 44, bottom = 21, touch = true }, { w = 844, h = 390, top = 58, side = 47, bottom = 21, touch = true }, { w = 932, h = 430, top = 58, side = 59, bottom = 21, touch = true },
	{ w = 1024, h = 768, top = 58, touch = true }, { w = 1180, h = 820, top = 58, bottom = 20, touch = true }, { w = 1366, h = 1024, top = 58, bottom = 20, touch = true },
	{ w = 1024, h = 768, top = 58 }, { w = 1280, h = 720, top = 58 }, { w = 1366, h = 768, top = 58 }, { w = 1397, h = 1075, top = 58 }, { w = 1920, h = 1080, top = 58 }, { w = 2560, h = 1080, top = 58 },
	{ w = 1280, h = 720, top = 58, pad = true }, { w = 1920, h = 1080, top = 58, pad = true },
	{ w = 1440, h = 900, top = 58 }, { w = 1536, h = 864, top = 58 }, { w = 2000, h = 1046, top = 58 }, { w = 2560, h = 1440, top = 58 }, { w = 3440, h = 1440, top = 58 },
}
local FULL = profileOf(3, 4, { cash = 130 }) -- both unlocks in stock, chair, cape, decoration, a repair
assert(#Config.supplies(FULL) == 6, "six things")
local function words(label, px) -- for truck_shop.py, which has the fonts: does it fit, and how small does it get
	local w, h = label.AbsoluteSize.X, label.AbsoluteSize.Y
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
	print("text", screen, label.Name, w, h, limit.MaxTextSize * px, label.FontFace[1], (string.gsub(label.Text, "\n", " ")))
end
local function outline(m)
	local lo, hi = V3.one * 1e9, V3.one * -1e9
	for _, p in m:GetDescendants() do
		if PART[p.ClassName] then
			for x = -1, 1, 2 do for y = -1, 1, 2 do for z = -1, 1, 2 do
				local c = p.CFrame * V3.new(p.Size.X / 2 * x, p.Size.Y / 2 * y, p.Size.Z / 2 * z)
				lo, hi = lo:Min(c), hi:Max(c)
			end end end
		end
	end
	return lo, hi
end
local function glows()
	local out = {}
	for _, o in folder:GetDescendants() do
		if o.ClassName == "Highlight" then table.insert(out, o) end
	end
	return out
end
local FEW = profileOf(3, 4, { cash = 130, repairs = { sweep = true, bulb = true, potholes = true, holes = true, drain = true, graffiti = true } })
for _, d in SCREENS do for _, p in { FULL, FEW } do
	open(d)
	arrive(p)
	Shop.waiting("waiting for 1/3\nnext day in 20")
	step(0.1)
	local list = keys(p)
	local right, bottom = gui.AbsoluteSize.X, corner.Y + gui.AbsoluteSize.Y
	local px = get("Back").AbsoluteSize.Y / (if touch then 68 else 86)
	local least = if touch then 44 else 40
	local function inside(a) assert(a[1] >= -0.1 and a[3] <= right + 0.1 and a[2] >= corner.Y - 0.1 and a[4] <= bottom + 0.1, screen .. ": outside: " .. a[5]) end
	if d.pad then
		assert(Shop.selected() and #glows() == 1, "a pad is somewhere from the start")
	else
		assert(Shop.selected() == nil and #glows() == 0 and not get("Buy").Visible, screen .. ": something is picked before they pick")
	end
	local wait, line, cash = box(get("Wait")), box(get("Bubble")), box(get("Cash"))
	-- the bubble: beside the head, off the goods
	local head = Ride.stop(mesh) + V3.new(table.unpack(mesh.seller))
	local at, up = cam:WorldToViewportPoint(head), cam:WorldToViewportPoint(head + V3.new(0, 0.9, 0))
	local r = at.Y - up.Y
	local face = { at.X - r, at.Y - d.top - r, at.X + r, at.Y - d.top + r, "Fringe's face" }
	inside(line)
	apart(line, face) apart(line, cash)
	assert(cash[2] + d.top >= 57.9, screen .. ": the cash is behind Roblox's own keys")
	do -- a notice, where client/HUD placeToasts has it
		local low = (if touch then 1 else 106) * px
		local toast = { if touch then 10 * px else right * 0.3, corner.Y + low, if touch then right * 0.5 + 102 * px else right * 0.7, corner.Y + low + (if touch then 24 else 40) * px, "a toast" }
		apart(toast, face) apart(toast, cash)
		if touch then -- they share the strip over the goods, one at a time
			local notices = new("Frame")
			notices.Name, notices.Parent = "Toasts", root.Parent
			new("Frame").Parent = notices
			step(0.1)
			assert(not get("Bubble").Visible, screen .. ": she talks under a notice")
			notices:Destroy()
			step(0.1)
			assert(get("Bubble").Visible, screen .. ": the notice took her words")
		else
			apart(line, toast)
		end
	end
	assert(face[1] - line[3] < 40 * px and at.Y - d.top > line[2], screen .. ": the bubble is not by the head")
	local tail = get("Tail")
	assert(tail.AbsolutePosition.X + tail.AbsoluteSize.X > line[3] and tail.Rotation > 30 and tail.Rotation < 135, screen .. ": the tail points elsewhere: " .. tail.Rotation)
	assert(line[4] - line[2] >= 21.9, "a low bubble")
	words(get("Line"), px)
	for i, k in list do -- every thing in turn, as a tap leaves it
		k.Activated.fire()
		step(0.7)
		assert(Shop.selected() == k.Name and #glows() == 1 and glows()[1].Adornee == folder[k.Name].Thing and glows()[1].FillTransparency == 1, "one outline, on the picked thing")
		local buy = box(get("Buy"))
		local all = { box(get("Back")), box(get("Next")), buy }
		for _, o in list do table.insert(all, box(o)) end
		for a, one in all do
			assert(math.min(one[3] - one[1], one[4] - one[2]) >= least - 0.1, string.format("%s: %s is small: %.1f x %.1f", screen, one[5], one[3] - one[1], one[4] - one[2]))
			inside(one)
			for b = 1, a - 1 do apart(one, all[b]) end
		end
		local mine, under = box(k), box(k.Card)
		assert(buy[2] >= under[4] and buy[2] - under[4] < 12 * px and buy[1] >= mine[1] - 0.1 and buy[3] <= mine[3] + 0.1, screen .. ": BUY is not right below " .. k.Name)
		assert(not k.Price.Visible, "the price twice")
		words(get("Buy").Face.Label, px)
		apart(buy, wait) apart(buy, line)
		for _, o in list do
			assert(o.Card.ItemName.Text ~= "" and o.Card.Adds.Text ~= "", "no name or line for " .. o.Name)
			apart(box(o.Card), wait) apart(box(o), line) apart(box(o), face)
			for _, q in { o.Card, o.Tag } do inside(box(q)) end
			apart(box(o.Card), box(o.Tag))
			local a, b = box(o.Card.ItemName), box(o.Card.Adds)
			apart(a, b)
			assert(b[4] <= box(o.Card)[4] + 0.1, "the line hangs out of its label")
		end
	end
	for _, o in list do
		words(o.Card.ItemName, px) words(o.Card.Adds, px)
		if o.Tag.Visible then words(o.Tag, px) end
	end
	apart(wait, box(get("Next")))
	-- the keys are where the things are, and the labels leave the things free
	for i, s in Config.supplies(p) do
		local m, k = folder[s.item.id], box(list[i])
		local at = cam:WorldToViewportPoint(m:GetPivot().Position + V3.new(0, 1, 0))
		assert(at.X > k[1] and at.X < k[3] and at.Y - cam.top > k[2] and at.Y - cam.top < k[4], string.format("%s: the key of %s is %d,%d,%d,%d, not at %d,%d", screen, s.item.id, k[1], k[2], k[3], k[4], at.X, at.Y - cam.top))
		local low = cam:WorldToViewportPoint(m:GetPivot().Position + V3.new(0, 0.35, 0)).Y - cam.top
		assert(box(list[i].Tag)[2] >= low - 0.1, screen .. ": a label lies over " .. s.item.id)
	end
	Shop.waiting(nil)
	assert(not get("Wait").Visible)
end end

-- how the things stand ----------------------------------------------------------------------------------------------------------
local seen = {}
for n = 1, #Config.UNLOCKS - 1 do -- every evening of a save that buys in order
	open(SCREENS[5])
	local p = profileOf(math.max(Config.UNLOCKS[n + 1].day, 1) + 1, n, { cash = 0, chair = Config.GEAR.chair[math.min(n, 4)].id })
	arrive(p)
	local list = Config.supplies(p)
	for i, s in list do
		seen[s.item.id] = true
		local m = folder[s.item.id]
		assert(#m.Thing:GetChildren() > 0, s.item.id .. " is an empty crate")
		local lo, hi = outline(m)
		local size, slot = hi - lo, V3.new(0, 0, 0)
		assert(size.X <= 1.75 and size.Y <= 2.6 and size.Z <= 1.75, string.format("%s is too big: %s", s.item.id, tostring(size.X) .. " " .. size.Y .. " " .. size.Z))
		assert(math.abs(lo.Y - 4.65) < 0.01 , s.item.id .. " does not stand on the counter")
	end
	for a, one in list do for b = 1, a - 1 do
		local lo, hi = outline(folder[one.item.id])
		local lo2, hi2 = outline(folder[list[b].item.id])
		assert(lo.X >= hi2.X - 0.1 or lo2.X >= hi.X - 0.1, "two things in one place")
	end end
end
for _, u in Config.UNLOCKS do assert(u.price == 0 or seen[u.id], "never seen on the counter: " .. u.id) end

-- buying ---------------------------------------------------------------------------------------------------------------------------
local PHONE, LAPTOP, PAD = SCREENS[5], SCREENS[12], SCREENS[17]
do -- first visit, a finger
	open(PHONE)
	local p = profileOf(3, 4, { cash = 68, chair = "stool" })
	local ids = {}
	for _, s in Config.supplies(p) do table.insert(ids, s.item.id) end
	Shop.stock(p)
	Shop.stock(p)
	assert(#folder.kids == 6, "stocked twice")
	goodsAt = 0
	Shop.show(p)
	assert(said[1] == "first" and #said == 1)
	get("Buy").Activated.fire()
	get("Next").Activated.fire()
	assert(#bought == 0 and nexts == 0, "the press that skipped the cutscene bought something")
	step(1)
	local first = nil
	for _, s in Config.supplies(p) do first = first or (s.stock and s.item.price <= p.cash and s.item.id) or nil end
	assert(Shop.selected() == nil and looked == nil and #glows() == 0, "nothing is picked for them")
	get("Buy").Activated.fire()
	assert(#bought == 0)
	local normal, tones = Ui.sfx, 0
	Ui.sfx = function(name)
		if name == "truck_select" or name == "pick" then tones += 1 end
	end
	for _, id in ids do
		local before = tones
		get(id).MouseEnter.fire()
		assert(tones == before, "hover should be silent")
		get(id).Activated.fire()
		get(id).Activated.fire()
		assert(tones == before + 1, "one click per changed selection")
		assert(Shop.selected() == id and #bought == 0, "a tap on a thing only picks it")
		assert(looked, "Fringe looks at it")
	end
	Ui.sfx = normal
	local rich = Config.GEAR.chair[2]
	get(rich.id).Activated.fire()
	assert(rich.price > p.cash)
	get("Buy").Activated.fire()
	assert(#bought == 1 and bought[1] == rich.id, "too poor still asks, once: the shared path has the answer")
	assert(#folder.kids == 6, "nothing is sold before the server says so")
	step(4)
	assert(said[2] == "first" and #said == 2, "her second line")
	step(6)
	assert(not get("Bubble").Visible, "the bubble goes")
	get(first).Activated.fire()
	get("Buy").Activated.fire()
	assert(bought[2] == first and #bought == 2)
	-- sold
	local after = table.clone(p)
	after.unlocked = table.clone(p.unlocked)
	after.unlocked[first] = true
	after.cash = 0
	Shop.refresh(after)
	assert(get("Sold") and said[3] == "sold" and not get(first), "SOLD")
	assert(Shop.selected() == nil and not get("Buy").Visible and #glows() == 0, "the next one is theirs to pick")
	step(0.2)
	assert(folder[first], "it hops to the customer")
	step(2)
	assert(not get("Sold") and not folder[first] and #folder.kids == #Config.supplies(after), "sold and gone, the next one is there")
	keys(after)
	assert(get("Cash").Text == "$0")
	Shop.refresh(after)
	assert(#said == 3, "a profile with nothing new says nothing")
	-- BACK to the results, and here again
	get("Back").Activated.fire()
	assert(backs == 1)
	Shop.hide()
	assert(not root.Visible and Shop.selected() == nil and looked == nil and #folder.kids == #Config.supplies(after))
	Shop.show(after)
	assert(#said == 3, "she says hello once an evening")
	step(1)
	get("Next").Activated.fire()
	assert(nexts == 1 and said[4] == "bye")
	-- it leaves: the hops run backwards
	Shop.hide()
	goodsAt = -1
	Shop.update(1 / 60)
	for _, m in folder.kids do assert(m:GetPivot().Position.Y < -20, "left behind in the air") end
	Shop.stop()
	Shop.stop()
	assert(#folder.kids == 0, "goods left after stop")
end
do -- a truck that was seen before; a chair that is bought; a mouse
	open(LAPTOP)
	local p = profileOf(6, 6, { cash = 500, truckSeen = true })
	arrive(p, "skip")
	assert(said[1] == "again")
	local b = get("wood")
	b.MouseEnter.fire()
	local function high() -- over the crate; it bobs up to 0.14 by itself
		local lo = 0
		for _ = 1, 60 do step(0.1) lo = math.max(lo, folder.wood.Thing:GetPivot().Position.Y - 5) end
		return lo
	end
	local up = high()
	assert(up > 0.2 and up < 0.3, "hover lifts it")
	b.MouseLeave.fire()
	step(1)
	up = high()
	assert(up > 0.1 and up < 0.15, "and down again, still bobbing")
	-- it turns all the way round, the front longest; a drawing only bobs
	local front, back, drawn = 0, 0, folder.cotton.Thing
	for _ = 1, 540 do
		step(1 / 60)
		local z = folder.wood.Thing:GetPivot().LookVector.Z
		front += if z < -0.5 then 1 else 0
		back += if z > 0.5 then 1 else 0
		assert(drawn:GetPivot().LookVector.Z < -0.999, "a drawing shows its back")
	end
	assert(front > 280 and back > 40 and back < 150, "front " .. front .. " back " .. back)
	b.Activated.fire()
	get("Buy").Activated.fire()
	assert(bought[1] == "wood")
	p.chair = "wood"
	p.cash = 390
	Shop.refresh(p)
	step(2)
	assert(not folder.wood and folder.salon, "the next chair")
	assert(G.SelectedObject == nil, "a mouse has no selection")
	-- not in stock yet: says its day, asks nothing
	local q = profileOf(1, 1, { cash = 9000 })
	q.day = Config.saleDay(q)
	Shop.refresh(q)
	step(2)
	local s = Config.supplies(q)[1]
	assert(not s.stock)
	get(s.item.id).Activated.fire()
	assert(get("Price", get(s.item.id)).Text == "DAY " .. s.day and get("Buy").Face.Label.Text == "DAY " .. s.day)
	get("Buy").Activated.fire()
	assert(#bought == 1 and not get("Buy").Selectable, "sold something that is not for sale")
	-- everything bought
	local all = profileOf(40, #Config.UNLOCKS, { chair = "throne", cape = Config.GEAR.cape[#Config.GEAR.cape].id })
	for _, x in Config.DECOR do all.decor[x.id] = true end
	for _, r in load("Repairs").LIST do all.repairs[r.id] = true end
	assert(#Config.supplies(all) == 0)
	Shop.refresh(all)
	assert(said[#said] == "empty" and not get("Buy").Visible and Shop.selected() == nil)
	step(1)
	assert(#folder.kids == 0)
	get("Buy").Activated.fire()
	assert(#bought == 1)
	-- nothing to begin with
	open(LAPTOP)
	arrive(all)
	assert(said[1] == "empty" and #said == 1)
	get("Next").Activated.fire()
	assert(nexts == 1)
end
do -- a pad
	open(PAD)
	local p = profileOf(6, 6, { cash = 500, truckSeen = true })
	arrive(p)
	assert(loaded.PadFocus.last.first == get("Buy") and get("Buy").Selectable, "the pad starts on BUY")
	local list = keys(p)
	select(list[3])
	assert(Shop.selected() == list[3].Name and #bought == 0, "walking along the goods picks them")
	assert(list[3].NextSelectionDown == get("Buy") and get("Buy").NextSelectionUp == list[3])
	list[3].Activated.fire()
	assert(G.SelectedObject == get("Buy") and #bought == 0, "A on a thing goes to BUY")
	get("Buy").Activated.fire()
	local id = bought[1]
	assert(id == list[3].Name)
	assert(id == "wood")
	p.chair, p.cash = "wood", 1
	Shop.refresh(p)
	step(0.1)
	assert(G.SelectedObject and G.SelectedObject.Name == Shop.selected() and G.SelectedObject:IsDescendantOf(root), "the pad stays on the counter")
	assert(get("Buy").Selectable, "a pad can ask too, too poor or not")
	local all = profileOf(40, #Config.UNLOCKS, { chair = "throne", cape = Config.GEAR.cape[#Config.GEAR.cape].id })
	for _, x in Config.DECOR do all.decor[x.id] = true end
	for _, r in load("Repairs").LIST do all.repairs[r.id] = true end
	Shop.refresh(all)
	select(get("Back")) -- (PadFocus finds the nearest key when the one it was on goes)
	step(0.1)
	assert(G.SelectedObject == get("Next"), "nothing left: NEXT DAY")
	loaded.PadFocus.last.close()
	assert(backs == 1, "B is BACK")
	Shop.hide()
	assert(G.SelectedObject == nil)
end
do -- meshes that come late, one that never works, Reduced Motion
	open(PHONE)
	slow = true
	local p = profileOf(4, 5, { truckSeen = true })
	local tool = "kitchen"
	Shop.stock(p)
	assert(folder[tool].Thing.Board, "a picture until the model is there")
	for _, f in late do f() end
	assert(not folder[tool].Thing.Board and folder[tool].Thing.kitchenscissors, "then the model")
	Shop.stop()
	for _, f in late do f() end -- (gone meanwhile)
	slow, late = false, {}
	local build = loaded.ToolDefs.build
	loaded.ToolDefs.build = function() error("no memory") end
	env.warn = function() end
	open(PHONE)
	reduced = true
	Shop.stock(p)
	assert(folder[tool].Thing.Board, "a picture where the model fails")
	goodsAt = 0.85
	Shop.show(p)
	Shop.update(1 / 60)
	for _, m in folder.kids do
		assert(m:GetPivot().Position.Y > 4.6 and math.abs(m:GetPivot().Position.Z + 30.35) < 0.01, "Reduced Motion: they stand there at once")
	end
	local before = {}
	for _, m in folder.kids do before[m] = m.Thing:GetPivot() end
	step(2)
	for m, cf in before do assert((m.Thing:GetPivot().Position - cf.Position).Magnitude < 1e-4 and m.Thing:GetPivot().LookVector.Z < -0.999, "Reduced Motion: something moves") end
	reduced, loaded.ToolDefs.build = false, build
	-- the screen turns or grows while it is open
	local before = get(tool).Position.X.Scale
	cam.FieldOfView += 10
	Shop.update(1 / 60)
	assert(get(tool).Position.X.Scale ~= before, "the keys follow the camera")
end

-- the closing card (client/HudDay) sends them out here and takes them back -----------------------------------------------------------------
do
	rawset(world, "GetServerTimeNow", function() return 1.8e9 end)
	local T = loaded.Truck
	local ready, isOpen, kinds, prepared, stops, arrived, gone = true, false, {}, 0, 0, nil, nil
	T.prepare = function() prepared += 1 end
	T.ready = function() return ready end
	T.open = function(kind, done)
		if not ready then return false end
		table.insert(kinds, if isOpen then "still" else kind)
		arrived = function() arrived, isOpen, goodsAt = nil, true, 0.85 done() end
		if isOpen then arrived() end
		return true
	end
	local cover
	T.leave = function(done, draw)
		cover, isOpen, gone = draw, false, function() gone = nil done() end
	end
	T.stop = function() stops += 1 isOpen, arrived, gone, goodsAt = false, nil, nil, -1 end
	local crew, lobby = false, load("Lobby")
	lobby.many = function() return crew end
	local p, opensAt, waits, card, H, nights, told, seen, closed
	local function evening(d, more)
		open(d)
		playerGui = new("PlayerGui")
		ready, isOpen, kinds, prepared, stops, arrived, gone, opensAt, waits, crew = true, false, {}, 0, 0, nil, nil, nil, nil, false
		nights, told, seen, closed = 0, {}, 0, 0
		p = profileOf(3, 4, { cash = 68, closingSeen = true })
		for k, v in more or {} do p[k] = v end
		H = { gui = root.Parent, pocket = touch, Truck = T, TruckShop = Shop, data = { n = 2, cash = 60, target = 50, bonus = 10, visits = { 4 } },
			profile = function() return p end, buy = function(id) table.insert(bought, id) end, onNext = function() nights += 1 end, onClose = function() closed += 1 end,
			onDecorate = noop, onAfter = noop, busy = function() return false end, opensAt = function() return opensAt end, ready = function() return waits end,
			marker = function(key) told[key] = (told[key] or 0) + 1 end, onToured = function() p.closingSeen = true end, onTruckSeen = function() seen += 1 p.truckSeen = true end }
		card = load("HudDay").card(H)
		root = H.gui.TruckShop
		step(3)
	end
	local function day() return get("DayCard", H.gui) end
	local function first(p) return Config.supplies(p)[1].item.id end
	local function press(text) -- a key of the card by its words
		for _, o in day():GetDescendants() do
			if o.ClassName == "TextLabel" and o.Text == text and o.Parent.Name == "Face" then
				o.Parent.Parent.Activated.fire()
				return
			end
		end
		error("no key " .. text)
	end
	local function atTruck() return root.Visible and not day().Visible and day():GetAttribute("Truck") == true end
	for _, d in { PHONE, LAPTOP, PAD } do
		evening(d)
		assert(prepared > 0 and #folder.kids > 0 and day().Visible and not root.Visible, "built while the results are read")
		assert(loaded.PadFocus.last.root == root, "the counter has the pad after the card")
		press("NEXT")
		assert(kinds[1] == "full" and not told.truck and not day():GetAttribute("Truck") and seen == 0, "nothing is offered over the cutscene")
		card.refresh() -- (cash that arrives meanwhile must not bring up the paper page)
		assert(not day().Visible and not root.Visible)
		arrived()
		assert(atTruck() and told.truck == 1 and seen == 1 and said[1] == "first")
		step(1)
		get(first(p)).Activated.fire()
		get("Buy").Activated.fire()
		assert(bought[1] == Shop.selected(), "bought through the card's own way")
		p.unlocked[bought[1]], p.cash = true, 0
		card.refresh()
		assert(not get(bought[1]) and get("Cash").Text == "$0" and not day().Visible, "the counter follows the profile")
		get("Back").Activated.fire()
		assert(day().Visible and not root.Visible and not day():GetAttribute("Truck"))
		opensAt = clock + 10
		step(1)
		assert(#kinds == 1, "BACK is not undone by the clock")
		opensAt = nil
		press("NEXT")
		assert(kinds[2] == "still" and atTruck() and told.truck == 1 and seen == 1)
		step(1)
		get("Next").Activated.fire()
		get("Next").Activated.fire()
		assert(nights == 0 and gone and not root.Visible, "it drives off first")
		cover(0.6)
		assert(not playerGui.TruckWipe, "the strips hid the truck before it could leave")
		cover(0.2)
		local wipe = playerGui.TruckWipe
		assert(wipe and #wipe.kids == 8 and wipe.kids[1].Position.X.Scale ~= wipe.kids[2].Position.X.Scale, "strips move together")
		gone()
		for i, row in wipe.kids do
			assert(row.Position.X.Scale == 0 and row.Size.X.Scale == 1 and row.Position.Y.Scale == (i - 1) / 8 and row.Size.Y.Scale == 1 / 8, "gap on camera change")
		end
		assert(nights == 1 and #folder.kids == 0)
		step(0.49)
		assert(playerGui.TruckWipe == wipe, "the wipe should hold for half a second")
		for _, row in wipe:GetChildren() do
			assert(row.Position.X.Scale == 0, "the screen uncovered early")
		end
		step(0.55)
		assert(not playerGui.TruckWipe, "strips left on screen")
		step(6)
		assert(day().Visible, "the day did not open: the card is back")
		press("NEXT")
		arrived()
		assert(atTruck())
		card.close()
		assert(stops > 0 and not root.Visible and #folder.kids == 0 and closed == 1, "the day opens: nothing left")
	end
	-- company: they stay and shop on
	evening(LAPTOP, { truckSeen = true })
	crew = true
	press("NEXT")
	assert(kinds[1] == "short")
	arrived()
	step(1)
	get("Next").Activated.fire()
	assert(nights == 1 and atTruck() == false and root.Visible and not gone, "still at the counter")
	waits, opensAt = { 1, 3 }, clock + 20
	step(0.5)
	assert(get("Wait").Visible and string.find(get("Wait").Text, "1/3") and string.find(get("Wait").Text, "next day in"))
	get(first(p)).Activated.fire()
	get("Buy").Activated.fire()
	assert(#bought == 1, "one who waits can still buy")
	card.close()
	assert(stops == 1 and not root.Visible)
	-- a partner is waiting: out they go by themselves, the short way, but not from under a minigame
	evening(LAPTOP)
	local busy = true
	H.busy = function() return busy end
	opensAt = clock + 15
	step(1)
	assert(#kinds == 0)
	busy = false
	step(0.5)
	assert(kinds[1] == "short")
	arrived()
	assert(seen == 0, "the long one is still to come")
	card.close()
	-- the next day opens during the cutscene
	evening(LAPTOP)
	press("NEXT")
	card.close()
	assert(not arrived and not root.Visible and closed == 1 and seen == 0)
	-- the title and back
	evening(LAPTOP)
	press("NEXT")
	arrived()
	card.home()
	assert(stops == 1 and day().Visible and not root.Visible and #folder.kids == 0)
	press("NEXT")
	arrived()
	assert(atTruck() and #folder.kids > 0)
	card.close()
	-- it cannot come: the paper page, as ever
	evening(LAPTOP)
	ready = false
	press("NEXT")
	press("NEXT")
	step(1)
	assert(not told.truck)
	step(1)
	assert(day().Visible and not root.Visible and told.truck == 1 and day():GetAttribute("Truck") and #kinds == 0)
	step(1)
	press("NEXT DAY")
	assert(nights == 1)
	card.close()
	-- the first closing time of all: the tour leaves the paper page out
	for _, on in { true, false } do
		evening(LAPTOP, { closingSeen = false, afterFree = 1 })
		ready = on
		local steps = 0
		while get("TourNext", H.gui) do
			steps += 1
			get("TourNext", H.gui).Activated.fire()
			step(0.1)
		end
		assert(steps == (if on then 8 else 10) and p.closingSeen and #kinds == 0, "steps: " .. steps)
		card.close()
	end
end

-- pictures ---------------------------------------------------------------------------------------------------------------------------
local function nums(cf) return table.concat({ cf:GetComponents() }, ",") end
for _, s in PICTURED do
	open(s)
	local p = profileOf(s.day, s.n, { cash = s.cash, chair = s.chair, truckSeen = s.again })
	local supplies = Config.supplies
	if s.only then -- a row of whatever, standing still, the side that is shown first
		reduced = true
		Config.supplies = function()
			local out = {}
			for _, id in s.only do table.insert(out, { item = Config.UNLOCK_BY_ID[id] or Config.GEAR_BY_ID[id], stock = true }) end
			return out
		end
	end
	arrive(p)
	if s.wait then Shop.waiting(s.wait) end
	step(1)
	if s.pick then
		get(Config.supplies(p)[s.pick].item.id).Activated.fire()
		step(1)
	end
	if s.sold then
		get("Buy").Activated.fire()
		local good = Config.UNLOCK_BY_ID[Shop.selected()]
		p.unlocked[good.id], p.cash = true, p.cash - good.price
		Shop.refresh(p)
		step(0.2)
	end
	print("shot", s.name, s.w, s.h, s.side or 0, if touch then s.top else 0, cam.FieldOfView)
	for _, m in folder.kids do
		for _, o in m:GetDescendants() do
			if PART[o.ClassName] then
				print("part", o.Name, nums(o.CFrame), o.Size.X, o.Size.Y, o.Size.Z, o.Color and str(o.Color) or "", if o.Parent == m.Thing and m.Name == Shop.selected() then 1 else 0)
			end
		end
		if m.Thing.Board then
			print("frame", "pic_" .. s.name .. "_" .. m.Name)
			dump(m.Thing.Board.Picture, 0)
		end
	end
	print("frame", s.name)
	dump(gui, 0)
	Config.supplies = supplies
end
print("ok", "truck shop: " .. #SCREENS .. " screens, finger, mouse and pad; with the closing card: buy, BACK, leave, company, title, paper page")
