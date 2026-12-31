-- The Time Stone (Config.TIME_STONE): takes the customer in one chair back ten seconds, or to when they sat down if that is later.
-- Goes back: what was done to them (hair, skin, teeth, make-up, nicks, slaps), their patience and thirst, each stylist's share of the
-- work, and what those seconds put on the stylist cards (or one spot could be popped for ever).
-- Never goes back: money, stars, the day, purchases, goals, tips from reactions, the other chairs, a customer who was rung for.
-- Who: anybody working here who has the pass or bought the stone for this save (profile.timeStone); one stone rests for the whole salon.
-- Everybody who sees the chair sees it happen. Not in Compete, not on the first lesson.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local State = require(Shared.CustomerState)
local Stylist = require(Shared.Stylist)
local Passes = require(script.Parent.Passes)
local Room = require(script.Parent.Room)

local Rewind = {}

local STONE = Config.TIME_STONE
local EVERY = 1 -- seconds between two marks
local FIELDS = { "drained", "thirstAt", "thirsty", "zone", "workAt", "maskAt", "stripAt" } -- of the customer record (Shift.seat, Shift.onOp)

-- c.past = {marks = oldest first, tally = {[profile] = what they did to this customer, as a profile Stylist can count on}, snap}
local function past(c)
	c.past = c.past or { marks = {}, tally = {}, snap = nil }
	return c.past
end

-- Shift.onOp, after an op changed the customer.
function Rewind.onOp(c, prof, op, work: number)
	local p = past(c)
	p.snap = nil
	p.tally[prof] = p.tally[prof] or { life = Stylist.clean({}, prof) }
	Stylist.onOp(p.tally[prof], op, work)
end

-- Shift.tick, for a customer in the chair; t = Room.now.
function Rewind.keep(c, t: number)
	local p = past(c)
	local marks = p.marks
	if marks[1] and t - marks[#marks].t < EVERY then
		return
	end
	p.snap = p.snap or State.snapshot(c.state) -- (nobody touched them since the last mark: the same one)
	local mark = { t = t, state = p.snap, work = table.clone(c.work), tally = {} }
	for _, k in FIELDS do
		mark[k] = c[k]
	end
	for prof, x in p.tally do
		mark.tally[prof] = table.clone(x.life)
	end
	table.insert(marks, mark)
	while marks[2] and marks[2].t <= t - STONE.back do
		table.remove(marks, 1)
	end
end

-- A player can return on another save while the same customer is still here.
-- Keep the crew's undo, without reviving the departing stylist's share or card.
function Rewind.left(c, player: Player, prof)
	local p = c.past
	if p then
		p.tally[prof] = nil
		for _, mark in p.marks do
			mark.work.gone = (mark.work.gone or 0) + (mark.work[player] or 0)
			mark.work[player], mark.tally[prof] = nil, nil
		end
	end
end

-- Their order changed (Shift.dropImpossible): what was before that is out of reach.
function Rewind.forget(c)
	c.past = nil
end

-- Time stands still for them: everybody's screen is still running backwards.
function Rewind.held(c): boolean
	return Room.now(c.salon) < (c.heldUntil or 0)
end

function Rewind.owns(player: Player, prof): boolean? -- (may yield; nil = Roblox does not say)
	return prof.timeStone == true or Passes.owns(player, "timeStone")
end

-- Returns true, or false and why not. Shift tells everybody.
function Rewind.use(s, player: Player, chair, visit, profiles, head): (boolean, string?)
	if s.mode == "compete" then -- whatever chair they name, and before Roblox is asked
		return false, "No Time Stone in Compete!"
	end
	local stream = s.stream[player]
	if not stream or not s.chairs[chair] or s.chairs[chair].visit ~= visit then
		return false, "Nobody to rewind here."
	end
	local prof = profiles[player]
	local owns = Rewind.owns(player, prof)
	if owns == nil then
		return false, "Roblox isn't answering. Try again in a moment."
	elseif not owns then
		return false, "You don't have the Time Stone."
	elseif s.stream[player] ~= stream or profiles[player] ~= prof or s.shared.paused or s.loading then
		return false -- left while Roblox was asked
	elseif s.mode == "compete" then
		return false, "No Time Stone in Compete!"
	end
	local c, t = s.chairs[chair], Room.now(s)
	local mark = c and c.past and c.past.marks[1]
	if not mark or c.visit ~= visit or c.done or c.order.tutorial then
		return false, if c and c.order.tutorial then "Not in your first lesson." else "Nobody to rewind here."
	elseif t < s.stoneAt then
		return false, "The Time Stone needs " .. math.ceil(s.stoneAt - t) .. " more seconds."
	end
	c.state = State.restore(head, mark.state)
	for _, k in FIELDS do
		c[k] = mark[k]
	end
	c.work, c.order.thirsty = mark.work, mark.thirsty or nil
	for p in s.present do
		local x = c.past.tally[profiles[p]]
		if x then
			local life, was = Stylist.life(profiles[p]), mark.tally[profiles[p]] or {}
			for k, n in x.life do
				life[k] -= n - (was[k] or 0)
			end
		end
	end
	if c.react then
		c.react.lastSpin = c.state.spin or 0 -- the chair jumping back is not somebody spinning it
	end
	c.past = nil
	c.heldUntil, s.stoneAt = t + STONE.show, t + STONE.rest
	return true
end

return Rewind
