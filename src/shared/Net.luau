-- Remotes in ReplicatedStorage.Remotes: the server creates them, clients wait for them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}
local cached

local KINDS = { Op = "RemoteEvent", Hands = "UnreliableRemoteEvent", Look = "UnreliableRemoteEvent", Shop = "RemoteEvent", Request = "RemoteFunction", Gift = "RemoteFunction", Redeem = "RemoteFunction",
	Staff = "RemoteFunction", Daily = "RemoteFunction", After = "RemoteFunction", AfterHit = "RemoteEvent", Plugs = "RemoteFunction" }

function Net.get()
	if cached then
		return cached
	end
	local folder
	if RunService:IsServer() then
		folder = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
		for name, class in KINDS do
			if not folder:FindFirstChild(name) then
				local r = Instance.new(class)
				r.Name = name
				r.Parent = folder
			end
		end
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	else
		folder = ReplicatedStorage:WaitForChild("Remotes")
	end
	local result = {}
	for name in KINDS do
		result[name] = folder:WaitForChild(name)
	end
	cached = result
	return result
end

return Net
