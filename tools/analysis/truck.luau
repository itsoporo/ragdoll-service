-- Checks for shared/TruckRide and client/Truck on a fake Roblox (run by truck.py; needs luau_body's `load` and `emit`, and TRUCK_SOURCE).
local Ride = load("shared/TruckRide")
assert(Ride.selfTest())
emit("shared/TruckRide.selfTest()")
local Fringe = load("shared/Fringe")
assert(Fringe.selfTest())
emit("shared/Fringe.selfTest()")
local mesh = load("shared/meshes/SupplyTruck")
local GUI, INPUT = { ReducedMotionEnabled = false, MenuIsOpen = false }, { PreferredInput = "Touch" }
local pressed = {} -- connections of InputBegan
INPUT.InputBegan = { Connect = function(_, f)
	pressed[f] = true
	return { Disconnect = function() pressed[f] = nil end }
end }

local made = 0
local function inst(class: string, name: string?, parent: any)
	made += 1
	local self
	local raw = { Size = V3.one, ClassName = class, Name = name or class, dead = false, kids = {}, CFrame = CF.identity }
	self = setmetatable({}, {
		__index = function(_, k)
			if k == "Destroy" then
				return function()
					self.Parent = nil
					raw.dead = true
					for kid in table.clone(raw.kids) do kid:Destroy() end
				end
			elseif k == "Clone" then
				return function()
					local twin = inst(class, raw.Name)
					for kid in raw.kids do kid:Clone().Parent = twin end
					return twin
				end
			elseif k == "FindFirstChild" then
				return function(_, name, deep)
					for kid in raw.kids do
						if kid.Name == name then return kid end
						if deep then
							local found = kid:FindFirstChild(name, true)
							if found then return found end
						end
					end
					return nil
				end
			elseif k == "Emit" then
				return function(_, n) raw.puffs = (raw.puffs or 0) + n end
			elseif k == "Clear" then
				return function() raw.cleared = true end
			end
			return raw[k]
		end,
		__newindex = function(_, k, v)
			if k == "Parent" then
				if raw.Parent then raw.Parent.kids[self] = nil end
				if v then v.kids[self] = true end
			end
			raw[k] = v
		end,
	})
	self.Parent = parent
	return self
end

local world = inst("Workspace")
local camera = inst("Camera")
camera.ViewportSize, camera.CameraType, camera.FieldOfView, camera.Focus = v2(1600, 900), "old", 70, CF.new(1, 2, 3)
world.CurrentCamera = camera
local moved, lost = 0, {}
world.BulkMoveTo = function(_, parts, cfs)
	assert(#parts == #cfs, "a part without a place: " .. #parts .. " parts, " .. #cfs .. " places")
	moved += 1
	for i, p in parts do
		local at = cfs[i].Position
		assert(at.X == at.X and at.Magnitude < 200, p.Name .. " flies away")
		p.CFrame = cfs[i]
	end
end

local fine, streetFine, upgrading, filming, own = true, true, false, false, false
local stages, heard, playing = 0, {}, {}
local function wait(t) t.WaitForChild = function(s, k) return s[k] end return t end
local ok = setmetatable({}, { __index = function(_, k) return k end })
local function kitBox(parent, name, size, cf, color, mat, props)
	local p = inst("Part", name, parent)
	p.Size, p.CFrame, p.Color = size, cf, color
	for k, v in props or {} do p[k] = v end
	return p
end
local modules = wait({
	Intro = {
		stage = function(s, slow) assert(slow, "no SKIP key") stages += 1 end,
		unstage = function() stages -= 1 end,
		active = function() return filming end,
	},
	Kit = { SMOKE = "", box = kitBox, ball = kitBox, model = function(parent, name) return inst("Model", name, parent) end },
	MeshBuilder = { build = function(d, o)
		if not fine then return nil end
		if not streetFine and (o.name == "houses" or o.name == "glow") then return nil end
		local part = inst("MeshPart", o.name)
		if not o.rigid then
			for _, bone in d.bones do
				if string.sub(bone.name, 1, 1) == string.sub(o.name, -1) then inst("Bone", bone.name, part) end
			end
		end
		return { part = part, center = V3.zero }
	end },
	Quality = { tier = "low", yieldSlice = function() end },
	Sfx = {
		has = function() return own end,
		play = function(name)
			table.insert(heard, name)
			local p = inst("AudioPlayer", name)
			p.Volume = 1
			table.insert(playing, p)
			return p
		end,
	},
	Upgrade = { showing = function() return upgrading end },
})
local wig = { data = "wig" }
local shared = wait({
	FxArt = { dress = function() end }, Fringe = Fringe, TruckRide = Ride,
	MeshData = { decode = function(d)
		if d.data == "wig" then return { tris = { { 1, 1, 1 } }, tags = { "Wig" } } end
		return load("shared/MeshData").decode(d)
	end },
	meshes = wait({ SupplyTruck = mesh, Wig_curly = wig, FringeData = load("shared/meshes/FringeData"), TruckStreet = load("shared/meshes/TruckStreet") }),
})
local services = { GuiService = GUI, UserInputService = INPUT, ReplicatedStorage = wait({ Shared = shared }) }
local late, warned, clock = {}, 0, 0
local e = setmetatable({
	game = { GetService = function(_, name) return services[name] end }, script = { Parent = modules }, require = function(m) return m end, workspace = world,
	Instance = { new = function(class) return inst(class) end }, Vector3 = V3, Vector2 = V2, CFrame = CF, Color3 = C3, warn = function() warned += 1 end,
	Enum = setmetatable({}, { __index = function() return ok end }), os = { clock = function() return clock end },
	NumberRange = { new = function() end }, NumberSequence = { new = function() end }, NumberSequenceKeypoint = { new = function() end }, ColorSequence = { new = function() end },
	task = { spawn = function(f, ...) f(...) end, delay = function(_, f) table.insert(late, f) end },
}, { __index = _G })

local Truck, opened, went
local function fresh()
	if Truck then Truck.stop() end
	Truck = setfenv(assert(loadstring(TRUCK_SOURCE, "=client/Truck")), e)()
	opened, went, stages, warned = 0, 0, 0, 0
	table.clear(heard)
	table.clear(playing)
end
local function onOpen() opened += 1 end
local function onGone() went += 1 end
local function run(seconds, fps)
	for _ = 1, math.floor(seconds * (fps or 60) + 0.5) do
		clock += 1 / (fps or 60)
		camera.CFrame, camera.FieldOfView = CF.new(0, 5, 0), 70 -- CameraRig
		Truck.update(1 / (fps or 60))
	end
end
local function folder()
	for kid in world.kids do
		if kid.Name == "SupplyTruck" then return kid end
	end
	return nil
end
local function named(name, from)
	for kid in (from or folder()).kids do
		if kid.Name == name then return kid end
		local deep = named(name, kid)
		if deep then return deep end
	end
	return nil
end
local function shop(what) -- the open shop, however one got there
	assert(opened == 1 and Truck.isOpen() and stages == 0, what .. ": not open once, or the screen is still hidden")
	local eye, _, fov = Ride.camera("short", 2, 16 / 9, 1600)
	assert((camera.CFrame.Position - eye).Magnitude < 1e-6 and camera.FieldOfView == fov, what .. ": the camera is not at the counter")
	local stop, s = Ride.stop(mesh), mesh.shutter
	assert((named("Body").CFrame.Position - stop).Magnitude < 1e-6, what .. ": not parked")
	assert(math.abs(named("Bar").CFrame.Position.Y - (stop.Y + s.bottom + s.travel)) < 1e-6, what .. ": the shutter is not up")
	assert(math.abs(named("Counter").CFrame.Position.Z - (stop.Z + mesh.counterOut)) < 1e-6, what .. ": the counter is in")
	assert((named("Hair").CFrame.Position - stop - v3(unpack(mesh.seller))).Magnitude < 0.4 and named("HandA").CFrame.Position.Y > stop.Y + 5.3, what .. ": no Fringe")
	assert(Truck.goodsTime() >= Ride.GOODS, what .. ": goods in the air")
	for _, p in playing do assert(p.dead or p.Name ~= "blower_loop" and p.Name ~= "lapse_count", what .. ": " .. p.Name .. " runs on") end
end
local function clean(what)
	assert(not folder() and stages == 0 and not next(pressed) and not Truck.isOpen() and not Truck.ready(), what .. ": something is left")
	assert(camera.CameraType == "old" and camera.Focus.Position == v3(1, 2, 3), what .. ": the camera is not given back")
end

for kind, length in { full = Ride.LENGTH.full, short = Ride.LENGTH.short } do
	fresh()
	Truck.prepare()
	Truck.prepare()
	assert(Truck.ready() and not folder() and Truck.goodsTime() == -1, "ready, and nowhere to be seen")
	assert(Truck.open(kind, onOpen) and stages == 1)
	for _, name in { "Body", "Glass", "Lights", "Counter", "Bar", "Drum", "Wheel1", "Wheel4", "Slat1", "Slat10", "Fringe", "Goods", "Set", "Skids", "SmokeNear", "SmokeFar", "StreetHouses", "StreetGlow" } do
		assert(named(name), name .. " is missing")
	end
	local count = made
	run(length - 0.1)
	assert(opened == 0 and not Truck.isOpen(), "too early")
	assert(made - count <= 16, "new instances while it moves: " .. made - count) -- (the sounds)
	local skids = 0
	for mark in named("Skids").kids do
		if mark.Transparency < 1 then skids += 1 end
	end
	assert(skids >= 2, kind .. ": no skid marks stamped")
	local puffs = 0
	for e in named("SmokeNear").kids do puffs += e.puffs or 0 end
	assert(puffs > 0, kind .. ": no rear-wheel smoke")
	run(0.2)
	shop(kind)
	run(1)
	shop(kind .. ", a second later")
	assert(warned == 0)
	local left, backwards = math.huge, false
	Truck.leave(onGone, function(seconds)
		backwards = backwards or seconds > left
		left = seconds
	end)
	assert(left == Ride.LENGTH.leave)
	run(Ride.LENGTH.leave - 0.15)
	assert(went == 0 and folder() and math.abs(left - 0.15) < 1e-5)
	run(0.25)
	assert(went == 1 and opened == 1 and left == 0 and not backwards and warned == 0)
	clean(kind .. ", left")
	run(1)
end
emit("client/Truck: both arrivals (with street, smoke, skids) end in the same open shop, and leaving clears frame and cleans up")

-- TruckStreet fallback when MeshBuilder fails for the street only
fresh()
streetFine = false
Truck.prepare()
assert(Truck.ready() and warned == 1, "street failure should still build the truck with fallback houses")
assert(Truck.open("short", onOpen))
assert(not named("StreetHouses") and named("Set"), "fallback set should be built without StreetHouses")
local setCount = 0
for _ in named("Set").kids do setCount += 1 end
assert(setCount > 12, "fallback set should include plain houses: " .. setCount)
Truck.stop()
streetFine = true
emit("client/Truck: TruckStreet failure falls back cleanly to TruckRide.set(true)")

for i = 0, math.floor(Ride.LENGTH.full * 10) do
	fresh()
	Truck.prepare()
	Truck.open("full", onOpen)
	run(i / 10)
	-- what Intro.stage would set
	local upvalue = i
	modules.Intro.stage = function(s) stages += 1; upvalue = s end
	Truck.stop()
	assert(opened == 0, "stopped is not opened")
	clean("stopped at " .. i / 10)
	Truck.prepare()
	Truck.open("full", onOpen)
	run(i / 10)
	upvalue.skip = true
	run(1 / 60)
	shop("skipped at " .. i / 10)
	for _, f in late do f() end -- the second toot, the second knock
	table.clear(late)
	shop("skipped at " .. i / 10)
end
emit("client/Truck: skipped or stopped at any moment")

fresh()
GUI.ReducedMotionEnabled = true
Truck.goods() -- the shop asks first
Truck.open("full", onOpen)
assert(moved > 0 and stages == 0)
shop("Reduced Motion")
local covered = false
Truck.leave(onGone, function() covered = true end)
assert(went == 1 and not covered)
clean("Reduced Motion, left")
GUI.ReducedMotionEnabled = false
fresh()
Truck.prepare()
Truck.open("short", onOpen)
run(3, 20)
opened = 0
Truck.open("full", onOpen) -- BACK to the results and NEXT again
shop("still there")
emit("client/Truck: Reduced Motion is a cut, and BACK then NEXT finds it open")

fresh()
Truck.prepare()
Truck.open("full", onOpen)
run(1)
upgrading = true
run(9)
assert(opened == 0 and camera.FieldOfView == 70, "it takes the camera from the salon show")
upgrading = false
run(4.5)
shop("after a salon show")
local parked = named("Body").Parent
filming = true
run(0.1)
assert(parked.Parent == nil, "the front is shown in the street the truck stands in")
filming = false
run(0.1)
assert(parked.Parent == world and Truck.isOpen(), "and then it is back")
Truck.leave(onGone)
run(0.1)
for f in table.clone(pressed) do f({ UserInputType = ok.Touch, KeyCode = ok.Unknown }) end
run(1 / 60)
assert(went == 1, "a press ends the exit")
clean("pressed away")
Truck.stop()
Truck.stop()
emit("client/Truck: waits for a salon show, a press ends the exit")

fresh()
fine = false
Truck.prepare()
assert(not Truck.ready() and warned == 1 and not Truck.open("full", onOpen) and opened == 0 and stages == 0, "no memory: the paper page")
fine = true
Truck.stop()
Truck.prepare()
assert(Truck.ready(), "and the next evening it is tried again")
Truck.open("full", onOpen)
local bulk = world.BulkMoveTo
world.BulkMoveTo = function() error("broken") end
run(0.1)
assert(opened == 1 and Truck.isOpen() and stages == 0, "an error must open the shop")
world.BulkMoveTo = bulk
emit("client/Truck: no memory means the paper page, an error still opens the shop")

fresh()
assert(Truck.say("first") == "I'm Fringe. It's all clean. Mostly." and string.find(Truck.say("first"), "^Tap"))
INPUT.PreferredInput = "Gamepad"
Truck.say("first")
assert(string.find(Truck.say("first"), "^Pick"))
local last = nil
for _ = 1, 60 do
	local line = Truck.say("again")
	assert(line ~= last, "the same line twice")
	last = line
end
Truck.say("sold") Truck.say("empty") Truck.say("empty") Truck.say("bye")
local slot = Truck.slot(1).Position
assert((slot - (Ride.stop(mesh) + v3(unpack(mesh.slots[1])))).Magnitude < 1e-6)
emit("client/Truck: Fringe's lines and the places")

fresh()
Truck.prepare()
Truck.open("short", onOpen)
run(2.1)
local hand, finger = named("HandA"), named("R_Index1")
assert(finger and finger.Transform and named("L_Index1").Transform, "the fingers do not bend")
local function travel(seconds) -- how far the hand gets
	local from, far = hand.CFrame.Position, 0
	for _ = 1, seconds * 20 do
		run(0.05)
		far = math.max(far, (hand.CFrame.Position - from).Magnitude)
	end
	return far
end
local function brow() return named("BrowL").CFrame.Position.Y - named("EyeL").CFrame.Position.Y end
local before = made
assert(travel(Fringe.LOOP) > 0.5, "Fringe has stopped admiring that hand")
run(Fringe.LOOP * 2 - 2.1 - Fringe.LOOP + 0.6) -- back in "admire"
local calm = brow()
Truck.lookAt(Truck.slot(1).Position)
run(0.4)
assert(brow() > calm + 0.1, "no brow for what was picked")
run(0.8)
local idle = Fringe.pieces(Fringe.state(1.8), 1, v3(0, 7, 15), nil, 0, 0)
assert(math.abs(brow() - (idle.browL.Position.Y - idle.eyeL.Position.Y)) < 0.02
	and (hand.CFrame.Position - Ride.stop(mesh) - idle.handA.Position).Magnitude < 0.04, "Fringe lost the idle during selection")
Truck.lookAt(Truck.slot(2).Position)
run(0.3)
Truck.say("sold")
run(0.6)
assert((hand.CFrame.Rotation * v3(1, 0, 0)).Y < -0.9, "no thumb up")
run(2)
assert(made - before <= 1, "Fringe makes new instances: " .. made - before)
GUI.ReducedMotionEnabled = true
run(0.1)
assert(travel(Fringe.LOOP) < 1e-6, "Fringe moves under Reduced Motion")
GUI.ReducedMotionEnabled = false
Truck.stop()
assert(warned == 0)
emit("client/Truck: Fringe admires a hand, looks up for a pick, a thumb for a sale, still under Reduced Motion")
