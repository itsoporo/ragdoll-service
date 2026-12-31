-- Matching gloves (Config.PASSES.matchingGloves): while the host of a salon wears one of their pairs (MetaConfig, pass = "matchingGloves"),
-- everybody who works there may wear the other one. They are asked once a visit (MetaEvent "pair") and a question left alone is a no; the
-- book's STYLE page keeps the offer. A loan is worked out afresh every time from who is here and what the host wears, and is never part of
-- a save: somebody leaving, the host leaving, a new host, another save slot or the pair coming off all end it, with nothing to undo.
-- What a client may show stands in attributes: PairOffer (the design), PairHost (whose), PairGlove (the design, while they wear it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MC = require(ReplicatedStorage.Shared.MetaConfig)
local Passes = require(script.Parent.Passes)
local Room = require(script.Parent.Room)

local PairGloves = {}

local PASS = "matchingGloves"
local LOOK = 0.5 -- seconds between two looks at who lends what
local ctx -- {profiles = {[Player] = profile}, changed(player) = what they wear may be different now, ask(player, host's name)}
local tried = setmetatable({}, { __mode = "k" }) -- [Player] = wears the pair of the friend who is not there (the owner's test salon)

-- The pair `player` could borrow right now: its id, whose it is, their name. nil = none.
local function offer(player: Player)
	if Passes.testing(player) then -- nobody else is in there: OwnerTools has a made-up friend who lends the first pair
		if Passes.known(player, "friendPair") then
			return MC.PAIRS[1], player, "Test Friend"
		end
		return nil
	end
	local s = Room.of(player)
	local host = s and s.host
	local prof = host and host ~= player and ctx.profiles[host]
	local equip = prof and type(prof.meta) == "table" and prof.meta.equip
	local it = type(equip) == "table" and equip.glove and MC.ITEM_BY_ID[equip.glove]
	if it and it.pass == PASS and Passes.known(host, PASS) and ctx.profiles[player] then
		return it.id, host, host.DisplayName
	end
	return nil
end

-- The borrowed glove on their hands, or nil.
function PairGloves.worn(player: Player): string?
	local id, host = offer(player)
	if not id then
		return nil
	elseif host == player then
		return if tried[player] then id else nil
	end
	local answer = Room.of(player).lent[player]
	return if answer and answer.host == host and answer.yes then id else nil
end

local function look(player: Player)
	local s = Room.of(player)
	local id, host, name = offer(player)
	local answer = s and s.lent[player]
	if answer and answer.host ~= s.host then
		s.lent[player], answer = nil, nil -- another host: a yes was to the one before
	end
	if not Passes.testing(player) then
		tried[player] = nil
	end
	local worn = PairGloves.worn(player)
	local was = player:GetAttribute("PairGlove")
	player:SetAttribute("PairOffer", id)
	player:SetAttribute("PairHost", name)
	player:SetAttribute("PairGlove", worn)
	if worn ~= was and ctx.profiles[player] then
		ctx.changed(player)
	end
	-- asked once a visit, when they are looking at this salon and nobody is racing
	if id and host ~= player and not answer and s.mode ~= "compete" and s.playing[player] and not Room.away(s, player) then
		s.lent[player] = { host = host, yes = false }
		ctx.ask(player, name)
	end
end

-- They say yes, or take the pair off again (their own gloves come back). Returns ok, message.
function PairGloves.wear(player: Player, on: boolean): (boolean, string)
	local id, host = offer(player)
	if host == player then
		tried[player] = on or nil
	elseif on and not id then
		return false, "That pair is not here any more"
	else
		local s = Room.of(player)
		if s and (on or s.lent[player]) then
			s.lent[player] = { host = s.host, yes = on }
		end
	end
	look(player)
	return true, if on then "You match!" else "Your own gloves are back on"
end

function PairGloves.start(context)
	ctx = context
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				look(player)
			end
			task.wait(LOOK)
		end
	end)
end

return PairGloves
