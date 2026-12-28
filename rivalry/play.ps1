param([switch]$Landscape,[switch]$Check,[switch]$Capture,[switch]$Fresh,[switch]$Mixed,[switch]$Flat,[switch]$Web,[switch]$Phone,[switch]$ThreeD,[switch]$Single,[switch]$Taunt,[switch]$Compare,[switch]$Feints,[switch]$Barricade,[switch]$Candidate)
$ErrorActionPreference = 'Stop'
if ($Candidate) {
    if ($Phone -or $Web -or $Check -or $Capture -or $Fresh -or $Mixed -or $Flat -or $Single -or $Taunt -or $Compare -or $Feints -or $Barricade) {
        throw 'Use -Candidate only for a private combined Windows debug package.'
    }
    $ThreeD = $true
}
if ($Barricade) {
    if ($Compare -or $Single -or $Taunt -or $Feints) { throw 'The barricade is a separate 3D practice session.' }
    $ThreeD = $Fresh = $true
}
if ($Feints) {
    if ($Compare -or $Single -or $Taunt -or $Check -or $Capture) { throw 'Use -Feints for interactive practice only.' }
    $ThreeD = $Fresh = $true
}
if ($Compare) {
    if ($Single -or $Taunt) { throw 'Run -Compare separately from -Single and -Taunt.' }
    $ThreeD = $true
}
if (($Web -or $Phone) -and ($Check -or $Capture -or $Mixed -or $Flat)) {
    throw 'The touch browser lab needs a fresh sword session without desktop test flags.'
}
if ($ThreeD -and ($Flat -or $Mixed)) { throw 'The 3D exchange uses its own actor and sword.' }
if ($Single -and !$ThreeD) { throw 'Use -ThreeD -Single for the original exchange.' }
if ($Taunt -and (!$ThreeD -or $Single -or $Phone -or $Web)) { throw 'The optional taunt trial uses the desktop 3D match.' }
$lab = if ($Barricade) {'rivalry-fort'} elseif ($Feints) {'rivalry-feints'} elseif ($Compare) {'rivalry-compare'} elseif ($ThreeD -and !$Single) {'rivalry-match'} elseif ($ThreeD) {'rivalry-3d'} else {'rivalry'}
$stage = Join-Path $PSScriptRoot "../test-output/$lab-$(if ($Web -or $Phone) {'browser-source'} else {'b'})"
if ($Candidate) {
    $private = Join-Path $PSScriptRoot '../test-output/rivalry-private'
    $stage = Join-Path $private ("stage-"+[guid]::NewGuid().ToString('N'))
}
New-Item -ItemType Directory -Force $stage | Out-Null
# Share the real animation sources and their preload dependencies, without
# Alpha's project settings, save autoloads or private audio.
$sources = if ($ThreeD) {'assets/blob'} else {'scripts','assets/ui','assets/blob','scenes/blob'}
foreach ($folder in $sources) {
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
Copy-Item "$PSScriptRoot/sword.gd" "$stage/rivalry"
if ($ThreeD) {
    New-Item -ItemType Directory -Force "$stage/three" | Out-Null
    Copy-Item "$PSScriptRoot/three/*.gd","$PSScriptRoot/three/*.tscn" "$stage/three"
    Copy-Item "$PSScriptRoot/three/experiment.cfg" "$stage/project.godot"
    if ($Compare) {
        (Get-Content "$stage/project.godot").Replace('exchange.tscn','compare.tscn').Replace('Sword study','Sword study - A B C') |
            Set-Content "$stage/project.godot"
    } elseif ($Barricade) {
        (Get-Content "$stage/project.godot").Replace('exchange.tscn','fort.tscn').Replace('Sword study','Build 4 - Return practice') |
            Set-Content "$stage/project.godot"
    } elseif (!$Single) {
        (Get-Content "$stage/project.godot").Replace('exchange.tscn','duel.tscn').Replace('Sword study','Sword duel - Rematch') |
            Set-Content "$stage/project.godot"
        if ($Fresh) { Add-Content "$stage/project.godot" "`n[rivalry]`nfresh=true" }
        if ($Feints) { Add-Content "$stage/project.godot" "feints=true" }
    }
} else {
    Copy-Item "$PSScriptRoot/rival.gd" "$stage/rivalry"
    Copy-Item "$PSScriptRoot/room.gd","$PSScriptRoot/room.tscn" $stage
    Copy-Item "$PSScriptRoot/experiment.cfg" "$stage/project.godot"
}
if ($Check -or $Capture) {
    Copy-Item -LiteralPath "$PSScriptRoot/../tests/audio_test_cleanup.gd" -Destination $stage
}
Copy-Item "$PSScriptRoot/../audio/candidate_sfx/character/*.wav" $stage
Copy-Item "$PSScriptRoot/../audio/candidate_sfx/user/*.wav" $stage
# Reuse the approved policy link without loading the companion HUD or save autoloads.
if ($ThreeD -and !$Single -and !$Compare) {
    $match = Select-String -LiteralPath "$PSScriptRoot/../scripts/privacy_policy_button.gd" -Pattern '^const POLICY_URL := "(https://[^"]+)"'
    if (!$match) { throw 'Missing privacy link.' }
    $settings = Get-Content "$stage/project.godot" -Raw
    if (!$settings.Contains('[rivalry]')) { Add-Content "$stage/project.godot" "`n[rivalry]" }
    Add-Content "$stage/project.godot" ('privacy="'+$match.Matches[0].Groups[1].Value+'"')
}
$engine = (Get-Command godot).Source
if ($engine.EndsWith('.cmd')) {
    $line = Get-Content $engine | Select-String '^"([^"]+)_console.exe"' | Select-Object -First 1
    if ($line) { $engine = [Environment]::ExpandEnvironmentVariables($line.Matches[0].Groups[1].Value + '.exe') }
}
$size = if ($Landscape) {'900x504'} else {'450x756'}
if ($Candidate) {
    . "$PSScriptRoot/private_candidate.ps1"
    New-DuelCandidate -Stage $stage -OutputRoot $private -Engine $engine -Size $size
    exit 0
}
& $engine --headless --path $stage --import | Out-Null
if ($LASTEXITCODE) { exit $LASTEXITCODE }
if ($Web -or $Phone) {
    # Export only the standalone lab. Never run a web server in the project or staging directory.
    $output = Join-Path $PSScriptRoot "../test-output/$lab-web"
    New-Item -ItemType Directory -Force -Path $output | Out-Null
    $output = (Resolve-Path -LiteralPath $output).Path
    Copy-Item -LiteralPath "$PSScriptRoot/web.cfg" -Destination "$stage/export_presets.cfg"
    & $engine --headless --path $stage --export-debug Rivalry "$output/index.html" | Out-Host
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
    if (!$Phone) { Write-Host "Local Web playtest in $output"; exit 0 }
    # Explicit, foreground-only phone playtest on one trusted private interface.
    $addresses = @(Get-NetConnectionProfile -NetworkCategory Private | ForEach-Object {
        Get-NetIPAddress -InterfaceIndex $_.InterfaceIndex -AddressFamily IPv4 -AddressState Preferred
    } | Where-Object { $_.IPAddress -match '^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)' })
    if ($addresses.Count -ne 1) { throw 'Phone mode requires one active private LAN address.' }
    $ip = $addresses[0].IPAddress
    if (Get-ChildItem -LiteralPath $output -Force | Where-Object {
        $_.PSIsContainer -or $_.LinkType -or $_.Name -notmatch '^index(\.[a-z0-9_-]+)*\.(html|png|js|pck|wasm)$'
    }) { throw 'Unexpected file in the temporary Web output. Serving cancelled.' }
    Write-Host "Open http://${ip}:8019/ on the same trusted Wi-Fi. Press Ctrl+C to stop sharing the playtest."
    python -m http.server 8019 --bind $ip --directory $output
    exit $LASTEXITCODE
}
# Never copy optional private takes inside a Godot project or the browser export.
$env:DTM_RIVALRY_SFX = ''
if ($ThreeD -and !$Single -and !$Compare) {
    $cache = Join-Path $PSScriptRoot '../test-output/rivalry-sfx'
    if (Test-Path -LiteralPath "$cache/takes.json" -PathType Leaf) {
        $env:DTM_RIVALRY_SFX = (Resolve-Path -LiteralPath $cache).Path
    }
}
$options = @('--path', $stage, '--resolution', $size)
if ($Check) { $options += '--headless' }
if ($Check -or $Capture) { $options += @('--','--verify') }
elseif ($Fresh) { $options += @('--','--fresh') }
if ($Taunt) {
    if ($options -notcontains '--') { $options += '--' }
    $options += '--taunt'
}
if ($Mixed) {
    if ($options -notcontains '--') { $options += '--' }
    $options += '--mixed'
}
if ($Flat) {
    if ($options -notcontains '--') { $options += '--' }
    $options += '--flat'
}
if ($Check -or $Capture) {
    & $engine @options 2>&1 | Tee-Object -Variable labOutput | Out-Host
    if ($LASTEXITCODE -or $labOutput -match 'SCRIPT ERROR|ERROR:|WARNING:.*leak') { exit 1 }
    Write-Host 'PASS: playtest verification'
} else {
    & $engine @options | Out-Host
}
exit $LASTEXITCODE
