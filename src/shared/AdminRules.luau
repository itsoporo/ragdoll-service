-- Moderators' chat commands: the pure half of server/Admin.luau (reading a line, who stands above whom), so it is tested headlessly.
-- No ids and no rights in here: every client can read this module.
local Rules = {}

Rules.MONEY = 10000 -- the most one /money gives
Rules.TEXT = 120 -- letters of an announcement or a kick reason (a phone shows them on one strip)
Rules.REASON = 300 -- letters of a ban reason (Roblox takes 400)
Rules.LONGEST = 3650 -- days; longer than that is "perm"

Rules.COMMANDS = {
	{ id = "cmds", usage = "/cmds", what = "this list" },
	{ id = "lookup", usage = "/lookup NAME", what = "their user id and every save slot, also when offline" },
	{ id = "announce", usage = "/announce TEXT", what = "a notice for everybody on this server" },
	{ id = "kick", usage = "/kick NAME REASON", what = "off this server, they can rejoin (reason optional)" },
	{ id = "ban", usage = "/ban NAME 7d REASON", what = "out of the whole game, also when offline (30m, 12h, 7d, 2w or perm)" },
	{ id = "unban", usage = "/unban NAME", what = "lets them back in" },
	{ id = "money", usage = "/money NAME AMOUNT", what = "cash for the save they are playing, 1 to " .. Rules.MONEY },
	{ id = "reset", usage = "/reset NAME confirm", what = "wipes ALL their saves, no way back" },
}
local USAGE = {}
for _, c in Rules.COMMANDS do
	USAGE[c.id] = c.usage
end

-- The first word and what follows it.
local function word(text: string): (string, string)
	local first, rest = string.match(text, "^%s*(%S+)%s*(.-)%s*$")
	return first or "", rest or ""
end

local UNITS = { m = 60, h = 3600, d = 86400, w = 7 * 86400 }
-- "7d" -> seconds, "perm" -> -1 (as Players:BanAsync wants it), anything else -> nil
function Rules.duration(text: string): number?
	text = string.lower(text)
	if text == "perm" then
		return -1
	end
	local n, unit = string.match(text, "^(%d+)([mhdw])$")
	local seconds = if n then tonumber(n) * UNITS[unit] else 0
	return if seconds > 0 and seconds <= Rules.LONGEST * 86400 then seconds else nil
end

-- "/ban Bob 7d spam" -> {id, target = "Bob" | user id, seconds, amount, text} | nil, what is wrong with it.
-- Digits alone are a user id; @12345 is somebody whose name is digits.
function Rules.parse(line: string)
	local first, rest = word(line)
	local id = string.lower(string.sub(first, 2))
	local usage = USAGE[id]
	if string.sub(first, 1, 1) ~= "/" or not usage then
		return nil, "Unknown command. /cmds lists them."
	end
	local wrong = "Use it like this: " .. usage
	if id == "cmds" then
		return { id = id }
	elseif id == "announce" then
		if rest == "" then
			return nil, wrong
		elseif #rest > Rules.TEXT then
			return nil, "Too long: " .. Rules.TEXT .. " letters at most."
		end
		return { id = id, text = rest }
	end
	local who, after = word(rest)
	local name = string.match(who, "^@?([%w_]+)$")
	if not name then
		return nil, wrong
	end
	local out: any = { id = id, target = if string.find(who, "^%d+$") then tonumber(who) else name }
	if id == "kick" then
		if #after > Rules.TEXT then
			return nil, "Too long: " .. Rules.TEXT .. " letters at most."
		end
		out.text = after
	elseif id == "ban" then
		local time, reason = word(after)
		out.seconds, out.text = Rules.duration(time), reason
		if not out.seconds or reason == "" then
			return nil, wrong
		elseif #reason > Rules.REASON then
			return nil, "Too long: " .. Rules.REASON .. " letters at most."
		end
	elseif id == "money" then
		out.amount = if string.find(after, "^%d+$") then tonumber(after) else 0
		if out.amount < 1 or out.amount > Rules.MONEY then
			return nil, wrong .. " (1 to " .. Rules.MONEY .. ")"
		end
	elseif id == "reset" then
		if after ~= "confirm" then
			return nil, "This wipes every save they have and cannot be undone. If you are sure: " .. usage
		end
	elseif after ~= "" then
		return nil, wrong -- (/unban Bob Smith: not somebody called Bob)
	end
	return out
end

-- How high somebody stands: the owner above everybody, else their group rank or the one the moderator list gives them.
function Rules.level(uid: number, owner: number?, rank: number, listed: number?): number
	return if uid == owner then math.huge else math.max(rank, listed or 0)
end
-- least = the group rank from which on people are moderators. Rank 0 is everybody who is not in the group: never enough.
function Rules.allowed(level: number, least: number, listed: number?): boolean
	return listed ~= nil or level >= math.max(least, 1)
end

function Rules.selfTest()
	local function bad(line)
		local cmd, why = Rules.parse(line)
		assert(cmd == nil and type(why) == "string", "refused: " .. line)
	end
	local ban = Rules.parse("/BAN  Bob_1 7d  rude to  others ")
	assert(ban.id == "ban" and ban.target == "Bob_1" and ban.seconds == 604800 and ban.text == "rude to  others", "a ban")
	assert(Rules.parse("/ban 123 perm bots").target == 123 and Rules.parse("/ban @123 perm bots").target == "123", "an id, or a name of digits")
	assert(Rules.duration("30m") == 1800 and Rules.duration("2w") == 1209600 and Rules.duration("perm") == -1, "durations")
	for _, t in { "", "0d", "-1d", "7", "d", "1.5h", "99999999999999999d", "forever" } do
		assert(Rules.duration(t) == nil, "no duration: " .. t)
	end
	for _, line in { "", "/", "hello", "ban Bob 7d x", "/nope Bob", "/ban", "/ban Bob", "/ban Bob 7d", "/ban Bob rude 7d", "/ban B*b 7d x", "/unban Bob Smith",
		"/money Bob", "/money Bob 0", "/money Bob -5", "/money Bob 1e3", "/money Bob nan", "/money Bob 1.5", "/money Bob 10001", "/money Bob 5 5",
		"/reset", "/reset Bob", "/reset Bob yes", "/reset confirm", "/announce", "/announce " .. string.rep("x", Rules.TEXT + 1) } do
		bad(line)
	end
	assert(Rules.parse("/money Bob 10000").amount == 10000 and Rules.parse("/reset Bob confirm").target == "Bob", "money and reset")
	assert(Rules.parse("/kick Bob").text == "" and Rules.parse("/announce Hi all").text == "Hi all", "text")

	local OWNER = 7
	local boss, mod, fan = Rules.level(OWNER, OWNER, 255), Rules.level(8, OWNER, 1, 100), Rules.level(9, OWNER, 1)
	assert(boss > mod and mod > fan and Rules.level(10, OWNER, 200) > mod, "the owner, higher ranks, a listed moderator, a member")
	assert(Rules.allowed(boss, 255) and Rules.allowed(mod, 255, 100) and not Rules.allowed(fan, 255), "only the owner and the list by default")
	assert(not Rules.allowed(Rules.level(9, OWNER, 0), 0) and not Rules.allowed(Rules.level(9, nil, 0), 255), "never a stranger, whatever the setting")
	assert(Rules.allowed(Rules.level(9, OWNER, 200), 200) and not Rules.allowed(Rules.level(9, OWNER, 199), 200), "from that rank on")
end

return Rules
