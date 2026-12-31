-- PlugsWear: the two golden plugs in a customer's nostrils while Nose Plugs hold (client/NosePlugs has the time). Private to CustomerView.
--   PlugsWear.new(view) -> wear, :update() every frame once the bones and the jelly are posed. The parts live in view.model and go with it.
--   PlugsWear.frames(wear) -> { CFrame, CFrame }   pure: each nostril now, in the seat frame (view.cf), +Y up the nose
-- A plug follows the skin round its nostril (eight points of its edge), by the same bones and jelly that draw it. One frozen mesh for everybody
-- (tools/blender/nose_plug.py), and no ray meets it.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MeshData = require(Shared:WaitForChild("MeshData"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local NosePlugs = require(script.Parent:WaitForChild("NosePlugs"))

local PlugsWear = {}
PlugsWear.__index = PlugsWear

local V = Vector3.new
-- The edge of the right nostril on the base head (tools/blender/build_head.py nostR): towards the middle, outer side, front, back.
local EDGE = { V(0.045, 2.577, -1.075), V(0.137, 2.593, -1.075), V(0.085, 2.585, -1.12), V(0.087, 2.56, -1.045) }
local WIDE, FLANGE = 0.085, 0.13 -- how wide that is, on average, and the plug at its widest
local LEAN = math.rad(8) -- the plugs point this much further forward than the nostril: clear of the upper lip
local POP, LATER, FROM = 0.32, 0.09, 0.3 -- seconds of the pop-in, between the two, and studs below the nostril where it starts
PlugsWear.POP = POP + LATER

local template: { part: MeshPart, size: Vector3, middle: CFrame }?
local building, triedAt = false, -10

local function build()
	building, triedAt = true, os.clock()
	local ok, made = pcall(function()
		return MeshBuilder.build(MeshData.decode(require(Shared:WaitForChild("meshes"):WaitForChild("NosePlug"))), { name = "NosePlug", rigid = true, static = true })
	end)
	building = false
	if not ok or not made then
		warn("[PlugsWear]", made)
	elseif made.mesh then -- not frozen: it would hold memory the customers need
		made.part:Destroy()
		made.mesh:Destroy()
	else
		local part = made.part
		part.CanQuery, part.CanTouch, part.CastShadow = false, false, false
		part.Material, part.Reflectance = Enum.Material.Metal, 0.08 -- (as Jewelry's gold)
		template = { part = part, size = part.Size, middle = CFrame.new(made.center) }
	end
end

function PlugsWear.new(view)
	local d = view.decoded
	local base = d.base or d
	local self = setmetatable({ view = view, rims = {}, scale = {}, came = NosePlugs.left() > 0 }, PlugsWear)
	for side = 1, 2 do
		local points, share, at = {}, {}, {}
		for k, p in EDGE do
			p = if side == 1 then V(-p.X, p.Y, p.Z) else p
			local a, b, da, db = 1, 1, math.huge, math.huge
			for v, q in base.positions do
				local far = (q - p).Magnitude
				if far < da then
					a, b, da, db = v, a, far, da
				elseif far < db then
					b, db = v, far
				end
			end
			at[k] = (d.positions[a] + d.positions[b]) / 2
			for _, v in { a, b } do
				table.insert(points, v)
			end
		end
		for _, v in points do
			for i, bone in d.skin[v].ids do
				share[bone] = (share[bone] or 0) + d.skin[v].weights[i] / #points
			end
		end
		local across, back = at[2] - at[1], at[4] - at[3]
		self.scale[side] = math.clamp(math.sqrt(across.Magnitude * back.Magnitude) / WIDE, 0.8, 1.6)
		across = across.Unit * (if side == 1 then -1 else 1)
		self.rims[side] = { points = points, share = share, rest = CFrame.fromMatrix((at[1] + at[2] + at[3] + at[4]) / 4, across, back:Cross(across).Unit) * CFrame.Angles(LEAN, 0, 0) }
	end
	local room = (self.rims[1].rest.Position - self.rims[2].rest.Position).Magnitude / FLANGE -- on a narrow nose they stand side by side, not in each other
	for side, k in self.scale do
		self.scale[side] = math.min(k, room)
	end
	return self
end

function PlugsWear:frames(): { CFrame }
	local view, out = self.view, {}
	local soft = if view.soft and view.soft.shown then view.soft else nil -- (asleep, the still face is drawn)
	for side, rim in self.rims do
		local rest, push = rim.rest, Vector3.zero
		for _, v in if soft then rim.points else {} do
			push += soft:offset(v) / #rim.points
		end
		-- the blend of bones the skin itself gets; its turn is taken from the bones too: a rim pinched shut has no direction of its own
		local at, right, up = Vector3.zero, Vector3.zero, Vector3.zero
		for bone, w in rim.share do
			local dl = view.bones[bone].dl
			at += dl * (rest.Position + push) * w
			right += dl:VectorToWorldSpace(rest.RightVector) * w
			up += dl:VectorToWorldSpace(rest.UpVector) * w
		end
		out[side] = CFrame.fromMatrix(at, right.Unit, (up - right * (up:Dot(right) / right:Dot(right))).Unit)
	end
	return out
end

function PlugsWear:update()
	if NosePlugs.left() <= 0 then
		self.came = false
		if self.parts then
			for _, part in self.parts do
				part:Destroy()
			end
			self.parts = nil
		end
		return
	elseif not template then
		if not building and os.clock() - triedAt > 3 then
			task.spawn(build) -- yields
		end
		return
	end
	local now, plug = os.clock(), template
	if not self.parts then
		self.parts = { plug.part:Clone(), plug.part:Clone() }
		self.since = if self.came or GuiService.ReducedMotionEnabled then -math.huge else now -- (whoever came in with them just has them)
		for side, part in self.parts do
			part.Size = plug.size * self.scale[side]
			part.Parent = self.view.model
		end
		self.moving = true
	end
	local cfs, moving = self:frames(), self.moving
	self.moving = moving and now - self.since < PlugsWear.POP -- (the last step draws them at their full size)
	for side, cf in cfs do
		local size, below = self.scale[side], 0
		if moving then
			local t = math.clamp((now - self.since - LATER * (side - 1)) / POP, 0, 1)
			below = FROM * (1 - math.min(t / 0.6, 1)) ^ 2 -- up it goes, and swells as it is stopped
			size *= math.max(0.05, math.min(t / 0.3, 1) + (if t > 0.6 then 0.35 * math.sin((t - 0.6) / 0.4 * math.pi) else 0))
			self.parts[side].Size = plug.size * size
		end
		cfs[side] = self.view.cf * cf * CFrame.new(0, -below, 0) * CFrame.new(plug.middle.Position * size)
	end
	Workspace:BulkMoveTo(self.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

return PlugsWear
