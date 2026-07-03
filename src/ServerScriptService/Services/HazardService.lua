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





