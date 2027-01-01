-- The stage of Nap Raid (rules: Shared.NapRaid; client/AfterHours runs the round): a real customer asleep in our own chair, on this client alone,
-- with three things sticking out of their hair. One glove pulls, the other holds the pile. What counts is worked out by the rules from the holds;
-- here it is only drawn, and heard: the snoring stops, the sleeper's eye opens, the hair gets tight, and out it pops.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("NapRaid"))
local Looks = require(Shared:WaitForChild("Looks"))
local Net = require(Shared:WaitForChild("Net"))
local Orders = require(Shared:WaitForChild("Orders"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Fx = require(script.Parent:WaitForChild("Fx"))
local Hands = require(script.Parent:WaitForChild("Hands"))
local Input = require(script.Parent:WaitForChild("Input"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Voice = require(script.Parent:WaitForChild("Voice"))

local V = Vector3.new
local ZERO, ONE, IDENT = Vector3.zero, Vector3.one, CFrame.identity
local BIG = { classic = true, long = true, curly = true, spiky = true, mullet = true } -- hair that hides something
-- What comes out of it, one list a depth: {longest side in studs, models}. "Mesh:tag" = a piece of a mesh of Shared.meshes, else a decor design.
local THINGS = {
	{ 1.05, "LostProperty:remote", "LostProperty:shoe", "LostProperty:sandwich" },
	{ 1.2, "prickle_pal", "missing_tooth", "mushroom_mug" },
	{ 1.4, "goldie", "five_more_minutes", "king_kipper" },
	{ 1.5, "little_wave", "picnic_portable", "water_lily" },
}
local KINDS = { low = 1, mid = 2, high = 3 } -- how many of each list this device builds
-- where they sit, as a way out of the head (the customer faces -Z, so +X is on the left of the picture), and which way they stand;
-- k = their size there (right on top there is the least room under the edge of the screen)
local SEATS = {
	{ at = V(0.72, 0.68, -0.15), up = V(0.72, 0.8, -0.12) },
	{ at = V(0, 0.98, -0.2), up = V(0, 1, -0.1), k = 0.85 },
	{ at = V(-0.72, 0.68, -0.15), up = V(-0.72, 0.8, -0.12) },
}
local RAYS = { { 0, 0 }, { 0.14, 0.08 }, { -0.14, -0.06 }, { -0.05, 0.16 }, { 0.06, -0.14 } }
local IN, OUT = 0.6, 0.88 -- how much of a thing shows before it is pulled, and right before it pops
local CLOSED, LOWER, WIDE = math.rad(-78), math.rad(22), math.rad(18) -- lids
local SNORE = 2.3 -- seconds from one to the next
local PILE = 0.42 -- size of a thing on the pile, of what it was
local SHOWN = 9 -- of the pile; the ones under it are somewhere in there
local FLIGHT = 0.5 -- seconds from the hair to the pile
local DEEP = 3.4 -- studs in front of the camera: the glove with the pile
local TAUT = Color3.fromRGB(255, 92, 84)
local MUTTER = { "Zzz... not my turn...", "Zzz... mind the ears...", "Mmf... who's there?", "Zzz... that tickles...", "Zzz... five more minutes..." }

local Stage = {} -- palmAt(hand, palm, along, back): client/AfterHours puts it here

local function ramp(from: number, to: number, x: number): number
	return math.clamp((x - from) / (to - from), 0, 1)
end

-- Y along `up`, its front (-Z) at whoever stands in front of the chair.
local function stand(at: Vector3, up: Vector3): CFrame
	local y = up.Unit
	local z = (Vector3.zAxis - y * y.Z).Unit
	return CFrame.fromMatrix(at, y:Cross(z), y, z)
end

----------------------------------------------------------------------------------------------------
-- Things. A kind = {parts = {{part, size, at = its middle}}, foot = the middle of its underside, high, k = the scale it is used at}; a copy of
-- one on the stage = {kind, parts, k = the scale its parts have now}.

local function kind(name: string, long: number)
	local parts, lo, hi = {}, ONE * math.huge, ONE * -math.huge
	if string.find(name, ":", 1, true) then
		local part = require(script.Parent:WaitForChild("Surprises")).prop(name)
		if part then
			parts[1] = { part = part:Clone(), at = -part.PivotOffset.Position }
		end
	else
		for _, piece in require(script.Parent:WaitForChild("DecorView")).pieces(name) or {} do
			table.insert(parts, { part = piece.part, at = piece.center.Position })
		end
	end
	if #parts == 0 then
		return nil
	end
	for _, p in parts do
		p.size = p.part.Size
		p.part.Anchored, p.part.CanCollide, p.part.CanQuery, p.part.CanTouch, p.part.CastShadow = true, false, false, false, false
		lo, hi = lo:Min(p.at - p.size / 2), hi:Max(p.at + p.size / 2)
	end
	local size = hi - lo
	return { parts = parts, foot = V((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2), high = size.Y, k = long / math.max(size.X, size.Y, size.Z) }
end

local function copy(from, parent: Instance)
	local parts = {}
	for i, p in from.parts do
		parts[i] = p.part:Clone()
		parts[i].Parent = parent
	end
	return { kind = from, parts = parts, k = 1 }
end

local function drop(thing)
	for _, part in thing.parts do
		part:Destroy()
	end
end

-- Its underside at `at`, k = the scale of the whole of it.
local function put(thing, at: CFrame, k: number)
	k = math.max(k, 0.02)
	local sized = math.abs(thing.k - k) > 1e-3
	for i, p in thing.kind.parts do
		if sized then
			thing.parts[i].Size = p.size * k
		end
		thing.parts[i].CFrame = at * CFrame.new((p.at - thing.kind.foot) * k)
	end
	thing.k = if sized then k else thing.k
end

----------------------------------------------------------------------------------------------------
-- Building it

local function seat(view, want)
	local P, N, scalp = view.decoded.positions, view.decoded.normals, view.state.scalp
	local way, best, near = want.at.Unit, 1, -2
	for cell, v in scalp do
		local d = N[v].Unit:Dot(way)
		if d > near then
			best, near = cell, d
		end
	end
	local base, out = P[scalp[best]], N[scalp[best]].Unit
	local top, lay = view:hairDepth(scalp[best]), stand(base, out)
	for _, r in if view.hair then RAYS else {} do -- on top of the locks, not of the skin
		local at = view.hair:hit(lay * V(r[1], 1.5, r[2]), -out)
		top = if at then math.max(top, (at - base):Dot(out)) else top
	end
	return { at = base + out * math.min(top, 0.9), out = out, up = want.up.Unit, k = want.k or 1 }
end

-- On top of the sleeper's own bones, every frame of theirs: asleep, listening or looking.
local function pose(stage)
	local view = stage.view
	local t, shake = view.t, if stage.calm then 0 else 1
	local deep = stage.breath * stage.deep
	for _, e in view.bones do
		local n = e.name
		if not e.anim then
			continue
		elseif n == "LidUpperL" or n == "LidUpperR" then
			local open = stage.lids[if n == "LidUpperL" then 1 else 2]
			e.tr = V(CLOSED * (1 - open) + WIDE * open + shake * stage.wake * (1 - open) * math.sin(t * 31) * 0.09, 0, 0)
		elseif n == "LidLowerL" or n == "LidLowerR" then
			e.tr = V(LOWER * (1 - stage.lids[if n == "LidLowerL" then 1 else 2]), 0, 0)
		elseif n == "Jaw" then
			e.tr = V(-0.1 * deep - 0.5 * stage.yell, 0, 0)
		elseif n == "Nose" then
			e.tr += V(0, 0, shake * stage.wake * math.sin(t * 24) * 0.12)
		elseif n == "Chest" then
			e.tr += V(0.05 * deep, 0, 0)
			e.tp += V(0, 0.03 * deep + 0.35 * stage.yell, 0) + stage.pull * 0.08
		elseif n == "Neck" or n == "Head" then
			e.tr += (stage.turn + V(0, 0, shake * math.sin(t * 42) * 0.03 * stage.tremble)) * (if n == "Neck" then 0.4 else 0.6)
		end
	end
end

function Stage.build()
	local CustomerView = require(script.Parent:WaitForChild("CustomerView"))
	local seed, look
	repeat -- plenty of hair, and eyes one can see
		seed = math.random(1, 1000000)
		look = Looks.get(seed)
	until BIG[look.hair] and not look.glasses
	local order = Orders.generate(Random.new(seed), { starter = true }, false)
	order.personality = "chill" -- (a sleepy one snores and jolts when they feel like it)
	local view = CustomerView.new(CameraRig.chair(), { order = order, seed = seed })
	if not view then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "AfterHours", workspace
	-- lids = how far each eye is open; breath, deep = a snore and how much of it shows; wake = the twitching; yell; turn, pull, tremble = the head under the hand
	local stage = {
		view = view, folder = folder, kinds = { {}, {}, {}, {} }, calm = GuiService.ReducedMotionEnabled, hair = order.look and order.look.hair or Color3.fromRGB(90, 60, 40),
		lids = { 0, 0 }, breath = 0, deep = 1, wake = 0, yell = 0, turn = ZERO, pull = ZERO, tremble = 0, slots = {}, pile = {}, loose = {}, distance = CameraRig.distance(),
	}
	view.droop = 0.6
	local under = view.onTargets
	view.onTargets = function(dt)
		if under then
			under(dt)
		end
		pose(stage)
	end
	for i = 1, KINDS[Quality.tier] do
		for depth, list in THINGS do
			table.insert(stage.kinds[depth], (kind(list[i + 1], list[1])))
		end
	end
	local some
	for _, list in stage.kinds do
		some = some or list[1]
	end
	local strand = require(script.Parent:WaitForChild("Surprises")).prop("GumStrand")
	if not (some and strand) then
		Stage.free(stage)
		return nil
	end
	for _, list in stage.kinds do -- (a depth there was no memory for borrows one)
		list[1] = list[1] or some
	end
	stage.strand = { part = strand, size = strand.Size, off = -strand.PivotOffset.Position }
	for i, want in SEATS do
		stage.slots[i] = { seat = seat(view, want), locks = {} }
	end
	-- the bubble at their nose: it breathes with them
	local ball = Instance.new("Part")
	ball.Name, ball.Shape, ball.Material, ball.Color, ball.Transparency = "Bubble", Enum.PartType.Ball, Enum.Material.SmoothPlastic, Color3.fromRGB(196, 236, 255), 0.35
	ball.Anchored, ball.CanCollide, ball.CanQuery, ball.CanTouch, ball.CastShadow = true, false, false, false, false
	ball.Parent = folder
	stage.ball = ball
	return stage
end

local function quiet(stage)
	if stage.snore then
		stage.snore:Destroy()
		stage.snore = nil
	end
	Sfx.loop("mask_spread", false)
end

local function clear(stage)
	for _, slot in stage.slots do
		if slot.thing then
			drop(slot.thing)
		end
		for _, part in slot.locks do
			part:Destroy()
		end
		slot.thing, slot.locks = nil, {}
	end
	for _, list in { stage.pile, stage.loose } do
		for _, thing in list do
			drop(thing)
		end
		table.clear(list)
	end
end

function Stage.free(stage)
	quiet(stage)
	clear(stage)
	for _, list in stage.kinds do
		for _, from in list do
			for _, p in from.parts do
				p.part:Destroy()
			end
		end
	end
	stage.folder:Destroy()
	stage.view:destroy()
	CameraRig.setDistance(stage.distance)
	CameraRig.setHeight(0.45)
end

-- The result is up: nothing is drawn, moves or costs anything.
function Stage.rest(stage)
	quiet(stage)
	stage.view.resting, stage.view.model.Parent, stage.folder.Parent = true, nil, nil
end

-- The next thing of slot i: bigger than the last one.
local function plant(stage, i: number, born: number)
	local slot, n, things = stage.slots[i], stage.round.slots[i].n, stage.round.plan.things[i]
	local list = stage.kinds[math.min(n + 1, #THINGS)]
	slot.thing = copy(list[(things[n % #things + 1] - 1) % #list + 1], stage.folder)
	slot.born, slot.stretch, slot.v = born, 0, 0
end

function Stage.reset(stage, r)
	clear(stage)
	stage.view.resting, stage.view.model.Parent, stage.folder.Parent = nil, workspace, workspace
	stage.round, stage.heard = r.round, 0 -- heard = how much of the round's log is on the screen
	stage.down, stage.fresh, stage.pick = false, false, 2 -- the button; not used yet; the slot the glove is at
	stage.turn, stage.pull, stage.tremble, stage.wake, stage.yell, stage.lids = ZERO, ZERO, 0, 0, 0, { 0, 0 }
	stage.stare, stage.snoreAt, stage.over, stage.state = 0, 0, nil, nil -- stare = until when they look round, in seconds of the round
	stage.sway, stage.swing, stage.creak, stage.steps = 0, 0, 0, 0
	for i = 1, Rules.SLOTS do
		plant(stage, i, -10)
	end
	CameraRig.setDistance(1)
	CameraRig.setHeight(0.3)
end

----------------------------------------------------------------------------------------------------
-- The button

local function send(r, x: number, y: number?): boolean
	local t = os.clock() - r.t0
	if not Rules.act(r.round, t, x, y) then
		return false
	end
	Net.get().AfterHit:FireServer(r.id, t, x, y)
	return true
end

function Stage.press(stage, _r)
	stage.down, stage.fresh = true, true
end

function Stage.release(stage, r)
	stage.down = false
	local hold = stage.round and stage.round.hold
	if hold and r.phase == "play" and send(r, hold.slot, 0) then
		Sfx.play("squeeze", stage.slots[hold.slot].at, 0.25, 0.9)
	end
end

-- TIPTOE OUT, and B.
function Stage.out(_stage, r)
	send(r, 0)
end

----------------------------------------------------------------------------------------------------
-- What happened

-- Big words beside the face for a while (client/AfterHours takes them away).
local function say(r, words: string, secs: number)
	if r.phase ~= "play" then
		return
	end
	r.ui.say(words)
	r.saying = os.clock() + secs
end

local function happened(stage, r, e)
	local slot, view, now = stage.slots[e.slot], stage.view, os.clock()
	local at = slot.at or view:headPosition()
	if e.what == "pop" then
		local thing, up = slot.thing, slot.way or Vector3.yAxis
		thing.from, thing.born, thing.was, thing.spin = slot.cf or CFrame.new(at), now, thing.k, if e.slot == 1 then 1 else -1
		table.insert(stage.pile, thing)
		if #stage.pile > SHOWN then
			drop(table.remove(stage.pile, 1))
		end
		plant(stage, e.slot, now)
		local p = workspace.CurrentCamera:WorldToViewportPoint(at)
		r.ui.float(Vector2.new(p.X, p.Y), "+" .. e.pts, if e.pts > 3 then Ui.C.star else Ui.C.white)
		Sfx.play("whoosh", at, 0.4, 1.2)
		Fx.burst("hair", at, if e.loud then 18 else 8, up, stage.hair)
		if e.loud then
			Sfx.play("pop", at, 1, 0.8)
			Sfx.play("suction_pop", at, 1, 0.9)
			Sfx.play("boing", at, 0.6, 1.2)
			Fx.burst("stars", at, 14)
			view:push(at, up * -14)
			Input.haptic("slap")
			if not stage.calm then
				CameraRig.shake(0.45)
				Hands.hitstop(70)
			end
			say(r, Ui.translate("TOO LOUD!"), 1)
		else
			Sfx.play("pop", at, 0.5, 1.15 + 0.05 * math.min(#stage.pile, 8))
			Fx.burst("sparkle", at, 6)
			view:push(at, up * -4)
			Input.haptic("popPerfect")
			if e.pts > 1 then
				Sfx.play("ding", nil, 0.35, 1 + 0.1 * e.pts)
			end
		end
	else
		Input.haptic("slap")
		if not stage.calm then
			CameraRig.shake(0.3)
		end
		say(r, Ui.translate("CAUGHT!"), 1)
	end
	if e.what == "caught" or e.loud then -- a stir
		stage.stare = math.max(stage.round.free, stage.stare)
		if not stage.round.over then
			view:vocal("gasp", 0.8)
			task.delay(0.5, function()
				if not view.dead and not stage.over then
					Voice.say(view, MUTTER[math.random(#MUTTER)], 1.2)
				end
			end)
		end
	end
end

-- The round is over: the words for it, and for how many seconds there is something to see.
function Stage.ending(stage, _r): (string, number)
	local how, now, view = stage.round.over, os.clock(), stage.view
	quiet(stage)
	stage.over = { how = how, at = now }
	if how ~= "woke" then -- tiptoed out, or out of time
		Sfx.play("ding", nil, 0.5, 1.3)
		return Ui.translate(if how then "SNUCK OUT!" else "TIME! OUT WE GO!"), 1.5
	end
	local top = view:headPosition() + V(0, 1, 0)
	Voice.yell(view)
	Sfx.play("boing", top, 0.7, 0.8)
	Input.haptic("slap")
	if not stage.calm then
		CameraRig.shake(0.9)
		CameraRig.punch(6)
	end
	Fx.burst("stars", top, 20)
	Fx.burst("hair", top, 26, Vector3.yAxis, stage.hair)
	-- half the pile goes up in the air, and so does what was still in the hair
	local function fly(thing, from: CFrame)
		thing.from, thing.born, thing.spin = from, now, math.random() * 16 - 8
		thing.v = V(math.random() * 7 - 3.5, 7 + math.random() * 4, 0) + view.cf.LookVector * (1 + math.random() * 2)
		table.insert(stage.loose, thing)
	end
	for _ = 1, #stage.pile // 2 do
		local thing = table.remove(stage.pile)
		fly(thing, thing.cf or thing.from)
	end
	for _, slot in stage.slots do
		if slot.thing and slot.cf then
			fly(slot.thing, slot.cf)
			slot.thing = nil
		end
		for _, part in slot.locks do
			part.Transparency = 1
		end
	end
	return Ui.translate("THEY WOKE UP!"), 2
end

-- How it ended, for the result.
function Stage.ended(stage): string
	return Ui.translate(if stage.round.over == "woke" then "They woke up, and half of it fell. Tiptoe out in time!" else "Nobody woke up. All of it is out!")
end

----------------------------------------------------------------------------------------------------
-- Every frame

-- Thumb and finger at `tips`. The arm comes from above: the face stays free.
local function pinchAt(h, middle: Vector3, tips: Vector3, along: Vector3, back: Vector3)
	local rot = CFrame.lookAlong(ZERO, along, back)
	local off = (Hands.workOffset(h, "IndexTip") + Hands.workOffset(h, "ThumbTip")) / 2
	h.keep, h.overhead = 0, 1
	Hands.setTarget(h, CFrame.new(tips - rot:VectorToWorldSpace(off)) * rot, Hands.overhead(CameraRig.eyeCFrame(), h.left, middle))
end

-- The slot nearest to the pointer, on the screen: wherever one taps, something is meant.
local function nearest(stage, aim: Vector2): number
	local cam, best, near = workspace.CurrentCamera, stage.pick, math.huge
	for i, slot in stage.slots do
		if slot.at then
			local p = cam:WorldToViewportPoint(slot.at)
			local d = (Vector2.new(p.X, p.Y) - aim).Magnitude - (if i == stage.pick then 12 else 0) -- (it sticks a little)
			if d < near then
				best, near = i, d
			end
		end
	end
	return best
end

-- Locks of hair that hold on: thinner and redder the tighter they are.
local function strands(stage, slot, root: CFrame, body: CFrame, high: number, tight: number, shown: boolean)
	for k, x in { -0.4, -0.2, 0, 0.2, 0.4 } do
		local part = slot.locks[k]
		if not part then
			part = stage.strand.part:Clone()
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
			part.Parent = stage.folder
			slot.locks[k] = part
		end
		part.Transparency = if shown then 0 else 1
		if shown then
			local z = -0.3 + math.abs(x) * 0.5
			local a, b = root * V(x * 1.2, -0.1, z), body * V(x * 0.7, high * (0.62 - 0.05 * k % 0.1), z)
			local wide = 0.13 - 0.05 * tight
				local scale = V(wide, math.max((b - a).Magnitude, 0.05), wide)
			part.Color = stage.hair:Lerp(TAUT, tight * 0.5)
			part.Size = stage.strand.size * scale
			part.CFrame = stand(a, b - a) * CFrame.new(stage.strand.off * scale)
		end
	end
end

-- The sleeper: what they do, heard and seen. Returns it, how far into it they are (0 to 1).
local function sleeper(stage, r, t: number, dt: number, playing: boolean): (string, number)
	local view, round, now = stage.view, stage.round, os.clock()
	local woke, staring = stage.over ~= nil and stage.over.how == "woke", playing and t < stage.stare
	local state, u, look = "sleep", 0, nil
	if woke or staring then
		state, u = "look", 1
	elseif playing then
		state, u, look = Rules.asleep(round.plan, t)
		u = if look then u / (if state == "tell" then look.tell else 0.2) else 0
	end
	if state ~= stage.state then
		if state == "sleep" then
			stage.snoreAt = now
		elseif stage.snore then -- cut off in the middle of it
			stage.snore:Destroy()
			stage.snore = nil
		end
		if state == "look" and not woke then
			Sfx.play("boop", view:headPosition(), 0.6, 0.8)
			stage.eye = if stage.eye == 1 then 2 else 1
		elseif state == "tell" and round.plan.easy and look then
			say(r, Ui.translate("STOP!"), look.tell + 0.4)
		end
		stage.state = state
	end
	if state == "sleep" and now >= stage.snoreAt and not stage.over then
		stage.snoreAt, stage.inhale = now + SNORE, now
		stage.snore = Sfx.play("snore", view:headPosition(), 0.7, 0.95)
	end
	stage.breath = math.sin(math.clamp((now - (stage.inhale or now)) / SNORE, 0, 1) * math.pi) ^ 2
	local function ease(from: number, to: number, rate: number): number
		return from + (to - from) * (1 - math.exp(-dt * rate))
	end
	local both = if woke then 1 elseif staring then 0.55 else 0
	for i = 1, 2 do -- one eye for a look round, both for a stir
		stage.lids[i] = ease(stage.lids[i], if state == "look" and stage.eye == i then 1 else both, if state == "look" then 26 else 12)
	end
	stage.wake = ease(stage.wake, if state == "tell" then 1 else 0, 20)
	stage.deep = ease(stage.deep, if state == "sleep" then 1 else 0, 10)
	stage.yell = ease(stage.yell, if woke and now - stage.over.at < 1.1 then 1 else 0, 18)
	view.droop = ease(view.droop, if woke then 0 elseif state == "sleep" then 0.62 elseif state == "tell" then 0.4 else 0.25, 9)
	local nose = view:_world(view.boneIndex.Nose or view.iHead) * view.decoded.points.noseTip
	local big = if state == "sleep" then 0.16 + 0.34 * stage.breath elseif state == "tell" then 0.3 * (1 - 0.7 * u) else 0
	stage.ball.Transparency = if big > 0 then 0.35 else 1
	stage.ball.Size = ONE * math.max(big, 0.05)
	stage.ball.CFrame = CFrame.new(nose + view.cf.LookVector * (big * 0.45) - V(0, big * 0.3, 0))
	return state, math.min(u, 1)
end

-- The pile on the other glove, the ones on their way to it, and the ones that fly about.
local function heap(stage, parked, tall: number, leaving: number, step: number)
	local cam, now, calm = workspace.CurrentCamera, os.clock(), stage.calm
	if not calm then
		stage.swing += (-stage.sway * 60 - stage.swing * 3 + math.noise(now * 0.9) * 9 + (if leaving > 0 then math.sin(now * 11) * 14 else 0)) * step
		stage.sway = math.clamp(stage.sway + stage.swing * step, -0.5, 0.5)
	end
	local total, up = 0, 0
	for _, thing in stage.pile do
		total += thing.kind.high * thing.kind.k * PILE
	end
	local squash = math.min(1, 1.15 * tall / math.max(total, 1e-3)) -- a full one still fits on the screen
	local base = cam.CFrame.Rotation + Hands.palmPosition(parked)
	for n, thing in stage.pile do
		local k, lean = thing.kind.k * PILE * (0.6 + 0.4 * squash), stage.sway * n * 0.12
		local goal = base * CFrame.new(math.sin(lean) * up, math.cos(lean) * up, 0) * CFrame.Angles(0, math.pi + n * 0.7, -lean)
		up += thing.kind.high * thing.kind.k * PILE * squash * 0.92
		local since = now - thing.born
		local a = since / FLIGHT
		if a < 1 then -- out of the hair in an arc, over once, and down on the pile
			local b = a * a * (3 - 2 * a)
			local p = thing.from.Position:Lerp(goal.Position, b) + cam.CFrame.UpVector * (math.sin(a * math.pi) * 1.1)
			thing.cf = CFrame.new(p) * (if calm then goal.Rotation else thing.from.Rotation:Lerp(goal.Rotation, b) * CFrame.Angles(0, 0, thing.spin * 2 * math.pi * b))
			put(thing, thing.cf, thing.was * (1 - b) + k * b + (if calm then 0 else 0.25 * thing.was * math.sin(a * math.pi)))
			continue
		elseif not thing.landed then
			thing.landed = true
			stage.swing += 1.6 * (if n % 2 == 0 then 1 else -1)
			Sfx.play("drop", nil, 0.3, 1.5)
		end
		thing.cf = goal
		put(thing, goal, k * (1 + (if calm then 0 else math.exp(-(since - FLIGHT) * 9) * 0.25)))
	end
	for _, thing in stage.loose do
		local a = now - thing.born
		local over = if calm then 0 else a * thing.spin
		thing.cf = CFrame.new(thing.from.Position + thing.v * a - V(0, 13 * a * a, 0)) * thing.from.Rotation * CFrame.Angles(over, 0, over * 0.7)
		put(thing, thing.cf, thing.k)
	end
end

function Stage.frame(stage, r, dt: number, active, parked)
	local view, round, now, calm = stage.view, stage.round, os.clock(), stage.calm
	local t, step = now - r.t0, math.min(dt, 0.05)
	local playing = r.phase == "play" and t >= 0
	local cam = workspace.CurrentCamera
	local side = if active.left then -1 else 1 -- of the screen: the glove that pulls, and the sleeper's eye
	CameraRig.setZoom(view.cf * (view.headC + V(0, 2.55, 0)), 0.45, nil, true) -- (low in the picture: there is a lot on top of them)

	if playing then
		Rules.run(round, t)
		if not round.hold then
			stage.pick = nearest(stage, r.aim)
			if stage.down and stage.fresh then
				if send(r, stage.pick, 1) then
					stage.fresh = false
					Sfx.play("grab", stage.slots[stage.pick].at, 0.5, 1.3)
					Input.haptic("grab")
				elseif round.free - t > 0.3 then
					stage.fresh = false -- they are looking round: it takes a new press
				end
			end
		end
	end
	while stage.heard < #round.log do
		stage.heard += 1
		happened(stage, r, round.log[stage.heard])
	end
	local state, u = sleeper(stage, r, t, dt, playing)
	local woke = stage.over ~= nil and stage.over.how == "woke"
	local glove = Hands.attachment(active, "IndexTip")
	view:lookAt(if woke then cam.CFrame.Position else glove)

	-- what is in the hair
	local head, hold = view:_world(view.iHead), round.hold
	local turn, pull, tremble, gauge = ZERO, ZERO, 0, nil
	for i, slot in stage.slots do
		local thing, s = slot.thing, slot.seat
		if not thing then
			continue
		end
		local p, tight = Rules.look(round, i, math.max(t, 0))
		local mine = hold ~= nil and hold.slot == i
		local goal = if mine then 1 else 0
		if calm then
			slot.stretch = goal
		else -- it stretches under the hand and wobbles back
			for _ = 1, 4 do
				slot.v += ((goal - slot.stretch) * 420 - slot.v * (if mine then 22 else 9)) * step / 4
				slot.stretch += slot.v * step / 4
			end
		end
		local g = ramp(0, 0.45, now - slot.born) - 1
		local grown = if calm then 1 else 1 + 2.2 * g ^ 3 + 1.2 * g ^ 2 -- up out of the hair, a little too far
		local k = thing.kind.k * s.k * (0.78 + 0.22 * p) * (0.25 + 0.75 * grown)
		local high, shown = thing.kind.high * k, (IN + (OUT - IN) * p) * grown
		local jitter = if calm or not mine then 0 else math.sin(now * 57) * (0.25 + 0.75 * tight)
		slot.cf = head * stand(s.at, s.up) * CFrame.Angles(jitter * 0.03, 0, jitter * 0.05) * CFrame.new(0, high * (shown - 1) + 0.1 * slot.stretch, 0)
		slot.way = head:VectorToWorldSpace(s.up)
		slot.at = (slot.cf * CFrame.new(0, high * 0.86, 0)).Position -- where one takes hold of it
		put(thing, slot.cf, k)
		strands(stage, slot, head * stand(s.at, s.out), slot.cf, high, tight, p > 0.02 or mine)
		if mine then
			turn = (s.at - view.bones[view.iNeck].pos).Unit:Cross(s.up) * (if calm then 0.06 else 0.16 + 0.14 * p)
			pull, tremble = s.up, tight
			Sfx.loop("mask_spread", true, slot.at)
			Sfx.loopLevel("mask_spread", 0.08 + 0.45 * tight, 0.8 + 0.9 * tight)
			stage.creak -= dt
			if stage.creak <= 0 then -- closer together and higher as the hair gets tight
				stage.creak = 0.34 - 0.22 * tight
				Sfx.play("squeeze", slot.at, 0.12 + 0.3 * tight, 1 + tight)
				Input.haptic("tick")
			end
			if view.hair and not calm then
				view.hair:blow(slot.way, 0.1 + 0.4 * tight)
			end
		end
		if i == stage.pick and playing and (mine or p > 0.02) then -- at its foot, and out to its side
			local q = cam:WorldToViewportPoint((slot.cf * CFrame.new(0, high * (1 - shown), 0)).Position)
			gauge = { at = Vector2.new(q.X + (i - 2) * cam.ViewportSize.Y * 0.2, q.Y), p = p, tight = tight }
		end
	end
	if not hold then
		Sfx.loop("mask_spread", false)
	end
	local soft = 1 - math.exp(-dt * 12)
	stage.turn, stage.pull = stage.turn:Lerp(turn, soft), stage.pull:Lerp(pull, soft)
	stage.tremble += (tremble - stage.tremble) * soft

	-- one glove on the thing, or over it
	local middle, leaving = view:headPosition(), if stage.over and not woke then now - stage.over.at else 0
	local right, calmly, at = cam.CFrame.RightVector, -cam.CFrame.LookVector, stage.slots[stage.pick]
	Hands.fadeGhost(active, if hold or stage.over then 0 else 0.25, dt)
	Hands.setPose(active, if hold then "pinch" else "hover")
	if at.at and not stage.over then
		pinchAt(active, middle, at.at + at.way * (if hold then 0 elseif calm then 0.35 else 0.35 + 0.05 * math.sin(now * 3)), -at.way, calmly)
	else
		pinchAt(active, middle, middle + V(0, if woke then 3.6 else 2.6, 0) + right * (side * (1.2 + 3 * leaving)), -Vector3.yAxis, calmly)
	end
	-- the other one low in the corner with the pile; on tiptoe it hops out of the picture
	local tall = math.tan(math.rad(cam.FieldOfView) / 2) * DEEP
	local x, y = -side * math.min(tall * cam.ViewportSize.X / math.max(cam.ViewportSize.Y, 1) * 0.74, tall * 1.5), -0.66 * tall
	if leaving > 0 then
		x -= side * leaving * tall * 1.1
		y += if calm then 0 else math.abs(math.sin(leaving * 11)) * 0.12 * tall
		if math.floor(leaving * 3.5) ~= stage.steps then
			stage.steps = math.floor(leaving * 3.5)
			Sfx.play("pick", nil, 0.5, 0.7 + 0.1 * (stage.steps % 2))
		end
	end
	Stage.palmAt(parked, (cam.CFrame * CFrame.new(x, y, -DEEP)).Position, cam.CFrame.LookVector, -cam.CFrame.UpVector)
	parked.overhead = 0 -- (it was the other one a moment ago, if they swapped)
	Hands.fadeGhost(parked, 0, dt)
	Hands.setPose(parked, "rest_open")
	heap(stage, parked, tall, leaving, step)

	if r.phase == "play" and not stage.over then
		local cheek, c, tip = cam:WorldToViewportPoint(middle + right * (side * 1.5)), cam:WorldToViewportPoint(middle), cam:WorldToViewportPoint(glove)
		local way = Vector2.new(tip.X - cheek.X, tip.Y - c.Y)
		r.ui.raid({
			on = playing, side = side, cheek = Vector2.new(cheek.X, c.Y), state = state, u = u, breath = stage.breath, stirs = round.stirs, score = round.score, pull = gauge,
			pupil = if way.Magnitude > 1 then way.Unit else Vector2.zero,
		})
	end
end

----------------------------------------------------------------------------------------------------
-- The card's film: a tug, a stop, another tug, and out it comes. Yields; returns step(seconds, the glove).
function Stage.film(stage, film)
	local view, world = stage.view, film.world
	task.wait(0.35) -- (asleep by then, hair where it belongs)
	local head, front, middle = view:_world(view.iHead), view.cf, view:headPosition()
	local lay = head * stand(stage.slots[2].seat.at, stage.slots[2].seat.up)
	local face = require(script.Parent:WaitForChild("HudCover")).snapshot(view.model)
	if not face then -- no memory for the copy: the card does without
		return function() end
	end
	face.Parent = world
	local rest, neck = face:GetPivot(), CFrame.new(middle - V(0, 1.2, 0))
	local thing = copy(stage.kinds[2][1], world)
	local from = middle + front.LookVector * 7 + V(0, 1, 0)
	film.view.CurrentCamera.CFrame = CFrame.lookAt(from, middle + V(0, 0.75, 0))
	film.view.LightDirection = (middle - from - V(0, 3, 0)).Unit
	local glove, done = nil, nil
	return function(t: number, active)
		if not glove then
			glove = film.glove(active, "pinch")
		end
		local u = t % 3.6
		local p, out = 0.45 * ramp(0.4, 1, u) + 0.55 * ramp(1.9, 2.5, u), math.max(0, u - 2.5)
		local tug = if (u > 0.4 and u < 1) or (u > 1.9 and u < 2.5) then 1 else 0
		local k = thing.kind.k * 1.15
		local high = thing.kind.high * k
		local at = lay * CFrame.new(0, high * (IN + (OUT - IN) * p - 1) + 1.1 * ramp(0, 0.3, out), 0) * CFrame.Angles(0, 0, tug * math.sin(t * 50) * 0.04)
		put(thing, at, k * (1 - ramp(0.8, 1.05, out)))
		local rot = CFrame.lookAlong(ZERO, (V(0, -1, 0) - front.RightVector * 0.5).Unit, front.LookVector)
		glove.model:PivotTo(CFrame.new((at * CFrame.new(0, high * 0.86, 0)).Position - rot:VectorToWorldSpace(glove.pinch)) * rot)
		face:PivotTo(neck * CFrame.Angles(0, 0, tug * 0.05 * math.sin(t * 9)) * neck:Inverse() * rest)
		local beat = if u >= 2.5 then "+2" elseif u >= 1.05 and u < 1.9 then "STOP!" else ""
		if beat ~= done then
			done = beat
			film.hit(if beat == "STOP!" then Ui.translate(beat) else beat)
		end
	end
end

return Stage
