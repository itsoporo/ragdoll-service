-- Save slots and the account record: the pure half of server/Save.luau, so it is tested headlessly.
-- Progress is per slot (cash, tools, regulars, day...), one DataStore key each; slot 1 is the key from before there were slots.
-- The account record holds what belongs to the person whatever slot they play: settings, the Robux purchases already paid out, and a
-- line about each slot for the picker, and the last real day that paid the daily bonus. No session lock on it: every write is one UpdateAsync that only changes its own part.
-- A purchase is written there first, in one go: its id and `bought[slot]`, the cash that slot has coming. The slot keeps `claimed`, what
-- it has taken of that. So a receipt counts once whichever slot is open, and a crash between the two writes loses nothing.
local Config = require(script.Parent.Config)

local Slots = {}

Slots.FREE, Slots.ALL = 4, 8

function Slots.key(userId: number, n: number): string
	return if n == 1 then "u_" .. userId else "u_" .. userId .. "_s" .. n
end
function Slots.accountKey(userId: number): string
	return "a_" .. userId
end

-- The slot somebody gets who asks for `n`: a whole number they have, else the first.
function Slots.pick(n: any, count: number): number
	return if type(n) == "number" and n % 1 == 0 and n >= 1 and n <= count then n else 1
end

-- How many slots they have. owns = has the pass for all of them; nil = Roblox does not say, and nobody is put out of the one they play.
function Slots.count(owns: boolean?, playing: number): number
	return if owns then Slots.ALL elseif owns == nil then math.max(Slots.FREE, playing) else Slots.FREE
end

-- {[id] = true} for each of `ids` that is switched off; nil = never touched ({} = asked, and everything on).
local function switches(v, ids)
	if type(v) ~= "table" then
		return nil
	end
	local out = {}
	for _, id in ids do
		out[id] = if v[id] == true then true else nil
	end
	return out
end
local SERVICES, TRACKS = {}, {}
for kind in Config.SWITCHES do
	table.insert(SERVICES, kind)
end
for _, m in Config.MUSIC do
	table.insert(TRACKS, m.id)
end

local function share(v) -- a slider: 0..1
	return if type(v) == "number" and v >= 0 and v <= 1 then v else nil
end

-- Settings that follow the player into every slot, as they stand in the profile (nil = never touched). [name] = cleans a stored value.
Slots.SETTINGS = {
	distance = share, -- camera (Shared/Orbit)
	volume = share, -- sound effects (House Rules)
	voiceVolume = share,
	musicVolume = share,
	ambient = function(v) -- the room's hum switched off (House Rules)
		return if v == false then false else nil
	end,
	voices = function(v) -- customers' voices switched off (House Rules)
		return if v == false then false else nil
	end,
	zoomHold = function(v) -- zoom only while the button is held (House Rules)
		return if v == true then true else nil
	end,
	cheatClosed = function(v) -- the key cheat sheet was crossed out (client/HUD)
		return if v == true then true else nil
	end,
	builderSeen = function(v) -- the builder's how-to has had its first showing (client/HudBuild)
		return if v == true then true else nil
	end,
	off = function(v) -- services nobody may ask them for (House Rules)
		return switches(v, SERVICES)
	end,
	tracksOff = function(v) -- music (House Rules)
		return switches(v, TRACKS)
	end,
}
-- Two cleaned values of a setting: the same? (An account write each time somebody saves would be one too many.)
function Slots.same(a, b): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for id in a do
		if not b[id] then
			return false
		end
	end
	for id in b do
		if not a[id] then
			return false
		end
	end
	return true
end
function Slots.settingsOf(from)
	local out = {}
	for name, clean in Slots.SETTINGS do
		out[name] = clean(from[name])
	end
	return out
end

local function count(v): number
	return if type(v) == "number" and v == v then math.max(0, math.floor(v)) else 0
end

-- The line the picker shows about a slot.
function Slots.summary(profile, at: number)
	return { day = count(profile.day), cash = count(profile.cash), stars = count(profile.stars), served = count(profile.served),
		tier = Config.tierFor(profile.unlocked or {}), franchise = count(profile.franchise), at = at }
end

-- A stored account record made safe to use; anything else gives a new one.
function Slots.clean(data)
	data = if type(data) == "table" then data else {}
	local acc = { v = 1, paidDay = count(data.paidDay), last = Slots.pick(data.last, Slots.ALL), settings = Slots.settingsOf(if type(data.settings) == "table" then data.settings else {}), receipts = {}, bought = {}, slots = {} }
	local first = data.firstSalon
	if type(first) == "table" and type(first.id) == "string" and #first.id <= 36 then
		acc.firstSalon = { id = first.id, step = count(first.step) }
	end
	for _, id in if type(data.receipts) == "table" then data.receipts else {} do
		if type(id) == "string" then
			table.insert(acc.receipts, id)
		end
	end
	-- Gifts and codes (server/GiftShop, server/PromoCodes): passes given to them, who the gift products they are buying are for, which
	-- gift receipts went to whom, what they were sent and have not been told about yet, and the promo codes they used.
	acc.passes, acc.giftFor, acc.sent, acc.news, acc.codes = {}, {}, {}, {}, {}
	acc.unvisited = if data.unvisited == true then true else nil -- made by a gift: their first visit still adopts slot 1 (server/Save)
	for pass in Config.PASSES do
		acc.passes[pass] = if type(data.passes) == "table" and data.passes[pass] == true then true else nil
	end
	for product, uid in if type(data.giftFor) == "table" then data.giftFor else {} do
		if Config.GIFT_BY_PRODUCT[tonumber(product) or 0] and type(uid) == "number" and uid >= 1 and uid % 1 == 0 then
			acc.giftFor[tostring(product)] = uid
		end
	end
	for id, uid in if type(data.sent) == "table" then data.sent else {} do
		if type(id) == "string" and type(uid) == "number" then
			acc.sent[id] = uid
		end
	end
	for _, n in if type(data.news) == "table" then data.news else {} do
		if type(n) == "table" and type(n.from) == "string" and type(n.what) == "string" and #acc.news < 10 then
			table.insert(acc.news, { from = string.sub(n.from, 1, 20), what = string.sub(n.what, 1, 40) })
		end
	end
	for code, v in if type(data.codes) == "table" then data.codes else {} do
		if type(code) == "string" and #code <= 20 and v == true then
			acc.codes[code] = true
		end
	end
	for n = 1, Slots.ALL do -- (string keys: a store turns {[3] = x} into a list with holes)
		local k = tostring(n)
		acc.bought[k] = if type(data.bought) == "table" and count(data.bought[k]) > 0 then count(data.bought[k]) else nil
		local line = type(data.slots) == "table" and data.slots[k]
		if type(line) == "table" then
			acc.slots[k] = { day = count(line.day), cash = count(line.cash), stars = count(line.stars), served = count(line.served), tier = count(line.tier), franchise = count(line.franchise), at = count(line.at) }
		end
	end
	return acc
end

-- First visit since there are slots: what slot 1 (stored data, may be nil) kept for the whole account moves over.
function Slots.adopt(acc, old)
	old = if type(old) == "table" then old else {}
	for _, id in if type(old.receipts) == "table" then old.receipts else {} do
		if type(id) == "string" and not table.find(acc.receipts, id) then
			table.insert(acc.receipts, id)
		end
	end
	for name, v in Slots.settingsOf(old) do
		if acc.settings[name] == nil then
			acc.settings[name] = v
		end
	end
end

-- Books a purchase for slot n. False if this one was booked before.
function Slots.grant(acc, id: string, n: number, cash: number): boolean
	if table.find(acc.receipts, id) then
		return false
	end
	-- Acknowledgements can fail and deliveries can arrive out of order. A newer receipt never retires an older id.
	table.insert(acc.receipts, id)
	local k = tostring(n)
	acc.bought[k] = (acc.bought[k] or 0) + cash
	return true
end

-- Gifts. 1: before Roblox's window opens, the buyer's account says who this gift product is for (the receipt names only the buyer).
function Slots.wantGift(acc, product: number, to: number)
	acc.giftFor[tostring(product)] = to
end
-- 2: the receipt, in the buyer's account: who it is for, fixed for good the first time it is seen. nil = nobody was picked.
function Slots.bindGift(acc, id: string, product: number): number?
	if acc.sent[id] then
		return acc.sent[id]
	end
	local to = acc.giftFor[tostring(product)]
	if to then
		acc.sent[id], acc.giftFor[tostring(product)] = to, nil
	end
	return to
end
-- 3: in the receiver's account, once per receipt: the pass, or cash for the slot they play (it reaches the till like bought cash).
-- new = this write makes their account. False if it was delivered before.
function Slots.receiveGift(acc, id: string, gift, from: string, new: boolean?): boolean
	if table.find(acc.receipts, id) then
		return false
	end
	table.insert(acc.receipts, id)
	if gift.pass then
		acc.passes[gift.pass] = true
	else
		local k = tostring(acc.last)
		acc.bought[k] = (acc.bought[k] or 0) + gift.cash
	end
	if new then
		acc.unvisited = true
	end
	table.insert(acc.news, { from = from, what = gift.name })
	while #acc.news > 10 do
		table.remove(acc.news, 1)
	end
	return true
end

-- A promo code (server/PromoCodes): once per account, cash for slot n. False if this account has used it.
function Slots.redeem(acc, code: string, n: number, cash: number): boolean
	if acc.codes[code] then
		return false
	end
	acc.codes[code] = true
	local k = tostring(n)
	acc.bought[k] = (acc.bought[k] or 0) + cash
	return true
end

-- Books the bonus for the first shift of a real day (days since 1970) for slot n. False if this account has had it, in whatever slot.
function Slots.daily(acc, n: number, day: number, cash: number): boolean
	if day <= acc.paidDay then
		return false
	end
	acc.paidDay = day
	local k = tostring(n)
	acc.bought[k] = (acc.bought[k] or 0) + cash
	return true
end

-- Puts what slot n still has coming into its profile (never yields: cash and `claimed` are saved together). Returns the amount.
function Slots.claim(acc, n: number, profile): number
	local due = math.max(0, (acc.bought[tostring(n)] or 0) - (profile.claimed or 0))
	profile.cash += due
	profile.claimed = (profile.claimed or 0) + due
	return due
end

function Slots.selfTest()
	assert(Slots.key(7, 1) == "u_7" and Slots.key(7, 2) == "u_7_s2" and Slots.accountKey(7) == "a_7", "slot 1 is the old key")
	local keys = {}
	for uid = 1, 30 do
		for n = 1, Slots.ALL do
			assert(not keys[Slots.key(uid, n)], "one key per person and slot")
			keys[Slots.key(uid, n)] = true
		end
	end
	assert(Slots.pick(4, 4) == 4 and Slots.pick(5, 4) == 1 and Slots.pick(1.5, 4) == 1 and Slots.pick("2", 4) == 1 and Slots.pick(nil, 4) == 1 and Slots.pick(0, 4) == 1, "only slots they have")
	assert(Slots.count(true, 1) == 8 and Slots.count(false, 6) == 4 and Slots.count(nil, 2) == 4 and Slots.count(nil, 6) == 6, "the pass decides, and an outage takes nothing away")

	-- an account from before slots: receipts and settings move, once
	local old = { cash = 50, receipts = { "r1", 5, "r2" }, voices = false, zoomHold = true, distance = 0.4 }
	local acc = Slots.clean(nil)
	Slots.adopt(acc, old)
	Slots.adopt(acc, old)
	assert(#acc.receipts == 2 and acc.settings.voices == false and acc.settings.zoomHold == true and acc.settings.distance == 0.4, "moved over")
	assert(not Slots.grant(acc, "r1", 2, 500) and next(acc.bought) == nil, "an old receipt pays nothing in a new slot either")

	local off = Slots.settingsOf({ off = { pores = true, pimples = 1, cash = true }, tracksOff = {} })
	assert(off.off.pores and off.off.pimples == nil and off.off.cash == nil and next(off.tracksOff) == nil, "only switches there are, and asked stays asked")
	assert(Slots.settingsOf({}).off == nil and Slots.settingsOf({ off = "all" }).off == nil, "never asked")
	assert(Slots.same({ pores = true }, { pores = true }) and not Slots.same({ pores = true }, {}) and not Slots.same({}, { pores = true }) and not Slots.same({}, nil) and Slots.same(nil, nil), "the same switches")

	-- a receipt bought in slot 2 and delivered again while slot 3 is open
	local two, three = { cash = 10 }, { cash = 0 }
	assert(Slots.grant(acc, "r3", 2, 500) and not Slots.grant(acc, "r3", 3, 500), "one receipt, one slot")
	assert(Slots.claim(acc, 3, three) == 0 and Slots.claim(acc, 2, two) == 500 and Slots.claim(acc, 2, two) == 0 and two.cash == 510, "paid to its slot, once")
	-- the server died before slot 2 was saved: the stored slot has claimed nothing, so it is paid on the next load
	local stored = { cash = 10 }
	assert(Slots.claim(Slots.clean(acc), 2, stored) == 500 and stored.cash == 510 and stored.claimed == 500, "nothing lost in a crash")
	for i = 1, 100 do
		Slots.grant(acc, "x" .. i, 1, 1)
	end
	assert(not Slots.grant(Slots.clean(acc), "r3", 1, 500) and acc.bought["1"] == 100, "a late receipt stays paid")

	acc = Slots.clean(nil)
	assert(Slots.daily(acc, 2, 100, 30) and not Slots.daily(acc, 2, 100, 30) and not Slots.daily(acc, 3, 100, 30), "once a day, whatever the slot")
	acc = Slots.clean(acc)
	assert(not Slots.daily(acc, 1, 100, 30) and not Slots.daily(acc, 1, 99, 30) and acc.bought["2"] == 30, "not after a rejoin, nor with a clock that runs behind")
	assert(Slots.daily(acc, 1, 101, 30) and Slots.clean({ paidDay = "x" }).paidDay == 0, "tomorrow again")

	-- gifts: who it is for is fixed at the first receipt; the receiver gets it once, in the slot they play, and it survives a clean
	local TIP, STONE = Config.CASH_PACKS[1], Config.PASS_GIFTS[1]
	local buyer, them = Slots.clean(nil), Slots.clean({ last = 3 })
	assert(Slots.bindGift(buyer, "g1", TIP.gift) == nil, "nobody picked: no receiver")
	Slots.wantGift(buyer, TIP.gift, 42)
	buyer = Slots.clean(buyer)
	assert(buyer.giftFor[tostring(TIP.gift)] == 42 and Slots.bindGift(buyer, "g1", TIP.gift) == 42, "picked before the window")
	Slots.wantGift(buyer, TIP.gift, 43) -- the next gift is for somebody else: the receipt already seen stays with the first
	assert(Slots.bindGift(Slots.clean(buyer), "g1", TIP.gift) == 42 and Slots.bindGift(buyer, "g2", TIP.gift) == 43, "fixed for good")
	assert(Slots.bindGift(buyer, "g3", TIP.gift) == nil and Slots.bindGift(buyer, "g4", STONE.product) == nil, "one pick, one purchase, one product")
	local cash = Config.GIFT_BY_PRODUCT[TIP.gift]
	assert(Slots.receiveGift(them, "g1", cash, "Pip") and not Slots.receiveGift(Slots.clean(them), "g1", cash, "Pip"), "delivered once")
	assert(them.bought["3"] == TIP.cash and Slots.claim(them, 3, { cash = 0 }) == TIP.cash, "into the slot they play")
	assert(Slots.receiveGift(them, "g5", Config.GIFT_BY_PRODUCT[STONE.product], "Pip", true), "a pass")
	them = Slots.clean(them)
	assert(them.passes.timeStone and them.unvisited and #them.news == 2 and them.news[2].what == "Time Stone", "kept")
	assert(Slots.clean({ passes = { fake = true, boombox = 1 }, giftFor = { ["1"] = 5, [tostring(TIP.gift)] = -1 } }).passes.boombox == nil and next(Slots.clean({ giftFor = { ["1"] = 5 } }).giftFor) == nil, "junk is dropped")
	-- promo codes: once per account, whatever the slot
	local coded = Slots.clean(nil)
	assert(Slots.redeem(coded, "WELCOME", 2, 150) and not Slots.redeem(Slots.clean(coded), "WELCOME", 3, 150) and coded.bought["2"] == 150 and not coded.bought["3"], "a code pays once")

	local line = Slots.summary({ day = 3, cash = 12.7, stars = 9, served = 2, unlocked = { starter = true } }, 99)
	acc.slots["4"], acc.last = line, 4
	local again = Slots.clean(acc)
	assert(again.last == 4 and again.slots["4"].cash == 12 and again.slots["4"].tier == 1 and again.slots["4"].at == 99 and again.slots["1"] == nil, "a slot's line survives")
	local junk = Slots.clean({ last = "x", receipts = 4, bought = { ["1"] = -5, ["2"] = "9", ["99"] = 5 }, slots = { ["1"] = 3 }, settings = { voices = "no", distance = 9 } })
	assert(junk.last == 1 and #junk.receipts == 0 and next(junk.bought) == nil and next(junk.slots) == nil and next(junk.settings) == nil, "junk is dropped")
end

return Slots
