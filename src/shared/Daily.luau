-- The daily punch card and the presents on the doorstep: the rules. Pure; server/Daily writes them down, client/HudDaily draws them.
-- acc.daily (the account's, so once a day whatever the slot, the server or the device):
--   day = the last UTC day punched, n = holes punched ever, gift = the day the last present was opened,
--   stamps[slot] = gift box Stamps this slot has been given ever (the profile keeps `perks`, what it has taken of them: as `bought` and
--   `claimed` for cash), things[slot] = decorations and cosmetics it was given. Both are written in the same go as the day.
-- A missed day only pauses the card: `n` goes up by one a punch and never down.
-- Free only. What is in a present is random, so it has no price, no product and no way to be bought: never sell one (server/Gifts says why).
local Config = require(script.Parent.Config)
local Furnishings = require(script.Parent.Furnishings)
local MetaConfig = require(script.Parent.MetaConfig)

local Daily = {}

Daily.HOLES = 7
local CASH = { 1, false, 1.5, false, 2, false } -- times Config.dailyBonus; false = a gift box Stamp, three of which open a free box
-- The seventh hole, another one every week. Things the counter sells anyway for $160 to $340; no pass, book or Staff piece.
Daily.PRIZES = { "ring_wishbone", "glove_midnight", "bracelet_long_oval", "glove_currant", "ring_amour", "glove_blue_soda",
	"watch_linen_dial", "glove_mulberry", "ring_two_strand", "glove_snow", "bracelet_flat_curb", "glove_cactus" }
local ODDS, WAITS = 3, 7 -- a present comes one day in three; it waits this many days
local HALF = 0.5 -- a present's cash, in daily bonuses

-- One line from whoever left it: decor, treat (for the pet), cash.
Daily.NOTES = {
	gertrude = { decor = "Won this at the stunt show. It only exploded once.", treat = "A biscuit for the little one. I tested it. Crunchy.", cash = "Goose-wrestling winnings. Don't tell the goose." },
	dolores = { decor = "Everybody is talking about it. I made sure of that.", treat = "Your pet told me a secret. This is for keeping mine.", cash = "I found this and I know exactly who dropped it." },
	kevin = { decor = "I fell asleep on this in the shop, so I had to buy it.", treat = "For the pet. Best nap partner I ever had. Zzz.", cash = "Chapter ten: the barber finds some money." },
	reginald = { decor = "The yacht had no room for it. Neither yacht.", treat = "My butler's finest. For the animal, not for you.", cash = "Some pocket change. I believe that is the word." },
	zoltara = { decor = "I foresaw this in your salon. Now it has to be true.", treat = "The spirits say your pet is hungry. So does your pet.", cash = "The cards promised you a small fortune. Very small." },
	brick = { decor = "I carried this here with ONE finger. Hee.", treat = "PROTEIN. For the pet. Tiny gains are still gains.", cash = "Found it under a sofa I was lifting." },
	noodleman = { decor = "It no longer glows. That is how you know it is safe.", treat = "My own recipe! The fur stays on. Probably.", cash = "My research grant. The research was mostly soup." },
	stranger = { decor = "One regular gift from one regular adult.", treat = "For the animal. We also like snacks. I mean I do.", cash = "This is my adult salary. I counted it twice, both of me." },
}

local function whole(v): number
	return if type(v) == "number" and v == v and v < 1e9 then math.max(0, math.floor(v)) else 0
end

-- A stored `daily` made safe to use (Slots.clean).
function Daily.clean(data)
	data = if type(data) == "table" then data else {}
	local d = { day = whole(data.day), n = whole(data.n), gift = whole(data.gift), stamps = {}, things = {} }
	for slot, n in if type(data.stamps) == "table" then data.stamps else {} do
		if type(slot) == "string" and string.find(slot, "^%d%d?$") and whole(n) > 0 then
			d.stamps[slot] = whole(n)
		end
	end
	for slot, list in if type(data.things) == "table" then data.things else {} do
		if type(slot) == "string" and string.find(slot, "^%d%d?$") and type(list) == "table" then
			local kept = {}
			for _, id in list do -- (also one this server does not know yet: a newer one gave it)
				if type(id) == "string" and #id <= 40 and not table.find(kept, id) and #kept < 300 then
					table.insert(kept, id)
				end
			end
			d.things[slot] = kept
		end
	end
	return d
end

local function give(acc, slot: number, got, perks: number?)
	local d, k = acc.daily, tostring(slot)
	if got.cash then
		acc.bought[k] = (acc.bought[k] or 0) + got.cash
	end
	if got.n then -- (never below what the slot has had: a server from before this drops `daily`)
		d.stamps[k] = math.max(d.stamps[k] or 0, perks or 0) + got.n
	end
	if got.id then
		d.things[k] = d.things[k] or {}
		if not table.find(d.things[k], got.id) then
			table.insert(d.things[k], got.id)
		end
	end
end

-- What a hole pays: {kind = "cash" | "stamp" | "item", cash?, n?, id?}. base = their daily bonus, bonus = the multiplier on it (1 = none;
-- a hole that pays no cash still pays the extra), meta = what they own.
function Daily.prize(hole: number, day: number, base: number, bonus: number, meta)
	local times = CASH[hole]
	if times then
		return { kind = "cash", cash = math.round(base * times * bonus) }
	end
	local extra = math.round(base * (bonus - 1))
	local got = { kind = "stamp", n = 1, id = nil, cash = if extra > 0 then extra else nil }
	if hole == Daily.HOLES then
		local first = MetaConfig.weekOf(day)
		got.n = Furnishings.COST -- they have the lot: a free box instead
		for i = 0, #Daily.PRIZES - 1 do
			local id = Daily.PRIZES[(first + i) % #Daily.PRIZES + 1]
			if not MetaConfig.owns(meta, id) then
				got.kind, got.id, got.n = "item", id, nil
				break
			end
		end
	end
	return got
end

-- Holes to show punched. A full card stays up for the rest of its day.
function Daily.punched(d, day: number): number
	local n = d.n % Daily.HOLES
	return if n == 0 and d.n > 0 and d.day >= day then Daily.HOLES else n
end

-- Punches the day's hole and books its pay for a slot. Returns the prize with its `hole`, or nil: this account has had that day.
function Daily.punch(acc, slot: number, day: number, base: number, bonus: number, meta, perks: number?)
	local d = acc.daily
	if day <= d.day then
		return nil
	end
	local hole = d.n % Daily.HOLES + 1
	local got: any = Daily.prize(hole, day, base, bonus, meta)
	got.hole = hole
	d.day, d.n = day, d.n + 1
	give(acc, slot, got, perks)
	return got
end

-- Puts what the slot was given into its profile; never yields, so all of it is saved together. A thing they have is not given twice.
function Daily.claim(acc, slot: number, profile, meta)
	local d, k = acc.daily, tostring(slot)
	local all, had = d.stamps[k] or 0, profile.perks or 0
	if all > had then
		Furnishings.earn(profile, all - had)
		profile.perks = all
	end
	for _, id in d.things[k] or {} do
		if Furnishings.byId[id] then
			if not profile.furniture[id] then
				local own = table.clone(profile.furniture)
				own[id] = 1
				profile.furniture = own
			end
		elseif MetaConfig.ITEM_BY_ID[id] then
			meta.owned[id] = true
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Presents

-- The present waiting today: {from, kind = "decor" | "treat" | "cash", cash?, n?, id?}, or nil. Worked out from who they are and the day,
-- so nothing about it is stored until it is opened, and asking twice cannot change it. last = acc.daily.gift.
function Daily.present(userId: number, day: number, last: number, profile, meta, base: number)
	if day <= last then
		return nil
	end
	local friends = {}
	for _, reg in MetaConfig.REGULARS do
		local rec = meta.regs[reg.id]
		if rec and rec.visits > 0 and rec.slaps == 0 and not rec.walked and rec.hearts >= MetaConfig.HEARTS_START then
			table.insert(friends, reg.id)
		end
	end
	if #friends == 0 then
		return nil
	end
	for d = day, math.max(last + 1, day - WAITS + 1), -1 do
		local rng = Random.new(userId % 1000003 * 1009 + d)
		for _ = 1, 3 do
			rng:NextNumber() -- days in a row are seeds in a row
		end
		if rng:NextInteger(1, ODDS) == 1 then
			local got: any = { from = friends[rng:NextInteger(1, #friends)], kind = "cash" }
			local dice, pick = rng:NextInteger(1, 100), rng:NextNumber()
			if dice <= 45 then
				local new = {}
				for _, item in Furnishings.items do
					if item.tier <= 2 and not item.retired and not profile.furniture[item.id] then
						table.insert(new, item.id)
					end
				end
				if #new > 0 then
					got.kind, got.id = "decor", new[math.floor(pick * #new) + 1]
					return got
				end
			elseif dice <= 70 and next(profile.pets or {}) then
				got.kind, got.n = "treat", 1 -- the pet is so pleased that it finds a gift box Stamp
				return got
			end
			got.cash = math.max(5, math.round(base * HALF / 5) * 5)
			return got
		end
	end
	return nil
end

-- Opens it: one a day for the account. False if it has had today's.
function Daily.open(acc, slot: number, day: number, got, perks: number?): boolean
	if day <= acc.daily.gift then
		return false
	end
	acc.daily.gift = day
	give(acc, slot, got, perks)
	return true
end

-- Everything the title and the TODAY sheet show. What a hole will pay is only a promise for the holes still to come.
function Daily.view(acc, userId: number, day: number, profile, meta, bonus: number)
	local base = Config.dailyBonus(Config.tierFor(profile.unlocked))
	local present = Daily.present(userId, day, acc.daily.gift, profile, meta, base)
	local holes, punched, done = {}, Daily.punched(acc.daily, day), acc.daily.day >= day
	for i = 1, Daily.HOLES do -- (the seventh's piece is that of the week it is punched in, at a hole a day)
		holes[i] = Daily.prize(i, day + math.max(0, i - punched - (if done then 0 else 1)), base, bonus, meta)
	end
	return { day = day, punched = punched, done = done, holes = holes, goals = meta.daily.goals,
		streak = meta.streak.n, first = base, firstDone = acc.paidDay >= day, from = present and present.from }
end

function Daily.selfTest()
	for _, id in Daily.PRIZES do
		local it = MetaConfig.ITEM_BY_ID[id]
		assert(it and (it.price or 0) > 0 and not it.pass and not it.book and not it.staff and (it.slot == "glove" or it.occupies), id .. " is no prize")
	end
	for _, reg in MetaConfig.REGULARS do
		local note = Daily.NOTES[reg.id]
		assert(note and note.decor and note.treat and note.cash, reg.id .. " leaves no note")
	end
	local function account(daily)
		return { daily = Daily.clean(daily), bought = {}, paidDay = 0 }
	end
	local meta = { owned = {}, regs = {}, daily = { goals = {} }, streak = { n = 0, last = 0 } }

	-- a card: once a day, paused by missed days, seven holes, then a new one
	local acc, prof = account(), { furniture = {}, pets = {}, stamps = 0, unlocked = { starter = true } }
	local first = Daily.punch(acc, 2, 100, 20, 1, meta)
	assert(first.hole == 1 and first.cash == 20 and acc.bought["2"] == 20, "the first hole")
	acc.daily = Daily.clean(acc.daily)
	assert(not Daily.punch(acc, 2, 100, 20, 1, meta) and not Daily.punch(acc, 3, 100, 20, 1, meta) and not Daily.punch(acc, 2, 99, 20, 1, meta), "once a day, whatever the slot or the clock")
	local second = Daily.punch(acc, 2, 140, 20, 1, meta)
	assert(second.hole == 2 and second.n == 1 and not second.cash and Daily.punched(acc.daily, 140) == 2, "forty days away: the card waited")
	assert(Daily.punch(acc, 2, 141, 21, 1, meta).cash == 32 and Daily.punch(acc, 2, 142, 20, 1.1, meta).cash == 2, "the extra comes on every hole")
	assert(Daily.punch(acc, 2, 143, 20, 1.1, meta).cash == 44 and Daily.punch(acc, 2, 144, 20, 1, meta).n == 1)
	local last = Daily.punch(acc, 2, 145, 20, 1, meta)
	assert(last.hole == 7 and last.kind == "item" and last.id == Daily.PRIZES[MetaConfig.weekOf(145) % #Daily.PRIZES + 1], "this week's piece")
	local six = account({ day = 144, n = 6 })
	for day = 144, 151 do -- what the card promises for tomorrow is what tomorrow pays, also over the end of a week
		six.daily.day, six.daily.n = day, 6
		local shown = Daily.view(six, 7, day, prof, { owned = {}, regs = {}, daily = { goals = {} }, streak = { n = 0, last = 0 } }, 1)
		assert(shown.done and shown.holes[7].id == Daily.punch(six, 2, day + 1, 20, 1, { owned = {} }).id, "the seventh hole's promise")
	end
	assert(Daily.punched(acc.daily, 145) == 7 and Daily.punched(acc.daily, 146) == 0, "a full card stays up until midnight")
	Daily.claim(acc, 2, prof, meta)
	Daily.claim(acc, 2, prof, meta)
	assert(prof.stamps == 3 and prof.perks == 3 and meta.owned[last.id], "taken once")
	Daily.claim(acc, 3, { furniture = {}, stamps = 0 }, { owned = {} })
	assert(Daily.prize(7, 145, 20, 1, meta).id ~= last.id, "owned: the next one")
	for _, id in Daily.PRIZES do
		meta.owned[id] = true
	end
	local lot = Daily.prize(7, 145, 20, 1, meta)
	assert(lot.kind == "stamp" and lot.n == Furnishings.COST and not lot.id, "all of them owned: a free box")

	-- the server died before the slot was saved, or an older one dropped `daily`: nothing twice, nothing short
	local stored = { furniture = {}, stamps = 0 }
	Daily.claim({ daily = Daily.clean(acc.daily) }, 2, stored, { owned = {} })
	assert(stored.stamps == 3, "nothing lost in a crash")
	local wiped = account({ n = 1 })
	Daily.punch(wiped, 2, 200, 20, 1, meta, prof.perks)
	Daily.claim(wiped, 2, prof, meta)
	assert(prof.stamps == 4, "a new Stamp counts on top of the old ones")
	assert(#Daily.clean({ things = { ["1"] = { "a", "a", 5 }, x = { "b" } } }).things["1"] == 1 and Daily.clean({ n = 0 / 0, day = "x", gift = -4, stamps = { ["2"] = -1, [3] = 4 } }).n == 0, "junk is dropped")

	-- presents: only from somebody they know and have not slapped, the same all day, at most one a day, now and then
	local gert = { visits = 2, slaps = 0, hearts = 5 }
	assert(not Daily.present(7, 100, 0, prof, meta, 20), "nobody knows them yet")
	meta.regs.gertrude = gert
	local came, kinds = 0, {}
	prof.pets = { miso = true }
	for d = 1000, 1299 do
		local p = Daily.present(7, d, d - 1, prof, meta, 20) -- opened yesterday's
		if p then
			came += 1
			kinds[p.kind] = true
			local again = Daily.present(7, d, d - 1, prof, meta, 20)
			assert(p.from == "gertrude" and again.kind == p.kind and again.id == p.id, "the same present")
			assert(p.kind ~= "decor" or Furnishings.byId[p.id].tier <= 2 and not Furnishings.byId[p.id].retired and not prof.furniture[p.id])
			assert(p.kind ~= "cash" or p.cash == 10)
			assert(Daily.present(7, d + 1, d - 1, prof, meta, 20) and not Daily.present(7, d, d, prof, meta, 20), "it waits, and today's is one")
		end
	end
	assert(came > 60 and came < 140 and kinds.decor and kinds.treat and kinds.cash, "now and then: " .. came)
	for _, item in Furnishings.items do
		prof.furniture[item.id] = 1
	end
	prof.pets = {}
	for d = 1000, 1100 do
		local p = Daily.present(7, d, d - 1, prof, meta, 20)
		assert(not p or p.kind == "cash", "every decoration owned and no pet: cash")
	end
	gert.slaps = 1
	assert(not Daily.present(7, 1000, 0, prof, meta, 20), "not after a slap")
	local box = account()
	assert(Daily.open(box, 1, 50, { kind = "decor", id = "rabbit_block" }) and not Daily.open(box, 2, 50, { kind = "cash", cash = 10 }) and not box.bought["2"], "one a day")
	local own = {}
	local shelf = { furniture = own, stamps = 0 }
	Daily.claim(box, 1, shelf, meta)
	assert(shelf.furniture.rabbit_block == 1 and next(own) == nil, "on the shelf, in a new table")
end

return Daily
