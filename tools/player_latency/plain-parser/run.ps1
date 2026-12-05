$ErrorActionPreference = 'Stop'
$game = (Resolve-Path $env:GITHUB_WORKSPACE).Path.Replace('\','/')
$dir = "$game/tools/player_latency/plain-parser"
& $env:GODOT_CONSOLE_PATH --headless --path $game --import
if ($LASTEXITCODE) { throw 'Import failed' }
git restore -- project.godot
if ($LASTEXITCODE) { throw 'Restore failed' }
foreach ($trial in 'group-1','base-1','base-2','group-2','group-3','base-3','group-4','base-4','base-5','group-5','base-6','group-6','group-7','base-7','base-8','group-8','base-9','group-9','group-10','base-10','base-11','group-11','group-12','base-12') {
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
    Write-Output "START_TRIAL $trial"
    & $env:GODOT_CONSOLE_PATH --rendering-method gl_compatibility --audio-driver Dummy --path $game -s "$dir/save.gd" | Tee-Object -FilePath "$env:RUNNER_TEMP/$trial/log.txt"
    if ($LASTEXITCODE) { throw "Failed $trial" }
    $lines = Get-Content "$env:RUNNER_TEMP/$trial/log.txt"
    if (@($lines -match '^OUTCOME ').Count -ne 1) { throw "Missing output $trial" }
    Write-Output "VERIFIED_TRIAL $trial"
}
