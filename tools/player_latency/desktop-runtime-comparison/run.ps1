$ErrorActionPreference = 'Stop'
$game = (Resolve-Path $env:GITHUB_WORKSPACE).Path.Replace('\','/')
$dir = "$game/tools/player_latency/desktop-runtime-comparison"

$env:APPDATA = Join-Path $env:STARTUP_EXPORT_USER 'appdata'
$env:LOCALAPPDATA = Join-Path $env:STARTUP_EXPORT_USER 'localappdata'

Copy-Item "$dir/save.gd.txt" "$env:RUNNER_TEMP/desktop-driver.gd"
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
$probe = "$source/tools/testing/Invoke-ExportedGameplay.ps1"
$original = [IO.File]::ReadAllText($probe)
$anchor = '    $slotPath = Join-Path $dataRoot'
if (-not $original.Contains($anchor)) { throw "Probe anchor missing" }
$insert = @'
    if ($env:PLAYER_SHADER_CACHE_SAMPLE) {
        New-Item -ItemType Directory -Force $dataRoot | Out-Null
        Copy-Item -Recurse -LiteralPath $env:PLAYER_SHADER_CACHE_SAMPLE -Destination (Join-Path $dataRoot 'shader_cache')
        if (@(Get-ChildItem $dataRoot).Count -ne 1) { throw "Unexpected existing player files" }
    }
'@
[IO.File]::WriteAllText($probe,$original.Replace($anchor,$insert + [Environment]::NewLine + $anchor))
$sample = "$env:RUNNER_TEMP/exe-user-seed/appdata/Godot/app_userdata/DWM/shader_cache"
$trials = @('seed') + @(foreach ($round in 1..6) {
    if ($round % 2) { "empty-$round"; "reused-$round" } else { "reused-$round"; "empty-$round" }
})
foreach ($trial in $trials) {
        $env:PLAYER_SHADER_CACHE_SAMPLE = if ($trial.StartsWith('reused-')) { $sample } else { $null }
        $export = "$source/.godot/ci/windows-export"
        $receipt = Get-Content "$export/validation.json" -Raw | ConvertFrom-Json
        $out = "$env:RUNNER_TEMP/exe-output-$trial"
        Write-Output "START_EXE_TRIAL $trial"
        & pwsh -NoProfile -File "$source/tools/testing/Invoke-ExportedGameplay.ps1" -Mode Capability -ArchivePath "$export/$($receipt.archive.file)" -ExpectedArchiveSha256 $receipt.archive.sha256 -ExpectedCommit $receipt.commit -UserRoot "$env:RUNNER_TEMP/exe-user-$trial" -OutputPath $out -EarlyTitleAction -Accessibility Always -Renderer ProjectDefault -Audio Dummy
        if ($LASTEXITCODE) { throw "Executable journey failed for $trial" }
        $r = Get-Content "$out/result.json" -Raw | ConvertFrom-Json
        $caption = @($r.observations | Where-Object stage -eq 'new-game')
        if (-not $r.ok -or -not $r.clean_player_exit -or $r.forced_cleanup -or $caption.Count -ne 1) { throw "Incomplete executable journey $trial" }
        $summary = [ordered]@{trial=$trial; commit=$r.source_commit; executable=$r.executable_sha256; pack=$r.pck_sha256; title_ms=$r.launch_to_title_observed_ms; action_ms=$r.launch_to_title_action_ms; click_caption_ms=$caption[0].invoke_to_caption_observed_ms; launch_caption_ms=$r.launch_to_title_action_ms + $caption[0].invoke_to_caption_observed_ms; line=$r.opening.line_id}
        Write-Output ("EXE_TRIAL " + ($summary | ConvertTo-Json -Compress))
        $marks = @(Get-Content "$out/game.log" | Where-Object { $_ -match '^TITLE_CLOCK ' })
        if (-not ($marks -match '^TITLE_CLOCK title_drawn ')) { throw "Missing title draw trace" }
        $marks | ForEach-Object { Write-Output "$trial $_" }
        Remove-Item -Recurse -Force -LiteralPath "$out/package"
        if ($trial -eq 'seed') {
            $files = @(Get-ChildItem -File -Recurse -LiteralPath $sample)
            if ($files.Count -eq 0) { throw "Empty shader cache in seed profile" }
            Write-Output "CACHE_SEED $($files.Count) $(($files | Measure-Object Length -Sum).Sum)"
        }
}
