-- Grip: a hand holding the customer's head. It grips where it was put, fingers closed round the shape, and rides the head
-- (hand.grip), round with the chair too, until the player lets go: no slap, no other hand and no hard pull takes it off. Dragging it
-- tilts the head. Partners' grips arrive in the Hands buffer and run through here too.
-- Rules and limits: Shared.HeadGrip. The head's side of it: CustomerView:setHeld, Hair:press.
-- The other hold is the fringe (Grip.fringe, hand.grip.fringe): a fist takes it at the forehead and keeps it up and back
-- (Hair:hold) while the other hand works on what was under it. That also keeps the head upright, but it is not for steering.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local G = require(Shared:WaitForChild("HeadGrip"))
local R = require(Shared:WaitForChild("ReactionRules"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Hands = require(script.Parent:WaitForChild("Hands"))
local Input = require(script.Parent:WaitForChild("Input"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Grip = {}

local ZERO = Vector3.zero
local NOT_HEAD = { neck = true, torso = true, collar = true, cloth = true }
local TIPS = { "IndexTip", "MiddleTip", "ThumbTip", "PalmContact" }
local REACH = 2.6 -- studs from the middle of the head: outside of any face
local CHIN = Vector3.new(0, -0.85, -0.9) -- where the chin is from there
local STALE = 2 -- seconds without word from a partner (they send several times a second while holding)

local onFuss = function(_view, _kind: string) end -- "yank" | "wriggle", see Reactions.grip
function Grip.init(fuss)
	onFuss = fuss
end

function Grip.canHold(hit): boolean
	return hit ~= nil and not NOT_HEAD[hit.tag]
end

local function wrapAngle(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function shoulderOf(h, view, up: number): Vector3
	local eye = CameraRig.eyeCFrame()
	return Hands.shoulderFor(eye, h.left):Lerp(Hands.overhead(eye, h.left, view:headPosition()), up)
end

-- Puts the hand on the head at a raycast hit. look = roughly where the fingers point.
local function attach(h, view, hit, look: Vector3, tilt: Vector3)
	local head = view:_world(view.iHead)
	local at, n = hit.pos, hit.normal
	local out = head:PointToObjectSpace(at) - view.headC
	if out.Y < -0.55 and out.Z < -0.3 then -- the chin lies in the palm, fingers across the jaw
		n = (n - head.UpVector * 0.9).Unit
		at -= head.UpVector * 0.1
		if not h.remote then
			look = CameraRig.eyeCFrame().RightVector * (if h.left then 1 else -1)
		end
	end
	local depth = if hit.tag == "scalp" then view:hairDepth(hit.vertex) else 0
	local fwd = look - n * look:Dot(n)
	fwd = if fwd.Magnitude > 1e-3 then fwd.Unit else n:Cross(head.RightVector).Unit
	local rot = CFrame.lookAlong(ZERO, fwd, n)
	h.pose = "grip_head"
	local cf = CFrame.new(at + n * (0.02 + depth * 0.4) - rot:VectorToWorldSpace(Hands.workOffset(h, "PalmContact"))) * rot

	local g = h.grip
	if not g then
		g = { strain = 0, rate = 0, yankAt = -10 }
		h.grip, h.glue = g, 0
	end
	g.view, g.tilt, g.point, g.easing = view, tilt, out, nil
	g.bone = if view.dom[hit.vertex] == view.iJaw then view.iJaw else view.iHead -- a hand on the chin rides the jaw
	g.cf = view:_world(g.bone):ToObjectSpace(cf)
	g.soft = hit.tag ~= "scalp"
	g.fingers = G.wrap(function(x: number, z: number): number?
		local over = view:raycast(cf * Vector3.new(if h.left then -x else x, 0.9, z), cf.UpVector * -2.4)
		return if over then cf:PointToObjectSpace(over.pos).Y + (if over.tag == "scalp" then view:hairDepth(over.vertex) * 0.35 else 0) else nil
	end)
	if view.hair then
		view.hair:press(if g.soft then nil else out + view.headC)
	end
end

-- The empty hand takes hold where hit is: a raycast hit, "chin", or nil = on the crown. The last two also set the head upright.
function Grip.take(h, view, hit: any)
	local tilt, asIs = ZERO, hit ~= nil and hit ~= "chin"
	if hit == "chin" then
		local head, from = view:_world(view.iHead), CHIN.Unit * REACH
		hit = view:raycast(head * (view.headC + from), head:VectorToWorldSpace(-from))
		hit = if Grip.canHold(hit) then hit else nil
	end
	if asIs then -- as the head hangs right now
		tilt = G.limit(view.bones[view.iNeck].xr + view.bones[view.iHead].xr)
	elseif not hit then
		local head, side = view:headPosition(), CameraRig.eyeCFrame().RightVector * (if h.left then -0.3 else 0.3)
		hit = view:raycast(head + side + Vector3.new(0, 3, 0), Vector3.new(0, -4, 0))
		if not hit then
			return false
		end
	end
	attach(h, view, hit, hit.pos - shoulderOf(h, view, math.clamp((hit.pos - view:headPosition()).Y * 2, 0, 1)), tilt)
	Hands.calm(h)
	Sfx.play("grab", hit.pos, 0.7, 0.85)
	Input.haptic("grab")
	return true
end

-- The empty hand gathers the fringe and holds it back. false = no hair in the way.
function Grip.fringe(h, view): boolean
	local knot, out, hem
	if view.hair then
		knot, out, hem = view.hair:fringe()
	end
	if not knot then
		return false
	end
	-- the arm comes in over the hand's own side: fist across the head, thumb round the front, wrist off to that side
	local head = view:_world(view.iHead)
	local side = if h.remote then h.wire.LookVector else CameraRig.eyeCFrame().RightVector * (if h.left then 1 else -1)
	local across = Vector3.xAxis * (if head:VectorToObjectSpace(side).X < 0 then -1 else 1)
	h.pose = "grip_clippers"
	local fist = Hands.workOffset(h, "Grip")
	local function at(p: Vector3, up: Vector3): CFrame
		local rot = CFrame.lookAlong(ZERO, across, up)
		return CFrame.new(p - rot:VectorToWorldSpace(fist)) * rot
	end
	h.grip, h.glue = {
		fringe = true, view = view, tilt = ZERO, point = knot - view.headC, bone = view.iHead,
		cf = at(knot, out), low = at(hem, (out - Vector3.zAxis).Unit), strain = 0,
	}, 0
	Hands.calm(h)
	Sfx.play("grab", head * hem, 0.6, 1.2)
	if not h.remote then
		Input.haptic("grab")
	end
	return true
end

function Grip.release(h)
	local g = h.grip
	if not g then
		return
	end
	h.grip, h.overhead = nil, 0
	g.view.heldTilt = nil -- (a partner still holding on sets it again this frame)
	if not g.view.dead and g.view.hair then
		g.view.hair:press(nil)
	end
	if not h.remote then
		Hands.calm(h)
		Sfx.play("drop", h.cf.Position, 0.4, 1.3)
	end
end

local press: any = { at = Vector2.zero }
-- The use button, every frame, for the active hand: HeadGrip.press's event, for a hand that holds the head.
function Grip.press(h, using: boolean, dt: number): string?
	if Input.pairing or not Input.inPlay() then
		press.on, press.hold = false, nil
		return nil
	end
	if using and not press.on then
		press.at, press.hold = Input.pointer, h.grip
	end
	local far = (Input.pointer - press.at).Magnitude / workspace.CurrentCamera.ViewportSize.Y
	-- The up edge belongs to the grip that was already there on the down edge.
	local event = G.press(press, using, far, h.grip ~= nil and press.hold == h.grip, dt)
	if not using then
		press.hold = nil
	end
	if h.grip and event ~= "drag" then
		h.grip.from = nil
	end
	return event
end

-- The press that took hold may steer straight away, without a second click.
function Grip.adopt(h)
	press.hold = h.grip
end

-- The holding hand is being dragged.
function Grip.steer(h, dt: number)
	local g, camera = h.grip, workspace.CurrentCamera
	local view = g.view
	g.easing = nil
	if not g.from then
		local cam = camera.CFrame
		local at = view:_world(view.iHead) * (view.headC + g.point) -- (where it took hold: the glove may still be on its way)
		local neck = view:_world(view.iNeck) * view.bones[view.iNeck].pos
		g.from, g.t0, g.rate, g.right, g.up = press.at, g.tilt, 0, cam.RightVector, cam.UpVector
		g.lever = view.cf:VectorToObjectSpace(at - neck + (cam.Position - at).Unit * 1.2)
		g.scale = 2 * (at - cam.Position).Magnitude * math.tan(math.rad(camera.FieldOfView / 2)) / camera.ViewportSize.Y -- studs a pixel
	end
	local px = (Input.pointer - g.from) * g.scale
	local tilt, far = G.limit(g.t0 + G.turn(g.lever, view.cf:VectorToObjectSpace(g.right * px.X - g.up * px.Y)))
	g.rate += ((tilt - g.tilt).Magnitude / math.max(dt, 1e-3) - g.rate) * math.min(1, dt * 18)
	g.tilt = tilt
	local now = os.clock()
	if g.rate > G.YANK and now - g.yankAt > 1.2 then
		g.yankAt = now
		g.strain = math.min(1, g.strain + G.ROUGH)
		Input.haptic("slap")
		onFuss(view, "yank")
	elseif far > 1.1 and now - (g.creakAt or 0) > 0.35 then -- that is as far as a neck goes
		g.creakAt = now
		Sfx.play("squeeze", h.cf.Position, 0.4, 0.6)
		Input.haptic("tick")
		view:express("wince", 0.4)
	end
end

-- Some customers only stand being bent for so long: then they sit up straight again, hand and all.
local function patience(h, g, dt: number)
	local view = g.view
	local react = view.order.react
	if not react or react.served < R.GATE.squirm then
		return
	end
	local _, far = G.limit(g.tilt)
	if g.wriggle then
		g.wriggle -= dt
		if far < G.CALM then
			g.wriggle, g.strain = nil, 0
			view:express("relaxed", 1)
		elseif g.wriggle <= 0 then
			g.wriggle, g.strain, g.easing = nil, 0, true
			view:express("happy", 0.9)
			Sfx.play("boing", h.cf.Position, 0.5, 1.1)
		end
	elseif g.easing then
		g.tilt = g.tilt:Lerp(ZERO, 1 - math.exp(-dt * 3))
		g.easing = if far < G.CALM * 0.3 then nil else true
	else
		g.strain = G.strain(g.strain, far, G.FUSS[view.personality], dt)
		if g.strain >= 1 then
			g.wriggle = G.WRIGGLE
			onFuss(view, "wriggle")
		end
	end
end

-- A partner's grip, from their last packet.
local function follow(h, seatedView)
	local d = h.hold
	local view = d and os.clock() - h.heardAt < STALE and seatedView(h.chair)
	if not view then
		Grip.release(h)
		return
	end
	local g = h.grip
	if g and (g.fringe or false) ~= d.fringe then -- they changed what they hold
		Grip.release(h)
		g = nil
	end
	if d.fringe then
		if not g or g.view ~= view then
			Grip.release(h)
			Grip.fringe(h, view)
		end
		return
	end
	if not g or g.view ~= view or (g.point - d.point).Magnitude > 0.06 then
		local head, out = view:_world(view.iHead), if d.point.Magnitude > 0.1 then d.point.Unit else Vector3.yAxis
		local hit = view:raycast(head * (view.headC + out * REACH), head:VectorToWorldSpace(out) * -REACH)
		if not hit then
			return
		elseif g and g.view ~= view then
			Grip.release(h)
		end
		attach(h, view, hit, h.wire.LookVector, d.tilt)
		g = h.grip
		g.point = d.point -- (theirs, or a near miss would attach it again every frame)
	end
	g.tilt = d.tilt
end

-- Every frame, after the hands are aimed and before Hands.step. mine = this player's hands, seatedView(chair) -> view | nil.
function Grip.frame(dt: number, mine, views, seatedView)
	local all = Hands.remoteList()
	for _, h in mine do
		table.insert(all, h)
	end
	local sum, count, gathered = {}, {}, {}
	for _, h in all do
		if h.remote then
			follow(h, seatedView)
		end
		local g = h.grip
		if g and (g.view.dead or seatedView(g.view.chair) ~= g.view
			or (g.fringe and math.abs(wrapAngle((g.view.state.spin or 0) - g.view.spin)) > 0.04)) then
			Grip.release(h) -- they left, or the chair turns the fringe away
		elseif g and not h.remote then
			patience(h, g, dt)
		end
		g = h.grip
		if g then
			local view = g.view
			local cf = g.cf
			if g.fringe then
				h.overhead = 1
				cf = g.low:Lerp(cf, math.clamp(view.hair.swing.w, 0, 1.1)) -- the hair goes up with the hand
			elseif not h.remote then
				-- the hand stays on its spot when the chair turns; a spot gone round to the far side is reached over the top
				local head = view:_world(view.iHead)
				local out, eye = head:VectorToWorldSpace(g.point), CameraRig.eyeCFrame().Position - head.Position
				local away = -Vector3.new(out.X, 0, out.Z):Dot(Vector3.new(eye.X, 0, eye.Z).Unit)
				h.overhead = math.clamp(math.max(g.point.Y * 2, away * 2), 0, 1)
			end
			Hands.setTarget(h, view:_world(g.bone) * cf, if h.remote then h.shoulder else shoulderOf(h, view, h.overhead))
			h.pose, h.squeeze, h.jitter = if g.fringe then "grip_clippers" else "grip_head", 0, 0
			if h.glue > 0.6 then -- the hand has arrived
				gathered[view] = gathered[view] or g.fringe
				sum[view], count[view] = (sum[view] or ZERO) + g.tilt, (count[view] or 0) + 1
			end
		end
	end
	for _, view in views do
		view:setHeld(if sum[view] then sum[view] / count[view] else nil) -- two stylists pulling meet halfway
		if view.hair then
			view.hair:hold(gathered[view] == true) -- (every frame, so nobody who drops out of the game leaves it up there)
		end
	end
end

-- After Hands.step: cheeks and jaw give under the fingers (the hair was pressed flat once, in attach).
function Grip.squish(mine)
	local all = Hands.remoteList()
	for _, h in mine do
		table.insert(all, h)
	end
	for _, h in all do
		local g = h.grip
		if g and g.soft and g.view.soft and h.glue > 0.6 then
			for _, tip in TIPS do
				g.view.soft:touch(Hands.attachment(h, tip), if tip == "PalmContact" then 0.16 else 0.11, nil, 0.6)
			end
		end
	end
end

return Grip
