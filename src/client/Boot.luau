-- Boot: tells the loading screen (first/Loading, which sees nothing but the player's attribute "Boot") how far the title is:
-- "Skippable" = the title can be used; 4 = our salon is known, 5 = it stands, 6 = everything the first view shows is there, and it has been drawn.
-- What may never come (a customer nobody ordered, a picture there is no memory for) is only waited for so long.
local RunService = game:GetService("RunService")

local Art = require(script.Parent:WaitForChild("HudArt"))
local Intro = require(script.Parent:WaitForChild("Intro"))

local Boot = {}

local function await(secs: number, check: () -> boolean)
	local asked = os.clock()
	while not check() and os.clock() - asked < secs do
		task.wait()
	end
end

-- is = { synced = the salon has arrived, line = its customers are built }
-- The montage's cast is not waited for: it takes half a minute behind the title, and the film keeps its own curtain down for it.
function Boot.run(player: Player, is: { [string]: () -> boolean })
	task.spawn(function()
		await(math.huge, is.synced) -- (the loading screen itself gives up)
		player:SetAttribute("Boot", 4)
		local function stands(): boolean
			local salon = workspace:FindFirstChild("Salon")
			return salon ~= nil and (salon:GetAttribute("Tier") or 0) > 0 and not salon:GetAttribute("Busy") and workspace:FindFirstChild("Street") ~= nil
		end
		await(25, stands)
		if stands() then -- the save, the room in plain parts and the street: from here on the rest may as well arrive in view
			player:SetAttribute("Skippable", true)
		end
		await(25, function()
			return stands() and workspace:FindFirstChild("SalonScenery") ~= nil
		end)
		player:SetAttribute("Boot", 5)
		await(15, function()
			local logo = player.PlayerGui:FindFirstChild("Logo", true)
			return Intro.dressed() and Art.idle() and (not logo or logo:GetAttribute("Drawn") == true) and is.line()
		end)
		for _ = 1, 3 do -- behind the screen first: nothing may pop in under the fade
			RunService.PreRender:Wait()
		end
		player:SetAttribute("Boot", 6)
	end)
end

return Boot
