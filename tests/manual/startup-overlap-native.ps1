$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName WindowsBase
$archiveProfile = $env:PROFILE_CASE -eq 'archive'
$fixtureName = if ($archiveProfile) { 'issuer-title-profile' } else { 'empty-gallery-profile' }
$fixture = (Resolve-Path "tests/manual/$fixtureName").Path
$work = Join-Path $env:RUNNER_TEMP 'matched-player'
New-Item -ItemType Directory -Path $work | Out-Null
foreach ($version in 'base','draft','prefetch') {
    $receipts = Join-Path $env:RUNNER_TEMP "receipts/$version"
    $archives = @(Get-ChildItem $receipts -Recurse -File -Filter DWM-windows-x86_64-validation.zip)
    if ($archives.Count -ne 1) { throw "Expected one export in $receipts" }
    $archive = $archives[0]
    $receipt = Get-Content (Join-Path $archive.DirectoryName 'validation.json') -Raw | ConvertFrom-Json
    $allowed = if ($version -eq 'base') { @('86604a57b7b52f82a42046539766ea36ff4fe3f6') } elseif ($version -eq 'prefetch') { @('010c1d62227c33aadba4300a955de5b073d31939') } else { @('e73df75081e28296402004410e14aeae221bb1af') }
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
Add-Type -AssemblyName System.Windows.Forms
function Find-Action($names) {
    $hits=@(Nodes $window | Where-Object { (Visible $_) -and $_.Current.IsEnabled -and $_.Current.IsKeyboardFocusable -and ([string]$_.Current.Name).TrimEnd() -cin $names })
    if ($hits.Count -eq 1) { return $hits[0] }
}
function Wait-For($names,[bool]$focusable=$false) {
    $w=[Diagnostics.Stopwatch]::StartNew()
    do {
        if ($focusable) { $hit=Find-Action $names; if ($null -ne $hit) {return $hit} }
        else {
            $hits=@(Nodes $window | Where-Object { (Visible $_) -and ([string]$_.Current.Name).TrimEnd() -cin $names })
            if ($hits.Count -gt 0) { return $hits[0] }
        }
        Start-Sleep -Milliseconds 20
    } while ($w.Elapsed.TotalSeconds -lt 12)
    throw "Missing $names; visible: $(@(Nodes $window | Where-Object {Visible $_} | ForEach-Object { $_.Current.Name }) -join '|')"
}
function Press-Enter { [System.Windows.Forms.SendKeys]::SendWait('{ENTER}') }
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class GalleryInput {
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags,uint x,uint y,uint data,UIntPtr extra);
    [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
}
'@
[void][GalleryInput]::SetThreadDpiAwarenessContext([IntPtr](-4))
function Activate($target) {
    $r=$target.Current.BoundingRectangle
    if ($r.IsEmpty -or ($r.Width -le 1) -or ($r.Height -le 1)) {throw 'No control bounds'}
    $x=[int]($r.Left+$r.Width/2); $y=[int]($r.Top+$r.Height/2)
    if (-not [GalleryInput]::SetCursorPos($x,$y)) {throw 'Window pointer unavailable'}
    [GalleryInput]::mouse_event(2,0,0,0,[UIntPtr]::Zero)
    Start-Sleep -Milliseconds 34
    [GalleryInput]::mouse_event(4,0,0,0,[UIntPtr]::Zero)
}
$labels=Get-Content -Raw tests/manual/gallery-labels.json | ConvertFrom-Json -AsHashtable
foreach ($pair in 0..6) {
    $orders=@('base-en draft-en prefetch-ja prefetch-en draft-ja base-ja','draft-en prefetch-en base-en base-ja prefetch-ja draft-ja','prefetch-en base-ja draft-en draft-ja base-en prefetch-ja','base-ja draft-ja prefetch-en prefetch-ja draft-en base-en','draft-ja prefetch-ja base-ja base-en prefetch-en draft-en','prefetch-ja base-en draft-ja draft-en base-ja prefetch-en')
    foreach ($condition in $orders[($pair%6)].Split(' ')) {
        $version,$locale=$condition.Split('-')
        $l=$labels[$locale]
        $active = Join-Path $work 'active'
        Move-Item (Join-Path $work $version) $active
        $player = Join-Path $work 'player'
        $dir = Join-Path $player 'appdata/Godot/app_userdata/DWM'
        New-Item -ItemType Directory -Force -Path $dir,"$player/local" | Out-Null
        if ($archiveProfile) {
            Copy-Item "$fixture/*" $dir -Recurse -Exclude '*.ja'
            if ($locale -eq 'ja') {
                foreach ($f in 'profile.json','profile.json.bak') { Copy-Item "$fixture/$f.ja" "$dir/$f" -Force }
            }
        } else {
            foreach ($f in 'profile.json','profile.json.bak') { Copy-Item "$fixture/$locale.json" "$dir/$f" }
        }
        $backupHash=(Get-FileHash "$dir/profile.json.bak").Hash
        $hashBefore=(Get-FileHash "$dir/profile.json").Hash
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
            do {
                $child.Refresh()
                if ($child.HasExited) {throw 'Player exited during startup'}
                if ($child.MainWindowHandle -ne [IntPtr]::Zero) {break}
                Start-Sleep -Milliseconds 25
            } while ($clock.Elapsed.TotalSeconds -lt 45)
            $window=[Windows.Automation.AutomationElement]::FromHandle($child.MainWindowHandle)
            $shell=New-Object -ComObject WScript.Shell
            if (-not $shell.AppActivate($child.Id)) { throw 'Failed to focus the game' }
            $entry=Wait-For @('Gallery',$l.menu) $true
            $titleMs=$clock.Elapsed.TotalMilliseconds
            $timer=[Diagnostics.Stopwatch]::StartNew()
            Activate $entry
            $art=Wait-For @($l.art) $true
            $open=$timer.Elapsed.TotalMilliseconds
            $null=Wait-For @($l.records) $true
            $timer.Restart()
            Activate $art
            $null=Wait-For @($l.artEmpty)
            $artMs=$timer.Elapsed.TotalMilliseconds
            $dialogue=Wait-For @($l.dialogue) $true
            $timer.Restart()
            Activate $dialogue
            $null=Wait-For @($l.dialogueEmpty)
            $dialogueMs=$timer.Elapsed.TotalMilliseconds
            $back=Wait-For @($l.back) $true
            $focused=[Windows.Automation.AutomationElement]::FocusedElement
            $focusName=([string]$focused.Current.Name).TrimEnd()
            $timer.Restart()
            Press-Enter
            # Title's Gallery button remains present while hosted. Return disappearing
            # confirms that the keystroke actually closed the destination.
            $limit=[Diagnostics.Stopwatch]::StartNew()
            while ($null -ne (Find-Action @($l.back))) {
                if ($limit.Elapsed.TotalSeconds -gt 8) {throw "Enter did not return from Dialogue; focused: $focusName"}
                Start-Sleep -Milliseconds 20
            }
            $returnMs=$timer.Elapsed.TotalMilliseconds
            $timer.Restart()
            Press-Enter
            $null=Wait-For @($l.dialogueEmpty)
            $reopenMs=$timer.Elapsed.TotalMilliseconds
            $cycles=@()
            foreach ($iteration in 0..5) {
                Press-Enter
                $limit.Restart()
                while ($null -ne (Find-Action @($l.back))) {
                    if ($limit.Elapsed.TotalSeconds -gt 8) {throw 'Failed to return to title on repeat'}
                    Start-Sleep -Milliseconds 5
                }
                $timer.Restart()
                Press-Enter
                $null=Wait-For @($l.dialogueEmpty)
                $cycles+=@($timer.Elapsed.TotalMilliseconds)
                $repeatFocus=([string][Windows.Automation.AutomationElement]::FocusedElement.Current.Name).TrimEnd()
                if ($repeatFocus -cne $l.back) {throw "Wrong focus on repeat: $repeatFocus"}
            }
            if (-not $child.CloseMainWindow() -or -not $child.WaitForExit(30000) -or $child.ExitCode -ne 0) { throw 'Normal shutdown failed' }
            if ($hashBefore -ne (Get-FileHash "$dir/profile.json").Hash) {throw "Profile changed"}
            if ($archiveProfile) {
                foreach ($f in 'saves/slot_1.json','desktop-issuer-root.json') {
                    if ((Get-FileHash "$dir/$f").Hash -ne (Get-FileHash "$fixture/$f").Hash) {throw "Modified $f"}
                }
            } elseif (Test-Path "$dir/saves/slot_1.json") {throw 'Unexpected save'}
            if ($backupHash -ne (Get-FileHash "$dir/profile.json.bak").Hash) {throw 'Backup profile changed'}
            Write-Output ('GALLERY ' + (@{pair=$pair;build=$version;title_ms=$titleMs;cycles=$cycles;locale=$locale;open=$open;artwork=$artMs;dialogue=$dialogueMs;back=$returnMs;reopen=$reopenMs;focus=$focusName;profile=$hashBefore} | ConvertTo-Json -Compress))
        } finally {
            if (-not $child.HasExited) { $child.Kill($true); $child.WaitForExit() }
            $child.Dispose()
        }
        Move-Item $player (Join-Path $work "player-$pair-$condition")
        Move-Item $active (Join-Path $work $version)
    }
}
