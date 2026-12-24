-- Clippings: where cut hair lands on the customer's clothes. Pure: CustomerState counts it, client/Shed draws it.
-- Every scalp cell drops its hair on one fixed spot, so what lies where follows from the hair alone and only "swept so far"
-- travels over the network. Space: customer data space, like BodyPose (faces -Z).
local Clippings = {}

-- x, z from above; lap = on the thighs, else on the shoulders and chest. The height is whatever cloth is there (snap).
local SPOTS = { { 0, -0.55 }, { 0, 0.55 } }
for _, s in {
	{ 0.35, -0.5 }, { 0.7, -0.4 }, { 1.05, -0.35 }, { 0.5, -0.1 }, { 0.85, 0 }, { 1.25, 0 }, { 0.65, 0.3 }, { 1.05, 0.35 }, { 0.3, 0.55 },
	{ 0.45, -1, true }, { 0.75, -1.1, true }, { 0.45, -1.4, true }, { 0.75, -1.5, true }, { 0.6, -1.8, true },
} do
	table.insert(SPOTS, s)
	table.insert(SPOTS, { -s[1], s[2], s[3] })
end
Clippings.SPOTS = SPOTS
Clippings.TOP, Clippings.LAP = 1.35, -0.25 -- heights when there is no body to lie on

local function frac(x: number): number
	return x % 1
end

local maps = setmetatable({}, { __mode = "k" })
-- [cell] = spot. Hair falls outwards from where it grew, some of it close by, some of it further.
function Clippings.map(head, scalp: { number }): { number }
	if maps[head] then
		return maps[head]
	end
	local map, load = table.create(#scalp), table.create(#SPOTS, 0)
	for c, v in scalp do
		local n, a = head.normals[v], frac(v * 0.618034)
		local flat = Vector3.new(n.X, 0, n.Z)
		if flat.Magnitude < 0.25 then -- the crown: any way down
			flat = Vector3.new(math.cos(v * 2.4), 0, math.sin(v * 2.4))
		end
		local at = flat.Unit * (0.45 + 0.85 * a)
		if at.Z < -0.2 and frac(v * 0.381966) < 0.6 then
			at = Vector3.new(at.X * 0.8, 0, at.Z - 0.75) -- over the chest, into the lap
		end
		local best, bd = 1, math.huge
		for s, spot in SPOTS do
			local d = Vector2.new(at.X - spot[1], at.Z - spot[2]).Magnitude + 0.06 * load[s] -- shared out: every spot gets some
			if d < bd then
				best, bd = s, d
			end
		end
		map[c] = best
		load[best] += 1
	end
	maps[head] = map
	return map
end

-- The cloth of a shaped mesh (BodyPose.shape) thinned to 0.1 studs: { { p, n, skin } }, bind pose.
local CLOTH = { shirt = true, trim = true, pants = true }
function Clippings.cloth(data, isCape: boolean)
	local out, taken, seen = {}, {}, {}
	for _, t in data.tris do
		for k = 1, 3 do
			local v = t[k]
			if not seen[v] and (isCape or CLOTH[data.tags[v]]) then
				local p = data.positions[v]
				local key = `{p.X // 0.1},{p.Y // 0.1},{p.Z // 0.1}`
				if not taken[key] then
					taken[key] = true
					table.insert(out, { p = p, n = data.normals[v], skin = data.skin[v] })
				end
			end
			seen[v] = true
		end
	end
	return out
end

-- [bone index] = movement of the bind pose for BodyPose's Rig.out.
function Clippings.moves(bones, out): { CFrame }
	local byName, world, moves = {}, {}, {}
	for i, b in bones do -- parents come first
		byName[b.name] = i
		local up = b.parent and byName[b.parent]
		local at = CFrame.new(b.position - (if up then bones[up].position else Vector3.zero)) * (out[b.name] or CFrame.identity)
		world[i] = if up then world[up] * at else at
		moves[i] = world[i] * CFrame.new(-b.position)
	end
	return moves
end

function Clippings.posed(at, moves: { CFrame }): (Vector3, Vector3)
	local p, n = Vector3.zero, Vector3.zero
	for k, id in at.skin.ids do
		p += (moves[id] * at.p) * at.skin.weights[k]
		n += moves[id]:VectorToWorldSpace(at.n) * at.skin.weights[k]
	end
	return p, n
end

-- What each spot lies on: [spot] = { at = cloth point, layer }. layers = { { cloth, moves } } for the body and the cape.
-- slice = called now and then, may yield (the whole takes some 50 ms).
function Clippings.snap(layers, slice: () -> ())
	local points = {}
	for l, layer in layers do
		for i, at in layer.cloth do
			if i % 64 == 0 then
				slice()
			end
			local p, n = Clippings.posed(at, layer.moves)
			if n.Y > 0.25 then
				table.insert(points, { at = at, layer = l, p = p })
			end
		end
	end
	local out = {}
	for s, spot in SPOTS do
		slice()
		local best, bc = nil, math.huge
		for _, q in points do
			local p = q.p
			local fits = if spot[3] then p.Z < -0.7 and p.Y < 0.7 and p.Y > -1 else p.Y > 0.5
			if fits and not q.used then
				local cost = Vector2.new(p.X - spot[1], p.Z - spot[2]).Magnitude - 0.5 * p.Y -- from above: the cape before the shirt
				if cost < bc then
					best, bc = q, cost
				end
			end
		end
		if best then
			for _, q in points do -- crossed legs leave less room: next to each other, not in each other
				q.used = q.used or (q.p - best.p).Magnitude < 0.14
			end
			out[s] = best
		end
	end
	return out
end

return Clippings
