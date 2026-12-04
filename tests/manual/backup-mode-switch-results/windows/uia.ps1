$ErrorActionPreference='Stop'
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
$fixture=(Resolve-Path 'tests/manual/issuer-title-profile').Path
$probe=(Resolve-Path 'tests/manual/backup-mode-switch/save.gd').Path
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
    Copy-Item 'tests/manual/scene-save-drawer/slots/slot_*.json' "$data/saves/" -Force
    $before=@(Get-ChildItem "$data/saves/slot_*.json" | Sort-Object Name | Get-FileHash | ForEach-Object Hash)
    $start=[Diagnostics.ProcessStartInfo]::new()
    $start.FileName=$env:GODOT_CONSOLE_PATH
    $start.WorkingDirectory=$active
    $start.UseShellExecute=$false
    foreach ($arg in '--main-pack',"$active/DWM.pck",'--script',$probe,'--windowed','--accessibility','always','--rendering-method','gl_compatibility','--audio-driver','Dummy','--log-file',"$player/check.log") { $start.ArgumentList.Add($arg) }
    $start.Environment['APPDATA']="$player/appdata"
    $start.Environment['LOCALAPPDATA']="$player/local"
    $start.Environment['HISTORY_DAY']='7'
    $start.Environment['DRAWER_UIA']=$player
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
                    if (([string]$current.Name).TrimEnd() -ceq $info.target -and $current.IsEnabled -and !$current.IsOffscreen) {
                        $invoke=$null
                        if ($node.TryGetCurrentPattern([Windows.Automation.InvokePattern]::Pattern,[ref]$invoke)) {$actions+= $invoke}
                    }
                }
                $matches=@(foreach ($name in $info.expected) {if ($values.Contains(([string]$name).Trim())) {$name}})
                if ($actions.Count -eq 1 -and $matches.Count -eq 9) {break}
                Start-Sleep -Milliseconds 100
            } while ($nativeClock.Elapsed.TotalSeconds -lt 8)
            Write-Output ("ACCESS " + (@{version=$version; locale=$locale; trial=$trial; labels=$matches; invokable=$actions.Count; target=$info.target; expected=$info.expected; polls=$polls} |ConvertTo-Json -Depth 5 -Compress))
            if ($actions.Count -ne 1 -or $matches.Count -ne 9) {throw "Expected all nine slot labels and one invokable mode control for $version"}
            if ($version -eq 'base' -and $trial -eq 0) {$reference=$matches -join '|'}
            if (($matches -join '|') -ne $reference) {throw 'Native slot labels changed'}
            $actions[0].Invoke()
        }
        if (!$child.WaitForExit(30000) -or $child.ExitCode -ne 0) {throw "UIA mode switch failed on $version"}
        $after=@(Get-ChildItem "$data/saves/slot_*.json" | Sort-Object Name | Get-FileHash | ForEach-Object Hash)
        if (($before -join ',') -ne ($after -join ',')) {throw 'Manual slots changed'}
    } finally {
        if (!$child.HasExited) { $child.Kill($true) }
        $child.Dispose()
    }
}
}
