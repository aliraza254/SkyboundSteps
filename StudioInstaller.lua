-- Skybound Steps Studio installer
-- Paste this whole file into the Roblox Studio Command Bar, then press Play.

local manifest = {
	{
		service = "ReplicatedStorage",
		path = { "SkyboundSteps", "Shared" },
		className = "ModuleScript",
		name = "StageConfig",
		source = [====[
local StageConfig = {}

StageConfig.DATASTORE_NAME = "SkyboundStepsProgressV1"
StageConfig.TOTAL_STAGES = 8
StageConfig.STUDIO_RESET_PROGRESS = true
StageConfig.STUDIO_START_STAGE = 1
StageConfig.ENABLE_DATASTORE_IN_STUDIO = false
StageConfig.STUDIO_PLAY_HERE_START_ENABLED = true
StageConfig.STUDIO_PLAY_HERE_MIN_DISTANCE = 45

StageConfig.Stages = {
	{
		id = 1,
		name = "Meadow Launch",
		checkpointName = "Checkpoint_01",
		checkpointPosition = Vector3.new(0, 20, 0),
		spawnCFrame = CFrame.new(0, 26, 0),
	},
	{
		id = 2,
		name = "Cloud Bridges",
		checkpointName = "Checkpoint_02",
		checkpointPosition = Vector3.new(170, 26, 0),
		spawnCFrame = CFrame.new(170, 32, 0),
	},
	{
		id = 3,
		name = "Windmill Way",
		checkpointName = "Checkpoint_03",
		checkpointPosition = Vector3.new(340, 32, 0),
		spawnCFrame = CFrame.new(340, 38, 0),
	},
	{
		id = 4,
		name = "Bounce Bloom",
		checkpointName = "Checkpoint_04",
		checkpointPosition = Vector3.new(510, 38, 0),
		spawnCFrame = CFrame.new(510, 44, 0),
	},
	{
		id = 5,
		name = "Conveyor Cliffs",
		checkpointName = "Checkpoint_05",
		checkpointPosition = Vector3.new(701, 46.6, 0.5),
		spawnCFrame = CFrame.new(701, 50.8, 0.5),
	},
	{
		id = 6,
		name = "Laser Garden",
		checkpointName = "Checkpoint_06",
		checkpointPosition = Vector3.new(870, 51.8, 0),
		spawnCFrame = CFrame.new(870, 56, 0),
	},
	{
		id = 7,
		name = "Falling Stars",
		checkpointName = "Checkpoint_07",
		checkpointPosition = Vector3.new(1020, 56, 0),
		spawnCFrame = CFrame.new(1020, 62, 0),
	},
	{
		id = 8,
		name = "Summit Spiral",
		checkpointName = "Checkpoint_08",
		checkpointPosition = Vector3.new(1190, 62, 0),
		spawnCFrame = CFrame.new(1190, 68, 0),
	},
}

function StageConfig.GetStage(stageId)
	return StageConfig.Stages[stageId]
end

function StageConfig.IsValidStage(stageId)
	return typeof(stageId) == "number"
		and stageId % 1 == 0
		and stageId >= 1
		and stageId <= StageConfig.TOTAL_STAGES
end

function StageConfig.ClampStage(stageId)
	if typeof(stageId) ~= "number" or stageId ~= stageId then
		return 1
	end

	return math.clamp(math.floor(stageId), 1, StageConfig.TOTAL_STAGES)
end

function StageConfig.GetCheckpointName(stageId)
	local stage = StageConfig.GetStage(StageConfig.ClampStage(stageId))
	return stage.checkpointName
end

function StageConfig.GetSpawnCFrame(stageId)
	local stage = StageConfig.GetStage(StageConfig.ClampStage(stageId))
	return stage.spawnCFrame
end

function StageConfig.GetStageName(stageId)
	local stage = StageConfig.GetStage(StageConfig.ClampStage(stageId))
	return stage.name
end

function StageConfig.GetNearestStageId(worldPosition)
	if typeof(worldPosition) ~= "Vector3" then
		return StageConfig.ClampStage(StageConfig.STUDIO_START_STAGE or 1), math.huge
	end

	local nearestStageId = 1
	local nearestDistance = math.huge

	for _, stage in ipairs(StageConfig.Stages) do
		local spawnPosition = stage.spawnCFrame.Position
		local horizontalDistance = (Vector3.new(worldPosition.X, 0, worldPosition.Z) - Vector3.new(spawnPosition.X, 0, spawnPosition.Z)).Magnitude

		if horizontalDistance < nearestDistance then
			nearestDistance = horizontalDistance
			nearestStageId = stage.id
		end
	end

	return nearestStageId, nearestDistance
end
return StageConfig







]====],
	},
	{
		service = "ServerScriptService",
		path = { "SkyboundSteps", "Services" },
		className = "ModuleScript",
		name = "ProgressService",
		source = [====[
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local StageConfig = require(ReplicatedStorage:WaitForChild("SkyboundSteps"):WaitForChild("Shared"):WaitForChild("StageConfig"))

local ProgressService = {}

ProgressService._initialized = false
ProgressService._progressByPlayer = {}
ProgressService._lastSaveAt = {}
ProgressService._lastWinAt = {}
ProgressService._lastManualRespawnAt = {}
ProgressService._studioFirstSpawnHandled = {}
ProgressService._remotes = nil
ProgressService._store = nil
ProgressService._storeLoadAttempted = false
ProgressService._storeLoadError = nil

local RESPAWN_DELAY_SECONDS = 2
local SAVE_COOLDOWN_SECONDS = 8
local WIN_DEBOUNCE_SECONDS = 10
local MANUAL_RESPAWN_DEBOUNCE_SECONDS = 0.75

local function shouldResetProgressInStudio()
	return RunService:IsStudio() and StageConfig.STUDIO_RESET_PROGRESS == true
end

local function canUseStudioPlayHereStart()
	return shouldResetProgressInStudio() and StageConfig.STUDIO_PLAY_HERE_START_ENABLED == true
end

local function shouldUseDataStore()
	if shouldResetProgressInStudio() then
		return false
	end

	if RunService:IsStudio() and StageConfig.ENABLE_DATASTORE_IN_STUDIO ~= true then
		return false
	end

	return true
end

local function getDefaultProgress()
	local startingStage = 1
	if shouldResetProgressInStudio() then
		startingStage = StageConfig.ClampStage(StageConfig.STUDIO_START_STAGE or 1)
	end

	return {
		highestStage = startingStage,
		wins = 0,
		bestCompletionTimeSeconds = nil,
		lastPlayedAt = os.time(),
		runStartedAt = os.clock(),
		dataStoreAvailable = shouldUseDataStore(),
	}
end

local function normalizeProgress(raw)
	local progress = getDefaultProgress()

	if typeof(raw) == "table" then
		progress.highestStage = StageConfig.ClampStage(raw.highestStage)

		if typeof(raw.wins) == "number" then
			progress.wins = math.max(0, math.floor(raw.wins))
		end

		if typeof(raw.bestCompletionTimeSeconds) == "number" and raw.bestCompletionTimeSeconds > 0 then
			progress.bestCompletionTimeSeconds = raw.bestCompletionTimeSeconds
		end

		if typeof(raw.lastPlayedAt) == "number" then
			progress.lastPlayedAt = raw.lastPlayedAt
		end
	end

	progress.runStartedAt = os.clock()
	progress.dataStoreAvailable = shouldUseDataStore()
	return progress
end

local function dataForSave(progress)
	return {
		highestStage = StageConfig.ClampStage(progress.highestStage),
		wins = math.max(0, math.floor(progress.wins or 0)),
		bestCompletionTimeSeconds = progress.bestCompletionTimeSeconds,
		lastPlayedAt = os.time(),
	}
end

local function getPlayerKey(player)
	return ("player_%d"):format(player.UserId)
end

local function copyProgress(progress)
	return {
		highestStage = progress.highestStage,
		wins = progress.wins,
		bestCompletionTimeSeconds = progress.bestCompletionTimeSeconds,
		lastPlayedAt = progress.lastPlayedAt,
		dataStoreAvailable = progress.dataStoreAvailable,
	}
end

local function zeroCharacterVelocity(character)
	for _, descendant in ipairs(character:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.AssemblyLinearVelocity = Vector3.zero
			descendant.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

function ProgressService:_getStore()
	if not shouldUseDataStore() then
		return nil, false
	end

	if self._store then
		return self._store, true
	end

	if self._storeLoadAttempted and self._storeLoadError then
		return nil, false, self._storeLoadError
	end

	self._storeLoadAttempted = true
	local ok, storeOrError = pcall(function()
		return DataStoreService:GetDataStore(StageConfig.DATASTORE_NAME)
	end)

	if ok then
		self._store = storeOrError
		self._storeLoadError = nil
		return self._store, true
	end

	self._storeLoadError = storeOrError
	warn(("[Skybound Steps] DataStore unavailable: %s"):format(tostring(storeOrError)))
	return nil, false, storeOrError
end

function ProgressService:_ensureRemotes()
	local root = ReplicatedStorage:WaitForChild("SkyboundSteps")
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

	self._remotes = remotes
	return remotes
end

function ProgressService:_getSessionProgress(player)
	local progress = self._progressByPlayer[player]
	if not progress then
		progress = getDefaultProgress()
		self._progressByPlayer[player] = progress
	end

	return progress
end

function ProgressService:GetProgress(player)
	return copyProgress(self:_getSessionProgress(player))
end

function ProgressService:GetRunElapsed(player)
	local progress = self:_getSessionProgress(player)
	return math.max(0, os.clock() - progress.runStartedAt)
end

function ProgressService:_updateLeaderstats(player)
	local progress = self:_getSessionProgress(player)
	local leaderstats = player:FindFirstChild("leaderstats")

	if not leaderstats then
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		leaderstats.Parent = player
	end

	local stageValue = leaderstats:FindFirstChild("Stage")
	if not stageValue then
		stageValue = Instance.new("IntValue")
		stageValue.Name = "Stage"
		stageValue.Parent = leaderstats
	end
	stageValue.Value = progress.highestStage

	local winsValue = leaderstats:FindFirstChild("Wins")
	if not winsValue then
		winsValue = Instance.new("IntValue")
		winsValue.Name = "Wins"
		winsValue.Parent = leaderstats
	end
	winsValue.Value = progress.wins

	player:SetAttribute("HighestStage", progress.highestStage)
	player:SetAttribute("Wins", progress.wins)
end

function ProgressService:_progressPayload(player)
	local progress = self:_getSessionProgress(player)

	return {
		highestStage = progress.highestStage,
		totalStages = StageConfig.TOTAL_STAGES,
		stageName = StageConfig.GetStageName(progress.highestStage),
		wins = progress.wins,
		bestCompletionTimeSeconds = progress.bestCompletionTimeSeconds,
		dataStoreAvailable = progress.dataStoreAvailable,
	}
end

function ProgressService:_publishProgress(player)
	if not player.Parent then
		return
	end

	self:_updateLeaderstats(player)

	local remotes = self._remotes or self:_ensureRemotes()
	remotes.ProgressUpdated:FireClient(player, self:_progressPayload(player))
end

function ProgressService:_loadPlayer(player)
	if not shouldUseDataStore() then
		local progress = getDefaultProgress()
		progress.dataStoreAvailable = false
		self._progressByPlayer[player] = progress
		self:_updateLeaderstats(player)
		return
	end

	local store, hasStore = self:_getStore()
	if not hasStore or not store then
		local progress = getDefaultProgress()
		progress.dataStoreAvailable = false
		self._progressByPlayer[player] = progress
		self:_updateLeaderstats(player)
		return
	end

	local key = getPlayerKey(player)
	local ok, raw = pcall(function()
		return store:GetAsync(key)
	end)

	local progress = normalizeProgress(ok and raw or nil)
	progress.dataStoreAvailable = ok

	if not ok then
		warn(("[Skybound Steps] Could not load DataStore progress for %s: %s"):format(player.Name, tostring(raw)))
	end

	self._progressByPlayer[player] = progress
	self:_updateLeaderstats(player)
end

function ProgressService:SaveProgressAsync(player, force)
	local progress = self._progressByPlayer[player]
	if not progress then
		return false
	end

	if not shouldUseDataStore() then
		progress.dataStoreAvailable = false
		return true
	end

	local store, hasStore = self:_getStore()
	if not hasStore or not store then
		progress.dataStoreAvailable = false
		return false
	end

	local now = os.clock()
	if not force and self._lastSaveAt[player] and now - self._lastSaveAt[player] < SAVE_COOLDOWN_SECONDS then
		return true
	end

	self._lastSaveAt[player] = now
	progress.lastPlayedAt = os.time()
	local payload = dataForSave(progress)
	local key = getPlayerKey(player)

	local ok, err = pcall(function()
		store:UpdateAsync(key, function()
			return payload
		end)
	end)

	progress.dataStoreAvailable = ok

	if not ok then
		warn(("[Skybound Steps] Could not save DataStore progress for %s: %s"):format(player.Name, tostring(err)))
	end

	return ok
end

function ProgressService:_tryApplyStudioPlayHereStart(player, character, rootPart)
	if not canUseStudioPlayHereStart() or self._studioFirstSpawnHandled[player] then
		return false
	end

	self._studioFirstSpawnHandled[player] = true

	local defaultStage = StageConfig.ClampStage(StageConfig.STUDIO_START_STAGE or 1)
	local defaultSpawnPosition = StageConfig.GetSpawnCFrame(defaultStage).Position
	local currentPosition = rootPart.Position
	local horizontalDistanceFromDefault = (Vector3.new(currentPosition.X, 0, currentPosition.Z) - Vector3.new(defaultSpawnPosition.X, 0, defaultSpawnPosition.Z)).Magnitude
	local minDistance = tonumber(StageConfig.STUDIO_PLAY_HERE_MIN_DISTANCE) or 45

	if horizontalDistanceFromDefault < minDistance then
		return false
	end

	local stageId = StageConfig.GetNearestStageId(currentPosition)
	local progress = self:_getSessionProgress(player)
	progress.highestStage = StageConfig.ClampStage(stageId)
	progress.runStartedAt = os.clock()
	progress.lastPlayedAt = os.time()
	progress.dataStoreAvailable = false

	zeroCharacterVelocity(character)
	self:_publishProgress(player)

	print(("[Skybound Steps] Studio Play Here start for %s at Stage %d (%s)."):format(
		player.Name,
		progress.highestStage,
		StageConfig.GetStageName(progress.highestStage)
	))

	return true
end

function ProgressService:MoveCharacterToCheckpoint(player)
	local character = player.Character
	if not character then
		return
	end

	task.defer(function()
		if not character.Parent then
			return
		end

		local rootPart = character:WaitForChild("HumanoidRootPart", 5)
		if not rootPart or not character.Parent then
			return
		end

		if self:_tryApplyStudioPlayHereStart(player, character, rootPart) then
			return
		end

		local progress = self:_getSessionProgress(player)
		local spawnCFrame = StageConfig.GetSpawnCFrame(progress.highestStage)
		character:PivotTo(spawnCFrame)
		zeroCharacterVelocity(character)
	end)
end

function ProgressService:RespawnPlayer(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildWhichIsA("Humanoid")

	if humanoid and humanoid.Health > 0 then
		humanoid.Health = 0
		return
	end

	task.defer(function()
		if player.Parent then
			player:LoadCharacter()
		end
	end)
end
function ProgressService:RequestInstantRespawn(player)
	local now = os.clock()
	if self._lastManualRespawnAt[player] and now - self._lastManualRespawnAt[player] < MANUAL_RESPAWN_DEBOUNCE_SECONDS then
		return false
	end

	self._lastManualRespawnAt[player] = now
	if player.Parent then
		player:LoadCharacter()
		return true
	end

	return false
end

function ProgressService:SetCheckpoint(player, stageId)
	if not StageConfig.IsValidStage(stageId) then
		return false
	end

	local progress = self:_getSessionProgress(player)
	if stageId <= progress.highestStage then
		return false
	end

	if stageId ~= progress.highestStage + 1 then
		return false
	end

	progress.highestStage = stageId
	progress.lastPlayedAt = os.time()
	self:_publishProgress(player)

	local remotes = self._remotes or self:_ensureRemotes()
	remotes.CheckpointReached:FireClient(player, {
		stageId = stageId,
		stageName = StageConfig.GetStageName(stageId),
		totalStages = StageConfig.TOTAL_STAGES,
	})

	task.spawn(function()
		self:SaveProgressAsync(player, false)
	end)

	return true
end

function ProgressService:AwardWin(player, completionTimeSeconds)
	local progress = self:_getSessionProgress(player)
	if progress.highestStage < StageConfig.TOTAL_STAGES then
		return false
	end

	local now = os.clock()
	if self._lastWinAt[player] and now - self._lastWinAt[player] < WIN_DEBOUNCE_SECONDS then
		return false
	end

	self._lastWinAt[player] = now
	local cleanCompletionTime = math.max(0, tonumber(completionTimeSeconds) or self:GetRunElapsed(player))

	progress.wins += 1
	progress.lastPlayedAt = os.time()

	if not progress.bestCompletionTimeSeconds or cleanCompletionTime < progress.bestCompletionTimeSeconds then
		progress.bestCompletionTimeSeconds = cleanCompletionTime
	end

	self:_publishProgress(player)

	local remotes = self._remotes or self:_ensureRemotes()
	remotes.RunCompleted:FireClient(player, {
		wins = progress.wins,
		completionTimeSeconds = cleanCompletionTime,
		bestCompletionTimeSeconds = progress.bestCompletionTimeSeconds,
	})

	task.spawn(function()
		self:SaveProgressAsync(player, true)
	end)

	return true
end

function ProgressService:_bindCharacter(player, character)
	self:MoveCharacterToCheckpoint(player)

	local humanoid = character:WaitForChild("Humanoid", 5)
	if humanoid then
		humanoid.Died:Connect(function()
			task.delay(RESPAWN_DELAY_SECONDS, function()
				if player.Parent and player.Character == character then
					player:LoadCharacter()
				end
			end)
		end)
	end
end

function ProgressService:_handlePlayerAdded(player)
	task.spawn(function()
		self:_loadPlayer(player)
		self:_publishProgress(player)

		player.CharacterAdded:Connect(function(character)
			self:_bindCharacter(player, character)
		end)

		if player.Parent then
			player:LoadCharacter()
		end
	end)
end

function ProgressService:_handlePlayerRemoving(player)
	self:SaveProgressAsync(player, true)
	self._progressByPlayer[player] = nil
	self._lastSaveAt[player] = nil
	self._lastWinAt[player] = nil
	self._lastManualRespawnAt[player] = nil
	self._studioFirstSpawnHandled[player] = nil
end

function ProgressService:Init()
	if self._initialized then
		return
	end

	self._initialized = true
	local remotes = self:_ensureRemotes()
	remotes.RequestRespawn.OnServerEvent:Connect(function(player)
		self:RequestInstantRespawn(player)
	end)

	Players.CharacterAutoLoads = false

	Players.PlayerAdded:Connect(function(player)
		self:_handlePlayerAdded(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		self:_handlePlayerRemoving(player)
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		self:_handlePlayerAdded(player)
	end

	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			self:SaveProgressAsync(player, true)
		end
	end)
end

return ProgressService




]====],
	},
	{
		service = "ServerScriptService",
		path = { "SkyboundSteps", "Services" },
		className = "ModuleScript",
		name = "CheckpointService",
		source = [====[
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


]====],
	},
	{
		service = "ServerScriptService",
		path = { "SkyboundSteps", "Services" },
		className = "ModuleScript",
		name = "HazardService",
		source = [====[
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StageConfig = require(ReplicatedStorage:WaitForChild("SkyboundSteps"):WaitForChild("Shared"):WaitForChild("StageConfig"))

local HazardService = {}

HazardService._initialized = false
HazardService._progressService = nil
HazardService._connections = {}
HazardService._lastKillAt = {}
HazardService._lastBounceAt = {}
HazardService._bounceScanElapsed = 0
HazardService._disappearingBusy = {}

local KILL_DEBOUNCE_SECONDS = 1
local BOUNCE_DEBOUNCE_SECONDS = 0.25

local function playerFromHit(hit)
	local character = hit and hit:FindFirstAncestorOfClass("Model")
	if not character then
		return nil, nil
	end

	return Players:GetPlayerFromCharacter(character), character
end

local function setTimedHazardActive(part, isActive)
	if not part:IsA("BasePart") then
		return
	end

	part:SetAttribute("IsActive", isActive)
	part.CanCollide = false
	part.CanTouch = isActive

	if isActive then
		part.Transparency = part:GetAttribute("ActiveTransparency") or 0.1
	else
		part.Transparency = part:GetAttribute("InactiveTransparency") or 0.82
	end
end

function HazardService:_killPlayer(player)
	local now = os.clock()
	if self._lastKillAt[player] and now - self._lastKillAt[player] < KILL_DEBOUNCE_SECONDS then
		return
	end

	self._lastKillAt[player] = now
	self._progressService:RespawnPlayer(player)
end

function HazardService:_connectHazard(part)
	if self._connections[part] or not part:IsA("BasePart") then
		return
	end

	part.CanTouch = true
	self._connections[part] = part.Touched:Connect(function(hit)
		if CollectionService:HasTag(part, "TimedHazard") and part:GetAttribute("IsActive") == false then
			return
		end

		local player = playerFromHit(hit)
		if player then
			self:_killPlayer(player)
		end
	end)
end

function HazardService:_launchFromBouncePad(part, player, character)
	local now = os.clock()
	if self._lastBounceAt[player] and now - self._lastBounceAt[player] < BOUNCE_DEBOUNCE_SECONDS then
		return
	end

	local rootPart = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildWhichIsA("Humanoid")
	if not rootPart or not humanoid or humanoid.Health <= 0 then
		return
	end

	self._lastBounceAt[player] = now
	local bounceVelocity = part:GetAttribute("BounceVelocity") or 86
	local forwardBoost = part:GetAttribute("ForwardBoost") or 16
	local launchDirection = part:GetAttribute("LaunchDirection")

	if typeof(launchDirection) ~= "Vector3" or launchDirection.Magnitude <= 0.01 then
		launchDirection = part.CFrame.LookVector
	end

	launchDirection = Vector3.new(launchDirection.X, 0, launchDirection.Z)
	if launchDirection.Magnitude <= 0.01 then
		launchDirection = Vector3.new(1, 0, 0)
	else
		launchDirection = launchDirection.Unit
	end

	local launchVelocity = launchDirection * forwardBoost + Vector3.new(0, bounceVelocity, 0)
	humanoid.Sit = false
	humanoid.Jump = true
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	rootPart.CFrame = rootPart.CFrame + Vector3.new(0, 1.1, 0)
	rootPart.AssemblyAngularVelocity = Vector3.zero
	rootPart.AssemblyLinearVelocity = launchVelocity

	task.defer(function()
		if rootPart.Parent and humanoid.Parent and humanoid.Health > 0 then
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
			rootPart.AssemblyLinearVelocity = launchVelocity
		end
	end)
end

function HazardService:_connectBouncePad(part)
	if self._connections[part] or not part:IsA("BasePart") then
		return
	end

	part.CanTouch = true
	self._connections[part] = part.Touched:Connect(function(hit)
		local player, character = playerFromHit(hit)
		if player and character then
			self:_launchFromBouncePad(part, player, character)
		end
	end)
end

function HazardService:_connectDisappearingPlatform(part)
	if self._connections[part] or not part:IsA("BasePart") then
		return
	end

	local originalTransparency = part.Transparency
	local originalCanCollide = part.CanCollide
	local originalCanTouch = part.CanTouch

	self._connections[part] = part.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		if not player or self._disappearingBusy[part] then
			return
		end

		self._disappearingBusy[part] = true

		local fallDelay = part:GetAttribute("FallDelay") or 0.45
		local respawnDelay = part:GetAttribute("RespawnDelay") or 2.25

		task.delay(fallDelay, function()
			if not part.Parent then
				return
			end

			part.Transparency = 0.78
			part.CanCollide = false
			part.CanTouch = false
		end)

		task.delay(fallDelay + respawnDelay, function()
			if part.Parent then
				part.Transparency = originalTransparency
				part.CanCollide = originalCanCollide
				part.CanTouch = originalCanTouch
			end

			self._disappearingBusy[part] = nil
		end)
	end)
end

function HazardService:_connectWinPortal(part)
	if self._connections[part] or not part:IsA("BasePart") then
		return
	end

	part.CanTouch = true
	self._connections[part] = part.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		if not player then
			return
		end

		local requiredStage = part:GetAttribute("RequiredStage") or StageConfig.TOTAL_STAGES
		local progress = self._progressService:GetProgress(player)
		if progress.highestStage < requiredStage then
			return
		end

		self._progressService:AwardWin(player, self._progressService:GetRunElapsed(player))
	end)
end

function HazardService:_startTimedHazard(part)
	if not part:IsA("BasePart") then
		return
	end

	task.spawn(function()
		local initialDelay = part:GetAttribute("InitialDelay") or 0
		local onDuration = part:GetAttribute("OnDuration") or 2
		local offDuration = part:GetAttribute("OffDuration") or 1.5

		if initialDelay > 0 then
			task.wait(initialDelay)
		end

		while part.Parent do
			setTimedHazardActive(part, true)
			task.wait(onDuration)

			if not part.Parent then
				break
			end

			setTimedHazardActive(part, false)
			task.wait(offDuration)
		end
	end)
end

function HazardService:_connectTagged(tagName, callback)
	for _, instance in ipairs(CollectionService:GetTagged(tagName)) do
		callback(self, instance)
	end

	CollectionService:GetInstanceAddedSignal(tagName):Connect(function(instance)
		callback(self, instance)
	end)
end

function HazardService:_isRootInsideBouncePad(part, rootPart)
	local localPosition = part.CFrame:PointToObjectSpace(rootPart.Position)
	local halfSize = part.Size * 0.5

	return math.abs(localPosition.X) <= halfSize.X
		and math.abs(localPosition.Y) <= halfSize.Y
		and math.abs(localPosition.Z) <= halfSize.Z
end

function HazardService:_scanBouncePads()
	local bouncePads = CollectionService:GetTagged("BouncePad")
	if #bouncePads == 0 then
		return
	end

	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildWhichIsA("Humanoid")
		if rootPart and humanoid and humanoid.Health > 0 then
			for _, part in ipairs(bouncePads) do
				if part:IsA("BasePart") and part.Parent and self:_isRootInsideBouncePad(part, rootPart) then
					self:_launchFromBouncePad(part, player, character)
					break
				end
			end
		end
	end
end

function HazardService:_startMotionLoop()
	RunService.Heartbeat:Connect(function(deltaTime)
		for _, part in ipairs(CollectionService:GetTagged("Conveyor")) do
			if part:IsA("BasePart") then
				local velocity = part:GetAttribute("ConveyorVelocity")
				if typeof(velocity) ~= "Vector3" then
					velocity = part.CFrame.LookVector * (part:GetAttribute("ConveyorSpeed") or 32)
				end

				part.AssemblyLinearVelocity = velocity
			end
		end

		for _, part in ipairs(CollectionService:GetTagged("RotatingHazard")) do
			if part:IsA("BasePart") and part.Parent then
				local speed = part:GetAttribute("RotationSpeed") or 0.85
				part.CFrame = part.CFrame * CFrame.Angles(0, speed * deltaTime, 0)
			end
		end

		self._bounceScanElapsed = self._bounceScanElapsed + deltaTime
		if self._bounceScanElapsed >= 0.08 then
			self._bounceScanElapsed = 0
			self:_scanBouncePads()
		end
	end)
end

function HazardService:Init(progressService)
	if self._initialized then
		return
	end

	self._initialized = true
	self._progressService = progressService

	self:_connectTagged("Hazard", HazardService._connectHazard)
	self:_connectTagged("BouncePad", HazardService._connectBouncePad)
	self:_connectTagged("DisappearingPlatform", HazardService._connectDisappearingPlatform)
	self:_connectTagged("WinPortal", HazardService._connectWinPortal)
	self:_connectTagged("TimedHazard", HazardService._startTimedHazard)
	self:_startMotionLoop()
end

return HazardService






]====],
	},
	{
		service = "ServerScriptService",
		path = { "SkyboundSteps" },
		className = "ModuleScript",
		name = "MapBuilder",
		source = [====[
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local StageConfig = require(ReplicatedStorage:WaitForChild("SkyboundSteps"):WaitForChild("Shared"):WaitForChild("StageConfig"))

local MapBuilder = {}

local COLORS = {
	grass = Color3.fromRGB(93, 190, 91),
	meadow = Color3.fromRGB(130, 218, 111),
	leaf = Color3.fromRGB(64, 156, 82),
	soil = Color3.fromRGB(128, 93, 64),
	rock = Color3.fromRGB(105, 111, 124),
	cloud = Color3.fromRGB(242, 249, 255),
	cloudBlue = Color3.fromRGB(185, 224, 255),
	windmill = Color3.fromRGB(255, 211, 94),
	hazard = Color3.fromRGB(255, 79, 79),
	bounce = Color3.fromRGB(255, 111, 191),
	conveyor = Color3.fromRGB(71, 198, 204),
	conveyorDark = Color3.fromRGB(35, 111, 130),
	laser = Color3.fromRGB(255, 48, 106),
	star = Color3.fromRGB(255, 227, 91),
	summit = Color3.fromRGB(159, 139, 255),
	portal = Color3.fromRGB(62, 229, 255),
	checkpoint = Color3.fromRGB(85, 255, 135),
}

local function tag(instance, tagName)
	CollectionService:AddTag(instance, tagName)
end

local function createPart(parent, name, size, cframe, color, material, options)
	options = options or {}

	local part = Instance.new(options.className or "Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = options.anchored ~= false
	part.CanCollide = options.canCollide ~= false
	part.CanTouch = options.canTouch ~= false
	part.Transparency = options.transparency or 0
	part.CastShadow = options.castShadow ~= false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth

	if options.shape then
		part.Shape = options.shape
	end

	part.Parent = parent
	return part
end

local function createIsland(parent, decorations, name, position, topSize, topColor)
	local top = createPart(
		parent,
		name,
		topSize,
		CFrame.new(position),
		topColor,
		Enum.Material.Grass
	)

	createPart(
		decorations,
		name .. "_StoneBase",
		Vector3.new(topSize.X * 0.78, 8, topSize.Z * 0.78),
		CFrame.new(position - Vector3.new(0, topSize.Y / 2 + 4, 0)),
		COLORS.rock,
		Enum.Material.Slate,
		{ canCollide = false }
	)

	return top
end

local function createCloud(parent, name, position, size, canCollide)
	local cloud = createPart(
		parent,
		name,
		size,
		CFrame.new(position),
		COLORS.cloud,
		Enum.Material.SmoothPlastic,
		{
			shape = Enum.PartType.Ball,
			canCollide = canCollide,
			transparency = 0.08,
			castShadow = false,
		}
	)

	return cloud
end

local function createLabel(parent, text, studsOffset)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "StageBillboard"
	billboard.Size = UDim2.fromOffset(168, 38)
	billboard.StudsOffset = studsOffset or Vector3.new(0, 4, 0)
	billboard.MaxDistance = 90
	billboard.AlwaysOnTop = true
	billboard.Parent = parent

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.35
	label.TextScaled = true
	label.Parent = billboard
end

local function setAttributes(instance, attributes)
	for key, value in pairs(attributes) do
		instance:SetAttribute(key, value)
	end
end

function MapBuilder:_newFolder(parent, name)
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

function MapBuilder:_platform(name, position, size, color, material)
	return createPart(
		self._folders.Geometry,
		name,
		size,
		CFrame.new(position),
		color or COLORS.grass,
		material or Enum.Material.SmoothPlastic
	)
end

function MapBuilder:_island(name, position, size, color)
	return createIsland(self._folders.Geometry, self._folders.Decorations, name, position, size, color or COLORS.grass)
end

function MapBuilder:_hazard(name, position, size, cframe, attributes)
	local part = createPart(
		self._folders.Hazards,
		name,
		size,
		cframe or CFrame.new(position),
		COLORS.hazard,
		Enum.Material.Neon,
		{ canCollide = false }
	)

	setAttributes(part, attributes or {})
	tag(part, "Hazard")
	return part
end

function MapBuilder:_bouncePad(name, position, lookAtPosition, bounceVelocity, forwardBoost)
	local launchDirection = Vector3.new(1, 0, 0)

	if lookAtPosition then
		local flatTarget = Vector3.new(lookAtPosition.X, position.Y, lookAtPosition.Z)
		local delta = flatTarget - position
		if delta.Magnitude > 0.01 then
			launchDirection = delta.Unit
		end
	end

	local pad = createPart(
		self._folders.Interactives,
		name,
		Vector3.new(16, 0.7, 16),
		CFrame.new(position),
		COLORS.bounce,
		Enum.Material.Neon,
		{ transparency = 0.05 }
	)
	pad:SetAttribute("BouncePadVisual", true)

	local trigger = createPart(
		self._folders.Interactives,
		name .. "_BounceTrigger",
		Vector3.new(18, 8, 18),
		CFrame.new(position + Vector3.new(0, 3.8, 0)),
		COLORS.bounce,
		Enum.Material.Neon,
		{ canCollide = false, transparency = 1, castShadow = false }
	)

	for _, target in ipairs({ pad, trigger }) do
		target:SetAttribute("BounceVelocity", bounceVelocity or 88)
		target:SetAttribute("ForwardBoost", forwardBoost or 18)
		target:SetAttribute("LaunchDirection", launchDirection)
	end

	tag(trigger, "BouncePad")
	return pad
end

function MapBuilder:_conveyor(name, position, size, velocity)
	local conveyor = createPart(
		self._folders.Interactives,
		name,
		size,
		CFrame.new(position),
		COLORS.conveyor,
		Enum.Material.SmoothPlastic
	)

	conveyor:SetAttribute("ConveyorVelocity", velocity)
	tag(conveyor, "Conveyor")

	local arrowCount = math.max(1, math.floor(size.X / 18))
	for i = 1, arrowCount do
		local offset = -size.X / 2 + i * (size.X / (arrowCount + 1))
		createPart(
			self._folders.Decorations,
			name .. "_Arrow_" .. i,
			Vector3.new(6, 0.18, 1.3),
			CFrame.new(position + Vector3.new(offset, size.Y / 2 + 0.12, 0)),
			COLORS.conveyorDark,
			Enum.Material.SmoothPlastic,
			{ canCollide = false, canTouch = false }
		)
	end

	return conveyor
end

function MapBuilder:_timedLaser(name, position, size, delayOffset)
	local laser = self:_hazard(name, position, size, CFrame.new(position), {
		InitialDelay = delayOffset or 0,
		OnDuration = 2.2,
		OffDuration = 1.35,
		ActiveTransparency = 0.08,
		InactiveTransparency = 0.82,
	})

	laser.Color = COLORS.laser
	tag(laser, "TimedHazard")
	return laser
end

function MapBuilder:_disappearingPlatform(name, position)
	local platform = createPart(
		self._folders.Interactives,
		name,
		Vector3.new(15, 1.1, 15),
		CFrame.new(position),
		COLORS.star,
		Enum.Material.Neon
	)

	platform:SetAttribute("FallDelay", 0.45)
	platform:SetAttribute("RespawnDelay", 2.15)
	tag(platform, "DisappearingPlatform")
	return platform
end

function MapBuilder:_makeCheckpoints()
	for _, stage in ipairs(StageConfig.Stages) do
		local padPosition = stage.spawnCFrame.Position - Vector3.new(0, 4.2, 0)
		local checkpoint = createPart(
			self._folders.Checkpoints,
			stage.checkpointName,
			Vector3.new(15, 1.2, 15),
			CFrame.new(padPosition),
			COLORS.checkpoint,
			Enum.Material.Neon,
			{ transparency = 0.05 }
		)
		checkpoint:SetAttribute("StageId", stage.id)
		tag(checkpoint, "Checkpoint")

		createPart(
			self._folders.Decorations,
			stage.checkpointName .. "_Ring",
			Vector3.new(18, 0.22, 18),
			CFrame.new(padPosition + Vector3.new(0, 0.75, 0)),
			Color3.fromRGB(255, 255, 255),
			Enum.Material.Neon,
			{ canCollide = false, canTouch = false, transparency = 0.12 }
		)

		createPart(
			self._folders.Decorations,
			stage.checkpointName .. "_Beacon",
			Vector3.new(1, 9, 1),
			CFrame.new(padPosition + Vector3.new(0, 5.1, 0)),
			COLORS.checkpoint,
			Enum.Material.Neon,
			{ canCollide = false, canTouch = false, transparency = 0.35 }
		)

		createLabel(checkpoint, ("%d  %s"):format(stage.id, stage.name), Vector3.new(0, 5.8, 0))
	end
end

function MapBuilder:_makeEngineSpawn()
	local existing = self._folders.Checkpoints:FindFirstChild("EngineSpawn")
	if existing then
		existing:Destroy()
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "EngineSpawn"
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = StageConfig.GetSpawnCFrame(1)
	spawn.Transparency = 1
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.CanTouch = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.AllowTeamChangeOnTouch = false
	spawn.Enabled = true
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.BottomSurface = Enum.SurfaceType.Smooth
	spawn.Parent = self._folders.Checkpoints
end

function MapBuilder:_decorateWithFlowers(anchor, count)
	for i = 1, count do
		local offsetX = ((i * 7) % 18) - 9
		local offsetZ = ((i * 11) % 14) - 7
		createPart(
			self._folders.Decorations,
			"Flower_" .. anchor.Name .. "_" .. i,
			Vector3.new(1.2, 0.35, 1.2),
			anchor.CFrame + Vector3.new(offsetX, anchor.Size.Y / 2 + 0.24, offsetZ),
			i % 2 == 0 and Color3.fromRGB(255, 236, 92) or Color3.fromRGB(255, 139, 199),
			Enum.Material.Neon,
			{ canCollide = false, canTouch = false, shape = Enum.PartType.Ball }
		)
	end
end

function MapBuilder:_buildStage1MeadowLaunch()
	local platforms = {
		{ "MeadowStep_01", Vector3.new(28, 20.5, 0), Vector3.new(24, 2, 18) },
		{ "MeadowStep_02", Vector3.new(58, 21.1, 0), Vector3.new(22, 2, 18) },
		{ "MeadowStep_03", Vector3.new(88, 22.0, 0), Vector3.new(22, 2, 18) },
		{ "MeadowStep_04", Vector3.new(119, 23.4, 0), Vector3.new(22, 2, 18) },
		{ "MeadowStep_05", Vector3.new(148, 24.6, 0), Vector3.new(25, 2, 20) },
	}

	for _, data in ipairs(platforms) do
		local platform = self:_island(data[1], data[2], data[3], COLORS.meadow)
		self:_decorateWithFlowers(platform, 3)
	end
end

function MapBuilder:_buildStage2CloudBridges()
	createCloud(self._folders.Geometry, "CloudBridge_01", Vector3.new(190, 26.8, 0), Vector3.new(40, 3, 20), true)

	local routePuffs = {
		{ "SkyPuff_1", Vector3.new(216, 28.0, 4), Vector3.new(28, 6, 20) },
		{ "SkyPuff_2", Vector3.new(242, 29.0, -4), Vector3.new(28, 6, 20) },
		{ "SkyPuff_3", Vector3.new(300, 31.0, 4), Vector3.new(28, 6, 20) },
	}

	for _, data in ipairs(routePuffs) do
		local puffName = data[1]
		local puffPosition = data[2]
		local puffSize = data[3]

		createCloud(self._folders.Geometry, puffName, puffPosition, puffSize, true)
		createPart(
			self._folders.Geometry,
			puffName .. "_SafetyTop",
			Vector3.new(puffSize.X * 0.9, 0.4, puffSize.Z * 0.9),
			CFrame.new(puffPosition + Vector3.new(0, puffSize.Y * 0.45, 0)),
			COLORS.cloud,
			Enum.Material.SmoothPlastic,
			{ transparency = 0.38, castShadow = false }
		)
	end

	createPart(
		self._folders.Geometry,
		"CloudBalance_01",
		Vector3.new(44, 1.2, 9),
		CFrame.new(270, 30.0, 0),
		COLORS.cloudBlue,
		Enum.Material.SmoothPlastic
	)

	createCloud(self._folders.Geometry, "CloudBridge_02", Vector3.new(324, 32.0, 0), Vector3.new(36, 3, 20), true)
	createCloud(self._folders.Geometry, "CloudBridge_03", Vector3.new(346, 33.0, 0), Vector3.new(28, 3, 20), true)

	for i, position in ipairs({
		Vector3.new(198, 43, -58),
		Vector3.new(250, 45, 58),
		Vector3.new(302, 46, -58),
		Vector3.new(354, 44, 58),
	}) do
		createCloud(self._folders.Decorations, "Stage2DecorPuff_" .. i, position, Vector3.new(14, 5, 10), false)
	end
end

function MapBuilder:_buildStage3WindmillWay()
	for _, data in ipairs({
		{ "WindmillPlatform_01", Vector3.new(366, 32.5, 0), Vector3.new(27, 2, 18) },
		{ "WindmillPlatform_02", Vector3.new(408, 33.6, 0), Vector3.new(28, 2, 18) },
		{ "WindmillPlatform_03", Vector3.new(452, 35.1, 0), Vector3.new(28, 2, 18) },
		{ "WindmillPlatform_04", Vector3.new(488, 36.8, 0), Vector3.new(28, 2, 18) },
	}) do
		self:_island(data[1], data[2], data[3], COLORS.windmill)
	end

	for index, x in ipairs({ 388, 433, 472 }) do
		createPart(
			self._folders.Decorations,
			"WindmillPole_" .. index,
			Vector3.new(2.5, 8, 2.5),
			CFrame.new(x, 37, 0),
			Color3.fromRGB(126, 93, 58),
			Enum.Material.Wood,
			{ canCollide = false, canTouch = false }
		)

		local blade = self:_hazard(
			"WindmillBlade_" .. index,
			Vector3.new(x, 40.4, 0),
			Vector3.new(34, 1.2, 2.4),
			CFrame.new(x, 40.4, 0),
			{ RotationSpeed = 0.6 + index * 0.12 }
		)
		tag(blade, "RotatingHazard")
	end
end

function MapBuilder:_buildStage4BounceBloom()
	local bloomColor = Color3.fromRGB(126, 224, 151)
	local petalColor = Color3.fromRGB(255, 186, 221)
	local guideColor = Color3.fromRGB(255, 244, 255)

	local function makeGuideRing(name, position, size)
		local y = position.Y + size.Y / 2 + 0.35
		local ringSize = Vector3.new(size.X + 3, 0.25, size.Z + 3)
		local pieces = {
			{ Vector3.new(ringSize.X, ringSize.Y, 0.55), Vector3.new(0, 0, ringSize.Z / 2) },
			{ Vector3.new(ringSize.X, ringSize.Y, 0.55), Vector3.new(0, 0, -ringSize.Z / 2) },
			{ Vector3.new(0.55, ringSize.Y, ringSize.Z), Vector3.new(ringSize.X / 2, 0, 0) },
			{ Vector3.new(0.55, ringSize.Y, ringSize.Z), Vector3.new(-ringSize.X / 2, 0, 0) },
		}

		for index, piece in ipairs(pieces) do
			createPart(
				self._folders.Decorations,
				name .. "_" .. index,
				piece[1],
				CFrame.new(Vector3.new(position.X, y, position.Z) + piece[2]),
				guideColor,
				Enum.Material.Neon,
				{ canCollide = false, canTouch = false, transparency = 0.35, castShadow = false }
			)
		end
	end

	local function decoratePad(name, position)
		for index, offset in ipairs({
			Vector3.new(7.5, 0, 0),
			Vector3.new(-7.5, 0, 0),
			Vector3.new(0, 0, 7.5),
			Vector3.new(0, 0, -7.5),
		}) do
			createPart(
				self._folders.Decorations,
				name .. "_Petal_" .. index,
				Vector3.new(7, 0.24, 4),
				CFrame.new(position + offset + Vector3.new(0, 0.8, 0)),
				petalColor,
				Enum.Material.SmoothPlastic,
				{ canCollide = false, canTouch = false, shape = Enum.PartType.Cylinder, transparency = 0.18 }
			)
		end
	end

	for _, data in ipairs({
		{ "BloomStart", Vector3.new(520, 39.0, 0), Vector3.new(30, 2, 24) },
		{ "BloomLanding_01", Vector3.new(552, 52.0, 8), Vector3.new(30, 2, 24) },
		{ "BloomLanding_02", Vector3.new(586, 64.0, -8), Vector3.new(30, 2, 24) },
		{ "BloomLanding_03", Vector3.new(620, 76.0, 6), Vector3.new(30, 2, 24) },
		{ "BloomFinalLanding", Vector3.new(656, 86.0, 0), Vector3.new(32, 2, 26) },
	}) do
		self:_island(data[1], data[2], data[3], bloomColor)
		makeGuideRing(data[1] .. "_GuideRing", data[2], data[3])
	end

	local pads = {
		{ "BloomPad_01", Vector3.new(528, 40.15, 0), Vector3.new(552, 52, 8), 100, 34 },
		{ "BloomPad_02", Vector3.new(562, 53.15, 8), Vector3.new(586, 64, -8), 106, 36 },
		{ "BloomPad_03", Vector3.new(596, 65.15, -8), Vector3.new(620, 76, 6), 110, 38 },
		{ "BloomPad_04", Vector3.new(630, 77.15, 6), Vector3.new(656, 86, 0), 104, 40 },
	}

	for _, pad in ipairs(pads) do
		self:_bouncePad(pad[1], pad[2], pad[3], pad[4], pad[5])
		decoratePad(pad[1], pad[2])
	end


end

function MapBuilder:_buildStage5ConveyorCliffs()
	for _, data in ipairs({
		{ "CliffStart", Vector3.new(704, 44.8, 0), Vector3.new(24, 2, 18) },
		{ "CliffMid", Vector3.new(768, 47.0, -11), Vector3.new(24, 2, 18) },
		{ "CliffEnd", Vector3.new(824, 49.0, 7), Vector3.new(24, 2, 18) },
	}) do
		self:_island(data[1], data[2], data[3], Color3.fromRGB(109, 190, 178))
	end

	self:_conveyor("Conveyor_01", Vector3.new(732, 45.15, 0), Vector3.new(42, 1.1, 9), Vector3.new(34, 0, 0))
	self:_conveyor("Conveyor_02", Vector3.new(794, 47.6, -11), Vector3.new(44, 1.1, 9), Vector3.new(38, 0, 12))
	self:_conveyor("Conveyor_03", Vector3.new(842, 49.7, 7), Vector3.new(24, 1.1, 9), Vector3.new(30, 0, -6))

	for i, position in ipairs({
		Vector3.new(732, 47, 6.5),
		Vector3.new(732, 47, -6.5),
		Vector3.new(794, 49.3, -4.5),
		Vector3.new(794, 49.3, -17.5),
	}) do
		createPart(
			self._folders.Decorations,
			"ConveyorRail_" .. i,
			Vector3.new(42, 2, 0.8),
			CFrame.new(position),
			Color3.fromRGB(232, 250, 255),
			Enum.Material.SmoothPlastic,
			{ canCollide = false, canTouch = false, transparency = 0.15 }
		)
	end
end

function MapBuilder:_buildStage6LaserGarden()
	for _, data in ipairs({
		{ "GardenPath_01", Vector3.new(875, 50.7, 0), Vector3.new(30, 2, 18) },
		{ "GardenPath_02", Vector3.new(912, 51.4, 0), Vector3.new(28, 2, 18) },
		{ "GardenPath_03", Vector3.new(949, 52.4, 0), Vector3.new(28, 2, 18) },
		{ "GardenPath_04", Vector3.new(986, 54.0, 0), Vector3.new(30, 2, 18) },
	}) do
		self:_island(data[1], data[2], data[3], Color3.fromRGB(119, 212, 132))
	end

	self:_timedLaser("GardenLaser_01", Vector3.new(894, 54.0, 0), Vector3.new(2, 6, 25), 0)
	self:_timedLaser("GardenLaser_02", Vector3.new(932, 55.0, 0), Vector3.new(2, 6, 25), 1.2)
	self:_timedLaser("GardenLaser_03", Vector3.new(970, 56.2, 0), Vector3.new(2, 6, 25), 0.6)

	for i, position in ipairs({
		Vector3.new(884, 52.2, 9),
		Vector3.new(922, 53.2, -9),
		Vector3.new(958, 54.1, 9),
		Vector3.new(994, 55.8, -9),
	}) do
		createPart(
			self._folders.Decorations,
			"LaserGardenBush_" .. i,
			Vector3.new(5, 3, 5),
			CFrame.new(position),
			Color3.fromRGB(58, 168, 92),
			Enum.Material.Grass,
			{ canCollide = false, canTouch = false, shape = Enum.PartType.Ball }
		)
	end
end

function MapBuilder:_buildStage7FallingStars()
	for _, data in ipairs({
		{ "StarStep_01", Vector3.new(1050, 57.0, 0) },
		{ "StarStep_02", Vector3.new(1076, 58.3, 12) },
		{ "StarStep_03", Vector3.new(1102, 59.3, -8) },
		{ "StarStep_04", Vector3.new(1128, 60.5, 9) },
		{ "StarStep_05", Vector3.new(1154, 61.4, 0) },
		{ "StarStep_06", Vector3.new(1154, 61.6, 0) },
	}) do
		local star = self:_disappearingPlatform(data[1], data[2])
		createPart(
			self._folders.Decorations,
			data[1] .. "_Glow",
			Vector3.new(18, 0.18, 18),
			CFrame.new(data[2] + Vector3.new(0, 0.66, 0)),
			Color3.fromRGB(255, 247, 177),
			Enum.Material.Neon,
			{ canCollide = false, canTouch = false, transparency = 0.55 }
		)
		createLabel(star, "Step lightly", Vector3.new(0, 3.5, 0))
	end
end

function MapBuilder:_buildStage8SummitSpiral()
	local spiralPoints = {
		Vector3.new(1216, 63.0, 0),
		Vector3.new(1237, 64.2, 18),
		Vector3.new(1263, 65.3, 27),
		Vector3.new(1290, 66.5, 17),
		Vector3.new(1311, 68.0, 0),
		Vector3.new(1292, 69.2, -18),
		Vector3.new(1263, 70.2, -27),
		Vector3.new(1236, 71.2, -16),
		Vector3.new(1264, 72.4, 0),
		Vector3.new(1300, 73.4, 0),
		Vector3.new(1330, 74.2, 0),
	}

	for index, position in ipairs(spiralPoints) do
		local size = index >= 9 and Vector3.new(22, 2, 18) or Vector3.new(19, 2, 17)
		self:_island("SummitSpiral_" .. index, position, size, COLORS.summit)
	end

	local blade = self:_hazard(
		"SummitRotator",
		Vector3.new(1263, 69.2, 0),
		Vector3.new(38, 1.1, 2.4),
		CFrame.new(1263, 69.2, 0),
		{ RotationSpeed = 0.72 }
	)
	tag(blade, "RotatingHazard")

	self:_timedLaser("SummitLaser", Vector3.new(1298, 71.0, 0), Vector3.new(2, 6, 24), 0.5)
	self:_bouncePad("SummitBounce", Vector3.new(1264, 73.6, 0), Vector3.new(1300, 73.4, 0), 82)
	self:_conveyor("SummitConveyor", Vector3.new(1330, 75.05, 0), Vector3.new(24, 1.1, 10), Vector3.new(26, 0, 0))

	local portal = createPart(
		self._folders.Interactives,
		"WinPortal",
		Vector3.new(14, 18, 2),
		CFrame.new(1362, 78, 0),
		COLORS.portal,
		Enum.Material.Neon,
		{ canCollide = false, transparency = 0.18 }
	)
	portal:SetAttribute("RequiredStage", StageConfig.TOTAL_STAGES)
	tag(portal, "WinPortal")

	createPart(
		self._folders.Decorations,
		"WinPortalBase",
		Vector3.new(24, 2, 20),
		CFrame.new(1362, 74.5, 0),
		Color3.fromRGB(255, 255, 255),
		Enum.Material.Marble
	)
	createPart(
		self._folders.Decorations,
		"WinPortalTop",
		Vector3.new(18, 2, 4),
		CFrame.new(1362, 88, 0),
		COLORS.portal,
		Enum.Material.Neon,
		{ canCollide = false, canTouch = false }
	)

	local particles = Instance.new("ParticleEmitter")
	particles.Name = "PortalSparkles"
	particles.Color = ColorSequence.new(COLORS.portal, Color3.fromRGB(255, 255, 255))
	particles.LightEmission = 0.8
	particles.Rate = 28
	particles.Lifetime = NumberRange.new(1.2, 1.8)
	particles.Speed = NumberRange.new(1.5, 3)
	particles.SpreadAngle = Vector2.new(35, 35)
	particles.Parent = portal

	createLabel(portal, "Finish", Vector3.new(0, 11, 0))
end

function MapBuilder:_buildSkyDecorations()
	for i, data in ipairs({
		{ Vector3.new(70, 36, -38), Vector3.new(30, 9, 16) },
		{ Vector3.new(255, 45, -46), Vector3.new(36, 10, 20) },
		{ Vector3.new(555, 61, 34), Vector3.new(32, 9, 18) },
		{ Vector3.new(905, 70, -42), Vector3.new(42, 11, 22) },
		{ Vector3.new(1260, 91, 42), Vector3.new(46, 12, 24) },
	}) do
		createCloud(self._folders.Decorations, "BackgroundCloud_" .. i, data[1], data[2], false)
	end
end

function MapBuilder:_buildFallResetPlane()
	local plane = createPart(
		self._folders.Hazards,
		"FallResetPlane",
		Vector3.new(1550, 1, 520),
		CFrame.new(680, 4, 0),
		COLORS.hazard,
		Enum.Material.Neon,
		{ canCollide = false, transparency = 1, castShadow = false }
	)

	plane:SetAttribute("Purpose", "Reset players who fall below the sky islands")
	tag(plane, "Hazard")
end

function MapBuilder:_setupWorld()
	Workspace.Gravity = 196.2

	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Transparency = 1
		baseplate.CanCollide = false
		baseplate.CanTouch = false
	end

	Lighting.ClockTime = 13.5
	Lighting.Brightness = 2.5
	Lighting.Ambient = Color3.fromRGB(176, 197, 224)
	Lighting.OutdoorAmbient = Color3.fromRGB(170, 211, 255)

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end

	atmosphere.Density = 0.22
	atmosphere.Offset = 0.22
	atmosphere.Color = Color3.fromRGB(203, 231, 255)
	atmosphere.Decay = Color3.fromRGB(117, 162, 214)
end

function MapBuilder:Build()
	local existing = Workspace:FindFirstChild("SkyboundSteps")
	if existing then
		existing:Destroy()
	end

	self:_setupWorld()

	local root = Instance.new("Folder")
	root.Name = "SkyboundSteps"
	root.Parent = Workspace

	self._root = root
	self._folders = {
		Geometry = self:_newFolder(root, "Geometry"),
		Checkpoints = self:_newFolder(root, "Checkpoints"),
		Hazards = self:_newFolder(root, "Hazards"),
		Interactives = self:_newFolder(root, "Interactives"),
		Decorations = self:_newFolder(root, "Decorations"),
	}

	self:_makeEngineSpawn()
	self:_makeCheckpoints()
	self:_buildFallResetPlane()
	self:_buildStage1MeadowLaunch()
	self:_buildStage2CloudBridges()
	self:_buildStage3WindmillWay()
	self:_buildStage4BounceBloom()
	self:_buildStage5ConveyorCliffs()
	self:_buildStage6LaserGarden()
	self:_buildStage7FallingStars()
	self:_buildStage8SummitSpiral()
	self:_buildSkyDecorations()

	print("[Skybound Steps] Built 8-stage sky obby map.")
end

return MapBuilder












]====],
	},
	{
		service = "ServerScriptService",
		path = {},
		className = "Script",
		name = "SkyboundBootstrap",
		source = [====[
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



]====],
	},
	{
		service = "StarterPlayer",
		path = { "StarterPlayerScripts" },
		className = "LocalScript",
		name = "SkyboundClient",
		source = [====[
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("SkyboundSteps"):WaitForChild("Remotes")

local progressUpdated = remotes:WaitForChild("ProgressUpdated")
local checkpointReached = remotes:WaitForChild("CheckpointReached")
local runCompleted = remotes:WaitForChild("RunCompleted")
local requestRespawn = remotes:WaitForChild("RequestRespawn")

local NORMAL_WALK_SPEED = 16
local SPRINT_WALK_SPEED = 24

local currentHumanoid = nil
local sprintHeld = false

local function applyWalkSpeed()
	if currentHumanoid and currentHumanoid.Parent then
		currentHumanoid.WalkSpeed = sprintHeld and SPRINT_WALK_SPEED or NORMAL_WALK_SPEED
	end
end

local function setSprintHeld(isHeld)
	if sprintHeld == isHeld then
		return
	end

	sprintHeld = isHeld
	applyWalkSpeed()
end

local function bindCharacter(character)
	currentHumanoid = nil
	sprintHeld = false

	task.spawn(function()
		local humanoid = character:WaitForChild("Humanoid", 5)
		if humanoid and character.Parent then
			currentHumanoid = humanoid
			applyWalkSpeed()
		end
	end)
end

local currentPayload = {
	highestStage = 1,
	totalStages = 8,
	stageName = "Meadow Launch",
	wins = 0,
	bestCompletionTimeSeconds = nil,
}

local function formatTime(seconds)
	if typeof(seconds) ~= "number" then
		return "--:--"
	end

	local rounded = math.max(0, math.floor(seconds + 0.5))
	local minutes = math.floor(rounded / 60)
	local remainder = rounded % 60
	return ("%d:%02d"):format(minutes, remainder)
end

local gui = Instance.new("ScreenGui")
gui.Name = "SkyboundHUD"
gui.IgnoreGuiInset = false
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local sprintButton = Instance.new("TextButton")
sprintButton.Name = "SprintButton"
sprintButton.AnchorPoint = Vector2.new(1, 1)
sprintButton.Position = UDim2.new(1, -20, 1, -24)
sprintButton.Size = UDim2.fromOffset(94, 44)
sprintButton.BackgroundColor3 = Color3.fromRGB(82, 236, 151)
sprintButton.BackgroundTransparency = 0.08
sprintButton.BorderSizePixel = 0
sprintButton.Font = Enum.Font.GothamBold
sprintButton.Text = "Sprint"
sprintButton.TextColor3 = Color3.fromRGB(15, 27, 24)
sprintButton.TextSize = 15
sprintButton.Visible = UserInputService.TouchEnabled
sprintButton.Parent = gui

local sprintButtonCorner = Instance.new("UICorner")
sprintButtonCorner.CornerRadius = UDim.new(0, 8)
sprintButtonCorner.Parent = sprintButton

local sprintButtonStroke = Instance.new("UIStroke")
sprintButtonStroke.Color = Color3.fromRGB(255, 255, 255)
sprintButtonStroke.Thickness = 1
sprintButtonStroke.Transparency = 0.35
sprintButtonStroke.Parent = sprintButton

local hud = Instance.new("Frame")
hud.Name = "StageHud"
hud.AnchorPoint = Vector2.new(0, 0)
hud.Position = UDim2.fromOffset(12, 10)
hud.Size = UDim2.fromOffset(310, 86)
hud.BackgroundColor3 = Color3.fromRGB(25, 34, 47)
hud.BackgroundTransparency = 0.08
hud.BorderSizePixel = 0
hud.Parent = gui

local hudCorner = Instance.new("UICorner")
hudCorner.CornerRadius = UDim.new(0, 8)
hudCorner.Parent = hud

local hudStroke = Instance.new("UIStroke")
hudStroke.Color = Color3.fromRGB(143, 211, 255)
hudStroke.Thickness = 1
hudStroke.Transparency = 0.35
hudStroke.Parent = hud

local title = Instance.new("TextLabel")
title.Name = "StageTitle"
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(14, 8)
title.Size = UDim2.new(1, -28, 0, 28)
title.Font = Enum.Font.GothamBold
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.TextSize = 18
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "Loading..."
title.Parent = hud

local subtitle = Instance.new("TextLabel")
subtitle.Name = "StageName"
subtitle.BackgroundTransparency = 1
subtitle.Position = UDim2.fromOffset(14, 34)
subtitle.Size = UDim2.new(1, -28, 0, 20)
subtitle.Font = Enum.Font.GothamMedium
subtitle.TextColor3 = Color3.fromRGB(198, 225, 245)
subtitle.TextSize = 14
subtitle.TextXAlignment = Enum.TextXAlignment.Left
subtitle.Text = "Syncing checkpoint"
subtitle.Parent = hud

local barBack = Instance.new("Frame")
barBack.Name = "ProgressBack"
barBack.Position = UDim2.fromOffset(14, 64)
barBack.Size = UDim2.new(1, -28, 0, 8)
barBack.BackgroundColor3 = Color3.fromRGB(58, 75, 94)
barBack.BorderSizePixel = 0
barBack.Parent = hud

local barBackCorner = Instance.new("UICorner")
barBackCorner.CornerRadius = UDim.new(1, 0)
barBackCorner.Parent = barBack

local barFill = Instance.new("Frame")
barFill.Name = "ProgressFill"
barFill.Size = UDim2.fromScale(0, 1)
barFill.BackgroundColor3 = Color3.fromRGB(80, 238, 155)
barFill.BorderSizePixel = 0
barFill.Parent = barBack

local barFillCorner = Instance.new("UICorner")
barFillCorner.CornerRadius = UDim.new(1, 0)
barFillCorner.Parent = barFill

local winsLabel = Instance.new("TextLabel")
winsLabel.Name = "Wins"
winsLabel.BackgroundTransparency = 1
winsLabel.AnchorPoint = Vector2.new(1, 0)
winsLabel.Position = UDim2.new(1, -14, 0, 12)
winsLabel.Size = UDim2.fromOffset(78, 20)
winsLabel.Font = Enum.Font.GothamBold
winsLabel.TextColor3 = Color3.fromRGB(255, 232, 123)
winsLabel.TextSize = 14
winsLabel.TextXAlignment = Enum.TextXAlignment.Right
winsLabel.Text = "Wins --"
winsLabel.Parent = hud

local toast = Instance.new("Frame")
toast.Name = "CheckpointToast"
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, -72)
toast.Size = UDim2.fromOffset(360, 58)
toast.BackgroundColor3 = Color3.fromRGB(34, 47, 63)
toast.BackgroundTransparency = 0.04
toast.BorderSizePixel = 0
toast.Parent = gui

local toastCorner = Instance.new("UICorner")
toastCorner.CornerRadius = UDim.new(0, 8)
toastCorner.Parent = toast

local toastStroke = Instance.new("UIStroke")
toastStroke.Color = Color3.fromRGB(94, 239, 172)
toastStroke.Thickness = 1
toastStroke.Transparency = 0.2
toastStroke.Parent = toast

local toastText = Instance.new("TextLabel")
toastText.Name = "Text"
toastText.BackgroundTransparency = 1
toastText.Size = UDim2.new(1, -28, 1, 0)
toastText.Position = UDim2.fromOffset(14, 0)
toastText.Font = Enum.Font.GothamBold
toastText.TextColor3 = Color3.fromRGB(255, 255, 255)
toastText.TextSize = 18
toastText.TextWrapped = true
toastText.Text = ""
toastText.Parent = toast

local overlay = Instance.new("Frame")
overlay.Name = "WinOverlay"
overlay.BackgroundColor3 = Color3.fromRGB(8, 13, 20)
overlay.BackgroundTransparency = 0.24
overlay.Size = UDim2.fromScale(1, 1)
overlay.Visible = false
overlay.Parent = gui

local panel = Instance.new("Frame")
panel.Name = "WinPanel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(420, 250)
panel.BackgroundColor3 = Color3.fromRGB(25, 35, 50)
panel.BorderSizePixel = 0
panel.Parent = overlay

local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 8)
panelCorner.Parent = panel

local panelStroke = Instance.new("UIStroke")
panelStroke.Color = Color3.fromRGB(93, 229, 255)
panelStroke.Thickness = 2
panelStroke.Transparency = 0.1
panelStroke.Parent = panel

local winTitle = Instance.new("TextLabel")
winTitle.Name = "Title"
winTitle.BackgroundTransparency = 1
winTitle.Position = UDim2.fromOffset(24, 24)
winTitle.Size = UDim2.new(1, -48, 0, 42)
winTitle.Font = Enum.Font.GothamBlack
winTitle.Text = "Sky Summit Cleared"
winTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
winTitle.TextSize = 29
winTitle.Parent = panel

local winTime = Instance.new("TextLabel")
winTime.Name = "CompletionTime"
winTime.BackgroundTransparency = 1
winTime.Position = UDim2.fromOffset(24, 82)
winTime.Size = UDim2.new(1, -48, 0, 34)
winTime.Font = Enum.Font.GothamBold
winTime.TextColor3 = Color3.fromRGB(97, 237, 255)
winTime.TextSize = 22
winTime.Text = "Time 0:00"
winTime.Parent = panel

local bestTime = Instance.new("TextLabel")
bestTime.Name = "BestTime"
bestTime.BackgroundTransparency = 1
bestTime.Position = UDim2.fromOffset(24, 120)
bestTime.Size = UDim2.new(1, -48, 0, 28)
bestTime.Font = Enum.Font.GothamMedium
bestTime.TextColor3 = Color3.fromRGB(214, 228, 240)
bestTime.TextSize = 17
bestTime.Text = "Best --:--"
bestTime.Parent = panel

local closeButton = Instance.new("TextButton")
closeButton.Name = "Close"
closeButton.AnchorPoint = Vector2.new(0.5, 1)
closeButton.Position = UDim2.new(0.5, 0, 1, -24)
closeButton.Size = UDim2.fromOffset(170, 44)
closeButton.BackgroundColor3 = Color3.fromRGB(82, 236, 151)
closeButton.BorderSizePixel = 0
closeButton.Font = Enum.Font.GothamBold
closeButton.Text = "Keep Climbing"
closeButton.TextColor3 = Color3.fromRGB(15, 27, 24)
closeButton.TextSize = 16
closeButton.Parent = panel

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 8)
closeCorner.Parent = closeButton

local function updateHud(payload)
	currentPayload = payload
	local stage = payload.highestStage or 1
	local total = payload.totalStages or 8
	local progress = math.clamp(stage / total, 0, 1)

	title.Text = ("Stage %d/%d"):format(stage, total)
	subtitle.Text = payload.stageName or "Skybound Steps"
	winsLabel.Text = ("Wins %d"):format(payload.wins or 0)

	TweenService:Create(
		barFill,
		TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(progress, 1) }
	):Play()
end

local toastTweenIn = nil
local toastTweenOut = nil

local function showToast(message)
	if toastTweenIn then
		toastTweenIn:Cancel()
	end
	if toastTweenOut then
		toastTweenOut:Cancel()
	end

	toastText.Text = message
	toast.Position = UDim2.new(0.5, 0, 0, -72)

	toastTweenIn = TweenService:Create(
		toast,
		TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0, 18) }
	)
	toastTweenIn:Play()

	task.delay(2.2, function()
		toastTweenOut = TweenService:Create(
			toast,
			TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = UDim2.new(0.5, 0, 0, -72) }
		)
		toastTweenOut:Play()
	end)
end

local function showWin(payload)
	winTime.Text = ("Time %s"):format(formatTime(payload.completionTimeSeconds))
	bestTime.Text = ("Best %s  |  Wins %d"):format(formatTime(payload.bestCompletionTimeSeconds), payload.wins or currentPayload.wins or 0)
	overlay.Visible = true
	panel.Size = UDim2.fromOffset(390, 226)
	TweenService:Create(
		panel,
		TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Size = UDim2.fromOffset(420, 250) }
	):Play()
end

closeButton.Activated:Connect(function()
	overlay.Visible = false
end)

progressUpdated.OnClientEvent:Connect(updateHud)

checkpointReached.OnClientEvent:Connect(function(payload)
	showToast(("Checkpoint %d/%d  %s"):format(payload.stageId or 1, payload.totalStages or 8, payload.stageName or "Reached"))
end)

runCompleted.OnClientEvent:Connect(showWin)


UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end

	if input.KeyCode == Enum.KeyCode.LeftShift then
		setSprintHeld(true)
	elseif input.KeyCode == Enum.KeyCode.R and UserInputService.KeyboardEnabled then
		setSprintHeld(false)
		requestRespawn:FireServer()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.LeftShift then
		setSprintHeld(false)
	end
end)

UserInputService.WindowFocusReleased:Connect(function()
	setSprintHeld(false)
end)

sprintButton.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		setSprintHeld(true)
	end
end)

sprintButton.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		setSprintHeld(false)
	end
end)

player.CharacterAdded:Connect(bindCharacter)
if player.Character then
	bindCharacter(player.Character)
end



]====],
	},
}

local function getOrCreateContainer(parent, name)
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing
	end

	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function getOrCreateSourceContainer(parent, className, name)
	local existing = parent:FindFirstChild(name)
	if existing and not existing:IsA(className) then
		existing:Destroy()
		existing = nil
	end

	if existing then
		return existing
	end

	local sourceContainer = Instance.new(className)
	sourceContainer.Name = name
	sourceContainer.Parent = parent
	return sourceContainer
end

local hadSourceError = false

for _, entry in ipairs(manifest) do
	local parent = game:GetService(entry.service)
	for _, folderName in ipairs(entry.path) do
		parent = getOrCreateContainer(parent, folderName)
	end

	local sourceContainer = getOrCreateSourceContainer(parent, entry.className, entry.name)
	local ok, err = pcall(function()
		sourceContainer.Source = entry.source
	end)

	if not ok then
		hadSourceError = true
		warn(("[Skybound Steps] Could not set source for %s: %s"):format(entry.name, tostring(err)))
	end
end

local replicatedRoot = getOrCreateContainer(game:GetService("ReplicatedStorage"), "SkyboundSteps")
local remotes = getOrCreateContainer(replicatedRoot, "Remotes")
for _, remoteName in ipairs({ "ProgressUpdated", "CheckpointReached", "RunCompleted", "RequestRespawn" }) do
	if not remotes:FindFirstChild(remoteName) then
		local remote = Instance.new("RemoteEvent")
		remote.Name = remoteName
		remote.Parent = remotes
	end
end

local previewOk, previewErr = pcall(function()
	local mapBuilder = require(game:GetService("ServerScriptService"):WaitForChild("SkyboundSteps"):WaitForChild("MapBuilder"))
	mapBuilder:Build()
end)

if not previewOk then
	warn(("[Skybound Steps] Installed, but edit-mode preview did not build: %s"):format(tostring(previewErr)))
end

if hadSourceError then
	warn("[Skybound Steps] Installer created objects but could not write all script sources. Run it from the Studio Command Bar or a trusted plugin context.")
else
	print("[Skybound Steps] Installed. Preview map is in Workspace/SkyboundSteps. Press Play to test with a character.")
end

