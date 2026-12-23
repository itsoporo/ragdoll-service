-- Intro: the title's scene. The shop from the street (shared/Street), customers waiting in line on the chairs outside, and on
-- Play the camera that follows the first of them in. All of it is this client's own and gone once the stylist is at work.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Orders = require(Shared:WaitForChild("Orders"))
local Street = require(Shared:WaitForChild("Street"))
local CustomerView = require(script.Parent:WaitForChild("CustomerView"))
local Gait = require(script.Parent:WaitForChild("Gait"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local StreetArt = require(script.Parent:WaitForChild("StreetArt"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local Intro = {}

-- Customers a device draws at once without running short of mesh memory, the ones who really wait included.
local ROOM = { high = 3, mid = 2, low = 0 }

local active, playing = false, nil -- playing = { start, done } from Play on
local folder, leaves, open = nil, {}, 0
local extras = {} -- [seat] = CustomerView: people in the line who are only there to be seen
local taken = {} -- [seat] = the view of a real customer, or true while it is being built
local gui, light
local onLeaf = {} -- pictures on the doors: { part, leaf, cf from that leaf's middle }

local function swing()
	for i, cf in Street.leaves(open) do
		leaves[i].CFrame = cf
	end
	for _, a in onLeaf do
		a.part.CFrame = leaves[a.leaf].CFrame * a.cf
	end
end

local function part(parent: Instance, name: string, shape: string, size: Vector3, cf: CFrame, color: Color3, material: string): Part
	local p = Instance.new("Part")
	p.Name, p.Color, p.Material = name, color, (Enum.Material :: any)[material]
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CastShadow = math.max(size.X, size.Y, size.Z) > 1.5
	p.Size, p.CFrame = size, cf
	if shape == "cyl" then -- Roblox cylinders run along X
		p.Shape, p.Size, p.CFrame = Enum.PartType.Cylinder, Vector3.new(size.Y, size.X, size.Z), cf * CFrame.Angles(0, 0, math.pi / 2)
	elseif shape == "ball" then
		Instance.new("SpecialMesh", p).MeshType = Enum.MeshType.Sphere
	end
	p.Parent = parent
	return p
end

local function build(tier: number)
	if folder then
		folder:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = "Street"
	for _, p in Street.parts(tier) do
		part(folder, "Street", p.shape, p.size, p.cf, p.color, p.material)
	end
	for i, cf in Street.leaves(open) do
		leaves[i] = part(folder, "Leaf", "box", Street.LEAF, cf, Street.look(tier).door, "WoodPlanks")
	end
	table.clear(onLeaf)
	for _, a in Street.art(tier) do
		local p = StreetArt.hang(folder, a)
		if a.leaf then
			table.insert(onLeaf, { part = p, leaf = a.leaf, cf = a.cf })
		else
			p.CFrame = a.cf
		end
	end
	swing()
	folder.Parent = workspace
end

local function drop(n: number)
	if extras[n] then
		extras[n]:destroy()
		extras[n] = nil
	end
end

-- Memory is needed elsewhere: the extras go first. True if there were any.
function Intro.free(): boolean
	local any = next(extras) ~= nil
	for n in Street.SEATS do
		drop(n)
	end
	return any
end

-- A real customer takes seat n (view = true: about to be built).
function Intro.take(n: number, view: any)
	if active then
		taken[n] = view
	end
	if view then
		drop(n)
	end
end

-- Somebody sits in the line on seat n.
function Intro.waits(n: number): boolean
	local view = extras[n] or taken[n]
	return view ~= nil and view ~= true and not view.dead and view.motion ~= nil and view.motion.kind == "wait"
end

local function fill(real: () -> number?)
	for n = 1, #Street.SEATS do
		local others = real()
		for _ in extras do
			others = others and others + 1
		end
		if not active or playing or not others or others >= ROOM[Quality.tier] then
			return
		elseif taken[n] == nil and extras[n] == nil then
			local order = Orders.generate(Random.new(), { starter = true }, false)
			local ok, view = pcall(CustomerView.new, 1, { order = order, seed = math.random(1, 2 ^ 30) }) -- yields
			if not ok or not view then
				return
			elseif not active or playing or taken[n] ~= nil then -- meanwhile
				view:destroy()
			else
				extras[n] = view
				Gait.wait(view, n, Intro.waits)
			end
		end
	end
end

-- The title goes up. real() = how many real customers there are, nil while they are still being built: they come first.
function Intro.start(real: () -> number?)
	active = true
	task.spawn(function()
		local salon = workspace:WaitForChild("Salon", 30)
		if not (active and salon) then
			return
		end
		build(salon:GetAttribute("Tier") or 1)
		task.spawn(StreetArt.load)
		local changed = salon:GetAttributeChangedSignal("Tier"):Connect(function()
			if active then
				build(salon:GetAttribute("Tier") or 1)
			end
		end)
		while active and not playing do
			fill(real)
			task.wait(0.5)
		end
		while active do
			task.wait(0.5)
		end
		changed:Disconnect()
	end)
end

function Intro.active(): boolean
	return active
end

local function finish()
	active = false
	Intro.free()
	table.clear(taken)
	if folder then
		folder:Destroy()
		folder = nil
	end
	StreetArt.drop()
	if gui then
		gui:Destroy()
	end
	local done = playing.done
	playing = nil
	done()
end

-- Play: the camera goes in after the first in line; any key, click or tap skips it. done() = the stylist is at the chair.
function Intro.play(done: () -> ())
	if not active or playing then
		done()
		return
	end
	playing = { start = os.clock(), done = done }
	gui = Ui.new("ScreenGui", { Name = "SalonIntro", ResetOnSpawn = false, DisplayOrder = 7, ScreenInsets = Enum.ScreenInsets.None, Parent = Players.LocalPlayer.PlayerGui })
	light = Ui.frame({ Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 240, 206), BackgroundTransparency = 1 })
	Ui.text({
		Parent = gui, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -28), Size = UDim2.fromOffset(320, 30), TextSize = 20, TextColor3 = Ui.C.paper,
		Text = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then "tap to skip" else "press anything to skip",
	}, { Ui.outline(2) })
	local conn
	conn = UserInputService.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if playing and os.clock() - playing.start > 0.25 and (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch
			or t == Enum.UserInputType.Keyboard or string.find(t.Name, "Gamepad")) then
			playing.skip = true
		end
		if not playing or playing.skip then
			conn:Disconnect()
		end
	end)
	for _, view in extras do
		if view.motion then
			view.motion.watch = taken[1] ~= true and taken[1] or nil -- there goes the first one
		end
	end
end

-- Every frame, after CameraRig.update.
function Intro.update(dt: number)
	local camera = workspace.CurrentCamera
	-- the doors swing for whoever is walking through them
	local want = 0
	for _, view in taken do
		local root = view ~= true and not view.dead and view.motion and view.motion.root
		if root and not view.motion.o.landed and math.abs(root.Position.X) < 5.5 and root.Position.Z < -18 then
			want = 1
		end
	end
	if playing and camera.CFrame.Position.Z > -30 then
		want = 1
	end
	if folder and math.abs(want - open) > 1e-3 then
		if open == 0 then
			Sfx.play("bell", Street.DOOR + Vector3.new(0, 8, 0), 0.7)
		end
		open += math.clamp(want - open, -dt * 2, dt * 5)
		swing()
	end
	if not playing then
		-- the title: standing there, breathing
		local t = os.clock()
		camera.CFrame = Street.CAMERA * CFrame.new(math.sin(t * 0.5) * 0.06, math.sin(t * 0.8) * 0.04, 0)
		camera.FieldOfView = Street.FOV
		return
	end
	local t = os.clock() - playing.start
	if t >= Street.FLY or playing.skip then
		finish() -- this frame's camera is already the stylist's
		return
	end
	local cf, fov, glow = Street.flight(t, camera.CFrame, camera.FieldOfView)
	camera.CFrame, camera.FieldOfView = cf, fov
	light.BackgroundTransparency = 1 - glow
end

return Intro
