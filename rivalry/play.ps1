param([switch]$Landscape,[switch]$Check,[switch]$Capture)
$ErrorActionPreference = 'Stop'
$stage = Join-Path $PSScriptRoot '../test-output/rivalry'
New-Item -ItemType Directory -Force $stage | Out-Null
Copy-Item "$PSScriptRoot/*.gd" $stage
Copy-Item "$PSScriptRoot/room.tscn" $stage
Copy-Item "$PSScriptRoot/experiment.cfg" "$stage/project.godot"
Copy-Item "$PSScriptRoot/../audio/candidate_sfx/character/*.wav" $stage
Copy-Item "$PSScriptRoot/../audio/candidate_sfx/user/*.wav" $stage
$engine = (Get-Command godot).Source
if ($engine.EndsWith('.cmd')) {
    $line = Get-Content $engine | Select-String '^"([^"]+)_console.exe"' | Select-Object -First 1
    if ($line) { $engine = [Environment]::ExpandEnvironmentVariables($line.Matches[0].Groups[1].Value + '.exe') }
}
$size = if ($Landscape) {'900x504'} else {'450x756'}
$options = @('--path', $stage, '--resolution', $size)
if ($Check) { $options += '--headless' }
if ($Check -or $Capture) { $options += @('--','--verify') }
& $engine @options | Out-Host
exit $LASTEXITCODE
