<#
.SYNOPSIS
Manual playtest of the game in an isolated player or developer profile.

.DESCRIPTION
Runs the project from this checkout with user:// redirected to
test-output/playtest/<Feature>/profile, like tests/run.ps1 does for tests, so a player's real saves
and settings are never read or written. The profile is kept between launches so persistence can be
tried by quitting and launching again; -Fresh starts a new profile folder instead (older ones stay).
Wardrobe mode grants available wearables. Combined mode also grants available furniture and
enables the developer annoyance meter. Both require an isolated debug profile. Use the bottom
Wardrobe and Furniture buttons. Add -Spatial to combined mode for the room movement controls.
Discovery mode starts with no grants. Use -ProfileName to return to the same handbook and wardrobe.
Companion mode adds the M2 rest cycle, duet and memory. Add -Spatial for the combined room.
Handbook mode adds the M3 store and guide to the companion playtest.
Add -Relationship to try slow approach, trust, and petting with the isolated Handbook profile.
Player mode uses the ordinary Windows source entry with no developer flags or grants.
-TimeScale runs game time faster (Godot's --time-scale) to shorten waits; sound keeps normal speed,
so use it for waiting, not for timed duets or judging feel.
Use -Godot to select a specific Godot executable. Pipe output so PowerShell waits
for the Windows GUI executable and reports its exit code too.

.EXAMPLE
pwsh -File tests/playtest.ps1 -Feature wardrobe
#>
param(
    [ValidateSet('wardrobe', 'combined', 'discovery', 'companion', 'handbook', 'player')][string]$Feature = 'wardrobe',
    [switch]$Fresh,
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9_-]{0,39}$')][string]$ProfileName,
    [ValidateSet('portrait', 'landscape')][string]$Orientation = 'portrait',
    [string]$Godot = 'godot',
    [switch]$PrintOnly,
    [switch]$AnnoyanceMeter,
    [switch]$Spatial,
    [switch]$Perspective,
    [switch]$Orthographic,
    [switch]$Fallback,
    [switch]$Discovery,
    [switch]$Relationship,
    [ValidateRange(0, 3600)][int]$QuitAfterFrames = 0,
    [ValidateRange(1.0, 9.0)][double]$TimeScale = 1.0
)
$ErrorActionPreference = 'Stop'
if ($Spatial -and $Feature -notin @('combined', 'companion', 'handbook')) { throw '-Spatial requires -Feature combined, companion or handbook.' }
if ($Discovery -and $Feature -ne 'combined') { throw 'Use -Discovery with -Feature combined, or use -Feature discovery.' }
if ($Relationship -and $Feature -ne 'handbook') { throw '-Relationship requires -Feature handbook.' }
if (($Perspective -or $Orthographic -or $Fallback) -and -not $Spatial) { throw '-Perspective, -Orthographic and -Fallback require -Spatial.' }
if ($Perspective -and $Orthographic) { throw 'Choose either -Perspective or -Orthographic.' }
if ($Feature -eq 'player' -and (-not $IsWindows -or $AnnoyanceMeter)) {
    throw 'Player mode needs Windows and uses the ordinary controls.'
}
$root = Split-Path -Parent $PSScriptRoot
# The Windows console shim can fail when launching from a different volume.
# Use its sibling engine just as the standalone duel launcher does.
if ($IsWindows -and $Feature -eq 'player' -and $Godot -eq 'godot' -and !$PrintOnly) {
    $shim = (Get-Command godot).Source
    if ($shim -like '*.cmd') {
        $line = Get-Content -LiteralPath $shim | Select-String '^"([^"]+)_console.exe"' | Select-Object -First 1
        if ($line) {
            $engine = [Environment]::ExpandEnvironmentVariables($line.Matches[0].Groups[1].Value + '.exe')
            if (Test-Path -LiteralPath $engine -PathType Leaf) { $Godot = $engine }
        }
    }
}
$base = Join-Path $root "test-output/playtest/$Feature"
if ($Spatial -and $Feature -eq 'combined') { $base = Join-Path $root 'test-output/playtest/spatial' }
if ($Discovery) { $base = Join-Path $base 'discovery' }
$profileDir = Join-Path $base 'profile'
if ($ProfileName) { $profileDir = Join-Path $base "profile-$ProfileName" }
if ($Fresh -and (Test-Path -LiteralPath $profileDir)) {
    if ($ProfileName) { throw 'For a fresh named profile, choose a new -ProfileName. To resume, omit -Fresh.' }
    $profileDir = Join-Path $base ('profile-' + [guid]::NewGuid().ToString('N'))
}
New-Item -ItemType Directory -Force -Path $profileDir | Out-Null
$reports = Join-Path $root 'test-output'
if (-not (Test-Path -LiteralPath (Join-Path $reports '.gdignore'))) { New-Item -ItemType File -Path (Join-Path $reports '.gdignore') | Out-Null }
$profileDir = (Resolve-Path -LiteralPath $profileDir).Path
$size = if ($Orientation -eq 'landscape') { '1280x720' } else { '432x768' }
$arguments = @('--path', $root, '--resolution', $size)
if ($Feature -ne 'player' -and (Test-Path "$root/rivalry/app.tscn")) { $arguments += 'res://main.tscn' }
if ($QuitAfterFrames) { $arguments += @('--quit-after', "$QuitAfterFrames") }
if ($TimeScale -ne 1.0) { $arguments += @('--time-scale', $TimeScale.ToString([Globalization.CultureInfo]::InvariantCulture)) }
$playtestMode = $Feature
if ($Feature -in @('companion', 'handbook')) {
    $playtestMode = if ($Spatial) { 'combined' } else { 'discovery' }
}
if ($Feature -ne 'player') { $arguments += @('--', "--dtm-playtest=$playtestMode") }
if ($AnnoyanceMeter -or $Relationship -or $playtestMode -eq 'combined') { $arguments += '--dtm-annoyance-meter' }
if ($Spatial) { $arguments += '--dtm-spatial' }
if ($Orthographic) { $arguments += '--dtm-spatial-orthographic' }
if ($Fallback) { $arguments += '--dtm-spatial-fallback' }
if ($Discovery -or ($Feature -in @('companion', 'handbook') -and $Spatial)) { $arguments += '--dtm-discovery' }
if ($Feature -in @('companion', 'handbook')) { $arguments += '--dtm-companion' }
if ($Feature -eq 'handbook') { $arguments += '--dtm-handbook' }
if ($Relationship) { $arguments += '--dtm-relationship' }

Write-Host "Checkout: $root"
Write-Host "Isolated profile: $profileDir"
$saveName = if ($Feature -eq 'player') { 'rematch{0,1}.json' } else { 'save.json' }
Write-Host "Save file: $(Join-Path $profileDir "Godot/app_userdata/Don't Touch Me/$saveName")"
Write-Host "Command: $Godot --path `"$root`" $($arguments[2..($arguments.Length - 1)] -join ' ')"
if ($PrintOnly) { return }

foreach ($name in @('APPDATA', 'LOCALAPPDATA', 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME')) {
    [Environment]::SetEnvironmentVariable($name, $profileDir, 'Process')
}
$env:DTM_TEST_PROFILE = if ($Feature -eq 'player') { $null } else { $profileDir }
if ($Feature -eq 'player' -and !$env:DTM_RIVALRY_SFX) { $env:DTM_RIVALRY_SFX = Join-Path $root 'test-output/rivalry-sfx' }
if ($IsMacOS) { $env:HOME = $profileDir }
# The cache directory can survive a branch change or import-sidecar cleanup.
Write-Host 'Checking Godot resource importsâ€¦'
$importLog = & $Godot --headless --path $root --editor --import --quit 2>&1 | Out-String -Stream
if ($LASTEXITCODE -ne 0 -or $importLog -match '^\s*(SCRIPT ERROR|ERROR):') {
    $importLog | ForEach-Object { Write-Host $_ }
    throw 'Godot resource import failed. The playtest did not start.'
}
& $Godot @arguments | Out-Host
exit $LASTEXITCODE
