$ErrorActionPreference = 'Stop'
$work = Join-Path $env:RUNNER_TEMP 'matched-player'
New-Item -ItemType Directory -Path $work | Out-Null
foreach ($version in 'base','parent','draft') {
    $receipts = Join-Path $env:RUNNER_TEMP "receipts/$version"
    $archives = @(Get-ChildItem $receipts -Recurse -File -Filter DWM-windows-x86_64-validation.zip)
    if ($archives.Count -ne 1) { throw "Expected one export in $receipts" }
    $archive = $archives[0]
    $receipt = Get-Content (Join-Path $archive.DirectoryName 'validation.json') -Raw | ConvertFrom-Json
    $allowed = if ($version -eq 'base') { '86604a57b7b52f82a42046539766ea36ff4fe3f6' } elseif ($version -eq 'parent') { 'a9960af92c591ba0a1c35c1d2cbb316fb31d2a17' } else { '58a4291c2288d871b3e19c59809709610e841686' }
    if (-not $receipt.ok -or $receipt.commit -notin $allowed -or (Get-FileHash $archive.FullName).Hash -ne $receipt.archive.sha256) { throw "Archive receipt mismatch for $version ($($receipt.commit))" }
    $dest = Join-Path $work $version
    Expand-Archive $archive.FullName $dest
    foreach ($record in $receipt.files) {
        if ((Get-FileHash (Join-Path $dest $record.path)).Hash -ne $record.sha256) { throw "File checksum mismatch in $version" }
    }
    $proof = @{version=$version; commit=$receipt.commit; archive=$receipt.archive.sha256; pack_bytes=(Get-Item "$dest/DWM.pck").Length; executable=(Get-FileHash "$dest/DWM.exe").Hash}
    Write-Output ('BUILD ' + ($proof | ConvertTo-Json -Compress))
}

$probes=(Resolve-Path 'tests/manual/backup-mode-switch').Path
$fixture=(Resolve-Path 'tests/manual/issuer-title-profile').Path
New-Item -ItemType Directory "$work/results" | Out-Null
Get-ChildItem "$work/base" -Filter '*gd_libvgm*.dll' -Recurse | Copy-Item -Destination (Split-Path $env:GODOT_CONSOLE_PATH) -Force
foreach ($pair in 1..6) {
    $order = @('base parent draft','parent draft base','draft base parent','draft parent base','parent base draft','base draft parent')[$pair-1].Split(' ')
    foreach ($version in $order) {
        $active=Join-Path $work 'active'
        Move-Item "$work/$version" $active
        foreach ($case in 'day1','full','dual') {
            $player="$work/player-$pair-$version-$case"
            $data="$player/appdata/Godot/app_userdata/DWM"
            New-Item -ItemType Directory -Force -Path $data,"$player/local" | Out-Null
            if ($case -ne 'day1') {
                Copy-Item "$fixture/*" $data -Recurse -Exclude '*.ja'
                if ($case -ne 'day1') {
                    Copy-Item 'tests/manual/scene-save-drawer/slots/slot_*.json' "$data/saves/" -Force
                }
                if ($case -eq 'dual') {
        foreach ($name in 'profile.json','profile.json.bak') {
            $profile=Get-Content -Raw "$data/$name" | ConvertFrom-Json -AsHashtable
            $profile.preferences.language.primary_locale_id='ja'
            $profile.preferences.language.secondary_locale_id='en'
            $profile.preferences.language.dual_enabled=$true
            $profile | ConvertTo-Json -Depth 64 -Compress | Set-Content -Encoding utf8NoBOM "$data/$name"
        }
    }
                $before=@(Get-ChildItem "$data/saves/slot_*.json" | Sort-Object Name | Get-FileHash | ForEach-Object Hash)
            }
            $label = $version
            $log="$work/results/$case-$label-$pair.log"
            $start=[Diagnostics.ProcessStartInfo]::new()
            $start.FileName=$env:GODOT_CONSOLE_PATH
            $start.WorkingDirectory=$active
            $start.UseShellExecute=$false
            foreach ($arg in '--main-pack',"$active/DWM.pck",'--script',"$probes/save.gd",'--windowed','--rendering-method','gl_compatibility','--audio-driver','Dummy','--log-file',$log) { $start.ArgumentList.Add($arg) }
            $start.Environment['APPDATA']="$player/appdata"
            $start.Environment['LOCALAPPDATA']="$player/local"
            $start.Environment['HISTORY_DAY']=if ($case -eq 'day1') {'1'} else {'7'}
            Write-Output "SAMPLE $case $label $pair"
            $start.RedirectStandardOutput=$true
            $child=[Diagnostics.Process]::Start($start)
            $drain=$child.StandardOutput.ReadToEndAsync()
            try {
                if (-not $child.WaitForExit(90000)) { $child.Kill($true); throw "Timeout $case $version" }
                $lines=Get-Content $log
                if ($child.ExitCode -ne 0 -or ($lines -match '^ERROR:|SCRIPT ERROR:')) { $lines | Select-Object -Last 32; throw "Failed $case $version" }
                if (@($lines -match '^MODE ').Count -ne 10) {throw 'Missing samples'}
                if ($case -ne 'day1') {
                    $after=@(Get-ChildItem "$data/saves/slot_*.json" | Sort-Object Name | Get-FileHash | ForEach-Object Hash)
                    if (($before -join ',') -ne ($after -join ',')) {throw 'Manual slots changed'}
                    Add-Content $log 'Verified original manual slot bytes'
                }
            } finally { $child.Dispose() }
        }
        Move-Item $active "$work/$version"
    }
}

$archive=Join-Path $work 'rows.zip'
Compress-Archive -Path "$work/results/*.log" -DestinationPath $archive
$data=[Convert]::ToBase64String([IO.File]::ReadAllBytes($archive))
for ($i=0;$i -lt $data.Length;$i+=2048) {
    Write-Output ('ROWZIP '+$data.Substring($i,[Math]::Min(2048,$data.Length-$i)))
}
