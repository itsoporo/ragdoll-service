-- SoftBody: jelly skin for the customer's face. Private to CustomerView (exposed as view.soft).
-- Per-vertex simulation on the skinned face EditableMesh: every node springs back to its rest position,
-- is damped, and is coupled to its mesh neighbours (graph Laplacian) so ripples travel. Fixed 1/120 s step,
-- only awake nodes integrate, nothing runs or is written while the face is at rest. Displacements live in
-- bind space; skinning then carries the dents along with the bones.
--
-- Engine facts (create.roblox.com/docs/reference/engine/classes/EditableMesh, read 2026-12-23):
-- * "Visual changes to the mesh will always be immediately reflected by the engine" without a new
--   CreateMeshPartAsync; only collision goes stale (the customer is CanCollide false, Box fidelity).
-- * RaycastLocal / FindClosestPointOnSurface "operate against the bind-pose geometry" = the positions we
--   edit, so CustomerView:raycast (which maps rays through the bones) already hits the dented surface.
-- * A normal created with a value (MeshBuilder does) is manual: it does not follow position edits.
--   We write tilted normals (rest normal minus the gradient of the normal displacement). With
--   SoftBody.AUTO_NORMALS = true the soft normals are reset once (ResetNormal = engine-computed from the
--   shape) and never written: an A/B switch for the Studio test.
-- * BatchSetValues(ids, values): one attribute type per call; vertex ids take Vector3 positions,
--   normal ids take Vector3 normals.
-- NOT verified without Studio: that a *skinned* MeshPart re-skins edited bind positions live. Probe snippet
-- at the end of this file.
--
-- The core (Core.*) is plain number arrays, no Roblox types, so selfTest() runs under plain luau:
--   tools/analysis/bin/luau.exe tools/analysis/softbody_check.luau

local SoftBody = {}
SoftBody.__index = SoftBody

SoftBody.AUTO_NORMALS = false

local DT, MAX_STEPS = 1 / 120, 12
local TAGS = { face = true, nose = true, lip = true, ear = true }
local W0 = 2 * math.pi * 3.2 -- rest spring 3.2 Hz
local K = W0 * W0
local C = 2 * 0.14 * W0 -- zeta 0.14: wobbly
local WAVE, KC_MAX = 2.2, 6000 -- ripple speed (studs/s) -> coupling, capped for stability
local KP, KG, CF = 3500, 2200, 26 -- contact penalty, grab spring, max friction damping
local MAX_D, MAX_STRETCH, DENT_MAX = 0.75, 0.7, 0.1
local GRAB_R, SHOCK_R, SHOCK_GAIN, SHOCK_MAX = 0.24, 0.65, 0.1, 4
local WAKE2, REST2, VREST2, QUIET = 1e-6, 2.25e-8, 9e-6, 10
local CELL, LOW_CELL, MARGIN = 0.15, 0.1, 0.2
local MAX_CONTACTS, MAX_CAND, MAX_GRAB = 6, 2048, 512
local sqrt, floor, clamp = math.sqrt, math.floor, math.clamp

----------------------------------------------------------------------------------------------------
-- Core (pure)
local Core = {}

local function key(ix: number, iy: number, iz: number): number
	return (ix + 1024) * 4194304 + (iy + 1024) * 2048 + (iz + 1024)
end

-- spec = {n, rx, ry, rz, nx, ny, nz, fixed={bool}, nbrs={{j}}, bone={b}, nb, broad}
function Core.build(spec)
	local n, nb = spec.n, spec.nb or 1
	local rx, ry, rz, nx, ny, nz = spec.rx, spec.ry, spec.rz, spec.nx, spec.ny, spec.nz
	local function zeros(len)
		return table.create(len, 0)
	end
	local s = {
		n = n, nb = nb, broad = spec.broad or 1, rx = rx, ry = ry, rz = rz, nx = nx, ny = ny, nz = nz,
		fixed = spec.fixed, bone = spec.bone or table.create(n, 1),
		dx = zeros(n), dy = zeros(n), dz = zeros(n), vx = zeros(n), vy = zeros(n), vz = zeros(n),
		fx = zeros(n), fy = zeros(n), fz = zeros(n), fr = zeros(n), gx = zeros(n), gy = zeros(n), gz = zeros(n),
		quiet = zeros(n), hold = zeros(n), on = table.create(n, false), awake = zeros(n), awakeN = 0,
		dirty = zeros(n), dirtyN = 0, stepNo = 0, acc = 0,
		ns = zeros(n + 1), nbr = {}, gwx = {}, gwy = {}, gwz = {}, invDeg = zeros(n), grid = {},
		cN = 0, cr = zeros(MAX_CONTACTS), cfr = zeros(MAX_CONTACTS),
		cx = zeros(MAX_CONTACTS * nb), cy = zeros(MAX_CONTACTS * nb), cz = zeros(MAX_CONTACTS * nb),
		cvx = zeros(MAX_CONTACTS * nb), cvy = zeros(MAX_CONTACTS * nb), cvz = zeros(MAX_CONTACTS * nb),
		cand = zeros(MAX_CAND), candN = 0, candStart = zeros(MAX_CONTACTS + 1),
		qx = zeros(nb), qy = zeros(nb), qz = zeros(nb), qvx = zeros(nb), qvy = zeros(nb), qvz = zeros(nb),
		grabbing = false, gN = 0, gi = zeros(MAX_GRAB), gw = zeros(MAX_GRAB), gb = 1,
		gax = 0, gay = 0, gaz = 0, gtx = 0, gty = 0, gtz = 0, gDx = 0, gDy = 0, gDz = 0, gLen = 0, gRatio = 0,
	}
	local e, lens = 1, {}
	for i = 1, n do
		s.ns[i] = e
		local list = spec.nbrs[i]
		local m = #list
		s.invDeg[i] = if m > 0 then 1 / m else 0
		for _, j in list do
			local ex, ey, ez = rx[j] - rx[i], ry[j] - ry[i], rz[j] - rz[i]
			table.insert(lens, sqrt(ex * ex + ey * ey + ez * ez))
			-- gradient weights: grad h ~ (2/m) * sum (h_j - h_i) t / |t|^2, t = edge in the tangent plane
			local dn = ex * nx[i] + ey * ny[i] + ez * nz[i]
			local tx, ty, tz = ex - dn * nx[i], ey - dn * ny[i], ez - dn * nz[i]
			local t2 = tx * tx + ty * ty + tz * tz
			local w = if t2 > 1e-10 then 2 / (m * t2) else 0
			s.nbr[e], s.gwx[e], s.gwy[e], s.gwz[e] = j, tx * w, ty * w, tz * w
			e += 1
		end
	end
	s.ns[n + 1] = e
	table.sort(lens)
	local h = lens[(#lens + 1) // 2] or 0.05
	s.edge = h
	-- normalised Laplacian ~ h^2/4 * del^2, so wave speed^2 = kc * h^2 / 4
	s.kc = math.min(KC_MAX, 4 * WAVE * WAVE / (h * h))
	for i = 1, n do
		if not s.fixed[i] then
			local k = key(floor(rx[i] / CELL), floor(ry[i] / CELL), floor(rz[i] / CELL))
			local cell = s.grid[k]
			if not cell then
				cell = {}
				s.grid[k] = cell
			end
			table.insert(cell, i)
		end
	end
	return s
end

local function wake(s, i: number)
	s.quiet[i] = 0
	if not s.on[i] and not s.fixed[i] then
		s.on[i] = true
		s.awakeN += 1
		s.awake[s.awakeN] = i
	end
end

-- Calls fn(s, i, d2, arg) for free nodes whose rest position lies within r of (x, y, z).
local function query(s, x: number, y: number, z: number, r: number, fn, arg)
	local rx, ry, rz, grid, r2 = s.rx, s.ry, s.rz, s.grid, r * r
	for ix = floor((x - r) / CELL), floor((x + r) / CELL) do
		for iy = floor((y - r) / CELL), floor((y + r) / CELL) do
			for iz = floor((z - r) / CELL), floor((z + r) / CELL) do
				local cell = grid[key(ix, iy, iz)]
				if cell then
					for _, i in cell do
						local ex, ey, ez = rx[i] - x, ry[i] - y, rz[i] - z
						local d2 = ex * ex + ey * ey + ez * ez
						if d2 <= r2 then
							fn(s, i, d2, arg)
						end
					end
				end
			end
		end
	end
end

local function addCand(s, i)
	if s.candN < MAX_CAND then
		s.candN += 1
		s.cand[s.candN] = i
	end
end

-- Broad phase once per frame: free nodes near each contact (rest positions, broad bone frame).
local function gather(s)
	s.candN = 0
	for c = 1, s.cN do
		s.candStart[c] = s.candN + 1
		local o = (c - 1) * s.nb + s.broad
		query(s, s.cx[o], s.cy[o], s.cz[o], s.cr[c] + MARGIN, addCand)
	end
	s.candStart[s.cN + 1] = s.candN + 1
end

local function applyContacts(s)
	local rx, ry, rz, nx, ny, nz, dx, dy, dz = s.rx, s.ry, s.rz, s.nx, s.ny, s.nz, s.dx, s.dy, s.dz
	local fx, fy, fz, fr, nb, bone = s.fx, s.fy, s.fz, s.fr, s.nb, s.bone
	for c = 1, s.cN do
		local r = s.cr[c]
		local fric, base = s.cfr[c] * CF, (c - 1) * nb
		for q = s.candStart[c], s.candStart[c + 1] - 1 do
			local i = s.cand[q]
			local o = base + bone[i]
			local px, py, pz = rx[i] + dx[i] - s.cx[o], ry[i] + dy[i] - s.cy[o], rz[i] + dz[i] - s.cz[o]
			local d2 = px * px + py * py + pz * pz
			if d2 < r * r then
				wake(s, i)
				s.hold[i] = s.stepNo
				local dist = sqrt(d2)
				local ux, uy, uz = nx[i], ny[i], nz[i]
				if dist > 1e-5 then
					ux, uy, uz = px / dist, py / dist, pz / dist
				end
				-- push fades out as the dent nears DENT_MAX: a finger that chases the dented surface can't drill in
				local depth = -(dx[i] * nx[i] + dy[i] * ny[i] + dz[i] * nz[i])
				local f = KP * (r - dist) * clamp(1 - depth / DENT_MAX, 0, 1)
				local w = fric * (1 - dist / r) -- friction drags the skin along with the hand (kneading)
				fx[i] += ux * f + w * s.cvx[o]
				fy[i] += uy * f + w * s.cvy[o]
				fz[i] += uz * f + w * s.cvz[o]
				fr[i] += w
			end
		end
	end
end

local function applyGrab(s)
	if not s.grabbing then
		return
	end
	local dx, dy, dz, fx, fy, fz = s.dx, s.dy, s.dz, s.fx, s.fy, s.fz
	local Dx, Dy, Dz = s.gDx, s.gDy, s.gDz
	for q = 1, s.gN do
		local i, w = s.gi[q], s.gw[q]
		fx[i] += KG * (Dx * w - dx[i])
		fy[i] += KG * (Dy * w - dy[i])
		fz[i] += KG * (Dz * w - dz[i])
		s.hold[i] = s.stepNo
	end
end

function Core.substep(s)
	s.stepNo += 1
	applyContacts(s)
	applyGrab(s)
	local aw, cnt, kc = s.awake, s.awakeN, s.kc
	local dx, dy, dz, vx, vy, vz = s.dx, s.dy, s.dz, s.vx, s.vy, s.vz
	local fx, fy, fz, fr, ns, nbr, invDeg = s.fx, s.fy, s.fz, s.fr, s.ns, s.nbr, s.invDeg
	-- velocities from the current displacements (Jacobi), then positions: semi-implicit Euler
	for k = 1, cnt do
		local i = aw[k]
		local sx, sy, sz = 0, 0, 0
		for e = ns[i], ns[i + 1] - 1 do
			local j = nbr[e]
			sx += dx[j]
			sy += dy[j]
			sz += dz[j]
		end
		local id, x, y, z, c = invDeg[i], dx[i], dy[i], dz[i], C + fr[i]
		vx[i] += (fx[i] - K * x - c * vx[i] + kc * (sx * id - x)) * DT
		vy[i] += (fy[i] - K * y - c * vy[i] + kc * (sy * id - y)) * DT
		vz[i] += (fz[i] - K * z - c * vz[i] + kc * (sz * id - z)) * DT
		fx[i], fy[i], fz[i], fr[i] = 0, 0, 0, 0
	end
	for k = 1, cnt do
		local i = aw[k]
		local x, y, z = dx[i] + vx[i] * DT, dy[i] + vy[i] * DT, dz[i] + vz[i] * DT
		local m2 = x * x + y * y + z * z
		if m2 > MAX_D * MAX_D then
			local sc = MAX_D / sqrt(m2)
			x, y, z = x * sc, y * sc, z * sc
			local vr = (vx[i] * x + vy[i] * y + vz[i] * z) / (MAX_D * MAX_D)
			if vr > 0 then
				vx[i] -= vr * x
				vy[i] -= vr * y
				vz[i] -= vr * z
			end
		end
		dx[i], dy[i], dz[i] = x, y, z
	end
	-- moving nodes wake their neighbours (ripples spread), quiet ones fall asleep exactly at rest
	local on, fixed = s.on, s.fixed
	for k = 1, cnt do
		local i = aw[k]
		if dx[i] * dx[i] + dy[i] * dy[i] + dz[i] * dz[i] > WAKE2 then
			for e = ns[i], ns[i + 1] - 1 do
				local j = nbr[e]
				if not on[j] and not fixed[j] then
					wake(s, j)
				end
			end
		end
	end
	local quiet, hold, stepNo = s.quiet, s.hold, s.stepNo
	for k = s.awakeN, 1, -1 do
		local i = aw[k]
		if dx[i] * dx[i] + dy[i] * dy[i] + dz[i] * dz[i] < REST2
			and vx[i] * vx[i] + vy[i] * vy[i] + vz[i] * vz[i] < VREST2
			and hold[i] ~= stepNo
		then
			quiet[i] += 1
			if quiet[i] >= QUIET then
				dx[i], dy[i], dz[i], vx[i], vy[i], vz[i] = 0, 0, 0, 0, 0, 0
				on[i] = false
				aw[k] = aw[s.awakeN]
				s.awakeN -= 1
				s.dirtyN += 1
				s.dirty[s.dirtyN] = i
			end
		else
			quiet[i] = 0
		end
	end
end

-- Advance by one frame. Contacts (s.cN) are per frame and consumed here. Returns substeps taken.
function Core.advance(s, dt: number): number
	if s.awakeN == 0 and s.cN == 0 and not s.grabbing then
		s.acc = 0
		return 0
	end
	if s.cN > 0 then
		gather(s)
	end
	s.acc = math.min(s.acc + dt, MAX_STEPS * DT)
	local steps = 0
	while s.acc >= DT - 1e-9 do
		s.acc -= DT
		Core.substep(s)
		steps += 1
	end
	s.cN = 0
	return steps
end

-- Grab target is set as s.gtx/gty/gtz (grab bone space); this clamps the stretch.
function Core.setGrabTarget(s, tx: number, ty: number, tz: number)
	local Dx, Dy, Dz = tx - s.gax, ty - s.gay, tz - s.gaz
	local len = sqrt(Dx * Dx + Dy * Dy + Dz * Dz)
	s.gRatio = len / MAX_STRETCH
	if len > MAX_STRETCH then
		local sc = MAX_STRETCH / len
		Dx, Dy, Dz, len = Dx * sc, Dy * sc, Dz * sc, MAX_STRETCH
	end
	s.gDx, s.gDy, s.gDz, s.gLen = Dx, Dy, Dz, len
end

local best = { i = 0, d2 = 0 }
local function nearest(s, i, _d2, _)
	local b = s.bone[i]
	local ex, ey, ez = s.rx[i] + s.dx[i] - s.qx[b], s.ry[i] + s.dy[i] - s.qy[b], s.rz[i] + s.dz[i] - s.qz[b]
	local d2 = ex * ex + ey * ey + ez * ez
	if d2 < best.d2 then
		best.i, best.d2 = i, d2
	end
end
local function addGrab(s, i, d2, _)
	if s.gN < MAX_GRAB then
		local u = 1 - d2 / (GRAB_R * GRAB_R)
		s.gN += 1
		s.gi[s.gN], s.gw[s.gN] = i, u * u
		wake(s, i)
	end
end

-- Grab the free node nearest the query point (s.qx.. per bone) within maxDist. Returns true on success.
function Core.grab(s, maxDist: number): boolean
	best.i, best.d2 = 0, maxDist * maxDist
	local b0 = s.broad
	query(s, s.qx[b0], s.qy[b0], s.qz[b0], maxDist + MARGIN, nearest)
	local a = best.i
	if a == 0 then
		return false
	end
	local b = s.bone[a]
	s.grabbing, s.gN, s.gb = true, 0, b
	s.gax, s.gay, s.gaz = s.rx[a], s.ry[a], s.rz[a]
	query(s, s.gax, s.gay, s.gaz, GRAB_R, addGrab)
	Core.setGrabTarget(s, s.qx[b], s.qy[b], s.qz[b])
	s.gRatio = 0
	return true
end

function Core.release(s): number
	local len = if s.grabbing then s.gLen else 0
	s.grabbing, s.gN = false, 0
	return len
end

local function kick(s, i, _d2, _)
	local b = s.bone[i]
	local ex, ey, ez = s.rx[i] - s.qx[b], s.ry[i] - s.qy[b], s.rz[i] - s.qz[b]
	local d = sqrt(ex * ex + ey * ey + ez * ez)
	if d < SHOCK_R then
		local f = (1 - d / SHOCK_R) ^ 2 * SHOCK_GAIN
		local kx, ky, kz = s.qvx[b] * f, s.qvy[b] * f, s.qvz[b] * f
		local m = sqrt(kx * kx + ky * ky + kz * kz)
		if m > SHOCK_MAX then
			kx, ky, kz = kx * SHOCK_MAX / m, ky * SHOCK_MAX / m, kz * SHOCK_MAX / m
		end
		s.vx[i] += kx
		s.vy[i] += ky
		s.vz[i] += kz
		wake(s, i)
	end
end

-- Velocity kick around the query point (s.qx.., velocity s.qvx..): slaps send a shockwave.
function Core.shock(s)
	local b0 = s.broad
	query(s, s.qx[b0], s.qy[b0], s.qz[b0], SHOCK_R + MARGIN, kick)
end

-- Per awake node: gradient of the normal displacement h = d.n (for tilted normals). Asleep nodes: 0.
function Core.gradients(s)
	local dx, dy, dz, nx, ny, nz = s.dx, s.dy, s.dz, s.nx, s.ny, s.nz
	local ns, nbr, gwx, gwy, gwz = s.ns, s.nbr, s.gwx, s.gwy, s.gwz
	for k = 1, s.awakeN do
		local i = s.awake[k]
		local hi = dx[i] * nx[i] + dy[i] * ny[i] + dz[i] * nz[i]
		local gx, gy, gz = 0, 0, 0
		for e = ns[i], ns[i + 1] - 1 do
			local j = nbr[e]
			local dh = dx[j] * nx[j] + dy[j] * ny[j] + dz[j] * nz[j] - hi
			gx += dh * gwx[e]
			gy += dh * gwy[e]
			gz += dh * gwz[e]
		end
		local m = sqrt(gx * gx + gy * gy + gz * gz)
		if m > 2 then -- steep stretches: keep normals from flipping
			gx, gy, gz = gx * 2 / m, gy * 2 / m, gz * 2 / m
		end
		s.gx[i], s.gy[i], s.gz[i] = gx, gy, gz
	end
	for k = 1, s.dirtyN do
		local i = s.dirty[k]
		s.gx[i], s.gy[i], s.gz[i] = 0, 0, 0
	end
end

SoftBody._core = Core

----------------------------------------------------------------------------------------------------
-- Roblox layer

-- build = MeshBuilder result, dom = {[vertexIndex] = bone index}, headBone = bone index used for the broad
-- phase, toLocal(boneIndex) -> CFrame mapping world into bind space through that bone (this frame),
-- lowRes = simulate a coarse lattice and blend vertices from it (phones).
function SoftBody.new(build, dom, headBone: number, toLocal, lowRes: boolean?)
	local em, decoded, vertexId = build.mesh, build.decoded, build.vertexId
	local tags, tris, dn = decoded.tags, decoded.tris, decoded.normals
	-- rest positions from the built mesh (face shapes may be morphed at build time)
	local pos = {}
	for i, id in vertexId do
		pos[i] = em:GetPosition(id)
	end
	local function pkey(p: Vector3): string
		return string.format("%d,%d,%d", math.round(p.X * 1e4), math.round(p.Y * 1e4), math.round(p.Z * 1e4))
	end
	-- twin vertices (UV/crease splits) move as one group; a twin of a non-soft vertex pins the group
	local hard = {}
	for i, p in pos do
		if not TAGS[tags[i]] then
			hard[pkey(p)] = true
		end
	end
	local groupAt, groupOf, gFixed, gMembers, gAdj, G = {}, {}, {}, {}, {}, 0
	for i, p in pos do
		if TAGS[tags[i]] then
			local k = pkey(p)
			local g = groupAt[k]
			if not g then
				G += 1
				g = G
				groupAt[k], gMembers[g], gAdj[g], gFixed[g] = g, {}, {}, hard[k] == true
			end
			groupOf[i] = g
			table.insert(gMembers[g], i)
		end
	end
	if G == 0 then
		return nil
	end
	for _, t in tris do
		for e = 1, 3 do
			local a, b = t[e], t[e % 3 + 1]
			if pos[a] and pos[b] then
				local ga, gb = groupOf[a], groupOf[b]
				if ga and gb then
					if ga ~= gb then
						gAdj[ga][gb], gAdj[gb][ga] = true, true
					end
				elseif ga or gb then
					gFixed[ga or gb] = true -- border with eyes, mouth, scalp, neck: pinned
				end
			end
		end
	end

	-- slots = soft vertices; rest normals from the mesh
	local slotOf, slotVid, slotRest, slotN0, slotN1, nIdsAll, nRest, M = {}, {}, {}, {}, {}, {}, {}, 0
	for g = 1, G do
		for _, i in gMembers[g] do
			M += 1
			slotOf[i], slotVid[M], slotRest[M] = M, vertexId[i], pos[i]
			slotN0[M] = #nIdsAll + 1
			local ok, nids = pcall(em.GetVertexNormals, em, vertexId[i])
			for _, nid in (if ok and nids then nids else {}) do
				table.insert(nIdsAll, nid)
				table.insert(nRest, em:GetNormal(nid) or dn[i] or Vector3.zAxis)
			end
			slotN1[M] = #nIdsAll
		end
	end

	-- simulation nodes: twin groups, or coarse grid clusters of them on phones
	local nodeOfGroup, nodeGroups, N = {}, {}, 0
	if lowRes then
		local at = {}
		for g = 1, G do
			local p = pos[gMembers[g][1]]
			local k = key(floor(p.X / LOW_CELL), floor(p.Y / LOW_CELL), floor(p.Z / LOW_CELL))
			local node = at[k]
			if not node then
				N += 1
				node = N
				at[k], nodeGroups[node] = node, {}
			end
			nodeOfGroup[g] = node
			table.insert(nodeGroups[node], g)
		end
	else
		for g = 1, G do
			N += 1
			nodeOfGroup[g], nodeGroups[N] = N, { g }
		end
	end
	local boneList, boneCompact = { headBone }, { [headBone] = 1 }
	local spec = {
		n = N, rx = {}, ry = {}, rz = {}, nx = {}, ny = {}, nz = {}, fixed = {}, nbrs = {}, bone = {}, broad = 1,
	}
	for node = 1, N do
		local sum, nsum, fixed, set, list = Vector3.zero, Vector3.zero, false, {}, {}
		for _, g in nodeGroups[node] do
			local i = gMembers[g][1]
			sum += pos[i]
			local m = slotOf[i]
			nsum += if slotN1[m] >= slotN0[m] then nRest[slotN0[m]] else (dn[i] or Vector3.zAxis)
			fixed = fixed or gFixed[g]
			for h in gAdj[g] do
				local other = nodeOfGroup[h]
				if other ~= node and not set[other] then
					set[other] = true
					table.insert(list, other)
				end
			end
		end
		local p = sum / #nodeGroups[node]
		local nn = if nsum.Magnitude > 1e-6 then nsum.Unit else Vector3.zAxis
		spec.rx[node], spec.ry[node], spec.rz[node] = p.X, p.Y, p.Z
		spec.nx[node], spec.ny[node], spec.nz[node] = nn.X, nn.Y, nn.Z
		spec.fixed[node], spec.nbrs[node] = fixed, list
		local bone = dom[gMembers[nodeGroups[node][1]][1]] or headBone
		if not boneCompact[bone] then
			table.insert(boneList, bone)
			boneCompact[bone] = #boneList
		end
		spec.bone[node] = boneCompact[bone]
	end
	spec.nb = #boneList
	local s = Core.build(spec)

	-- slot -> node weights (one node in full res; nearby lattice nodes blended on phones), and node -> slots
	local swStart, swNode, swW, nodeSlots = table.create(M + 1, 0), {}, {}, {}
	for node = 1, N do
		nodeSlots[node] = {}
	end
	local function addW(m, node, w)
		table.insert(swNode, node)
		table.insert(swW, w)
		table.insert(nodeSlots[node], m)
	end
	for g = 1, G do
		for _, i in gMembers[g] do
			local m = slotOf[i]
			swStart[m] = #swNode + 1
			local node = nodeOfGroup[g]
			if not s.fixed[node] then
				if not lowRes then
					addW(m, node, 1)
				else
					local p, cands, ws, total = pos[i], { node }, {}, 0
					for e = s.ns[node], s.ns[node + 1] - 1 do
						table.insert(cands, s.nbr[e])
					end
					for k, c in cands do
						local d = (p - Vector3.new(s.rx[c], s.ry[c], s.rz[c])).Magnitude
						local w = math.max(0, 1 - d / (1.6 * LOW_CELL)) ^ 2
						ws[k], total = w, total + w
					end
					if total < 1e-6 then
						addW(m, node, 1)
					else
						for k, c in cands do
							if ws[k] > 0 then
								addW(m, c, ws[k] / total)
							end
						end
					end
				end
			end
		end
	end
	swStart[M + 1] = #swNode + 1

	-- pinchable: nose, lips, ears, and the cheeks (face skin near the Cheek bones); the rest of the face kneads
	local grabbable, cheeks = {}, {}
	for _, b in decoded.bones do
		if b.name == "CheekL" or b.name == "CheekR" then
			table.insert(cheeks, b.position)
		end
	end
	for i in slotOf do
		local ok = tags[i] ~= "face"
		for _, c in cheeks do
			ok = ok or (pos[i] - c).Magnitude < 0.42
		end
		grabbable[i] = ok or nil
	end

	if SoftBody.AUTO_NORMALS then
		for m = 1, M do
			if swStart[m + 1] > swStart[m] then
				for q = slotN0[m], slotN1[m] do
					em:ResetNormal(nIdsAll[q])
				end
			end
		end
	end

	return setmetatable({
		core = s, mesh = em, toLocal = toLocal, boneList = boneList, lowRes = lowRes == true, grabbable = grabbable,
		slotOf = slotOf, slotVid = slotVid, slotRest = slotRest, slotN0 = slotN0, slotN1 = slotN1,
		nIds = nIdsAll, nRest = nRest, swStart = swStart, swNode = swNode, swW = swW, nodeSlots = nodeSlots,
		stamp = table.create(M, 0), frame = 0,
		pIds = table.create(M), pVals = table.create(M), pLen = 0,
		nOut = table.create(#nIdsAll), nVals = table.create(#nIdsAll), nLen = 0,
		cWorld = table.create(MAX_CONTACTS, Vector3.zero), cVel = table.create(MAX_CONTACTS, Vector3.zero),
		gWorld = Vector3.zero,
	}, SoftBody)
end

-- World point (and velocity) into every bone's bind space, into core.q*.
function SoftBody:_query(p: Vector3, v: Vector3?)
	local s = self.core
	for b, bone in self.boneList do
		local inv = self.toLocal(bone)
		local lp = inv * p
		s.qx[b], s.qy[b], s.qz[b] = lp.X, lp.Y, lp.Z
		if v then
			local lv = inv:VectorToWorldSpace(v)
			s.qvx[b], s.qvy[b], s.qvz[b] = lv.X, lv.Y, lv.Z
		end
	end
end

-- A finger, palm or tool tip touching this frame (world sphere). friction 0..1 drags the skin along.
function SoftBody:touch(p: Vector3, radius: number, v: Vector3?, friction: number?)
	local s = self.core
	if s.cN >= MAX_CONTACTS then
		return
	end
	s.cN += 1
	self.cWorld[s.cN], self.cVel[s.cN] = p, v or Vector3.zero
	s.cr[s.cN], s.cfr[s.cN] = radius, friction or 0
end

-- Slap / bump shockwave at a world point with the hitting velocity (world).
function SoftBody:shock(p: Vector3, v: Vector3)
	self:_query(p, v)
	Core.shock(self.core)
end

-- Pinch the skin nearest p (within maxDist studs). True if something was grabbed.
function SoftBody:grab(p: Vector3, maxDist: number?): boolean
	self:_query(p)
	if Core.grab(self.core, maxDist or 0.3) then
		self.gWorld = p
		return true
	end
	return false
end

-- Move the pinch to world p. Returns wanted stretch / max stretch (> 1 = pulling past the limit).
function SoftBody:drag(p: Vector3): number
	self.gWorld = p
	return self.core.gRatio
end

-- Let go; the skin boings back. Returns how far it was stretched (studs).
function SoftBody:release(): number
	return Core.release(self.core)
end

function SoftBody:isGrabbing(): boolean
	return self.core.grabbing
end

-- Can the bare hand pinch at this decoded vertex (cheek, nose, lip, ear)?
function SoftBody:canGrab(v: number?): boolean
	return v ~= nil and self.grabbable[v] == true
end

-- Current bind-space displacement of decoded vertex v (pimples and blackheads ride the jelly).
function SoftBody:offset(v: number): Vector3
	local m = self.slotOf[v]
	if not m then
		return Vector3.zero
	end
	local s = self.core
	local ox, oy, oz = 0, 0, 0
	for q = self.swStart[m], self.swStart[m + 1] - 1 do
		local node, w = self.swNode[q], self.swW[q]
		ox += s.dx[node] * w
		oy += s.dy[node] * w
		oz += s.dz[node] * w
	end
	return Vector3.new(ox, oy, oz)
end

local function emitNode(self, s, i: number, pc: number, nc: number, normals: boolean): (number, number)
	local stamp, frame, swStart, swNode, swW = self.stamp, self.frame, self.swStart, self.swNode, self.swW
	local dx, dy, dz, gx, gy, gz = s.dx, s.dy, s.dz, s.gx, s.gy, s.gz
	for _, m in self.nodeSlots[i] do
		if stamp[m] ~= frame then
			stamp[m] = frame
			local ox, oy, oz, tx, ty, tz = 0, 0, 0, 0, 0, 0
			for q = swStart[m], swStart[m + 1] - 1 do
				local node, w = swNode[q], swW[q]
				ox += dx[node] * w
				oy += dy[node] * w
				oz += dz[node] * w
				tx += gx[node] * w
				ty += gy[node] * w
				tz += gz[node] * w
			end
			pc += 1
			self.pIds[pc] = self.slotVid[m]
			self.pVals[pc] = self.slotRest[m] + Vector3.new(ox, oy, oz)
			if normals then
				local g = Vector3.new(tx, ty, tz)
				for q = self.slotN0[m], self.slotN1[m] do
					local n = self.nRest[q] - g
					nc += 1
					self.nOut[nc] = self.nIds[q]
					self.nVals[nc] = n.Unit
				end
			end
		end
	end
	return pc, nc
end

function SoftBody:_write()
	local s = self.core
	local normals = not SoftBody.AUTO_NORMALS
	if normals then
		Core.gradients(s)
	end
	self.frame += 1
	local pc, nc = 0, 0
	for k = 1, s.awakeN do
		pc, nc = emitNode(self, s, s.awake[k], pc, nc, normals)
	end
	for k = 1, s.dirtyN do
		pc, nc = emitNode(self, s, s.dirty[k], pc, nc, normals)
	end
	s.dirtyN = 0
	-- reuse the arrays: trim last frame's tail instead of allocating new tables
	local pIds, pVals, nOut, nVals = self.pIds, self.pVals, self.nOut, self.nVals
	for q = pc + 1, self.pLen do
		pIds[q], pVals[q] = nil, nil
	end
	for q = nc + 1, self.nLen do
		nOut[q], nVals[q] = nil, nil
	end
	self.pLen, self.nLen = pc, nc
	if pc > 0 then
		self.mesh:BatchSetValues(pIds, pVals)
	end
	if nc > 0 then
		self.mesh:BatchSetValues(nOut, nVals)
	end
end

-- Call once per frame after the bones are posed (CustomerView:_frame after _kinematics).
function SoftBody:step(dt: number)
	local s = self.core
	if s.awakeN == 0 and s.cN == 0 and not s.grabbing and s.dirtyN == 0 then
		s.acc = 0
		return
	end
	debug.profilebegin("SoftBody")
	local nb = s.nb
	for c = 1, s.cN do
		for b, bone in self.boneList do
			local inv = self.toLocal(bone)
			local lp, lv = inv * self.cWorld[c], inv:VectorToWorldSpace(self.cVel[c])
			local o = (c - 1) * nb + b
			s.cx[o], s.cy[o], s.cz[o] = lp.X, lp.Y, lp.Z
			s.cvx[o], s.cvy[o], s.cvz[o] = lv.X, lv.Y, lv.Z
		end
	end
	if s.grabbing then
		local t = self.toLocal(self.boneList[s.gb]) * self.gWorld
		Core.setGrabTarget(s, t.X, t.Y, t.Z)
	end
	if Core.advance(s, dt) > 0 or s.dirtyN > 0 then
		self:_write()
	end
	debug.profileend()
end

----------------------------------------------------------------------------------------------------
-- Pure-math self-check (plain luau or Studio): integrator stability, ripples, dents, stretch, sleep,
-- frame-rate independence (20..144 fps) and no allocations in the hot loop.
function SoftBody.selfTest()
	-- 1) Linear stability of one mode: v' = v(1 - c h) - h w2 d ; d' = d + h v'. Spectral radius < 1 for
	-- every w2 in [K, K + 2*KC_MAX + KP + KG] (random-walk Laplacian eigenvalues lie in [0, 2]).
	local h = DT
	local w2max = K + 2 * KC_MAX + KP + KG
	for _, c in { C, C + CF } do
		assert(w2max * h * h < 4 - 2 * c * h, "SoftBody: step too large for the stiffest mode")
		for k = 0, 400 do
			local w2 = K + (w2max - K) * k / 400
			local a, b, cc, d = 1 - h * h * w2, h * (1 - c * h), -h * w2, 1 - c * h
			local tr, det = a + d, a * d - b * cc
			local disc = tr * tr - 4 * det
			local rho = if disc < 0 then sqrt(det) else math.max(math.abs((tr + sqrt(disc)) / 2), math.abs((tr - sqrt(disc)) / 2))
			assert(rho < 1, string.format("SoftBody: unstable mode w2=%.1f c=%.1f rho=%.6f", w2, c, rho))
		end
	end

	-- 2) A 25x25 triangulated sheet (spacing 0.035 like the face), pinned border, normals +Z.
	local W, SP = 25, 0.035
	local function sheet()
		local spec = { n = W * W, rx = {}, ry = {}, rz = {}, nx = {}, ny = {}, nz = {}, fixed = {}, nbrs = {} }
		for y = 0, W - 1 do
			for x = 0, W - 1 do
				local i = y * W + x + 1
				spec.rx[i], spec.ry[i], spec.rz[i] = x * SP, y * SP, 0
				spec.nx[i], spec.ny[i], spec.nz[i] = 0, 0, 1
				spec.fixed[i] = x == 0 or y == 0 or x == W - 1 or y == W - 1
				local list = {}
				for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { -1, -1 } } do
					local xx, yy = x + o[1], y + o[2]
					if xx >= 0 and yy >= 0 and xx < W and yy < W then
						table.insert(list, yy * W + xx + 1)
					end
				end
				spec.nbrs[i] = list
			end
		end
		return Core.build(spec)
	end
	local mid = (W // 2) * W + W // 2 + 1
	local far = mid + 6 -- six cells to the right
	local function finite(s)
		for i = 1, s.n do
			local x, y, z = s.dx[i], s.dy[i], s.dz[i]
			assert(x == x and y == y and z == z, "SoftBody: NaN")
			assert(x * x + y * y + z * z <= MAX_D * MAX_D + 1e-9, "SoftBody: displacement past the clamp")
		end
	end
	local function setQuery(s, x, y, z, vx, vy, vz)
		s.qx[1], s.qy[1], s.qz[1], s.qvx[1], s.qvy[1], s.qvz[1] = x, y, z, vx or 0, vy or 0, vz or 0
	end
	local function run(s, fps, seconds, each)
		local frames = math.round(seconds * fps)
		for f = 1, frames do
			if each then
				each(s, f)
			end
			Core.advance(s, 1 / fps)
			finite(s)
		end
	end
	local function asleep(s)
		if s.awakeN ~= 0 then
			return false
		end
		for i = 1, s.n do
			if s.dx[i] ~= 0 or s.dy[i] ~= 0 or s.dz[i] ~= 0 then
				return false
			end
		end
		return true
	end

	-- slap shockwave: ripple reaches six cells away, all settles to exact rest; same result at every fps
	local ref
	for _, fps in { 20, 30, 60, 90, 144 } do
		local s = sheet()
		setQuery(s, s.rx[mid], s.ry[mid], 0.05, 0, 0, -40)
		Core.shock(s)
		local reached = 0
		run(s, fps, 1, function(st)
			reached = math.max(reached, math.abs(st.dz[far]))
		end)
		assert(s.stepNo == 120, "SoftBody: 1 s should be 120 steps at " .. fps .. " fps, got " .. s.stepNo)
		assert(reached > 1e-4, "SoftBody: ripple did not travel")
		if not ref then
			ref = table.clone(s.dz)
		else
			for i = 1, s.n do
				assert(s.dz[i] == ref[i], "SoftBody: result depends on frame rate (" .. fps .. " fps)")
			end
		end
		run(s, fps, 3)
		assert(asleep(s), "SoftBody: shock did not settle to rest at " .. fps .. " fps")
		assert(Core.advance(s, 1 / fps) == 0, "SoftBody: work done while at rest")
	end

	-- irregular frame times (hitches up to 0.1 s) stay finite
	do
		local s = sheet()
		setQuery(s, s.rx[mid], s.ry[mid], 0.05, 0, 0, -150)
		Core.shock(s)
		for f = 1, 300 do
			Core.advance(s, ({ 1 / 144, 1 / 20, 1 / 60, 0.1, 1 / 33 })[f % 5 + 1])
			finite(s)
		end
	end

	-- finger pressing while chasing the dented surface (like the game's aim): dent bounded, then rests
	do
		local s = sheet()
		local depth = 0
		run(s, 60, 2, function(st)
			st.cN = 1
			st.cr[1], st.cfr[1] = 0.1, 0.2
			st.cx[1], st.cy[1], st.cz[1] = st.rx[mid], st.ry[mid], st.dz[mid] + 0.02
			st.cvx[1], st.cvy[1], st.cvz[1] = 0, 0, 0
		end)
		depth = -s.dz[mid]
		assert(depth > 0.03 and depth < DENT_MAX * 1.05, string.format("SoftBody: dent depth %.4f", depth))
		run(s, 60, 3)
		assert(asleep(s), "SoftBody: dent did not recover")
	end

	-- kneading: a high-friction palm sliding sideways drags the skin along
	do
		local s = sheet()
		local pulled = 0
		run(s, 60, 0.3, function(st)
			st.cN = 1
			st.cr[1], st.cfr[1] = 0.15, 1
			st.cx[1], st.cy[1], st.cz[1] = st.rx[mid], st.ry[mid], 0.1
			st.cvx[1], st.cvy[1], st.cvz[1] = 1.5, 0, 0
			pulled = math.max(pulled, st.dx[mid])
		end)
		assert(pulled > 0.005, "SoftBody: friction did not drag the skin")
	end

	-- pinch and stretch past the limit, release: clamps, overshoots (boing), rests
	do
		local s = sheet()
		setQuery(s, s.rx[mid], s.ry[mid], 0.01)
		assert(Core.grab(s, 0.3), "SoftBody: grab missed")
		run(s, 60, 1, function(st)
			Core.setGrabTarget(st, st.rx[mid], st.ry[mid], 1.0)
		end)
		assert(s.gRatio > 1, "SoftBody: stretch ratio")
		assert(s.dz[mid] > 0.4 and s.dz[mid] <= MAX_STRETCH + 1e-6, string.format("SoftBody: stretch %.3f", s.dz[mid]))
		assert(Core.release(s) > 0.6, "SoftBody: release length")
		local under = 0
		run(s, 60, 0.6, function(st)
			under = math.min(under, st.dz[mid])
		end)
		assert(under < -0.01, "SoftBody: no boing overshoot")
		run(s, 60, 4)
		assert(asleep(s), "SoftBody: stretch did not settle")
	end

	-- hot loop allocates nothing (after warm-up)
	do
		local s = sheet()
		local function frame(st, f)
			st.cN = 1
			st.cr[1], st.cfr[1] = 0.1, 0.5
			st.cx[1], st.cy[1], st.cz[1] = st.rx[mid] + math.sin(f * 0.1) * 0.1, st.ry[mid], 0.05
			st.cvx[1], st.cvy[1], st.cvz[1] = 1, 0, 0
			Core.advance(st, 1 / 60)
			Core.gradients(st)
		end
		setQuery(s, s.rx[mid], s.ry[mid], 0.05, 0, 0, -60)
		Core.shock(s)
		for f = 1, 120 do
			frame(s, f)
		end
		-- full collect only under plain luau (Roblox allows collectgarbage("count") only; its _G is a plain table)
		local collect = rawget(_G, "collectgarbage")
		if collect then
			collect("collect")
		end
		local before = gcinfo()
		for f = 121, 1120 do
			frame(s, f)
		end
		local grew = gcinfo() - before
		assert(grew < 4, string.format("SoftBody: hot loop allocated %.1f KB", grew))
	end
	return true
end

--[[ Studio probe for the one unverified assumption (skinned MeshPart + live vertex edits). Paste into a
LocalScript under StarterPlayerScripts (or the client command bar in Play). Expected: a head at (0, 10, 0)
turning left/right while its nose pumps in and out. Nose still = edits do not re-skin live on this build.

local Shared = game.ReplicatedStorage.Shared
local Client = game.Players.LocalPlayer.PlayerScripts:WaitForChild("Client")
local b = require(Client.MeshBuilder).build(require(Shared.MeshData).decode(require(Shared.meshes.HeadData)), { name = "SoftProbe" })
b.pivot(CFrame.new(0, 10, 0)); b.part.Parent = workspace
local ids, base = {}, {}
for i, tag in b.decoded.tags do
	if tag == "nose" and b.vertexId[i] then table.insert(ids, b.vertexId[i]); table.insert(base, b.mesh:GetPosition(b.vertexId[i])) end
end
local vals = table.create(#ids)
game:GetService("RunService").PreSimulation:Connect(function()
	local t = os.clock()
	b.bones.Head.Transform = CFrame.Angles(0, math.sin(t) * 0.5, 0)
	for k, p in base do vals[k] = p + Vector3.new(0, 0, -0.3 * (0.5 + 0.5 * math.sin(t * 6))) end
	b.mesh:BatchSetValues(ids, vals)
end)
]]

return SoftBody
