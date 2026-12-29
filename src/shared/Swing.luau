-- Swing, pure: is the cursor being swung on purpose? Only that slaps (Tools.contact). A swing is one straight, very fast sweep:
-- reaching across the screen peaks at 4-5 screen heights a second, rubbing turns back before it gets anywhere.
local Swing = {}

Swing.FAST = 6.5 -- screen heights a second: anything slower is work, however far it goes
Swing.FAR = 0.6 -- screen heights covered at that speed, in one direction

-- s = a table kept between frames, move = what the cursor did this frame (pixels / screen height),
-- stop = it is busy or it jumped (a tap, alt-tab, a held tool). True while a swing is under way.
function Swing.step(s, move: Vector2, dt: number, stop: boolean): boolean
	if stop or move.Magnitude < Swing.FAST * dt then
		s.path = Vector2.zero
		return false
	end
	s.path = (s.path or Vector2.zero) + move
	return s.path.Magnitude >= Swing.FAR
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
	assert(not Swing.step(s, Vector2.new(0.3, 0), dt, false) and not Swing.step(s, Vector2.new(0.01, 0), dt, false) and not Swing.step(s, Vector2.new(0.4, 0), dt, false), "two jumps of a lagging cursor are not")
	return true
end

return Swing
