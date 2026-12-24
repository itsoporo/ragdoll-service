-- Orbit, pure: where the stylist stands and where the camera is. The stylist walks round the customer on a circle; the hands
-- hang from their eye (Orbit.eye), the camera floats up to FAR studs behind it. Whatever moves the camera, Orbit.safe has the
-- last word: never through the floor, a wall or the furniture, never inside the head. tools/analysis/selftest.luau sweeps it
-- through the real salon.
local Config = require(script.Parent:WaitForChild("Config"))

local Orbit = {}

Orbit.FAR = 3.2 -- studs behind the eye with the distance slider at 1
Orbit.START = 0.5 -- the slider before anybody touched it (0 = at the eye)
Orbit.CROWD = math.rad(75) -- how far round you may stand while somebody walks in or out behind the chair

-- One step back from Config.EYE when facing the customer: closer, the tool hand filled the screen in front of the head.
-- (Only toward the chair; the benches stay at arm's length.)
local PULL = 1
-- Free air round a chair, relative to its seat CFrame: between the partitions, over the benches, in front of the poster behind
-- the stylist and of the mirror behind the customer, under the lamp. Past OVER studs to the side or BEHIND the
-- stylist it stays TALL enough to clear what stands on the benches (lucky cat, water cooler).
local LO, HI = Vector3.new(-8, 2.9, -7.1), Vector3.new(8, 6.5, 7.5)
local OVER, BEHIND, TALL = 3.2, 5.9, 4.3
local HEAD, CLEAR = Vector3.new(0, 2.9, 0), 2.4 -- the customer's head with room for hair and lolling

-- The stylist's eye. orbit = radians walked to the left round the customer, yaw = turned to a bench: benches are used from the
-- stylist's own spot, so turning walks back there.
function Orbit.eye(chair: CFrame, orbit: number, yaw: number): CFrame
	local front = math.max(0, math.cos(yaw))
	local look = Config.EYE.LookVector
	local spot = Config.EYE.Position - Vector3.new(look.X, 0, look.Z).Unit * (PULL * front)
	return chair * CFrame.Angles(0, -orbit * front, 0) * CFrame.new(spot) * CFrame.Angles(0, yaw, 0) * Config.EYE.Rotation
end

-- Studs the camera is behind the eye: less at the benches (the customer is right behind you), none in a full close-up.
function Orbit.back(distance: number, yaw: number, zoom: number): number
	return distance * Orbit.FAR * (0.65 + 0.35 * math.cos(yaw)) * (1 - zoom)
end

-- Close-up: down to the height of the spot (from the standing eye a big nose hid the lips and teeth), turn to it, lean in.
function Orbit.zoom(cf: CFrame, focus: Vector3, zoom: number): CFrame
	cf += Vector3.new(0, math.min(0, focus.Y + 0.5 - cf.Position.Y) * 1.2 * zoom, 0)
	local lean = (focus - cf.Position) * 0.35 * zoom
	return cf:Lerp(CFrame.lookAt(cf.Position, focus), zoom * 0.6) + lean
end

function Orbit.safe(chair: CFrame, cf: CFrame): CFrame
	local p = chair:PointToObjectSpace(cf.Position)
	local floor = LO.Y + (TALL - LO.Y) * math.clamp(math.max(math.abs(p.X) - OVER, -p.Z - BEHIND) + 1, 0, 1)
	p = Vector3.new(math.clamp(p.X, LO.X, HI.X), math.clamp(p.Y, floor, HI.Y), math.clamp(p.Z, LO.Z, HI.Z))
	local off = p - HEAD
	if off.Magnitude < CLEAR then -- out sideways: up or down could leave the box again
		local side = Vector3.new(off.X, 0, off.Z)
		side = if side.Magnitude > 1e-3 then side.Unit else -Vector3.zAxis
		p = Vector3.new(HEAD.X, p.Y, HEAD.Z) + side * math.sqrt(CLEAR ^ 2 - off.Y ^ 2)
	end
	return CFrame.new(chair * p) * cf.Rotation
end

-- Angles meet at the back of the head: keep them in -pi..pi.
function Orbit.wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

function Orbit.selfTest()
	local chair = Config.CHAIRS[2]
	local eye0 = Orbit.eye(chair, 0, 0)
	assert((Orbit.eye(chair, 0.4, 0).Position - eye0.Position):Dot(eye0.RightVector) < -1, "walking left goes left")
	assert(math.abs(Orbit.eye(chair, 2, math.pi / 2).Position.X - chair.X) < 1e-3, "a bench is used from the stylist's spot")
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
	return true
end

return Orbit
