$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$localRojo = Join-Path $projectRoot ".tools\rojo\rojo.exe"
$projectFile = Join-Path $projectRoot "default.project.json"

if (Test-Path $localRojo) {
	& $localRojo serve $projectFile @args
	exit $LASTEXITCODE
}

$command = Get-Command rojo -ErrorAction SilentlyContinue
if ($command) {
	& rojo serve $projectFile @args
	exit $LASTEXITCODE
}

throw "Rojo is not installed. Run .\tools\install-rojo.ps1 first, or install Rojo on PATH."
