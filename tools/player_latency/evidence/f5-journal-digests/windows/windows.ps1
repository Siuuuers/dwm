$ErrorActionPreference = 'Stop'
$work = Join-Path $env:RUNNER_TEMP 'matched-player'
New-Item -ItemType Directory -Path $work | Out-Null
$probes=(Resolve-Path 'tools/player_latency/journal-digests').Path
$fixture=Join-Path $probes 'fixture'
$active=(Get-Location).Path
$target=Join-Path $active 'scripts/infrastructure/save/CheckpointJournal.gd'
$importLog=Join-Path $work 'import.log'
& $env:GODOT_CONSOLE_PATH --headless --path $active --import --log-file $importLog
if ($LASTEXITCODE -ne 0) { throw 'Godot project import failed' }
New-Item -ItemType Directory "$work/results" | Out-Null
foreach ($pair in 1..3) {
    $order = if ($pair % 2) { @('base','draft') } else { @('draft','base') }
    foreach ($version in $order) {
        $inputFile=Join-Path $probes "$version.txt"
        Copy-Item -LiteralPath $inputFile -Destination $target -Force
        $expected=if($version -eq 'base') { 'c9725c3e6b1a43fab1256a8839daadf2b1269cd7a92b2a0d7152495dda80446e' } else { 'bf735432c0cbf9fc3b86db385763b88814be5c75db29824a581bd6773faffd0b' }
        if ((Get-FileHash -LiteralPath $target).Hash -ne $expected) {throw 'Journal source hash mismatch'}
        $cases = @('1-0','7-0')
        foreach ($case in $cases) {
            $day, $preopen = $case.Split('-')
            $player="$work/player-$pair-$version-$case"
            $data="$player/appdata/Godot/app_userdata/DWM"
            New-Item -ItemType Directory -Force -Path $data,"$player/local" | Out-Null
            if ($day -eq '7') {
                Copy-Item "$fixture/*" $data -Recurse -Exclude '*.ja'
                $before=@(Get-ChildItem "$data/saves/slot_*.json" | Sort-Object Name | Get-FileHash | ForEach-Object Hash)
            }
            $label = if ($version -eq 'draft') { 'candidate' } else { 'base' }
            $log="$work/results/$case-$label-$pair.log"
            $start=[Diagnostics.ProcessStartInfo]::new()
            $start.FileName=$env:GODOT_CONSOLE_PATH
            $start.WorkingDirectory=$active
            $start.UseShellExecute=$false
            foreach ($arg in '--path',$active,'--script',"$probes/save.gd",'--windowed','--rendering-method','gl_compatibility','--audio-driver','Dummy','--log-file',$log) { $start.ArgumentList.Add($arg) }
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
                if (@($lines -match '^SAVE ').Count -ne 4) {throw 'Missing samples'}
                if ($day -eq '7') {
                    $after=@(Get-ChildItem "$data/saves/slot_*.json" | Sort-Object Name | Get-FileHash | ForEach-Object Hash)
                    if (($before -join ',') -ne ($after -join ',')) {throw 'Manual slots changed'}
                    Add-Content $log 'Verified original manual slot bytes'
                }
            } finally { $child.Dispose() }
        }

    }
}
