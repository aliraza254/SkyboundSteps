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
		checkpointPosition = Vector3.new(850, 50, 0),
		spawnCFrame = CFrame.new(850, 56, 0),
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






