$ErrorActionPreference = 'Stop'
$game = (Resolve-Path $env:GITHUB_WORKSPACE).Path.Replace('\','/')
$dir = "$game/tools/player_latency/fresh-choice"
& $env:GODOT_CONSOLE_PATH --headless --path $game --import
if ($LASTEXITCODE) { throw 'Import failed' }
git restore -- project.godot
if ($LASTEXITCODE) { throw 'Restore of imported settings failed' }
foreach ($trial in 'trace-pass-1','trace-yes-1','base-pass-1','draft-pass-1','draft-yes-1','base-yes-1','draft-pass-2','base-pass-2','base-yes-2','draft-yes-2') {
    $variant, $choice, $pair = $trial.Split('-')
    $parser = if ($variant -eq 'trace') {'trace'} else {'base'}
    $ledger = if ($variant -eq 'draft') {'draft'} else {'base'}
    Copy-Item "$dir/$parser-parser.txt" "$game/scripts/narrative/DialogicRuntimeAdapter.gd" -Force
    Copy-Item "$dir/$ledger-ledger.txt" "$game/scripts/profile/CaptionWitnessLedger.gd" -Force
    $env:HISTORY_DAY = '1'
    $env:STORY_CHOICE = $choice
    $env:APPDATA = "$env:RUNNER_TEMP/$trial/roaming"
    $env:LOCALAPPDATA = "$env:RUNNER_TEMP/$trial/local"
    New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
    Write-Output "START_TRIAL $trial"
    & $env:GODOT_CONSOLE_PATH --rendering-method gl_compatibility --audio-driver Dummy --path $game -s "$dir/save.gd" | Tee-Object -FilePath "$env:RUNNER_TEMP/$trial/log.txt"
    if ($LASTEXITCODE) { throw "Route failed for $trial" }
    $lines = Get-Content "$env:RUNNER_TEMP/$trial/log.txt"
    if (@($lines -match '^ADVANCE ').Count -ne 30 -or -not ($lines -contains "RESOLVED $choice")) { throw "Incomplete route for $trial" }
    Write-Output "VERIFIED_TRIAL $trial"
}
