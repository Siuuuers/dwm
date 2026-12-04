$ErrorActionPreference='Stop'
$dir=Join-Path $env:GITHUB_WORKSPACE 'tools/minesweeper/first-reveal-bench'
& $env:GODOT_CONSOLE_PATH --headless --path $env:GITHUB_WORKSPACE --import
if($LASTEXITCODE){throw 'Import failed'}
git restore -- project.godot
if($LASTEXITCODE){throw 'Could not restore project settings'}
$order=@('base-1','pair-1','full-1','rng-1','pair-2','rng-2','base-2','full-2','rng-3','full-3','pair-3','base-3','full-4','base-4','rng-4','pair-4')
foreach($case in $order){
    $v,$pair=$case.Split('-')
    $mode='action'
    foreach($tier in @('expert')){
    $spec="$mode-$tier-$case"
    Copy-Item "$dir/$v-state.txt" scripts/domain/minesweeper/DesktopBoardState.gd -Force
    Copy-Item "$dir/$v-cell.txt" scripts/ui/minesweeper/MinesweeperCell.gd -Force
    Copy-Item "$dir/$v-rng.txt" scripts/domain/minesweeper/DeterministicRng32.gd -Force
    Copy-Item "$dir/$v-panel.txt" scripts/ui/minesweeper/MinesweeperPanel.gd -Force
    $player=Join-Path $env:RUNNER_TEMP "player-$spec"
    $data="$player/appdata/Godot/app_userdata/DWM"
    New-Item -ItemType Directory -Force $data,"$player/local"|Out-Null
    Copy-Item "$dir/fixture/*" $data -Recurse
    $before=(Get-FileHash "$data/saves/slot_2.json").Hash
    $log="$player/run.log"
    $start=[Diagnostics.ProcessStartInfo]::new()
    $start.FileName=$env:GODOT_CONSOLE_PATH
    $start.WorkingDirectory=$env:GITHUB_WORKSPACE
    $start.UseShellExecute=$false
    foreach($arg in '--path',$env:GITHUB_WORKSPACE,'--script',"$dir/$mode.gd",'--windowed','--rendering-method','gl_compatibility','--audio-driver','Dummy','--log-file',$log){$start.ArgumentList.Add($arg)}
    $start.Environment['APPDATA']="$player/appdata"
    $start.Environment['LOCALAPPDATA']="$player/local"
    $start.Environment['HISTORY_DAY']='7'
    $start.Environment['BOARD_TIER']=$tier
    Write-Output "START_REVEAL $spec"
    $proc=[Diagnostics.Process]::Start($start)
    try{
        if(-not $proc.WaitForExit(90000)){ $proc.Kill($true);throw "Timeout $spec" }
        $lines=Get-Content $log
        if(@($lines -match '^FLAG ').Count -ne 8 -or @($lines -match '^TIER ').Count -ne 1 -or $proc.ExitCode -ne 0 -or @($lines -match '^FIRST_DRAW ').Count -ne 1 -or @($lines -match '^RETURNED line.Day1.011').Count -ne 1){$lines|Select-Object -Last 16;throw "Missing checks $spec"}
        if($before -ne (Get-FileHash "$data/saves/slot_2.json").Hash){throw 'Original manual save changed'}
        Write-Output "VERIFIED_REVEAL $spec"
    }finally{$proc.Dispose()}
}
}
