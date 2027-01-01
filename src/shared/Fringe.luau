-- Fringe, who sells from the supply truck: leaning on the counter in a bowling shirt, a heap of curls on the head, cheek on a fist, very pleased with the other hand.
-- Numbers only, in truck space (Shared.meshes.SupplyTruck: x right, y up, z to the customer; the counter's top is y 5): the key
-- poses, the loop between them and what a purchase does to it. client/Truck draws it, tools/blender/render_truck_ride.py draws the
-- same, design/art/truck/fringe_sheet.py drew it before there was a mesh. Pieces: Shared.meshes.FringeData.
-- "A" is the hand being admired (Fringe's right, left on the screen), "P" the one that props up the head.
local Fringe = {}

local V, CF = Vector3.new, CFrame.new

local BIG = 1.14 -- the head and what is on it, over the size FringeData was made at
local CYCLE, TIMES = 5, 3 -- seconds of one go at an idle, and how many goes before the other one (fewer looked fidgety)
Fringe.LOOP = 2 * CYCLE * TIMES -- the glove admired, then fingers drummed on the counter
Fringe.TAP = Fringe.LOOP / 2
Fringe.DOWN = { head = 4.6, torso = 2.5, arm = 3.2 } -- studs lower while hidden: under the counter, but not out through the floor
Fringe.BACK = 2.1 -- studs farther in while hidden: the counter is in the way
Fringe.EYE = 0.22 -- radius (FringeData's eyes were made at 0.25)
-- [piece] = its size over the mesh's; client/Truck and the offline renders draw by it.
Fringe.SIZE = { hair = 0.75 * BIG, head = BIG, smirk = BIG, browL = BIG, browR = BIG }
for _, name in { "eyeL", "eyeR", "pupilL", "pupilR", "lidL", "lidR" } do
	Fringe.SIZE[name] = Fringe.EYE / 0.25
end

local HEAD = V(1.9, 7.4, 4.75)
local CHEST, LEAN = V(1.87, 5.75, 4.1), 0.45 -- over the counter's edge, or the goods hide the shirt
local SHOULDER = { A = V(1, 6.25, 4.42), P = V(2.74, 6.25, 4.42) }
local ELBOW = { A = V(0.74, 5.19, 5.2), P = V(3, 5.19, 5.3) } -- on the counter

-- Fingers, degrees: { first, second, last joint } about X, and how far they spread (Index out, Ring the other way).
local function fingers(index, middle, ring, spread: number, thumb): { [string]: Vector3 }
	local out = {}
	for name, f in { Index = index, Middle = middle, Ring = ring } do
		for i = 1, 3 do
			out[name .. i] = V(f[i], if i > 1 or name == "Middle" then 0 elseif name == "Index" then spread else -spread, 0)
		end
	end
	for i = 1, 3 do
		out["Thumb" .. i] = thumb[i]
	end
	return out
end
local LOOSE = fingers({ -24, -34, -20 }, { -32, -40, -24 }, { -40, -46, -26 }, 6, { V(0, 4, 8), V(0, 0, 10), V(0, 0, 8) })
local SPLAY = fingers({ 6, 4, 2 }, { 10, 4, 2 }, { 2, 2, 0 }, 15, { V(0, 24, -8), V(0, 8, 0), V(0, 4, 0) })
local RUB = fingers({ -12, -23, -18 }, { -46, -48, -26 }, { -52, -54, -28 }, 4, { V(0, 4, 8), V(0, 0, 10), V(0, 0, 6) })
local ARCH = fingers({ -22, -28, -16 }, { -18, -27, -18 }, { -24, -28, -18 }, 5, { V(0, 14, 0), V(0, 6, 0), V(0, 3, 0) })
local FIST = fingers({ -72, -82, -46 }, { -76, -86, -48 }, { -80, -90, -50 }, 0, { V(0, -26, 40), V(0, -18, 30), V(0, -8, 20) })
local THUMB_UP = fingers({ -80, -92, -55 }, { -82, -94, -56 }, { -84, -96, -58 }, 0, { V(0, 38, -18), V(0, 12, -4), V(0, 6, 0) })

-- Where a hand is: the wrist, where the fingers point, where the thumb is.
local function hand(at: Vector3, along: Vector3, thumb: Vector3, left: boolean?): CFrame
	local back = -along.Unit
	local right = if left then thumb else -thumb
	right = (right - back * right:Dot(back)).Unit
	return CFrame.fromMatrix(at, right, back:Cross(right), back)
end

-- head = { pitch (down), yaw (to the right, from where the customer stands), roll (over to the left) }; lid 0 open .. 1 shut, left and right on the screen; brow = studs up.
-- look = how much the eyes go to the hand, to the customer, to what was picked.
-- Palm down, with the thumb pointing inwards. Slide the elbow back as the glove lands.
local REST = hand(V(1.13, 5.36, 4.98), V(0.20, 0, 1), V(1, 0, -0.20))
local LAID = V(0.51, 5.19, 4.45)
local KEYS = {
	admire = { head = V(0.1, -0.3, -0.2), shift = V(0, 0, 0), a = hand(V(0.72, 6.15, 5.5), V(0.12, 0.96, 0.08), V(-0.82, 0.18, -0.47)), fingers = LOOSE,
		lid = { 0.52, 0.56 }, brow = { 0.02, 0.05 }, look = V(1, 0, 0) },
	turn = { head = V(0.04, -0.22, -0.27), shift = V(0.04, 0, -0.04), a = hand(V(0.74, 6.2, 5.5), V(-0.2, 0.95, 0.16), V(-0.6, 0, -0.8)), fingers = SPLAY,
		lid = { 0.42, 0.5 }, brow = { 0.12, 0.02 }, look = V(1, 0, 0) },
	buff = { head = V(0.06, 0.06, -0.12), shift = V(-0.04, -0.02, 0.04), a = hand(V(1.22, 6.1, 5.53), V(0.83, 0.55, -0.24), V(-0.52, 0.82, 0.1)), fingers = RUB,
		lid = { 0.58, 0.62 }, brow = { 0.1, 0.1 }, look = V(0.25, 0.75, 0) },
	far = { head = V(-0.14, -0.34, -0.26), shift = V(0.1, 0.06, -0.2), a = hand(V(0.7, 6.15, 6), V(-0.12, 0.95, 0.28), V(-0.58, 0.05, -0.81)), fingers = SPLAY,
		lid = { 0.62, 0.62 }, brow = { 0.16, 0.14 }, look = V(1, 0, 0) },
	glance = { head = V(0.02, -0.1, -0.24), shift = V(0, 0.02, 0.05), a = hand(V(0.72, 6.12, 5.55), V(-0.05, 0.96, 0.16), V(-0.7, 0.1, -0.6)), fingers = LOOSE,
		lid = { 0.52, 0.36 }, brow = { 0, 0.24 }, look = V(0, 1, 0) },
	drum = { head = V(0.14, 0.03, -0.27), shift = V(0, -0.06, 0), a = REST, e = LAID, fingers = ARCH,
		lid = { 0.57, 0.6 }, brow = { 0, 0.05 }, look = V(0.8, 0.2, 0) },
	wait = { head = V(0, -0.12, -0.22), shift = V(0, -0.03, 0.05), a = REST, e = LAID, fingers = ARCH,
		lid = { 0.52, 0.36 }, brow = { 0, 0.22 }, look = V(0, 1, 0) },
	-- something was picked: only the eyes and a brow bother
	look = { head = V(0.06, -0.32, -0.16), shift = V(0, 0, 0.04), a = hand(V(0.72, 6.1, 5.55), V(0, 0.96, 0.16), V(-0.75, 0.1, -0.55)), fingers = LOOSE,
		lid = { 0.3, 0.42 }, brow = { 0.24, 0.04 }, look = V(0, 0, 1) },
	-- sold: a thumb up and a wink
	sold = { head = V(0, -0.2, -0.3), shift = V(0, 0.04, 0.1), a = hand(V(0.72, 6.25, 5.6), V(0.5, 0.05, 0.85), V(0, 1, 0)), fingers = THUMB_UP,
		lid = { 1, 0.34 }, brow = { -0.05, 0.14 }, look = V(0, 1, 0) },
}
Fringe.KEYS = KEYS
Fringe.MOODS = { look = 1.1, sold = 1.8, glance = 2 } -- seconds, with the way there and back
local THERE, BACK_AGAIN = 0.18, 0.45 -- seconds of those
local OVER = { "glance", "look", "sold" } -- the later ones win

-- The loop: from `at` on, `take` seconds to get to that key; then it is held. arc = studs the hand swings out on the way.
local ADMIRE = {
	{ at = 0, key = "admire", take = 0.52, arc = 0.09 },
	{ at = 1.34, key = "turn", take = 0.42, arc = 0.09 },
	{ at = 2.24, key = "buff", take = 0.42, arc = 0.13 },
	{ at = 3.78, key = "far", take = 0.5, arc = 0.1 },
}
local DRUM = {
	{ at = 0, key = "drum", take = 0.52, arc = 0.09 },
	{ at = 1.97, key = "wait", take = 0.4, arc = 0 },
	{ at = 3.55, key = "drum", take = 0.4, arc = 0 },
}
local BEATS, TAPS = {}, {}
for first, goes in { [0] = ADMIRE, [Fringe.TAP] = DRUM } do
	for n = 0, TIMES - 1 do
		for _, beat in goes do
			table.insert(BEATS, { at = first + n * CYCLE + beat.at, key = beat.key, take = beat.take, arc = beat.arc })
		end
	end
end
table.sort(BEATS, function(x, y)
	return x.at < y.at
end)
Fringe.BEATS = BEATS
-- The original shopkeeper has three gloved fingers and a thumb. Roll from the ring finger to the index.
for n = 0, TIMES - 1 do
	local first = Fringe.TAP + n * CYCLE
	for _, at in { 0.83, 1.53, 2.28, 3.52, 4.27 } do
		for i, name in { "Ring", "Middle", "Index" } do
			table.insert(TAPS, { first + at + (i - 1) * 0.12, name })
		end
	end
	table.insert(TAPS, { first + 2.95, "Index" })
end
Fringe.TAPS = TAPS

local function ease(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function mix(a, b, eyes: number, head: number, arm: number, tips: number)
	local out = {
		head = a.head:Lerp(b.head, head), shift = a.shift:Lerp(b.shift, head), a = a.a:Lerp(b.a, arm), e = (a.e or ELBOW.A):Lerp(b.e or ELBOW.A, arm), look = a.look:Lerp(b.look, eyes), fingers = {},
		lid = { a.lid[1] + (b.lid[1] - a.lid[1]) * eyes, a.lid[2] + (b.lid[2] - a.lid[2]) * eyes },
		brow = { a.brow[1] + (b.brow[1] - a.brow[1]) * eyes, a.brow[2] + (b.brow[2] - a.brow[2]) * eyes },
	}
	for bone, angle in b.fingers do
		out.fingers[bone] = a.fingers[bone]:Lerp(angle, tips)
	end
	return out
end

local FINGER = { Index = 0, Middle = 0.9, Ring = 1.8 }

-- A mood asked for again while it is still on: the seconds it should go on from, without a jump.
function Fringe.again(mood: string, since: number?): number
	if not since or since >= Fringe.MOODS[mood] then
		return 0
	end
	return math.min(since, THERE, THERE * (Fringe.MOODS[mood] - since) / BACK_AGAIN)
end

-- What Fringe is doing `t` seconds into the evening. moods = { [a key of MOODS] = seconds since it began }.
function Fringe.state(t: number, moods: { [string]: number }?)
	local clock = t % Fringe.LOOP
	local n = #BEATS
	while BEATS[n].at > clock do
		n -= 1
	end
	local beat, before = BEATS[n], BEATS[(n - 2) % #BEATS + 1]
	local s = (clock - beat.at) / beat.take
	-- the eyes are there first, then the head, the hand, and last the finger tips
	local arm = ease(s)
	local state = mix(KEYS[before.key], KEYS[beat.key], ease(s * 2), ease(s * 1.15), arm, ease(s * 0.8 - 0.05))
	state.a += V(-0.4, 0.3, 1) * (beat.arc * math.sin(math.pi * arm))
	if beat.key == "buff" then -- index pad faces the chin. The thumb stays above the fingers.
		local rub = math.clamp((clock - beat.at - beat.take) / 1.1, 0, 1)
		state.a += V(0.02, 0.075, 0.01) * math.sin(rub * math.pi * 6)
	end
	local drumming = KEYS[beat.key].fingers == ARCH
	local onTable = (if KEYS[before.key].fingers == ARCH then 1 - arm else 0) + (if drumming then arm else 0)
	for name, phase in FINGER do
		state.fingers[name .. 1] += V(math.sin(t * 2.3 + phase) * 5 * (1 - onTable), 0, 0)
	end
	for _, tap in TAPS do
		local left = tap[1] - clock
		if left > 0 and left < 0.26 then
			local lift = if left > 0.07 then ease((0.26 - left) / 0.19) else ease(left / 0.07)
			state.fingers[tap[2] .. 1] += V(37 * lift, 0, 0)
			state.fingers[tap[2] .. 2] += V(9 * lift, 0, 0)
		end
	end
	for _, mood in OVER do
		local since, long = moods and moods[mood], Fringe.MOODS[mood]
		if since and since < long then
			local w = math.min(ease(since / THERE), ease((long - since) / BACK_AGAIN))
			local gesture = if mood == "sold" then w else 0
			state = mix(state, KEYS[mood], w, w, gesture, gesture)
		end
	end
	return state
end

-- Every piece's place. up = Pose.seller, eye = the customer's eye, thing = what was picked; both in truck space. blink 0..1.
-- { [piece] = CFrame }, sleeves and forearms reach from the middle `size` (length) both ways along Z.
function Fringe.pieces(state, up: number, eye: Vector3, thing: Vector3?, blink: number, breath: number)
	local out, long = {}, {}
	local rise, lean = math.clamp(up / 0.6, 0, 1), math.max(0, (up - 0.6) / 0.4)
	lean = math.min(lean, 1) + math.max(0, lean - 1) * 0.3
	local at = HEAD + state.shift + V(0, (BIG - 1) / 2 + breath * 0.04, 0) -- (grown from the neck up)
	local h = state.head
	local head = CF(at) * CFrame.Angles(0, h.Y - 0.15, 0) * CFrame.Angles(h.X, 0, 0) * CFrame.Angles(0, 0, h.Z)
	out.hair, out.head = head * CFrame.Angles(0, math.pi, 0), head
	out.torso = CF(CHEST + state.shift * 0.4 + V(0, breath * 0.03, 0)) * CFrame.Angles(LEAN, 0, h.Z * 0.25)
	out.smirk = head * CF(V(0.05, -0.36, 0.6) * BIG)
	local palm = state.a * V(0, 0, -0.7)
	local total = state.look.X + state.look.Y + state.look.Z
	local want = (palm * state.look.X + eye * state.look.Y + (thing or eye) * state.look.Z) / total
	for i, side in { "L", "R" } do
		local s = i * 2 - 3
		local ball = head * CF(V(s * 0.26, 0.13, 0.5) * BIG)
		local way = ball:PointToObjectSpace(want).Unit
		out["eye" .. side] = ball
		out["pupil" .. side] = ball * CFrame.lookAt(Vector3.zero, -V(math.clamp(way.X, -0.6, 0.6), math.clamp(way.Y, -0.62, 0.5), 0.75)) * CF(0, 0, Fringe.EYE * 0.86)
		local shut = math.max(state.lid[i], blink)
		out["lid" .. side] = ball * CFrame.Angles(0, 0, s * -0.12) * CFrame.Angles(math.rad(-58 + 128 * shut), 0, 0)
		out["brow" .. side] = head * CF(V(s * 0.28, 0.43 + state.brow[i] * 0.6, 0.71) * BIG) * CFrame.Angles(-0.2, 0, s * (0.12 - state.brow[i] * 0.5))
	end
	out.handA = state.a
	-- the fist goes where the cheek is
	local prop = hand(V(2.7, 6.16, 5.2) + state.shift * 0.7 + V(0, breath * 0.03, 0), V(-0.32, 0.9, -0.12), V(-0.3, 0, 1), true)
	out.handP = prop
	for name, wrist in { A = state.a, P = prop } do
		local elbow = if name == "A" then state.e else ELBOW.P
		local far = (wrist.Position - elbow).Magnitude
		if name == "A" and far > 1.3 then -- it leaves the counter only when the hand goes far
			elbow = elbow:Lerp(wrist.Position, 1 - 1.3 / far)
		end
		local from, to = SHOULDER[name], wrist * V(0, 0, 0.24)
		out["sleeve" .. name], long["sleeve" .. name] = CFrame.lookAt((from + elbow) / 2, elbow), (elbow - from).Magnitude
		out["fore" .. name], long["fore" .. name] = CFrame.lookAt((elbow + to) / 2, to), (to - elbow).Magnitude
	end
	for name, cf in out do
		local part = if name == "torso" then "torso" elseif long[name] or string.find(name, "^hand") then "arm" else "head"
		out[name] = cf + V(0, -Fringe.DOWN[part] * (1 - rise), -Fringe.BACK * (1 - lean))
	end
	return out, long
end

Fringe.FIST = FIST -- the fingers of hand P

function Fringe.selfTest(): boolean
	local Ride = require(script.Parent:WaitForChild("TruckRide"))
	local mesh = require(script.Parent:WaitForChild("meshes"):WaitForChild("SupplyTruck"))
	local stop, top = Ride.stop(mesh), mesh.slots[1][2]
	local eye = V(-stop.X, 7, -22.4 - stop.Z)
	local ways: { { mood: string?, long: number } } = { { long = Fringe.LOOP * 2 } }
	for mood, long in Fringe.MOODS do
		table.insert(ways, { mood = mood, long = long + 0.1 })
	end
	for _, way in ways do
		local last = nil
		for i = 0, math.ceil(way.long * 60) do
			local t = i / 60
			local state = Fringe.state(if way.mood then 1 else t, if way.mood then { [way.mood] = t } else nil)
			local p, long = Fringe.pieces(state, 1, eye, V(-4, 6, 5), 0, 0)
			local wrist = p.handA.Position
			assert(not last or (wrist - last).Magnitude < 0.15, "the hand jumps at " .. t)
			last = wrist
			assert(wrist.Y > top + 0.28, "the hand is in the counter at " .. t)
			for name, length in long do
				assert(length > 0.4 and length < 2.4, name .. " is " .. length .. " long at " .. t)
			end
			-- nothing of Fringe in front of the last thing on the counter, or behind it
			for _, aspect in { 16 / 9, 19.5 / 9, 4 / 3 } do
				local from, look = Ride.camera("short", 2, aspect, 1366)
				local view = CFrame.lookAt(from, look)
				local function across(at: Vector3): number
					local q = view:PointToObjectSpace(stop + at)
					return q.X / -q.Z
				end
				local slot = mesh.slots[#mesh.slots]
				local edge = across(V(slot[1] + 0.8, slot[2], slot[3] + 0.6))
				local mid = p.handA * V(0, 0, -0.45)
				assert(across(mid - V(0.4, 0, 0)) > edge, string.format("the hand covers the goods at %.2f (%s)", t, way.mood or "idle"))
				assert(across(p.eyeL.Position - V(0.3, 0, 0)) > edge, "the goods cover the face at " .. t)
				assert(across(p.torso * V(-0.7, 0.2, 0.45)) > edge, "the goods cover the shirt at " .. t)
			end
		end
	end
	for mood, long in Fringe.MOODS do -- asked again at any moment, it goes on from where it is
		for i = 0, 20 do
			local at = long * i / 20
			local a, b = Fringe.state(1, { [mood] = at }), Fringe.state(1, { [mood] = Fringe.again(mood, at) })
			assert((a.a.Position - b.a.Position).Magnitude < 1e-3, mood .. " jumps when asked again")
		end
	end
	assert((V(mesh.seller[1], mesh.seller[2], mesh.seller[3]) - HEAD).Magnitude < 1e-3, "mesh.seller is not where the head is")
	local a, b = Fringe.state(0), Fringe.state(Fringe.LOOP - 1e-6)
	assert((a.a.Position - b.a.Position).Magnitude < 0.01 and (a.head - b.head).Magnitude < 0.01, "the loop has a seam")
	for _, tap in TAPS do
		local raised = Fringe.state(tap[1] - 0.07)
		local down = Fringe.state(tap[1])
		local joint = tap[2] .. 1
		assert(tap[1] >= Fringe.TAP and tap[1] < Fringe.LOOP and raised.fingers[joint].X - down.fingers[joint].X > 35, "lost tap")
		assert((down.a.Position - REST.Position).Magnitude < 1e-3 and down.a.UpVector.Y > 0.99, "glove off counter")
	end
	assert(KEYS.buff.a.UpVector.Z > 0.9 and KEYS.buff.a.RightVector.Y < 0, "backwards chin scratch")
	local low = Fringe.pieces(Fringe.state(0), 0, eye, nil, 0, 0)
	assert(low.hair.Position.Y + 1.38 * BIG < top - 0.5 and low.handA.Position.Z < 4.3, "Fringe shows above the counter before coming up")
	assert(low.torso.Position.Y - 1.6 > 1.4 and low.foreA.Position.Y > 1.7 and low.handA.Position.Y + 1.1 < top - 0.5, "Fringe hangs out under the truck")
	return true
end

return Fringe
