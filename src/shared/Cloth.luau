--!native
-- Cloth: keeps the cape out of the customer. The modelled cape only followed the shoulders, so whatever else moved came through it.
-- Here it hangs on a coarse net of bones instead (rig, once per shape); every step the net goes where the shoulders would have carried it
-- and is then pushed out of the arms, hands, legs and trunk the rig (BodyPose) has just posed. Pure, like BodyPose, whose space it uses.
local BodyPose = require(script.Parent:WaitForChild("BodyPose"))

local Cloth = {}
Cloth.__index = Cloth

local V = Vector3.new
local ZERO = Vector3.zero
local abs, min, max, exp, floor, clamp, sqrt = math.abs, math.min, math.max, math.exp, math.floor, math.clamp, math.sqrt
local dot, NONE = vector.dot, vector.zero -- the inner loops use plain vectors: in the game the same thing as a Vector3, in the tests much faster
local function fast(v: Vector3)
	return vector.create(v.X, v.Y, v.Z)
end

local COLUMNS, RINGS, CLOTH_V = 44, 10, 0.88 -- the modelled grid (build_body.py): columns round the neck, rings down to the hem
local ACROSS, DOWN = 11, { 3, 6.5, 10 } -- the net: every so many columns, on these rings; at the neck it is sewn to the chest
local GAP = 0.07 -- kept between the cloth and what is under it
Cloth.WRAP = 0.13 -- rig.wrap of whoever wears one: hands and forearms on the chest leave this much for the cloth under them
local SLEEVE = { 0.31, 0.32 } -- half the thickness of the upper arm with the shirt on
local GIVE = 0.5 -- how far neighbours of the net may part, as a share of the distance between them
local STILL = 0.02 -- moves smaller than this leave the cloth as it lies
local ROUNDS = 3
local REACH = 0.8 ^ 2 -- solids further from a point than this are not looked at until its next turn

-- shaped = CapeData after BodyPose.shape. The same mesh on the net's bones; .net is what Cloth.new needs.
function Cloth.rig(shaped)
	local chest, at = 1, {}
	for _, b in shaped.bones do
		at[b.name] = b.position
	end
	local used = {}
	for _, t in shaped.tris do
		for _, v in t do
			used[v] = true
		end
	end
	-- The outer cloth comes before its lining and hem. The mantle uses rings 0..4 of the robe.
	local grid = {}
	for v, tag in shaped.tags do
		if used[v] and (tag == "towel" or tag == "cape" or tag == "robe") and shaped.uvs[v].Y < 0.9 then
			local u = shaped.uvs[v]
			local key = floor(u.Y / CLOTH_V * RINGS + 0.5) * COLUMNS + floor(u.X * COLUMNS + 0.5) % COLUMNS
			grid[key] = grid[key] or v
		end
	end
	local out = table.clone(shaped)
	out.bones, out.skin = {}, table.clone(shaped.skin)
	local first = 0
	for _, b in shaped.bones do
		if b.name == "Pelvis" or b.name == "Chest" then
			table.insert(out.bones, b)
			chest = if b.name == "Chest" then #out.bones else chest
			first += 1
		end
	end
	local nodes = {}
	for r, ring in DOWN do
		for c = 0, ACROSS - 1 do
			local key = floor(c * COLUMNS / ACROSS + 0.5) % COLUMNS
			local a, b = grid[floor(ring) * COLUMNS + key], grid[math.ceil(ring) * COLUMNS + key]
			local share = {}
			for _, v in { a, b } do
				local s = shaped.skin[v]
				for j, id in s.ids do
					local name = shaped.bones[id].name
					share[name] = (share[name] or 0) + s.weights[j] * 0.5
				end
			end
			local p = shaped.positions[a]:Lerp(shaped.positions[b], 0.5)
			local name = `Net{(r - 1) * ACROSS + c + 1}`
			share.Chest, share.Pelvis = nil, nil -- as seen from the chest that stays where it is
			table.insert(nodes, { name = name, p = p, share = share })
			table.insert(out.bones, { name = name, parent = "Chest", position = p })
		end
	end
	local function weigh(ring: number, column: number)
		local ids, weights = {}, {}
		local function add(id: number, w: number)
			if w > 0.004 then
				table.insert(ids, id)
				table.insert(weights, w)
			end
		end
		local r = 0
		while r < #DOWN - 1 and ring >= DOWN[r + 1] do
			r += 1
		end
		local above = if r == 0 then 0 else DOWN[r]
		local low = min((ring - above) / (DOWN[r + 1] - above), 1)
		local c = column / COLUMNS * ACROSS
		local c0, f = floor(c) % ACROSS, c % 1
		for k, w in { [c0] = 1 - f, [(c0 + 1) % ACROSS] = f } do
			add(first + r * ACROSS + k + 1, w * low)
			if r > 0 then
				add(first + (r - 1) * ACROSS + k + 1, w * (1 - low))
			end
		end
		if r == 0 then
			add(chest, 1 - low)
		end
		return { ids = ids, weights = weights }
	end
	local solid = { ids = { chest }, weights = { 1 } }
	for v, tag in shaped.tags do
		local u = shaped.uvs[v]
		if not used[v] then
			out.skin[v] = solid
		elseif u.Y < 0.9 then
			out.skin[v] = weigh(u.Y / CLOTH_V * RINGS, u.X * COLUMNS)
		else
			if tag ~= "regal" or u.X > 0.5 then
				out.skin[v] = solid -- peg, neck band, clasp
			else -- the rolled hem: goes with the cloth it is sewn to
				local best, bd = 0, math.huge
				for c = 0, COLUMNS - 1 do
					local d = (shaped.positions[grid[RINGS * COLUMNS + c]] - shaped.positions[v]).Magnitude
					if d < bd then
						best, bd = c, d
					end
				end
				out.skin[v] = weigh(RINGS, best)
			end
		end
	end
	-- threads between neighbours of the net; b = 0 is the neck
	local threads = {}
	for i, node in nodes do
		local c = (i - 1) % ACROSS
		for _, b in { i - c + (c + 1) % ACROSS, max(i - ACROSS, 0) } do
			local to = if b == 0 then shaped.positions[grid[floor(c * COLUMNS / ACROSS + 0.5) % COLUMNS]] else nodes[b].p
			table.insert(threads, { a = i, b = b, give = (node.p - to).Magnitude * GIVE })
		end
	end
	-- the points that may not end up inside anything
	local points = {}
	local roll = false
	for _, t in shaped.tris do
		roll = roll or shaped.tags[t[1]] == "regal"
	end
	for ring = 2, RINGS do
		for c = 0, COLUMNS - 1 do
			if (c + ring) % 2 == 1 and abs(c - COLUMNS / 2) > COLUMNS / 4 then
				continue -- behind, where no hand gets, half of them will do
			end
			local v = grid[ring * COLUMNS + c]
			local s = out.skin[v]
			local q = { p = fast(shaped.positions[v]), ids = {}, w = {}, by = 0, r = if roll and ring == RINGS then 0.1 else 0 }
			for j, id in s.ids do
				if id ~= chest then
					table.insert(q.ids, id - first)
					table.insert(q.w, s.weights[j])
					q.by += s.weights[j] ^ 2
				end
			end
			q.by = 0.7 / max(q.by, 0.2)
			table.insert(points, q)
		end
	end
	out.net = { bib = shaped.tags[grid[0]] == "towel", roll = roll, nodes = nodes, points = points, threads = threads,
		joints = { UpperArmR = at.UpperArmR, UpperArmL = at.UpperArmL, DrapeR = at.DrapeR, DrapeL = at.DrapeL } }
	return out
end

function Cloth.new(net)
	local self = setmetatable({ net = net, d = {}, base = {}, solids = {}, near = {}, walls = {}, since = {}, turn = 0, awake = 0 }, Cloth)
	if net.bib then
		self.lag = { 0, 0, 0 }
	end
	for i in net.nodes do
		self.d[i], self.base[i] = NONE, NONE
	end
	return self
end

-- After rig:step(): puts the net's bones into rig.out. Everything here is as seen from the chest.
function Cloth:step(dt: number, rig, chest: CFrame)
	-- somebody who just sits and breathes costs nothing: it waits until a hand, elbow, knee or the chest has moved a little
	local since, still = self.since, true
	for i, p in { rig.arms.R.E, rig.arms.R.W, rig.arms.L.E, rig.arms.L.W, rig.legs.R.K, rig.legs.L.K, chest.Position, chest.LookVector, chest.UpVector } do
		if not since[i] or (p - since[i]).Magnitude > STILL then
			since[i], still = p, false
		end
	end
	self.awake = if still then self.awake - dt else 0.5 -- what was pushed aside falls back
	if self.awake < 0 then
		return
	end
	local net, d, base = self.net, self.d, self.base
	local out, k = rig.out, rig.shape.limb
	-- where the shoulders carry it
	local moves = {}
	for name, joint in net.joints do
		local at = CFrame.new(joint)
		moves[name] = at * (out[name] or CFrame.identity) * at:Inverse()
	end
	local keep = exp(-dt * 7)
	for i, node in net.nodes do
		local p = ZERO
		for name, w in node.share do
			p += (moves[name] * node.p - node.p) * w
		end
		base[i] = fast(p)
		d[i] *= keep
	end
	-- Only the two front columns of the short towel lag the chest. Keep their
	-- offsets in the target, before contact, so a folded arm still wins.
	if net.bib then
		local tilt = chest.LookVector.Y
		local drive = clamp(((self.tilt or tilt) - tilt) / max(dt, 1 / 240) * 0.05, -0.035, 0.085)
		self.tilt = tilt
		local blend = 1 - exp(-dt * 21)
		for row = 1, 3 do
			local lag = self.lag[row]
			self.lag[row] = lag + (drive - lag) * blend
			drive = self.lag[row]
			local offset = vector.create(0, 0, -drive * row / 3)
			local i = (row - 1) * ACROSS + 6
			base[i], base[i + 1] = base[i] + offset, base[i + 1] + offset
		end
	end
	-- what may not come through
	local back, solids, count = chest:Inverse(), self.solids, 0
	local function solid(a: Vector3, ab: Vector3, ra: number, rb: number)
		count += 1
		local o = solids[count] or {}
		solids[count] = o
		o.a, o.ab, o.k, o.r, o.dr = fast(back * a), fast(back:VectorToWorldSpace(ab)), 1 / max(ab:Dot(ab), 1e-6), ra + GAP, rb - ra
		return o
	end
	for s, a in rig.arms do
		-- the cape lies over the sleeve: whatever would slip in between it and the ribs comes out on the far side
		local o = solid(a.from, a.E - a.from, SLEEVE[1] * k, SLEEVE[2] * k)
		local up = vector.create(if s == "R" then 1 else -1, 0.6, 0)
		o.out = (up - o.ab * (dot(up, o.ab) * o.k)) * 0.6
		if net.roll then
			-- The gold hem can lift the robe into the rounded shirt panel
			-- between trunk and sleeve (build_body.py, chest).
			local panel = V((if s == "R" then 0.8 else -0.8) * rig.shape.chest, 0.76, 0.08)
			local radius = 0.45 * rig.shape.deep
			solid(chest * panel, ZERO, radius, radius)
		end
		for j = 2, #a.solids do
			local o = a.solids[j]
			solid(o.a, o.ab, o.ra, o.ra + o.dr)
		end
	end
	for _, leg in rig.legs do
		for _, o in { leg.thigh, leg.shin } do
			solid(o.a, o.ab, o.ra, o.ra + o.dr)
		end
	end
	-- each point against what is near it, looked up every third step; the trunk, which hardly moves under it, as a wall
	local near, walls = self.near, self.walls
	self.turn = (self.turn + 1) % 3
	for i, q in net.points do
		local list = near[i]
		if i % 3 ~= self.turn and list then
			continue
		end
		local p = q.p
		for j, id in q.ids do
			p += (base[id] + d[id]) * q.w[j]
		end
		if list then
			table.clear(list)
		else
			list = {}
			near[i] = list
		end
		for _, o in solids do
			local e = p - o.a
			e -= o.ab * clamp(dot(e, o.ab) * o.k, 0, 1)
			if dot(e, e) < REACH then
				table.insert(list, o)
			end
		end
		local at: any = p
		local by = rig:outOfTrunk(chest * V(at.x, at.y, at.z), GAP + q.r + 0.15)
		if by then
			local m = by.Magnitude
			local wall = { n = fast(chest:VectorToObjectSpace(by / m)), at = 0 }
			wall.at = dot(wall.n, p) + m - 0.15
			walls[i] = wall
		else
			walls[i] = nil
		end
	end
	-- A raised forearm can trap the heavy roll against the chest. Give the
	-- hem one more pass to settle after its neighbours have pulled it taut.
	for _ = 1, ROUNDS + (if net.roll then 1 else 0) do
		local met = false
		for i, q in net.points do
			local list, wall = near[i], walls[i]
			if not wall and #list == 0 then
				continue
			end
			local p, ids, w = q.p, q.ids, q.w
			for j, id in ids do
				p += (base[id] + d[id]) * w[j]
			end
			local at = p
			for _, o in list do
				local e = p - o.a
				local t = clamp(dot(e, o.ab) * o.k, 0, 1)
				e -= o.ab * t
				local r, m = o.r + o.dr * t + q.r, dot(e, e)
				if m < r * r and m > 1e-8 then
					if o.out then
						local to = e / sqrt(m) + o.out * (1 - sqrt(m) / r)
						p += to * (r / vector.magnitude(to)) - e
					else
						p += e * (r / sqrt(m) - 1)
					end
				end
			end
			if wall then
				local deep = wall.at - dot(wall.n, p)
				if deep > 0 then
					p += wall.n * deep
				end
			end
			if p ~= at then
				met = true
				local move = (p - at) * q.by
				for j, id in ids do
					d[id] += move * w[j]
				end
			end
		end
		if not met then
			break
		end
		for _, l in net.threads do
			local by = d[l.a] - (if l.b == 0 then NONE else d[l.b])
			local m = vector.magnitude(by)
			if m > l.give then
				by *= (1 - l.give / m) * 0.5
				d[l.a] -= if l.b == 0 then by * 2 else by
				if l.b ~= 0 then
					d[l.b] += by
				end
			end
		end
	end
	for i, node in net.nodes do
		local p = base[i] + d[i]
		out[node.name] = CFrame.new(p.x, p.y, p.z)
	end
end

-- Nothing pokes through: every mood, jolt and walk on every chair, several figures, measured on real vertices of the body and the cape as
-- their bones carry them, against the limbs between the posed joints. The exact but slow version: tools/analysis/clip_check.py.
function Cloth.selfTest()
	local shared = script.Parent
	local function need(name: string)
		return require(shared:WaitForChild(name))
	end
	local Chairs, Capes, Clippings, MeshData, Motion = need("Chairs"), need("Capes"), need("Clippings"), need("MeshData"), need("Motion")
	local meshes = shared:WaitForChild("meshes")
	local body, cape = MeshData.decode(require(meshes:WaitForChild("BodyData"))), MeshData.decode(require(meshes:WaitForChild("CapeData")))
	local THICK, outOf = BodyPose.THICK, BodyPose.outOf
	local limits = { -- { deepest allowed for a moment, how much of the time it may be over 0.05 }
		["arm in legs"] = { 0.12, 0.04 }, ["arm in trunk"] = { 0.13, 0.02 }, ["arm in arm"] = { 0.1, 0.03 }, ["leg in leg"] = { 0.16, 0.02 },
		["cape in arm"] = { 0.18, 0.08 }, ["cape in legs"] = { 0.08, 0.02 }, ["cape in trunk"] = { 0.12, 0.3 }, -- (the trunk as a solid is a little fatter than its mesh)
	}
	local worst, over, frames = {}, {}, {}
	local function play(silhouette: string, build: string, chair: string, capeId: string?, seconds: number, act)
		local b = BodyPose.shape(body, body.bones, silhouette, build)
		local c = capeId and Cloth.rig(BodyPose.shape(cape, body.bones, silhouette, build, Capes.BY_ID[capeId].shape))
		local cloth = c and Cloth.new(c.net)
		local rig = BodyPose.new(b.bones, Chairs.get(chair), 3, silhouette, build)
		rig.wrap = if c then Cloth.WRAP else 0
		local id = {}
		for i, bone in b.bones do
			id[bone.name] = i
		end
		-- a few vertices of each arm and lower leg
		local parts, seen = { armR = {}, armL = {}, legR = {}, legL = {} }, {}
		for v, tag in body.tags do
			local s, best = body.skin[v], 1
			for j, w in s.weights do
				best = if w > s.weights[best] then j else best
			end
			local name = body.bones[s.ids[best]].name
			local side = string.sub(name, -1)
			local part = if tag == "skin" and (side == "R" or side == "L") and not string.find(name, "UpperArm") then "arm" elseif string.find(name, "Shin") or string.find(name, "Foot") then "leg" else nil
			if part then
				seen[name] = (seen[name] or 0) + 1
				if seen[name] % (if part == "leg" then 40 elseif string.find(name, "%d") then 14 else 9) == 0 then
					table.insert(parts[part .. side], { p = b.positions[v], n = b.normals[v], skin = s })
				end
			end
		end
		local hem = {}
		if c then
			for v in c.uvs do
				if c.skin[v].ids[2] and v % 5 == 0 and c.normals[v].Y > -0.5 then
					table.insert(hem, { p = c.positions[v], n = c.normals[v], skin = c.skin[v] })
				end
			end
		end
		local k = rig.shape.limb
		local before
		for f = 1, seconds * 30 do
			local t = f / 30
			local chest, expr, spin = act(rig, t)
			rig:step(1 / 30, chest, expr, nil, spin)
			if cloth then
				cloth:step(1 / 30, rig, chest)
			end
			local joint = CFrame.new(b.bones[id.Chest].position)
			rig.out.Chest = joint:Inverse() * chest * joint
			if f % 3 ~= 0 or t < 0.5 then
				continue
			end
			local moves = Clippings.moves(b.bones, rig.out)
			local function at(name: string): Vector3
				return moves[id[name]] * b.bones[id[name]].position
			end
			local limbs = {}
			for _, s in { "R", "L" } do
				local function bone(kind: string, from: string, to: string)
					local a = at(from .. s)
					local ab = at(to .. s) - a
					limbs[kind .. s] = { a = a, ab = ab, k = 1 / ab:Dot(ab), ra = THICK[kind][1] * k, dr = (THICK[kind][2] - THICK[kind][1]) * k }
				end
				bone("Thigh", "Thigh", "Shin")
				bone("Shin", "Shin", "Foot")
				bone("Fore", "LowerArm", "Hand")
			end
			local function measure(what: string, points, by, in_, trunk: boolean?)
				local deep = 0
				for _, q in points do
					local p = Clippings.posed(q, by)
					for _, name in in_ do
						local d = outOf(limbs[name], p, 0)
						deep = max(deep, if d then d.Magnitude else 0)
					end
					local d = trunk and rig:outOfTrunk(p, 0)
					deep = max(deep, if d then d.Magnitude else 0)
				end
				frames[what] = (frames[what] or 0) + 1
				over[what] = (over[what] or 0) + (if deep > 0.05 then 1 else 0)
				if deep > (worst[what] or { 0 })[1] then
					worst[what] = { deep, string.format("%s %s on %s, %s, %s at %.1f s", silhouette, build, chair, capeId or "no cape", expr, t) }
				end
			end
			for s, o in { R = "L", L = "R" } do
				measure("arm in legs", parts["arm" .. s], moves, { "ThighR", "ThighL", "ShinR", "ShinL" })
				measure("arm in trunk", parts["arm" .. s], moves, {}, true)
				measure("arm in arm", parts["arm" .. s], moves, { "Fore" .. o })
				measure("leg in leg", parts["leg" .. s], moves, { "Thigh" .. o, "Shin" .. o })
			end
			if c then
				local by = Clippings.moves(c.bones, rig.out)
				measure("cape in arm", hem, by, { "ForeR", "ForeL" })
				measure("cape in legs", hem, by, { "ThighR", "ThighL", "ShinR", "ShinL" })
				measure("cape in trunk", hem, by, {}, true)
				for i, thread in c.net.threads do -- and it does not get there by stretching out of shape
					local apart = cloth.d[thread.a] - (if thread.b == 0 then NONE else cloth.d[thread.b])
					assert(vector.magnitude(apart) < thread.give * 2.5, `the cape is torn at {i}: {expr} on {chair}`)
				end
			end
			-- folded arms lie still: whatever holds them apart must not make them tremble
			local hands = { at("HandR"), at("HandL"), at("LowerArmR"), at("LowerArmL") }
			if before and expr == "annoyed" and before.expr == expr and chest == before.chest then
				for i, p in hands do
					assert(t - before.since < 0.8 or (p - before[i]).Magnitude < 0.06, `{silhouette} {build} on {chair}: folded arms tremble`)
				end
			end
			hands.expr, hands.chest, hands.since = expr, chest, if before and before.expr == expr then before.since else t
			before = hands
		end
	end

	-- { until, expression, how the chest leans, blow }
	local MOODS = {
		{ 1.5, "idle", V(0.03, 0, 0) }, { 3.2, "annoyed", V(0.03, 0, 0) }, { 4, "idle", V(0.03, 0, 0) }, { 4.6, "surprised", V(0.14, 0, 0) }, { 5.8, "happy", V(-0.03, 0, 0) },
		{ 6.8, "idle", V(0.03, 0, 0) }, { 7.2, "slapL", V(0.03, -0.14, -0.1), V(26, 0, 8) }, { 8.4, "annoyed", V(0.03, 0.15, 0.05) }, { 9.4, "drink", V(0.03, 0, 0) },
		{ 10.2, "knocked", V(0.38, 0, 0), V(0, 4, 30) }, { 11.2, "idle", V(0.03, -0.2, 0) },
	}
	local pivot = CFrame.new(0, 0.6, 0.05)
	local function moods(turned: number)
		local n, lean = 0, V(0.03, 0, 0)
		return function(rig, t: number)
			while n == 0 or (t > MOODS[n][1] and n < #MOODS) do
				n += 1
				if MOODS[n][4] then
					rig:hit(MOODS[n][4])
				end
			end
			lean += (MOODS[n][3] - lean) * 0.3
			if (MOODS[n][3] - lean).Magnitude < 0.002 then
				lean = MOODS[n][3]
			end
			return pivot * CFrame.Angles(lean.X, lean.Y, lean.Z) * pivot:Inverse(), MOODS[n][2], turned
		end
	end
	for _, c in {
		{ "classic", "regular", "stool", "towel" }, { "broad", "round", "wood", "cotton" }, { "curvy", "slim", "salon", "striped" },
		{ "classic", "regular", "barber", "silk", 1.57 }, { "curvy", "round", "throne", "gold" }, { "broad", "round", "salon", nil },
	} do
		play(c[1], c[2], c[3], c[4], MOODS[#MOODS][1], moods(c[5] or 0))
	end
	-- on foot, sitting down, getting up and queueing: no cape
	local function follow(plan, from: number)
		local o = {}
		return function(rig, t: number)
			plan.sample(from + t, o)
			rig.free = o.free
			local sits = if plan.bench and from + t < (plan.up or math.huge) then plan.bench else plan.chair
			if rig.sits ~= sits then
				rig.sits = sits
				rig:setChair(Chairs.get(sits))
			end
			return pivot * CFrame.Angles(o.chest.X, o.chest.Y, o.chest.Z) * pivot:Inverse(), o.face or "idle", o.spin
		end
	end
	for i, style in { "chatty", "ticklish", "chill", "sleepy", "vip", "angry" } do
		local chair = Chairs.ORDER[(i - 1) % #Chairs.ORDER + 1]
		local sil, build = if i % 2 == 0 then "broad" else "classic", if i % 2 == 0 then "round" else "regular"
		local plan = Motion.arrive(1, chair, style)
		play(sil, build, chair, nil, 3.4, follow(plan, plan.total - 3.4))
		play(sil, build, chair, nil, 3, follow(Motion.leave(1, chair, style), 0.5))
	end
	for n = 1, 3 do
		play("broad", "round", "wood", nil, 12, follow(Motion.wait(n), n * 7))
	end

	for what, limit in limits do
		local w, share = worst[what] or { 0, "" }, (over[what] or 0) / frames[what]
		assert(w[1] < limit[1], string.format("%s: %.2f studs deep, %s", what, w[1], w[2]))
		assert(share < limit[2], string.format("%s: visible %d%% of the time", what, share * 100))
	end
	return true
end

return Cloth
