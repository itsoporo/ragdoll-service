-- Accessories: hats, glasses, earrings and facial hair from Shared.Looks, built once per customer as tiny
-- EditableMesh MeshParts (earrings are two Parts). They ride their bone each frame (update) and the hat and
-- glasses fly off with real client physics when the customer is slapped or bumped hard (hit). Not queried by
-- raycasts. Owned by the Variety work; CustomerView calls new/update/hit/destroy. Sheet: design/png/05_variety.png.
local AssetService = game:GetService("AssetService")
local Workspace = game:GetService("Workspace")

local Variety = require(script.Parent:WaitForChild("Variety"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Accessories = {}
Accessories.__index = Accessories

local V = Vector3.new
local abs, cos, sin, rad, pi, max, min = math.abs, math.cos, math.sin, math.rad, math.pi, math.max, math.min
local KNOCK = { hat = 10, glasses = 20 } -- bump speed (studs/s) that sends it flying; a slap always does
local MAX_BEARD_CARDS = 700

----------------------------------------------------------------------------------------------------
-- Tiny mesh builder (data space, per-vertex normal and colour)

local function newMesh()
	return { pos = {}, nrm = {}, col = {}, tris = {} }
end

local function vert(m, p: Vector3, n: Vector3, c: Color3): number
	local i = #m.pos + 1
	m.pos[i], m.nrm[i], m.col[i] = p, n, c
	return i
end

local function quad(m, a, b, c, d)
	table.insert(m.tris, { a, b, c })
	table.insert(m.tris, { a, c, d })
end

-- Tube along a polyline (closed = loop). `ref` should be off the path's tangents (plane normal for loops).
local function tube(m, pts, closed: boolean, r: number, color: Color3, ref: Vector3, sides: number?)
	sides = sides or 6
	local n, first = #pts, {}
	for i = 1, n do
		local prev = pts[i - 1] or (if closed then pts[n] else pts[i])
		local nxt = pts[i + 1] or (if closed then pts[1] else pts[i])
		local t = (nxt - prev).Unit
		local u = t:Cross(ref)
		u = if u.Magnitude > 1e-4 then u.Unit else t:Cross(Vector3.xAxis).Unit
		local w = t:Cross(u)
		first[i] = #m.pos + 1
		for s = 0, sides - 1 do
			local a = s / sides * 2 * pi
			local d = u * cos(a) + w * sin(a)
			vert(m, pts[i] + d * r, d, color)
		end
	end
	for i = 1, if closed then n else n - 1 do
		local a0, b0 = first[i], first[i % n + 1]
		for s = 0, sides - 1 do
			local s1 = (s + 1) % sides
			quad(m, a0 + s, a0 + s1, b0 + s1, b0 + s)
		end
	end
end

-- Surface of revolution about cf's Y axis; profile = { {r, y, color}, ... } from the outer bottom inwards.
local function lathe(m, cf: CFrame, profile, sides: number)
	local first = {}
	for i, pr in profile do
		local a, b = profile[i - 1] or pr, profile[i + 1] or pr
		local dr, dy = b[1] - a[1], b[2] - a[2]
		local len = math.sqrt(dr * dr + dy * dy)
		local nr, ny = if len > 1e-6 then dy / len else 0, if len > 1e-6 then -dr / len else 1
		first[i] = #m.pos + 1
		for s = 0, sides - 1 do
			local ang = s / sides * 2 * pi
			local c, sn = cos(ang), sin(ang)
			vert(m, cf * V(pr[1] * c, pr[2], pr[1] * sn), cf:VectorToWorldSpace(V(nr * c, ny, nr * sn)), pr[3])
		end
	end
	for i = 1, #profile - 1 do
		local a0, b0 = first[i], first[i + 1]
		for s = 0, sides - 1 do
			local s1 = (s + 1) % sides
			quad(m, a0 + s, a0 + s1, b0 + s1, b0 + s)
		end
	end
end

local function disc(m, centre: Vector3, pts, n: Vector3, color: Color3)
	local c = vert(m, centre, n, color)
	local first = #m.pos + 1
	for _, p in pts do
		vert(m, p, n, color)
	end
	for i = 0, #pts - 1 do
		table.insert(m.tris, { c, first + i, first + (i + 1) % #pts })
	end
end

local function build(m, name: string)
	if #m.tris == 0 then
		return nil
	end
	local ok, em = pcall(AssetService.CreateEditableMesh, AssetService)
	if not ok or not em then
		return nil -- memory budget: skip the accessory
	end
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in m.pos do
		lo, hi = lo:Min(p), hi:Max(p)
	end
	local center = (lo + hi) * 0.5
	local okBuild = pcall(function()
		local vid, nid, cid = {}, {}, {}
		for i, p in m.pos do
			vid[i], nid[i], cid[i] = em:AddVertex(p - center), em:AddNormal(m.nrm[i]), em:AddColor(m.col[i], 1)
		end
		for _, t in m.tris do
			local f = em:AddTriangle(vid[t[1]], vid[t[2]], vid[t[3]])
			em:SetFaceNormals(f, { nid[t[1]], nid[t[2]], nid[t[3]] })
			em:SetFaceColors(f, { cid[t[1]], cid[t[2]], cid[t[3]] })
		end
	end)
	local okPart, part
	if okBuild then
		okPart, part = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(em), {
			CollisionFidelity = Enum.CollisionFidelity.Box,
		})
	end
	if not (okPart and part) then
		em:Destroy()
		return nil
	end
	part.Name = name
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.DoubleSided = true
	part.Color = Color3.new(1, 1, 1) -- vertex colours multiply it
	part.Material = Enum.Material.SmoothPlastic
	return { part = part, mesh = em, offset = CFrame.new(center) }
end

local function darker(c: Color3, k: number): Color3
	return Color3.new(c.R * k, c.G * k, c.B * k)
end

----------------------------------------------------------------------------------------------------
-- Pieces

-- Landmarks of the morphed head in data space.
local function landmarks(d)
	local P, T = d.positions, d.tags
	local L = { eyeFront = { math.huge, math.huge }, eyeR = { 0.16, 0.16 }, temple = { 1.04, 1.04 }, lobe = {},
		top = 4.07, earBone = {} }
	local bones = {}
	for _, b in d.bones do
		bones[b.name] = b.position
	end
	L.eye = { bones.EyeL or V(-0.36, 3.06, -0.83), bones.EyeR or V(0.36, 3.06, -0.83) }
	for v, tag in T do
		local p = P[v]
		local s = if p.X < 0 then 1 else 2
		if tag == "eyewhite" or tag == "lid" then
			L.eyeFront[s] = min(L.eyeFront[s], p.Z)
			local e = L.eye[s]
			L.eyeR[s] = max(L.eyeR[s], Vector2.new(p.X - e.X, p.Y - e.Y).Magnitude)
		elseif (tag == "face" or tag == "scalp") and p.Y > 2.95 and p.Y < 3.2 and p.Z > -0.6 and p.Z < 0.15 then
			L.temple[s] = max(L.temple[s], abs(p.X))
		elseif tag == "ear" and (not L.lobe[s] or p.Y < L.lobe[s].Y) then
			L.lobe[s] = p
		end
		if tag == "scalp" then
			L.top = max(L.top, p.Y)
		end
	end
	return L
end

-- Head ring (centre, radius) of the scalp at height y.
local function ring(d, y: number)
	local P, T = d.positions, d.tags
	local sum, n = Vector3.zero, 0
	for v, tag in T do
		if tag == "scalp" and abs(P[v].Y - y) < 0.07 then
			sum += P[v]
			n += 1
		end
	end
	if n == 0 then
		return V(0, y, 0.06), 0.85
	end
	local c = V(sum.X / n, y, sum.Z / n)
	local r = 0
	for v, tag in T do
		if tag == "scalp" and abs(P[v].Y - y) < 0.07 then
			r = max(r, Vector2.new(P[v].X - c.X, P[v].Z - c.Z).Magnitude)
		end
	end
	return c, r
end

local function hatMesh(d, L, hat, roll: number)
	local m = newMesh()
	local col, dark = hat.color, darker(hat.color, 0.75)
	local kind = hat.kind
	local baseY = L.top - (if kind == "tophat" then 0.28 else 0.42)
	local c, r = ring(d, baseY)
	local R = r + (if kind == "tophat" then 0.1 else 0.17) -- room for the hair underneath
	local cf = CFrame.new(c) * CFrame.Angles(rad(-7), 0, roll)
	local prof = {}
	if kind == "beanie" then
		prof = { { R + 0.05, -0.04, dark }, { R + 0.08, 0.1, dark }, { R + 0.05, 0.24, dark }, { R, 0.25, col } }
		for k = 1, 7 do
			local a = k / 7 * pi / 2
			table.insert(prof, { R * cos(a), 0.25 + 0.6 * sin(a), col })
		end
		local pom = {}
		for k = 0, 6 do
			local a = k / 6 * pi
			table.insert(pom, { 0.17 * sin(a), 0.92 - 0.17 * cos(a), Color3.fromRGB(255, 244, 224) })
		end
		lathe(m, cf, pom, 10)
	elseif kind == "cap" then
		for k = 0, 7 do
			local a = k / 7 * pi / 2
			table.insert(prof, { (R + 0.02) * cos(a), 0.68 * sin(a), col })
		end
		local inner, outer = {}, {}
		for k = 0, 10 do -- peak: longest at the front (-Z)
			local th = rad(-80 + 16 * k)
			local reach = R + 0.62 * cos(th)
			table.insert(inner, vert(m, cf * V(R * sin(th), 0.03, -R * cos(th)), cf.UpVector, dark))
			table.insert(outer, vert(m, cf * V(reach * sin(th), -0.06, -reach * cos(th)), cf.UpVector, dark))
		end
		for k = 1, 10 do
			quad(m, inner[k], inner[k + 1], outer[k + 1], outer[k])
		end
		lathe(m, cf * CFrame.new(0, 0.7, 0), { { 0.06, 0, dark }, { 0, 0.04, dark } }, 6) -- button
	elseif kind == "tophat" then
		local band = Color3.fromRGB(194, 59, 90)
		prof = { { R + 0.4, 0, col }, { R + 0.42, 0.04, col }, { R, 0.06, band }, { R * 1.02, 0.24, band },
			{ R * 1.02, 0.25, col }, { R * 1.06, 1.0, col }, { R * 1.04, 1.03, col }, { 0, 1.03, col } }
	else -- bucket
		prof = { { R + 0.38, -0.17, dark }, { R + 0.05, 0.02, dark }, { R, 0.05, col }, { R * 0.86, 0.6, col },
			{ R * 0.78, 0.65, col }, { 0, 0.66, col } }
	end
	lathe(m, cf, prof, 20)
	return build(m, "Hat")
end

local function lensLoop(centre: Vector3, rx: number, ry: number, square: boolean)
	local pts = {}
	for k = 0, 23 do
		local a = k / 24 * 2 * pi
		local c, s = cos(a), sin(a)
		if square then -- superellipse: rounded rectangle
			c, s = math.sign(c) * abs(c) ^ 0.45, math.sign(s) * abs(s) ^ 0.45
		end
		table.insert(pts, centre + V(c * rx, s * ry, 0))
	end
	return pts
end

local function glassesMesh(d, L, g)
	local m = newMesh()
	local P, T = d.positions, d.tags
	local frame, square, shades = g.color, g.kind == "square", g.kind == "shades"
	local lensZ = min(L.eyeFront[1], L.eyeFront[2]) - 0.1
	local ey = (L.eye[1].Y + L.eye[2].Y) * 0.5
	-- keep the bridge in front of the nose, whatever the nose morph did
	local bridgeZ = lensZ
	for v, tag in T do
		local p = P[v]
		if (tag == "nose" or tag == "face") and abs(p.X) < 0.16 and abs(p.Y - ey - 0.04) < 0.08 then
			bridgeZ = min(bridgeZ, p.Z - 0.04)
		end
	end
	local fr = if shades then 0.028 else 0.022
	local edges = {}
	for s = 1, 2 do
		local e = L.eye[s]
		local rx = math.clamp(L.eyeR[s] + 0.03, 0.17, 0.32)
		local ry = rx * (if square then 0.78 else 0.95)
		local c = V(e.X, e.Y, lensZ)
		local loop = lensLoop(c, rx, ry, square)
		tube(m, loop, true, fr, frame, Vector3.zAxis, 5)
		if shades then
			disc(m, c + V(0, 0, 0.01), lensLoop(c + V(0, 0, 0.01), rx, ry, false), V(0, 0, -1), Color3.fromRGB(30, 30, 38))
		end
		edges[s] = { inner = c + V(if s == 1 then rx else -rx, 0.03, 0), outer = c + V(if s == 1 then -rx else rx, 0.03, 0) }
	end
	-- bridge: a little arch, pushed forward to clear the nose
	local a, b = edges[1].inner, edges[2].inner
	local bridge = {}
	for k = 0, 6 do
		local t = k / 6
		local p = a:Lerp(b, t)
		table.insert(bridge, V(p.X, p.Y + 0.06 * sin(t * pi), lensZ + (bridgeZ - lensZ) * sin(t * pi)))
	end
	tube(m, bridge, false, fr * 0.8, frame, Vector3.zAxis, 5)
	-- arms: hinge, along the temple, over the ear, hook down behind it
	for s = 1, 2 do
		local sx = if s == 1 then -1 else 1
		local o, tx = edges[s].outer, L.temple[s] + 0.04
		local earZ = if L.lobe[s] then L.lobe[s].Z + 0.02 else 0.12
		tube(m, { o, V(sx * tx, o.Y, lensZ + 0.22), V(sx * tx, o.Y - 0.04, earZ), V(sx * (tx - 0.04), o.Y - 0.2, earZ + 0.14) },
			false, 0.018, frame, Vector3.yAxis, 5)
	end
	return build(m, "Glasses")
end

local function beardMeshes(view, d, kind: string, look)
	local B = d.base or d
	local P, N, T, dom = d.positions, d.normals, d.tags, view.dom
	local roots = {}
	for v, tag in T do
		if (tag == "face" or tag == "neck") and Variety.beardZone(kind, B.positions[v], B.normals[v], tag) > 0 then
			table.insert(roots, v)
		end
	end
	if #roots == 0 then
		return {}
	end
	local per = math.clamp(math.floor(MAX_BEARD_CARDS / #roots), 1, 3)
	local head, jaw = newMesh(), newMesh()
	local r = Random.new(#roots * 7 + #kind)
	local hc = darker(look.hair, 0.9)
	for _, v in roots do
		local p, n, bp = P[v], (N[v] or Vector3.zAxis).Unit, B.positions[v]
		local t1 = n:Cross(if abs(n.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis).Unit
		local t2 = n:Cross(t1)
		local stache = bp.Y > 2.5 and bp.Y < 2.7 and bp.Z < -0.7
		local len, dir
		if kind == "handlebar" and abs(bp.X) > 0.3 then
			len, dir = 0.24, (V(if bp.X < 0 then -1 else 1, 0.75, 0) + n * 0.3).Unit
		elseif stache or kind == "moustache" or kind == "handlebar" then
			len, dir = 0.14, (n * 0.35 + V(0, -1, 0)).Unit
		elseif kind == "chinstrap" then
			len, dir = 0.1, (n * 0.6 + V(0, -0.5, 0)).Unit
		elseif kind == "goatee" then
			len, dir = 0.2 + 0.12 * math.clamp((2.3 - bp.Y) / 0.3, 0, 1), (n * 0.4 + V(0, -1, -0.15)).Unit
		else -- full
			len, dir = if bp.Y < 2.3 then 0.32 else 0.2, (n * 0.45 + V(0, -0.9, 0)).Unit
		end
		local m = if dom[v] == view.iJaw and view.iJaw ~= view.iHead then jaw else head
		for _ = 1, per do
			local a = r:NextNumber() * 2 * pi
			local root = p + (t1 * cos(a) + t2 * sin(a)) * 0.03 * r:NextNumber() - n * 0.005
			local side = (t1 * cos(a + 1.6) + t2 * sin(a + 1.6)) * 0.028
			local l = len * (0.8 + 0.4 * r:NextNumber())
			local dj = (dir + (t1 * (r:NextNumber() - 0.5) + t2 * (r:NextNumber() - 0.5)) * 0.4).Unit
			local mid, tip = root + dj * l * 0.55, root + dj * l
			local s = 0.8 + 0.35 * r:NextNumber()
			local c0, c1 = darker(hc, s * 0.75), darker(hc, min(s * 1.1, 1.3))
			local i1, i2 = vert(m, root - side, n, c0), vert(m, root + side, n, c0)
			local i3, i4 = vert(m, mid - side * 0.7, n, c1), vert(m, mid + side * 0.7, n, c1)
			local i5 = vert(m, tip, n, c1)
			table.insert(m.tris, { i1, i2, i4 })
			table.insert(m.tris, { i1, i4, i3 })
			table.insert(m.tris, { i3, i4, i5 })
		end
	end
	local out = {}
	for _, pair in { { head, view.iHead }, { jaw, view.iJaw } } do
		local piece = build(pair[1], "FacialHair")
		if piece then
			piece.part.Material = Enum.Material.Fabric
			piece.bone = pair[2]
			table.insert(out, piece)
		end
	end
	return out
end

----------------------------------------------------------------------------------------------------

-- Hat on? Not for a haircut (it would hide the scalp you cut) and not once slapped off. Hair squashes under it.
function Accessories.wearsHat(t, order, state): boolean
	if not t.hat or (state and (state.slaps or 0) > 0) then
		return false
	end
	for _, s in order.services or {} do
		if s.kind == "haircut" then
			return false
		end
	end
	return true
end

function Accessories.new(view)
	local d = view.decoded
	local t = d and d.looks
	if not t then
		return nil
	end
	local self = setmetatable({ view = view, pieces = {}, parts = {}, cfs = {} }, Accessories)
	local look = view.order.look
	local L = landmarks(d)
	local knocked = (view.state.slaps or 0) > 0 -- late joiner: already on the floor somewhere
	local function add(piece, bone, kind)
		if piece then
			piece.bone, piece.kind = piece.bone or bone, kind
			piece.part.Parent = view.model
			table.insert(self.pieces, piece)
		end
	end
	if Accessories.wearsHat(t, view.order, view.state) then
		add(hatMesh(d, L, t.hat, rad(6) * t.brows.tilt / 18), view.iHead, "hat")
	end
	if t.glasses and not knocked then
		add(glassesMesh(d, L, t.glasses), view.iHead, "glasses")
	end
	if t.beard and t.beard ~= "stubble" then -- stubble is painted (Variety.paint)
		for _, piece in beardMeshes(view, d, t.beard, look) do
			add(piece, piece.bone, "beard")
		end
	end
	if t.earrings then
		for s = 1, 2 do
			local lobe = L.lobe[s]
			if lobe then
				local bone = view.boneIndex[if s == 1 then "EarL" else "EarR"] or view.iHead
				local at = lobe + V(0, -0.025, 0.01)
				local stud = Instance.new("Part")
				stud.Name = "Earring"
				stud.Shape = Enum.PartType.Ball
				stud.Size = Vector3.one * (if t.earrings.kind == "drops" then 0.06 else 0.1)
				stud.Color = t.earrings.color
				stud.Material = Enum.Material.SmoothPlastic
				stud.Reflectance = 0.25
				stud.Anchored, stud.CanCollide, stud.CanQuery, stud.CanTouch, stud.CastShadow = true, false, false, false, false
				add({ part = stud, offset = CFrame.new(at) }, bone, "earring")
				if t.earrings.kind == "drops" then
					local drop = stud:Clone()
					drop.Size = Vector3.one * 0.12
					add({ part = drop, offset = CFrame.new(at + V(0, -0.1, 0)) }, bone, "earring")
				end
			end
		end
	end
	if #self.pieces == 0 then
		return nil
	end
	self:update(0)
	return self
end

-- Ride the posed bones (call after CustomerView's kinematics each frame).
function Accessories:update(_dt: number)
	local view, parts, cfs = self.view, self.parts, self.cfs
	table.clear(parts)
	table.clear(cfs)
	for _, pc in self.pieces do
		if not pc.off then
			table.insert(parts, pc.part)
			table.insert(cfs, view:_world(pc.bone) * pc.offset)
		end
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- kind "slap" | "bump"; at/vel in the customer's seat frame (view.cf), like CustomerView:apply.
function Accessories:hit(kind: string, at: Vector3, vel: Vector3)
	local view, speed = self.view, vel.Magnitude
	for _, pc in self.pieces do
		local need = KNOCK[pc.kind]
		if need and not pc.off and (kind == "slap" or speed >= need) then
			pc.off = true
			local part = pc.part
			local hitWorld = view.cf * at
			local away = part.Position - hitWorld
			away = if away.Magnitude > 1e-3 then away.Unit else -view.cf.LookVector
			part.Anchored = false
			part.CanCollide = true -- lands and tumbles on the floor (client-side physics, local part)
			part.AssemblyLinearVelocity = view.cf:VectorToWorldSpace(vel) * 0.3 + away * 7 + V(0, 10, 0)
			local r = Random.new()
			part.AssemblyAngularVelocity = V(r:NextNumber(-1, 1), r:NextNumber(-1, 1), r:NextNumber(-1, 1)) * 9
			Sfx.play("whoosh", part.Position, 0.5, 1.1 + r:NextNumber() * 0.3)
		end
	end
end

function Accessories:destroy()
	for _, pc in self.pieces do
		pc.part:Destroy()
		if pc.mesh then
			pc.mesh:Destroy()
		end
	end
	table.clear(self.pieces)
end

return Accessories
