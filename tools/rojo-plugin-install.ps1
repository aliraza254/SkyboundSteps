$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$localRojo = Join-Path $projectRoot ".tools\rojo\rojo.exe"

if (Test-Path $localRojo) {
	& $localRojo plugin install @args
	exit $LASTEXITCODE
}

$command = Get-Command rojo -ErrorAction SilentlyContinue
if ($command) {
	& rojo plugin install @args
	exit $LASTEXITCODE
}

throw "Rojo is not installed. Run .\tools\install-rojo.ps1 first, or install Rojo on PATH."
