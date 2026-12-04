param([string]$Folder,[string]$Trial)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName UIAutomationClient,UIAutomationTypes,WindowsBase
$start=[Diagnostics.ProcessStartInfo]::new()
$start.FileName=Join-Path $Folder 'game.exe'
$start.WorkingDirectory=$Folder
$start.UseShellExecute=$false
$start.RedirectStandardOutput=$true
$start.RedirectStandardError=$true
$log=Join-Path $Folder "uia-$Trial.log"
foreach ($arg in @('--windowed','--resolution','1280x720','--log-file',$log,'--accessibility','always','--audio-driver','Dummy')) { $start.ArgumentList.Add($arg) }
$child=[Diagnostics.Process]::Start($start)
$stdout=$child.StandardOutput.ReadToEndAsync()
$stderr=$child.StandardError.ReadToEndAsync()
function Find-Button([string]$label) {
 $watch=[Diagnostics.Stopwatch]::StartNew()
 while ($watch.Elapsed.TotalSeconds -lt 45) {
  $child.Refresh()
  if ($child.HasExited) { throw "game exited before $label" }
  if ($child.MainWindowHandle -ne [IntPtr]::Zero) {
   $window=[Windows.Automation.AutomationElement]::FromHandle($child.MainWindowHandle)
   if ($window.Current.ProcessId -ne $child.Id) { throw 'Unexpected window owner' }
   $match=[Windows.Automation.PropertyCondition]::new([Windows.Automation.AutomationElement]::ControlTypeProperty,[Windows.Automation.ControlType]::Button)
   $items=@($window.FindAll([Windows.Automation.TreeScope]::Descendants,$match) | Where-Object {
    ([string]$_.Current.Name).TrimEnd() -ceq $label -and $_.Current.IsEnabled -and -not $_.Current.IsOffscreen -and $_.Current.BoundingRectangle.Width -gt 1
   })
   if ($items.Count -eq 1) { return $items[0] }
   if ($items.Count -gt 1) { throw "Multiple visible buttons named $label" }
  }
  Start-Sleep -Milliseconds 20
 }
 throw "UIA deadline for $label"
}
function Act([string]$from,[string]$to,[string]$name) {
 $button=Find-Button $from
 $button.SetFocus()
 $pattern=$button.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern)
 $t=[Diagnostics.Stopwatch]::StartNew()
 $pattern.Invoke()
 $null=Find-Button $to
 Write-Output ("UIA_OBS {0} {1}" -f $name,$t.Elapsed.TotalMicroseconds)
}
try {
 Act 'New Acc' 'Check Computer' 'start'
 Act 'Check Computer' 'Minesweeper' 'open'
 Act 'Close Computer' 'Check Computer' 'close'
 Act 'Check Computer' 'Minesweeper' 'reopen'
 Act 'Minesweeper' 'Home' 'minesweeper'
 Write-Output 'UIA_PASS'
} finally {
 $child.Refresh()
 if (-not $child.HasExited) {
  [void]$child.CloseMainWindow()
  if (-not $child.WaitForExit(3000)) { $child.Kill(); $child.WaitForExit() }
 }
 Write-Output ($stdout.GetAwaiter().GetResult())
 Write-Output ($stderr.GetAwaiter().GetResult())
 if (Test-Path $log) { Get-Content $log -Tail 35 }
}
