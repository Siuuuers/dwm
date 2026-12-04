$ErrorActionPreference='Stop'
$work=Join-Path $env:RUNNER_TEMP 'single-flag'
$engine=$env:GODOT_CONSOLE_PATH
$extra=Get-Content tools/live_bench.gd -Raw
New-Item -ItemType Directory -Force $work | Out-Null
$revs=@{base='86604a57';parent='f7e295de';candidate='5a5b1bedfc2728a649b64543bf1b627a58086fda';trace='f7e295de'}
foreach($v in $revs.Keys){
    $src="$work/$v"
    git worktree add --detach $src $revs[$v]
    if($LASTEXITCODE){throw 'checkout failed'}
    & $engine --headless --path $src --import *> "$work/import-$v.log"
    if($LASTEXITCODE){throw 'import failed'}
    git -C $src restore -- project.godot
    Set-Content "$src/tests/integration/test_live_bench.gd" $extra -Encoding utf8NoBOM
    $bootstrapPath = Join-Path $src 'autoload/ApplicationBootstrap.gd'
    $bootstrap = Get-Content $bootstrapPath -Raw
    $explicit = 'var explicit := _explicit_requested_mode()'
    if (-not $bootstrap.Contains($explicit)) { throw 'Expected startup mode hook missing' }
    Set-Content $bootstrapPath ($bootstrap.Replace($explicit,'var explicit := MODE_TEST_MANUAL')) -Encoding utf8NoBOM
    Push-Location $src
    if ($v -eq 'trace') {
        python "$env:GITHUB_WORKSPACE/tools/save_profile.py"
        if($LASTEXITCODE){throw 'instrumentation failed'}
    }
    Pop-Location
}
$order='1-base 2-parent 3-candidate 4-candidate 5-parent 6-base 7-parent 8-base 9-candidate 10-candidate 11-base 12-parent 13-trace 14-trace 15-trace 16-trace'
foreach($trial in ($order -split ' ')){
    $v=($trial -split '-')[1]
    $src="$work/$v"
    $env:APPDATA="$work/$trial/data"
    $env:LOCALAPPDATA="$work/$trial/local"
    $env:DWM_TEST_ROOT=[IO.Path]::GetFullPath("$src/.godot/phase2r_tests/flag-$trial").Replace('\','/')
    New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA,$env:DWM_TEST_ROOT | Out-Null
    $log="$work/$trial/godot.log"
    $p=Start-Process -FilePath $engine -WorkingDirectory $src -ArgumentList @('--path',$src,'--rendering-method','gl_compatibility','--resolution','1280x720','--audio-driver','Dummy','--log-file',$log,'-s','res://addons/gut/gut_cmdln.gd','-gconfig=','-gtest=res://tests/integration/test_live_bench.gd','-gunit_test_name=live_checkpoint_and_save_cost','-gexit','-glog=1') -PassThru
    if(-not $p.WaitForExit(90000)){$p.Kill();throw "Timeout $trial"}
    if($p.ExitCode -ne 0 -or -not (Select-String -Path $log -SimpleMatch 'All tests passed!' -Quiet)){Get-Content $log -Tail 180;throw "Failure $trial exit $($p.ExitCode)"}
    $results=@(Select-String -Path $log -SimpleMatch 'SAVE_COST {')
    if($results.Count -ne 1){throw "Expected one result for $trial"}
    Write-Output ("FLAG_TRIAL " + $trial + " " + ($results[0].Line -split 'SAVE_COST ',2)[1])
}
