-- Factorial Studios. Only the server's membership check can put a present in the account.
-- Staff is live, the unopened present survives leaving the group, and the cash follows one slot.
local Groups = game:GetService("GroupService")
local Analytics = require(script.Parent.Analytics)
local Save = require(script.Parent.Save)
local Room = require(script.Parent.Room)
local Slots = require(game:GetService("ReplicatedStorage").Shared.Slots)

local Staff = {}
local sessions = setmetatable({}, { __mode = "k" })
local GAP, TIMEOUT, REFRESH = 8, 12, 120

-- A punch can outlive its player. Keep the answer on that session, separate from live UI attributes.
-- The optional second number means membership is still unknown, so reserve the difference.
function Staff.multiplier(player: Player, punch: boolean?): (number, number?)
	local s = sessions[player]
	if not s or player:GetAttribute("TestingSalon") then return 1, nil end
	if punch then
		local untilAt = os.clock() + TIMEOUT
		while s.answer == nil and s.checking and os.clock() < untilAt do task.wait(0.1) end
	end
	if s.answer == nil then return 1, 1.1 end
	return if s.answer then 1.1 else 1, nil
end

local function current(p, s)
	return p.Parent and sessions[p] == s and Room.profiles[p] == s.profile and not p:GetAttribute("TestingSalon")
end

-- PromptJoinAsync invalidates IsInGroupAsync and GetRolesInGroupAsync on the prompting client only.
-- Ask for the user's memberships independently, including after a prompt and while they keep playing.
local function member(uid)
	for _, group in Groups:GetGroupsAsync(uid) do
		if group.Id == game.CreatorId then return true end
	end
	return false
end

local function display(p, gift)
	p:SetAttribute("StaffGift", if gift == "wrapped" then "wrapped" elseif gift then "opened" else "none")
end

local function credit(p, s)
	local due = Save.claim(p, s.profile)
	if due > 0 then
		Analytics.cash(p, due, s.profile.cash, "Gift", "staff")
		Room.profile(p)
		task.spawn(Save.save, p, s.profile)
	end
end

local function check(p, s, reason)
	if s.checking or os.clock() < s.nextCheck then return "wait" end
	local token = {}
	s.checking, s.nextCheck = token, os.clock() + GAP
	if reason == "request" and s.answer == false then s.answer = nil end -- a punch may race the join
	local function failed()
		s.checking, s.answer = nil, nil
		s.refresh = os.clock() + 30
		p:SetAttribute("Staff", nil) -- no live benefits on an unverified answer
		p:SetAttribute("StaffError", true)
	end
	task.delay(TIMEOUT, function()
		if current(p, s) and s.checking == token then failed() end
	end)
	local ok, yes = pcall(member, p.UserId)
	if s.checking ~= token then return "error" end
	s.answer = if ok then yes else nil
	if not current(p, s) then
		s.checking = nil
		return "error"
	end
	if not ok then
		failed()
		return "error"
	end
	-- A join can still be propagating. One automatic retry, then the normal cadence.
	s.refresh = os.clock() + (if reason == "request" and not yes then 10 else REFRESH)
	if reason == "first" and not yes then s.nextCheck = 0 end -- allow one immediate post-prompt lookup
	p:SetAttribute("Staff", yes)
	p:SetAttribute("StaffError", nil)
	local record = Save.record(p)
	if (yes and not s.gift) or (record and record.staffDue) then
		local acc = Save.account(p.UserId, p, function(a)
			if not current(p, s) or s.checking ~= token then return false end
			if not a.staffDue and (a.staffGift or not yes) then return false end
			if yes then
				a.staffGift = a.staffGift or "wrapped"
				for k, cash in a.staffDue or {} do a.bought[k] = (a.bought[k] or 0) + cash end
			end
			a.staffDue = nil -- clear in the same transaction, including a confirmed no
			return true
		end)
		if not current(p, s) or s.checking ~= token then return "error" end
		if not acc or (yes and not acc.staffGift) then
			s.checking = nil
			p:SetAttribute("StaffError", true)
			s.refresh = os.clock() + 30
			return "error"
		end
		s.gift = acc.staffGift
		display(p, s.gift)
		if yes and record and record.staffDue then credit(p, s) end
	end
	s.checking = nil
	return if yes then "member" else "missing"
end

-- The owner's test salon (server/OwnerTools): the title's key as a member or somebody else sees it. Attributes only, no group and no account.
function Staff.test(p, isMember: boolean)
	p:SetAttribute("Staff", isMember)
	p:SetAttribute("StaffGift", if isMember then "wrapped" else "none")
end

local function request(p, action)
	local s = sessions[p]
	local prof = Room.profiles[p]
	if prof and prof.demo and prof.testSlot then
		if action ~= "open" or p:GetAttribute("StaffGift") ~= "wrapped" then return "error" end
		p:SetAttribute("StaffGift", "opened")
		prof.cash += Slots.STAFF_CASH
		Room.profile(p)
		return "opened"
	end
	if not s or not current(p, s) then return "error" end
	if action == "check" then return check(p, s, "request") end
	if action ~= "open" or s.gift ~= "wrapped" then return "error" end
	if s.opening or os.clock() < s.nextOpen then return "wait" end
	s.opening, s.nextOpen = true, os.clock() + GAP
	local slot = Save.slotOf(p)
	local acc = Save.account(p.UserId, p, function(a)
		if a.staffGift ~= "wrapped" or not current(p, s) then return false end
		a.staffGift = slot -- one atomic booking, even if UpdateAsync retries or the response gets lost
		return true
	end)
	s.opening = nil
	if not current(p, s) or not acc or type(acc.staffGift) ~= "number" then return "error" end
	s.gift = acc.staffGift
	display(p, s.gift)
	if s.gift == slot then credit(p, s) end
	return "opened"
end

function Staff.watch(p, profile)
	local gift, saved = Save.staffGift(p)
	local previous = sessions[p]
	local first = previous == nil
	sessions[p] = nil
	if not saved or profile.demo or profile.testSlot or p.UserId <= 0 or game.CreatorType ~= Enum.CreatorType.Group or game.CreatorId <= 0 then
		p:SetAttribute("Staff", nil)
		p:SetAttribute("StaffError", nil)
		p:SetAttribute("StaffGift", "disabled")
		return
	end
	local s = { profile = profile, gift = gift, nextOpen = 0, nextCheck = if previous then previous.nextCheck else 0, refresh = 0 }
	sessions[p] = s
	display(p, gift)
	task.spawn(function()
		while current(p, s) do
			if not s.checking and os.clock() >= math.max(s.nextCheck, s.refresh) then
				task.spawn(check, p, s, if first and s.refresh == 0 then "first" else "refresh")
			end
			task.wait(2)
		end
	end)
end

function Staff.start(remotes)
	remotes.Staff.OnServerInvoke = request
end

return Staff
