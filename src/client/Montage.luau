-- Montage: how the busiest salon of the century became a wreck, and yours, in 22 seconds. In order: the line outside and the full room;
-- THE haircut, and everybody runs; closed, and the years go by; only the cat stays; SOLD, and you clean up; the sign flips to OPEN and the
-- first customer walks in, just ahead of the camera. The last shot is already the flight of client/Intro, which goes on from Montage.FLOWN.
-- Everything in it is the game's own: the real street (client/Intro builds it) and the real room, repaired or not (World.pretend), the
-- game's customers as Puppets, the lucky cat.
-- The years are a time-lapse, made like a real one: the camera is nailed down and the shutter clicks slower, then faster (shared/Lapse).
-- Between two clicks nobody stirs; at a click the date, the poses, the season and one more thing that breaks change together. The one
-- waiting customer and the cat keep their places. Then time stops dead, and so does the sound.
-- Montage.rehearse builds the cast behind the title; Montage.start runs the show; show:frame and show:destroy belong to client/Intro.
-- All of it is this client's own, and show:destroy puts everything back whenever it comes.
-- Nothing flashes: there is one night, a blue one, and the light switch flickers twice (three flashes a second are the limit).
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BodyPose = require(Shared:WaitForChild("BodyPose"))
local Config = require(Shared:WaitForChild("Config"))
local Lapse = require(Shared:WaitForChild("Lapse"))
local MeshData = require(Shared:WaitForChild("MeshData"))
local Motion = require(Shared:WaitForChild("Motion"))
local Orders = require(Shared:WaitForChild("Orders"))
local Repairs = require(Shared:WaitForChild("Repairs"))
local Street = require(Shared:WaitForChild("Street"))
local CustomerView = require(script.Parent:WaitForChild("CustomerView"))
local LapseFx = require(script.Parent:WaitForChild("LapseFx"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Music = require(script.Parent:WaitForChild("Music"))
local Puppet = require(script.Parent:WaitForChild("Puppet"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local ToolModels = require(script.Parent:WaitForChild("ToolModels"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local World = require(script.Parent:WaitForChild("World"))

local Montage = { FLOWN = 2.2 } -- seconds of Street.flight the last shot has shown when it ends
local Show = {}
Show.__index = Show

local V, C = Vector3.new, Color3.fromRGB
local PI = math.pi
local smooth, part = LapseFx.smooth, LapseFx.part

local CAST = { high = { heads = 5, crew = 12 }, mid = { heads = 3, crew = 9 }, low = { heads = 2, crew = 6 } }
local SKINS = 3 -- other skins one head may wear
local LINE, PATIENCE = 8, 1.2 -- the curtain stays down until so many people are ready, or for so many seconds, or until a tap
local VICTIM, HAIRDRESSER = 2, 3 -- puppet 1 is the one who waits
local SHIRTS = { C(232, 96, 96), C(92, 156, 230), C(250, 200, 70), C(120, 190, 120), C(180, 130, 220), C(240, 150, 80), C(70, 180, 170), C(240, 236, 226) }
local WHO = { "chatty", "chill", "ticklish", "vip", "sleepy" }

----------------------------------------------------------------------------------------------------
-- The cast. Built one after the other behind the title, one editable customer at a time; whoever is not ready when the curtain
-- goes up joins at the next cut. The curtain waits for the line outside (LINE, PATIENCE).

local moulds, crew, used = {}, {}, {} -- heads, puppets, views a head was already taken from
local tones = {} -- the skins in the cast
local cat, scissors = nil, nil -- cat = { neat = {parts}, worn = {parts} }
local job = 0 -- bumped to send everybody home; a build that finds a newer number throws its work away
local working, ready = false, false
local live = nil -- the show that is on

local function lucky(first: number, last: number, metal: number)
	local data = MeshData.decode(table.clone(require(Shared:WaitForChild("meshes"):WaitForChild("PropDataLuckyCat"))), Quality.yieldSlice)
	local list = {}
	for i, range in { { first, metal - 1 }, { metal, last } } do
		Quality.yieldSlice()
		local b = MeshBuilder.build(data, { name = "Cat", rigid = true, static = true, tris = table.move(data.tris, range[1], range[2], 1, {}) })
		if not b then
			break
		end
		if b.mesh then
			b.mesh:Destroy()
			b.part:Destroy()
			break
		end
		b.part.Material = if i == 2 then Enum.Material.Metal else Enum.Material.SmoothPlastic
		b.part.CanQuery, b.part.CanTouch, b.part.CastShadow = false, false, true
		table.insert(list, b.part)
	end
	return list
end

local function pieces(id: string): (number, number, number) -- triangles of a cat in PropData: first, last, first of the metal
	local g = require(Shared:WaitForChild("meshes"):WaitForChild("PropData")).pieces[id].groups
	return g[1][2], g[2][3], g[2][2]
end

local function throwAway(parts)
	for _, p in parts or {} do
		p:Destroy()
	end
end

local function props(mine: number)
	if not cat then
		local neat = lucky(pieces("DecorLuckyCat_clean"))
		local worn = lucky(pieces("DecorLuckyCat_dump"))
		if job ~= mine then
			throwAway(neat)
			throwAway(worn)
			return
		end
		cat = { neat = neat, worn = worn }
	end
	if not scissors then
		scissors = ToolModels.build("kitchenscissors")
	end
end

-- The skin least like any in the cast.
local function fresh(): Color3
	local best, far = Orders.SKIN[1], -1
	for _, c in Orders.SKIN do
		local near = math.huge
		for _, o in tones do
			near = math.min(near, V(c.R - o.R, c.G - o.G, c.B - o.B).Magnitude)
		end
		if near > far then
			best, far = c, near
		end
	end
	table.insert(tones, best)
	return best
end

-- One more head: from a customer who is here already, else from one made for it and gone again.
local function head(mine: number, views)
	local own, view, spare = false, nil, nil
	for _, v in views() do
		if not used[v] and not v.dead then
			if v.hair then
				view = v
				break
			end
			spare = v -- (whoever only fills the line has no hair to cut off: they play if there is no memory for another one)
		end
	end
	if not view then
		if #moulds > 0 and (Quality.tier == "low" or UserInputService.PreferredInput == Enum.PreferredInput.Touch) then -- (a phone: one extra face, as for the title)
			return false
		end
		local n = #moulds + 1
		local order = Orders.generate(Random.new(400 + n * 37), { starter = true }, false)
		order.look.skin = fresh()
		if n == 1 then
			order.look.hair = Orders.HAIR[4] -- (it may have to play everybody, and pale hair takes any colour)
		end
		local ok, made = pcall(CustomerView.new, 1, { order = order, seed = 900 + n * 131 }) -- yields
		if ok and made then
			own, view = true, made
			view.model.Parent = nil
		elseif spare and not spare.dead then
			view = spare
		else
			return false -- no memory: the ones we have play everybody
		end
	end
	if not own then
		table.insert(tones, view.order.look.skin)
	end
	used[view] = true
	local ok, mould = pcall(Puppet.mould, view, #moulds == 0) -- yields (the first head is the one who waits: their hair grows)
	if own then
		view:destroy()
	end
	if not ok then
		warn("[Montage]", mould)
	elseif mould and job == mine then
		table.insert(moulds, mould)
	elseif mould then
		mould.model:Destroy()
	end
	return ok and mould ~= nil or not own
end

local function extra(mine: number): boolean
	local n = #crew + 1
	local mould = moulds[1]
	for _, m in moulds do -- whoever has played least
		mould = if m.uses < mould.uses then m else mould
	end
	mould.uses += 1
	if mould.uses > 1 and #mould.skins < SKINS then
		Puppet.recolour(mould, fresh()) -- yields
	end
	local me = n == 1 -- the one who waits is the first customer: their own face, their own clothes
	local seed = if me then mould.seed or 1 else 40 + n * 17
	local ok, one = pcall(Puppet.new, mould, if me then mould.look.shirt else SHIRTS[(n * 3) % #SHIRTS + 1], seed, mould.uses)
	if (not ok or not one) and n > 1 then -- no memory for a new shape: somebody's double, whose head and body are frozen already
		local twin = crew[(n - 2) % #crew + 1]
		twin.mould.uses += 1
		seed = twin.seed
		ok, one = pcall(Puppet.new, twin.mould, SHIRTS[(n * 3) % #SHIRTS + 1], seed, twin.mould.uses)
	end
	if not ok or not one then
		return false
	elseif job ~= mine then
		one:destroy()
		return true
	end
	one.seed = seed
	one.who = WHO[n % #WHO + 1]
	one.tool = if scissors and (n == HAIRDRESSER or n == HAIRDRESSER + 2) then scissors:Clone() else nil
	crew[n] = one -- (one who comes late, during the show, has no job until the next cut: nobody pops up in the picture)
	return true
end

-- Get the cast ready. views() = the CustomerViews that are on screen anyway. Safe to call again and again.
function Montage.rehearse(views: () -> { any })
	if working or ready then
		return
	end
	working = true
	local mine = job
	task.spawn(function()
		local ok, err = pcall(function()
			local cast, more, dressed = CAST[Quality.tier], true, false
			while job == mine do
				local heads = more and #moulds < cast.heads and #crew < cast.crew
				local full = #crew >= math.min(cast.crew, #moulds * (if heads then 4 else 6)) -- (clones: they cost no editable memory to keep)
				if heads and (full or not live) then -- (during the show: first the people, then new faces)
					more = head(mine, views)
				elseif #moulds == 0 then
					break
				elseif not dressed then
					dressed = true
					local fine, why = pcall(props, mine)
					if not fine then
						warn("[Montage] no props:", why)
					end
				elseif full or not extra(mine) then
					break
				end
				task.wait()
			end
		end)
		if not ok then
			warn("[Montage] short of actors:", err)
		end
		if job == mine then
			working, ready = false, true -- (or as good as it gets on this device)
		end
	end)
end

-- Everybody goes home: nobody is going to need them.
function Montage.dismiss()
	job += 1
	working, ready = false, false
	for _, one in crew do
		one:destroy()
		if one.tool then
			one.tool:Destroy()
		end
	end
	for _, m in moulds do
		m.model:Destroy()
	end
	throwAway(cat and cat.neat)
	throwAway(cat and cat.worn)
	if scissors then
		scissors:Destroy()
	end
	moulds, crew, used, tones, cat, scissors = {}, {}, {}, {}, nil, nil
end


----------------------------------------------------------------------------------------------------
-- What people do. A job = { seat } or { plan, go = when they set off }, and work = cutting hair, up = arms in the air, face, still.

local function yawTo(from: Vector3, at: Vector3): number
	return math.atan2(from.X - at.X, from.Z - at.Z)
end

local function stand(at: Vector3, yaw: number, more)
	local job = more or {}
	job.plan, job.go = Motion.stroll({ at, at + V(0, 0, -4) }, 1, "chatty", yaw), math.huge
	return job
end

local function walk(points: { Vector3 }, go: number, secs: number, who: string?, more)
	local job = more or {}
	job.plan, job.go = Motion.stroll(points, secs, who, yawTo(points[1], points[2])), go
	return job
end

-- Outside, seen from the street: +X is on the left of the picture. The one who waits and the cat never leave their marks; the others have
-- places on both sides of them, and none in front of them. The last two look in at the door and the window: is there really nobody?
local MARK, CAT = V(4.9, 0, -25.7), V(-2.3, 0, -26.6)
local SPOTS = { V(-6.4, 0, -25.6), V(8.6, 0, -26.2), V(-9.8, 0, -26.3), V(12, 0, -25.8), V(-13.2, 0, -25.7), V(15.3, 0, -26.4), V(-16.6, 0, -26.2),
	V(18.4, 0, -25.8), V(-19.6, 0, -25.7), V(0.4, 0, -24.3), V(-10, 0, -24) }
local PEEK = #SPOTS - 1 -- from here on: nose to the glass
-- The line of the first shot, by puppet (1 waits at MARK, 4 goes in): shoulder to shoulder from the door outwards, two of one head never side by side.
local QUEUE = { [2] = V(-6.2, 0, -25.6), [3] = V(10.7, 0, -25.8), [5] = V(7.8, 0, -26.2), [6] = V(-9.1, 0, -26.2), [7] = V(13.6, 0, -26.3), [8] = V(-12, 0, -25.7), [9] = V(16.5, 0, -25.8), [10] = V(-14.9, 0, -26.2) }
-- Inside: who waits between the door and the chairs.
local WAITING = { V(1.2, 0, -10.4), V(5.6, 0, -12.6), V(8.6, 0, -11.4), V(12.4, 0, -13), V(16, 0, -11.6) }
local SEAT = V(0, 1.24, -0.1) -- the cat's, in the first chair

local ARMS = {}
do -- a stylist behind the chair: one hand holds the head, the other one cuts
	local arm, grip = BodyPose.arm, BodyPose.GRIP
	ARMS.L = arm(V(-0.72, 0.5, -1.7), V(-1, -0.5, 0.5), V(0.3, -0.2, -1), V(0.8, -0.5, 0), grip.cup)
	ARMS.R = arm(V(0.75, 0.95, -1.6), V(1, -0.3, 0.5), V(-0.35, -0.1, -1), V(-0.6, -0.7, 0), grip.cup)
end
local UP = Motion.ACTS.stretch[1].arms

local function atWork(one, root: CFrame, folder: Instance)
	local a = one.body.rig.arms.R
	local at = root * (a.W + a.fingers * 0.5)
	one.tool.Parent = folder
	one.tool:PivotTo(CFrame.lookAt(at, at + root:VectorToWorldSpace(a.fingers), root:VectorToWorldSpace(-a.palm)))
end

-- Puppet n gets its job in the shot that is on.
function Show:cast(n: number)
	local one, shot = crew[n], self.shot
	if not one or not shot then
		return
	end
	one.job = shot.cast and shot.cast(n, one.who)
	one:bare()
	one:grow(1)
	one.body:setOut(not (one.job and one.job.seat)) -- a cape in the chair
	if one.tool then
		one.tool.Parent = nil
	end
	if not one.job then
		one:show(nil)
	end
end

-- One frame of puppet n at the speed of life, u seconds into the shot.
function Show:play(n: number, one, u: number, dt: number)
	local job, o = one.job, one.o
	local t = os.clock() - self.start + n * 0.7
	local shock = self.shock -- (nobody breathes)
	local root = job.seat
	if root then
		o.free, o.spin, o.chest, o.neck, o.head = nil, 0, Vector3.zero, Vector3.zero, Vector3.zero
	else
		job.plan.sample(u - job.go, o)
		root = o.root
	end
	local walks = job.go and u > job.go
	if not shock and not self.calm then
		o.head += V(math.sin(t * 2.3) * 0.05, math.sin(t * 0.9) * 0.3, math.sin(t * 1.3) * 0.06)
		if job.plan and not walks then
			root += V(0, if self.cheer then math.abs(math.sin(t * 8)) * 0.45 else math.abs(math.sin(t * 5)) * 0.1, 0)
		end
	end
	local work = job.work and not shock and not self.cheer
	if work then
		local snip, R = math.sin(t * 9), ARMS.R
		o.free.arms = { L = ARMS.L, R = BodyPose.arm(R.at + V(0.12 * math.sin(t * 2.2), 0.1 * snip, 0.05 * snip), R.pole, R.fingers, R.palm, R.grip) }
		o.head += V(-0.3, 0, 0.12)
	elseif job.up then
		o.free.arms = UP
	end
	local face = if shock then "surprised" elseif self.cheer then "happy" else job.face or (if (n + math.floor(t * 0.8)) % 2 == 0 then "idle" else "happy")
	one:step(dt, root, o, face, work or job.up or walks) -- (who walks swings their arms, whatever the face says)
	one:show(self.folder)
	if one.tool then
		if job.work then -- (also while they cheer or gasp)
			atWork(one, root, self.folder)
		else
			one.tool.Parent = nil
		end
	end
end

----------------------------------------------------------------------------------------------------
-- The time-lapse

local BEATS = {} -- what people do alone while they wait (shared/Motion), one moment of it each
for _, name in { "look", "yawn", "stretch", "watch", "scratch", "huff", "bop" } do
	for _, beat in Motion.ACTS[name] or {} do
		if type(beat) == "table" then
			table.insert(BEATS, beat)
		end
	end
end
local STEP = Motion.stroll({ Vector3.zero, V(0, 0, -30) }, 8, "chill", 0) -- a walk to take single steps out of
local RAD = PI / 180

-- One photograph of somebody: at a place, turned to yaw, in one beat of an act; far = how far into a walk (nil = standing).
function Show:pose(one, at: Vector3, yaw: number, beat, face: string, far: number?)
	local o = one.o
	STEP.sample(far or 0, o)
	if beat.arms and not far then
		o.free.arms = { L = beat.arms.L or o.free.arms.L, R = beat.arms.R or o.free.arms.R }
	end
	o.chest += (beat.chest or Vector3.zero) * RAD
	o.neck += (beat.neck or Vector3.zero) * RAD
	o.head += (beat.head or Vector3.zero) * RAD
	one:snap(CFrame.new(at + V(0, o.root.Position.Y, 0)) * CFrame.Angles(0, yaw, 0) * o.root.Rotation, o, face, beat.arms ~= nil and not far)
	one:show(self.folder)
end

local SNOW, SNOW_AT = V(2.1, 1.1, 2.2), V(0, 0.3, -0.6) -- the cap of it on a head, and where on the crown

-- The one who waits: hair that nobody cuts, snow on it in the winter, less and less patience.
function Show:wait(one, s)
	one:bare()
	if not s.me then
		one:show(nil)
		return
	end
	one:grow(1 + 0.7 * math.min(1, s.age * 2.2))
	if s.season == "winter" and one:hair() then
		local cap = part(self.folder, "Snow", SNOW, CFrame.new(), C(244, 248, 255), "SmoothPlastic")
		Instance.new("SpecialMesh", cap).MeshType = Enum.MeshType.Sphere
		one:wear(cap, CFrame.new(one.mould.crown + SNOW_AT)) -- (however wide and long the hair is)
	end
	local cross = s.unit ~= "DAY"
	if s.me == "off" then -- enough
		self:pose(one, MARK + V(4.6, 0, -0.4), -PI / 2, { head = V(-16, 0, 0) }, "annoyed", 1.1)
	else
		self:pose(one, MARK, 0.45, (Motion.ACTS[s.me] or { {} })[1], if cross then "annoyed" else "idle")
	end
end

-- The shutter goes: everything there is to change changes, all of it at once.
function Show:expose(s)
	self.fx:expose(s.season, s.age, self.calm)
	for _, name in s.add do
		self:bring(name)
	end
	self.season, self.rot = s.season, s.age
	Lapse.expose(self.crowd, s.crowd, #SPOTS)
	for i, p in self.crowd.list do
		local one = crew[i + 1]
		if one and p.at and (p.fresh or not one.model.Parent) then
			local at, pick = SPOTS[p.at], p.beat
			local peek, far = p.at >= PEEK, if pick % 3 == 0 then 2 + pick % 29 * 0.11 else nil
			local yaw = if peek then PI elseif far then (if pick % 2 == 0 then PI / 2 else -PI / 2) else math.sign(at.X) * (0.7 + pick % 5 * 0.2)
			self:pose(one, at, yaw, BEATS[pick % #BEATS + 1], if pick % 2 == 0 then "idle" else "annoyed", if peek then nil else far)
		elseif one and not p.at then
			one:show(nil)
		end
	end
	if crew[1] then
		self:wait(crew[1], s)
	end
	self:date(s.unit, s.n, if s.sound == "halt" then 0 else s.secs) -- (the last page is gone at once)
end

-- Years of damage that wait in the attic go up in the street.
function Show:bring(name: string)
	for _, p in self.attic:GetChildren() do
		if p.Name == name then
			p.Parent = self.wreck
		end
	end
	if name == "sag" then -- one chain gives
		self.crooked = true
		self.chains[2].Parent = nil
		self:flip(0)
	end
end

----------------------------------------------------------------------------------------------------
-- The set

local SUN = { summer = C(255, 255, 255), autumn = C(255, 226, 190), winter = C(214, 228, 255), spring = C(240, 255, 232) }

-- hour = 0..24; dim = 0..1, how dark it is with the lights off inside. rot = 0..1, how far gone the place is.
function Show:light(hour: number, dim: number)
	hour %= 24
	local day = smooth(5.2, 7.4, hour) * (1 - smooth(17.2, 19.6, hour))
	self.bright = day
	local low = math.max(1 - math.abs(hour - 6.4) / 1.6, 1 - math.abs(hour - 18.4) / 1.6, 0) -- the sun on the horizon
	Lighting.ClockTime = hour
	local base = self.base
	Lighting.Ambient = C(112, 120, 178):Lerp(base.ambient, day):Lerp(C(196, 140, 112), low * 0.4)
	Lighting.OutdoorAmbient = C(118, 130, 200):Lerp(base.outdoor, day):Lerp(C(206, 142, 108), low * 0.5)
	Lighting.Brightness = 0.7 + 0.3 * day + 0.6 * low
	Lighting.ExposureCompensation = 0.55 * (1 - day) - 0.1 * self.rot - 1.5 * dim
	if self.tint then
		self.tint.TintColor = C(196, 208, 255):Lerp(base.tint, day):Lerp(C(255, 214, 176), low * 0.7):Lerp(SUN[self.season], 0.55 * day):Lerp(C(170, 190, 255), dim * 0.6)
		self.tint.Saturation = base.saturation + 0.1 - 0.35 * self.rot
	end
	for i, ball in { self.sun, self.moon } do -- over the roof, behind the houses
		local a = ((hour - (if i == 1 then 6 else 18)) % 24) / 12 -- 0 = rises, 1 = down
		ball.CFrame = CFrame.new(-10 - math.cos(a * PI) * 45, if a <= 1 then 10 + math.sin(a * PI) * 55 else -60, 40)
	end
end

-- The lights in the windows and the door.
function Show:lamps(on: boolean)
	for p, color in self.lit do
		p.Material, p.Color = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic, if on then color else C(58, 54, 66)
	end
	self.street:SetAttribute("Shut", if on then nil else true) -- (the barber's pole stands still)
end

-- A street has been built: this is the one the film plays in.
function Show:take(street: Instance)
	self.street, self.lit = street, {}
	for _, p in street:GetChildren() do
		if p:IsA("BasePart") and p.Material == Enum.Material.Neon then
			self.lit[p] = p.Color
		end
	end
	self.fx:street(street)
end

-- The cat, every frame: it may only just be ready.
function Show:sit()
	local at, yaw, size = table.unpack(self.perch or {})
	for k, list in cat or {} do
		for _, p in list do
			local was = self.sizes[p] or { size = p.Size, pivot = p.PivotOffset.Position }
			self.sizes[p] = was
			local on = at and (k == "worn") == self.worn
			p.Parent = if on then self.folder else nil
			if on then
				p.Size = was.size * size
				p.CFrame = CFrame.new(at + V(0, self.hop, 0)) * CFrame.Angles(0, PI + yaw, 0) * CFrame.new(was.pivot * -size)
			end
		end
	end
end

-- The sign over the door: turned = 0 CLOSED, 1 OPEN; it turns over on its chains.
local SIGN = V(0, 11.8, -22.75)
function Show:flip(turned: number)
	local at = CFrame.new(SIGN)
	if self.crooked then
		at *= CFrame.new(-2.4, 0.95, 0) * CFrame.Angles(0, 0, -0.26) * CFrame.new(2.4, -0.95, 0)
	end
	self.board.CFrame = at * CFrame.Angles(turned * PI, 0, 0)
end

local function face(board: Part, side: string, text: string, color: Color3, turn: number)
	local gui = Ui.new("SurfaceGui", { Face = (Enum.NormalId :: any)[side], SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 40, Parent = board })
	return Ui.text({ Name = "Face", Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromScale(0.94, 0.92), Rotation = turn, Text = text, TextScaled = true, FontFace = Ui.F.comic, TextColor3 = color })
end

-- Things that fly and fall: a = { part, at, v, spin, born }.
function Show:toss(p: Part, at: Vector3, v: Vector3, spin: Vector3)
	table.insert(self.loose, { part = p, at = at, turn = p.CFrame.Rotation, v = v, spin = spin, born = os.clock() })
end

function Show:burst(n: number, at: Vector3, wide: Vector3, size: Vector3, colors: { Color3 }, material: string, v: Vector3)
	local rng = self.rng
	for i = 1, n do
		local p = part(self.folder, "Debris", size * rng:NextNumber(0.6, 1.1), CFrame.new(at), colors[i % #colors + 1], material)
		self:toss(p, at + V(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * wide, V(rng:NextNumber(-1, 1), rng:NextNumber(0.2, 1), rng:NextNumber(-1, 0.3)) * v,
			V(rng:NextNumber(-7, 7), rng:NextNumber(-7, 7), rng:NextNumber(-7, 7)))
	end
end

function Show:falling()
	for _, d in self.loose do
		local age, up = os.clock() - d.born, d.v.Y
		local land = (up + math.sqrt(up * up + 64 * math.max(d.at.Y - 0.15, 0))) / 32 -- seconds until it is on the floor
		local t = math.min(age, land)
		local at, turn = d.at + d.v * t + V(0, -16 * t * t, 0), d.spin * t
		local cf = CFrame.Angles(turn.X, turn.Y, turn.Z) * d.turn
		if age > land then -- it stays where it hit, and tips over from there onto its flat side
			local flat = CFrame.lookAt(Vector3.zero, V(0, if cf.LookVector.Y < 0 then -1 else 1, 0), cf.UpVector)
			cf = cf:Lerp(flat, smooth(0, 0.2, age - land))
		end
		d.part.CFrame = CFrame.new(at) * cf
	end
end

----------------------------------------------------------------------------------------------------
-- What it sounds and reads like

-- A sound of the film (Config.SFX "lapse_<name>", files in design/audio), else one of the game. No id = nothing to hear.
function Show:sound(name: string, volume: number?, pitch: number?)
	local own = "lapse_" .. name
	local made = Sfx.play(if Config.SFX[own] then own else name, nil, volume or 0.8, pitch)
	if (volume or 0.8) >= 0.85 then
		self.hit = os.clock() -- (the beds make room for it)
	end
	table.insert(self.heard, made)
	return made
end

function Show:mute() -- also what still rings
	for _, holder in self.heard do
		holder:Destroy()
	end
	table.clear(self.heard)
end

function Show:bed(name: string, level: number, speed: number?)
	if (level > 0) ~= (self.beds[name] == true) then
		self.beds[name] = level > 0
		Sfx.loop("lapse_" .. name, level > 0)
	end
	if level > 0 then
		local duck = 0.55 * math.clamp(1 - (os.clock() - self.hit) / 0.4, 0, 1)
		Sfx.loopLevel("lapse_" .. name, level * (1 - duck), speed or 1)
	end
end

local function upright(): boolean -- no room beside the top bar's keys and beside SKIP
	local view = workspace.CurrentCamera.ViewportSize
	return view.Y > view.X
end

local WORDS = Color3.fromRGB(255, 252, 240)
function Show:say(text: string, color: Color3?)
	local tall = upright()
	self.words.Text, self.words.TextColor3 = text, color or WORDS
	self.words.Size = UDim2.fromScale(if tall then 0.9 else 0.68, if tall then 0.17 else 0.2)
	self.scrim.Visible = text ~= ""
end

-- The curtain goes up, and the caption with it: k = 0 it is down and the words are in the middle, 1 they are at the top.
function Show:lift(k: number)
	self.curtain.BackgroundTransparency = k
	local up = if self.calm then 1 else k
	self.words.AnchorPoint, self.words.Position = Vector2.new(0.5, 0.5 * (1 - up)), UDim2.new(0.5, 0, 0.5 * (1 - up), 4 * up)
end

-- One page goes, and is heard.
function Show:tear(long: number)
	local now = os.clock()
	if now - self.paperAt >= 0.09 then -- (closer together they would only clip)
		self.paperAt = now
		local own = Config.SFX.lapse_page ~= ""
		local paper = self:sound(if own then "page" else "count", if self.worn then 0.6 else 0.8, 1 + 0.8 * self.rot)
		if paper and not own then -- (the riffle of a whole stack: one page of it)
			task.delay(long, function()
				paper:Destroy()
			end)
		end
	end
	if not self.calm then
		self:peel(long)
	end
end

-- The years: more and more pages go between two clicks, until they are a blur. Only paper: the street keeps its own pace, or it would flash.
function Show:riffle(now: number)
	local gap = 0.18 - 0.13 * math.clamp((self.rot - 0.6) / 0.18, 0, 1)
	if self.racing and self.worn and not self.calm and now - self.turnedAt >= gap then
		self:tear(0.2)
	end
end

-- The calendar: the number changes at the click, and the old page goes over the top (Show:turn). secs = until the next one.
function Show:date(unit: string, n: number, secs: number?)
	local page = self.page
	if page.Visible then
		self:tear(math.clamp((secs or 1) * 0.9, 0.2, 0.4))
	end
	page.Unit.Text, page.Number.Text, page.Visible = unit, tostring(n), true
	self.home = UDim2.new(0, 72, 1, if upright() then -150 else -32)
	page.Position = self.home
end

local RED_PAGE = C(196, 48, 54)
local function sheet(gui: Instance, name: string, z: number)
	local page = Ui.frame({ Name = name, Parent = gui, AnchorPoint = Vector2.new(0, 1), Size = UDim2.fromScale(0.15, 0.4), BackgroundColor3 = Ui.C.paper, Visible = false, ZIndex = z }, {
		Ui.corner(10), Ui.stroke(3), Ui.new("UIAspectRatioConstraint", { AspectRatio = 1.2 }), Ui.new("UISizeConstraint", { MinSize = Vector2.new(112, 94), MaxSize = Vector2.new(260, 217) }),
	})
	Ui.text({ Name = "Unit", Parent = page, Size = UDim2.fromScale(1, 0.3), BackgroundTransparency = 0, BackgroundColor3 = RED_PAGE, Text = "DAY", TextScaled = true, FontFace = Ui.F.comic, TextColor3 = Ui.C.paper, ZIndex = z }, { Ui.corner(10), Ui.pad(4, 4) })
	Ui.text({ Name = "Number", Parent = page, Position = UDim2.fromScale(0, 0.32), Size = UDim2.fromScale(1, 0.68), Text = "1", TextScaled = true, FontFace = Ui.F.comic, TextColor3 = Ui.C.ink, AutoLocalize = false, ZIndex = z })
	return page
end

-- A page on its way over the top: strips of paper, each hinged to the one above, and on each its piece of the picture. (Windows: a turned
-- frame would not cut anything off.) They hang from the page they uncover, so whatever moves that one moves them.
local STRIPS, HEAD = 7, 2 -- the first HEAD of them are the red one with the unit
local LEAVES = 5 -- in the air at once: 0.2 s each, one every 0.05 s
local function leaf(page: Instance)
	local strips = {}
	for i = 1, STRIPS do
		local paper = Ui.frame({ Name = "Fold", Parent = page, AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, ClipsDescendants = true, Visible = false })
		local print = Ui.frame({ Name = "Print", Parent = paper, AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 0 }) -- the paper itself: cut off with the number on it
		local word = if i <= HEAD
			then Ui.text({ Parent = print, Size = UDim2.fromScale(1, 0.3), Text = "", TextScaled = true, FontFace = Ui.F.comic, TextColor3 = Ui.C.paper }, { Ui.pad(4, 4) })
			else Ui.text({ Parent = print, Position = UDim2.fromScale(0, 0.32), Size = UDim2.fromScale(1, 0.68), Text = "", TextScaled = true, FontFace = Ui.F.comic, TextColor3 = Ui.C.ink, AutoLocalize = false })
		local rims = {} -- the outline: left, right, and the free edge (ink behind the paper would shine through between two strips)
		for x = 0, 1 do
			table.insert(rims, Ui.frame({ Name = "Rim", Parent = paper, AnchorPoint = Vector2.new(x, 0), Position = UDim2.fromScale(x, 0), Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = Ui.C.ink }))
		end
		if i == STRIPS then
			table.insert(rims, Ui.frame({ Name = "Rim", Parent = paper, Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = Ui.C.ink }))
		end
		strips[i] = { paper = paper, print = print, word = word, rims = rims }
	end
	return { strips = strips, born = -9, long = 1 }
end

function Show:peel(long: number)
	local page, one = self.page, table.remove(self.leaves) -- (newest first: the last one has been down the longest)
	table.insert(self.leaves, 1, one)
	one.born, one.long, self.turnedAt = os.clock(), long, os.clock()
	local size = page.AbsoluteSize
	for i, s in one.strips do
		s.print.Size = UDim2.new(1, 0, 0, size.Y)
		s.word.Text = (if i <= HEAD then page.Unit else page.Number).Text
	end
end

-- Every frame: the free edge lifts first and the rest is pulled after it, slowly and then faster, up, over the top and down behind.
function Show:turn(now: number)
	local page = self.page
	if self.calm or not page.Visible then
		return
	end
	local high, part = page.AbsoluteSize.Y, page.AbsolutePosition.Y % 1
	for order, one in self.leaves do
		local p = (now - one.born) / one.long
		local y, z = 0, 0 -- where the strip above ends: down, and towards us, in heights of the page
		for i, s in one.strips do
			s.paper.Visible = p < 1
			if p < 1 then
				local a = 1.5 * PI * math.clamp(p * 1.4 - 0.4 * (1 - i / STRIPS), 0, 1) ^ 1.7 -- 0 = hangs flat, PI = straight up
				local cos, back = math.cos(a), math.cos(a) < 0
				local y2, z2 = y + cos / STRIPS, z + math.sin(a) / STRIPS
				local near, near2 = 4 / (4 - z), 4 / (4 - z2) -- (what is closer looks bigger)
				local from, to = y * near, y2 * near2
				local top, foot = math.round(math.min(from, to) * high + part), math.round(math.max(from, to) * high + part)
				local tall = foot - top + (if i < STRIPS then 2 else 1) -- 2 under the next one: the cut eats a row, which was a line across the number
				s.paper.Position = UDim2.new(0.5, 0, 0, top - part)
				s.paper.Size = UDim2.new((near + near2) / 2, 6, 0, tall)
				s.print.Position = UDim2.new(0.5, 0, 0, math.clamp(math.round((foot - top) / 2 - high * (i - 0.5) / STRIPS), math.min(tall - high, 0), 0)) -- (never short of paper)
				if s.rims[3] then
					local far = if back then 0 else 1
					s.rims[3].AnchorPoint, s.rims[3].Position = Vector2.new(0, far), UDim2.fromScale(0, far)
				end
				s.print.BackgroundColor3 = (if back then Ui.C.paper2 elseif i <= HEAD then RED_PAGE else Ui.C.paper):Lerp(Ui.C.ink, if back then 0.1 + 0.2 * (1 + cos) else 0.3 * (1 - cos))
				s.word.Visible = not back
				local layer = if from + to < 0 then 3 else 6 + order -- over the top it passes behind the caption; below, the older page is in front
				s.paper.ZIndex, s.print.ZIndex, s.word.ZIndex = layer, layer, layer
				for _, rim in s.rims do
					rim.ZIndex = layer
				end
				y, z = y2, z2
			end
		end
	end
	-- the calendar feels it: a tug at every page, and on the last date it hits the wall and bounces
	local t = now - self.turnedAt
	local hop = if self.landed then 0.1 * math.exp(-7 * t) * math.sin(28 * t) else -0.03 * math.sin(PI * math.min(t / 0.14, 1))
	page.Position = self.home + UDim2.fromOffset(0, math.round(hop * page.AbsoluteSize.Y))
end

----------------------------------------------------------------------------------------------------
-- THE haircut: all of it comes off in one piece, sails over and lands on the hairdresser.

function Show:snip()
	self:sound("snip", 1)
	local one = crew[VICTIM]
	local hair = one and one.job and one:hair()
	if not hair then
		return
	end
	local size, color = hair.part.Size, one.look.hair
	local wig = hair.part:Clone()
	wig.Name, wig.Parent = "Wig", self.folder
	self.wig = { part = wig, from = hair.part.CFrame, born = os.clock() }
	one:grow(0)
	for x = -1, 1, 2 do -- what is left of it
		one:wear(part(self.folder, "Tuft", V(1, 1, 1) * size.X * 0.42, CFrame.new(), color, "SmoothPlastic", "Ball"), hair.at * CFrame.new(x * size.X * 0.43, -size.Y * 0.08, size.Z * 0.1))
	end
end

function Show:fly()
	local wig, on = self.wig, crew[HAIRDRESSER] and crew[HAIRDRESSER]:hair()
	if not wig or not on then
		return
	end
	local k = math.min((os.clock() - wig.born) / 0.42, 1)
	wig.part.CFrame = wig.from:Lerp(on.part.CFrame, k) * CFrame.new(0, math.sin(k * PI) * 1.8 + 0.3 * k, 0) * CFrame.Angles(0, 2 * PI * k, 0)
	if k == 1 then
		wig.part.Size *= 1.12
		crew[HAIRDRESSER]:wear(wig.part, on.at * CFrame.new(0, 0.3, 0))
		self.wig = nil
	end
end

----------------------------------------------------------------------------------------------------
-- The shots. long = seconds; inside = in the salon; eye = { from, at, to, at } of the camera; hour, dim = the light; text = the caption
-- (nil = the last one stays); cat = { where, yaw, size }; cast(n) = the job of puppet n; set = once, at the cut; cues = { { when, sound,
-- volume, pitch } or { when, what to do } }, all of them, in order; step = every frame.

local ALL = {} -- in its best days nothing was broken
for _, r in Repairs.LIST do
	ALL[r.id] = true
end
local NAILED = { V(-5, 4.2, -47), V(0.5, 9.2, -21.6), V(-5, 4.2, -47), V(0.5, 9.2, -21.6) }
local ROOM = { V(-14, 12, -17.5), V(2, 4.2, 1), V(-13.2, 11.6, -16.7), V(1.8, 4.2, 1) }
local OUTSIDE, INDOORS = { CAT, 0.35, 2.2 }, { SEAT, 0.35, 2.2 }
local RED = C(255, 104, 92)
local ROUND = { V(5.6, 0, 2.2), V(-5.6, 0, 2.6), V(8.2, 0, 3.6), V(-8.2, 0, 3.8) }
local LAST = 3.3 -- seconds of the last shot

local function chairOf(n: number): number -- whose haircut puppet n is part of, seen from the door
	return if n <= HAIRDRESSER then 1 else 3
end

local SHOTS = {
	{ -- the line outside
		long = 1.3, hour = 10, eye = { V(-2.5, 4.4, -41), V(0.5, 8.4, -21.6), NAILED[1], NAILED[2] }, cat = OUTSIDE,
		text = "This used to be one of the busiest salons of the century.",
		set = function(self)
			self:flip(1)
			self.on.swing(1, true)
			self.busy = 0.45
			Music.rush(1, 0.7)
		end,
		cast = function(n, who)
			if n == 1 then
				return stand(MARK, 0.45)
			elseif n == 4 then -- and in goes the next one
				return walk({ V(-4.2, 0, -25), V(-1.2, 0, -24.4), V(0, 0, -21.4), V(0, 0, -16) }, 0, 1.45, who) -- (from between the others, the cat and the bush)
			end
			local at = QUEUE[n]
			return at and stand(at, math.sign(at.X) * (0.8 + n % 3 * 0.25), { up = n % 3 == 0, face = if n % 5 == 0 then "annoyed" else nil }) or nil
		end,
		cues = { { 0, "bell" }, { 0.5, "jingle", 0.5 } },
	},
	{ -- every chair is taken
		long = 1.5, inside = true, hour = 13, eye = ROOM,
		set = function(self)
			self.busy = 0.85
		end,
		cast = function(n, who)
			local bay = Config.CHAIRS[chairOf(n)]
			if n == VICTIM or n == VICTIM + 2 then
				return { seat = bay }
			elseif n == HAIRDRESSER or n == HAIRDRESSER + 2 then
				return stand(V(bay.X, 0, 2.7), 0, { work = true })
			elseif n >= 10 then
				return walk({ V(0, 0, -19), V(2, 0, -15.5), V(5.2, 0, -11.5), V(6.6, 0, -4) }, (n - 10) * 0.6, 2.2, who)
			end
			local at = WAITING[math.max(1, n - 4)]
			return stand(at, yawTo(at, V(-13, 0, -18)) + (n % 3 - 1) * 0.5)
		end,
		cues = { { 0.05, "scissors", 0.8 }, { 0.3, "register", 0.7 }, { 0.6, "scissors", 0.8, 1.12 }, { 0.75, function(self)
			self.cheer = true
			self:sound("happy", 0.8)
		end } },
	},
	{ -- the haircut
		long = 1.7, inside = true, hour = 15, fov = 50, eye = { V(-2.6, 7.2, -8.6), V(0, 7.3, 0.8), V(-2, 7.2, -7.6), V(0, 7.5, 1) }, text = "Then came THE haircut.",
		set = function(self)
			self.cheer, self.busy = false, 0.4
		end,
		cast = function(n)
			if n == VICTIM then
				return { seat = Config.CHAIRS[1], face = "happy" }
			elseif n == HAIRDRESSER then
				return stand(V(0, 0, 2.7), 0, { work = true, face = "happy" })
			end
			local at = ROUND[n - HAIRDRESSER]
			return at and stand(at, yawTo(at, V(0, 0, -5)), { face = "idle" }) or nil
		end,
		cues = { { 0.05, "scissors", 0.9 }, { 0.3, "scissors", 0.9, 1.15 }, { 0.55, Show.snip }, { 0.97, function(self)
			self.shock, self.busy = true, 0 -- the music stops, too
			Music.rush(1, 0)
			self:sound("scratch", 0.85)
			self:sound("boing", 0.7)
		end }, { 1.25, "gasp", 0.9 } },
		step = Show.fly,
	},
	{ -- everybody out
		long = 0.75, inside = true, hour = 15, eye = ROOM,
		cast = function(n)
			if n == 1 then
				return nil
			end
			local side, row = n % 2 * 2 - 1, n // 2 - 1 -- down the aisles on both sides of the counter (right to the back: the way out is full until the cut)
			local at = V(side * (6 + row % 2 * 1.2), 0, -9 + row * 2)
			return walk({ at, V(side * 5.5, 0, -11.5), V(side, 0, -17), V(side, 0, -22) }, 0, ((at - V(0, 0, -22)).Magnitude + 2) / 17, "angry", { up = true })
		end,
		cues = { { 0, "stampede", 0.9 }, { 0.05, "squeaky_scream", 0.5 }, { 0.4, "gruff_scream", 0.4 } },
	},
	{ -- and gone: from here on the camera does not move until the years are over
		long = 1.5, hour = 14.5, eye = NAILED, cat = OUTSIDE,
		set = function()
			World.pretend({})
		end,
		cast = function(n)
			if n == 1 then
				return stand(MARK, 0.45)
			end
			local side = if n % 2 == 0 then -1 else 1
			local way = if side < 0 then { V(-6.6, 0, -25), V(-26, 0, -25.4) } else { V(2.4, 0, -25.2), V(6, 0, -28.2), V(26, 0, -28.2) }
			local behind = (n // 2 - 1) * 2 + n % 2 -- two lanes through the door, the one between two of the other
			return walk({ V(side, 0, -19 + behind), V(side, 0, -23), table.unpack(way) }, 0, 1.45 * (1 + behind / 30), "angry", { up = true })
		end,
		cues = { { 0.3, "bubbly_scream", 0.4 }, { 0.85, function(self)
			self.on.swing(0, true)
			self:lamps(false)
			self.shaken = os.clock()
			self:sound("slam", 1)
		end }, { 1.05, function(self)
			self:sound("closed", 0.9)
			self:say("It closed.", RED)
		end } },
		step = function(self, u: number)
			self:flip(1 - smooth(1.02, 1.2, u))
		end,
	},
	{ -- the years: one whole day, then exposure after exposure
		long = Lapse.secs(), hour = 14.5, eye = NAILED, cat = OUTSIDE,
		set = function(self)
			self.shock, self.racing, self.clicks, self.nextClick = false, true, 0, Lapse.DAY
			self.crowd = Lapse.crowd(#crew - 1, 11) -- (whoever is ready by now)
			self:flip(0)
			self:expose(Lapse.FIRST)
			self:sound("tick", 0.7, 0.9)
			self:sound(Lapse.FIRST.sound, 0.5)
			self:sound("rise", 0.7)
		end,
		step = function(self, u: number)
			if self.clicks == 0 then
				local hour = 14.5 + 16.5 * math.min(u / Lapse.DAY, 1)
				if self.hour < 24 and hour >= 24 then
					self:date("DAY", 2)
					self:sound("tick", 0.7, 0.84)
				end
				self.hour = hour
			end
			while u >= self.nextClick and self.roll[self.clicks + 1] do
				self.clicks += 1
				self.hour = 13
				self.nextClick += self.roll[self.clicks].secs
				self:click(self.roll[self.clicks])
			end
			self:riffle(os.clock())
			self.fx:night(self.hour)
		end,
	},
	{ -- a room with a cat
		long = 1.35, inside = true, hour = 17.4, dim = 0.35, fov = 50, eye = { V(-7.5, 9, -13), V(0, 3.4, 0), V(-5.4, 7.8, -9.8), V(0, 3, 0) }, cat = INDOORS, text = "Only the cat stayed.",
		cues = { { 0, "alone", 0.9 }, { 0.3, "jingle", 0.45, 0.85 }, { 0.65, "meow", 0.8 } },
	},
	{ -- sold
		long = 1.2, hour = 9, fov = 40, eye = { V(-3, 8.6, -34), V(0, 11.4, -22.6), V(-2.4, 9.2, -32), V(0, 11.5, -22.6) }, cat = OUTSIDE, text = "So I bought it.",
		cues = { { 0.3, function(self)
			self.soldAt = os.clock()
			self:sound("sold", 1)
		end }, { 0.55, "register", 0.8 } },
		step = function(self)
			if self.soldAt then
				self.sold.Visible = true
				self.sold.Size = UDim2.fromScale(0.86, 0.8):Lerp(UDim2.fromScale(1.7, 1.6), 1 - smooth(0, 0.12, os.clock() - self.soldAt))
			end
		end,
	},
	{ -- light, planks, rubble, cat (nobody there: it is you)
		long = 2.4, inside = true, hour = 9, dim = 0.7, eye = ROOM, cat = INDOORS, text = "I'm fixing it up myself, one customer at a time.",
		set = function(self)
			self:workshop()
		end,
		cues = { { 0.15, "switch", 0.9 }, { 0.72, function(self)
			self:knock(1)
		end }, { 1.04, function(self)
			self:knock(2)
		end }, { 1.72, function(self)
			self.worn = false
			self:sound("jingle", 0.8, 1.1)
		end }, { 2, "meow", 0.6, 1.2 } },
		step = function(self, u: number)
			local lit = u > 0.52 or not self.calm and (u > 0.2 and u < 0.26 or u > 0.36 and u < 0.42)
			self.dim = if lit then 0 else 0.7
			self:strike(u)
			self:tidy(u)
			self.hop = if self.calm or self.worn then 0 else math.abs(math.sin((u - 1.72) * 8)) * 0.8
		end,
	},
	{ -- open again. The real street in its real light, and already the flight of client/Intro
		long = LAST, cat = { V(6.6, 0, -25), 0.35, 2.2 },
		set = function(self)
			self:reopen()
		end,
		cast = function(n)
			return if n == 1 then walk({ V(-18, 0, -25.8), V(-1.6, 0, -25.2), V(0, 0, -21.4), V(0, 0, -16) }, 0.35, 2.85, "chill", { face = "happy" }) else nil
		end,
		cues = { { 0, "morning", 0.6 }, { 0.35, "flip", 1 }, { LAST - 2.7, function(self) -- (so the real one is past the door as well when the film ends)
			self.on.begin()
		end }, { 0.85, function(self)
			self:lamps(true)
			self:sound("banner", 0.9)
			Music.rush()
		end }, { 1.1, function(self)
			self:sound("party", 0.9)
			self:sound("tada", 0.8)
			if not self.calm then
				self:burst(({ high = 34, mid = 22, low = 12 })[Quality.tier], V(0, 13.6, -23), V(6, 0.6, 0.3), V(0.42, 0.42, 0.05), SHIRTS, "SmoothPlastic", V(5, 7, 4))
			end
		end }, { 1.7, function(self)
			self.on.swing(1, false)
			self:sound("bell", 0.8)
		end }, { 2.3, "jingle", 0.5 } },
		step = function(self, u: number)
			local k = (u - 0.35) / 0.5
			self:flip(if k < 1 then smooth(0, 1, k) else 1 + 0.06 * math.sin((k - 1) * 12) * math.exp((1 - k) * 4)) -- over, and it swings
			local down = smooth(0.82, 1.05, u)
			self.banner.Size = V(16, 0.05 + 2.3 * down, 0.12)
			self.banner.CFrame = CFrame.new(0, 15.9 - (0.05 + 2.3 * down) / 2, -22.2)
			self.banner.Parent = if down > 0 then self.folder else nil
		end,
	},
}

----------------------------------------------------------------------------------------------------
-- The show

-- One click of the shutter in the race.
function Show:click(s)
	self.worn = s.unit == "YEAR"
	self:expose(s)
	self:say(if self.worn then "It closed. For years." else "", RED)
	if s.sound == "halt" then -- time stops, and all of its noise: what is left of this shot is silence
		self.racing = false
		self:mute()
		self:sound(if Config.SFX.lapse_halt ~= "" then "halt" else "drop", 0.9, if Config.SFX.lapse_halt ~= "" then 1 else 0.8) -- (a thud either way: the calendar lands with it)
		self.landed = true
		return
	end
	self:sound("tick", 0.55 + 0.3 * s.age, 1 + 0.5 * s.age)
	self:sound(s.sound, if s.sound == "hammer" then 0.5 else 0.75)
	if s.key then
		self:sound("snap", 0.7)
	end
end

local EYE = CFrame.lookAt(ROOM[1], ROOM[2])
-- Behind the camera's nose: two planks across the way in, a hammer, rubble.
function Show:workshop()
	local wood, folder = C(172, 126, 78), self.folder
	self.season, self.rot = "summer", 0.4 -- (it looks up)
	self.planks = {
		part(folder, "Plank", V(11, 1.3, 0.25), EYE * CFrame.new(-0.4, 0.9, -5) * CFrame.Angles(0, 0, 0.22), wood, "WoodPlanks"),
		part(folder, "Plank", V(11, 1.3, 0.25), EYE * CFrame.new(0.4, -1, -4.8) * CFrame.Angles(0, 0, -0.16), wood, "WoodPlanks"),
	}
	self.hammer = { part(folder, "Hammer", V(0.26, 6, 0.26), CFrame.new(), C(196, 142, 84), "Wood"), part(folder, "Hammer", V(0.55, 0.6, 1.5), CFrame.new(), C(96, 104, 116), "Metal") }
	self.rubble, self.dust = {}, {}
	for i = 1, 9 do
		local at = CFrame.new(7 - i * 1.3, 0.25, -13 + i % 4 * 0.8) * CFrame.Angles(0, i, 0)
		self.rubble[i] = part(folder, "Rubble", V(0.9, 0.5, 0.7) * (0.6 + i % 3 * 0.3), at, if i % 2 == 0 then C(214, 190, 132) else C(150, 146, 142), "Plaster")
		self.dust[i] = part(folder, "Dust", V(1, 1, 1), CFrame.new(0, -60, 0), C(226, 214, 190), "SmoothPlastic", "Ball")
	end
end

function Show:knock(i: number)
	local p = self.planks[i]
	self:toss(p, p.CFrame.Position, V(2 - i * 1.2, 2, 0), V(-2, 1, 3 - i * 2))
	self.shaken = os.clock()
	self:sound("smash", 0.65, 0.95 + i * 0.08)
end

-- The hammer comes up from below, hits one plank, then the lower one, and goes down again.
function Show:strike(u: number)
	local up = smooth(0, 0.2, math.min(math.abs(u - 0.72), math.abs(u - 1.04))) -- how far it is lifted: down at both knocks
	local y = -1.4 - 2.2 * smooth(0.78, 1, u) - 7 * (1 - smooth(0.42, 0.62, u) + smooth(1.12, 1.35, u))
	local grip = EYE * CFrame.new(1.5, y, -3.7) * CFrame.Angles(0.5 * up - 0.35, 0, 0.25)
	self.hammer[1].CFrame, self.hammer[2].CFrame = grip * CFrame.new(0, -0.2, 0), grip * CFrame.new(0, 2.8, -0.2) -- (its handle goes on below the picture)
end

-- The rubble goes with the knocks, half of it at each: a ball of dust swells over every piece, and when it shrinks the piece is gone.
function Show:tidy(u: number)
	for i, ball in self.dust do
		local k = (u - (if i % 2 == 1 then 0.72 else 1.04) - i * 0.03) / 0.4
		local size, at = 2.2 * math.sin(PI * math.clamp(k, 0, 1)), self.rubble[i].Position
		ball.Size = V(1, 1, 1) * math.max(size, 0.05)
		ball.CFrame = CFrame.new(at.X, if k > 0 and k < 1 then 0.3 + 0.8 * k else -60, at.Z)
		self.rubble[i].Transparency = if k < 0.5 then 0 else 1
	end
end

-- The last shot: from here on the room, the front and the light are the player's own, as they really are.
function Show:reopen()
	self.real = true
	World.pretend(nil)
	self.wreck:Destroy()
	self.fx:expose("summer", 0, true)
	self.sun.Parent, self.moon.Parent = nil, nil
	for _, list in { self.planks, self.hammer, self.rubble, self.dust } do
		for _, p in list or {} do
			p:Destroy()
		end
	end
	table.clear(self.loose)
	self:take(self.on.build(nil))
	local sale = self.street:FindFirstChild("banner") -- (it hangs right behind the sign: two texts in one)
	if sale then
		sale.Parent = nil
	end
	self:lamps(false)
	self.on.swing(0, true)
	self.crooked, self.sold.Visible = false, false
	self.chains[2].Parent = self.folder
	self:say("") -- (nothing in front of the sign)
end

-- on = { gui, caption = the ScreenGui of the words, clear of the top bar, begin = () -> () the first in line gets up, build = (fixed, nil = as it is) -> the street's folder, swing = (target, at once) -> () }
function Montage.start(on): any
	local color = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	local folder, attic, wreck = Instance.new("Folder"), Instance.new("Folder"), Instance.new("Folder")
	local self = setmetatable({
		on = on, folder = folder, attic = attic, wreck = wreck, start = os.clock(), from = 0, i = 0, calm = GuiService.ReducedMotionEnabled, rng = Random.new(3),
		hour = 12, dim = 0, season = "summer", rot = 0, bright = 1, worn = false, busy = 0, hit = -9, shaken = -9, turnedAt = -9, paperAt = -9,
		roll = Lapse.roll(GuiService.ReducedMotionEnabled),
		loose = {}, heard = {}, beds = {}, sizes = {}, hidden = {}, tint = color,
		base = { ambient = Lighting.Ambient, outdoor = Lighting.OutdoorAmbient, tint = if color then color.TintColor else Color3.new(1, 1, 1), saturation = if color then color.Saturation else 0 },
	}, Show)
	folder.Name, wreck.Parent = "Montage", folder
	self.sun = part(folder, "Sun", V(12, 12, 12), CFrame.new(0, -60, 40), C(255, 214, 92), "Neon", "Ball")
	self.moon = part(folder, "Moon", V(9, 9, 9), CFrame.new(0, -60, 40), C(226, 234, 255), "Neon", "Ball")
	self.fx = LapseFx.new(folder, attic)
	self.board = part(folder, "Sign", V(5.6, 2, 0.16), CFrame.new(SIGN), C(255, 252, 240), "SmoothPlastic")
	local closed = face(self.board, "Front", "CLOSED", C(214, 52, 52), 0)
	face(self.board, "Back", "OPEN", C(46, 140, 70), 180) -- (it comes round upside down)
	self.sold = Ui.text({ Name = "Sold", Parent = closed.Parent, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.86, 0.8), Rotation = -9, Text = "SOLD",
		TextScaled = true, FontFace = Ui.F.comic, TextColor3 = C(255, 252, 240), BackgroundTransparency = 0, BackgroundColor3 = C(196, 36, 44), ZIndex = 2 }, { Ui.stroke(5, C(120, 16, 24)) })
	self.chains = {}
	for i, x in { -2.4, 2.4 } do
		self.chains[i] = part(folder, "Chain", V(0.12, 1.9, 0.12), CFrame.new(SIGN + V(x, 1.9, 0.1)), C(96, 100, 110), "Metal")
	end
	self.banner = part(attic, "Banner", V(16, 2.35, 0.12), CFrame.new(0, -60, 0), C(214, 52, 62), "Fabric")
	face(self.banner, "Front", "GRAND REOPENING", C(255, 236, 150), 0)
	local gui = on.gui
	self.curtain = Ui.frame({ Name = "Curtain", Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.C.ink, ZIndex = 1 })
	self.scrim = Ui.frame({ Name = "Scrim", Parent = gui, Size = UDim2.new(1, 0, 0.34, 48), BackgroundColor3 = Ui.C.ink, Visible = false, ZIndex = 2 },
		{ Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.3, 1) }) })
	self.words = Ui.text({ Name = "Words", Parent = on.caption, Text = "", TextScaled = true, TextWrapped = true, FontFace = Ui.F.comic, TextColor3 = WORDS, ZIndex = 4 },
		{ Ui.outline(3), Ui.new("UITextSizeConstraint", { MinTextSize = 18, MaxTextSize = 68 }) })
	self.page, self.leaves = sheet(gui, "Calendar", 6), {}
	for i = 1, LEAVES do
		self.leaves[i] = leaf(self.page)
	end
	World.pretend(ALL)
	local street = on.build({ bulb = true })
	for _, p in street:GetChildren() do -- everything that is wrong with the front comes later, piece by piece
		if p:IsA("BasePart") and p.Name ~= "Street" and p.Name ~= "Leaf" and p.Name ~= "paving" then
			p.Parent = attic
		end
	end
	self:take(street)
	Sfx.hush(true)
	folder.Parent = workspace
	live = self
	return self
end

-- Real customers wait outside the frame until it is over: they come on a day after this story.
function Show:clear()
	for _, m in workspace:GetChildren() do
		if string.match(m.Name, "^Customer%d+$") then
			m.Parent = nil
			table.insert(self.hidden, m)
		end
	end
end

-- The next shot goes up.
function Show:cut(shot)
	self.shot, self.nextCue, self.hop = shot, 1, 0
	self.hour, self.dim = shot.hour or self.hour, shot.dim or 0
	self.page.Visible = false
	if shot.text then
		self:say(shot.text)
	end
	for n in crew do
		self:cast(n)
	end
	if shot.set then
		shot.set(self)
	end
	self.perch = shot.cat
	self.from = os.clock() -- (what the set cost does not count)
end

-- Everything that is due u seconds into the shot.
function Show:cue(u: number)
	local cues = self.shot.cues or {}
	while cues[self.nextCue] and u >= cues[self.nextCue][1] do
		local c = cues[self.nextCue]
		self.nextCue += 1
		if type(c[2]) == "string" then
			self:sound(c[2], c[3], c[4])
		else
			c[2](self)
		end
	end
end

-- One frame, after the camera's own. False when it is over.
function Show:frame(camera: Camera, dt: number): boolean
	local shot = self.shot
	if not shot and not ready and #crew < math.min(LINE, CAST[Quality.tier].crew) and os.clock() - self.start < PATIENCE and not self.tapped then
		Quality.hurry(true)
		self:say(SHOTS[1].text) -- the curtain is down and the caption on it: the film opens on a full line
		self:lift(0)
		return true
	elseif not shot or os.clock() - self.from >= shot.long then
		Quality.hurry(false)
		if shot then
			self:cue(math.huge)
		end
		self.i += 1
		shot = SHOTS[self.i]
		if not shot then
			return false
		end
		self:cut(shot)
	end
	self:clear()
	local now = os.clock()
	local u = now - self.from
	self:cue(u)
	if shot.step then
		shot.step(self, u)
	end
	for n, one in crew do
		if one.job then
			self:play(n, one, u, dt)
		end
	end
	if not self.real then
		self:light(self.hour, self.dim)
	end
	self:sit()
	self:falling()
	self.fx:frame(dt, if self.racing and not self.calm then 24 else 1)
	local race = if self.racing then 0.3 + 0.7 * math.min(u / 6, 1) else 0
	self:bed("bustle", self.busy)
	self:bed("day", 0.4 * self.bright * math.sign(race), 1 + 0.35 * race)
	self:bed("night", 0.45 * (1 - self.bright) * math.sign(race))
	self:bed("count", 0.4 * race, 0.7 + race)
	self:turn(now)
	self:lift(if self.i > 1 or self.tapped then 1 else smooth(0.15, 0.4, u)) -- (the crowd needs a few frames to load)
	-- the camera
	local view = camera.ViewportSize
	local wide = math.max(1, 1.2 * view.Y / view.X) -- an upright screen still sees both sides of the door
	if shot.eye then
		local e, k = shot.eye, if self.calm then 1 else smooth(0, 1, u / shot.long)
		local shake = if self.calm then 0 else math.max(0, 0.25 - (now - self.shaken)) * math.sin(now * 70)
		camera.CFrame = CFrame.lookAt(e[1]:Lerp(e[3], k), e[2]:Lerp(e[4], k)) * CFrame.new(shake, shake * 0.7, 0)
		camera.FieldOfView = shot.fov or 55
	else
		camera.CFrame, camera.FieldOfView = Street.flight(Montage.FLOWN - shot.long + u, camera.CFrame, camera.FieldOfView)
		wide += (1 - wide) * smooth(shot.long - 1, shot.long, u)
	end
	camera.FieldOfView = math.min(100, math.deg(2 * math.atan(math.tan(math.rad(camera.FieldOfView) / 2) * wide)))
	return true
end

-- Everything as it was, whenever it ends; cut = in the middle: nothing may go on sounding. (client/Intro puts the street and the screen back.)
function Show:destroy(cut: boolean?)
	live = nil
	Quality.hurry(false)
	for name in self.beds do
		self:bed(name, 0)
	end
	if cut then
		self:mute()
	end
	Sfx.hush(false)
	Music.rush()
	if not self.real then
		World.pretend(nil)
	end
	Montage.dismiss()
	self.folder:Destroy()
	self.attic:Destroy()
	for _, m in self.hidden do
		pcall(function() -- (one whose customer has left meanwhile is destroyed and stays out)
			m.Parent = workspace
		end)
	end
end

return Montage
