-- ArmPath, pure: the line a stylist's sleeve follows from the glove. Your own arm always leaves the picture: it is laid out in the
-- camera's view, hardly nearer to it than the hand, so it looks as thick and runs off an edge from every angle, distance and zoom.
-- A partner's arm hangs in the world, from the glove to a shoulder. client/Hands draws both as a row of links.
local ArmPath = {}

local OUT = 1.3 -- the arm ends this far out, in half screens
local MARGIN = 0.5 -- and at least this many studs past the edge: a link must not end in the picture
local AROUND = 1.35 -- the elbow keeps this far from the middle of the head, as seen: the arm hides as little work as it can

local function bezier(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: number): Vector3
	local u = 1 - t
	return a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t)
end

-- Your own arm: control points in the world, or nil when the wrist is not in front of the camera.
-- fov = vertical, radians; aspect = width / height; side = 1 right hand, -1 left; back = the way out of the glove, away from the
-- fingers; overhead 0..1 = it comes from above (a head rub); sway = studs the elbow trails behind the hand
function ArmPath.offScreen(cam: CFrame, fov: number, aspect: number, side: number, wrist: Vector3, back: Vector3, overhead: number, head: Vector3?, sway: Vector3?)
	local w, b = cam:PointToObjectSpace(wrist), cam:VectorToObjectSpace(back)
	local depth = -w.Z
	if depth < 0.4 then
		return nil
	end
	local hy = depth * math.tan(fov / 2)
	local hx = hy * aspect
	-- toward the corner your shoulder is behind (or over the top), bent the way the glove already points
	local corner = Vector3.new(0.3 * w.X + side * 1.05 * math.min(hx, 1.4 * hy), -OUT * hy, 0):Lerp(Vector3.new(0.3 * w.X + side * 0.7 * hy, OUT * hy, 0), overhead)
	local to = Vector3.new(corner.X - w.X, corner.Y - w.Y, 0)
	to = (if to.Magnitude > 1e-3 then to.Unit else Vector3.new(0, -1, 0)) + Vector3.new(b.X, b.Y, 0) * 0.6
	to = to.Unit
	local ex, ey = hx * OUT + MARGIN, hy * OUT + MARGIN
	local tx = if math.abs(to.X) > 1e-4 then ((if to.X > 0 then ex else -ex) - w.X) / to.X else math.huge
	local ty = if math.abs(to.Y) > 1e-4 then ((if to.Y > 0 then ey else -ey) - w.Y) / to.Y else math.huge
	local far = math.max(math.min(tx, ty), 0.05)
	local e = w + to * far

	local mid = w:Lerp(e, 0.55) + Vector3.new(0, -0.12 * far, 0)
	if head then -- round the face, not over it: under the chin when it has to get past
		local h = cam:PointToObjectSpace(head)
		local off = Vector3.new(mid.X - h.X, mid.Y - h.Y, 0)
		if off.Magnitude < AROUND then
			local way = off + Vector3.new(side * 0.5, if overhead > 0.5 then 0.5 else -0.5, 0)
			mid += (if way.Magnitude > 1e-3 then way.Unit else Vector3.new(side, 0, 0)) * (AROUND - off.Magnitude)
		end
	end
	mid += if sway then cam:VectorToObjectSpace(sway) * Vector3.new(1, 1, 0) else Vector3.zero
	-- (each point where it is seen, but a little nearer: in front of the customer's knees and elbows)
	return wrist, cam * (w + b * math.min(0.8, far * 0.4, depth * 0.3)), cam * (mid * 0.9), cam * (e * 0.75)
end

-- A partner's: a rubber arm that hangs from glove to shoulder. seg = upper arm = forearm; past 2 * seg it stretches.
function ArmPath.hanging(wrist: Vector3, back: Vector3, shoulder: Vector3, seg: number, sway: Vector3?)
	local span = shoulder - wrist
	local far = span.Magnitude
	local dir = if far > 1e-3 then span / far else Vector3.yAxis
	local down = Vector3.new(0, -1, 0) + dir * dir.Y
	local bend = wrist + span * 0.5 + (if down.Magnitude > 1e-3 then down.Unit else Vector3.xAxis) * math.sqrt(math.max(seg * seg - far * far / 4, 0)) + (sway or Vector3.zero)
	return wrist, wrist:Lerp(bend, 0.7) + back * math.min(0.5, far * 0.2), shoulder:Lerp(bend, 0.7), shoulder
end

-- Your own sleeve never hides the face: how see-through a link is (0..0.8) when it lies over the head as seen. Camera space.
function ArmPath.overFace(link: Vector3, head: Vector3): number
	if link.Z >= -0.1 or head.Z >= -0.1 or link.Z < head.Z - 0.6 then
		return 0 -- beside the eye, or behind the head
	end
	local k = head.Z / link.Z -- the link carried to the head's depth
	return 0.8 * math.clamp((1.35 - math.sqrt((link.X * k - head.X) ^ 2 + (link.Y * k - head.Y) ^ 2)) / 0.3, 0, 1)
end

local STEPS = 48
-- Cuts a curve into at most `most` links of `pitch` studs (longer ones when that does not reach): `out[i]` = CFrame of link i,
-- X along the arm, from the glove on. Returns how many, and their length.
function ArmPath.links(a: Vector3, b: Vector3, c: Vector3, d: Vector3, pitch: number, most: number, out: { CFrame }): (number, number)
	local total, last = 0, a
	local at = table.create(STEPS)
	for i = 1, STEPS do
		local p = bezier(a, b, c, d, i / STEPS)
		total += (p - last).Magnitude
		at[i], last = total, p
	end
	local n = math.clamp(math.ceil(total / pitch - 1e-6), 1, most)
	pitch = math.max(pitch, total / n)
	local from, k = a, 1
	for i = 1, n do
		local want = math.min(i * pitch, total)
		while k < STEPS and at[k] < want do
			k += 1
		end
		local before = if k > 1 then at[k - 1] else 0
		local p = bezier(a, b, c, d, (k - 1 + (want - before) / math.max(at[k] - before, 1e-6)) / STEPS)
		local x = p - from
		x = if x.Magnitude > 1e-4 then x.Unit else Vector3.xAxis
		local z = x:Cross(if math.abs(x.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis).Unit
		out[i] = CFrame.fromMatrix(from + x * (pitch / 2), x, z:Cross(x)) -- (the last one may stick out past the end)
		from = p
	end
	return n, pitch
end

function ArmPath.selfTest()
	local rng = Random.new(3)
	local function some(a, b)
		return rng:NextNumber(a, b)
	end
	local links = {}
	local function chain(a, b, c, d, wrist)
		local n, pitch = ArmPath.links(a, b, c, d, 0.42, 24, links)
		local prev = wrist
		for i = 1, n do
			local x = links[i].RightVector
			assert((links[i].Position - x * pitch / 2 - prev).Magnitude < 0.45 * pitch, "a gap in the sleeve")
			assert(i == 1 or x:Dot(links[i - 1].RightVector) > 0.35, "a sleeve folded flat")
			prev = links[i].Position + x * pitch / 2
		end
		return n, pitch
	end
	for _ = 1, 4000 do
		-- any camera, phone upright to ultrawide, normal view to close-up; the hand anywhere it can be pointed, turned any way
		local cam = CFrame.new(some(-9, 9), some(3, 7), some(-9, 9)) * CFrame.Angles(0, some(-3, 3), 0) * CFrame.Angles(some(-0.6, 0.3), 0, 0)
		local fov, aspect, depth = math.rad(some(40, 70)), some(0.45, 2.4), some(0.9, 9)
		local hy = depth * math.tan(fov / 2)
		local wrist = cam * Vector3.new(some(-1, 1) * hy * aspect, some(-1, 1) * hy, -depth)
		local back = (cam.UpVector * some(-1, 1) - cam.LookVector * some(-0.3, 1) + cam.RightVector * some(-1, 1)).Unit
		local side = if some(0, 1) < 0.5 then 1 else -1
		local head = if some(0, 1) < 0.8 then wrist + Vector3.new(some(-1, 1), some(-1, 1), some(-1, 1)) else nil
		local a, b, c, d = ArmPath.offScreen(cam, fov, aspect, side, wrist, back, if some(0, 1) < 0.3 then some(0, 1) else 0, head, Vector3.new(some(-1, 1), some(-1, 1), 0) * 0.6)
		assert(a and b and c and d)
		local n = ArmPath.links(a, b, c, d, 0.42, 24, links)
		local tip = cam:PointToObjectSpace(d)
		local ey = -tip.Z * math.tan(fov / 2)
		assert(math.max(math.abs(tip.X) - ey * aspect, math.abs(tip.Y) - ey) > 0.3, "the arm ends in the picture")
		for i = 1, n do
			assert(-cam:PointToObjectSpace(links[i].Position).Z > 0.35 * depth, "the arm looms at the camera")
		end
		assert(ArmPath.offScreen(cam, fov, aspect, side, cam * Vector3.new(0, 0, 1), back, 0) == nil, "nothing to draw behind the camera")

		local shoulder = wrist + Vector3.new(some(-4, 4), some(-4, 2), some(-4, 4))
		a, b, c, d = ArmPath.hanging(wrist, back, shoulder, 2.5)
		n = ArmPath.links(a, b, c, d, 0.42, 24, links)
		assert((links[n].Position - shoulder).Magnitude < 1, "a partner's arm reaches their shoulder")
	end
	-- the usual ones: a glove whose back is to the stylist
	local cam = CFrame.new(0, 7, -5) * CFrame.Angles(0, math.pi, 0)
	for x = -2, 2, 0.5 do
		for y = -1.5, 1.5, 0.5 do
			local wrist = cam * Vector3.new(x, y, -4.5)
			local a, b, c, d = ArmPath.offScreen(cam, math.rad(70), 16 / 9, 1, wrist, (cam.RightVector * 0.5 - cam.UpVector * 0.7 - cam.LookVector * 0.5).Unit, 0, cam * Vector3.new(0, 0, -5.5))
			local n = chain(a, b, c, d, wrist)
			assert(n >= 3 and n <= 24, "links: " .. n)
		end
	end
	local head = Vector3.new(0, 0, -5)
	assert(ArmPath.overFace(Vector3.new(0, 0, -4), head) == 0.8, "a sleeve across the face is see-through")
	assert(ArmPath.overFace(Vector3.new(2, -2, -4), head) == 0 and ArmPath.overFace(Vector3.new(0, 0, -7), head) == 0, "beside or behind the head it is solid")
	return true
end

return ArmPath
