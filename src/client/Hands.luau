-- Hands: floppy skinned cartoon gloves. Wrist on an underdamped spring, rubber-hose forearm from an
-- off-screen shoulder, every bone on a secondary spring blending between the key poses of
-- design/rig.json. Also owns the 20 Hz Hands buffer layout and renders other players' hands.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local Hands = {}

-- Key poses copied from design/rig.json poses.hand (Euler degrees, R = Rx*Ry*Rz, right hand).
local function V(x, y, z)
	return Vector3.new(x, y, z)
end
Hands.POSES = {
	rest_open = { Index1 = V(-8, 4, 0), Index2 = V(-10, 0, 0), Index3 = V(-5, 0, 0), Middle1 = V(-10, 0, 0), Middle2 = V(-12, 0, 0), Middle3 = V(-6, 0, 0), Ring1 = V(-13, -4, 0), Ring2 = V(-15, 0, 0), Ring3 = V(-8, 0, 0), Thumb1 = V(0, -5, 10), Thumb2 = V(0, 0, 8), Thumb3 = V(0, 0, 5) },
	hover = { Wrist = V(12, 0, 0), Index1 = V(-18, 0, 0), Index2 = V(-18, 0, 0), Index3 = V(-10, 0, 0), Middle1 = V(-24, 0, 0), Middle2 = V(-24, 0, 0), Middle3 = V(-12, 0, 0), Ring1 = V(-30, 0, 0), Ring2 = V(-30, 0, 0), Ring3 = V(-15, 0, 0), Thumb1 = V(0, -12, 18), Thumb2 = V(0, 0, 12), Thumb3 = V(0, 0, 10) },
	point = { Index1 = V(0, 0, 0), Index2 = V(0, 0, 0), Index3 = V(0, 0, 0), Middle1 = V(-88, 0, 0), Middle2 = V(-95, 0, 0), Middle3 = V(-60, 0, 0), Ring1 = V(-88, 0, 0), Ring2 = V(-98, 0, 0), Ring3 = V(-62, 0, 0), Thumb1 = V(0, -30, 45), Thumb2 = V(0, -25, 35), Thumb3 = V(0, -10, 25) },
	pinch = { Wrist = V(-10, 0, 0), Index1 = V(-38, 0, 0), Index2 = V(-38, 0, 0), Index3 = V(-18, 0, 0), Middle1 = V(-60, 0, 0), Middle2 = V(-70, 0, 0), Middle3 = V(-40, 0, 0), Ring1 = V(-70, 0, 0), Ring2 = V(-80, 0, 0), Ring3 = V(-50, 0, 0), Thumb1 = V(0, -14, 19), Thumb2 = V(0, -10, 21), Thumb3 = V(0, -4, 5) },
	grip_clippers = { Index1 = V(-72, 0, 0), Index2 = V(-80, 0, 0), Index3 = V(-45, 0, 0), Middle1 = V(-76, 0, 0), Middle2 = V(-84, 0, 0), Middle3 = V(-48, 0, 0), Ring1 = V(-80, 0, 0), Ring2 = V(-88, 0, 0), Ring3 = V(-50, 0, 0), Thumb1 = V(0, -30, 40), Thumb2 = V(0, -18, 30), Thumb3 = V(0, -8, 20) },
	grip_scissors = { Wrist = V(0, 0, -15), Index1 = V(-12, 6, 0), Index2 = V(-10, 0, 0), Index3 = V(-6, 0, 0), Middle1 = V(-55, 0, 0), Middle2 = V(-70, 0, 0), Middle3 = V(-45, 0, 0), Ring1 = V(-62, 0, 0), Ring2 = V(-78, 0, 0), Ring3 = V(-50, 0, 0), Thumb1 = V(0, -20, 35), Thumb2 = V(0, -10, 25), Thumb3 = V(0, 0, 15) },
	grip_suction_wand = { Wrist = V(-14, 0, 0), Index1 = V(-35, 0, 0), Index2 = V(-28, 0, 0), Index3 = V(-15, 0, 0), Middle1 = V(-45, 0, 0), Middle2 = V(-40, 0, 0), Middle3 = V(-22, 0, 0), Ring1 = V(-70, 0, 0), Ring2 = V(-80, 0, 0), Ring3 = V(-50, 0, 0), Thumb1 = V(0, -21, 16), Thumb2 = V(0, -15, 8), Thumb3 = V(0, -6, 4) },
	hold_glass = { Wrist = V(0, 0, -80), Index1 = V(-48, 0, 0), Index2 = V(-50, 0, 0), Index3 = V(-28, 0, 0), Middle1 = V(-50, 0, 0), Middle2 = V(-52, 0, 0), Middle3 = V(-30, 0, 0), Ring1 = V(-54, 0, 0), Ring2 = V(-56, 0, 0), Ring3 = V(-32, 0, 0), Thumb1 = V(0, -20, 25), Thumb2 = V(0, -10, 15), Thumb3 = V(0, 0, 10) },
	massage_flat = { Wrist = V(-12, 0, 0), Palm = V(0, 0, 0), Index1 = V(8, 6, 0), Index2 = V(4, 0, 0), Index3 = V(2, 0, 0), Middle1 = V(8, 0, 0), Middle2 = V(4, 0, 0), Middle3 = V(2, 0, 0), Ring1 = V(8, -6, 0), Ring2 = V(4, 0, 0), Ring3 = V(2, 0, 0), Thumb1 = V(0, 15, 0), Thumb2 = V(0, 0, 0), Thumb3 = V(0, 0, 0) },
	massage_knead = { Wrist = V(-8, 0, 0), Palm = V(0, 0, 8), Index1 = V(-50, 0, 0), Index2 = V(-40, 0, 0), Index3 = V(-20, 0, 0), Middle1 = V(-55, 0, 0), Middle2 = V(-42, 0, 0), Middle3 = V(-22, 0, 0), Ring1 = V(-58, 0, 0), Ring2 = V(-45, 0, 0), Ring3 = V(-24, 0, 0), Thumb1 = V(0, -6, 25), Thumb2 = V(0, -6, 19), Thumb3 = V(0, -8, 5) },
	apply_cream = { Wrist = V(-16, 0, 0), Index1 = V(-6, -4, 0), Index2 = V(-4, 0, 0), Index3 = V(0, 0, 0), Middle1 = V(-6, 3, 0), Middle2 = V(-4, 0, 0), Middle3 = V(0, 0, 0), Ring1 = V(-85, 0, 0), Ring2 = V(-95, 0, 0), Ring3 = V(-60, 0, 0), Thumb1 = V(0, -28, 45), Thumb2 = V(0, -22, 35), Thumb3 = V(0, -10, 25) },
	slap_follow_through = { Wrist = V(28, -18, 0), Palm = V(0, 0, -8), Index1 = V(18, 10, 0), Index2 = V(10, 0, 0), Index3 = V(6, 0, 0), Middle1 = V(14, 0, 0), Middle2 = V(8, 0, 0), Middle3 = V(4, 0, 0), Ring1 = V(10, -10, 0), Ring2 = V(6, 0, 0), Ring3 = V(3, 0, 0), Thumb1 = V(0, 28, -10), Thumb2 = V(0, 10, 0), Thumb3 = V(0, 6, 0) },
}
Hands.POSES.swat = Hands.POSES.massage_flat -- flat stiff palm while swinging fast
Hands.POSE_NAMES = {
	"rest_open", "hover", "point", "pinch", "grip_clippers", "grip_scissors", "grip_suction_wand",
	"hold_glass", "massage_flat", "massage_knead", "apply_cream", "slap_follow_through", "swat",
}
local POSE_INDEX = {}
for i, n in Hands.POSE_NAMES do
	POSE_INDEX[n] = i
end

-- Attachments from rig.json assets.hand_R.attachments (asset space; bone rest frames are identity).
local ATTACH = {
	Grip = { "Palm", V(0, -0.25, -0.42) },
	PalmContact = { "Palm", V(0, -0.16, -0.3) },
	IndexTip = { "Index3", V(-0.2435, 0.02, -0.9187) },
	MiddleTip = { "Middle3", V(0, 0.02, -0.98) },
	ThumbTip = { "Thumb3", V(-0.53, -0.06, -0.58) },
}

-- rig.json hand_R bones (heads), used when HandData/MeshBuilder are unavailable.
local RIG_BONES = {
	{ "Forearm", nil, V(0, 0, 0.22) }, { "Wrist", "Forearm", V(0, 0, 0) }, { "Palm", "Wrist", V(0, 0, -0.12) },
	{ "Thumb1", "Palm", V(-0.2, -0.05, -0.15) }, { "Thumb2", "Thumb1", V(-0.38, -0.06, -0.32) }, { "Thumb3", "Thumb2", V(-0.47, -0.06, -0.46) },
	{ "Index1", "Palm", V(-0.21, 0.02, -0.5) }, { "Index2", "Index1", V(-0.2244, 0.02, -0.6794) }, { "Index3", "Index2", V(-0.2347, 0.02, -0.809) },
	{ "Middle1", "Palm", V(0, 0.02, -0.53) }, { "Middle2", "Middle1", V(0, 0.02, -0.72) }, { "Middle3", "Middle2", V(0, 0.02, -0.86) },
	{ "Ring1", "Palm", V(0.21, 0.02, -0.5) }, { "Ring2", "Ring1", V(0.2236, 0.02, -0.6695) }, { "Ring3", "Ring2", V(0.2331, 0.02, -0.7891) },
}
local TIPS = { Thumb3 = V(-0.53, -0.06, -0.58), Index3 = V(-0.2435, 0.02, -0.9187), Middle3 = V(0, 0.02, -0.98), Ring3 = V(0.2411, 0.02, -0.8888) }

local function fallbackDecoded()
	local bones = {}
	for _, b in RIG_BONES do
		table.insert(bones, { name = b[1], parent = b[2], position = b[3] })
	end
	return { bones = bones }
end

local MeshBuilder, decodedRight
do
	local ok, err = pcall(function()
		local MeshData = require(Shared:WaitForChild("MeshData", 10))
		local data = require(Shared:WaitForChild("meshes", 10):WaitForChild("HandData", 10))
		decodedRight = MeshData.decode(data)
		MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder", 10))
	end)
	if not ok then
		warn("[Hands] using fallback hands:", err)
	end
end

local function mx(p: Vector3)
	return Vector3.new(-p.X, p.Y, p.Z)
end

-- Mirror decoded mesh data across X for the left hand (new tables, never mutate the decode cache).
local function mirrorDecoded(d)
	local m = { uvs = d.uvs, colors = d.colors, skin = d.skin, tags = d.tags }
	if d.positions then
		m.positions = table.create(#d.positions)
		for i, p in d.positions do
			m.positions[i] = mx(p)
		end
	end
	if d.normals then
		m.normals = table.create(#d.normals)
		for i, n in d.normals do
			m.normals[i] = mx(n)
		end
	end
	if d.tris then
		m.tris = table.create(#d.tris)
		for i, t in d.tris do
			m.tris[i] = { t[1], t[3], t[2] } -- mirroring flips winding
		end
	end
	m.bones = {}
	for i, b in d.bones do
		m.bones[i] = { name = b.name, parent = b.parent, position = mx(b.position) }
	end
	return m
end

local FALLBACK = fallbackDecoded()
decodedRight = decodedRight or FALLBACK
local decodedLeft = mirrorDecoded(decodedRight)

-- Precompute per bone: local offset from its parent, display direction and length.
local function analyse(decoded, left)
	local rig = { bones = {}, byName = {}, left = left }
	local byName, firstChild = {}, {}
	for _, b in decoded.bones do
		byName[b.name] = b
		if b.parent and not firstChild[b.parent] then
			firstChild[b.parent] = b
		end
	end
	for _, b in decoded.bones do
		local parent = b.parent and byName[b.parent]
		local tail = if TIPS[b.name] then (if left then mx(TIPS[b.name]) else TIPS[b.name]) elseif firstChild[b.name] then firstChild[b.name].position else nil
		local dir = if tail then tail - b.position else Vector3.new(0, 0, -0.1)
		local info = {
			name = b.name,
			parent = if parent then b.parent else nil,
			pos = b.position,
			offset = b.position - (if parent then parent.position else Vector3.zero),
			dir = if dir.Magnitude > 1e-4 then dir.Unit else Vector3.new(0, 0, -1),
			len = dir.Magnitude,
		}
		table.insert(rig.bones, info)
		rig.byName[b.name] = info
	end
	rig.attach = {}
	for name, a in ATTACH do
		local bone = rig.byName[a[1]]
		local p = if left then mx(a[2]) else a[2]
		rig.attach[name] = { bone = a[1], offset = p - (if bone then bone.pos else Vector3.zero) }
	end
	return rig
end

local RIG_R = analyse(decodedRight, false)
local RIG_L = analyse(decodedLeft, true)

local folder = Instance.new("Folder")
folder.Name = "SalonHands"
folder.Parent = workspace

local SLEEVE = Color3.fromRGB(255, 120, 170)
local GLOVE = Color3.fromRGB(250, 250, 255)

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		p[k] = v
	end
	return p
end

local D2R = math.pi / 180
local ZERO = Vector3.zero

-- Pose angle for a bone in radians, mirrored for the left hand: (x, y, z) -> (x, -y, -z)
local function poseAngles(pose, bone, left)
	local v = pose[bone]
	if not v then
		return ZERO
	end
	v *= D2R
	return if left then Vector3.new(v.X, -v.Y, -v.Z) else v
end

function Hands.new(left: boolean, sleeveColor: Color3?)
	local rig = if left then RIG_L else RIG_R
	local decoded = if left then decodedLeft else decodedRight
	local h = {
		left = left,
		rig = rig,
		pos = Vector3.zero,
		vel = Vector3.zero,
		acc = Vector3.zero,
		rot = CFrame.new(),
		angVel = Vector3.zero,
		cf = CFrame.new(),
		target = CFrame.new(),
		shoulder = Vector3.zero,
		pose = "rest_open",
		ang = {}, -- [bone] = Vector3 radians
		angVel2 = {},
		boneWorld = {},
		tool = nil,
		toolGrip = CFrame.new(),
		toolTilt = Vector3.zero,
		toolTiltVel = Vector3.zero,
		jitter = 0,
		squeeze = 0,
		initialized = false,
	}
	for _, info in rig.bones do
		h.ang[info.name] = poseAngles(Hands.POSES.rest_open, info.name, left)
		h.angVel2[info.name] = Vector3.zero
	end
	h.model = Instance.new("Model")
	h.model.Name = if left then "LeftHand" else "RightHand"
	h.model.Parent = folder

	if MeshBuilder and decoded.positions then
		local ok, res = pcall(MeshBuilder.build, decoded, { name = h.model.Name .. "Mesh" })
		if ok and res then
			h.mesh = res
			res.part.CanQuery = false
			res.part.CanTouch = false
			res.part.CanCollide = false
			res.part.Parent = h.model
		elseif not ok then
			warn("[Hands] MeshBuilder failed:", res)
		end
	end
	if not h.mesh then
		-- parts glove: palm ball + a capsule per finger segment, posed by the same FK
		h.parts = {}
		h.palmPart = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(0.62, 0.36, 0.62), Color = GLOVE, Parent = h.model })
		for _, info in rig.bones do
			if string.match(info.name, "%d$") and info.len > 0.01 then
				h.parts[info.name] = part({
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(info.len + 0.12, 0.17, 0.17),
					Color = GLOVE,
					Parent = h.model,
				})
			end
		end
	end
	h.arm = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 0.42, 0.42), Color = sleeveColor or SLEEVE, Parent = h.model })
	h.cuff = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 0.6, 0.6), Color = GLOVE, Parent = h.model })
	return h
end

function Hands.destroy(h)
	if h.tool and h.toolOwned then
		h.tool:Destroy()
	end
	h.model:Destroy()
end

function Hands.setTarget(h, cf: CFrame, shoulder: Vector3)
	h.target = cf
	h.shoulder = shoulder
	if not h.initialized then
		h.initialized = true
		h.pos = cf.Position
		h.rot = cf.Rotation
		h.cf = cf
	end
end

function Hands.setPose(h, name: string)
	if Hands.POSES[name] then
		h.pose = name
	end
end

-- Kick the hand (slap recoil, tool kick).
function Hands.impulse(h, v: Vector3)
	h.vel += v
end

function Hands.attachTool(h, model: Model?, grip: CFrame?, owned: boolean?)
	if h.tool and h.toolOwned and h.tool ~= model then
		h.tool:Destroy()
	end
	h.tool = model
	h.toolOwned = owned
	h.toolGrip = grip or CFrame.new()
	h.toolTilt = Vector3.zero
	h.toolTiltVel = Vector3.zero
end

local function mirrorCF(cf: CFrame): CFrame
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	return CFrame.new(-x, y, z, r00, -r01, -r02, -r10, r11, r12, -r20, r21, r22)
end
Hands.mirrorCF = mirrorCF

local function attachCF(h, name): CFrame
	local a = h.rig.attach[name]
	local w = h.boneWorld[a.bone] or h.cf
	return w * CFrame.new(a.offset)
end

-- World frame of a rig attachment ("Grip", "PalmContact", "IndexTip", "MiddleTip", "ThumbTip").
function Hands.attachment(h, name: string): Vector3
	return attachCF(h, name).Position
end

-- Grip frame (Palm bone): tools are authored for the right hand and mirrored for the left.
function Hands.gripCFrame(h): CFrame
	return attachCF(h, "Grip") * (if h.left then mirrorCF(h.toolGrip) else h.toolGrip)
end

function Hands.toolCFrame(h): CFrame
	local tilt = h.toolTilt
	local jit = h.jitter
	local j = if jit > 0
		then CFrame.new((math.random() - 0.5) * jit, (math.random() - 0.5) * jit, (math.random() - 0.5) * jit)
		else CFrame.new()
	return Hands.gripCFrame(h) * j * CFrame.Angles(tilt.X, tilt.Y, tilt.Z)
end

function Hands.palmPosition(h): Vector3
	return Hands.attachment(h, "PalmContact")
end

local function stepRotation(h, k, c, dt)
	local err = h.target.Rotation * h.rot:Inverse()
	local axis, angle = err:ToAxisAngle()
	if angle > math.pi then
		angle -= 2 * math.pi
	end
	h.angVel += (axis * angle * k - h.angVel * c) * dt
	local w = h.angVel.Magnitude
	if w > 1e-5 then
		h.rot = CFrame.fromAxisAngle(h.angVel / w, w * dt) * h.rot
	end
	h.rot = h.rot:Orthonormalize()
end

-- steady = accessibility mode: stiffer, better damped
function Hands.step(h, dt: number, steady: boolean?)
	dt = math.min(dt, 1 / 20)
	local freq = if steady then 5.5 else 3.4
	local zeta = if steady then 0.8 else 0.36
	local w = 2 * math.pi * freq
	local k, c = w * w, 2 * zeta * w
	local prevVel = h.vel
	local sub = 3
	local sdt = dt / sub
	for _ = 1, sub do
		h.vel += ((h.target.Position - h.pos) * k - h.vel * c) * sdt
		h.pos += h.vel * sdt
		stepRotation(h, k * 0.8, c * 0.8, sdt)
	end
	h.acc = (h.vel - prevVel) / math.max(dt, 1e-3)
	h.cf = CFrame.new(h.pos) * h.rot

	-- bone springs toward the pose, plus floppy secondary motion from the hand's acceleration
	local pose = Hands.POSES[h.pose] or Hands.POSES.rest_open
	local localAcc = h.cf:VectorToObjectSpace(h.acc) * (if steady then 0.3 else 1)
	local localVel = h.cf:VectorToObjectSpace(h.vel)
	local left = h.left
	local rig = h.rig
	local fk, fc = 300, 15
	for _, info in rig.bones do
		local name = info.name
		local goal = poseAngles(pose, name, left)
		local kk, cc = fk, fc
		if name == "Wrist" then
			-- the floppy wrist: lags behind motion (flops up when pushed down, rolls when swiped sideways)
			goal += Vector3.new(
				math.clamp(-localVel.Y * 0.03, -0.6, 0.6),
				math.clamp(localVel.X * 0.03, -0.5, 0.5),
				0
			) * (if steady then 0.4 else 1)
			kk, cc = 140, 7
		elseif name ~= "Forearm" and name ~= "Palm" then
			if string.sub(name, 1, 5) == "Thumb" then
				goal += Vector3.new(0, 0, h.squeeze * 0.35 * (if left then -1 else 1))
			elseif string.sub(name, 1, 5) == "Index" then
				goal += Vector3.new(-h.squeeze * 0.3, 0, 0)
			end
		end
		local a, av = h.ang[name], h.angVel2[name]
		if name ~= "Forearm" then
			av += Vector3.new(-localAcc.Y * 0.004, 0, 0) -- fingers lag behind the hand's acceleration
		end
		av += ((goal - a) * kk - av * cc) * dt
		a += av * dt
		h.ang[name], h.angVel2[name] = a, av
		local transform = if name == "Forearm" then CFrame.new() else CFrame.Angles(a.X, a.Y, a.Z)
		local parentWorld = if info.parent then h.boneWorld[info.parent] else nil
		h.boneWorld[name] = (parentWorld or h.cf) * CFrame.new(info.offset) * transform
		if h.mesh then
			local bone = h.mesh.bones and h.mesh.bones[name]
			if bone then
				bone.Transform = transform
			end
		end
	end

	if h.mesh then
		h.mesh.pivot(h.cf)
	else
		local palm = h.boneWorld.Palm or h.cf
		h.palmPart.CFrame = palm * CFrame.new(0, -0.02, -0.2)
		for name, p in h.parts do
			local info = rig.byName[name]
			local wcf = h.boneWorld[name]
			local mid = wcf * (info.dir * info.len * 0.5)
			local tip = wcf * (info.dir * info.len)
			p.CFrame = CFrame.lookAt(mid, tip) * CFrame.Angles(0, math.pi / 2, 0)
		end
	end

	-- rubber-hose forearm from the shoulder to just behind the wrist
	local wristBack = h.cf * Vector3.new(0, 0.02, 0.22)
	local span = wristBack - h.shoulder
	local len = span.Magnitude
	if len > 0.05 then
		local mid = (h.shoulder + wristBack) / 2 + Vector3.new(0, -0.04, 0) * math.min(len, 6)
		h.arm.Size = Vector3.new(len, 0.42, 0.42)
		h.arm.CFrame = CFrame.lookAt(mid, wristBack) * CFrame.Angles(0, math.pi / 2, 0)
	end
	h.cuff.CFrame = CFrame.lookAt(wristBack, wristBack + h.cf.LookVector) * CFrame.Angles(0, math.pi / 2, 0)

	-- held tool: lags and tilts against the hand's motion
	if h.tool then
		local goal = Vector3.new(math.clamp(localVel.Z * 0.03, -0.5, 0.5), 0, math.clamp(-localVel.X * 0.04, -0.5, 0.5))
		h.toolTiltVel += ((goal - h.toolTilt) * 160 - h.toolTiltVel * 9) * dt
		h.toolTilt += h.toolTiltVel * dt
		h.tool:PivotTo(Hands.toolCFrame(h))
	end
end

----------------------------------------------------------------------------------------------------
-- Net buffer. Layout: u8 chair, u8 viewIndex, u8 count, then per hand (21 bytes):
-- f32 x,y,z (target position) | i8 look xyz | i8 up xyz | u8 pose | u8 tool (0 = none) | u8 flags
-- flags: bit0 left hand, bit1 using, bit2 active
local HAND_BYTES = 21

local function q(v)
	return math.clamp(math.round(v * 127), -127, 127)
end

function Hands.encode(chair: number, viewIndex: number, list)
	local b = buffer.create(3 + #list * HAND_BYTES)
	buffer.writeu8(b, 0, chair)
	buffer.writeu8(b, 1, viewIndex)
	buffer.writeu8(b, 2, #list)
	for i, e in list do
		local o = 3 + (i - 1) * HAND_BYTES
		local p, look, up = e.cf.Position, e.cf.LookVector, e.cf.UpVector
		buffer.writef32(b, o, p.X)
		buffer.writef32(b, o + 4, p.Y)
		buffer.writef32(b, o + 8, p.Z)
		buffer.writei8(b, o + 12, q(look.X))
		buffer.writei8(b, o + 13, q(look.Y))
		buffer.writei8(b, o + 14, q(look.Z))
		buffer.writei8(b, o + 15, q(up.X))
		buffer.writei8(b, o + 16, q(up.Y))
		buffer.writei8(b, o + 17, q(up.Z))
		buffer.writeu8(b, o + 18, POSE_INDEX[e.pose] or 1)
		buffer.writeu8(b, o + 19, e.tool or 0)
		buffer.writeu8(b, o + 20, (if e.left then 1 else 0) + (if e.using then 2 else 0) + (if e.active then 4 else 0))
	end
	return b
end

function Hands.decode(b: buffer)
	if typeof(b) ~= "buffer" or buffer.len(b) < 3 then
		return nil
	end
	local chair, view, count = buffer.readu8(b, 0), buffer.readu8(b, 1), buffer.readu8(b, 2)
	if buffer.len(b) < 3 + count * HAND_BYTES then
		return nil
	end
	local out = { chair = chair, view = view, hands = {} }
	for i = 1, math.min(count, 2) do
		local o = 3 + (i - 1) * HAND_BYTES
		local p = Vector3.new(buffer.readf32(b, o), buffer.readf32(b, o + 4), buffer.readf32(b, o + 8))
		local look = Vector3.new(buffer.readi8(b, o + 12), buffer.readi8(b, o + 13), buffer.readi8(b, o + 14)) / 127
		local up = Vector3.new(buffer.readi8(b, o + 15), buffer.readi8(b, o + 16), buffer.readi8(b, o + 17)) / 127
		if p ~= p or p.Magnitude > 1e5 or look.Magnitude < 0.1 or up.Magnitude < 0.1 then
			return nil -- NaN or garbage
		end
		local flags = buffer.readu8(b, o + 20)
		table.insert(out.hands, {
			cf = CFrame.lookAlong(p, look, up),
			pose = Hands.POSE_NAMES[buffer.readu8(b, o + 18)] or "rest_open",
			tool = buffer.readu8(b, o + 19),
			left = bit32.band(flags, 1) ~= 0,
			using = bit32.band(flags, 2) ~= 0,
		})
	end
	return out
end

-- Shoulder anchor for a stylist at an eye frame: off-screen below and to the side.
function Hands.shoulderFor(eyeCF: CFrame, left: boolean)
	return (eyeCF * CFrame.new(if left then -1.7 else 1.7, -2.3, 0.6)).Position
end

----------------------------------------------------------------------------------------------------
-- Remote players
local remotes = {} -- [userId] = {hands={[left]=hand}, last, toolIds}
local PLAYER_SLEEVES = {
	Color3.fromRGB(110, 200, 255), Color3.fromRGB(140, 230, 120), Color3.fromRGB(255, 190, 90), Color3.fromRGB(190, 140, 255),
}

-- toolFactory(index) -> (model, gripCFrame) or nil
function Hands.receive(userId: number, b: buffer, toolFactory)
	local data = Hands.decode(b)
	if not data or not Config.CHAIRS[data.chair] then
		return
	end
	local r = remotes[userId]
	if not r then
		local color = PLAYER_SLEEVES[userId % #PLAYER_SLEEVES + 1]
		r = { hands = {}, toolIds = {} }
		r.hands[true] = Hands.new(true, color)
		r.hands[false] = Hands.new(false, color)
		remotes[userId] = r
	end
	r.last = os.clock()
	local eye = Config.CHAIRS[data.chair] * Config.EYE
	local yaw = ((data.view - 1) % 4) * math.pi / 2
	eye = CFrame.new(eye.Position) * CFrame.Angles(0, yaw, 0) * eye.Rotation
	for _, e in data.hands do
		local h = r.hands[e.left]
		Hands.setTarget(h, e.cf, Hands.shoulderFor(eye, e.left))
		Hands.setPose(h, e.pose)
		h.jitter = if e.using and e.tool ~= 0 then 0.02 else 0
		if r.toolIds[e.left] ~= e.tool then
			r.toolIds[e.left] = e.tool
			local model, grip
			if e.tool ~= 0 and toolFactory then
				model, grip = toolFactory(e.tool)
				if model then
					model.Parent = h.model
				end
			end
			Hands.attachTool(h, model, grip, true)
		end
	end
end

function Hands.updateRemotes(dt: number)
	local now = os.clock()
	for userId, r in remotes do
		if now - r.last > 5 then
			Hands.removeRemote(userId)
		else
			Hands.step(r.hands[true], dt, false)
			Hands.step(r.hands[false], dt, false)
		end
	end
end

function Hands.removeRemote(userId: number)
	local r = remotes[userId]
	if r then
		Hands.destroy(r.hands[true])
		Hands.destroy(r.hands[false])
		remotes[userId] = nil
	end
end

return Hands
