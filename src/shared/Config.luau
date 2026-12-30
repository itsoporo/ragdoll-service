-- Shared tuning and layout. Pure data plus two layout helpers; safe on server and client.
local Repairs = require(script.Parent.Repairs)

local Config = {}

-- Seat CFrames: customer mesh origin (bust base). Customer faces -Z of the CFrame, toward the stylist.
local SEAT_Y = 2.6
local CHAIR_GAP = 20
Config.CHAIRS = {
	CFrame.new(0, SEAT_Y, 0),
	CFrame.new(-CHAIR_GAP, SEAT_Y, 0),
	CFrame.new(CHAIR_GAP, SEAT_Y, 0),
	CFrame.new(2 * CHAIR_GAP, SEAT_Y, 0), -- the fourth bay, east of the third (the room runs x -34..54, client/Kit)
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
	local way = { Config.DOOR.Position }
	if math.abs(aisle) > 20 then -- the fourth bay: along the partition ends, clear of their column feet, and round into its aisle
		table.insert(way, Vector3.new(-side * 15.5, 0, -12))
		table.insert(way, Vector3.new(aisle + side * 1.5, 0, -12))
		table.insert(way, Vector3.new(aisle, 0, -10.5))
	else
		table.insert(way, Vector3.new(aisle, 0, -11))
	end
	table.insert(way, Vector3.new(aisle, 0, 3.5))
	table.insert(way, Vector3.new(seat.X, 0, 3.5))
	table.insert(way, Vector3.new(seat.X, 0, seat.Z))
	return way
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
	{ id = "spray", name = "Spray Bottle", view = "left", slot = 3, unlock = "spray" },
	{ id = "towel", name = "Hot Towel", view = "right", slot = 1, unlock = "hottowel" },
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
	{ id = "hairbrush", name = "Brush", view = "back", slot = 2, unlock = "brush" },
	{ id = "fan", name = "Hand Fan", view = "back", slot = 2, unlock = "fan", after = "hairbrush" },
	{ id = "leafblower", name = "Leaf Blower", view = "back", slot = 2, unlock = "leafblower", after = "fan" },
	{ id = "airblower", name = "Pressure Blower", view = "back", slot = 2, unlock = "airblower", after = "leafblower" },
	{ id = "strip", name = "Nose Strips", view = "right", slot = 12, unlock = "strips" },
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
-- The best rung owned; before the first one it is bare hands (they brush hair off clothes, slowly).
function Config.bestOf(ladder: string, unlocked): string
	local list = Config.LADDERS[ladder]
	for i = #list, 1, -1 do
		if Config.owns(Config.TOOL_BY_ID[list[i]], unlocked) then
			return list[i]
		end
	end
	return "hands"
end
-- The tool panel, in the order shown, and the key that takes each one, with its KeyCode name if that differs ("hands" = put the tool down). None of them is used
-- elsewhere in play (W A S D walk); tools that share a slot share a key. (TOOLS itself keeps its order: a tool's index goes over the network.)
Config.TOOL_KEYS = {
	{ "hands", "G" }, { "handtrimmer", "Z" }, { "clippers", "Z" }, { "safetyscissors", "V" }, { "scissors", "V" }, { "spray", "0", "Zero" },
	{ "hairbrush", "X" }, { "fan", "X" }, { "leafblower", "X" }, { "airblower", "X" },
	{ "trimmer", "9", "Nine" }, { "browpencil", "8", "Eight" }, { "foam", "B" }, { "rinse", "N" }, { "towel", "M" },
	{ "suction", "T" }, { "extractor", "Y" }, { "toothbrush", "U" }, { "maskbrush", "I" }, { "cream", "O" }, { "strip", "-", "Minus" }, { "cup", "P" },
	{ "lipstick", "J" }, { "blush", "K" }, { "shadow", "L" },
}
Config.TOOL_KEY = {}
for _, k in Config.TOOL_KEYS do
	Config.TOOL_KEY[k[1]] = k[2]
end

-- Bought in this order (each needs the previous one). services: haircut styles and service kinds it enables.
-- day: the supply truck carries it from the close of that day on (Config.inStock); new kit is only sold between days.
-- Skincare and tools are spread through the hair styles; each shop tier opens on a skincare unlock (design/reviews/repeatable-r0.md).
-- A new salon has two hands and the safety scissors; every other tool comes on the truck, one step an evening (things that are no use
-- apart come together). The first evenings each bring something that looks and feels different: pimples to pop with bare hands, a mohawk,
-- sweeping up, cream and a new building, nose strips. Only then better tools for the same job. Tools for a service they already sell have a `job`: job = what the first customer after the purchase wants done with them.
Config.UNLOCKS = {
	{ id = "starter", name = "Safety Scissors", day = 0, price = 0, tools = { "safetyscissors" }, services = { "trim" } },
	{ id = "pimples", name = "Pimple Popping", day = 1, price = 20, tools = {}, services = { "pimples" } },
	{ id = "mohawk", name = "Mohawk", day = 2, price = 40, tools = {}, services = { "mohawk" } },
	{ id = "brush", name = "Brush", day = 3, price = 65, tools = { "hairbrush" }, services = {}, job = "haircut" },
	{ id = "pores", name = "Pore Care", day = 4, price = 95, tools = { "cream" }, services = { "pores" } },
	{ id = "strips", name = "Nose Strips", day = 5, price = 112, tools = { "strip" }, services = {}, job = "pores" },
	{ id = "kitchen", name = "Kitchen Scissors", day = 5, price = 130, tools = { "scissors" }, services = {}, job = "haircut" },
	{ id = "spray", name = "Spray Bottle", day = 6, price = 160, tools = { "spray" }, services = {}, job = "haircut" },
	{ id = "wash", name = "Face Wash", day = 7, price = 195, tools = { "foam", "rinse" }, services = { "wash" } },
	{ id = "taper", name = "Taper", day = 8, price = 230, tools = {}, services = { "taper" } },
	{ id = "handtrim", name = "Hand Trimmer", day = 9, price = 265, tools = { "handtrimmer" }, services = { "buzz", "lowfade" }, job = "haircut" },
	{ id = "fan", name = "Hand Fan", day = 10, price = 300, tools = { "fan" }, services = {}, job = "haircut" },
	{ id = "clippers", name = "Electric Clippers", day = 11, price = 335, tools = { "clippers" }, services = {}, job = "haircut" },
	{ id = "clay", name = "Clay Mask", day = 12, price = 370, tools = { "maskbrush" }, services = {}, job = "pores" },
	{ id = "cooler", name = "Water Cooler", day = 13, price = 400, tools = { "cup" }, services = { "thirst" } },
	{ id = "mask", name = "Facial Spa", day = 14, price = 430, tools = { "maskbrush", "cream" }, services = { "mask", "moisturize" } },
	{ id = "hottowel", name = "Hot Towel", day = 15, price = 460, tools = { "towel" }, services = {}, job = "pores" },
	{ id = "highfade", name = "High Fade", day = 16, price = 490, tools = {}, services = { "highfade" } },
	{ id = "leafblower", name = "Leaf Blower", day = 17, price = 520, tools = { "leafblower" }, services = {}, job = "haircut" },
	{ id = "tweezers", name = "Tweezers", day = 18, price = 555, tools = { "extractor" }, services = {}, job = "pores" },
	{ id = "brows", name = "Eyebrow Slits", day = 19, price = 590, tools = { "trimmer", "browpencil" }, services = { "brows" } },
	{ id = "teeth", name = "Teeth Cleaning", day = 20, price = 630, tools = { "toothbrush" }, services = { "teeth" } },
	{ id = "airblower", name = "Pressure Blower", day = 21, price = 670, tools = { "airblower" }, services = {}, job = "haircut" },
	{ id = "skinvac", name = "Skin Vacuum", day = 22, price = 720, tools = { "suction" }, services = {}, job = "pores" },
	{ id = "makeup", name = "Makeup", day = 23, price = 770, tools = { "lipstick", "blush", "shadow" }, services = { "makeup" } },
	{ id = "burstfade", name = "Burst Fade", day = 24, price = 830, tools = {}, services = { "burstfade" } },
	{ id = "massage", name = "Head Massage", day = 25, price = 950, tools = {}, services = { "massage" } },
	{ id = "curtains", name = "Curtains", day = 26, price = 1150, tools = {}, services = { "curtains" } },
}
Config.UNLOCK_BY_ID = {}
for i, u in Config.UNLOCKS do
	u.index = i
	Config.UNLOCK_BY_ID[u.id] = u
end

-- Services a player can switch off (first visit and House Rules; saved as profile.off = {[kind] = true}, nil = not asked yet).
Config.SWITCHES = { pimples = true, pores = true }
-- Is this unlock only about a switched-off service? Then it is not sold, shown or asked for, and nothing waits for it.
function Config.hides(u, off): boolean
	return off ~= nil and off[u.services[1] or u.job] == true
end
-- The same for a tool on the bench; one that comes with something else as well (cream, clay mask) stays.
function Config.hidesTool(t, off): boolean
	return t.also == nil and Config.hides(Config.UNLOCK_BY_ID[t.unlock], off)
end

Config.GUARDS = { 0.05, 0.2, 0.4, 0.6, 0.8 }

-- Asset ids of the clips in audio/ (same names as audio/manifest.json), owned by Factorial Studios; "" = silent.
Config.SFX = {
	clipper_loop = "72522773457056",
	clipper_cut = "104725369004064",
	scissors = "116777676837731",
	foam_loop = "124722712929364",
	rinse_loop = "93147764739050",
	towel = "75572421871518",
	suction_loop = "81985480300667",
	suction_pop = "110215139270908",
	squeeze = "76503071057143",
	pop = "109068236129598",
	mask_spread = "120146795982225",
	mask_peel = "104796646555670",
	cream_rub = "94679580201113",
	brush_teeth = "108662348825957",
	pick = "87108841734333",
	lipstick = "90584037780615",
	powder = "101377212867764",
	gulp = "82054276939281",
	spray = "98538937158311",
	slap = "116051447385274",
	boing = "107592537198060",
	grab = "113147097748141",
	drop = "140413927348130",
	whoosh = "107150964380408",
	giggle = "102169632399276",
	gasp = "92058358025280",
	grumble = "133053410865473",
	happy = "129101925519645",
	hum = "76930583255418",
	snore = "121247192726198",
	chomp = "125174581804012",
	ding = "104485231655990",
	cash = "",
	register = "116773938048138",
	bell = "118643669738980",
	ambience = "140501016142512",

	-- Music (music_<SHOP_TIERS id>), jingles, variations (<name>_2/_3), extras.
	music_dump = "106814001289433",
	music_clean = "75370573317517",
	music_stylish = "133286591609603",
	music_luxury = "119274740775727",
	music_noodle = "",
	music_towel = "",
	music_boogie = "",
	music_chacha = "",
	upgrade_brew = "", -- 4.3 s: brews for 2.6 s, then a pop and a shiny sparkle
	jingle_five_star = "127294868035879",
	jingle_one_star = "129193930109473",
	jingle_unlock = "104197492387569",
	jingle_shift_start = "83614797317556",
	clipper_cut_2 = "72894693447387",
	clipper_cut_3 = "124159025862013",
	pop_2 = "93415046712399",
	pop_3 = "75642423116541",
	slap_2 = "76941009095366",
	slap_3 = "82394728096974",
	scissors_2 = "121549308261104",
	scissors_3 = "133806738752561",
	flies_loop = "92041797073858",
	drip_loop = "81231405551506",
	fluorescent_buzz_loop = "125386161588308",
	chandelier_chime = "119345234025621",
	peel_long = "128748129523235",
	tooth_sparkle = "92071341783316",
	spill_splash = "138499416587921",
	boop = "122373586343662",
	clap = "86285140963838",
	sneeze = "84039135678427",

	-- Customer voices (client/Voice.luau): <voice>_<kind>. An empty id falls back to Roblox text-to-speech.
	squeaky_babble = "125213140396738",
	squeaky_babble_2 = "125150168250797",
	squeaky_babble_3 = "127920942622946",
	squeaky_happy = "91654802640218",
	squeaky_grumble = "88983165585380",
	squeaky_ooh = "90506487042642",
	squeaky_hum = "116395741312518",
	squeaky_ouch = "114970119938101",
	squeaky_scream = "138502025912664",
	squeaky_gasp = "110188895252322",
	squeaky_giggle = "78355540017445",
	squeaky_aah = "140418503038614",
	squeaky_yuck = "113553067012992",
	squeaky_drink = "111931054027895",
	bubbly_babble = "83926639045854",
	bubbly_babble_2 = "88557394743609",
	bubbly_babble_3 = "96887894953443",
	bubbly_happy = "117390470836071",
	bubbly_grumble = "73724800896655",
	bubbly_ooh = "94517207860580",
	bubbly_hum = "77802285801776",
	bubbly_ouch = "75778517795839",
	bubbly_scream = "88866217604349",
	bubbly_gasp = "80149698513242",
	bubbly_giggle = "106611851859815",
	bubbly_aah = "130320070418400",
	bubbly_yuck = "132334345148295",
	bubbly_drink = "96271725029912",
	gruff_babble = "105955308215574",
	gruff_babble_2 = "83671766964105",
	gruff_babble_3 = "88210622005762",
	gruff_happy = "104058555100381",
	gruff_grumble = "112974150980157",
	gruff_ooh = "102410580140456",
	gruff_hum = "123176217708769",
	gruff_ouch = "124532738760453",
	gruff_scream = "129101202580255",
	gruff_gasp = "131334222182726",
	gruff_giggle = "85089499433311",
	gruff_aah = "79971423420948",
	gruff_yuck = "125687340726879",
	gruff_drink = "135630003436072",
	nasal_babble = "101207885477246",
	nasal_babble_2 = "134671398410935",
	nasal_babble_3 = "" --[[ removed by Roblox moderation ]],
	nasal_happy = "108908974426049",
	nasal_grumble = "75003809007360",
	nasal_ooh = "100587969021046",
	nasal_hum = "121395137487492",
	nasal_ouch = "117414956350251",
	nasal_scream = "91705299343288",
	nasal_gasp = "84367730603640",
	nasal_giggle = "92971421848791",
	nasal_aah = "135170311840183",
	nasal_yuck = "137929509634630",
	nasal_drink = "111013050125931",
}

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

-- The music, in the order it plays and as listed in the House Rules. id = its name in Config.SFX; one without an asset id is skipped.
Config.MUSIC = {
	{ id = "music_dump", name = "Dusty Piano" }, -- (the first four: also what a renovation starts with, music_<SHOP_TIERS id>)
	{ id = "music_clean", name = "Ukulele Morning" },
	{ id = "music_stylish", name = "Boutique Groove" },
	{ id = "music_luxury", name = "Harp and Bubbles" },
	{ id = "music_noodle", name = "Wet Noodle Waddle" },
	{ id = "music_towel", name = "Warm Towel" },
	{ id = "music_boogie", name = "Barbershop Boogie" },
	{ id = "music_chacha", name = "Cha-Cha Clippers" },
	{ id = "boombox", name = "Boombox songs" }, -- no track: the switch for what a boombox plays (client/Music)
}
-- The next track after `id` that is not switched off and can be played: `id` itself if it is the only one, nil if there is none.
function Config.nextTrack(id: string?, off): string?
	local at = 0
	for i, m in Config.MUSIC do
		at = if m.id == id then i else at
	end
	for k = 1, #Config.MUSIC do
		local m = Config.MUSIC[(at + k - 1) % #Config.MUSIC + 1]
		if not off[m.id] and (Config.SFX[m.id] or "") ~= "" then
			return m.id
		end
	end
	return nil
end

-- Shop building look (design/SHOP.md): the highest tier whose `from` unlock is owned (or `also`: with pore care switched off nobody buys that).
-- pay: order price multiplier (nicer shop, richer customers). target: per-player cash goal of a day with 8 customers (Config.dayTarget).
Config.SHOP_TIERS = {
	{ id = "dump", name = "The Dump", from = "starter", pay = 1.0, target = 160 },
	{ id = "clean", name = "Corner Shop", from = "pores", also = "kitchen", pay = 1.2, target = 310 },
	{ id = "stylish", name = "Studio Salon", from = "mask", pay = 1.35, target = 440 },
	{ id = "luxury", name = "Floppy Grand Spa", from = "makeup", pay = 1.5, target = 540 },
}
function Config.tierFor(unlocked): number
	local tier = 1
	for i, t in Config.SHOP_TIERS do
		if unlocked and (unlocked[t.from] or unlocked[t.also]) then
			tier = i
		end
	end
	return tier
end

-- The campaign: a shift is a numbered day with customers[day] customers per chair (the last entry from then on). Reaching the
-- day's goal pays `bonus` of what you earned that day. Every day somebody worked in counts, goal or not.
-- daily: the first day somebody closes on each real day (UTC, the server's clock) pays this much of a day-1 goal on top, once per account.
Config.SHIFT = { customers = { 2, 2, 3, 4, 4, 5, 6 }, bonus = 0.25, coopShare = 0.3, daily = 0.5 }
-- The first customer (Tilly): the bell works once `cut` % of the trim is right, and after `secs` in the chair whatever it looks like. So
-- a first visit fits into three minutes, reading included.
Config.LESSON = { cut = 60, secs = 100 }
function Config.daySize(day: number): number
	local list = Config.SHIFT.customers
	return list[math.clamp(day, 1, #list)]
end
-- Per-player goal, to the nearest $5: raised in co-op by the share earned from the other chairs.
function Config.dayTarget(tier: number, day: number, chairs: number): number
	local target = Config.SHOP_TIERS[tier].target * Config.daySize(day) / 8 * (1 + Config.SHIFT.coopShare * (chairs - 1))
	return math.floor(target / 5 + 0.5) * 5
end
function Config.dailyBonus(tier: number): number
	return math.floor(Config.dayTarget(tier, 1, 1) * Config.SHIFT.daily)
end
-- The day at whose close the truck first brings it. Evenings that would only bring what is switched off are left out, so none is empty.
function Config.truckDay(u, off): number
	local day, last = 0, 0
	for i = 1, u.index do
		local v = Config.UNLOCKS[i]
		if v.day ~= last and (v == u or not Config.hides(v, off)) then
			day, last = day + 1, v.day
		end
	end
	return day
end
-- profile.day = the day a player is on: closing day N makes it N + 1, and the truck then sells what is marked N.
function Config.inStock(u, day: number?, off): boolean
	return (day or 1) > Config.truckDay(u, off)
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
-- House rule (Orders): gem / massage = extra tip per tooth gem / full massage, rush = double tip in the green zone (Patience),
-- press = 5 stars doubles the tip and less halves it, slips = cost factor of mistakes, patience = clock factor.
Config.HOODS = {
	{ name = "Glitter Mile", kit = "teeth", who = "vip", gem = 0.1, line = "VIPs with dull teeth. Each tooth gem adds 10% to the tip." },
	{ name = "Rush Street", kit = "highfade", who = "ticklish", patience = 0.8, rush = true, line = "short fuses. Done while the timer is green: double tip." },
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
function Config.missingBefore(u, unlocked, off)
	for i = u.index - 1, 1, -1 do
		if not unlocked[Config.UNLOCKS[i].id] and not Config.hides(Config.UNLOCKS[i], off) then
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

-- Salon cash for Robux (server/Purchases, client/HudCash). Prices are not here: the client asks Roblox for the live one. `product` is the
-- developer product's id. If you change `cash`, change the amount in the product's name on the Creator Dashboard too.
-- Cash only buys what play buys: new kit still waits for its day, and stars, goals and leaderboards do not count it.
Config.CASH_PACKS = {
	{ name = "Tip Jar", cash = 250, product = 3750922411, gift = 3755660942 },
	{ name = "Cash Envelope", cash = 700, product = 3750922448, gift = 3755660975 },
	{ name = "Full Till", cash = 2000, product = 3750922470, gift = 3755661010 },
	{ name = "Salon Safe", cash = 5000, product = 3750922485, gift = 3755661037 },
}
Config.CASH_BY_PRODUCT = {}
for _, p in Config.CASH_PACKS do
	Config.CASH_BY_PRODUCT[p.product] = p
end

-- Extra cash per Robux versus the smallest pack, rounded down. Rank the exact rates
-- only when every price is available. A tie gets no badge.
function Config.cashValue(prices)
	local packs, bonus = Config.CASH_PACKS, {}
	local best, tied = 1, false
	for i, pack in packs do
		local price = prices[i]
		if not price or price <= 0 then
			return {}, nil
		end
		local extra = (100 * pack.cash * prices[1]) // (packs[1].cash * price) - 100
		if extra > 0 then bonus[i] = extra end
		local diff = pack.cash * prices[best] - packs[best].cash * price
		if diff > 0 then
			best, tied = i, false
		elseif i ~= best and diff == 0 then
			tied = true
		end
	end
	return bonus, if not tied and best ~= 1 then best else nil
end

-- The Time Stone (server/Rewind): the dearest thing there is. Bought once per save, or a game pass. back = how far it goes,
-- rest = before anybody in that salon can use one again, show = how long the salon holds still for it (client/FxRewind); seconds.
Config.TIME_STONE = { id = "timestone", name = "Time Stone", price = 10000, back = 10, rest = 60, show = 0.4 }

-- Game passes (server/Passes says who owns them).
Config.PASSES = {
	jewelryBox = 2134805089, -- jewellery on both hands at once (MetaConfig.wear)
	timeStone = 2134932821, -- takes a customer back in time (server/Rewind); or for salon cash, Config.TIME_STONE
	boombox = 2134633291, -- plays a sound of your choice in the salon (server/Boombox)
	moreSlots = 2134531492, -- 8 save slots, not 4 (Shared.Slots)
	handSigns = 2135204371, -- the hand signs marked `paid` in Shared.Gestures
}
-- Gifts for somebody else (server/GiftShop, client/HudGift). Roblox cannot gift a game pass, so each pass and cash pack has a "Gift: ..."
-- developer product at the same price; what was gifted is kept in the receiver's account record (Shared.Slots).
Config.PASS_GIFTS = {
	{ pass = "timeStone", name = "Time Stone", product = 3755660762 },
	{ pass = "boombox", name = "Boombox", product = 3755660838 },
	{ pass = "moreSlots", name = "More Save Slots", product = 3755660867 },
	{ pass = "jewelryBox", name = "Jewelry Box", product = 3755660895 },
	{ pass = "handSigns", name = "Fancy Hand Signs", product = 3755660920 },
}
Config.GIFT_BY_PRODUCT = {} -- [product] = { pass = name, name } or { cash = n, name }
for _, g in Config.PASS_GIFTS do
	Config.GIFT_BY_PRODUCT[g.product] = { pass = g.pass, name = g.name }
end
for _, p in Config.CASH_PACKS do
	Config.GIFT_BY_PRODUCT[p.gift] = { cash = p.cash, name = p.name .. " ($" .. p.cash .. ")" }
end
-- The player attribute that shows who has a pass.
function Config.passAttribute(pass: string): string
	return string.upper(string.sub(pass, 1, 1)) .. string.sub(pass, 2)
end

-- What the supply truck shows at closing time: the next unlock and the one behind it, the next chair, cape and decoration.
-- stock = can be bought tonight (money aside).
-- After that the repairs, the cheapest first: as many as the row still holds (Shared.Repairs).
function Config.supplies(profile)
	local out, owned = {}, profile.unlocked or {}
	for _, u in Config.UNLOCKS do
		if u.price > 0 and not owned[u.id] and not Config.hides(u, profile.off) then
			table.insert(out, { item = u, stock = #out == 0 and Config.inStock(u, profile.day, profile.off) })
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
	for i, r in Repairs.open(Config.tierFor(owned), profile.repairs) do
		if i > 2 or #out >= 6 then
			break
		end
		table.insert(out, { item = r, stock = true })
	end
	return out
end

-- Stamps on the stylist card, and the Roblox badge behind each. Earned when the card's number `stat` (Stylist.stats) reaches `n`.
-- badge = its Roblox badge id; "" = not created yet: the stamp works, nothing is awarded, and whoever already has the stamp gets
-- the badge on their first visit after the id is filled in. Icons and texts to create them with: design/launch/badges.md.
Config.BADGES = {
	{ id = "first_snip", name = "First Snip", how = "Serve your first customer.", stat = "served", n = 1, badge = "1046138002436807" },
	{ id = "five_alive", name = "Five Alive", how = "Get a five-star review.", stat = "fives", n = 1, badge = "1294741882899427" },
	{ id = "week_one", name = "Week One", how = "Close the shop on 7 days.", stat = "days", n = 7, badge = "1845803505062750" },
	{ id = "hand_slipped", name = "My Hand Slipped", how = "Slap 25 times. By accident, of course.", stat = "slaps", n = 25, badge = "4148057098988347" },
	{ id = "pop_star", name = "Pop Star", how = "Pop 100 pimples.", stat = "pops", n = 100, badge = "2310422140340095" },
	{ id = "hundred_heads", name = "A Hundred Heads", how = "Serve 100 customers.", stat = "served", n = 100, badge = "568345138208257" },
	{ id = "best_buds", name = "Best Buds", how = "Become best friends with a regular.", stat = "friends", n = 1, badge = "3448951873466489" },
	{ id = "till_tycoon", name = "Till Tycoon", how = "Earn $10,000 in total.", stat = "earned", n = 10000, badge = "2944265297589784" },
	{ id = "grand_opening", name = "Grand Opening", how = "Turn The Dump into the Floppy Grand Spa.", stat = "tier", n = 4, badge = "3290731069060977" },
	{ id = "chain_reaction", name = "Chain Reaction", how = "Open your first franchise.", stat = "franchise", n = 1, badge = "2092538175059872" },
}

return Config
