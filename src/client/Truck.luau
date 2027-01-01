-- Truck: the supply truck in the world: it pulls up, somebody knocks from inside, the shutter sticks, then rattles up. shared/TruckRide has the
-- numbers, client/TruckShop the goods and the keys. Fringe leans on the counter (poses: shared/Fringe). Contract: design/TRUCK.md.
-- Only this client has it, and only for the evening: Truck.stop leaves nothing but the frozen meshes for the next one.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fringe = require(Shared:WaitForChild("Fringe"))
local FxArt = require(Shared:WaitForChild("FxArt"))
local MeshData = require(Shared:WaitForChild("MeshData"))
local TruckRide = require(Shared:WaitForChild("TruckRide"))
local Intro = require(script.Parent:WaitForChild("Intro"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Upgrade = require(script.Parent:WaitForChild("Upgrade"))

local Truck = {}

local V, CF = Vector3.new, CFrame.new
local PIECES = { body = "Body", glass = "Glass", lights = "Lights", counter = "Counter", wheel = "Wheel", slat = "Slat", bar = "Bar", drum = "Drum" }
local NOD = V(0, 2.5, 0) -- the body nods about this point, the wheels do not
-- Fringe, in the order of `lean`: { piece of Fringe.pieces, tag in Shared.meshes.FringeData, or the wig }
local FRINGE = {
	{ "hair", "Wig" }, { "head", "Head" }, { "torso", "Torso" }, { "smirk", "Smirk" }, { "eyeL", "Eye" }, { "eyeR", "Eye" }, { "pupilL", "Pupil" },
	{ "pupilR", "Pupil" }, { "lidL", "Lid" }, { "lidR", "Lid" }, { "browL", "Brow" }, { "browR", "Brow" }, { "sleeveA", "Sleeve" }, { "sleeveP", "Sleeve" },
	{ "foreA", "Fore" }, { "foreP", "Fore" }, { "handA", "HandR" }, { "handP", "HandL" },
}
local BLINK = 0.22 -- seconds: Fringe is in no hurry
local DUST = { full = 2.05, short = 0.35, leave = 0.42 } -- when the wheels throw up a bigger dust cloud
local SKID_PAIRS = 16 -- pre-allocated pool of rear-tire rubber mark pairs (0 allocations while moving)
local SKID_STEP = 1.5 -- studs between stamped segments
local SMOKE_EVERY = 0.07 -- seconds between rear-tire drift smoke bursts
-- What is heard while an id of design/TRUCK.md has no sound yet: { after, name, volume, pitch }.
local STAND_IN = {
	truck_loop = { { 0, "blower_loop", 0.42, 0.45 } },
	truck_horn = { { 0, "boop", 0.8, 0.6 }, { 0.16, "boop", 0.8, 0.6 } },
	truck_brake = { { 0, "air_blast", 0.72, 0.95 }, { 0.65, "air_blast", 0.5, 0.72 } },
	truck_knock = { { 0, "drop", 0.85, 0.8 }, { 0.16, "drop", 0.85, 0.8 } },
	shutter_up = { { 0, "lapse_count", 0.7, 0.6 } },
	shutter_stop = { { 0, "drop", 0.9, 0.6 } },
	fringe_talk = { { 0, "gruff_hum", 0.5, 1.15 } },
}
local LINES = {
	first = { "I'm Fringe. It's all clean. Mostly.", "Tap something. It won't bite. I asked it." }, -- in this order
	again = { "Back again! So am I.", "Fresh stock. The truck is less fresh.", "I braked for you. The boxes didn't." },
	sold = { "Sold! Careful, it's new.", "Good pick. I was getting attached." },
	empty = { "Nothing tonight. I just like parking here." },
	bye = { "Same time tomorrow!" },
}
local PICK = "Pick something. It won't bite. I asked it." -- with no finger on the glass

local templates: { [string]: any }? = nil -- [tag, or "wig"] = { part, off = from the piece's own origin to the part's middle }
local streetTemplates: { [string]: any }? = nil -- detailed far-side street (meshes/TruckStreet); nil falls back to TruckRide.set(true)
local world: any = nil -- this evening's truck: { folder, goods, ready, parts, offs, cfs, ... }
local show: any = nil -- what is playing: { kind, t, done, stage, conn, cue }
local open = false
local openFor = 0 -- seconds
local was: any = nil -- the camera as it was found; set = the camera is ours
local sounds: { [string]: { Instance } } = {}
local picked: Vector3? = nil -- the thing on the counter that was chosen last
local moods: { [string]: number } = {} -- [Fringe.MOODS] = seconds since it began
local mused = 0 -- idle phase. Browsing never restarts or freezes the hand
local blinkAt = 0
local said: { [string]: number } = {}

local function fields()
	return require(Shared:WaitForChild("meshes"):WaitForChild("SupplyTruck")) :: any
end

----------------------------------------------------------------------------------------------------
-- Building

local function load(name: string, into)
	local data = MeshData.decode(table.clone(require(Shared:WaitForChild("meshes"):WaitForChild(name)) :: any), Quality.yieldSlice)
	local groups = {}
	for _, tri in data.tris do
		local tag = data.tags[tri[1]]
		groups[tag] = groups[tag] or {}
		table.insert(groups[tag], tri)
	end
	for tag, tris in groups do
		Quality.yieldSlice()
		local b = MeshBuilder.build(data, { name = PIECES[tag] or tag, rigid = tag ~= "HandR" and tag ~= "HandL", static = true, tris = tris })
		if b then
			into[tag] = { part = b.part, off = CF(b.center) }
		end
		if not b or b.mesh then
			if b then
				b.mesh:Destroy()
			end
			error("no memory for " .. name .. " " .. tag)
		end
		b.part.CanQuery, b.part.CanTouch, b.part.CastShadow = false, false, tag == "body"
		if tag == "lights" or tag == "glow" then
			b.part.Material = Enum.Material.Neon
		end
	end
end

local function makeSmoke(parent: Instance): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate, e.LightInfluence = Kit.SMOKE, 0, 1
	e.Lifetime, e.Speed, e.SpreadAngle, e.Drag = NumberRange.new(0.55, 1.05), NumberRange.new(1.5, 4.5), Vector2.new(65, 65), 1.8
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(0.5, 2.8), NumberSequenceKeypoint.new(1, 4.2) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromRGB(232, 226, 222))
	FxArt.dress(e, "puff")
	e.Parent = parent
	return e
end

local function clearEmitter(e: ParticleEmitter?)
	if not e then
		return
	end
	e.Enabled = false
	if e.Clear then
		e:Clear()
	end
end

local function loadStreet(): { [string]: any }?
	if streetTemplates then
		return streetTemplates
	end
	local made = {}
	local ok, why = pcall(function()
		load("TruckStreet", made)
	end)
	if not ok then
		for _, piece in made do
			piece.part:Destroy()
		end
		warn("[Truck] street fallback:", why)
		return nil
	end
	streetTemplates = streetTemplates or made
	return streetTemplates
end

local function build(w)
	if not templates then
		local made = {}
		local ok, why = pcall(function()
			load("SupplyTruck", made)
			load("Wig_curly", made)
			load("FringeData", made)
		end)
		if not ok then
			for _, piece in made do
				piece.part:Destroy()
			end
			error(why, 0)
		end
		templates = templates or made -- (stopped and asked again meanwhile: two builds may have run)
	end
	local pieces: any = templates
	local function piece(tag: string, name: string, parent: Instance)
		local part = pieces[tag].part:Clone()
		part.Name, part.Parent = name, parent
		table.insert(w.parts, part)
		table.insert(w.offs, pieces[tag].off)
	end
	-- (the order of `place`)
	local mesh = fields()
	for _, tag in { "body", "glass", "lights", "counter", "bar", "drum" } do
		piece(tag, PIECES[tag], w.folder)
	end
	for i in mesh.wheels do
		piece("wheel", "Wheel" .. i, w.folder)
	end
	for i = 1, mesh.shutter.count do
		piece("slat", "Slat" .. i, w.folder)
	end
	local still = { CanQuery = false, CastShadow = false }
	local function plain(part: BasePart)
		table.insert(w.parts, part)
		table.insert(w.offs, CFrame.identity)
	end
	local lamp = Kit.box(w.folder, "Lamp", Vector3.one * 0.2, CFrame.identity, Color3.new(1, 1, 1), nil, { CanQuery = false, CastShadow = false, Transparency = 1 })
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Shadows, light.Brightness = Color3.fromRGB(255, 214, 150), 13, false, 0
	light.Parent = lamp
	w.light = light
	plain(lamp)
	local puff = Kit.box(w.folder, "Dust", V(1.5, 0.4, 7), CFrame.identity, Color3.new(1, 1, 1), nil, { CanQuery = false, CastShadow = false, Transparency = 1 })
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate, e.LightInfluence = Kit.SMOKE, 0, 1
	e.Lifetime, e.Speed, e.SpreadAngle, e.Drag = NumberRange.new(0.4, 0.8), NumberRange.new(1, 4), Vector2.new(70, 70), 2
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 2.2) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromRGB(214, 206, 196))
	FxArt.dress(e, "puff")
	e.Parent = puff
	w.dust = e
	plain(puff)
	local sNear = Kit.box(w.folder, "SmokeNear", V(1, 0.4, 1), CFrame.identity, Color3.new(1, 1, 1), nil, { CanQuery = false, CastShadow = false, Transparency = 1 })
	w.smokeNear = makeSmoke(sNear)
	plain(sNear)
	local sFar = Kit.box(w.folder, "SmokeFar", V(1, 0.4, 1), CFrame.identity, Color3.new(1, 1, 1), nil, { CanQuery = false, CastShadow = false, Transparency = 1 })
	w.smokeFar = makeSmoke(sFar)
	plain(sFar)
	w.truck = #w.parts -- up to here the truck, then Fringe

	local skidsFolder = Instance.new("Folder")
	skidsFolder.Name, skidsFolder.Parent = "Skids", w.folder
	w.skids, w.skidNext = {}, 1
	for i = 1, SKID_PAIRS do
		local pair = {}
		for k = 1, 2 do
			local mark = Kit.box(skidsFolder, "Skid" .. i .. "_" .. k, V(1, 0.014, 0.92), CF(0, -10, 0), Color3.fromRGB(26, 23, 32), Enum.Material.SmoothPlastic, { CanQuery = false, CastShadow = false, Transparency = 1 })
			pair[k] = mark
		end
		w.skids[i] = pair
	end

	local fringe = Kit.model(w.folder, "Fringe")
	w.limbs, w.bones = {}, {}
	for _, f in FRINGE do
		local name, tag = f[1], f[2]
		piece(tag, string.upper(string.sub(name, 1, 1)) .. string.sub(name, 2), fringe)
		local n = #w.parts
		local part = w.parts[n]
		local size = Fringe.SIZE[name]
		if size then
			part.Size *= size
			w.offs[n] = CF(w.offs[n].Position * size)
		elseif tag == "Sleeve" or tag == "Fore" then
			w.limbs[name] = { part = part, size = part.Size }
		elseif tag == "HandR" or tag == "HandL" then
			local own = {}
			for bone in Fringe.FIST do
				own[bone] = part:FindFirstChild(string.sub(tag, -1) .. "_" .. bone, true)
			end
			w.bones[name] = own
		end
	end

	local set = Instance.new("Folder")
	set.Name, set.Parent = "Set", w.folder
	local street = loadStreet()
	for _, p in TruckRide.set(street == nil) do
		Kit.box(set, "Set", p.size, p.cf, p.color, (Enum.Material :: any)[p.material], still)
	end
	if street then
		for _, tag in { "houses", "glow" } do
			local src = street[tag]
			if src then
				local part = src.part:Clone()
				part.Name = if tag == "glow" then "StreetGlow" else "StreetHouses"
				part.CFrame = src.off
				part.Parent = set
			end
		end
	end
end

function Truck.prepare()
	if world then
		return
	end
	local folder, goods = Instance.new("Folder"), Instance.new("Folder")
	folder.Name, goods.Name = "SupplyTruck", "Goods"
	goods.Parent = folder
	local w = { folder = folder, goods = goods, ready = false, parts = {}, offs = {}, cfs = {} }
	world = w
	task.spawn(function()
		local ok, why = pcall(build, w)
		if world ~= w then
			folder:Destroy() -- stopped meanwhile: what was built after that goes too
		elseif ok then
			w.ready = true
		else
			warn("[Truck]", why) -- the paper page sells the same
		end
	end)
end

function Truck.ready(): boolean
	return world ~= nil and world.ready
end

----------------------------------------------------------------------------------------------------
-- Sounds. All of them without a place: the truck starts farther off than a sound carries.

local function silence(name: string)
	for _, s in sounds[name] or {} do
		s:Destroy()
	end
	sounds[name] = nil
	if name == "truck_loop" and world then
		world.engine = nil
	end
end

local function sound(name: string)
	silence(name)
	local list = {}
	sounds[name] = list
	local own = Sfx.has(name)
	for _, s in if own or not STAND_IN[name] then { { 0, name, 0.8, 1 } } else STAND_IN[name] do
		local function start()
			if sounds[name] ~= list then
				return -- cut short, or everything is over
			end
			local p = Sfx.play(s[2], nil, s[3], s[4]) :: any
			if p then
				table.insert(list, p)
				if own and name == "truck_brake" and show and show.kind == "short" then
					p.PlaybackSpeed = 1.65 -- the quick return is parked by the time the shutter goes up
				end
				if name == "truck_loop" then
					p.Looping = true
					if not own then
						p.PlaybackRegion = NumberRange.new(10, 45) -- (client/Sfx: without the motor starting)
					end
					world.engine = { player = p, full = p.Volume, own = own }
				end
			end
		end
		if s[1] == 0 then
			start()
		else
			task.delay(s[1], start)
		end
	end
end

local function hush()
	for name in sounds do
		silence(name)
	end
end

----------------------------------------------------------------------------------------------------
-- Drawing

local function film(kind, t: number)
	local camera = workspace.CurrentCamera
	local size = camera.ViewportSize
	local eye, look, fov = TruckRide.camera(kind, t, size.X / math.max(1, size.Y), size.X)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame, camera.Focus, camera.FieldOfView = CFrame.lookAt(eye, look), CF(look), fov
end

local function bend(bones, angles, mirror: number)
	for name, bone in bones do
		local a = angles[name]
		bone.Transform = CFrame.Angles(math.rad(a.X), math.rad(a.Y) * mirror, math.rad(a.Z) * mirror)
	end
end

local function lean(w, up: number, root: CFrame, dt: number, put: (CFrame) -> ())
	local now, calm = os.clock(), GuiService.ReducedMotionEnabled
	if not moods.sold then
		mused += dt
	end
	local still = {}
	for mood, since in moods do
		still[mood] = 0.3 -- (Reduced Motion: another still picture for as long as it lasts)
		moods[mood] = if since + dt < Fringe.MOODS[mood] then since + dt else nil
	end
	if now > blinkAt + BLINK then
		blinkAt = now + 1.8 + math.random() * 3.5
	end
	local blink = if calm then 0 else math.max(0, 1 - math.abs(now - blinkAt - BLINK / 2) / (BLINK / 2))
	local state = if calm then Fringe.state(1, still) else Fringe.state(mused, moods)
	local eye = root:PointToObjectSpace(workspace.CurrentCamera.CFrame.Position)
	local at, long = Fringe.pieces(state, up, eye, picked and root:PointToObjectSpace(picked), blink, if calm then 0 else math.sin(now * 1.7))
	for name, limb in w.limbs do
		limb.part.Size = limb.size * V(1, 1, long[name])
	end
	bend(w.bones.handA, state.fingers, 1)
	if not w.fist then
		w.fist = true
		bend(w.bones.handP, Fringe.FIST, -1)
	end
	for _, f in FRINGE do
		put(root * at[f[1]])
	end
end

-- Everything where it belongs: the truck and Fringe, or Fringe alone once it is parked.
local function place(p, dt: number, parked: boolean?)
	local w, mesh = world, fields()
	local stop = TruckRide.stop(mesh)
	local root = CF(p.x, stop.Y, p.z) * CFrame.Angles(0, p.yaw, 0)
	local n = if parked then w.truck else 0
	local first = n
	local cfs = w.cfs
	local function put(cf: CFrame)
		n += 1
		cfs[n - first] = cf * w.offs[n]
	end
	if not parked then
		local s = mesh.shutter
		local body = root * CF(NOD) * CFrame.Angles(p.roll, 0, p.nod) * CF(-NOD)
		for _ = 1, 3 do -- body, glass, lights
			put(body)
		end
		put(body * CF(0, 0, mesh.counterOut * p.out))
		put(body * CF(s.x, s.bottom + p.up * s.travel, s.z + p.shake))
		put(body * CF(s.x, s.top, s.z - s.radius) * CFrame.Angles(-p.up * s.travel / s.radius, 0, 0))
		for i, wheel in mesh.wheels do
			local steer = if i >= 3 then p.steer else 0
			put(root * CF(wheel[1], wheel[2], wheel[3]) * CFrame.Angles(0, steer, 0) * CFrame.Angles(0, 0, -p.x / mesh.wheelRadius) * CFrame.Angles(0, if wheel[4] then math.pi else 0, 0))
		end
		for i = 1, s.count do
			local y, z, turn = TruckRide.slat(mesh, i, p.up)
			put(body * CF(s.x, y, z + p.shake) * CFrame.Angles(turn, 0, 0))
		end
		put(body * CF(mesh.lamp[1], mesh.lamp[2], mesh.lamp[3]))
		put(root * CF(mesh.wheels[3][1], 0.3, 0)) -- the dust, at the front wheels
		put(root * CF(mesh.wheels[1][1], 0.25, mesh.wheels[1][3])) -- drift smoke, rear near
		put(root * CF(mesh.wheels[2][1], 0.25, mesh.wheels[2][3])) -- drift smoke, rear far
		w.light.Brightness = 1.4 * p.lamp
	end
	lean(w, p.seller, root, dt, put)
	local parts = w.parts
	if parked then
		parts = w.seller or table.move(w.parts, w.truck + 1, #w.parts, 1, {})
		w.seller = parts
	end
	for i = n - first + 1, #cfs do
		cfs[i] = nil
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

local function stampSkid(part: BasePart, a: Vector3, b: Vector3, drift: number)
	local len = (b - a).Magnitude
	if len < 0.05 then
		return
	end
	local mid = (a + b) / 2
	local dir = (b - a).Unit
	part.Size = V(len + 0.2, 0.014, 0.92)
	part.CFrame = CFrame.lookAt(mid, mid + dir) * CFrame.Angles(0, math.pi / 2, 0)
	part.Transparency = 1 - math.clamp(drift * 0.62, 0.22, 0.58)
end

----------------------------------------------------------------------------------------------------
-- The show

local function endShow()
	local s = show
	show = nil
	hush()
	if s.stage then
		Intro.unstage(s.stage)
	end
	if s.conn then
		s.conn:Disconnect()
	end
	return s
end

-- Watched, skipped or cut to: parked, the shutter up.
local function arrive()
	local s = endShow()
	open, openFor = true, 0
	local ok, why = pcall(function()
		place(TruckRide.pose(fields(), "short", TruckRide.LENGTH.short), 0)
		film("short", TruckRide.LENGTH.short)
	end)
	if not ok then
		warn("[Truck]", why) -- the shop still sells
	end
	s.done()
end

local function gone()
	local s = endShow()
	Truck.stop()
	s.done()
end

local function frame(dt: number)
	local s = show
	s.t += dt
	if s.cover and not s.skip then
		s.cover(math.max(0, TruckRide.LENGTH.leave - s.t))
	end
	if s.t >= TruckRide.LENGTH[s.kind] or s.skip or s.stage and s.stage.skip then
		(if s.kind == "leave" then gone else arrive)()
		return
	end
	local p = TruckRide.pose(fields(), s.kind, s.t)
	place(p, dt)
	film(s.kind, s.t)
	local cues = TruckRide.cues(s.kind)
	while cues[s.cue] and s.t >= cues[s.cue].at do
		local name = cues[s.cue].sfx
		if name == "shutter_stop" then
			silence("shutter_up")
		end
		sound(name)
		s.cue += 1
	end
	local speed = if dt > 0 then (p.x - (s.x or p.x)) / dt else 0
	s.x = p.x
	local engine = world.engine
	if engine and s.kind ~= "leave" and s.t > 0.5 and speed < 0.01 then
		silence("truck_loop")
	elseif engine then
		local far = (workspace.CurrentCamera.CFrame.Position - V(p.x, 0, p.z)).Magnitude
		engine.player.Volume = engine.full * math.clamp(1.1 - far / 90, 0.15, 1)
		local ramp = math.clamp(speed / 34, 0, 1)
		engine.player.PlaybackSpeed = if engine.own then 0.88 + 0.32 * ramp else 0.42 + 0.22 * ramp
	end
	if p.drift > 0.22 and not GuiService.ReducedMotionEnabled then
		local mesh = fields()
		local stop = TruckRide.stop(mesh)
		local root = CF(p.x, stop.Y, p.z) * CFrame.Angles(0, p.yaw, 0)
		local near = (root * CF(mesh.wheels[1][1], 0.038, mesh.wheels[1][3])).Position
		local far = (root * CF(mesh.wheels[2][1], 0.038, mesh.wheels[2][3])).Position
		if s.skidPrev and (near - s.skidPrev[1]).Magnitude >= SKID_STEP then
			local pair = world.skids and world.skids[world.skidNext]
			if pair then
				stampSkid(pair[1], s.skidPrev[1], near, p.drift)
				stampSkid(pair[2], s.skidPrev[2], far, p.drift)
				world.skidNext = world.skidNext % SKID_PAIRS + 1
			end
			s.skidPrev = { near, far }
		elseif not s.skidPrev then
			s.skidPrev = { near, far }
		end
		if s.t >= (s.smokeAt or 0) then
			s.smokeAt = s.t + SMOKE_EVERY
			local n = if Quality.tier == "low" then 1 else 2
			world.smokeNear:Emit(n)
			world.smokeFar:Emit(n)
		end
	end
	if s.t >= DUST[s.kind] and not s.dusted then
		s.dusted = true
		world.dust:Emit(if Quality.tier == "low" then 12 else 24)
	end
end

local function play(kind, done: () -> ())
	show = { kind = kind, t = 0, done = done, cue = 1 }
	open = false
end

local function step(dt: number)
	local ok, why = pcall(frame, dt)
	if not ok then
		warn("[Truck]", why)
		if show then -- never leave a player with every screen hidden
			(if show.kind == "leave" then gone else arrive)()
		end
	end
end

-- "still", Reduced Motion, or the truck is still there from before: simply open. onOpen runs once, at the end or on a skip.
-- False = there is no truck (not ready, or no memory): the paper page, please; onOpen is not called then.
function Truck.open(kind: "full" | "short" | "still", onOpen: () -> ()): boolean
	if not Truck.ready() then
		return false
	elseif show and show.kind ~= "leave" then
		show.done = onOpen -- asked twice
		return true
	end
	if show then
		endShow() -- (back before it was gone)
	end
	if not was then
		local camera = workspace.CurrentCamera
		was = { type = camera.CameraType, cf = camera.CFrame, focus = camera.Focus, fov = camera.FieldOfView }
	end
	world.folder.Parent = workspace
	local still = open or kind == "still" or GuiService.ReducedMotionEnabled
	play(if kind == "full" then "full" else "short", onOpen)
	if still then
		arrive()
	else
		show.stage = {}
		Intro.stage(show.stage, true)
		step(0)
	end
	return true
end

-- Drive the wipe from the same clock as the truck, including pauses and capped frames.
-- A press skips the exit. The camera is back when onGone runs.
function Truck.leave(onGone: () -> (), cover: ((number) -> ())?)
	if not open or GuiService.ReducedMotionEnabled then
		Truck.stop()
		onGone()
		return
	end
	play("leave", onGone)
	local s = show
	s.cover = cover
	s.conn = UserInputService.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if s.t > 0 and not GuiService.MenuIsOpen and (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or t == Enum.UserInputType.Keyboard
			or string.find(tostring(t), "Gamepad") and input.KeyCode ~= Enum.KeyCode.Thumbstick1 and input.KeyCode ~= Enum.KeyCode.Thumbstick2) then
			s.skip = true
		end
	end)
	step(0)
end

-- Every frame, after CameraRig and Intro: they have just moved the camera, here it comes back.
function Truck.update(dt: number)
	if was then
		world.folder.Parent = if Intro.active() then nil else workspace -- (co-op, NEXT DAY pressed: the title's street stands in the same place)
	end
	if not was or Upgrade.showing() or Intro.active() then
		return
	end
	if show then
		step(math.min(dt, 0.1)) -- (a hitch must not swallow the show)
	elseif open then
		openFor += dt
		film("short", TruckRide.LENGTH.short)
		if not world.stuck then
			local ok, why = pcall(place, TruckRide.pose(fields(), "short", TruckRide.LENGTH.short), dt, true)
			if not ok then
				world.stuck = true -- Fringe sits still; the shop, and the game's own frame, go on
				warn("[Truck]", why)
			end
		end
	end
end

function Truck.isOpen(): boolean
	return open
end

function Truck.stop()
	if show then
		endShow()
	end
	hush()
	open, picked, mused = false, nil, 0
	table.clear(moods)
	if world then
		clearEmitter(world.dust)
		clearEmitter(world.smokeNear)
		clearEmitter(world.smokeFar)
		world.folder:Destroy()
		world = nil
	end
	if was then
		local camera = workspace.CurrentCamera
		camera.CameraType, camera.CFrame, camera.Focus, camera.FieldOfView = was.type, was.cf, was.focus, was.fov
		was = nil
	end
end

----------------------------------------------------------------------------------------------------
-- For client/TruckShop

function Truck.goods(): Folder
	Truck.prepare()
	return world.goods
end

function Truck.slot(i: number): CFrame
	local mesh = fields()
	local s = mesh.slots[i]
	return CF(TruckRide.stop(mesh) + V(s[1], s[2], s[3]))
end

-- Seconds since the first thing hopped on; under 0 before. It runs on while the shop is open.
function Truck.goodsTime(): number
	if show then
		return TruckRide.pose(fields(), show.kind, show.t).goods
	end
	return if open then TruckRide.GOODS + openFor else -1
end

local function feel(mood: string)
	moods[mood] = Fringe.again(mood, moods[mood])
end

-- The line for the bubble. "first" has two, one after the other; the others never say the same thing twice running.
function Truck.say(moment: "first" | "again" | "sold" | "empty" | "bye"): string
	local list = LINES[moment]
	local n = said[moment] or 0
	local pick = if moment == "first" then n % #list + 1 else math.random(#list)
	if pick == n then
		pick = n % #list + 1
	end
	said[moment] = pick
	if moment == "sold" then
		feel("sold")
	elseif moment == "first" or moment == "again" then
		feel("glance")
	end
	sound("fringe_talk")
	return if moment == "first" and pick == 2 and UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then PICK else list[pick]
end

-- What is chosen on the counter. Fringe spares it a look, then goes back to that hand.
function Truck.lookAt(point: Vector3?)
	if point and point ~= picked then
		feel("look")
	end
	picked = point
end

return Truck
