# Local, unsigned review package only. No release scripts, production saves or uploads.
function New-DuelCandidate {
    param([string]$Stage,[string]$OutputRoot,[string]$Engine,[string]$Size)
    $cache = Join-Path $PSScriptRoot '../test-output/rivalry-sfx'
    $receipt = Get-Content -LiteralPath "$cache/takes.json" -Raw | ConvertFrom-Json -AsHashtable
    if ($receipt.Count -ne 21) { throw 'Expected the approved 21 action bank. Run stage_sfx.py first.' }
    $pack = Join-Path $Stage 'duel_audio'
    New-Item -ItemType Directory -Path $pack | Out-Null
    $actions = Get-Content "$Stage/three/duel_sound.gd" -Raw
    $total = 0
    foreach ($key in $receipt.Keys) {
        if ($key -notmatch '^[a-z]+$' -or !$actions.Contains('"'+$key+'":') -or $receipt[$key].Count -notin 1..9) {
            throw 'Unexpected private audio entry.'
        }
        for ($i=0; $i -lt $receipt[$key].Count; $i++) {
            $source = Join-Path $cache "$key-$i.wav"
            $dest = Join-Path $pack "$key-$i.wav"
            Copy-Item -LiteralPath $source -Destination $dest
            if ((Get-FileHash -LiteralPath $dest).Hash -ne $receipt[$key][$i]) { throw "Bad take for $key" }
            $total++
        }
    }
    $settings = Get-Content "$Stage/project.godot" -Raw
    $settings = $settings.Replace('DTM · Sword duel - Rematch','DTM Rivalry Candidate')
    $settings = $settings.Replace('[application]',"[application]`nconfig/version=`"0.2.0-dev6`"")
    if (!$settings.Contains('DTM Rivalry Candidate') -or !$settings.Contains('run/main_scene="res://three/duel.tscn"')) {
        throw 'Expected the isolated duel entry and profile.'
    }
    $w,$h = $Size.Split('x')
    $settings = $settings.Replace('viewport_width=450',"viewport_width=$w").Replace('viewport_height=756',"viewport_height=$h")
    $settings += "`ncandidate=true`n"
    Set-Content "$Stage/project.godot" $settings -Encoding utf8NoBOM
    # Take the Windows target from the existing presets, with an isolated resource set.
    $source = Get-Content "$PSScriptRoot/../export_presets.cfg" -Raw
    $preset = [regex]::Match($source,'(?ms)^\[preset\.(\d+)\]\s+name="Windows"\s+platform="Windows Desktop".*?(?=^\[preset\.\d+\]|\z)')
    if (!$preset.Success -or !$preset.Value.Contains('codesign/enable=false')) { throw 'Unsigned Windows preset missing.' }
    $config = $preset.Value.Replace('[preset.'+$preset.Groups[1].Value,'[preset.0')
    $config = $config -replace '(?m)^include_filter=.*$', 'include_filter="THIRD_PARTY_NOTICES.txt"'
    $config = $config -replace '(?m)^exclude_filter=.*$', 'exclude_filter="three/check*.gd,three/compare.*,three/fort.gd,three/fort.tscn"'
    $config = $config -replace '(?m)^export_path=.*$', 'export_path=""'
    $config = $config.Replace('application/modify_resources=true','application/modify_resources=false')
    $config = $config.Replace('1.0.0.0','0.2.0.0')
    Set-Content "$Stage/export_presets.cfg" $config -Encoding utf8NoBOM
    Copy-Item -LiteralPath "$PSScriptRoot/../THIRD_PARTY_NOTICES.txt","$PSScriptRoot/../icon.svg" -Destination $Stage
    Add-Content "$Stage/THIRD_PARTY_NOTICES.txt" 'Rivalry action sounds from Cozy SFX by Spaceyyy. Licensed for use in the game. No standalone redistribution.'
    $env:DTM_RIVALRY_SFX = ''
    $output = Join-Path $OutputRoot ('review-'+[guid]::NewGuid().ToString('N').Substring(0,9))
    New-Item -ItemType Directory -Path $output | Out-Null
    $exe = Join-Path $output 'DontTouchMe-Build6.exe'
    & $Engine --headless --path $Stage --import --log-file "$output/import.log" | Out-Null
    if ($LASTEXITCODE -or (Select-String 'ERROR:' "$output/import.log")) { throw 'Candidate import failed.' }
    & $Engine --headless --path $Stage --export-debug Windows $exe --log-file "$output/export.log" | Out-Null
    if ($LASTEXITCODE -or (Select-String 'ERROR:' "$output/export.log")) { throw 'Candidate export failed.' }
    Write-Host "Private Windows candidate with $total verified takes at $exe"
    Write-Host (Get-FileHash -LiteralPath $exe).Hash
}
