$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName WindowsBase
$fixture = (Resolve-Path 'tests/manual/issuer-title-profile').Path
$work = Join-Path $env:RUNNER_TEMP 'matched-player'
New-Item -ItemType Directory -Path $work | Out-Null
foreach ($version in 'base','row','tabs') {
    $receipts = Join-Path $env:RUNNER_TEMP "receipts/$version"
    $archives = @(Get-ChildItem $receipts -Recurse -File -Filter DWM-windows-x86_64-validation.zip)
    if ($archives.Count -ne 1) { throw "Expected one export in $receipts" }
    $archive = $archives[0]
    $receipt = Get-Content (Join-Path $archive.DirectoryName 'validation.json') -Raw | ConvertFrom-Json
    $allowed = if ($version -eq 'base') { @('86604a57b7b52f82a42046539766ea36ff4fe3f6') } elseif ($version -eq 'row') { @('0f4be90562b1623a55b139662f70d5a521788c95','92cb60df2bee55c335ac5e86f44cd8483c8eeee6') } else { @('f50e9b9462262854849440b033ae98aaeb90e02f','5e123ba06567981ed21c3d7273faed29d70a0199') }
    if (-not $receipt.ok -or $receipt.commit -notin $allowed -or (Get-FileHash $archive.FullName).Hash -ne $receipt.archive.sha256) { throw "Archive receipt mismatch for $version ($($receipt.commit))" }
    $dest = Join-Path $work $version
    Expand-Archive $archive.FullName $dest
    foreach ($record in $receipt.files) {
        if ((Get-FileHash (Join-Path $dest $record.path)).Hash -ne $record.sha256) { throw "File checksum mismatch in $version" }
    }
    $proof = @{version=$version; commit=$receipt.commit; archive=$receipt.archive.sha256; pack_bytes=(Get-Item "$dest/DWM.pck").Length; executable=(Get-FileHash "$dest/DWM.exe").Hash}
    Write-Output ('BUILD ' + ($proof | ConvertTo-Json -Compress))
}

$probe = (Resolve-Path 'tests/manual/gallery-first-frame.gd').Path
$env:GALLERY_LABELS = (Resolve-Path 'tests/manual/gallery-labels.json').Path
Get-ChildItem "$work/base" -Filter '*gd_libvgm*.dll' -Recurse | Copy-Item -Destination (Split-Path $env:GODOT_CONSOLE_PATH) -Force
$labels=Get-Content -Raw tests/manual/gallery-labels.json | ConvertFrom-Json -AsHashtable
foreach ($pair in 0..6) {
    $orders=@('base-en row-en tabs-ja tabs-en row-ja base-ja','row-en tabs-en base-en base-ja tabs-ja row-ja','tabs-en base-ja row-en row-ja base-en tabs-ja','base-ja row-ja tabs-en tabs-ja row-en base-en','row-ja tabs-ja base-ja base-en tabs-en row-en','tabs-ja base-en row-ja row-en base-ja tabs-en')
    foreach ($condition in $orders[($pair%6)].Split(' ')) {
        $version,$locale=$condition.Split('-')
        $l=$labels[$locale]
        $active = Join-Path $work 'active'
        Move-Item (Join-Path $work $version) $active
        $player = Join-Path $work 'player'
        $dir = Join-Path $player 'appdata/Godot/app_userdata/DWM'
        New-Item -ItemType Directory -Force -Path $dir,"$player/local" | Out-Null
        Copy-Item "$fixture/*" $dir -Recurse -Exclude '*.ja'
        if ($locale -eq 'ja') {
            foreach ($f in 'profile.json','profile.json.bak') { Copy-Item "$fixture/$f.ja" "$dir/$f" -Force }
        }
        $hashBefore=(Get-FileHash "$dir/profile.json").Hash
        $start = [Diagnostics.ProcessStartInfo]::new()
        $start.FileName = $env:GODOT_CONSOLE_PATH
        $start.WorkingDirectory = $active
        $start.UseShellExecute = $false
        foreach ($arg in '--main-pack',"$active/DWM.pck",'--script',$probe,'--windowed','--rendering-method','gl_compatibility','--audio-driver','Dummy','--accessibility','always','--log-file',"$player/godot.log") { $start.ArgumentList.Add($arg) }
        $start.Environment['APPDATA'] = "$player/appdata"
        $start.Environment['LOCALAPPDATA'] = "$player/local"

        $start.Environment['TEST_LOCALE'] = $locale
        $child = [Diagnostics.Process]::Start($start)
        try {
            if (-not $child.WaitForExit(90000)) { $child.Kill($true); throw 'Gallery run timed out' }
            $log = Get-Content "$player/godot.log"
            $result = @($log | Where-Object { $_ -match '^GALLERY ' })
            if ($child.ExitCode -ne 0 -or $result.Count -ne 1 -or ($log -match 'SCRIPT ERROR:|^ERROR:')) {
                $log | Select-Object -Last 35
                throw "Gallery run failed for $condition"
            }
            foreach ($f in 'saves/slot_1.json','desktop-issuer-root.json') {
                if ((Get-FileHash "$dir/$f").Hash -ne (Get-FileHash "$fixture/$f").Hash) {throw "Modified $f"}
            }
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
