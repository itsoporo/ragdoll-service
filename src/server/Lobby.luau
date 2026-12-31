-- Getting together: save slots, salon codes, asking to come in, the host's choice of mode, and watching another salon.
-- The code is also what an invitation carries (client/Lobby.luau puts it in the launch data of Roblox's own invite), so a typed code, an
-- invited friend and somebody teleported here from another server all end in the same place: ask() puts them at the host's door.
-- Whatever a client brings along (typed text, launch data, teleport data) is only ever read as a code.
-- LobbyRequest RemoteFunction (in ReplicatedStorage.Remotes, created here): (kind, arg) -> as documented at each request below.
-- Pushes go over Shop, in order with everything else: ("lobby", "ask", {id, name, tag, secs, ticket}) and ("lobby", "asked", id) for the host,
-- ("lobby", "answer", came in?, text, code to knock again with | nil) for the guest.
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage.Shared
local Codes = require(Shared.Codes)
local Modes = require(Shared.Modes)
local Net = require(Shared.Net)
local Slots = require(Shared.Slots)
local Analytics = require(script.Parent.Analytics)
local Room = require(script.Parent.Room)
local Save = require(script.Parent.Save)
local Shift = require(script.Parent.Shift)

local Lobby = {}

local LIFE = 30 * 60 -- seconds a code works
local ASK = 60 -- seconds a host has to answer
local SULK = 30 -- seconds before somebody who was turned away may ask the same salon again
local LAUNCH_WAIT = 10 -- seconds join data may take to arrive
local TRIPS = 3 -- teleport tries when Roblox is only busy
local WHY = {
	[Enum.TeleportResult.GameFull] = "Their server is full. Try again when somebody leaves.",
	[Enum.TeleportResult.GameEnded] = "That salon has closed.",
	[Enum.TeleportResult.GameNotFound] = "That salon has closed.",
	[Enum.TeleportResult.Unauthorized] = "That salon is on a private server you can't enter.",
}
local EXPIRED = "Nobody has that code. A code works for " .. LIFE // 60 .. " minutes: ask your friend for a new one."

local remotes
local rng = Random.new()
local buckets = {} -- [Player][kind] = {tokens, t}
local published = {} -- [code] = the salon.code record it was made for: other servers can find these
local asks = {} -- [guest Player] = {s, host, untilT, ticket}
local nextTicket = 0
local refused = {} -- [guest Player] = {[salon id] = when they may ask again}
local waiting = {} -- [Player] = {text, hopped?} to use as soon as they have pressed Play
local lookups = {} -- [Player] = the one lookup still allowed to send them to another server
local trips = {} -- [Player] = {options, tries}: on the way to another server

local function allow(player: Player, kind: string, rate: number, burst: number): boolean
	local mine = buckets[player] or {}
	buckets[player] = mine
	local t = os.clock()
	local b = mine[kind] or { tokens = burst, t = t }
	mine[kind] = b
	b.tokens, b.t = math.min(burst, b.tokens + (t - b.t) * rate), t
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

----------------------------------------------------------------------------------------------------
-- Codes. A salon has one at a time, its host's; it dies with its time, with the next one, and when the host goes.

local function map()
	return MemoryStoreService:GetHashMap("SalonCodes")
end

local function good(s): boolean
	return s.code ~= nil and s.code.host == s.host and os.clock() < s.code.untilT
end

local function salonWith(text: string)
	for _, s in Room.all do
		if good(s) and s.code.text == text then
			return s
		end
	end
	return nil
end

local function retire(text: string)
	published[text] = nil
	pcall(function()
		map():RemoveAsync(text)
	end)
end

-- The salon's code, made if there is none (or `fresh`: the old one dies). Yields. nil if somebody else is making it.
local function codeFor(s, fresh: boolean)
	if good(s) and not fresh then
		return s.code
	elseif s.coding then
		return nil
	end
	s.coding = true
	local old, host = s.code, s.host
	s.code = nil -- from this moment
	if old then
		task.spawn(retire, old.text)
	end
	local text, anywhere = nil, true
	for _ = 1, 5 do
		local candidate = Codes.make(rng)
		if not salonWith(candidate) and (not old or candidate ~= old.text) then
			local taken = false
			local ok, err = pcall(function()
				map():UpdateAsync(candidate, function(theirs)
					taken = theirs ~= nil
					return if taken then nil else { job = game.JobId, place = game.PlaceId, private = if game.PrivateServerId ~= "" then game.PrivateServerId else nil, host = host.DisplayName }
				end, LIFE)
			end)
			if not ok then
				warn("[Lobby] code not published:", err)
				anywhere = false -- still good for whoever is on this server
			end
			if not taken and not salonWith(candidate) then
				text = candidate
				break
			end
		end
	end
	s.coding = nil
	if not text then
		return nil
	end
	s.code = { text = text, host = host, untilT = os.clock() + LIFE, anywhere = anywhere and game.JobId ~= "" }
	if anywhere then
		published[text] = s.code
	end
	return s.code
end

----------------------------------------------------------------------------------------------------
-- At the door

local function answer(guest: Player, came: boolean, text: string?, at: any?) -- no text: only the line about the door goes away. at: a salon they may try again
	asks[guest] = nil
	remotes.Shop:FireClient(guest, "lobby", "answer", came, text, if at and good(at) then at.code.text else nil)
end

local function full(s): string?
	return if Room.full(s) then s.host.DisplayName .. "'s salon is full." else nil
end

local function withdraw(guest: Player)
	local a = asks[guest]
	asks[guest] = nil
	if a and a.host.Parent then
		remotes.Shop:FireClient(a.host, "lobby", "asked", guest.UserId)
	end
end

local function ask(guest: Player, s)
	local mine = refused[guest] or {}
	if s == Room.of(guest) then
		return false, "You are in that salon already."
	elseif full(s) then
		Analytics.knock(guest, "Full")
		return false, full(s)
	elseif os.clock() < (mine[s.id] or 0) then
		return false, "Give them a moment before you ask again."
	end
	withdraw(guest) -- one door at a time
	nextTicket += 1
	asks[guest] = { s = s, host = s.host, untilT = os.clock() + ASK, ticket = nextTicket }
	Analytics.friends(s.host, 3)
	remotes.Shop:FireClient(s.host, "lobby", "ask", { id = guest.UserId, name = guest.DisplayName, tag = guest.Name, secs = ASK, ticket = nextTicket })
	local message = "Knocking at " .. s.host.DisplayName .. "'s door..."
	remotes.Shop:FireClient(guest, "lobby", "knock", message) -- in order with the answer, even if the request returns late
	return true, message, "asked"
end

-- Off to the server the code is from. True once Roblox has taken it on; what goes wrong after that comes to TeleportInitFailed.
local function travel(player: Player, entry, text: string)
	local options = Instance.new("TeleportOptions")
	if entry.private then
		options.VipServerId = entry.private
	else
		options.ServerInstanceId = entry.job
	end
	options:SetTeleportData({ code = text })
	trips[player] = { options = options, tries = 1 }
	local ok, err = pcall(TeleportService.TeleportAsync, TeleportService, game.PlaceId, { player }, options)
	if not ok then
		trips[player] = nil
		warn("[Lobby] teleport:", err)
		return false, "Couldn't get to their server. Try again in a moment."
	end
	Analytics.knock(player, "Sent to their server")
	return true, "Off to " .. tostring(entry.host) .. "'s salon...", "trip"
end

-- A code, wherever it came from (nil = not one). -> ok, text for the player, "asked" (the host decides) | "trip" (they are leaving) | nil
local function use(player: Player, text: string?, hopped: boolean?)
	if not text then
		return false, "A code is " .. Codes.LENGTH .. " letters and numbers."
	end
	waiting[player], lookups[player], trips[player] = nil, nil, nil
	local own = Room.of(player)
	if not own or not own.playing[player] then -- still on the title: they come along once they punch in
		waiting[player] = { text = text, hopped = hopped }
		player:SetAttribute("Knocking", true)
		return true, "Got it! Punch in and we'll knock for you.", "later"
	end
	local s = salonWith(text)
	if s then
		return ask(player, s)
	end
	local lookup = {}
	lookups[player] = lookup
	local ok, entry = pcall(function()
		return map():GetAsync(text)
	end)
	if lookups[player] ~= lookup then
		return false
	end
	lookups[player] = nil
	if Room.of(player) ~= own then
		return false
	end
	if not ok then
		warn("[Lobby] code not looked up:", entry)
		return false, "Couldn't look that code up. Try again in a moment."
	elseif type(entry) ~= "table" or entry.place ~= game.PlaceId or entry.job == game.JobId or (entry.private and entry.private == game.PrivateServerId) then
		Analytics.knock(player, "Bad or old code")
		return false, EXPIRED -- (one of ours that salonWith does not know: the host has gone or made a new one, or this private server restarted)
	elseif hopped then
		Analytics.knock(player, "Salon closed")
		return false, if entry.private then WHY[Enum.TeleportResult.Unauthorized] else "That salon has closed." -- (Roblox may drop who can't enter one on a public server)
	end
	return travel(player, entry, text)
end

-- Friends who come in through an invitation or a teleport carry a code.
local function arrive(player: Player)
	local t0 = os.clock()
	local launch = {}
	lookups[player] = launch -- a typed code or cancel supersedes even join data still on its way
	while player.Parent and lookups[player] == launch and os.clock() - t0 < LAUNCH_WAIT do
		local ok, data = pcall(player.GetJoinData, player)
		if lookups[player] ~= launch then
			return
		end
		local brought = if ok and type(data) == "table" then data.TeleportData else nil
		local fromTrip = if type(brought) == "table" then Codes.clean(brought.code) else nil
		local text = fromTrip or (ok and type(data) == "table" and Codes.clean(data.LaunchData))
		if text then
			waiting[player] = { text = text, hopped = fromTrip ~= nil }
			player:SetAttribute("Knocking", true)
			break
		end
		task.wait(1)
	end
	if lookups[player] == launch then
		lookups[player] = nil
	end
end

----------------------------------------------------------------------------------------------------
-- Requests

local REQUESTS = {}

-- -> {at = slot being played, list = {[n] = summary | false}, coop = {[i] = the same for slot Slots.ALL + i}}
function REQUESTS.slots(player: Player)
	local profile = Shift.profiles[player]
	local count, more = Save.slotCount(player)
	if not profile or Shift.profiles[player] ~= profile then
		return nil, "Your salon changed. Try again."
	end
	Analytics.slots(player, "Opened the picker")
	local kept, at, list = Save.slots(player), Save.slotOf(player), {}
	for n = 1, count do
		list[n] = (more or n <= Slots.FREE) and kept[tostring(n)] or false
	end
	local coop = {}
	for i = 1, Slots.COOP do
		coop[i] = kept[tostring(Slots.ALL + i)] or false
	end
	local open = not profile.emptied and Slots.summary(profile, os.time()) -- (deleted and not played since: an empty slot like any other)
	if at > Slots.ALL then
		coop[at - Slots.ALL] = open
	else
		list[at] = open
	end
	return { at = at, list = list, coop = coop, onlyCurrent = not more and at > Slots.FREE and at <= Slots.ALL }
end

-- n -> ok, text. Yields until the other salon is open.
function REQUESTS.slot(player: Player, n)
	local profile = Shift.profiles[player]
	if Slots.pick(n, Slots.ALL) ~= n then
		return false, "You don't have that slot."
	end
	local _, more = Save.slotCount(player)
	if not profile or Shift.profiles[player] ~= profile then
		return false, "Your salon changed. Try again."
	elseif n ~= Save.slotOf(player) and Slots.pick(n, Slots.count(more, 1)) ~= n then
		return false, "You don't have that slot."
	elseif n == Save.slotOf(player) then
		return true
	elseif not allow(player, "slot", 0.1, 3) then
		return false, "Slow down. Your salons need a moment to close and open."
	end
	if asks[player] then
		withdraw(player)
		answer(player, false)
	end
	local used = Save.slots(player)[tostring(n)]
	local ok = Shift.switch(player, n)
	if ok and Shift.profiles[player] then
		Shift.profiles[player].emptied = nil -- they pressed START
	end
	Analytics.slots(player, if not ok then "Didn't open" elseif n > Slots.ALL then "Opened a co-op save" elseif used then "Opened another save" else "Started a new save")
	return ok, "Couldn't open that salon. Try again in a moment."
end

-- n -> ok, text. Any save of theirs; the open one comes back as a new salon.
function REQUESTS.delete(player: Player, n)
	local profile = Shift.profiles[player]
	if Slots.pick(n, Slots.ALL) ~= n then
		return false, "You don't have that slot."
	end
	local _, more = Save.slotCount(player)
	if not profile or Shift.profiles[player] ~= profile then
		return false, "Your salon changed. Try again."
	elseif n ~= Save.slotOf(player) and Slots.pick(n, Slots.count(more, 1)) ~= n then
		return false, "You don't have that slot."
	elseif not allow(player, "delete", 0.2, 3) then
		return false, "Slow down."
	end
	local open = n == Save.slotOf(player)
	if open and asks[player] then
		withdraw(player)
		answer(player, false)
	end
	local ok
	if open then
		ok = Shift.switch(player, n, true)
	else
		ok = Save.delete(player, n)
	end
	if ok then
		Analytics.slots(player, "Deleted a save")
	end
	return ok, "Couldn't delete it just now. Try again in a moment."
end

-- true = a new one -> {text, left = seconds, anywhere = other servers can use it} | nil, text
function REQUESTS.code(player: Player, fresh)
	local s = Room.of(player)
	if s.host ~= player then
		return nil, "Only " .. s.host.DisplayName .. " can invite here."
	elseif fresh == true and not allow(player, "code", 0.1, 3) then
		return nil, "Slow down. This code is fine for now."
	end
	local c = codeFor(s, fresh == true)
	if not c or s.host ~= player then
		return nil, "One moment..."
	end
	return { text = c.text, left = math.floor(c.untilT - os.clock()), anywhere = c.anywhere }
end

function REQUESTS.join(player: Player, typed)
	if not allow(player, "join", 0.2, 5) then
		return false, "Slow down. Try again in a moment."
	end
	return use(player, Codes.clean(typed))
end

function REQUESTS.cancel(player: Player)
	if asks[player] then
		Analytics.knock(player, "Gave up")
	end
	waiting[player], lookups[player], trips[player] = nil, nil, nil
	player:SetAttribute("Knocking", nil) -- given up: PLAY asks which save again
	withdraw(player)
	return true
end

-- {id = guest, ticket = the knock shown, yes = boolean} -> ok, text
function REQUESTS.answer(player: Player, arg)
	local id, yes = nil, false
	if type(arg) == "table" then
		id, yes = arg.id, arg.yes == true
	end
	for guest, a in asks do
		if guest.UserId == id and a.ticket == arg.ticket and a.host == player and a.s == Room.of(player) and a.s.host == player then
			local s, name = a.s, player.DisplayName
			if os.clock() >= a.untilT then
				Analytics.knock(guest, "No answer")
				answer(guest, false, name .. " didn't come to the door.", s)
				return false, "They are gone already."
			elseif not yes then
				refused[guest] = refused[guest] or {}
				refused[guest][s.id] = os.clock() + SULK
				Analytics.knock(guest, "Refused")
				answer(guest, false, name .. " can't take anybody right now.", s)
				return true
			elseif not Room.of(guest) or Room.of(guest).shared.testSlot then
				return false, "They are still changing salons. Try again in a moment."
			elseif full(s) then
				Analytics.knock(guest, "Full")
				answer(guest, false, full(s))
				return false, "Your salon is full."
			end
			answer(guest, true, "Welcome to " .. name .. "'s salon!")
			Shift.move(guest, s)
			Analytics.knock(guest, "Let in")
			Analytics.friends(player, 4)
			return true, guest.DisplayName .. " is here!"
		end
	end
	return false, "They are gone already."
end

-- Modes id -> ok, text
-- -> true, what happens when it waits (nil: it has happened), may it be hurried (REQUESTS.modeNow)
local function setMode(player: Player, id, now: boolean?)
	local s, mode = Room.of(player), Modes.BY_ID[id]
	if s.host ~= player then
		return false, "Only " .. s.host.DisplayName .. " can change that."
	elseif Room.away(s, player) then
		return false, "Go back to your salon first."
	elseif not mode then
		return false, "Unknown mode"
	elseif #s.crew > mode.max then
		return false, mode.name .. " has room for " .. mode.max .. "."
	elseif mode == Modes.BY_ID.coop then
		id = if #s.crew == 1 then "shop" else "coop" -- alone, Co-op is their own salon (shared/Modes)
	end
	Shift.setMode(s, id, now)
	local waits, hurry = s.wanted ~= nil and next(s.chairs) ~= nil, false
	for _, c in s.chairs do
		hurry = hurry or not (c.done or c.order.tutorial)
	end
	return true, if waits then mode.name .. " starts with the next customer." else nil, waits and hurry
end

function REQUESTS.mode(player: Player, id)
	return setMode(player, id)
end

function REQUESTS.modeNow(player: Player, id)
	return setMode(player, id, true)
end

-- The scores are read: on to the next customer (Compete).
function REQUESTS.ready(player: Player, ticket)
	return Shift.ready(player, ticket)
end

-- Back to a salon of their own (the host too: the next in line takes over).
function REQUESTS.leave(player: Player)
	if #Room.of(player).crew > 1 then
		Shift.move(player, Room.new())
	end
	return true
end

-- user id of a guest -> ok, text. They go as if they had left. Only the salon's code leads to its door, so the one they may
-- know dies: they are back only if the host invites them again (and opens).
function REQUESTS.kick(player: Player, id)
	local s = Room.of(player)
	if s.host ~= player then
		return false, "Only " .. s.host.DisplayName .. " can do that."
	end
	for _, guest in s.crew do
		if guest ~= player and guest.UserId == id then
			if s.code then
				task.spawn(retire, s.code.text)
				s.code = nil
			end
			withdraw(guest) -- (no other salon opens to them on their way out)
			answer(guest, true, player.DisplayName .. " removed you from their salon.") -- true: whatever sheet they have open closes
			Shift.move(guest, Room.new())
			return true, guest.DisplayName .. " was removed."
		end
	end
	return false, "They are gone already."
end

-- -> {{id, host, uid, people, mode, tier, day}} every other salon that is at work
function REQUESTS.salons(player: Player)
	local list = {}
	for id, s in Room.all do
		if s ~= Room.of(player) and not s.shared.testSlot and not s.pausedAt and next(s.playing) then
			local mates = {}
			for _, p in s.crew do
				if p ~= s.host then
					table.insert(mates, p.UserId)
				end
			end
			table.insert(list, { id = id, host = s.host.DisplayName, uid = s.host.UserId, mates = mates, people = #s.crew, mode = s.mode, tier = s.shared.look.tier, day = s.shift.n })
		end
	end
	return list
end

-- salon id | nil = back to their own -> ok, text
function REQUESTS.watch(player: Player, id)
	local own = Room.of(player)
	local s = if id == nil then own elseif type(id) == "number" then Room.all[id] else nil
	if not s or (s ~= own and (s.shared.testSlot or s.pausedAt or not next(s.playing))) then
		return false, "That salon has closed."
	elseif not own.playing[player] then
		return false, "Punch in, then open the pause menu and choose Spectate Salons."
	elseif s ~= Room.seen(player) or Room.away(s, player) then
		Shift.watch(player, if s == own then nil else s)
	end
	return true
end

-- The watch bar's arrows: every salon at work and their own, round and round. Their own is watched like any other
-- (its clock waits); only Back to Mine puts them to work again.
function REQUESTS.flip(player: Player, dir)
	local own, seen = Room.of(player), Room.seen(player)
	if not (seen and Room.away(own, player)) then
		return false
	end
	local ids = {}
	for id, s in Room.all do
		if s == own or not (s.shared.testSlot or s.pausedAt or not next(s.playing)) then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	local at = table.find(ids, seen.id) or table.find(ids, own.id)
	local s = Room.all[ids[(at - 1 + (if dir == -1 then -1 else 1)) % #ids + 1]]
	if s ~= seen then
		Shift.watch(player, s, s == own)
	end
	return true
end

local function onRequest(player: Player, kind, arg)
	local request = type(kind) == "string" and REQUESTS[kind]
	if not request then
		return nil, "Unknown request"
	elseif not allow(player, "any", 4, 10) then
		return nil, "Slow down"
	elseif not Room.of(player) then
		return nil, "Still loading"
	elseif Room.of(player).shared.testSlot then
		if kind == "slots" or kind == "slot" then
			local result = Shift.dev(player, kind, Room.of(player).stream[player], arg)
			return if kind == "slot" then result ~= nil else result
		end
		return nil, "Leave the test salon first."
	end
	return request(player, arg)
end

----------------------------------------------------------------------------------------------------

-- Once a second: whoever punched in with a code goes to its door, and nobody waits at a door for ever.
local function round()
	for player, request in table.clone(waiting) do
		local own = Room.of(player)
		if own and not own.shared.testSlot and own.playing[player] and Room.seen(player) then
			waiting[player] = nil
			task.spawn(function() -- (looking a code up yields)
				local _, message, how = use(player, request.text, request.hopped)
				if how ~= "asked" and message then
					remotes.Shop:FireClient(player, "toast", message)
				end
			end)
		end
	end
	for guest, a in table.clone(asks) do
		local gone = a.s.gone or a.s.host ~= a.host
		if gone or os.clock() >= a.untilT then
			Analytics.knock(guest, if gone then "Host left" else "No answer")
			withdraw(guest)
			answer(guest, false, if gone then a.host.DisplayName .. " has left." else a.host.DisplayName .. " didn't come to the door.", a.s)
		end
	end
	for text, c in table.clone(published) do
		local mine = salonWith(text)
		if not mine or mine.code ~= c then
			task.spawn(retire, text)
		end
	end
end

function Lobby.start()
	remotes = Net.get()
	local remote = Instance.new("RemoteFunction")
	remote.Name = "LobbyRequest"
	remote.OnServerInvoke = onRequest
	remote.Parent = remotes.Op.Parent

	Players.PlayerAdded:Connect(arrive)
	for _, p in Players:GetPlayers() do
		task.spawn(arrive, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		withdraw(player)
		for _, t in { buckets, refused, waiting, lookups, trips } do
			t[player] = nil
		end
	end)
	TeleportService.TeleportInitFailed:Connect(function(player, result, message)
		local trip = trips[player]
		if not trip then
			return
		elseif (result == Enum.TeleportResult.Flooded or result == Enum.TeleportResult.Failure) and trip.tries < TRIPS then
			trip.tries += 1
			task.wait(2 * trip.tries)
			if trips[player] == trip and pcall(TeleportService.TeleportAsync, TeleportService, game.PlaceId, { player }, trip.options) then
				return
			end
		end
		warn("[Lobby] teleport failed:", result, message)
		if trips[player] == trip then
			trips[player] = nil
			remotes.Shop:FireClient(player, "lobby", "answer", false, WHY[result] or "Couldn't get to their server. Try again in a moment.")
		end
	end)
	game:BindToClose(function() -- a code must not lead to a server that is gone
		for text in table.clone(published) do
			task.spawn(retire, text)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(round)
			if not ok then
				warn("[Lobby]", err)
			end
		end
	end)
end

return Lobby
