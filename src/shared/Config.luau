-- Shared tuning and layout. Pure data plus two layout helpers; safe on server and client.
local Config = {}

-- Seat CFrames: customer mesh origin (bust base). Customer faces -Z of the CFrame, toward the stylist.
local SEAT_Y = 2.6
local CHAIR_GAP = 20
Config.CHAIRS = {
	CFrame.new(0, SEAT_Y, 0),
	CFrame.new(-CHAIR_GAP, SEAT_Y, 0),
	CFrame.new(CHAIR_GAP, SEAT_Y, 0),
}

-- Stylist stands this far in front of the customer.
Config.STYLIST_DIST = 3.2
-- Stylist camera, relative to a chair CFrame, looking at the head (head centre ~2.9 above the bust origin).
-- A little above the head, looking down: the scalp is in view and a hand working on top stays on screen.
Config.EYE = CFrame.lookAt(Vector3.new(0, 4.3, -Config.STYLIST_DIST), Vector3.new(0, 2.6, 0))

-- Yaw steps around the stylist spot; A turns left (+90 degrees each).
Config.VIEWS = { "front", "left", "back", "right" }
Config.VIEW_YAW = { front = 0, left = math.pi / 2, back = math.pi, right = -math.pi / 2 }

-- Customers walk in from here (world space, floor level, facing into the salon).
Config.DOOR = CFrame.new(0, 0, -17)

-- Floor-level waypoints from the door to a seat, going around the station benches (seat last).
function Config.walkPath(chairIndex: number): { Vector3 }
	local seat = Config.CHAIRS[chairIndex].Position
	local side = if seat.X > 0 then -1 else 1 -- walk down the aisle nearest the room centre
	local aisle = seat.X + side * 6.5
	return {
		Config.DOOR.Position,
		Vector3.new(aisle, 0, -11),
		Vector3.new(aisle, 0, 3.5),
		Vector3.new(seat.X, 0, 3.5),
		Vector3.new(seat.X, 0, seat.Z),
	}
end

-- Station ring: benches sit BENCH_DIST from the stylist, bench top BENCH_TOP above the seat origin.
Config.BENCH_DIST = 3.6
Config.BENCH_TOP = 1.2

-- view: which bench (left = hair, right = skincare, back = cooler + register). slot: position on that bench
-- (1-6 front row, 7-12 raised back row). unlock: Config.UNLOCKS id (also: another one that brings it too).
-- after: the tool it replaces: they share a slot and a key, and only the best one owned lies there (Config.rung).
Config.TOOLS = {
	{ id = "clippers", name = "Electric Clippers", view = "left", slot = 1, unlock = "clippers", after = "handtrimmer" },
	{ id = "scissors", name = "Kitchen Scissors", view = "left", slot = 2, unlock = "kitchen", after = "safetyscissors" },
	{ id = "spray", name = "Spray Bottle", view = "left", slot = 3, unlock = "starter" },
	{ id = "towel", name = "Towel", view = "right", slot = 1, unlock = "wash" },
	{ id = "foam", name = "Foam", view = "right", slot = 2, unlock = "wash" },
	{ id = "rinse", name = "Rinse Bottle", view = "right", slot = 3, unlock = "wash" },
	{ id = "suction", name = "Skin Vacuum", view = "right", slot = 4, unlock = "skinvac" },
	{ id = "extractor", name = "Tweezers", view = "right", slot = 5, unlock = "tweezers" },
	{ id = "maskbrush", name = "Clay Mask", view = "right", slot = 6, unlock = "clay", also = "mask" },
	{ id = "cream", name = "Face Cream", view = "right", slot = 7, unlock = "pores", also = "mask" },
	{ id = "toothbrush", name = "Toothbrush", view = "right", slot = 8, unlock = "teeth" },
	{ id = "lipstick", name = "Lipstick", view = "right", slot = 9, unlock = "makeup" },
	{ id = "blush", name = "Blush", view = "right", slot = 10, unlock = "makeup" },
	{ id = "shadow", name = "Eyeshadow", view = "right", slot = 11, unlock = "makeup" },
	{ id = "cup", name = "Water Cup", view = "back", slot = 1, unlock = "cooler" },
	{ id = "trimmer", name = "Brow Trimmer", view = "left", slot = 4, unlock = "brows" },
	{ id = "browpencil", name = "Brow Pencil", view = "left", slot = 5, unlock = "brows" },
	{ id = "safetyscissors", name = "Safety Scissors", view = "left", slot = 2, unlock = "starter" },
	{ id = "handtrimmer", name = "Hand Trimmer", view = "left", slot = 1, unlock = "handtrim" },
	{ id = "hairbrush", name = "Brush", view = "back", slot = 2, unlock = "starter" },
	{ id = "fan", name = "Hand Fan", view = "back", slot = 2, unlock = "fan", after = "hairbrush" },
	{ id = "leafblower", name = "Leaf Blower", view = "back", slot = 2, unlock = "leafblower", after = "fan" },
	{ id = "airblower", name = "Pressure Blower", view = "back", slot = 2, unlock = "airblower", after = "leafblower" },
}
Config.TOOL_BY_ID = {}
for _, t in Config.TOOLS do
	Config.TOOL_BY_ID[t.id] = t
end
for _, t in Config.TOOLS do
	if t.after then
		Config.TOOL_BY_ID[t.after].next = t.id
	end
end
function Config.owns(t, unlocked): boolean
	return unlocked[t.unlock] == true or (t.also ~= nil and unlocked[t.also] == true)
end
-- The tool that lies in this one's slot: the best one owned, or (still locked) the first of them.
function Config.rung(id: string, unlocked): string
	local first = Config.TOOL_BY_ID[id]
	while first.after do
		first = Config.TOOL_BY_ID[first.after]
	end
	local best, t = first, first
	while t do
		best = if Config.owns(t, unlocked) then t else best
		t = Config.TOOL_BY_ID[t.next]
	end
	return best.id
end
-- In the tool panel and the tray: owned, and nothing better has taken its place.
function Config.usable(t, unlocked): boolean
	return Config.owns(t, unlocked) and Config.rung(t.id, unlocked) == t.id
end
-- The upgrade ladders, worst tool first: any of them does the job. skin = blackheads, pores and pimples.
Config.LADDERS = {
	cut = { "safetyscissors", "scissors", "handtrimmer", "clippers" },
	sweep = { "hairbrush", "fan", "leafblower", "airblower" },
	skin = { "cream", "maskbrush", "extractor", "suction" },
}
function Config.bestOf(ladder: string, unlocked): string
	local list = Config.LADDERS[ladder]
	for i = #list, 2, -1 do
		if Config.owns(Config.TOOL_BY_ID[list[i]], unlocked) then
			return list[i]
		end
	end
	return list[1]
end
-- The tool panel, in the order shown, and the key that takes each one, with its KeyCode name if that differs ("hands" = put the tool down). None of them is used
-- elsewhere in play; tools that share a slot share a key. (TOOLS itself keeps its order: a tool's index goes over the network.)
Config.TOOL_KEYS = {
	{ "hands", "G" }, { "handtrimmer", "Z" }, { "clippers", "Z" }, { "safetyscissors", "V" }, { "scissors", "V" }, { "spray", "S" },
	{ "hairbrush", "X" }, { "fan", "X" }, { "leafblower", "X" }, { "airblower", "X" },
	{ "trimmer", "W" }, { "browpencil", "8", "Eight" }, { "foam", "B" }, { "rinse", "N" }, { "towel", "M" },
	{ "suction", "T" }, { "extractor", "Y" }, { "toothbrush", "U" }, { "maskbrush", "I" }, { "cream", "O" }, { "cup", "P" },
	{ "lipstick", "J" }, { "blush", "K" }, { "shadow", "L" },
}
Config.TOOL_KEY = {}
for _, k in Config.TOOL_KEYS do
	Config.TOOL_KEY[k[1]] = k[2]
end

-- Bought in this order (each needs the previous one). services: haircut styles and service kinds it enables.
-- day: the supply truck carries it from the close of that day on (Config.inStock); new kit is only sold between days.
-- Skincare and tools are spread through the hair styles; each shop tier opens on a skincare unlock (design/reviews/repeatable-r0.md).
-- Tool upgrades (rungs of Config.LADDERS) sell no service; job = what the first customer after the purchase wants done with them.
Config.UNLOCKS = {
	{ id = "starter", name = "Starter Kit", day = 0, price = 0, tools = { "safetyscissors", "spray", "hairbrush" }, services = { "buzz", "lowfade" } },
	{ id = "kitchen", name = "Kitchen Scissors", day = 1, price = 30, tools = { "scissors" }, services = {}, job = "haircut" },
	{ id = "wash", name = "Face Wash + Towel", day = 2, price = 50, tools = { "foam", "rinse", "towel" }, services = { "wash" } },
	{ id = "fan", name = "Hand Fan", day = 3, price = 75, tools = { "fan" }, services = {}, job = "haircut" },
	{ id = "pores", name = "Pore Care", day = 4, price = 110, tools = { "cream" }, services = { "pores" } },
	{ id = "taper", name = "Taper", day = 5, price = 140, tools = {}, services = { "taper" } },
	{ id = "handtrim", name = "Hand Trimmer", day = 6, price = 170, tools = { "handtrimmer" }, services = {}, job = "haircut" },
	{ id = "cooler", name = "Water Cooler", day = 7, price = 200, tools = { "cup" }, services = { "thirst" } },
	{ id = "clay", name = "Clay Mask", day = 8, price = 230, tools = { "maskbrush" }, services = {}, job = "pores" },
	{ id = "highfade", name = "High Fade", day = 9, price = 265, tools = {}, services = { "highfade" } },
	{ id = "pimples", name = "Pimple Popping", day = 10, price = 300, tools = {}, services = { "pimples" } },
	{ id = "clippers", name = "Electric Clippers", day = 11, price = 345, tools = { "clippers" }, services = {}, job = "haircut" },
	{ id = "leafblower", name = "Leaf Blower", day = 12, price = 390, tools = { "leafblower" }, services = {}, job = "haircut" },
	{ id = "mohawk", name = "Mohawk", day = 13, price = 430, tools = {}, services = { "mohawk" } },
	{ id = "tweezers", name = "Tweezers", day = 14, price = 470, tools = { "extractor" }, services = {}, job = "pores" },
	{ id = "brows", name = "Eyebrow Slits", day = 15, price = 510, tools = { "trimmer", "browpencil" }, services = { "brows" } },
	{ id = "mask", name = "Facial Spa", day = 16, price = 560, tools = { "maskbrush", "cream" }, services = { "mask", "moisturize" } },
	{ id = "teeth", name = "Teeth Cleaning", day = 17, price = 620, tools = { "toothbrush" }, services = { "teeth" } },
	{ id = "airblower", name = "Pressure Blower", day = 18, price = 680, tools = { "airblower" }, services = {}, job = "haircut" },
	{ id = "burstfade", name = "Burst Fade", day = 19, price = 750, tools = {}, services = { "burstfade" } },
	{ id = "skinvac", name = "Skin Vacuum", day = 20, price = 830, tools = { "suction" }, services = {}, job = "pores" },
	{ id = "massage", name = "Head Massage", day = 21, price = 940, tools = {}, services = { "massage" } },
	{ id = "makeup", name = "Makeup", day = 22, price = 1100, tools = { "lipstick", "blush", "shadow" }, services = { "makeup" } },
	{ id = "curtains", name = "Curtains", day = 23, price = 1350, tools = {}, services = { "curtains" } },
}
Config.UNLOCK_BY_ID = {}
for i, u in Config.UNLOCKS do
	u.index = i
	Config.UNLOCK_BY_ID[u.id] = u
end

Config.GUARDS = { 0.05, 0.2, 0.4, 0.6, 0.8 }

-- Asset ids filled in by the audio pass; "" = silent.
Config.SFX = {}
for _, n in string.split("clipper_loop clipper_cut scissors foam_loop rinse_loop towel suction_loop suction_pop squeeze pop mask_spread mask_peel cream_rub brush_teeth pick lipstick powder gulp spray slap boing grab drop whoosh giggle gasp grumble happy hum snore chomp ding cash register bell ambience", " ") do
	Config.SFX[n] = ""
end
-- Music (music_<SHOP_TIERS id>), jingles, variations (<name>_2/_3), extras.
for _, n in string.split("music_dump music_clean music_stylish music_luxury jingle_five_star jingle_one_star jingle_unlock jingle_shift_start clipper_cut_2 clipper_cut_3 pop_2 pop_3 slap_2 slap_3 scissors_2 scissors_3 flies_loop drip_loop fluorescent_buzz_loop chandelier_chime peel_long tooth_sparkle spill_splash boop clap sneeze", " ") do
	Config.SFX[n] = ""
end

-- Customer voices (client/Voice.luau): <voice>_<kind>. While a voice's ids are empty, Roblox text-to-speech speaks instead.
for _, v in { "squeaky", "bubbly", "gruff", "nasal" } do
	for _, k in string.split("babble babble_2 babble_3 happy grumble ooh hum ouch scream gasp giggle aah yuck drink", " ") do
		Config.SFX[v .. "_" .. k] = ""
	end
end

-- Stylist spot for a chair: at seat-origin height, looking at the customer (-Z = toward the chair).
function Config.stylistCFrame(chairIndex: number): CFrame
	return Config.CHAIRS[chairIndex] * CFrame.new(0, 0, -Config.STYLIST_DIST) * CFrame.Angles(0, math.pi, 0)
end

-- Centre of a bench top surface for a view ("left" | "right" | "back"); -Z points away from the stylist.
function Config.benchCFrame(chairIndex: number, view: string): CFrame
	return Config.stylistCFrame(chairIndex)
		* CFrame.Angles(0, Config.VIEW_YAW[view], 0)
		* CFrame.new(0, Config.BENCH_TOP, -Config.BENCH_DIST)
end

-- Resting spot of a tool (id or TOOLS entry): on the bench surface, Y up, -Z pointing away from the stylist.
function Config.toolCFrame(chairIndex: number, tool): CFrame
	local t = if type(tool) == "string" then Config.TOOL_BY_ID[tool] else tool
	local row = if t.slot > 6 then 1 else 0
	local col = (t.slot - 1) % 6
	local x0 = if t.view == "back" then -1.2 else -2.75 -- back counter: cooler sits on the left end
	return Config.benchCFrame(chairIndex, t.view) * CFrame.new(x0 + col * 1.1, row * 0.7, row * -0.75 + 0.2)
end

-- Shop building look (design/SHOP.md): the highest tier whose `from` unlock is owned.
-- pay: order price multiplier (nicer shop, richer customers). target: per-player cash goal of a day with 8 customers (Config.dayTarget).
Config.SHOP_TIERS = {
	{ id = "dump", name = "The Dump", from = "starter", pay = 1.0, target = 160 },
	{ id = "clean", name = "Corner Shop", from = "pores", pay = 1.2, target = 280 },
	{ id = "stylish", name = "Studio Salon", from = "mask", pay = 1.35, target = 400 },
	{ id = "luxury", name = "Floppy Grand Spa", from = "makeup", pay = 1.5, target = 500 },
}
function Config.tierFor(unlocked): number
	local tier = 1
	for i, t in Config.SHOP_TIERS do
		if unlocked and unlocked[t.from] then
			tier = i
		end
	end
	return tier
end

-- The campaign: a shift is a numbered day with customers[day] customers per chair (the last entry from then on). Reaching the
-- day's goal pays `bonus` of what you earned that day. Every day somebody worked in counts, goal or not.
Config.SHIFT = { customers = { 3, 3, 4, 4, 5, 5, 6 }, bonus = 0.25, coopShare = 0.3 }
function Config.daySize(day: number): number
	local list = Config.SHIFT.customers
	return list[math.clamp(day, 1, #list)]
end
-- Per-player goal, to the nearest $5: raised in co-op by the share earned from the other chairs.
function Config.dayTarget(tier: number, day: number, chairs: number): number
	local target = Config.SHOP_TIERS[tier].target * Config.daySize(day) / 8 * (1 + Config.SHIFT.coopShare * (chairs - 1))
	return math.floor(target / 5 + 0.5) * 5
end
-- profile.day = the day a player is on: closing day N makes it N + 1, and the truck then sells what is marked N.
function Config.inStock(u, day: number?): boolean
	return (day or 1) > u.day
end
-- The day for a save from before days were counted: never earlier than what it already owns, or its visits, would take.
function Config.startDay(unlocked, served: number?): number
	local day = 1 + (served or 0) // 8
	for id in unlocked do
		day = math.max(day, (Config.UNLOCK_BY_ID[id] or { day = 0 }).day + 1)
	end
	return day
end
-- Late-game sink: with every unlock owned, pay `fee` x (level + 1) to reset unlocks for +bonus pay per level.
Config.FRANCHISE = { fee = 3000, bonus = 0.1, max = 10 }

-- Where each franchise opens (level 1, 2, ...; after the last one they come round again). The first salon has none.
-- kit: unlock owned from day one, also ordered by about every second customer (never one that opens a shop tier).
-- who: personality of about half the customers. line: shown in the catalogue, on the slip and at shift start.
-- House rule (Orders): gem / massage = extra tip per tooth gem / full massage, rush = double tip at half candle,
-- press = 5 stars doubles the tip and less halves it, slips = cost factor of mistakes, patience = clock factor.
Config.HOODS = {
	{ name = "Glitter Mile", kit = "teeth", who = "vip", gem = 0.1, line = "VIPs with dull teeth. Each tooth gem adds 10% to the tip." },
	{ name = "Rush Street", kit = "highfade", who = "ticklish", patience = 0.8, rush = true, line = "short fuses. Done before the candle is half down: double tip." },
	{ name = "Nap Quarter", kit = "massage", who = "sleepy", massage = 0.5, line = "sleepyheads. A full head massage adds 50% to any tip." },
	{ name = "Razor Alley", kit = "mohawk", who = "chill", patience = 1.5, slips = 2, line = "mohawks and no hurry, but nicks and drops cost double." },
	{ name = "Critics' Row", kit = "curtains", who = "chatty", press = true, line = "the press. 5 stars doubles the tip, anything less halves it." },
}
function Config.hoodFor(level: number?)
	return if level and level > 0 then Config.HOODS[(level - 1) % #Config.HOODS + 1] else nil
end
function Config.hoodLine(level: number?): string?
	local hood = Config.hoodFor(level)
	return if hood then hood.name .. ": " .. hood.line else nil
end

-- The unlock to buy before `u`: the nearest earlier one not owned (a franchise kit leaves gaps in the row), or nil.
function Config.missingBefore(u, unlocked)
	for i = u.index - 1, 1, -1 do
		if not unlocked[Config.UNLOCKS[i].id] then
			return Config.UNLOCKS[i]
		end
	end
	return nil
end

-- Buyable decorations: need the tier; each shown piece adds `tip` to every tip (Orders.TIP_STARS).
Config.DECOR = {
	{ id = "plant", name = "Monstera Plants", tier = 1, price = 45, tip = 1 },
	{ id = "lavalamp", name = "Lava Lamps", tier = 1, price = 70, tip = 1 },
	{ id = "luckycat", name = "Lucky Cats", tier = 1, price = 110, tip = 1 },
	{ id = "art", name = "Framed Prints", tier = 2, price = 160, tip = 2 },
	{ id = "neon", name = "Neon Scissors", tier = 2, price = 240, tip = 2 },
	{ id = "claw", name = "Claw Machine", tier = 2, price = 280, tip = 2 },
	{ id = "jukebox", name = "Jukebox", tier = 2, price = 300, tip = 2 },
	{ id = "disco", name = "Disco Balls", tier = 3, price = 420, tip = 3 },
	{ id = "fountain", name = "Wall Fountain", tier = 3, price = 520, tip = 3 },
	{ id = "piano", name = "Grand Piano", tier = 4, price = 900, tip = 4 },
	{ id = "statue", name = "Golden Glove Statue", tier = 4, price = 1200, tip = 5 },
}
Config.DECOR_BY_ID = {}
for _, d in Config.DECOR do
	Config.DECOR_BY_ID[d.id] = d
end

-- The customer's chair and cape: one rung at a time, each replacing the last (profile.chair / profile.cape = the best id owned).
-- The room uses the best one present. patience = clock factor of every customer, tip = extra $ on every tip (Orders.TIP_STARS).
Config.GEAR = {
	chair = {
		{ id = "stool", name = "Wobbly Stool", price = 0, patience = 1, color = Color3.fromRGB(170, 80, 70) },
		{ id = "wood", name = "Wooden Chair", price = 110, patience = 1.1, color = Color3.fromRGB(176, 120, 70) },
		{ id = "salon", name = "Salon Chair", price = 340, patience = 1.2, color = Color3.fromRGB(214, 150, 150) },
		{ id = "barber", name = "Barber Chair", price = 950, patience = 1.3, color = Color3.fromRGB(205, 45, 55) },
		{ id = "throne", name = "Velvet Throne", price = 2800, patience = 1.4, color = Color3.fromRGB(120, 50, 140) },
	},
	cape = {
		{ id = "towel", name = "Old Towel", price = 0, tip = 0, color = Color3.fromRGB(205, 200, 180) },
		{ id = "cotton", name = "Cotton Cape", price = 70, tip = 1, color = Color3.fromRGB(35, 181, 166) },
		{ id = "striped", name = "Striped Cape", price = 230, tip = 3, color = Color3.fromRGB(90, 140, 220) },
		{ id = "silk", name = "Silk Cape", price = 660, tip = 6, color = Color3.fromRGB(235, 130, 180) },
		{ id = "gold", name = "Golden Cape", price = 2200, tip = 10, color = Color3.fromRGB(240, 190, 60) },
	},
}
Config.GEAR_BY_ID = {}
for kind, list in Config.GEAR do
	for i, g in list do
		g.kind, g.index = kind, i
		Config.GEAR_BY_ID[g.id] = g
	end
end
-- The entry for an owned id; anything else (an old save has none) is the starting one.
function Config.gearOf(kind: string, id)
	local g = if type(id) == "string" then Config.GEAR_BY_ID[id] else nil
	return if g and g.kind == kind then g else Config.GEAR[kind][1]
end
-- What it does, in one line, for the catalogue and the purchase toast.
function Config.gearLine(g): string
	local was = Config.GEAR[g.kind][math.max(g.index - 1, 1)]
	return if g.kind == "chair"
		then string.format("+%d%% PATIENCE, was %d%%", math.round(g.patience * 100 - 100), math.round(was.patience * 100 - 100))
		else string.format("+$%d TIP at 4+ stars, was $%d", g.tip, was.tip)
end

-- What the supply truck shows at closing time: the next unlock and the one behind it, the next chair, cape and decoration.
-- stock = can be bought tonight (money aside).
function Config.supplies(profile)
	local out, owned = {}, profile.unlocked or {}
	for _, u in Config.UNLOCKS do
		if u.price > 0 and not owned[u.id] then
			table.insert(out, { item = u, stock = #out == 0 and Config.inStock(u, profile.day) })
			if #out == 2 then
				break
			end
		end
	end
	for _, kind in { "chair", "cape" } do
		local g = Config.GEAR[kind][Config.gearOf(kind, profile[kind]).index + 1]
		if g then
			table.insert(out, { item = g, stock = true })
		end
	end
	for _, d in Config.DECOR do
		if d.tier <= Config.tierFor(owned) and not (profile.decor or {})[d.id] then
			table.insert(out, { item = d, stock = true })
			break
		end
	end
	return out
end

return Config
