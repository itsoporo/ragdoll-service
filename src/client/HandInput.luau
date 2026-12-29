-- Decide which action owns a stroke before the glove springs move. A press on the head
-- grabs now. Only an empty hand starting well outside it can swing into it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Swing = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Swing"))
local Input = require(script.Parent:WaitForChild("Input"))
local Grip = require(script.Parent:WaitForChild("Grip"))

local HandInput = {}
local stroke = {}
local previous, owner, customer
local lastStrike = -1
local firstGrip -- the grip this press took, until lift, a second finger or a working drag
local working = false -- this press already belongs to something on the customer

function HandInput.reset()
	Swing.reset(stroke)
	previous, owner, customer, firstGrip, working = nil, nil, nil, nil, false
end

local function grabSpot(view, hit, ray)
	if not hit then -- retain the forgiving edge on hair and cheeks
		local head = view:headPosition()
		local near = ray.Origin + ray.Direction * math.max(0, (head - ray.Origin):Dot(ray.Direction))
		if (near - head).Magnitude < 1.7 then
			hit = view:raycast(ray.Origin, (near:Lerp(head, 0.6) - ray.Origin).Unit * 30)
		end
	end
	if Grip.canHold(hit) and hit.tag ~= "nose" and hit.tag ~= "ear"
		and not view:pimpleAt(hit.pos, 0.25) and not view:blackheadAt(hit.pos, 0.25)
		and not (next(view.state.mask) and not view.state.peeled) and not (view.state.food and view:toothAt(hit.pos, 0.22)) then
		return hit
	end
	return nil
end

-- Confirm contact on the same stroke that proved intent. At low frame rates the
-- cursor can cross the entire head between samples. Try the nearest point then.
local function contact(camera, view, hit, from, to)
	local projected = camera:WorldToViewportPoint(view:headPosition())
	if projected.Z <= 0 then
		return nil
	end
	local centre = Vector2.new(projected.X, projected.Y)
	local height = camera.ViewportSize.Y
	local span = 2 * projected.Z * math.tan(math.rad(camera.FieldOfView / 2))
	local start = Input.pointer - stroke.path * height
	if (start - centre).Magnitude < height * math.max(0.35, 1.35 / span + 0.12) then
		return nil
	end
	if not Grip.canHold(hit) then
		local delta = to - from
		local t = (centre - from):Dot(delta) / math.max(1, delta:Dot(delta))
		if t <= 0 or t >= 1 then
			return nil
		end
		local point = from + delta * t
		local ray = camera:ViewportPointToRay(point.X, point.Y)
		hit = view:raycast(ray.Origin, ray.Direction * 30)
		if not Grip.canHold(hit) then
			return nil
		end
	end
	local velocity = stroke.path * (span / stroke.time)
	return { hit = hit, v = camera.CFrame:VectorToWorldSpace(Vector3.new(velocity.X, -velocity.Y, 0)) }
end

-- Returns the hit and button edges for Tools.use. A slap is a single confirmed
-- contact for Tools.contact, never a timer authorising some later collision.
function HandInput.step(hand, other, view, ray, hit, pressed, blocked, jumped, dt, holdHead)
	local camera = workspace.CurrentCamera
	local using = Input.using
	local point = Input.pointer
	local from = previous or point
	local changed = owner ~= hand or customer ~= view
	previous, owner, customer = point, hand, view
	if changed or not using or pressed then
		working = false
	end
	local grip = Grip.press(hand, using and not blocked, dt)
	if firstGrip then
		if hand.grip ~= firstGrip.hold or changed then
			firstGrip = nil
		elseif Input.pairing then
			Grip.release(hand)
			firstGrip = nil
		elseif not using then
			firstGrip = nil
		elseif (point - firstGrip.at).Magnitude > math.max(14, camera.ViewportSize.Y * 0.045) then
			-- A drag on the original downstroke is still a massage or skin pinch.
			-- Dragging after a completed click steers the latched grip instead.
			Grip.release(hand)
			pressed, hit, working, firstGrip = true, firstGrip.hit, true, nil
		end
	elseif grip == "release" then
		Grip.release(hand)
	elseif grip == "drag" then
		Grip.steer(hand, dt)
	end
	if pressed and not working and not blocked and view and not hand.held and not hand.grip and not other.grip then
		local at = grabSpot(view, hit, ray)
		if at then
			holdHead(hand, view, at)
			if hand.grip then
				firstGrip = { hold = hand.grip, at = point, hit = at }
			end
		end
	end
	if using and ((pressed and hit) or hand.held or hand.grip or other.grip or blocked or (hit and not Grip.canHold(hit))) then
		-- Keep the entire press out of the swing detector, even if the tool goes
		-- back to the bench mid-wash or a stroke leaves the clothes.
		working = true
	end
	local stop = changed or jumped or blocked or pressed or working or not view or hand.held ~= nil
		or hand.grip ~= nil or other.grip ~= nil or not Input.inPlay() or Input.pairing or Input.overUI
		or (hit ~= nil and not Grip.canHold(hit))
	local strike
	local now = os.clock()
	if Swing.step(stroke, (point - from) / camera.ViewportSize.Y, dt, stop or now - lastStrike <= 0.6) then
		strike = contact(camera, view, hit, from, point)
	end
	if strike then
		Swing.reset(stroke)
		working = using
		hand.swingUntil, lastStrike = now + 0.12, now
		hit, using, pressed = strike.hit, false, false
	elseif stop then
		hand.swingUntil = nil
	end
	if hand.grip and not blocked then
		return nil, false, false, nil
	end
	return hit, using, pressed, strike
end

return HandInput
