-- Which salon this client shows, who works in it and how: what the server said last (Shop "enter" and "room", server/Room). Also the
-- requests about it (server/Lobby) and Roblox's own invite, which carries the salon's code. client/HudLobby draws all of this.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Modes = require(Shared:WaitForChild("Modes"))
local Net = require(Shared:WaitForChild("Net"))

local player = Players.LocalPlayer
local Lobby = {
	id = nil, -- the salon on screen (nil: not in one yet)
	watch = false, -- it is somebody else's: look, do not touch
	slot = 1, -- the save slot being played
	shared = {}, -- "look", "mode", "crew" (server/Room.set)
	guests = {}, -- unanswered knocks at our own door, also while watching
}

function Lobby.enter(e)
	if not e.watch and not Lobby.watch and e.id ~= Lobby.id then
		table.clear(Lobby.guests)
	end
	Lobby.id, Lobby.watch, Lobby.slot = e.id, e.watch == true, e.slot or Lobby.slot
	Lobby.shared = e.shared or {}
end

function Lobby.atDoor()
	return if Lobby.hosting() then Lobby.guests[1] else nil
end

function Lobby.set(key: string, value)
	Lobby.shared[key] = value
end

-- Who works here, host first: {{id, name, seat, stream?}}
function Lobby.crew()
	return Lobby.shared.crew or {}
end

function Lobby.mode(): string
	return Lobby.shared.mode or "shop"
end

function Lobby.member(userId: number)
	for _, p in Lobby.crew() do
		if p.id == userId then
			return p
		end
	end
	return nil
end

function Lobby.stream(userId: number): number?
	local member = Lobby.member(userId)
	return member and member.stream
end

-- Something only this client knows, for the funnels: server/Analytics has the list of keys and checks what it can.
function Lobby.hint(key: string, arg: any?, visit: number?)
	if not Lobby.watch then
		task.spawn(function()
			Net.get().Shop:FireServer(key, Lobby.stream(player.UserId), arg, visit)
		end)
	end
end

-- Two stylists can work on the same brow cell, or the same makeup with two colours, before either hears the other. Replay those
-- absolute results in server order, including our own. Repeating an additive op (a rub, a slap...) would count it twice.
function Lobby.acceptOp(info, op, userId, seq, visit): boolean
	return info ~= nil and info.visit == visit and type(op) == "table" and (not seq or seq > info.seq)
		and (userId ~= player.UserId or (op.t == "makeup" and op.now ~= nil) or op.t == "brow")
end

-- More than one stylist in our own salon.
function Lobby.many(): boolean
	return not Lobby.watch and #Lobby.crew() > 1
end

function Lobby.hosting(): boolean
	local host = Lobby.crew()[1]
	return not Lobby.watch and host ~= nil and host.id == player.UserId
end

-- The chair this player is kept to (nil = not on the crew list), and the one they start at.
function Lobby.station(): (number?, number)
	for _, p in Lobby.crew() do
		if p.id == player.UserId then
			local kept = Modes.station(Lobby.mode(), p.seat)
			return kept, kept
		end
	end
	return nil, 1
end

-- A request to server/Lobby. Yields; nil and what to tell the player if it did not get through.
function Lobby.ask(kind: string, arg: any?): (any, any, any)
	local remote = Net.get().Op.Parent:WaitForChild("LobbyRequest", 10)
	if not remote then
		return nil, "Couldn't reach the salon. Try again!"
	end
	local ok, a, b, c = pcall(remote.InvokeServer, remote, kind, arg)
	if not ok then
		return nil, "Couldn't reach the salon. Try again!"
	end
	return a, b, c
end

-- Roblox's own invite: whoever takes it comes to our door with the code, from any server. Yields; returns what went wrong, if anything.
function Lobby.friends(): string?
	local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
	if ok and not can then
		return "Roblox won't let this account send invites. Tell them your code instead."
	end
	local options = Instance.new("ExperienceInviteOptions")
	local code, why = Lobby.ask("code")
	if code then
		options.LaunchData = code.text
	elseif Lobby.many() then
		return why -- a guest's friends would end up in a salon of their own
	end
	ok = pcall(SocialService.PromptGameInvite, SocialService, player, options)
	if ok then
		Lobby.hint("invite")
	end
	return if ok then nil else "Couldn't open the invite. Tell them your code instead."
end

return Lobby
