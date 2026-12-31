-- Lapse: the time skip of the opening film, without Instances (client/Montage plays it). A time-lapse is a row of photographs: the camera
-- never moves, and between two clicks of the shutter nothing does. So the years go by in exposures here: Lapse.ROLL is every one of them,
-- and what people do in it. Each is a little shorter than the one before; the ones that hold are where something happens to the story.
local Lapse = {}

-- One exposure: secs it stays, what the calendar says, the season, how many people still look in (besides the one who waits), what the
-- one who waits is doing (an act of shared/Motion, "cross" = arms crossed, "off" = on their way home, nil = gone), what goes wrong with the
-- place (names of shared/Street's art and of client/LapseFx's pieces; sag = the sign hangs from one chain) and how that sounds (Config.SFX "lapse_<name>").
local function shot(secs: number, unit: string, n: number, season: string, crowd: number, me: string?, add: { string }, sound: string, key: boolean?)
	return { secs = secs, unit = unit, n = n, season = season, crowd = crowd, me = me, add = add, sound = sound, key = key, age = 0 }
end

Lapse.DAY = 0.95 -- seconds the first day takes, from noon round to the next morning: the one day that is shown whole
Lapse.FIRST = shot(Lapse.DAY, "DAY", 1, "summer", 3, "look", {}, "jingle")
Lapse.ROLL = {
	shot(0.38, "DAY", 3, "summer", 4, "watch", { "half", "ends" }, "poster", true),
	shot(0.32, "DAY", 5, "summer", 3, "look", { "doodle" }, "spray"),
	shot(0.28, "DAY", 8, "summer", 3, "yawn", { "oneside", "board" }, "poster"),
	shot(0.24, "DAY", 13, "summer", 2, "scratch", { "handstyle" }, "spray", true),
	shot(0.21, "DAY", 21, "summer", 2, "huff", { "window" }, "poster"),
	shot(0.36, "MONTH", 1, "autumn", 2, "watch", {}, "autumn", true),
	shot(0.28, "MONTH", 2, "autumn", 1, "stretch", { "boards1" }, "hammer"),
	shot(0.24, "MONTH", 3, "autumn", 1, "yawn", { "pothole" }, "crack"),
	shot(0.48, "MONTH", 4, "winter", 0, "cross", {}, "winter", true),
	shot(0.26, "MONTH", 5, "winter", 1, "cross", { "doorwear", "grime" }, "crumble"),
	shot(0.46, "MONTH", 6, "winter", 0, "off", {}, "crunch", true),
	shot(0.26, "MONTH", 8, "spring", 0, nil, { "weeds", "puddle" }, "spring"),
	shot(0.22, "MONTH", 11, "summer", 0, nil, { "throwup" }, "spray"),
	shot(0.38, "YEAR", 1, "autumn", 0, nil, { "shopglass", "boards2" }, "glass", true),
	shot(0.27, "YEAR", 2, "winter", 0, nil, { "tower1" }, "build"),
	shot(0.23, "YEAR", 3, "spring", 0, nil, { "peel", "drips" }, "crumble", true),
	shot(0.20, "YEAR", 4, "summer", 0, nil, {}, "spring"),
	shot(0.18, "YEAR", 5, "autumn", 0, nil, { "tower2" }, "build", true),
	shot(0.16, "YEAR", 6, "winter", 0, nil, {}, "winter"),
	shot(0.15, "YEAR", 7, "spring", 0, nil, { "sag" }, "closed"),
	shot(0.14, "YEAR", 8, "summer", 0, nil, { "tower3" }, "build"),
	shot(0.13, "YEAR", 9, "autumn", 0, nil, {}, "autumn"),
	shot(0.80, "YEAR", 10, "autumn", 0, nil, {}, "halt", true), -- time stops dead; the rest of it is silence
}
for i, s in Lapse.ROLL do
	s.age = i / #Lapse.ROLL -- how much of it all is over, 0..1
end

-- Seconds of the days and the months in the race itself, faster and faster; the same time in all, so the years begin when they always did.
local PACE = { 0.45, 0.42, 0.39, 0.36, 0.33, 0.32, 0.3, 0.28, 0.27, 0.25, 0.23, 0.2, 0.19 }

-- The exposures to show. calm (reduced motion) = the key ones alone, each as long as those it stands for: it takes just as long, and what
-- goes wrong in one that is left out goes wrong in the next one.
function Lapse.roll(calm: boolean?)
	local out, add = {}, {}
	if not calm then
		for i, s in Lapse.ROLL do
			out[i] = table.clone(s)
			out[i].secs = PACE[i] or s.secs
		end
		return out
	end
	for _, s in Lapse.ROLL do
		table.move(s.add, 1, #s.add, #add + 1, add)
		if s.key then
			local one = table.clone(s)
			one.add, add = add, {}
			table.insert(out, one)
		else
			out[#out].secs += s.secs
		end
	end
	return out
end

-- Seconds from the first day to the end.
function Lapse.secs(): number
	local sum = Lapse.DAY
	for _, s in Lapse.ROLL do
		sum += s.secs
	end
	return sum
end

-- n people nobody has photographed yet.
function Lapse.crowd(n: number, seed: number)
	local list = {}
	for i = 1, n do
		list[i] = { beat = 0 }
	end
	return { list = list, rng = Random.new(seed) }
end

local CHANGE = 2 -- people a click who are somewhere else, or somebody else; the others just stand there

-- The next exposure, with `want` of the crowd in it and `spots` places to be. Afterwards of every person: at = their place (nil = not in
-- the picture), beat = a random number for their pose, fresh = the place and the pose are new ones.
function Lapse.expose(crowd, want: number, spots: number)
	local rng, inside, out, free = crowd.rng, {}, {}, {}
	for i = 1, spots do
		free[i] = i
	end
	for _, p in crowd.list do
		p.fresh = false
		table.insert(if p.at then inside else out, p)
		if p.at then
			table.remove(free, table.find(free, p.at))
		end
	end
	local function put(p)
		p.at, p.fresh, p.beat = table.remove(free, rng:NextInteger(1, #free)), true, rng:NextInteger(1, 9999)
	end
	for _ = 1, math.min(CHANGE, #inside) do -- some leave
		table.insert(out, 1, table.remove(inside, rng:NextInteger(1, #inside)))
		table.insert(free, 1, out[1].at)
		out[1].at = nil
	end
	while #inside > want do
		table.remove(inside).at = nil
	end
	while #inside < want and #out > 0 and #free > 0 do -- and others come: whoever was away longest first
		local p = table.remove(out)
		put(p)
		table.insert(inside, p)
	end
end

function Lapse.selfTest()
	local ORDER, seen, last = { DAY = 1, MONTH = 2, YEAR = 3 }, {}, nil
	for _, s in Lapse.ROLL do
		assert(not last or ORDER[s.unit] > ORDER[last.unit] or s.unit == last.unit and s.n > last.n, "the calendar goes back")
		assert(s.secs >= 0.12 and (not last or s.crowd <= last.crowd + 1), "too fast, or people come back")
		assert(not last or last.me or not s.me, "whoever waited has gone home")
		for _, name in s.add do
			assert(not seen[name], name .. " happens twice")
			seen[name] = true
		end
		last = s
	end
	assert(last.unit == "YEAR" and last.crowd == 0 and not last.me and last.sound == "halt", "only the cat stays")
	local calm, sum, more = Lapse.roll(true), Lapse.DAY, 0
	for _, s in calm do
		sum += s.secs
		more += #s.add
		assert(s.secs >= 0.4, "too fast for reduced motion")
	end
	for _ in seen do
		more -= 1
	end
	assert(math.abs(sum - Lapse.secs()) < 1e-6 and more == 0, "reduced motion tells another story")
	local race = Lapse.DAY
	for i, s in Lapse.roll() do
		race += s.secs
		assert(not PACE[i + 1] or PACE[i + 1] < s.secs, "the race slows down")
		assert(i ~= #PACE or Lapse.ROLL[i].unit == "MONTH" and Lapse.ROLL[i + 1].unit == "YEAR", "the race is for the days and months")
	end
	assert(math.abs(race - Lapse.secs()) < 1e-6, "the race takes another time")
	for _, n in { 11, 8, 5 } do -- the casts of client/Montage
		local crowd = Lapse.crowd(n, 7)
		for _, s in Lapse.ROLL do
			Lapse.expose(crowd, s.crowd, 9)
			local places, count, fresh = {}, 0, 0
			for _, p in crowd.list do
				if p.at then
					assert(p.at >= 1 and p.at <= 9 and not places[p.at], "two people in one place")
					places[p.at], count = true, count + 1
					fresh += if p.fresh then 1 else 0
				end
			end
			assert(count == s.crowd and fresh <= 4, "a wrong crowd")
		end
	end
end

return Lapse
