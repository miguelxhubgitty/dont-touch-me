param([switch]$Landscape,[switch]$Check,[switch]$Capture,[switch]$Fresh,[switch]$Mixed)
$ErrorActionPreference = 'Stop'
$stage = Join-Path $PSScriptRoot '../test-output/rivalry'
New-Item -ItemType Directory -Force $stage | Out-Null
# Share the real animation sources and their preload dependencies, without
# Alpha's project settings, save autoloads or private audio.
foreach ($folder in 'scripts','assets/ui','assets/blob','scenes/blob') {
    $source = (Resolve-Path "$PSScriptRoot/../$folder").Path
    Get-ChildItem $source -Recurse -File -Include *.gd,*.tscn,*.png,*.svg | ForEach-Object {
        $dest = Join-Path "$stage/$folder" ([IO.Path]::GetRelativePath($source,$_.FullName))
        if (!(Test-Path $dest) -or (Get-Item $dest).LastWriteTimeUtc -ne $_.LastWriteTimeUtc) {
            New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
            Copy-Item $_.FullName $dest
        }
    }
}
New-Item -ItemType Directory -Force "$stage/audio" | Out-Null
'{"events":{}}' | Set-Content "$stage/audio/blob_events.json"
New-Item -ItemType Directory -Force "$stage/rivalry" | Out-Null
Copy-Item "$PSScriptRoot/rival.gd" "$stage/rivalry"
Copy-Item "$PSScriptRoot/room.gd" $stage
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
& $engine --headless --path $stage --import | Out-Null
if ($LASTEXITCODE) { exit $LASTEXITCODE }
$options = @('--path', $stage, '--resolution', $size)
if ($Check) { $options += '--headless' }
if ($Check -or $Capture) { $options += @('--','--verify') }
elseif ($Fresh) { $options += @('--','--fresh') }
if ($Mixed) {
    if ($options -notcontains '--') { $options += '--' }
    $options += '--mixed'
}
& $engine @options | Out-Host
exit $LASTEXITCODE
