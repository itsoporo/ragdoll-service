-- Reticle: depth cue for the working point. A ring lies on the skin where the tool tip will land; it shrinks
-- toward a dot as the tip closes in and turns pink on contact, so "how far is my hand from the face" reads
-- without stereo vision.
local Reticle = {}

local anchor = Instance.new("Part")
anchor.Name = "ReticleAnchor"
anchor.Anchored = true
anchor.CanCollide = false
anchor.CanQuery = false
anchor.CanTouch = false
anchor.Transparency = 1
anchor.Size = Vector3.new(0.05, 0.05, 0.05)
anchor.CFrame = CFrame.identity -- adornment CFrames are then world CFrames
anchor.Parent = workspace

local function adorn(class, props)
	local a = Instance.new(class)
	a.Adornee = anchor
	a.AlwaysOnTop = false
	a.Visible = false
	for k, v in props do
		a[k] = v
	end
	a.Parent = anchor
	return a
end

local IDLE = Color3.fromRGB(255, 255, 255)
local TOUCH = Color3.fromRGB(255, 110, 170)
local READY = Color3.fromRGB(70, 230, 95) -- a spot here can be popped or plucked
local ring = adorn("CylinderHandleAdornment", { Height = 0.01, Radius = 0.3, InnerRadius = 0.27, Transparency = 0.2, Color3 = IDLE })
local shade = adorn("CylinderHandleAdornment", { Height = 0.008, Radius = 0.1, Transparency = 0.65, Color3 = Color3.fromRGB(40, 20, 50) })

-- surface/normal: where the aim ray meets the customer (nil hides it). tip: the working point.
function Reticle.update(surface: Vector3?, normal: Vector3?, tip: Vector3?, touching: boolean?, ready: boolean?)
	if not (surface and normal and tip) then
		ring.Visible, shade.Visible = false, false
		return
	end
	local gap = math.clamp((tip - surface).Magnitude, 0, 1.2)
	local cf = CFrame.lookAlong(surface + normal * 0.03, normal) -- cylinder axis = Z = the normal
	local r = math.max(0.06 + gap * 0.4, if ready then 0.17 else 0)
	ring.CFrame, shade.CFrame = cf, cf * CFrame.new(0, 0, 0.002)
	ring.Radius, ring.InnerRadius = r, math.max(r - (if ready then 0.045 else 0.03), 0)
	ring.Color3 = if ready then READY elseif touching then TOUCH else IDLE
	ring.Transparency = if ready or touching then 0.05 else 0.2 + gap * 0.3
	ring.AlwaysOnTop = ready == true -- or the fingers hide it
	shade.Radius = 0.05 + gap * 0.12 -- soft "shadow" grows as the hand lifts
	shade.Transparency = 0.55 + gap * 0.3
	ring.Visible, shade.Visible = true, true
end

return Reticle
