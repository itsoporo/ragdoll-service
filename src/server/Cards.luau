-- Stylist cards, server side: anybody on this server may look at anybody's, "show everyone" pushes yours to your salon, and the stamps on it are handed
-- out as Roblox badges. The numbers are Shared.Stylist's, counted by Shift.
-- The bought border and seal (Config.PASSES.fancyCard, Shared.CardStyle) go with the card for as long as they own the pass.
-- Remotes (in ReplicatedStorage.Remotes, created here):
--   CardRequest RemoteFunction: ("get", userId) -> {userId, name, stats} | nil; ("show") -> ok, message
--   Own get also returns edition and pin. ("pin", {edition, id, on}) -> ok, pinned id or nil
--   ("style", "border,seal" | "") -> ok, message: how their card looks to everybody
--   CardEvent RemoteEvent server->client: (card) = somebody shows you theirs
local BadgeService = game:GetService("BadgeService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CardStyle = require(Shared.CardStyle)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Stylist = require(Shared.Stylist)
local Passes = require(script.Parent.Passes)
local Room = require(script.Parent.Room)

local Cards = {}

local SHOW_WAIT = 15 -- seconds between two "show everyone" of one player
local ROUND = 5 -- seconds between two looks for newly earned badges
local TRIES = 3 -- per badge and visit: a badge that will not go out is no reason to keep asking Roblox

local ctx -- {profiles = {[Player]=profile}} (Shift's)
local event
-- by player, weak: gone with them
local shownAt = setmetatable({}, { __mode = "k" })
local buckets = setmetatable({}, { __mode = "k" })
local tried = setmetatable({}, { __mode = "k" }) -- [Player][badge id] = failed tries, or true = has it
local editions = setmetatable({}, { __mode = "k" }) -- by profile: a tap in flight cannot follow a slot change
local nextEdition = 0
local notices = setmetatable({}, { __mode = "k" }) -- by profile: {summary, pin} = the closing card that said a pinned stamp was earned

-- Only on delivery to the worker: the shared till and the saved truck never carry a pin notice. An earned stamp comes off the card, and
-- the same closing card says so every time it is shown (back from the title, after a minigame).
function Cards.summary(prof, summary)
	if not summary then return nil end
	local out, b, told = table.clone(summary), Stylist.badge(prof.pin), notices[prof]
	if b then
		local stats = Stylist.stats(prof)
		local earned = Stylist.has(stats, b)
		out.pin = { id = b.id, have = Stylist.progress(stats, b), earned = earned }
		if earned then
			notices[prof], prof.pin = { summary = summary, pin = out.pin }, nil
		end
	elseif told and told.summary == summary then
		out.pin = told.pin
	end
	return out
end

local function card(player: Player)
	local prof = ctx.profiles[player]
	return { userId = player.UserId, name = player.DisplayName, stats = Stylist.stats(prof),
		staff = player:GetAttribute("Staff") == true,
		plus = player.HasRobloxSubscription == true, -- a Roblox Plus card is gold (client/StylistCard)
		style = if Passes.known(player, "fancyCard") then CardStyle.clean(prof.card) else nil }
end

local function onRequest(player: Player, kind, arg)
	local t = os.clock()
	local b = buckets[player] or { tokens = 8, t = t }
	buckets[player] = b
	b.tokens, b.t = math.min(8, b.tokens + (t - b.t) * 3), t
	if b.tokens < 1 then
		return nil, "Slow down"
	end
	b.tokens -= 1
	if kind == "get" then
		for p in ctx.profiles do
			if p.UserId == arg and (p == player or not ctx.profiles[p].testSlot) then
				local out = card(p)
				if p == player then
					local prof = ctx.profiles[p]
					if not editions[prof] then
						nextEdition += 1
						editions[prof] = nextEdition
					end
					local pin = Stylist.badge(prof.pin)
					out.edition = editions[prof]
					out.pin = if pin and not Stylist.has(out.stats, pin) then pin.id else nil
				end
				return out
			end
		end
		return nil, "Still loading"
	elseif kind == "pin" then
		local prof = ctx.profiles[player]
		local stamp = type(arg) == "table" and Stylist.badge(arg.id)
		if not stamp or not prof or not arg.edition or arg.edition ~= editions[prof] or Stylist.has(Stylist.stats(prof), stamp) then
			return false
		end
		-- Saved with the slot on autosave, closing and exit. Browsing stamps never queues store writes.
		if arg.on == true then
			prof.pin = stamp.id
		elseif prof.pin == stamp.id then
			prof.pin = nil
		end
		return true, prof.pin
	elseif kind == "style" then
		local style = CardStyle.clean(arg)
		local owns = style and Passes.owns(player, "fancyCard") -- (may yield)
		if style and not owns then
			return false, if owns == nil then "Roblox isn't answering. Try again soon." else "You don't own that yet"
		end
		local prof = ctx.profiles[player]
		if not prof then
			return nil, "Still loading"
		end
		prof.card = style -- saved with the account, like the other settings
		return true
	elseif kind == "show" then
		local s = Room.of(player)
		if not s then
			return false, "Still loading"
		elseif t - (shownAt[player] or -SHOW_WAIT) < SHOW_WAIT then
			return false, "They just saw it!"
		end
		shownAt[player] = t
		for _, p in Room.viewers(s) do
			if p ~= player then
				event:FireClient(p, card(player))
			end
		end
		return true, "Everyone here is looking at your card!"
	end
	return nil, "Unknown request"
end

-- Gives `player` the badges of the stamps they have. Yields. Never raises, and says nothing to the player: Roblox shows its own note.
local function award(player: Player)
	local ids = {}
	for _, b in Config.BADGES do
		if tonumber(b.badge) then -- "" = not created yet
			table.insert(ids, tonumber(b.badge))
		end
	end
	if #ids == 0 then
		return
	end
	local mine = tried[player]
	if not mine then
		mine = {}
		tried[player] = mine
		local ok, owned = pcall(BadgeService.GetUserBadgesAsync, BadgeService, player.UserId, ids)
		for _, o in if ok then owned else {} do
			mine[o.BadgeId] = true
		end
	end
	local prof = ctx.profiles[player]
	local stats = prof and not prof.demo and Stylist.stats(prof)
	for _, b in if stats then Config.BADGES else {} do
		local id = tonumber(b.badge)
		local n = id and (mine[id] or 0)
		if id and n ~= true and n < TRIES and Stylist.has(stats, b) and ctx.profiles[player] == prof then
			local ok, given = pcall(BadgeService.AwardBadgeAsync, BadgeService, player.UserId, id)
			mine[id] = if ok and given then true else n + 1
			if mine[id] == TRIES then
				warn("[Cards] badge", b.id, id, "not awarded:", given)
			end
		end
	end
end

local function remote(class: string, name: string)
	local folder = Net.get().Op.Parent
	local r = folder:FindFirstChild(name) or Instance.new(class)
	r.Name = name
	r.Parent = folder
	return r
end

-- context: Shift's profiles table (shared by reference).
function Cards.start(context)
	ctx = context
	event = remote("RemoteEvent", "CardEvent")
	remote("RemoteFunction", "CardRequest").OnServerInvoke = onRequest
	task.spawn(function()
		while true do
			task.wait(ROUND)
			for p in table.clone(ctx.profiles) do -- a copy: awarding yields
				award(p)
			end
		end
	end)
end

return Cards
