-- Gift boxes cost in-game cash, cash can be bought with Robux: they are paid random items, and Roblox says who may not have those
-- (PolicyService). Nobody buys a box until it has answered. Whoever may not buy earns Stamps by working instead: every three open
-- a free box. The player attribute "GiftBoxes" is for the screens only (client/HudGifts); the rules ask here.
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local Furnishings = require(game:GetService("ReplicatedStorage").Shared.Furnishings)

local Gifts = {}
local AGAIN = 10 -- seconds between questions while Roblox does not answer
local allowed = setmetatable({}, { __mode = "k" }) -- [player] = may buy; nil = not known yet

function Gifts.allowed(player: Player): boolean
	return allowed[player] == true
end

function Gifts.earn(player: Player, prof, n: number)
	if not Gifts.allowed(player) then
		Furnishings.earn(prof, n)
	end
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
