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
local bobKick = Vector3.zero
local zoomPoint: Vector3? = nil
local zoom, zoomTarget = 0, 0
local reveal = nil -- {center, start, duration, done}
local chairBlend = 1
local fromCF: CFrame? = nil

local BASE_FOV = 70

local function chairCF(i)
	return Config.CHAIRS[i] or Config.CHAIRS[1] or CFrame.new()
end

function CameraRig.eyeCFrame(): CFrame
	local eye = chairCF(chair) * Config.EYE
	return CFrame.new(eye.Position) * CFrame.Angles(0, yaw, 0) * eye.Rotation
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
	shake = math.min(shake + amount, 1.2)
end

-- Haptic-like bob: a soft downward nudge
function CameraRig.bob(amount: number)
	bobKick += Vector3.new((math.random() - 0.5) * amount * 0.3, -amount, 0)
end

function CameraRig.setZoom(point: Vector3?, amount: number)
	if point then
		zoomPoint = point
	end
	zoomTarget = amount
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

	-- slightly underdamped turn: snappy with a tiny settle
	local k, c = 120, 17
	yawVel += ((yawTarget - yaw) * k - yawVel * c) * dt
	yaw += yawVel * dt

	local cf = CameraRig.eyeCFrame()

	-- breathing + bob springs
	bobKick = bobKick:Lerp(Vector3.zero, math.min(1, dt * 7))
	local breathe = Vector3.new(math.sin(t * 0.9) * 0.015, math.sin(t * 1.8) * 0.02, 0)
	cf = cf * CFrame.new(breathe + bobKick)

	if shake > 0 then
		local s = shake * shake * 0.06
		cf = cf * CFrame.Angles((math.random() - 0.5) * s, (math.random() - 0.5) * s, (math.random() - 0.5) * s)
		shake = math.max(0, shake - dt * 2.5)
	end

	-- close-up: lean toward the detail and narrow the FOV
	zoom += (zoomTarget - zoom) * math.min(1, dt * 6)
	if zoomPoint and zoom > 0.001 then
		local toward = (zoomPoint - cf.Position)
		local lean = toward * 0.35 * zoom
		local look = CFrame.lookAt(cf.Position, zoomPoint)
		cf = cf:Lerp(look, zoom * 0.6) + lean
	end
	camera.FieldOfView = BASE_FOV - zoom * 25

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
