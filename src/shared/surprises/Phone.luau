-- Phone call: they answer their phone and keep swinging that side of the head into your way. Smack it out of their hand, or sit it out.
-- Rules only, for the server and every client alike (design/SURPRISES.md; what it should be: design/art/surprises/phonecall/DESIGN.md).
-- Who moves how and when: Shared.PhoneMotion. Its looks and hands: client/surprises/Phone.
local Phone = {
	id = "phone", name = "Phone call",
	ready = true,
	weight = 1, -- how often it is picked, beside the others
	every = 0.3, -- fewest seconds between two moves of one player
	secs = 24, -- the customer's timer stands still at most this long
	bonus = { done = 0.05 }, -- [outcome] = share of the order's price
	cost = { smacked = 1 }, -- [outcome] = points off the score
	props = { "PhoneCall:body", "PhoneCall:lid", "PhoneCall:light" },
	steps = { -- the lesson, for whoever has not met it; empty = done with an empty hand
		{ title = "They took a call!", text = "Click the phone to smack it away!", touch = "Tap the phone to smack it away!", pad = "Left stick to the phone, then RT!", empty = true },
	},
	says = { -- what the customer says as it starts, and at each outcome
		start = { "Hold on, I have to take this.", "It's my mother. HELLO?", "Shh. Important call." },
		smacked = { "Hey! I was on hold!", "My mother heard that!", "I had one minute left!", "Wow. It flies." },
		done = { "No, YOU hang up.", "Sorry about that. Wrong number.", "Mother says hello." },
	},
	FROM = 0.4, -- seconds in: nobody can hit it before it is up...
	TILL = 23.5, -- ...or once they shut it themselves
}

function Phone.new(rng: Random)
	return { smacked = false }
end

-- One move (Shared.Surprises.clean), t seconds in. Changes the state and returns true, or returns false and changes nothing.
function Phone.act(state, a, t: number): boolean
	if a.k ~= "smack" or state.smacked or t < Phone.FROM or t >= Phone.TILL then
		return false
	end
	state.smacked = true
	return true
end

function Phone.done(state, t: number): (string?, number?)
	return if state.smacked then "smacked" elseif t >= Phone.TILL then "done" else nil
end

function Phone.selfTest()
	local state = Phone.new(Random.new(1))
	assert(not Phone.act(state, { k = "smack" }, 0.3) and not Phone.act(state, { k = "smack" }, 23.5) and not Phone.act(state, { k = "done" }, 5), "not yet, too late, not a move")
	assert(Phone.done(state, 23.4) == nil and Phone.done(state, 23.5) == "done" and Phone.TILL < Phone.secs, "sat out")
	assert(Phone.act(state, { k = "smack" }, 5) and Phone.done(state, 5) == "smacked" and not Phone.act(state, { k = "smack" }, 6), "once")
	assert(not Phone.bonus.smacked and Phone.cost.smacked == 1 and not Phone.cost.done, "a point, and nothing for sitting it out")
end

return Phone
