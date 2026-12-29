-- The shift loop: customers, patience, thirst, ops relay, finishing, shop, co-op cash. Server authority.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Orders = require(Shared.Orders)
local Repairs = require(Shared.Repairs)
local BrowCut = require(Shared.BrowCut)
local State = require(Shared.CustomerState)
local Net = require(Shared.Net)
local Lock = require(Shared.SaveLock)
local Motion = require(Shared.Motion)
local Stylist = require(Shared.Stylist) -- lifetime numbers for the stylist card
local Save = require(script.Parent.Save)
local Reactions = require(script.Parent.Reactions)
local Meta = require(script.Parent.Meta) -- regulars, book, goals, cosmetics, leaderboards
local Cards = require(script.Parent.Cards) -- stylist cards and badges
local World = require(script.Parent.World)
local Purchases = require(script.Parent.Purchases)
local Analytics = require(script.Parent.Analytics)

local Shift = {}

local REVEAL_TIME = 6 -- mirror reveal before the customer leaves
local MIN_SERVICE_SECS, MIN_CUT_SECS = 2.5, 8 -- first work op to Finish, per ordered service; faster is a scripted client (no pay)
local TUTORIAL_DONE = 60 -- % of the tutorial cut that must match before DONE works...
local TUTORIAL_MAX = 100 -- ...for this many seconds: after that the bell always works, so nobody is ever stuck on it
local NEXT_DELAY = 1 -- before the next customer comes in by the door (Motion.IN more until they sit)
local TICK = 0.25

local remotes
local head -- decoded HeadData (needed to build and score states)
local rng = Random.new()
local profiles = {} -- [Player] = profile
local present = {} -- [Player] = true once loaded and connected
local playing = {} -- [Player] = true once they pressed Play: until somebody has, customers wait in line outside
local chairs = {} -- [chairIndex] = customer record
local nextAt = {}
local unable = {} -- [Player] = customers in a row that were sent off because no device here could build them
local UNABLE_MAX = 2 -- this many, for everyone here: stop seating people nobody can see
local NO_MEMORY = "This device is out of memory for customers. Close other apps, then rejoin."
local memoryAt = 0 -- when to say so again: an empty salon with no reason given looks broken
local buckets = {}
local lastChair = {} -- [Player] = chair they last worked at
local opSeq = 0 -- counts every relayed op; a snapshot says which ones it already holds
-- Room-wide shift = one day of the campaign, shared: the furthest day of anyone present (as the best chair and shop are). Whoever
-- served somebody moves on by one day of their own. At closing time everybody gets their summary and the supply truck.
local OPEN_WAIT = 45 -- co-op: seconds the others may still shop once the first stylist asked for the next day
local shopping = {} -- [Player] = true from closing time until they asked for the next day (Request "nextShift")
local shift = { n = 1, open = false, size = 0, spawned = 0, tier = 1, chairs = 1, nextAt = 0 }
local tally = {} -- [Player] = this shift's numbers for the summary
local gear = { chair = Config.GEAR.chair[1], cape = Config.GEAR.cape[1] } -- the best chair and cape present: everyone works with those
local roomLevel = 0 -- highest franchise level here: everyone works in that neighbourhood (Config.hoodFor)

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
	local out = table.create(len)
	for k = 1, len do
		if not int(cells[k], 1, n) then
			return nil
		end
		out[k] = cells[k]
	end
	return out
end

-- Returns a fresh op holding only validated fields, or nil.
local function sanitize(op, st)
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
		local cells = cellList(op.cells, #st.brow)
		if cells and (op.to == 0 or op.to == 2) then
			return { t = t, cells = cells, to = op.to }
		end
	elseif t == "vac" then
		local cells = cellList(op.cells, #st.pores)
		if cells and int(op.left, 0, State.VAC.layers - 1) then
			return { t = t, cells = cells, left = op.left }
		end
	elseif t == "paint" then
		local cells = cellList(op.cells, #st.face)
		if cells and type(op.layer) == "string" and State.LAYERS[op.layer] then
			return { t = t, layer = op.layer, cells = cells, again = if op.again == true and op.layer == "mask" and State.mayRecoat(st) then true else nil }
		end
	elseif t == "sweep" then
		if type(op.spots) ~= "table" or type(op.upto) ~= "table" or #op.spots < 1 or #op.spots > #st.swept then
			return nil
		end
		local fallen, spots, upto = State.fallen(st), {}, {}
		for k = 1, #op.spots do
			local s, amount = op.spots[k], op.upto[k]
			if not int(s, 1, #fallen) or not finite(amount) then
				return nil
			end
			spots[k], upto[k] = s, math.min(amount, fallen[s]) -- no sweeping ahead of the cut
		end
		return { t = t, spots = spots, upto = upto }
	elseif t == "makeup" then
		local cells = cellList(op.cells, #st.face)
		if cells and type(op.kind) == "string" and State.MAKEUP_KINDS[op.kind] and int(op.color, 1, #Orders.MAKEUP) then
			return { t = t, kind = op.kind, color = op.color, cells = cells }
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
			return { t = t, amt = math.clamp(op.amt, 0, 0.05) }
		end
	elseif t == "slap" or t == "bump" then
		if vec(op.at, 10) and vec(op.v, 200) then
			return { t = t, at = op.at, v = op.v }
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

local function union()
	local u = { starter = true }
	for p in present do
		for id in profiles[p].unlocked do
			u[id] = true
		end
	end
	return u
end

-- Services nobody here is asked for: one player's switch (profile.off, House Rules) counts for all. Whoever has not been asked yet
-- counts as "all off", but only for customers still to come (asked = leave those players out).
local function offHere(asked: boolean?)
	local off = {}
	for p in present do
		for kind in profiles[p].off or (if asked then {} else Config.SWITCHES) do
			off[kind] = true
		end
	end
	return off
end

-- The building shows the best tier among present players and every present player's decor (design/SHOP.md).
local function shopDecor()
	local d = {}
	for p in present do
		for id in profiles[p].decor or {} do
			d[id] = true
		end
	end
	return d
end
local function shopRepairs()
	local r = {}
	for p in present do
		for id in profiles[p].repairs or {} do
			r[id] = true
		end
	end
	return r
end
local function tellHood()
	local line = Config.hoodLine(roomLevel)
	if line then
		remotes.Shop:FireAllClients("toast", line)
	end
end
local function refreshShop()
	local u = union()
	for kind, list in Config.GEAR do
		local best = list[1]
		for p in present do
			local g = Config.gearOf(kind, profiles[p][kind])
			best = if g.index > best.index then g else best
		end
		gear[kind] = best
	end
	remotes.Op.Parent:SetAttribute("Chair", gear.chair.id)
	remotes.Op.Parent:SetAttribute("Cape", gear.cape.id)
	World.setShop(Config.tierFor(u), shopDecor(), gear.chair.id, shopRepairs())
	local level = 0
	for p in present do
		level = math.max(level, profiles[p].franchise or 0)
	end
	if level ~= roomLevel then
		roomLevel = level
		tellHood()
	end
	local ids = {}
	for id in u do
		table.insert(ids, id)
	end
	-- co-op: clients unlock tools by what onOp allows (union of present players), not only their own buys
	remotes.Op.Parent:SetAttribute("Unlocks", table.concat(ids, ","))
end

local function patienceFrac(c): number
	return math.clamp(1 - c.drained / (1.5 * c.order.patience), 0, 1)
end

local function info(c)
	return { seq = opSeq, order = c.order, seed = c.seed, state = State.snapshot(c.state), patience = patienceFrac(c), thirsty = c.thirsty,
		walk = if c.walkAt then now() - c.walkAt else -1, queue = c.queue } -- walk = seconds since they set off, -1 = still in line
end

local function say(chair: number, text: string)
	remotes.Shop:FireAllClients("say", chair, text)
end

local function tallyFor(p: Player)
	tally[p] = tally[p] or { cash = 0, served = 0, stars = 0, walkouts = 0, visits = {} }
	return tally[p]
end

local function targetFor(): number
	return Config.dayTarget(shift.tier, shift.n, shift.chairs)
end

-- The day as one player sees it: done = customers gone, cash = their own earnings today.
local function shiftInfo(p: Player)
	local done = shift.spawned
	for _, c in chairs do
		done -= if c.done then 0 else 1
	end
	return { n = shift.n, open = shift.open, size = shift.size, done = done, target = targetFor(), cash = tallyFor(p).cash }
end

local function startShift(active: number)
	shift.n = 1
	for p in present do
		shift.n = math.max(shift.n, profiles[p].day or 1)
	end
	shift.open, shift.spawned, shift.chairs = true, 0, active
	shift.size = Config.daySize(shift.n) * active
	shift.tier = Config.tierFor(union())
	table.clear(tally)
	table.clear(shopping)
	for p in present do
		remotes.Shop:FireClient(p, "shift", shiftInfo(p))
		if profiles[p].day == 2 then
			Analytics.step(p, profiles[p], 6)
		end
	end
	tellHood()
end

local function endShift()
	shift.open = false
	shift.nextAt = math.huge -- until somebody asks for the next day
	local target = targetFor()
	for p in present do
		local tl, prof = tallyFor(p), profiles[p]
		local hit = tl.cash >= target
		local bonus = if hit then math.floor(tl.cash * Config.SHIFT.bonus) else 0
		prof.cash += bonus
		Analytics.cash(p, bonus, prof.cash, "Gameplay", "dayBonus")
		Stylist.onDay(prof, tl.cash, bonus)
		if tl.served > 0 then -- a day you only watched is not a day of your campaign
			prof.day = (prof.day or 1) + 1
			Analytics.step(p, prof, 5)
		end
		shopping[p] = true
		local summary = {
			n = shift.n, cash = tl.cash, bonus = bonus, target = target, hit = hit, served = tl.served,
			walkouts = tl.walkouts, stars = if tl.served > 0 then tl.stars / tl.served else 0, best = tl.best,
			visits = tl.visits, -- stars of each customer they helped, 0 = walked out
		}
		remotes.Shop:FireClient(p, "profile", prof)
		remotes.Shop:FireClient(p, "summary", summary)
		task.spawn(Save.save, p, prof)
	end
end

-- Clears the chair after `delay` (c.done is set by now); the last customer of a day ends it.
local function leave(chair: number, c, delay: number)
	for p in present do
		remotes.Shop:FireClient(p, "today", shiftInfo(p))
	end
	task.delay(delay, function()
		if chairs[chair] ~= c then
			return
		end
		chairs[chair] = nil
		nextAt[chair] = now() + NEXT_DELAY
		remotes.Shop:FireAllClients("customer", chair, nil)
		if shift.open and shift.spawned >= shift.size and not next(chairs) then
			endShift()
		end
	end)
end

local function walkOut(chair: number, c)
	c.done = true
	say(chair, Orders.line(rng, "walkout"))
	remotes.Shop:FireAllClients("walkout", chair, c.order.name)
	Meta.onWalkout(c) -- a regular remembers being left waiting
	for p in present do
		tallyFor(p).walkouts += 1
		table.insert(tallyFor(p).visits, 0)
		Stylist.life(profiles[p]).walkouts += 1
	end
	leave(chair, c, 2.5)
end

local function anyWantsTutorial(): boolean
	for p in present do
		if Orders.wantsTutorial(profiles[p]) then
			return true
		end
	end
	return false
end

-- They set off: out of the line, or in by the door. Patience, orders and DONE wait until they sit (arriveAt).
local function walkIn(i: number, c)
	local secs = if c.queue then Motion.QUEUE else Motion.IN
	c.walkAt, c.arriveAt = now(), now() + secs
	task.delay(secs, function()
		if chairs[i] == c and not c.done then
			say(i, Orders.hello(c.order.line))
		end
	end)
end

local function play(player: Player)
	if not present[player] then
		return false
	end
	playing[player] = true
	Analytics.step(player, profiles[player], 2)
	for i, c in chairs do
		if not c.walkAt then
			walkIn(i, c)
			remotes.Shop:FireAllClients("walk", i)
		end
	end
	return true
end

local function spawnCustomer(i: number)
	local first = i == 1 and anyWantsTutorial() -- a brand-new player gets the scripted tutorial customer (chair 1, where everyone starts)
	local off = offHere()
	local order = Orders.generate(rng, union(), first, roomLevel, off)
	local fresh -- {uid = buyer, id = unlock}: stays in the buyer's queue until this visit is served (finish)
	for p in if first then {} else present do
		local want = Orders.nextFresh(profiles[p].fresh, off)
		local seated = false
		for _, other in chairs do
			seated = seated or (not other.done and other.fresh ~= nil and other.fresh.uid == p.UserId)
		end
		-- just bought something: the next customer in the buyer's own chair wants exactly that, one purchase per visit
		if want and not seated and math.min(lastChair[p] or 1, shift.chairs) == i then
			fresh = { uid = p.UserId, id = want }
			Orders.withFresh(order, rng, union(), want)
			break
		end
	end
	order.overcut = (shift.n >= State.OVERCUT.from and not order.tutorial) or nil -- from now on scissors can go too far
	Reactions.decorate(order)
	local seed = if order.tutorial then 328 else rng:NextInteger(1, 2 ^ 30) -- 328: a plain, friendly Tilly every time
	local c = {
		order = order, seed = seed, state = State.new(head, order, seed), fresh = fresh,
		drained = 0, arriveAt = math.huge, queue = next(playing) == nil, thirsty = false, said = {},
		work = {}, -- [Player] = cells and pieces they changed (Orders.mayFinish)
		stuck = {}, -- [Player] = true: their device cannot build this customer
		helpers = {}, -- [Player] = true once they changed this customer (full pay; others get Config.SHIFT.coopShare)
	}
	Meta.onSpawn(c, head) -- may turn this customer into a regular who remembers you
	order.patience *= gear.chair.patience * Repairs.patience(shopRepairs())
	shift.spawned += 1
	if order.guide == "thirst" then
		c.thirstAt = 6
	elseif order.canThirst and rng:NextNumber() < 0.3 then
		c.thirstAt = order.patience * rng:NextNumber(0.25, 0.55)
	end
	chairs[i] = c
	if not c.queue then
		walkIn(i, c)
	end
	remotes.Shop:FireAllClients("customer", i, info(c))
end

local function tick(dt: number)
	local count = 0
	for _ in present do
		count += 1
	end
	if count == 0 or not head then
		return
	end
	for p in if shift.open then playing else {} do -- time spent running the shop: not the title, not the evening's shopping
		if present[p] then
			Stylist.life(profiles[p]).time += dt
		end
	end
	local canSeat = false
	for p in present do
		canSeat = canSeat or (unable[p] or 0) < UNABLE_MAX
	end
	local active = math.clamp(count, 1, #Config.CHAIRS) -- one chair per player, up to 3
	local t = now()
	if not canSeat and t >= memoryAt then
		memoryAt = t + 6
		remotes.Shop:FireAllClients("toast", NO_MEMORY)
	end
	if canSeat and not shift.open and (t >= shift.nextAt or not next(shopping)) and not next(chairs) then
		startShift(active)
	elseif shift.open and active ~= shift.chairs then
		-- somebody joined or left mid-day: rescale only the customers still to come, and the per-player goal with them
		shift.size = shift.spawned + math.ceil((shift.size - shift.spawned) * active / shift.chairs)
		shift.chairs = active
		for p in present do
			remotes.Shop:FireClient(p, "today", shiftInfo(p))
		end
	end
	for i = 1, #Config.CHAIRS do
		local c = chairs[i]
		if not c then
			if canSeat and i <= active and t >= (nextAt[i] or 0) and shift.open and shift.spawned < shift.size then
				spawnCustomer(i)
			end
		elseif not c.done and t >= c.arriveAt then
			if not c.order.tutorial then -- no clock while you learn
				c.drained += dt * (if c.thirsty then 2.5 else 1)
			end
			if c.drained >= 1.5 * c.order.patience then
				walkOut(i, c) -- patience ran out: storms off, no pay, no star
				continue
			end
			if c.thirstAt and c.drained >= c.thirstAt then
				c.thirstAt = nil
				if not c.state.watered then -- already had a drink: skip
					c.thirsty = true
					c.order.thirsty = true
					say(i, Orders.line(rng, "thirsty"))
				end
			end
			if not c.said.impatient and patienceFrac(c) < 0.35 then
				c.said.impatient = true
				say(i, Orders.line(rng, if c.order.personality == "sleepy" then "sleepy" else "impatient"))
			end
		end
	end
end

local function broadcastMood()
	for i, c in chairs do
		if not c.done then
			remotes.Shop:FireAllClients("mood", i, { patience = patienceFrac(c), thirsty = c.thirsty })
		end
	end
end

local NOT_WORK = { slap = true, bump = true, spin = true, mistake = true } -- ops that do not earn a full co-op share

local function onOp(player: Player, chair, op)
	if not present[player] or not allow(player, "op", 40, 60) then
		return
	end
	if not int(chair, 1, #Config.CHAIRS) then
		return
	end
	local c = chairs[chair]
	if not c or c.done or now() < c.arriveAt then -- (nobody works on somebody who is still walking in)
		return
	end
	if type(op) == "table" and op.t == "react" then
		return Reactions.onReact(player, chair, c, op)
	end
	local clean = sanitize(op, c.state)
	if not clean then
		return
	end
	local need = if clean.t == "paint" then PAINT_UNLOCK[clean.layer] else OP_UNLOCK[clean.t]
	if clean.t == "brow" and clean.to == 0 then
		need = "starter" -- the first scissors take a brow off just as well; only the pencil has to be bought
	end
	local owned, u = need == nil, union()
	for _, id in if type(need) == "table" then need else { need } do
		owned = owned or u[id] == true
	end
	if not owned then
		return
	end
	if (clean.t == "massage" or clean.t == "brush") and not allow(player, "rub", 20, 20) then -- Tools flushes brush per tooth every 0.15 s; 12/s dropped some and desynced
		return
	end
	local rate = State.OP_RATE[clean.t]
	if rate and not allow(player, clean.t, rate, rate * 2) then
		return
	end
	-- A mask peeled before it set (State.MASK_SET after the last stroke, some slack for latency) tears.
	if clean.t == "peel" and now() - (c.maskAt or 0) < State.MASK_SET * 0.75 then
		clean.q = math.min(clean.q, 0.5)
	end
	if clean.t == "tug" and now() - (c.stripAt or 0) < State.STRIP.set * 0.75 then -- still damp (some slack for latency)
		return
	end
	local work = State.workIn(c.state, clean)
	local cellRate = State.CELL_RATE[clean.t]
	if cellRate and not allow(player, "cells:" .. clean.t, cellRate, cellRate, work) then
		return
	end
	if clean.t == "brush" and not allow(player, "scrub", 4, 4, clean.amt) then
		return
	end
	if not State.apply(c.state, clean) then
		return
	end
	Stylist.onOp(profiles[player], clean, work)
	unable[player], c.stuck[player] = nil, nil -- they can see this one after all
	if clean.t == "paint" and clean.layer == "mask" then
		c.maskAt = now()
	elseif clean.t == "strip" then
		c.stripAt = now()
	end
	if not NOT_WORK[clean.t] then
		if clean.t == "cut" then
			Analytics.step(player, profiles[player], 3)
		end
		c.helpers[player] = c.helpers[player] or true -- (keeps "held")
		c.work[player] = (c.work[player] or 0) + work
		c.workAt = c.workAt or now()
		lastChair[player] = chair
	end
	opSeq += 1
	remotes.Op:FireAllClients(chair, clean, player.UserId, opSeq)
	Reactions.observe(player, chair, c, clean)
	if clean.t == "water" and c.thirsty then
		c.thirsty = false
		say(chair, Orders.line(rng, "quenched"))
	elseif clean.t == "slap" and now() - (c.slapSaid or -10) > 3 then
		c.slapSaid = now()
		say(chair, Orders.line(rng, "slap"))
	elseif clean.t == "brow" and clean.to == 0 and not BrowCut.slitsOf(c.order) and now() - (c.browSaid or -10) > 8 then
		c.browSaid = now()
		say(chair, Orders.line(rng, "brow"))
	end
end

local function onHands(player: Player, buf)
	if not present[player] or typeof(buf) ~= "buffer" or buffer.len(buf) > 1000 then
		return
	end
	if not allow(player, "hands", 25, 30) then
		return
	end
	for p in present do
		if p ~= player then
			remotes.Hands:FireClient(p, player.UserId, buf)
		end
	end
end

-- Pay by the clock: untouched, or inhumanly fast (ops replayed by a script).
local function rushed(c): boolean
	local least = 0
	for _, s in c.order.services do
		least += if s.kind == "haircut" then MIN_CUT_SECS else MIN_SERVICE_SECS
	end
	return not c.workAt or (not c.order.tutorial and now() - c.workAt < least)
end

-- The visit is over: score, pay, goals, cards. player = who rang the bell, nil if nobody had to (dropImpossible).
local function serve(player: Player?, chair: number, c, result)
	c.done = true
	if rushed(c) then -- served, but no pay, tip or stars to farm
		result.cash, result.tip, result.stars = 0, 0, 1
		result.unpaid = if c.workAt then "Too rushed: no pay" else "Nothing done: no pay"
	end
	result.name = c.order.name
	result.line = if c.order.tutorial and result.stars >= 4
		then "WOW! Everyone at school is getting this cut."
		else Orders.line(rng, result.stars)
	Reactions.onFinish(chair, c, result)
	for p, how in c.helpers do -- a helper did a quarter of the work, as the bell asks (or held the head through a squirm)
		if how ~= "held" and not Orders.mayFinish(c.work, p, present) then
			c.helpers[p] = nil
		end
	end
	if player then
		c.helpers[player] = true
		Analytics.step(player, profiles[player], 4)
	end
	local before = {} -- goals, streaks and book pages are paid inside Meta: earned = whatever the till gained
	for p in present do
		before[p] = profiles[p].cash
	end
	Meta.onFinish(c, result) -- friend bonus into result.cash; helpers' regulars, book, goals, streak
	if result.stars < Orders.TIP_STARS then
		result.tip = 0 -- a friend's or a teamwork bonus still counts, as part of the pay
	else -- decor and cape make a tip bigger, they do not make one
		local decorTip = gear.cape.tip
		for id in shopDecor() do
			decorTip += Config.DECOR_BY_ID[id] and Config.DECOR_BY_ID[id].tip or 0
		end
		result.tip = (result.tip or 0) + decorTip
		result.cash += decorTip
		result.decorTip = decorTip
	end
	for p in if c.fresh and not result.unpaid then present else {} do -- by id: the buyer may have rejoined meanwhile
		local queue = profiles[p].fresh
		local at = p.UserId == c.fresh.uid and queue and table.find(queue, c.fresh.id)
		if at then
			table.remove(queue, at)
		end
	end
	-- Co-op: full pay to whoever worked on this customer, a share to everyone else present (no 3x farm).
	local cards = {} -- [Player] = the result with their own pay: HudCover takes the balance before as profile.cash - result.cash
	for p in present do
		local prof, tl, helped = profiles[p], tallyFor(p), c.helpers[p]
		local share = (if helped then 1 else Config.SHIFT.coopShare) * (1 + Config.FRANCHISE.bonus * (prof.franchise or 0))
		local cash, tip = math.floor(result.cash * share + 0.5), math.floor((result.tip or 0) * share + 0.5)
		cards[p] = table.clone(result)
		cards[p].cash, cards[p].tip = cash, tip
		prof.cash += cash
		tl.cash += cash
		if helped then
			prof.stars += if result.unpaid then 0 else result.stars -- lifetime stars are the leaderboard
			prof.served += 1
			tl.served += 1
			tl.stars += result.stars
			table.insert(tl.visits, result.stars)
			if not tl.best or result.total > tl.best.total then
				tl.best = { name = result.name, total = result.total, stars = result.stars }
			end
		end
		Stylist.onServed(prof, result, helped, prof.cash - before[p], tip)
		Analytics.cash(p, prof.cash - before[p], prof.cash, "Gameplay", "customer")
		remotes.Shop:FireClient(p, "profile", prof)
	end
	for _, p in Players:GetPlayers() do -- everyone, as before; a client still loading has no pay, so it sees the whole result
		remotes.Shop:FireClient(p, "result", chair, cards[p] or result)
	end
	say(chair, result.line)
	leave(chair, c, REVEAL_TIME)
	return result
end

local function finish(player: Player, chair)
	if not present[player] then
		return nil, "Still loading"
	end
	if not int(chair, 1, #Config.CHAIRS) then
		return nil, "Bad chair"
	end
	local c = chairs[chair]
	if not c or c.done then
		return nil, "No customer here"
	end
	if now() < c.arriveAt then
		return nil, "They just walked in!"
	end
	local overdue = c.order.tutorial and now() - c.arriveAt >= TUTORIAL_MAX
	if not Orders.mayFinish(c.work, player, present, overdue) then
		return nil, "Do at least a quarter of the work on " .. c.order.name .. " first, then ring."
	end
	local result = Orders.score(c.state, c.order, c.drained)
	if c.order.tutorial and result.steps[1].score < TUTORIAL_DONE and not overdue then -- the first customer always leaves with a real haircut
		return nil, string.format("Not done yet: %d%%. Cut the red patches!", result.steps[1].score)
	end
	for p in if overdue then present else {} do -- somebody is away from the keyboard: do not seat Tilly again for them
		if Orders.wantsTutorial(profiles[p]) then
			profiles[p].noTutorial = true
		end
	end
	return serve(player, chair, c, result)
end

-- Somebody here switched a service off, or the room lost an unlock (a franchise opened, a co-op owner left): it comes off the order of
-- whoever is in the salon, and the visit goes on with the rest. Nobody is sent away for it without paying: if there was nothing else on
-- the order they pay for what was done and go, and if that is worth nothing yet they have a trim instead (Orders.drop).
local function dropImpossible()
	local u, can, off = union(), {}, offHere(true)
	for id in u do
		for _, s in (Config.UNLOCK_BY_ID[id] or { services = {} }).services do
			can[s] = true
		end
	end
	for i, c in chairs do
		if not can.thirst then
			c.thirstAt, c.thirsty, c.order.thirsty = nil, false, nil
		end
		local gone, left = {}, 0
		for _, s in if c.done or c.order.tutorial then {} else c.order.services do
			if s.kind ~= "haircut" and (off[s.kind] or not can[s.kind]) then -- (scissors cut every style)
				gone[s.kind] = true
			else
				left += 1
			end
		end
		if not next(gone) then
			continue
		end
		if left == 0 and not rushed(c) then
			local result = Orders.score(c.state, c.order, c.drained)
			if result.cash > 0 then
				serve(nil, i, c, result)
				continue
			end
		end
		if left == 0 then
			c.drained = 0 -- the new job starts with fresh patience
		end
		Orders.drop(c.order, gone)
		State.drop(c.state, c.order)
		if c.fresh and Config.hides(Config.UNLOCK_BY_ID[c.fresh.id], gone) then
			c.fresh = nil -- stays in the buyer's queue
		end
		remotes.Shop:FireAllClients("customer", i, info(c))
		if now() >= c.arriveAt then
			say(i, c.order.line)
		end
	end
end

-- "Skip" on the tutorial note: no more Tilly for this player, and she leaves unless another newcomer is still learning on her.
local function skipTutorial(player: Player)
	if not present[player] then
		return false, "Still loading"
	end
	profiles[player].noTutorial = true
	local c = chairs[1]
	if c and c.order.tutorial and not c.done and not anyWantsTutorial() then
		c.done = true
		leave(1, c, 0)
	end
	return true, "Lesson skipped. Real customers are on their way!"
end

-- A client could not build this customer after several tries (out of mesh memory): nobody can work on them there. Send them
-- off without pay or hard feelings once everyone here is stuck; while a partner still sees them, patience is the way out.
local function stuck(player: Player, chair)
	local c = present[player] and int(chair, 1, #Config.CHAIRS) and chairs[chair]
	if not c or c.done then
		return false
	end
	c.stuck[player] = true
	for p in present do
		-- a device short of memory builds only the chair it looks at: two of them, stuck at different chairs, are both stuck
		local isStuck = c.stuck[p]
		for _, other in if c.helpers[p] then {} else chairs do -- whoever has worked on this customer does see them
			isStuck = isStuck or (not other.done and other.stuck[p])
		end
		if not isStuck then
			return false, "This device can't show " .. c.order.name .. ". Your partner still can."
		end
	end
	c.done = true
	leave(chair, c, 0)
	for p in present do -- counted only now: beside a partner who serves, a failure says nothing about playing alone later
		unable[p] = (unable[p] or 0) + 1
	end
	if unable[player] >= UNABLE_MAX then
		return true, NO_MEMORY
	end
	return true, c.order.name .. " couldn't make it in. Sending the next customer."
end

local function buyDecor(player: Player, prof, d)
	prof.decor = prof.decor or {}
	if prof.decor[d.id] then
		return false, "Already owned"
	end
	if Config.tierFor(prof.unlocked) < d.tier then
		return false, "Renovate to " .. Config.SHOP_TIERS[d.tier].name .. " first"
	end
	if prof.cash < d.price then
		return false, "Need $" .. (d.price - prof.cash) .. " more"
	end
	prof.cash -= d.price
	prof.decor[d.id] = true
	remotes.Shop:FireClient(player, "profile", prof)
	task.spawn(Save.save, player, prof)
	refreshShop()
	return true, d.name .. " added! +$" .. d.tip .. " tips"
end

local function buyGear(player: Player, prof, g)
	local own = Config.gearOf(g.kind, prof[g.kind])
	if g.index <= own.index then
		return false, "Already owned"
	end
	if g.index > own.index + 1 then
		return false, "Get the " .. Config.GEAR[g.kind][own.index + 1].name .. " first"
	end
	if prof.cash < g.price then
		return false, "Need $" .. (g.price - prof.cash) .. " more"
	end
	prof.cash -= g.price
	prof[g.kind] = g.id
	remotes.Shop:FireClient(player, "profile", prof)
	task.spawn(Save.save, player, prof)
	refreshShop()
	local best = gear[g.kind]
	return true, if best.index > g.index
		then g.name .. " bought! Your partner's " .. best.name .. " stays out while they are here."
		else g.name .. "! " .. Config.gearLine(g)
end

local function buyRepair(player: Player, prof, r)
	local ok, line = Repairs.buy(prof, r.id, Config.tierFor(prof.unlocked))
	if ok then
		remotes.Shop:FireClient(player, "profile", prof)
		task.spawn(Save.save, player, prof)
		refreshShop()
	end
	return ok, line
end

local function buy(player: Player, id)
	local prof = profiles[player]
	if not prof then
		return false, "Still loading"
	end
	if shift.open then
		return false, "The supply truck comes at closing time. Closed until then!"
	end
	if type(id) == "string" and Config.DECOR_BY_ID[id] then
		return buyDecor(player, prof, Config.DECOR_BY_ID[id])
	end
	if type(id) == "string" and Config.GEAR_BY_ID[id] then
		return buyGear(player, prof, Config.GEAR_BY_ID[id])
	end
	if type(id) == "string" and Repairs.BY_ID[id] then
		return buyRepair(player, prof, Repairs.BY_ID[id])
	end
	local u = type(id) == "string" and Config.UNLOCK_BY_ID[id]
	if not u then
		return false, "Unknown item"
	end
	if prof.unlocked[id] then
		return false, "Already owned"
	end
	local prev = Config.missingBefore(u, prof.unlocked, prof.off)
	if prev then
		return false, "Unlock " .. prev.name .. " first"
	end
	if not Config.inStock(u, prof.day, prof.off) then
		return false, u.name .. " can't come before the close of day " .. Config.truckDay(u, prof.off)
	end
	if prof.cash < u.price then
		return false, "Need $" .. (u.price - prof.cash) .. " more"
	end
	prof.cash -= u.price
	prof.unlocked[id] = true
	prof.fresh = prof.fresh or {}
	table.insert(prof.fresh, id)
	remotes.Shop:FireClient(player, "profile", prof)
	task.spawn(Save.save, player, prof)
	refreshShop()
	return true, "Unlocked " .. u.name .. "!"
end

-- Late-game sink: with every unlock owned, pay a rising fee to restart unlocks for permanent extra pay.
local function franchise(player: Player)
	local prof = profiles[player]
	if not prof then
		return false, "Still loading"
	end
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
		return false, "Need $" .. (fee - prof.cash) .. " more"
	end
	prof.cash -= fee
	prof.franchise = level + 1
	prof.unlocked, prof.fresh = Orders.newSalon(prof.franchise), nil
	prof.repairs = {} -- another old building
	remotes.Shop:FireClient(player, "profile", prof)
	task.spawn(Save.save, player, prof)
	refreshShop()
	dropImpossible()
	return true, string.format("New franchise opened! +%d%% pay forever.", math.round(prof.franchise * F.bonus * 100))
end

local function onRequest(player: Player, kind, arg)
	if not allow(player, "req", 6, 10) then
		return nil, "Slow down"
	end
	if kind == "sync" then
		local deadline = now() + 15
		while not profiles[player] and player.Parent and now() < deadline do
			task.wait(0.2)
		end
		local list = {}
		for i = 1, #Config.CHAIRS do
			local c = chairs[i]
			list[i] = if c and not c.done then info(c) else false
		end
		return { profile = profiles[player], chairs = list, shift = if present[player] then shiftInfo(player) else nil }
	elseif kind == "finish" then
		return finish(player, arg)
	elseif kind == "buy" or kind == "franchise" then
		local prof = profiles[player]
		local was = prof and prof.cash
		local ok, message
		if kind == "buy" then
			ok, message = buy(player, arg)
		else
			ok, message = franchise(player)
		end
		if prof then -- the till only moves on a sale
			Analytics.cash(player, prof.cash - was, prof.cash, "Shop", if kind == "buy" then arg else kind)
		end
		return ok, message
	elseif kind == "play" then
		return play(player)
	elseif kind == "nextShift" then -- done shopping: opens once everybody is, or OPEN_WAIT after the first
		if not present[player] or shift.open or not shopping[player] then
			return true
		end
		shopping[player] = nil
		if next(shopping) and shift.nextAt == math.huge then
			shift.nextAt = now() + OPEN_WAIT
			remotes.Shop:FireAllClients("opening", OPEN_WAIT)
		end
		return true
	elseif kind == "skipTutorial" then
		return skipTutorial(player)
	elseif kind == "stuck" then
		return stuck(player, arg)
	elseif kind == "distance" then -- how far back their camera stands; saved with the rest
		if not profiles[player] or not finite(arg) or arg < 0 or arg > 1 then
			return false
		end
		profiles[player].distance = arg
		return true
	elseif kind == "voices" or kind == "zoomHold" then -- House Rules: customer voices, hold-to-zoom; saved with the rest
		if not profiles[player] or type(arg) ~= "boolean" then
			return false
		end
		profiles[player][kind] = arg
		return true
	elseif kind == "off" or kind == "tracksOff" then -- House Rules: services and music switched off, {[id] = true}; saved with the rest
		local prof = profiles[player]
		if not prof or type(arg) ~= "table" then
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
			remotes.Shop:FireClient(player, "profile", prof) -- the truck and the catalogue follow it
			dropImpossible()
		end
		return true
	end
	return nil, "Unknown request"
end

local function onPlayer(player: Player)
	local profile, persistent = Save.load(player, function(text)
		remotes.Shop:FireClient(player, "toast", text)
	end)
	if not profile then
		return
	end
	profiles[player] = profile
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
	present[player] = true
	Analytics.step(player, profile, 1)
	refreshShop()
	dropImpossible() -- (what they switched off)
	for i = 1, #Config.CHAIRS do
		if not chairs[i] then
			nextAt[i] = math.max(nextAt[i] or 0, now() + 3) -- give the client a moment to sync first
		end
	end
	remotes.Shop:FireClient(player, "profile", profile)
	if shift.open then
		remotes.Shop:FireClient(player, "shift", shiftInfo(player))
	end
	if not persistent and game.PlaceId ~= 0 then
		remotes.Shop:FireClient(player, "toast", "Saving is unavailable right now. Progress this session may not be kept.")
	end
end

local function onLeave(player: Player)
	-- off the books before the last save (it yields): nothing may change a profile that is being handed over
	local prof = profiles[player]
	present[player], profiles[player], buckets[player], lastChair[player], unable[player] = nil, nil, nil, nil, nil
	shopping[player], tally[player], playing[player] = nil, nil, nil
	if not next(present) then -- whoever comes next starts a day of their own, not the rest of this one
		table.clear(chairs)
		shift.open, shift.nextAt = false, 0
	end
	refreshShop()
	dropImpossible()
	if prof then
		Save.save(player, prof, true)
	end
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
	Purchases.start(remotes, profiles) -- first: receipts come as soon as somebody joins
	remotes.Request.OnServerInvoke = onRequest
	remotes.Op.OnServerEvent:Connect(onOp)
	remotes.Hands.OnServerEvent:Connect(onHands)
	Reactions.start(remotes, chairs, present, profiles)
	Meta.start({ profiles = profiles, present = present })
	Cards.start({ profiles = profiles, present = present })
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(onLeave)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayer, p)
	end

	game:BindToClose(function()
		for p in profiles do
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
			tick(t - last)
			last = t
			if t >= moodAt then
				moodAt = t + 1
				broadcastMood()
			end
			if t >= saveAt then
				saveAt = t + Lock.RENEW
				for p, prof in profiles do -- changed or not: saving is what renews the session lock
					task.spawn(Save.save, p, prof)
				end
			end
		end
	end)
end

return Shift
