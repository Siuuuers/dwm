$ErrorActionPreference = 'Stop'
$game = (Resolve-Path $env:GITHUB_WORKSPACE).Path.Replace('\','/')
$dir = "$game/tools/player_latency/plain-parser"
& $env:GODOT_CONSOLE_PATH --headless --path $game --import
if ($LASTEXITCODE) { throw 'Import failed' }
git restore -- project.godot
if ($LASTEXITCODE) { throw 'Restore failed' }
foreach ($trial in 'group-1','base-1','base-2','group-2','group-3','base-3','group-4','base-4','base-5','group-5','base-6','group-6') {
    $variant = $trial.Split('-')[0]
    foreach ($line in Get-Content "$dir/paths.txt") {
        $key, $path = $line.Split(' ')
        if ($key -eq 'participants' -and $variant -eq 'base') {
            if (Test-Path "$game/$path") { Remove-Item "$game/$path" }
            continue
        }
        Copy-Item "$dir/$key-$variant.txt" "$game/$path" -Force
    }
    $env:APPDATA = "$env:RUNNER_TEMP/$trial/roaming"
    $env:LOCALAPPDATA = "$env:RUNNER_TEMP/$trial/local"
    New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
    $env:HISTORY_DAY = '7'
    $data = "$env:APPDATA/Godot/app_userdata/DWM"
    New-Item -ItemType Directory -Force $data | Out-Null
    Copy-Item -Recurse "$game/tests/manual/issuer-title-profile/*" $data
    $before = (Get-FileHash "$data/saves/slot_1.json").Hash
    Write-Output "START_TRIAL $trial"
    & $env:GODOT_CONSOLE_PATH --rendering-method gl_compatibility --audio-driver Dummy --path $game -s "$dir/save.gd" | Tee-Object -FilePath "$env:RUNNER_TEMP/$trial/log.txt"
    if ($LASTEXITCODE) { throw "Failed $trial" }
    $lines = Get-Content "$env:RUNNER_TEMP/$trial/log.txt"
    if (@($lines -match '^OUTCOME ').Count -ne 1) { throw "Missing output $trial" }
    if ((Get-FileHash "$data/saves/slot_1.json").Hash -ne $before) { throw 'Manual save changed' }
    Write-Output 'Verified original manual slot bytes'
    Write-Output "VERIFIED_TRIAL $trial"
}
