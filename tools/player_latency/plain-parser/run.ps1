$ErrorActionPreference = 'Stop'
$game = (Resolve-Path $env:GITHUB_WORKSPACE).Path.Replace('\','/')
$dir = "$game/tools/player_latency/plain-parser"
& $env:GODOT_CONSOLE_PATH --headless --path $game --import
if ($LASTEXITCODE) { throw 'Import failed' }
git restore -- project.godot
if ($LASTEXITCODE) { throw 'Restore failed' }
foreach ($trial in 'four-1','three-1','base-1','base-2','three-2','four-2','four-3','base-3','three-3','base-4','four-4','three-4','three-5','base-5','four-5','three-6','four-6','base-6') {
    $variant = $trial.Split('-')[0]
    foreach ($line in Get-Content "$dir/paths.txt") {
        $key, $path = $line.Split(' ')
        Copy-Item "$dir/$key-$variant.txt" "$game/$path" -Force
    }
    $env:APPDATA = "$env:RUNNER_TEMP/$trial/roaming"
    $env:LOCALAPPDATA = "$env:RUNNER_TEMP/$trial/local"
    New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
    Write-Output "START_TRIAL $trial"
    & $env:GODOT_CONSOLE_PATH --rendering-method gl_compatibility --audio-driver Dummy --path $game -s "$dir/save.gd" | Tee-Object -FilePath "$env:RUNNER_TEMP/$trial/log.txt"
    if ($LASTEXITCODE) { throw "Failed $trial" }
    $lines = Get-Content "$env:RUNNER_TEMP/$trial/log.txt"
    if (@($lines -match '^OUTCOME ').Count -ne 1) { throw "Missing output $trial" }
    Write-Output "VERIFIED_TRIAL $trial"
}
