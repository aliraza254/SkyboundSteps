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


