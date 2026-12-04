$ErrorActionPreference = 'Stop'
$work = Join-Path $env:RUNNER_TEMP 'matched-player'
New-Item -ItemType Directory -Path $work | Out-Null
$probes=(Resolve-Path 'tools/player_latency/slot-occupancy').Path
$fixture=Join-Path $probes 'fixture'
$active=(Get-Location).Path
$target=Join-Path $active 'scripts/validation/CanonicalJsonWriter.gd'
$importLog=Join-Path $work 'import.log'
& $env:GODOT_CONSOLE_PATH --headless --path $active --import --log-file $importLog
if ($LASTEXITCODE -ne 0) { throw 'Godot project import failed' }
New-Item -ItemType Directory "$work/results" | Out-Null
foreach ($pair in 1..3) {
    $order = if ($pair % 2) { @('base','draft') } else { @('draft','base') }
    foreach ($version in $order) {
        $inputFile=Join-Path $probes "$version.txt"
        [IO.File]::WriteAllText($target, [IO.File]::ReadAllText($inputFile).Replace("`r`n","`n"), [Text.UTF8Encoding]::new($false))
        $expected=if($version -eq 'base') { 'f6b2a5b88125467f00cc8081329f1e6df098ece26279b2d20321cc4ce76c77c0' } else { 'd4e5f0a1fbc013eb558db88320f917e644d253c060d9b20e815b5710435025b3' }
        if ((Get-FileHash -LiteralPath $target).Hash -ne $expected) {throw 'CanonicalJsonWriter source hash mismatch'}
        $cases = @('7-1','7-7')
        foreach ($case in $cases) {
            $day, $preopen = $case.Split('-')
            $player="$work/player-$pair-$version-$case"
            $data="$player/appdata/Godot/app_userdata/DWM"
            New-Item -ItemType Directory -Force -Path $data,"$player/local" | Out-Null
            if ($day -eq '7') {
                Copy-Item "$fixture/*" $data -Recurse -Exclude '*.ja'
                $source=[IO.File]::ReadAllText("$data/saves/slot_1.json")
                for ($slot=2; $slot -le [int]$preopen; $slot++) {
                    $copy=$source.Replace('"slot_id":1',('"slot_id":'+$slot))
                    if (($copy|ConvertFrom-Json).slot_id -ne $slot) {throw 'Fixture slot substitution failed'}
                    [IO.File]::WriteAllText("$data/saves/slot_$slot.json",$copy,[Text.UTF8Encoding]::new($false))
                }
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
            $start.Environment['SLOT_COUNT']=$preopen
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
