-- Moderators' chat commands (design/ADMIN.md). Every line is checked here, on the server, each time it is used; Shared.AdminRules reads it.
local DataStoreService = game:GetService("DataStoreService")
local GroupService = game:GetService("GroupService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")
local TextService = game:GetService("TextService")

local Shared = game:GetService("ReplicatedStorage").Shared
local Net = require(Shared.Net)
local Rules = require(Shared.AdminRules)
local Slots = require(Shared.Slots)
local Analytics = require(script.Parent.Analytics)
local OwnerTools = require(script.Parent.OwnerTools)
local Room = require(script.Parent.Room)
local Save = require(script.Parent.Save)
local Shift = require(script.Parent.Shift)

-- WHO MAY USE THEM, besides the owner of the group (always). [user id] = the rank they act with: they can only kick, ban or reset
-- people below it. Fans who join the group have rank 1, so give moderators 100.
local MODERATORS: { [number]: number } = {
	-- [123456789] = 100, -- TheirName
}
-- Everybody with at least this rank in Factorial Studios is a moderator too. 255 = only the owner. Never 1: that is every fan.
local MIN_RANK = 255

local GAP = 1 -- seconds between two commands of one person
local Admin = {}
local busy = setmetatable({}, { __mode = "k" })
local remotes

local function reply(p: Player, text: string)
	-- (the chat window reads rich text)
	remotes.Shop:FireClient(p, "admin", (string.gsub(text, "[<>&]", { ["<"] = "&lt;", [">"] = "&gt;", ["&"] = "&amp;" })))
end

-- nil = Roblox does not say who the owner is or what rank they have: then nobody may do anything to anybody.
local function level(uid: number): number?
	local owner = OwnerTools.ownerId()
	if not owner then
		return nil
	elseif uid == owner then
		return math.huge
	end
	local ok, rank = pcall(function()
		local top = 0
		for _, role in GroupService:GetRolesInGroupAsync(uid, game.CreatorId).Roles do
			top = math.max(top, role.Rank)
		end
		return top
	end)
	return if ok then Rules.level(uid, owner, rank, MODERATORS[uid]) else nil
end

-- A name or user id -> id and name, whether they are here or not.
local function find(target): (number?, string?)
	local lower = string.lower(tostring(target))
	for _, p in Players:GetPlayers() do
		if p.UserId == target or (type(target) == "string" and string.lower(p.Name) == lower) then
			return p.UserId, p.Name
		end
	end
	local ok, found = pcall(function()
		return if type(target) == "number" then Players:GetNameFromUserIdAsync(target) else Players:GetUserIdFromNameAsync(target)
	end)
	if not ok or not found then
		return nil
	elseif type(target) == "number" then
		return target, found
	end
	return found, target
end

local function filtered(p: Player, text: string): string?
	local ok, clean = pcall(function()
		return TextService:FilterStringAsync(text, p.UserId):GetNonChatStringForBroadcastAsync()
	end)
	return if ok then clean else nil
end

-- One entry per use, under the id of whoever it was done to: "<target>/<time>_<random>" in the Creator Hub's data store manager.
local function record(p: Player, line: string, uid: number, result: string)
	print(string.format("[Admin] %s (%d) on %d: %s -> %s", p.Name, p.UserId, uid, line, result))
	task.spawn(function()
		local key = uid .. "/" .. os.time() .. "_" .. string.sub(HttpService:GenerateGUID(false), 1, 8)
		local ok, err = pcall(function()
			DataStoreService:GetDataStore("AdminLog_v1"):SetAsync(key, { at = os.date("!%Y-%m-%d %H:%M:%S"), by = p.UserId, name = p.Name, line = line, result = result }, { uid })
		end)
		if not ok then
			warn("[Admin] log entry not stored:", err)
		end
	end)
end

local DO = {} -- (p, cmd, uid, name, them = the Player if they are on this server) -> what to tell the moderator

function DO.lookup(_, _, uid, name, them)
	local new = false
	local acc = Save.account(uid, them, function(_, isNew)
		new = isNew
		return false -- only a look
	end)
	if not acc then
		return "The data store does not answer. Try again."
	end
	local prof, at = them and Shift.profiles[them], them and Save.slotOf(them)
	local lines = { name .. ", id " .. uid .. (if them then ", on this server" else ", not on this server") }
	for n = 1, Slots.ALL + Slots.COOP do
		local open = prof and n == at and not prof.demo
		local s = if open then Slots.summary(prof, 0) else acc.slots[tostring(n)]
		if s then
			table.insert(lines, string.format("%s: day %d, $%d, %d served%s", if n > Slots.ALL then "Co-op " .. n - Slots.ALL else "Slot " .. n,
				s.day, s.cash, s.served, if open then " (playing)" else ""))
		end
	end
	if #lines == 1 then
		table.insert(lines, if new then "Never played." else "No saves.")
	end
	return table.concat(lines, "\n")
end

function DO.kick(p, cmd, _, name, them)
	if not them then
		return name .. " is not on this server."
	end
	local why = if cmd.text ~= "" then filtered(p, cmd.text) else nil
	them:Kick("A moderator removed you from this server." .. (if why then " Reason: " .. why else ""))
	return "Kicked " .. name .. "."
end

function DO.ban(p, cmd, uid, name)
	-- Alternate accounts are banned along with it (Roblox's default). Players.BanningEnabled has to be on (design/ADMIN.md).
	local ok, err = pcall(function()
		Players:BanAsync({ UserIds = { uid }, Duration = cmd.seconds, DisplayReason = cmd.text, ApplyToUniverse = true,
			PrivateReason = string.format("By %s (%d): %s", p.Name, p.UserId, cmd.text) })
	end)
	return if ok then "Banned " .. name .. " (" .. uid .. ")." else "NOT banned: " .. tostring(err)
end

function DO.unban(_, _, uid, name)
	local ok, err = pcall(function()
		Players:UnbanAsync({ UserIds = { uid }, ApplyToUniverse = true })
	end)
	return if ok then "Unbanned " .. name .. " (" .. uid .. ")." else "NOT unbanned: " .. tostring(err)
end

-- shortcut: /money and /reset only for people on this server, whose save this server holds; offline ones need a mailbox in the account record.
function DO.money(_, cmd, _, name, them)
	local prof = them and Shift.profiles[them]
	if not prof or prof.demo then
		return name .. " has to be on this server with a salon open."
	end
	prof.cash += cmd.amount -- into the profile this server is holding: the next autosave carries it
	Analytics.cash(them, cmd.amount, prof.cash, "Gift", "admin")
	Room.profile(them)
	remotes.Shop:FireClient(them, "toast", "A moderator gave you $" .. cmd.amount .. "!")
	local slot = Save.slotOf(them)
	return "Gave " .. name .. " $" .. cmd.amount .. " in slot " .. slot .. ". They have $" .. prof.cash .. "."
		.. (if Save.save(them, prof) then "" else " Not saved yet: the next autosave tries again.")
end

function DO.reset(_, _, _, name, them)
	if not them or not Room.of(them) or not Shift.profiles[them] or Shift.profiles[them].demo then
		return name .. " has to be on this server with a salon open."
	elseif not Shift.switch(them, 1, true, Slots.ALL + Slots.COOP) then
		return "NOT finished: some of " .. name .. "'s saves may be left. Run it again."
	end
	remotes.Shop:FireClient(them, "toast", "A moderator reset your saves.")
	return "Wiped every save of " .. name .. ". They start over in slot 1."
end

local function run(p: Player, line: string)
	local mine = level(p.UserId)
	if not mine then
		if MODERATORS[p.UserId] then
			reply(p, "Roblox does not answer about the group. Try again.")
		end
		return
	elseif not Rules.allowed(mine, MIN_RANK, MODERATORS[p.UserId]) then
		return
	end
	local cmd, wrong = Rules.parse(line)
	if not cmd then
		reply(p, wrong)
		return
	elseif cmd.id == "cmds" then
		local list = {}
		for _, c in Rules.COMMANDS do
			table.insert(list, c.usage .. " : " .. c.what)
		end
		reply(p, table.concat(list, "\n"))
		return
	elseif cmd.id == "announce" then
		local text = filtered(p, cmd.text)
		if text then
			-- shortcut: this server only; MessagingService when a notice has to reach all of them
			remotes.Shop:FireAllClients("toast", "Moderator: " .. text)
		end
		local result = if text then "Announced: " .. text else "Roblox's text filter does not answer. Try again."
		record(p, line, p.UserId, result)
		reply(p, result)
		return
	end
	local uid, name = find(cmd.target)
	if not uid then
		reply(p, "Nobody found called " .. cmd.target .. ". Use the username, not the display name.")
		return
	end
	local why
	if cmd.id == "money" and uid == p.UserId and mine ~= math.huge then
		why = "Not to yourself."
	elseif cmd.id == "kick" or cmd.id == "ban" or (cmd.id == "reset" and uid ~= p.UserId) then
		local theirs = level(uid)
		if not theirs then
			why = "Roblox does not answer about their rank. Try again."
		elseif theirs >= mine then
			why = name .. " ranks as high as you or higher."
		end
	end
	local result = why or DO[cmd.id](p, cmd, uid, name, Players:GetPlayerByUserId(uid))
	record(p, line, uid, result)
	reply(p, result)
end

function Admin.start()
	remotes = Net.get()
	for _, c in Rules.COMMANDS do
		local command = Instance.new("TextChatCommand")
		command.Name = "Admin_" .. c.id
		command.PrimaryAlias = "/" .. c.id
		command.AutocompleteVisible = false -- (players would be offered them)
		command.Triggered:Connect(function(source, line)
			local p = Players:GetPlayerByUserId(source.UserId)
			if not p or busy[p] then
				return
			end
			busy[p] = true
			local ok, err = pcall(run, p, line)
			if not ok then
				warn("[Admin]", line, err)
				reply(p, "That went wrong. The server log says why.")
			end
			task.wait(GAP)
			busy[p] = nil
		end)
		command.Parent = TextChatService
	end
end

return Admin
