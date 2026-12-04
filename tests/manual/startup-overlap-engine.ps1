$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName WindowsBase
$archiveProfile = $env:PROFILE_CASE -eq 'archive'
$fixtureName = if ($archiveProfile) { 'issuer-title-profile' } else { 'empty-gallery-profile' }
$fixture = (Resolve-Path "tests/manual/$fixtureName").Path
$work = Join-Path $env:RUNNER_TEMP 'matched-player'
New-Item -ItemType Directory -Path $work | Out-Null
foreach ($version in 'base','draft','prefetch') {
    $receipts = Join-Path $env:RUNNER_TEMP "receipts/$version"
    $archives = @(Get-ChildItem $receipts -Recurse -File -Filter DWM-windows-x86_64-validation.zip)
    if ($archives.Count -ne 1) { throw "Expected one export in $receipts" }
    $archive = $archives[0]
    $receipt = Get-Content (Join-Path $archive.DirectoryName 'validation.json') -Raw | ConvertFrom-Json
    $allowed = if ($version -eq 'base') { @('86604a57b7b52f82a42046539766ea36ff4fe3f6') } elseif ($version -eq 'prefetch') { @('010c1d62227c33aadba4300a955de5b073d31939') } else { @('e73df75081e28296402004410e14aeae221bb1af') }
    if (-not $receipt.ok -or $receipt.commit -notin $allowed -or (Get-FileHash $archive.FullName).Hash -ne $receipt.archive.sha256) { throw "Archive receipt mismatch for $version ($($receipt.commit))" }
    $dest = Join-Path $work $version
    Expand-Archive $archive.FullName $dest
    foreach ($record in $receipt.files) {
        if ((Get-FileHash (Join-Path $dest $record.path)).Hash -ne $record.sha256) { throw "File checksum mismatch in $version" }
    }
    $proof = @{version=$version; commit=$receipt.commit; archive=$receipt.archive.sha256; pack_bytes=(Get-Item "$dest/DWM.pck").Length; executable=(Get-FileHash "$dest/DWM.exe").Hash}
    Write-Output ('BUILD ' + ($proof | ConvertTo-Json -Compress))
}

$probe = (Resolve-Path 'tests/manual/gallery-return.gd').Path
$env:GALLERY_LABELS = (Resolve-Path 'tests/manual/gallery-labels.json').Path
Get-ChildItem "$work/base" -Filter '*gd_libvgm*.dll' -Recurse | Copy-Item -Destination (Split-Path $env:GODOT_CONSOLE_PATH) -Force
$labels=Get-Content -Raw tests/manual/gallery-labels.json | ConvertFrom-Json -AsHashtable
foreach ($pair in 0..6) {
    $orders=@('base-en draft-en prefetch-ja prefetch-en draft-ja base-ja','draft-en prefetch-en base-en base-ja prefetch-ja draft-ja','prefetch-en base-ja draft-en draft-ja base-en prefetch-ja','base-ja draft-ja prefetch-en prefetch-ja draft-en base-en','draft-ja prefetch-ja base-ja base-en prefetch-en draft-en','prefetch-ja base-en draft-ja draft-en base-ja prefetch-en')
    foreach ($condition in $orders[($pair%6)].Split(' ')) {
        $version,$locale=$condition.Split('-')
        $l=$labels[$locale]
        $active = Join-Path $work 'active'
        Move-Item (Join-Path $work $version) $active
        $player = Join-Path $work 'player'
        $dir = Join-Path $player 'appdata/Godot/app_userdata/DWM'
        New-Item -ItemType Directory -Force -Path $dir,"$player/local" | Out-Null
        if ($archiveProfile) {
            Copy-Item "$fixture/*" $dir -Recurse -Exclude '*.ja'
            if ($locale -eq 'ja') {
                foreach ($f in 'profile.json','profile.json.bak') { Copy-Item "$fixture/$f.ja" "$dir/$f" -Force }
            }
        } else {
            foreach ($f in 'profile.json','profile.json.bak') { Copy-Item "$fixture/$locale.json" "$dir/$f" }
        }
        $backupHash=(Get-FileHash "$dir/profile.json.bak").Hash
        $hashBefore=(Get-FileHash "$dir/profile.json").Hash
        $start = [Diagnostics.ProcessStartInfo]::new()
        $start.FileName = $env:GODOT_CONSOLE_PATH
        $start.WorkingDirectory = $active
        $start.UseShellExecute = $false
        foreach ($arg in '--main-pack',"$active/DWM.pck",'--script',$probe,'--windowed','--rendering-method','gl_compatibility','--audio-driver','Dummy','--accessibility','always','--log-file',"$player/godot.log") { $start.ArgumentList.Add($arg) }
        $start.Environment['APPDATA'] = "$player/appdata"
        $start.Environment['LOCALAPPDATA'] = "$player/local"

        $start.Environment['TEST_LOCALE'] = $locale
        if ($pair -eq 0 -and $locale -eq 'en') { $start.Environment['EVENT_AUDIT'] = '1' }
        $child = [Diagnostics.Process]::Start($start)
        try {
            if (-not $child.WaitForExit(90000)) { $child.Kill($true); throw 'Gallery run timed out' }
            $log = Get-Content "$player/godot.log"
            $result = @($log | Where-Object { $_ -match '^GALLERY ' })
            if ($child.ExitCode -ne 0 -or $result.Count -ne 1 -or ($log -match 'SCRIPT ERROR:|^ERROR:')) {
                $log | Select-Object -Last 35
                throw "Gallery run failed for $condition"
            }
            if ($archiveProfile) {
                foreach ($f in 'saves/slot_1.json','desktop-issuer-root.json') {
                    if ((Get-FileHash "$dir/$f").Hash -ne (Get-FileHash "$fixture/$f").Hash) {throw "Modified $f"}
                }
            } elseif (Test-Path "$dir/saves/slot_1.json") {throw 'Unexpected save'}
            if ($backupHash -ne (Get-FileHash "$dir/profile.json.bak").Hash) {throw 'Backup profile changed'}
            if ($hashBefore -ne (Get-FileHash "$dir/profile.json").Hash) {throw 'Profile changed'}
            $r=$result[0].Substring(8) | ConvertFrom-Json -AsHashtable
            $r['pair']=$pair
            $r['build']=$version
            Write-Output ('RETURN ' + ($r | ConvertTo-Json -Depth 6 -Compress))
        } finally { $child.Dispose() }
        Move-Item $player (Join-Path $work "player-$pair-$condition")
        Move-Item $active (Join-Path $work $version)
    }
}
