$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName WindowsBase
$fixture = (Resolve-Path 'tests/manual/large-title-profile').Path
$work = Join-Path $env:RUNNER_TEMP 'matched-player'
New-Item -ItemType Directory -Path $work | Out-Null
foreach ($version in 'base','draft') {
    $receipts = Join-Path $env:RUNNER_TEMP "receipts/$version"
    $archives = @(Get-ChildItem $receipts -Recurse -File -Filter DWM-windows-x86_64-validation.zip)
    if ($archives.Count -ne 1) { throw "Expected one export in $receipts" }
    $archive = $archives[0]
    $receipt = Get-Content (Join-Path $archive.DirectoryName 'validation.json') -Raw | ConvertFrom-Json
    $allowed = if ($version -eq 'base') { @('86604a57b7b52f82a42046539766ea36ff4fe3f6') } else { @('adeb41ed941b06412377b29b884bdb042ede8326','9192880e47f1fa020d28d9120c1a9c23433f8bac') }
    if (-not $receipt.ok -or $receipt.commit -notin $allowed -or (Get-FileHash $archive.FullName).Hash -ne $receipt.archive.sha256) { throw "Archive receipt mismatch for $version ($($receipt.commit))" }
    $dest = Join-Path $work $version
    Expand-Archive $archive.FullName $dest
    foreach ($record in $receipt.files) {
        if ((Get-FileHash (Join-Path $dest $record.path)).Hash -ne $record.sha256) { throw "File checksum mismatch in $version" }
    }
    $proof = @{version=$version; commit=$receipt.commit; archive=$receipt.archive.sha256; pack_bytes=(Get-Item "$dest/DWM.pck").Length; executable=(Get-FileHash "$dest/DWM.exe").Hash}
    Write-Output ('BUILD ' + ($proof | ConvertTo-Json -Compress))
}
function Wait-Control($child, [string]$name, [bool]$mustInvoke) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    while ($timer.Elapsed.TotalSeconds -lt 45) {
        $child.Refresh()
        if ($child.HasExited) { throw "Player exited waiting for $name" }
        if ($child.MainWindowHandle -ne [IntPtr]::Zero) {
            $win = [Windows.Automation.AutomationElement]::FromHandle($child.MainWindowHandle)
            if ($null -ne $win -and $win.Current.ProcessId -eq $child.Id) {
                $nodes = $win.FindAll([Windows.Automation.TreeScope]::Descendants,[Windows.Automation.Condition]::TrueCondition)
                foreach ($node in $nodes) {
                    $props = $node.Current
                    if (([string]$props.Name).TrimEnd() -cne $name -or -not $props.IsEnabled -or $props.IsOffscreen) { continue }
                    $rect = $props.BoundingRectangle
                    $pattern = $null
                    if ($rect.Width -gt 1 -and $rect.Height -gt 1 -and
                        (($mustInvoke -and $node.TryGetCurrentPattern([Windows.Automation.InvokePattern]::Pattern,[ref]$pattern)) -or
                         (-not $mustInvoke -and $props.ControlType -ne [Windows.Automation.ControlType]::Text))) {
                        return $node
                    }
                }
            }
        }
        Start-Sleep -Milliseconds 25
    }
    throw "Timed out waiting for $name. Visible names: $(@($nodes | Where-Object {-not $_.Current.IsOffscreen} | ForEach-Object {$_.Current.Name}) -join ', ')"
}
function Wait-Action($child,$name) { Wait-Control $child $name $true }
function Wait-Visible($child,$name) { Wait-Control $child $name $false }
foreach ($pair in 0..6) {
    $versions = if ($pair % 2 -eq 0) { 'draft','base' } else { 'base','draft' }
    foreach ($version in $versions) {
        $active = Join-Path $work 'active'
        Move-Item (Join-Path $work $version) $active
        $player = Join-Path $work 'player'
        $dir = Join-Path $player 'appdata/Godot/app_userdata/DWM'
        New-Item -ItemType Directory -Force -Path $dir,"$player/local" | Out-Null
        Copy-Item "$fixture/*" $dir -Recurse
        $start = [Diagnostics.ProcessStartInfo]::new()
        $start.FileName = Join-Path $active 'DWM.exe'
        $start.WorkingDirectory = $active
        $start.UseShellExecute = $false
        foreach ($arg in '--windowed','--rendering-method','gl_compatibility','--audio-driver','Dummy','--accessibility','always','--log-file',"$player/godot.log") { $start.ArgumentList.Add($arg) }
        $start.Environment['APPDATA'] = "$player/appdata"
        $start.Environment['LOCALAPPDATA'] = "$player/local"
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $child = [Diagnostics.Process]::Start($start)
        $observed = 0
        try {
            $newAccount = Wait-Action $child 'New Acc'
            $observed = $clock.Elapsed.TotalMilliseconds
            $setting = Wait-Action $child 'Setting'
            $watch = [Diagnostics.Stopwatch]::StartNew()
            ($setting.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern)).Invoke()
            $reading = Wait-Action $child 'Reading'
            $open = $watch.Elapsed.TotalMilliseconds
            $watch.Restart()
            ($reading.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern)).Invoke()
            $size = Wait-Visible $child 'Text size'
            $readingMs = $watch.Elapsed.TotalMilliseconds
            if (-not $child.CloseMainWindow() -or -not $child.WaitForExit(30000) -or $child.ExitCode -ne 0) { throw 'Normal shutdown failed' }
            foreach ($f in 'profile.json','saves/slot_1.json') {
                if ((Get-FileHash "$dir/$f").Hash -ne (Get-FileHash "$fixture/$f").Hash) { throw "Saved state differs: $f" }
            }
            Write-Output ('PACKAGED ' + (@{pair=$pair;version=$version;ms=$observed;open_ms=$open;reading_ms=$readingMs;clean_exit=$true;save_match=$true} | ConvertTo-Json -Compress))
        } finally {
            if (-not $child.HasExited) { $child.Kill($true); $child.WaitForExit() }
            $child.Dispose()
        }
        Move-Item $player (Join-Path $work "player-$pair-$version")
        Move-Item $active (Join-Path $work $version)
    }
}
