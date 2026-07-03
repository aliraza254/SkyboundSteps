$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot

$entries = @(
	@{
		Service = "ReplicatedStorage"
		Path = @("SkyboundSteps", "Shared")
		ClassName = "ModuleScript"
		Name = "StageConfig"
		SourcePath = "src/ReplicatedStorage/Shared/StageConfig.lua"
	},
	@{
		Service = "ServerScriptService"
		Path = @("SkyboundSteps", "Services")
		ClassName = "ModuleScript"
		Name = "ProgressService"
		SourcePath = "src/ServerScriptService/Services/ProgressService.lua"
	},
	@{
		Service = "ServerScriptService"
		Path = @("SkyboundSteps", "Services")
		ClassName = "ModuleScript"
		Name = "CheckpointService"
		SourcePath = "src/ServerScriptService/Services/CheckpointService.lua"
	},
	@{
		Service = "ServerScriptService"
		Path = @("SkyboundSteps", "Services")
		ClassName = "ModuleScript"
		Name = "HazardService"
		SourcePath = "src/ServerScriptService/Services/HazardService.lua"
	},
	@{
		Service = "ServerScriptService"
		Path = @("SkyboundSteps")
		ClassName = "ModuleScript"
		Name = "MapBuilder"
		SourcePath = "src/ServerScriptService/MapBuilder.lua"
	},
	@{
		Service = "ServerScriptService"
		Path = @()
		ClassName = "Script"
		Name = "SkyboundBootstrap"
		SourcePath = "src/ServerScriptService/SkyboundBootstrap.server.lua"
	},
	@{
		Service = "StarterPlayer"
		Path = @("StarterPlayerScripts")
		ClassName = "LocalScript"
		Name = "SkyboundClient"
		SourcePath = "src/StarterPlayer/StarterPlayerScripts/SkyboundClient.client.lua"
	}
)

function Convert-ToLuaLongString {
	param([string]$Text)

	$equals = "===="
	while ($Text.Contains("]" + $equals + "]")) {
		$equals += "="
	}

	return "[" + $equals + "[" + "`n" + $Text + "`n]" + $equals + "]"
}

function Convert-ToLuaArray {
	param([string[]]$Items)

	if ($Items.Count -eq 0) {
		return "{}"
	}

	$quoted = $Items | ForEach-Object { '"' + $_.Replace('\', '\\').Replace('"', '\"') + '"' }
	return "{ " + ($quoted -join ", ") + " }"
}

$installer = New-Object System.Text.StringBuilder
[void]$installer.AppendLine("-- Skybound Steps Studio installer")
[void]$installer.AppendLine("-- Paste this whole file into the Roblox Studio Command Bar, then press Play.")
[void]$installer.AppendLine("")
[void]$installer.AppendLine("local manifest = {")

foreach ($entry in $entries) {
	$source = Get-Content -Raw -LiteralPath (Join-Path $projectRoot $entry.SourcePath)
	$sourceString = Convert-ToLuaLongString $source
	$pathArray = Convert-ToLuaArray $entry.Path

	[void]$installer.AppendLine("	{")
	[void]$installer.AppendLine(('		service = "{0}",' -f $entry.Service))
	[void]$installer.AppendLine(('		path = {0},' -f $pathArray))
	[void]$installer.AppendLine(('		className = "{0}",' -f $entry.ClassName))
	[void]$installer.AppendLine(('		name = "{0}",' -f $entry.Name))
	[void]$installer.AppendLine("		source = " + $sourceString + ",")
	[void]$installer.AppendLine("	},")
}

[void]$installer.AppendLine("}")
[void]$installer.AppendLine("")
[void]$installer.AppendLine(@'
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
'@)

$outputPath = Join-Path $projectRoot "StudioInstaller.lua"
Set-Content -LiteralPath $outputPath -Value $installer.ToString() -Encoding UTF8
Write-Host "Generated $outputPath"


