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
Config.EYE = CFrame.lookAt(Vector3.new(0, 3.4, -Config.STYLIST_DIST), Vector3.new(0, 2.9, 0))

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
-- (1-6 front row, 7-12 raised back row). unlock: Config.UNLOCKS id.
Config.TOOLS = {
	{ id = "clippers", name = "Clippers", view = "left", slot = 1, unlock = "starter" },
	{ id = "scissors", name = "Scissors", view = "left", slot = 2, unlock = "starter" },
	{ id = "spray", name = "Spray Bottle", view = "left", slot = 3, unlock = "starter" },
	{ id = "towel", name = "Towel", view = "right", slot = 1, unlock = "wash" },
	{ id = "foam", name = "Foam", view = "right", slot = 2, unlock = "wash" },
	{ id = "rinse", name = "Rinse Bottle", view = "right", slot = 3, unlock = "wash" },
	{ id = "suction", name = "Pore Vacuum", view = "right", slot = 4, unlock = "pores" },
	{ id = "extractor", name = "Extractor", view = "right", slot = 5, unlock = "pores" },
	{ id = "maskbrush", name = "Mask Brush", view = "right", slot = 6, unlock = "mask" },
	{ id = "cream", name = "Moisturizer", view = "right", slot = 7, unlock = "mask" },
	{ id = "toothbrush", name = "Toothbrush", view = "right", slot = 8, unlock = "teeth" },
	{ id = "lipstick", name = "Lipstick", view = "right", slot = 9, unlock = "makeup" },
	{ id = "blush", name = "Blush", view = "right", slot = 10, unlock = "makeup" },
	{ id = "shadow", name = "Eyeshadow", view = "right", slot = 11, unlock = "makeup" },
	{ id = "cup", name = "Water Cup", view = "back", slot = 1, unlock = "cooler" },
}
Config.TOOL_BY_ID = {}
for _, t in Config.TOOLS do
	Config.TOOL_BY_ID[t.id] = t
end

-- Bought in this order (each needs the previous one). services: haircut styles and service kinds it enables.
Config.UNLOCKS = {
	{ id = "starter", name = "Starter Kit", price = 0, tools = { "clippers", "scissors", "spray" }, services = { "buzz", "lowfade" } },
	{ id = "taper", name = "Taper", price = 30, tools = {}, services = { "taper" } },
	{ id = "highfade", name = "High Fade", price = 60, tools = {}, services = { "highfade" } },
	{ id = "mohawk", name = "Mohawk", price = 100, tools = {}, services = { "mohawk" } },
	{ id = "burstfade", name = "Burst Fade", price = 150, tools = {}, services = { "burstfade" } },
	{ id = "curtains", name = "Curtains", price = 210, tools = {}, services = { "curtains" } },
	{ id = "cooler", name = "Water Cooler", price = 280, tools = { "cup" }, services = { "thirst" } },
	{ id = "wash", name = "Face Wash + Towel", price = 360, tools = { "foam", "rinse", "towel" }, services = { "wash" } },
	{ id = "pores", name = "Pore Suction", price = 460, tools = { "suction", "extractor" }, services = { "pores" } },
	{ id = "pimples", name = "Pimple Popping", price = 580, tools = {}, services = { "pimples" } },
	{ id = "mask", name = "Mask + Moisturizer", price = 720, tools = { "maskbrush", "cream" }, services = { "mask", "moisturize" } },
	{ id = "massage", name = "Head Massage", price = 880, tools = {}, services = { "massage" } },
	{ id = "teeth", name = "Teeth Cleaning", price = 1060, tools = { "toothbrush" }, services = { "teeth" } },
	{ id = "makeup", name = "Makeup", price = 1300, tools = { "lipstick", "blush", "shadow" }, services = { "makeup" } },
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

return Config
