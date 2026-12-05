$ErrorActionPreference = 'Stop'
$game = (Resolve-Path $env:GITHUB_WORKSPACE).Path.Replace('\','/')
$dir = "$game/tools/player_latency/plain-parser"

$env:APPDATA = Join-Path $env:STARTUP_EXPORT_USER 'appdata'
$env:LOCALAPPDATA = Join-Path $env:STARTUP_EXPORT_USER 'localappdata'
$originalProject = [IO.File]::ReadAllBytes("$game/project.godot")
foreach ($variant in 'base','reuse','guard') {
    foreach ($line in Get-Content "$dir/paths.txt") {
        $key, $path = $line.Split(' ')
        Copy-Item "$dir/$key-$variant.txt" "$game/$path" -Force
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
foreach ($trial in 'base-en-1','reuse-en-1','guard-en-1','reuse-dual-1','guard-dual-1','base-dual-1','guard-en-2','reuse-en-2','base-en-2','base-dual-2','guard-dual-2','reuse-dual-2','reuse-en-3','base-en-3','guard-en-3','guard-dual-3','base-dual-3','reuse-dual-3','guard-en-4','base-en-4','reuse-en-4','reuse-dual-4','base-dual-4','guard-dual-4','base-en-5','guard-en-5','reuse-en-5','guard-dual-5','reuse-dual-5','base-dual-5','reuse-en-6','guard-en-6','base-en-6','base-dual-6','reuse-dual-6','guard-dual-6') {
    $variant = $trial.Split('-')[0]
    $env:LIBRARY_LANGUAGE = $trial.Split('-')[1]
    $pack = "$env:RUNNER_TEMP/group-pack-$variant"
    $env:APPDATA = "$env:RUNNER_TEMP/$trial/roaming"
    $env:LOCALAPPDATA = "$env:RUNNER_TEMP/$trial/local"
    New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
    Write-Output "START_TRIAL $trial"
    & $env:GODOT_CONSOLE_PATH --rendering-method gl_compatibility --audio-driver Dummy --path "$pack/audit" --main-pack "$pack/DWM.pck" -s "$dir/save.gd" | Tee-Object -FilePath "$env:RUNNER_TEMP/$trial/log.txt"
    if ($LASTEXITCODE) { throw "Failed $trial" }
    $lines = Get-Content "$env:RUNNER_TEMP/$trial/log.txt"
    if (@($lines -match '^LIBRARY_DONE ').Count -ne 1) { throw "Missing output $trial" }
    Write-Output "VERIFIED_TRIAL $trial"
}
