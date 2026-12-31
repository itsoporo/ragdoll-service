-- Orbit, pure: where the stylist stands and where the camera is. The stylist walks round the customer on a circle; the hands
-- hang from their eye (Orbit.eye), the camera floats up to FAR studs behind it. Whatever moves the camera, Orbit.safe has the
-- last word: never through the floor, a wall or the furniture, never inside the head. tools/analysis/selftest.luau sweeps it
-- through the real salon.
local Config = require(script.Parent:WaitForChild("Config"))

local Orbit = {}

-- Studs behind the eye with the distance slider at 1: facing the customer, and turned to a bench.
Orbit.FAR = 1.4 -- (START puts the camera 5 studs from the head, the same from every height)
local BENCH = 2.08
Orbit.START = 0.5 -- the slider before anybody touched it (0 = at the eye)
Orbit.CROWD = math.rad(75) -- how far round you may stand while somebody walks in or out behind the chair

-- One step back from Config.EYE when facing the customer: closer, the tool hand filled the screen in front of the head.
-- (Only toward the chair; the benches stay at arm's length.)
local PULL = 1
-- Free air round a chair, relative to its seat CFrame: between the partitions, in front of the poster behind the stylist
-- and of the mirror behind the customer, under the lamp. BEHIND the stylist it stays TALL enough to clear what stands on
-- that bench (water cooler, register).
local LO, HI = Vector3.new(-8, 0.5, -7.1), Vector3.new(8, 7.5, 7.5)
local BEHIND, TALL = 6.6, 4.3
-- The side benches stand past BENCH_X to either side, from behind the stylist up to BENCH_END. Over them a low camera comes
-- closer instead of going up: walking round never changes its height. OVER = the height from which it is clear of them.
-- (BENCH_END is past the worktop's own end at 0.4: the pull is straight in, so a point ends up further back than it was.)
local BENCH_X, BENCH_END, OVER = 3.4, 1, 2.9
local UNDER, UNDER_BACK = 1.5, 5.4 -- how far out and back it may be down among the drawers (free again from 1.7 studs up)
local HEAD, CLEAR = Vector3.new(0, 2.9, 0), 2.4 -- the customer's head with room for hair and lolling

Orbit.TILT_LO, Orbit.TILT_HI = math.rad(-45), math.rad(55) -- from under the chin to straight over the crown
local RISE = 4.3 -- studs over the head's middle the eye may get (the lamp is above): tilted higher it comes closer instead

-- The stylist's eye. tilt = swung about the head, up is positive (the whole stylist, so the hands keep their place in the
-- picture); in front of the chair only. orbit = radians walked to the left round the customer, yaw = turned to a bench: benches are used from the
-- stylist's own spot, so turning walks back there.
function Orbit.eye(chair: CFrame, orbit: number, yaw: number, tilt: number?): CFrame
	local front = math.max(0, math.cos(yaw))
	local look = Config.EYE.LookVector
	local spot = Config.EYE.Position - Vector3.new(look.X, 0, look.Z).Unit * (PULL * front)
	local eye = chair * CFrame.Angles(0, -orbit * front, 0) * CFrame.new(spot) * CFrame.Angles(0, yaw, 0) * Config.EYE.Rotation
	local angle = (tilt or 0) * front
	if angle == 0 then
		return eye
	end
	local head = chair * HEAD
	local swung = CFrame.new(head) * CFrame.fromAxisAngle(eye.RightVector, -angle) * CFrame.new(-head) * eye
	local off = swung.Position - head
	return CFrame.new(head + off * math.min(1, RISE / math.max(off.Y, 0.1))) * swung.Rotation
end

-- All four cameras start at the same spot. Spread the other stylists around the far side
-- of the chair so we see faces on joining. Only the head and shoulders move, never the grip.
local SEAT_ANGLE = { math.rad(125), math.rad(-125), math.rad(162), math.rad(-162) }
function Orbit.partnerEye(chair: CFrame, orbit: number, view: number, seat: number): CFrame
	return Orbit.eye(chair, orbit + (SEAT_ANGLE[seat] or 0), Config.VIEW_YAW[Config.VIEWS[view]])
end

-- A partner's head stands round the far side, but their packets carry gloves aimed from the spot every camera starts at.
-- Turn each glove toward where their head is, about the point it works with (tip, in the glove's frame: that stays put).
-- Not all the way round: past this the wrist would be inside the customer.
local TURN = math.rad(75)
function Orbit.turned(cf: CFrame, tip: Vector3, seat: number): CFrame
	local at = cf * tip
	return CFrame.new(at) * CFrame.Angles(0, -math.clamp(SEAT_ANGLE[seat] or 0, -TURN, TURN), 0) * CFrame.new(-at) * cf
end

-- What is at a partner's side rather than on the customer goes round the chair with their head (their packets have it
-- beside the spot every camera starts at).
function Orbit.aside(chair: CFrame, cf: CFrame, view: number, seat: number): CFrame
	local front = math.max(0, math.cos(Config.VIEW_YAW[Config.VIEWS[view]]))
	return chair * CFrame.Angles(0, -(SEAT_ANGLE[seat] or 0) * front, 0) * chair:ToObjectSpace(cf)
end

-- Studs the camera is behind the eye: none in a full close-up. Tilting never changes it (no zooming as the view goes up or
-- down); only over the crown does the lamp stop it a little short (Orbit.safe).
function Orbit.back(distance: number, yaw: number, zoom: number): number
	local c = math.cos(yaw)
	local far = if c > 0 then BENCH + (Orbit.FAR - BENCH) * c else BENCH * (1 + 0.54 * c)
	return distance * far * (1 - zoom)
end

-- Close-up: down to the height of the spot (from the standing eye a big nose hid the lips and teeth), turn to it, lean in.
function Orbit.zoom(cf: CFrame, focus: Vector3, zoom: number): CFrame
	cf += Vector3.new(0, math.min(0, focus.Y + 0.5 - cf.Position.Y) * 1.2 * zoom, 0)
	local lean = (focus - cf.Position) * 0.35 * zoom
	return cf:Lerp(CFrame.lookAt(cf.Position, focus), zoom * 0.6) + lean
end

function Orbit.safe(chair: CFrame, cf: CFrame): CFrame
	local p = chair:PointToObjectSpace(cf.Position)
	local floor = LO.Y + (TALL - LO.Y) * math.clamp(-p.Z - BEHIND + 1, 0, 1)
	p = Vector3.new(math.clamp(p.X, LO.X, HI.X), math.clamp(p.Y, floor, HI.Y), math.clamp(p.Z, LO.Z, HI.Z))
	local up = math.clamp((p.Y - 1.4) / 0.3, 0, 1)
	local reach = UNDER + (BENCH_X - UNDER) * up + 1.3 * math.max(0, p.Y - OVER) + 2 * math.max(0, p.Z - BENCH_END - 2 * (1 - up)) -- (low, it opens further back)
	-- straight in toward the head's middle (HEAD is at x = z = 0)
	local k = math.min(1, reach / math.max(math.abs(p.X), 1e-3), (UNDER_BACK + 4 * up) / math.max(-p.Z, 1e-3))
	p = Vector3.new(p.X * k, p.Y, p.Z * k)
	local off = p - HEAD
	if off.Magnitude < CLEAR then -- out sideways: up or down could leave the box again
		local side = Vector3.new(off.X, 0, off.Z)
		side = if side.Magnitude > 1e-3 then side.Unit else -Vector3.zAxis
		p = Vector3.new(HEAD.X, p.Y, HEAD.Z) + side * math.sqrt(CLEAR ^ 2 - off.Y ^ 2)
	end
	-- moved (the benches, the walls) it tips to match: the customer stays where they were in the picture
	local head, at = chair * HEAD, chair * p
	local from = head - cf.Position
	local tip = if from.Magnitude > 1e-3 then math.asin((head - at).Unit.Y) - math.asin(from.Unit.Y) else 0
	return CFrame.new(at) * CFrame.fromAxisAngle(cf.RightVector, tip) * cf.Rotation
end

-- The victory lap round a finished customer: one level circle, high enough to pass over everything on the benches, so
-- Orbit.safe never has to lift it on the way round.
function Orbit.reveal(chair: CFrame, center: Vector3, ang: number): CFrame
	local p = chair:PointToObjectSpace(center)
	local at = Vector3.new(p.X + math.sin(ang) * 4.2, math.max(p.Y + 0.6, TALL + 0.1), p.Z - math.cos(ang) * 4.2)
	return CFrame.lookAt(chair * at, center)
end

-- Angles meet at the back of the head: keep them in -pi..pi.
function Orbit.wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

function Orbit.selfTest()
	local chair = Config.CHAIRS[2]
	local function from(orbit: number, tilt: number, distance: number): number
		local cam = Orbit.eye(chair, orbit, 0, tilt) * CFrame.new(0, 0, Orbit.back(distance, 0, 0))
		return (Orbit.safe(chair, cam).Position - chair * HEAD).Magnitude
	end
	for _, orbit in { 0, math.pi } do
		local level = from(orbit, 0, Orbit.START)
		for step = 0, 10 do
			local tilt = Orbit.TILT_LO + (Orbit.TILT_HI - Orbit.TILT_LO) * step / 10
			assert(math.abs(from(orbit, tilt, Orbit.START) / level - 1) < 0.08, "tilting zooms: " .. math.deg(tilt))
		end
		assert(Orbit.eye(chair, orbit, 0, Orbit.TILT_LO).Position.Y < chair.Y + HEAD.Y - 1.5, "below the chin, and below the hair")
	end
	for step = 0, 17 do
		local cam = Orbit.eye(chair, step * math.pi / 9, 0, Orbit.TILT_LO) * CFrame.new(0, 0, Orbit.back(1, 0, 0))
		local before, after = cam:PointToObjectSpace(chair * HEAD), Orbit.safe(chair, cam):PointToObjectSpace(chair * HEAD)
		assert(math.abs(math.atan2(after.Y, -after.Z) - math.atan2(before.Y, -before.Z)) < math.rad(3), "moved for the benches, the customer stays put in the picture")
	end
	for _, tilt in { Orbit.TILT_LO, Orbit.TILT_LO / 2, 0 } do -- walking round: same height at every angle, never into a bench
		for distance = 0, 1, 0.5 do
			local level
			for step = 0, 35 do
				local cam = Orbit.eye(chair, step * math.pi / 18, 0, tilt) * CFrame.new(0, 0, Orbit.back(distance, 0, 0))
				local p = chair:PointToObjectSpace(Orbit.safe(chair, cam).Position)
				level = level or p.Y
				assert(math.abs(p.Y - level) < 1e-3, "walking round goes up or down at " .. step * 10)
				assert(p.Z > 0.6 or math.abs(p.X) < 3.5 + 1.3 * math.max(0, p.Y - OVER), "over a bench")
			end
		end
	end
	local eye0 = Orbit.eye(chair, 0, 0)
	for seat = 1, 4 do
		local other = Orbit.partnerEye(chair, 0, 1, seat)
		assert(other.LookVector:Dot(eye0.LookVector) < 0, "a face, not the back of a head")
		local rest = CFrame.new(1.1, -1.2, -2) -- where a hand waits, seen from its own eye
		assert((Orbit.aside(chair, eye0 * rest, 1, seat).Position - (other * rest).Position).Magnitude < 1e-3, "a waiting hand goes round with its head")
		for prev = 1, seat - 1 do
			assert((other.Position - Orbit.partnerEye(chair, 0, 1, prev).Position).Magnitude > 2, "heads overlap")
		end
		local hand, tip = eye0 * CFrame.new(0, -1, -2), Vector3.new(0, 0, -0.8)
		local turned = Orbit.turned(hand, tip, seat)
		local side = (other.Position - hand * tip).Unit
		assert((turned * tip - hand * tip).Magnitude < 1e-3, "the glove still touches the same spot")
		assert((-turned.LookVector):Dot(side) > (-hand.LookVector):Dot(side) + 0.5, "and its arm leaves toward their head")
	end
	assert((Orbit.eye(chair, 0.4, 0).Position - eye0.Position):Dot(eye0.RightVector) < -1, "walking left goes left")
	assert(math.abs(Orbit.eye(chair, 2, math.pi / 2).Position.X - chair.X) < 1e-3, "a bench is used from the stylist's spot")
	for _, tilt in { Orbit.TILT_LO, Orbit.TILT_LO / 2, Orbit.TILT_HI / 2, Orbit.TILT_HI } do
		local eye = Orbit.eye(chair, 0.3, 0, tilt)
		local off, look = eye.Position - chair * HEAD, eye.LookVector
		assert((eye.Position.Y - Orbit.eye(chair, 0.3, 0).Position.Y) * tilt > 0, "tilting up raises the eye")
		assert(look:Dot(-off.Unit) > math.cos(math.rad(12)), "the head stays in the middle however high the eye")
		assert(tilt ~= Orbit.TILT_HI or -look.Y > math.sin(math.rad(75)), "from the top the crown is seen from above")
		assert(tilt ~= Orbit.TILT_LO or look.Y > math.sin(math.rad(15)), "from the bottom the chin is seen from below")
		for distance = 0, 1, 0.25 do
			local cam = eye * CFrame.new(0, 0, Orbit.back(distance, 0, 0))
			-- (far out and low, the drawers and what stands behind the stylist lift it up to 0.9)
			assert(tilt == Orbit.TILT_HI or (Orbit.safe(chair, cam).Position - cam.Position).Magnitude < (if distance == 1 then 0.9 else 1e-3), "tilted " .. math.deg(tilt) .. " is cut short")
		end
	end
	for step = 0, 35 do
		local orbit = Orbit.wrap(step * math.pi / 18)
		for distance = 0, 1, 0.25 do
			local eye = Orbit.eye(chair, orbit, 0)
			local cam = eye * CFrame.new(0, 0, Orbit.back(distance, 0, 0))
			assert((Orbit.safe(chair, cam).Position - cam.Position).Magnitude < 1e-3, "standing at " .. math.deg(orbit) .. " degrees is cut short")
			local to = cam:PointToObjectSpace(chair * HEAD)
			assert(to.Z < 0 and math.abs(to.X) < 1e-3 and math.abs(math.atan2(to.Y, -to.Z)) < math.rad(12), "the head is in the middle of the picture")
			for _, side in { -2.5, 2.5 } do -- Hands.shoulderFor
				local s = (cam:ToObjectSpace(eye) * CFrame.new(side, -2.9, 0.3)).Position
				assert(s.Z > 0 or math.abs(s.Y) > -s.Z * math.tan(math.rad(35)), "a sleeve starts in the picture")
			end
		end
	end
	-- anything the player can point at (the floor under them, the ceiling, the inside of the head), however close the close-up
	local rng = Random.new(1)
	local function some(a, b)
		return rng:NextNumber(a, b)
	end
	for _ = 1, 3000 do
		local yaw, zoom = some(-7, 7), some(0, 1)
		local cf = Orbit.eye(chair, some(-math.pi, math.pi), yaw) * CFrame.new(0, 0, Orbit.back(some(0, 1), yaw, zoom))
		local spot = chair * Vector3.new(some(-15, 15), some(-12, 12), some(-15, 15))
		local p = chair:PointToObjectSpace(Orbit.safe(chair, Orbit.zoom(cf, spot, zoom)).Position)
		assert(p:Max(LO - Vector3.one * 1e-3) == p and p:Min(HI + Vector3.one * 1e-3) == p, "out of the free air round the chair")
		assert((p - HEAD).Magnitude > CLEAR - 1e-3, "inside the head")
	end
	assert((Orbit.safe(chair, chair * CFrame.new(HEAD)).Position - chair * HEAD).Magnitude > CLEAR - 1e-3, "even from its very middle")
	local height = Orbit.reveal(chair, chair * HEAD, 0).Position.Y
	for step = 0, 35 do
		local cf = Orbit.reveal(chair, chair * HEAD, step * math.pi / 18)
		assert(math.abs(cf.Position.Y - height) < 1e-3 and (Orbit.safe(chair, cf).Position - cf.Position).Magnitude < 1e-3, "the victory lap bobs at " .. step * 10)
	end
	return true
end

return Orbit
