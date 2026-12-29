-- The working point and pad belong to TowelRoot. Two light rails trail the
-- grip, each joint following the one before it. Angles are local, in radians.
local Towels = {}
local clamp, rad = math.clamp, math.rad
local RAILS = { "TowelL", "TowelR" }
local LIMIT, DROP = rad(18), rad(-10)

function Towels.new()
	local rails = {}
	for i, name in RAILS do
		rails[i] = { name = name, x = if i == 1 then -0.26 else 0.26, a = { 0, 0, 0 }, v = { 0, 0, 0 } }
	end
	return rails
end

-- Use the speed across the broad face, including the twist at either edge.
-- Substep the damped springs so a long frame doesn't whip the lip through the pad.
function Towels.step(rails, cf: CFrame, dt: number, pressing: boolean, bones)
	dt = clamp(dt, 1 / 240, 1 / 15)
	local n = math.ceil(dt * 120)
	local h = dt / n
	for _, rail in rails do
		local p = cf * Vector3.new(rail.x, 0.07, -0.38)
		local speed = if rail.last then (p - rail.last):Dot(cf.UpVector) / dt else 0
		rail.last = p
		local goal = if pressing and math.abs(speed) < 1.5 then 0.12 else clamp(-speed * 0.038, DROP, LIMIT)
		for _ = 1, n do
			local target = goal
			for i = 1, 3 do
				local a, v = rail.a[i], rail.v[i]
				v += ((target - a) * 625 - v * 29) * h
				a += v * h
				rail.a[i], rail.v[i] = clamp(a, DROP, LIMIT), if a < DROP or a > LIMIT then 0 else v
				target = rail.a[i]
			end
		end
		for i = 1, 3 do
			bones[rail.name .. i].Transform = CFrame.Angles(rail.a[i], 0, 0)
		end
	end
end

-- A separating plane between the head and the entire swept volume of the
-- towel, including its tab. The resulting translation also moves the glove.
local LO, HI = Vector3.new(-0.39, -0.12, -0.74), Vector3.new(0.39, 0.35, 0.29)
function Towels.clear(cf: CFrame, view): Vector3
	local center = view:headPosition()
	local q = cf:PointToObjectSpace(center)
	if q.Magnitude > 2.6 then
		return Vector3.zero
	end
	local d = q:Max(LO):Min(HI) - q
	local n = if d.Magnitude < 0.0001 then Vector3.yAxis else d.Unit
	local axis = cf:VectorToWorldSpace(n)
	local near = Vector3.new(if n.X > 0 then LO.X else HI.X, if n.Y > 0 then LO.Y else HI.Y, if n.Z > 0 then LO.Z else HI.Z)
	local gap = (near - q):Dot(n)
	return axis * math.max(0, view:towelSupport(axis) + 0.035 - gap)
end

function Towels.selfTest()
	local md = require(script.Parent:WaitForChild("MeshData"))
	local data = md.decode(require(script.Parent:WaitForChild("meshes"):WaitForChild("HotTowel")))
	local bones = {}
	assert(#data.bones == 7 and data.bones[1].name == "TowelRoot", "hot towel rig")
	for _, b in data.bones do
		bones[b.name] = { Transform = CFrame.identity }
	end
	local rails = Towels.new()
	for _, dt in { 1 / 30, 1 / 60, 1 / 120 } do
		for i = 1, 100 do
			Towels.step(rails, CFrame.new(0, math.min(i * dt, 0.2) * 8, 0), dt, false, bones)
			if i == math.floor(0.2 / dt) then
				assert(rails[1].a[3] < -0.04, "the end never followed the grip")
			end
		end
		assert(math.abs(rails[2].a[3]) < 0.002, "the hot towel never settled")
	end
	for _, angle in { DROP, 0, LIMIT } do
		local deltas = {}
		for i, b in data.bones do
			local pivot = CFrame.new(b.position)
			local turn = if i == 1 then CFrame.identity else CFrame.Angles(angle, 0, 0)
			deltas[b.name] = (deltas[b.parent] or CFrame.identity) * pivot * turn * pivot:Inverse()
		end
		for i, skin in data.skin do
			local p = Vector3.zero
			for j, id in skin.ids do
				p += (deltas[data.bones[id].name] * data.positions[i]) * skin.weights[j]
			end
			assert((p - p:Max(LO):Min(HI)).Magnitude < 0.0001, "towel left its contact bounds")
		end
	end
	return true
end

return Towels
