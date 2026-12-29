-- Decide which action owns a stroke before the glove springs move. A press on the head grabs now (always with the left
-- hand, whichever is working), and the same press dragged turns it. A press beside the head winds up: sweeping into them while held slaps (as does a flick).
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
local armed = false -- this press started beside the head, empty-handed
local WOUND = 1.2 -- screen heights a second that make a wound-up sweep a slap; slower just touches
local swept = 0 -- the cursor's speed the frame before: one jump from a standstill is lag, not a sweep

function HandInput.reset()
	Swing.reset(stroke)
	previous, owner, customer, firstGrip, working, armed = nil, nil, nil, nil, false, false
end

-- A head massage is asked for with a drag, so there the drag works the skin instead of turning the head.
local function massaging(view): boolean
	for _, service in view.order and view.order.services or {} do
		if service.kind == "massage" then
			return true
		end
	end
	return false
end

-- The head under a stroke from one cursor spot to the next: at its end, else at the nearest the path came.
local function crossing(camera, view, hit, centre: Vector2, from: Vector2, to: Vector2)
	if Grip.canHold(hit) then
		return hit
	end
	local delta = to - from
	local t = (centre - from):Dot(delta) / math.max(1, delta:Dot(delta))
	if t <= 0 or t >= 1 then
		return nil
	end
	local point = from + delta * t
	local ray = camera:ViewportPointToRay(point.X, point.Y)
	hit = view:raycast(ray.Origin, ray.Direction * 30)
	return if Grip.canHold(hit) then hit else nil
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
	hit = crossing(camera, view, hit, centre, from, to)
	if not hit then
		return nil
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
	local grip = Grip.press(if firstGrip then firstGrip.hand else hand, using and not blocked, dt)
	if firstGrip then
		local held = firstGrip.hand
		if held.grip ~= firstGrip.hold or changed then
			firstGrip = nil
		elseif Input.pairing then
			Grip.release(held)
			firstGrip = nil
		elseif not using then
			firstGrip = nil
		elseif massaging(view) then
			if (point - firstGrip.at).Magnitude > math.max(14, camera.ViewportSize.Y * 0.045) then
				Grip.release(held)
				pressed, hit, working, firstGrip = true, firstGrip.hit, true, nil
			end
		elseif grip == "drag" then
			Grip.steer(held, dt)
		end
	elseif grip == "release" then
		Grip.release(hand)
	elseif grip == "drag" then
		Grip.steer(hand, dt)
	end
	local holder = if hand.left then hand else other
	if pressed and not working and not blocked and view and not hand.held and not holder.held and not hand.grip and not other.grip then
		local at = grabSpot(view, hit, ray)
		if at then
			holdHead(holder, view, at)
			if holder.grip then
				Grip.adopt(holder)
				firstGrip = { hand = holder, hold = holder.grip, at = point, hit = at }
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
	if pressed then
		armed = not hit and view ~= nil and not blocked and not hand.held and not hand.grip and not other.grip and not Input.overUI
	end
	armed = armed and using and not ((jumped and not pressed) or blocked or hand.held or Input.pairing) -- (a touch-down is itself a jump)
	local speed, before = (point - from).Magnitude / camera.ViewportSize.Y / math.max(dt, 1e-3), swept
	swept = speed
	if armed and not pressed and view and now - lastStrike > 0.6 then
		local projected = camera:WorldToViewportPoint(view:headPosition())
		local at = projected.Z > 0 and crossing(camera, view, hit, Vector2.new(projected.X, projected.Y), from, point)
		if at then
			armed = false -- one go a press: slow onto the face is just a touch
			if speed >= WOUND and before >= WOUND / 4 then
				local span = 2 * projected.Z * math.tan(math.rad(camera.FieldOfView / 2))
				local velocity = (point - from).Unit * (math.max(speed, Swing.FAST) * span)
				strike = { hit = at, v = camera.CFrame:VectorToWorldSpace(Vector3.new(velocity.X, -velocity.Y, 0)) }
			end
		end
	end
	if not strike and Swing.step(stroke, (point - from) / camera.ViewportSize.Y, dt, stop or now - lastStrike <= 0.6) then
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
	if (hand.grip or firstGrip) and not blocked then -- (a press that is turning the head works nothing else)
		return nil, false, false, nil
	end
	return hit, using, pressed, strike
end

return HandInput
