-- Gifts for another player (Config.PASS_GIFTS and the gift cash packs; client/HudGift). A receipt names only the buyer, so who a gift is for
-- goes into the buyer's account record (Slots.wantGift) before Roblox's window opens. The receipt then fixes it for that PurchaseId in the
-- buyer's account (Slots.bindGift) and delivers into the receiver's account (Slots.receiveGift), each once per PurchaseId; Roblox hears
-- PurchaseGranted only after both writes. The receiver's slot saves are never written here (another server may hold them): their server
-- takes the gift from the account record now if it hears of it (MessagingService), else at their next join.
-- One gift of a kind at a time: a second pick would change who the first receipt is for. It is free again once that receipt is bound or
-- Roblox says its window was closed unpaid. A pick this server knows nothing about (made on another one, or before a crash) is over when
-- the buyer has been here for SETTLE seconds: Roblox sends every open receipt again when they join, so rejoining always frees it.
local MarketplaceService = game:GetService("MarketplaceService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Slots = require(ReplicatedStorage.Shared.Slots)
local Analytics = require(script.Parent.Analytics)
local Save = require(script.Parent.Save)

local GiftShop = {}

local RETRY = 5 -- seconds between tries while the data store is down
local SETTLE = 60
local TOPIC = "Gifts" -- MessagingService: a receiver's user id, to whichever server they are on
local WAIT = "Checking your last gift. Try again in a minute."
local STUCK = "Your last gift like this is still on its way. Try again soon, or rejoin to start over."
local remotes, profiles, credit
local asked = setmetatable({}, { __mode = "k" }) -- [player] = os.clock() of their last lookup
local since = setmetatable({}, { __mode = "k" }) -- [player] = os.clock() when they came
local picks = setmetatable({}, { __mode = "k" }) -- [player][gift product] = "open" (being picked, or its window is up), "paid" (its receipt is due), false = called off, nil = not known here

local function picksOf(player: Player)
	picks[player] = picks[player] or {}
	return picks[player]
end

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
	for i, n in news or {} do
		if i > 1 then
			task.wait(5) -- a phone shows one line at a time
			if not player.Parent then
				return
			end
		end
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
	local id, to = receipt.PurchaseId, nil :: number?
	local mine = picksOf(buyer)
	mine[receipt.ProductId] = "paid"
	while not Save.account(buyer.UserId, buyer, function(acc)
		to = Slots.bindGift(acc, id, receipt.ProductId, buyer.UserId)
	end) do
		task.wait(RETRY)
		if not buyer.Parent then -- left: the receipt comes back at their next join
			return Decision.NotProcessedYet
		end
	end
	mine[receipt.ProductId] = nil
	local here = Players:GetPlayerByUserId(to)
	while not Save.account(to, here, function(acc, new)
		Slots.receiveGift(acc, id, gift, buyer.Name, new)
	end) do
		task.wait(RETRY)
		if not buyer.Parent then
			return Decision.NotProcessedYet
		end
	end
	Analytics.sold(buyer, "gift")
	if here then
		task.spawn(GiftShop.arrived, here)
	else
		task.spawn(pcall, MessagingService.PublishAsync, MessagingService, TOPIC, to)
	end
	if to ~= buyer.UserId then
		task.spawn(function()
			remotes.Shop:FireClient(buyer, "toast", "Sent! " .. (nameOf(to) or "They") .. " got " .. gift.name .. ".")
		end)
	end
	return Decision.PurchaseGranted
end

-- Books who the gift is for and opens Roblox's window (from here: then this server hears how it closed). settled as in Slots.wantGift.
local function send(player: Player, a: number, gift, b: number, settled: boolean)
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
	local mine, booked = picksOf(player), false
	if mine[b] ~= "open" then -- an older receipt came in meanwhile
		return false, WAIT
	elseif not Save.account(player.UserId, player, function(acc)
		booked = Slots.wantGift(acc, b, a, settled or booked) -- (booked: a write that went through although the store said no)
		return booked
	end) then
		return false, "Couldn't reach your save. Try again."
	elseif not booked then
		return false, WAIT
	end
	mine[b] = "open"
	if not pcall(MarketplaceService.PromptProductPurchase, MarketplaceService, player, b) then
		return false, "That didn't work. Try again."
	end
	return true, name
end

-- client/HudGift: "who" (a username) -> {id, name}; "pick" (user id, gift product) -> true when Roblox's window is opening.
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
	local mine = picksOf(player)
	local before = mine[b]
	if before then
		return false, STUCK
	end
	mine[b] = "open" -- (before anything yields: two picks at once are one)
	local ok, text = send(player, a, gift, b, before == false or os.clock() - (since[player] or math.huge) >= SETTLE)
	if not ok and mine[b] == "open" then
		mine[b] = before
	end
	return ok, text
end

-- credit(player, kind, sku, says) = server/Purchases': what the account has booked for their slot into the till.
function GiftShop.start(r, p, c)
	remotes, profiles, credit = r, p, c
	remotes.Gift.OnServerInvoke = request
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(uid, product, bought)
		local player = Players:GetPlayerByUserId(uid)
		local mine = player and picks[player]
		if mine and mine[product] == "open" then -- ("paid": the receipt was quicker than this, and has the last word)
			mine[product] = if bought then "paid" else false
		end
	end)
	task.spawn(pcall, MessagingService.SubscribeAsync, MessagingService, TOPIC, function(message)
		local player = Players:GetPlayerByUserId(tonumber(message.Data) or 0)
		if player then
			GiftShop.arrived(player)
		end
	end)
	local function joined(player: Player) -- gifts that came while they were away
		since[player] = os.clock()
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
