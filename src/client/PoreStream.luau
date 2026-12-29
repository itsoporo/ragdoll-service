-- PoreStream: what comes out of the pores. Each plug stretches out like a noodle, snaps free, shoots up the clear nozzle and
-- lands in the wand's chamber, which fills as the field empties. Private to Pores, except dress() (Tools builds the wand with it).
--   PoreStream.dress(model, tip) -> rig        clear nozzle and chamber on any tool model in tool space (-Z = working end)
--   PoreStream.lean(eye, left, off, n) -> dir which way a hand holds it so that it lies beside the pores, not over them
--   rig:fill(share, layer)                     how full the chamber looks (0..1) and the colour of its ring
--   PoreStream.new(view) -> stream   stream:launch(spot, i, layer, delay, share) -> bool   stream:update(world)
--   stream.onSnap(pos, layer)  stream.onLand(pos)      sounds (Pores)
--   PoreStream.color(i, layer) -> Color3       plug i of that layer, 1 = the top one
-- One part per plug from a pool, at most Quality "plugs" in the air; the rest of a burst just leaves its hole. Partners need no
-- wiring: a plug goes to whichever dressed wand has its nozzle over it (theirs too), and straight up if there is none.
local Workspace = game:GetService("Workspace")
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local PoreStream = {}
PoreStream.__index = PoreStream
local Rig = {}
Rig.__index = Rig

local C, V = Color3.fromRGB, Vector3.new
local LEMON, MINT, ROSE, SKY, GRAPE, ORANGE = C(255, 218, 74), C(70, 214, 160), C(255, 92, 158), C(72, 182, 255), C(156, 102, 255), C(255, 134, 48)
PoreStream.PALETTE = { { LEMON, MINT, ORANGE }, { ROSE, SKY, LEMON }, { GRAPE, MINT, ORANGE, ROSE }, { C(255, 200, 40), C(255, 232, 130), C(255, 250, 225) } }
-- per layer: how thick a plug is, how far it stretches before it lets go (studs)
local THICK, LONG = { 0.025, 0.028, 0.04, 0.032 }, { 0.1, 0.13, 0.16, 0.2 }
PoreStream.STRETCH, PoreStream.FLY = 0.24, 0.32 -- seconds
local STRETCH, FLY = PoreStream.STRETCH, PoreStream.FLY
local REACH = 0.6 -- a wand further than this from a pore is not the one pulling it
local BACK, FRONT, RADIUS = -0.18, -0.49, 0.15 -- the chamber along the wand
local clamp, sin, min = math.clamp, math.sin, math.min

local function hash(i: number, k: number): number
	local n = sin(i * 12.9898 + k * 78.233) * 43758.5453
	return n - math.floor(n)
end

function PoreStream.color(i: number, layer: number): Color3
	local set = PoreStream.PALETTE[layer]
	return set[math.floor(hash(i, layer) * #set) + 1]
end

local function part(props): BasePart
	local p = Instance.new("Part")
	p.Material, p.Shape = Enum.Material.SmoothPlastic, Enum.PartType.Ball
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

-- A bent little sausage along X, one mesh for every plug and pellet (frozen: no editable budget). Cylinders until it is there.
local noodle: BasePart? = nil
function PoreStream.sausage()
	local d = { positions = {}, normals = {}, uvs = {}, colors = {}, tris = {}, tags = {}, bones = {} }
	local RINGS, SIDES = 9, 7
	for r = 0, RINGS do
		local a = r / RINGS * math.pi
		local x, wide = -0.5 * math.cos(a), sin(a) ^ 0.45 -- blunt round ends
		for s = 0, SIDES - 1 do
			local b = s / SIDES * 2 * math.pi
			local out = V(0, math.cos(b), sin(b))
			table.insert(d.positions, V(x, 0.14 * sin(x * 5.5), 0) + out * 0.36 * wide)
			table.insert(d.normals, (out * wide + V(-math.cos(a) * 0.6, 0, 0)).Unit)
			table.insert(d.uvs, Vector2.zero)
			table.insert(d.colors, Color3.new(1, 1, 1))
			table.insert(d.tags, "plug")
			if r > 0 then
				local i, j = r * SIDES + s + 1, r * SIDES + (s + 1) % SIDES + 1
				table.insert(d.tris, { i - SIDES, j - SIDES, i })
				table.insert(d.tris, { i, j - SIDES, j })
			end
		end
	end
	return d
end
task.spawn(function()
	local built = MeshBuilder.build(PoreStream.sausage(), { name = "Plug", rigid = true, static = true })
	if built and not built.mesh then
		noodle = built.part
	elseif built then -- not frozen: it would hold memory the customers need
		built.part:Destroy()
		built.mesh:Destroy()
	end
end)

local function newPlug(): BasePart
	if noodle then
		local p = noodle:Clone()
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		return p
	end
	return part({ Name = "Plug", Shape = Enum.PartType.Cylinder })
end

----------------------------------------------------------------------------------------------------
-- The wand's clear end
local rigs = {}

function PoreStream.dress(model: Model, tip: Vector3, modelled: boolean?)
	local ring = {}
	if modelled then
		-- The clear cup and hollow chamber are already in the mesh. Keep the same live layer indicator.
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") and p.Material == Enum.Material.Neon then
				p.Name = "Plug"
				table.insert(ring, p)
			end
		end
	else
		local CYL, z = Enum.PartType.Cylinder, tip.Z
		local along = CFrame.Angles(0, math.pi / 2, 0) -- cylinder axis X -> Z
		local function clear(from: number, to: number, r: number, see: number)
			part({ Shape = CYL, Size = V(to - from, 2 * r, 2 * r), CFrame = along + V(tip.X, tip.Y, (from + to) / 2), Color = C(214, 242, 255), Transparency = see, CanQuery = r == RADIUS, Parent = model })
		end
		-- a bell (State.VAC.radius reaches a little past its lip), a throat, the chamber
		clear(z + 0.005, z + 0.03, 0.12, 0.92) -- next to nothing: the pores being pulled are behind it
		clear(z + 0.03, z + 0.055, 0.09, 0.9)
		clear(z + 0.055, FRONT, 0.055, 0.8)
		clear(FRONT, BACK, RADIUS, 0.8)
		for i = 1, 24 do -- the lip of the bell and the light round the chamber: a cylinder would close them, and hide what is inside
			local lip = i <= 12
			local r = if lip then 0.12 else RADIUS
			local p = part({ Shape = Enum.PartType.Block, Name = "Plug", Size = V(r * 0.54, if lip then 0.009 else 0.013, if lip then 0.009 else 0.035), Color = if lip then C(240, 252, 255) else MINT, Parent = model,
				CFrame = CFrame.new(tip.X, tip.Y, if lip then z + 0.006 else BACK) * CFrame.Angles(0, 0, i * math.pi / 6) * CFrame.new(0, r, 0) })
			if not lip then
				p.Material = Enum.Material.Neon
				table.insert(ring, p)
			end
		end
	end
	local rig = setmetatable({ model = model, tip = tip, ring = ring, beads = {}, shown = 0 }, Rig)
	table.insert(rigs, rig)
	return rig
end

-- In from the hand's own side, a little from below and standing off the skin: chamber, glove and hose were between the eye and the pores.
-- off = from the middle of the head to the pore, n = out of the skin there.
function PoreStream.lean(eye: CFrame, left: boolean?, off: Vector3, n: Vector3): Vector3
	local side = if left then -1 else 1
	local over = clamp(-2.5 * side * off:Dot(eye.RightVector), 0, 1) -- the far cheek: up from the chin instead of across the nose
	return -(eye:VectorToWorldSpace(V(side * (0.9 - 0.6 * over), -0.35 - 0.55 * over, 0.3)) + n * 0.35).Unit
end

-- The dressed wand whose nozzle is over this point, if any.
local function rigNear(at: Vector3)
	local best, bd = nil, REACH
	for k = #rigs, 1, -1 do
		local r = rigs[k]
		if not r.model.Parent then
			table.remove(rigs, k) -- a remote hand put it away
		else
			local d = (r.model:GetPivot() * r.tip - at).Magnitude
			if d < bd then
				best, bd = r, d
			end
		end
	end
	return best
end

-- Seven to a slice (one in the middle), slices from the filter forward: packed the way suction packs them, whichever way is down.
function Rig:fill(share: number, layer: number)
	local most = Quality.get("beads")
	local n = math.ceil(clamp(share, 0, 1) * most)
	local slices = math.ceil(most / 7)
	local deep = (BACK - FRONT - 0.05) / slices
	for k = #self.beads + 1, n do
		local slot, slice = (k - 1) % 7, (k - 1) // 7
		local ang = (slot + slice * 0.5 + hash(k, 1) * 0.3) * math.pi / 3
		local r = if slot == 0 then 0 else RADIUS - 0.062
		local size = 0.075 + 0.02 * hash(k, 2) + math.max(deep - 0.06, 0) * 0.5
		local p = newPlug()
		p.Size = V(size * 1.35, size, size)
		p.CFrame = self.model:GetPivot() * CFrame.new(self.tip.X + math.cos(ang) * r, self.tip.Y + sin(ang) * r, BACK - 0.03 - (slice + 0.5) * deep)
			* CFrame.Angles(hash(k, 3) * 6, hash(k, 4) * 6, hash(k, 5) * 6)
		p.Color = PoreStream.color(k, min((k - 1) * #PoreStream.PALETTE // most + 1, #PoreStream.PALETTE)) -- as they came: strata
		p.Parent = self.model
		self.beads[k] = p
	end
	if n ~= self.shown then
		for k, p in self.beads do
			p.Transparency = if k <= n then 0 else 1
		end
		self.shown = n
		for _, p in self.ring do
			p.Color = PoreStream.PALETTE[layer][1]
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Plugs in the air
function PoreStream.new(view)
	return setmetatable({ view = view, plugs = {}, spare = {} }, PoreStream)
end

-- spot = { pos, n } in bind space (Pores.spots). share = how full the chamber is once this one is in.
function PoreStream:launch(spot, i: number, layer: number, delay: number, share: number): boolean
	if #self.plugs >= Quality.get("plugs") then
		return false
	end
	local p = table.remove(self.spare) or newPlug()
	p.Color, p.Transparency = PoreStream.color(i, layer), 1
	p.Parent = self.view.model
	table.insert(self.plugs, { part = p, spot = spot, seed = i, layer = layer, t0 = self.view.t + delay, share = share, size = 0.85 + 0.3 * hash(i, 7) })
	return true
end

local function along(at: Vector3, dir: Vector3): CFrame
	return CFrame.fromMatrix(at, dir, dir:Cross(if math.abs(dir.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis).Unit)
end

-- Where a plug is `age` seconds in: its CFrame (X along it), length and thickness. base, n = its pore and the way out, in the world;
-- to = the wand's pivot, mouth = its nozzle there.
function PoreStream.pose(pl, age: number, base: Vector3, n: Vector3, to: CFrame?, mouth: Vector3?)
	local thick = THICK[pl.layer] * pl.size
	local u = min(age / STRETCH, 1)
	-- drawn out: slow strain, then all at once; thinner as it goes, trembling just before it lets go
	local inside = if to and mouth then to * (mouth + V(0, 0, 0.14)) else base + n
	local gap = (inside - base).Magnitude
	local pull = (inside - base) / gap
	local long = clamp(gap * 0.7, LONG[pl.layer], 1.8 * LONG[pl.layer]) * pl.size -- a nozzle that moves on drags it out further
	local dir = n:Lerp(pull, 0.85 * u)
	dir += dir:Cross(pull + V(0.1, 0.2, 0)) * (sin(age * 75 + pl.seed) * 0.35 * u * u)
	dir = dir.Unit
	local len = thick + (long - thick) * u * u
	if age < STRETCH then
		return along(base + dir * (len * 0.5 - 0.004), dir), len, thick * (1.1 - 0.35 * u)
	end
	local v = min((age - STRETCH) / FLY, 1)
	-- free: it springs back into a fat bean, then streaks off
	local fat = thick * (1.2 + 0.5 * math.exp(-v * 9) * math.cos(v * 26))
	local bean = thick * 1.7 + (long - thick) * 0.5 * sin(v * math.pi)
	local from = base + dir * (len * 0.6)
	if not (to and mouth) then -- nobody's nozzle: straight up and gone
		return along(from + n * (0.3 * v), dir), bean * (1 - v), fat * (1 - v)
	end
	local e = v ^ 1.4
	local a, b, c = to:PointToObjectSpace(from), mouth + V(0, 0, 0.1), V(mouth.X, mouth.Y, BACK - 0.06 - 0.22 * (1 - pl.share))
	local spin = v * 11 + pl.seed
	local swirl = V(math.cos(spin), sin(spin), 0) * (0.045 * sin(v * math.pi))
	local at = a * ((1 - e) * (1 - e)) + b * (2 * e * (1 - e)) + c * (e * e) + swirl
	local way = (b - a) * (1 - e) + (c - b) * e
	return along(to * at, (to:VectorToWorldSpace(way) + V(0, 1e-4, 0)).Unit), bean, fat
end

local parts, cfs = {}, {}
-- world(spot) -> CFrame carrying bind space to where that bit of skin is now
function PoreStream:update(world)
	local now = self.view.t
	table.clear(parts)
	table.clear(cfs)
	for q = #self.plugs, 1, -1 do
		local pl = self.plugs[q]
		local age, p = now - pl.t0, pl.part
		if age < 0 then
			continue
		end
		local w = world(pl.spot)
		local base = w * pl.spot.pos
		if not pl.seen then
			pl.seen, p.Transparency, pl.rig = true, 0, rigNear(base)
		end
		local rig = pl.rig
		if rig and not rig.model.Parent then
			rig, pl.rig = nil, nil
		end
		if age >= STRETCH + FLY then
			p.Transparency = 1
			table.insert(self.spare, p)
			table.remove(self.plugs, q)
			if rig then
				rig:fill(pl.share, pl.layer)
				self.onLand(base)
			end
			continue
		end
		if age >= STRETCH and not pl.free then
			pl.free = true
			self.onSnap(base, pl.layer)
		end
		local cf, len, thick = PoreStream.pose(pl, age, base, w:VectorToWorldSpace(pl.spot.n), rig and rig.model:GetPivot(), rig and rig.tip)
		p.Size = V(len, thick, thick)
		table.insert(parts, p)
		table.insert(cfs, cf)
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return PoreStream
