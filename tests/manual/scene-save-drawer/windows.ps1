$ErrorActionPreference = 'Stop'
$work = Join-Path $env:RUNNER_TEMP 'matched-player'
New-Item -ItemType Directory -Path $work | Out-Null
foreach ($version in 'base','draft') {
    $receipts = Join-Path $env:RUNNER_TEMP "receipts/$version"
    $archives = @(Get-ChildItem $receipts -Recurse -File -Filter DWM-windows-x86_64-validation.zip)
    if ($archives.Count -ne 1) { throw "Expected one export in $receipts" }
    $archive = $archives[0]
    $receipt = Get-Content (Join-Path $archive.DirectoryName 'validation.json') -Raw | ConvertFrom-Json
    $allowed = if ($version -eq 'base') { '86604a57b7b52f82a42046539766ea36ff4fe3f6' } else { '5575f79afafdd976550eeec0e8986222a721b965' }
    if (-not $receipt.ok -or $receipt.commit -notin $allowed -or (Get-FileHash $archive.FullName).Hash -ne $receipt.archive.sha256) { throw "Archive receipt mismatch for $version ($($receipt.commit))" }
    $dest = Join-Path $work $version
    Expand-Archive $archive.FullName $dest
    foreach ($record in $receipt.files) {
        if ((Get-FileHash (Join-Path $dest $record.path)).Hash -ne $record.sha256) { throw "File checksum mismatch in $version" }
    }
    $proof = @{version=$version; commit=$receipt.commit; archive=$receipt.archive.sha256; pack_bytes=(Get-Item "$dest/DWM.pck").Length; executable=(Get-FileHash "$dest/DWM.exe").Hash}
    Write-Output ('BUILD ' + ($proof | ConvertTo-Json -Compress))
}

$probes=(Resolve-Path 'tests/manual/scene-save-drawer').Path
$fixture=(Resolve-Path 'tests/manual/issuer-title-profile').Path
New-Item -ItemType Directory "$work/results" | Out-Null
Get-ChildItem "$work/base" -Filter '*gd_libvgm*.dll' -Recurse | Copy-Item -Destination (Split-Path $env:GODOT_CONSOLE_PATH) -Force
foreach ($pair in 1..4) {
    $order = if ($pair % 2) { @('base','draft') } else { @('draft','base') }
    foreach ($version in $order) {
        $active=Join-Path $work 'active'
        Move-Item "$work/$version" $active
        $cases=@('en','dual')
        foreach ($case in $cases) {
            $day='7'
            $preopen='0'
            $player="$work/player-$pair-$version-$case"
            $data="$player/appdata/Godot/app_userdata/DWM"
            New-Item -ItemType Directory -Force -Path $data,"$player/local" | Out-Null
            if ($day -eq '7') {
                Copy-Item "$fixture/*" $data -Recurse -Exclude '*.ja'
                if ($case -eq 'dual') {
                    foreach ($name in 'profile.json','profile.json.bak') {
                        $path=Join-Path $data $name
                        $profile=Get-Content $path -Raw | ConvertFrom-Json -AsHashtable -Depth 100
                        $profile.preferences.language.primary_locale_id='ja'
                        $profile.preferences.language.secondary_locale_id='en'
                        $profile.preferences.language.dual_enabled=$true
                        $profile | ConvertTo-Json -Depth 100 | Set-Content $path -Encoding utf8NoBOM
                    }
                }
                $before=@(Get-ChildItem "$data/saves/slot_*.json" | Sort-Object Name | Get-FileHash | ForEach-Object Hash)
            }
            $label = if ($version -eq 'draft') { 'candidate' } else { 'base' }
            $log="$work/results/$case-$label-$pair.log"
            $start=[Diagnostics.ProcessStartInfo]::new()
            $start.FileName=$env:GODOT_CONSOLE_PATH
            $start.WorkingDirectory=$active
            $start.UseShellExecute=$false
            foreach ($arg in '--main-pack',"$active/DWM.pck",'--script',"$probes/save.gd",'--windowed','--rendering-method','gl_compatibility','--audio-driver','Dummy','--log-file',$log) { $start.ArgumentList.Add($arg) }
            $start.Environment['APPDATA']="$player/appdata"
            $start.Environment['LOCALAPPDATA']="$player/local"
            $start.Environment['HISTORY_DAY']=$day
            $start.Environment['PREOPEN']=$preopen
            Write-Output "SAMPLE $case $label $pair"
            $child=[Diagnostics.Process]::Start($start)
            try {
                if (-not $child.WaitForExit(90000)) { $child.Kill($true); throw "Timeout $case $version" }
                $lines=Get-Content $log
                if ($child.ExitCode -ne 0 -or ($lines -match '^ERROR:|SCRIPT ERROR:')) { $lines | Select-Object -Last 32; throw "Failed $case $version" }
                if (@($lines -match '^CATEGORY ').Count -ne 14) {throw 'Missing samples'}
                if (@($lines -match '^FOCUS_MOVE ').Count -lt 14) {throw 'Missing focus moves'}
                if ($day -eq '7') {
                    $after=@(Get-ChildItem "$data/saves/slot_*.json" | Sort-Object Name | Get-FileHash | ForEach-Object Hash)
                    if (($before -join ',') -ne ($after -join ',')) {throw 'Manual slots changed'}
                    Add-Content $log 'Verified original manual slot bytes'
                }
            } finally { $child.Dispose() }
        }
        Move-Item $active "$work/$version"
    }
}
