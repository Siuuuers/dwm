$ErrorActionPreference='Stop'
$work=Join-Path $env:RUNNER_TEMP 'cells'
$engine=$env:GODOT_CONSOLE_PATH
New-Item -ItemType Directory -Force $work | Out-Null
$revs=@{original='86604a57';parent='9918c017';fast='682f0de0'}
foreach($v in $revs.Keys){
    $src="$work/$v"
    git worktree add --detach $src $revs[$v]
    if($LASTEXITCODE){throw 'checkout failed'}
    & $engine --headless --path $src --import *> "$work/import-$v.log"
    if($LASTEXITCODE){throw 'import failed'}
    git -C $src restore -- project.godot
}
foreach($mode in 'ordinary','cpu'){
    $order='1-original 2-parent 3-fast 4-fast 5-parent 6-original 7-parent 8-original 9-fast 10-fast 11-original 12-parent'
    $driver=(Resolve-Path tools/cell_draw.gd).Path
    if($mode -eq 'cpu'){
        $driver=(Resolve-Path tools/cell_profile.gd).Path
        $patch=(Resolve-Path tools/profile-code.py).Path
        foreach($v in 'fast','parent'){
            Push-Location "$work/$v"
            python $patch
            if($LASTEXITCODE){throw 'instrumentation failed'}
            Pop-Location
        }
        $order='cpu1-parent cpu2-fast cpu3-fast cpu4-parent cpu5-fast cpu6-parent cpu7-parent cpu8-fast'
    }
    foreach($trial in ($order -split ' ')){
        $v=($trial -split '-')[1]
        $env:APPDATA="$work/$trial/data"
        $env:LOCALAPPDATA="$work/$trial/local"
        New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
        $env:DWM_PANEL_TIMING_PATH="$work/$trial/timing.json"
        $p=Start-Process -FilePath $engine -ArgumentList @('--path',"$work/$v",'--rendering-method','gl_compatibility','--resolution','1280x720','--audio-driver','Dummy','--script',$driver,'--log-file',"$work/$trial/godot.log",'--','--phase2r-bootstrap-mode=test_manual') -PassThru
        if(-not $p.WaitForExit(60000)){$p.Kill();throw "Timeout $trial"}
        if($p.ExitCode -ne 0 -or -not (Test-Path $env:DWM_PANEL_TIMING_PATH)){Get-Content "$work/$trial/godot.log" -Tail 40;throw "Failure $trial $($p.ExitCode)"}
        $value=Get-Content $env:DWM_PANEL_TIMING_PATH -Raw | ConvertFrom-Json
        Write-Output ('DRAW_TRIAL ' + (@{trial=$trial;result=$value} | ConvertTo-Json -Depth 5 -Compress))
    }
}
