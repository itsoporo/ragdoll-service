-- Intro: the title's scene. The shop from the street (shared/Street), customers waiting in line on the chairs outside, and on
-- Play the camera that follows the first of them in. All of it is this client's own and gone once the stylist is at work.
-- Between two days it comes back for a moment when the front was repaired or renovated: before, dust, after (Intro.reveal).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FxArt = require(Shared:WaitForChild("FxArt"))
local Orders = require(Shared:WaitForChild("Orders"))
local Repairs = require(Shared:WaitForChild("Repairs"))
local Street = require(Shared:WaitForChild("Street"))
local CustomerView = require(script.Parent:WaitForChild("CustomerView"))
local Gait = require(script.Parent:WaitForChild("Gait"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local Seat = require(script.Parent:WaitForChild("Seat"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local StreetArt = require(script.Parent:WaitForChild("StreetArt"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local Intro = {}

-- Customers a device draws at once without running short of mesh memory, the ones who really wait included.
local ROOM = { high = 3, mid = 2, low = 0 }

local active, playing = false, nil -- playing = { start, done } from Play on
local showing = nil -- { start, done, tier, fixed, dust } during Intro.reveal
local seen = nil -- { tier, fixed }: the front as this player last saw it
local folder, leaves, open = nil, {}, 0
local extras = {} -- [seat] = CustomerView: people in the line who are only there to be seen
local building = false -- one of the extras is on its way
local taken = {} -- [seat] = the view of a real customer, or true while it is being built
local light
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

-- The barber's pole: its colours climb. With the old wiring it sticks, hiccups and slips back.
local function turn(street: Folder, pole: { Part }, fine: boolean?)
	local colors, step = {}, 0
	for i, p in pole do
		colors[i] = p.Color
	end
	while folder == street do
		task.wait(if fine then 0.22 elseif math.random() < 0.25 then 1.1 else 0.09)
		step += if fine or math.random() < 0.7 then 1 else -1
		for i, p in pole do
			p.Color = colors[(i - 1 - step) % 4 + 1]
		end
	end
end

local function build(tier: number, fixed: { [string]: boolean })
	seen = { tier = tier, fixed = fixed }
	if folder then
		folder:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = "Street"
	local pole = {}
	for _, p in Street.parts(tier, true) do
		local made = part(folder, "Street", p.shape, p.size, p.cf, p.color, p.material)
		if p.pole then
			pole[p.pole + 1] = made
		end
	end
	for _, seat in Street.SEATS do
		local model = Instance.new("Model")
		model.Name, model.Parent = seat.chair, folder
		Seat.at(model, seat.chair, seat.at)
	end
	if not GuiService.ReducedMotionEnabled then
		task.spawn(turn, folder, pole, fixed.bulb)
	end
	for i, cf in Street.leaves(open) do
		leaves[i] = part(folder, "Leaf", "box", Street.LEAF, cf, Street.look(tier).door, "WoodPlanks")
	end
	table.clear(onLeaf)
	for _, a in Street.art(tier, fixed) do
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

local function shopState(salon: Instance): (number, { [string]: boolean })
	return salon:GetAttribute("Tier") or 1, Repairs.decode(salon:GetAttribute("Fixed"))
end

local function drop(n: number)
	if extras[n] then
		extras[n]:destroy()
		extras[n] = nil
	end
end

-- Memory is needed elsewhere: the extras go first. True if there were any, or one is still being built.
function Intro.free(): boolean
	local any = building or next(extras) ~= nil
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
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		return -- a phone keeps its memory for the customers who really come
	end
	for n = 1, #Street.SEATS do
		local others = real()
		for _ in extras do
			others = others and others + 1
		end
		if not active or playing or not others or others >= ROOM[Quality.tier] then
			return
		elseif taken[n] == nil and extras[n] == nil then
			local order = Orders.generate(Random.new(), { starter = true }, false)
			building = true
			local ok, view = pcall(CustomerView.new, 1, { order = order, seed = math.random(1, 2 ^ 30) }) -- yields
			building = false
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
		build(shopState(salon))
		task.spawn(StreetArt.load)
		local changed = {}
		for _, name in { "Tier", "Fixed" } do
			table.insert(changed, salon:GetAttributeChangedSignal(name):Connect(function()
				if active then
					build(shopState(salon))
				end
			end))
		end
		while active and not playing do
			fill(real)
			task.wait(0.5)
		end
		while active do
			task.wait(0.5)
		end
		for _, c in changed do
			c:Disconnect()
		end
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
	local was = playing or showing
	playing, showing = nil, nil
	Intro.unstage(was)
	if was.dust then
		was.dust:Destroy()
	end
	was.done()
end

-- A screen over everything on which any key, click or tap ends `state` early.
local function skippable(state)
	local gui = Ui.new("ScreenGui", { Name = "SalonIntro", ResetOnSpawn = false, DisplayOrder = 7, ScreenInsets = Enum.ScreenInsets.None, Parent = Players.LocalPlayer.PlayerGui })
	state.gui = gui
	light = Ui.frame({ Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 240, 206), BackgroundTransparency = 1 })
	Ui.text({
		Parent = gui, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -28), Size = UDim2.fromOffset(320, 30), TextSize = 20, TextColor3 = Ui.C.paper,
		Text = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then "tap to skip" else "press anything to skip",
	}, { Ui.outline(2) })
	local conn
	conn = UserInputService.InputBegan:Connect(function(input)
		local t = input.UserInputType
		local on = not state.over
		if on and os.clock() - state.start > 0.25 and (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch
			or t == Enum.UserInputType.Keyboard or string.find(t.Name, "Gamepad")) then
			state.skip = true
		end
		if not on or state.skip then
			conn:Disconnect()
		end
	end)
end

-- A show that takes the whole screen (Intro.reveal, client/Upgrade): papers and keys go until Intro.unstage, and any press sets state.skip.
-- state.start = when it began (os.clock).
function Intro.stage(state)
	state.hidden = {}
	for _, g in Players.LocalPlayer.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			g.Enabled = false
			table.insert(state.hidden, g)
		end
	end
	skippable(state)
end

function Intro.unstage(state)
	state.over = true
	state.gui:Destroy()
	for _, g in state.hidden or {} do
		g.Enabled = true
	end
end

-- Play: the camera goes in after the first in line; any key, click or tap skips it. done() = the stylist is at the chair.
function Intro.play(done: () -> ())
	if not active or playing then
		done()
		return
	end
	playing = { start = os.clock(), done = done }
	skippable(playing)
	for _, view in extras do
		if view.motion then
			view.motion.watch = taken[1] ~= true and taken[1] or nil -- there goes the first one
		end
	end
end

-- What of the front is better in `now` than in `was`: a repair or a renovation.
local function better(was, tier: number, fixed: { [string]: boolean }): boolean
	for _, r in Repairs.LIST do
		if r.outside and fixed[r.id] and not was.fixed[r.id] then
			return true
		end
	end
	return tier > was.tier
end

-- The dust the builders make, in front of the whole front.
local function dust(): Part
	local p = part(workspace, "StreetDust", "box", Vector3.new(44, 9, 5), CFrame.new(Street.DOOR + Vector3.new(0, 4.5, -4)), Color3.new(1, 1, 1), "SmoothPlastic")
	p.Transparency, p.CastShadow = 1, false
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate, e.LightInfluence = "rbxasset://textures/particles/smoke_main.dds", 0, 1
	e.Lifetime, e.Speed, e.SpreadAngle, e.Drag = NumberRange.new(0.8, 1.5), NumberRange.new(1, 4), Vector2.new(180, 180), 1.5
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(0.3, 6), NumberSequenceKeypoint.new(1, 8) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.2), NumberSequenceKeypoint.new(0.6, 0.4), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromRGB(225, 210, 185), Color3.fromRGB(190, 175, 150))
	FxArt.dress(e, "puff")
	e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-40, 40)
	e.Parent = p
	e:Emit(if Quality.tier == "low" then 70 else 160)
	return p
end

-- The next day begins: if the front got better since this player last saw it, they see it happen first. done() = go on. Yields.
local BEFORE, SWAP, AFTER = 1.1, 1.6, 3.8 -- seconds: the dust starts, the front changes in it, the end
local preparing = false
function Intro.reveal(done: () -> ())
	local salon = workspace:FindFirstChild("Salon")
	if preparing or showing then
		return -- asked twice
	elseif active or not salon or not seen then
		done()
		return
	end
	preparing = true
	local asked = os.clock()
	while salon:GetAttribute("Busy") and os.clock() - asked < 3 do -- the builders are still at it
		task.wait()
	end
	local tier, fixed = shopState(salon)
	if not better(seen, tier, fixed) then
		seen, preparing = { tier = tier, fixed = fixed }, false
		done()
		return
	end
	local loaded = false
	task.spawn(function()
		StreetArt.load()
		loaded = true
	end)
	open = 0
	build(seen.tier, seen.fixed)
	asked = os.clock()
	while not loaded and os.clock() - asked < 2 do
		task.wait()
	end
	local now = { start = os.clock(), done = done, tier = tier, fixed = fixed }
	Intro.stage(now)
	showing, active, preparing = now, true, false
	Sfx.play("whoosh", nil, 0.5, 0.8)
end

-- One frame of it.
local function revealFrame()
	local t = os.clock() - showing.start
	if t >= AFTER or showing.skip then
		seen = { tier = showing.tier, fixed = showing.fixed }
		finish()
		return
	end
	if t >= BEFORE and not showing.dust then
		showing.dust = dust()
		Sfx.play("whoosh", nil, 1, 0.6)
	end
	if t >= SWAP and not showing.swapped then
		showing.swapped = true
		build(showing.tier, showing.fixed)
		Sfx.play("ding", nil, 0.9)
		Sfx.play("happy", nil, 0.7)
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
	if showing then
		revealFrame()
	end
	if not active then
		return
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
