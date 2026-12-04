$ErrorActionPreference='Stop'
$dir=Join-Path $env:GITHUB_WORKSPACE 'tools/minesweeper/first-reveal-bench'
& $env:GODOT_CONSOLE_PATH --headless --path $env:GITHUB_WORKSPACE --import
if($LASTEXITCODE){throw 'Import failed'}
git restore -- project.godot
if($LASTEXITCODE){throw 'Could not restore project settings'}
$order=@('base-1','rng-1','cells-1','combined-1','combined-2','cells-2','rng-2','base-2','cells-3','base-3','combined-3','rng-3','rng-4','combined-4','base-4','cells-4')
foreach($case in $order){
  $v,$pair=$case.Split('-')
  $modes=if([int]$pair -le 2){@('action','profile')}else{@('action')}
  foreach($mode in $modes){
    $spec="$mode-$case"
    $source=if($v -in @('rng','combined')){'trial-rng.txt'}else{'base-rng.txt'}
    $cell=if($v -in @('cells','combined')){'trial-cell.txt'}else{'base-cell.txt'}
    Copy-Item "$dir/$source" scripts/domain/minesweeper/DeterministicRng32.gd -Force
    Copy-Item "$dir/$cell" scripts/ui/minesweeper/MinesweeperCell.gd -Force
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
    Write-Output "START_REVEAL $spec"
    $proc=[Diagnostics.Process]::Start($start)
    try{
        if(-not $proc.WaitForExit(90000)){ $proc.Kill($true);throw "Timeout $spec" }
        $lines=Get-Content $log
        if($proc.ExitCode -ne 0 -or @($lines -match '^FIRST_DRAW ').Count -ne 1 -or @($lines -match '^RETURNED line.Day1.011').Count -ne 1){$lines|Select-Object -Last 16;throw "Missing checks $spec"}
        if($before -ne (Get-FileHash "$data/saves/slot_2.json").Hash){throw 'Original manual save changed'}
        Write-Output "VERIFIED_REVEAL $spec"
    }finally{$proc.Dispose()}
}
}
