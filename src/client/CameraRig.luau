-- CameraRig: scriptable first-person camera at Config.EYE of the current chair.
-- Smooth 90-degree turns, head bob, shake, close-up zoom and the mirror-reveal orbit.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local CameraRig = {}

local camera = workspace.CurrentCamera
local chair = 1
local viewIndex = 1 -- index into Config.VIEWS
local yaw, yawVel, yawTarget = 0, 0, 0
local t = 0
local shake = 0
local punch = 0 -- degrees of FOV snapped in by a hit, easing back out
local bobKick = Vector3.zero
local zoomPoint: Vector3? = nil -- latched focus: re-latching only on big moves avoids chasing the cursor
local zoom, zoomTarget = 0, 0
local zoomWant, zoomSince = 0, 0 -- requested amount and since when (dwell before it changes)
local lastTurnAt = -10
local reveal = nil -- {center, start, duration, done}
local chairBlend = 1
local fromCF: CFrame? = nil

local down, downWant = 0, false -- bent over a little to see the lap
local BASE_FOV = 70
local FRONT_PULL = 1.0

local function chairCF(i)
	return Config.CHAIRS[i] or Config.CHAIRS[1] or CFrame.new()
end

function CameraRig.eyeCFrame(): CFrame
	local eye = chairCF(chair) * Config.EYE
	-- step back when facing the customer: at stylist distance the tool hand filled the screen in front of the head
	-- (only toward the chair; the benches stay at arm's length)
	local look = eye.LookVector
	local back = Vector3.new(look.X, 0, look.Z).Unit * (FRONT_PULL * math.max(0, math.cos(yaw)))
	return CFrame.new(eye.Position - back) * CFrame.Angles(0, yaw, 0) * eye.Rotation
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
end

-- dir = +1 turns left (A), -1 turns right (D)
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

-- Close-up for detail work. Called every frame; the amount changes only after it has been asked for
-- steadily (0.25 s in, 0.5 s out), so sweeping across the face does not pump the camera. face = head
-- centre: the frame centres between it and the point, so the whole face stays in view.
function CameraRig.setZoom(point: Vector3?, amount: number, face: Vector3?)
	local now = os.clock()
	if amount ~= zoomWant then
		zoomWant, zoomSince = amount, now
	end
	if amount >= 1 or now - zoomSince > (if amount > zoomTarget then 0.25 else 0.5) then
		zoomTarget = amount -- RMB (1) is immediate
	end
	if point then
		local focus = if face then face:Lerp(point, 0.5) else point
		-- a click on the floor used to drag the camera down through it: the close-up stays near the standing eye
		focus = Vector3.new(focus.X, math.max(focus.Y, CameraRig.eyeCFrame().Position.Y - 1.6), focus.Z)
		if not zoomPoint or zoom < 0.02 or (focus - zoomPoint).Magnitude > 0.9 then
			zoomPoint = if zoomPoint and zoom >= 0.02 then zoomPoint:Lerp(focus, 0.1) else focus
		end
	end
end

function CameraRig.lookDown(on: boolean)
	downWant = on
end

function CameraRig.reveal(center: Vector3, duration: number, done: (() -> ())?)
	reveal = { center = center, start = os.clock(), duration = duration, done = done }
end

function CameraRig.revealing()
	return reveal ~= nil
end

function CameraRig.init()
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = BASE_FOV
end

function CameraRig.update(dt: number)
	t += dt
	camera.CameraType = Enum.CameraType.Scriptable

	-- 2.4 Hz, zeta 0.88: a 90-degree turn settles in ~300 ms with no visible overshoot (sub-stepped, so the
	-- same at any frame rate)
	local k, c = 220, 26
	local n = math.ceil(dt * 120)
	for _ = 1, n do
		yawVel += ((yawTarget - yaw) * k - yawVel * c) * (dt / n)
		yaw += yawVel * (dt / n)
	end

	local cf = CameraRig.eyeCFrame()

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
	zoom += (zoomTarget - zoom) * (1 - math.exp(-dt * 5))
	if zoomPoint and zoom > 0.001 then
		-- and drop toward its height: from the standing eye a big nose hid the lips and teeth (playtest r1)
		cf += Vector3.new(0, math.min(0, zoomPoint.Y + 0.5 - cf.Position.Y) * 1.2 * zoom, 0)
		local toward = (zoomPoint - cf.Position)
		local lean = toward * 0.35 * zoom
		local look = CFrame.lookAt(cf.Position, zoomPoint)
		cf = cf:Lerp(look, zoom * 0.6) + lean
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
			local ang = e * math.pi * 2
			local radius = 4.2
			local offset = base:VectorToWorldSpace(Vector3.new(math.sin(ang) * radius, 0.6, -math.cos(ang) * radius))
			local orbit = CFrame.lookAt(reveal.center + offset, reveal.center)
			local blend = math.min(1, a * 6, (1 - a) * 6)
			cf = cf:Lerp(orbit, blend)
		end
	end

	if chairBlend < 1 and fromCF then
		chairBlend = math.min(1, chairBlend + dt * 2.2)
		local e = chairBlend * chairBlend * (3 - 2 * chairBlend)
		cf = fromCF:Lerp(cf, e)
	end

	camera.CFrame = cf
end

return CameraRig
