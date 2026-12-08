$ErrorActionPreference = 'Stop'
$game = (Resolve-Path $env:GITHUB_WORKSPACE).Path.Replace('\','/')
$dir = "$game/tools/player_latency/desktop-runtime-comparison"

$env:APPDATA = Join-Path $env:STARTUP_EXPORT_USER 'appdata'
$env:LOCALAPPDATA = Join-Path $env:STARTUP_EXPORT_USER 'localappdata'

Copy-Item "$dir/save.gd.txt" "$env:RUNNER_TEMP/desktop-driver.gd"
$revision = 'b061707e287192215687035371e733f9cc51b1d0'
git fetch --no-tags --depth 1 origin $revision
if ($LASTEXITCODE) { throw "Cannot fetch startup PR" }
foreach ($variant in 'current') {
    $source = "$env:RUNNER_TEMP/game-$variant"
    git worktree add --detach "$source" $revision
    if ($LASTEXITCODE) { throw "Cannot prepare $revision" }
    $originalProject = [IO.File]::ReadAllBytes("$source/project.godot")
    $pack = "$env:RUNNER_TEMP/group-pack-$variant"
    New-Item -ItemType Directory -Force $pack | Out-Null
    & $env:GODOT_CONSOLE_PATH --headless --path $source --import
    if ($LASTEXITCODE) { throw "Import failed $variant" }
    [IO.File]::WriteAllBytes("$source/project.godot",$originalProject)
    Push-Location $source
    try {
        & pwsh -NoProfile -File ./tools/testing/Invoke-WindowsExportValidation.ps1 -TemplatesArchive "$env:RUNNER_TEMP/startup-templates.tpz"
        if ($LASTEXITCODE) { throw "Export validation failed $variant" }
    } finally { Pop-Location }
    $export = "$source/.godot/ci/windows-export"
    $receipt = Get-Content "$export/validation.json" -Raw | ConvertFrom-Json
    Expand-Archive -LiteralPath "$export/$($receipt.archive.file)" -DestinationPath $pack
    foreach ($file in 'DWM.exe','DWM.pck') {
        $item=Get-Item "$pack/$file"
        Write-Output "PACK_FILE $variant $file $($item.Length) $((Get-FileHash $item.FullName).Hash)"
    }
    $audioDir = "$pack/audit/addons/gd_libvgm/bin/windows"
    New-Item -ItemType Directory -Force $audioDir | Out-Null
    Copy-Item "$pack/gd_libvgm.windows.template_release.x86_64.single.dll" $audioDir
}
foreach ($renderer in 'project') {
    $rendererArgs = @()
    $trials = foreach ($round in 1..6) { "current-$round" }
    foreach ($trial in $trials) {
        $trial = "$trial-$renderer"
        $variant = $trial.Split('-')[0]
        $pack = "$env:RUNNER_TEMP/group-pack-$variant"
        $env:APPDATA = "$env:RUNNER_TEMP/$trial/roaming"
        $env:LOCALAPPDATA = "$env:RUNNER_TEMP/$trial/local"
        New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
        Write-Output "START_TRIAL $trial"
        $engine = $env:GODOT_CONSOLE_PATH.Replace('_console.exe','.exe')
        $trialDir = "$env:RUNNER_TEMP/$trial"
        $phaseFile = "$trialDir/benchmark.json"
        $process = Start-Process -FilePath $engine -ArgumentList @('--benchmark-file',$phaseFile,'--audio-driver','Dummy','--path',"$pack/audit",'--main-pack',"$pack/DWM.pck",'-s',"$env:RUNNER_TEMP/desktop-driver.gd") -PassThru -RedirectStandardOutput "$trialDir/stdout" -RedirectStandardError "$trialDir/stderr"
        try {
            if (!$process.WaitForExit(20000)) {
                Write-Output "Startup capture deadline reached for $trial"
                $process.Kill($true)
                $process.WaitForExit()
            }
            Get-Content "$trialDir/stdout"
            Get-Content "$trialDir/stderr"
        } finally {
            $process.Dispose()
        }
        $times = Get-Content -Raw "$env:RUNNER_TEMP/$trial/benchmark.json" | ConvertFrom-Json
        Write-Output ("ENGINE_PHASES " + ($times | ConvertTo-Json -Compress))
        Write-Output "VERIFIED_TRIAL $trial"
    }
}
