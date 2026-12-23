-- Accessories: hats, glasses, earrings and facial hair from Shared.Looks, built once per customer as tiny
-- EditableMesh MeshParts (earrings are two Parts). They ride their bone each frame (update) and the hat and
-- glasses fly off with real client physics when the customer is slapped or bumped hard (hit). Not queried by
-- raycasts. Owned by the Variety work; CustomerView calls new/update/hit/destroy. Sheet: design/png/05_variety.png.
local AssetService = game:GetService("AssetService")
local Workspace = game:GetService("Workspace")

local Variety = require(script.Parent:WaitForChild("Variety"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Accessories = {}
Accessories.__index = Accessories

local V = Vector3.new
local abs, cos, sin, rad, pi, max, min = math.abs, math.cos, math.sin, math.rad, math.pi, math.max, math.min
local KNOCK = { hat = 10, glasses = 20 } -- bump speed (studs/s) that sends it flying; a slap always does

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

-- Tube along a polyline (closed = loop; r = one radius or one per point). `ref` should be off the path's tangents (plane normal for loops).
local function tube(m, pts, closed: boolean, r: number | { number }, color: Color3, ref: Vector3, sides: number?)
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
			vert(m, pts[i] + d * (if typeof(r) == "table" then r[i] else r), d, color)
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
		local frozen = MeshBuilder.freeze(Content.fromObject(em)) -- accessories never deform
		okPart, part = pcall(AssetService.CreateMeshPartAsync, AssetService, frozen or Content.fromObject(em), {
			CollisionFidelity = Enum.CollisionFidelity.Box,
		})
		if okPart and part and frozen then
			em:Destroy()
			em = nil
		end
	end
	if not (okPart and part) then
		if em then
			em:Destroy()
		end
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
	local L = { eyeFront = { math.huge, math.huge }, eyeR = { 0.16, 0.16 }, lobe = {},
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
	-- arms: from the hinge back along the side of this head, between head and ear, and hooked down behind the ear
	for s = 1, 2 do
		local sx = if s == 1 then -1 else 1
		local o = edges[s].outer
		local arm = { o }
		for _, z in { -0.85, -0.65, -0.45, -0.25, 0, 0.3 } do
			local w = abs(o.X) - 0.02
			for v, tag in T do
				local p = P[v]
				if (tag == "face" or tag == "scalp") and p.X * sx > 0 and abs(p.Z - z) < 0.11 and abs(p.Y - o.Y) < 0.13 then
					w = max(w, abs(p.X))
				end
			end
			table.insert(arm, V(sx * (w + 0.02), o.Y, z))
		end
		local last = arm[#arm]
		table.insert(arm, last + V(-sx * 0.03, -0.16, 0.08))
		tube(m, arm, false, 0.018, frame, Vector3.yAxis, 5)
	end
	return build(m, "Glasses")
end

-- One fat clay roll under the nose, following the (stretched) face from the philtrum to past the mouth corners.
-- The face mesh has only a row or two of cells there: raising those left two black shards on the cheeks.
local STACHE = { moustache = true, handlebar = true, goatee = true, full = true }
local function moustacheMesh(d, kind: string, hair: Color3)
	local B, near = d.base or d, {}
	for v, tag in d.tags do
		local b = B.positions[v]
		if (tag == "face" or tag == "lip") and b.Z < -0.6 and abs(b.X) < 0.75 and b.Y > 2.3 and b.Y < 2.95 then
			table.insert(near, v)
		end
	end
	local isNear, skin = {}, {}
	for _, v in near do
		isNear[v] = true
	end
	for _, t in d.tris do
		if isNear[t[1]] and isNear[t[2]] and isNear[t[3]] then
			table.insert(skin, t)
		end
	end
	-- frontmost skin at (x, y): the averaged point below sank the middle of the roll into full lips and cheeks
	local function front(x: number, y: number): number
		local z = math.huge
		for _, t in skin do
			local a, b, c = d.positions[t[1]], d.positions[t[2]], d.positions[t[3]]
			local det = (b.Y - c.Y) * (a.X - c.X) + (c.X - b.X) * (a.Y - c.Y)
			if abs(det) > 1e-9 then
				local i = ((b.Y - c.Y) * (x - c.X) + (c.X - b.X) * (y - c.Y)) / det
				local j = ((c.Y - a.Y) * (x - c.X) + (a.X - c.X) * (y - c.Y)) / det
				if i >= 0 and j >= 0 and i + j <= 1 then
					z = min(z, a.Z * i + b.Z * j + c.Z * (1 - i - j))
				end
			end
		end
		return z
	end
	local pts, radii = {}, {}
	local N = 8 -- rings each side
	for i = -N, N do
		local u = abs(i) / N
		local curl = if kind == "handlebar" then max(0, u / 0.3 - 7 / 3) ^ 2 else 0 -- the last 30% turns up
		local x = (if kind == "handlebar" then 0.5 else 0.43) * u * (if i < 0 then -1 else 1)
		local y = 2.645 - 0.075 * u * u + 0.2 * curl -- the upper lip ends at 2.57
		local at, n, w = Vector3.zero, Vector3.zero, 0
		for _, v in near do
			local b = B.positions[v]
			local k = 1 / ((b.X - x) ^ 2 + (b.Y - y) ^ 2 + 4e-4) ^ 2
			at += (d.positions[v] + V(x - b.X, y - b.Y, 0)) * k
			n += d.normals[v] * k
			w += k
		end
		local r = 0.068 * (1 - u ^ 3) * (0.8 + min(0.2, u)) + 0.008
		local p = at / w + n.Unit * (r * 0.6 + 0.06 * curl)
		table.insert(pts, V(p.X, p.Y, min(p.Z, front(p.X, p.Y) - r * 0.5, front(p.X, p.Y - r * 0.6) - r * 0.3)))
		table.insert(radii, r)
	end
	local m = newMesh()
	tube(m, pts, false, radii, darker(hair, 0.96), V(0, 0, -1), 10)
	return build(m, "FacialHair")
end

-- Beards are raised clay patches of the face (thin cards stabbed through the lips): the beard zone's own triangles,
-- pushed out, with the outline tucked under the skin. An ordered lipstick job never comes with a moustache.
local function beardMeshes(view, d, kind: string, look)
	local B = d.base or d
	local P, N, T = d.positions, d.normals, d.tags
	local lips = false
	for _, s in view.order.services or {} do
		lips = lips or s.style == "lips"
	end
	local out, zone, key = {}, {}, {}
	if STACHE[kind] and not lips then
		local roll = moustacheMesh(d, kind, look.hair)
		if roll then
			roll.bone = view.iHead
			table.insert(out, roll)
		end
	end
	if kind == "moustache" or kind == "handlebar" then
		return out
	end
	for v, tag in T do
		if (tag == "face" or tag == "neck") and Variety.beardZone(kind, B.positions[v], B.normals[v], tag) > 0 then
			local b = B.positions[v]
			local mouth = abs(b.X) < 0.5 and b.Y > 2.45 and b.Z < -0.7 -- the moustache's own ground
			if not mouth and not (lips and abs(b.X) < 0.6 and b.Y > 2.32 and b.Z < -0.55) then
				zone[v] = true
				key[v] = string.format("%.3f,%.3f,%.3f", b.X, b.Y, b.Z)
			end
		end
	end
	local tris, edges = {}, {}
	for _, t in d.tris do
		if zone[t[1]] and zone[t[2]] and zone[t[3]] then
			table.insert(tris, t)
			for k = 1, 3 do
				local a, b = key[t[k]], key[t[k % 3 + 1]]
				local e = if a < b then a .. "|" .. b else b .. "|" .. a
				edges[e] = (edges[e] or 0) + 1
			end
		end
	end
	local rim = {}
	for e, n in edges do
		if n == 1 then
			local a, b = string.match(e, "^(.*)|(.*)$")
			rim[a or ""], rim[b or ""] = true, true
		end
	end
	if #tris == 0 then
		return out
	end
	-- one mesh on the face's own bones: split into a head and a jaw piece it opened a dark crack with the mouth
	local pos, lumps = table.clone(P), {}
	for _, t in tris do
		for _, v in t do
			if not lumps[v] then
				local n, b = (N[v] or Vector3.zAxis).Unit, B.positions[v]
				local th = if kind == "chinstrap" then 0.07 elseif b.Y < 2.35 then 0.17 else 0.12
				lumps[v] = 1 + 0.4 * math.noise(b.X * 5, b.Y * 5, b.Z * 5)
				pos[v] = if rim[key[v]] then P[v] - n * 0.02 else P[v] + (n + V(0, -0.35, 0)) * th * lumps[v]
			end
		end
	end
	local shell = table.clone(d)
	shell.positions = pos
	local hc = darker(look.hair, 0.88)
	local beard = MeshBuilder.build(shell, {
		name = "Beard", tris = tris, static = true, -- the cover photo copies poses by part name: not "FacialHair" again
		colorOverride = function(v)
			return darker(hc, 0.92 + 0.12 * lumps[v])
		end,
	})
	if beard then
		local part = beard.part
		part.CanQuery, part.CanTouch, part.CastShadow, part.DoubleSided = false, false, false, true
		for name, bone in beard.bones do
			table.insert(view.bones[view.boneIndex[name]].insts, bone) -- CustomerView poses it with the face
		end
		table.insert(out, { part = part, mesh = beard.mesh, offset = CFrame.new(beard.center) })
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
		if s.kind == "haircut" or s.kind == "brows" then -- a brim hides them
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
	if t.glasses and not knocked and next(view.state.makeup.shadow) == nil then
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
			table.insert(cfs, (if pc.bone then view:_world(pc.bone) else view.cf) * pc.offset) -- no bone: a skinned beard
		end
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function fling(pc, vel: Vector3, spin: number)
	pc.off = true
	local part, r = pc.part, Random.new()
	part.Anchored = false
	part.CanCollide = true -- lands and tumbles on the floor (client-side physics, local part)
	part.AssemblyLinearVelocity = vel
	part.AssemblyAngularVelocity = V(r:NextNumber(-1, 1), r:NextNumber(-1, 1), r:NextNumber(-1, 1)) * spin
	Sfx.play("whoosh", part.Position, 0.5, 1.1 + r:NextNumber() * 0.3)
end

-- The customer whips them off themselves (eye work is impossible under dark lenses). True if there was one to take off.
function Accessories:takeOff(kind: string): boolean
	for _, pc in self.pieces do
		if pc.kind == kind and not pc.off then
			local cf = self.view.cf
			fling(pc, cf.LookVector * 1.5 + cf.RightVector * 5 + V(0, 11, 0), 6)
			return true
		end
	end
	return false
end

-- kind "slap" | "bump"; at/vel in the customer's seat frame (view.cf), like CustomerView:apply.
function Accessories:hit(kind: string, at: Vector3, vel: Vector3)
	local view, speed = self.view, vel.Magnitude
	for _, pc in self.pieces do
		local need = KNOCK[pc.kind]
		if need and not pc.off and (kind == "slap" or speed >= need) then
			local part = pc.part
			local hitWorld = view.cf * at
			local away = part.Position - hitWorld
			away = if away.Magnitude > 1e-3 then away.Unit else -view.cf.LookVector
			fling(pc, view.cf:VectorToWorldSpace(vel) * 0.3 + away * 7 + V(0, 10, 0), 9)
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
