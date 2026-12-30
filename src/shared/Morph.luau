-- Morph, pure: something in the salon turning into something better (client/Upgrade plays it). It goes white, trembles, is squashed flat
-- and springs up as the new thing. Nothing changes until the camera has settled.
local Morph = {}

Morph.FLY = 0.32 -- the camera's way there, and back
Morph.SETTLE = 0.2
Morph.START = Morph.FLY + Morph.SETTLE
Morph.POP = Morph.START + 0.2
Morph.ROOM_AT = Morph.POP - 0.07 -- let the room start building under the white
Morph.LAST = Morph.POP + 0.2 + Morph.FLY
local SQUASH = 0.09
local FLAT, WIDE = 0.08, 1.6

-- At t seconds: how high and how wide it is (1 = as it was) and how white. flatAt = when it is flat and the new thing takes its place:
-- POP; earlier for what needs a moment to be built; 0 for a thing that was not there before. calm = Reduced Motion: it only changes colour.
function Morph.shape(t: number, flatAt: number, calm: boolean?): (number, number, number)
	if t <= Morph.START then
		return 1, 1, 0
	end
	local h, white = FLAT, 1
	if t >= Morph.POP then
		local u = t - Morph.POP
		h, white = 1 - (1 - FLAT) * math.exp(-21 * u) * math.cos(43 * u), math.max(0, 1 - u / 0.14)
	elseif t < flatAt then
		local press = flatAt - SQUASH
		local k = math.clamp((t - press) / SQUASH, 0, 1) ^ 2
		white = math.clamp((t - Morph.START) / (press - Morph.START), 0, 1)
		h = 1 + (FLAT - 1) * k + 0.04 * white * (1 - k) * math.sin((t - Morph.START) * 70)
	end
	if calm then
		return 1, 1, white
	end
	return h, math.min(1 / math.sqrt(h), WIDE), white
end

-- A part squashed about `base`: its new middle and size. It keeps its turn, so its size only follows the way each side mostly points.
function Morph.squash(cf: CFrame, size: Vector3, base: Vector3, h: number, w: number): (CFrame, Vector3)
	local by = Vector3.new(w, h, w)
	return CFrame.new(base + (cf.Position - base) * by) * cf.Rotation,
		Vector3.new(size.X * (cf.RightVector * by).Magnitude, size.Y * (cf.UpVector * by).Magnitude, size.Z * (cf.LookVector * by).Magnitude)
end

-- Where to look at something `radius` big from: as near as possible to the side `eye` is on, inside the room, with nothing in between.
-- clear(from, to) -> whether the way is free. `eye` itself if there is no such place.
function Morph.spot(at: Vector3, radius: number, eye: Vector3, clear: (Vector3, Vector3) -> boolean): Vector3
	local side = Vector3.new(eye.X - at.X, 0, eye.Z - at.Z)
	side = if side.Magnitude > 0.1 then side.Unit else -Vector3.zAxis
	local away = math.clamp(radius * 1.8 + 1, 3, 10)
	for _, far in { away, away * 0.7 } do
		for _, turn in { 0, 30, -30, 60, -60, 90, -90, 130, -130, 180 } do
			-- Look down on floor repairs, over the backs of the chairs.
			local across = if at.Y < 1 then 0.32 else 1
			for _, rise in if at.Y < 1 then { 0.95 } else { 0.5, 0.15, -0.35 } do
				local to = at + CFrame.Angles(0, math.rad(turn), 0) * (side * far * across) + Vector3.yAxis * (rise * far)
				to = Vector3.new(math.clamp(to.X, -32, 52), math.clamp(to.Y, 1.5, 13), math.clamp(to.Z, -18.5, 8.5)) -- (Kit.ROOM, x -34..54)
				if (to - at).Magnitude > far * 0.7 and clear(at, to) then
					return to
				end
			end
		end
	end
	return eye
end

-- Is `id` something this look of the salon (server/Shift refreshShop) has and the one before had not?
function Morph.gained(id: string, was, now): boolean
	local function has(l): boolean
		return l.chair == id or l.decor[id] == true or l.repairs[id] == true or table.find(l.unlocks, id) ~= nil
	end
	return has(now) and not (was and has(was))
end

function Morph.selfTest()
	assert(Morph.SETTLE == 0.2 and Morph.POP - Morph.START <= 0.25 and Morph.LAST < 1.3, "brief hold, then a quick change")
	for _, flatAt in { 0, Morph.ROOM_AT, Morph.POP } do
		local last = nil
		for t = 0, Morph.LAST, 1 / 60 do
			local h, w, white = Morph.shape(t, flatAt)
			assert(h > 0.05 and h < 1.4 and w > 0.8 and w <= WIDE and white >= 0 and white <= 1, "out of shape at " .. t)
			if t <= Morph.FLY + 0.2 then
				assert(h == 1 and w == 1 and white == 0, "do not start before the camera settles")
			end
			assert(not last or t < Morph.POP or t > Morph.POP + 0.05 or h > last, "it springs up at the pop")
			assert(Morph.shape(t, flatAt, true) == 1, "reduced motion keeps it still")
			last = h
		end
		local h, _, white = Morph.shape(if flatAt == 0 then Morph.POP else flatAt, flatAt)
		assert(h < 0.15 and white == 1, "the swap has to be hidden")
		h, _, white = Morph.shape(Morph.LAST, flatAt)
		assert(math.abs(h - 1) < 0.01 and white == 0, "it ends as the thing itself")
	end
	assert(math.abs(Morph.shape(0, Morph.POP) - 1) < 1e-6 and select(3, Morph.shape(0, Morph.POP)) == 0, "it starts as the old thing")

	local lying = CFrame.new(3, 4, 0) * CFrame.Angles(0, 0, math.pi / 2) -- its X points up
	local cf, size = Morph.squash(lying, Vector3.new(2, 1, 1), Vector3.new(1, 0, 0), 0.5, 2)
	assert((cf.Position - Vector3.new(5, 2, 0)).Magnitude < 1e-4 and (size - Vector3.new(1, 2, 2)).Magnitude < 1e-4, "a lying part")

	local at, eye = Vector3.new(0, 3, 0), Vector3.new(0, 6, -4)
	local free = Morph.spot(at, 2, eye, function() return true end)
	assert(math.abs(free.X) < 1e-3 and free.Z < -3, "straight ahead if nothing is in the way")
	assert(Morph.spot(at, 2, eye, function(_, to) return to.Z > 0 end).Z > 0, "else round it")
	assert(Morph.spot(at, 2, eye, function() return false end) == eye)
	local floor = Morph.spot(Vector3.zero, 3, eye, function() return true end)
	assert(floor.Y > 5 and floor.Z < -1 and floor.Z > -3, "see the floor over the chair")

	local was = { chair = "stool", decor = {}, repairs = { leak = true }, unlocks = { "starter" } }
	local now = { chair = "wood", decor = { plant = true }, repairs = { leak = true }, unlocks = { "starter", "wash" } }
	assert(Morph.gained("wood", was, now) and Morph.gained("plant", was, now) and Morph.gained("wash", was, now))
	assert(not Morph.gained("leak", was, now) and not Morph.gained("wood", now, now) and not Morph.gained("cotton", was, now), "nothing to see")
	return true
end

return Morph
