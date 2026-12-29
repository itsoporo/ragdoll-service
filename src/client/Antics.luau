-- Antics: free, penalty-free comedy that falls out of having two floppy hands. Clap your own empty hands, high-five
-- a co-op partner, boop the customer's nose, tug an ear, sweep loose clutter off the benches.
-- Uses only public interfaces (Hands, CustomerView, Sfx, HUD, Tools.popText).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Hands = require(script.Parent:WaitForChild("Hands"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Input = require(script.Parent:WaitForChild("Input"))
local HUD = require(script.Parent:WaitForChild("HUD"))

local Antics = {}

local cooldown = {}
local function ready(key, seconds)
	local now = os.clock()
	if now - (cooldown[key] or -10) < seconds then
		return false
	end
	cooldown[key] = now
	return true
end

local popText = function(_pos: Vector3, _text: string, _color: Color3?) end
function Antics.init(tools)
	popText = tools.popText or popText
end

-- two palms meeting fast enough
local function meet(a, b, minSpeed)
	local pa, pb = Hands.palmPosition(a), Hands.palmPosition(b)
	local d = pb - pa
	if d.Magnitude > 0.5 then
		return nil
	end
	local closing = (a.vel - b.vel):Dot(d.Unit)
	return if closing > minSpeed then (pa + pb) / 2 else nil
end

----------------------------------------------------------------------------------------------------
-- Bench clutter: a few loose, client-only props per bench corner. Swipe through them and they fly; they pop
-- back home a few seconds later.
local folder = Instance.new("Folder")
folder.Name = "SalonClutter"
folder.Parent = workspace
local props = {} -- {part, home: CFrame, knockedAt}

local KINDS = {
	{ Enum.PartType.Cylinder, Vector3.new(0.5, 0.22, 0.22), Color3.fromRGB(255, 160, 200) }, -- bottle (on its side axis X)
	{ Enum.PartType.Block, Vector3.new(0.5, 0.06, 0.14), Color3.fromRGB(90, 200, 220) }, -- comb
	{ Enum.PartType.Block, Vector3.new(0.26, 0.14, 0.18), Color3.fromRGB(255, 230, 140) }, -- soap
	{ Enum.PartType.Ball, Vector3.new(0.22, 0.22, 0.22), Color3.fromRGB(180, 140, 255) }, -- cotton ball
}

local built = {}
local function buildClutter(chair: number)
	if built[chair] or not Config.CHAIRS[chair] then
		return
	end
	built[chair] = true
	for _, view in { "left", "right", "back" } do
		local bench = Config.benchCFrame(chair, view)
		for i, x in { -3.35, 3.35 } do
			local kind = KINDS[(chair + i + #view) % #KINDS + 1]
			local p = Instance.new("Part")
			p.Shape = kind[1]
			p.Size = kind[2]
			p.Color = kind[3]
			p.Material = Enum.Material.SmoothPlastic
			p.CanQuery = false
			p.CanTouch = false
			p.Anchored = true -- asleep until knocked
			local home = bench * CFrame.new(x, kind[2].Y / 2 + 0.02, 0.85) * CFrame.Angles(0, i * 0.7, 0)
			p.CFrame = home
			p.Parent = folder
			table.insert(props, { part = p, home = home })
		end
	end
end

local function sweepClutter(hand)
	local speed = hand.vel.Magnitude
	if speed < 4 then
		return
	end
	local at = Hands.palmPosition(hand)
	local tip = Hands.attachment(hand, "MiddleTip")
	for _, pr in props do
		local p = pr.part
		if p.Anchored and ((p.Position - at).Magnitude < 0.45 or (p.Position - tip).Magnitude < 0.4) then
			p.Anchored = false
			p.AssemblyLinearVelocity = hand.vel * 0.8 + Vector3.new(0, 4, 0)
			p.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 30
			pr.knockedAt = os.clock()
			Sfx.play("drop", p.Position, 0.6, 1.1 + math.random() * 0.3)
			Input.haptic("tick")
		end
	end
end

local function tidyClutter()
	local now = os.clock()
	for _, pr in props do
		if pr.knockedAt and now - pr.knockedAt > 5 then
			pr.knockedAt = nil
			pr.part.Anchored = true
			pr.part.CFrame = pr.home
		end
	end
end

----------------------------------------------------------------------------------------------------
local tug = nil -- {start = Vector3} while pinching an ear

-- ctx = {active, parked, view, chair, hit, using, pressed}
function Antics.step(ctx)
	local active, parked, view = ctx.active, ctx.parked, ctx.view
	buildClutter(ctx.chair)

	-- clap: own palms meet, with nothing in them and nothing to do (one that works or holds the head is left in peace)
	local idle = not (active.held or active.grip or ctx.using)
	local clap = if idle and not (parked.held or parked.grip) then meet(active, parked, 4) else nil
	if clap and ready("clap", 0.25) then
		Sfx.play("slap", clap, 0.5, 1.5 + math.random() * 0.2)
		popText(clap, "CLAP!", Color3.fromRGB(255, 220, 90))
		Input.haptic("tick")
	end

	-- high-five: my active palm meets a co-op partner's
	for _, other in if idle then Hands.remoteList() else {} do
		local five = meet(active, other, 3)
		if five and ready("five", 0.6) then
			Sfx.play("slap", five, 0.9, 1.2)
			popText(five, "HIGH FIVE!", Color3.fromRGB(120, 220, 255))
			Hands.hitstop(60)
			Input.haptic("slap")
			Hands.impulse(active, (Hands.palmPosition(active) - five).Unit * 6)
		end
	end

	sweepClutter(active)
	tidyClutter()

	-- bare-hand silliness on the customer: boop the nose, tug an ear
	local hit = ctx.hit
	local bare = view ~= nil and not active.held
	if bare and hit and ctx.pressed and hit.tag == "nose" and ready("boop", 0.5) then
		view:push(hit.pos, -hit.normal * 4)
		view:express("surprised", 0.5)
		Sfx.play("boing", hit.pos, 0.6, 1.8)
		popText(hit.pos + hit.normal * 0.4, "boop!", Color3.fromRGB(255, 140, 190))
		Input.haptic("soft")
		HUD.event("boop")
	end
	-- the tug holds once started, even after the aim slides off the ear
	if bare and ctx.using and (tug or (hit and hit.tag == "ear")) then
		tug = tug or { start = hit.pos }
		local pull = Hands.palmPosition(active) - tug.start
		if pull.Magnitude > 0.15 and ready("tug", 0.12) then
			view:push(tug.start, pull.Unit * math.min(pull.Magnitude * 6, 5))
			if ready("tugface", 1.5) then
				view:express("wince", 0.6)
				Sfx.play("boing", tug.start, 0.5, 0.7)
				view:vocal("ouch", 0.6)
			end
		end
	else
		tug = nil
	end
end

return Antics
