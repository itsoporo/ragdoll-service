-- Gifts for another player (Config.PASS_GIFTS and the gift cash packs; client/HudGift). A receipt names only the buyer, so who a gift is for
-- goes into the buyer's account record (Slots.wantGift) before Roblox's window opens. The receipt then fixes it for that PurchaseId in the
-- buyer's account (Slots.bindGift) and delivers into the receiver's account (Slots.receiveGift), each once per PurchaseId; Roblox hears
-- PurchaseGranted only after both writes. The receiver's slot saves are never written here (another server may hold them): their server
-- takes the gift from the account record now if it hears of it (MessagingService), else at their next join.
local MarketplaceService = game:GetService("MarketplaceService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Slots = require(ReplicatedStorage.Shared.Slots)
local Save = require(script.Parent.Save)

local GiftShop = {}

local RETRY = 5 -- seconds between tries while the data store is down
local TOPIC = "Gifts" -- MessagingService: a receiver's user id, to whichever server they are on
local remotes, profiles, credit
local asked = setmetatable({}, { __mode = "k" }) -- [player] = os.clock() of their last lookup

local function slow(player: Player, gap: number): boolean
	local t = os.clock()
	if t - (asked[player] or -math.huge) < gap then
		return true
	end
	asked[player] = t
	return false
end

local function nameOf(uid: number): string?
	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, uid)
	return if ok and type(name) == "string" then name else nil
end

-- What their account says came for them: the cash for the slot they play into the till, and a line for each gift, once.
function GiftShop.arrived(player: Player)
	local news
	local acc = Save.account(player.UserId, player, function(acc)
		news = acc.news
		if #news == 0 then
			return false -- a read: still refreshes this server's copy (passes, cash due)
		end
		acc.news = {}
	end)
	if not acc or not player.Parent then
		return
	end
	if profiles[player] then
		credit(player, "Gift", nil, nil)
	end
	for _, n in news or {} do
		remotes.Shop:FireClient(player, "toast", n.from .. " sent you a gift: " .. n.what .. "!")
	end
end

-- MarketplaceService.ProcessReceipt for a gift product (server/Purchases).
function GiftShop.receipt(receipt, Decision)
	local gift = Config.GIFT_BY_PRODUCT[receipt.ProductId]
	local buyer = Players:GetPlayerByUserId(receipt.PlayerId)
	if not gift or not buyer then
		return Decision.NotProcessedYet
	end
	local id, to = receipt.PurchaseId, nil
	while not Save.account(buyer.UserId, buyer, function(acc)
		to = Slots.bindGift(acc, id, receipt.ProductId)
	end) do
		task.wait(RETRY)
		if not buyer.Parent then -- left: the receipt comes back at their next join
			return Decision.NotProcessedYet
		end
	end
	if not to then
		warn("[GiftShop] nobody was picked for", id) -- never granted: Roblox gives the Robux back
		return Decision.NotProcessedYet
	end
	local here = Players:GetPlayerByUserId(to)
	while not Save.account(to, here, function(acc, new)
		Slots.receiveGift(acc, id, gift, buyer.Name, new)
	end) do
		task.wait(RETRY)
		if not buyer.Parent then
			return Decision.NotProcessedYet
		end
	end
	if here then
		task.spawn(GiftShop.arrived, here)
	else
		task.spawn(pcall, MessagingService.PublishAsync, MessagingService, TOPIC, to)
	end
	task.spawn(function()
		remotes.Shop:FireClient(buyer, "toast", "Sent! " .. (nameOf(to) or "They") .. " got " .. gift.name .. ".")
	end)
	return Decision.PurchaseGranted
end

-- client/HudGift: "who" (a username) -> {id, name}; "pick" (user id, gift product) -> true when Roblox's window may open.
local function request(player: Player, kind: any, a: any, b: any)
	if kind == "who" then
		if type(a) ~= "string" or #a < 3 or #a > 20 or string.find(a, "[^%w_]") then
			return nil, "Type their Roblox username."
		elseif slow(player, 0.5) then
			return nil, "One moment..."
		end
		local ok, uid = pcall(Players.GetUserIdFromNameAsync, Players, a)
		if not ok or type(uid) ~= "number" then
			return nil, "Nobody on Roblox is called " .. a .. "."
		end
		return { id = uid, name = nameOf(uid) or a }
	elseif kind ~= "pick" then
		return nil
	end
	local gift = type(b) == "number" and Config.GIFT_BY_PRODUCT[b]
	if type(a) ~= "number" or a < 1 or a % 1 ~= 0 or not gift then
		return false, "Pick somebody and a gift."
	elseif a == player.UserId then
		return false, "Gifts are for somebody else."
	elseif player:GetAttribute("TestingSalon") then
		return false, "Purchases are off in test slots."
	elseif slow(player, 1) then
		return false, "One moment..."
	end
	local name = nameOf(a)
	if not name then
		return false, "Couldn't find that player. Try again."
	end
	if gift.pass then -- refuse before anybody pays for what they have; an unanswered question is a no
		local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, a, Config.PASSES[gift.pass])
		local acc = ok and Save.account(a, Players:GetPlayerByUserId(a), function()
			return false
		end)
		if not acc then
			return false, "Couldn't check what " .. name .. " has. Try again."
		elseif has or acc.passes[gift.pass] then
			return false, name .. " already has " .. gift.name .. "."
		end
	end
	if not Save.account(player.UserId, player, function(acc)
		Slots.wantGift(acc, b, a)
	end) then
		return false, "Couldn't reach your save. Try again."
	end
	return true, name
end

-- credit(player, kind, sku, says) = server/Purchases': what the account has booked for their slot into the till.
function GiftShop.start(r, p, c)
	remotes, profiles, credit = r, p, c
	remotes.Gift.OnServerInvoke = request
	task.spawn(pcall, MessagingService.SubscribeAsync, MessagingService, TOPIC, function(message)
		local player = Players:GetPlayerByUserId(tonumber(message.Data) or 0)
		if player then
			GiftShop.arrived(player)
		end
	end)
	local function joined(player: Player) -- gifts that came while they were away
		while player.Parent and not profiles[player] do
			task.wait(1)
		end
		if player.Parent then
			GiftShop.arrived(player)
		end
	end
	Players.PlayerAdded:Connect(joined)
	for _, player in Players:GetPlayers() do
		task.spawn(joined, player)
	end
end

return GiftShop
