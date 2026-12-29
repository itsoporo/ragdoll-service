-- The boombox (game pass): plays a sound of its owner's choice in the salon. Room key "song" = {id, name, by, uid} or nil: everybody who
-- sees the salon hears it instead of the salon's music, unless they switched it off (Config.MUSIC "boombox", client/Music).
-- Any owner who works here can change or stop it; it goes when whoever put it on goes.
-- Roblox decides whether our game may play a sound, and only a client finds out: the owner's then takes it off again (init.client).
local MarketplaceService = game:GetService("MarketplaceService")

local Passes = require(script.Parent.Passes)
local Room = require(script.Parent.Room)

local Boombox = {}

local AUDIO = 3 -- AssetTypeId

-- text = an id, "rbxassetid://id" or a link to the sound; nil = stop. Returns ok, text. Yields.
function Boombox.play(s, player: Player, text, stream): (boolean, string?)
	if not stream or s.stream[player] ~= stream then
		return false
	end
	-- A slower lookup must never overwrite a more recent successful Play or Stop.
	s.songRequest = (s.songRequest or 0) + 1
	local request = s.songRequest
	local owns = Passes.owns(player, "boombox")
	if not owns then
		return false, if owns == nil then "Roblox isn't answering. Try again in a moment." else "You don't have the Boombox."
	end
	local song = nil
	if text ~= nil then
		local id = type(text) == "string" and #text <= 200 and string.match(text, "%d%d%d%d%d+")
		if not id or #id > 15 then -- (15 digits: a whole number whatever it is)
			return false, "Type the number of a sound, like 1837849285."
		end
		local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, tonumber(id), Enum.InfoType.Asset)
		if not ok or type(info) ~= "table" then
			return false, "Roblox can't find sound " .. id .. "."
		elseif info.AssetTypeId ~= AUDIO then
			return false, "That number is not a sound."
		end
		song = { id = tonumber(id), name = tostring(info.Name), by = player.DisplayName, uid = player.UserId }
	end
	if s.stream[player] ~= stream or request < (s.songVersion or 0) then
		return false
	end
	s.songVersion = request
	Room.set(s, "song", song)
	return true, if song then "Playing " .. song.name else "Boombox off"
end

-- Somebody stopped working here.
function Boombox.left(s, player: Player)
	if s.shared.song and s.shared.song.uid == player.UserId then
		Room.set(s, "song", nil)
	end
end

return Boombox
