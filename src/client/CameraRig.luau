-- CameraRig: scriptable first-person camera at the current chair. The stylist walks round the customer (move), stands closer
-- or farther (setDistance), turns to the benches; head bob, shake, close-up zoom and the mirror-reveal orbit come on top.
-- The maths, and the limits no camera position gets past, are in Shared/Orbit.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Orbit = require(Shared:WaitForChild("Orbit"))

local CameraRig = {}

local camera = workspace.CurrentCamera
local chair = 1
local viewIndex = 1 -- index into Config.VIEWS
local yaw, yawVel, yawTarget = 0, 0, 0
local orbit, orbitTarget = 0, 0 -- radians walked round the customer, to the left
local distance, distanceTarget = Orbit.START, Orbit.START -- 0..1 of Orbit.FAR
local tilt, tiltTarget = 0, 0 -- radians swung up (or down) about the customer's head
local crown = 0 -- progress of the reversible camera lift for something caught in the hair
local crowded = false
local t = 0
local shake = 0
local punch = 0 -- degrees of FOV snapped in by a hit, easing back out
local bobKick = Vector3.zero
local zoomPoint: Vector3? = nil -- latched focus: re-latching only on big moves avoids chasing the cursor
local zoom, zoomTarget = 0, 0
local zoomWant, zoomSince = 0, 0 -- requested amount and since when (dwell before it changes)
local zoomPinned = false -- the last request was the player's own zoom
local lastTurnAt = -10
local reveal = nil -- {center, start, duration, done}
local follow = nil -- {at, start, secs, who, done}
local chairBlend = 1
local fromCF: CFrame? = nil

local down, downWant = 0, false -- bent over a little to see the lap
local peek, peekWant = 0, 0 -- a glance along a bench, with the mouse at the edge
local PEEK = math.rad(14) -- how far a glance along a bench turns
local BASE_FOV = 70

local function chairCF(i)
	return Config.CHAIRS[i] or Config.CHAIRS[1] or CFrame.new()
end

-- The stylist's eye: hands and shoulders hang from it. The camera itself may be up to Orbit.FAR behind (CameraRig.back).
function CameraRig.eyeCFrame(): CFrame
	local eye = Orbit.eye(chairCF(chair), orbit, yaw + peek, tilt)
	-- Shift the orbit centre and hand origin together. Turning to a bench still lands at bench height.
	local lift = 0.85 * crown * crown * (3 - 2 * crown) * math.max(0, math.cos(yaw + peek))
	return eye + Vector3.new(0, lift, 0)
end

function CameraRig.back(): number
	return Orbit.back(distance, yaw, zoom)
end

-- One frame's walk: radians to the left, share of Orbit.FAR away from the customer, radians higher.
function CameraRig.move(left: number, away: number, up: number)
	tiltTarget = math.clamp(tiltTarget + up, Orbit.TILT_LO, Orbit.TILT_HI)
	orbitTarget += left
	distanceTarget = math.clamp(distanceTarget + away, 0, 1)
end

-- How high the stylist looks from: 0 = up under the chin, 1 = down on the crown (the eye slider at the side of the screen).
function CameraRig.height(): number
	return (tiltTarget - Orbit.TILT_LO) / (Orbit.TILT_HI - Orbit.TILT_LO)
end

function CameraRig.setHeight(share: number)
	tiltTarget = Orbit.TILT_LO + math.clamp(share, 0, 1) * (Orbit.TILT_HI - Orbit.TILT_LO)
end

-- The mouse at the left (-1) or right (+1) edge of the screen: at a bench, a look along it. At the chair it moves nothing:
-- the view only walks round when asked (WASD, the stick, two fingers).
function CameraRig.edge(push: number)
	peekWant = if viewIndex == 1 then 0 else -push * PEEK
end

function CameraRig.distance(): number
	return distanceTarget
end

function CameraRig.setDistance(share: number)
	distanceTarget = math.clamp(share, 0, 1)
end

-- Where round the customer the stylist stands right now (0 at the benches).
function CameraRig.orbit(): number
	return orbit * math.max(0, math.cos(yaw))
end

-- Still walking: what the cursor points at changes although it rests.
function CameraRig.moving(): boolean
	return math.abs(orbitTarget - orbit) > 0.005 or math.abs(distanceTarget - distance) > 0.005 or math.abs(tiltTarget - tilt) > 0.005
end

-- Somebody is walking in or out behind the chair: stay out of their way.
function CameraRig.setCrowded(on: boolean)
	crowded = on
end

function CameraRig.chair()
	return chair
end

function CameraRig.view(): string
	return Config.VIEWS[viewIndex]
end

function CameraRig.viewIndex()
	return viewIndex
end

function CameraRig.setChair(i: number)
	if i == chair or not Config.CHAIRS[i] then
		return
	end
	fromCF = camera.CFrame
	chairBlend = 0
	chair = i
	viewIndex, yaw, yawTarget, yawVel = 1, 0, 0, 0
	orbit, orbitTarget = 0, 0
	tilt, tiltTarget = 0, 0
	peek, peekWant = 0, 0
end

-- dir = +1 turns left, -1 turns right: to the benches (client/Station)
function CameraRig.turn(dir: number)
	local n = #Config.VIEWS
	viewIndex = (viewIndex - 1 + dir) % n + 1
	yawTarget += dir * math.pi / 2
	lastTurnAt = os.clock()
	bobKick += Vector3.new(0, -0.05, 0)
end

function CameraRig.faceView(name: string)
	for i, v in Config.VIEWS do
		if v == name and i ~= viewIndex then
			local diff = (i - viewIndex) % #Config.VIEWS
			if diff == 3 then
				CameraRig.turn(-1)
			else
				for _ = 1, diff do
					CameraRig.turn(1)
				end
			end
			return
		end
	end
end

function CameraRig.shake(amount: number)
	shake = math.min(shake + amount, 1)
end

-- The view snaps in on a big moment and eases back.
function CameraRig.punch(degrees: number)
	punch = math.max(punch, degrees)
end

-- Haptic-like bob: a soft downward nudge
function CameraRig.bob(amount: number)
	bobKick += Vector3.new((math.random() - 0.5) * amount * 0.3, -amount, 0)
end

-- True while a turn is under way and for half a second after (Hands glides instead of swinging).
function CameraRig.turning(): boolean
	return math.abs(yawTarget - yaw) > 0.05 or os.clock() - lastTurnAt < 0.5
end

-- Looking where it was told to: the turn is over, but for the last few degrees.
function CameraRig.arrived(): boolean
	return math.abs(yawTarget - yaw) < 0.2
end

-- Close-up for detail work. Called every frame; the fine tools' own amount changes only after it has been asked
-- for steadily (0.25 s in, 0.5 s out), so sweeping across the face does not pump the camera. The player's zoom
-- (pinned: the frame goes to that spot and stays) comes and goes at once. face = head centre: the frame centres
-- between it and the point, so the whole face stays in view.
function CameraRig.setZoom(point: Vector3?, amount: number, face: Vector3?, pinned: boolean?)
	local now = os.clock()
	if amount ~= zoomWant then
		zoomWant, zoomSince = amount, now
	end
	local snap = pinned or zoomPinned
	zoomPinned = pinned == true
	if snap or amount >= 1 or zoomTarget >= 1 or now - zoomSince > (if amount > zoomTarget then 0.25 else 0.5) then
		zoomTarget = amount
	end
	if point then
		local focus = if face then face:Lerp(point, 0.5) else point
		-- a click on the floor used to drag the camera down through it: the close-up stays near the standing eye
		focus = Vector3.new(focus.X, math.max(focus.Y, CameraRig.eyeCFrame().Position.Y - 1.6), focus.Z)
		if pinned then
			zoomPoint = if zoomPoint and zoom >= 0.02 then zoomPoint:Lerp(focus, 0.2) else focus
		elseif not zoomPoint or zoom < 0.02 or (focus - zoomPoint).Magnitude > 0.9 then
			zoomPoint = if zoomPoint and zoom >= 0.02 then zoomPoint:Lerp(focus, 0.1) else focus
		end
	end
end

-- How far into a close-up the view is, 0..1 (0 up to half way in: the fine tools' own small one is none).
function CameraRig.closeUp(): number
	return math.clamp((zoom - 0.5) / 0.35, 0, 1)
end

function CameraRig.lookDown(on: boolean)
	downWant = on
end

function CameraRig.reveal(center: Vector3, duration: number, done: (() -> ())?)
	reveal = { center = center, start = os.clock(), duration = duration, done = done }
end

function CameraRig.endReveal() -- without its `done`: whoever it was about is gone
	reveal = nil
	local f = follow
	follow = nil
	if f then
		f.done() -- (this one always hears of its end)
	end
end

function CameraRig.revealing()
	return reveal ~= nil or follow ~= nil
end

-- A cut to `at`, looking at who() for `secs`, the last of them on the way back to the chair. who() = nil: over at once. Counts as revealing.
function CameraRig.follow(at: Vector3, secs: number, who: () -> Vector3?, done: () -> ())
	follow = { at = at, start = os.clock(), secs = secs, who = who, done = done }
end

function CameraRig.following(): boolean
	return follow ~= nil
end

function CameraRig.init()
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = BASE_FOV
end

function CameraRig.update(dt: number, inHair: boolean?)
	t += dt
	crown = math.clamp(crown + (if inHair then dt / 0.42 else -dt / 0.5), 0, 1)
	camera.CameraType = Enum.CameraType.Scriptable

	-- 2.4 Hz, zeta 0.88: a 90-degree turn settles in ~300 ms with no visible overshoot (sub-stepped, so the
	-- same at any frame rate)
	local k, c = 220, 26
	local n = math.ceil(dt * 120)
	for _ = 1, n do
		yawVel += ((yawTarget - yaw) * k - yawVel * c) * (dt / n)
		yaw += yawVel * (dt / n)
	end

	if crowded then
		orbitTarget = math.clamp(orbitTarget, -Orbit.CROWD, Orbit.CROWD)
	end
	local ease = 1 - math.exp(-dt * 9)
	orbit += (orbitTarget - orbit) * ease
	peek += (peekWant - peek) * ease
	distance += (distanceTarget - distance) * ease
	tilt += (tiltTarget - tilt) * ease
	-- past the back of the head: same place, small number (not in mid-turn, where only a part of it counts)
	local whole = if math.cos(yaw) > 0.999 then orbitTarget - Orbit.wrap(orbitTarget) else 0
	orbit, orbitTarget = orbit - whole, orbitTarget - whole

	local cf = CameraRig.eyeCFrame() * CFrame.new(0, 0, CameraRig.back())

	down += ((if downWant then math.max(0, math.cos(yaw)) else 0) - down) * (1 - math.exp(-dt * 5))
	cf *= CFrame.new(0, 0.25 * down, 0.35 * down) * CFrame.Angles(-0.2 * down, 0, 0)

	-- breathing + bob springs
	bobKick = bobKick:Lerp(Vector3.zero, 1 - math.exp(-dt * 7))
	local breathe = Vector3.new(math.sin(t * 0.9) * 0.015, math.sin(t * 1.8) * 0.02, 0)
	cf = cf * CFrame.new(breathe + bobKick)

	-- trauma shake: smooth noise (not per-frame random, so it looks the same at 30 and 144 fps), max 3 degrees
	if shake > 0 then
		local s = math.min(shake, 1) ^ 2 * 0.052
		cf = cf * CFrame.Angles(math.noise(t * 15, 1.3) * s, math.noise(t * 15, 7.1) * s, math.noise(t * 15, 13.7) * s)
		shake = math.max(0, shake - dt * 1.8)
	end

	-- close-up: lean toward the detail and narrow the FOV
	zoom += (zoomTarget - zoom) * (1 - math.exp(-dt * 8))
	if zoomPoint and zoom > 0.001 then
		cf = Orbit.zoom(cf, zoomPoint, zoom)
	end
	punch *= math.exp(-dt * 6)
	camera.FieldOfView = BASE_FOV - zoom * 25 - punch

	if reveal then
		local a = (os.clock() - reveal.start) / reveal.duration
		if a >= 1 then
			local done = reveal.done
			reveal = nil
			if done then
				task.spawn(done)
			end
		else
			-- ease in/out orbit around the customer, like spinning them to a mirror
			local e = a * a * (3 - 2 * a)
			local base = chairCF(chair)
			local ang = CameraRig.orbit() + e * math.pi * 2 -- from where the stylist stands: a straight line from behind goes through the head
			local blend = math.min(1, a * 6, (1 - a) * 6)
			cf = cf:Lerp(Orbit.reveal(base, reveal.center, ang), blend)
		end
	end

	cf = Orbit.safe(chairCF(chair), cf)
	if chairBlend < 1 and fromCF then
		chairBlend = math.min(1, chairBlend + dt * 2.2)
		local e = chairBlend * chairBlend * (3 - 2 * chairBlend)
		cf = fromCF:Lerp(cf, e) + Vector3.new(0, math.sin(e * math.pi) * 2.5, 0) -- over the partition, not through it
	end

	if follow then
		local left, point = follow.secs - (os.clock() - follow.start), follow.who()
		if left <= 0 or not point then
			CameraRig.endReveal()
		else
			local e = math.clamp(left / 0.9, 0, 1)
			e = e * e * (3 - 2 * e)
			cf = cf:Lerp(CFrame.lookAt(follow.at, point), e) + Vector3.new(0, math.sin(e * math.pi) * 1.5, 0) -- over the bench behind the stylist
			camera.FieldOfView += (60 - camera.FieldOfView) * e
		end
	end

	camera.CFrame = cf
end

return CameraRig
