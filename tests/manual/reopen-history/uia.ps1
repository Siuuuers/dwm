$ErrorActionPreference='Stop'
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
$fixture=(Resolve-Path 'tests/manual/issuer-title-profile').Path
$probe=(Resolve-Path 'tests/manual/reopen-history/history.gd').Path
$work=Join-Path $env:RUNNER_TEMP 'matched-player'
foreach ($locale in 'en','dual') {
$reference=@{}
foreach ($version in 'base','draft') {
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
            $game=Get-Process -Id $info.pid
            $window=[Windows.Automation.AutomationElement]::FromHandle($game.MainWindowHandle)
            $nodes=$window.FindAll([Windows.Automation.TreeScope]::Descendants,[Windows.Automation.Condition]::TrueCondition)
            $values=[Collections.Generic.HashSet[string]]::new()
            $actions=@()
            foreach ($node in $nodes) {
                $current=$node.Current
                if (([string]$current.Name).TrimEnd() -ceq $info.close -and $current.IsEnabled -and !$current.IsOffscreen) {
                    $invoke=$null
                    if ($node.TryGetCurrentPattern([Windows.Automation.InvokePattern]::Pattern,[ref]$invoke)) {$actions+= $invoke}
                }
            }
            $scopeCondition=[Windows.Automation.PropertyCondition]::new([Windows.Automation.AutomationElement]::NameProperty,[string]$info.scroll_name)
            $scopes=$window.FindAll([Windows.Automation.TreeScope]::Descendants,$scopeCondition)
            $scopeCount=0
            foreach ($scope in $scopes) {
                $descendants=$scope.FindAll([Windows.Automation.TreeScope]::Descendants,[Windows.Automation.Condition]::TrueCondition)
                $branchValues=[Collections.Generic.HashSet[string]]::new()
                foreach ($node in $descendants) {
                    [void]$branchValues.Add(([string]$node.Current.Name).Trim())
                    $pattern=$null
                    if ($node.TryGetCurrentPattern([Windows.Automation.TextPattern]::Pattern,[ref]$pattern)) {
                        [void]$branchValues.Add($pattern.DocumentRange.GetText(-1).Trim())
                    }
                }
                if (@($info.rows | Where-Object {$branchValues.Contains(([string]$_[2]).Trim())}).Count -gt 0) {
                    $scopeCount++
                    $values=$branchValues
                }
            }
            $matches=@(foreach ($row in $info.rows) {if ($values.Contains(([string]$row[2]).Trim())) {$row[0]}})
            Write-Output ("ACCESS " + (@{version=$version; locale=$locale; position=$info.position; trial=$trial; rows=$matches; count=$matches.Count; close=$actions.Count; scopes=$scopeCount; expected=$info.expected} |ConvertTo-Json -Depth 5 -Compress))
            if ($scopeCount -ne 1 -or $info.expected.Count -lt 1) {throw "Expected one named History scroll view with fully visible captions, scopes=$scopeCount expected=$($info.expected.Count)"}
            foreach ($expected in $info.expected) {
                if ($expected -notin $matches) {throw "Missing fully visible caption $expected"}
            }
            if ($actions.Count -ne 1) {throw "Expected one visible Close action for $version $trial"}
            if ($matches.Count -eq 0) {throw "No caption text was available through UI Automation"}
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
