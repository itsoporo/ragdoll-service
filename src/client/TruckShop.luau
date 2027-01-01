-- TruckShop: the goods on the counter of the supply truck, and the keys to look at them and buy them (design/TRUCK.md 4 and 8c).
-- It sells what the paper page of client/HudDay sells (Config.supplies) through the same H.buy. The truck itself is client/Truck.
-- Order of calls: build once per screen, stock before Truck.open, show from its onOpen, refresh when the profile changes, stop at the end.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CatalogueArt = require(script.Parent:WaitForChild("CatalogueArt"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local Seat = require(script.Parent:WaitForChild("Seat"))
local Shop = require(script.Parent:WaitForChild("HudShop"))
local ToolDefs = require(script.Parent:WaitForChild("ToolDefs"))
local Truck = require(script.Parent:WaitForChild("Truck"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local TruckRide = require(ReplicatedStorage.Shared:WaitForChild("TruckRide"))
local mesh = require(ReplicatedStorage.Shared:WaitForChild("meshes"):WaitForChild("SupplyTruck")) :: any

local C, F = Ui.C, Ui.F
local TruckShop = {}

local PLACES = 6 -- slots on the counter
local ROOM = Vector3.new(1.44, 2.05, 1.2) -- for the thing on its crate: with the crate under the bubble on a wide phone
local CRATE = 0.35
local BIGGEST = 2.4 -- a lipstick grows this many times at most
local WIDE = 1.55 -- its diagonal seen from above: it turns, 1.6 from the next one
local REACH, TOP, FRONT = 0.79, 2.55, 0.53 -- the tap area round a slot, studs: half its width, its height, how far out the front of the crate is
local HOP, APART = 0.3, 0.09 -- s: one hop, and between two things
local SOLD = 0.9 -- s the slot says SOLD before the next thing comes
local TOUCH = 44 -- pixels a finger needs
local GUARD = 0.6 -- s: the press that skipped the cutscene must not buy or leave
local HIDDEN = CFrame.new(0, -60, 0)
local HEAD = 1.14 -- studs from the middle of Fringe's head to the cheek, curls and all
local TURN = 2 * math.pi / 9 -- a slow turn: 9 s, most of it with the good side to the front
local GLOW = Color3.fromRGB(255, 240, 120) -- the outline of what is under the hand in the salon (client/Tools)
-- Which way a tool is turned at the start of that turn, radians. The rule in `put` is right for the others.
local FACE = {
	hairbrush = math.pi + 0.35, -- the bristles are on its underside
}
-- What the paper page has no line for, or only "New job!". Short: a label is 70 pixels wide on the smallest phone.
local LINE = {
	brush = "Sweeps hair off", pimples = "Pop them all", cooler = "Cures thirst", pores = "Clears pores", strips = "Unclogs noses",
	wash = "Foam and rinse", fan = "Blows hair off", clay = "Peels pores clean", mask = "Masks and cream", hottowel = "Opens pores",
	leafblower = "Blows far more", tweezers = "Picks pores fast", brows = "Cuts brow lines", teeth = "Shiny smiles", airblower = "One big blast",
	skinvac = "Sucks pores clean", makeup = "Lips and blush", massage = "Relaxes heads",
}

-- The tool an unlock is shown as: the first one that no earlier unlock brings (Facial Spa has none of its own: its picture).
local TOOL = {}
do
	local taken = {}
	for _, u in Config.UNLOCKS do
		for _, id in u.tools do
			if not taken[id] then
				taken[id], TOOL[u.id] = true, TOOL[u.id] or id
			end
		end
	end
end

local ui: any = nil -- the widgets of the screen it was built for
local goods = {} -- left to right: {id, item, stock, model, k = its place, here = CFrame, born?, lift, hopAt?, still}
local gone = {} -- {model, at = CFrame, t0}: sold, on the way to the customer
local clock, time = 0, -1 -- time = as Truck.goodsTime, but it goes on once the shop is open
local shown, shownAt = false, 0
local picked: string?, hovered: string? = nil, nil
local profile: any = nil
local fresh, greeted = false, false -- first visit ever; Fringe has said hello tonight
local glow: Highlight? = nil -- round the picked thing, one at a time
local more, quiet = nil, nil -- clock times: the second line of the first visit, the end of the bubble
local focus: GuiObject? = nil -- where a pad goes after a purchase

----------------------------------------------------------------------------------------------------
-- The things

local function place(k: number, n: number): CFrame -- the k-th of n, in the middle of the counter
	local f = (PLACES - n) / 2 + k
	local left = math.floor(f)
	return Truck.slot(left):Lerp(Truck.slot(math.min(left + 1, PLACES)), f - left)
end

local function bounds(parts: { BasePart }): (Vector3, Vector3)
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, p in parts do
		local cf, s = p.CFrame, p.Size / 2
		local x, y, z = cf.RightVector, cf.UpVector, cf.LookVector
		local half = Vector3.new(
			math.abs(x.X) * s.X + math.abs(y.X) * s.Y + math.abs(z.X) * s.Z,
			math.abs(x.Y) * s.X + math.abs(y.Y) * s.Y + math.abs(z.Y) * s.Z,
			math.abs(x.Z) * s.X + math.abs(y.Z) * s.Y + math.abs(z.Z) * s.Z
		)
		lo, hi = lo:Min(cf.Position - half), hi:Max(cf.Position + half)
	end
	return lo, hi
end

local function block(good, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Size, p.CFrame, p.Color, p.Material = size, good.model:GetPivot() * cf, color, Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = good.model
	return p
end

local function clear(good)
	for _, o in good.things do
		o:Destroy()
	end
	good.things, good.still = {}, false
end

-- The thing turns by itself, about the middle of its crate.
local function hinge(good)
	local p = good.things[1]
	p.PivotOffset = p.CFrame:ToObjectSpace(good.model:GetPivot() * CFrame.new(0, CRATE, 0))
	good.thing.PrimaryPart = p
end

-- The parts of `source` on the crate, turned to the customer and as big as the place allows. Uses `source` up.
local function put(good, source: Model, turn: CFrame?, face: number?)
	local parts = {}
	for _, p in source:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			table.insert(parts, p)
		end
	end
	assert(#parts > 0, "nothing in the model")
	local lo, hi = bounds(parts)
	local size = hi - lo
	-- tools point to -Z: the long flat ones stand on their handle, their upper side to the customer, the others are seen from the side
	local way = turn or if size.Z > 2.5 * size.Y then CFrame.Angles(0, face or 0.35, 0) * CFrame.Angles(math.pi / 2, 0, 0) else CFrame.Angles(0, face or if size.X > size.Z then -0.5 else -1.1, 0)
	for _, p in parts do
		p.CFrame = way * p.CFrame
	end
	lo, hi = bounds(parts)
	size = hi - lo
	source:ScaleTo(math.min(ROOM.X / size.X, ROOM.Y / size.Y, ROOM.Z / size.Z, WIDE / math.sqrt(size.X ^ 2 + size.Z ^ 2), BIGGEST))
	lo, hi = bounds(parts)
	local to = good.model:GetPivot() * CFrame.new(-(lo.X + hi.X) / 2, CRATE - lo.Y, -(lo.Z + hi.Z) / 2)
	clear(good)
	good.flat = false
	for _, p in parts do
		p.CFrame = to * p.CFrame
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Parent = good.thing
	end
	good.things = parts
	hinge(good)
	source:Destroy()
end

-- The drawing of the paper page on a board; grey with a padlock while it is not for sale.
local function picture(good)
	clear(good)
	local board = block(good, Vector3.new(1.5, 1.355, 0.08), CFrame.new(0, CRATE + 0.67, 0) * CFrame.Angles(-0.12, 0, 0), C.ink)
	board.Name, board.Parent = "Board", good.thing
	good.things, good.flat = { board }, true
	hinge(good)
	local gui = Ui.new("SurfaceGui", { Name = "Picture", Face = Enum.NormalId.Back, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, CanvasSize = Vector2.new(498, 450), LightInfluence = 0, Active = false, Parent = board })
	local box = Ui.frame({ Parent = gui, Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(466, 418) })
	CatalogueArt.prepare(good.id, 466, not good.stock)
	task.spawn(function()
		-- until the truck is in workspace the box has no size, and would get the smallest picture
		while board.Parent and not board:IsDescendantOf(workspace) do
			board.AncestryChanged:Wait()
		end
		for _ = 1, 10 do
			if box.AbsoluteSize.X <= 0 then
				task.wait()
			end
		end
		if box.Parent then
			Shop.illustrate(box, good.id, 1, not good.stock)
		end
	end)
end

local function dress(good)
	local gear, tool = Config.GEAR_BY_ID[good.id], TOOL[good.id]
	if good.stock and gear and gear.kind == "chair" then
		local raw = Instance.new("Model")
		good.raw = raw
		local function copy()
			put(good, raw:Clone(), CFrame.Angles(0, math.pi - 0.5, 0))
		end
		Seat.at(raw, good.id, CFrame.identity)
		copy()
		local due = false
		raw.DescendantAdded:Connect(function() -- the modelled chair took the place of the part-built one
			if not due then
				due = true
				task.defer(function()
					due = false
					if good.model.Parent then
						copy()
					end
				end)
			end
		end)
	elseif good.stock and tool then
		local model = ToolDefs.build(tool, false, function(late)
			if good.model.Parent then
				put(good, late, nil, FACE[tool])
			end
		end)
		if #model:GetChildren() > 1 then
			put(good, model, nil, FACE[tool])
		else -- its mesh is still being made
			picture(good)
		end
	else
		picture(good)
	end
end

local function make(s, k: number, n: number)
	local model = Instance.new("Model")
	model.Name = s.item.id
	local good = { id = s.item.id, item = s.item, stock = s.stock, day = s.day, model = model, thing = Instance.new("Model"), things = {}, k = k, here = place(k, n), lift = 0, turn = k * 0.35, still = false }
	local crate = block(good, Vector3.new(1.42, CRATE - 0.06, 0.95), CFrame.new(0, (CRATE - 0.06) / 2, 0), Color3.fromRGB(168, 113, 60))
	crate.Name, crate.PivotOffset = "Crate", CFrame.new(0, -(CRATE - 0.06) / 2, 0)
	model.PrimaryPart = crate
	block(good, Vector3.new(1.6, 0.1, 1.05), CFrame.new(0, CRATE - 0.05, 0), Color3.fromRGB(201, 141, 82))
	good.thing.Name, good.thing.Parent = "Thing", model
	model:PivotTo(HIDDEN)
	model.Parent = Truck.goods()
	task.spawn(function()
		local ok, why = pcall(dress, good)
		if not ok then
			warn("[TruckShop] a picture for", good.id, why)
			ok, why = pcall(picture, good)
			if not ok then
				warn("[TruckShop]", why) -- its name and price are still on the screen
			end
		end
	end)
	return good
end

local function scrap(good)
	good.model:Destroy()
	if good.raw then
		good.raw:Destroy()
	end
end

local function find(id: string?)
	for _, g in goods do
		if g.id == id then
			return g
		end
	end
	return nil
end

-- What is on the counter becomes what Config.supplies says. live = in front of the player. Returns what went (ids).
local function sync(live: boolean): { string }
	local list, old, went = Config.supplies(profile), goods, {}
	local folder = Truck.goods()
	goods = {}
	for k, s in list do
		local same = nil
		for i, g in old do
			if g.id == s.item.id and g.stock == s.stock and g.model.Parent == folder then
				same = table.remove(old, i)
				break
			end
		end
		if same then
			same.k, same.still = k, false
			if not live then
				same.here = place(k, #list)
			end
		else
			same = make(s, k, #list)
			if live then
				same.born = clock + SOLD
			end
		end
		table.insert(goods, same)
	end
	for _, g in old do
		if live and not find(g.id) then
			table.insert(went, g.id)
			table.insert(gone, { good = g, at = g.model:GetPivot(), t0 = clock })
		else
			scrap(g)
		end
	end
	return went
end

local function move(good, dt: number, n: number)
	local calm = GuiService.ReducedMotionEnabled
	local a = (time - (good.k - 1) * APART) / HOP -- (runs backwards when the truck leaves)
	if good.born then
		a = math.min(a, (clock - good.born) / HOP)
	end
	if a < 0 then
		if good.up then
			good.up, good.still = false, false
			good.model:PivotTo(HIDDEN)
		end
		return
	end
	a = if calm then 1 else math.min(a, 1)
	if not good.up then
		good.up = true
		Ui.sfx("pop", 0.3, 0.9 + 0.06 * good.k)
	end
	local on = shown and good.id == picked
	local lift = if on then 0.3 elseif shown and good.id == hovered then 0.13 else 0
	if calm and good.still and lift == good.lift then
		return
	end
	local to = place(good.k, n)
	local ease = if calm then 1 else 1 - math.exp(-12 * dt)
	if not good.still then -- the crate: it only moves when it comes, goes or makes room
		good.here = good.here:Lerp(to, ease)
		good.model:PivotTo(good.here * CFrame.new(0, math.sin(math.pi * a) * 1.1, -2 * (1 - a)))
		good.still = a >= 1 and (good.here.Position - to.Position).Magnitude < 0.003
	end
	good.lift += (lift - good.lift) * ease
	if #good.things == 0 then
		return
	end
	local float, yaw = 0, 0
	if not calm then
		good.turn += TURN * dt * (if on then 1.8 else 1)
		float = 0.07 + 0.07 * math.sin(clock * 1.3 + good.k * 1.1)
		-- a drawing has no back: it only bobs, and rocks a little while it is picked
		yaw = if good.flat then (if on then math.sin(clock * 1.8) * 0.18 else 0) else good.turn - 0.8 * math.sin(good.turn)
		local since = clock - (good.hopAt or -1)
		float += if since < HOP then math.sin(math.pi * since / HOP) * 0.35 else 0
	end
	good.thing:PivotTo(good.model:GetPivot() * CFrame.new(0, CRATE + good.lift + float, 0) * CFrame.Angles(0, yaw, 0))
end

----------------------------------------------------------------------------------------------------
-- The screen

local function short(good): number
	return good.item.price - (profile.cash or 0)
end

-- The tap areas over the things, a label on each crate, BUY below the picked one (beside BACK where that is in the way), the bubble.
-- In parts of the screen, so the size of the screen's own pixels does not matter; inside a tap area in the screen's own units.
local function lay()
	local cam = workspace.CurrentCamera
	local size, corner = ui.root.AbsoluteSize, ui.root.AbsolutePosition + GuiService:GetGuiInset()
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	ui.seen = { cam.ViewportSize, cam.FieldOfView, size, corner, cam.CFrame }
	local function at(slot: CFrame, x: number, y: number, z: number): (number, number)
		local v = cam:WorldToViewportPoint(slot * Vector3.new(x, y, z))
		return (v.X - corner.X) / size.X, (v.Y - corner.Y)
	end
	local unit = ui.back.button.AbsoluteSize.Y / ui.tall -- pixels
	if not ui.pocket then -- a computer's safe area goes up behind Roblox's own keys
		ui.cash.Position = UDim2.fromOffset(ui.edge, math.max(ui.edge, (GuiService.TopbarInset.Max.Y - corner.Y) / unit))
	end
	local width = (at(place(1, 2), REACH, 0, 0) - at(place(1, 2), -REACH, 0, 0)) * size.X / unit - 6 -- of a label
	local function long(text: string, px: number): boolean
		return (utf8.len(text) or #text) * px * 0.52 > width
	end
	local names, lines = 1, 1
	for _, g in goods do
		local key = ui.keys[g.id]
		names, lines = if long(Ui.translate(g.item.name), ui.big) then 2 else names, if long(key.adds.Text, ui.small) then 2 else lines
	end
	-- On wide phones the outer crate reaches into the lower-left corner.
	-- Keep both navigation keys together in the space below Fringe instead.
	local paired = false
	if ui.pocket then
		local right = at(place(PLACES, PLACES), REACH, 0, 0)
		local room = (1 - right) * size.X / unit - 68 - 3 * ui.edge
		paired = room >= 112
		local widthNext = if paired then math.min(190, room) else 190
		ui.next.button.Size = UDim2.fromOffset(widthNext, ui.tall)
		ui.back.button.Position = if paired then UDim2.new(1, -widthNext - 68 - 2 * ui.edge, 1, -ui.edge) else UDim2.new(0, ui.edge, 1, -ui.edge)
	end
	local back = ui.back.button.AbsolutePosition.X - ui.root.AbsolutePosition.X + ui.back.button.AbsoluteSize.X
	local limit = size.Y - ui.edge * unit
	local _, sky = at(place(1, 1), 0, TOP, 0)
	for k, g in goods do
		local slot, key = place(k, #goods), ui.keys[g.id]
		local x0, x1 = (at(slot, -REACH, 0, 0)), (at(slot, REACH, 0, 0)) -- where the thing stands: at the counter's edge the outer ones would be beside theirs
		local _, label = at(slot, 0, CRATE, FRONT)
		x0, x1 = math.max(x0, 0), math.min(x1, 1) -- (the outer two reach a little under a notch)
		local top = math.max(sky, 22 + 4 * unit)
		local tag, name, line = ui.plateOf.tag, names * ui.big * 1.34, lines * ui.small * 1.34 -- (a line is a third higher than its letters)
		local fit = math.min(1, (limit - label - 4 * unit - math.max(TOUCH, 0.65 * ui.tall * unit)) / ((tag + name + line + 6) * unit))
		tag, name, line = tag * fit, name * fit, line * fit
		local y = (label - top) / unit
		local words = tag + name + line + 6 * fit
		local on = g.id == picked
		key.button.Position = UDim2.fromScale(x0, top / size.Y)
		key.button.Size = UDim2.new(x1 - x0, 0, 0, y + words + if on then 0 else ui.plate)
		key.tag.Text = if key.ladder then "BETTER!" elseif long("NEW SERVICE", ui.plateOf.text * 1.15) then "NEW!" else "NEW SERVICE"
		key.tag.Position, key.tag.Size = UDim2.new(0.5, 0, 0, y), UDim2.new(0.9, 0, 0, tag)
		key.card.Position, key.card.Size = UDim2.new(0, 2, 0, y + tag + 2 * fit), UDim2.new(1, -4, 0, words - tag - 2 * fit)
		key.name.Size = UDim2.new(1, -6, 0, name)
		key.adds.Position, key.adds.Size = UDim2.fromOffset(3, name), UDim2.new(1, -6, 0, line)
		key.price.Position = UDim2.new(0.5, 0, 0, y + words + 3)
		key.ring.Position, key.ring.Size = UDim2.new(0, -2, 0, y + tag - 2), UDim2.new(1, 4, 0, words - tag + 4)
		if on then
			local from = label + (words + 4) * unit
			local high = math.min(ui.tall, (limit - from) / unit)
			local left = x0 * size.X + 2 * unit
			if not paired and from + high * unit > ui.back.button.AbsolutePosition.Y - ui.root.AbsolutePosition.Y - 4 * unit then
				left = math.max(left, back + 5 * unit) -- beside BACK
			end
			ui.buy.button.Position = UDim2.fromScale(left / size.X, from / size.Y)
			ui.buy.button.Size = UDim2.new(x1 - left / size.X, -2, 0, high)
		end
	end

	-- What Fringe says hangs over the goods, beside the head, its tail to the face.
	local head = TruckRide.stop(mesh) + Vector3.new(mesh.seller[1], mesh.seller[2], mesh.seller[3])
	local here = CFrame.new(head)
	local hx, hy = at(here, 0, 0, 0)
	local cheek = at(here, -HEAD, 0, 0) * size.X
	local letters = (utf8.len(ui.line.Text) or #ui.line.Text) * ui.talk * 0.54 + 36
	local right = cheek - 10 * unit
	local wide = math.min(letters * unit, right - ui.cash.AbsoluteSize.X - (ui.edge + 6) * unit)
	local high = math.clamp(sky - 6 * unit, 22, ui.talk * 2 * unit)
	local bottom = math.max(sky - 4 * unit, high)
	ui.bubble.Position, ui.bubble.Size = UDim2.fromScale(right / size.X, bottom / size.Y), UDim2.fromOffset(wide / unit, high / unit)
	local tilt = math.deg(math.atan2(hy - (bottom - high * 0.4), hx * size.X - right))
	for _, tail in ui.tails do -- a corner of a square
		tail.Rotation = tilt + 45
	end
end

local function say(moment: string)
	local text = Truck.say(moment :: any)
	ui.line.Text, ui.bubble.Visible = Ui.translate(text), text ~= ""
	lay()
	Ui.pop(ui.bubble, 0.7)
	more, quiet = nil, clock + 5
end

local function moved(): boolean
	local cam, s = workspace.CurrentCamera, ui.seen
	return not s or cam.ViewportSize ~= s[1] or cam.FieldOfView ~= s[2] or ui.root.AbsoluteSize ~= s[3] or ui.root.AbsolutePosition + GuiService:GetGuiInset() ~= s[4] or cam.CFrame ~= s[5]
end

local function pick(id: string?, quiet: boolean?)
	local good = find(id)
	if good and id ~= picked then
		good.hopAt = clock
		if not quiet then
			Ui.sfx(if Config.SFX.truck_select ~= "" then "truck_select" else "pick", 0.75)
		end
	end
	picked = if good then id else nil
	for other, key in ui.keys do
		local on = other == picked
		key.edge.Color, key.edge.Thickness, key.price.Visible = if on then GLOW else C.ink, if on then 4 else 2, not on
	end
	if glow then
		glow:Destroy()
		glow = nil
	end
	ui.buy.button.Visible = good ~= nil
	local down = ui.next.button
	if good then
		glow = Ui.new("Highlight", { Name = "Picked", Adornee = good.thing, FillTransparency = 1, OutlineColor = GLOW, DepthMode = Enum.HighlightDepthMode.Occluded, Parent = good.model })
		ui.buy.label.Text = if good.stock then Ui.format("BuyFor", "BUY %s", Ui.money(good.item.price)) else Ui.format("Day", "DAY %d", good.day)
		ui.buy.set(if good.stock and short(good) <= 0 then "stamp" else "off")
		ui.buy.button.Selectable = good.stock -- too poor: still asks, and the answer says what is missing
		down = if good.stock then ui.buy.button else down
		for side, step in { NextSelectionLeft = -1, NextSelectionRight = 1 } do
			local other = goods[good.k + step]
			ui.buy.button[side] = other and ui.keys[other.id] and ui.keys[other.id].button or nil
		end
		Truck.lookAt((place(good.k, #goods) * CFrame.new(0, 1.2, 0)).Position)
	else
		Truck.lookAt(nil)
	end
	for other, key in ui.keys do
		key.button.NextSelectionDown = if other == picked then down else ui.next.button
	end
	local up = good and ui.keys[good.id].button
	ui.buy.button.NextSelectionUp, ui.next.button.NextSelectionUp, ui.back.button.NextSelectionUp = up, up, up
	ui.buy.button.NextSelectionDown = ui.next.button
	lay()
end

-- Does it replace a tool they have by a better one?
local function better(item): boolean
	for _, ladder in Config.LADDERS do
		if (table.find(ladder, item.tools[1]) or 1) > 1 then
			return true
		end
	end
	return false
end

local function addKey(good)
	local id = good.id
	local pocket, edge = ui.pocket, Ui.stroke(2)
	local button = Ui.new("TextButton", { Name = id, Parent = ui.row, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 2 })
	local card = Ui.frame({ Name = "Card", Parent = button, BackgroundColor3 = if good.stock then C.white else C.paper2, ZIndex = 2 }, { Ui.corner(6), edge })
	local name = Ui.fitLabel(Ui.text({ Name = "ItemName", Parent = card, Position = UDim2.fromOffset(3, 0), Text = good.item.name, FontFace = F.key, TextWrapped = true, TextSize = ui.big, ZIndex = 3 }))
	local adds = Ui.fitLabel(Ui.text({ Name = "Adds", Parent = card, AutoLocalize = false, Text = if LINE[id] then Ui.translate(LINE[id]) else Shop.adds(good.item), TextSize = ui.small, TextColor3 = C.tealLo, ZIndex = 3 }))
	local ladder = good.item.job and better(good.item)
	local tag = Ui.fitLabel(Ui.text({ Name = "Tag", Parent = button, AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = if ladder then C.tealLo else C.stamp, BackgroundTransparency = 0, Text = if ladder then "BETTER!" else "NEW SERVICE",
		Visible = good.item.extra == true or ladder == true, FontFace = F.key, TextSize = ui.plateOf.text, TextColor3 = C.white, ZIndex = 3 }, { Ui.corner(4) }))
	local price = Ui.fitLabel(Ui.text({ Name = "Price", Parent = button, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.new(0.8, 0, 0, ui.plate - 4), AutoLocalize = false, BackgroundTransparency = 0, FontFace = F.key, TextSize = if pocket then 21 else 30, ZIndex = 3 }, { Ui.corner(7), Ui.stroke(2) }))
	-- a pad's ring goes round the label, not round all of the tap area
	local ring = Ui.frame({ Name = "PadRing" }, { Ui.corner(8), Ui.stroke(6, C.cuff) })
	button.SelectionImageObject = ring
	button.MouseEnter:Connect(function()
		hovered = id
	end)
	button.MouseLeave:Connect(function()
		hovered = if hovered == id then nil else hovered
	end)
	button.SelectionGained:Connect(function()
		pick(id)
	end)
	button.Activated:Connect(function()
		pick(id)
		if GuiService.SelectedObject == button and ui.buy.button.Selectable then
			GuiService.SelectedObject = ui.buy.button
		end
	end)
	ui.keys[id] = { button = button, price = price, edge = edge, card = card, name = name, adds = adds, tag = tag, ladder = ladder, ring = ring }
end

local function paint()
	for id, key in ui.keys do
		if not find(id) then
			key.button:Destroy()
			ui.keys[id] = nil
		end
	end
	for _, g in goods do
		if not ui.keys[g.id] then
			addKey(g)
		end
		local price = ui.keys[g.id].price
		local can = g.stock and short(g) <= 0
		price.Text = if g.stock then Ui.money(g.item.price) else Ui.format("Day", "DAY %d", g.day)
		price.BackgroundColor3 = if can then C.stamp elseif g.stock then Color3.fromRGB(201, 196, 214) else C.paper2
		price.TextColor3 = if can then C.paper else C.ink
		ui.keys[g.id].card.BackgroundColor3 = if g.stock then C.white else C.paper2
	end
	ui.cash.Text = Ui.money(profile.cash or 0)
	local first, any = nil, nil
	for _, g in goods do
		first = first or (g.stock and short(g) <= 0 and g.id) or nil
		any = any or (g.stock and g.id) or nil
	end
	-- nothing is picked before they pick; only a pad has to be somewhere
	local pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	pick(if find(picked) then picked elseif pad then first or any or (goods[1] and goods[1].id) else nil, true)
end

local function mayPress(): boolean
	return shown and clock - shownAt >= GUARD
end

-- parent = the screen's safe area; H = that of HudDay's card: {pocket, buy(id)}; hooks.back = to the results, hooks.next = NEXT DAY.
function TruckShop.build(parent: GuiObject, H, hooks: { back: () -> (), next: () -> () })
	if ui then
		ui.root:Destroy()
	end
	local pocket = H.pocket
	local tall, edge = if pocket then 68 else 86, if pocket then 10 else 24
	shown, focus = false, nil
	local root = Ui.frame({ Name = "TruckShop", Parent = parent, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 21 })
	ui = { root = root, pocket = pocket, keys = {}, tall = tall, edge = edge, plate = if pocket then 32 else 42, plateOf = if pocket then { tag = 20, text = 16 } else { tag = 30, text = 22 }, big = if pocket then 18 else 25, small = if pocket then 18 else 23, talk = if pocket then 20 else 30, tails = {} }
	ui.row = Ui.frame({ Name = "Goods", Parent = root, Size = UDim2.fromScale(1, 1), ZIndex = 1 })
	ui.cash = Ui.comic({ Name = "Cash", Parent = root, Position = UDim2.fromOffset(edge, if pocket then 26 else edge), Size = UDim2.fromOffset(if pocket then 170 else 300, if pocket then 42 else 76), AutoLocalize = false, Text = "", TextSize = if pocket then 32 else 60, TextColor3 = Color3.fromRGB(124, 245, 201), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, if pocket then 3 else 4)
	ui.bubble = Ui.frame({ Name = "Bubble", Parent = root, AnchorPoint = Vector2.new(1, 1), Visible = false, ZIndex = 4 })
	local thick = if pocket then 2 else 3
	local function tail(size: number, z: number, border: UIStroke?)
		table.insert(ui.tails, Ui.frame({ Name = "Tail", Parent = ui.bubble, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -2, 0.6, 0), Size = UDim2.fromOffset(size, size), BackgroundColor3 = C.white, ZIndex = z }, { border }))
	end
	local corner = if pocket then 16 else 26
	tail(corner, 1, Ui.stroke(thick))
	Ui.frame({ Name = "Body", Parent = ui.bubble, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, ZIndex = 2 }, { Ui.corner(14), Ui.stroke(thick) })
	tail(corner, 3) -- over the edge of the bubble, so the two are one shape
	ui.line = Ui.fitLabel(Ui.text({ Name = "Line", Parent = ui.bubble, AutoLocalize = false, Position = UDim2.fromOffset(10, 1), Size = UDim2.new(1, -20, 1, -2), Text = "", FontFace = F.key, TextSize = ui.talk, ZIndex = 4 }))

	local side, last = if pocket then 68 else 170, if pocket then 190 else 310
	ui.back = Ui.key({ Name = "Back", Parent = root, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, edge, 1, -edge), Size = UDim2.fromOffset(side, tall), text = "BACK", textSize = if pocket then 17 else 28, variant = "paper", ZIndex = 4, onClick = hooks.back })
	ui.next = Ui.key({ Name = "Next", Parent = root, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -edge, 1, -edge), Size = UDim2.fromOffset(last, tall), text = "NEXT DAY", textSize = if pocket then 19 else 30, ZIndex = 4, onClick = function()
		if mayPress() then
			say("bye")
			hooks.next()
		end
	end })
	Ui.beckon(ui.next)
	ui.wait = Ui.text({ Name = "Wait", Parent = root, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -edge, 1, -edge - tall - (if pocket then 4 else 10)), Size = UDim2.fromOffset(last, if pocket then 44 else 60), BackgroundColor3 = C.paper, BackgroundTransparency = 0.1, AutoLocalize = false, Text = "", FontFace = F.key, TextSize = if pocket then 17 else 24, TextColor3 = C.muted, Visible = false, ZIndex = 4 }, { Ui.corner(8) })
	Ui.fitLabel(ui.wait)

	local function ask()
		local good = find(picked)
		if good and good.stock and mayPress() then
			H.buy(good.id)
		end
	end
	ui.buy = Ui.key({ Name = "Buy", Parent = root, Size = UDim2.fromOffset(110, tall), textSize = if pocket then 19 else 28, autoLocalize = false, variant = "stamp", ZIndex = 4, onClick = ask })
	Ui.fitLabel(ui.buy.label)
	ui.buy.button.Visible = false
	ui.buy.button.Activated:Connect(function()
		if not ui.buy.enabled then -- the grey key only wobbles by itself: the shared buy path says what is missing
			ask()
		end
	end)
	PadFocus.menu(root, hooks.back, ui.buy.button)
end

-- Tonight's goods, put behind the counter. Before Truck.open; calling it again costs nothing.
function TruckShop.stock(now)
	if not shown then
		fresh = fresh or not greeted and not now.truckSeen
		profile = now
		sync(false)
	end
end

function TruckShop.show(now)
	profile = now
	sync(false)
	shown, shownAt, time = true, clock, math.max(time, Truck.goodsTime())
	ui.root.Visible = true
	picked = nil
	paint()
	if #goods == 0 then
		say("empty")
	elseif not greeted then
		say(if fresh then "first" else "again")
		more = if fresh then clock + 4 else nil
	end
	greeted, fresh = true, false
end

function TruckShop.refresh(now)
	profile = now
	if not shown then
		if #goods > 0 then
			sync(false)
		end
		return
	end
	local signs = {}
	for id, key in ui.keys do -- where they are now: a key goes with its thing
		signs[id] = key.button.Position + UDim2.new(key.button.Size.X.Scale / 2, 0, key.button.Size.Y.Scale / 2, 0)
	end
	local went = sync(true)
	local pad = GuiService.SelectedObject
	local walking = pad ~= nil and pad:IsDescendantOf(ui.root)
	paint()
	if #went == 0 then
		return
	end
	for _, id in went do
		local sign = Ui.text({ Name = "Sold", Parent = ui.root, AnchorPoint = Vector2.new(0.5, 0.5), Position = signs[id], Size = if ui.pocket then UDim2.fromOffset(104, 36) else UDim2.fromOffset(160, 60), Rotation = -6, BackgroundColor3 = C.stamp, BackgroundTransparency = 0, Text = "SOLD", FontFace = F.marker, TextSize = if ui.pocket then 24 else 40, TextColor3 = C.paper, ZIndex = 5 }, { Ui.corner(6), Ui.stroke(2) })
		Ui.pop(sign, 1.6)
		task.delay(SOLD, function()
			sign:Destroy()
		end)
	end
	say(if #goods == 0 then "empty" else "sold")
	focus = if not walking and UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad then nil elseif picked then ui.keys[picked].button else ui.next.button
end

-- "waiting for 1/3", the seconds to the next day, or nil
function TruckShop.waiting(text: string?)
	if ui then
		ui.wait.Text = text or ""
		ui.wait.Visible = ui.wait.Text ~= ""
	end
end

function TruckShop.update(dt: number)
	if #goods == 0 and #gone == 0 and not shown then
		return
	end
	clock += dt
	time = if shown then math.max(Truck.goodsTime(), time + dt) else Truck.goodsTime()
	for _, g in goods do
		move(g, dt, #goods)
	end
	for i = #gone, 1, -1 do
		local g = gone[i]
		local a = (clock - g.t0) / 0.4
		if a >= 1 or GuiService.ReducedMotionEnabled then
			scrap(g.good)
			table.remove(gone, i)
		else -- over the edge, into the customer's hands
			g.good.model:PivotTo(g.at + Vector3.new(0, math.sin(math.pi * a) * 0.9 - 3.4 * a * a, 3 * a))
		end
	end
	if not shown then
		return
	end
	if moved() then
		lay()
	end
	if more and clock >= more then
		say("first")
	elseif quiet and clock >= quiet then
		ui.bubble.Visible, quiet = false, nil
	elseif quiet and ui.pocket then -- the notices (HUD.toast) need the same strip of a phone: they go first
		local notices = ui.root.Parent:FindFirstChild("Toasts")
		ui.bubble.Visible = ui.line.Text ~= "" and not (notices and notices:FindFirstChildOfClass("Frame"))
	end
	local at = GuiService.SelectedObject
	if focus and at and at:IsDescendantOf(ui.root) then -- (the salon show may be on first: then PadFocus comes back to the key it was on)
		GuiService.SelectedObject = focus
		focus = nil
	end
end

function TruckShop.hide()
	shown, picked, hovered, more, quiet, focus = false, nil, nil, nil, nil, nil
	for _, g in goods do
		g.still = false
	end
	if glow then
		glow:Destroy()
		glow = nil
	end
	if ui then
		local at = GuiService.SelectedObject
		if at and at:IsDescendantOf(ui.root) then
			GuiService.SelectedObject = nil
		end
		ui.root.Visible, ui.bubble.Visible = false, false
		Truck.lookAt(nil)
	end
end

function TruckShop.stop()
	TruckShop.hide()
	for _, g in goods do
		scrap(g)
	end
	for _, g in gone do
		scrap(g.good)
	end
	table.clear(goods)
	table.clear(gone)
	clock, time, fresh, greeted = 0, -1, false, false
	TruckShop.waiting(nil)
end

function TruckShop.selected(): string?
	return picked
end

return TruckShop
