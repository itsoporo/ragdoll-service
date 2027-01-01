-- Tilly's sandwich: a few snips into the very first haircut (server/Surprises.snack) half a sandwich springs out of her hair into your other
-- glove, which holds it up, has a look, and puts it away. Nothing to do and nothing to read but her line: the scissors go on meanwhile.
-- With that hand busy it lands on the cape, and slides off.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Motion = require(Shared:WaitForChild("CallMotion"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Fx = require(script.Parent:WaitForChild("Fx"))
local Hands = require(script.Parent:WaitForChild("Hands"))
local Input = require(script.Parent:WaitForChild("Input"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Surprises = require(script.Parent:WaitForChild("Surprises"))
local Tools = require(script.Parent:WaitForChild("Tools"))

local Sandwich = {}

local NAME, SIZE = "LostProperty:sandwich", 1.1
local OUT, AIR = 0.35, 0.55 -- seconds it wriggles out, and flies
local LOOK, AWAY = 1.7, 0.5 -- ...is looked at, and is put away
local LAP = Vector3.new(0.3, 0.95, -1.55) -- on the cape, from the seat
local LINE = "I was gonna eat that later!"
local HELD = CFrame.new(0, 0.32, 0) * CFrame.Angles(0, 0, 0.25) -- in the fist, its bite to the camera

local hooks -- {infos, view(chair), say(chair, text), chair()}
local run -- {chair, visit, part, t, hand = the glove it flies to (nil = the cape), from, fell, cf, done}
local asked = false

function Sandwich.init(h)
	hooks = h
end

function Sandwich.stop()
	if run then
		run.part:Destroy()
		run = nil
	end
end

function Sandwich.onServer(chair: number, m)
	local info = hooks.infos[chair]
	task.spawn(function()
		local from = if info and info.visit == m.visit and not Lobby.watch then Surprises.prop(NAME) else nil
		if not from or run or hooks.infos[chair] ~= info then -- (no memory for it: no joke)
			return
		end
		local part = from:Clone()
		part.Size *= SIZE
		part.PivotOffset = CFrame.new(part.PivotOffset.Position * SIZE)
		run = { chair = chair, visit = m.visit, part = part, t = 0, done = {} }
	end)
end

local function busy(h): boolean
	return h.held ~= nil or h.grip ~= nil or h.sign ~= nil
end

local function at(r, when: number, name: string): boolean
	if r.t < when or r.done[name] then
		return false
	end
	r.done[name] = true
	return true
end

-- Every frame, right before the hands move. parked = the hand that does not work; free = nothing else is on the screen.
function Sandwich.frame(dt: number, parked, free: boolean)
	local r = run
	if not r then
		if Config.SANDWICH and not asked then
			for _, info in hooks.infos do
				if info.order.tutorial then -- (built while they come in: it must be there at once)
					asked = true
					task.spawn(Surprises.prop, NAME)
				end
			end
		end
		return
	end
	local info, view = hooks.infos[r.chair], hooks.view(r.chair)
	if not info or info.visit ~= r.visit or not view or hooks.chair() ~= r.chair or Lobby.watch then
		Sandwich.stop()
		return
	elseif Lobby.shared.paused then
		return
	end
	r.t += dt
	local head = view:headPosition()
	if at(r, 0, "wriggle") then
		Sfx.play("squeeze", head, 0.6, 1.3)
		view:express("surprised", 0.9)
	end
	if at(r, OUT, "pop") then
		local hand = if free and not busy(parked) then parked else nil
		r.hand, r.from = hand, r.cf or CFrame.new(head)
		Sfx.play("suction_pop", head, 0.9, 1.1)
		Sfx.play("whoosh", head, 0.5, 1.3)
		Fx.burst("hair", r.from.Position, 14, Vector3.yAxis, info.order.look and info.order.look.hair)
		Fx.burst("stars", r.from.Position, 8)
		Tools.popText(r.from.Position + Vector3.new(0, 0.5, 0), "SHLOOP!", Color3.fromRGB(255, 230, 90))
		view:push(head, Vector3.new(0, -7, 0))
	end
	if at(r, OUT + AIR, "land") then
		Sfx.play(if r.hand then "slap" else "drop", nil, 0.35, if r.hand then 1.5 else 1)
		Input.haptic("grab")
		if r.hand then
			Hands.impulse(r.hand, Vector3.new(0, -5, 0)) -- the weight of it
		end
		hooks.say(r.chair, LINE)
	end
	local h = r.hand
	if h and (h ~= parked or busy(h) or not free) then -- that hand has something better to do: down it falls
		r.hand, r.fell = nil, { at = r.cf or r.from, t = r.t }
	elseif h then
		local cam = workspace.CurrentCamera
		local tall = math.tan(math.rad(cam.FieldOfView) / 2) * Motion.DEPTH
		local wide = tall * cam.ViewportSize.X / math.max(cam.ViewportSize.Y, 1)
		local side = if h.left then -1 else 1
		local away = math.clamp((r.t - OUT - AIR - LOOK) / AWAY, 0, 1)
		local up = Vector3.new(side * math.min(0.62 * wide, 2), -0.3 * tall, -Motion.DEPTH)
		if not GuiService.ReducedMotionEnabled and r.t > OUT + AIR + 0.4 then -- turned this way and that: what IS this?
			up += Vector3.new(0.05 * math.sin(r.t * 7), 0.03 * math.sin(r.t * 5), 0)
		end
		local to = up:Lerp(Vector3.new(side * wide, -2.3 * tall, -2), away * away)
		local rot = CFrame.Angles(math.rad(20), 0, 0)
		h.pose, h.keep, h.jitter, h.squeeze = "grip_post", 0, 0, 0
		Hands.fadeGhost(h, 0, dt)
		Hands.setTarget(h, cam.CFrame * CFrame.new(to - rot * Hands.workOffset(h, "Grip")) * rot, Hands.shoulderFor(CameraRig.eyeCFrame(), h.left))
		if at(r, OUT + AIR + LOOK, "away") then
			Sfx.play("whoosh", nil, 0.25, 0.9)
		end
	end
	if r.t > OUT + AIR and r.t < OUT + AIR + LOOK and r.cf then
		view:lookAt(r.cf.Position) -- longingly
	end
	if r.t >= OUT + AIR + LOOK + AWAY then
		Sandwich.stop()
	end
end

-- And right after they moved.
function Sandwich.draw()
	local r = run
	local view = r and hooks.view(r.chair)
	if not view then
		return
	end
	local calm = GuiService.ReducedMotionEnabled
	local cam = workspace.CurrentCamera.CFrame
	if r.t < OUT then -- up out of her hair, a wriggle at a time
		local k = r.t / OUT
		r.cf = CFrame.new(view:headPosition() + Vector3.new(0, 0.55 + 0.55 * k, 0)) * cam.Rotation * CFrame.Angles(0, 0, if calm then 0 else 0.4 * math.sin(r.t * 40))
	else
		local seat = Config.CHAIRS[r.chair]
		local goal
		if r.hand then
			goal = Motion.hold(r.hand, Hands, HELD)
		else
			local slide = math.clamp((r.t - OUT - AIR - LOOK) / AWAY, 0, 1) -- off the knees
			goal = CFrame.new(seat * (LAP + Vector3.new(0, -2.2 * slide * slide, -0.7 * slide))) * seat.Rotation * CFrame.Angles(-math.pi / 2 - slide, 0, 0.3)
		end
		local from, since, secs = r.from, r.t - OUT, AIR
		if r.fell then
			from, since, secs = r.fell.at, r.t - r.fell.t, 0.35
		end
		local u = math.clamp(since / secs, 0, 1)
		r.cf = from:Lerp(goal, u) * (if calm or u >= 1 then CFrame.identity else CFrame.Angles(u * math.pi * 2, 0, 0)) + Vector3.new(0, (if r.fell then 0.3 else 1.6) * 4 * u * (1 - u), 0)
	end
	r.part.Parent = workspace
	r.part:PivotTo(r.cf)
end

return Sandwich
