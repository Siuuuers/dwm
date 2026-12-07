$ErrorActionPreference = 'Stop'
$game = (Resolve-Path $env:GITHUB_WORKSPACE).Path.Replace('\','/')
$dir = "$game/tools/player_latency/desktop-runtime-comparison"

$env:APPDATA = Join-Path $env:STARTUP_EXPORT_USER 'appdata'
$env:LOCALAPPDATA = Join-Path $env:STARTUP_EXPORT_USER 'localappdata'

@'
extends SceneTree

func _initialize() -> void:
    finish_at_title.call_deferred()

func finish_at_title() -> void:
    change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
    var deadline := Time.get_ticks_msec() + 30000
    while Time.get_ticks_msec() < deadline:
        var boot := root.get_node_or_null("ApplicationBootstrap")
        if boot != null and boot.runtime_ready and is_instance_valid(current_scene) and current_scene.has_node("%NewAccButton"):
            await RenderingServer.frame_post_draw
            print("TRACE_COMPLETE")
            await boot.request_quit()
            return
        await process_frame
    push_error("Title was unavailable after 30 seconds")
    quit(2)
'@ | Set-Content "$env:RUNNER_TEMP/title-probe.gd" -Encoding utf8
$master = '86604a57b7b52f82a42046539766ea36ff4fe3f6'
$style = '670a6e8ac5f89994e857d5e8f44c2f5a8995214d'
$group = '5c66e2c1257a32fc233745e584d8b29a3aac7f6f'
$contacts = '39fc144bcd7669de8dc2e310cdfc52f5c652ff37'
$shop = '9d2c6d490313a3d8ccc9d35bfa71346c60cbe1a6'
$rail = '6ca2ce8f7ef68eab255eda325e00cd7496f7703c'
foreach ($revision in $master,$style,$group,$contacts,$shop,$rail) {
    git fetch --no-tags --depth 1 origin $revision
    if ($LASTEXITCODE) { throw "Fetch failed $revision" }
}
foreach ($variant in @('five')) {
    $revision = if ($variant -eq 'master') { $master } else { $group }
    $source = "$env:RUNNER_TEMP/game-$variant"
    git worktree add --detach "$source" $revision
    if ($LASTEXITCODE) { throw "Cannot prepare $revision" }
    $originalProject = [IO.File]::ReadAllBytes("$source/project.godot")
    $pack = "$env:RUNNER_TEMP/group-pack-$variant"
    New-Item -ItemType Directory -Force $pack | Out-Null
    if ($variant -eq 'five') {
        git -C $source restore --source=$contacts --staged --worktree -- scripts/ui/ContactListApp.gd scripts/ui/contacts/ContactsPanel.gd tests/integration/test_contacts_run_presentation.gd
        if ($LASTEXITCODE) { throw "Could not prepare Contacts changes" }
        git -C $source restore --source=$shop --staged --worktree -- scripts/ui/ShopApp.gd scripts/ui/shop/ShopTheme.gd tests/scene/test_shop_plate.gd
        if ($LASTEXITCODE) { throw "Could not prepare Shop changes" }
        git -C $source restore --source=$rail --staged --worktree -- scripts/ui/witnessed/WitnessedTransportRail.gd
        if ($LASTEXITCODE) { throw "Cannot prepare caption rail" }
        git -C $source restore --source=$style --staged --worktree -- dialogic/styles/witnessed_caption_style.tres
        if ($LASTEXITCODE) { throw "Cannot prepare witnessed base scene from PR 747" }
    }
    if ($variant -eq 'five') {
        git -C $source apply --index "$dir/title-clock.patch"
        if ($LASTEXITCODE) { throw "Could not instrument the pinned source" }
        git -C $source -c user.name=Benchmark -c user.email=benchmark@localhost commit -m 'Assemble the five pinned runtime changes for the executable benchmark'
        if ($LASTEXITCODE) { throw "Cannot record combined source revision" }
    }
    & $env:GODOT_CONSOLE_PATH --headless --path $source --import
    if ($LASTEXITCODE) { throw "Import failed $variant" }
    [IO.File]::WriteAllBytes("$source/project.godot",$originalProject)
    Push-Location $source
    try {
        & pwsh -NoProfile -File ./tools/testing/Invoke-WindowsExportValidation.ps1 -TemplatesArchive "$env:RUNNER_TEMP/startup-templates.tpz"
        if ($LASTEXITCODE) { throw "Export validation failed for $variant" }
    } finally { Pop-Location }
}

$source = "$env:RUNNER_TEMP/game-five"
$export = "$source/.godot/ci/windows-export"
$receipt = Get-Content "$export/validation.json" -Raw | ConvertFrom-Json
$archive = "$export/$($receipt.archive.file)"
if ((Get-FileHash $archive -Algorithm SHA256).Hash -ine $receipt.archive.sha256) { throw "Export archive checksum mismatch" }
$package = "$env:RUNNER_TEMP/engine-trace-package"
Expand-Archive -LiteralPath $archive -DestinationPath $package
$pack = "$package/DWM.pck"
$audioDir = "$package/addons/gd_libvgm/bin/windows"
New-Item -ItemType Directory -Force $audioDir | Out-Null
Copy-Item "$package/gd_libvgm.windows.template_release.x86_64.single.dll" $audioDir
foreach ($round in 1..6) {
    $order = if ($round % 2) { 'project','compatibility' } else { 'compatibility','project' }
    foreach ($variant in $order) {
        $trial = "$variant-$round"
        $env:APPDATA = "$env:RUNNER_TEMP/$trial/roaming"
        $env:LOCALAPPDATA = "$env:RUNNER_TEMP/$trial/local"
        New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
        $timing = "$env:RUNNER_TEMP/$trial/timing.json"
        $options = @()
        if ($variant -eq 'compatibility') { $options = @('--rendering-method','gl_compatibility') }
        Write-Output "START_TITLE_TRACE $trial"
        Push-Location $package
        try {
            $output = & $env:GODOT_CONSOLE_PATH --path "$package" --main-pack "$pack" --windowed --resolution 1280x720 --accessibility always --audio-driver Dummy @options --benchmark-file "$timing" -s "$env:RUNNER_TEMP/title-probe.gd" 2>&1
            if ($LASTEXITCODE -or -not (Test-Path $timing)) { throw "Engine trace failed: $output" }
        } finally { Pop-Location }
        $init = @($output | Select-String '^TITLE_CLOCK init (\d+)$')
        $draw = @($output | Select-String '^TITLE_CLOCK title_drawn (\d+)$')
        if (-not ($output -match '^TRACE_COMPLETE$') -or $init.Count -ne 1 -or $draw.Count -ne 1 -or @($output | Select-String 'SCRIPT ERROR:|^ERROR:').Count) { throw "Invalid title trace: $output" }
        $engine = @($output | Select-String 'Vulkan |OpenGL |Direct3D |D3D12 ' | ForEach-Object { $_.Line })
        $result = [ordered]@{trial=$trial; engine=$engine; init_us=$init[0].Matches[0].Groups[1].Value; title_us=$draw[0].Matches[0].Groups[1].Value; seconds=(Get-Content $timing -Raw | ConvertFrom-Json)}
        Write-Output ("ENGINE_TRACE " + ($result | ConvertTo-Json -Depth 5 -Compress))
    }
}
