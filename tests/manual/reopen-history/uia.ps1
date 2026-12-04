$ErrorActionPreference='Stop'
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
$fixture=(Resolve-Path 'tests/manual/issuer-title-profile').Path
$probe=(Resolve-Path 'tests/manual/reopen-history/history.gd').Path
$work=Join-Path $env:RUNNER_TEMP 'matched-player'
foreach ($locale in 'en','dual') {
$reference=@{}
foreach ($version in 'base','joint','draft') {
    $active=Join-Path $work $version
    $player=Join-Path $work "uia-$locale-$version"
    $data="$player/appdata/Godot/app_userdata/DWM"
    New-Item -ItemType Directory -Force -Path $data,"$player/local" | Out-Null
    Copy-Item "$fixture/*" $data -Recurse -Exclude '*.ja'
    if ($locale -eq 'dual') {
        foreach ($name in 'profile.json','profile.json.bak') {
            $profile=Get-Content -Raw "$data/$name" | ConvertFrom-Json -AsHashtable
            $profile.preferences.language.primary_locale_id='ja'
            $profile.preferences.language.secondary_locale_id='en'
            $profile.preferences.language.dual_enabled=$true
            $profile | ConvertTo-Json -Depth 64 -Compress | Set-Content -Encoding utf8NoBOM "$data/$name"
        }
    }
    $start=[Diagnostics.ProcessStartInfo]::new()
    $start.FileName=$env:GODOT_CONSOLE_PATH
    $start.WorkingDirectory=$active
    $start.UseShellExecute=$false
    foreach ($arg in '--main-pack',"$active/DWM.pck",'--script',$probe,'--windowed','--accessibility','always','--rendering-method','gl_compatibility','--audio-driver','Dummy','--log-file',"$player/check.log") { $start.ArgumentList.Add($arg) }
    $start.Environment['APPDATA']="$player/appdata"
    $start.Environment['LOCALAPPDATA']="$player/local"
    $start.Environment['HISTORY_DAY']='7'
    $start.Environment['HISTORY_UIA']=$player
    $child=[Diagnostics.Process]::Start($start)
    try {
        foreach ($trial in 0..3) {
            $clock=[Diagnostics.Stopwatch]::StartNew()
            while (!(Test-Path "$player/$trial.json")) {
                if ($clock.Elapsed.TotalSeconds -gt 60 -or $child.HasExited) {throw "Missing open $version $trial"}
                Start-Sleep -Milliseconds 100
            }
            $info=Get-Content -Raw "$player/$trial.json" | ConvertFrom-Json
            $nativeClock=[Diagnostics.Stopwatch]::StartNew()
            $polls=0
            do {
                $polls++
                $game=Get-Process -Id $info.pid
                $window=[Windows.Automation.AutomationElement]::FromHandle($game.MainWindowHandle)
                $nodes=$window.FindAll([Windows.Automation.TreeScope]::Descendants,[Windows.Automation.Condition]::TrueCondition)
                $values=[Collections.Generic.HashSet[string]]::new()
                $actions=@()
                foreach ($node in $nodes) {
                    $current=$node.Current
                    [void]$values.Add(([string]$current.Name).Trim())
                    $pattern=$null
                    if ($node.TryGetCurrentPattern([Windows.Automation.TextPattern]::Pattern,[ref]$pattern)) {
                        [void]$values.Add($pattern.DocumentRange.GetText(-1).Trim())
                    }
                    if (([string]$current.Name).TrimEnd() -ceq $info.close -and $current.IsEnabled -and !$current.IsOffscreen) {
                        $invoke=$null
                        if ($node.TryGetCurrentPattern([Windows.Automation.InvokePattern]::Pattern,[ref]$invoke)) {$actions+= $invoke}
                    }
                }
                $observed=@(foreach ($row in $info.rows) {if ($values.Contains(([string]$row[2]).Trim())) {$row[0]}})
                $matches=@(foreach ($name in $info.expected) {if ($name -in $observed) {$name}})
                if ($actions.Count -eq 1 -and $info.expected.Count -gt 0 -and $matches.Count -eq $info.expected.Count) {break}
                Start-Sleep -Milliseconds 100
            } while ($nativeClock.Elapsed.TotalSeconds -lt 8)
            Write-Output ("ACCESS " + (@{version=$version; locale=$locale; position=$info.position; trial=$trial; rows=$matches; count=$matches.Count; close=$actions.Count; expected=$info.expected; all_text_matches=$observed; polls=$polls; wait_ms=$nativeClock.ElapsedMilliseconds} |ConvertTo-Json -Depth 5 -Compress))
            if ($actions.Count -ne 1) {throw "Expected one visible Close action for $version $trial"}
            if ($matches.Count -eq 0 -or $matches.Count -ne $info.expected.Count) {throw "Missing a fully visible caption in the native window"}
            if ($version -eq 'base' -and $trial -lt 2) {$reference[$info.position]=$matches -join '|'}
            if (($matches -join '|') -ne $reference[$info.position]) {throw 'Native caption names changed'}
            $actions[0].Invoke()
        }
        if (!$child.WaitForExit(30000) -or $child.ExitCode -ne 0) {throw "UIA Close failed on $version"}
        if ((Get-FileHash "$data/saves/slot_1.json").Hash -ne (Get-FileHash "$fixture/saves/slot_1.json").Hash) {throw 'Manual slot changed'}
    } finally {
        if (!$child.HasExited) { $child.Kill($true) }
        $child.Dispose()
    }
}
if ($reference.top -eq $reference.bottom) {throw 'Scroll did not expose a different set of captions'}
}
