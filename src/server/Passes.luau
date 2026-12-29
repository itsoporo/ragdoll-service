-- Game passes (Config.PASSES): who owns what. Only Roblox is ever asked; nothing a client says counts.
-- The answer also stands in a player attribute (jewelryBox -> JewelryBox), for the screens only (client/PassKeys): the rules ask here.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Passes = {}

local AGAIN = 10 -- seconds between questions while Roblox does not answer
local known = setmetatable({}, { __mode = "k" }) -- [player] = {[pass name] = owns it}

-- true, false, or nil when Roblox does not answer. Yields until it is known once; fresh = ask again.
function Passes.owns(player: Player, pass: string, fresh: boolean?): boolean?
	local mine = known[player] or {}
	known[player] = mine
	if mine[pass] == nil or fresh then
		local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, Config.PASSES[pass])
		if ok then
			mine[pass] = mine[pass] or has == true -- (an answer from before the purchase may come after it)
			player:SetAttribute(Config.passAttribute(pass), mine[pass])
		elseif fresh and mine[pass] == false then
			mine[pass] = nil -- a pre-purchase "no" must not prevent a retry after an outage
		end
	end
	return mine[pass]
end

local function askAll(player: Player)
	for pass in Config.PASSES do
		while Passes.owns(player, pass) == nil and player.Parent do
			task.wait(AGAIN)
		end
	end
end

function Passes.start()
	-- bought while playing. The event only says when to ask: the answer is Roblox's.
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, bought)
		for pass, passId in Config.PASSES do
			if bought and passId == id then
				Passes.owns(player, pass, true)
			end
		end
	end)
	Players.PlayerAdded:Connect(askAll)
	for _, player in Players:GetPlayers() do
		task.spawn(askAll, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		known[player] = nil
	end)
end

return Passes
