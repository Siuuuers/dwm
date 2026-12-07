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
foreach ($variant in 'master','five') {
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
function Invoke-Trial($variant, $mode, $trial, $userFolder, $extraArguments) {
    $source = "$env:RUNNER_TEMP/game-$variant"
    $export = "$source/.godot/ci/windows-export"
    $receipt = Get-Content "$export/validation.json" -Raw | ConvertFrom-Json
    $out = "$env:RUNNER_TEMP/result-$trial"
    Write-Output "START_EXE_TRIAL $trial"
    & pwsh -NoProfile -File "$source/tools/testing/Invoke-ExportedGameplay.ps1" -Mode $mode -ArchivePath "$export/$($receipt.archive.file)" -ExpectedArchiveSha256 $receipt.archive.sha256 -ExpectedCommit $receipt.commit -UserRoot $userFolder -OutputPath $out -EarlyTitleAction -Accessibility Always -Renderer ProjectDefault -Audio Dummy @extraArguments
    if ($LASTEXITCODE) { throw "Executable journey failed for $trial" }
    $r = Get-Content "$out/result.json" -Raw | ConvertFrom-Json
    if (-not $r.ok -or -not $r.clean_player_exit -or $r.forced_cleanup) { throw "Incomplete executable journey $trial" }
    Remove-Item -Recurse -Force -LiteralPath "$out/package"
}
$userFolder = "$env:RUNNER_TEMP/master-player-profile"
Invoke-Trial master Capability master-cap "$env:RUNNER_TEMP/user-master-cap" @()
Invoke-Trial master Create master-save $userFolder @('-CapabilityReceipt', "$env:RUNNER_TEMP/result-master-cap/result.json")
$creatorOutput = "$env:RUNNER_TEMP/result-master-save"
$creator = Get-Content "$creatorOutput/result.json" -Raw | ConvertFrom-Json
$masterExport = Get-Content "$env:RUNNER_TEMP/game-master/.godot/ci/windows-export/validation.json" -Raw | ConvertFrom-Json
$fiveExport = Get-Content "$env:RUNNER_TEMP/game-five/.godot/ci/windows-export/validation.json" -Raw | ConvertFrom-Json
$masterPck = ($masterExport.files | Where-Object { $_.path -ceq 'DWM.pck' }).sha256
$fivePck = ($fiveExport.files | Where-Object { $_.path -ceq 'DWM.pck' }).sha256
if ($creator.source_commit -cne $master -or $creator.archive_sha256 -cne $masterExport.archive.sha256 -or $creator.pck_sha256 -cne $masterPck -or $creator.pck_sha256 -ceq $fivePck) {
    throw 'Wrong creator or reader package for the upgrade check'
}
# The external same-build probe normally pins creator and reader to one archive.
# Pin the creator independently for this directed upgrade case.
$probe = "$env:RUNNER_TEMP/game-five/tools/testing/Invoke-ExportedGameplay.ps1"
$original = [IO.File]::ReadAllText($probe)
$anchor = '$r.archive_sha256 -ceq $result.archive_sha256 -and $r.source_commit -ceq $result.source_commit'
if (-not $original.Contains($anchor)) { throw 'Could not locate creator package pin' }
$expected = '$r.archive_sha256 -ceq $env:UPGRADE_CREATOR_ARCHIVE -and $r.source_commit -ceq $env:UPGRADE_CREATOR_COMMIT'
[IO.File]::WriteAllText($probe, $original.Replace($anchor,$expected))
$env:UPGRADE_CREATOR_ARCHIVE = $masterExport.archive.sha256
$env:UPGRADE_CREATOR_COMMIT = $master
Invoke-Trial five Load upgraded-save $userFolder @('-CreatorReceipt', "$creatorOutput/result.json")
$reader = Get-Content "$env:RUNNER_TEMP/result-upgraded-save/result.json" -Raw | ConvertFrom-Json
if (-not $reader.restored_checkpoint_matches -or $reader.pck_sha256 -cne $fivePck) { throw 'Missing verified upgraded checkpoint' }
$proof = [ordered]@{creator=$creator.source_commit; reader=$reader.source_commit; old_pack=$creator.pck_sha256; new_pack=$reader.pck_sha256; slot_sha256=$creator.source_slot_sha256; profile_sha256=$creator.source_profile_sha256; line=$reader.opening.line_id; restored=$reader.restored_checkpoint_matches; clean_exit=$reader.clean_player_exit}
Write-Output ("EXE_UPGRADE " + ($proof | ConvertTo-Json -Compress))
