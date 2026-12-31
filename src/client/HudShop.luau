-- HudShop: the mail-order beauty-supply catalogue (UI_SPEC 6.15). Desktop: an open two-page spread with index tabs.
-- Phone: one item per page with tabs across the top, prev/next keys and swipe.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Repairs = require(ReplicatedStorage.Shared:WaitForChild("Repairs"))
local CatalogueArt = require(script.Parent:WaitForChild("CatalogueArt"))
local PageTurn = require(script.Parent:WaitForChild("PageTurn"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local PassKeys = require(script.Parent:WaitForChild("PassKeys"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local ToolIcon = require(script.Parent:WaitForChild("ToolIcon"))

local C, F = Ui.C, Ui.F
local Shop = {}

local SECTIONS = {
	{ id = "cuts", name = "CUTS", color = C.cuff },
	{ id = "spa", name = "SPA", color = C.glass },
	{ id = "skin", name = "SKIN", color = C.note },
	{ id = "glam", name = "GLAM", color = C.pink },
	{ id = "repairs", name = "FIX-IT", color = C.gloveHi },
	{ id = "decor", name = "DECOR", color = C.star },
	{ id = "comfy", name = "COMFY", color = C.pink },
	{ id = "hq", name = "HQ", color = C.teal },
}
local SECTION_OF = {
	starter = "cuts", taper = "cuts", highfade = "cuts", mohawk = "cuts", burstfade = "cuts", curtains = "cuts",
	kitchen = "cuts", handtrim = "cuts", clippers = "cuts", brush = "spa", hottowel = "spa", fan = "spa", leafblower = "spa", airblower = "spa", clay = "skin", tweezers = "skin", skinvac = "skin",
	wash = "spa", cooler = "spa", massage = "spa", pores = "skin", pimples = "skin", mask = "skin", strips = "skin", teeth = "skin", makeup = "glam", brows = "glam",
}
-- The two big orders say what they take; a picture and a name are enough for the rest.
local BLURB = {
	timestone = "Cash for this save.\nPass for all saves.",
	franchise = "Sell the lot, open a fresh salon. Every unlock resets; the pay bonus stays forever.",
}

-- Items in catalogue order: by section, then unlock order.
local ITEMS = {}
do
	for si, sec in SECTIONS do
		for _, u in Config.UNLOCKS do
			if SECTION_OF[u.id] == sec.id then
				table.insert(ITEMS, { u = u, section = si })
			end
		end
	end
	for _, u in Config.UNLOCKS do
		if not SECTION_OF[u.id] then
			table.insert(ITEMS, { u = u, section = 1 })
		end
	end
	-- repairs (Shared.Repairs): the supply truck brings the cheapest; same "buy" request
	for _, r in Repairs.LIST do
		table.insert(ITEMS, { u = { id = r.id, name = r.name, price = r.price, tools = {}, services = {}, repair = r }, section = #SECTIONS - 3 })
	end
	-- buyable decorations (design/SHOP.md): any order once the shop tier allows; same "buy" request
	for _, d in Config.DECOR do
		table.insert(ITEMS, { u = { id = d.id, name = d.name, price = d.price, tools = {}, services = {}, decor = d }, section = #SECTIONS - 2 })
	end
	-- chairs, then capes (one page each): in order, the starting ones are not for sale; same "buy" request
	for _, kind in { "chair", "cape" } do
		for i = 2, #Config.GEAR[kind] do
			local g = Config.GEAR[kind][i]
			table.insert(ITEMS, { u = { id = g.id, name = g.name, price = g.price, tools = {}, services = {}, gear = g }, section = #SECTIONS - 1 })
		end
	end
	-- late-game franchise (Request "franchise"): price is set per profile in itemState
	table.insert(ITEMS, { u = { id = "franchise", name = "Franchise Licence", price = Config.FRANCHISE.fee, tools = {}, services = {}, franchise = true }, section = #SECTIONS })
	-- the Time Stone: also ordered here, any time; "buy" request, or the game pass
	local stone = Config.TIME_STONE
	table.insert(ITEMS, { u = { id = stone.id, name = stone.name, price = stone.price, tools = {}, services = {}, stone = true }, section = #SECTIONS })
end

-- Item illustration (white box): the drawn picture (CatalogueArt), or if that cannot be made a simple one built from frames.
local CUT_HAIR = {
	starter = { { 0.5, 0.2, 0.62, 0.1 } },
	taper = { { 0.5, 0.2, 0.64, 0.18 } },
	highfade = { { 0.5, 0.18, 0.5, 0.2 } },
	mohawk = { { 0.5, 0.12, 0.14, 0.32 } },
	burstfade = { { 0.5, 0.2, 0.6, 0.16 }, { 0.5, 0.62, 0.8, 0.14 } },
	curtains = { { 0.34, 0.24, 0.32, 0.26 }, { 0.66, 0.24, 0.32, 0.26 } },
}
local PHOTO = { pores = "cream", sweep = "hairbrush" } -- plain picture = a photo of the tool, like every tool upgrade; sweeping (a line of the review) has no drawn one
for _, u in Config.UNLOCKS do
	PHOTO[u.id] = if u.job then u.tools[1] else PHOTO[u.id]
end
local function plainPicture(box: Instance, id: string, z: number)
	local function blob(x, y, w, h, color, r, rot)
		return Ui.frame({
			Parent = box, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h), Rotation = rot or 0,
			BackgroundColor3 = color, ZIndex = z + 2,
		}, { Ui.corner(r or UDim.new(0.5, 0)), Ui.stroke(2) })
	end
	local skin, hair = Color3.fromRGB(245, 190, 150), Color3.fromRGB(140, 80, 45)
	if CUT_HAIR[id] then
		for _, sx in { 0.27, 0.73 } do
			blob(sx, 0.56, 0.12, 0.16, skin).ZIndex = z + 1
		end
		blob(0.5, 0.58, 0.5, 0.72, skin)
		for _, h in CUT_HAIR[id] do
			blob(h[1], h[2] + (if id == "mohawk" then 0.06 else 0.06), h[3], h[4], hair, UDim.new(0.3, 0))
		end
		for _, ex in { 0.42, 0.58 } do
			local eye = blob(ex, 0.54, 0.12, 0.12, C.white)
			eye.ZIndex = z + 3
			Ui.frame({ Parent = eye, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.45, 0.45), BackgroundColor3 = C.ink, ZIndex = z + 4 }, { Ui.corner(UDim.new(0.5, 0)) })
		end
		blob(0.5, 0.66, 0.12, 0.12, skin).ZIndex = z + 3
		Ui.frame({ Parent = box, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.8), Size = UDim2.fromScale(0.18, 0.04), BackgroundColor3 = C.stamp, ZIndex = z + 3 }, { Ui.corner(UDim.new(0.5, 0)) })
	elseif id == "cooler" then
		blob(0.5, 0.3, 0.36, 0.34, C.glass)
		blob(0.5, 0.68, 0.4, 0.42, C.steel, UDim.new(0.15, 0))
		blob(0.5, 0.64, 0.08, 0.08, C.sore, UDim.new(0.2, 0)).ZIndex = z + 3
	elseif id == "wash" then
		blob(0.5, 0.58, 0.5, 0.56, C.glass, UDim.new(0.18, 0))
		blob(0.5, 0.3, 0.56, 0.14, C.glass, UDim.new(0.3, 0)).ZIndex = z + 3
	elseif PHOTO[id] then
		ToolIcon.photo(box, PHOTO[id], UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.9, 0.9), z + 2)
	elseif id == "pimples" then
		blob(0.5, 0.55, 0.64, 0.46, skin)
		blob(0.5, 0.55, 0.2, 0.22, C.note).ZIndex = z + 3
	elseif id == "mask" then
		blob(0.5, 0.55, 0.5, 0.66, Color3.fromRGB(150, 220, 160))
		blob(0.76, 0.3, 0.2, 0.24, C.paper, UDim.new(0.2, 0)).ZIndex = z + 3
	elseif id == "brows" then
		blob(0.5, 0.55, 0.64, 0.6, skin)
		blob(0.36, 0.46, 0.2, 0.12, hair, UDim.new(0.4, 0), 8).ZIndex = z + 3
		blob(0.59, 0.45, 0.09, 0.12, hair, UDim.new(0.3, 0)).ZIndex = z + 3 -- the gap is the slit
		blob(0.72, 0.46, 0.1, 0.11, hair, UDim.new(0.4, 0), 8).ZIndex = z + 3
	elseif id == "teeth" then
		for i = 1, 4 do
			blob(0.2 + i * 0.12, 0.55, 0.12, 0.24, C.white, UDim.new(0.25, 0))
		end
		blob(0.5, 0.3, 0.6, 0.1, C.glass, UDim.new(0.5, 0), 0)
	elseif id == "massage" then
		blob(0.38, 0.55, 0.34, 0.34, C.glove)
		blob(0.62, 0.55, 0.34, 0.34, C.glove).ZIndex = z + 3
	elseif id == "makeup" then
		blob(0.5, 0.36, 0.2, 0.28, C.stamp, UDim.new(0.3, 0))
		blob(0.5, 0.66, 0.26, 0.34, C.steel, UDim.new(0.12, 0)).ZIndex = z + 3
	elseif id == "plant" then
		blob(0.5, 0.74, 0.34, 0.3, C.cuff, UDim.new(0.15, 0)).ZIndex = z + 3
		for i, x in { 0.32, 0.5, 0.68 } do
			blob(x, 0.36 + (i % 2) * 0.08, 0.26, 0.4, C.teal, UDim.new(0.5, 0), (i - 2) * 25)
		end
	elseif id == "lavalamp" then
		blob(0.5, 0.48, 0.3, 0.56, C.pink, UDim.new(0.45, 0))
		blob(0.5, 0.82, 0.36, 0.14, C.steel, UDim.new(0.2, 0)).ZIndex = z + 3
	elseif id == "luckycat" then
		blob(0.5, 0.62, 0.5, 0.48, C.white, UDim.new(0.4, 0))
		blob(0.5, 0.36, 0.42, 0.34, C.white).ZIndex = z + 3
		blob(0.74, 0.4, 0.14, 0.22, C.white, UDim.new(0.5, 0), 20).ZIndex = z + 4
	elseif id == "timestone" then
		blob(0.5, 0.52, 0.62, 0.7, C.star, UDim.new(0.3, 0))
		blob(0.5, 0.52, 0.36, 0.4, Color3.fromRGB(60, 214, 110), UDim.new(0.25, 0), 45).ZIndex = z + 3
		blob(0.45, 0.45, 0.1, 0.12, C.white).ZIndex = z + 4
	elseif id == "art" or id == "neon" then
		blob(0.5, 0.52, 0.66, 0.6, if id == "neon" then C.ink else C.star, UDim.new(0.05, 0))
		blob(0.5, 0.52, 0.44, 0.38, if id == "neon" then C.pink else C.glass, UDim.new(if id == "neon" then 0.5 else 0.05, 0)).ZIndex = z + 3
	elseif id == "disco" then
		blob(0.5, 0.56, 0.56, 0.56, C.steel)
		blob(0.42, 0.48, 0.14, 0.14, C.white).ZIndex = z + 3
	elseif id == "statue" then
		blob(0.5, 0.42, 0.4, 0.42, C.star)
		blob(0.5, 0.8, 0.5, 0.16, C.ink, UDim.new(0.1, 0)).ZIndex = z + 3
	elseif Config.GEAR_BY_ID[id] and Config.GEAR_BY_ID[id].kind == "chair" then
		local color = Config.GEAR_BY_ID[id].color
		blob(0.5, 0.76, 0.1, 0.3, C.steel, UDim.new(0.1, 0))
		blob(0.5, 0.36, 0.46, 0.48, color, UDim.new(0.15, 0))
		blob(0.5, 0.62, 0.62, 0.16, color, UDim.new(0.3, 0)).ZIndex = z + 3
	elseif Config.GEAR_BY_ID[id] then
		blob(0.5, 0.3, 0.26, 0.32, skin)
		blob(0.5, 0.68, 0.7, 0.48, Config.GEAR_BY_ID[id].color, UDim.new(0.4, 0)).ZIndex = z + 3
	else
		-- claw, jukebox, fountain, piano: a cabinet with a lit window
		blob(0.5, 0.56, 0.52, 0.66, if id == "fountain" then C.glass elseif id == "piano" then C.ink else C.stamp, UDim.new(0.18, 0))
		blob(0.5, 0.44, 0.36, 0.26, C.note, UDim.new(0.3, 0)).ZIndex = z + 3
	end
end
-- locked: not for sale yet, so a grey picture with a padlock on the corner.
local function illustrate(parent: Instance, id: string, z: number, locked: boolean?)
	local box = Ui.frame({ Name = "Art", Parent = parent, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, ZIndex = z }, { Ui.corner(4), Ui.stroke(2) })
	CatalogueArt.show(box, id, z + 1, locked == true, function()
		plainPicture(box, id, z)
		if locked then
			Ui.frame({ Parent = box, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.paper2, BackgroundTransparency = 0.35, ZIndex = z + 8 }, { Ui.corner(4) })
		end
	end)
	if locked then
		local lock = Ui.frame({ Name = "Padlock", Parent = box, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.96, 0.95), Size = UDim2.fromScale(0.24, 0.32), ZIndex = z + 9 }, { Ui.new("UIAspectRatioConstraint", { AspectRatio = 0.84 }) })
		Ui.frame({ Parent = lock, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.06), Size = UDim2.fromScale(0.5, 0.66), ZIndex = 1 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(4) })
		local body = Ui.frame({ Parent = lock, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(1, 0.6), BackgroundColor3 = C.star, ZIndex = 2 }, { Ui.corner(UDim.new(0.2, 0)), Ui.stroke(2.5) })
		Ui.frame({ Parent = body, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.16, 0.5), BackgroundColor3 = C.ink, ZIndex = 3 }, { Ui.corner(UDim.new(0.5, 0)) })
	end
	return box
end
Shop.illustrate = illustrate

-- The same picture, small, for one line of a review (Orders.score step: kind and haircut style).
local ART_OF = { moisturize = "mask", thirst = "cooler" }
function Shop.icon(parent: Instance, step, px: number, pos: UDim2, z: number)
	local id = if step.kind == "haircut" then (if CUT_HAIR[step.style] then step.style else "starter") else ART_OF[step.kind] or step.kind
	local f = Ui.frame({ Parent = parent, Position = pos, Size = UDim2.fromOffset(112, 112), ZIndex = z })
	Ui.scaleOf(f).Scale = px / 112
	illustrate(f, id, 1)
	return f
end

local function betterScissors(item): boolean
	return item.tools ~= nil and table.find(Config.LADDERS.cut, item.tools[1]) ~= nil
end
local function addsLine(u)
	if u.franchise then
		return Ui.format("Franchise", "+ %d%% PAY FOREVER, unlocks reset", math.round(Config.FRANCHISE.bonus * 100))
	end
	if u.stone then
		return Ui.format("RewindTime", "+ REWIND %d SECONDS", Config.TIME_STONE.back)
	end
	local patience = if u.repair then Repairs.PATIENCE elseif u.gear and u.gear.patience then u.gear.patience - 1 else nil
	if patience then
		return Ui.format("Patience", "+%d%% patience", math.round(patience * 100))
	end
	if u.decor or u.gear then
		return Ui.format("Tips", "+$%d tips", (u.decor or u.gear).tip)
	end
	if u.price == 0 then
		return ""
	end
	return Ui.translate(if u.extra then "New job!" elseif betterScissors(u) then "Faster cuts" elseif u.job then "" else "New haircut")
end
-- Red sticker on what brings more work, so nobody buys it by surprise, and on better scissors.
function Shop.newTag(parent: Instance, item, pos: UDim2, px: number, z: number)
	local upgrade = betterScissors(item)
	if item.extra or upgrade then
		Ui.text({ Name = "NewService", Parent = parent, Position = pos, Size = UDim2.fromOffset(px * (if upgrade then 6 else 4), px + 8), Rotation = -5, BackgroundColor3 = C.stamp, BackgroundTransparency = 0,
			Text = if upgrade then "BETTER!" else "NEW!", FontFace = F.marker, TextSize = px, TextColor3 = C.paper, ZIndex = z }, { Ui.corner(4) })
	end
end

function Shop.adds(item): string -- the same line for a Config entry (unlock, gear or decoration)
	return addsLine(if item.kind then { gear = item } elseif item.covered then { repair = item } elseif item.tip then { decor = item } else item)
end

----------------------------------------------------------------------------------------------------
-- H: {gui, pocket, profile(), buy(id), franchise(), short(cash missing for the licence), onClose()}
function Shop.new(H)
	local pocket = H.pocket
	local api = { open = false }
	local root, shade
	local pageIndex = 1
	local lastOwned = {}
	local conns = {}

	-- one item row (desktop) or the whole page body (phone)
	local function allUnlocked(p)
		for _, u in Config.UNLOCKS do
			if not (p.unlocked and p.unlocked[u.id]) and u.price > 0 and not Config.hides(u, p.off) then
				return false
			end
		end
		return true
	end

	local function ownedOf(p, it)
		if it.u.franchise then
			return false
		end
		if it.u.stone then
			return p.timeStone == true or PassKeys.has("timeStone")
		end
		if it.u.decor then
			return (p.decor and p.decor[it.u.id]) == true
		end
		if it.u.gear then
			return Config.gearOf(it.u.gear.kind, p[it.u.gear.kind]).index >= it.u.gear.index
		end
		if it.u.repair then
			return Repairs.fixed(Config.tierFor(p.unlocked), p.repairs)[it.u.id] == true
		end
		return (p.unlocked and p.unlocked[it.u.id]) == true or it.u.price == 0
	end

	local function hidden(it): boolean -- a switched-off service (House Rules): its place in the book stays, without picture or name
		return Config.hides(it.u, H.profile().off)
	end

	-- owned | next (on the supply truck at closing time, the one place to buy things; of the services and tools the two to choose from) | open (licence, Time Stone: order it now) | later
	local function itemState(it)
		local p = H.profile()
		local kind
		if it.u.franchise then
			local level = p.franchise or 0
			it.u.price = Config.FRANCHISE.fee * (level + 1)
			kind = if level < Config.FRANCHISE.max and allUnlocked(p) then "open" else "later"
		elseif ownedOf(p, it) then
			kind = "owned"
		elseif it.u.stone then
			kind = "open"
		else
			kind = "later"
			for _, s in Config.supplies(p) do
				if s.item.id == it.u.id then
					kind = "next"
				end
			end
		end
		return kind, p.cash or 0
	end

	-- the licence says where the next salon opens and what the rule there is, before you order it
	local function blurb(it): string
		local level = H.profile().franchise or 0
		if it.u.franchise and level < Config.FRANCHISE.max then
			return Ui.translate(BLURB.franchise) .. "\n" .. Ui.format("Rule", "Next: %s", Ui.translate(Config.hoodLine(level + 1) :: string))
		elseif it.u.stone then
			return Ui.format("Stone", "Rewind %d seconds.", Config.TIME_STONE.back) .. "\n" .. Ui.translate(BLURB.timestone)
		end
		return Ui.translate(BLURB.franchise)
	end

	local function laterText(it, kind) -- (the padlock says the rest)
		if it.u.franchise then
			return if (H.profile().franchise or 0) >= Config.FRANCHISE.max then "franchise maxed out" else "own every page first"
		end
		return if kind == "next" then "on the truck" else ""
	end

	local function stampMark(parent, pos, size, z, animate)
		local box = Ui.frame({ Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = UDim2.fromOffset(0, size + 10), AutomaticSize = Enum.AutomaticSize.X, ZIndex = z }, {
			Ui.corner(4), Ui.stroke(3, C.tealLo), Ui.pad(10, 0),
		})
		Ui.text({ Parent = box, Size = UDim2.fromOffset(0, size + 10), AutomaticSize = Enum.AutomaticSize.X, Text = "OWNED", FontFace = F.print, TextSize = size, TextColor3 = C.tealLo, ZIndex = z })
		if animate then
			local s = Ui.scaleOf(box)
			s.Scale = 2.2
			box.Rotation = -20
			Ui.tw(s, 0.16, { Scale = 1 }, Ui.QUAD, Ui.IN)
			Ui.tw(box, 0.16, { Rotation = 0 }, Ui.QUAD, Ui.IN)
		end
		return box
	end

	local function priceBurst(parent, it, kind, size, pos, z)
		local col = if kind == "next" or kind == "open" then C.cuff else C.paper2
		local b = Ui.burst(parent, size, col, pos, Vector2.new(0.5, 0.5), z)
		Ui.text({ Parent = b.frame, Size = UDim2.fromScale(1, 1), Text = Ui.money(it.u.price), FontFace = F.till, TextSize = math.floor(size * if it.u.price < 10000 then 0.24 else 0.2), ZIndex = z + 3 })
		return b
	end

	local orderOf = setmetatable({}, { __mode = "k" }) -- [ORDER button] = item id
	local function orderKey(parent, it, cash, size, pos, anchor, z)
		local short = it.u.price - cash
		local sure = nil -- when the licence was first pressed: it takes every unlock, so it asks once
		local k
		k = Ui.key({
			Parent = parent, Size = size, Position = pos, AnchorPoint = anchor, text = "ORDER", textSize = if pocket then 24 else 22,
			variant = if short > 0 then "short" else "stamp", ZIndex = z,
			onClick = function()
				if not it.u.franchise then
					H.buy(it.u.id)
				elseif it.u.price > (H.profile().cash or 0) then
					H.short(it.u.price - (H.profile().cash or 0)) -- (not the order itself: the cash may land meanwhile, and nobody was asked yet)
				elseif not sure then
					local at = os.clock()
					sure, k.label.Text = at, "SURE?"
					task.delay(4, function()
						if sure == at then
							sure, k.label.Text = nil, "ORDER"
						end
					end)
				elseif os.clock() - sure > 0.7 then -- (not the second half of a double tap)
					sure, k.label.Text = nil, "ORDER"
					H.franchise()
				end
			end,
		})
		orderOf[k.button] = it.u.id
		return k, short
	end

	-- the Time Stone is a game pass as well
	local function passKey(parent, it, pos, z)
		local price = it.u.stone and PassKeys.price("timeStone", api.refresh)
		if price then
			return Ui.key({ Name = "Pass", Parent = parent, Size = UDim2.fromOffset(170, if pocket then 68 else 56), Position = pos, text = "OR " .. price, textSize = if pocket then 24 else 22, variant = "paper", ZIndex = z, onClick = function()
				PassKeys.buy("timeStone")
			end })
		end
	end

	local LICENCE = 60 -- its row is this much higher: a warning and the next house rule to read
	local function row(parent, it, y, w, z)
		local kind, cash = itemState(it)
		local more = if it.u.franchise then LICENCE else 0
		local r = Ui.frame({ Parent = parent, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(w, 152 + more), ZIndex = z })
		if hidden(it) then
			Ui.text({ Parent = r, Size = UDim2.new(1, 0, 1, -6), Text = "Off in House Rules", TextSize = 18, TextColor3 = C.muted, ZIndex = z + 1 })
			return
		end
		if kind == "next" then
			Ui.frame({ Parent = r, Position = UDim2.fromOffset(-10, 0), Size = UDim2.new(1, 20, 1, -6), BackgroundColor3 = C.note, BackgroundTransparency = 0.4, ZIndex = z }, { Ui.corner(4), Ui.stroke(3) })
		end
		local art = Ui.frame({ Parent = r, Position = UDim2.fromOffset(4, 12), Size = UDim2.fromOffset(124, 112), ZIndex = z + 1 })
		illustrate(art, it.u.id, z + 1, kind == "later")
		if kind ~= "owned" then
			Shop.newTag(r, it.u, UDim2.fromOffset(2, 6), 17, z + 4)
		end
		Ui.text({ Parent = r, Position = UDim2.fromOffset(144, 30), Size = UDim2.fromOffset(w - 330, 40), Text = it.u.name, FontFace = F.print, TextSize = 31, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = z + 1 })
		local pass = kind == "open" and passKey(r, it, UDim2.new(1, -350, 0, 80), z + 4)
		local big = it.u.franchise or it.u.stone
		if big then
			Ui.fitLabel(Ui.text({ Parent = r, Position = UDim2.fromOffset(144, 68), Size = UDim2.fromOffset(w - (if pass then 500 else 330), 48 + more), AutoLocalize = false, Text = blurb(it), FontFace = F.body, TextSize = 18, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = z + 1 }))
		end
		local adds = Ui.text({ Parent = r, Position = UDim2.fromOffset(144, if big then 120 + more else 74), Size = UDim2.fromOffset(w - 330, if big then 18 else 28), Visible = not pass, AutoLocalize = false, Text = addsLine(it.u), FontFace = F.key, TextSize = if big then 17 else 22, TextColor3 = C.tealLo, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = z + 1 })
		Ui.fitLabel(adds)
		Ui.frame({ Parent = r, Position = UDim2.new(0, 0, 1, -4), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.ink, BackgroundTransparency = 0.75, ZIndex = z })
		if kind == "owned" then
			stampMark(r, UDim2.new(1, -90, 0, 62), 22, z + 4, lastOwned[it.u.id] == false)
		elseif kind == "open" then
			priceBurst(r, it, kind, 96, UDim2.new(1, -90, 0, 50), z + 2)
			local _, short = orderKey(r, it, cash, UDim2.fromOffset(138, 56), UDim2.new(1, -20, 1, -16), Vector2.new(1, 1), z + 4)
			if short > 0 and not it.u.stone then
				Ui.text({ Parent = r, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -158, 0, 2), Size = UDim2.fromOffset(170, 24), AutoLocalize = false, Text = Ui.format("Short", "%s short", Ui.money(short)), FontFace = F.marker, TextSize = 20, TextColor3 = C.stamp, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = z + 4 })
			end
		else
			priceBurst(r, it, kind, 86, UDim2.new(1, -90, 0, 50), z + 2)
			Ui.text({ Parent = r, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -12), Size = UDim2.fromOffset(220, 22), Text = laterText(it, kind), TextSize = 18, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = z + 1 })
		end
	end

	-- Desktop pages: page n holds up to 4 items of one section (page 1 also carries the masthead).
	local PAGES = {}
	do
		local cur = nil
		for i, it in ITEMS do
			if not cur or cur.section ~= it.section or #cur.items == 4 then
				cur = { section = it.section, items = {}, first = i }
				table.insert(PAGES, cur)
			end
			table.insert(cur.items, it)
		end
		if #PAGES % 2 == 1 then
			table.insert(PAGES, { section = 0, items = {} })
		end
	end

	local function coupon(parent, pos, z)
		local p = H.profile()
		local box = Ui.frame({ Parent = parent, Position = pos, Size = UDim2.fromOffset(690, 112), ZIndex = z })
		Ui.dashed(box, 690, 112).ZIndex = z
		Ui.text({ Parent = box, Position = UDim2.fromOffset(24, 28), Size = UDim2.fromOffset(230, 56), Text = Ui.money(p.cash or 0), FontFace = F.till, TextSize = 48, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = z })
		local pair = Config.offers(p)
		local nu: any = pair[1]
		if not nu then -- every service is yours: then the cheapest chair, cape or decoration still for sale
			for _, it in ITEMS do
				if itemState(it) == "next" and (not nu or it.u.price < nu.price) then
					nu = it.u
				end
			end
		end
		Ui.text({ Parent = box, Position = UDim2.fromOffset(260, 24), Size = UDim2.fromOffset(410, 64), AutoLocalize = not nu, Text = if pair[2] then Ui.format("NextTwo", "next up: %s or %s", Ui.translate(nu.name), Ui.translate(pair[2].name)) elseif nu then Ui.format("Next", "next up: %s, %s", Ui.translate(nu.name), Ui.money(nu.price)) else "every page is in your salon!", TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = z })
	end

	local function drawPage(parent, index, isLeft, w, z)
		local pg = PAGES[index] or { section = 0, items = {} }
		local y = 30
		if isLeft and pg.first == 1 then
			Ui.text({ Parent = parent, Position = UDim2.fromOffset(36, y + 20), Size = UDim2.fromOffset(640, 96), Text = "The Catalogue", FontFace = F.mast, TextSize = 84, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = z })
			Ui.frame({ Parent = parent, Position = UDim2.fromOffset(40, y + 146), Size = UDim2.fromOffset(w - 80, 3), BackgroundColor3 = C.ink, ZIndex = z })
			y += 160
		end
		local sec = SECTIONS[pg.section]
		if sec then
			Ui.text({
				Parent = parent, Position = UDim2.fromOffset(40, y), Size = UDim2.fromOffset(w - 80, 32), AutoLocalize = false, Text = Ui.translate(sec.name), FontFace = F.print, TextSize = 24,
				TextColor3 = if pg.section == 1 then C.cuffLo else C.tealLo, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = z,
			})
			if not (isLeft and pg.first == 1) then
				Ui.frame({ Parent = parent, Position = UDim2.fromOffset(40, y + 36), Size = UDim2.fromOffset(w - 80, 3), BackgroundColor3 = C.ink, ZIndex = z })
			end
			y += 46
		end
		local list = Ui.frame({ Parent = parent, Position = UDim2.fromOffset(40, y), Size = UDim2.fromOffset(w - 80, 640), ZIndex = z })
		for i, it in pg.items do
			row(list, it, (i - 1) * 156 + (if i > 1 and pg.items[1].u.franchise then LICENCE else 0), w - 80, z + 1)
		end
		if not isLeft then
			coupon(parent, UDim2.fromOffset(36, 742), z + 1)
			Ui.text({ Parent = parent, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -10), Size = UDim2.fromOffset(300, 20), AutoLocalize = false, Text = tostring(math.ceil(index / 2)), FontFace = F.till, TextSize = 17, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = z })
		end
	end

	-- Phone page: one item.
	local function drawPhonePage(parent, index, z)
		local it = ITEMS[index]
		local kind, cash = itemState(it)
		local sec = SECTIONS[it.section]
		Ui.text({ Parent = parent, Position = UDim2.fromOffset(18, 6), Size = UDim2.fromOffset(300, 40), Text = "The Catalogue", FontFace = F.mast, TextSize = 32, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = z })
		Ui.text({ Parent = parent, Position = UDim2.fromOffset(18, 44), Size = UDim2.fromOffset(300, 16), AutoLocalize = false, Text = Ui.translate(sec.name), FontFace = F.till, TextSize = 13, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = z })
		Ui.text({ Name = "PageNumber", Parent = parent, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(300, 18), AutoLocalize = false, Text = index .. " / " .. #ITEMS, FontFace = F.till, TextSize = 13, TextColor3 = C.muted, ZIndex = z })
		if hidden(it) then
			Ui.text({ Parent = parent, Size = UDim2.fromScale(1, 1), Text = "Off in House Rules", TextSize = 17, TextColor3 = C.muted, ZIndex = z })
			return
		end
		local art = Ui.frame({ Parent = parent, Position = UDim2.fromOffset(18, 70), Size = UDim2.fromOffset(150, 136), ZIndex = z + 1 })
		illustrate(art, it.u.id, z + 1, kind == "later")
		if kind ~= "owned" then
			Shop.newTag(parent, it.u, UDim2.fromOffset(20, 66), 16, z + 4)
		end
		local itemName = Ui.text({ Parent = parent, Position = UDim2.fromOffset(184, 74), Size = UDim2.fromOffset(330, 44), Text = it.u.name, FontFace = F.print, TextSize = 34, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = z })
		if it.u.franchise or it.u.stone then
			local about = Ui.text({ Parent = parent, Position = UDim2.fromOffset(184, 118), Size = UDim2.fromOffset(338, if it.u.franchise then 80 else 60), AutoLocalize = false, Text = blurb(it), FontFace = F.body, TextSize = 15, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = z })
			if it.u.franchise then Ui.fitLabel(about) end
		end
		local benefit = Ui.text({ Parent = parent, Position = UDim2.fromOffset(184, if it.u.franchise then 200 elseif it.u.stone then 184 else 122), Size = UDim2.fromOffset(330, 36), Visible = not it.u.stone or kind ~= "open", AutoLocalize = false, Text = addsLine(it.u), FontFace = F.key, TextSize = 20, TextColor3 = C.tealLo, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = z })
		Ui.fitLabel(itemName)
		Ui.fitLabel(benefit)
		if kind == "owned" then
			stampMark(parent, UDim2.fromOffset(640, 120), 24, z + 4, lastOwned[it.u.id] == false)
		else
			priceBurst(parent, it, kind, 96, UDim2.fromOffset(622, 66), z + 1)
			if kind == "open" then
				local _, short = orderKey(parent, it, cash, UDim2.fromOffset(170, 68), UDim2.fromOffset(622, 138), Vector2.new(0.5, 0), z + 3)
				passKey(parent, it, UDim2.fromOffset(184, 184), z + 3)
				Ui.text({
					Parent = parent, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(610, 211), Size = UDim2.fromOffset(176, 44), TextWrapped = true,
					AutoLocalize = false, Text = if short > 0 then Ui.format("Short", "%s short", Ui.money(short)) else Ui.format("Balance", "you have %s", Ui.money(cash)), FontFace = if short > 0 then F.marker else F.pen,
					TextSize = 17, TextColor3 = if short > 0 then C.stamp else C.ink, ZIndex = z + 3,
				})
			else
				Ui.text({ Parent = parent, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(640, 150), Size = UDim2.fromOffset(240, 22), Text = laterText(it, kind), TextSize = 17, TextColor3 = C.muted, ZIndex = z + 3 })
			end
		end
	end

	local book
	local function noteOwned()
		local p = H.profile()
		for _, it in ITEMS do
			lastOwned[it.u.id] = ownedOf(p, it)
		end
	end
	local function redraw()
		book.refresh()
		noteOwned()
	end

	-- the pictures one turn away, ready before the page is turned
	local function lookAhead()
		local px = (if pocket then 150 else 124) * root.AbsoluteSize.X / root.Size.X.Offset
		for _, i in if pocket then { pageIndex + 1, pageIndex - 1 } else { pageIndex + 2, pageIndex + 3, pageIndex - 2, pageIndex - 1 } do
			for _, it in if pocket then { ITEMS[i] } else (PAGES[i] or { items = {} }).items do
				if not hidden(it) then
					CatalogueArt.prepare(it.u.id, px, itemState(it) == "later")
				end
			end
		end
	end

	local shelf = nil
	local function looked() -- the shelf now open and the Robux price on it, for the funnels
		for i = pageIndex, pageIndex + (if pocket then 0 else 1) do
			local at = (if pocket then ITEMS else PAGES)[i]
			for _, it in if not at then {} elseif pocket then { at } else at.items do
				if it.u.stone then
					PassKeys.offered("timeStone")
				end
			end
			local sec = at and SECTIONS[at.section] -- (a blank page has none)
			if sec and sec.id ~= shelf and H.marker then
				shelf = sec.id
				H.marker("shelf", shelf)
			end
		end
	end

	local function turnTo(i)
		local count = if pocket then #ITEMS else #PAGES
		i = math.clamp(i, 1, count - (if pocket then 0 else 1))
		if not pocket then
			i = i - (i - 1) % 2
		end
		if i == pageIndex then
			return
		end
		pageIndex = i
		Ui.sfx("towel", 0.4, 1.6)
		book.turn(i)
		noteOwned()
		looked()
	end

	local function sectionPage(si)
		if pocket then
			for i, it in ITEMS do
				if it.section == si then
					return i
				end
			end
		else
			for i, pg in PAGES do
				if pg.section == si then
					return i
				end
			end
		end
		return 1
	end

	local function close()
		if not api.open then
			return
		end
		if H.marker then H.marker("close") end
		api.open = false
		for _, c in conns do
			c:Disconnect()
		end
		conns = {}
		local r = root
		shade:Destroy()
		Ui.tw(r, 0.25, { Position = r.Position + UDim2.fromOffset(0, 900) }, Ui.QUAD, Ui.IN)
		task.delay(0.25, function()
			r:Destroy()
		end)
		H.onClose()
	end
	api.close = close

	function api.show(itemId: string?)
		if api.open then
			close()
			return
		end
		api.open = true
		if H.marker then H.marker("catalogue") end
		local nu = Config.offers(H.profile())[1]
		local target = itemId or (nu and nu.id)
		pageIndex = 1
		if target then
			for i, pg in PAGES do
				for rowIndex, it in pg.items do
					if it.u.id == target then
						pageIndex = if pocket then pg.first + rowIndex - 1 else i - (i - 1) % 2
						break
					end
				end
			end
		end
		local W, Hh = if pocket then 780 else 1568, if pocket then 292 else 920
		-- one paper at a time: the HUD under it goes dark, and a click there closes the book
		shade = Ui.new("TextButton", { Name = "Shade", Parent = H.gui, Size = UDim2.new(1, 200, 1, 200), Position = UDim2.fromOffset(-100, -100), Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = C.ink, BackgroundTransparency = 0.4, ZIndex = 37 })
		shade.Activated:Connect(close)
		root = Ui.frame({ Name = "Catalogue", Parent = H.gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, if pocket then 30 else 10), Size = UDim2.fromOffset(W, Hh), ZIndex = 40 })
		root.Active = true -- blank paper must not pass clicks through to the HUD behind it
		Ui.frame({ Parent = root, Position = UDim2.fromOffset(if pocket then -12 else 0, if pocket then -12 else 0), Size = UDim2.new(1, if pocket then 24 else 0, 1, if pocket then 24 else 0), Rotation = if pocket then 0 else -0.8, BackgroundColor3 = C.tealLo, ZIndex = 39 }, { Ui.corner(if pocket then 18 else 24), Ui.stroke(4) })
		Ui.frame({ Parent = root, Position = UDim2.fromOffset(12, 12), Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.ink, BackgroundTransparency = 0.65, ZIndex = 38 }, { Ui.corner(24) })
		local touchStart
		book = PageTurn.new({
			root = root, at = pageIndex, h = if pocket then Hh else Hh - 36,
			left = if pocket then nil else { x = 18, y = 18, w = 770 },
			right = if pocket then { x = 0, y = 0, w = W } else { x = 790, y = 14, w = 760 },
			draw = function(i, side, parent)
				if pocket then
					drawPhonePage(parent, i, 3)
				elseif side == "L" then
					drawPage(parent, i, true, 770, 3)
				else
					drawPage(parent, i + 1, false, 760, 3)
				end
			end,
			onInput = function(input)
				if pocket and input.UserInputType == Enum.UserInputType.Touch then
					touchStart = input.Position
				end
			end,
			onSettled = lookAhead,
		})
		if not pocket then -- the dip at the spine
			Ui.frame({ Parent = root, Position = UDim2.fromOffset(760, 18), Size = UDim2.fromOffset(60, Hh - 36), BackgroundColor3 = C.ink, ZIndex = 58 }, {
				Ui.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(1, 1) }) }),
			})
		end

		-- index tabs: stuck between the cover and the pages, and pulled further out under the pointer
		for si, sec in SECTIONS do
			local size = if pocket then UDim2.fromOffset(76, 68) else UDim2.fromOffset(84, 88)
			local at = if pocket then UDim2.fromOffset(18 + (si - 1) * 84, -62) else UDim2.new(1, -42, 0, 68 + (si - 1) * 96)
			local tab = Ui.new("TextButton", {
				Name = "Section_" .. sec.id, Parent = root, AutoButtonColor = false, Text = "", BackgroundColor3 = sec.color, BorderSizePixel = 0, ZIndex = 40,
				Size = size, Position = at,
			}, { Ui.corner(10), Ui.stroke(3) })
			Ui.text({
				Parent = tab, AnchorPoint = Vector2.new(0.5, 0.5), Position = if pocket then UDim2.fromScale(0.5, 0.5) else UDim2.new(0.5, 8, 0.5, 0), Size = UDim2.fromOffset(if pocket then 74 else 96, 40),
				Rotation = if pocket then 0 else 90, Text = sec.name, FontFace = F.print, TextSize = if pocket then 19 else 24, ZIndex = 1,
			})
			local function pull(out: number)
				Ui.tw(tab, 0.18, {
					Size = size + (if pocket then UDim2.fromOffset(0, out) else UDim2.fromOffset(out, 0)),
					Position = if pocket then at - UDim2.fromOffset(0, out) else at,
				}, Ui.BACK)
			end
			for signal, out in { MouseEnter = 22, MouseLeave = 0, SelectionGained = 22, SelectionLost = 0 } do
				tab[signal]:Connect(function()
					pull(if pocket then math.min(out, 12) else out)
				end)
			end
			tab.Activated:Connect(function()
				turnTo(sectionPage(si))
			end)
		end

		-- close key + ESC keycap, prev/next keys
		local cs = if pocket then 68 else 64
		local closeKey = Ui.key({ Parent = root, Size = UDim2.fromOffset(cs, cs), round = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, if pocket then -38 else 0, 0, if pocket then -44 else -4), ZIndex = 60, onClick = close })
		Ui.glyph(closeKey.face, "cross", math.floor(cs * 0.4), C.ink, nil, 66)
		if not pocket then
			Ui.keycap(root, Ui.forPad(Enum.KeyCode.ButtonB, "X"), UDim2.new(1, -42, 0, -21), 34, Vector2.new(1, 0), 60) -- ESC belongs to the Roblox menu
		end
		local kw, kh = if pocket then 68 else 64, if pocket then 68 else 58
		local prev = Ui.key({ Parent = root, Size = UDim2.fromOffset(kw, kh), Position = if pocket then UDim2.new(0, 10, 1, -10) else UDim2.new(0, -40, 1, -20), AnchorPoint = Vector2.new(if pocket then 0 else 0.5, 1), ZIndex = 60, onClick = function()
			turnTo(pageIndex - (if pocket then 1 else 2))
		end })
		Ui.glyph(prev.face, "left", 24, C.ink, nil, 66)
		local nextK = Ui.key({ Name = "NextPage", Parent = root, Size = UDim2.fromOffset(kw, kh), Position = if pocket then UDim2.new(1, -10, 1, -10) else UDim2.new(1, 40, 1, -20), AnchorPoint = Vector2.new(if pocket then 1 else 0.5, 1), ZIndex = 60, onClick = function()
			turnTo(pageIndex + (if pocket then 1 else 2))
		end })
		Ui.glyph(nextK.face, "right", 24, C.ink, nil, 66)

		-- swipe to turn (phone) and keys (desktop)
		if pocket then
			table.insert(conns, UserInputService.InputEnded:Connect(function(input)
				if touchStart and input.UserInputType == Enum.UserInputType.Touch then
					local dx = input.Position.X - touchStart.X
					touchStart = nil
					if math.abs(dx) > 60 then
						turnTo(pageIndex + (if dx < 0 then 1 else -1))
					end
				end
			end))
		end
		table.insert(conns, UserInputService.InputBegan:Connect(function(input)
			local kc = input.KeyCode
			if GuiService.MenuIsOpen or (GuiService.SelectedObject and not GuiService.SelectedObject:IsDescendantOf(root)) then
				return
			elseif kc == Enum.KeyCode.X then
				close()
			elseif kc == Enum.KeyCode.PageDown or kc == Enum.KeyCode.ButtonR1 then
				turnTo(pageIndex + (if pocket then 1 else 2))
			elseif kc == Enum.KeyCode.PageUp or kc == Enum.KeyCode.ButtonL1 then
				turnTo(pageIndex - (if pocket then 1 else 2))
			end
		end))

		table.insert(conns, PassKeys.changed("timeStone", api.refresh))
		PadFocus.menu(root, close, closeKey.button)
		api.closeButton = closeKey.button
		noteOwned()
		shelf = nil
		looked()
		lookAhead()
		-- rises from below, swinging straight (only the cover under the pages stays crooked)
		local rest = root.Position
		root.Position = rest + UDim2.fromOffset(0, 900)
		root.Rotation = -6
		Ui.tw(root, 0.4, { Position = rest, Rotation = 0 }, Ui.BACK)
		Ui.sfx("whoosh", 0.5, 0.8)
	end

	function api.refresh()
		if not api.open then
			return
		end
		local ordered = orderOf[GuiService.SelectedObject]
		redraw()
		if ordered then
			for _, o in root:GetDescendants() do
				if orderOf[o] == ordered then
					return
				end
			end
			GuiService.SelectedObject = api.closeButton -- bought: a second A must not order the neighbour
		end
	end

	function api.destroy()
		if api.open and H.marker then H.marker("close") end
		if root then
			root:Destroy()
			shade:Destroy()
		end
		for _, c in conns do
			c:Disconnect()
		end
		api.open = false
	end

	return api
end

return Shop
