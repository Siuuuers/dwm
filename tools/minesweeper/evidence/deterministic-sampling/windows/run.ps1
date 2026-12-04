$ErrorActionPreference='Stop'
$dir=Join-Path $env:GITHUB_WORKSPACE 'tools/minesweeper/sampling-bench'
& $env:GODOT_CONSOLE_PATH --headless --import --path $env:GITHUB_WORKSPACE
if ($LASTEXITCODE) {throw 'Import failed'}
git restore -- project.godot
if ($LASTEXITCODE) {throw 'Project settings restore failed'}
foreach($spec in @('base-1','standalone-1','parent-1','stacked-1','stacked-2','parent-2','standalone-2','base-2','parent-3','stacked-3','base-3','standalone-3')){
    $v=$spec.Split('-')[0]
    $rng=if($v -in @('standalone','stacked')){'trial-rng'}else{'base-rng'}
    $verifier=if($v -in @('parent','stacked')){'parent-verifier'}else{'base-verifier'}
    Copy-Item "$dir/$rng.txt" scripts/domain/minesweeper/DeterministicRng32.gd -Force
    Copy-Item "$dir/$verifier.txt" scripts/domain/minesweeper/MinesweeperNoGuessVerifier.gd -Force
    foreach($probe in @('sampling','actions','public')){
        $log=Join-Path $env:RUNNER_TEMP "$spec-$probe.log"
        $env:APPDATA=Join-Path $env:RUNNER_TEMP "profile-$spec"
        New-Item -ItemType Directory -Force $env:APPDATA|Out-Null
        Write-Output "START_SAMPLE $spec $probe"
        & $env:GODOT_CONSOLE_PATH --headless --audio-driver Dummy --path $env:GITHUB_WORKSPACE --log-file $log --script "$dir/$probe.gd"
        if($LASTEXITCODE){throw "Probe failed: $spec $probe"}
        $lines=Get-Content $log
        $required=if($probe -eq 'sampling'){5}else{6}
        if(@($lines -match '^(RNG|PUBLIC_TIME) ').Count -ne $required){throw "Missing observations: $spec $probe"}
    }
}
