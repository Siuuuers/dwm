$ErrorActionPreference='Stop'
$work=Join-Path $env:RUNNER_TEMP 'single-flag'
$engine=$env:GODOT_CONSOLE_PATH
$extra=Get-Content tools/flag-action.gdpart -Raw
New-Item -ItemType Directory -Force $work | Out-Null
$revs=@{base='86604a57';parent='70223d7f';candidate='8c5908f43afc'}
foreach($v in $revs.Keys){
    $src="$work/$v"
    git worktree add --detach $src $revs[$v]
    if($LASTEXITCODE){throw 'checkout failed'}
    & $engine --headless --path $src --import *> "$work/import-$v.log"
    if($LASTEXITCODE){throw 'import failed'}
    git -C $src restore -- project.godot
    Add-Content "$src/tests/scene/test_scene_challenge_panel.gd" $extra -Encoding utf8NoBOM
}
$order='1-base 2-parent 3-candidate 4-candidate 5-parent 6-base 7-parent 8-base 9-candidate 10-candidate 11-base 12-parent'
foreach($trial in ($order -split ' ')){
    $v=($trial -split '-')[1]
    $src="$work/$v"
    $env:APPDATA="$work/$trial/data"
    $env:LOCALAPPDATA="$work/$trial/local"
    $env:DWM_TEST_ROOT="$src/.godot/phase2r_tests/flag-$trial"
    New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA,$env:DWM_TEST_ROOT | Out-Null
    $log="$work/$trial/godot.log"
    $p=Start-Process -FilePath $engine -ArgumentList @('--path',$src,'--rendering-method','gl_compatibility','--resolution','1280x720','--audio-driver','Dummy','--log-file',$log,'-s','res://addons/gut/gut_cmdln.gd','-gconfig=','-gtest=res://tests/scene/test_scene_challenge_panel.gd','-gunit_test_name=benchmark_rendered_flag_toggle','-gexit','-glog=1') -PassThru
    if(-not $p.WaitForExit(90000)){$p.Kill();throw "Timeout $trial"}
    if($p.ExitCode -ne 0 -or -not (Select-String -Path $log -SimpleMatch 'All tests passed!' -Quiet)){Get-Content $log -Tail 60;throw "Failure $trial exit $($p.ExitCode)"}
    $results=@(Select-String -Path $log -SimpleMatch 'ONE_FLAG_RESULT {')
    if($results.Count -ne 1){throw "Expected one result for $trial"}
    Write-Output ("FLAG_TRIAL " + $trial + " " + ($results[0].Line -split 'ONE_FLAG_RESULT ',2)[1])
}
