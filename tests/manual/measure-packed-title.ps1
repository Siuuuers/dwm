$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName WindowsBase
$fixture = (Resolve-Path 'tests/manual/issuer-title-profile').Path
$work = Join-Path $env:RUNNER_TEMP 'matched-player'
New-Item -ItemType Directory -Path $work | Out-Null
foreach ($version in 'base','draft') {
    $receipts = Join-Path $env:RUNNER_TEMP "receipts/$version"
    $archives = @(Get-ChildItem $receipts -Recurse -File -Filter DWM-windows-x86_64-validation.zip)
    if ($archives.Count -ne 1) { throw "Expected one export in $receipts" }
    $archive = $archives[0]
    $receipt = Get-Content (Join-Path $archive.DirectoryName 'validation.json') -Raw | ConvertFrom-Json
    $allowed = if ($version -eq 'base') { @('86604a57b7b52f82a42046539766ea36ff4fe3f6') } else { @('731c7eb43ab24fd4b67ddc702d487794c760ca77','d5193e0c303b34fb5785bb8a47173221f0bb57c7') }
    if (-not $receipt.ok -or $receipt.commit -notin $allowed -or (Get-FileHash $archive.FullName).Hash -ne $receipt.archive.sha256) { throw "Archive receipt mismatch for $version ($($receipt.commit))" }
    $dest = Join-Path $work $version
    Expand-Archive $archive.FullName $dest
    foreach ($record in $receipt.files) {
        if ((Get-FileHash (Join-Path $dest $record.path)).Hash -ne $record.sha256) { throw "File checksum mismatch in $version" }
    }
    $proof = @{version=$version; commit=$receipt.commit; archive=$receipt.archive.sha256; pack_bytes=(Get-Item "$dest/DWM.pck").Length; executable=(Get-FileHash "$dest/DWM.exe").Hash}
    Write-Output ('BUILD ' + ($proof | ConvertTo-Json -Compress))
}
$blocks = 'ABCD','ABDC','BCAD','CDBA','DACB','ABDC','DACB','CDBA','BCAD','ABDC','BCAD','DACB','CDBA'
foreach ($pair in 0..12) {
    $position = -1
    foreach ($label in $blocks[$pair].ToCharArray()) {
        $position++
        $version = if ($label -in 'A','B') { 'base' } else { 'draft' }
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
            while ($clock.Elapsed.TotalSeconds -lt 60) {
                $child.Refresh()
                if ($child.HasExited) { throw "Player exited before title" }
                if ($child.MainWindowHandle -ne [IntPtr]::Zero) {
                    $win = [Windows.Automation.AutomationElement]::FromHandle($child.MainWindowHandle)
                    if ($null -ne $win -and $win.Current.ProcessId -eq $child.Id) {
                        $nodes = $win.FindAll([Windows.Automation.TreeScope]::Descendants,[Windows.Automation.Condition]::TrueCondition)
                        foreach ($node in $nodes) {
                            $props = $node.Current
                            if (([string]$props.Name).TrimEnd() -cne 'New Acc' -or -not $props.IsEnabled -or $props.IsOffscreen) { continue }
                            $rect = $props.BoundingRectangle
                            $invoke = $null
                            if ($rect.Width -gt 1 -and $rect.Height -gt 1 -and $node.TryGetCurrentPattern([Windows.Automation.InvokePattern]::Pattern,[ref]$invoke)) {
                                $observed = $clock.Elapsed.TotalMilliseconds
                                break
                            }
                        }
                    }
                }
                if ($observed -gt 0) { break }
                Start-Sleep -Milliseconds 25
            }
            if ($observed -le 0) { throw 'New Acc never became actionable' }
            if (-not $child.CloseMainWindow() -or -not $child.WaitForExit(30000) -or $child.ExitCode -ne 0) { throw 'Normal shutdown failed' }
            foreach ($f in 'profile.json','saves/slot_1.json','desktop-issuer-root.json') {
                if ((Get-FileHash "$dir/$f").Hash -ne (Get-FileHash "$fixture/$f").Hash) { throw "Saved state differs: $f" }
            }
            Write-Output ('PACKAGED ' + (@{pair=$pair;position=$position;label=[string]$label;version=$version;ms=$observed;clean_exit=$true;save_match=$true} | ConvertTo-Json -Compress))
        } finally {
            if (-not $child.HasExited) { $child.Kill($true); $child.WaitForExit() }
            $child.Dispose()
        }
        Move-Item $player (Join-Path $work "player-$pair-$position")
        Move-Item $active (Join-Path $work $version)
    }
}
