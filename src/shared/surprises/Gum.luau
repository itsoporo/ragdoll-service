-- Gum: a wad is stuck in the hair. Soap it until it is slippery, pull it out by hand, rinse the pink smear off. Scissors only get gummed up.
-- Rules only, for the server and every client alike (design/SURPRISES.md; what it should be: design/art/surprises/gum/DESIGN.md).
-- Its looks and hands: client/surprises/Gum.
local Gum = {
	-- THE SWITCH: true = it comes to customers by itself. false = only from the test keys (pause, TEST, CUSTOMERS, SURPRISES).
	ready = true,
	WORK = { "soap", "pull", "rinse" }, -- the steps, in this order
	SECS = { 2, 4.2, 1.6 }, -- seconds of work each one takes, however fast the hand is. The server keeps to it, too

	id = "gum", name = "Gum",
	weight = 1, -- how often it is picked, beside the others
	every = 0.1, -- fewest seconds between two moves of one player
	secs = 60, -- then it is over ("late": no bonus). The customer's timer stands still until then
	bonus = { clean = 0.2 }, -- [outcome] = share of the order's price
	props = { "GumWad:gum", "GumWad:hair", "GumStrand" },
	lends = { "foam", "rinse" }, -- tools it brings along (client/ToolModels): they are built before it may start
	steps = { -- the lesson, for whoever has not met it; empty = done with an empty hand
		{ title = "Gum!", text = "Hold and rub soap on it!", pad = "Hold RT, rub with the stick!", empty = true },
		{ title = "Slippery!", text = "Hold it and pull it out!", touch = "Hold it and drag it out!", pad = "Left stick to it, hold RT, pull!", empty = true },
		{ title = "Almost!", text = "Hold the water on it!", pad = "Left stick to it, hold RT!", empty = true },
		{ title = "Keep pulling!", text = "Do not let go, it is coming!", empty = true },
		{ title = "Gum!", text = "Hold and rub soap on it!", pad = "Hold RT, rub with the stick!" }, -- 5 and 6: with a bottle of their own in hand
		{ title = "Almost!", text = "Hold the water on it!", pad = "Left stick to it, hold RT!" },
	},
	says = { -- what the customer says as it starts, as the gum comes out, and at each outcome
		start = { "I was saving that for later.", "Is it strawberry? It's strawberry.", "That's not mine. I chew mint." },
		out = { "My scalp waved goodbye.", "Can I have it back?" },
		clean = { "Not one hair lost. Wow.", "Good as new. The gum, I mean." },
		late = { "Fine. It's a hat now." },
	},
	FEET = 3, -- it lets go one at a time, each at its share of the way
	ROOM = 0.08, -- how much of a step may be ahead of the server's clock (messages bunch up). Waiting never earns more than this
}

-- How many feet are off, with this much of it out.
function Gum.off(p: number): number
	return math.floor(p * Gum.FEET + 1e-6)
end

-- side = where it sits, step = which of WORK, p = how much of that is done, over = the outcome; room = how much more may be done at once, as it was at `at`.
function Gum.new(rng: Random)
	return { side = if rng:NextInteger(0, 1) == 0 then -1 else 1, step = 1, p = 0, over = "", room = Gum.ROOM, at = 0 }
end

-- One move (Shared.Surprises.clean), t seconds in: {k = the step it is at, p = how much of it is done, at = the wad, for whoever watches a pull}.
-- Nothing else counts: scissors have no move at all. Changes the state and returns true (and what they say to it), or returns false and changes nothing.
function Gum.act(state, a, t: number): (boolean, string?)
	if state.over ~= "" or a.k ~= Gum.WORK[state.step] or not a.p or a.p <= state.p then
		return false
	end
	local room = math.min(Gum.ROOM, state.room + math.max(t - state.at, 0) / Gum.SECS[state.step])
	if a.p - state.p > room + 1e-6 then -- (one click is never enough, however long the gum has been there)
		return false
	end
	state.room, state.at, state.p = room - (a.p - state.p), t, a.p
	if a.p < 1 then
		return true
	elseif state.step == #Gum.WORK then
		state.over = "clean"
		return true
	end
	state.step, state.p, state.room = state.step + 1, 0, Gum.ROOM
	return true, if state.step == 3 then "out" else nil
end

-- The outcome once it is over, and how much of it was done (0 to 1, nil = all); nil while it goes on.
function Gum.done(state, t: number): (string?, number?)
	if state.over == "" and state.step == 3 and t >= Gum.secs then
		return "clean" -- the gum is out: a bit of pink is not worth an argument
	end
	return if state.over ~= "" then state.over else nil
end

function Gum.selfTest()
	local rng = Random.new(4)
	local sides = {}
	for _ = 1, 30 do
		sides[Gum.new(rng).side] = true
	end
	assert(sides[1] and sides[-1], "either side of the head")

	local state, t = Gum.new(rng), 50
	for step, k in Gum.WORK do
		for _, bad in { { k = k }, { k = k, p = 0 }, { k = k, p = 1 }, { k = k, p = 0.2 }, { k = "snip", p = 0.05 }, { k = "cut" }, { k = "snap", p = 0.05 } } do
			assert(not Gum.act(state, bad, t + 9) and state.p == 0 and state.step == step, "one click never does it, not even after a long wait, and no scissors")
		end
		for other, name in Gum.WORK do
			assert(other == step or not Gum.act(state, { k = name, p = 0.05 }, t), "one after the other: " .. name)
		end
		assert(Gum.done(state, 1) == nil and Gum.done(state, Gum.secs) == (if step == 3 then "clean" else nil), "out of time")
		local from, line = t, nil
		while state.over == "" and state.step == step do -- as greedy as can be
			t += 0.05
			for _, more in { 1, 0.1, 0.05, 0.01 } do
				local ok, says = Gum.act(state, { k = k, p = math.min(state.p + more, 1) }, t)
				line = if ok then says else line
				if state.step ~= step then
					break
				end
			end
			assert(t < 90)
		end
		assert(t - from > Gum.SECS[step] * 0.9, k .. ": nobody is quicker than that: " .. t - from)
		assert(line == (if step == 2 then "out" else nil))
	end
	assert(state.over == "clean" and Gum.done(state, 1) == "clean" and not Gum.act(state, { k = "rinse", p = 1 }, t + 9), "once is enough")
	assert(not Gum.cost and Gum.says.out, "and it never costs a point")
	for outcome in Gum.bonus do
		assert(Gum.says[outcome], "something to say: " .. outcome)
	end
end

return Gum
