local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StageConfig = require(ReplicatedStorage:WaitForChild("SkyboundSteps"):WaitForChild("Shared"):WaitForChild("StageConfig"))

local CheckpointService = {}

CheckpointService._initialized = false
CheckpointService._progressService = nil
CheckpointService._connections = {}
CheckpointService._lastTouch = {}

local TOUCH_DEBOUNCE_SECONDS = 1

local function playerFromHit(hit)
	local character = hit and hit:FindFirstAncestorOfClass("Model")
	if not character then
		return nil
	end

	return Players:GetPlayerFromCharacter(character)
end

local function stageIdFromCheckpoint(part)
	local stageId = part:GetAttribute("StageId")
	if typeof(stageId) == "number" then
		return stageId
	end

	local digits = part.Name:match("^Checkpoint_(%d+)$")
	if digits then
		return tonumber(digits)
	end

	return nil
end

function CheckpointService:_connectCheckpoint(part)
	if self._connections[part] or not part:IsA("BasePart") then
		return
	end

	self._connections[part] = part.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		if not player then
			return
		end

		local stageId = stageIdFromCheckpoint(part)
		if not StageConfig.IsValidStage(stageId) then
			warn(("[Skybound Steps] Invalid checkpoint touched: %s"):format(part:GetFullName()))
			return
		end

		local key = ("%d:%d"):format(player.UserId, stageId)
		local now = os.clock()
		if self._lastTouch[key] and now - self._lastTouch[key] < TOUCH_DEBOUNCE_SECONDS then
			return
		end

		self._lastTouch[key] = now
		self._progressService:SetCheckpoint(player, stageId)
	end)
end

function CheckpointService:Init(progressService)
	if self._initialized then
		return
	end

	self._initialized = true
	self._progressService = progressService

	for _, part in ipairs(CollectionService:GetTagged("Checkpoint")) do
		self:_connectCheckpoint(part)
	end

	CollectionService:GetInstanceAddedSignal("Checkpoint"):Connect(function(part)
		self:_connectCheckpoint(part)
	end)
end

return CheckpointService

