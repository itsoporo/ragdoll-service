-- After Hours on this client: a card that explains the evening's game (Shared.AfterHours) while its stage is built, a round on that stage, and
-- back to the day's card, which waits underneath (HUD.setDecorating). The server deals each round, spends the play for it and keeps the score (server/AfterHours); what
-- is counted here is only what is drawn until its answer comes.
--   Fly Swat: a customer in our own chair (a real CustomerView, on this client alone), and flies that land on their face.
--   Nap Raid: somebody asleep, with half the salon in their hair (client/NapStage).
--   Wig Rescue: two dummy heads on our gloves, carried by the pointer. Heads and wigs are Blender meshes (tools/blender/build_wigs.py), frozen: no editable memory.
-- Everything is built for the stage and freed by stop(), which may come at any moment: the next day opens, another salon, LEAVE.
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("AfterHours"))
local Config = require(Shared:WaitForChild("Config"))
local MeshData = require(Shared:WaitForChild("MeshData"))
local Net = require(Shared:WaitForChild("Net"))
local Orders = require(Shared:WaitForChild("Orders"))
local SalonEvents = require(Shared:WaitForChild("SalonEvents"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Fx = require(script.Parent:WaitForChild("Fx"))
local Hands = require(script.Parent:WaitForChild("Hands"))
local Hud = require(script.Parent:WaitForChild("HudAfter"))
local HudLobby = require(script.Parent:WaitForChild("HudLobby"))
local Input = require(script.Parent:WaitForChild("Input"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local NapStage = require(script.Parent:WaitForChild("NapStage"))
local PassKeys = require(script.Parent:WaitForChild("PassKeys"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local AfterHours = {}

local V, rgb = Vector3.new, Color3.fromRGB
local ZERO, IDENT = Vector3.zero, CFrame.identity
local WHITE, BLACK, GOLD = Color3.new(1, 1, 1), Color3.new(), Ui.C.star
local AIM_SPEED = 0.95 -- of the screen's height a second, with the stick or the keys

local hooks -- {free() -> make room in memory, hands(playing), toast(text), profile()}
-- The game that is open: {game, ui, stage, film, phase, id, plan, round = Rules.round, best, t0 = os.clock() of GO, aim, strike, shown, opensAt, ready, free = it takes no play, saying = until when big words stay up}
-- phase: "intro", "ask" the server, "play" (from the 3, 2, 1 on), "over". shown = a card is up: the intro, or the result.
-- stage = nil until it is built (while the intro is read). film = the intro's {view = ViewportFrame, world, hit(words), step(t, ...)}
local run = nil
local paying = false -- Roblox took the Robux for a play: it is on its way, and nobody pays twice meanwhile
if Config.AFTER.product > 0 then
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(_, product, bought)
		paying = paying or (bought and product == Config.AFTER.product)
	end)
end

----------------------------------------------------------------------------------------------------
-- Shared by both games

local function blob(parent: Instance?, size: Vector3, color: Color3, at: CFrame, clear: number?): BasePart
	local p = Instance.new("Part")
	p.Size, p.Color, p.CFrame, p.Transparency = size, color, at, clear or 0
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType, mesh.Parent = Enum.MeshType.Sphere, p
	p.Parent = parent
	return p
end

local function touch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- The palm at `palm`, the back of the hand toward `back`, the fingers along `along`.
local function palmAt(h, palm: Vector3, along: Vector3, back: Vector3)
	local rot = CFrame.lookAlong(ZERO, along, back)
	h.keep = 0
	Hands.setTarget(h, CFrame.new(palm - rot:VectorToWorldSpace(Hands.workOffset(h, "PalmContact"))) * rot, Hands.shoulderFor(CameraRig.eyeCFrame(), h.left))
end

-- A dummy out of blobs, for when there is no memory for the mesh (Shared.meshes.Mannequin): ivory, eyes shut, on a turned foot. It is
-- moved by the middle of its head; k = its size.
local function dummy(parent: Instance, k: number): Model
	local m = Instance.new("Model")
	local ivory, wood = rgb(240, 226, 202), rgb(150, 96, 62)
	local function add(size: Vector3, color: Color3, at: CFrame)
		return blob(m, size * k, color, CFrame.new(at.Position * k) * at.Rotation)
	end
	m.PrimaryPart = add(V(1.76, 2.02, 1.8), ivory, IDENT)
	add(V(0.8, 1.3, 0.8), ivory:Lerp(wood, 0.12), CFrame.new(0, -1.1, 0.05))
	add(V(1.5, 0.3, 1.5), wood, CFrame.new(0, -1.62, 0.05))
	add(V(1.1, 0.24, 1.1), wood:Lerp(WHITE, 0.18), CFrame.new(0, -1.48, 0.05))
	add(V(0.28, 0.42, 0.36), ivory:Lerp(wood, 0.08), CFrame.new(0, -0.08, -0.92))
	add(V(0.42, 0.15, 0.16), rgb(206, 92, 96), CFrame.new(0, -0.5, -0.8))
	for _, side in { -1, 1 } do
		add(V(0.36, 0.055, 0.12), rgb(74, 54, 60), CFrame.new(0.36 * side, 0.1, -0.83) * CFrame.Angles(0, -0.35 * side, 0.12 * side))
		add(V(0.3, 0.2, 0.12), rgb(238, 178, 164), CFrame.new(0.52 * side, -0.24, -0.72) * CFrame.Angles(0, -0.6 * side, 0))
	end
	m.Parent = parent
	return m
end

-- They did something at x, y (Rules.act): count it here, tell the server. at = where that was, to draw it. Returns what it hit, and the points.
local function act(r, at: Vector3, x: number, y: number?): (number?, number?)
	local t = os.clock() - r.t0
	local i, pts = Rules.act(r.round, t, x, y)
	if not pts then
		return nil, nil
	end
	Net.get().AfterHit:FireServer(r.id, t, x, y)
	if pts > 1 then
		Fx.burst("stars", at)
		Sfx.play("ding", nil, 0.7, 1.5)
	elseif pts > 0 then
		Fx.burst("sparkle", at)
	end
	local p = workspace.CurrentCamera:WorldToViewportPoint(at)
	r.ui.float(Vector2.new(p.X, p.Y), if pts > 0 and i and r.plan[i].golden then Ui.translate("GOLDEN FLY!") elseif pts > 0 then "+" .. pts else tostring(pts), if pts > 1 then GOLD elseif pts > 0 then WHITE else Ui.C.stamp)
	return i, pts
end

----------------------------------------------------------------------------------------------------
-- Fly Swat

local FLY = 1.5 -- how much bigger than life
local COMING = 0.6 -- seconds on the way to where it lands

local function fallbackFly(gold: boolean): Model
	local m = Instance.new("Model")
	local coat = if gold then GOLD else rgb(46, 52, 74)
	local function add(size: Vector3, color: Color3, at: CFrame, clear: number?)
		return blob(m, size * FLY, color, CFrame.new(at.Position * FLY) * at.Rotation, clear)
	end
	local body = add(V(0.17, 0.15, 0.24), coat, CFrame.new(0, 0.1, 0.05))
	add(V(0.13, 0.12, 0.11), coat:Lerp(BLACK, 0.25), CFrame.new(0, 0.11, -0.11))
	for _, side in { -1, 1 } do
		add(V(0.075, 0.09, 0.075), rgb(206, 58, 66), CFrame.new(0.055 * side, 0.13, -0.15))
		add(V(0.11, 0.05, 0.26), rgb(222, 236, 250), CFrame.new(0.1 * side, 0.18, 0.13) * CFrame.Angles(0.25, 0.45 * side, 0), 0.35)
		add(V(0.05, 0.1, 0.05), rgb(30, 32, 46), CFrame.new(0.08 * side, 0.03, -0.03) * CFrame.Angles(0, 0, 0.6 * side))
	end
	m.PrimaryPart = body
	body.PivotOffset = body.CFrame:Inverse() -- its feet
	return m
end

local function flyPart(data, name)
	local made = MeshBuilder.build(data, { name = name, rigid = true, static = true })
	if not made then
		return nil
	end
	if made.mesh then
		made.part:Destroy()
		made.mesh:Destroy()
		return nil
	end
	local part = made.part
	part.CanQuery, part.CanTouch, part.CastShadow = false, false, false
	made.pivot(IDENT)
	return part
end

local function flyModel(gold: boolean, sharedWings: MeshPart?): Model
	local m = Instance.new("Model")
	local ok, complete = pcall(function()
		local shell, membranes = require(script.Parent:WaitForChild("FlyMesh"))(gold, FLY)
		local body = flyPart(shell, "Fly")
		if not body then return false end
		body.Parent = m
		m.PrimaryPart = body
		body.PivotOffset = body.CFrame:Inverse() -- its feet
		if gold then
			body.Material, body.Reflectance = Enum.Material.Metal, 0.16
		end
		local wings = if sharedWings then sharedWings:Clone() else flyPart(membranes, "Wings")
		if not wings then return false end
		wings.DoubleSided, wings.Transparency = true, 0.34
		wings.Parent = m
		return true
	end)
	if ok and complete then return m end
	if not ok then warn("[AfterHours] fly mesh:", complete) end
	m:Destroy()
	return fallbackFly(gold)
end

local fly = {}

function fly.build(_r)
	local CustomerView = require(script.Parent:WaitForChild("CustomerView"))
	local seed = math.random(1, 1000000)
	local view = CustomerView.new(CameraRig.chair(), { order = Orders.generate(Random.new(seed), { starter = true }, false), seed = seed })
	if not view then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "AfterHours", workspace
	local stage = { view = view, folder = folder, tracks = {} }
	local plain = flyModel(false, nil)
	local gold = flyModel(true, plain:FindFirstChild("Wings"))
	stage.tracks[1] = { plain = plain, gold = gold }
	stage.tracks[2] = { plain = plain:Clone(), gold = gold:Clone() }
	return stage
end

function fly.free(stage)
	Sfx.loop("fly_loop", false)
	for _, track in stage.tracks do
		track.plain:Destroy()
		track.gold:Destroy()
	end
	stage.folder:Destroy()
	stage.view:destroy()
end

-- The result is up: until the next round nothing of the stage is drawn, moves or costs anything.
function fly.rest(stage)
	Sfx.loop("fly_loop", false)
	stage.view.resting, stage.view.model.Parent, stage.folder.Parent = true, nil, nil
end

function fly.reset(stage, r)
	stage.view.resting, stage.view.model.Parent, stage.folder.Parent = nil, workspace, workspace
	stage.nextSlap, stage.keep = 0, 0 -- when the glove may slap again, and until when it stays where it slapped
	for k, track in stage.tracks do
		-- list = its numbers in the plan, at = the one it is on; spot = where that one sits; fall = it was hit
		track.list, track.at, track.pos, track.spot, track.fall = {}, 1, nil, nil, nil
		for i, e in r.plan do
			if e.track == k then
				table.insert(track.list, i)
			end
		end
	end
end

-- Where spot i is on this face, in the space of their head: the point and the way out of the skin, or of the fringe over it.
local function spotOn(view, i: number)
	local head = view:_world(view.iHead)
	local from = view.headC + V(Rules.SPOTS[i][1], Rules.SPOTS[i][2], -3)
	local hit = view:raycast(head * from, head:VectorToWorldSpace(Vector3.zAxis))
	local pos = if hit then head:PointToObjectSpace(hit.pos) else from + V(0, 0, 2.1)
	local out = if hit then head:VectorToObjectSpace(hit.normal) else -Vector3.zAxis
	local strand = view.hair and view.hair:hit(from, Vector3.zAxis)
	if strand and strand.Z < pos.Z + 0.1 then
		pos, out = V(pos.X, pos.Y, strand.Z - 0.08), V(0, 0.3, -1).Unit
	end
	return { pos = pos, out = out, turn = math.random() * 6 }
end

-- The intro's film: flies land on this very customer (a frozen copy) and the glove gets them. Yields; returns step(seconds, active hand).
function fly.film(stage, film)
	local view, world = stage.view, film.world
	task.wait(0.2) -- (their first frames: hair, hat and glasses sit where they belong)
	local head, front = view:_world(view.iHead), view.cf
	local spots = {}
	for n, i in { 2, 4, 3 } do
		local s = spotOn(view, i)
		spots[n] = { pos = head * s.pos, out = head:VectorToWorldSpace(s.out) }
	end
	local middle, neck = view:headPosition(), CFrame.new(view:headPosition() - V(0, 1.2, 0))
	local face = require(script.Parent:WaitForChild("HudCover")).snapshot(view.model)
	if face then
		face.Parent = world
	end
	local rest = if face then face:GetPivot() else IDENT
	if not face then -- no memory for the copy: a dummy sits in for them
		face = dummy(world, 1.05)
		rest = CFrame.lookAlong(middle, front.LookVector)
		face:PivotTo(rest)
	end
	local cam = film.view.CurrentCamera
	if not cam or not stage.tracks[1] then
		return function() end
	end
	local model = stage.tracks[1].plain:Clone()
	model.Parent = world
	local from = middle + front.LookVector * 5.6 + front.RightVector * 1.5 + V(0, 0.5, 0)
	cam.CFrame = CFrame.lookAt(from, middle)
	film.view.LightDirection = (middle - from - V(0, 3, 0)).Unit
	local glove, landed = nil, nil
	return function(t: number, active)
		if not glove then
			glove = film.glove(active, "swat")
		end
		local n, u = math.floor(t / 1.6) % #spots + 1, t % 1.6
		local s = spots[n]
		-- the fly: in, a little walk, and down
		local a = math.clamp(u / 0.5, 0, 1)
		local at = s.pos + (s.out * 1.2 + V(0, 1.1, 0) + front.RightVector * (if n % 2 == 0 then 1.4 else -1.4)) * (1 - a) ^ 2
		local fall = math.max(0, u - 1.05)
		at += s.out * 3 * fall + V(0, 2 * fall - 14 * fall * fall, 0)
		local along = s.out:Cross(if math.abs(s.out.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis)
		model:PivotTo(CFrame.lookAlong(at, along, s.out) * CFrame.Angles(fall * 14, 0.7 + math.sin(t * 6) * 0.5, 0))
		-- the glove: waits beside it, winds up, slaps, and lifts
		local far = if u < 0.8 then 1 elseif u < 0.95 then 1 + (u - 0.8) * 2.5 elseif u < 1.05 then 1.375 * (1.05 - u) / 0.1 elseif u < 1.15 then 0 else math.min(1, (u - 1.15) / 0.35)
		local palm = s.pos + s.out * (0.05 + 1.1 * far) + (front.RightVector * 0.9 - V(0, 0.75, 0)) * far
		local rot = CFrame.lookAlong(ZERO, (front.UpVector - front.RightVector * 0.35).Unit, s.out)
		glove.model:PivotTo(CFrame.new(palm - rot:VectorToWorldSpace(glove.palm)) * rot)
		local knock = if u > 1.05 then math.exp(-(u - 1.05) * 9) * math.sin((u - 1.05) * 26) * 0.16 else 0
		face:PivotTo(neck * CFrame.Angles(0, 0, if s.pos.X < middle.X then knock else -knock) * neck:Inverse() * rest)
		if u >= 1.05 and landed ~= math.floor(t / 1.6) then
			landed = math.floor(t / 1.6)
			film.hit("+1")
		end
	end
end

function fly.press(stage, r)
	local now, at = os.clock(), r.aim
	if now < stage.nextSlap then
		return
	end
	stage.nextSlap = now + Rules.COOL
	local view, t = stage.view, now - r.t0
	local ray = workspace.CurrentCamera:ViewportPointToRay(at.X, at.Y)
	-- where the pointer is on the face: beside the nearest fly there, or else on the skin
	local head = view:_world(view.iHead)
	local from, way = head:PointToObjectSpace(ray.Origin) - view.headC, head:VectorToObjectSpace(ray.Direction)
	local got, near, x, y = nil, Rules.REACH, 0, 0
	for _, track in stage.tracks do
		local i = track.list[track.at]
		local e = if i then r.plan[i] else nil
		if e and track.spot and track.pos and not r.round.got[i] and t >= e.t - 0.2 and t <= e.t + e.stay + Rules.GRACE then
			local p = from + way * ((track.spot.pos.Z - view.headC.Z - from.Z) / way.Z)
			local d = math.sqrt((p.X - Rules.SPOTS[e.spot][1]) ^ 2 + (p.Y - Rules.SPOTS[e.spot][2]) ^ 2)
			if d <= near then
				got, near, x, y = track, d, p.X, p.Y
			end
		end
	end
	local where, normal
	if got then
		where, normal = got.pos, got.out
	else
		local hit = view:raycast(ray.Origin, ray.Direction)
		if not hit then -- thin air
			Sfx.play("whoosh", nil, 0.5, 1.3)
			Input.haptic("tick")
			return
		end
		where, normal = hit.pos, hit.normal
		local p = head:PointToObjectSpace(where) - view.headC
		x, y = math.clamp(p.X, -4, 4), math.clamp(p.Y, -4, 4)
	end
	local _, pts = act(r, where, x, y)
	if not pts then
		return
	end
	local spot = view.cf:PointToObjectSpace(where)
	local v = (-normal * 0.8 + view.cf.RightVector * (if spot.X < 0 then 0.6 else -0.6)).Unit * (if got then 34 else 24)
	r.strike, stage.keep = { hit = { pos = where, normal = normal }, v = v }, now + 0.16
	view:apply({ t = "bump", at = spot, v = view.cf:VectorToObjectSpace(v) }) -- the head, the jelly and the glasses, as in the shop
	Fx.burst("slap", where, nil, normal)
	Sfx.play("slap", where, 0.9, 1 + math.random() * 0.2)
	Input.haptic("slap")
	Hands.hitstop(45)
	CameraRig.shake(0.35)
	CameraRig.punch(4)
	if got then
		got.fall = { at = now, pos = where, v = normal * 3 + V(0, 3, 0) }
	else -- a face without a fly on it
		view:handprint(spot)
		view:express("annoyed", 1.2)
		view:vocal("ouch", 0.8)
	end
end

function fly.frame(stage, r, dt: number, active)
	local view, now = stage.view, os.clock()
	local t = now - r.t0
	local head, middle, ahead = view:_world(view.iHead), view:headPosition(), view.cf.LookVector
	CameraRig.setZoom(middle, 0.3, middle, true)
	local buzz = nil
	for k, track in stage.tracks do
		while track.list[track.at] do -- on to the next when this one's time is up
			local e = r.plan[track.list[track.at]]
			if t <= e.t + e.stay + Rules.GRACE then
				break
			end
			track.at += 1
			track.spot, track.fall = nil, nil
		end
		local e = if r.phase == "play" and track.list[track.at] then r.plan[track.list[track.at]] else nil
		local model = if e and e.pts > 1 then track.gold else track.plain
		if model == track.gold then
			track.plain.Parent = nil
		else
			track.gold.Parent = nil
		end
		if not e or e.t - t > 2 or (track.fall and now - track.fall.at > 0.6) then
			model.Parent, track.pos = nil, nil
			continue
		end
		model.Parent = stage.folder
		local size = if e.golden then 1.7 else 1 -- the day's golden fly is no other's size
		if math.abs(model:GetScale() - size) > 0.01 then
			model:ScaleTo(size)
		end
		if track.fall then
			local a = now - track.fall.at
			model:PivotTo(CFrame.new(track.fall.pos + track.fall.v * a - V(0, 14 * a * a, 0)) * CFrame.Angles(a * 14, a * 9, 0))
			continue
		end
		local was = track.pos or middle + ahead * 1.5 + V(if k == 1 then 5 else -5, 2.5, 0) -- in from the side
		if t > e.t - COMING then -- down on the spot, and a little walk there
			track.spot = track.spot or spotOn(view, e.spot)
			local a = math.clamp((t - e.t + COMING) / COMING, 0, 1)
			local out = head:VectorToWorldSpace(track.spot.out)
			track.out = out
			track.pos = was:Lerp(head * track.spot.pos, if a >= 1 then 1 else 1 - math.exp(-dt * (5 + 20 * a)))
			local along = out:Cross(if math.abs(out.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis)
			model:PivotTo(CFrame.lookAlong(track.pos, along, out) * CFrame.Angles(0, track.spot.turn + (if a >= 1 then math.sin(now * 5) * 0.5 else 0), 0))
		else -- round and round in front of them
			local turn = now * 4.5 + k * 2.4
			local goal = middle + ahead * (1.4 - 0.5 * math.sin(turn)) + view.cf.RightVector * math.cos(turn) * 1.7 + V(0, 0.7 + math.sin(turn * 1.7) * 0.5, 0)
			track.pos = was:Lerp(goal, 1 - math.exp(-dt * 6))
			local way = track.pos - was
			model:PivotTo(CFrame.lookAlong(track.pos, if way.Magnitude > 1e-3 then way.Unit else ahead))
		end
		buzz = track.pos
	end
	Sfx.loop("fly_loop", buzz ~= nil, buzz)
	Sfx.loopLevel("fly_loop", 0.7, 1.1)
	-- the glove waits below and beside the pointer, half see-through: it must not hide what it is after
	Hands.fadeGhost(active, if now < stage.keep then 0 else 0.45, dt)
	Hands.setPose(active, "swat")
	if now >= stage.keep then
		local cam = workspace.CurrentCamera
		local ray = cam:ViewportPointToRay(r.aim.X, r.aim.Y)
		local palm = ray.Origin + ray.Direction * math.max(1.5, (middle - ray.Origin).Magnitude - 1.7)
			+ cam.CFrame.RightVector * (if active.left then -0.6 else 0.6) - cam.CFrame.UpVector * 0.65
		palmAt(active, palm, cam.CFrame.UpVector, -ray.Direction)
	end
end

----------------------------------------------------------------------------------------------------
-- Wig Rescue. The stage hangs in front of the camera; x and y are studs on it from the middle of the picture.

local FAR = 3.4
local WIGS = { "classic", "curly", "long", "spiky" }
local BUILT = { low = 2, mid = 3, high = 4 } -- how many of them this device builds
local PILE = 0.62 -- how high the wigs on one head may pile up, of `tall`: from there on they are squashed
local FOOT = 1.72 -- from the middle of a dummy's head down to the glove, for a dummy of size 1

local wig = {}

-- A mesh of tools/blender/build_wigs.py: {part, size, off = from the middle of the head to the middle of the part} | nil without the memory for it.
local function model(name: string)
	local ok, made = pcall(function()
		return MeshBuilder.build(MeshData.decode(table.clone(require(Shared:WaitForChild("meshes"):WaitForChild(name))), Quality.yieldSlice), { name = name, rigid = true, static = true })
	end)
	if not ok or not made then
		warn("[AfterHours]", name, made)
		return nil
	end
	local part = made.part
	if made.mesh then -- could not be frozen: it would hold editable memory all evening
		part:Destroy()
		made.mesh:Destroy()
		return nil
	end
	part.CanQuery, part.CanTouch, part.CastShadow = false, false, false
	return { part = part, size = part.Size, off = made.center }
end

function wig.build(r)
	local stage = { kinds = {}, head = model("Mannequin") }
	for i = 1, BUILT[Quality.tier] do
		if run ~= r then
			break
		end
		table.insert(stage.kinds, model("Wig_" .. WIGS[i])) -- one at a time: only the one being built holds editable memory
	end
	if #stage.kinds == 0 then -- a plain tuft is better than no game
		local size = V(2, 0.9, 2.05)
		stage.kinds[1] = { part = blob(nil, size, rgb(204, 92, 48), IDENT), size = size, off = V(0, 0.8, 0.1) }
	end
	stage.folder = Instance.new("Folder")
	stage.folder.Name, stage.folder.Parent = "AfterHours", workspace
	return stage
end

function wig.free(stage)
	stage.folder:Destroy()
	if stage.head then
		stage.head.part:Destroy()
	end
	for _, kind in stage.kinds do
		kind.part:Destroy()
	end
end

-- One of the two heads: moved by its middle, k = its size.
local function mannequin(stage, parent: Instance, k: number): PVInstance
	local head = stage.head
	if not head then
		return dummy(parent, k)
	end
	local part = head.part:Clone()
	part.Size, part.PivotOffset, part.Parent = head.size * k, CFrame.new(-head.off * k), parent
	return part
end

function wig.reset(stage, _r)
	stage.folder:ClearAllChildren()
	-- live = the wigs in the air, by number; gone = those that were; k = the size of things for this window (0 = nothing drawn yet)
	stage.live, stage.gone, stage.piles, stage.dummies, stage.k = {}, {}, { {}, {} }, {}, 0
	stage.x, stage.vx, stage.tilt, stage.spin = 0, 0, 0, 0
end
wig.rest = wig.reset -- (an empty stage)

local function throw(stage, e, k: number)
	local kind = stage.kinds[(e.style - 1) % #stage.kinds + 1]
	local part = kind.part:Clone()
	part.Size, part.Parent = kind.size * k, stage.folder
	local w = { kind = kind, part = part }
	w.mark = blob(stage.folder, V(1.5, 0.15, 0.6) * k, if e.pts > 1 then GOLD else WHITE, IDENT, 0.5) -- where it is coming down
	if e.pts > 1 then
		local glow = Instance.new("Highlight")
		glow.FillColor, glow.OutlineColor, glow.FillTransparency = GOLD, WHITE, 0.45
		glow.DepthMode, glow.Parent = Enum.HighlightDepthMode.Occluded, part
	end
	Sfx.play("whoosh", nil, 0.35, 1.2)
	return w
end

local function drop(w)
	w.part:Destroy()
	w.mark:Destroy()
end

local function put(w, at: CFrame, k: number)
	w.part.CFrame = at * CFrame.new(w.kind.off * k)
end

function wig.frame(stage, r, dt: number, active, parked)
	local cam, t = workspace.CurrentCamera, os.clock() - r.t0
	CameraRig.setZoom(nil, 0, nil, true)
	local tall = math.tan(math.rad(cam.FieldOfView) / 2) * FAR
	local wide = tall * cam.ViewportSize.X / math.max(cam.ViewportSize.Y, 1)
	local k, span = 0.2 * tall, math.min(wide * 0.6, tall)
	local gap = Rules.GAP * span
	local board = cam.CFrame * CFrame.new(0, 0, -FAR)
	local FACING = CFrame.Angles(0, math.pi, 0)
	if math.abs(stage.k - k) > 0.01 * k then -- the first frame, or the window changed its shape
		for _, d in stage.dummies do
			d:Destroy()
		end
		stage.k, stage.dummies = k, { mannequin(stage, stage.folder, k), mannequin(stage, stage.folder, k) }
	end

	-- both dummies follow the pointer, as far apart as shoulders; they sway with it on their springs
	local was = stage.x
	local goal = math.clamp((r.aim.X / cam.ViewportSize.X * 2 - 1) * wide, -span - gap, span + gap)
	local most = Rules.SPEED * span * dt
	stage.x += math.clamp((goal - was) * (1 - math.exp(-dt * 16)), -most, most)
	stage.vx += ((stage.x - was) / math.max(dt, 1e-3) - stage.vx) * (1 - math.exp(-dt * 12))
	local lean, step = math.clamp(-stage.vx * 0.05, -0.45, 0.45), math.min(dt, 0.05) / 2
	for _ = 1, 2 do
		stage.spin += ((lean - stage.tilt) * 150 - stage.spin * 7) * step
		stage.tilt += stage.spin * step
	end
	local foot = -0.4 * tall - FOOT * k
	local heads = {}
	for j, side in { -1, 1 } do
		local sway = stage.tilt * (1 + 0.15 * side)
		local stand = board * CFrame.new(stage.x + gap * side, foot, 0)
		heads[j] = stand * CFrame.Angles(0, 0, sway) * CFrame.new(0, FOOT * k, 0) * FACING
		stage.dummies[j]:PivotTo(heads[j])
		local h = if active.left == (j == 1) then active else parked
		Hands.fadeGhost(h, 0, dt)
		Hands.setPose(h, "rest_open")
		palmAt(h, stand.Position, cam.CFrame.LookVector, -cam.CFrame.UpVector) -- palm up
	end

	-- A wig that comes down to here is on a bare head, or past it; on top of what that head wears already it is `high` more. When it is there and
	-- how far off counts, not how high (Rules.act), so the piles change nothing for the server.
	local bare = -0.4 * tall + 0.35 * k
	local mid = (stage.x - math.sin(stage.tilt) * FOOT * k) / span -- between the heads, on the stage of the rules
	local function high(n: number): number
		return math.min(0.42 * k * n, PILE * tall)
	end
	for i, e in r.plan do
		if stage.gone[i] or t < e.t - e.air then
			continue
		end
		local w = stage.live[i] or throw(stage, e, k)
		stage.live[i] = w
		-- in from the sides by turns, the right way up as it comes down
		local u, from = (t - e.t + e.air) / e.air, if i % 2 == 0 then 1 else -1
		local x = from * (wide + k) * (1 - u) + e.x * span * u
		local rest = high(#stage.piles[if e.x < mid then 1 else 2])
		w.high = if w.high then w.high + (rest - w.high) * (1 - math.exp(-dt * 14)) else rest
		local top = bare + w.high -- thrown higher too, in a flatter arc: a full pile still has room above it on the screen
		local y = (0.3 * tall + 0.4 * w.high) * (1 - u) + top * u + (1.5 * tall - 0.5 * w.high) * u * (1 - u)
		put(w, board * CFrame.new(x, y, 0) * CFrame.Angles(0, 0, (1 - u) * from * 5) * FACING, k)
		w.mark.CFrame = board * CFrame.new(e.x * span, top + 0.75 * k, 0)
		w.mark.Transparency = if u > 1 then 1 else 0.85 - 0.45 * math.max(u, 0)
		if r.phase == "play" and t >= e.t and not w.asked then
			w.asked = true
			local _, pts = act(r, w.part.Position, mid)
			local best = if pts and pts > 0 then (if e.x < mid then 1 else 2) else nil
			if best then
				stage.live[i], stage.gone[i] = nil, true
				w.mark.Transparency, w.born = 1, os.clock()
				local pile = stage.piles[best]
				table.insert(pile, w)
				stage.spin += from * 2.5 -- the weight of it
				Sfx.play("pop", nil, 0.8, 0.9 + 0.1 * #pile)
				Input.haptic("grab")
			end
		elseif y < -tall - 2 * k then
			stage.live[i], stage.gone[i] = nil, true
			drop(w)
		elseif u > 1 and not w.missed then
			w.missed = true
			Sfx.play("boing", nil, 0.35, 0.7)
		end
	end
	-- each wig of a pile leans a little more than the one under it, but a tall one does not fall over
	for j, pile in stage.piles do
		for n, w in pile do
			local bounce = 0.5 * math.exp(-(os.clock() - w.born) * 9)
			put(w, heads[j] * CFrame.new(0, 0.1 * k, 0) * CFrame.Angles(0, 0, -stage.tilt * 0.9 * (1 - math.exp(-(n - 1) / 2))) * CFrame.new(0, high(#pile - 1) * (n - 1) / math.max(#pile - 1, 1) + bounce * k, 0), k)
		end
	end
end

-- The intro's film: two wigs come down, and the heads are there. step(seconds, active hand, the other one).
function wig.film(stage, film)
	local world, heads, wigs = film.world, { mannequin(stage, film.world, 1), mannequin(stage, film.world, 1) }, {}
	for n = 1, 2 do
		local kind = stage.kinds[(n - 1) % #stage.kinds + 1]
		local w = { kind = kind, part = kind.part:Clone() }
		w.part.Parent = world
		wigs[n] = w
	end
	film.view.CurrentCamera.CFrame = CFrame.lookAt(V(0, 0.5, -8.6), V(0, 0.1, 0)) -- (the dummies look along -Z)
	film.view.LightDirection = V(0.3, -1, 0.8)
	local gloves, landed, x = nil, 0, 0
	return function(t: number, active, parked)
		if not gloves then
			gloves = { film.glove(active, "rest_open"), film.glove(parked, "rest_open") }
		end
		local u = t % 4.2
		-- to the right for the first wig, to the left for the second
		local function ease(from: number, to: number): number
			local a = math.clamp((u - from) / (to - from), 0, 1)
			return a * a * (3 - 2 * a)
		end
		local was = x
		x = 0.9 * ease(0.2, 0.9) - 1.8 * ease(1.5, 2.3) + 0.9 * ease(3.5, 4.2)
		local tilt = math.clamp((x - was) * 1.6, -0.2, 0.2)
		for j, side in { 1, -1 } do
			local head = CFrame.new(x + 1.15 * side, -0.25, 0) * CFrame.Angles(0, 0, -tilt)
			heads[j]:PivotTo(head)
			local rot = CFrame.lookAlong(ZERO, Vector3.zAxis, -Vector3.yAxis) -- palm up under its foot
			local g = gloves[j]
			g.model:PivotTo(CFrame.new(V(x + 1.15 * side, -0.25 - FOOT, 0) - rot:VectorToWorldSpace(g.palm)) * rot)
			local w, at = wigs[j], if j == 1 then 1.2 else 2.5 -- when it is there
			local down = math.clamp((u - at + 1) / 1, 0, 1)
			local on = u - at
			if on < 0 then
				head = CFrame.new((0.9 + 1.15) * side, -0.25 + 4 * (1 - down * down), 0) * CFrame.Angles(0, 0, (1 - down) * 3 * side)
			else
				head *= CFrame.new(0, 0.5 * math.exp(-on * 7) * math.abs(math.cos(on * 9)) + 6 * ease(3.7, 4.2), 0) -- (and off they go again)
			end
			put(w, head, 1)
			if on >= 0 and landed ~= math.floor(t / 4.2) * 2 + j then
				if on < 0.3 then
					film.hit("+1")
				end
				landed = math.floor(t / 4.2) * 2 + j
			end
		end
	end
end

-- each: build(r) -> stage | nil, free(stage), rest(stage), reset(stage, r), film(stage, film), frame(stage, r, dt, active, parked), and if there is
-- something to press press(stage, r), release(stage, r); ending(stage, r) -> words, seconds, and ended(stage) -> a line for the result.
local GAMES = { fly = fly, wig = wig, nap = NapStage }
NapStage.palmAt = palmAt

----------------------------------------------------------------------------------------------------
-- The pointer: mouse, finger, stick or WASD. Never arrow keys.

local K = Enum.KeyCode
local context = Instance.new("InputContext")
context.Name, context.Enabled, context.Priority, context.Sink = "AfterHoursContext", false, 2050, true
local function action(name: string, kind, bindings)
	local a = Instance.new("InputAction")
	a.Name, a.Type = name, kind
	for _, props in bindings do
		local b = Instance.new("InputBinding")
		for prop, v in props do
			b[prop] = v
		end
		b.Parent = a
	end
	a.Parent = context
	return a
end
local steer = action("AfterAim", Enum.InputActionType.Direction2D, { { KeyCode = K.Thumbstick1 }, { Up = K.W, Down = K.S, Left = K.A, Right = K.D } })
local strike = action("AfterHit", Enum.InputActionType.Bool, { { KeyCode = K.ButtonR2 }, { KeyCode = K.ButtonA }, { KeyCode = K.Space } })
local quit = action("AfterLeave", Enum.InputActionType.Bool, { { KeyCode = K.ButtonB } })
context.Parent = ReplicatedStorage:WaitForChild("Inputs")

local finger: InputObject? = nil

local function press()
	local r = run
	if r and r.phase == "play" and os.clock() >= r.t0 and GAMES[r.game].press and not HudLobby.up() then
		GAMES[r.game].press(r.stage, r)
	end
end
local function release()
	local r = run
	if r and r.stage and r.round and GAMES[r.game].release then
		GAMES[r.game].release(r.stage, r)
	end
end
-- TIPTOE OUT: the round ends with what they have (NapStage). Before GO there is only LEAVE.
local function out()
	local r = run
	if r and r.phase == "play" and os.clock() >= r.t0 and GAMES[r.game].out then
		GAMES[r.game].out(r.stage, r)
	end
end

local function point(io: InputObject)
	if run then
		run.aim = Vector2.new(io.Position.X, io.Position.Y) + GuiService:GetGuiInset()
	end
end

strike.Pressed:Connect(press)
strike.Released:Connect(release)
quit.Pressed:Connect(function()
	local r = run
	if r and GAMES[r.game].out and (r.phase == "over" or r.phase == "play" and os.clock() >= r.t0) then
		out()
	else
		AfterHours.leave()
	end
end)
UserInputService.InputEnded:Connect(function(io)
	if io == finger or io.UserInputType == Enum.UserInputType.MouseButton1 then
		finger = nil
		release()
	end
end)
UserInputService.WindowFocusReleased:Connect(release) -- (the button's end is never heard of)
UserInputService.TouchMoved:Connect(function(io)
	if io == finger then
		point(io)
	end
end)

----------------------------------------------------------------------------------------------------
-- Rounds

local function invoke(...): (any, any)
	local ok, answer, message = pcall(function(...)
		return Net.get().After:InvokeServer(...)
	end, ...)
	return if ok then answer else nil, if ok then message else nil
end

local function finish(r)
	r.phase = "over"
	local words, secs = Ui.translate("TIME!"), 0.5 -- (the last hits are on their way)
	if GAMES[r.game].ending then
		words, secs = GAMES[r.game].ending(r.stage, r)
		r.ui.raid(nil)
	else
		Sfx.play("bell", nil, 0.7)
	end
	r.ui.say(words)
	task.wait(secs)
	local answer = if run == r then invoke("finish", r.id) else nil
	if run ~= r then
		return
	end
	-- no answer: the server counts the round all the same
	local score = Rules.total(r.round, Rules.secs(r.game))
	answer = answer or { score = score, best = math.max(r.best, score), was = r.best }
	r.best, r.shown = answer.best, true
	answer.ended = if GAMES[r.game].ended then GAMES[r.game].ended(r.stage) else nil
	GAMES[r.game].rest(r.stage)
	hooks.hands(false)
	r.ui.set(answer.score, r.best, 0)
	r.ui.result(answer)
	if answer.score > answer.was then
		Sfx.play("jingle_unlock", nil, 0.6)
	end
end

local function ask(r)
	r.phase, r.shown, r.film = "ask", nil, nil
	r.ui.clear()
	r.ui.say(Ui.translate("GET READY"), true)
	hooks.hands(true)
	while run == r and not r.stage do -- quicker than the stage
		task.wait()
	end
	if run ~= r then
		return
	end
	local round, message = invoke("start", if r.free then "again" else nil)
	if run ~= r then
		return
	elseif not round or round.game ~= r.game then
		AfterHours.stop()
		hooks.toast(message or "Couldn't reach the salon. Try again!")
		return
	end
	r.id, r.plan = round.id, Rules.plan(round.game, round.seed, round.golden, round.easy)
	r.round = Rules.round(round.game, r.plan)
	r.t0, r.phase = os.clock() + Rules.LEAD, "play"
	r.saying = 0
	GAMES[r.game].reset(r.stage, r)
end

-- The id of the day's event: it may be about one of the games (Shared.SalonEvents).
local function event(): string?
	return Lobby.shared.event
end

-- May Nap Raid be played without a play here? Its card says so when there was none left, and its result always.
local function again(r): boolean
	return r ~= nil and r.game == "nap" and Rules.again() and (r.free or r.id ~= nil)
end

-- START, and the result's key, which goes on to the next game's card: with a play to spend (the server has the last word on that).
local function play()
	local r = run
	if r and r.shown and again(r) then
		r.free = true
		task.spawn(ask, r)
	elseif r and r.shown and Rules.ready(hooks.profile()) then
		if Rules.gameFor(hooks.profile(), event()) ~= r.game then
			AfterHours.stop()
			AfterHours.open(r)
			return
		end
		task.spawn(ask, r)
	end
end

-- What there is to play: {ready = a play (free or bought), count = how many are waiting, buy = the price of one with its Robux
-- sign | nil, paying = one is on its way, wait = salon days until the next free one, again = this one takes no play}.
local function state()
	local prof = hooks.profile()
	local ready = Rules.ready(prof)
	paying = paying and not ready
	return { ready = ready, count = Rules.plays(prof), buy = if ready then nil else PassKeys.price("afterPlay", function() end), paying = paying, wait = Rules.wait(prof), again = again(run) }
end

function AfterHours.isOpen(): boolean
	return run ~= nil
end

-- Everything of it goes, at once.
function AfterHours.stop()
	local r = run
	if not r then
		return
	end
	run, finger, context.Enabled = nil, nil, false
	r.ui.close()
	if r.stage then
		GAMES[r.game].free(r.stage)
	end
	CameraRig.setZoom(nil, 0, nil, true)
	hooks.hands(false)
end

-- LEAVE, DONE and B: back to the card. What was scored so far is already counted.
function AfterHours.leave()
	local r = run
	if r and (r.phase == "play" or r.phase == "over" and not r.shown) then
		task.spawn(invoke, "finish", r.id)
	end
	AfterHours.stop()
end

-- The film's own half (Hands and viewport): glove(hand, pose) -> {model, palm = where its palm is on it, pinch = between its finger and thumb}.
local function filmOf(view, hit)
	local film = { view = view, hit = hit, world = Ui.new("WorldModel", { Parent = view }), next = 0, t0 = os.clock() }
	view.CurrentCamera = Ui.new("Camera", { Parent = view, FieldOfView = 30 })
	function film.glove(h, pose: string)
		Hands.setPose(h, pose)
		local model = Ui.new("Model", { Parent = film.world })
		Hands.preview(h, Hands.POSES[pose], IDENT, model)
		model.WorldPivot = IDENT
		return { model = model, palm = Hands.workOffset(h, "PalmContact"), pinch = (Hands.workOffset(h, "IndexTip") + Hands.workOffset(h, "ThumbTip")) / 2 }
	end
	return film
end

-- The card before the round. H: {opensAt(), ready()} (as in HudDay.card).
function AfterHours.open(H)
	if run or Lobby.watch then
		return
	end
	local offer = state()
	local free = not offer.ready and Rules.again() -- nothing left to play: Nap Raid for the fun of it
	if not offer.ready and not free and Config.AFTER.product <= 0 then
		return -- (the card's key says when the next one comes)
	end
	local today = SalonEvents.byId(event() or "")
	local game = if free then "nap" else Rules.gameFor(hooks.profile(), event())
	local r = {
		game = game, phase = "intro", shown = true, best = (hooks.profile().life or {})[game] or 0, aim = workspace.CurrentCamera.ViewportSize / 2,
		opensAt = H.opensAt, ready = H.ready, free = free,
	}
	run = r
	r.ui = Hud.open({
		game = game, best = r.best, leave = AfterHours.leave, play = play, golden = game == "fly" and today ~= nil and today.goldenFly == true, out = out,
		buy = function()
			PassKeys.buy("afterPlay")
		end,
		state = state,
		press = function(io)
			if io.UserInputType == Enum.UserInputType.Touch then
				if finger and GAMES[game].release then
					return -- (one finger pulls: a second one is no new press)
				end
				finger = io
			end
			point(io)
			press()
		end,
	})
	GuiService.SelectedObject = nil -- (a pad was on the card's key)
	if not offer.ready and not free then
		PassKeys.offered("afterPlay")
	end
	r.film = filmOf(r.ui.intro())
	CameraRig.faceView("front")
	CameraRig.move(-CameraRig.orbit(), 0, 0)
	CameraRig.setHeight(0.45) -- (level: Orbit's tilt goes from -45 to 55 degrees)
	hooks.free()
	task.spawn(function()
		local ok, stage = pcall(GAMES[game].build, r)
		local film = r.film
		if ok and stage and film and run == r then
			local filmed, step = pcall(GAMES[game].film, stage, film)
			if filmed then
				film.step = step
			else
				warn("[AfterHours] no film:", step) -- (the card does without)
			end
			GAMES[game].rest(stage)
		end
		if run ~= r then
			if ok and stage then
				GAMES[game].free(stage) -- too late: nobody is playing any more
			end
		elseif ok and stage then
			r.stage = stage -- (ask waits for it)
		else
			warn("[AfterHours]", stage or "no memory for the stage")
			AfterHours.stop()
			hooks.toast("This device is out of memory for that game. Close other apps and try again.")
		end
	end)
end

function AfterHours.init(h)
	hooks = h
end

-- What the closing card says about the next day, for whoever is not looking at it.
local function waiting(r): string
	local at, ready = r.opensAt(), r.ready()
	if at then
		return Ui.format("Countdown", "next day in %d", math.max(0, math.ceil(at - os.clock())))
	end
	return if ready then Ui.format("ReadyCount", "waiting for %d/%d", ready[1], ready[2]) else ""
end

-- Every frame while it is open, right before the hands move. Returns the slap that landed (Hands.step), if there was one.
function AfterHours.frame(dt: number, active, parked)
	local r = run
	if not r then
		return nil
	end
	if r.phase == "intro" and not r.hidden then
		r.hidden = true
		hooks.hands(false) -- (they came up as the day's card made room)
	end
	local film = r.film
	if film and film.step and os.clock() >= film.next then
		film.next = os.clock() + 1 / 30
		-- (Reduced Motion: one still of it)
		local ok, why = pcall(film.step, if GuiService.ReducedMotionEnabled then (if r.game == "fly" then 0.75 elseif r.game == "nap" then 1.3 else 1.05) else os.clock() - film.t0, active, parked)
		if not ok then
			warn("[AfterHours] the film stops:", why)
		end
		if not ok or GuiService.ReducedMotionEnabled then
			film.step = nil
		end
	end
	context.Enabled = not (r.shown or HudLobby.up() or GuiService.MenuIsOpen)
	if r.phase == "play" and not context.Enabled then
		release() -- (a menu came up over it)
	end
	local size = workspace.CurrentCamera.ViewportSize
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		local mouse = UserInputService:GetMouseLocation()
		if mouse ~= r.mouse then -- (else the keys have it)
			r.mouse, r.aim = mouse, mouse
		end
	end
	local push = if context.Enabled then steer:GetState() else nil
	if typeof(push) == "Vector2" and push.Magnitude > 0.15 then
		r.aim += Vector2.new(push.X, -push.Y) * AIM_SPEED * size.Y * dt * (if r.game == "wig" then 1.5 else 1)
	end
	r.aim = Vector2.new(math.clamp(r.aim.X, 0, size.X), math.clamp(r.aim.Y, 0, size.Y))

	if r.phase == "play" then
		local t = os.clock() - r.t0
		local secs = Rules.secs(r.game)
		if t >= secs or r.round.over then
			task.spawn(finish, r)
		else
			if os.clock() >= r.saying then
				r.ui.say(if t < 0 then tostring(math.ceil(-t)) elseif t < 0.7 then Ui.translate("GO!") else "", t < 0)
			end
			r.ui.set(math.max(0, r.round.score), r.best, math.min(secs, secs - t))
		end
	end
	r.ui.aim(if r.phase == "play" and r.game == "fly" and not touch() then r.aim else nil)
	r.ui.wait(waiting(r))
	local others = {}
	for _, o in Lobby.shared.after or {} do
		local who = Lobby.member(o.id)
		if who and o.id ~= Players.LocalPlayer.UserId then
			table.insert(others, { name = who.name, score = o.score })
		end
	end
	r.ui.others(others)

	if r.stage and not r.shown and (r.phase == "play" or r.phase == "over") then
		GAMES[r.game].frame(r.stage, r, dt, active, parked)
	end
	local hit = r.strike
	r.strike = nil
	return hit
end

return AfterHours
