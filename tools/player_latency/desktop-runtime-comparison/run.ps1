$ErrorActionPreference = 'Stop'
$game = (Resolve-Path $env:GITHUB_WORKSPACE).Path.Replace('\','/')
$dir = "$game/tools/player_latency/desktop-runtime-comparison"

$env:APPDATA = Join-Path $env:STARTUP_EXPORT_USER 'appdata'
$env:LOCALAPPDATA = Join-Path $env:STARTUP_EXPORT_USER 'localappdata'

Copy-Item "$dir/save.gd.txt" "$env:RUNNER_TEMP/desktop-driver.gd"
$revision = 'b061707e287192215687035371e733f9cc51b1d0'
git fetch --no-tags --depth 1 origin $revision
if ($LASTEXITCODE) { throw "Cannot fetch startup PR" }
foreach ($variant in 'current','candidate') {
    $source = "$env:RUNNER_TEMP/game-$variant"
    git worktree add --detach "$source" $revision
    if ($LASTEXITCODE) { throw "Cannot prepare $revision" }
    $originalProject = [IO.File]::ReadAllBytes("$source/project.godot")
    $pack = "$env:RUNNER_TEMP/group-pack-$variant"
    New-Item -ItemType Directory -Force $pack | Out-Null
    if ($variant -eq 'candidate') {
        git -C $source apply --index "$dir/history-pr705.patch"
        if ($LASTEXITCODE) { throw 'Cannot apply History PR' }
    }
    git -C $source apply --index "$dir/history-at-draw-$variant.patch"
    if ($LASTEXITCODE) { throw "Cannot apply $variant caption History timing" }
    & $env:GODOT_CONSOLE_PATH --headless --path $source --import
    if ($LASTEXITCODE) { throw "Import failed $variant" }
    [IO.File]::WriteAllBytes("$source/project.godot",$originalProject)
    Push-Location $source
    try {
        & pwsh -NoProfile -File ./tools/testing/Invoke-WindowsExportValidation.ps1 -TemplatesArchive "$env:RUNNER_TEMP/startup-templates.tpz"
        if ($LASTEXITCODE) { throw "Export validation failed $variant" }
    } finally { Pop-Location }
}
$orders = @('current,candidate','candidate,current')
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
        $events = @(Get-Content "$out/game.log" | Where-Object { $_ -match '^HISTORY_DRAW ' })
        if ($events.Count -lt 1) { throw "No caption History trace in $trial" }
        $summary = [ordered]@{trial=$trial;history=$events[0];commit=$r.source_commit; executable=$r.executable_sha256; pack=$r.pck_sha256; title_ms=$r.launch_to_title_observed_ms; action_ms=$r.launch_to_title_action_ms; click_caption_ms=$caption[0].invoke_to_caption_observed_ms; launch_caption_ms=$r.launch_to_title_action_ms + $caption[0].invoke_to_caption_observed_ms; line=$r.opening.line_id}
        Write-Output ("EXE_TRIAL " + ($summary | ConvertTo-Json -Compress))
        Remove-Item -Recurse -Force -LiteralPath "$out/package"
    }
}
