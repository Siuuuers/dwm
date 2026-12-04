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
function Nodes($Root) {
    if ($null -eq $Root) { return @() }
    return @($Root.FindAll([Windows.Automation.TreeScope]::Descendants, [Windows.Automation.Condition]::TrueCondition))
}
function Visible($Element) {
    $c = $Element.Current
    $bounds = $c.BoundingRectangle
    # Scene replacement can invalidate an enumerated provider before its bounds read.
    # It is not an actionable target; bounded discovery must obtain fresh controls.
    if ($bounds -isnot [Windows.Rect]) {
        return $false
    }
    return (-not $c.IsOffscreen -and -not $bounds.IsEmpty -and
        [double]::IsFinite($bounds.X) -and [double]::IsFinite($bounds.Y) -and
        [double]::IsFinite($bounds.Width) -and [double]::IsFinite($bounds.Height) -and
        $bounds.Width -gt 1 -and $bounds.Height -gt 1)
}
function Actions($Root, [string]$Name) {
    return @(Nodes $Root | Where-Object {
        $pattern = $null
        (Visible $_) -and $_.Current.IsEnabled -and ([string]$_.Current.Name).TrimEnd() -ceq $Name -and
            $_.TryGetCurrentPattern([Windows.Automation.InvokePattern]::Pattern, [ref]$pattern)
    })
}
function Backup-Scope {
    # Prefer a common Backup ancestor. The observed native provider flattens this
    # surface, so a window-bound fallback requires the exact unique 3x3 drawer grid.
    # Action selection still uses the dock geometry, never a first global name match.
    $slots = @(Nodes $window | Where-Object {
        (Visible $_) -and $_.Current.ControlType -eq [Windows.Automation.ControlType]::Button -and
            $_.Current.Name -cmatch '^Slot 1, '
    })
    Require ($slots.Count -eq 1) 'BACKUP_SLOT1_UNAVAILABLE_OR_AMBIGUOUS'
    $ancestor = [Windows.Automation.TreeWalker]::RawViewWalker.GetParent($slots[0])
    for ($i = 0; $i -lt 32 -and $null -ne $ancestor; $i++) {
        $descendants = @(Nodes $ancestor)
        $matched = @($descendants | Where-Object {
            (Visible $_) -and $_.Current.ControlType -eq [Windows.Automation.ControlType]::Button -and
                $_.Current.Name -cmatch '^(Autosave|Quick|Slot [1-7]), '
        })
        if ($matched.Count -eq 9) {
            $identities = @($matched | ForEach-Object { ($_.Current.Name -split ', ', 2)[0] } | Sort-Object -Unique)
            Require ($identities.Count -eq 9) 'BACKUP_DRAWERS_NOT_UNIQUE'
            $lefts = @($matched | ForEach-Object { $_.Current.BoundingRectangle.Left } | Sort-Object -Unique)
            $tops = @($matched | ForEach-Object { $_.Current.BoundingRectangle.Top } | Sort-Object -Unique)
            Require ($lefts.Count -eq 3 -and $tops.Count -eq 3) 'BACKUP_DRAWER_GRID_UNEXPECTED'
            $cells = @($matched | ForEach-Object { "$($_.Current.BoundingRectangle.Left):$($_.Current.BoundingRectangle.Top)" } | Sort-Object -Unique)
            Require ($cells.Count -eq 9) 'BACKUP_DRAWER_GRID_OVERLAP'
            return $ancestor
        }
        if ([Windows.Automation.Automation]::Compare($ancestor, $window)) { break }
        $ancestor = [Windows.Automation.TreeWalker]::RawViewWalker.GetParent($ancestor)
    }
    throw 'BACKUP_PROVIDER_SURFACE_NOT_EXPOSED'
}
function Select-Slot([int]$Number) {
    $scope = Backup-Scope
    $slots = @(Nodes $scope | Where-Object {
        (Visible $_) -and $_.Current.ControlType -eq [Windows.Automation.ControlType]::Button -and
            ([string]$_.Current.Name).StartsWith("Slot $Number, ", [StringComparison]::Ordinal)
    })
    Require ($slots.Count -eq 1) 'BACKUP_SLOT_UNAVAILABLE_OR_AMBIGUOUS'
    Invoke-UI $slots[0] "select slot $Number"
}
function Backup-Action([string]$Name) {
    $scope = Backup-Scope
    $drawers = @(Nodes $scope | Where-Object {
        (Visible $_) -and $_.Current.ControlType -eq [Windows.Automation.ControlType]::Button -and
            $_.Current.Name -cmatch '^(Autosave|Quick|Slot [1-7]), '
    })
    # Existing Backup layout has the action dock right of the grid, in its lower half.
    # Mode controls are above the grid. Geometry is observed, never a fixed click coordinate.
    $right = ($drawers | ForEach-Object { $_.Current.BoundingRectangle.Right } | Measure-Object -Maximum).Maximum
    $bottom = ($drawers | ForEach-Object { $_.Current.BoundingRectangle.Bottom } | Measure-Object -Maximum).Maximum
    $top = ($drawers | ForEach-Object { $_.Current.BoundingRectangle.Top } | Measure-Object -Minimum).Minimum
    $actions = @(Actions $scope $Name | Where-Object {
        $_.Current.BoundingRectangle.Left -ge $right -and $_.Current.BoundingRectangle.Top -ge ($top + $bottom) / 2 -and
            $_.Current.BoundingRectangle.Bottom -le $bottom
    })
    Require ($actions.Count -eq 1) "BACKUP_ACTION_UNAVAILABLE_OR_AMBIGUOUS: $Name"
    return $actions[0]
}
function Require([bool]$Condition,[string]$Reason) { if (-not $Condition) { throw $Reason } }
function Invoke-UI($node,[string]$purpose) {
    if (-not (Visible $node) -or -not $node.Current.IsEnabled) { throw "disabled $purpose" }
    $node.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke()
}
function Wait-Unique([scriptblock]$find) {
    $watch=[Diagnostics.Stopwatch]::StartNew()
    while ($watch.Elapsed.TotalSeconds -lt 30) {
        $found=@(& $find)
        if ($found.Count -eq 1) { return $found[0] }
        if ($found.Count -gt 1) { throw 'ambiguous control' }
        Start-Sleep -Milliseconds 25
    }
    throw 'control not found'
}
$expectedCaption = "Hold the door shut and give her the truth she's been trying to tear out of me all week."
foreach ($pair in 0..6) {
    $conditions=if ($pair % 2 -eq 0) { 'early','delayed' } else { 'delayed','early' }
    foreach ($condition in $conditions) {
        $version='base'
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
            $window=[Windows.Automation.AutomationElement]::FromHandle($child.MainWindowHandle)
            $login=Wait-Unique { Actions $window 'Log in' }
            if ($condition -eq 'delayed') { Start-Sleep -Milliseconds 6000 }
            $watch=[Diagnostics.Stopwatch]::StartNew()
            Invoke-UI $login 'Log in'
            $null=Wait-Unique { Nodes $window | Where-Object { (Visible $_) -and $_.Current.ControlType -eq [Windows.Automation.ControlType]::Button -and $_.Current.Name -cmatch '^Slot 1, ' } }
            $menuMs=$watch.Elapsed.TotalMilliseconds
            Select-Slot 1
            $load=Backup-Action 'Load'
            $watch.Restart()
            Invoke-UI $load 'Load'
            $confirmed=$false
            $found=$false
            while ($watch.Elapsed.TotalSeconds -lt 40) {
                $nodes=@(Nodes $window)
                $caption=@($nodes | Where-Object { (Visible $_) -and $_.Current.ControlType -eq [Windows.Automation.ControlType]::Text -and ([string]$_.Current.Name).TrimEnd() -ceq $expectedCaption })
                if ($caption.Count -eq 1) { $found=$true; break }
                if (-not $confirmed) {
                    $modal=@($nodes | Where-Object { (Visible $_) -and ([string]$_.Current.Name).TrimEnd() -ceq 'Load Slot 1?' -and @(Actions $_ 'Load').Count -eq 1 })
                    if ($modal.Count -eq 1) { Invoke-UI (@(Actions $modal[0] 'Load')[0]) 'confirm'; $confirmed=$true }
                }
                Start-Sleep -Milliseconds 25
            }
            if (-not $found) { throw "Day 7 caption unavailable: $($nodes.Current.Name -join ',')" }
            $restoreMs=$watch.Elapsed.TotalMilliseconds
            if (-not $child.CloseMainWindow() -or -not $child.WaitForExit(30000) -or $child.ExitCode -ne 0) { throw 'Normal shutdown failed' }
            foreach ($f in 'saves/slot_1.json') {
                if ((Get-FileHash "$dir/$f").Hash -ne (Get-FileHash "$fixture/$f").Hash) { throw "Saved state differs: $f" }
            }
            Write-Output ('RESTORED ' + (@{pair=$pair;condition=$condition;version=$version;title_ms=$observed;menu_ms=$menuMs;restore_ms=$restoreMs;confirmed=$confirmed;profile=(Get-FileHash "$dir/profile.json").Hash;issuer=(Get-FileHash "$dir/desktop-issuer-root.json").Hash;clean_exit=$true;save_match=$true} | ConvertTo-Json -Compress))
        } finally {
            if (-not $child.HasExited) { $child.Kill($true); $child.WaitForExit() }
            $child.Dispose()
        }
        Move-Item $player (Join-Path $work "player-$pair-$condition")
        Move-Item $active (Join-Path $work $version)
    }
}
