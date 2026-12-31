-- Shed: the cut hair lying on a customer's cape, shoulders and lap (view.shed). What lies where comes from the state alone
-- (CustomerState.fallen minus swept, on the spots of shared/Clippings), so partners and late joiners see the same heaps.
-- One heap per spot at most, all clones of one frozen mesh. They ride on the cloth: each is tied to the point of the body or
-- cape mesh under it, and follows the bones that move that point.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Clippings = require(Shared:WaitForChild("Clippings"))
local State = require(Shared:WaitForChild("CustomerState"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local Shed = {}
Shed.__index = Shed

local LAND = 0.45 -- seconds a lock falls before the heap under it grows (Hair draws the fall)
local FLIGHT = 0.9
local FULL = 7 -- cells' worth of hair that makes the biggest heap
local WIDTH = 0.5 -- of the biggest heap, studs

----------------------------------------------------------------------------------------------------
-- The heap: curved locks thrown on top of each other, 1 stud wide, lying on y = 0. Darker and lighter ones, or it reads as a stain.
function Shed.heap()
	local rng = Random.new(4)
	local d = { positions = {}, normals = {}, colors = {}, uvs = {}, tags = {}, tris = {}, bones = {} }
	for k = 1, 11 do
		local yaw, curl = k * 2.4 + rng:NextNumber(-0.4, 0.4), rng:NextNumber(0.4, 1.7) * (if k % 2 == 0 then 1 else -1)
		local shade, long, wide = rng:NextNumber(0.62, 1), rng:NextNumber(0.55, 0.95), rng:NextNumber(0.05, 0.08)
		local at = CFrame.new(rng:NextNumber(-0.2, 0.2), 0.03 + 0.016 * k, rng:NextNumber(-0.2, 0.2)) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, long / 2)
		local first, p, heading = #d.positions, Vector3.zero, -curl / 2
		for i = 0, 5 do
			local t = i / 5
			local way = Vector3.new(math.sin(heading), 0, -math.cos(heading))
			local side = Vector3.new(way.Z, 0, -way.X) * wide * math.max(0.08, math.sin(math.pi * (0.12 + 0.88 * t)) ^ 0.6)
			local lift = Vector3.yAxis * (0.1 * math.sin(math.pi * t) - at.Y * t * t) -- the ends reach the cloth
			for x = -1, 1 do
				table.insert(d.positions, at * (p + lift + side * x + Vector3.yAxis * (if x == 0 then wide * 0.7 else 0)))
				table.insert(d.normals, at:VectorToWorldSpace((side.Unit * x + Vector3.yAxis * 0.8).Unit))
				table.insert(d.colors, Color3.new(shade, shade, shade))
				table.insert(d.uvs, Vector2.zero)
				table.insert(d.tags, "hair")
			end
			if i < 5 then
				for x = 1, 2 do
					local a = first + i * 3 + x
					table.insert(d.tris, { a, a + 3, a + 1 })
					table.insert(d.tris, { a + 1, a + 3, a + 4 })
				end
			end
			p += way * long / 5
			heading += curl / 5
		end
	end
	return d
end

local template: BasePart? = nil
local asked = false
local function build()
	asked = true
	local ok, b = pcall(function()
		local d = Shed.heap()
		return MeshBuilder.build(d, { name = "Clippings", tris = d.tris, rigid = true, static = true })
	end)
	local part: BasePart
	if ok and b and not b.mesh then
		part = b.part
		part.DoubleSided = true
	else -- no room for the mesh: a flat mat of hair
		if ok and b then
			b.part:Destroy()
			b.mesh:Destroy()
		end
		part = Instance.new("Part")
		part.Name, part.Material = "Clippings", Enum.Material.Fabric
		part.Size = Vector3.new(0.9, 0.2, 0.7)
	end
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	template = part
end

----------------------------------------------------------------------------------------------------
function Shed.new(view)
	local self = setmetatable({
		view = view, heaps = {}, room = table.create(#Clippings.SPOTS, 0), p = {}, n = {}, on = nil, key = nil, lying = 0,
		wind = nil, -- { dir (world), power, at }: whoever sweeps here says which way it goes; for the others it just flies off
		parts = {}, cfs = {}, color = if view.hair then view.hair.color else view.order.look.hair,
	}, Shed)
	self.pile = Instance.new("Model")
	self.pile.Name = "Clippings"
	if Quality.tier ~= "low" then -- a thin line round the heaps for whoever can sweep them: blond hair on a cream towel was lost
		local c, glow = self.color, Instance.new("Highlight")
		glow.OutlineColor = if 0.3 * c.R + 0.59 * c.G + 0.11 * c.B > 0.45 then Color3.fromRGB(70, 40, 60) else Color3.fromRGB(255, 245, 225)
		glow.FillTransparency, glow.OutlineTransparency, glow.DepthMode = 1, 0.35, Enum.HighlightDepthMode.Occluded
		glow.Enabled = false
		glow.Parent = self.pile
		self.glow = glow
	end
	self.pile.Parent = view.model
	for _, s in view.state.spotOf do
		self.room[s] += 1
	end
	self:_pose()
	self:sync()
	return self
end

-- After a cut or a sweep: heaps grow, or fly.
function Shed:sync()
	local state, now, first = self.view.state, self.view.t, next(self.heaps) == nil
	self.lying = 0
	for s, amount in State.fallen(state) do
		local loose = amount - state.swept[s]
		local h = self.heaps[s]
		if loose > 0.05 then
			self.lying += 1
			if not h then
				h = { size = 0, work = 0, stir = 0, yaw = s * 2.4, shade = (s * 0.618 % 1 - 0.5) * 0.3 }
				self.heaps[s] = h
			end
			h.want = 0.45 + 0.55 * math.min(1, loose / math.min(FULL, 0.7 * self.room[s])) ^ 0.5
			h.from = if first then now else now + LAND
		elseif h and h.want then
			h.want, h.work = nil, 0
			if h.part and h.size > 0.05 then
				local wind = self.wind
				local dir = if wind and now - wind.at < 0.3 then wind.dir * wind.power else self.view.cf:VectorToWorldSpace(Vector3.new(self.p[s].X, 0.6, self.p[s].Z)) * 2
				h.fly = { p = h.part.Position, t = 0, size = h.size, v = dir + Vector3.new(math.random() - 0.5, 1 + math.random() * 1.5, math.random() - 0.5) * 2 }
			end
			h.size = 0
		end
	end
	if self.lying > 0 and not asked then
		task.spawn(build)
	end
end

-- What each spot lies on. Takes a while (it goes through all the cloth), so: spread over frames, and only for another cape or chair.
function Shed:_snap()
	local body = self.view.body
	local key = `{body.capeId} {body.chair}`
	if self.key == key or self.busy or (body.capeId ~= nil and not body.capeSet) then
		return
	end
	self.busy = true
	task.spawn(function()
		local layers = body:cloths()
		local on = Clippings.snap(layers, Quality.yieldSlice)
		self.on, self.key, self.busy = on, key, false
	end)
end

function Shed:_pose()
	local body = self.view.body
	local layers = if self.on and body then body:cloths() else nil
	for s, spot in Clippings.SPOTS do
		local q = self.on and self.on[s]
		if q and layers and layers[q.layer] then
			self.p[s], self.n[s] = Clippings.posed(q.at, layers[q.layer].moves)
		else
			self.p[s], self.n[s] = Vector3.new(spot[1], if spot[3] then Clippings.LAP else Clippings.TOP, spot[2]), Vector3.yAxis
		end
	end
end

function Shed:update(dt: number)
	local view = self.view
	local away = (view.motion ~= nil and view.motion.root ~= nil) or (view.body ~= nil and view.body.bare == true)
	local aiming = view.t - (self.aimedAt or -1) < 0.5
	if self.glow then
		self.glow.Enabled = aiming and self.lying > 0 and not away and not view.order.noSweep
	end
	if view.body and (self.lying > 0 or aiming) and not away then
		self:_snap()
	end
	if next(self.heaps) == nil and not aiming then
		return
	end
	if self.lying > 0 or aiming then
		self:_pose()
	end
	local parts, cfs = self.parts, self.cfs
	table.clear(parts)
	table.clear(cfs)
	for s, h in self.heaps do
		if h.want and not template then
			continue
		end
		if h.want and view.t >= h.from and not h.fly then
			h.size += math.clamp(h.want - h.size, -dt * 3, dt * 3)
		end
		h.stir = math.max(0, h.stir - dt * 5)
		local fly = h.fly
		local size, cf = h.size * (1 - 0.35 * h.work), nil
		if fly then
			fly.t += dt
			fly.v = (fly.v + Vector3.new(0, -9 * dt, 0)) * math.max(0, 1 - 1.2 * dt)
			fly.p += fly.v * dt
			size = fly.size * (1 - (fly.t / FLIGHT) ^ 3)
			cf = CFrame.new(fly.p) * CFrame.Angles(fly.t * 7, h.yaw, fly.t * 5)
			if fly.t >= FLIGHT then
				h.fly = nil
			end
		elseif size > 0.02 then
			local up = (self.n[s] + Vector3.yAxis).Unit
			local flat = up:Cross(Vector3.new(math.cos(h.yaw), 0, math.sin(h.yaw))).Unit
			cf = view.cf * CFrame.fromMatrix(self.p[s] + up * 0.015, flat:Cross(up), up)
			if h.stir > 0 then -- the strokes and the wind tug at it before it lets go
				local t = view.t * 45 + s * 3
				cf += (self.wind and self.wind.dir or Vector3.zero) * h.stir * (0.05 + 0.03 * math.sin(t))
				cf *= CFrame.Angles(0.25 * h.stir * math.sin(t * 0.8), 0.3 * h.stir * math.sin(t * 0.5), 0.25 * h.stir * math.cos(t))
			end
		end
		local part = h.part
		if not part and cf and template then
			part = template:Clone()
			part.Color = self.color:Lerp(if h.shade > 0 then Color3.new(1, 1, 1) else Color3.new(), math.abs(h.shade))
			part.Parent = self.pile
			h.part, h.base = part, template.Size * WIDTH
		end
		if part then
			local show = cf ~= nil and size > 0.02 and not away
			if show ~= h.shown then
				h.shown = show
				part.Transparency = if show then 0 else 1
			end
			if show then
				if math.abs(size - (h.drawn or 0)) > 0.01 then
					h.drawn = size
					part.Size = h.base * size
				end
				table.insert(parts, part)
				table.insert(cfs, cf * CFrame.new(0, part.Size.Y * 0.5, 0))
			end
		end
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

----------------------------------------------------------------------------------------------------
-- For the sweeping tools

-- The clothes under a camera ray, like CustomerView:raycast (tag "cloth"), or nil.
function Shed:hit(origin: Vector3, dir: Vector3)
	self.aimedAt = self.view.t
	local cf, d = self.view.cf, dir.Unit
	local o, way = cf:PointToObjectSpace(origin), cf:VectorToObjectSpace(d)
	local best, sum, depth, n = math.huge, 0, 0, Vector3.zero
	for s, p in self.p do
		local t = (p - o):Dot(way)
		local off = (o + way * t - p).Magnitude
		local w = 1 / (off * off + 0.02) ^ 2 -- the heights in between: mostly those of the nearest spots
		best, sum, depth, n = math.min(best, off), sum + w, depth + w * t, n + self.n[s] * w
	end
	if best > 0.5 then
		return nil
	end
	depth /= sum
	return { pos = origin + d * depth, normal = cf:VectorToWorldSpace((n / sum + Vector3.yAxis * 0.2).Unit), tag = "cloth", dist = depth, ray = d }
end

-- Heaps within radius of a hit, seen from the camera: hair just behind the shoulder counts as under the brush.
function Shed:near(hit, radius: number): { number }
	local cf, out = self.view.cf, {}
	for s, h in self.heaps do
		if h.want then
			local off = cf * self.p[s] - hit.pos
			local deep = off:Dot(hit.ray)
			if math.abs(deep) < 1 and (off - hit.ray * deep).Magnitude < radius then
				table.insert(out, s)
			end
		end
	end
	return out
end

-- share = how much of the work of getting it off this frame does. Returns true once it is loose: then send the sweep.
function Shed:work(s: number, share: number): boolean
	local h = self.heaps[s]
	h.stir = 1
	h.work = math.min(1, h.work + share)
	return h.work >= 1
end

-- Height of the clothes under a world point: where Hair's falling locks land.
function Shed:under(pos: Vector3): number?
	local at = self.view.cf:PointToObjectSpace(pos)
	local best, y = 0.4, nil
	for _, p in self.p do
		local d = Vector2.new(at.X - p.X, at.Z - p.Z).Magnitude
		if d < best and p.Y < at.Y then
			best, y = d, p.Y
		end
	end
	return if y then pos.Y - at.Y + y else nil
end

return Shed
