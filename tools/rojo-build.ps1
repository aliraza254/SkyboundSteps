$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$localRojo = Join-Path $projectRoot ".tools\rojo\rojo.exe"
$projectFile = Join-Path $projectRoot "default.project.json"
$buildDir = Join-Path $projectRoot "build"
$output = Join-Path $buildDir "SkyboundSteps.rbxlx"

New-Item -ItemType Directory -Force -Path $buildDir | Out-Null

if (Test-Path $localRojo) {
	& $localRojo build $projectFile -o $output @args
	exit $LASTEXITCODE
}

$command = Get-Command rojo -ErrorAction SilentlyContinue
if ($command) {
	& rojo build $projectFile -o $output @args
	exit $LASTEXITCODE
}

throw "Rojo is not installed. Run .\tools\install-rojo.ps1 first, or install Rojo on PATH."
