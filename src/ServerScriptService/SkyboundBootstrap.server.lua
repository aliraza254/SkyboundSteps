local ReplicatedStorage = game:GetService("ReplicatedStorage")

local root = ReplicatedStorage:WaitForChild("SkyboundSteps")
local servicesRoot = script.Parent:WaitForChild("SkyboundSteps"):WaitForChild("Services")

local MapBuilder = require(script.Parent:WaitForChild("SkyboundSteps"):WaitForChild("MapBuilder"))
local ProgressService = require(servicesRoot:WaitForChild("ProgressService"))
local CheckpointService = require(servicesRoot:WaitForChild("CheckpointService"))
local HazardService = require(servicesRoot:WaitForChild("HazardService"))

local remotes = root:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = root
end

for _, remoteName in ipairs({ "ProgressUpdated", "CheckpointReached", "RunCompleted", "RequestRespawn" }) do
	if not remotes:FindFirstChild(remoteName) then
		local remote = Instance.new("RemoteEvent")
		remote.Name = remoteName
		remote.Parent = remotes
	end
end

MapBuilder:Build()
ProgressService:Init()
CheckpointService:Init(ProgressService)
HazardService:Init(ProgressService)

print("[Skybound Steps] Bootstrap complete.")


