$ErrorActionPreference='Stop'
$dir=Join-Path $env:GITHUB_WORKSPACE 'tools/minesweeper/first-reveal-bench'
& $env:GODOT_CONSOLE_PATH --headless --path $env:GITHUB_WORKSPACE --import
if($LASTEXITCODE){throw 'Import failed'}
git restore -- project.godot
if($LASTEXITCODE){throw 'Could not restore project settings'}
$order=@('base-1','trial-1','trial-2','base-2','base-3','trial-3','trial-4','base-4')
foreach($spec in $order){
    $v,$pair=$spec.Split('-')
    Copy-Item "$dir/$v-port.txt" scripts/application/minesweeper/MinesweeperPresentationPort.gd -Force
    $env:APPDATA=Join-Path $env:RUNNER_TEMP "storage-$spec"
    $env:LOCALAPPDATA=Join-Path $env:RUNNER_TEMP "local-$spec"
    New-Item -Type Directory -Force $env:APPDATA,$env:LOCALAPPDATA|Out-Null
    $log=Join-Path $env:RUNNER_TEMP "$spec.log"
    Write-Output "START_ADOPT $spec"
    & $env:GODOT_CONSOLE_PATH --headless --path $env:GITHUB_WORKSPACE --script "$dir/adopt.gd" --log-file $log
    if($LASTEXITCODE){throw "Nonzero exit $spec"}
    $lines=Get-Content $log
    if(@($lines -match '^ADOPT ').Count -ne 3 -or @($lines -match 'SCRIPT ERROR|^ERROR:').Count){throw "Benchmark verification failed $spec"}
    Write-Output "VERIFIED_ADOPT $spec"
}
