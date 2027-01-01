-- Two Phones: who moves how (client/Callers draws it; the rules: Shared.Callers). Pure, so the timing can be tested and rendered offline.
-- Everything is in the camera's own space: x to the right, y up, -z ahead, and measured in the picture at DEPTH: tall and wide = half of it there.
-- i = 1 the left glove, 2 the right one. Times are seconds since the phase began.
--   "ring": both gloves burst up with a ringing phone, the lids flip open one after the other and each shouts its line; then they wait for you.
--   "pick": one goes to your ear, the other over your shoulder. "off": nobody answered, both hang up.
local Motion = {}

local V, ZERO = Vector3.new, Vector3.zero
local RAD = math.pi / 180

Motion.DEPTH = 2.5
Motion.LOW = 0.42 -- from the middle of the fist up to the hinge
Motion.OPEN = { 0.7, 1.6 } -- when each lid flips open
Motion.SAY = 0.8 -- how long its first shout is...
Motion.AGAIN = 3.2 -- ...and how often it says something again
Motion.TAP = 0.45 -- from here on a tap counts
Motion.HURRY = 2 -- the last seconds: both shake harder and harder
-- pick
Motion.SMACK = 0.14 -- it is at your ear
Motion.COMING = 0.28 -- "Coming NOW."
Motion.WIND = 0.5 -- the other glove begins to wind up
Motion.FREE = 0.86 -- and lets go
Motion.CRASH = 1.5 -- somewhere behind you
Motion.SHUT = 1.75 -- the lid at your ear
Motion.DOWN = 1.8 -- and that glove goes, too
-- how long each of them is, and when the chair swings round
Motion.LENGTH = { pick = 2.5, off = 1.3 }
Motion.REVEAL = { pick = 1.95, off = 0.55 }

local function ramp(t: number, from: number, secs: number): number
	return math.clamp((t - from) / secs, 0, 1)
end
local function ease(u: number): number
	return u * u * (3 - 2 * u)
end
local function back(u: number): number -- past the goal and back to it
	return 1 + 2.7 * (u - 1) ^ 3 + 1.7 * (u - 1) ^ 2
end

-- 0 = the mouth shut, 1 = wide open: the lid is the mouth.
function Motion.talk(phase: string, t: number, i: number, role: string?): number
	local since
	if phase == "ring" then
		since = t - Motion.OPEN[i] - 0.1
		if since > Motion.AGAIN / 2 then -- now and then a word more, by turns
			since = (since - (i - 1) * 0.7) % Motion.AGAIN
			since = if since > Motion.SAY * 0.6 then -1 else since
		end
	elseif phase == "pick" then
		since = if role == "ear" then t - Motion.COMING else t - 0.2
		since = if role == "ear" and since > 0.7 then -1 else since
	else
		since = -1
	end
	if since < 0 or phase == "ring" and since > Motion.SAY then
		return 0
	end
	return math.abs(math.sin(since * 17)) * (0.75 + 0.25 * math.sin(since * 41))
end

-- The lid's angle in degrees: -180 = shut, -14 = open.
function Motion.lid(phase: string, t: number, i: number, role: string?): number
	local open = 1
	if phase == "ring" then
		open = back(ramp(t, Motion.OPEN[i], 0.18))
	elseif phase == "off" then
		open = 1 - ramp(t, 0.16 * (i - 1), 0.1)
	elseif role == "ear" then
		open = 1 - ramp(t, Motion.SHUT, 0.1)
	end
	return -180 + 166 * open - 52 * Motion.talk(phase, t, i, role)
end

-- Is the little lamp on?
function Motion.lit(phase: string, t: number, i: number): boolean
	return phase ~= "off" and (phase ~= "ring" or t > Motion.OPEN[i] or t * 9 % 1 < 0.6)
end

-- Where the hinge of phone i is and how the glove that holds it is turned (fingers along its look, its back up), and its pose.
-- left = seconds before both hang up ("ring"). calm = Reduced Motion: no shaking.
function Motion.glove(phase: string, t: number, i: number, role: string?, tall: number, wide: number, calm: boolean?, left: number?): (Vector3, CFrame, string)
	local side = if i == 1 then -1 else 1
	local hold = V(side * math.min(0.52 * wide, 1.75), -0.42 * tall, -Motion.DEPTH)
	local under = V(hold.X * 1.15, -2.1 * tall, -Motion.DEPTH)
	local turn = V(20, 0, 0) -- degrees: pitch, yaw, roll
	local at, pose = hold, "grip_post"
	if phase == "ring" then
		at = under:Lerp(hold, back(ramp(t, 0.1 * (i - 1), 0.28)))
		if not calm then
			local hurry = 1 - math.clamp((left or 99) / Motion.HURRY, 0, 1)
			local shake = if t < Motion.OPEN[i] then 1 else 0.35 * Motion.talk(phase, t, i) + 0.9 * hurry
			at += V(0.035 * math.sin(t * 95 + i), 0.03 * math.sin(t * 83), 0) * shake
			turn += V(0, 0, 9 * math.sin(t * 74 + i * 2)) * shake
			turn += V(0, 0, 3 * math.sin(t * 2.3 + i * 2)) -- (never quite still)
		end
	elseif phase == "off" then
		local u = ramp(t, 0.35, 0.35)
		at = hold:Lerp(under, u * u)
		turn += V(-25, 0, 0) * ease(ramp(t, 0.15, 0.25)) -- both droop
	elseif role == "ear" then
		local ear = V(side * math.min(0.8 * wide, 1.9), -0.16 * tall, -1.75)
		local u = ramp(t, 0, Motion.SMACK)
		at = hold:Lerp(ear, u * u) -- (faster and faster: it is a smack)
		turn = turn:Lerp(V(12, side * 62, side * 8), u)
		if not calm then
			at += V(-side * 0.16 * math.exp(-(t - Motion.SMACK) * 9) * math.sin((t - Motion.SMACK) * 38), 0, 0) * (if t > Motion.SMACK then 1 else 0)
		end
		local down = ramp(t, Motion.DOWN, 0.4)
		at = at:Lerp(V(ear.X, -2.4 * tall, -2), down * down)
	else
		-- a look of horror, a wind-up, and off it goes
		local wind = ease(ramp(t, Motion.WIND, 0.24))
		local flick = ramp(t, Motion.FREE - 0.05, 0.14)
		at = hold:Lerp(V(side * 0.42 * wide, 0.02 * tall, -2.9), wind):Lerp(V(side * math.min(0.72 * wide, 1.9), 0.62 * tall, -1.6), flick)
		turn = turn:Lerp(V(-22, 0, side * -14), wind):Lerp(V(95, side * -20, side * -25), flick)
		if not calm and wind == 0 then
			at += V(0.03 * math.sin(t * 90), 0, 0)
		end
		pose = if t >= Motion.FREE then "rest_open" else pose
		local down = ramp(t, Motion.FREE + 0.35, 0.45)
		at = at:Lerp(V(side * wide, -2.4 * tall, -2), down * down)
	end
	return at, CFrame.Angles(turn.X * RAD, 0, 0) * CFrame.Angles(0, turn.Y * RAD, 0) * CFrame.Angles(0, 0, turn.Z * RAD), pose
end

-- Where the phone is in the fist of glove h (client/Hands passes itself in), wherever that flops: upright and facing you when the hand
-- is as `glove` wants it. The fist is round its lower half.
local UPRIGHT = CFrame.Angles(-20 * RAD, math.pi, 0)
function Motion.hold(h, Hands, as: CFrame?): CFrame -- as = something else in it (client/Sandwich), from the middle of the fist
	Hands.workOffset(h, "Grip") -- (the bones of this pose, if nobody asked before)
	local a = h.rig.attach.Grip
	local rest = h.rig.fk.grip_post and h.rig.fk.grip_post[a.bone] or h.rig.fk[h.pose][a.bone]
	return Hands.gripCFrame(h) * rest.Rotation:Inverse() * UPRIGHT * (as or CFrame.new(0, Motion.LOW, 0))
end

-- The phone that was let go at `from` (its hinge), u seconds ago: past your head on that side, big and turning over. Nil: it is behind you.
function Motion.flight(u: number, i: number, from: CFrame, calm: boolean?): CFrame?
	local side, secs = if i == 1 then -1 else 1, 0.42
	if u > secs then
		return nil
	end
	local k = u / secs
	local past = V(side * 1.05, 0.5, 0.3)
	local p = from.Position:Lerp(past, k) + V(0, 0.9 * k * (1 - k), 0)
	return CFrame.new(p) * from.Rotation * (if calm then CFrame.identity else CFrame.Angles(k * 7, 0, k * 2 * side))
end

function Motion.selfTest()
	for _, size in { { 1.75, 3.1 }, { 1.75, 2.35 }, { 1.2, 2.6 } } do -- 16:9, 4:3, a wide phone
		local tall, wide = size[1], size[2]
		for i = 1, 2 do
			local side = if i == 1 then -1 else 1
			local was
			for n = 0, 60 * 8 do
				local t = n / 60
				local at, rot, pose = Motion.glove("ring", t, i, nil, tall, wide, false, 8 - t)
				assert(at.X * side > 0 and rot == rot and pose == "grip_post", "each on its own side")
				if t > 0.5 then
					assert(math.abs(at.X) < wide * 0.7 and math.abs(at.Y) < tall * 0.7 and at.Z < -1.5, "in the picture")
				end
				assert(not was or (at - was).Magnitude < 0.9, "no jumps")
				was = at
				local lid = Motion.lid("ring", t, i)
				assert(lid >= -181 and lid <= 15, "the lid: " .. lid)
			end
			for _, role in { "ear", "throw" } do
				local a = Motion.glove("ring", 3, i, nil, tall, wide, true, 5)
				local b = Motion.glove("pick", 0, i, role, tall, wide, true)
				assert((a - b).Magnitude < 1e-3, "it goes on from where it was")
				local low = Motion.glove("pick", Motion.LENGTH.pick, i, role, tall, wide, true)
				assert(low.Y < -1.5 * tall, "and out of the picture")
			end
			local low = Motion.glove("off", Motion.LENGTH.off, i, nil, tall, wide, true)
			assert(low.Y < -1.5 * tall)
			local from = CFrame.new((Motion.glove("pick", Motion.FREE, i, "throw", tall, wide, true)))
			assert((Motion.flight(0, i, from) :: CFrame).Position == from.Position and Motion.flight(0.3, i, from) and not Motion.flight(1, i, from))
			assert((Motion.flight(0.41, i, from) :: CFrame).Position.Z > -0.1, "past the eye")
		end
	end
	assert(Motion.lid("ring", 0, 1) < -179 and math.abs(Motion.lid("ring", 1.55, 1) + 14) < 60 and Motion.lid("pick", 2.4, 1, "ear") < -179 and Motion.lid("off", 1, 2) < -179)
	assert(Motion.OPEN[1] < Motion.OPEN[2] and Motion.SMACK < Motion.COMING and Motion.COMING < Motion.WIND and Motion.WIND < Motion.FREE and Motion.FREE < Motion.CRASH and Motion.CRASH < Motion.REVEAL.pick, "in this order")
	assert(Motion.glove("ring", 1, 1, nil, 1.75, 3.1, true, 5) == Motion.glove("ring", 1.3, 1, nil, 1.75, 3.1, true, 5), "Reduced Motion: still")
end

return Motion
