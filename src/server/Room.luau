-- The salons on this server: one record each, who works there, who is looking at it, and what everybody in it knows about it.
-- Whoever joins starts alone in a salon of their own; a guest moves into the host's (server/Lobby.luau). server/Shift.luau runs them.
-- A client is told about one salon only, the one it looks at: its own, or the one it watches. That is `eyes`; nobody's eyes on a salon,
-- nothing sent about it. While everybody who works there is away watching others, its clock stands still.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Modes = require(ReplicatedStorage.Shared.Modes)

local Room = { all = {} } -- [id] = salon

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
		playing = {}, -- [Player] = true once they pressed Play: until somebody has, customers wait in line outside
		mode = "shop", -- Modes.LIST id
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
		-- One day of the campaign, shared: the furthest day of anyone here (as the best chair and shop are). Whoever served somebody
		-- moves on by one day of their own. At closing time everybody gets their summary and the supply truck.
		shift = { n = 1, open = false, size = 0, spawned = 0, tier = 1, chairs = 1, nextAt = 0 },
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
function Room.seen(player: Player)
	return eyes[player]
end

-- Seconds on this salon's own clock: customers, patience and the day go by it.
function Room.now(s): number
	return (s.pausedAt or os.clock()) - s.lost
end

-- Watching somebody else's salon. (A client that has not asked for anything yet is not away, only slow.)
function Room.away(s, player: Player): boolean
	return eyes[player] ~= nil and eyes[player] ~= s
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
end

-- A Shop message to everybody who sees this salon.
function Room.tell(s, ...)
	for _, p in Room.viewers(s) do
		remotes.Shop:FireClient(p, ...)
	end
end

-- Something about the salon as a whole, kept for whoever looks at it later and sent to whoever does now: Shop("room", key, value).
-- In use: "look", "mode", "crew", "song" (server/Boombox). The place for what is still to come (where the furniture stands).
function Room.set(s, key: string, value)
	s.shared[key] = value
	Room.tell(s, "room", key, value)
end

function Room.pause(s, on: boolean)
	if on and (#s.crew ~= 1 or s.mode == "compete" or s.wanted == "compete") then
		return false
	end
	if (s.shared.paused == true) ~= on then
		Room.set(s, "paused", on)
		pace(s)
	end
	return true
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
	s.present[player] = true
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
end

-- Out of the salon they work in; returns it. The last one out closes it (s.gone).
function Room.leave(player: Player)
	local s = at[player]
	setView(player, nil)
	if not s then
		return nil
	end
	at[player] = nil
	s.stream[player], s.reading[player] = nil, nil
	s.present[player], s.playing[player], s.seat[player] = nil, nil, nil
	table.remove(s.crew, table.find(s.crew, player))
	if #s.crew == 0 then
		s.gone, s.host = true, nil
		Room.all[s.id] = nil
	else
		pace(s)
		rollCall(s)
	end
	return s
end

-- Their client shows this salon from now on (Shift sends it whole right after).
function Room.look(player: Player, s)
	setView(player, s)
	local own = at[player]
	if own then
		if own ~= s then
			Room.pause(own, false) -- away now holds the clock instead
		end
		pace(own)
		if (own == s) ~= (own.stream[player] ~= nil) then
			own.reading[player] = nil
			nextStream += 1
			own.stream[player] = if own == s then nextStream else nil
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
end

return Room
