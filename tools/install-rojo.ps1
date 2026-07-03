$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$version = "7.7.0"
$tag = "v$version"
$toolsRoot = Join-Path $projectRoot ".tools"
$rojoRoot = Join-Path $toolsRoot "rojo"
$tmpRoot = Join-Path $toolsRoot "tmp"
$zipPath = Join-Path $tmpRoot "rojo-$version.zip"

New-Item -ItemType Directory -Force -Path $rojoRoot | Out-Null
New-Item -ItemType Directory -Force -Path $tmpRoot | Out-Null

$rojoExe = Join-Path $rojoRoot "rojo.exe"
if (Test-Path $rojoExe) {
	try {
		$current = & $rojoExe --version
		if ($LASTEXITCODE -eq 0) {
			Write-Host "Rojo already installed: $current"
			exit 0
		}
	} catch {
		Write-Warning "Existing rojo.exe is not runnable on this machine; reinstalling."
	}
}

$releaseUrl = "https://api.github.com/repos/rojo-rbx/rojo/releases/tags/$tag"
Write-Host "Fetching $releaseUrl"
$release = Invoke-RestMethod -Uri $releaseUrl -Headers @{ "User-Agent" = "SkyboundSteps-Rojo-Installer" }
$windowsAssets = $release.assets | Where-Object { $_.name -match "windows" -and $_.name -match "\.zip$" }
$asset = $windowsAssets |
	Where-Object { $_.name -match "x86_64|x64|amd64" } |
	Select-Object -First 1

if (-not $asset) {
	$asset = $windowsAssets |
		Where-Object { $_.name -notmatch "aarch64|arm64" } |
		Select-Object -First 1
}

if (-not $asset) {
	throw "Could not find a Windows x86_64 zip asset for Rojo $version."
}

Write-Host "Downloading $($asset.name)"
Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zipPath -Headers @{ "User-Agent" = "SkyboundSteps-Rojo-Installer" }

$extractRoot = Join-Path $tmpRoot "extract"
if (Test-Path $extractRoot) {
	Remove-Item -LiteralPath $extractRoot -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $extractRoot | Out-Null
Expand-Archive -LiteralPath $zipPath -DestinationPath $extractRoot -Force

$downloadedRojo = Get-ChildItem -LiteralPath $extractRoot -Recurse -Filter "rojo.exe" | Select-Object -First 1
if (-not $downloadedRojo) {
	throw "Downloaded archive did not contain rojo.exe."
}

Copy-Item -LiteralPath $downloadedRojo.FullName -Destination $rojoExe -Force
$current = & $rojoExe --version
Write-Host "Installed $current at $rojoExe"


