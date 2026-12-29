-- One fast, straight stroke. HandInput additionally checks where it started, what the hand
-- was doing and whether the stroke really intersected the customer.
local Swing = {}

Swing.FAST = 4.2 -- peak screen heights per second, not a minimum on every frame
Swing.FAR = 0.365 -- clear a full side-to-side rub (0.18 either side of the middle)
local WINDOW = 0.15

function Swing.reset(s)
	s.path, s.length, s.time, s.samples, s.peak, s.pause = Vector2.zero, 0, 0, 0, 0, 0
end

-- s = a table kept between frames, move = what the cursor did this frame (pixels / screen height),
-- stop = it is busy or it jumped (a tap, alt-tab, a held tool). True while a swing is under way.
function Swing.step(s, move: Vector2, dt: number, stop: boolean): boolean
	if stop or dt <= 0 or dt > 0.06 then
		Swing.reset(s)
		return false
	end
	local distance = move.Magnitude
	if not s.path or s.path:Dot(move) < 0 then
		Swing.reset(s)
	end
	s.pause = if distance < dt then s.pause + dt else 0
	if s.pause > 0 and (s.samples == 0 or s.pause > 0.025 or (s.samples == 1 and s.peak > 12)) then
		Swing.reset(s)
		return false
	end
	s.path += move
	s.length += distance
	s.time += dt
	s.peak = math.max(s.peak, distance / dt)
	if distance >= 1.5 * dt then
		s.samples += 1
	end
	local net = s.path.Magnitude
	return s.time <= WINDOW and s.samples >= 2 and net >= Swing.FAR and s.peak >= Swing.FAST
		and net >= 3.2 * s.time and net >= s.length * 0.93
end

function Swing.selfTest()
	local dt = 1 / 60
	-- the cursor follows f(seconds) -> Vector2 in screen heights
	local function run(seconds: number, f: (number) -> Vector2, stop: boolean?): boolean
		local s, last, hit = {}, f(0), false
		for i = 1, math.floor(seconds / dt) do
			local at = f(i * dt)
			hit = Swing.step(s, at - last, dt, stop == true) or hit
			last = at
		end
		return hit
	end
	local function reach(far: number, seconds: number) -- a hand's own way of going somewhere: slow, fast, slow
		return function(t: number): Vector2
			local a = math.clamp(t / seconds, 0, 1)
			return Vector2.new(far * a * a * a * (10 - 15 * a + 6 * a * a), 0)
		end
	end
	assert(run(0.2, reach(1.2, 0.12)), "a flick across the face is a slap")
	assert(not run(0.2, reach(1.2, 0.12), true), "not with a tool in the hand")
	assert(not run(1, reach(1.6, 0.6)), "reaching from the ticket to the tools is not")
	for _, hz in { 2, 4, 6 } do
		assert(not run(2, function(t)
			return Vector2.new(0.18 * math.sin(t * hz * 2 * math.pi), 0)
		end), "rubbing at " .. hz .. " Hz is not")
	end
	local s = {}
	assert(not Swing.step(s, Vector2.new(0.6, 0), dt, false), "a single jump is not a swing")
	assert(not Swing.step(s, Vector2.zero, 0.1, false) and not Swing.step(s, Vector2.new(0.4, 0), dt, false), "two jumps of a lagging cursor are not")
	Swing.reset(s)
	assert(not Swing.step(s, Vector2.new(0.3, 0), dt, false) and not Swing.step(s, Vector2.new(0.01, 0), dt, false) and not Swing.step(s, Vector2.new(0.4, 0), dt, false), "two jumps around a stutter are not")
	return true
end

return Swing
