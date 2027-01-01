-- The shift loop: customers, patience, thirst, ops relay, finishing, shop, co-op cash. Server authority.
-- One of these per salon (server/Room.luau has the record `s`): several run side by side on a server and share nothing but this code.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local CallRules = require(Shared.Callers)
local CoverWall = require(Shared.CoverWall)
local Furnishings = require(Shared.Furnishings)
local Orders = require(Shared.Orders)
local AfterRules = require(Shared.AfterHours)
local Patience = require(Shared.Patience)
local Repairs = require(Shared.Repairs)
local SalonEvents = require(Shared.SalonEvents) -- something different every real day
local Spectate = require(Shared.Spectate)
local BrowCut = require(Shared.BrowCut)
local State = require(Shared.CustomerState)
local Net = require(Shared.Net)
local Lock = require(Shared.SaveLock)
local Modes = require(Shared.Modes)
local Motion = require(Shared.Motion)
local Stylist = require(Shared.Stylist) -- lifetime numbers for the stylist card
local Taste = require(Shared.Taste) -- a late tool on loan, once
local Room = require(script.Parent.Room)
local Continue = require(script.Parent.Continue)
local OwnerTools = require(script.Parent.OwnerTools)
local Save = require(script.Parent.Save)
local Reactions = require(script.Parent.Reactions)
local Meta = require(script.Parent.Meta) -- regulars, book, goals, cosmetics, leaderboards
local Cards = require(script.Parent.Cards) -- stylist cards and badges
local AfterHours = require(script.Parent.AfterHours) -- the games between two days
local Daily = require(script.Parent.Daily)
local Vip = require(script.Parent.Vip) -- the Daily VIP
local Surprises = require(script.Parent.Surprises) -- something silly in the middle of a haircut
local Callers = require(script.Parent.Callers) -- two phones: who comes next
local CrewGoal = require(script.Parent.CrewGoal) -- something to do together, while two or more share a salon
local Purchases = require(script.Parent.Purchases)
local Rewind = require(script.Parent.Rewind) -- the Time Stone
local Boombox = require(script.Parent.Boombox)
local Gifts = require(script.Parent.Gifts)
local Staff = require(script.Parent.Staff)
local Analytics = require(script.Parent.Analytics)

local Shift = {}

local profiles = {} -- [Player] = profile of the slot they play, while it is loaded
Room.profiles = profiles
Shift.profiles = profiles

local REVEAL_TIME = 6 -- mirror reveal before the customer leaves
local MIN_SERVICE_SECS, MIN_CUT_SECS = 2.5, 8 -- first work op to Finish, per ordered service; faster is a scripted client (no pay)
local NEXT_DELAY = 1 -- before the next customer comes in by the door (Motion.IN more until they sit)
local DUEL_REST = 40 -- Compete: the most time for the last reveal, its cover and the scores; Shift.ready ends it early
local LAST_CALL = 20 -- Compete: a rival is done and this customer's timer is empty: seconds until the bell rings by itself
local OPEN_WAIT = 45 -- co-op: seconds the others may still shop once the first stylist asked for the next day
local IDLE_BELL = 30 -- co-op: nothing left to do and nobody has touched them for this long: anybody may ring
local GUEST_WAIT = 90 -- the same when only a guest asked: longer, but an owner who walked off must not hold them for ever
local TICK = 0.25

local remotes
local head -- decoded HeadData (needed to build and score states)
local rng = Random.new()
local decorRng = Random.new()
local synced = {} -- [Player] = true once their client listens (Request "sync")
local opening = {} -- [Player] = true while they change to another save slot
local UNABLE_MAX = 2 -- customers in a row no device could build, for everyone in a salon: stop seating people nobody can see
local NO_MEMORY = "This device is out of memory for customers. Close other apps, then rejoin."
local buckets = {}
local opSeq = 0 -- counts every relayed op, in all salons; a snapshot says which ones it already holds
local nextVisit = 0 -- a chair and even a seed (Tilly, Compete) can be reused

local function now()
	return os.clock()
end

local function allow(player: Player, key: string, rate: number, burst: number, cost: number?): boolean
	local b = buckets[player]
	if not b then
		b = {}
		buckets[player] = b
	end
	local t = now()
	local e = b[key]
	if not e then
		e = { tokens = burst, t = t }
		b[key] = e
	end
	e.tokens = math.min(burst, e.tokens + (t - e.t) * rate)
	e.t = t
	if e.tokens < (cost or 1) then
		return false
	end
	e.tokens -= cost or 1
	return true
end

-- Validation helpers (remote input is untrusted).
local function finite(x): boolean
	return type(x) == "number" and x == x and math.abs(x) ~= math.huge
end
local function int(x, lo: number, hi: number): boolean
	return finite(x) and x % 1 == 0 and x >= lo and x <= hi
end
local function vec(v, max: number): boolean
	return typeof(v) == "Vector3" and finite(v.X) and finite(v.Y) and finite(v.Z) and v.Magnitude <= max
end
local function cellList(cells, n: number)
	if type(cells) ~= "table" then
		return nil
	end
	local len = #cells
	if len < 1 or len > State.MAX_CELLS then
		return nil
	end
	local out, seen = table.create(len), {}
	for k = 1, len do
		local cell = cells[k]
		if not int(cell, 1, n) then
			return nil
		end
		if not seen[cell] then
			seen[cell] = true
			table.insert(out, cell)
		end
	end
	return out
end

-- Returns a fresh op holding only validated fields, or nil.
local function sanitize(op, st, order)
	if type(op) ~= "table" or type(op.t) ~= "string" then
		return nil
	end
	local t = op.t
	if t == "cut" then
		local cells = cellList(op.cells, #st.scalp)
		if cells and finite(op.len) and op.len >= 0 and op.len <= 1 then
			return { t = t, cells = cells, len = op.len }
		end
	elseif t == "brow" then
		-- which of the shapes made in advance, never cells of their own; everybody else gets the cells
		if (op.to == 0 or op.to == 2) and int(op.side, 1, 2) and (op.slit == nil or int(op.slit, 1, 2)) then
			local cells = BrowCut.preset(BrowCut.slitsOf(order), op.to, op.side, op.slit)
			return if cells then { t = t, cells = cells, to = op.to } else nil
		end
	elseif t == "vac" then
		if int(op.amt, 1, #st.pores) and int(op.left, 0, State.VAC.layers - 1) then -- how many, never which (State.pulled)
			return { t = t, amt = op.amt, left = op.left }
		end
	elseif t == "paint" then
		-- how much was rubbed, never where: whatever else a client sends about a stroke ends here
		if finite(op.amt) and op.amt >= State.MIN_RUB and type(op.layer) == "string" and State.LAYERS[op.layer] then
			return { t = t, layer = op.layer, amt = math.min(op.amt, 1), again = if op.again == true and ((op.layer == "mask" and State.mayRecoat(st)) or (op.layer == "wash" and st.rinsed)) then true else nil }
		end
	elseif t == "sweep" then
		if type(op.spots) ~= "table" or type(op.upto) ~= "table" or #op.spots < 1 or #op.spots > #st.swept then
			return nil
		end
		local fallen, spots, upto, index = State.fallen(st), {}, {}, {}
		for k = 1, #op.spots do
			local s, amount = op.spots[k], op.upto[k]
			if not int(s, 1, #fallen) or not finite(amount) then
				return nil
			end
			local i = index[s] or #spots + 1
			index[s], spots[i] = i, s
			upto[i] = math.clamp(amount, upto[i] or 0, fallen[s]) -- one spot, furthest sweep, never ahead of the cut
		end
		return { t = t, spots = spots, upto = upto }
	elseif t == "makeup" then
		if finite(op.amt) and op.amt >= State.MIN_RUB and type(op.kind) == "string" and State.MAKEUP[op.kind] and int(op.color, 1, #Orders.MAKEUP) then
			return { t = t, kind = op.kind, color = op.color, amt = math.min(op.amt, 1) }
		end
	elseif t == "rinse" or t == "pick" or t == "water" or t == "towel" or t == "strip" then
		return { t = t }
	elseif t == "tug" then
		if finite(op.p) and op.p > 0 and (op.side == -1 or op.side == 1) then
			return { t = t, side = op.side, p = math.min(op.p, 1) }
		end
	elseif t == "peel" then
		return { t = t, q = if finite(op.q) then math.clamp(op.q, 0, 1) else 1 }
	elseif t == "gem" then
		if int(op.tooth, 1, 99) and st.teeth[op.tooth] then
			return { t = t, tooth = op.tooth }
		end
	elseif t == "suck" then
		if int(op.i, 1, #st.blackheads) then
			return { t = t, i = op.i }
		end
	elseif t == "pop" then
		if int(op.i, 1, #st.pimples) and finite(op.q) then
			return { t = t, i = op.i, q = math.clamp(op.q, 0, 1) }
		end
	elseif t == "brush" then
		if int(op.tooth, 1, 99) and st.teeth[op.tooth] and finite(op.amt) then
			return { t = t, tooth = op.tooth, amt = math.clamp(op.amt, 0, 0.5) }
		end
	elseif t == "massage" then
		if finite(op.amt) then
			return { t = t, amt = math.clamp(op.amt, 0, 0.1) }
		end
	elseif t == "slap" or t == "bump" then
		if vec(op.at, 10) and vec(op.v, 200) then
			return { t = t, at = op.at, v = op.v, free = if t == "bump" and op.free == true then true else nil }
		end
	elseif t == "mistake" then
		if type(op.kind) == "string" and State.MISTAKES[op.kind] then
			return { t = t, kind = op.kind }
		end
	elseif t == "spin" then
		if finite(op.angle) and math.abs(op.angle) < 1000 then
			return { t = t, angle = op.angle }
		end
	end
	return nil
end

-- (a list: any of them brings the tool)
local MASK = { "clay", "mask" }
local OP_UNLOCK = { cut = "starter", sweep = "starter", rinse = "wash", peel = MASK, suck = "pores", vac = "pores", pop = "pimples",
	brush = "teeth", pick = "teeth", makeup = "makeup", massage = "massage", water = "cooler", towel = "hottowel", gem = "teeth", brow = "brows",
	strip = "strips", tug = "strips" }
local PAINT_UNLOCK = { wash = "wash", mask = MASK, cream = { "pores", "mask" } }

-- Whose progression makes up the salon: the owner's alone, in Compete everybody's.
local function books(s)
	local o = Room.owner(s)
	return if o then { [o] = true } else s.present
end

local function union(s)
	local u = { starter = true }
	for p in books(s) do
		for id in profiles[p].unlocked do
			u[id] = true
		end
	end
	return u
end

-- Services nobody here is asked for: one player's switch (profile.off, House Rules) counts for all. Whoever has not been asked yet
-- counts as "all off", but only for customers still to come (asked = leave those players out).
local function offHere(s, asked: boolean?)
	local off = {}
	for p in s.present do
		for kind in profiles[p].off or (if asked then {} else Config.SWITCHES) do
			off[kind] = true
		end
	end
	return off
end

-- The building shows the best tier among present players and every present player's decor (design/SHOP.md).
local function shopDecor(s)
	local d = {}
	for p in books(s) do
		for id in profiles[p].decor or {} do
			d[id] = true
		end
	end
	return d
end
local function shopRepairs(s)
	local r = {}
	for p in books(s) do
		for id in profiles[p].repairs or {} do
			r[id] = true
		end
	end
	return r
end
local function tellHood(s)
	local line = Config.hoodLine(s.level)
	if line then
		Room.tell(s, "toast", line)
	end
end
local function furnish(s)
	local o = Room.owner(s)
	Room.set(s, "furniture", Furnishings.layout(if o then { o } else s.crew, profiles))
	local pet = s.host and profiles[s.host].pet
	if pet ~= s.shared.pet then
		Room.set(s, "pet", pet)
	end
	local covers = s.host and profiles[s.host] and profiles[s.host].covers or nil
	if covers ~= s.shared.covers then
		Room.set(s, "covers", covers)
	end
end

-- What the salon looks like and what may be used in it: clients build it from this (client/World.luau).
local function refreshShop(s)
	local u, ids = union(s), {}
	for kind, list in Config.GEAR do
		local best = list[1]
		for p in books(s) do
			local g = Config.gearOf(kind, profiles[p][kind])
			best = if g.index > best.index then g else best
		end
		s.gear[kind] = best
	end
	for id in u do
		table.insert(ids, id)
	end
	-- co-op: clients unlock tools by what onOp allows (union of present players), not only their own buys
	Room.set(s, "look", { tier = Config.tierFor(u), decor = shopDecor(s), repairs = shopRepairs(s), chair = s.gear.chair.id, cape = s.gear.cape.id, unlocks = ids })
	local level = 0
	for p in books(s) do
		level = math.max(level, profiles[p].franchise or 0)
	end
	if level ~= s.level then
		s.level = level
		tellHood(s)
	end
end

local function patienceFrac(c): number
	return Patience.left(c.drained, c.order.patience)
end

local function info(c)
	return { visit = c.visit, continued = c.continued, seq = opSeq, order = c.order, seed = c.seed, state = State.snapshot(c.state), patience = patienceFrac(c), thirsty = c.thirsty,
		walk = if c.walkAt then Room.now(c.salon) - c.walkAt else -1, queue = c.queue, waiting = c.waiting, surprise = Surprises.info(c),
		call = c.call and { c.call[1], c.call[2], snub = c.call.snub } } -- walk = seconds since they set off, -1 = still in line
end

local function say(s, chair: number, text: string)
	Room.tell(s, "say", chair, text)
end

-- To one of the people who work here, unless they are away watching another salon (they get it all when they come back).
local function tellOne(s, p: Player, ...)
	if Room.seen(p) == s and not Room.away(s, p) then
		remotes.Shop:FireClient(p, ...)
	end
end

-- Whose customer this is: everybody's who is here, or in Compete the one stylist's they sat down for.
local function crewOf(s, c)
	return if c.only then { [c.only] = s.present[c.only] } else Room.here(s)
end
-- Who gets money for them: the same people, and whoever worked on them and is only away watching another salon.
local function payees(s, c)
	local out = crewOf(s, c)
	for p in c.work do
		out[p] = s.present[p]
	end
	return out
end

local function tallyFor(s, p: Player)
	s.tally[p] = s.tally[p] or { cash = 0, served = 0, stars = 0, visits = {} }
	return s.tally[p]
end

local function targetFor(s): number
	if Room.owner(s) then -- one till: every chair's takings count in full
		return Config.dayTarget(s.shift.tier, s.shift.n, 1) * s.shift.chairs
	end
	return Config.dayTarget(s.shift.tier, s.shift.n, s.shift.chairs)
end

-- The day as one player sees it: done = customers gone, cash = their own earnings today.
local function shiftInfo(s, p: Player)
	local left = 0
	for _, c in s.chairs do
		left += if c.done then 0 else 1
	end
	if s.mode == "compete" then
		left = math.min(left, 1) -- one customer, however many chairs they sit in
	end
	return { n = s.shift.n, open = s.shift.open, size = s.shift.size, done = s.shift.spawned - left, target = targetFor(s), cash = tallyFor(s, Room.owner(s) or p).cash }
end

-- The day's event (Shared.SalonEvents), if there is anything in it for this salon. If not, they have an ordinary day and hear of none.
local function setEvent(s)
	local event, u = SalonEvents.forDay(os.time() // 86400), union(s)
	local fits = s.shift.n >= SalonEvents.FIRST and Reactions.fits(s, event)
		and (not event.vipDisguise or Vip.due(s, false))
		and (not event.maskTaste or SalonEvents.wanted(event.id, u, offHere(s)) ~= nil or (Room.owner(s) ~= nil and not (u.mask or u.clay))) -- (else one is lent)
		and (not event.gemTipBonus or u.teeth == true)
		and (not event.coopTipBonus or (#s.crew > 1 and s.mode ~= "compete"))
	local id = if fits then event.id else nil
	if id ~= s.shared.event then
		Room.set(s, "event", id)
	end
end
-- Somebody joined, or the mode changed: that may be all it took (a friend, for the co-op tips).
local function lateEvent(s)
	if s.shift.open and #s.crew > 1 and not s.shared.event then
		setEvent(s)
		local event = SalonEvents.byId(s.shared.event or "")
		if event then
			Room.tell(s, "toast", event.hook)
		end
	end
end

local function startShift(s, active: number)
	local shift = s.shift
	shift.n = 1
	for p in books(s) do
		shift.n = math.max(shift.n, profiles[p].day or 1)
	end
	shift.open, shift.spawned, shift.chairs, shift.vip = true, 0, active, nil
	shift.had = {} -- [name of a grudge, or tool on loan] = true: what the day's event has brought already
	shift.counted, shift.past = nil, nil -- (payDay, exit)
	shift.shared = #s.crew > 1
	shift.size = Config.daySize(shift.n) * active
	shift.tier = Config.tierFor(union(s))
	table.clear(s.tally)
	table.clear(s.shopping)
	local o = Room.owner(s)
	if o then
		profiles[o].resume = nil -- a guest who inherited the salon starts a day of their own: the one that waited is over
	end
	setEvent(s) -- (before "shift": its banner names the event)
	for p in s.present do
		tellOne(s, p, "shift", shiftInfo(s, p))
		Analytics.day(p, s, true)
	end
	tellHood(s)
	CrewGoal.start(s)
end

-- The first day somebody closes on a real day pays extra: a reason to come back tomorrow. Booked in the account before it is in the
-- till, so neither another slot nor a rejoin pays it again; if they are gone meanwhile it waits in the slot (Slots.claim).
local function payDaily(p: Player, prof)
	local booked = Save.daily(p, os.time() // 86400, Config.dailyBonus(Config.tierFor(prof.unlocked)))
	local due = if booked and profiles[p] == prof then Save.claim(p, prof) else 0
	if due > 0 then
		Stylist.life(prof).earned += due
		Analytics.cash(p, due, prof.cash, "Gameplay", "dailyBonus")
		Room.profile(p)
		local where = if Room.face(p) == prof then "" else " into your own salon's till"
		remotes.Shop:FireClient(p, "toast", "First shift today: +$" .. due .. where .. "! The same again tomorrow.")
		Save.save(p, prof)
	end
end

-- till = the tally that holds the day's money: their own, or the owner's (then a guest takes no bonus, stamp or day from it).
local function payDay(s, p: Player, prof, tl, target: number, till, guest: boolean?)
	local bonus = if not guest and till.cash >= target then math.floor(till.cash * Config.SHIFT.bonus) else 0
	prof.cash += bonus
	Analytics.cash(p, bonus, prof.cash, "Gameplay", "dayBonus")
	Stylist.onDay(prof, if guest and tl.served == 0 then 0 else till.cash, bonus) -- (not a record for looking on)
	if till.earnedStamp and not guest then
		Furnishings.earn(prof, Furnishings.CLOSE)
	end
	local worked = till.served + (till.helped or 0) > 0
	-- Guarantee a Day 1 closer leaves with at least 1 free Gift Box (3 stamps) once per slot.
	if not guest and not prof.firstBox and (prof.day or 1) == 1 and worked then
		prof.firstBox = true
		local need = Furnishings.COST - (prof.stamps or 0)
		if need > 0 then
			Furnishings.earn(prof, need)
		end
	end
	-- a day you only watched is not a day of your campaign; an owner's salon moves on whoever did the serving
	local counted = s.shift.counted or {} -- [UserId] = true: once a shift, also for whoever leaves during the last reveal and comes back
	s.shift.counted = counted
	if (tl.served > 0 or worked) and not counted[p.UserId] then
		counted[p.UserId] = true
		AfterRules.dayDone(prof) -- (a guest's own minigame plays too, whoever rang the bell)
	end
	if tl.served > 0 or (not guest and worked) then
		if not guest then
			prof.day = (prof.day or 1) + 1
			prof.resume = nil -- (a guest's duels moved them on: the day that waited is behind them)
			Analytics.event(p, "Day finished")
		end
		if (till.cash > 0 or tl.paid) and not prof.demo then -- (paid: their work earned, though the till has since changed owner)
			task.spawn(payDaily, p, prof) -- also for a worker leaving during the last multiplayer reveal
		end
	end
	return bonus
end

-- Compete: customers of their own, not those they helped with for the owner's till while it was co-op.
local function ownWork(tl): number
	return tl.served - (tl.lent or 0)
end

local function payDayFor(s, p: Player, target: number)
	local o, tl = Room.owner(s), tallyFor(s, p)
	local guest = if o then o ~= p else tl.lent ~= nil and ownWork(tl) == 0 -- (only ever a helper today: Compete makes it no day of theirs)
	return payDay(s, p, profiles[p], tl, target, if o then tallyFor(s, o) else tl, guest)
end

local function endShift(s, solo: boolean?)
	local shift = s.shift
	shift.open = false
	shift.nextAt = math.huge -- until somebody asks for the next day
	local target = targetFor(s)
	local o = Room.owner(s)
	local bonuses = {}
	for p in s.present do
		bonuses[p] = payDayFor(s, p, target)
	end
	if #s.crew > 1 then
		Analytics.friends(s.host, 7)
	end
	for p in s.present do
		local tl, prof = tallyFor(s, p), profiles[p]
		local till = if o then tallyFor(s, o) else tl
		local day = shift.past or { cash = till.cash, bonus = bonuses[o or p] or 0 }
		s.shopping[p] = if Room.away(s, p) then nil else true -- (nobody waits for whoever is out; Shift.watch gives them their card later)
		tl.summary = {
			n = shift.n, cash = day.cash, bonus = day.bonus, target = target, hit = day.cash >= target, served = tl.served,
			stars = if tl.served > 0 then tl.stars / tl.served else 0, best = tl.best,
			visits = tl.visits, -- stars of each customer they helped
			crew = CrewGoal.card(s, p), event = s.shared.event,
		}
		if solo then
			prof.truck = tl.summary -- already paid, kept with the day and the till until NEXT DAY
		end
		Room.profile(p)
		if Room.seen(p) == s and not Room.away(s, p) then
			remotes.Shop:FireClient(p, "summary", Cards.summary(prof, tl.summary))
		end
		task.spawn(Save.save, p, prof)
	end
end

local spawnCustomer
-- Solo: settle the last bell now. NEXT can dismiss the reveal early, or the next head loads behind the cover.
local function leave(s, chair: number, c, delay: number)
	if c.continued then
		Room.loading(s, false)
	end
	local solo = delay > 0 and #s.crew == 1 and not c.only
	if solo and s.shift.open and shiftInfo(s, s.crew[1]).done >= s.shift.size then
		endShift(s, true)
	end
	for p in s.present do
		tellOne(s, p, "today", shiftInfo(s, p))
	end
	local function clear()
		if s.chairs[chair] ~= c then
			return
		end
		if solo and chair == 1 and #s.crew == 1 and s.shift.open and not s.wanted and s.shift.spawned < s.shift.size then
			spawnCustomer(s, chair, true)
			return
		end
		s.chairs[chair] = nil
		s.nextAt[chair] = math.max(s.nextAt[chair] or 0, Room.now(s) + NEXT_DELAY)
		Room.tell(s, "customer", chair, nil)
		if s.shift.open and s.shift.spawned >= s.shift.size and not next(s.chairs) then
			endShift(s)
		end
	end
	if solo then
		c.dismiss = clear
	end
	task.delay(delay, clear)
end

-- Compete: one of the round's customers is done with. row = how that went, nil = it does not count. The last one brings the scores.
local function settle(s, c, row)
	local round = c.round
	if not round then
		return
	end
	c.round = nil
	if row then
		table.insert(round, row)
	end
	local over = true
	for _, other in s.chairs do
		over = over and other.round ~= round
	end
	if over and #round > 1 then
		local winner = Modes.rank(round) -- (also puts them in order)
		Room.tell(s, "duel", { rows = round, winner = winner, ticket = c.visit })
		s.readUntil = Room.now(s) + DUEL_REST
		for p in Room.here(s) do
			s.reading[p] = c.visit
		end
	elseif not over and row and not row.out then
		tellOne(s, c.only, "toast", "Done! The scores come when the others are.")
	end
end

-- Compete: somebody has read the scores. The next customer comes once everybody has.
function Shift.ready(player: Player, ticket)
	local s = Room.of(player)
	if not ticket or s.reading[player] ~= ticket then
		return false
	end
	s.reading[player] = nil
	return true
end

local function rowFor(c, more)
	local row = { id = c.only.UserId, name = c.only.DisplayName, total = 0, stars = 0, secs = Room.now(c.salon) - c.arriveAt, steps = {} }
	for k, v in more do
		row[k] = v
	end
	return row
end

-- Why nothing is paid (nil: all is well): untouched, or inhumanly fast (ops replayed by a script). part = how much of the order was done.
local function unpaid(s, c, part: number): string?
	if not c.workAt then
		return "Nothing done: no pay"
	end
	local least = 0
	for _, service in c.order.services do
		least += if service.kind == "haircut" then MIN_CUT_SECS else MIN_SERVICE_SECS
	end
	return if not c.order.tutorial and Room.now(s) - c.workAt < least * part then "Too rushed: no pay" else nil
end

-- Co-op: full pay to whoever worked on a customer, a share to everyone else present (no 3x farm).
local function shareOf(p: Player, helped: boolean?): number
	return (if helped then 1 else Config.SHIFT.coopShare) * (1 + Config.FRANCHISE.bonus * (profiles[p].franchise or 0))
end

-- Nobody leaves without paying: whoever has to go before the bell pays for what was done so far. No tip, no stars.
local function payWork(s, c)
	local result, all = Orders.score(c.state, c.order, c.drained), payees(s, c)
	local pay = if unpaid(s, c, result.accuracy / 100) then 0 else result.cash - result.tip
	local o = Room.owner(s)
	local pot = if o and pay > 0 then math.floor(pay * shareOf(o, true) + 0.5) else 0
	if pot > 0 then -- one till: paid once, however many worked
		profiles[o].cash += pot
		tallyFor(s, o).cash += pot
		Analytics.cash(o, pot, profiles[o].cash, "Gameplay", "customer")
		Room.profile(o)
	end
	for p in if pay > 0 then all else {} do
		local prof = profiles[p]
		local cash = pot
		if not o then
			cash = math.floor(pay * shareOf(p, c.helpers[p] == "held" or Orders.mayFinish(c.work, p, all)) + 0.5)
			prof.cash += cash
			tallyFor(s, p).cash += cash
			Analytics.cash(p, cash, prof.cash, "Gameplay", "customer")
			Room.profile(p)
		end
		if not o or p == o or c.helpers[p] then
			Stylist.life(prof).earned += cash
		end
		tellOne(s, p, "toast", string.format("%s had to go. $%d for the work so far.", c.order.name, cash))
	end
end

-- They cannot stay until the bell.
local function sendOff(s, chair: number, c)
	c.done = true
	payWork(s, c)
	settle(s, c, nil)
	leave(s, chair, c, 0)
end

local function anyWantsTutorial(s): boolean
	for p in s.present do
		if Orders.wantsTutorial(profiles[p]) then
			return true
		end
	end
	return false
end

-- What they say as they sit down.
local function hello(c): string
	return CallRules.get(c.order, "hello") or Orders.hello(c.order.line)
end

-- They set off: out of the line, or in by the door. Patience, orders and DONE wait until they sit (arriveAt).
local function walkIn(s, i: number, c)
	local secs = Motion.walkSecs(i, c.queue)
	c.walkAt, c.arriveAt = Room.now(s), Room.now(s) + secs
	task.delay(secs, function()
		if s.chairs[i] == c and not c.done then
			say(s, i, hello(c))
		end
	end)
end

-- Somebody is at work: whoever waits in line outside sets off.
local function play(s, player: Player)
	s.playing[player] = true
	Analytics.day(player, s)
	for i, c in s.chairs do
		if not c.walkAt and not c.call then
			walkIn(s, i, c)
			Room.tell(s, "walk", i)
		end
	end
end

-- Two phones: one was answered (pick), or nobody was. Without a cover in front of the chair they come in by the door now.
local function hungUp(s, i: number, c, pick: number?)
	Callers.close(i, c, pick)
	if not c.walkAt then
		walkIn(s, i, c)
		Room.tell(s, "walk", i)
	end
end

-- Sits a customer in chair i. dry = when they get thirsty, as a part of their patience (nil = never); only, round = Compete; rings = two phones first.
local function seat(s, i: number, order, seed: number, dry: number?, fresh, only: Player?, round, instant: boolean?, rings: boolean?)
	nextVisit += 1
	local c = {
		salon = s, only = only, round = round, visit = nextVisit,
		order = order, seed = seed, state = State.new(head, order, seed), fresh = fresh,
		drained = 0, arriveAt = math.huge, queue = next(s.playing) == nil, thirsty = false,
		work = {}, -- [Player] = cells and pieces they changed (Orders.mayFinish); gone = the same of everybody who left
		stuck = {}, -- [Player] = true: their device cannot build this customer
		helpers = {}, -- [Player] = true once they changed this customer (full pay; others get Config.SHIFT.coopShare)
	}
	if not only then
		Meta.onSpawn(c, head) -- may turn this customer into a regular who remembers you
	end
	order.patience *= s.gear.chair.patience * Repairs.patience(shopRepairs(s))
	order.patience *= 1 + s.shared.furniture.mood / 100 -- locked in for this visit
	if order.guide == "thirst" then
		c.thirstAt = 6
	elseif dry then
		c.thirstAt = order.patience * dry
	end
	s.chairs[i] = c
	if instant then
		c.walkAt, c.waiting = Room.now(s) - Motion.walkSecs(i), "cover" -- skip the walk, wait for the cover and mesh
	else
		if i == 1 and #s.crew == 1 and not only and not order.tutorial then
			c.waiting = "walk" -- even if the server's walk ends first, patience waits for this client
		end
	end
	c.call = if rings then Callers.offer(s, c) else nil
	if not (c.walkAt or c.queue or c.call) then
		walkIn(s, i, c)
	end
	Room.tell(s, "customer", i, info(c))
end

local function thirst(order): number?
	return if order.canThirst and rng:NextNumber() < 0.3 then rng:NextNumber(0.25, 0.55) else nil
end
local function mayOvercut(s, order)
	order.overcut = (s.shift.n >= State.OVERCUT.from and not order.tutorial) or nil -- from now on scissors can go too far
end

-- Their owner had the one turn with a late tool.
local function tasted(s, c)
	local o = c.order.lent and Room.owner(s)
	if o then
		profiles[o].tasted = true
	end
end

-- By now somebody must have come for just one quick service: what was bought for it goes before the rest of the line. (The day's last
-- customer is left to the VIP: Vip.must.)
local function quickDue(s): boolean
	return s.shift.n == Orders.QUICK.by and s.shift.spawned + 2 >= s.shift.size
end

spawnCustomer = function(s, i: number, instant: boolean?)
	local first = i == 1 and anyWantsTutorial(s) -- a brand-new player gets the scripted tutorial customer (chair 1, where everyone starts)
	local off = offHere(s)
	local fresh -- {uid = buyer, id = unlock}: stays in the buyer's queue until this visit is served (finish)
	for p in if first or Vip.must(s) or Surprises.must(s) then {} else books(s) do
		local want = quickDue(s) and Orders.nextFresh(profiles[p].fresh, off, true) or Orders.nextFresh(profiles[p].fresh, off)
		local seated = false
		for _, other in s.chairs do
			seated = seated or (not other.done and other.fresh ~= nil and other.fresh.uid == p.UserId)
		end
		-- just bought something: the next customer in the buyer's own chair wants exactly that, one purchase per visit
		if want and not seated and math.min(s.lastChair[p] or 1, s.shift.chairs) == i then
			fresh = { uid = p.UserId, id = want }
			break
		end
	end
	local isVip, u, must = not s.testCall and Vip.due(s, first or fresh ~= nil), union(s), Surprises.must(s)
	-- the mask day where nobody can paint one yet: a clay mask on loan, once, for the first with a haircut
	local event = SalonEvents.byId(s.shared.event or "")
	local lend = event ~= nil and event.maskTaste == true and not (s.testCall or first or fresh or isVip or must or u.mask or u.clay or s.shift.had.maskbrush)
	local rings = Callers.due(s) and not (first or fresh or isVip or lend)
	local order = Orders.generate(rng, u, first, s.level, off, Orders.cutShare(s.shift.n, isVip or lend or must or rings), SalonEvents.wanted(s.shared.event, u, off))
	if fresh then
		Orders.withFresh(order, rng, union(s), fresh.id, s.shift.n)
	end
	mayOvercut(s, order)
	Reactions.decorate(s, order, isVip)
	local vip = if isVip then Vip.arrive(s, order) else nil
	local seed = if order.tutorial then 328 else vip or rng:NextInteger(1, 2 ^ 30) -- 328: a plain, friendly Tilly every time
	s.shift.spawned += 1
	local o = Room.owner(s)
	if o and not first and not vip and not must and not rings then
		order.lent = Taste.offer(profiles[o], s.shift.n, fresh ~= nil, s.shift.spawned >= s.shift.size, union(s), seed)
		if lend and not order.lent and not order.guide and order.services[1].kind == "haircut" then
			order.lent, s.shift.had.maskbrush = "maskbrush", true
		end
	end
	seat(s, i, order, seed, thirst(order), fresh, nil, nil, instant, rings)
	if not s.chairs[i].call then -- (or once the phones are quiet)
		Surprises.roll(s, i, s.chairs[i])
	end
end

local function seated(s, c)
	if c.call then -- (a partner came in, or their screen never showed it)
		hungUp(s, 1, c)
	end
	if c.continued then
		Room.loading(s, false)
		say(s, 1, "Welcome back! " .. c.order.line)
	elseif c.waiting == "cover" then
		say(s, 1, hello(c))
		c.arriveAt = Room.now(s)
	else
		c.arriveAt = math.max(c.arriveAt, Room.now(s))
	end
	c.waiting = nil
end

local function copy(t)
	local out = {}
	for k, v in t do
		out[k] = if type(v) == "table" then copy(v) else v
	end
	return out
end

-- Compete: the same person with the same order sits down in front of everybody who plays, at the same moment. One of the day's customers.
local function startRound(s, people)
	local off, must, quick = offHere(s), Vip.must(s), nil
	for p in if quickDue(s) and not must then books(s) else {} do -- (purchases have no visit of their own here)
		quick = quick or Orders.nextFresh(profiles[p].fresh, off, true)
	end
	local isVip = Vip.due(s, quick ~= nil or not must and anyWantsTutorial(s))
	local order = Orders.generate(rng, union(s), false, s.level, off, Orders.cutShare(s.shift.n, isVip), SalonEvents.wanted(s.shared.event, union(s), off))
	if quick then
		Orders.withFresh(order, rng, union(s), quick, s.shift.n)
	end
	mayOvercut(s, order)
	Reactions.decorate(s, order, isVip)
	local vip = if isVip then Vip.arrive(s, order) else nil
	local seed, dry, round = vip or rng:NextInteger(1, 2 ^ 30), thirst(order), {}
	s.shift.spawned += 1
	for p in people do
		seat(s, s.seat[p], copy(order), seed, dry, nil, p, round)
	end
end

-- Done with them: what it was worth, and who gets what. ringer = nil: the bell rang by itself (Compete, LAST_CALL).
local function conclude(s, chair: number, c, result, ringer: Player?)
	c.done = true
	tasted(s, c)
	local all = payees(s, c)
	result.unpaid = unpaid(s, c, 1)
	if result.unpaid then -- served, but no pay, tip or stars to farm
		result.cash, result.tip, result.stars = 0, 0, 1
	end
	result.name = c.order.name
	result.line = if c.order.tutorial and result.stars >= 4
		then "WOW! Everyone at school is getting this cut."
		else Orders.verdict(rng, result)
	Surprises.leave(chair, c)
	Reactions.onFinish(chair, c, result)
	if c.order.disguise and not result.unpaid then
		result.line = "Surprise! It was me, " .. c.order.disguise .. "!"
	end
	for p, how in c.helpers do -- a helper did their share of the work, as the bell asks (or held the head through a squirm)
		if how ~= "held" and not Orders.mayFinish(c.work, p, all) then
			c.helpers[p] = nil
		end
	end
	if ringer and Orders.mayFinish(c.work, ringer, all) then -- alone, whoever rings has served them; beside a partner who did the work, ringing is no work
		c.helpers[ringer] = true
	end
	local before = {} -- goals, streaks and book pages are paid inside Meta: earned = whatever the till gained
	for p in all do
		before[p] = profiles[p].cash
	end
	Meta.onFinish(c, result) -- friend bonus into result.cash; helpers' regulars, book, goals, streak
	if result.stars < Orders.TIP_STARS or result.tipShare == 0 then -- (poor or unpaid work, or the timer in the red)
		result.tip = 0 -- a friend's or a teamwork bonus still counts, as part of the pay
	else -- decor and cape make a tip bigger, they do not make one
		local decorTip = s.gear.cape.tip
		for id in shopDecor(s) do
			decorTip += Config.DECOR_BY_ID[id] and Config.DECOR_BY_ID[id].tip or 0
		end
		decorTip = math.ceil(decorTip * result.tipShare)
		result.tip = (result.tip or 0) + decorTip
		result.cash += decorTip
		result.decorTip = decorTip
		local extra = SalonEvents.tip(s.shared.event, result.tip, next(c.state.gems or {}) ~= nil, #s.crew > 1 and s.mode ~= "compete")
		if extra > 0 then -- (the last thing: it goes by the whole tip)
			result.tip += extra
			result.cash += extra
			result.event, result.eventTip = s.shared.event, extra
		end
	end
	result.cash, result.tip = math.max(0, result.cash), math.max(0, result.tip or 0) -- whatever happened in the chair, nobody pays for having served somebody
	if not result.unpaid then
		Analytics.fresh(s, c, 4, result)
	end
	for p in if c.fresh and not result.unpaid then s.present else {} do -- by id: the buyer may have rejoined meanwhile
		local queue = profiles[p].fresh
		local at = p.UserId == c.fresh.uid and queue and table.find(queue, c.fresh.id)
		if at then
			table.remove(queue, at)
		end
	end
	local cards = {} -- [Player] = the result with their own pay: HudCover takes the balance before as profile.cash - result.cash
	local o = Room.owner(s)
	if o then -- one till: paid once, and everybody's card shows what the salon took
		local share = shareOf(o, true)
		local tally, pot = tallyFor(s, o), math.floor(result.cash * share + 0.5)
		profiles[o].cash += pot
		tally.cash += pot
		if next(c.helpers) then
			tally.helped = (tally.helped or 0) + 1
			if not result.unpaid then
				Furnishings.earn(profiles[o], Furnishings.SERVE)
				tally.earnedStamp = true
			end
		end
		if not all[o] then -- (away, watching somebody: the till still takes it)
			Analytics.cash(o, pot, profiles[o].cash, "Gameplay", "customer")
			Room.profile(o)
		end
	end
	for p in all do
		local prof, tl, helped = profiles[p], tallyFor(s, p), c.helpers[p]
		local share = if o then shareOf(o, true) else shareOf(p, helped)
		local cash, tip = math.floor(result.cash * share + 0.5), math.floor((result.tip or 0) * share + 0.5)
		cards[p] = table.clone(result)
		cards[p].cash, cards[p].tip = cash, tip
		cards[p].eventTip = result.eventTip and math.floor(result.eventTip * share + 0.5)
		if not o then
			prof.cash += cash
			tl.cash += cash
		end
		if helped then
			tl.paid = tl.paid or cash > 0
			if not result.unpaid and not o then
				Furnishings.earn(prof, Furnishings.SERVE)
				tl.earnedStamp = true
			end
			prof.stars += if result.unpaid then 0 else result.stars -- lifetime stars are the leaderboard
			prof.served += 1
			if helped ~= "held" and not result.unpaid and not c.only and s.mode ~= "compete" then
				Orders.learn(prof, result.steps)
			end
			tl.served += 1
			tl.lent = if o and o ~= p then (tl.lent or 0) + 1 else tl.lent
			Analytics.event(p, "Customer served")
			if p == s.host and #s.crew > 1 then
				Analytics.friends(p, 5)
			end
			tl.stars += result.stars
			table.insert(tl.visits, result.stars)
			if not tl.best or result.total > tl.best.total then
				tl.best = { name = result.name, total = result.total, stars = result.stars }
			end
			if not result.unpaid and CoverWall.record(prof, c.order, result, c.seed) and p == s.host then
				Room.set(s, "covers", prof.covers)
			end
		end
		local gained = prof.cash - before[p]
		local team = helped and next(c.helpers, next(c.helpers)) ~= nil
		Stylist.onServed(prof, result, helped, gained + (if o and o ~= p and helped then cash else 0), tip, team) -- (a guest earned it for the salon)
		Analytics.cash(p, gained, prof.cash, "Gameplay", "customer")
		Room.profile(p)
	end
	Vip.served(s, c, cards) -- pays those who worked on them double
	for _, p in Room.viewers(s) do
		remotes.Shop:FireClient(p, "result", chair, cards[p] or result)
	end
	say(s, chair, result.line)
	CrewGoal.served(s, c, result, all)
	if c.round then
		settle(s, c, rowFor(c, { total = result.total, stars = result.stars, steps = result.steps, out = if c.workAt then nil else "never started" }))
	end
	leave(s, chair, c, REVEAL_TIME)
end

-- Somebody here switched a service off, or the room lost an unlock (a franchise opened, a co-op owner left): it comes off the order of
-- whoever is in the salon, and the visit goes on with the rest. Nobody is sent away for it without paying: if there was nothing else on
-- the order they pay for what was done and go, and if that is worth nothing yet they have a trim instead (Orders.drop).
local function dropImpossible(s)
	local u, can, off = union(s), {}, offHere(s, true)
	for id in u do
		for _, service in (Config.UNLOCK_BY_ID[id] or { services = {} }).services do
			can[service] = true
		end
	end
	for i, c in s.chairs do
		if not can.thirst and (c.thirstAt or c.order.thirsty or c.state.watered) then -- no change to an ordinary trim: keep its rewind
			c.thirstAt, c.thirsty, c.order.thirsty = nil, false, nil
			Rewind.forget(c)
		end
		local gone, left = {}, 0
		for _, service in if c.done or c.order.tutorial then {} else c.order.services do
			if service.kind ~= "haircut" and (off[service.kind] or not can[service.kind]) then -- (scissors cut every style)
				gone[service.kind] = true
			else
				left += 1
			end
		end
		if not next(gone) then
			continue
		end
		if left == 0 and not unpaid(s, c, 1) then
			local result = Orders.score(c.state, c.order, c.drained)
			if result.cash > 0 then
				conclude(s, i, c, result)
				continue
			end
		end
		if left == 0 then
			c.drained = 0 -- the new job starts with fresh patience
		end
		Orders.drop(c.order, gone)
		State.drop(c.state, c.order)
		Rewind.forget(c)
		if c.fresh and Config.hides(Config.UNLOCK_BY_ID[c.fresh.id], gone) then
			c.fresh = nil -- stays in the buyer's queue
		end
		Room.tell(s, "customer", i, info(c))
		if Room.now(s) >= c.arriveAt then
			say(s, i, c.order.line)
		end
	end
end

-- Compete: whoever is done must not wait for ever on somebody who left their customer sitting.
local function lastCall(s, chair: number, c)
	if patienceFrac(c) > 0 then
		return
	end
	local waiting = false
	for _, row in c.round do
		waiting = waiting or not row.out
	end
	-- A late joiner (or somebody back from watching) has no chair in this round and cannot ring for it.
	for p in s.playing do
		if not Room.away(s, p) and not s.chairs[s.seat[p]] then
			waiting = true
		end
	end
	if not waiting then
		return
	elseif not c.callAt then
		c.callAt = Room.now(s) + LAST_CALL
		tellOne(s, c.only, "toast", "Everybody is waiting for you! The bell rings in " .. LAST_CALL .. " seconds.")
	elseif Room.now(s) >= c.callAt then
		conclude(s, chair, c, Orders.score(c.state, c.order, c.drained))
	end
end

local function tick(s, dt: number)
	local here, count = Room.here(s), 0
	for _ in here do
		count += 1
	end
	if count == 0 or s.pausedAt or not head then
		return
	end
	local shift, chairs = s.shift, s.chairs
	local waiting = false -- somebody in a chair whose clock runs: without one there is nothing to pause
	for _, c in if shift.open then chairs else {} do
		waiting = waiting or not (c.done or c.waiting)
	end
	if waiting and Room.asleep(s) and Room.pause(s, true, true) then
		return
	end
	for p in if shift.open then s.playing else {} do -- time spent running the shop: not the title, not the evening's shopping
		if here[p] then
			Stylist.life(profiles[p]).time += dt
		end
	end
	local canSeat = false
	for p in here do
		canSeat = canSeat or (s.unable[p] or 0) < UNABLE_MAX
	end
	if s.wanted and not next(chairs) then
		if s.mode == "compete" and shift.open then -- a guest's duels were their own day: settle it before the owner's till takes over
			local target = targetFor(s)
			for p in s.present do
				local tl = s.tally[p]
				if p ~= s.host and tl and ownWork(tl) > 0 then
					payDay(s, p, profiles[p], tl, target, tl)
					s.tally[p] = nil
				end
			end
		end
		Room.setMode(s, s.wanted)
		furnish(s)
		refreshShop(s)
		lateEvent(s)
		CrewGoal.refresh(s)
	end
	local active = 1 -- customers at a time, as the day's count and goal see it (Compete: the same customer in every chair is one)
	local t = Room.now(s)
	if not canSeat and t >= s.memoryAt then
		s.memoryAt = t + 6
		Room.tell(s, "toast", NO_MEMORY)
	end
	if canSeat and not shift.open and (t >= shift.nextAt or not next(s.shopping)) and not next(chairs) then
		startShift(s, active)
	elseif shift.open and active ~= shift.chairs and shift.spawned < shift.size then -- (none left to come: the goal stands)
		-- somebody joined or left mid-day: rescale only the customers still to come, and the per-player goal with them
		shift.size = shift.spawned + math.ceil((shift.size - shift.spawned) * active / shift.chairs)
		shift.chairs = active
		for p in s.present do
			tellOne(s, p, "today", shiftInfo(s, p))
		end
	end
	if s.mode == "compete" and t >= (s.idleAt or 0) then -- an empty chair with no reason given looks broken
		s.idleAt = t + 10
		local busy = false
		for _, c in chairs do
			busy = busy or not c.done
		end
		for p in if busy then here else {} do
			if s.playing[p] and not chairs[s.seat[p]] then
				tellOne(s, p, "toast", "Your next customer comes when the others finish.")
			end
		end
	end
	if next(s.reading) and t >= s.readUntil then
		table.clear(s.reading)
	end
	local due = canSeat and shift.open and not s.wanted and not next(s.reading)
	if due and s.mode == "compete" and shift.spawned < shift.size and not next(chairs) then
		local people, rested = {}, true
		for p in here do
			people[p] = s.playing[p]
		end
		for _, at in s.nextAt do
			rested = rested and t >= at
		end
		if rested and next(people) then
			startRound(s, people)
		end
	end
	for i = 1, #Config.CHAIRS do
		local c = chairs[i]
		if not c then
			if due and s.mode ~= "compete" and i <= active and t >= (s.nextAt[i] or 0) and shift.spawned < shift.size then
				spawnCustomer(s, i)
			end
		elseif c.call and t >= c.call.till then
			hungUp(s, i, c)
		elseif not c.done and t >= c.arriveAt and not Rewind.held(c) then
			Rewind.keep(c, t)
			local held = Surprises.tick(s, i, c, t)
			if not held and not c.order.tutorial and not c.waiting and Taste.ticks(c.order, c.touchedAt, t) then -- no clock while learning, walking or building the head
				c.drained += math.min(dt, t - c.arriveAt) * (if c.thirsty then Patience.THIRSTY else 1)
			end
			if c.thirstAt and c.drained >= c.thirstAt then
				c.thirstAt = nil
				if not c.state.watered then -- already had a drink: skip
					c.thirsty = true
					c.order.thirsty = true
					say(s, i, Orders.line(rng, "thirsty"))
				end
			end
			local zone = Patience.zone(patienceFrac(c)) -- an empty timer changes nothing more: they sit there until somebody rings
			if zone ~= c.zone then
				c.zone = zone
				local line = Orders.zoneLine(rng, c.order, zone)
				if line then
					say(s, i, line)
				end
			end
			if c.round then
				lastCall(s, i, c)
			end
		end
	end
end

local function broadcastMood(s)
	for i, c in s.chairs do
		if not c.done then
			Room.tell(s, "mood", i, { patience = patienceFrac(c), thirsty = c.thirsty })
		end
	end
end

local NOT_WORK = { slap = true, bump = true, spin = true, mistake = true } -- ops that do not earn a full co-op share

local function popped(state): number
	local n = 0
	for _, spot in state.pimples do
		n += if spot.popped then 1 else 0
	end
	return n
end

-- More than one colour on a shape of makeup.
local function mixed(coat): boolean
	local first = next(coat)
	return first ~= nil and next(coat, first) ~= nil
end

local function onOp(player: Player, chair, op, visit)
	local s = Room.of(player)
	if not s or s.shared.paused or (s.loading and not s.playing[player]) or Room.away(s, player) then
		return
	end
	-- the toothbrush sends an op per tooth (up to 8) every 0.15 s
	if not (if type(op) == "table" and op.t == "brush" then allow(player, "brush", 60, 60) else allow(player, "op", 40, 60)) then
		return
	end
	if not int(chair, 1, #Config.CHAIRS) then
		return
	end
	local c = s.chairs[chair]
	if c and c.call and c.visit == visit and type(op) == "table" and op.t == "call" then -- (before they are in the chair)
		local over, pick = Callers.onOp(c, op)
		if over then
			hungUp(s, chair, c, pick)
		end
		return
	end
	if not c or c.visit ~= visit or c.done or (Room.now(s) < c.arriveAt and c.waiting ~= "cover") or Rewind.held(c) or (c.only and c.only ~= player) then
		return
	end
	if type(op) == "table" and op.t == "react" then
		return Reactions.onReact(player, chair, c, op)
	elseif type(op) == "table" and op.t == "surprise" then
		return Surprises.onOp(player, chair, c, op)
	end
	local clean = sanitize(op, c.state, c.order)
	if not clean then
		return
	end
	local need = if clean.t == "paint" then PAINT_UNLOCK[clean.layer] else OP_UNLOCK[clean.t]
	if clean.t == "brow" and clean.to == 0 then
		need = "starter" -- the first scissors take a brow off just as well; only the pencil has to be bought
	end
	local lent = Taste.allows(c.order, clean)
	local owned, u = need == nil or lent, union(s)
	for _, id in if type(need) == "table" then need else { need } do
		owned = owned or u[id] == true
	end
	if not owned then
		return
	end
	if clean.t == "massage" and not allow(player, "rub", 20, 20) then
		return
	end
	local rate = State.OP_RATE[clean.t]
	if rate and not allow(player, clean.t, rate, rate * 2) then
		return
	end
	-- A mask peeled before it set (State.MASK_SET after the last stroke, some slack for latency) tears.
	if clean.t == "peel" and Room.now(s) - (c.maskAt or 0) < State.MASK_SET * 0.75 then
		clean.q = math.min(clean.q, 0.5)
	end
	if clean.t == "tug" and Room.now(s) - (c.stripAt or 0) < State.STRIP.set * 0.75 then -- still damp (some slack for latency)
		return
	end
	local work = State.workIn(c.state, clean)
	local cellRate = State.CELL_RATE[clean.t]
	if cellRate and not allow(player, "cells:" .. clean.t, cellRate, cellRate, work) then
		return
	end
	if clean.t == "brush" and not allow(player, "scrub", 12, 4, math.min(clean.amt, c.state.teeth[clean.tooth])) then
		return
	end
	local before = if clean.t == "peel" then popped(c.state) else nil
	local coat = if clean.t == "makeup" then c.state.makeup[clean.kind] else nil
	local two = coat ~= nil and mixed(coat)
	if not State.apply(c.state, clean) then
		return
	end
	if coat and (two or mixed(coat)) then
		clean.now = State.mapToPairs(coat) -- the order of two colours matters, so everybody takes the server's result (Lobby.acceptOp)
	end
	if clean.free and not allow(player, "freeSlap", 0, 1) then
		clean.free = nil -- one a session, as the client has it (init.client send)
	end
	-- A mask is one action for co-op, but can pop several pimples for the card.
	local counted = if before then popped(c.state) - before else work
	profiles[player].emptied = nil
	Stylist.onOp(profiles[player], clean, counted)
	Rewind.onOp(c, profiles[player], clean, counted)
	s.unable[player], c.stuck[player] = nil, nil -- they can see this one after all
	if clean.t == "paint" and clean.layer == "mask" then
		c.maskAt = Room.now(s)
	elseif clean.t == "strip" then
		c.stripAt = Room.now(s)
	end
	if lent then
		tasted(s, c) -- (their play is no work: nobody is paid a share for it, and the bell does not count it)
	elseif not NOT_WORK[clean.t] then
		if c.waiting then
			seated(s, c) -- a first stroke can arrive before the client's ready message
		end
		if clean.t == "cut" then
			Analytics.step(player, profiles[player], 3)
			Surprises.onCut(chair, c, clean.cells)
			Surprises.snack(chair, c)
		end
		if not c.workAt then
			Analytics.fresh(s, c, 3)
		end
		c.helpers[player] = c.helpers[player] or true -- (keeps "held")
		c.work[player] = (c.work[player] or 0) + work
		c.workAt, c.touchedAt = c.workAt or Room.now(s), Room.now(s)
		s.lastChair[player] = chair
	end
	opSeq += 1
	for _, p in Room.viewers(s) do
		remotes.Op:FireClient(p, chair, clean, player.UserId, opSeq, c.visit)
	end
	Reactions.observe(player, chair, c, clean)
	if clean.t == "water" and c.thirsty then
		c.thirsty = false
		say(s, chair, Orders.line(rng, "quenched"))
	elseif clean.t == "slap" and now() - (c.slapSaid or -10) > 3 then
		c.slapSaid = now()
		say(s, chair, Orders.line(rng, "slap"))
	elseif clean.t == "brow" and clean.to == 0 and not BrowCut.slitsOf(c.order) and now() - (c.browSaid or -10) > 8 then
		c.browSaid = now()
		say(s, chair, Orders.line(rng, "brow"))
	end
end

-- Hands.encode sends a four-byte header, one or two gloves, and one optional six-byte grip.
local function validHands(buf: buffer): boolean
	local size = buffer.len(buf)
	if size < 4 or not Config.CHAIRS[buffer.readu8(buf, 0)] or not Config.VIEWS[buffer.readu8(buf, 1)] then
		return false
	end
	local count = buffer.readu8(buf, 2)
	local bytes = 4 + 21 * count
	if count < 1 or count > 2 or (size ~= bytes and size ~= bytes + 6) then
		return false
	end
	local grip = false
	for i = 0, count - 1 do
		local at = 4 + i * 21
		local p = Vector3.new(buffer.readf32(buf, at), buffer.readf32(buf, at + 4), buffer.readf32(buf, at + 8))
		if not vec(p, 1e5) or buffer.readu8(buf, at + 19) > #Config.TOOLS then
			return false
		end
		local look = Vector3.new(buffer.readi8(buf, at + 12), buffer.readi8(buf, at + 13), buffer.readi8(buf, at + 14))
		local up = Vector3.new(buffer.readi8(buf, at + 15), buffer.readi8(buf, at + 16), buffer.readi8(buf, at + 17))
		if look:Cross(up).Magnitude < 1 then
			return false
		end
		grip = grip or bit32.band(buffer.readu8(buf, at + 20), 16) ~= 0
	end
	return size == bytes + (if grip then 6 else 0)
end

local function onHands(player: Player, buf, stream)
	local s = Room.of(player)
	if not s or s.shared.paused or not stream or s.stream[player] ~= stream or typeof(buf) ~= "buffer" or buffer.len(buf) > 1000 then
		return
	end
	if not allow(player, "hands", 25, 30) or not validHands(buf) then
		return
	end
	for _, p in Room.viewers(s) do
		if p ~= player then
			remotes.Hands:FireClient(p, player.UserId, buf, stream)
		end
	end
end

-- A spectator's camera (Spectate.encode), to the stylists of the salon they watch and nobody else. Workers peeking at their own send nothing.
local function onLook(player: Player, buf)
	local s = Room.seen(player)
	if not s or s.present[player] or not allow(player, "look", Spectate.RATE, Spectate.RATE * 1.5) or not Spectate.decode(buf) then
		return
	end
	for p in Room.here(s) do
		remotes.Look:FireClient(p, player.UserId, buf)
	end
end

local function finish(s, player: Player, chair, visit)
	if not int(chair, 1, #Config.CHAIRS) then
		return nil, "Bad chair"
	end
	local c = s.chairs[chair]
	if not c or c.visit ~= visit or c.done then
		return nil, "No customer here"
	end
	if c.only and c.only ~= player then
		return nil, "That one is " .. c.only.DisplayName .. "'s customer!"
	end
	if Room.now(s) < c.arriveAt then
		return nil, "They just walked in!"
	elseif Rewind.held(c) then
		return nil, "Time is still running backwards!"
	end
	local here = crewOf(s, c)
	local overdue = c.order.tutorial and Room.now(s) - c.arriveAt >= Config.LESSON.secs
	-- a partner who did it all and walked off must not hold up the bell (conclude still looks at the shares)
	local idle = Room.now(s) - (c.touchedAt or 0) >= IDLE_BELL and Orders.unfinished(c.state, c.order) == nil
	if not Orders.mayFinish(c.work, player, here, overdue or idle or patienceFrac(c) == 0) then
		return nil, "Do a fair share of the work on " .. c.order.name .. " first, then ring."
	end
	local result = Orders.score(c.state, c.order, c.drained)
	if c.order.tutorial and result.steps[1].score < Config.LESSON.cut and not overdue then -- the first customer always leaves with a real haircut
		return nil, string.format("Not done yet: %d%%. Cut the red patches!", result.steps[1].score)
	end
	for p in if c.order.tutorial then s.present else {} do -- one lesson for everybody here: an idle newcomer does not bring Tilly back
		if Orders.wantsTutorial(profiles[p]) then
			profiles[p].noTutorial = true
		end
	end
	Analytics.step(player, profiles[player], 4)
	conclude(s, chair, c, result, player)
	return result
end

-- "Skip" on the tutorial note: no more Tilly for this player, and she leaves unless another newcomer is still learning on her.
local function skipTutorial(s, player: Player)
	if Orders.wantsTutorial(profiles[player]) then
		Analytics.skipped(player)
	end
	profiles[player].noTutorial = true
	local c = s.chairs[1]
	if c and c.order.tutorial and not c.done and not anyWantsTutorial(s) then
		sendOff(s, 1, c)
	end
	return true, "Lesson skipped. Real customers are on their way!"
end

-- A client could not build this customer after several tries (out of mesh memory): nobody can work on them there. Send them
-- off without hard feelings once everyone here is stuck (paid, if somebody could work on them before); while a partner still sees them,
-- the partner serves them, and once the timer is empty anybody may ring.
local function stuck(s, player: Player, chair, visit)
	local c = int(chair, 1, #Config.CHAIRS) and s.chairs[chair]
	if not c or c.visit ~= visit or c.done or Rewind.held(c) or (c.only and c.only ~= player) then
		return false
	end
	c.stuck[player] = true
	for p in crewOf(s, c) do
		-- a device short of memory builds only the chair it looks at: two of them, stuck at different chairs, are both stuck
		local isStuck = c.stuck[p]
		for _, other in if c.helpers[p] then {} else s.chairs do -- whoever has worked on this customer does see them
			isStuck = isStuck or (not other.done and other.stuck[p])
		end
		if not isStuck then
			return false, "This device can't show " .. c.order.name .. ". Your partner still can."
		end
	end
	sendOff(s, chair, c)
	for p in crewOf(s, c) do -- counted only now: beside a partner who serves, a failure says nothing about playing alone later
		s.unable[p] = (s.unable[p] or 0) + 1
		if s.unable[p] == UNABLE_MAX then
			Analytics.noMemory(p)
		end
	end
	if s.unable[player] >= UNABLE_MAX then
		return true, NO_MEMORY
	end
	return true, c.order.name .. " couldn't make it in. Sending the next customer."
end

local function buyDecor(s, player: Player, prof, d)
	prof.decor = prof.decor or {}
	if prof.decor[d.id] then
		return false, "Already owned"
	end
	if Config.tierFor(prof.unlocked) < d.tier then
		return false, "Renovate to " .. Config.SHOP_TIERS[d.tier].name .. " first"
	end
	if prof.cash < d.price then
		return false, "Need $" .. (d.price - prof.cash) .. " more", d.price - prof.cash
	end
	prof.cash -= d.price
	prof.decor[d.id] = true
	Room.profile(player)
	task.spawn(Save.save, player, prof)
	refreshShop(s)
	return true, d.name .. " added! +$" .. d.tip .. " tips"
end

local function buyGear(s, player: Player, prof, g)
	local own = Config.gearOf(g.kind, prof[g.kind])
	if g.index <= own.index then
		return false, "Already owned"
	end
	if g.index > own.index + 1 then
		return false, "Get the " .. Config.GEAR[g.kind][own.index + 1].name .. " first"
	end
	if prof.cash < g.price then
		return false, "Need $" .. (g.price - prof.cash) .. " more", g.price - prof.cash
	end
	prof.cash -= g.price
	prof[g.kind] = g.id
	Room.profile(player)
	task.spawn(Save.save, player, prof)
	refreshShop(s)
	local best = s.gear[g.kind]
	return true, if best.index > g.index
		then g.name .. " bought! Your partner's " .. best.name .. " stays out while they are here."
		else g.name .. "! " .. Config.gearLine(g)
end

local function buyRepair(s, player: Player, prof, r)
	local ok, line, short = Repairs.buy(prof, r.id, Config.tierFor(prof.unlocked))
	if ok then
		Room.profile(player)
		task.spawn(Save.save, player, prof)
		refreshShop(s)
	end
	return ok, line, short
end

local function buyStone(player: Player, prof)
	local stone = Config.TIME_STONE
	local owns = Rewind.owns(player, prof) -- (may yield: everything else is looked at after it)
	if owns or prof.timeStone then
		return false, "You already have the " .. stone.name
	elseif owns == nil or profiles[player] ~= prof then
		return false, "Roblox isn't answering. Try again in a moment." -- (maybe they have the pass)
	elseif prof.cash < stone.price then
		return false, "Need $" .. (stone.price - prof.cash) .. " more", stone.price - prof.cash
	end
	prof.cash -= stone.price
	prof.timeStone = true
	Room.profile(player)
	task.spawn(Save.save, player, prof)
	return true, "The " .. stone.name .. " is yours!"
end

-- Returns whether, what to tell them, and the cash that is missing if nothing else is in the way (client/CashPrompt).
local function buy(s, player: Player, id)
	local prof = profiles[player]
	if id == Config.TIME_STONE.id then -- from the catalogue, any time, like the licence
		return buyStone(player, prof)
	elseif s.shift.open then
		return false, "The supply truck comes at closing time. Closed until then!"
	end
	if type(id) == "string" and Config.DECOR_BY_ID[id] then
		return buyDecor(s, player, prof, Config.DECOR_BY_ID[id])
	end
	if type(id) == "string" and Config.GEAR_BY_ID[id] then
		return buyGear(s, player, prof, Config.GEAR_BY_ID[id])
	end
	if type(id) == "string" and Repairs.BY_ID[id] then
		return buyRepair(s, player, prof, Repairs.BY_ID[id])
	end
	local u = type(id) == "string" and Config.UNLOCK_BY_ID[id]
	if not u then
		return false, "Unknown item"
	end
	if prof.unlocked[id] then
		return false, "Already owned"
	end
	if not table.find(Config.offers(prof), u) then
		local need = Config.waitsFor(u, prof.unlocked, prof.off)
		return false, if need then "Unlock " .. need.name .. " first" else u.name .. " comes on a later truck"
	end
	local day = Config.saleDay(prof)
	if prof.day <= day then
		return false, u.name .. " can't come before the close of day " .. day
	end
	if prof.cash < u.price then
		return false, "Need $" .. (u.price - prof.cash) .. " more", u.price - prof.cash
	end
	prof.cash -= u.price
	Config.take(prof, id)
	prof.fresh = prof.fresh or {}
	table.insert(prof.fresh, id)
	Room.profile(player)
	task.spawn(Save.save, player, prof)
	for _, p in Room.viewers(s) do
		if p ~= player then
			remotes.Shop:FireClient(p, "bought", id) -- (before the new look: their camera goes to it too)
		end
	end
	refreshShop(s)
	return true, "Unlocked " .. u.name .. "!"
end

-- Late-game sink: with every unlock owned, pay a rising fee to restart unlocks for permanent extra pay.
local function franchise(s, player: Player)
	local prof = profiles[player]
	local F, level = Config.FRANCHISE, prof.franchise or 0
	if level >= F.max then
		return false, "Your franchise is maxed out"
	end
	for _, u in Config.UNLOCKS do
		if not prof.unlocked[u.id] and not Config.hides(u, prof.off) then
			return false, "Own every unlock first"
		end
	end
	local fee = F.fee * (level + 1)
	if prof.cash < fee then
		return false, "Need $" .. (fee - prof.cash) .. " more", fee - prof.cash
	end
	prof.cash -= fee
	prof.franchise = level + 1
	prof.unlocked, prof.fresh, prof.early = Orders.newSalon(prof.franchise), nil, nil
	prof.repairs = {} -- another old building
	Room.profile(player)
	task.spawn(Save.save, player, prof)
	refreshShop(s)
	dropImpossible(s)
	return true, string.format("New franchise opened! +%d%% pay forever.", math.round(prof.franchise * F.bonus * 100))
end

----------------------------------------------------------------------------------------------------
-- Who is in which salon

-- Turns a client to a salon and sends it whole: Shop("enter", {id, watch, slot, shared, chairs, seq, profile, shift, summary}). Every later
-- message is a change to that; ops up to `seq` are already in it.
local function show(player: Player, s, peek: boolean?)
	Room.look(player, s, peek)
	local own = s.present[player] == true and not peek
	local list = {}
	for i = 1, #Config.CHAIRS do
		local c = s.chairs[i]
		list[i] = if c and not c.done then info(c) else false
	end
	local tl = s.tally[player]
	remotes.Shop:FireClient(player, "enter", {
		id = s.id, watch = not own, slot = profiles[player].testSlot or Save.slotOf(player), shared = s.shared, chairs = list, seq = opSeq, profile = Room.face(player),
		stoneRest = math.max(0, s.stoneAt - Room.now(s)),
		shift = if own then shiftInfo(s, player) else nil,
		summary = if own and tl and not s.shift.open then Cards.summary(profiles[player], tl.summary) else nil,
	})
end

-- Joined between two days: they see how the salon's day went and get their turn at the truck, like everybody. Nothing is paid for it.
local function latecomer(s, player: Player)
	local o = Room.owner(s)
	local day = tallyFor(s, o or s.host).summary
	if s.shift.open or not day or not next(s.shopping) then -- (nobody shopping: the next day is about to start)
		return
	end
	s.shopping[player] = true
	tallyFor(s, player).summary = {
		n = day.n, cash = if o then day.cash else 0, bonus = if o then day.bonus else 0, target = day.target, hit = o ~= nil and day.hit,
		served = 0, stars = 0, visits = {}, crew = CrewGoal.card(s, player),
	}
end

local function enter(player: Player, s, playing: boolean?)
	Room.join(s, player)
	Analytics.enter(player, profiles[player], Save.slotOf(player), s.host ~= player)
	furnish(s)
	local truck, record = profiles[player].truck, profiles[player].resume
	if #s.crew == 1 then -- (a guest's own day waits in their save until they are back)
		profiles[player].resume = nil
	end
	if #s.crew == 1 and truck then -- a fresh salon after quitting at the last bell
		s.shift.n, s.shift.nextAt = truck.n, math.huge
		s.shopping[player], tallyFor(s, player).summary = true, truck
		Room.set(s, "event", truck.event) -- (its minigame is still to come)
	elseif #s.crew == 1 and record then
		nextVisit += 1
		local c = Continue.restore(record, s, player, head, nextVisit)
		if c and c.meta then
			Meta.resume(c)
		end
		if c and record.chair.reaction then
			Reactions.restore(c, player, record.chair.reaction)
		end
		if c then
			Surprises.roll(s, 1, c)
		end
	elseif s.chairs[1] and s.chairs[1].waiting then
		seated(s, s.chairs[1]) -- a partner joined: the cover no longer holds up the salon
	end
	if #s.crew > 1 then
		latecomer(s, player)
	end
	if playing then -- (the host may still be on the title)
		play(s, player)
	end
	refreshShop(s)
	dropImpossible(s) -- (what they switched off)
	lateEvent(s)
	for i = 1, #Config.CHAIRS do
		if not s.chairs[i] then
			s.nextAt[i] = math.max(s.nextAt[i] or 0, Room.now(s) + 3) -- give the client a moment to build the place first
		end
	end
	if synced[player] then
		show(player, s)
	end
	CrewGoal.refresh(s, player)
end

-- Out of their salon, wherever they go next. True if they had pressed Play.
local function exit(player: Player): boolean?
	local s = Room.of(player)
	local playing, hosted = s and s.playing[player], s and s.host == player
	local kept = s and Continue.capture(player, profiles[player]) -- their solo day: for the next visit, or for after a friend's salon
	if kept then
		profiles[player].resume = kept
	end
	if s then
		CrewGoal.leaving(s, player)
	end
	-- The owner goes while others stay: the day was theirs. Unfinished work is paid into their till and walks out,
	-- and the next owner starts their own day.
	if s and Room.owner(s) == player and #s.crew > 1 and s.shift.open and shiftInfo(s, player).done < s.shift.size then
		for i, c in s.chairs do
			if not (c.done or c.order.tutorial) then
				sendOff(s, i, c)
			end
		end
		s.shift.open, s.shift.nextAt = false, 0
		if s.crewGoal then
			s.crewGoal.carry = true -- what the others did for the crew goal goes with them into that day
		end
	end
	-- The last bell earned the day even if this player leaves before the mirror reveal ends.
	if s and s.shift.open and shiftInfo(s, player).done == s.shift.size then
		local bonus = payDayFor(s, player, targetFor(s))
		if Room.owner(s) == player and #s.crew > 1 and not s.shift.past then
			s.shift.past = { cash = tallyFor(s, player).cash, bonus = bonus } -- the till goes with them: the others' closing card still tells of it
		end
	end
	for _, c in if s then s.chairs else {} do -- nobody will ring for these: their own in Compete, everybody's when the last one goes
		if not c.done and (c.only == player or #s.crew == 1) and not kept and not profiles[player].testSlot then
			payWork(s, c)
		end
	end
	Room.leave(player)
	if not s then
		return playing
	end
	for p in s.present do
		Room.profile(p) -- the owner may have been the one who left
	end
	s.lastChair[player], s.unable[player], s.shopping[player], s.tally[player] = nil, nil, nil, nil
	if s.gone then
		table.clear(s.chairs) -- nobody left to serve; whatever still waits in a task.delay finds an empty chair
		for _, p in Room.viewers(s) do -- the show is over
			Shift.watch(p, nil)
			remotes.Shop:FireClient(p, "toast", "That salon has closed. You're back in yours.")
		end
		return playing
	end
	if #s.crew == 1 then
		Analytics.visitOver(s.crew[1]) -- alone in it now: nobody's guest
	end
	for _, p in if hosted then Room.viewers(s) else {} do -- the shop, the till and the day may all change now: say why
		remotes.Shop:FireClient(p, "toast", player.DisplayName .. (if p == s.host then " left. This is your salon now." else " left. This is " .. s.host.DisplayName .. "'s salon now."))
	end
	Boombox.left(s, player)
	furnish(s)
	refreshShop(s)
	for i, c in s.chairs do
		c.work.gone = (c.work.gone or 0) + (c.work[player] or 0) -- (server/Vip: nobody is paid double for what a leaver did)
		c.work[player], c.helpers[player], c.stuck[player] = nil, nil, nil
		Rewind.left(c, player, profiles[player])
		if c.only == player and not c.done then -- Compete: their customer goes with them, and so does the round
			c.done = true
			settle(s, c, rowFor(c, { out = "left" }))
			leave(s, i, c, 0)
		end
	end
	dropImpossible(s)
	CrewGoal.refresh(s)
	return playing
end

-- Moves somebody who is in the game to another salon: a host's, or (Room.new()) one of their own again.
function Shift.move(player: Player, s)
	enter(player, s, exit(player))
end

-- Shows somebody another salon while they stay in their own; nil brings them back. peek: their own, but only to look at.
function Shift.watch(player: Player, s, peek: boolean?)
	local own = Room.of(player)
	show(player, s or own, peek)
	if s then
		own.shopping[player] = nil -- nobody waits for whoever is out (endShift)
	end
	local tl = own.tally[player]
	if not s and tl and tl.summary and not own.shift.open then
		own.shopping[player] = true -- the day closed without them: the truck waits, as for everybody
	end
end

-- The host's choice. Customers somebody is working on are served first; the others make room. now = the host would not wait:
-- those go too, paid for the work so far (a lesson is finished all the same).
function Shift.setMode(s, mode: string, now: boolean?)
	s.wanted = if mode ~= s.mode then mode else nil
	-- A duel is one visit. Once any copy is in progress (even a score whose reveal is already gone), keep all of them.
	if s.wanted and s.mode == "compete" and not now then
		for _, c in s.chairs do
			if c.done or c.workAt or (c.round and #c.round > 0) then
				return
			end
		end
	end
	local out = {}
	for i, c in if s.wanted then s.chairs else {} do
		local worked = c.workAt or c.continued
		if not (c.done or c.order.tutorial or (worked and not now)) then
			out[i] = c
			c.done = true
			s.shift.spawned -= if s.mode == "compete" or worked then 0 else 1 -- never served: the day still has them to come
		end
	end
	if s.mode == "compete" and next(out) and not now then
		s.shift.spawned -= 1 -- (a whole round is one of the day's customers)
	end
	for i, c in out do
		sendOff(s, i, c)
	end
end

local function onRequest(player: Player, kind, arg, visit)
	if not allow(player, "req", 6, 10) then
		return nil, "Slow down"
	end
	if kind == "sync" then -- their client listens: from now on it is shown its salon, whenever that changes
		Analytics.title(player)
		local deadline = now() + 15
		while not Room.of(player) and player.Parent and now() < deadline do
			task.wait(0.2)
		end
		if not Room.of(player) then
			return nil, "Still loading"
		end
		if not synced[player] then Analytics.event(player, "Save opened") end
		synced[player] = true
		show(player, Room.of(player))
		return true
	end
	local s, prof = Room.of(player), profiles[player]
	if not s then
		return nil, "Still loading"
	end
	if kind == "distance" or kind == "volume" or kind == "voiceVolume" or kind == "musicVolume" then -- camera and volume sliders; saved with the account
		if not prof or not finite(arg) or arg < 0 or arg > 1 then
			return false
		end
		prof[kind] = arg
		return true
	elseif kind == "voices" or kind == "ambient" or kind == "zoomHold" or kind == "cheatClosed" or kind == "builderSeen" or kind == "starterSeen" or kind == "closingSeen" or kind == "truckSeen" or kind == "spraySeen" or kind == "lipsSeen" or kind == "blushSeen" or kind == "shadowSeen" then -- House Rules and help seen; saved with the account
		if not prof or type(arg) ~= "boolean" then
			return false
		end
		prof[kind] = arg
		return true
	elseif kind == "relearnt" then -- that lesson is on their screen again: the count starts over
		if not prof or type(arg) ~= "string" or not Orders.relearns(prof, arg) then
			return false
		end
		prof.poor[arg] = nil
		return true
	elseif kind == "off" or kind == "tracksOff" then -- House Rules: services and music switched off, {[id] = true}; saved with the account
		if not prof or type(arg) ~= "table" or (s.shared.paused and kind == "off") then
			return false
		end
		local set = {}
		if kind == "off" then
			for id in Config.SWITCHES do
				set[id] = if arg[id] == true then true else nil
			end
		else
			for _, m in Config.MUSIC do
				set[m.id] = if arg[m.id] == true then true else nil
			end
		end
		prof[kind] = set
		if kind == "off" then
			Room.profile(player) -- the truck and the catalogue follow it
			if s and not Room.away(s, player) then
				dropImpossible(s)
			end
		end
		return true
	end
	if prof and (kind == "play" or kind == "buy" or kind == "franchise" or kind == "furnish") then
		prof.emptied = nil -- a deleted slot is in use again (Save.delete)
	end
	if kind == "play" then
		if not s.playing[player] then Analytics.event(player, "Pressed play") end
		Analytics.step(player, prof, 2)
		play(s, player)
		return true
	elseif Room.away(s, player) then
		return nil, "You are visiting another salon. Go back to yours first."
	elseif (kind == "buy" or kind == "franchise" or kind == "furnish") and Room.owner(s) and Room.owner(s) ~= player then
		return false, "Only " .. s.host.DisplayName .. " spends the salon's money."
	elseif kind == "furnish" then
		if visit ~= s.id or Room.seen(player) ~= s then
			return false, "The salon changed."
		end
		local had = prof.cash
		local ok, reply, short = Furnishings.request(prof, s.shared.furniture, player.UserId, arg, Gifts.dice(player, arg, decorRng), Gifts.allowed(player))
		if ok then
			if arg.action ~= "open" then
				furnish(s)
				if arg.action == "place" and arg.from == nil then
					Analytics.placed(player)
				end
			elseif prof.cash < had then
				Analytics.cash(player, prof.cash - had, prof.cash, "Shop", "gift_" .. arg.box)
				if arg.box == "pet" then -- dear, and there is only one of each: not left to the next round of saves
					task.spawn(Save.save, player, prof)
				end
			end
			Room.profile(player)
		end
		return ok, reply, short
	elseif kind == "dev" then
		return Shift.dev(player, arg, visit)
	elseif kind == "pause" then
		if not visit or visit ~= s.stream[player] or not s.playing[player] or type(arg) ~= "boolean" then
			return false
		end
		return Room.pause(s, arg)
	end
	if s.shared.idle and kind ~= "seated" and kind ~= "stuck" then -- (those two the client sends by itself)
		Room.pause(s, false) -- a key pressed under the pause nobody asked for: they are back
	end
	if kind ~= "seated" and (s.shared.paused or (s.loading and kind ~= "stuck")) then
		return nil, "Resume the salon first."
	elseif kind == "finish" then
		return finish(s, player, arg, visit)
	elseif kind == "nextCustomer" then
		local c = s.chairs[1]
		if c and c.visit == arg and c.dismiss and #s.crew == 1 then
			c.dismiss()
		end
		return true
	elseif kind == "seated" then
		local c = s.chairs[1]
		if c and c.waiting and c.visit == arg then
			if not s.playing[player] then
				return false -- the client retries after Play, even if the first request was throttled
			end
			seated(s, c)
		end
		return true
	elseif kind == "buy" or kind == "franchise" then
		local was = prof.cash
		local ok, message, short
		if kind == "buy" then
			ok, message, short = buy(s, player, arg)
		else
			ok, message, short = franchise(s, player)
		end
		if ok and prof.cash < was then
			Analytics.event(player, "Bought")
			if kind == "buy" then Analytics.service(player, arg, 1) end
		end
		Analytics.cash(player, prof.cash - was, prof.cash, "Shop", if kind == "buy" then arg else kind) -- the till only moves on a sale
		return ok, message, short
	elseif kind == "rewind" then -- the Time Stone on the chair they are at
		local ok, why = Rewind.use(s, player, int(arg, 1, #Config.CHAIRS) and arg, visit, profiles, head)
		if ok then
			Surprises.rewound(arg, s.chairs[arg])
			Room.tell(s, "rewind", arg, info(s.chairs[arg]), player.DisplayName, player.UserId)
		end
		return ok, why
	elseif kind == "song" then -- the boombox: a sound id as they typed it, nil = off
		if not allow(player, "song", 0.5, 3) then
			return false, "Slow down"
		end
		return Boombox.play(s, player, arg, visit)
	elseif kind == "nextShift" then -- done shopping: opens once everybody is, or OPEN_WAIT after the first (GUEST_WAIT if that is a guest)
		if s.shift.open or not s.shopping[player] then
			return true
		end
		s.shopping[player] = nil
		Analytics.event(player, "Next day requested")
		task.spawn(Daily.punch, player) -- after the first lesson, or past midnight
		if next(s.shopping) then
			local n, of = 0, 0
			for p in Room.here(s) do
				of += 1
				n += if s.shopping[p] then 0 else 1
			end
			Room.tell(s, "ready", n, of)
		end
		local o = Room.owner(s)
		if prof.truck and s.host == player then -- (a guest's own evening waits for them at home)
			prof.truck = nil
			task.spawn(Save.save, player, prof)
		end
		local wait = if o and o ~= player then GUEST_WAIT else OPEN_WAIT -- a guest does not hurry the owner
		if next(s.shopping) and Room.now(s) + wait < s.shift.nextAt then
			s.shift.nextAt = Room.now(s) + wait
			Room.tell(s, "opening", wait)
		end
		return true
	elseif kind == "skipTutorial" then
		return skipTutorial(s, player)
	elseif kind == "stuck" then
		return stuck(s, player, arg, visit)
	end
	return nil, "Unknown request"
end

-- Loads a save slot (nil = the one they played last) and opens a salon of their own with it.
local function open(player: Player, slot: number?, playing: boolean?)
	local firstId = if not slot then Analytics.join(player) else nil
	local profile, persistent, first = Save.load(player, function(text)
		remotes.Shop:FireClient(player, "toast", text)
	end, slot, firstId)
	if not profile then
		return
	end
	profiles[player] = profile
	Daily.collect(player, profile)
	Staff.watch(player, profile)
	Analytics.loaded(player, profile, first)
	while profile.resume and not head and profiles[player] == profile and player.Parent do
		task.wait(0.1)
	end
	-- Start only once the device has loaded (mobile pre-roll ads); pcall in case Presence is unavailable.
	local t0 = now()
	while player.Parent and now() - t0 < 120 do
		local ok, presence = pcall(function()
			return player.Presence
		end)
		if not ok or presence == Enum.PlayerPresence.Connected then
			break
		end
		task.wait(0.25)
	end
	if profiles[player] ~= profile then
		return -- left, or the server is closing: already saved and released
	end
	enter(player, Room.new(), playing)
	if not persistent and game.PlaceId ~= 0 then
		remotes.Shop:FireClient(player, "toast", "Saving is unavailable right now. Progress this session may not be kept.")
	end
end

-- Off the books before the last save (it yields): nothing may change a profile that is being handed over.
local function close(player: Player): boolean?
	local prof = profiles[player]
	local playing = exit(player)
	if prof then
		Meta.detach(player, prof)
	end
	profiles[player] = nil
	if prof then
		task.spawn(Save.save, player, prof, true)
	end
	return playing
end

-- The only way into or out of a test salon. Real play is closed and saved first. A test slot
-- never passes through Save.load, never has a lease and never joins another salon.
local testHooks = {
	profiles = profiles, open = open, close = close, mood = broadcastMood,
	enter = function(p, prof)
		local s = Room.new()
		s.shared.testSlot = prof.testSlot
		profiles[p] = prof
		Staff.watch(p, prof)
		enter(p, s, true)
	end,
	restart = function(s)
		table.clear(s.chairs)
		Room.tell(s, "customer", 1, nil)
		startShift(s, 1)
	end,
	customer = function(s, call) -- call = true or a caller's id: two phones first
		s.testCall = call
		refreshShop(s)
		if not s.shift.open then
			startShift(s, 1)
		elseif s.chairs[1] and not s.chairs[1].done then
			s.shift.spawned -= 1
		end
		for _, c in s.chairs do
			c.fresh = nil -- or the one being replaced still holds the purchase, and the new one comes without it
		end
		spawnCustomer(s, 1, true)
	end,
	evening = function(s) -- closing time at once: the day's card, the truck, After Hours
		for i in s.chairs do
			Room.tell(s, "customer", i, nil)
		end
		table.clear(s.chairs)
		endShift(s)
	end,
	furnish = furnish,
	seated = function(s, p, act) -- act(c) once chair 1's customer sits, if it is still that one
		local c, prof = s.chairs[1], profiles[p]
		task.spawn(function()
			while s.chairs[1] == c and not c.done and profiles[p] == prof do
				if not s.pausedAt and Room.now(s) > c.arriveAt then
					act(c)
					return
				end
				task.wait(0.3)
			end
		end)
	end,
	redraw = function(s) -- chair 1's customer was changed: the same person again, as they are now
		Room.tell(s, "customer", 1, info(s.chairs[1]))
	end,
	coat = function(s, c) -- a mask, as if somebody had just painted it on
		local op = { t = "paint", layer = "mask", amt = 1 }
		State.apply(c.state, op)
		c.maskAt = Room.now(s)
		opSeq += 1
		for _, p in Room.viewers(s) do
			remotes.Op:FireClient(p, 1, op, 0, opSeq, c.visit)
		end
	end,
	serve = function(s, p, c) -- the bell after perfect work by p
		c.work[p], c.helpers[p], c.workAt = 1, true, Room.now(s) - 600
		local result = Orders.score(c.state, c.order, 0)
		for _, step in result.steps do
			step.score = 100
		end
		result.accuracy, result.wait, result.total, result.stars, result.lost = 100, 100, 100, 5, {}
		result.tip, result.tipShare = math.ceil(c.order.price * 0.3), 1
		result.cash = c.order.price + result.tip
		conclude(s, 1, c, result)
	end,
	refresh = function(s, p, prof)
		refreshShop(s)
		Room.profile(p)
		tellOne(s, p, "today", shiftInfo(s, p))
	end,
}

function Shift.dev(player: Player, command, stream, slot)
	if opening[player] or not allow(player, "dev", 2, 5) then
		return nil
	end
	return OwnerTools.request(player, command, stream, testHooks, slot)
end

-- Another save slot: the one being played is saved and closed first (Save.load waits for that). Yields until the new one is open.
-- wipe = that slot is deleted in between, so it opens as a new salon (DELETE on the open save).
-- last = and so are the slots after it up to this one, while nothing of theirs is open that could save itself again (server/Admin).
function Shift.switch(player: Player, slot: number, wipe: boolean?, last: number?): boolean
	if opening[player] or not Room.of(player) or profiles[player].testSlot then
		return false
	end
	opening[player] = true
	local playing = close(player)
	if wipe then
		task.delay(5, function() -- the store is down and the closing save is still trying: Save.load is not there yet to say so
			if opening[player] and not profiles[player] then
				remotes.Shop:FireClient(player, "toast", "Your last visit is still being saved. One moment...")
			end
		end)
	end
	local ok, wiped = true, false
	if wipe then
		ok, wiped = Save.delete(player, slot, true)
		ok = ok or wiped == true -- (its line for the picker is written again when it closes)
	end
	for n = slot + 1, last or slot do
		ok = Save.delete(player, n, true) and ok
	end
	open(player, slot, playing)
	opening[player] = nil
	if Room.of(player) and profiles[player].served == 0 then
		remotes.Shop:FireClient(player, "newSalon") -- START, DELETE on the open save, /reset: the title and its film again (HUD.newSalon)
	end
	return ok and Room.of(player) ~= nil
end

local function onLeave(player: Player)
	local s = Room.of(player)
	Analytics.leave(player, s, s and Room.away(s, player))
	close(player)
	Meta.left(player)
	OwnerTools.clear(player)
	buckets[player], synced[player] = nil, nil
end

local function loadHead()
	local meshes = Shared:WaitForChild("meshes", 30)
	local md = Shared:WaitForChild("MeshData", 30)
	local data = meshes and meshes:WaitForChild("HeadData", 30)
	if not (md and data) then
		return nil
	end
	local ok, res = pcall(function()
		return require(md).decode(require(data))
	end)
	if not ok then
		warn("[Shift] head data failed to load:", res)
		return nil
	end
	return res
end

function Shift.start()
	remotes = Net.get()
	Save.checkpoint = function(player, prof)
		return if profiles[player] == prof then Continue.capture(player, prof) else nil
	end
	Room.start(remotes)
	Purchases.start(remotes, profiles, function(player) -- first: receipts come as soon as somebody joins
		Room.profile(player)
		return Room.face(player) ~= profiles[player] -- a guest: the money is in their own till, not the one they see
	end)
	remotes.Request.OnServerInvoke = onRequest
	remotes.Shop.OnServerEvent:Connect(function(p, key, stream, chair, visit)
		if key == "awake" then -- (client/Idle, every 5 s at the most)
			if allow(p, "awake", 1, 3) then
				Room.touch(p)
			end
		elseif key == "inShop" then -- (client/Idle, on a change, once a second at the most)
			if allow(p, "inShop", 2, 5) then
				Room.inShop(p, stream == true)
			end
		elseif type(key) == "string" and #key <= 10 and allow(p, "marker", 1, 10) then
			if Analytics.REPEATS[key] and not allow(p, key, 1 / 15, if key == "offer" then 5 else 2) then return end
			pcall(Analytics.ui, p, Room.of(p), key, stream, chair, visit)
		end
	end)
	remotes.Op.OnServerEvent:Connect(onOp)
	remotes.Hands.OnServerEvent:Connect(onHands)
	remotes.Look.OnServerEvent:Connect(onLook)
	Reactions.start(remotes, profiles)
	Meta.start({ profiles = profiles, show = Room.profile })
	Gifts.start()
	Staff.start(remotes)
	Daily.multiplier = Staff.multiplier
	Daily.start()
	Cards.start({ profiles = profiles })
	AfterHours.start()
	Players.PlayerAdded:Connect(function(player)
		open(player)
	end)
	Players.PlayerRemoving:Connect(onLeave)
	for _, p in Players:GetPlayers() do
		task.spawn(open, p)
	end

	game:BindToClose(function()
		-- Pay unfinished chairs while all the workers and their tills are still together.
		for _, s in Room.all do
			for _, c in if Continue.solo(s) and not profiles[s.host].demo then {} else s.chairs do
				if not c.done then
					payWork(s, c)
					c.done, s.shift.open = true, false -- no second payment on exit, no completed day
				end
			end
		end
		for p in table.clone(profiles) do
			task.spawn(onLeave, p)
		end
		Save.close(25) -- also waits for players who left just before
	end)

	task.spawn(function()
		while not head do
			head = loadHead()
			if not head then
				warn("[Shift] waiting for Shared.meshes.HeadData + Shared.MeshData")
				task.wait(5)
			end
		end
	end)

	task.spawn(function()
		local last, moodAt, saveAt = now(), 0, now() + rng:NextNumber(0, Lock.RENEW) -- servers do not all save at once
		while true do
			task.wait(TICK)
			local t = now()
			for id, s in Room.all do
				local ok, err = pcall(tick, s, t - last)
				if not ok then -- one salon's trouble stays in that salon
					warn("[Shift] salon", id, err)
				end
			end
			last = t
			if t >= moodAt then
				moodAt = t + 1
				for _, s in Room.all do
					broadcastMood(s)
				end
			end
			if t >= saveAt then
				saveAt = t + Lock.RENEW
				for p, prof in profiles do -- changed or not: saving is what renews the session lock
					local offset = (math.abs(p.UserId) % 90) * 0.1 -- deterministic per-player stagger in [0, 8.9] s; preserves Lock.RENEW cadence
					if offset > 0 then
						task.delay(offset, function()
							if profiles[p] == prof then
								Save.save(p, prof)
							end
						end)
					else
						task.spawn(Save.save, p, prof)
					end
				end
			end
		end
	end)
end

return Shift
