-- After Hours: a short game offered on the day's card once the salon is closed (server/AfterHours, client/AfterHours).
-- The games take turns (gameFor). Everybody plays a round of their own, side by side, whatever the salon's mode.
-- A round is a list worked out from a seed, the same on the server and on the client. The client only says what it did: a slap at a
-- point of the face, where its two heads stood when a wig came down, or that it pulled and let go (Shared.NapRaid). `act` decides what that was, on both sides the same way: the
-- client's answer is only drawn, the server's counts. A slap on bare skin costs a point, a wig on the floor FLOOR:
-- two heads swung about blindly catch almost half of them.
-- Best scores are the lifetime counters `fly`, `wig` and `nap` (Shared.Stylist); the medals are stamps (Config.BADGES).
local Config = require(script.Parent.Config)
local NapRaid = require(script.Parent.NapRaid)
local SalonEvents = require(script.Parent.SalonEvents)

local AfterHours = {}

AfterHours.SECS = 20 -- (Nap Raid takes longer: secs)
AfterHours.LEAD = 3 -- seconds of "3, 2, 1" before it
AfterHours.EARLY = 0.35 -- how far the client's clock may be ahead of the server's, and behind it: the message has to travel
AfterHours.LATE = 1.5
AfterHours.COOL = 0.2 -- seconds between two slaps
AfterHours.GRACE = 0.1 -- a fly can be hit this long after it took off
AfterHours.REACH = 0.45 -- studs: how far off a fly a slap may be
-- where flies land: across and up from the middle of the face, studs
AfterHours.SPOTS = { { 0, 0.55 }, { -0.5, 0.42 }, { 0.5, 0.42 }, { 0, -0.12 }, { -0.55, -0.28 }, { 0.55, -0.28 }, { 0, -0.72 }, { 0.28, 0.1 } }
-- the wig stage goes from -1 to 1: how far each head is from the middle of the two, how far off a head a wig still finds it, and how
-- fast the two may be carried
AfterHours.GAP = 0.32
AfterHours.CATCH = 0.24
AfterHours.FLOOR = 2
AfterHours.SPEED = 6
local NOSE = 4 -- of SPOTS
local LAST = 19 -- the last thing to hit is there by now

AfterHours.GAMES = {
	fly = { name = "FLY SWAT", how = "Slap the flies, not the customer." },
	wig = { name = "WIG RESCUE", how = "Catch the wigs on the two heads." },
}
if Config.AFTER.nap then
	AfterHours.GAMES.nap = { name = "NAP RAID", how = "Hold to pull. Let go when they stir!" }
end
AfterHours.STYLES = 4 -- looks a wig may come in (a phone draws fewer)

function AfterHours.secs(kind: string): number
	return if kind == "nap" then NapRaid.SECS else AfterHours.SECS
end

-- The next game of a profile: the one the day's event is about (Shared.SalonEvents, its id), else all of them in turn. afterLast = the one dealt last, saved with the slot.
AfterHours.ORDER = if Config.AFTER.nap then { "nap", "fly", "wig" } else { "fly", "wig" }
function AfterHours.gameFor(prof, event: string?): string
	local today = SalonEvents.byId(event or "")
	if today and today.after then
		return today.after
	end
	return AfterHours.ORDER[(table.find(AfterHours.ORDER, prof.afterLast) or 0) % #AfterHours.ORDER + 1]
end

-- What a profile may play: afterFree = free plays waiting, afterWait = days of theirs still to finish before the next one (new saves: 1, so the
-- first closing time has one), plays = bought ones left. Test slots count the same as any other. The server alone changes these.
function AfterHours.plays(prof): number
	return (prof.afterFree or 0) + (prof.plays or 0)
end
function AfterHours.wait(prof): number
	return prof.afterWait or 1
end
function AfterHours.ready(prof): boolean
	return AfterHours.plays(prof) > 0
end
-- With none left there may still be Nap Raid for the fun of it.
function AfterHours.again(): boolean
	return Config.AFTER.nap and Config.AFTER.again
end
function AfterHours.spend(prof, event: string?) -- a free one first; the next game's turn comes with it
	prof.afterLast = AfterHours.gameFor(prof, event)
	if (prof.afterFree or 0) > 0 then
		prof.afterFree -= 1
	else
		prof.plays -= 1
	end
end
function AfterHours.dayDone(prof) -- (a day somebody worked: server/Shift payDay, saved with it)
	prof.afterWait = AfterHours.wait(prof) - 1
	if prof.afterWait <= 0 then
		prof.afterFree, prof.afterWait = math.min((prof.afterFree or 0) + 1, Config.AFTER.keep), Config.AFTER.every
	end
end

-- The scores of the bronze, silver and gold stamp.
function AfterHours.medals(kind: string): { number }
	local out = {}
	for _, b in Config.BADGES do
		if b.stat == kind then
			table.insert(out, b.n)
		end
	end
	return out
end

local function byTime(a, b)
	return a.t < b.t
end

-- What somebody gets who stands still at x for a whole round of these wigs.
local function still(list, x: number): number
	local sum = 0
	for _, e in list do
		sum += if math.min(math.abs(x - AfterHours.GAP - e.x), math.abs(x + AfterHours.GAP - e.x)) <= AfterHours.CATCH then e.pts else -AfterHours.FLOOR
	end
	return sum
end

-- Can another fly of the list be hit on this spot while one that lands at t can? (A slap finds one of them: it could cost the golden one.)
function AfterHours.taken(list, spot: number, t: number, stay: number): boolean
	for _, e in list do
		if e.spot == spot and e.t - 0.2 <= t + stay + AfterHours.GRACE and t - 0.2 <= e.t + e.stay + AfterHours.GRACE then
			return true
		end
	end
	return false
end

-- {t = seconds after GO at which it is there, stay = seconds it can be hit, pts}, by time.
-- fly: + spot (in SPOTS), track (1 or 2: the second fly joins halfway).
-- wig: + x (-1..1 across the stage), air = seconds from the throw to the heads, style.
-- golden: one of the flies, on the nose, is the day's golden one (server/AfterHours pays for it).
-- nap: a plan of its own (Shared.NapRaid), easy = somebody's first round.
function AfterHours.plan(kind: string, seed: number, golden: boolean?, easy: boolean?): any
	if kind == "nap" then
		return NapRaid.plan(seed, easy)
	end
	local rng = Random.new(seed)
	local list = {}
	local function points(): number
		return if #list % 7 == 5 then 3 else 1 -- a gold one now and then
	end
	if kind == "fly" then
		local bag = {} -- every spot has its turn: slapping one place gets nowhere
		local function fill()
			for spot = 1, #AfterHours.SPOTS do
				table.insert(bag, rng:NextInteger(1, #bag + 1), spot)
			end
		end
		for track, from in { 0.9, 7 } do
			local t, own = from, nil
			while t <= LAST do
				local k = t / LAST -- they get quicker
				local stay = 1.5 - 0.55 * k
				if #bag < 5 then
					fill()
				end
				local n = #bag
				while bag[n] == own or AfterHours.taken(list, bag[n], t, stay) do
					n -= 1
					if n == 0 then
						fill()
						n = #bag
					end
				end
				local spot = table.remove(bag, n)
				own = spot
				table.insert(list, { t = t, stay = stay, pts = points(), spot = spot, track = track })
				t += stay + rng:NextNumber(0.55, 0.8)
			end
		end
	else
		local best
		repeat -- until it takes legs: nobody gets a stamp for standing there
			table.clear(list)
			local t, x = 1.7, 0
			while t <= LAST do
				local k = t / LAST
				table.insert(list, { t = t, stay = 0, pts = points(), x = x, air = 1.7 - 0.4 * k, style = rng:NextInteger(1, AfterHours.STYLES) })
				local wait = 1.45 - 0.55 * k + rng:NextNumber(-0.1, 0.1)
				t += wait
				local step = rng:NextNumber(0.5, 1.05) * wait * (if rng:NextNumber() < 0.5 then -1 else 1)
				x = math.clamp(if math.abs(x + step) > 1 then x - step else x + step, -1, 1)
			end
			best = 0
			for at = -1.3, 1.3, 0.05 do
				best = math.max(best, still(list, at))
			end
		until best <= 5
	end
	table.sort(list, byTime)
	if golden and kind == "fly" then
		local gold -- the first on the nose once they are warmed up; if none is, another goes there (by then an earlier one has left it)
		for _, e in list do
			if e.spot == NOSE and e.t >= 5 then
				gold = e
				break
			end
			gold = gold or (if e.t >= 6.5 then e else nil)
		end
		gold.spot, gold.pts, gold.golden = NOSE, 3, true
	end
	return list
end

-- A round in play: got = {[number in the plan] = its points, below 0 for a miss}, score = their sum (below 0 too), last = time of the last act, x = where
-- the heads were then.
function AfterHours.round(kind: string, plan): any
	if kind == "nap" then
		return NapRaid.round(plan)
	end
	return { kind = kind, plan = plan, got = {}, score = 0, last = -1, x = nil }
end

local function number(n, most: number): boolean
	return type(n) == "number" and n == n and math.abs(n) <= most
end

-- What they did t seconds after GO. fly: a slap at (x, y) of the face. wig: the heads stood around x as a wig came down; every wig is asked
-- about once. Returns the number in the plan (nil = a slap on nothing) and the points; no points = it does not count at all.
function AfterHours.act(r, t: number, x: number, y: number?): (number?, number?)
	if r.kind == "nap" then
		NapRaid.act(r, t, x, y)
		return nil, nil -- (what came of it is in r.log)
	end
	local fly = r.kind == "fly"
	if not (number(t, AfterHours.SECS + 1) and number(x, 4) and (not fly or number(y, 4))) then
		return nil, nil
	end
	local found, pts = nil, -1
	if fly then
		if t < r.last + AfterHours.COOL - 0.005 then
			return nil, nil
		end
		local near = AfterHours.REACH
		for i, e in r.plan do
			if not r.got[i] and t >= e.t - 0.2 and t <= e.t + e.stay + AfterHours.GRACE then
				local at = AfterHours.SPOTS[e.spot]
				local d = math.sqrt((x - at[1]) ^ 2 + ((y :: number) - at[2]) ^ 2)
				if d <= near then
					found, near, pts = i, d, e.pts
				end
			end
		end
	else
		for i, e in r.plan do
			if not r.got[i] and t >= e.t - 0.04 and t <= e.t + 0.3 then
				found, pts = i, -AfterHours.FLOOR
				local carried = r.x == nil or math.abs(x - r.x) <= AfterHours.SPEED * (t - r.last) + 0.3 -- (they sway)
				if carried and math.min(math.abs(x - AfterHours.GAP - e.x), math.abs(x + AfterHours.GAP - e.x)) <= AfterHours.CATCH then
					pts = e.pts
				end
				break
			end
		end
		if not found or t <= r.last then
			return nil, nil
		end
	end
	r.last, r.x = t, x
	if found then
		r.got[found] = pts
	end
	r.score += pts
	return found, pts
end

-- The score of a round that ended t seconds after GO: a wig nobody said anything about is on the floor.
function AfterHours.total(r, t: number): number
	if r.kind == "nap" then
		return NapRaid.total(r, t)
	end
	local score = r.score
	if r.kind == "wig" then
		for i, e in r.plan do
			score -= if not r.got[i] and (t >= AfterHours.SECS or e.t < t - AfterHours.LATE) then AfterHours.FLOOR else 0
		end
	end
	return math.max(0, score)
end

function AfterHours.selfTest()
	for kind in AfterHours.GAMES do
		local medals, blind, lucky = AfterHours.medals(kind), 0, 0
		assert(#medals == 3 and medals[1] < medals[2] and medals[2] < medals[3], kind .. ": bronze, silver, gold")
		if kind == "nap" then
			NapRaid.selfTest(medals)
			continue
		end
		for seed = 1, 150 do
			local plan, again = AfterHours.plan(kind, seed), AfterHours.plan(kind, seed)
			local sum, on = 0, {}
			for i, e in plan do
				sum += e.pts
				assert(again[i].t == e.t and again[i].spot == e.spot and again[i].x == e.x, "the same on both sides")
				assert(e.t > 0 and e.t <= LAST and e.t + e.stay <= AfterHours.SECS + 0.1, "within the round")
				local last = plan[i - 1]
				assert(not last or last.t <= e.t, "by time")
				if e.spot then
					assert(e.stay >= 0.9 and e.spot ~= on[e.track], "time to see it, and it moves on")
					on[e.track] = e.spot
				elseif last then
					assert(e.t - last.t > 0.7 and math.abs(e.x - last.x) <= 1.1 * (e.t - last.t), "the heads can be there")
					assert(e.air < e.t, "thrown after GO")
				end
			end
			assert(sum >= medals[3] + 4, kind .. ": gold must not need a perfect round, only " .. sum)
			assert(sum <= 45, "a round has an end")
			local gold, before = 0, {}
			for i, e in AfterHours.plan(kind, seed, true) do
				assert(not e.spot or not AfterHours.taken(before, e.spot, e.t, e.stay), "one fly at a time on a spot")
				table.insert(before, e)
				assert(e.t == plan[i].t and e.spot == (if e.golden then NOSE else plan[i].spot), "the same round")
				gold += if e.golden then 1 else 0
			end
			assert(gold == (if kind == "fly" then 1 else 0), "one golden fly")
			-- played well: everything. Played blind, whatever the place and the pace: no stamp, but for a rare fluke
			local r = AfterHours.round(kind, plan)
			for _, e in plan do
				local at = AfterHours.SPOTS[e.spot]
				AfterHours.act(r, if at then math.max(e.t + 0.21, r.last + AfterHours.COOL) else e.t + 0.1, if at then at[1] + 0.1 else e.x - 0.3, if at then at[2] else nil)
			end
			assert(AfterHours.total(r, AfterHours.SECS) >= medals[3], kind .. ": gold can be done")
			for x = -1, 1, 0.25 do
				if kind == "wig" then
					local rng, swung = Random.new(seed * 9 + x * 4), AfterHours.round(kind, plan)
					for _, e in plan do
						AfterHours.act(swung, e.t, rng:NextNumber(-0.8, 0.8))
					end
					blind += 1
					lucky += if AfterHours.total(swung, AfterHours.SECS) >= medals[1] then 1 else 0
					local still = AfterHours.round(kind, plan)
					for _, e in plan do
						AfterHours.act(still, e.t, x)
					end
					assert(AfterHours.total(still, AfterHours.SECS) < medals[1], "standing still at " .. x)
					continue
				end
				for _, pace in { 0.2, 0.5, 1, 2 } do
					local fixed, sweep, n = AfterHours.round(kind, plan), AfterHours.round(kind, plan), 0
					for t = 0, AfterHours.SECS, pace do
						n += 1
						AfterHours.act(fixed, t, x * 0.6, 0.1)
						local at = AfterHours.SPOTS[n % #AfterHours.SPOTS + 1]
						AfterHours.act(sweep, t + x * 0.09, at[1], at[2])
					end
					blind += 1
					lucky += if math.max(AfterHours.total(fixed, AfterHours.SECS), AfterHours.total(sweep, AfterHours.SECS)) >= medals[1] then 1 else 0
				end
			end
		end
		assert(lucky <= blind * 0.01, `{lucky} of {blind} blind rounds got a stamp`)
	end
	local count = 0
	for kind in AfterHours.GAMES do
		count += 1
		assert(table.find(AfterHours.ORDER, kind), kind .. " never has its turn")
	end
	assert(count == #AfterHours.ORDER and AfterHours.gameFor({ afterLast = "gone" }) == AfterHours.ORDER[1], "each once a cycle; an unknown one starts it over")
	local prof, played = { plays = 3 * count }, {}
	for i = 1, 3 * count do -- several in one evening
		local game = AfterHours.gameFor(prof)
		assert(game == AfterHours.ORDER[(i - 1) % count + 1] and game == AfterHours.gameFor(prof), "in turn; only a play moves it on")
		AfterHours.spend(prof)
		assert(prof.afterLast == game)
	end
	prof = {}
	for day = 1, 1 + 3 * Config.AFTER.every do
		AfterHours.dayDone(prof) -- closing time
		if AfterHours.ready(prof) then
			table.insert(played, AfterHours.gameFor(prof) .. day)
			AfterHours.spend(prof)
			assert(not AfterHours.ready(prof), "one play, no retries")
		end
	end
	local n = Config.AFTER.every
	for i, game in played do
		assert(game == AfterHours.ORDER[(i - 1) % count + 1] .. 1 + (i - 1) * n, table.concat(played, " "))
	end
	assert(#played == 4)
	for _, e in SalonEvents.LIST do
		for _, last in AfterHours.ORDER do
			prof = { afterLast = last, plays = 2 }
			local turn, said = AfterHours.gameFor(prof), string.find(e.hook, "After Hours", 1, true) ~= nil
			assert(said == (e.after ~= nil) and AfterHours.gameFor(prof, e.id) == (e.after or turn), e.id .. ": what it says is what they get")
			AfterHours.spend(prof, e.id)
			assert(prof.afterLast == (e.after or turn) and AfterHours.GAMES[prof.afterLast], "and the turns go on from there")
		end
	end
	prof = { plays = 2 }
	for day = 1, 50 do
		AfterHours.dayDone(prof)
		assert(AfterHours.plays(prof) == 2 + math.min((day - 1) // n + 1, Config.AFTER.keep), "unused ones wait, up to the limit")
	end
	for left = Config.AFTER.keep + 1, 0, -1 do
		AfterHours.spend(prof)
		assert(AfterHours.plays(prof) == left and prof.plays == math.min(2, left), "the free ones first")
	end
	assert(not AfterHours.ready(prof) and not AfterHours.ready({ demo = true }), "used up is used up, in a test slot too")
	local function fresh(kind)
		return AfterHours.round(kind, { { t = 2, stay = 1, pts = 3, spot = 4, x = 0.5 } })
	end
	local r = fresh("fly")
	assert(select(2, AfterHours.act(r, 1, 0, -0.12)) == -1 and AfterHours.act(r, 1.1, 0, -0.12) == nil and r.score == -1, "too early; too fast")
	assert(select(2, AfterHours.act(r, 2.2, 0.5, 0.42)) == -1 and AfterHours.act(r, 2.5, 0.1, 0) == 1 and r.score == 1, "beside it; on it")
	assert(AfterHours.act(r, 2.8, 0, -0.12) == nil and AfterHours.act(r, 2.4, 0, -0.12) == nil and r.score == 0, "once; not back in time")
	r = fresh("wig")
	assert(AfterHours.act(r, 1, 0.18) == nil and AfterHours.act(r, 2.1, 0.18) == 1 and r.score == 3 and AfterHours.act(r, 2.2, 0.18) == nil)
	r = fresh("wig")
	r.last, r.x = 1.9, -1.2
	assert(select(2, AfterHours.act(r, 2, 0.18)) == -AfterHours.FLOOR, "nobody carries them that fast")
	for _, side in { -1, 1 } do
		assert(select(2, AfterHours.act(fresh("wig"), 2, 0.5 + side * (AfterHours.GAP + 0.23))) == 3, "just beside a head still counts")
		assert(select(2, AfterHours.act(fresh("wig"), 2, 0.5 + side * (AfterHours.GAP + 0.25))) == -AfterHours.FLOOR, "further off does not")
	end
	assert(AfterHours.total(fresh("wig"), AfterHours.SECS) == 0 and AfterHours.total(r, AfterHours.SECS) == 0)
	for _, junk in { 0 / 0, math.huge, -math.huge, 1e9, "1", {}, false } do
		for _, kind in { "fly", "wig" } do
			r = fresh(kind)
			local _, a = AfterHours.act(r, junk :: any, 0, 0)
			local _, b = AfterHours.act(r, 2, junk :: any, 0)
			assert(a == nil and b == nil and r.score == 0, "junk")
		end
	end
	return true
end

return AfterHours
