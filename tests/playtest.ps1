<#
.SYNOPSIS
Developer-only manual playtest of the game in an isolated profile (plans/customization.md, C3).

.DESCRIPTION
Runs the project from this checkout with user:// redirected to
test-output/playtest/<Feature>/profile, like tests/run.ps1 does for tests, so a player's real saves
and settings are never read or written. The profile is kept between launches so persistence can be
tried by quitting and launching again; -Fresh starts a new profile folder instead (older ones stay).
Wardrobe mode grants available wearables. Combined mode also grants available furniture and
enables the developer annoyance meter. Both require an isolated debug profile. Use the bottom
Wardrobe and Furniture buttons. Add -Spatial to combined mode for the room movement controls.

.EXAMPLE
pwsh -File tests/playtest.ps1 -Feature wardrobe
#>
param(
    [ValidateSet('wardrobe', 'combined')][string]$Feature = 'wardrobe',
    [switch]$Fresh,
    [ValidateSet('portrait', 'landscape')][string]$Orientation = 'portrait',
    [string]$Godot = 'godot',
    [switch]$PrintOnly,
    [switch]$AnnoyanceMeter,
    [switch]$Spatial,
    [switch]$Perspective,
    [switch]$Orthographic,
    [switch]$Fallback,
    [ValidateRange(0, 3600)][int]$QuitAfterFrames = 0
)
$ErrorActionPreference = 'Stop'
if ($Spatial -and $Feature -ne 'combined') { throw '-Spatial requires -Feature combined.' }
if (($Perspective -or $Orthographic -or $Fallback) -and -not $Spatial) { throw '-Perspective, -Orthographic and -Fallback require -Spatial.' }
if ($Perspective -and $Orthographic) { throw 'Choose either -Perspective or -Orthographic.' }
$root = Split-Path -Parent $PSScriptRoot
$base = Join-Path $root "test-output/playtest/$Feature"
if ($Spatial) { $base = Join-Path $root 'test-output/playtest/spatial' }
$profileDir = Join-Path $base 'profile'
if ($Fresh -and (Test-Path -LiteralPath $profileDir)) {
    $profileDir = Join-Path $base ('profile-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
}
New-Item -ItemType Directory -Force -Path $profileDir | Out-Null
$reports = Join-Path $root 'test-output'
if (-not (Test-Path -LiteralPath (Join-Path $reports '.gdignore'))) { New-Item -ItemType File -Path (Join-Path $reports '.gdignore') | Out-Null }
$profileDir = (Resolve-Path -LiteralPath $profileDir).Path
$size = if ($Orientation -eq 'landscape') { '1280x720' } else { '432x768' }
$arguments = @('--path', $root, '--resolution', $size)
if ($QuitAfterFrames) { $arguments += @('--quit-after', "$QuitAfterFrames") }
$arguments += @('--', "--dtm-playtest=$Feature")
if ($AnnoyanceMeter -or $Feature -eq 'combined') { $arguments += '--dtm-annoyance-meter' }
if ($Spatial) { $arguments += '--dtm-spatial' }
if ($Orthographic) { $arguments += '--dtm-spatial-orthographic' }
if ($Fallback) { $arguments += '--dtm-spatial-fallback' }

Write-Host "Checkout: $root"
Write-Host "Isolated profile: $profileDir"
Write-Host "Save file: $(Join-Path $profileDir "Godot/app_userdata/Don't Touch Me/save.json")"
Write-Host "Command: $Godot --path `"$root`" $($arguments[2..($arguments.Length - 1)] -join ' ')"
if ($PrintOnly) { return }

foreach ($name in @('APPDATA', 'LOCALAPPDATA', 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME', 'DTM_TEST_PROFILE')) {
    [Environment]::SetEnvironmentVariable($name, $profileDir, 'Process')
}
if ($IsMacOS) { $env:HOME = $profileDir }
if (-not (Test-Path -LiteralPath (Join-Path $root '.godot'))) {
    & $Godot --headless --path $root --editor --import --quit | Out-Null
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
& $Godot @arguments
exit $LASTEXITCODE
