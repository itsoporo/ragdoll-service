-- One unfinished solo day, in the same locked write as the till. Never an instruction from a client.
-- Store only plain data. The shop, Player keys, visit id, rewind history and running effects belong to the old server.
local Shared = game:GetService("ReplicatedStorage").Shared
local State = require(Shared.CustomerState)
local Motion = require(Shared.Motion)
local Config = require(Shared.Config)
local SalonEvents = require(Shared.SalonEvents)
local Room = require(script.Parent.Room)

local Continue = {}

function Continue.solo(s): boolean
	return #s.crew == 1 and s.shift.open and not s.shift.shared and s.mode ~= "compete" and s.shift.chairs == 1
end

local function packOrder(order)
	local copy, scale = table.clone(order), order.look.scale
	copy.look = { scale = { scale.X, scale.Y, scale.Z } }
	for _, k in { "skin", "hair", "eyes", "shirt" } do
		local color = order.look[k]
		copy.look[k] = { color.R, color.G, color.B }
	end
	return copy
end

local function unpackOrder(saved)
	local order = table.clone(saved)
	local look = saved.look
	order.look = { scale = Vector3.new(table.unpack(look.scale)) }
	for _, k in { "skin", "hair", "eyes", "shirt" } do
		order.look[k] = Color3.new(table.unpack(look[k]))
	end
	return order
end

-- Also called inside UpdateAsync on autosaves: snapshot the live chair *at the time of the write*.
-- A bell during a queued write must never pair a paid till with yesterday's unfinished visit.
function Continue.capture(player: Player, profile)
	local s = Room.of(player)
	if not s or profile.demo or not Continue.solo(s) then
		return nil
	end
	local c, shift, t = s.chairs[1], s.shift, Room.now(s)
	local sitting = c and not c.done
	if shift.spawned == 0 or (not sitting and shift.spawned >= shift.size) then
		return nil
	end
	local tl = s.tally[player]
	local record = {
		version = 1, day = shift.n, size = shift.size, spawned = shift.spawned, tier = shift.tier, vip = shift.vip,
		tally = if tl then table.clone(tl) else { cash = 0, served = 0, stars = 0, visits = {} },
		rest = math.max(0, s.stoneAt - t), event = s.shared.event, had = table.clone(shift.had),
	}
	record.tally.visits = table.clone(record.tally.visits)
	if sitting then
		local r, meta = c.react, c.meta and table.clone(c.meta)
		if meta then
			meta.host = nil
		end
		record.chair = {
			order = packOrder(c.order), seed = c.seed, state = State.snapshot(c.state), meta = meta, fresh = c.fresh,
			drained = c.drained, thirstAt = c.thirstAt, thirsty = c.thirsty, zone = c.zone,
			work = c.work[player], gone = c.work.gone, helper = c.helpers[player], age = math.max(0, t - c.arriveAt),
			working = c.workAt and t - c.workAt, mask = c.maskAt and t - c.maskAt, strip = c.stripAt and t - c.stripAt,
			reaction = r and { bonus = r.bonus, boops = r.boops, dizzyTimes = r.dizzyTimes, surprise = r.surprise, slapped = r.slappers[player.UserId] },
		}
	end
	return record
end

local function integer(n, lo, hi)
	return type(n) == "number" and n >= lo and n <= hi and n % 1 == 0
end

-- Build off to one side before replacing anything. Old or incompatible records must not prevent opening the slot.
local function decode(record, s, p, head, visit)
	local tl = record.tally
	assert(record.version == 1 and integer(record.day, 1, 1e8) and integer(record.tier, 1, #Config.SHOP_TIERS))
	-- (the size it was saved with: days get longer or shorter with an update, a half-done one keeps its customers)
	assert(integer(record.size, 1, 12) and integer(record.spawned, 1, record.size))
	assert(type(tl.visits) == "table" and integer(tl.cash, 0, 1e8) and integer(tl.served, 0, record.spawned)
		and #tl.visits == tl.served and integer(tl.stars, 0, tl.served * 5))
	local a, t = record.chair, Room.now(s)
	local stoneAt = t + math.clamp(record.rest, 0, Config.TIME_STONE.rest)
	if not a then
		assert(record.spawned < record.size)
		return nil, stoneAt
	end
	assert(tl.served < record.spawned and integer(a.seed, 1, 2^31))
	local state = State.restore(head, a.state)
	assert(#state.scalp == #state.hair and #state.hair0 == #state.hair)
	local order = unpackOrder(a.order)
	assert(#order.services > 0 and type(order.name) == "string" and order.patience > 0 and a.drained >= 0)
	local meta = a.meta and table.clone(a.meta)
	if meta then
		meta.host = p
	end
	return {
		salon = s, visit = visit, seed = a.seed, order = order, state = state, fresh = a.fresh, meta = meta,
		drained = a.drained, thirstAt = a.thirstAt, thirsty = a.thirsty, zone = a.zone,
		walkAt = t - Motion.IN, arriveAt = t - a.age, waiting = "cover", continued = true,
		work = { [p] = a.work, gone = a.gone }, helpers = { [p] = a.helper }, stuck = {},
		workAt = a.working and t - a.working, maskAt = a.mask and t - a.mask, stripAt = a.strip and t - a.strip,
	}, stoneAt
end

function Continue.restore(record, s, player: Player, head, visit: number)
	local ok, c, stoneAt = pcall(decode, record, s, player, head, visit)
	if not ok then
		warn("[Continue] incompatible solo visit", c)
		return nil
	end
	s.shift = { n = record.day, size = record.size, spawned = record.spawned, tier = record.tier, chairs = 1, open = true, vip = record.vip == true or nil,
		had = if type(record.had) == "table" then record.had else {} }
	if SalonEvents.byId(record.event or "") then
		Room.set(s, "event", record.event) -- the day goes on as it opened
	end
	s.tally[player], s.stoneAt, s.chairs[1] = record.tally, stoneAt, c
	if c then
		Room.loading(s, true) -- no credit for work time on the title or while the head loads
	end
	return c
end

return Continue
