-- Lost property: ONE thing is stuck in the hair: a TV remote, half a sandwich or a tiny shoe, in turn, and each time somewhere else on the head.
-- Hold it and pull until it pops out. Scissors only clink on it.
-- Rules only, for the server and every client alike (design/SURPRISES.md; what it should be: design/art/surprises/lostproperty/DESIGN.md).
-- Its looks and hands: client/surprises/Property.
local Property = {
	-- THE SWITCH: true = it comes to customers by itself. false = only from the test keys (pause, TEST, CUSTOMERS, SURPRISES).
	ready = true,
	SECS = 2.2, -- seconds of holding and pulling it takes, however fast the hand is. The server keeps to it, too

	id = "property", name = "Lost property",
	weight = 1, -- how often it is picked, beside the others
	sits = true, -- they come in with it in their hair, and keep it until somebody pulls it out or DONE
	every = 0.1, -- fewest seconds between two moves of one player
	secs = 60, -- the most it may hold the customer's timer in all: that only waits while somebody pulls. It is never too late
	bonus = { remote = 0.2, sandwich = 0.2, shoe = 0.2 }, -- [outcome = what came out] = share of the order's price
	props = { "LostProperty:remote", "LostProperty:sandwich", "LostProperty:shoe", "GumStrand" }, -- (the strand is the hair that holds on)
	steps = { -- the lesson, for whoever has not met it; empty = done with an empty hand
		{ title = "Something is in there!", text = "Hold it and pull it out!", touch = "Hold it and drag it out!", pad = "Left stick to it, hold RT, pull!", empty = true },
		{ title = "Keep pulling!", text = "Do not let go, it is coming!", empty = true },
		{ title = "Walk round them!", text = "Press A or D!", touch = "Push the stick!", pad = "Move the right stick!", keys = { "A", "D" }, walk = true }, -- (it is on the far side)
	},
	says = { -- what the customer says once they sit, and as it comes out
		start = { "Careful, I store things in there.", "Is something stuck in my hair?" },
		remote = { "My remote! I looked everywhere!", "So that's why the TV was on.", "Any loose change in there?" },
		sandwich = { "Oh good, lunch.", "I was gonna eat that later!", "Keep the rest. For next time." },
		shoe = { "That is not my size.", "Where's the other one?", "My head feels so light!" },
	},
	ITEMS = { "remote", "sandwich", "shoe" },
	-- Where on the head, in turn (the way out of it; they look toward -Z). Not a multiple of the items, so each thing gets round to every place.
	PLACES = {
		Vector3.new(0.3, 0.9, -0.3).Unit, -- the front: the first one of a salon teaches the pull
		Vector3.new(0.12, 0.6, 0.8).Unit, -- the back
		Vector3.new(-0.85, 0.55, 0).Unit, -- a side
		Vector3.new(0.6, 0.55, 0.6).Unit, -- the back, off to the other side
		Vector3.new(-0.3, 0.92, -0.2).Unit, -- the top
		Vector3.new(-0.6, 0.55, 0.6).Unit,
		Vector3.new(0.85, 0.55, 0).Unit,
	},
	ROOM = 0.15, -- how much of the way a pull may be ahead of the server's clock (messages bunch up). Waiting never earns more than this
}

-- turn = how many this salon has had, with this one (server/Surprises counts, saved with the slot).
-- item = which of ITEMS, place = which of PLACES, p = how far out it is; room = how much more may come out at once, as it was at `at`.
function Property.new(rng: Random, turn: number?)
	local n = (turn or rng:NextInteger(1, #Property.ITEMS * #Property.PLACES)) - 1
	return { item = n % #Property.ITEMS + 1, place = n % #Property.PLACES + 1, p = 0, room = Property.ROOM, at = 0 }
end

-- One move (Shared.Surprises.clean), t seconds in: pull {p, at = the way it leans, for whoever watches}. Nothing else moves it: scissors have
-- no move at all. Changes the state and returns true, or returns false and changes nothing.
function Property.act(state, a, t: number): boolean
	local p, was = a.p, state.p
	if a.k ~= "pull" or not p or p <= was then
		return false
	end
	local room = math.min(Property.ROOM, state.room + math.max(t - state.at, 0) / Property.SECS)
	if p - was > room + 1e-6 then -- (one click is never enough, however long it has been there)
		return false
	end
	state.room, state.at, state.p = room - (p - was), t, p
	return true
end

-- The outcome once it is over: what came out. Nil while it goes on.
function Property.done(state, t: number): string?
	return if state.p >= 1 then Property.ITEMS[state.item] elseif t >= Property.secs then "late" else nil
end

function Property.selfTest()
	local rng, seen, places = Random.new(4), {}, {}
	local before
	for turn = 1, #Property.ITEMS * #Property.PLACES do
		local state = Property.new(rng, turn)
		local id = Property.ITEMS[state.item]
		assert(not before or before.item ~= state.item and before.place ~= state.place, "never the same twice running")
		seen[id .. state.place], places[state.place], before = true, true, state
		if turn % #Property.ITEMS == 0 then
			local n = 0
			for _ in seen do
				n += 1
			end
			assert(n == turn, "all of them in turn, each somewhere new")
		end
		assert(Property.says[id] and Property.bonus[id] == 0.2, "each has its own words, and all pay the same")
	end
	assert(#places == #Property.PLACES and Property.new(rng).p == 0)

	local state = Property.new(rng, 1)
	for _, bad in { { k = "pull", p = 1 }, { k = "pull", p = 0.2 }, { k = "pull" }, { k = "pull", p = 0 }, { k = "snip", p = 0.1 }, { k = "cut" }, { k = "done" } } do
		assert(not Property.act(state, bad, 50) and state.p == 0, "one click never does it, and no scissors")
	end
	local t = 50
	while state.p < 1 do -- as greedy as can be
		assert(Property.done(state, 1) == nil and Property.done(state, Property.secs) == "late", "half way out pays nothing")
		t += 0.05
		for _, more in { 1, 0.15, 0.05, 0.01 } do
			Property.act(state, { k = "pull", p = math.min(1, state.p + more) }, t)
		end
		assert(t < 60)
	end
	assert(t - 50 > Property.SECS * 0.8, "nobody is quicker than the hair: " .. t - 50)
	assert(not Property.act(state, { k = "pull", p = 1 }, t + 9), "once is enough")
	assert(Property.done(state, 1) == "remote" and not Property.cost, "and it never costs a point")
end

return Property
