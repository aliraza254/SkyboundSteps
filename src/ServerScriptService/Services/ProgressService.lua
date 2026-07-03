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



