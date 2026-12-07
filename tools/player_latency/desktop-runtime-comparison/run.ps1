$ErrorActionPreference = 'Stop'
$game = (Resolve-Path $env:GITHUB_WORKSPACE).Path.Replace('\','/')
$dir = "$game/tools/player_latency/desktop-runtime-comparison"

$env:APPDATA = Join-Path $env:STARTUP_EXPORT_USER 'appdata'
$env:LOCALAPPDATA = Join-Path $env:STARTUP_EXPORT_USER 'localappdata'

Copy-Item "$dir/save.gd.txt" "$env:RUNNER_TEMP/desktop-driver.gd"
$master = '86604a57b7b52f82a42046539766ea36ff4fe3f6'
$style = '670a6e8ac5f89994e857d5e8f44c2f5a8995214d'
$group = '6e051b5bbdc38073d14527e9f9e045ee54b3a298'
$contacts = '39fc144bcd7669de8dc2e310cdfc52f5c652ff37'
$shop = '9d2c6d490313a3d8ccc9d35bfa71346c60cbe1a6'
$rail = '6ca2ce8f7ef68eab255eda325e00cd7496f7703c'
foreach ($revision in $master,$style,$group,$contacts,$shop,$rail) {
    git fetch --no-tags --depth 1 origin $revision
    if ($LASTEXITCODE) { throw "Fetch failed $revision" }
}
foreach ($variant in @('five','early')) {
    $revision = if ($variant -eq 'master') { $master } else { $group }
    $source = "$env:RUNNER_TEMP/game-$variant"
    git worktree add --detach "$source" $revision
    if ($LASTEXITCODE) { throw "Cannot prepare $revision" }
    $originalProject = [IO.File]::ReadAllBytes("$source/project.godot")
    $pack = "$env:RUNNER_TEMP/group-pack-$variant"
    New-Item -ItemType Directory -Force $pack | Out-Null
    if ($variant -in 'five','early') {
        git -C $source restore --source=$contacts --staged --worktree -- scripts/ui/ContactListApp.gd scripts/ui/contacts/ContactsPanel.gd tests/integration/test_contacts_run_presentation.gd
        if ($LASTEXITCODE) { throw "Could not prepare Contacts changes" }
        git -C $source restore --source=$shop --staged --worktree -- scripts/ui/ShopApp.gd scripts/ui/shop/ShopTheme.gd tests/scene/test_shop_plate.gd
        if ($LASTEXITCODE) { throw "Could not prepare Shop changes" }
        git -C $source restore --source=$rail --staged --worktree -- scripts/ui/witnessed/WitnessedTransportRail.gd
        if ($LASTEXITCODE) { throw "Cannot prepare caption rail" }
        git -C $source restore --source=$style --staged --worktree -- dialogic/styles/witnessed_caption_style.tres
        if ($LASTEXITCODE) { throw "Cannot prepare witnessed base scene from PR 747" }
    }
    git -C $source apply --index "$dir/dialogic-ready.patch"
    if ($LASTEXITCODE) { throw "Cannot instrument Dialogic startup" }
    git -C $source apply --index "$dir/index-cost.patch"
    if ($LASTEXITCODE) { throw "Cannot instrument module discovery" }
    if ($variant -eq 'early') {
        $util = "$source/addons/dialogic/Core/DialogicUtil.gd"
        $original = [IO.File]::ReadAllText($util)
        $anchor = 'var discover_started := Time.get_ticks_usec()'
        if (-not $original.Contains($anchor)) { throw "Missing module discovery trace" }
        $replacement = @'
var discover_started := Time.get_ticks_usec()
    var first_script: Script = load("res://addons/dialogic/Modules/Text/index.gd")
    var first_loaded := Time.get_ticks_usec()
    assert(first_script != null)
    print("FIRST_TEXT_LOAD ", first_loaded - discover_started)
'@
        [IO.File]::WriteAllText($util,$original.Replace($anchor,$replacement.Replace("    ","`t")))
        git -C $source add -- addons/dialogic/Core/DialogicUtil.gd
        if ($LASTEXITCODE) { throw "Cannot prepare early index lookup" }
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
foreach ($renderer in @('project')) {
    $rendererArgs = if ($renderer -eq 'compatibility') { '--rendering-method','gl_compatibility' } else { @() }
    $trials = @(foreach ($round in 1..6) {
        if ($round % 2) { "five-$round"; "early-$round" } else { "early-$round"; "five-$round" }
    })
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
