-- Nap Raid, the third After Hours game (Shared.AfterHours hands it over): the last customer fell asleep with half the salon in their hair. Hold a
-- thing to pull it out, let go to freeze. Two ways to go wrong: pulling while an eye is open, and pulling so long without a break that the hair
-- is tight as the thing comes out, and it pops out LOUD. Either is a stir; the third one wakes them, and half the loot falls.
-- A round is the same sum on both sides: the client says when a hold began and ended (and when they tiptoed out), and `run` works out from that
-- what came out and who was caught. Nothing in here counts frames, so a client at 20 fps and the server agree.
local NapRaid = {}

NapRaid.SECS = 45
NapRaid.SLOTS = 3 -- things in the hair at a time: left, top, right
NapRaid.STIRS = 3 -- this many wake them
NapRaid.PULL = { 1.1, 2, 3, 3.8 } -- seconds of pulling per thing, the further down the longer (the last one goes on for ever)
NapRaid.PTS = { 1, 2, 4, 6 }
NapRaid.TIGHT = 1.6 -- seconds of pulling until the hair cannot get any tighter
NapRaid.EASE = 0.5 -- and to go slack again
NapRaid.LOUD = 0.75 -- as tight as this, it comes out loud
NapRaid.GRACE = 0.25 -- an eye has to be open this long before it sees anything
NapRaid.DOZE = 0.15 -- and sees nothing any more this long before it is shut
NapRaid.GAP = 0.12 -- seconds between two holds
NapRaid.STARE = 1.1 -- how long they look round after a loud one
NapRaid.THINGS = 12 -- numbers a thing may have (client/NapStage: what it looks like)

-- Who is in the chair: how long they sleep between two looks, how long a look takes, and how many of the looks are only a twitch.
NapRaid.SLEEPERS = {
	{ name = "HEAVY SLEEPER", doze = 1.15, stay = 1.35, fake = 0.1 },
	{ name = "LIGHT SLEEPER", doze = 0.85, stay = 0.8, fake = 0.15 },
	{ name = "RESTLESS SLEEPER", doze = 0.9, stay = 0.95, fake = 0.4 },
}

-- {looks = {{t = seconds after GO at which the eye opens, tell = how long before that the snoring stops, stay = how long it is open, fake = it
-- never opens}}, things[slot][n] = the nth thing there, sleeper}. easy = somebody's very first round: slow warnings, no fakes.
function NapRaid.plan(seed: number, easy: boolean?)
	local rng = Random.new(seed)
	local plan = { looks = {}, things = {}, sleeper = if easy then 1 else rng:NextInteger(1, #NapRaid.SLEEPERS), easy = easy }
	local who = NapRaid.SLEEPERS[plan.sleeper]
	for slot = 1, NapRaid.SLOTS do
		plan.things[slot] = {}
		for n = 1, 10 do
			plan.things[slot][n] = rng:NextInteger(1, NapRaid.THINGS)
		end
	end
	local t, fakes = 0.4, 0
	while true do
		local k = t / NapRaid.SECS -- lighter and lighter
		local tell = if easy then 1.2 else 0.95 - 0.3 * k
		t += (3.7 - 1.7 * k) * who.doze * rng:NextNumber(0.7, 1.3) + tell
		local stay = (1.15 + 0.25 * k) * who.stay * rng:NextNumber(0.85, 1.2)
		if t + stay > NapRaid.SECS - 0.5 then
			return plan
		end
		local fake = #plan.looks >= 2 and fakes < 2 and rng:NextNumber() < who.fake and not easy
		fakes = if fake then fakes + 1 else 0
		table.insert(plan.looks, { t = t, tell = tell, stay = stay, fake = fake })
		t += if fake then 0 else stay
	end
end

-- slots[i] = {n = things taken there, p = seconds the next one has been pulled, tight = the hair at second `at`}; hold = {slot, from}; free = from
-- when on the next hold may begin; over = "woke" | "out" | nil; log = what happened, for the client to draw: {what = "pop" | "caught", t, slot, pts, loud}.
function NapRaid.round(plan)
	local r = { kind = "nap", plan = plan, score = 0, stirs = 0, slots = {}, hold = nil, free = 0, last = 0, over = nil, log = {} }
	for i = 1, NapRaid.SLOTS do
		r.slots[i] = { n = 0, p = 0, tight = 0, at = 0 }
	end
	return r
end

local function level(n: number): number
	return math.min(n + 1, #NapRaid.PULL)
end

-- Of slot i at second t: how far out the thing is and how tight the hair is, both 0 to 1.
function NapRaid.look(r, i: number, t: number): (number, number)
	local s, hold = r.slots[i], r.hold
	local held = if hold and hold.slot == i then math.max(0, t - hold.from) else nil
	local tight = math.max(0, s.tight - math.max(0, (if held then hold.from else t) - s.at) / NapRaid.EASE)
	return math.min(1, (s.p + (held or 0)) / NapRaid.PULL[level(s.n)]), math.min(1, tight + (held or 0) / NapRaid.TIGHT)
end

-- What the sleeper is doing at second t: "sleep", "tell" (snoring stopped, an eye may open) or "look", and how far into that they are, in seconds.
function NapRaid.asleep(plan, t: number): (string, number, any)
	for _, e in plan.looks do
		if t < e.t - e.tell then
			break
		elseif t < e.t then
			return "tell", t - e.t + e.tell, e
		elseif t < e.t + e.stay and not e.fake then
			return "look", t - e.t, e
		end
	end
	return "sleep", 0, nil
end

local function stir(r, t: number, quiet: number)
	r.stirs += 1
	r.free = t + quiet
	if r.stirs >= NapRaid.STIRS then
		r.over = "woke"
	end
end

-- On to second t: the hold that is on ends with the thing coming out, or with them being caught, whichever is first.
function NapRaid.run(r, t: number)
	local hold = r.hold
	if not hold or r.over then
		return
	end
	local s = r.slots[hold.slot]
	local out = hold.from + NapRaid.PULL[level(s.n)] - s.p
	local seen, shut = math.huge, 0
	for _, e in r.plan.looks do
		local at = math.max(hold.from, e.t + NapRaid.GRACE)
		if not e.fake and at < e.t + e.stay - NapRaid.DOZE then
			seen, shut = at, e.t + e.stay
			break
		end
	end
	local at = math.min(out, seen)
	if at > math.min(t, NapRaid.SECS) then
		return
	end
	local _, tight = NapRaid.look(r, hold.slot, at)
	r.hold = nil
	if seen <= out then
		s.p, s.tight, s.at = s.p + at - hold.from, tight, at
		stir(r, at, shut - at)
		table.insert(r.log, { what = "caught", t = at, slot = hold.slot })
	else
		local pts, loud = NapRaid.PTS[level(s.n)], tight >= NapRaid.LOUD
		r.score += pts
		s.n, s.p, s.tight, s.at = s.n + 1, 0, 0, at
		r.free = at + NapRaid.GAP
		if loud then
			stir(r, at, NapRaid.STARE)
		end
		table.insert(r.log, { what = "pop", t = at, slot = hold.slot, pts = pts, loud = loud })
	end
end

-- They did something t seconds after GO: x = a slot, y = 1 began to pull it, 0 let go; x = 0 tiptoed out. false = it does not count.
function NapRaid.act(r, t: number, x: number, y: number?): boolean
	if type(t) ~= "number" or type(x) ~= "number" or not (t >= r.last and t <= NapRaid.SECS) or not (x == 0 or r.slots[x]) then
		return false
	end
	NapRaid.run(r, t)
	if r.over then
		return false
	end
	local hold = r.hold
	if x == 0 then
		r.hold, r.over = nil, "out"
	elseif y == 0 and hold and hold.slot == x then
		local s, _, tight = r.slots[x], NapRaid.look(r, x, t)
		s.p, s.tight, s.at = s.p + t - hold.from, tight, t
		r.hold, r.free = nil, t + NapRaid.GAP
	elseif y == 1 and not hold and t >= r.free - 0.005 then
		r.hold = { slot = x, from = t }
		NapRaid.run(r, t) -- (an eye may be open already)
	else
		return false
	end
	r.last = t
	return true
end

-- The score of a round that ended t seconds after GO. Out of time = out of the door with everything.
function NapRaid.total(r, t: number): number
	NapRaid.run(r, t)
	return if r.over == "woke" then math.ceil(r.score / 2) else r.score
end

-- A careful player with these reactions (seconds), at `dt` a frame; twin = a second round that only hears of their acts, as the server does.
local function careful(plan, react: number, dt: number, twin): any
	local r, t = NapRaid.round(plan), 0
	local function act(x: number, y: number)
		assert(NapRaid.act(r, t, x, y) == NapRaid.act(twin, t, x, y), "the server says the same")
	end
	while t < NapRaid.SECS do
		NapRaid.run(r, t)
		local hold = r.hold
		if NapRaid.asleep(plan, math.max(0, t - react)) ~= "sleep" then
			if hold then
				act(hold.slot, 0)
			end
		elseif hold then
			local p, tight = NapRaid.look(r, hold.slot, t)
			local left = NapRaid.PULL[level(r.slots[hold.slot].n)] * (1 - p)
			if tight > NapRaid.LOUD - 0.1 and tight + left / NapRaid.TIGHT > NapRaid.LOUD - 0.03 then
				act(hold.slot, 0)
			end
		elseif t >= r.free + 0.2 then
			local best, most = nil, 0
			for i, s in r.slots do
				local p, tight = NapRaid.look(r, i, t)
				local left, room = NapRaid.PULL[level(s.n)] * (1 - p), (NapRaid.LOUD - 0.06 - tight) * NapRaid.TIGHT
				local worth = (if left <= room then 100 else 0) + NapRaid.PTS[level(s.n)] / math.max(left, 0.3) + room
				if room > 0.35 and worth > most then
					best, most = i, worth
				end
			end
			if best then
				act(best, 1)
			end
		end
		t += dt
	end
	return r
end

-- medals = the scores of bronze, silver and gold (Shared.AfterHours has the ones of Config.BADGES).
function NapRaid.selfTest(given: { number }?)
	local medals = given or { 9, 15, 20 }
	local blind, lucky = 0, 0
	for seed = 1, 120 do
		for _, easy in { false, true } do
			local plan, again = NapRaid.plan(seed, easy), NapRaid.plan(seed, easy)
			local free, fakes, opens = 0, 0, 0
			for i, e in plan.looks do
				assert(again.looks[i].t == e.t and again.looks[i].fake == e.fake and again.looks[i].stay == e.stay, "the same on both sides")
				assert(e.tell >= (if easy then 1.2 else 0.6), "time to let go")
				assert(e.t - e.tell - free > 1 and e.stay > 0.6 and e.t + e.stay < NapRaid.SECS, "time to pull; time to see it")
				free, opens = if e.fake then e.t else e.t + e.stay, opens + (if e.fake then 0 else 1)
				fakes = if e.fake then fakes + 1 else 0
				assert(fakes <= 2 and not (easy and e.fake), "not all of them are a twitch, and none of the first round's")
			end
			assert(opens >= 4, "they do look")
			-- played with care: gold, whoever is asleep there. The server, which hears of the holds only, comes to the same
			local twin = NapRaid.round(plan)
			local r = careful(plan, 0.35, 1 / 30, twin)
			local score = NapRaid.total(r, NapRaid.SECS)
			assert(r.stirs == 0 and score >= medals[3], `gold can be done without a stir, only {score} on {seed}`)
			assert(NapRaid.total(twin, NapRaid.SECS) == score and #twin.log == #r.log, "the same score on both sides")
			assert(NapRaid.total(NapRaid.round(plan), NapRaid.SECS) == 0, "sitting there scores nothing")
			-- played blind: held on for ever, or on and off by the clock, in one place or round and round
			for _, on in { 0.5, 1.1, 2, 60 } do
				for _, off in { 0.15, 0.5, 2 } do
					local b, t, n = NapRaid.round(plan), seed % 7 / 10, 0
					while t < NapRaid.SECS and not b.over do
						local slot = if seed % 2 == 0 then 1 else n % 3 + 1
						t, n = math.max(t, b.free), n + 1
						NapRaid.act(b, t, slot, 1)
						t += on
						NapRaid.act(b, t, slot, 0)
						t += off
					end
					blind += 1
					lucky += if NapRaid.total(b, NapRaid.SECS) >= medals[1] then 1 else 0
					assert(on < 60 or NapRaid.total(b, NapRaid.SECS) < medals[1], "holding on for ever is no way to play")
				end
			end
		end
	end
	assert(lucky <= blind * 0.05, `{lucky} of {blind} blind rounds got a stamp`)

	local function fresh(...)
		return NapRaid.round({ looks = { ... }, things = {} })
	end
	local r = fresh()
	assert(NapRaid.act(r, 1, 1, 1) and not NapRaid.act(r, 1.2, 2, 1) and not NapRaid.act(r, 1.2, 2, 0), "one hand pulls one thing")
	NapRaid.run(r, 3)
	assert(r.score == 1 and r.stirs == 0 and r.hold == nil and #r.log == 1, "a small thing comes out in one go")
	assert(not NapRaid.act(r, 2.15, 1, 0) and not NapRaid.act(r, 2.15, 1, 1) and NapRaid.act(r, 2.5, 1, 1), "the next one needs a new hold")
	NapRaid.run(r, 9)
	assert(r.score == 3 and r.stirs == 1 and r.log[2].loud and not NapRaid.act(r, 5, 2, 1), "two seconds without a break: loud, and they look round")
	assert(NapRaid.act(r, 6, 2, 1) and NapRaid.act(r, 6.5, 2, 0) and NapRaid.look(r, 2, 6.5) == NapRaid.look(r, 2, 9), "let go: it stays where it is")
	assert(select(2, NapRaid.look(r, 2, 6.5)) > 0.3 and select(2, NapRaid.look(r, 2, 7)) == 0, "and the hair goes slack")
	assert(NapRaid.act(r, 9, 0) and r.over == "out" and not NapRaid.act(r, 9.5, 2, 1) and NapRaid.total(r, 9.5) == 3, "tiptoed out with all of it")
	local open = { t = 2, tell = 1, stay = 1 }
	r = fresh(open)
	assert(NapRaid.act(r, 1.5, 1, 1) and NapRaid.act(r, 2.2, 1, 0) and r.stirs == 0, "a moment to let go")
	r = fresh(open)
	NapRaid.act(r, 1.5, 1, 1)
	NapRaid.run(r, 5)
	assert(r.stirs == 1 and r.score == 0 and r.log[1].what == "caught" and math.abs(r.free - 3) < 1e-6, "caught")
	r = fresh(open, { t = 5, tell = 1, stay = 1, fake = true }, { t = 8, tell = 1, stay = 1 })
	assert(NapRaid.act(r, 2.5, 1, 1) and r.stirs == 1 and not r.hold, "under an open eye")
	assert(NapRaid.act(r, 4.5, 1, 1) and NapRaid.act(r, 5.5, 1, 0) and r.stirs == 1, "a twitch sees nothing")
	r.score, r.stirs = 9, 2
	assert(NapRaid.act(r, 8.4, 1, 1) and r.over == "woke" and NapRaid.total(r, 9) == 5, "the third one wakes them; half of it, rounded up")
	for _, junk in { 0 / 0, math.huge, -math.huge, 1e9, -1, 1.5, "1", {}, false } do
		r = fresh()
		assert(junk == 1.5 or not NapRaid.act(r, junk :: any, 1, 1), "junk for a time")
		assert(not NapRaid.act(fresh(), 1, junk :: any, 1) and not NapRaid.act(fresh(), 1, 1, if junk == 1 then 2 else junk :: any), "junk for a slot")
	end
	return true
end

return NapRaid
