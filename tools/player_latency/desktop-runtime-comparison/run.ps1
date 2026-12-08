$ErrorActionPreference = 'Stop'
$game = (Resolve-Path $env:GITHUB_WORKSPACE).Path.Replace('\','/')
$dir = "$game/tools/player_latency/desktop-runtime-comparison"

$env:APPDATA = Join-Path $env:STARTUP_EXPORT_USER 'appdata'
$env:LOCALAPPDATA = Join-Path $env:STARTUP_EXPORT_USER 'localappdata'

Copy-Item "$dir/save.gd.txt" "$env:RUNNER_TEMP/desktop-driver.gd"
$revision = 'b061707e287192215687035371e733f9cc51b1d0'
git fetch --no-tags --depth 1 origin $revision
if ($LASTEXITCODE) { throw "Cannot fetch startup PR" }
$ledgerRev = '187e4aeee1467084b8687540b6a26ee6a2ef2e5b'
$decoderRev = '5d71c4a69dae3396c9676f51afdb2ec86a878247'
git fetch --no-tags --depth 1 origin $ledgerRev $decoderRev
if ($LASTEXITCODE) { throw 'Cannot fetch profile PRs' }
$env:DWM_HISTORY_FIXTURE = "$dir/profile-1000.json"
if ((Get-FileHash $env:DWM_HISTORY_FIXTURE).Hash.ToLowerInvariant() -ne 'bada08403f4052afd030dde0ce7fb783b7299796453cfc7a128d3043ec353e02') { throw 'Unexpected profile' }
foreach ($variant in 'current','decoder') {
    $source = "$env:RUNNER_TEMP/game-$variant"
    git worktree add --detach "$source" $revision
    if ($LASTEXITCODE) { throw "Cannot prepare $revision" }
    $originalProject = [IO.File]::ReadAllBytes("$source/project.godot")
    $pack = "$env:RUNNER_TEMP/group-pack-$variant"
    New-Item -ItemType Directory -Force $pack | Out-Null
    git -C $source checkout $ledgerRev -- scripts/profile/CaptionWitnessLedger.gd
    if ($LASTEXITCODE) { throw 'Cannot install witness identity change' }
    if ($variant -eq 'decoder') {
        git -C $source checkout $decoderRev -- scripts/profile/ProfileFile.gd
        if ($LASTEXITCODE) { throw 'Cannot install profile decoder' }
    }
    git -C $source apply "$dir/populated-player.patch"
    if ($LASTEXITCODE) { throw 'Cannot seed the player harness' }
    & $env:GODOT_CONSOLE_PATH --headless --path $source --import
    if ($LASTEXITCODE) { throw "Import failed $variant" }
    [IO.File]::WriteAllBytes("$source/project.godot",$originalProject)
    Push-Location $source
    try {
        & pwsh -NoProfile -File ./tools/testing/Invoke-WindowsExportValidation.ps1 -TemplatesArchive "$env:RUNNER_TEMP/startup-templates.tpz"
        if ($LASTEXITCODE) { throw "Export validation failed $variant" }
    } finally { Pop-Location }
}
$orders = @('current,decoder','decoder,current')
foreach ($round in 1..8) {
    foreach ($variant in $orders[($round - 1) % 2].Split(',')) {
        $trial = "$variant-$round"
        $source = "$env:RUNNER_TEMP/game-$variant"
        $export = "$source/.godot/ci/windows-export"
        $receipt = Get-Content "$export/validation.json" -Raw | ConvertFrom-Json
        $out = "$env:RUNNER_TEMP/exe-output-$trial"
        Write-Output "START_EXE_TRIAL $trial"
        & pwsh -NoProfile -File "$source/tools/testing/Invoke-ExportedGameplay.ps1" -Mode Capability -ArchivePath "$export/$($receipt.archive.file)" -ExpectedArchiveSha256 $receipt.archive.sha256 -ExpectedCommit $receipt.commit -UserRoot "$env:RUNNER_TEMP/exe-user-$trial" -OutputPath $out -EarlyTitleAction -Accessibility Always -Renderer ProjectDefault -Audio Dummy
        if ($LASTEXITCODE) { throw "Executable journey failed for $trial" }
        $r = Get-Content "$out/result.json" -Raw | ConvertFrom-Json
        $caption = @($r.observations | Where-Object stage -eq 'new-game')
        if (-not $r.ok -or -not $r.clean_player_exit -or $r.forced_cleanup -or $caption.Count -ne 1) { throw "Incomplete executable journey $trial" }
        python "$dir/check-profile.py" "$env:DWM_HISTORY_FIXTURE" "$env:RUNNER_TEMP/exe-user-$trial/appdata/Godot/app_userdata/DWM/profile.json"
        if ($LASTEXITCODE) { throw "Lost caption history in $trial" }
        $summary = [ordered]@{trial=$trial; commit=$r.source_commit; executable=$r.executable_sha256; pack=$r.pck_sha256; title_ms=$r.launch_to_title_observed_ms; action_ms=$r.launch_to_title_action_ms; click_caption_ms=$caption[0].invoke_to_caption_observed_ms; launch_caption_ms=$r.launch_to_title_action_ms + $caption[0].invoke_to_caption_observed_ms; line=$r.opening.line_id}
        Write-Output ("EXE_TRIAL " + ($summary | ConvertTo-Json -Compress))
        Remove-Item -Recurse -Force -LiteralPath "$out/package"
    }
}
