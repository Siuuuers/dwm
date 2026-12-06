$ErrorActionPreference = 'Stop'
$game = (Resolve-Path $env:GITHUB_WORKSPACE).Path.Replace('\','/')
$dir = "$game/tools/player_latency/desktop-runtime-comparison"

$env:APPDATA = Join-Path $env:STARTUP_EXPORT_USER 'appdata'
$env:LOCALAPPDATA = Join-Path $env:STARTUP_EXPORT_USER 'localappdata'
$originalProject = [IO.File]::ReadAllBytes("$game/project.godot")
Copy-Item "$dir/save.gd.txt" "$env:RUNNER_TEMP/desktop-driver.gd"
$base = '8666ea27f6b92554d09a26c6777ca82bcd719f4f'
$group = '6f1ad6e2088d9597bbe222e0a66072a9ff12c5a4'
foreach ($revision in $base,$group) {
    git fetch --no-tags --depth 1 origin $revision
    if ($LASTEXITCODE) { throw "Fetch failed $revision" }
}
foreach ($variant in 'base','group') {
    $revision = if ($variant -eq 'base') { $base } else { $group }
    git restore --source=$revision --staged --worktree -- autoload/StartupLoader.gd autoload/ApplicationBootstrap.gd scripts/application/restore scripts/application/desktop
    if ($LASTEXITCODE) { throw "Cannot prepare $revision" }
    if ($variant -eq 'group') {
        git restore --source=$revision --staged --worktree -- scripts/application/StartupRuntimeScripts.tres
        if ($LASTEXITCODE) { throw "Cannot prepare runtime resource" }
    }
    $pack = "$env:RUNNER_TEMP/group-pack-$variant"
    New-Item -ItemType Directory -Force $pack | Out-Null
    & $env:GODOT_CONSOLE_PATH --headless --path $game --import
    if ($LASTEXITCODE) { throw "Import failed $variant" }
    [IO.File]::WriteAllBytes("$game/project.godot",$originalProject)
    & $env:GODOT_CONSOLE_PATH --headless --path $game --export-release 'Windows Desktop' "$pack/DWM.exe"
    if ($LASTEXITCODE) { throw "Export failed $variant" }
    foreach ($file in 'DWM.exe','DWM.pck') {
        $item=Get-Item "$pack/$file"
        Write-Output "PACK_FILE $variant $file $($item.Length) $((Get-FileHash $item.FullName).Hash)"
    }
    $audioDir = "$pack/audit/addons/gd_libvgm/bin/windows"
    New-Item -ItemType Directory -Force $audioDir | Out-Null
    Copy-Item "$pack/gd_libvgm.windows.template_release.x86_64.single.dll" $audioDir
}
foreach ($trial in 'group-1','base-1','base-2','group-2','group-3','base-3','group-4','base-4','base-5','group-5','base-6','group-6','group-7','base-7','base-8','group-8','base-9','group-9','group-10','base-10','base-11','group-11','group-12','base-12') {
    $variant = $trial.Split('-')[0]
    $pack = "$env:RUNNER_TEMP/group-pack-$variant"
    $env:APPDATA = "$env:RUNNER_TEMP/$trial/roaming"
    $env:LOCALAPPDATA = "$env:RUNNER_TEMP/$trial/local"
    New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
    Write-Output "START_TRIAL $trial"
    & $env:GODOT_CONSOLE_PATH --rendering-method gl_compatibility --audio-driver Dummy --path "$pack/audit" --main-pack "$pack/DWM.pck" -s "$env:RUNNER_TEMP/desktop-driver.gd" | Tee-Object -FilePath "$env:RUNNER_TEMP/$trial/log.txt"
    if ($LASTEXITCODE) { throw "Failed $trial" }
    $lines = Get-Content "$env:RUNNER_TEMP/$trial/log.txt"
    if (@($lines -match '^OUTCOME ').Count -ne 1) { throw "Missing output $trial" }
    Write-Output "VERIFIED_TRIAL $trial"
}
