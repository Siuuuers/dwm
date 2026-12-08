$ErrorActionPreference = 'Stop'
$game = (Resolve-Path $env:GITHUB_WORKSPACE).Path.Replace('\','/')
$dir = "$game/tools/player_latency/desktop-runtime-comparison"

$env:APPDATA = Join-Path $env:STARTUP_EXPORT_USER 'appdata'
$env:LOCALAPPDATA = Join-Path $env:STARTUP_EXPORT_USER 'localappdata'

Copy-Item "$dir/save.gd.txt" "$env:RUNNER_TEMP/desktop-driver.gd"
$revision = 'b061707e287192215687035371e733f9cc51b1d0'
git fetch --no-tags --depth 1 origin $revision
if ($LASTEXITCODE) { throw "Cannot fetch startup PR" }
foreach ($variant in 'current','uncompressed') {
    $source = "$env:RUNNER_TEMP/game-$variant"
    git worktree add --detach "$source" $revision
    if ($LASTEXITCODE) { throw "Cannot prepare $revision" }
    $originalProject = [IO.File]::ReadAllBytes("$source/project.godot")
    $pack = "$env:RUNNER_TEMP/group-pack-$variant"
    New-Item -ItemType Directory -Force $pack | Out-Null
    if ($variant -eq 'uncompressed') {
        $preset = "$source/export_presets.cfg"
        $settings = [IO.File]::ReadAllText($preset)
        if (!$settings.Contains('script_export_mode=2')) { throw 'Unexpected script format' }
        [IO.File]::WriteAllText($preset, $settings.Replace('script_export_mode=2','script_export_mode=1'))
        git -C $source add export_presets.cfg
        if ($LASTEXITCODE) { throw 'Cannot stage the export preset' }
    }
    & $env:GODOT_CONSOLE_PATH --headless --path $source --import
    if ($LASTEXITCODE) { throw "Import failed $variant" }
    [IO.File]::WriteAllBytes("$source/project.godot",$originalProject)
    Push-Location $source
    try {
        & pwsh -NoProfile -File ./tools/testing/Invoke-WindowsExportValidation.ps1 -TemplatesArchive "$env:RUNNER_TEMP/startup-templates.tpz"
        if ($LASTEXITCODE) { throw "Export validation failed $variant" }
    } finally { Pop-Location }
    $export = "$source/.godot/ci/windows-export"
    $receipt = Get-Content "$export/validation.json" -Raw | ConvertFrom-Json
    Expand-Archive -LiteralPath "$export/$($receipt.archive.file)" -DestinationPath $pack
    foreach ($file in 'DWM.exe','DWM.pck') {
        $item=Get-Item "$pack/$file"
        Write-Output "PACK_FILE $variant $file $($item.Length) $((Get-FileHash $item.FullName).Hash)"
    }
    $audioDir = "$pack/audit/addons/gd_libvgm/bin/windows"
    New-Item -ItemType Directory -Force $audioDir | Out-Null
    Copy-Item "$pack/gd_libvgm.windows.template_release.x86_64.single.dll" $audioDir
}
foreach ($renderer in 'project') {
    $rounds = 12
    $rendererArgs = if ($renderer -eq 'compatibility') { '--rendering-method','gl_compatibility' } else { @() }
    $orders = @('current,uncompressed','uncompressed,current')
    $trials = foreach ($round in 1..$rounds) {
        $order = $orders[($round - 1) % $orders.Length]
        foreach ($variant in $order.Split(',')) { "$variant-$round" }
    }
    foreach ($trial in $trials) {
        $trial = "$trial-$renderer"
        $variant = $trial.Split('-')[0]
        $pack = "$env:RUNNER_TEMP/group-pack-$variant"
        $env:APPDATA = "$env:RUNNER_TEMP/$trial/roaming"
        $env:LOCALAPPDATA = "$env:RUNNER_TEMP/$trial/local"
        New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
        Write-Output "START_TRIAL $trial"
        & $env:GODOT_CONSOLE_PATH @rendererArgs --quit-after 3600 --audio-driver Dummy --path "$pack/audit" --main-pack "$pack/DWM.pck" -s "$env:RUNNER_TEMP/desktop-driver.gd" | Tee-Object -FilePath "$env:RUNNER_TEMP/$trial/log.txt"
        if ($LASTEXITCODE) { throw "Failed $trial" }
        $lines = Get-Content "$env:RUNNER_TEMP/$trial/log.txt"
        if (@($lines -match '^OUTCOME ').Count -ne 1) { throw "Missing output $trial" }
        if (@($lines -match '^WORKLOAD_US [0-9]+$').Count -ne 1) { throw "Incomplete journey $trial" }
        Write-Output "VERIFIED_TRIAL $trial"
    }
}
