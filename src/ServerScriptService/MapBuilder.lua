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











