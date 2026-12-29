-- Gestures, pure: the signs a player's gloves can make, and where on the screen a glove holds them up. client/Gesture strikes
-- them, client/Hands takes the finger poses, ReactionRules lets their ids through. tools/blender/render_hands.py draws them.
local Gestures = {}

local function V(x, y, z)
	return Vector3.new(x, y, z)
end
-- (Euler degrees like Hands.POSES, right hand)
local function finger(pose, name: string, a: Vector3, b: Vector3?, c: Vector3?)
	pose[name .. 1], pose[name .. 2], pose[name .. 3] = a, b or Vector3.zero, c or Vector3.zero
end
local FIST = { V(-88, 0, 0), V(-96, 0, 0), V(-60, 0, 0) }
local TUCKED = { V(0, -30, 45), V(0, -25, 35), V(0, -10, 25) } -- the thumb across the folded fingers
local OUT = { V(0, 38, 0), V(0, 8, 0), V(0, 6, 0) } -- the thumb square to the hand
local function pose(fingers)
	local p = {}
	for _, name in { "Thumb", "Index", "Middle", "Ring" } do
		local f = fingers[name] or (if name == "Thumb" then TUCKED else FIST)
		finger(p, name, f[1], f[2], f[3])
	end
	return p
end

-- look = where the fingers point, up = where the back of the hand faces: camera space, right hand (x right, y up, -z away).
-- aims = the finger follows the cursor instead (client/Gesture.aim). Icons: only old emoji, every font has them.
-- paid = only with the Fancy Hand Signs pass (Config.PASSES.handSigns). In the order of their number keys. (Never the middle finger on its own: selfTest.)
Gestures.LIST = {
	{ id = "point", name = "Point", icon = "☝️", aims = true, pose = pose({ Index = { V(2, 0, 0) } }) },
	{ id = "peace", name = "Peace", icon = "✌️", look = V(0, 1, 0), up = V(0, 0, 1), pose = pose({ Index = { V(2, 17, 0) }, Middle = { V(2, -13, 0) } }) },
	{ id = "fingerheart", paid = true, name = "Saranghae", icon = "💕", look = V(-1.2, 1, 0), up = V(0, 0, -1), pose = pose({
		Index = { V(57, 100, 0), V(-70, 0, 0), V(64, 0, 0) }, Thumb = { V(-6, -28, 27), V(2, 14, 7), V(11, -10, -5) },
	}) },
	{ id = "heart", paid = true, name = "Heart", icon = "❤️", both = true, look = V(0, 1, 0), up = V(1, 0, 0), pose = pose({
		Index = { V(-52, -20, 0), V(-6, 0, 0), V(-81, 0, 0) }, Middle = { V(-46, 0, 0), V(-25, 0, 0), V(-75, 0, 0) }, Ring = { V(-54, 20, 0), V(-5, 0, 0), V(-78, 0, 0) },
		Thumb = { V(-96, -21, 83), V(-3, 26, 27), V(15, -22, 4) },
	}) },
	{ id = "thumbsup", name = "Thumbs up", icon = "👍", look = V(-0.6, 0, -0.8), up = V(0.8, 0, -0.6), pose = pose({ Thumb = OUT }) },
	{ id = "ok", name = "OK", icon = "👌", look = V(0, 1, 0), up = V(0.8, 0, 0.6), pose = pose({
		Index = { V(-54, 3, 0), V(-19, 0, 0), V(-46, 0, 0) }, Middle = { V(-6, 0, 0), V(-6, 0, 0) }, Ring = { V(6, -10, 0) },
		Thumb = { V(-17, -16, 29), V(-14, -9, 14), V(0, 6, 8) },
	}) },
	{ id = "guns", paid = true, name = "Finger gun", icon = "👉", look = V(-0.85, 0.15, -0.5), up = V(0.5, 0, -0.85), pose = pose({ Index = { V(2, 0, 0) }, Middle = { V(2, 0, 0) }, Thumb = OUT }) },
	{ id = "rock", paid = true, name = "Rock on", icon = "🤘", look = V(0, 1, 0), up = V(0, 0, 1), pose = pose({ Index = { V(2, 8, 0) }, Ring = { V(2, -8, 0) } }) },
	{ id = "wave", name = "Wave", icon = "👋", look = V(0, 1, 0), up = V(0, 0, 1), pose = pose({
		Index = { V(-4, 10, 0) }, Middle = { V(-4, 0, 0) }, Ring = { V(-4, -10, 0) }, Thumb = { V(0, 20, 0) },
	}) },
}
Gestures.BY_ID = {}
for _, g in Gestures.LIST do
	Gestures.BY_ID[g.id] = g
end

Gestures.HOLD = 1.9 -- seconds a sign is held up
Gestures.AIM_HOLD = 6 -- ...and the pointing finger after the last poke
Gestures.UP = 0.45 -- ...and when it is up: the customer sees it now
Gestures.DEPTH = 1.9 -- studs in front of the stylist's eye (Hands keeps the wrist out of the nearest 1.25)

local MID = V(0, 0, -0.45) -- the middle of a glove, from its wrist
local HEART = V(0.36, -0.02, 0) -- the right wrist, from the middle of the heart (camera space)

-- Where a glove holds a sign up: at the same spot of the picture from any distance, beside the customer's face and inside the
-- ticket and the tool panel; the heart below the chin. fov = the camera's (vertical, radians), aspect = width / height of the
-- screen, back = how far the camera is behind the eye, t = seconds since it began.
function Gestures.place(g, left: boolean, camera: CFrame, fov: number, aspect: number, back: number, t: number): CFrame
	local depth = back + Gestures.DEPTH + (if g.both then 0.6 else 0) -- (two gloves up close would hide the face)
	local half = depth * math.tan(fov / 2) -- studs from the middle of the picture to its top
	local tall = aspect < 1 -- a phone held upright: no room beside the face
	local look, up = g.look, g.up
	local p
	if g.both then
		p = HEART + V(0, -0.52 * half, -depth)
	else
		p = V(math.min(0.72, aspect * 0.5) * half, (if tall then -0.45 else -0.08) * half, -depth)
	end
	if g.id == "wave" then
		look = V(math.sin(t * 11) * 0.45, 1, 0)
	elseif g.id == "guns" then -- pew, pew
		look += V(0, 0.7 * math.exp(-((t - Gestures.UP) % 0.45) * 9), 0) * (if t > Gestures.UP then 1 else 0)
	end
	local rot = CFrame.lookAlong(Vector3.zero, look.Unit, up)
	if not g.both then
		p -= rot * MID
	end
	if left then
		p = V(-p.X, p.Y, p.Z)
		rot = CFrame.lookAlong(Vector3.zero, V(-look.X, look.Y, look.Z).Unit, V(-up.X, up.Y, up.Z))
	end
	return camera * (CFrame.new(p) * rot)
end

-- Where a poke can land; the place in the list goes over the net.
Gestures.ZONES = { "nose", "cheek", "forehead", "belly" }
-- tag = what the ray met on the head mesh, p = where, in head data space (faces -Z). nil: nothing to poke there.
function Gestures.zone(tag: string, p: Vector3): string?
	if tag == "belly" or tag == "nose" then
		return tag
	elseif tag == "neck" or tag == "torso" or tag == "collar" or tag == "cloth" then
		return nil
	end
	return if p.Y > 3.2 then "forehead" else "cheek"
end

-- The ray on the tummy, like CustomerView:raycast (that one only knows the head). seat = the customer's seat frame.
-- shortcut: an ellipsoid between lap and ribs, the real body mesh if a finger is seen to miss a big belly.
local BELLY, BELLY_SIZE = V(0, 0.15, 0.1), V(0.9, 0.5, 0.58)
function Gestures.belly(seat: CFrame, origin: Vector3, dir: Vector3)
	local o, d = (seat:PointToObjectSpace(origin) - BELLY) / BELLY_SIZE, seat:VectorToObjectSpace(dir.Unit) / BELLY_SIZE
	local a, b, c = d:Dot(d), o:Dot(d), o:Dot(o) - 1
	local root = b * b - a * c
	if root < 0 or b > 0 then
		return nil
	end
	local dist = (-b - math.sqrt(root)) / a
	return { pos = origin + dir.Unit * dist, normal = seat:VectorToWorldSpace(((o + d * dist) / BELLY_SIZE).Unit), tag = "belly", dist = dist }
end

function Gestures.selfTest()
	assert(#Gestures.LIST == 9, "one per number key")
	for _, g in Gestures.LIST do
		assert(Gestures.BY_ID[g.id] == g, g.id .. " is there twice")
		local function straight(name: string): boolean
			return g.pose[name .. 1].X + g.pose[name .. 2].X > -60
		end
		assert(not straight("Middle") or straight("Index") or straight("Ring"), g.id .. ": a middle finger on its own")
		for _, back in if g.aims then {} else { 0, 1.6, 3.2 } do
			for _, aspect in { 0.46, 0.5625, 4 / 3, 16 / 9, 21 / 9 } do
				for _, left in { false, true } do
					for t = 0, Gestures.HOLD, 0.1 do
						local fov = math.rad(70)
						local p = Gestures.place(g, left, CFrame.identity, fov, aspect, back, t) * MID
						local half = -p.Z * math.tan(fov / 2)
						assert(math.abs(p.X) < half * aspect and math.abs(p.Y) < half * 0.75, g.id .. " leaves the picture")
						assert(-p.Z - back > 1.5, g.id .. " is in the player's eye")
						assert(g.both or aspect < 1 or math.abs(p.X) > 0.45 * half, g.id .. " covers the face")
					end
				end
			end
		end
	end
	assert(Gestures.zone("nose", V(0, 2.8, -1.2)) == "nose" and Gestures.zone("face", V(0.6, 2.8, -0.9)) == "cheek" and Gestures.zone("scalp", V(0, 4, 0)) == "forehead", "zones of the head")
	assert(Gestures.zone("torso", V(0, 1, -0.5)) == nil and Gestures.zone("neck", V(0, 1.8, -0.5)) == nil, "no poking below the chin but the belly")
	local seat = CFrame.new(5, 2, -3) * CFrame.Angles(0, 2, 0)
	local hit = Gestures.belly(seat, seat * V(0.2, 3, -5), seat:VectorToWorldSpace(V(-0.1, -2.7, 4.5)))
	local p = hit and seat:PointToObjectSpace(hit.pos)
	assert(p and p.Z < -0.3 and p.Z > -0.6 and seat:VectorToObjectSpace(hit.normal).Z < 0, "the tummy is met from the front")
	assert(not Gestures.belly(seat, seat * V(0, 3, -5), seat:VectorToWorldSpace(V(0, 0, 1))), "over the head is no belly")
	assert(not Gestures.belly(seat, seat * V(0, 1, -5), seat:VectorToWorldSpace(V(0, 0, 1))), "nor is the chest")
	return true
end

return Gestures
