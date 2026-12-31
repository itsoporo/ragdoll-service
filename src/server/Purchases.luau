-- Robux purchases of salon cash (Config.CASH_PACKS), the Starter Pack (Config.STARTER: cash and gloves), After Hours plays (Config.AFTER) and Nose Plugs (Config.PLUGS: bought, or the reward of an ad, whose receipt comes here too). The purchase id and the cash it is worth go into the account record in one write
-- (Shared.Slots): a receipt that comes again (rejoin, crash, another server, another save slot) finds its id and is only acknowledged.
-- Roblox hears PurchaseGranted after that write and never before it; an open receipt comes back at the next join or purchase.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Save = require(script.Parent.Save)
local Analytics = require(script.Parent.Analytics)
local GiftShop = require(script.Parent.GiftShop)
local PromoCodes = require(script.Parent.PromoCodes)

local Purchases = {}

local RETRY = 5 -- seconds between tries while the data store is down

-- profiles = Shift's [Player] = profile. Call before anything yields: with no callback set, Roblox closes receipts unpaid.
function Purchases.start(remotes, profiles, show)
	local Decision = Enum.ProductPurchaseDecision
	local function profileOf(player: Player?) -- waits while a slot is loading: receipts come at join, before the profile has loaded
		while player and player.Parent and not profiles[player] do
			task.wait(0.2)
		end
		return player and profiles[player]
	end
	-- What the account has booked for the slot they play goes into the till now (else when that slot is opened next).
	-- says(due, away) = the toast, nil = none. Returns the amount and whether they are a guest in somebody else's salon.
	local function credit(player: Player, kind: string, sku: string?, says: ((number, boolean) -> string)?): (number, boolean)
		local prof = profiles[player]
		local due, plays = 0, 0
		if prof then
			due, plays = Save.claim(player, prof)
		end
		local away = false
		if due > 0 or plays > 0 then
			if due > 0 then
				Analytics.cash(player, due, prof.cash, kind, sku)
			end
			away = show and show(player) or false
			if not show then
				remotes.Shop:FireClient(player, "profile", prof)
			end
			if says then
				remotes.Shop:FireClient(player, "toast", says(due, away))
			end
			task.spawn(Save.save, player, prof)
		end
		return due, away
	end
	GiftShop.start(remotes, profiles, credit)
	PromoCodes.start(remotes, profiles, credit)
	MarketplaceService.ProcessReceipt = function(receipt)
		if Config.GIFT_BY_PRODUCT[receipt.ProductId] then
			return GiftShop.receipt(receipt, Decision)
		end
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
		while not Save.purchase(player, receipt.PurchaseId, pack.cash, slot, pack.pass, pack.plays, pack.plugs) do
			task.wait(RETRY)
			if not player.Parent then -- left: the receipt comes back at the next join
				return Decision.NotProcessedYet
			end
		end
		if pack.plugs then
			if receipt.ProductPurchaseChannel ~= Enum.ProductPurchaseChannel.AdReward then
				Analytics.sold(player, "nosePlugs")
			end
			return Decision.PurchaseGranted -- (server/NosePlugs sees them in the account, and says so)
		end
		Analytics.sold(player, pack.pass or (if pack.plays then "afterPlay" else "cash"))
		-- booked. Into the till now, or when the slot it was bought in is opened next (they may have left or changed slots meanwhile)
		profileOf(player)
		credit(player, "IAP", tostring(receipt.ProductId), function(due, away)
			if pack.plays and due == 0 then
				return "Thank you! You can play the minigame again."
			elseif pack.pass then
				return "Thank you! Your new gloves are under STYLE, and $" .. due .. (if away then " is in your own salon's till." else " is in your till.")
			end
			return "Thank you! $" .. due .. (if away then " is in your own salon's till." else " is in your till.")
		end)
		return Decision.PurchaseGranted
	end
end

return Purchases
