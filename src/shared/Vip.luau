-- The Daily VIP: one overdressed customer per real (UTC) day, the same one everywhere. Who comes and what they wear follow from the day
-- alone, and the day from the seed (Vip.seed), so every client, late joiner, spectator and saved visit draws the same person.
-- server/Vip decides when they come and pays; client/VipWear builds what they wear, client/HudVip is the warning.
-- order.vip = the day: plain data, saved with the order.
local Vip = {}

local C = Color3.fromRGB

Vip.FIRST = 3 -- the salon day of the first one: somebody comes on it for certain, before it nobody
Vip.PAY = 2 -- times what they would have paid; once per account and day
local BASE = 2 ^ 30 -- everybody else's seeds end here (server/Shift); saved ones may go up to 2^31 (server/Continue)

-- The sizes of these lists share no factor, so tomorrow everything about them is different and it takes over a year to start again.
local GUESTS = {
	{ name = "Baron Mortimer Moneybags", hair = "classic", moustache = true, skin = C(250, 214, 184), hairColor = C(214, 214, 222), eyes = C(60, 120, 200) },
	{ name = "Madame Beatrix Velvet", hair = "bowl", gem = C(255, 100, 190), skin = C(232, 178, 138), hairColor = C(35, 25, 20), eyes = C(60, 150, 80) },
	{ name = "Professor Thaddeus Plume", hair = "curly", moustache = true, skin = C(255, 220, 185), hairColor = C(180, 60, 30), eyes = C(60, 150, 80) },
	{ name = "Sir Kwame Goldspoon", hair = "classic", moustache = true, skin = C(120, 80, 50), hairColor = C(35, 25, 20), eyes = C(70, 45, 25) },
	{ name = "Contessa Esperanza Pearl", hair = "long", gem = C(240, 240, 250), skin = C(198, 134, 88), hairColor = C(240, 220, 150), eyes = C(70, 45, 25) },
	{ name = "Lord Boris Caviar", hair = "horseshoe", moustache = true, skin = C(240, 195, 150), hairColor = C(90, 55, 30), eyes = C(40, 40, 40) },
	{ name = "Captain Fitz Diamond", hair = "long", moustache = true, skin = C(170, 115, 75), hairColor = C(200, 150, 70), eyes = C(60, 120, 200) },
}
local HATS = {
	{ kind = "top", color = C(38, 34, 48), band = C(190, 40, 62) },
	{ kind = "crown", color = C(240, 188, 58), band = C(170, 34, 70) },
	{ kind = "bowler", color = C(92, 60, 44), band = C(44, 30, 28) },
	{ kind = "top", color = C(112, 70, 170), band = C(246, 206, 92) },
	{ kind = "boater", color = C(240, 214, 146), band = C(44, 84, 150) },
}
local EYES = {
	{ kind = "monocle", side = 2, color = C(236, 182, 52) },
	{ kind = "pincenez", color = C(214, 218, 228) },
	{ kind = "monocle", side = 1, color = C(214, 218, 228) },
}
local NECKS = {
	{ kind = "bow", color = C(206, 38, 60), pin = C(240, 188, 58) },
	{ kind = "bow", color = C(122, 62, 160), pin = C(240, 240, 250) },
	{ kind = "bow", color = C(40, 128, 104), pin = C(240, 240, 250) },
	{ kind = "bow", color = C(52, 60, 128), pin = C(240, 188, 58) },
}
local HIDE = 2 ^ 20 -- added to the day in the seed of one in disguise (Shared.SalonEvents)
local SHADES = { kind = "shades", color = C(240, 188, 58) } -- what gives them away, with the pinstripes
local LINES = { "Mind the hat.", "I pay double for greatness.", "The opera starts at eight. Dazzle me." }

local function of(list, day: number)
	return list[day % #list + 1]
end

function Vip.seed(day: number, hidden: boolean?): number
	return BASE + day + (if hidden then HIDE else 0)
end

function Vip.guest(day: number)
	return of(GUESTS, day)
end

-- What the seed says about the look, over the random draw (Shared.Looks); nil = an ordinary customer.
function Vip.traits(seed: number)
	local day = seed - BASE
	if day < 1 then
		return nil
	end
	local hidden = day > HIDE
	day -= if hidden then HIDE else 0
	local g = of(GUESTS, day)
	return {
		hair = g.hair, beard = if g.moustache then "handlebar" else nil, earrings = if g.gem then { kind = "drops", color = g.gem } else nil,
		shirt = { pattern = "pinstripe", color2 = C(120, 116, 140) },
		vip = if hidden then nil else { hat = of(HATS, day), eye = of(EYES, day), neck = of(NECKS, day) },
		glasses = if hidden then SHADES else nil,
	}
end

-- Turns an ordinary order into the VIP's: the same jobs, so what is switched off or not bought yet stays off the list.
-- ask = those jobs in words (MetaConfig.requestText). hidden: under the ordinary name and shirt they came with, no hat, no fanfare;
-- order.disguise = who it really is, for when they have paid.
function Vip.dress(order, day: number, ask: string, hidden: boolean?)
	local g = of(GUESTS, day)
	order.vip, order.grudge, order.disguise = day, nil, if hidden then g.name else nil
	order.look.skin, order.look.hair, order.look.eyes = g.skin, g.hairColor, g.eyes
	if not hidden then
		order.name, order.look.shirt = g.name, C(52, 46, 66)
	end
	if order.personality ~= "vip" then
		order.personality, order.price = "vip", math.floor(order.price * 1.3) -- as Orders.generate pays them
	end
	order.line = (if hidden then "I am a totally normal customer." else of(LINES, day)) .. " " .. ask
end

-- Does the customer the server just sent walk in with a show (client/VipEntrance)? was = whoever it said before for that chair. Once a visit: not
-- when the same one is sent again (unless it is still to come), for a day carried on, somebody who watches, or one well on the way
-- already; from the line outside the title's own camera follows them in.
function Vip.entrance(info, was, watching: boolean): boolean
	if not info.order.vip or info.order.disguise or info.continued or info.queue or watching then
		return false
	elseif was and was.visit == info.visit then
		return was.entrance == true
	end
	return info.waiting == "cover" or (info.walk or math.huge) < 1.5
end

function Vip.selfTest()
	local seen, last = {}, nil
	for day = 20800, 20800 + 419 do
		local t = Vip.traits(Vip.seed(day))
		local v = t.vip
		local order = { look = {}, price = 10, personality = "chill", grudge = {} }
		Vip.dress(order, day, "A trim.")
		assert(order.vip == day and order.price == 13 and not order.grudge, "dressed")
		local key = order.name .. tostring(v.hat) .. tostring(v.eye) .. tostring(v.neck)
		assert(not seen[key], "the same VIP twice in " .. day)
		seen[key] = true
		if last then
			assert(last[1] ~= order.name and last[2].hat ~= v.hat and last[2].eye ~= v.eye and last[2].neck ~= v.neck, "yesterday's")
		end
		last = { order.name, v }
		local secret = { name = "Tilly", look = { shirt = 1 }, price = 10, personality = "chill" }
		Vip.dress(secret, day, "A trim.", true)
		local plain = Vip.traits(Vip.seed(day, true))
		assert(secret.vip == day and secret.name == "Tilly" and secret.look.shirt == 1 and secret.disguise == order.name and not order.disguise, "in disguise")
		assert(not plain.vip and plain.glasses.kind == "shades" and plain.hair == t.hair and not t.glasses and Vip.seed(day, true) < 2 ^ 31, "no hat, but shades")
	end
	local function comes(more, was, watching: boolean?)
		local info = { order = { vip = 20800 }, visit = 7, walk = 0 }
		for k, v in more do
			info[k] = v
		end
		return Vip.entrance(info, was, watching == true)
	end
	assert(comes({}) and comes({}, { visit = 6 }) and comes({ waiting = "cover", walk = 6.6 }), "the VIP makes an entrance")
	assert(not comes({ order = {} }) and not comes({ order = { vip = 20800, disguise = "x" } }), "nobody else does, nor one in disguise")
	assert(comes({ waiting = "cover" }, { visit = 7, entrance = true }), "sent again before it began: still to come")
	assert(not comes({ waiting = "cover" }, { visit = 7 }) and not comes({}, { visit = 7 }), "never twice in a visit (a rewind, a changed order)")
	assert(not comes({ waiting = "cover", continued = true }) and not comes({ walk = 5 }) and not comes({}, nil, true) and not comes({ queue = true, walk = -1 }), "carried on, late, watching, in line")
	assert(Vip.traits(1) == nil and Vip.traits(BASE) == nil and Vip.seed(40000) < 2 ^ 31, "nobody else is a VIP, and a visit can be saved")
end

return Vip
