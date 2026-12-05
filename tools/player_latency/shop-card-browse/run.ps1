$ErrorActionPreference = 'Stop'
$game = (Resolve-Path $env:GITHUB_WORKSPACE).Path.Replace('\','/')
$dir = "$game/tools/player_latency/shop-card-browse"

$env:APPDATA = Join-Path $env:STARTUP_EXPORT_USER 'appdata'
$env:LOCALAPPDATA = Join-Path $env:STARTUP_EXPORT_USER 'localappdata'
$originalProject = [IO.File]::ReadAllBytes("$game/project.godot")
foreach ($variant in 'base','three') {
    if (Test-Path "$game/.godot") {
        Move-Item "$game/.godot" "$env:RUNNER_TEMP/pre-import-$variant"
    }
    foreach ($line in Get-Content "$dir/paths.txt") {
        $key, $path = $line.Split(' ')
        $sourceVariant = "three"
        Copy-Item "$dir/$key-$sourceVariant.txt" "$game/$path" -Force
        if ((Get-FileHash "$dir/$key-$sourceVariant.txt").Hash -ne (Get-FileHash "$game/$path").Hash) { throw "Copy mismatch" }
        (Get-Item "$game/$path").LastWriteTime = Get-Date
    }
    $fontDir = "$game/assets/ui/gallery/fonts"
    if ($variant -eq 'base') {
        Copy-Item "$dir/font.bin" "$fontDir/fusion-pixel-10px-proportional-latin.res"
        Remove-Item "$fontDir/fusion-pixel-10px-proportional-latin.otf.woff2","$fontDir/fusion-pixel-10px-proportional-latin.otf.woff2.import"
    }
    if ($variant -eq 'base') {
        foreach ($line in Get-Content "$dir/extra-paths.txt") {
            $name,$path = $line.Split(' ')
            Copy-Item "$dir/$name" "$game/$path"
        }
    }
    Copy-Item "$dir/typography-three.txt" "$game/scripts/ui/UiTypography.gd" -Force
    $pack = "$env:RUNNER_TEMP/group-pack-$variant"
    New-Item -ItemType Directory -Force $pack | Out-Null
    & $env:GODOT_CONSOLE_PATH --headless --path $game --import
    if ($LASTEXITCODE) { throw "Import failed $variant" }
    if ($variant -eq 'three') {
        $root = "$env:RUNNER_TEMP/font-conversion"
        $proj = "$root/font"
        New-Item -ItemType Directory -Force $proj | Out-Null
        New-Item -ItemType File "$proj/project.godot" | Out-Null
        Copy-Item "$dir/encode.txt" "$proj/encode.gd"
        $imported = @(Get-ChildItem "$game/.godot/imported/source-han-sans-hc-regular.otf-*.fontdata")
        if ($imported.Count -ne 1) { throw "Missing imported HC font" }
        Copy-Item $imported[0].FullName "$proj/original.res"
        Push-Location $root
        python -m pip install --disable-pip-version-check fonttools==4.61.1
        if ($LASTEXITCODE) { throw "FontTools install failed" }
        python "$dir/build_font.py" "$game/assets/ui/contacts/fonts/source-han-sans-hc-regular.otf"
        if ($LASTEXITCODE) { throw "WOFF verification failed" }
        & $env:GODOT_CONSOLE_PATH --headless --path $proj -s res://encode.gd
        if ($LASTEXITCODE) { throw "Font resource conversion failed" }
        Pop-Location
        Copy-Item "$proj/woff.res" $imported[0].FullName -Force
    }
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
foreach ($trial in 'base-0-1','three-0-1','three-1-1','base-1-1','base-2-1','three-2-1','three-3-1','base-3-1','base-4-1','three-4-1','three-5-1','base-5-1','base-5-2','three-5-2','three-4-2','base-4-2','base-3-2','three-3-2','three-2-2','base-2-2','base-1-2','three-1-2','three-0-2','base-0-2') {
    $env:DESKTOP_ORDER = $trial.Split('-')[1]
    $variant = $trial.Split('-')[0]
    $pack = "$env:RUNNER_TEMP/group-pack-$variant"
    $env:EXPECTED_LINK = $variant
    $env:APPDATA = "$env:RUNNER_TEMP/$trial/roaming"
    $env:LOCALAPPDATA = "$env:RUNNER_TEMP/$trial/local"
    New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
    $data = "$env:APPDATA/Godot/app_userdata/DWM"
    New-Item -ItemType Directory -Force $data | Out-Null
    Copy-Item "$game/tests/manual/issuer-title-profile/*" $data -Recurse
    $env:HISTORY_LANGUAGE = if ($trial.EndsWith('-2')) { 'dual' } else { 'ja' }
    $driver = "$dir/save.gd"
    if ($env:HISTORY_LANGUAGE -ne 'en') {
        python "$dir/set-profile.py" "$data"
        if ($LASTEXITCODE) { throw 'Failed to configure dual language' }
    }
    $env:HISTORY_DAY = "7"
    $env:DWM_SAVE_LOAD_PROFILE = "1"
    $before = (Get-FileHash "$data/saves/slot_1.json").Hash
    Write-Output "START_TRIAL $trial"
    & $env:GODOT_CONSOLE_PATH --rendering-method gl_compatibility --audio-driver Dummy --path "$pack/audit" --main-pack "$pack/DWM.pck" -s $driver | Tee-Object -FilePath "$env:RUNNER_TEMP/$trial/log.txt"
    if ($LASTEXITCODE) { throw "Failed $trial" }
    $lines = Get-Content "$env:RUNNER_TEMP/$trial/log.txt"
    if (@($lines -match '^ROUTE_DONE').Count -ne 1) { throw "Missing output $trial" }
    if ((Get-FileHash "$data/saves/slot_1.json").Hash -ne $before) { throw "Slot changed" }
    python "$dir/check-profile.py" "$data"
    if ($LASTEXITCODE) { throw "Durable profile mismatch $trial" }
    Write-Output "VERIFIED_TRIAL $trial"
}
