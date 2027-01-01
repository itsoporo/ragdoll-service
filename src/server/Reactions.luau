-- Reactions (server): the shared, scored half of "customers fight back". Times squirms and sneezes so every client in that
-- salon sees the same wind-up, accepts counters (finger block, held head), tracks dizzy spinning,
-- relays cosmetic reactions, pays capped tip bonuses at Finish, and remembers slapped customers.
-- Events go out as Shop("react", chair, {k, id, lead?, dur?, amp?, by?}). Hooks are called from Shift.
-- c.salon = the salon (server/Room.luau) the customer sits in; everything here goes by its clock and to its people.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gestures = require(ReplicatedStorage.Shared.Gestures)
local Passes = require(script.Parent.Passes)
local R = require(ReplicatedStorage.Shared.ReactionRules)
local SalonEvents = require(ReplicatedStorage.Shared.SalonEvents)
local Callers = require(ReplicatedStorage.Shared.Callers)
local Room = require(script.Parent.Room)
local NosePlugs = require(script.Parent.NosePlugs)
local Meta = require(script.Parent.Meta) -- grudges live in profile.meta beside the regulars (one memory)

local Reactions = {}

local remotes, profiles
local rng = Random.new()
local nextId = 0
local STEP = 0.1

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function say(c, chair: number, text: string)
	Room.tell(c.salon, "say", chair, text)
end

local function fire(c, chair: number, k: string, extra)
	nextId += 1
	local ev = extra or {}
	ev.k, ev.id = k, nextId
	Room.tell(c.salon, "react", chair, ev)
	return nextId
end

local function minServed(s): number
	local m
	for p in s.present do
		local prof = profiles[p]
		if prof then
			m = math.min(m or math.huge, prof.served or 0)
		end
	end
	return m or 0
end

-- What the day's event says about one of these, or nil.
local function today(s, key: string)
	local event = SalonEvents.byId(s.shared.event or "")
	return if event then event[key] else nil
end

-- Everybody who holds a grudge against somebody here: {owner, g}. had = {[name] = true}: those who were in today already.
local function grudges(s, had)
	local pool = {}
	for p in s.present do
		for _, g in (profiles[p] and Meta.memory(profiles[p]).grudges) or {} do
			if not (had and had[g.name]) then
				table.insert(pool, { owner = p.UserId, g = g })
			end
		end
	end
	return pool
end

-- Is there anything for this event to work with here? (server/Shift.setEvent)
function Reactions.fits(s, event): boolean
	return (not event.grudgeChance or #grudges(s) > 0) and (not event.sneezeBoost or (minServed(s) >= R.GATE.sneeze and not NosePlugs.active(s)))
end

local function rec(c)
	local r = c.react
	if not r then
		local mod = if c.order.personality == "chatty" then 0.7 elseif c.order.personality == "sleepy" then 1.4 else 1
		local clock = if c.only then Random.new(c.seed) else rng -- Compete: everybody's copy of this customer squirms at the same moments
		r = {
			clock = clock, bonus = 0, boops = 0, tickle = 0, dizzy = 0, dizzyTimes = 0, dizzyUntil = 0,
			lastSpin = c.state.spin or 0, slappers = {}, signed = {}, gapMod = mod,
			nextSquirm = c.arriveAt + clock:NextNumber(8, 14) * mod,
		}
		c.react = r
	end
	return r
end

local function served(c): number
	return c.order.react and c.order.react.served or 0
end

-- Keep already earned reaction tips and their per-customer limits across a solo rejoin.
function Reactions.restore(c, player: Player, saved)
	local r = rec(c)
	r.bonus, r.boops, r.dizzyTimes, r.surprise = saved.bonus, saved.boops, saved.dizzyTimes, saved.surprise
	r.slappers[player.UserId] = saved.slapped
end

-- What a surprise paid (server/Surprises): beside the capped bonus, and like it paid at Finish.
function Reactions.tip(c, amount: number)
	local r = rec(c)
	r.surprise = (r.surprise or 0) + amount
end

local function level(c): number
	return c.order.react and c.order.react.level or 0
end

local function resolve(chair: number, c, r, a)
	r.active = nil
	if a.k == "squirm" then
		local holders, crew = 0, false
		for uid in a.holders do
			holders += 1
			for w in a.workers do
				if w ~= uid then
					crew = true
				end
			end
		end
		if holders == 0 then
			return
		end
		local add = R.award(r, "held")
		if holders >= 2 or crew then
			add += R.award(r, "teamwork")
			fire(c, chair, "teamwork", { bonus = add })
			say(c, chair, R.pick(rng, R.LINES.teamwork))
		else
			fire(c, chair, "steadied", { bonus = add })
		end
	elseif a.k == "sneeze" and not a.blessed and not NosePlugs.active(c.salon) then -- (plugged halfway: it fizzles out)
		fire(c, chair, "achoo", { of = a.id })
	end
end

local function step(chair: number, c, dt: number)
	local r = rec(c)
	local t = Room.now(c.salon)
	r.dizzy = math.max(0, r.dizzy - dt * R.DIZZY.decay)
	local a = r.active
	if a then
		if t >= a.endsAt then
			resolve(chair, c, r, a)
		end
		return
	elseif c.surprise and c.surprise.holds then -- one thing at a time
		return
	end
	local n, lv, boost = served(c), level(c), today(c.salon, "sneezeBoost") or Callers.get(c.order, "sneezeBoost") or 1
	if n >= R.GATE.squirm and t >= r.nextSquirm then
		local lead, dur = R.lead(R.SQUIRM.lead, lv), R.SQUIRM.dur
		local id = fire(c, chair, "squirm", { lead = lead, dur = dur, amp = R.amp(lv) })
		r.active = { k = "squirm", id = id, startAt = t + lead, endsAt = t + lead + dur, holders = {}, workers = {} }
		r.nextSquirm = t + lead + dur + r.clock:NextNumber(R.SQUIRM.gap[1], R.SQUIRM.gap[2]) * r.gapMod
	elseif n >= R.GATE.sneeze and not NosePlugs.active(c.salon) and r.tickle >= R.SNEEZE.tickle / boost and not (c.order.guide or c.order.lent) -- (its CLICK! circle would compete with the lesson's)
		and rng:NextNumber() < dt * R.SNEEZE.perSec * boost * R.sneezeScale(c.salon.shared.furniture.places) -- owner's purifiers in a shared shop
	then
		r.tickle = 0
		local lead = R.lead(R.SNEEZE.lead, lv)
		local id = fire(c, chair, "sneeze", { lead = lead, amp = R.amp(lv) })
		-- grace: a block sent right at the end of the wind-up still lands despite latency
		r.active = { k = "sneeze", id = id, endsAt = t + lead + R.SNEEZE.grace }
	end
end

-- Called by Shift.spawnCustomer before the order is sent: intensity from experience, maybe a grudge regular.
-- vip = the Daily VIP: comes as themselves.
function Reactions.decorate(s, order, vip: boolean?)
	local n = if order.tutorial then 0 else minServed(s) -- the tutorial customer only giggles and boops
	order.react = { served = n, level = R.level(n) }
	if order.tutorial or vip then
		return
	end
	-- the day they all come back: each of them once, and not in place of a lesson or a quick visit (what they say hides what is wanted)
	local chance = today(s, "grudgeChance")
	local pool = grudges(s, if chance then s.shift.had else nil)
	if order.guide or order.services[1].kind ~= "haircut" then
		chance = nil
	end
	if #pool == 0 or rng:NextNumber() >= (chance or R.GRUDGE.chance) then
		return
	end
	local pick = pool[rng:NextInteger(1, #pool)]
	local g = pick.g
	order.name = g.name
	s.shift.had[g.name] = true
	for _, key in { "skin", "hair", "eyes" } do
		local ok, col = pcall(Color3.fromHex, g[key] or "")
		if ok and order.look then
			order.look[key] = col
		end
	end
	order.grudge = { owner = pick.owner }
	order.line = R.pick(rng, R.LINES.grudge)
end

-- {t="react"} ops from Shift.onOp (already rate-limited, chair and customer validated).
function Reactions.onReact(player: Player, chair: number, c, op)
	local clean = R.sanitize(op)
	if not clean then
		return
	end
	local r, a, t, k = rec(c), c.react.active, Room.now(c.salon), clean.k
	if k == "bless" then
		if a and a.k == "sneeze" and a.id == clean.id and not a.blessed and t <= a.endsAt then
			a.blessed = true
			r.active = nil
			fire(c, chair, "blessed", { of = a.id, by = player.UserId, bonus = R.award(r, "bless") })
			say(c, chair, R.pick(rng, R.LINES.blessed))
		end
	elseif k == "held" then
		if a and a.k == "squirm" and a.id == clean.id and t >= a.startAt + R.SQUIRM.dur * R.SQUIRM.holdFrac then
			a.holders[player.UserId] = true
			if c.helpers then
				c.helpers[player] = "held" -- holding the head for a partner earns the full co-op share (Shift keeps it without a quarter of the work)
			end
		end
	elseif R.RELAY[k] then
		local sign = Gestures.BY_ID[k]
		if sign and sign.paid and Passes.owns(player, "handSigns") ~= true then
			return -- a client's word is not a pass
		end
		if k == "poke" or sign then
			local id = player.UserId
			if t - (r.signed[id] or -10) < (if k == "poke" then R.POKE_REST else R.SIGN_REST) then
				return
			end
			r.signed[id] = t
		end
		if k == "boop" then
			r.boops += 1
			if r.boops <= R.BOOP.free then
				R.award(r, "boop")
			end
		elseif k == "yank" and t - (r.yankSaid or -10) > 6 then -- held by the head and pulled about
			r.yankSaid = t
			say(c, chair, R.pick(rng, R.LINES.yank))
		end
		for _, p in Room.viewers(c.salon) do
			remotes.Op:FireClient(p, chair, { t = "react", k = k, id = if k == "poke" then clean.id else nil }, player.UserId, nil, c.visit)
		end
	end
end

-- Every applied op (Shift.onOp after State.apply): sneeze tickle, dizzy spin, slappers, who is working.
function Reactions.observe(player: Player, chair: number, c, op)
	local r, t = rec(c), op.t
	if t == "cut" then
		r.tickle += #op.cells
	elseif t == "makeup" and op.kind ~= "lips" then
		r.tickle += op.amt * #c.state.zones[op.kind]
	elseif t == "slap" then
		r.slappers[player.UserId] = true
	elseif t == "spin" then
		local s = c.state.spin or 0
		r.dizzy += math.abs(wrap(s - r.lastSpin))
		r.lastSpin = s
		if r.dizzy >= R.DIZZY.on and Room.now(c.salon) >= r.dizzyUntil then
			r.dizzy, r.dizzyUntil = 0, Room.now(c.salon) + R.DIZZY.dur
			r.dizzyTimes += 1
			if r.dizzyTimes > R.DIZZY.free then
				c.state.penalty += R.DIZZY.penalty -- server-only score hit; the first spin-out is free
			end
			fire(c, chair, "dizzy", { dur = R.DIZZY.dur })
			local p = c.order.personality
			say(c, chair, R.pick(rng, if p == "chill" then R.LINES.dizzyChill elseif p == "vip" then R.LINES.dizzyVip else R.LINES.dizzy))
		end
	end
	local a = r.active
	if a and a.k == "squirm" and t ~= "spin" and t ~= "bump" then
		a.workers[player.UserId] = true
	end
end

-- Shift.finish, after scoring and before paying: bonus tips, new grudges, forgiven regulars.
function Reactions.onFinish(chair: number, c, result)
	local r = rec(c)
	local bonus = r.bonus + (r.surprise or 0)
	if bonus > 0 and not result.unpaid then
		result.tip += bonus
		result.cash += bonus
		result.reactionBonus = bonus
	end
	local order = c.order
	local function profileOf(uid)
		for p in c.salon.present do
			if p.UserId == uid then
				return profiles[p]
			end
		end
		return nil
	end
	if c.state.slaps > 0 and order.look and not order.regular and not order.vip then -- regulars keep their own grudges (Meta.luau); a VIP forgets
		local g = { name = order.name, skin = order.look.skin:ToHex(), hair = order.look.hair:ToHex(), eyes = order.look.eyes:ToHex() }
		for uid in r.slappers do
			local prof = profileOf(uid)
			if prof then
				local m = Meta.memory(prof)
				m.grudges = R.addGrudge(m.grudges, g)
			end
		end
	elseif order.grudge and c.state.slaps == 0 and result.stars >= R.GRUDGE.forgiveStars then
		local prof = profileOf(order.grudge.owner)
		if prof then -- regulars hold grudges too (Meta.onSpawn); their memory is meta.regs, so this is a no-op for them
			local m = Meta.memory(prof)
			m.grudges = R.removeGrudge(m.grudges, order.name)
		end
		fire(c, chair, "forgive")
		result.line = R.pick(rng, R.LINES.forgive)
	end
end

function Reactions.start(r, profilesRef)
	remotes, profiles = r, profilesRef
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(STEP)
			local dt = os.clock() - last
			last += dt
			for _, s in Room.all do
				for i, c in if s.pausedAt then {} else s.chairs do
					if c.done then
						if c.react then
							c.react.active = nil -- a finished customer never sneezes on the next one's timer
						end
					elseif Room.now(s) >= c.arriveAt then
						local ok, err = pcall(step, i, c, dt)
						if not ok then
							warn("[Reactions]", err)
						end
					end
				end
			end
		end
	end)
end

return Reactions
