-- Upgrade: what this player just bought for the salon changes before their eyes (shared/Morph has the timing). Everything on screen goes,
-- the camera flies there, the old thing turns white and is squashed, the new one springs up, the camera flies back. Any press skips it.
-- It works on whatever parts and models stand there. Only the buyer gets it: for partners and watchers World's own dust and sparkle do.
-- Looks of the salon come through Upgrade.look and are applied in the order they came, so one bought during a show has its own after it.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Morph = require(Shared:WaitForChild("Morph"))
local Repairs = require(Shared:WaitForChild("Repairs"))
local Fx = require(script.Parent:WaitForChild("Fx"))
local Input = require(script.Parent:WaitForChild("Input"))
local Intro = require(script.Parent:WaitForChild("Intro"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local ToolDefs = require(script.Parent:WaitForChild("ToolDefs"))
local Tools = require(script.Parent:WaitForChild("Tools"))

local Upgrade = {}

local SCAN = 0.1 -- s between looks at what is there: modelled pieces arrive a moment after the parts they stand in for

-- chair() -> the chair this player is at; free() -> nobody is being served, the screen is ours; stage(on) = hands off, or back again;
-- apply(look, instant) = make the salon look like that, now.
local hooks: any = nil
local queue = {} -- { look, id = what this player bought with it | nil }
local now: any = nil -- the show that is on
local mine: { [string]: string } = {} -- [id] = "asked" | "shown": what this player is buying
local lastSpot: CFrame? = nil -- where the camera is if one show follows another

function Upgrade.init(h)
	hooks = h
end

function Upgrade.showing(): boolean
	return now ~= nil
end

----------------------------------------------------------------------------------------------------
-- What changes

-- The instances that are (or will be) the thing, and the parts of the room that may stand between it and the camera all the same.
-- nil = nothing in the salon shows it: a haircut, a cape, what is only seen from the street.
local function target(id: string, look): ({ roots: () -> { Instance }, reach: number, flatAt: number, at: Vector3?, open: (() -> { Instance })? })?
	local salon = workspace:FindFirstChild("Salon")
	local chair: number = hooks.chair()
	local function list(...): { Instance }
		local out = {}
		for i = 1, select("#", ...) do
			table.insert(out, (select(i, ...))) -- (skips nil)
		end
		return out
	end
	local function child(parent: string | Instance?, name: string): Instance?
		local p = if type(parent) == "string" then workspace:FindFirstChild(parent) else parent
		return p and p:FindFirstChild(name)
	end
	if look.tier > (salon:GetAttribute("Tier") or 0) then
		return {
			reach = 6, flatAt = Morph.ROOM_AT, at = Config.stylistCFrame(chair).Position,
			roots = function()
				local out = list(salon, workspace:FindFirstChild("SalonScenery"))
				for i in Config.CHAIRS do
					table.insert(out, child("SalonTools", "Station" .. i))
				end
				return out
			end,
			open = function()
				return list(child(salon, "Chair" .. chair), child(salon, "Station" .. chair), workspace:FindFirstChild("SalonTools"))
			end,
		}
	elseif Config.GEAR_BY_ID[id] then
		return { reach = 6, flatAt = Morph.POP, roots = function()
			local model = child(salon, "Chair" .. chair)
			return list(child(model, "Stand"), child(model, "Swivel"))
		end }
	elseif Config.DECOR_BY_ID[id] then
		return { reach = 6, flatAt = 0, roots = function()
			return list(child(child(salon, "Decor"), id), child("SalonScenery", id))
		end }
	elseif Repairs.BY_ID[id] then -- the damage: it goes, and leaves the wall clean
		return { reach = 1.5, flatAt = Morph.POP, roots = function()
			local out = {}
			for _, parent in list(child(salon, "Dressing"), child(salon, "Chair" .. chair), workspace:FindFirstChild("SalonFilth")) do
				for _, p in parent:GetChildren() do
					if p.Name == id or Repairs.PARTS[p.Name] == id then
						table.insert(out, p)
					end
				end
			end
			for name, fix in Repairs.PROPS do
				if fix == id then
					table.insert(out, child("SalonScenery", name))
				end
			end
			return out
		end }
	end
	local u = Config.UNLOCK_BY_ID[id]
	local spots, new = {}, false
	for _, name in if u then u.tools else {} do
		local tool = Config.TOOL_BY_ID[name]
		for _, t in Config.TOOLS do -- the one that lies in its place now, too
			if t.view == tool.view and t.slot == tool.slot then
				spots[t.id] = true
				local entry = Tools.entry(chair, t.id)
				new = new or (entry ~= nil and not entry.heldBy and (entry.locked or t.id ~= name))
			end
		end
	end
	if not new then
		return nil
	end
	for _, name in u.tools do
		ToolDefs.build(name):Destroy() -- its meshes are made the first time: have them ready for the pop
	end
	return { reach = 6, flatAt = Morph.POP, roots = function()
		local out = {}
		for name in spots do
			local entry = Tools.entry(chair, name)
			table.insert(out, entry and entry.model)
			table.insert(out, entry and entry.decor)
		end
		return out
	end }
end

----------------------------------------------------------------------------------------------------
-- The show

local function put(p: BasePart, rest)
	p.CFrame, p.Size = rest.cf, rest.size
	if rest.hidden then
		p.Transparency, rest.hidden = rest.hidden, nil
	end
	if rest.decal then
		rest.decal.Color3 = rest.tint
	end
end

-- Finds the parts to squash and makes everything that belongs to the thing glow. The first time it also decides which copy of it (there may
-- be one at every chair) is looked at: the nearest.
local function scan()
	local found: { [BasePart]: any } = {}
	for _, root in now.roots() do
		if not now.glow[root] then
			local h = Instance.new("Highlight")
			h.FillColor, h.OutlineTransparency, h.DepthMode = Color3.new(1, 1, 1), 1, Enum.HighlightDepthMode.Occluded
			h.FillTransparency = 1
			h.Adornee, h.Parent = root, now.folder
			now.glow[root] = h
		end
		local all = root:GetDescendants()
		table.insert(all, root)
		for _, p in all do
			if p:IsA("BasePart") and p.LocalTransparencyModifier < 1 then
				local decal = p:FindFirstChildOfClass("Decal") -- (a stain is a picture on an unseen part)
				local rest = now.rest[p] or { cf = p.CFrame, size = p.Size, decal = decal, tint = decal and decal.Color3 }
				if (p.Transparency < 1 or rest.hidden or decal) and rest.size.Magnitude < 12 and rest.cf.Position.Y > 0 then -- not walls and floor
					found[p] = rest
				end
			end
		end
	end
	if not now.at then
		local best = math.huge
		for _, rest in found do
			local d = (rest.cf.Position - (now.focus or now.eye)).Magnitude
			if d < best then
				best, now.at = d, rest.cf.Position
			end
		end
	end
	for p, rest in found do
		local off = rest.cf.Position - now.at
		if Vector3.new(off.X, 0, off.Z).Magnitude > now.reach then
			found[p] = nil
		end
	end
	for p, rest in now.rest do
		if not found[p] then
			put(p, rest) -- a model took its place
		end
	end
	now.rest = found
end

-- The box round what is squashed: the middle of its floor, its middle, half its diagonal.
local function bounds(): (Vector3, Vector3, number)
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, r in now.rest do
		local x, y, z = r.cf.RightVector * r.size.X, r.cf.UpVector * r.size.Y, r.cf.LookVector * r.size.Z
		local half = Vector3.new(math.abs(x.X) + math.abs(y.X) + math.abs(z.X), math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y), math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)) * 0.5
		lo, hi = lo:Min(r.cf.Position - half), hi:Max(r.cf.Position + half)
	end
	local mid = (lo + hi) * 0.5
	return Vector3.new(mid.X, lo.Y, mid.Z), mid, (hi - lo).Magnitude / 2
end

local function swap()
	now.swapped = true
	hooks.apply(now.look, true)
end

local function finish()
	local was = now
	now = nil
	for p, rest in was.rest do
		put(p, rest)
	end
	was.folder:Destroy()
	if not was.swapped then
		hooks.apply(was.look, true)
	end
	if was.gui then
		Intro.unstage(was)
		Input.setEnabled(true, "upgrade")
		hooks.stage(false)
	end
end

-- Starts the show for one look of the queue. False = there is nothing to see: nothing has changed yet.
local function begin(job): boolean
	local thing = job.id and hooks.free() and target(job.id, job.look)
	if not thing then
		return false
	end
	local folder = Instance.new("Folder")
	folder.Name = "UpgradeGlow"
	folder.Parent = workspace
	now = {
		look = job.look, roots = thing.roots, reach = thing.reach, flatAt = thing.flatAt, at = thing.at, folder = folder,
		eye = workspace.CurrentCamera.CFrame.Position, scanned = 0, rest = {}, glow = {}, calm = GuiService.ReducedMotionEnabled,
	}
	if now.flatAt == 0 then
		swap()
	end
	-- The nearest hair pile is under the tool counter. Prefer the open aisle
	-- behind the chair, falling back to the nearest prop if the decals didn't load.
	if job.id == "sweep" then
		now.focus = Config.CHAIRS[hooks.chair()].Position + Vector3.new(0, 0, 4.6)
	end
	scan()
	if next(now.rest) == nil then
		local done = now.swapped
		folder:Destroy()
		now = nil
		return done == true
	end
	local mid, radius
	now.base, mid, radius = bounds()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if thing.open then thing.open() else now.roots()
	now.mid, now.radius = mid, radius
	now.spot = CFrame.lookAt(Morph.spot(mid, radius, now.eye, function(from, to)
		return workspace:Raycast(from, (to - from) * 1.12, params) == nil -- (with room behind the camera)
	end), mid)
	now.from, lastSpot = lastSpot, nil
	if mine[job.id] then
		mine[job.id] = "shown"
	end
	Intro.stage(now)
	Input.setEnabled(false, "upgrade")
	hooks.stage(true)
	now.start = os.clock()
	return true
end

local function another(): boolean -- something else this player bought is waiting: the camera goes straight there
	for _, job in queue do
		if job.id then
			return true
		end
	end
	return false
end

local function frame()
	local t = os.clock() - now.start
	if now.skip or t >= Morph.LAST then
		lastSpot = if not now.skip and another() then now.spot else nil
		finish()
		return
	end
	if t >= Morph.START and not now.started then
		now.started = true
		for p, rest in now.rest do
			if rest.hidden then
				put(p, rest)
			end
		end
		Sfx.play("whoosh", now.mid, 0.8, 1.35)
	end
	local swapping = not now.swapped and t >= now.flatAt
	if swapping then
		swap()
	end
	if swapping or (now.started or now.flatAt == 0) and t - now.scanned >= SCAN then
		now.scanned = t
		scan()
		if now.started and t < Morph.POP then
			Fx.burst("sparkle", now.mid + Random.new():NextUnitVector() * (now.radius * 0.6), 2)
		end
	end
	local h, w, white = Morph.shape(t, now.flatAt, now.calm)
	for p, rest in now.rest do
		-- Decor must exist to locate it. Conceal it (including late mesh replacements) until the camera settles.
		if not now.started and now.flatAt == 0 and not rest.hidden then
			rest.hidden, p.Transparency = p.Transparency, 1
		end
		p.CFrame, p.Size = Morph.squash(rest.cf, rest.size, now.base, h, w)
		if rest.decal then
			local k = 1 + white * 30 -- a picture's colour only multiplies it
			rest.decal.Color3 = Color3.new(rest.tint.R * k, rest.tint.G * k, rest.tint.B * k)
		end
	end
	for _, glow in now.glow do
		glow.FillTransparency = 1 - white
	end
	if t >= Morph.POP and not now.popped then
		now.popped = true
		Fx.burst("upgrade", now.mid)
		Sfx.play("ding", now.mid, 0.9, 1.2)
	end
	-- CameraRig has just put the camera where the player stands: the way back always ends there
	local camera = workspace.CurrentCamera
	local out = if another() then 1 else math.clamp((Morph.LAST - t) / Morph.FLY, 0, 1)
	local e = math.min(math.clamp(t / Morph.FLY, 0, 1), out)
	e = if now.calm then 1 else e * e * (3 - 2 * e)
	local from = if now.from and t < Morph.FLY then now.from else camera.CFrame
	local over = math.min(4, (now.spot.Position - from.Position).Magnitude * 0.15) * math.sin(e * math.pi) -- over the partitions
	camera.CFrame = from:Lerp(now.spot, e) + Vector3.new(0, over, 0)
	camera.FieldOfView += (70 - camera.FieldOfView) * e
end

local function step()
	local ok, err = pcall(frame)
	if not ok then -- never leave the screen without its keys
		warn("[Upgrade]", err)
		if now then
			finish()
		end
	end
end

-- Every frame, after CameraRig.update.
function Upgrade.update()
	if now then
		step()
	end
	if now or #queue == 0 then
		return
	end
	repeat -- in the frame the last one ended: the screen must not come back for a blink
		local job = table.remove(queue, 1)
		local ok, shown = pcall(begin, job)
		if not ok then
			warn("[Upgrade]", shown)
			if now then
				finish()
			else
				hooks.apply(job.look, true)
			end
		elseif not shown then
			hooks.apply(job.look)
		end
	until now or #queue == 0
	if now then
		step()
	end
end

-- The day opens, or another salon comes on screen: whatever is still to be shown is simply there.
function Upgrade.stop()
	if now then
		now.skip = true
		finish()
	end
	local last = queue[#queue]
	table.clear(queue)
	lastSpot = nil
	if last then
		hooks.apply(last.look, true)
	end
end

----------------------------------------------------------------------------------------------------
-- What the salon looks like from now on. before = the look that came before this one.
function Upgrade.look(look, before)
	local id = nil
	for bought in mine do
		id = if Morph.gained(bought, before, look) then bought else id
	end
	if id or now or #queue > 0 then
		table.insert(queue, { look = look, id = id })
		if id and mine[id] == "theirs" then
			mine[id] = nil -- nobody here waits to hear how it went
		end
	else
		hooks.apply(look)
	end
end

-- Somebody else in this salon is buying `id` (Shop "bought", ahead of the new look): the same show here.
function Upgrade.partner(id: string)
	mine[id] = "theirs"
end

-- Around the request that buys `id`: ask before it; done after it, which waits until the screen is back and says whether there was a show.
function Upgrade.ask(id: string)
	mine[id] = "asked"
end

function Upgrade.done(id: string): boolean
	while now or #queue > 0 do
		task.wait()
	end
	local shown = mine[id] == "shown"
	mine[id] = nil
	return shown
end

return Upgrade
