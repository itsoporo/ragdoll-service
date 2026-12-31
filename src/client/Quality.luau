-- Quality: runtime tier ("high" / "mid" / "low") that scales only our own costs: spring substeps, off-screen
-- customers and remote hands, hair density, soft-body lattice, work-light shadows, small decor lights, room
-- particles, bloom. design/research/mobile-perf.md s3.
-- Never keyed off UserGameSettings.SavedQualityLevel (it fights the engine's own scaling).
-- Start: Touch = mid, else high. Then adapt to measured frame time; a failed editable create caps it at low.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))

local Quality = {}

-- maxSteps: spring substeps per frame. The 1/120 step itself stays: the stiff eye/lid springs (12-14 Hz,
-- zeta 1) go unstable under semi-implicit Euler above ~1/100, so low tiers run slow-mo after a hitch instead.
-- hairGrid: undercoat columns, rows on the scalp, rows hanging free; strand rings, points per ring, share of strands (Hair). One mesh
-- takes 20000 triangles, and every head on screen shares one memory budget: hairFar is for the chairs the player is not at.
-- plugs: pore plugs in the air at once, beads: pellets in the vacuum's chamber (PoreStream).
-- fx: share of a burst's particles, and how many may be in the air while they are drawn as billboards (Fx).
-- offscreen: "sim" = full rate, "slow" = 20 Hz with 2 substeps and no soft body, "frozen" = no work at all.
local KNOBS = {
	high = { maxSteps = 12, offscreen = "sim", hairGrid = { 112, 20, 3, 12, 5, 3 }, hairFar = { 112, 20, 3, 12, 5, 2.1 }, roundHead = true, fineSoft = true, plugs = 56, beads = 42, fx = { count = 1, sprites = 48 }, shadows = true, smallLights = true, particleScale = 1, bloom = true },
	mid = { maxSteps = 8, offscreen = "slow", hairGrid = { 88, 13, 3, 8, 4, 1.5 }, roundHead = false, fineSoft = false, plugs = 32, beads = 28, fx = { count = 0.7, sprites = 28 }, shadows = true, smallLights = true, particleScale = 1, bloom = true },
	low = { maxSteps = 5, offscreen = "frozen", hairGrid = { 56, 10, 2, 6, 3, 1 }, roundHead = false, fineSoft = false, plugs = 14, beads = 14, fx = { count = 0.4, sprites = 14 }, shadows = false, smallLights = false, particleScale = 0.35, bloom = false },
}
local ORDER = { "low", "mid", "high" }
local RANK = { low = 1, mid = 2, high = 3 }
local SMALL_LIGHT = 12 -- studs: decor glows below this range go dark on low (their Neon parts still read as lit)
local SHADOW_RADIUS = 14 -- a work light this close to the focused seat keeps its shadows (chairs are 20 apart)
local SLICE, HURRY = 0.004, 0.03 -- seconds of build work per frame before yieldSlice() waits a frame; HURRY: nobody sees the frames
local slice = SLICE

Quality.tier = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then "mid" else "high"
local changed = Instance.new("BindableEvent")
Quality.changed = changed.Event -- (tier) fires after the tier changes
local cap = Quality.tier -- touch never goes above mid: high holds two customers at once, which its memory may not fit. Low for good when an editable create fails
local override: string? = nil

function Quality.get(name: string): any
	return KNOBS[Quality.tier][name]
end

-- The chair the local camera is on; everything else is off-screen (chairs are 20 studs apart).
function Quality.isFocus(chair: number): boolean
	return CameraRig.chair() == chair
end

-- Build code calls this between chunks of work: after SLICE seconds it waits a frame. Shared by every
-- customer being built, so concurrent builds split one budget (shortcut: a second thread resuming in the
-- same frame restarts the clock, so two builds can take 2x SLICE; fine for 3 chairs).
local sliceStart = os.clock()
function Quality.yieldSlice()
	if os.clock() - sliceStart > slice then
		task.wait()
		sliceStart = os.clock()
	end
end

-- on = a still, opaque screen is up: builds may take most of every frame until it goes.
function Quality.hurry(on: boolean)
	slice = if on then HURRY else SLICE
end

----------------------------------------------------------------------------------------------------
-- Room lights, particles, bloom (server-created; local overrides, authored values kept for raising the tier)

local authored = setmetatable({}, { __mode = "k" })
local focusChair = CameraRig.chair()

local function lightPos(l: Instance): Vector3?
	local p = l.Parent
	if p and p:IsA("BasePart") then
		return p.Position
	elseif p and p:IsA("Attachment") then
		return p.WorldPosition
	end
	return nil
end

local function applyOne(inst: Instance)
	local k = KNOBS[Quality.tier]
	if inst:IsA("Light") then
		local a = authored[inst]
		if not a then
			a = { shadows = inst.Shadows, enabled = inst.Enabled, brightness = inst.Brightness }
			authored[inst] = a
		end
		if a.shadows then -- the per-chair work lights: shadows only where the player is looking
			local seat, pos = Config.CHAIRS[focusChair], lightPos(inst)
			inst.Shadows = k.shadows and seat ~= nil and pos ~= nil and (pos - seat.Position).Magnitude < SHADOW_RADIUS
			-- unshadowed, the bulb shines through hair and head and bleaches the whole bust (playtest r1)
			inst.Brightness = if inst.Shadows then a.brightness else a.brightness * 0.45
		end
		if inst.Range < SMALL_LIGHT then
			inst.Enabled = a.enabled and k.smallLights
		end
	elseif inst:IsA("ParticleEmitter") then
		local a = authored[inst]
		if not a then
			a = { rate = inst.Rate }
			authored[inst] = a
		end
		inst.Rate = a.rate * k.particleScale
	end
end

local function inSalon(inst: Instance): boolean
	return inst:IsA("Light") or inst:IsA("ParticleEmitter")
end

local function applyAll()
	local salon = Workspace:FindFirstChild("Salon")
	if salon then
		for _, d in salon:GetDescendants() do
			if inSalon(d) then
				applyOne(d)
			end
		end
	end
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Enabled = Quality.get("bloom")
	end
end

-- Server rebuilds the room on renovation: catch new lights and emitters (renovation dust included).
Workspace.DescendantAdded:Connect(function(d)
	if inSalon(d) then
		local salon = Workspace:FindFirstChild("Salon")
		if salon and d:IsDescendantOf(salon) then
			task.defer(applyOne, d) -- after the server's properties land
		end
	end
end)

----------------------------------------------------------------------------------------------------
-- Tier changes

local function setTier(tier: string, why: string)
	if RANK[tier] > RANK[cap] then
		tier = cap
	end
	if tier == Quality.tier then
		return
	end
	print(string.format("[Quality] %s -> %s (%s) frame %.1f ms, gpu %.1f ms, mem %d MB", Quality.tier, tier, why,
		Stats.FrameTime * 1000, Stats.RenderGPUFrameTime * 1000, Stats:GetTotalMemoryUsageMb()))
	Quality.tier = tier
	applyAll()
	changed:Fire(tier)
end

-- Settings override ("Performance mode"); nil returns to automatic.
function Quality.set(tier: string?)
	override = tier
	if tier then
		setTier(tier, "setting")
	end
end

-- An editable create failed (nil or threw): the device is out of budget, stay low from now on.
function Quality.editableFailed(what: string)
	warn("[Quality] editable create failed:", what)
	cap = "low"
	setTier("low", "budget")
end

-- Adaptive: one sample per second (mean frame time). Drop after 5 bad seconds in a row (> 1/28 s); raise
-- after 30 good ones (< 1/50 s), at most once a minute. Quiet for 10 s after join and after each change.
local acc, frames, bad, good, quietUntil, lastRaise = 0, 0, 0, 0, os.clock() + 10, 0
RunService.Heartbeat:Connect(function(dt)
	local c = CameraRig.chair()
	if c ~= focusChair then
		focusChair = c
		applyAll()
	end
	acc += dt
	frames += 1
	if acc < 1 then
		return
	end
	local mean = acc / frames
	acc, frames = 0, 0
	local now = os.clock()
	if override or now < quietUntil then
		bad, good = 0, 0
		return
	end
	bad = if mean > 1 / 28 then bad + 1 else 0
	good = if mean < 1 / 50 then good + 1 else 0
	local r = RANK[Quality.tier]
	if bad >= 5 and r > 1 then
		setTier(ORDER[r - 1], "slow frames")
		bad, quietUntil = 0, now + 10
	elseif good >= 30 and r < 3 and now - lastRaise > 60 then
		setTier(ORDER[r + 1], "fast frames")
		good, lastRaise, quietUntil = 0, now, now + 10
	end
end)

task.defer(applyAll)

return Quality
