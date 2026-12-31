-- Lost property: a TV remote, half a sandwich and a tiny shoe are stuck in the hair. Hold one and pull until it pops out. Scissors only clink on them.
-- Rules only, for the server and every client alike (design/SURPRISES.md; what it should be: design/art/surprises/lostproperty/DESIGN.md).
-- Its looks and hands: client/surprises/Property.
local Property = {
	-- THE SWITCH: true = it comes to customers by itself. false = only from the test keys (pause, TEST, CUSTOMERS, SURPRISES).
	ready = true,
	SECS = 2.2, -- seconds of holding and pulling each one takes, however fast the hand is. The server keeps to it, too

	id = "property", name = "Lost property",
	weight = 1, -- how often it is picked, beside the others
	sits = true, -- they come in with these in their hair, and keep what nobody pulls out until DONE
	every = 0.1, -- fewest seconds between two moves of one player
	secs = 60, -- the most it may hold the customer's timer in all: that only waits while somebody pulls. These are never too late
	bonus = { found = 0.2, some = 0.2 }, -- [outcome] = share of the order's price (some: a third of it for each one that came out)
	props = { "LostProperty:remote", "LostProperty:sandwich", "LostProperty:shoe", "GumStrand" }, -- (the strand is the hair that holds on)
	steps = { -- the lesson, for whoever has not met it; empty = done with an empty hand
		{ title = "Something is in there!", text = "Hold it and pull it out!", touch = "Hold it and drag it out!", pad = "Left stick to it, hold RT, pull!", empty = true },
		{ title = "Keep pulling!", text = "Do not let go, it is coming!", empty = true },
		{ title = "There is more!", text = "Hold the next one and pull!", touch = "Hold the next one and drag!", pad = "Left stick to it, hold RT, pull!", empty = true },
	},
	says = { -- what the customer says once they sit, as each thing comes out, and at each outcome
		start = { "Careful, I store things in there.", "Is something stuck in my hair?" },
		remote = { "My remote! I looked everywhere!", "So that's why the TV was on." },
		sandwich = { "Oh good, lunch.", "I was saving that." },
		shoe = { "That is not my size.", "Where's the other one?" },
		found = { "My head feels so light!", "Any loose change in there?" },
		some = { "Keep the rest. For next time." },
	},
	ITEMS = { "remote", "sandwich", "shoe" },
	ROOM = 0.15, -- how much of the way a pull may be ahead of the server's clock (messages bunch up). Waiting never earns more than this
}

-- By place on the head (1 to 3): item = which of ITEMS, p = how far out it is; room = how much more may come out at once, as it was at `at`.
function Property.new(rng: Random)
	local item = { 1, 2, 3 }
	for i = 3, 2, -1 do
		local j = rng:NextInteger(1, i)
		item[i], item[j] = item[j], item[i]
	end
	return { item = item, p = { 0, 0, 0 }, room = { Property.ROOM, Property.ROOM, Property.ROOM }, at = { 0, 0, 0 } }
end

-- How many are out.
function Property.count(state): number
	local n = 0
	for _, p in state.p do
		n += if p >= 1 then 1 else 0
	end
	return n
end

-- One move (Shared.Surprises.clean), t seconds in: pull {i = which place, p, at = the item, for whoever watches}. Nothing else moves them: scissors have
-- no move at all. Changes the state and returns true (and what they say to it), or returns false and changes nothing.
function Property.act(state, a, t: number): (boolean, string?)
	local i, p = a.i, a.p
	local was = if i then state.p[i] else nil
	if a.k ~= "pull" or not was or not p or p <= was then
		return false
	end
	local room = math.min(Property.ROOM, state.room[i] + math.max(t - state.at[i], 0) / Property.SECS)
	if p - was > room + 1e-6 then -- (one click is never enough, however long it has been there)
		return false
	end
	state.room[i], state.at[i], state.p[i] = room - (p - was), t, p
	return true, if p >= 1 and Property.count(state) < #state.p then Property.ITEMS[state.item[i]] else nil -- (after the last one they say `found`)
end

-- The outcome once it is over, and how much of it was done (0 to 1, nil = all); nil while it goes on. At DONE the server asks with t = secs.
function Property.done(state, t: number): (string?, number?)
	local n = Property.count(state)
	if n == #state.p then
		return "found"
	elseif t >= Property.secs and n > 0 then
		return "some", n / #state.p
	end
	return nil
end

function Property.selfTest()
	local rng, first = Random.new(4), {}
	for _ = 1, 40 do
		local state = Property.new(rng)
		local seen = {}
		for _, item in state.item do
			seen[Property.ITEMS[item]] = true
		end
		assert(seen.remote and seen.sandwich and seen.shoe, "one of each")
		first[state.item[1]] = true
	end
	assert(#first == 3, "anything anywhere")

	local state = Property.new(rng)
	for _, bad in { { k = "pull", i = 1, p = 1 }, { k = "pull", i = 1, p = 0.2 }, { k = "pull", i = 0, p = 0.1 }, { k = "pull", i = 4, p = 0.1 }, { k = "pull", p = 0.1 },
		{ k = "pull", i = 1 }, { k = "pull", i = 1, p = 0 }, { k = "snip", i = 1, p = 0.1 }, { k = "cut", i = 1 }, { k = "done" } } do
		assert(not Property.act(state, bad, 50) and Property.count(state) == 0 and state.p[1] == 0, "one click never does it, and no scissors")
	end
	local t = 50
	for i = 1, 3 do -- as greedy as can be
		local from, line = t, nil
		while state.p[i] < 1 do
			t += 0.05
			for _, more in { 1, 0.15, 0.05, 0.01 } do
				local ok, says = Property.act(state, { k = "pull", i = i, p = math.min(1, state.p[i] + more) }, t)
				line = if ok then says else line
			end
			assert(t < 80 and (Property.done(state, 1) == nil) == (Property.count(state) < 3))
		end
		assert(t - from > Property.SECS * 0.8, "nobody is quicker than the hair: " .. t - from)
		assert(line == (if i < 3 then Property.ITEMS[state.item[i]] else nil) and (not line or Property.says[line]), "each has its own words")
		assert(not Property.act(state, { k = "pull", i = i, p = 1 }, t + 9), "once is enough")
		if i == 1 then
			local outcome, part = Property.done(state, Property.secs)
			assert(outcome == "some" and math.abs(part - 1 / 3) < 1e-6, "DONE: paid for what came out")
		end
	end
	assert(Property.done(state, 1) == "found" and Property.done(Property.new(rng), 99) == nil and not Property.cost, "and it never costs a point")
end

return Property
