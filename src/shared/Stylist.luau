-- The stylist card's numbers (pure, server and client): lifetime counters, rank and stamps.
-- Saved as profile.life = counters nothing else in the profile keeps; the rest (served, stars, day, franchise) is read from where
-- it always was. The server alone changes them (Shift); clients only draw Stylist.stats.
local Config = require(script.Parent.Config)
local Patience = require(script.Parent.Patience)

local Stylist = {}

-- time = seconds with the shop open. earned = every dollar into the till. best = best review in %. bestDay = $ of the best day.
-- team = customers served along with another player. place = best leaderboard place (Config.BADGES).
-- fly, wig, nap = best round of the After Hours games (Shared.AfterHours). hairs = tufts cut. oops = nicks, drops, spills and the like. walkouts = served in the red (saved under the old name: they used to storm out).
local COUNTERS = { "time", "earned", "tips", "best", "bestDay", "fives", "slaps", "hairs", "pops", "drinks", "oops", "walkouts", "team", "place", "fly", "wig", "nap" }

Stylist.SURPRISES = { "property", "phone", "gum" } -- the ids of Shared.Surprises.LIST

-- Titles by card rank; color = the card itself.
Stylist.RANKS = {
	{ at = 0, name = "Broom Pusher", color = Color3.fromRGB(201, 164, 116) },
	{ at = 30, name = "Shampoo Rookie", color = Color3.fromRGB(125, 196, 232) },
	{ at = 100, name = "Junior Snipper", color = Color3.fromRGB(35, 181, 166) },
	{ at = 250, name = "Chair Captain", color = Color3.fromRGB(104, 190, 98) },
	{ at = 500, name = "Fade Artist", color = Color3.fromRGB(255, 122, 89) },
	{ at = 900, name = "Head Stylist", color = Color3.fromRGB(242, 130, 180) },
	{ at = 1500, name = "Salon Boss", color = Color3.fromRGB(154, 123, 255) },
	{ at = 2500, name = "Floppy Legend", color = Color3.fromRGB(92, 100, 190) },
	{ at = 4000, name = "The Golden Glove", color = Color3.fromRGB(255, 200, 61) },
}

local function count(v): number
	return if type(v) == "number" and v == v and v > 0 and v < 1e15 then v else 0
end

-- What a salon without counters must have earned at least: the cash on hand and everything it bought.
local function worth(prof): number
	local sum, level = count(prof.cash), prof.franchise or 0
	local kit = Config.hoodFor(level)
	for _, u in Config.UNLOCKS do
		if (prof.unlocked or {})[u.id] and not (kit and kit.kit == u.id) then
			sum += u.price
		end
		sum += u.price * level -- a franchise takes every unlock first...
	end
	sum += Config.FRANCHISE.fee * level * (level + 1) / 2 -- ...and its fee
	for id in prof.decor or {} do
		sum += (Config.DECOR_BY_ID[id] or { price = 0 }).price
	end
	for kind, list in Config.GEAR do
		for i = 1, Config.gearOf(kind, prof[kind]).index do
			sum += list[i].price
		end
	end
	return sum
end

-- profile.life from a save; prof = the rest of that profile, already cleaned.
function Stylist.clean(data, prof)
	local life = {}
	for _, k in COUNTERS do
		life[k] = if type(data) == "table" then count(data[k]) else 0
	end
	if type(data) ~= "table" then
		life.earned = worth(prof)
	end
	return life
end

function Stylist.life(prof)
	if type(prof.life) ~= "table" then
		prof.life = Stylist.clean(nil, prof)
	end
	return prof.life
end

----------------------------------------------------------------------------------------------------
-- Counting (server)

local COUNT_OP = { slap = "slaps", pop = "pops", water = "drinks", mistake = "oops" }

-- An op that changed the customer; work = cells changed, or pimples popped by a peel.
function Stylist.onOp(prof, op, work: number)
	local life = Stylist.life(prof)
	if op.t == "cut" then
		life.hairs += work
	elseif op.t == "peel" then
		life.pops += work
	elseif op.free then
		life.slaps += 1 -- the unpunished first slap of a session travels as a bump
	elseif COUNT_OP[op.t] then
		life[COUNT_OP[op.t]] += 1
	end
end

-- A customer paid: cash = all this player got out of it, tip = the part that was tip, team = somebody else worked on them too.
function Stylist.onServed(prof, result, helped: boolean?, cash: number, tip: number, team: boolean?)
	local life = Stylist.life(prof)
	life.earned += cash
	life.tips += tip
	if helped and not result.unpaid then
		life.best = math.max(life.best, result.total)
		life.fives += if result.stars >= 5 then 1 else 0
		life.walkouts += if Patience.zone(result.patience or 1) == "red" then 1 else 0
		life.team += if team then 1 else 0
	end
end

function Stylist.onDay(prof, cash: number, bonus: number)
	local life = Stylist.life(prof)
	life.earned += bonus
	life.bestDay = math.max(life.bestDay, cash + bonus)
end

----------------------------------------------------------------------------------------------------
-- Reading

-- Every number on the card, in one flat table: this is what other players are sent, so nothing private belongs in it.
function Stylist.stats(prof)
	local s = table.clone(Stylist.life(prof))
	s.served = count(prof.served)
	s.stars = count(prof.stars)
	s.rating = if s.served > 0 then s.stars / s.served else 0
	s.days = math.max(0, (prof.day or 1) - 1) -- profile.day = the day they are on
	s.franchise = prof.franchise or 0
	s.tier = if s.franchise > 0 then #Config.SHOP_TIERS else Config.tierFor(prof.unlocked)
	s.joined = 1 -- whoever has a profile is here
	s.pets = 0
	for _ in prof.pets or {} do
		s.pets += 1
	end
	for _, id in Stylist.SURPRISES do -- saved with the slot once one of them was dealt with (server/Surprises)
		s[id] = if (prof.surprises or {})[id] then 1 else 0
	end
	s.friends = 0
	for id, level in (type(prof.meta) == "table" and prof.meta.book) or {} do -- a gold stamp in the book stays, hearts can go down again
		s.friends += if level == 2 and string.sub(id, 1, 4) == "reg_" then 1 else 0
	end
	return s
end

function Stylist.has(stats, badge): boolean
	return stats[badge.stat] >= badge.n
end

function Stylist.badge(id)
	for _, b in Config.BADGES do
		if b.id == id then return b end
	end
	return nil
end

-- One-off achievements and leaderboard positions make more sense as instructions.
function Stylist.progress(stats, badge): number?
	return if badge.n > 1 and badge.stat ~= "place" then math.min(badge.n, math.floor(stats[badge.stat])) else nil
end

-- The card's rank number, and its title. Only ever goes up. frac = way to the next title (1 = the last one), next = its number.
function Stylist.rank(stats)
	local n = math.floor(stats.stars) + 10 * stats.days + 100 * stats.franchise
	for _, b in Config.BADGES do
		n += if b.stat ~= "joined" and Stylist.has(stats, b) then 25 else 0 -- (turning up is no rank: everybody starts at 0)
	end
	local i = 1
	while Stylist.RANKS[i + 1] and n >= Stylist.RANKS[i + 1].at do
		i += 1
	end
	local rank, up = Stylist.RANKS[i], Stylist.RANKS[i + 1]
	return { n = n, index = i, name = rank.name, color = rank.color, next = up and up.at, frac = if up then (n - rank.at) / (up.at - rank.at) else 1 }
end

function Stylist.duration(seconds: number): string
	local minutes = seconds // 60
	return if minutes < 60 then string.format("%dm", minutes) elseif minutes < 6000 then string.format("%dh %02dm", minutes // 60, minutes % 60)
		else string.format("%dh", minutes // 60)
end

function Stylist.selfTest()
	-- a save from before the card: what it owns counts as earned, nothing else is made up
	local old = { cash = 100, stars = 40, served = 10, day = 4, franchise = 0, unlocked = { starter = true, wash = true }, decor = { plant = true }, chair = "wood", cape = "towel" }
	local s = Stylist.stats(old)
	assert(s.earned == 100 + Config.UNLOCK_BY_ID.wash.price + Config.DECOR_BY_ID.plant.price + Config.GEAR_BY_ID.wood.price and s.rating == 4 and s.days == 3 and s.time == 0, "old save")
	assert(old.life.earned == s.earned and s ~= old.life, "counters start in the profile; the stats are a copy")
	-- junk never gets in; good numbers survive
	local life = Stylist.clean({ time = 0 / 0, slaps = -4, pops = "9", hairs = 12, evil = 1, earned = math.huge }, old)
	assert(life.time == 0 and life.slaps == 0 and life.pops == 0 and life.hairs == 12 and life.earned == 0 and (life :: any).evil == nil, "cleaned")
	-- counting
	local p = { cash = 0, stars = 0, served = 0, unlocked = { starter = true } }
	Stylist.onOp(p, { t = "cut" }, 7)
	Stylist.onOp(p, { t = "slap" }, 1)
	Stylist.onOp(p, { t = "spin" }, 1)
	Stylist.onServed(p, { stars = 5, total = 97 }, true, 30, 8)
	Stylist.onServed(p, { stars = 5, total = 99 }, false, 9, 2)
	Stylist.onServed(p, { stars = 1, total = 100, unpaid = "no" }, true, 0, 0)
	Stylist.onDay(p, 39, 10)
	s = Stylist.stats(p)
	assert(s.hairs == 7 and s.slaps == 1 and s.earned == 49 and s.tips == 10 and s.bestDay == 49, "counted")
	assert(s.best == 97 and s.fives == 1, "a partner's customer and an unpaid one are not your review")
	Stylist.onServed(p, { stars = 3, total = 60 }, true, 0, 0, true)
	s = Stylist.stats(p)
	assert(s.team == 1 and s.place == 0 and s.pets == 0, "one customer as a team, no pet yet")
	Stylist.onOp(p, { t = "bump" }, 0)
	assert(Stylist.stats(p).slaps == 1, "a nudge is no slap")
	Stylist.onOp(p, { t = "bump", free = true }, 0)
	assert(Stylist.stats(p).slaps == 2, "the free slap is one")
	Stylist.onServed(p, { stars = 5, total = 100 }, false, 0, 0)
	assert(not Stylist.has(Stylist.stats(p), { stat = "best", n = 100 }), "a partner's S is not yours")
	Stylist.onServed(p, { stars = 5, total = 100 }, true, 0, 0)
	assert(Stylist.has(Stylist.stats(p), { stat = "best", n = 100 }), "an S")
	assert(Stylist.stats({ pets = { biscuit = true, pip = true } }).pets == 2, "pets are counted")
	local met = Stylist.stats({ surprises = { gum = true } })
	assert(met.gum == 1 and met.phone == 0 and met.property == 0, "a surprise counts once it was dealt with")
	-- stamps
	local ids = {}
	for _, b in Config.BADGES do
		assert(not ids[b.id] and s[b.stat] ~= nil and b.n > 0, "badge " .. b.id)
		assert(b.badge == "" or tonumber(b.badge), "badge id of " .. b.id)
		ids[b.id] = true
	end
	assert(Stylist.has(s, Config.BADGES[2]) and not Stylist.has(s, Config.BADGES[1]), "five stars, nobody counted as served")
	assert(Stylist.progress({ pops = 37.5 }, { stat = "pops", n = 100 }) == 37 and not Stylist.progress({ place = 2 }, { stat = "place", n = 3 }), "places are not a counter")
	-- ranks go up in order, and the last one is the end
	for i = 2, #Stylist.RANKS do
		assert(Stylist.RANKS[i].at > Stylist.RANKS[i - 1].at, "rank order")
	end
	s.stars, s.days, s.franchise, s.fives, s.slaps = 0, 0, 0, 0, 0
	local r = Stylist.rank(s)
	assert(r.n == 0 and r.index == 1 and r.frac == 0 and r.next == Stylist.RANKS[2].at, "first day")
	s.stars = 1e5
	r = Stylist.rank(s)
	assert(r.index == #Stylist.RANKS and r.frac == 1 and r.next == nil, "the top")
	assert(Stylist.duration(59) == "0m" and Stylist.duration(43500) == "12h 05m" and Stylist.duration(912000) == "253h", "duration")
	return true
end

return Stylist
