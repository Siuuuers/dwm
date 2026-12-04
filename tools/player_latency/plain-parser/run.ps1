$ErrorActionPreference = 'Stop'
$game = (Resolve-Path $env:GITHUB_WORKSPACE).Path.Replace('\','/')
$dir = "$game/tools/player_latency/plain-parser"
& $env:GODOT_CONSOLE_PATH --headless --path $game --import
if ($LASTEXITCODE) { throw 'Import failed' }
git restore -- project.godot
if ($LASTEXITCODE) { throw 'Restore of imported settings failed' }
foreach ($trial in 'base-1','draft-1','draft-2','base-2','base-3','draft-3','draft-4','base-4','base-5','draft-5','draft-6','base-6') {
    $variant = $trial.Split('-')[0]
    Copy-Item "$dir/$variant.txt" "$game/addons/dialogic/Modules/Text/event_text.gd" -Force
    $env:HISTORY_DAY = '1'
    $env:STORY_CHOICE = 'pass'
    foreach ($type in 'micro','render') {
        $env:APPDATA = "$env:RUNNER_TEMP/$trial-$type/roaming"
        $env:LOCALAPPDATA = "$env:RUNNER_TEMP/$trial-$type/local"
        New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
        if ($type -eq 'micro') {
            $env:DWM_TEST_ROOT = "$game/.godot/phase2r_tests/parser-$trial"
            New-Item -ItemType Directory -Force $env:DWM_TEST_ROOT | Out-Null
        } else {
            Remove-Item Env:DWM_TEST_ROOT -ErrorAction SilentlyContinue
        }
        $file = if ($type -eq 'micro') {'probe.gd'} else {'save.gd'}
        Write-Output "START_TRIAL $type/$trial"
        & $env:GODOT_CONSOLE_PATH --rendering-method gl_compatibility --audio-driver Dummy --path $game -s "$dir/$file" | Tee-Object -FilePath "$env:RUNNER_TEMP/$trial-$type/log.txt"
        if ($LASTEXITCODE) { throw "Failed $type/$trial" }
        $lines = Get-Content "$env:RUNNER_TEMP/$trial-$type/log.txt"
        if ($type -eq 'micro' -and @($lines -match '^US ').Count -ne 7) { throw "Incomplete parse $trial" }
        if ($type -eq 'render' -and @($lines -match '^CAPTION ').Count -ne 1) { throw "Incomplete route $trial" }
        Write-Output "VERIFIED_TRIAL $type/$trial"
    }
}
