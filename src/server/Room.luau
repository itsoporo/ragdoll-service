-- The salons on this server: one record each, who works there, who is looking at it, and what everybody in it knows about it.
-- Whoever joins starts alone in a salon of their own; a guest moves into the host's (server/Lobby.luau). server/Shift.luau runs them.
-- A client is told about one salon only, the one it looks at: its own, or the one it watches. That is `eyes`; nobody's eyes on a salon,
-- nothing sent about it. While everybody who works there is away watching others, its clock stands still.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Modes = require(ReplicatedStorage.Shared.Modes)
local Spectate = require(ReplicatedStorage.Shared.Spectate)

local Room = { all = {}, profiles = {} } -- all[id] = salon; profiles = Shift's [Player] = profile
Room.IDLE = 50 -- seconds without a key, click or finger from anybody here: the salon pauses itself

-- Alone and in co-op the salon is its owner's save: till, supplies, upgrades and day. These are theirs for everybody in it.
local SALON = { "cash", "day", "unlocked", "early", "fresh", "decor", "repairs", "chair", "cape", "franchise", "furniture", "placed", "stamps", "pets", "pet", "buildRevision" }

local remotes
local at = {} -- [Player] = the salon they work in
local eyes = {} -- [Player] = the salon their client shows (nil: not listening yet, or between two salons)
local nextId = 0
local nextStream = 0 -- a fresh hands stream every time a stylist starts or returns from watching

function Room.start(r)
	remotes = r
end

function Room.new()
	nextId += 1
	local s = {
		id = nextId,
		host = nil, -- who came first; when they go, whoever came next
		crew = {}, -- the same people in the order they came
		present = {}, -- [Player] = true: they work here
		viewers = table.freeze({}), -- snapshot, including spectators. Replaced only on a change of audience.
		seat = {}, -- [Player] = lowest free number when they came (Modes.station: their chair in Compete)
		stream = {}, -- [Player] = hands stream, nil while away
		touched = {}, -- [Player] = os.clock() when they last did anything at all (client/Idle)
		playing = {}, -- [Player] = true once they pressed Play: until somebody has, customers wait in line outside
		mode = "shop", -- Modes.BY_ID id: "shop" alone, else what the host picked
		wanted = nil, -- the mode the host picked, until the customers of the old one are gone
		shared = {}, -- Room.set: what clients know about this salon as a whole
		code = nil, -- Lobby's
		gone = false, -- everybody left
		lost = 0, pausedAt = nil, -- its clock (Room.now)
		-- the rest is Shift's
		chairs = {}, -- [chair] = customer record
		nextAt = {}, -- [chair] = when the next customer may come
		unable = {}, -- [Player] = customers in a row that were sent off because no device here could build them
		stoneAt = 0, -- when somebody here can use a Time Stone again (server/Rewind)
		memoryAt = 0, -- when to say so again: an empty salon with no reason given looks broken
		lastChair = {}, -- [Player] = chair they last worked at
		lent = {}, -- [Player] = {host, yes}: what they said to the host's matching gloves, this visit (server/PairGloves)
		-- One day of the campaign, shared: the furthest day of anyone here (as the best chair and shop are). Whoever served somebody
		-- moves on by one day of their own. At closing time everybody gets their summary and the supply truck.
		shift = { n = 1, open = false, size = 0, spawned = 0, tier = 1, chairs = 1, nextAt = 0, had = {} },
		inShop = {}, -- [Player] = true: their client has the catalogue open or stands at the supply truck (Room.inShop)
		reading = {}, -- [Player] = ticket of the scorecard still open (Compete)
		shopping = {}, -- [Player] = true from closing time until they asked for the next day (Request "nextShift")
		tally = {}, -- [Player] = this shift's numbers for the summary
		gear = { chair = Config.GEAR.chair[1], cape = Config.GEAR.cape[1] }, -- the best chair and cape here: everyone works with those
		level = 0, -- highest franchise level here: everyone works in that neighbourhood (Config.hoodFor)
	}
	s.shared.mode = s.mode
	Room.all[s.id] = s
	return s
end

function Room.of(player: Player)
	return at[player]
end
local peeking = {} -- [Player] = true: looking at their own salon from the spectator's seat

function Room.seen(player: Player)
	return eyes[player]
end

-- Whose save the salon runs on (nil: Compete, everybody their own).
function Room.owner(s)
	return if s.mode ~= "compete" then s.host else nil
end

-- What a player's client is told: a guest sees the owner's salon, keeping their own settings, cosmetics and records.
function Room.face(player: Player)
	local prof, s = Room.profiles[player], at[player]
	local o = s and Room.owner(s)
	local theirs = o and o ~= player and Room.profiles[o]
	if not (prof and theirs) then
		return prof
	end
	local out = table.clone(prof)
	out.resume = nil -- a half-finished solo day stays on the server (Save)
	for _, k in SALON do
		out[k] = theirs[k]
	end
	out.own = prof.cash or 0 -- their own money: cosmetics and bought cash go there
	return out
end

-- Their money and shop, to their client. An owner's changes go to everybody who shares them. (Whoever is away watching gets it all
-- when they come back.)
function Room.profile(player: Player)
	local s = at[player]
	local function send(p)
		if not (s and Room.away(s, p)) then
			remotes.Shop:FireClient(p, "profile", Room.face(p))
		end
	end
	send(player)
	if s and Room.owner(s) == player then
		for p in s.present do
			if p ~= player then
				send(p)
			end
		end
	end
end

-- Seconds on this salon's own clock: customers, patience and the day go by it.
function Room.now(s): number
	return (s.pausedAt or os.clock()) - s.lost
end

-- Watching somebody else's salon. (A client that has not asked for anything yet is not away, only slow.)
function Room.away(s, player: Player): boolean
	return eyes[player] ~= nil and (eyes[player] ~= s or peeking[player] == true)
end

-- Who works here and is not away: {[Player] = true}.
function Room.here(s)
	local out = {}
	for p in s.present do
		if not Room.away(s, p) then
			out[p] = true
		end
	end
	return out
end

local function pace(s)
	local empty = s.shared.paused or s.loading or next(Room.here(s)) == nil
	if empty and not s.pausedAt then
		s.pausedAt = os.clock()
	elseif not empty and s.pausedAt then
		s.lost += os.clock() - s.pausedAt
		s.pausedAt = nil
		for p in s.present do -- (or it would pause again at once)
			s.touched[p] = os.clock()
		end
		-- The HUD uses local seconds. Correct it after a pause or a restored
		-- customer's loading screen, when only the salon clock stood still.
		local rest = s.stoneAt - Room.now(s)
		if rest > 0 then
			Room.tell(s, "stoneRest", rest)
		end
	end
end

function Room.loading(s, on: boolean)
	s.loading = on
	pace(s)
end

-- A hand packet can arrive 20 times a second per player. Keep the audience here rather than
-- scanning the whole server per packet. Closing a salon moves people while iterating the old list.
function Room.viewers(s)
	return s.viewers
end

local function setView(player: Player, s)
	local old = eyes[player]
	if old == s then
		return
	end
	if old then
		local list = table.clone(old.viewers)
		table.remove(list, table.find(list, player))
		old.viewers = table.freeze(list)
	end
	eyes[player] = s
	if s then
		local list = table.clone(s.viewers)
		table.insert(list, player)
		s.viewers = table.freeze(list)
	end
	Room.spectators(old)
	Room.spectators(s)
end

-- Who watches this salon without working in it, for its stylists: Shop("room", "spectators", {userId}). Sent on a change only.
function Room.spectators(s)
	if not s or s.gone then
		return
	end
	local ids = Spectate.list(s.viewers, s.present)
	if table.concat(ids, ",") ~= table.concat(s.shared.spectators or {}, ",") then
		Room.set(s, "spectators", ids)
	end
end

-- A Shop message to everybody who sees this salon.
function Room.tell(s, ...)
	for _, p in Room.viewers(s) do
		remotes.Shop:FireClient(p, ...)
	end
end

-- Something about the salon as a whole, kept for whoever looks at it later and sent to whoever does now: Shop("room", key, value).
-- In use: "look", "mode", "crew", "song" (server/Boombox), "furniture", "pet" (the host's, out in the salon), "goal" (server/CrewGoal),
-- "event" (the day's, server/Shift.setEvent), "inShop" ({userId}, Room.inShop), "plugs" (server/NosePlugs), "paused", "idle" (true: it paused itself).
function Room.set(s, key: string, value)
	s.shared[key] = value
	Room.tell(s, "room", key, value)
end

-- idle = nobody here touches anything: the only pause there is in company. Any one of them ends it.
function Room.pause(s, on: boolean, idle: boolean?)
	if on and ((#s.crew ~= 1 and not idle) or s.mode == "compete" or s.wanted == "compete") then
		return false
	end
	if (s.shared.paused == true) ~= on then
		if idle or s.shared.idle then
			Room.set(s, "idle", if on then idle else nil) -- (before "paused": the sheet says why)
		end
		Room.set(s, "paused", on)
		pace(s)
	end
	return true
end

-- Their client says it has a shop open, or not any more: only for the line above a spectator's bar (client/HudLobby).
function Room.inShop(player: Player, on: boolean)
	local s = at[player]
	if not s or (s.inShop[player] == true) == on then
		return
	end
	s.inShop[player] = on or nil
	local ids = {}
	for _, p in s.crew do
		if s.inShop[p] then
			table.insert(ids, p.UserId)
		end
	end
	Room.set(s, "inShop", ids)
end

-- Their client says somebody is at the controls.
function Room.touch(player: Player)
	local s = at[player]
	if s then
		s.touched[player] = os.clock()
	end
end

-- Has everybody here left the controls alone for Room.IDLE, and at least one of them pressed Play?
function Room.asleep(s): boolean
	local playing = false
	for p in Room.here(s) do
		if os.clock() - s.touched[p] < Room.IDLE then
			return false
		end
		playing = playing or s.playing[p] == true
	end
	return playing
end

local function rollCall(s)
	local list = {}
	for i, p in s.crew do
		list[i] = { id = p.UserId, name = p.DisplayName, seat = s.seat[p], stream = s.stream[p] }
	end
	s.host = s.crew[1]
	Room.set(s, "crew", list)
end

function Room.full(s): boolean
	return #s.crew >= math.min(Modes.BY_ID[s.mode].max, Modes.BY_ID[s.wanted or s.mode].max)
end

function Room.join(s, player: Player)
	at[player] = s
	s.present[player], s.touched[player] = true, os.clock()
	table.insert(s.crew, player)
	if #s.crew > 1 then
		s.shift.shared = true -- this day's work belongs to the room
		Room.pause(s, false)
	end
	local seat, taken = 1, {}
	for _, n in s.seat do
		taken[n] = true
	end
	while taken[seat] do
		seat += 1
	end
	s.seat[player] = seat
	nextStream += 1
	s.stream[player] = nextStream
	pace(s)
	rollCall(s)
	if #s.crew > 1 and s.mode == "shop" and not s.wanted then
		Room.setMode(s, "coop") -- a guest makes it Co-op; nothing to wait for, alone it was one customer on chair 1 already
	elseif #s.crew > 1 and s.wanted == "shop" then
		s.wanted = nil -- the host's Compete goes on
	end
end

-- Out of the salon they work in; returns it. The last one out closes it (s.gone).
function Room.leave(player: Player)
	local s = at[player]
	setView(player, nil)
	peeking[player] = nil
	if not s then
		return nil
	end
	Room.inShop(player, false)
	at[player] = nil
	s.stream[player], s.reading[player], s.lent[player] = nil, nil, nil
	s.present[player], s.playing[player], s.seat[player], s.touched[player] = nil, nil, nil, nil
	table.remove(s.crew, table.find(s.crew, player))
	if #s.crew == 0 then
		s.gone, s.host = true, nil
		Room.all[s.id] = nil
	else
		pace(s)
		rollCall(s)
		if #s.crew == 1 and s.mode == "coop" then
			Room.setMode(s, "shop") -- alone again: their own salon, as before anybody came
		elseif #s.crew == 1 and s.mode == "compete" then
			s.wanted = "shop" -- after the duel in progress (server/Shift)
		end
	end
	return s
end

-- Their client shows this salon from now on (Shift sends it whole right after).
function Room.look(player: Player, s, peek: boolean?)
	setView(player, s)
	peeking[player] = peek or nil
	local own = at[player]
	if own then
		local here = own == s and not peek
		if not here then
			Room.pause(own, false) -- away now holds the clock instead
		end
		pace(own)
		if here ~= (own.stream[player] ~= nil) then
			own.reading[player] = nil
			nextStream += 1
			own.stream[player] = if here then nextStream else nil
			rollCall(own)
		end
	end
end

-- The mode changes hands: everybody gets the lowest numbers again, in the order they came.
function Room.setMode(s, mode: string)
	s.mode, s.wanted = mode, nil
	for i, p in s.crew do
		s.seat[p] = i
	end
	Room.set(s, "mode", mode)
	rollCall(s)
	for p in s.present do
		Room.profile(p) -- into or out of Compete, the till changes hands
	end
end

return Room
