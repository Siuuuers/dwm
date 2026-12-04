$ErrorActionPreference='Stop'
$dir="$env:GITHUB_WORKSPACE/tools/player_latency/story-choice"
& $env:GODOT_CONSOLE_PATH --headless --path $env:GITHUB_WORKSPACE --import
if($LASTEXITCODE){throw 'Game import failed'}
git restore -- project.godot
if($LASTEXITCODE){throw 'Restore of imported project settings failed'}
foreach($case in 'base-1','draft-1','draft-2','base-2','base-3','draft-3','draft-4','base-4'){
    $version=$case.Split('-')[0]
    Copy-Item "$dir/$version.txt" scripts/profile/CaptionWitnessLedger.gd -Force
    $env:APPDATA="$env:RUNNER_TEMP/choice-$case/roaming"
    $env:LOCALAPPDATA="$env:RUNNER_TEMP/choice-$case/local"
    $game=(Resolve-Path $env:GITHUB_WORKSPACE).Path.Replace('\','/')
    $env:DWM_TEST_ROOT="$game/.godot/phase2r_tests/choice-$case"
    New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA,$env:DWM_TEST_ROOT | Out-Null
    Write-Output "START_CHOICE $case"
    $log="$env:RUNNER_TEMP/choice-$case/gut.log"
    & $env:GODOT_CONSOLE_PATH --rendering-method gl_compatibility --audio-driver Dummy --path $game -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/ui/bench_story_choice.gd -gexit -glog=1 | Tee-Object -FilePath $log
    if($LASTEXITCODE){throw "Choice suite failed for $case"}
    $lines=Get-Content $log
    if(@($lines -match '^CHOICE ').Count -ne 2 -or -not ($lines -match 'All tests passed')){throw "Incomplete choice results for $case"}
    Write-Output "VERIFIED_CHOICE $case"
}
