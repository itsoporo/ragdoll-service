--!strict
-- One salon event per UTC day, the same everywhere. Missing modifiers leave the usual shift rules alone.
-- server/Shift.setEvent decides as a day opens whether there is anything in it for that salon and tells everybody (Shop "room", "event" = its id);
-- if not (nothing to come back for, a tool they do not have) it is an ordinary day, and nobody hears of an event.
local SalonEvents = {}

SalonEvents.FIRST = 4 -- the salon day of the first one: the lessons and the first VIP come before

export type Event = {
	id: string,
	name: string,
	tagline: string,
	hook: string,
	color: { number }, -- RGB, 0..255
	badge: string,
	grudgeChance: number?,
	sneezeBoost: number?,
	vipDisguise: boolean?,
	floppyBoost: number?,
	maskTaste: boolean?,
	gemTipBonus: number?,
	coopTipBonus: number?,
	goldenFly: boolean?,
	after: string?, -- the After Hours game it is about: that one is dealt today, whoever's turn it is (Shared.AfterHours)
}

local LIST: { Event } = {
	{
		id = "revenge", name = "Revenge of the One-Stars", badge = "ONE-STAR", color = { 255, 101, 92 },
		tagline = "They kept the receipt. And the haircut.",
		hook = "Old grudges come back for a redo.",
		grudgeChance = 1,
	},
	{
		id = "wigpocalypse", name = "Wigpocalypse", badge = "WIG RAIN", color = { 255, 133, 202 },
		tagline = "Forecast calls for scattered bangs.",
		hook = "Catch falling wigs in After Hours.",
		after = "wig",
	},
	{
		id = "achoo", name = "The Great Achoo", badge = "ACHOO!", color = { 103, 222, 201 },
		tagline = "Who put pepper in the powder puff?",
		hook = "Customers sneeze twice as often.",
		sneezeBoost = 2,
	},
	{
		id = "disguise", name = "Billionaire in Disguise", badge = "SECRET VIP", color = { 255, 207, 78 },
		tagline = "Just a regular guy. His yacht is outside.",
		hook = "Spot the undercover daily VIP.",
		vipDisguise = true,
	},
	{
		id = "elbows", name = "Oops! All Elbows", badge = "ELBOWS", color = { 255, 162, 83 },
		tagline = "The bones took a personal day.",
		hook = "Arms are 50% floppier.",
		floppyBoost = 1.5,
	},
	{
		id = "guacamole", name = "The Forbidden Guacamole", badge = "GUAC", color = { 162, 218, 83 },
		tagline = "Please keep the chips away from the face masks.",
		hook = "Try painting and peeling a clay mask.",
		maskTaste = true,
	},
	{
		id = "disco", name = "Disco Dentist", badge = "DISCO", color = { 185, 139, 255 },
		tagline = "One smile lights up the dance floor.",
		hook = "Tooth gems earn double tips.",
		gemTipBonus = 2,
	},
	{
		id = "onebrain", name = "One Brain Cell", badge = "CO-OP", color = { 105, 186, 255 },
		tagline = "You hold the scissors. I'll do the thinking.",
		hook = "Earn 20% extra tips in Co-op.",
		coopTipBonus = 0.2,
	},
	{
		id = "flies", name = "Lord of the Flies", badge = "GOLD FLY", color = { 248, 227, 93 },
		tagline = "Something expensive just landed on his nose.",
		hook = "Swat the golden fly in After Hours.",
		goldenFly = true,
		after = "fly",
	},
}
SalonEvents.LIST = LIST

function SalonEvents.forDay(utcDay: number): Event
	return LIST[math.floor(utcDay) % #LIST + 1]
end

function SalonEvents.byId(id: string): Event?
	for _, event in LIST do
		if event.id == id then
			return event
		end
	end
	return nil
end

-- The service that gets a mask painted and peeled, for customers to ask for on the mask day; nil = another day, or this salon sells none.
function SalonEvents.wanted(id: string?, unlocked: { [string]: boolean }, off: { [string]: boolean }): string?
	local event = SalonEvents.byId(id or "")
	if not (event and event.maskTaste) then
		return nil
	end
	return if unlocked.mask then "mask" elseif unlocked.clay and unlocked.pores and not off.pores then "pores" else nil
end

-- Whole dollars the day adds to a tip. gem = a tooth gem was set, together = co-op with somebody.
function SalonEvents.tip(id: string?, tip: number, gem: boolean, together: boolean): number
	local event = SalonEvents.byId(id or "")
	local more = if not event then 0 elseif gem and event.gemTipBonus then event.gemTipBonus - 1 elseif together and event.coopTipBonus then event.coopTipBonus else 0
	return math.ceil(tip * more - 1e-6)
end

function SalonEvents.selfTest()
	assert(SalonEvents.tip("disco", 12, true, true) == 12 and SalonEvents.tip("disco", 12, false, true) == 0, "gems double the tip")
	assert(SalonEvents.tip("onebrain", 12, true, true) == 3 and SalonEvents.tip("onebrain", 10, false, true) == 2 and SalonEvents.tip("onebrain", 12, true, false) == 0, "a fifth more, together")
	assert(SalonEvents.tip(nil, 12, true, true) == 0 and SalonEvents.tip("achoo", 12, true, true) == 0 and SalonEvents.tip("disco", 0, true, true) == 0, "any other day")
	assert(SalonEvents.wanted("guacamole", { mask = true, clay = true }, { pores = true }) == "mask" and SalonEvents.wanted("guacamole", { clay = true, pores = true }, {}) == "pores")
	assert(not SalonEvents.wanted("guacamole", { clay = true, pores = true }, { pores = true }) and not SalonEvents.wanted("guacamole", { clay = true }, {}) and not SalonEvents.wanted("guacamole", {}, {}) and not SalonEvents.wanted("disco", { mask = true }, {}))

	local function hasText(value: string): boolean
		return type(value) == "string" and string.find(value, "%S") ~= nil
	end

	assert(#LIST == 9 and SalonEvents.byId("unknown") == nil, "salon event catalogue")
	local seen: { [string]: boolean } = {}
	for _, event in LIST do
		assert(hasText(event.id) and hasText(event.name) and hasText(event.badge), "empty event label")
		assert(hasText(event.tagline) and hasText(event.hook), "empty event text for " .. event.id)
		assert(seen[event.id] == nil, "duplicate event " .. event.id)
		seen[event.id] = false
		assert(SalonEvents.byId(event.id) == event, "lookup " .. event.id)
		assert(#event.color == 3, "RGB for " .. event.id)
		for i = 1, 3 do
			local channel = event.color[i]
			assert(channel >= 0 and channel <= 255 and channel % 1 == 0, "RGB channel for " .. event.id)
		end
	end

	local last = SalonEvents.forDay(-1)
	for day = 0, 29 do
		local event = SalonEvents.forDay(day)
		assert(event == SalonEvents.forDay(day) and event ~= last, "rotation on day " .. day)
		seen[event.id] = true
		last = event
	end
	for id, covered in seen do
		assert(covered, "missing event " .. id)
	end
end

return SalonEvents
