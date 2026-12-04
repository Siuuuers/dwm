$ErrorActionPreference = 'Stop'
$work = Join-Path $env:RUNNER_TEMP 'panel-study'
$probe = (Resolve-Path 'tools/bench_panel.gd').Path
$editor = $env:GODOT_CONSOLE_PATH
$matrix = @{base='86604a57b7b52f82a42046539766ea36ff4fe3f6';draft='9918c017304fb7726d2a3db877d1e50331bd5fc9'}
$exeHash = $null
foreach ($v in 'base','draft') {
    $zip = @(Get-ChildItem (Join-Path $env:RUNNER_TEMP "receipts/$v") -Recurse -File -Filter 'DWM-windows-x86_64-validation.zip')
    if ($zip.Count -ne 1) { throw "Archive not found for $v" }
    $receipt = Get-Content (Join-Path $zip[0].DirectoryName 'validation.json') -Raw | ConvertFrom-Json
    $allowed = @($matrix[$v])
    if ($v -eq 'draft') { $allowed += '74a6a36f2366731603f4eceaf0b5acc4b16b93f4' }
    if (-not $receipt.ok -or $receipt.commit -notin $allowed -or (Get-FileHash $zip[0].FullName).Hash -ne $receipt.archive.sha256) { throw "Receipt mismatch for $v ($($receipt.commit))" }
    $dest = Join-Path $work "$v/export"
    New-Item -ItemType Directory -Force -Path $dest | Out-Null
    Expand-Archive $zip[0].FullName $dest
    foreach ($file in $receipt.files) {
        if ((Get-FileHash (Join-Path $dest $file.path)).Hash -ne $file.sha256) { throw "File checksum mismatch $v" }
    }
    $hash = (Get-FileHash "$dest/DWM.exe").Hash
    if ($exeHash -and $exeHash -ne $hash) { throw 'Different engine executables' }
    $exeHash = $hash
    Write-Output ('PANEL_BUILD ' + (@{variant=$v;commit=$receipt.commit;archive=$receipt.archive.sha256;exe=$hash;pck=(Get-FileHash "$dest/DWM.pck").Hash} | ConvertTo-Json -Compress))
    $src = Join-Path $work "$v/source"
    git worktree add --detach $src $matrix[$v]
    if ($LASTEXITCODE) { throw 'Checkout failed' }
    & $editor --headless --path $src --import *> "$work/import-$v.log"
    if ($LASTEXITCODE) { Get-Content "$work/import-$v.log" -Tail 30; throw 'Import failed' }
    git -C $src restore -- project.godot
    $instrumented = Join-Path $work "$v/instrumented"
    New-Item -ItemType Directory -Force $instrumented | Out-Null
    Copy-Item "$dest/*" $instrumented -Recurse
    $driver = (Get-Content $probe -Raw).Replace('extends SceneTree','extends Node').Replace('func _initialize()', 'func _ready()').Replace('await process_frame','await get_tree().process_frame').Replace('root.get_texture()', 'get_tree().root.get_texture()').Replace('root.add_child(panel)','get_tree().root.add_child(panel)').Replace('quit(', 'get_tree().quit(')
    Set-Content "$src/panel_probe.gd" $driver -Encoding utf8NoBOM
    Set-Content "$src/panel_probe.tscn" @'
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://panel_probe.gd" id="1"]

[node name="Probe" type="Node"]
script = ExtResource("1")
'@ -Encoding utf8NoBOM
    $project = Get-Content "$src/project.godot" -Raw
    $project = $project -replace '(?m)^run/main_scene=.*$', 'run/main_scene="res://panel_probe.tscn"'
    Set-Content "$src/project.godot" $project -Encoding utf8NoBOM
    & $editor --headless --path $src --import *> "$work/probe-import-$v.log"
    if ($LASTEXITCODE) {Get-Content "$work/probe-import-$v.log" -Tail 25; throw 'Driver import failed'}
    & $editor --headless --path $src --export-pack 'Windows Desktop' "$instrumented/DWM.pck" *> "$work/repack-$v.log"
    if ($LASTEXITCODE) {Get-Content "$work/repack-$v.log" -Tail 50; throw 'Probe pack export failed'}
    git -C $src restore -- project.godot
}
$rounds = @('base/source draft/packed-editor base/release draft/source base/packed-editor draft/release',
            'draft/release base/packed-editor draft/source base/release draft/packed-editor base/source',
            'draft/packed-editor base/source draft/release base/packed-editor draft/source base/release',
            'base/release draft/source base/packed-editor draft/release base/source draft/packed-editor')
$n = 0
foreach ($round in $rounds) {
    foreach ($pair in ($round -split ' ')) {
        if ($releaseFailed -and $pair.EndsWith('/release')) {continue}
        $v,$mode = $pair -split '/'
        $n++
        $dest = Join-Path $work "$v/export"
        $exe = $editor
        $prefix = @('--path',(Join-Path $work "$v/source"))
        if ($mode -eq 'packed-editor') { $prefix = @('--main-pack',"$dest/DWM.pck") }
        if ($mode -eq 'release') { $exe = "$dest/DWM.exe"; $prefix=@('--main-pack',"$dest/DWM.pck") }
        $trial = Join-Path $work "trial-$n"
        $env:APPDATA = Join-Path $trial 'appdata'
        $env:LOCALAPPDATA = Join-Path $trial 'localappdata'
        $env:DWM_PANEL_TIMING_PATH = Join-Path $trial 'results.json'
        New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
        $opts = $prefix + @('--rendering-method','gl_compatibility','--audio-driver','Dummy','--resolution','1280x720','--script',$probe,'--log-file',"$trial/godot.log")
        if ($mode -eq 'release') {
            $dest = Join-Path $work "$v/instrumented"
            $exe = "$dest/DWM.exe"
            $opts = @('--rendering-method','gl_compatibility','--audio-driver','Dummy','--resolution','1280x720')
        }
        $opts += @('--','--phase2r-bootstrap-mode=test_manual')
        $p = Start-Process -FilePath $exe -ArgumentList $opts -WorkingDirectory $dest -RedirectStandardOutput "$trial/stdout" -RedirectStandardError "$trial/stderr" -PassThru
        if (-not $p.WaitForExit(45000)) {
            $p.Kill(); $p.WaitForExit()
            Get-Content "$trial/stdout","$trial/stderr" -Tail 40
            Get-ChildItem $trial -Recurse -File -Filter '*.log' | ForEach-Object {Get-Content $_.FullName -Tail 40}
            if ($mode -eq 'release') {$releaseFailed=$true; Write-Output "RELEASE_TIMEOUT $pair"; continue}
            throw "Timeout $pair"
        }
        if ($p.ExitCode -ne 0 -or -not (Test-Path $env:DWM_PANEL_TIMING_PATH)) {
            if(Test-Path "$trial/godot.log"){Get-Content "$trial/godot.log" -Tail 30}
            Get-Content "$trial/stdout","$trial/stderr" -Tail 30; throw "Probe failed $pair $($p.ExitCode)"
        }
        $value = Get-Content $env:DWM_PANEL_TIMING_PATH -Raw | ConvertFrom-Json
        if ($value.cached -or -not $value.retouch -or $value.template -ne ($mode -eq 'release')) {throw "Unexpected runtime state $pair"}
        Write-Output ('PANEL_TRIAL ' + (@{n=$n;variant=$v;mode=$mode;result=$value} | ConvertTo-Json -Depth 5 -Compress))
    }
}
