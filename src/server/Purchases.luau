-- Robux purchases of salon cash (Config.CASH_PACKS). The cash and the purchase id go into the same profile, so one write keeps
-- both or neither: a receipt that comes again (rejoin, crash, another server) finds its id and is only acknowledged.
-- Roblox hears PurchaseGranted after that write and never before it; an open receipt comes back at the next join or purchase.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Save = require(script.Parent.Save)
local Analytics = require(script.Parent.Analytics)

local Purchases = {}

local RETRY = 5 -- seconds between tries while the data store is down
local KEEP = 100 -- purchase ids kept: every new purchase also redelivers the open ones, so an open one is never this old

-- profiles = Shift's [Player] = profile. Call before anything yields: with no callback set, Roblox closes receipts unpaid.
function Purchases.start(remotes, profiles)
	local Decision = Enum.ProductPurchaseDecision
	MarketplaceService.ProcessReceipt = function(receipt)
		local pack = Config.CASH_BY_PRODUCT[receipt.ProductId]
		if not pack then
			warn("[Purchases] no pack for product", receipt.ProductId)
			return Decision.NotProcessedYet
		end
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		while player and player.Parent and not profiles[player] do -- receipts come at join, before the profile has loaded
			task.wait(0.2)
		end
		local prof = player and profiles[player]
		if not prof then
			return Decision.NotProcessedYet
		end
		if not table.find(prof.receipts, receipt.PurchaseId) then -- no yield from here to the end of this block
			prof.cash += pack.cash
			Analytics.cash(player, pack.cash, prof.cash, "IAP", tostring(receipt.ProductId))
			table.insert(prof.receipts, receipt.PurchaseId)
			if #prof.receipts > KEEP then
				table.remove(prof.receipts, 1)
			end
			remotes.Shop:FireClient(player, "profile", prof)
			remotes.Shop:FireClient(player, "toast", "Thank you! $" .. pack.cash .. " is in your till.")
		end
		while not Save.save(player, prof) do
			task.wait(RETRY)
			if profiles[player] ~= prof then -- left: the last save carries the id, the next join closes the receipt
				return Decision.NotProcessedYet
			end
		end
		return Decision.PurchaseGranted
	end
end

return Purchases
