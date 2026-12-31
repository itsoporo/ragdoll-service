-- The customer's timer (pure, server and client): three zones that decide the tip. Nobody ever walks out: whatever the timer says, they
-- stay until the bell and pay for the work. `left` = the part of the timer still there, 1 (just sat down) .. 0 (empty).
local Patience = {}

Patience.CLOCK = 1.5 -- the whole timer, in order.patience
Patience.THIRSTY = 2.5 -- how much faster it runs while they are thirsty
Patience.GREEN, Patience.YELLOW = 0.5, 0.2 -- each zone ends here, and the next one starts
Patience.TIP = { green = 1, yellow = 0.5, red = 0 } -- share of the tip
Patience.LABEL = { green = "FULL TIP", yellow = "HALF TIP", red = "NO TIP, STILL PAYS" }

-- waited = seconds since they sat down (the server counts them faster while they are thirsty)
function Patience.left(waited: number, patience: number): number
	return math.clamp(1 - waited / (Patience.CLOCK * patience), 0, 1)
end

function Patience.waited(left: number, patience: number): number
	return (1 - left) * Patience.CLOCK * patience
end

function Patience.zone(left: number): string
	return if left >= Patience.GREEN then "green" elseif left >= Patience.YELLOW then "yellow" else "red"
end

-- Real seconds until the next zone; nil in the red, where there is nothing more to lose but the speed score.
function Patience.untilNext(left: number, patience: number, thirsty: boolean?): number?
	local zone = Patience.zone(left)
	return if zone == "red" then nil else (left - (if zone == "green" then Patience.GREEN else Patience.YELLOW)) * Patience.CLOCK * patience / (if thirsty then Patience.THIRSTY else 1)
end

-- The speed score, 0..100: full marks all through the green, then down to nothing at an empty timer.
function Patience.score(left: number): number
	return 100 * math.min(1, left / Patience.GREEN)
end

function Patience.selfTest()
	assert(Patience.left(0, 100) == 1 and Patience.left(75, 100) == 0.5 and Patience.left(1e6, 100) == 0, "the timer runs down and stops at empty")
	assert(math.abs(Patience.waited(Patience.left(60, 80), 80) - 60) < 1e-9, "there and back")
	assert(Patience.zone(1) == "green" and Patience.zone(0.5) == "green" and Patience.zone(0.49) == "yellow" and Patience.zone(0.19) == "red" and Patience.zone(0) == "red")
	assert(math.abs(Patience.untilNext(1, 100) - 75) < 1e-9 and math.abs(Patience.untilNext(0.4, 100) - 30) < 1e-9 and Patience.untilNext(0.1, 100) == nil, "the countdown on the ticket")
	assert(math.abs(Patience.untilNext(1, 100, true) - 30) < 1e-9, "thirsty: the seconds really left")
	assert(Patience.score(0.5) == 100 and Patience.score(0.25) == 50 and Patience.score(0) == 0, "the green zone costs nothing at all")
end

return Patience
