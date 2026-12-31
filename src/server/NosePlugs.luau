-- Nose Plugs (Config.PLUGS): whoever buys them, or watches a rewarded video ad to its end, works half an hour without a sneeze, and so does everybody in their salon.
-- The client only asks. Roblox reports a finished ad, like a purchase, as a receipt for the developer product, and server/Purchases writes the time
-- they end into the account with that receipt's id (Slots `plugs`, real time): a rejoin, another slot or another server keeps them.
-- Room key "plugs" = when they end (os.time()), nil = none in: the longest of those who work there. They win from The Great Achoo too.
-- In a test slot, and in Studio before the product exists, asking puts them in at once, without an ad and without saving anything.
local AdService = game:GetService("AdService")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Room = require(script.Parent.Room)
local Save = require(script.Parent.Save)

local NosePlugs = {}

local PLUGS = Config.PLUGS
local trial = setmetatable({}, { __mode = "k" }) -- [profile] = when the ones put in for a test end
local watching = setmetatable({}, { __mode = "k" }) -- [Player] = true while their ad runs

local function ends(player: Player): number
	local prof = Room.profiles[player]
	if prof and (prof.demo or trial[prof]) then
		return trial[prof] or 0
	end
	local acc = Save.record(player)
	return acc and acc.plugs or 0
end

function NosePlugs.active(s): boolean
	return (s.shared.plugs or 0) > os.time()
end

local function refresh(s)
	local last = 0
	for p in s.present do
		last = math.max(last, ends(p))
	end
	local now, was = os.time(), s.shared.plugs
	local new = if last > now then last else nil
	if new == was then
		return
	end
	Room.set(s, "plugs", new)
	Room.tell(s, "toast", if new then string.format("Nose Plugs are in: no sneezing for %d min!", math.ceil((new - now) / 60)) else "The Nose Plugs are out. Sneezes are back!")
end

-- "watch" from a client: true once the ad has run (the receipt pays, not this answer).
local function watch(player: Player): boolean
	local s, prof = Room.of(player), Room.profiles[player]
	if not s or not prof or watching[player] or Room.away(s, player) or NosePlugs.active(s) then
		return false
	elseif prof.testSlot or (PLUGS.product <= 0 and RunService:IsStudio()) then
		trial[prof] = os.time() + PLUGS.plugs
		refresh(s)
		return true
	elseif not PLUGS.ads or PLUGS.product <= 0 or prof.demo then
		return false
	end
	watching[player] = true
	local ok, result = pcall(function()
		if PolicyService:GetPolicyInfoForPlayerAsync(player).AreAdsAllowed ~= true then
			return nil
		end
		return AdService:ShowRewardedVideoAdAsync(player, AdService:CreateAdRewardFromDevProductId(PLUGS.product))
	end)
	watching[player] = nil
	if not ok then
		warn("[NosePlugs]", result)
	end
	return ok and result == Enum.ShowAdResult.ShowCompleted
end

function NosePlugs.start()
	Net.get().Plugs.OnServerInvoke = watch
	task.spawn(function()
		while true do -- people come and go, receipts arrive, time runs out
			for _, s in Room.all do
				refresh(s)
			end
			task.wait(1)
		end
	end)
end

return NosePlugs
