-- Intro: the title's scene. The shop from the street (shared/Street), customers waiting in line on the chairs outside, and on
-- Play the camera that follows the first of them in. All of it is this client's own and gone once the stylist is at work.
-- A new salon gets a look at how it ended up a wreck first (Intro.montage, client/Montage). Both are skipped by the SKIP key bottom right, or by a double tap anywhere.
-- Between two days it comes back for a moment when the front was repaired or renovated: before, dust, after (Intro.reveal).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FxArt = require(Shared:WaitForChild("FxArt"))
local MeshData = require(Shared:WaitForChild("MeshData"))
local Orders = require(Shared:WaitForChild("Orders"))
local Repairs = require(Shared:WaitForChild("Repairs"))
local Street = require(Shared:WaitForChild("Street"))
local CustomerView = require(script.Parent:WaitForChild("CustomerView"))
local Gait = require(script.Parent:WaitForChild("Gait"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Montage = require(script.Parent:WaitForChild("Montage"))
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
local montage = nil -- { done, show, salon, open = where the doors swing to } during Intro.montage
local visiting = false -- Intro.visit
local pictured = false -- the front has had its pictures (or will not get them)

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

-- The barber's pole: a drum of slanted stripes (meshes/BarberPole) turning behind the light on its glass. Both are frozen and kept for the
-- next street. Until they are there, or without the memory for them, the flat bands of shared/Street stand in, still.
local drum: MeshPart?, sheen: MeshPart?
local function poleMesh(tag: string): MeshPart?
	local ok, made = pcall(function()
		local d = MeshData.decode(require(Shared:WaitForChild("meshes"):WaitForChild("BarberPole")))
		local tris = {}
		for _, t in d.tris do
			if d.tags[t[1]] == tag then
				table.insert(tris, t)
			end
		end
		return MeshBuilder.build(d, { name = "Street", tris = tris, rigid = true, static = true })
	end)
	if not ok or not made then
		warn("[Intro] no barber's pole:", made)
		return nil
	elseif made.mesh then -- not frozen: it would hold memory the customers need
		made.part:Destroy()
		made.mesh:Destroy()
		return nil
	end
	made.part.CanQuery, made.part.CanTouch, made.part.CastShadow = false, false, false
	return made.part
end

local function turn(street: Folder, bands: { Part }, fine: boolean?)
	drum = drum or poleMesh("stripes") -- (yields)
	sheen = sheen or poleMesh("sheen")
	if folder ~= street or not drum then
		return
	end
	local pole = drum:Clone()
	pole:PivotTo(CFrame.new(Street.POLE))
	pole.Parent = street
	if sheen then
		local shine = sheen:Clone()
		shine.Transparency = 0.5
		shine:PivotTo(CFrame.new(Street.POLE))
		shine.Parent = street
	end
	for _, p in bands do
		p:Destroy()
	end
	local t = 0
	while folder == street do
		local dt = task.wait()
		if folder == street and not GuiService.ReducedMotionEnabled and not street:GetAttribute("Shut") then
			t += dt
			pole:PivotTo(CFrame.new(Street.POLE) * CFrame.Angles(0, Street.poleTurn(t, fine), 0))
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
	local bands = {}
	for _, p in Street.parts(tier, true) do
		local made = part(folder, "Street", p.shape, p.size, p.cf, p.color, p.material)
		if p.pole then
			table.insert(bands, made)
		end
	end
	for _, seat in Street.SEATS do
		local model = Instance.new("Model")
		model.Name, model.Parent = seat.chair, folder
		Seat.at(model, seat.chair, seat.at)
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
		p.Name = a.art -- (client/Montage puts them up one by one)
	end
	swing()
	folder.Parent = workspace
	task.spawn(turn, folder, bands, fixed.bulb)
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

local full = false -- one of these did not fit: trying again every half second would starve the shop's own meshes
local function fill(real: () -> number?)
	if full or UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		return -- a phone keeps its memory for the customers who really come
	end
	for n = 1, #Street.SEATS do
		local others = real()
		for _ in extras do
			others = others and others + 1
		end
		if not active or playing or montage or not others or others >= ROOM[Quality.tier] then
			return
		elseif taken[n] == nil and extras[n] == nil then
			local order = Orders.generate(Random.new(), { starter = true }, false)
			building = true
			local ok, view = pcall(CustomerView.new, 1, { order = order, seed = math.random(1, 2 ^ 30) }, true) -- yields; spare: nobody touches them
			building = false
			if not ok or not view then
				full = true
				return
			elseif not active or playing or montage or taken[n] ~= nil then -- meanwhile
				view:destroy()
			else
				extras[n] = view
				Gait.wait(view, n, Intro.waits)
			end
		end
	end
end

-- The customers who are here anyway.
local function present()
	local list = {}
	for _, from in { taken, extras } do
		for _, view in from do
			if view ~= true then
				table.insert(list, view)
			end
		end
	end
	return list
end

-- The title goes up. real() = how many real customers there are, nil while they are still being built: they come first.
-- fresh() = this salon never served anybody: Play will show the montage, so its cast gets ready.
function Intro.start(real: () -> number?, fresh: (() -> boolean)?)
	active, open = true, 0 -- (a second start finds the last flight's doors open)
	task.spawn(function()
		local salon = workspace:WaitForChild("Salon", 30)
		if not (active and salon) then
			return
		end
		build(shopState(salon))
		task.spawn(function()
			StreetArt.load()
			pictured = true
		end)
		local changed = {}
		for _, name in { "Tier", "Fixed" } do
			table.insert(changed, salon:GetAttributeChangedSignal(name):Connect(function()
				if active and not montage then
					build(shopState(salon))
				end
			end))
		end
		while active and not playing do
			fill(real)
			if fresh and real() and fresh() and not playing then
				Montage.rehearse(present)
			end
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

function Intro.dressed(): boolean -- (client/Boot)
	return pictured
end

function Intro.active(): boolean
	return active
end

local function finish()
	active = false
	Montage.dismiss() -- (somebody may have got ready for nothing)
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

-- The key bottom right skips at once (or, when `firm`, stays hidden briefly and must be held to skip).
local MONTAGE_GRACE = 5 -- seconds before the montage's hold-to-skip button appears
local HOLD_SKIP = 1.5 -- seconds to hold it to skip the montage

local function skipKey(state)
	local key = Ui.new("TextButton", { Name = "Skip", Parent = state.gui, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -72, 1, -62), Size = UDim2.fromOffset(200, 52),
		BackgroundColor3 = Ui.C.ink, BackgroundTransparency = 0.25, AutoButtonColor = false, Text = "", ZIndex = 5 }, { Ui.corner(14) })
	Ui.text({ Name = "Label", Parent = key, Size = UDim2.fromScale(1, 1), Text = "SKIP", TextSize = 24, TextColor3 = Ui.C.paper, ZIndex = 7 }, { Ui.outline(2) })
	Ui.text({ Name = "SkipHint", Parent = state.gui, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -72, 1, -32), Size = UDim2.fromOffset(200, 24),
		Text = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "or press A twice" else "or double tap anywhere", TextSize = 16, TextColor3 = Ui.C.paper, ZIndex = 7 }, { Ui.outline(2) })
	key.Activated:Connect(function()
		if not state.over then
			state.skip = true
		end
	end)
end

-- Hard-to-skip control for the opening montage: appears after MONTAGE_GRACE seconds and must be held for HOLD_SKIP seconds.
local function firmKey(state)
	local key = Ui.new("TextButton", { Name = "Skip", Parent = state.gui, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -72, 1, -48), Size = UDim2.fromOffset(180, 48),
		BackgroundColor3 = Ui.C.ink, BackgroundTransparency = 0.25, AutoButtonColor = false, ClipsDescendants = true, Text = "", Visible = false, ZIndex = 5 }, { Ui.corner(12) })
	local fill = Ui.frame({ Name = "Fill", Parent = key, Size = UDim2.fromScale(0, 1), BackgroundColor3 = Ui.C.paper, BackgroundTransparency = 0.65, ZIndex = 6 }, { Ui.corner(12) })
	state.skipLabel = Ui.text({ Name = "Label", Parent = key, Size = UDim2.fromScale(1, 1), Text = "HOLD TO SKIP", TextSize = 18, TextColor3 = Ui.C.paper, ZIndex = 7 }, { Ui.outline(2) })
	state.skipBtn, state.skipFill, state.hold = key, fill, 0
	state.conns = state.conns or {}
	local function holds(input): boolean
		local t = input.UserInputType
		return t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.ButtonA
	end
	local function press(input)
		if not state.over and key.Visible and not GuiService.MenuIsOpen and holds(input) then
			state.holding = true
		end
	end
	local function release(input)
		if holds(input) then
			state.holding = false
		end
	end
	table.insert(state.conns, key.InputBegan:Connect(press))
	table.insert(state.conns, UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.ButtonA then -- a pad has no pointer on the key
			press(input)
		end
	end))
	table.insert(state.conns, key.InputEnded:Connect(release))
	table.insert(state.conns, UserInputService.InputEnded:Connect(release))
end

local function firmStep(state, dt: number)
	if not state.skipBtn then
		return
	end
	local ready = os.clock() - (state.start or 0) >= MONTAGE_GRACE
	state.skipBtn.Visible = ready
	state.skipLabel.Text = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "HOLD A TO SKIP" else "HOLD TO SKIP"
	if GuiService.MenuIsOpen then
		state.holding = false
	end
	if ready and state.holding then		state.hold = (state.hold or 0) + dt
	else
		state.hold = math.max(0, (state.hold or 0) - dt * 3)
	end
	state.skipFill.Size = UDim2.fromScale(math.clamp(state.hold / HOLD_SKIP, 0, 1), 1)
	if state.hold >= HOLD_SKIP then
		state.skip = true
	end
end

-- A tap, click, key or button that is meant for the show.
local function pressed(input: InputObject): boolean
	local t = input.UserInputType
	return not GuiService.MenuIsOpen and not UserInputService:GetFocusedTextBox() and (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch
		or t == Enum.UserInputType.Keyboard or string.find(tostring(t), "Gamepad") ~= nil)
end

-- A screen over everything that ends `state` early: a double tap (click, key or button) anywhere, and on a slow one the skip key too.
-- firm = true: no double tap, delayed hold-to-skip button only.
local function skippable(state, slow: boolean?, firm: boolean?)
	local gui = Ui.new("ScreenGui", { Name = "SalonIntro", ResetOnSpawn = false, DisplayOrder = 7, ScreenInsets = Enum.ScreenInsets.None, Parent = Players.LocalPlayer.PlayerGui })
	state.gui = gui
	light = Ui.frame({ Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 240, 206), BackgroundTransparency = 1 })
	if firm then
		firmKey(state)
		return
	end
	if slow then
		skipKey(state)
	else
		Ui.text({
			Parent = gui, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -28), Size = UDim2.fromOffset(320, 30), TextSize = 20, TextColor3 = Ui.C.paper,
			Text = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then "double tap to skip" else "press twice to skip",
		}, { Ui.outline(2) })
	end
	local twice = Ui.twice()
	local conn
	conn = UserInputService.InputBegan:Connect(function(input)
		if not state.over and pressed(input) and twice() then
			state.skip = true
		end
		if state.over or state.skip then
			conn:Disconnect()
		end
	end)
end

-- A show that takes the whole screen (Intro.reveal, client/Upgrade): papers and keys go until Intro.unstage, and a double tap sets state.skip.
-- state.start = when it began (os.clock).
function Intro.stage(state, slow: boolean?, firm: boolean?)
	state.hidden = {}
	for _, g in Players.LocalPlayer.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			g.Enabled = false
			table.insert(state.hidden, g)
		end
	end
	skippable(state, slow, firm)
end

function Intro.unstage(state)
	state.over = true
	for _, c in state.conns or {} do
		c:Disconnect()
	end
	state.gui:Destroy()
	if state.caption then
		state.caption:Destroy()
	end
	for _, g in state.hidden or {} do
		g.Enabled = true
	end
end

-- Play: the camera goes in after the first in line. done() = the stylist is at the chair. skipped = they already skipped the wreck.
-- flown = seconds of the flight the montage has shown already.
function Intro.play(done: () -> (), skipped: boolean?, flown: number?)
	if not active or playing then
		done()
		return
	end
	playing = { start = os.clock() - (flown or 0), done = done, skip = skipped }
	skippable(playing, true)
	for _, view in extras do
		if view.motion then
			view.motion.watch = taken[1] ~= true and taken[1] or nil -- there goes the first one
		end
	end
end

-- Before a new salon opens: how it got here (client/Montage). begin() = the first in line may get up; done(skipped, flown) = go on.
function Intro.montage(done: (boolean?, number?) -> (), begin: () -> ())
	local salon = workspace:FindFirstChild("Salon")
	if not active or playing or montage or not salon or (salon:GetAttribute("Tier") or 1) > 1 then
		done()
		return
	end
	montage = { done = done, salon = salon, open = 0, start = os.clock(), hold = 0 }
	Intro.stage(montage, true, true)
	montage.caption = Ui.new("ScreenGui", { Name = "SalonIntroWords", ResetOnSpawn = false, DisplayOrder = 8, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, Parent = Players.LocalPlayer.PlayerGui })
	local started, show = pcall(Montage.start, {
		gui = montage.gui, caption = montage.caption, begin = begin,
		build = function(fixed) -- nil = the front as it really is
			montage.real = fixed == nil
			if fixed then
				build(1, fixed)
			else
				build(shopState(salon))
			end
			return folder
		end,
		swing = function(to: number, now: boolean)
			montage.open = to
			if now then
				open = to
				swing()
			end
		end,
	})
	if not started then -- a film that cannot start must not hold a new player back
		warn("[Intro]", show)
		Sfx.hush(false)
		local fine, why = pcall(function() -- (what stopped the film may stop this too)
			require(script.Parent:WaitForChild("World")).pretend(nil) -- (it may have got this far)
			if montage.real == false then
				build(shopState(salon))
			end
		end)
		if not fine then
			warn("[Intro]", why)
		end
		Intro.unstage(montage)
		montage = nil
		done()
		return
	end
	montage.show = show
	table.insert(montage.conns, UserInputService.InputBegan:Connect(function(input)
		if pressed(input) then
			show.tapped = true -- the dark card before the first shot goes at once; the film itself stays
		end
	end))
	Montage.rehearse(present)
end

local function montageFrame(camera: Camera, dt: number)
	firmStep(montage, dt)
	local ok, more = true, false
	if not montage.skip then
		ok, more = pcall(montage.show.frame, montage.show, camera, dt)
		if not ok then
			warn("[Intro]", more) -- the game goes on without it
		end
	end
	if not ok or not more then
		local state = montage
		montage = nil
		local fine, why = pcall(function()
			state.show:destroy(state.skip)
			if not state.real then
				build(shopState(state.salon))
			end
		end)
		if not fine then
			warn("[Intro]", why) -- never leave a player with every screen hidden
			Sfx.hush(false)
		end
		Intro.unstage(state)
		state.done(state.skip, if ok and not state.skip then Montage.FLOWN else nil)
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
	e.Lifetime, e.Speed, e.SpreadAngle, e.Drag = NumberRange.new(0.28, 0.46), NumberRange.new(1, 4), Vector2.new(180, 180), 1.5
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
local BEFORE, SWAP, AFTER = 0.2, 0.32, 1.5 -- seconds: the dust starts, the front changes in it, the end
local preparing = false
function Intro.reveal(done: () -> ())
	local salon = workspace:FindFirstChild("Salon")
	if preparing or showing then
		return -- asked twice
	elseif visiting or active or not salon or not seen then -- (gone to the title: nobody is looking, but the day must still be asked for)
		done()
		return
	end
	preparing = true
	local asked = os.clock()
	while salon:GetAttribute("Busy") and os.clock() - asked < 3 do -- the builders are still at it
		task.wait()
	end
	local tier, fixed = shopState(salon)
	if visiting then -- (to the title meanwhile: Intro.visit has built the front as it is)
		preparing = false
		done()
		return
	elseif not better(seen, tier, fixed) then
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
	if visiting then
		preparing = false
		done()
		return
	end
	local now = { start = os.clock(), done = done, tier = tier, fixed = fixed }
	Intro.stage(now)
	showing, active, preparing = now, true, false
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
		Sfx.play("whoosh", nil, 0.9, 1.35)
	end
	if t >= SWAP and not showing.swapped then
		showing.swapped = true
		build(showing.tier, showing.fixed)
		Sfx.play("ding", nil, 0.9)
		Sfx.play("happy", nil, 0.7)
	end
end

-- The title's view: standing in the street, breathing.
local function stand(camera: Camera)
	local t = os.clock()
	camera.CFrame = Street.CAMERA * CFrame.new(math.sin(t * 0.5) * 0.06, math.sin(t * 0.8) * 0.04, 0)
	camera.FieldOfView = Street.FOV
end

-- The title gone back to mid-shift (House Rules, the closing card): the front again, until PUNCH IN.
function Intro.visit(on: boolean)
	local salon = workspace:FindFirstChild("Salon")
	if on and salon and not active and not visiting then
		visiting, open = true, 0 -- (the flight left the doors open)
		build(shopState(salon))
		task.spawn(StreetArt.load)
		RunService:BindToRenderStep("SalonVisit", Enum.RenderPriority.Camera.Value + 2, function()
			stand(workspace.CurrentCamera) -- after the game's own step, which still holds the chair's view
		end)
	elseif not on and visiting then
		visiting = false
		RunService:UnbindFromRenderStep("SalonVisit")
		folder:Destroy()
		folder = nil
		StreetArt.drop()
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
	if montage then
		want = montage.open
	elseif playing and camera.CFrame.Position.Z > -30 then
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
	if montage then
		montageFrame(camera, dt)
		if montage then
			return
		end -- (over: this very frame is the flight's, or the stylist's view would flash up)
	end
	if not playing then
		stand(camera) -- the title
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
