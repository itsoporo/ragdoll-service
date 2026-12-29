-- Game passes (Config.PASSES): who owns what. Only Roblox is ever asked; nothing a client says counts.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Passes = {}

local known = setmetatable({}, { __mode = "k" }) -- [player] = {[pass name] = owns it}

-- true, false, or nil when Roblox does not answer. Yields until it is known once; fresh = ask again.
function Passes.owns(player: Player, pass: string, fresh: boolean?): boolean?
	local mine = known[player] or {}
	known[player] = mine
	if mine[pass] == nil or fresh then
		local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, Config.PASSES[pass])
		if ok then
			mine[pass] = mine[pass] or has == true -- (an answer from before the purchase may come after it)
		elseif fresh and mine[pass] == false then
			mine[pass] = nil -- a pre-purchase "no" must not prevent a retry after an outage
		end
	end
	return mine[pass]
end

-- onBought(player, pass name): bought while playing. The event only says when to ask: the answer is Roblox's.
function Passes.start(onBought: (Player, string) -> ())
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, bought)
		for pass, passId in Config.PASSES do
			if bought and passId == id and Passes.owns(player, pass, true) then
				onBought(player, pass)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		known[player] = nil
	end)
end

return Passes
