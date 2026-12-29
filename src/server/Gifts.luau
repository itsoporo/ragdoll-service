-- Gift boxes cost in-game cash, cash can be bought with Robux: they are paid random items, and Roblox says who may not have those
-- (PolicyService). Nobody buys a box until it has answered. The free boxes (three Stamps, earned by working) are everybody's. The player attribute "GiftBoxes" is for the screens only (client/HudGifts); the rules ask here.
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local RunService = game:GetService("RunService")
local Furnishings = require(game:GetService("ReplicatedStorage").Shared.Furnishings)

local Gifts = {}
local AGAIN = 10 -- seconds between questions while Roblox does not answer
local allowed = setmetatable({}, { __mode = "k" }) -- [player] = may buy; nil = not known yet

function Gifts.allowed(player: Player): boolean
	return allowed[player] == true
end

-- The dice for a box. Only in Studio: the server-side player attribute GiftTier (1 to 5) picks the rarity, to look at each opening.
function Gifts.dice(player: Player, arg, rng)
	local tier = RunService:IsStudio() and player:GetAttribute("GiftTier")
	local box = type(arg) == "table" and Furnishings.boxById[if arg.free == true then "ribbon" else arg.box]
	if not tier or not box then
		return rng
	end
	local ticket = 0
	for i = 1, tier do
		ticket += box.odds[i] or 0
	end
	return { NextInteger = function(_, a, b)
		return if b == 100 then math.max(1, ticket) else rng:NextInteger(a, b)
	end }
end

local function ask(player: Player)
	while player.Parent and allowed[player] == nil do
		local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
		if ok and type(info) == "table" and type(info.ArePaidRandomItemsRestricted) == "boolean" then
			allowed[player] = not info.ArePaidRandomItemsRestricted
			player:SetAttribute("GiftBoxes", allowed[player])
		else
			task.wait(AGAIN)
		end
	end
end

function Gifts.start()
	Players.PlayerAdded:Connect(ask)
	for _, player in Players:GetPlayers() do
		task.spawn(ask, player)
	end
end

return Gifts
