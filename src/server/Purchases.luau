-- Robux purchases of salon cash (Config.CASH_PACKS). The purchase id and the cash it is worth go into the account record in one write
-- (Shared.Slots): a receipt that comes again (rejoin, crash, another server, another save slot) finds its id and is only acknowledged.
-- Roblox hears PurchaseGranted after that write and never before it; an open receipt comes back at the next join or purchase.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Save = require(script.Parent.Save)
local Analytics = require(script.Parent.Analytics)

local Purchases = {}

local RETRY = 5 -- seconds between tries while the data store is down

-- profiles = Shift's [Player] = profile. Call before anything yields: with no callback set, Roblox closes receipts unpaid.
function Purchases.start(remotes, profiles)
	local Decision = Enum.ProductPurchaseDecision
	local function profileOf(player: Player?) -- waits while a slot is loading: receipts come at join, before the profile has loaded
		while player and player.Parent and not profiles[player] do
			task.wait(0.2)
		end
		return player and profiles[player]
	end
	MarketplaceService.ProcessReceipt = function(receipt)
		local pack = Config.CASH_BY_PRODUCT[receipt.ProductId]
		if not pack then
			warn("[Purchases] no pack for product", receipt.ProductId)
			return Decision.NotProcessedYet
		end
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		local active = profileOf(player)
		if not active or active.demo then
			return Decision.NotProcessedYet
		end
		local slot = Save.slotOf(player) -- keep the original destination through every retry
		while not Save.purchase(player, receipt.PurchaseId, pack.cash, slot) do
			task.wait(RETRY)
			if not player.Parent then -- left: the receipt comes back at the next join
				return Decision.NotProcessedYet
			end
		end
		-- booked. Into the till now, or when the slot it was bought in is opened next (they may have left or changed slots meanwhile)
		local prof = profileOf(player)
		local due = if prof then Save.claim(player, prof) else 0
		if due > 0 then
			Analytics.cash(player, due, prof.cash, "IAP", tostring(receipt.ProductId))
			remotes.Shop:FireClient(player, "profile", prof)
			remotes.Shop:FireClient(player, "toast", "Thank you! $" .. due .. " is in your till.")
			task.spawn(Save.save, player, prof)
		end
		return Decision.PurchaseGranted
	end
end

return Purchases
