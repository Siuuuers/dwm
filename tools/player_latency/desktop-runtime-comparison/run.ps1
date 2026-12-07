$ErrorActionPreference = 'Stop'
$game = (Resolve-Path $env:GITHUB_WORKSPACE).Path.Replace('\','/')
$dir = "$game/tools/player_latency/desktop-runtime-comparison"

$env:APPDATA = Join-Path $env:STARTUP_EXPORT_USER 'appdata'
$env:LOCALAPPDATA = Join-Path $env:STARTUP_EXPORT_USER 'localappdata'

Copy-Item "$dir/save.gd.txt" "$env:RUNNER_TEMP/desktop-driver.gd"
$revision = '5c66e2c1257a32fc233745e584d8b29a3aac7f6f'
git fetch --no-tags --depth 1 origin $revision
if ($LASTEXITCODE) { throw "Fetch failed $revision" }
foreach ($variant in 'group','combined') {
    $source = "$env:RUNNER_TEMP/game-$variant"
    git worktree add --detach "$source" $revision
    if ($LASTEXITCODE) { throw "Cannot prepare $revision" }
    $originalProject = [IO.File]::ReadAllBytes("$source/project.godot")
    $pack = "$env:RUNNER_TEMP/group-pack-$variant"
    New-Item -ItemType Directory -Force $pack | Out-Null
    if ($variant -eq 'combined') {
        git -C $source apply --ignore-space-change "$dir/owner-batch.patch"
        if ($LASTEXITCODE) { throw "Cannot prepare runtime owner initialization" }
    }
    & $env:GODOT_CONSOLE_PATH --headless --path $source --import
    if ($LASTEXITCODE) { throw "Import failed $variant" }
    [IO.File]::WriteAllBytes("$source/project.godot",$originalProject)
    & $env:GODOT_CONSOLE_PATH --headless --path $source --export-release 'Windows Desktop' "$pack/DWM.exe"
    if ($LASTEXITCODE) { throw "Export failed $variant" }
    foreach ($file in 'DWM.exe','DWM.pck') {
        $item=Get-Item "$pack/$file"
        Write-Output "PACK_FILE $variant $file $($item.Length) $((Get-FileHash $item.FullName).Hash)"
    }
    $audioDir = "$pack/audit/addons/gd_libvgm/bin/windows"
    New-Item -ItemType Directory -Force $audioDir | Out-Null
    Copy-Item "$pack/gd_libvgm.windows.template_release.x86_64.single.dll" $audioDir
}
$orders = @('group,combined','combined,group')
$trials = foreach ($round in 1..12) {
    $order = $orders[($round - 1) % $orders.Length]
    foreach ($variant in $order.Split(',')) { "$variant-$round" }
}
foreach ($trial in $trials) {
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
    if (@($lines -match '^WORKLOAD_US [0-9]+$').Count -ne 1) { throw "Incomplete journey $trial" }
    Write-Output "VERIFIED_TRIAL $trial"
}
