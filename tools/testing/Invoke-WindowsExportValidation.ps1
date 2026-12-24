# Run on a disposable Windows cloud runner using the standard Godot editor.
# This verifies packaging and windowed startup; it does not certify UIA or release readiness.
# Requires a previously imported checkout, GODOT_CONSOLE_PATH, and the cached official TPZ.
#requires -Version 7.0
param(
    [string]$TemplatesArchive = $env:GODOT_EXPORT_TEMPLATES_ARCHIVE,
    [string]$ReleaseTemplate,
    [string]$ReleaseTemplateSha256,
    [switch]$CompactArchive
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not $IsWindows) { throw 'Windows export validation requires a Windows runner.' }
$repositoryRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$output = Join-Path $repositoryRoot '.godot/ci/windows-export'
if (Test-Path -LiteralPath $output) { throw 'Export output already exists; use a fresh cloud checkout.' }
New-Item -ItemType Directory -Path $output | Out-Null
$work = Join-Path ([IO.Path]::GetTempPath()) ('dwm-export-' + [guid]::NewGuid().ToString('N'))
$package = Join-Path $work 'package'
$exportUser = Join-Path $work 'export-user'
$smokeUser = Join-Path $work 'smoke-user'
New-Item -ItemType Directory -Path $package, $exportUser, $smokeUser | Out-Null
$expectedTemplateHash = '3fbe2c0e2dec9d537ab9ec97bcf8da91dcf23357fc51f67092dd068d839290a8'
$result = [ordered]@{
    schema_version = 1; ok = $false
    commit = (& git -C $repositoryRoot rev-parse HEAD).Trim()
    ci_event_commit = $env:GITHUB_SHA
    engine = '4.6.3.stable'; architecture = 'x86_64'; signed = $false
    scope = 'Unsigned Windows release export, packaged data audit, isolated windowed startup'
    limitations = @('No visual inspection, UI Automation, screen-reader, or full release acceptance claim')
    templates_sha256 = $expectedTemplateHash
}

function Write-ValidationZip {
    param([string]$Root, [string]$Destination, [string[]]$Paths, [IO.Compression.CompressionLevel]$Level)
    $zip = [IO.Compression.ZipFile]::Open($Destination, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($relative in $Paths) {
            $entry = $zip.CreateEntry($relative, $Level)
            $entry.LastWriteTime = [DateTimeOffset]::new(1980, 1, 1, 0, 0, 0, [TimeSpan]::Zero)
            $source = [IO.File]::OpenRead((Join-Path $Root $relative))
            try {
                $target = $entry.Open()
                try { $source.CopyTo($target) } finally { $target.Dispose() }
            } finally { $source.Dispose() }
        }
    } finally { $zip.Dispose() }
}

function Invoke-CheckedProcess {
    param([string]$Executable, [string[]]$Arguments, [string]$Name,
        [string]$UserRoot, [int]$TimeoutSeconds = 300)
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $Executable
    foreach ($argument in $Arguments) { $start.ArgumentList.Add($argument) }
    $start.WorkingDirectory = $package
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    foreach ($variableName in @('APPDATA', 'LOCALAPPDATA')) {
        $directory = Join-Path $UserRoot $variableName.ToLowerInvariant()
        New-Item -ItemType Directory -Force -Path $directory | Out-Null
        $start.Environment[$variableName] = $directory
    }
    [void]$start.Environment.Remove('DWM_TEST_ROOT')
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $start
    $timedOut = $false
    try {
        if (-not $process.Start()) { throw "$Name failed to start." }
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if ($Name -eq 'smoke') {
            # Close through the same window notification that drains native audio on player exit.
            $profile = Join-Path $UserRoot 'appdata/Godot/app_userdata/DWM/profile.json'
            $deadline = [datetime]::UtcNow.AddSeconds(45)
            while (-not $process.HasExited -and [datetime]::UtcNow -lt $deadline) {
                $process.Refresh()
                if ($process.MainWindowHandle -ne 0 -and (Test-Path -LiteralPath $profile)) {
                    Start-Sleep -Seconds 4
                    if (-not $process.CloseMainWindow()) { throw 'Could not close the exported game window.' }
                    break
                }
                Start-Sleep -Milliseconds 200
            }
        }
        if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
            $timedOut = $true
            $process.Kill($true)
            $process.WaitForExit()
        }
        $text = $stdout.GetAwaiter().GetResult() + "`n" + $stderr.GetAwaiter().GetResult()
        Set-Content -LiteralPath (Join-Path $output "$Name.console.log") -Value $text -Encoding utf8
        $engineLog = Join-Path $output "$Name.log"
        if (Test-Path -LiteralPath $engineLog) { $text += "`n" + (Get-Content -LiteralPath $engineLog -Raw) }
        $errorPattern = 'SCRIPT ERROR:|^\s*ERROR:|STARTUP_FAILED|Unicode parsing error|Unexpected NUL character'
        if ($Name -eq 'smoke') { $errorPattern += '|Shader cache miss for (?:SceneForwardClustered|Fsr2\w+|Sky)ShaderRD/' }
        $engineErrors = @(($text -split '\r?\n') | Select-String -Pattern $errorPattern -Context 0,4)
        if ($timedOut -or $process.ExitCode -ne 0 -or $engineErrors.Count -ne 0) {
            Write-Host "WINDOWS_EXPORT_PROCESS_ERRORS_BEGIN: $Name exit=$($process.ExitCode) timeout=$timedOut"
            foreach ($engineError in $engineErrors) {
                Write-Host $engineError.Line
                foreach ($contextLine in $engineError.Context.PostContext) { Write-Host $contextLine }
            }
            $resourcePaths = @(($text -split '\r?\n') | Where-Object { $_ -match 'Resource still in use:' } | Select-Object -Unique)
            Write-Host "WINDOWS_EXPORT_RETAINED_RESOURCE_COUNT: $($resourcePaths.Count)"
            foreach ($resourcePath in ($resourcePaths | Select-Object -First 80)) { Write-Host $resourcePath }
            if ($engineErrors.Count -eq 0) {
                # Native startup can fail before Godot emits a structured ERROR line.
                foreach ($tailLine in (($text -split '\r?\n') | Select-Object -Last 40)) { Write-Host $tailLine }
            }
            Write-Host "WINDOWS_EXPORT_PROCESS_ERRORS_END: $Name"
            if ($timedOut) { throw "$Name exceeded $TimeoutSeconds seconds." }
            if ($process.ExitCode -ne 0) { throw "$Name exited with $($process.ExitCode)." }
            throw "$Name reported an engine, script, data, or startup error; inspect its logs."
        }
        return $text
    } finally { $process.Dispose() }
}

try {
    if ([string]::IsNullOrWhiteSpace($env:GODOT_CONSOLE_PATH) -or
        -not (Test-Path -LiteralPath $env:GODOT_CONSOLE_PATH -PathType Leaf)) { throw 'Godot editor is missing.' }
    & python (Join-Path $repositoryRoot 'tools/localization/validate_ui_catalogs.py')
    if ($LASTEXITCODE -ne 0) { throw 'UI catalog validation failed.' }
    $version = Invoke-CheckedProcess $env:GODOT_CONSOLE_PATH @('--version') 'version' $exportUser
    if ($version.Trim() -notmatch '^4\.6\.3\.stable\.official\.[a-f0-9]+$') { throw "Unexpected Godot editor: $version" }
    if ([string]::IsNullOrWhiteSpace($TemplatesArchive) -or
        -not (Test-Path -LiteralPath $TemplatesArchive -PathType Leaf)) { throw 'Official export template archive is missing.' }
    if ((Get-FileHash -LiteralPath $TemplatesArchive -Algorithm SHA256).Hash.ToLowerInvariant() -cne $expectedTemplateHash) {
        throw 'Export template archive checksum mismatch.'
    }

    # Install only the matching Windows templates and their sidecar DLLs. The TPZ
    # also contains other platforms; do not expand gigabytes of unused templates.
    $templates = Join-Path $exportUser 'appdata/Godot/export_templates/4.6.3.stable'
    New-Item -ItemType Directory -Force -Path $templates | Out-Null
    $archive = [IO.Compression.ZipFile]::OpenRead($TemplatesArchive)
    try {
        $entries = @($archive.Entries | Where-Object {
            $_.FullName -match '^templates/(version\.txt|windows_(debug|release)_x86_64\.exe|[^/]+\.x86_64\.dll)$'
        })
        foreach ($entry in $entries) {
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $templates $entry.Name), $false)
        }
    } finally { $archive.Dispose() }
    if ((Get-Content -LiteralPath (Join-Path $templates 'version.txt') -Raw).Trim() -cne '4.6.3.stable') {
        throw 'Export template version is incorrect.'
    }
    foreach ($required in @('windows_release_x86_64.exe', 'windows_debug_x86_64.exe')) {
        if (-not (Test-Path -LiteralPath (Join-Path $templates $required))) { throw "Missing Windows template component: $required" }
    }

    $release = Join-Path $templates 'windows_release_x86_64.exe'
    if ($ReleaseTemplate -or $ReleaseTemplateSha256) {
        if (-not $ReleaseTemplate -or $ReleaseTemplateSha256 -notmatch '^[a-fA-F0-9]{64}$') {
            throw 'A custom release template requires both a path and a SHA-256 digest.'
        }
        Copy-Item -LiteralPath $ReleaseTemplate -Destination $release -Force
        if ((Get-FileHash -LiteralPath $release -Algorithm SHA256).Hash -ine $ReleaseTemplateSha256) {
            throw 'Custom Windows release template checksum mismatch.'
        }
    }
    $result.release_template = [ordered]@{
        custom = [bool]$ReleaseTemplate
        bytes = (Get-Item -LiteralPath $release).Length
        sha256 = (Get-FileHash -LiteralPath $release -Algorithm SHA256).Hash.ToLowerInvariant()
    }

    $executable = Join-Path $package 'DWM.exe'
    $projectPath = Join-Path $repositoryRoot 'project.godot'
    $projectBytes = [IO.File]::ReadAllBytes($projectPath)
    $projectText = [Text.Encoding]::UTF8.GetString($projectBytes)
    $pluginPattern = '(?m)(^\[editor_plugins\]\r?\n(?:\r?\n)*enabled=PackedStringArray\()([^\r\n]*)(\))(?=\r?$)'
    $pluginMatches = [regex]::Matches($projectText, $pluginPattern)
    if ($pluginMatches.Count -ne 1) { throw 'Expected exactly one editor plugin setting.' }
    $pluginMatch = $pluginMatches[0]
    $editorAddons = @('addons/gut', 'addons/godot_state_charts')
    $editorPlugins = @($editorAddons | ForEach-Object { '"res://' + $_ + '/plugin.cfg"' })
    $plugins = @($pluginMatch.Groups[2].Value.Split(',') | ForEach-Object { $_.Trim() })
    foreach ($plugin in $editorPlugins) {
        if (@($plugins | Where-Object { $_ -ceq $plugin }).Count -ne 1) { throw "Expected exactly one enabled $plugin." }
    }
    $exportPlugins = @($plugins | Where-Object { $_ -cnotin $editorPlugins })
    $exportSetting = $pluginMatch.Groups[1].Value + ($exportPlugins -join ', ') + $pluginMatch.Groups[3].Value
    $exportProjectText = $projectText.Remove($pluginMatch.Index, $pluginMatch.Length).Insert($pluginMatch.Index, $exportSetting)
    # Godot otherwise generates random node IDs when converting text scenes to binary.
    $stagedInputs = Join-Path $work 'inputs-for-export'
    $uiSource = Join-Path $work 'ui.json'
    $presentationSource = Join-Path $work 'presentations.json'
    $storySources = Join-Path $work 'story'
    & python (Join-Path $repositoryRoot 'tools/packaging/stage_export_inputs.py') $stagedInputs $uiSource $presentationSource $storySources
    if ($LASTEXITCODE -ne 0) { throw 'Export input preparation failed.' }
    $artSource = 'data/manifests/art_placements.json'
    $uiManifest = Get-Content -LiteralPath (Join-Path $repositoryRoot 'localization/manifest.json') -Raw | ConvertFrom-Json
    $catalogSources = @($artSource) + @($uiManifest.locales | ForEach-Object { 'localization/' + $_.ui_file })
    $packedCatalogs = [ordered]@{
        'data/manifests/art_placements.bin' = Join-Path $work 'art_placements.bin'
        'data/manifests/presentations.bin' = Join-Path $work 'presentations.bin'
        'localization/ui.bin' = Join-Path $work 'ui.bin'
    }
    [IO.File]::WriteAllLines((Join-Path $work 'project.godot'), [string[]]@(
        'config_version=5', '[compression]', 'formats/zstd/compression_level=19'
    ), [Text.UTF8Encoding]::new($false))
    $null = Invoke-CheckedProcess $env:GODOT_CONSOLE_PATH @('--headless', '--path', $work,
        '--script', (Join-Path $repositoryRoot 'tools/packaging/pack_catalogs.gd'), '--',
        (Join-Path $repositoryRoot $artSource), $packedCatalogs['data/manifests/art_placements.bin'],
        $presentationSource, $packedCatalogs['data/manifests/presentations.bin'],
        $uiSource, $packedCatalogs['localization/ui.bin']) 'pack-catalogs' $exportUser
    $originalInputs = @{}
    $preset = Join-Path $repositoryRoot 'export_presets.cfg'
    $originalInputs[$preset] = [IO.File]::ReadAllBytes($preset)
    $externalNotices = @(
        'addons/gd_libvgm/LICENSE'
        'addons/gd_libvgm/THIRD_PARTY_LICENSES.txt'
        'addons/gd_libvgm/godot-cpp-LICENSE.txt'
        'audio/bgm/FamiStudio-LICENSE.txt'
    )
    $stories = @('data/manifests/scene_story_registration.json')
    $stories += Get-ChildItem -LiteralPath (Join-Path $repositoryRoot 'localization/story') -File -Filter '*.json' |
        Sort-Object Name | ForEach-Object { 'localization/story/' + $_.Name }
    # Preset filters exclude files, but Godot also indexes editor-visible paths in
    # uid_cache.bin and the global script class list. Skip those trees at scan time.
    $editorOnly = @('tests', 'tools', 'docs') + $editorAddons
    $createdIgnores = [Collections.Generic.List[string]]::new()
    $createdStreams = [Collections.Generic.List[string]]::new()
    try {
        foreach ($folder in $editorOnly) {
            $marker = Join-Path $repositoryRoot "$folder/.gdignore"
            if (Test-Path -LiteralPath $marker -PathType Leaf) { continue }
            [IO.File]::Open($marker, [IO.FileMode]::CreateNew).Dispose()
            $createdIgnores.Add($marker)
        }
        foreach ($relative in $packedCatalogs.Keys) {
            $path = Join-Path $repositoryRoot $relative
            if (Test-Path -LiteralPath "$path.import") { throw "Unexpected export metadata: $path.import" }
            [IO.File]::Copy($packedCatalogs[$relative], $path)
            $createdStreams.Add($path)
            [IO.File]::WriteAllLines("$path.import", [string[]]@('[remap]', 'importer="keep"'), [Text.UTF8Encoding]::new($false))
        }
        foreach ($story in $stories) {
            $storyPath = Join-Path $repositoryRoot $story
            $storyImport = "$storyPath.br.import"
            if (Test-Path -LiteralPath $storyImport) { throw "Unexpected existing export metadata: $storyImport" }
            $packedStory = [IO.File]::Open("$storyPath.br", [IO.FileMode]::CreateNew)
            $createdStreams.Add("$storyPath.br")
            try {
                $storyEncoder = [IO.Compression.BrotliStream]::new($packedStory, [IO.Compression.CompressionLevel]::SmallestSize)
                try {
                    $inputPath = if ($story -like 'localization/story/*') { Join-Path $storySources (Split-Path $story -Leaf) } else { $storyPath }
                    $raw = [IO.File]::ReadAllBytes($inputPath)
                    $storyEncoder.Write($raw, 0, $raw.Length)
                } finally { $storyEncoder.Dispose() }
            } finally { $packedStory.Dispose() }
            [IO.File]::WriteAllLines($storyImport, [string[]]@('[remap]', 'importer="keep"'), [Text.UTF8Encoding]::new($false))
        }
        foreach ($painting in Get-ChildItem -LiteralPath (Join-Path $repositoryRoot 'art/environments/paintings') -Filter '*.jpg' -File) {
            $metadata = $painting.FullName + '.import'
            $originalInputs[$metadata] = [IO.File]::ReadAllBytes($metadata)
            [IO.File]::WriteAllLines($metadata, [string[]]@('[remap]', 'importer="keep"'), [Text.UTF8Encoding]::new($false))
        }
        $filters = [Text.Encoding]::UTF8.GetString($originalInputs[$preset])
        $filters = $filters.Replace('include_filter="', 'include_filter="art/environments/paintings/*.jpg,' + ($packedCatalogs.Keys -join ',') + ',' + ($stories -join '.br,') + '.br,')
        $filters = $filters.Replace('exclude_filter="', 'exclude_filter="' + (($stories + $externalNotices + $catalogSources) -join ',') + ',')
        [IO.File]::WriteAllText($preset, $filters, [Text.UTF8Encoding]::new($false))
        foreach ($stagedFile in Get-ChildItem -LiteralPath $stagedInputs -File -Recurse) {
            $source = Join-Path $repositoryRoot ([IO.Path]::GetRelativePath($stagedInputs, $stagedFile.FullName))
            $originalInputs[$source] = [IO.File]::ReadAllBytes($source)
            [IO.File]::WriteAllBytes($source, [IO.File]::ReadAllBytes($stagedFile.FullName))
        }
        [IO.File]::WriteAllText($projectPath, $exportProjectText, [Text.UTF8Encoding]::new($false))
        # The shader baker needs a rendering device during export.
        $null = Invoke-CheckedProcess $env:GODOT_CONSOLE_PATH @('--rendering-method', 'forward_plus', '--audio-driver', 'Dummy', '--path', $repositoryRoot,
            '--export-release', 'Windows Desktop', $executable, '--log-file', (Join-Path $output 'export.log')) 'export' $exportUser 600
    } finally {
        foreach ($marker in $createdIgnores) { [IO.File]::Delete($marker) }
        foreach ($source in $originalInputs.Keys) {
            [IO.File]::WriteAllBytes($source, $originalInputs[$source])
        }
        [IO.File]::WriteAllBytes($projectPath, $projectBytes)
        foreach ($stream in $createdStreams) {
            [IO.File]::Delete($stream)
            [IO.File]::Delete("$stream.import")
        }
    }
    $result.export_editor_plugin_exclusion = 'res://addons/gut/plugin.cfg'
    $result.export_editor_plugin_exclusions = @($editorPlugins | ForEach-Object { $_.Trim('"') })
    foreach ($required in @('DWM.exe', 'DWM.pck')) {
        if (-not (Test-Path -LiteralPath (Join-Path $package $required) -PathType Leaf)) { throw "Export did not produce $required." }
    }
    & python (Join-Path $repositoryRoot "tools/packaging/normalize_windows_pack.py") (Join-Path $package "DWM.pck")
    if ($LASTEXITCODE -ne 0) { throw "Failed to normalize the Windows pack." }
    # Godot 4.6.3's Windows exporter copies sidecars only when the official
    # template supplies them. Auto D3D12 is active for this project's d3d12
    # Forward Plus renderer; multiarch puts the Agility DLLs under x86_64/.
    $sidecars = @{
        'accesskit.x86_64.dll' = 'accesskit.x86_64.dll'
        'D3D12Core.x86_64.dll' = 'x86_64/D3D12Core.dll'
        'd3d12SDKLayers.x86_64.dll' = 'x86_64/d3d12SDKLayers.dll'
        'WinPixEventRuntime.x86_64.dll' = 'WinPixEventRuntime.dll'
    }
    foreach ($sourceName in $sidecars.Keys) {
        $sourcePath = Join-Path $templates $sourceName
        if (-not (Test-Path -LiteralPath $sourcePath)) { continue }
        $exportedPath = Join-Path $package $sidecars[$sourceName]
        if (-not (Test-Path -LiteralPath $exportedPath) -or
            (Get-FileHash -LiteralPath $sourcePath).Hash -cne (Get-FileHash -LiteralPath $exportedPath).Hash) {
            throw "Windows template sidecar missing or changed: $sourceName"
        }
    }

    # Keep upstream notices as ordinary files alongside the executable, even
    # when their Markdown/text extensions are intentionally absent from the PCK.
    $licenses = Join-Path $package 'licenses'
    foreach ($directory in @('assets', 'art', 'audio', 'addons/dialogic', 'addons/godot_state_charts', 'addons/gd_libvgm')) {
        $sourceDirectory = Join-Path $repositoryRoot $directory
        if (-not (Test-Path -LiteralPath $sourceDirectory -PathType Container)) { continue }
        Get-ChildItem -LiteralPath $sourceDirectory -Recurse -File |
            Where-Object { $_.Extension -ne '.import' -and $_.Name -match '(?i)(license|copying|notice|copyright|ofl)' } | ForEach-Object {
                $relative = [IO.Path]::GetRelativePath($repositoryRoot, $_.FullName)
                $destination = Join-Path $licenses $relative
                New-Item -ItemType Directory -Force -Path ([IO.Path]::GetDirectoryName($destination)) | Out-Null
                Copy-Item -LiteralPath $_.FullName -Destination $destination
                if ((Get-FileHash -LiteralPath $_.FullName).Hash -cne (Get-FileHash -LiteralPath $destination).Hash) {
                    throw "Upstream notice copy changed: $relative"
                }
            }
    }
    foreach ($notice in $externalNotices) {
        if (-not (Test-Path -LiteralPath (Join-Path $licenses $notice) -PathType Leaf)) {
            throw "Missing packaged licence notice: $notice"
        }
    }
    $engineLicenses = Join-Path $licenses 'Godot'
    New-Item -ItemType Directory -Force -Path $engineLicenses | Out-Null

    $validationFailures = [Collections.Generic.List[string]]::new()
    try {
        # Run the exported release executable with its adjacent PCK and no source
        # project, script override, test bootstrap, or pre-existing user state.
        # The official release template rejects --path; WorkingDirectory is the
        # package directory and native discovery must open the adjacent DWM.pck.
        $null = Invoke-CheckedProcess $executable @('--windowed', '--audio-driver', 'Dummy', '--verbose', '--max-fps', '60',
            '--log-file', (Join-Path $output 'smoke.log')) 'smoke' $smokeUser 90
        $profilePath = Join-Path $smokeUser 'appdata/Godot/app_userdata/DWM/profile.json'
        if (-not (Test-Path -LiteralPath $profilePath -PathType Leaf)) { throw 'Exported startup did not create its isolated profile.' }
        $null = Get-Content -LiteralPath $profilePath -Raw | ConvertFrom-Json
        $result.smoke = [ordered]@{ executable = 'DWM.exe'; windowed = $true; isolated_profile_created = $true; ok = $true }
    } catch {
        $result.smoke = [ordered]@{ ok = $false; failure = $_.Exception.Message }
        $validationFailures.Add('Native startup: ' + $_.Exception.Message)
    }

    # Audit the actual PCK using the editor's pack reader from outside the source
    # tree. Hash every runtime JSON/DTL/DCH to prove filters retained its bytes.
    $toolingFiles = @(
        $catalogSources
        'art/asset-paths.csv'
        'data/manifests/authored_week_source.json'
        'data/manifests/dialogic_ids.json'
        'data/manifests/effects.json'
        'data/manifests/schedule_actions.v1.json'
        foreach ($scriptPath in @(
            'scripts/domain/schedule/ScheduleActionRegistry.gd'
            'scripts/domain/schedule/ScheduleStateSchema.gd'
            'scripts/application/run/PresentationCompletionProvenance.gd'
            'scripts/domain/ending/DatingEndingRules.gd'
            'scripts/domain/minesweeper/MinesweeperRoundContract.gd'
            'scripts/localization/LocalizationSchema.gd'
        )) {
            $scriptPath
            "$($scriptPath)c"
            "$scriptPath.remap"
        }
        'data/schemas/desktop-continuation-operation-journal.schema.json'
        'data/schemas/desktop-contract.schema.json'
        'data/schemas/desktop-identity-issuer-boundary.schema.json'
        'data/schemas/desktop-issuer-root.schema.json'
        'data/schemas/minesweeper-contract.schema.json'
        'data/schemas/minesweeper-shop.schema.json'
        'schemas/localization/manifest.schema.json'
        'schemas/localization/ui-locale.schema.json'
        'schemas/manifests/dialogic-contexts.schema.json'
        'schemas/manifests/dialogic-entries.schema.json'
        'schemas/manifests/dialogic-ids.schema.json'
        'schemas/manifests/dialogic-migration.schema.json'
        'schemas/manifests/id-registry.schema.json'
        'schemas/manifests/schedule-actions.schema.json'
        'schemas/manifests/timelines.schema.json'
        'schemas/profile-file-v11.schema.json'
        'schemas/profile-file-v12.schema.json'
        'schemas/profile-file-v13.schema.json'
        'schemas/profile.schema.json'
        'schemas/save/desktop-publication-ledger.schema.json'
    )
    $expected = [ordered]@{}
    foreach ($relative in $packedCatalogs.Keys) {
        $expected["res://$relative"] = (Get-FileHash -LiteralPath $packedCatalogs[$relative]).Hash.ToLowerInvariant()
    }
    foreach ($directory in @('data', 'localization', 'schemas', 'dialogic')) {
        Get-ChildItem -LiteralPath (Join-Path $repositoryRoot $directory) -Recurse -File |
            Where-Object { $_.Extension -in @('.json', '.dtl', '.dch') } | ForEach-Object {
                $relative = [IO.Path]::GetRelativePath($repositoryRoot, $_.FullName).Replace('\', '/')
                if ($relative -like 'schemas/evidence/*' -or $relative -in $toolingFiles) { return }
                $exportInput = if ($originalInputs.ContainsKey($_.FullName)) {
                    Join-Path $stagedInputs $relative
                } else { $_.FullName }
                $expected["res://$relative"] = (Get-FileHash -LiteralPath $exportInput -Algorithm SHA256).Hash.ToLowerInvariant()
            }
    }
    # Godot's "keep" importer preserves these non-resource files during shader baking.
    $rawImports = & git -C $repositoryRoot ls-files -- '*.cfg.import' '*.txt.import' '*LICENSE.import' 'art/environments/paintings/*.jpg.import'
    if ($LASTEXITCODE) { throw 'Cannot enumerate raw export files.' }
    foreach ($metadata in $rawImports) {
        if ($metadata -like 'addons/godot_state_charts/*') { continue }
        $relative = $metadata.Substring(0, $metadata.Length - '.import'.Length)
        if ($relative -in $externalNotices) { continue }
        if ($relative -like 'addons/dialogic/Modules/DefaultLayoutParts/*/part_config.cfg') {
            $toolingFiles += $relative
            continue
        }
        $expected["res://$relative"] = (Get-FileHash -LiteralPath (Join-Path $repositoryRoot $relative)).Hash.ToLowerInvariant()
    }
    if ($expected.Count -eq 0) { throw 'No runtime data files were found to audit.' }
    foreach ($music in @('audio/bgm/menu_theme.nsf', 'audio/bgm/story_theme.nsf')) {
        $expected["res://$music"] = (Get-FileHash -LiteralPath (Join-Path $repositoryRoot $music) -Algorithm SHA256).Hash.ToLowerInvariant()
    }
    $fallback = 'assets/ui/contacts/fonts/dejavu-sans-fallback.ttf'
    $expected["res://$fallback"] = (Get-FileHash -LiteralPath (Join-Path $repositoryRoot $fallback) -Algorithm SHA256).Hash.ToLowerInvariant()
    $fontRoot = 'assets/ui/gallery/fonts'
    $fontSources = Get-Content -LiteralPath (Join-Path $repositoryRoot "$fontRoot/sources.json") -Raw | ConvertFrom-Json
    foreach ($font in $fontSources.pixel_collections) {
        $expected["res://$fontRoot/$($font.file)"] = $font.sha256
    }
    foreach ($font in $fontSources.selected_files) {
        $toolingFiles += "$fontRoot/$($font.file)"
        $toolingFiles += "$fontRoot/$($font.file).import"
    }
    @{ hashes = $expected; excluded = $toolingFiles + $externalNotices; editor_only = $editorOnly } | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath (Join-Path $work 'expected.json') -Encoding utf8NoBOM
    $probe = @'
extends SceneTree

func _initialize() -> void:
    _audit.call_deferred()

func _audit() -> void:
    var audit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
    var expected: Variant = audit.hashes
    if not expected is Dictionary or expected.is_empty():
        push_error("Pack audit received no expected resources")
        await _fail_audit()
        return
    if not _check_resource_indexes(audit.editor_only):
        await _fail_audit()
        return
    var manifest: Script = load("res://scripts/narrative/DialogicEntryManifest.gd")
    var story_file: Script = load("res://scripts/data/StoryFile.gd")
    var timeline_loader: Script = load("res://addons/dialogic/Resources/TimelineResourceLoader.gd")
    var registration_text := ""
    var story: Script = load("res://scripts/localization/StoryLocalization.gd")
    for path: String in expected:
        var digest: String
        if path == manifest.SCENE_STORY_BUNDLE_PATH or path.begins_with("res://localization/story/"):
            var text: String = story_file.read_text(path)
            if FileAccess.file_exists(path) or text.is_empty():
                push_error("Expected only compressed story data: " + path)
                await _fail_audit()
                return
            if path == manifest.SCENE_STORY_BUNDLE_PATH: registration_text = text
            else:
                var catalog: Dictionary = story.catalog(path.get_file().get_basename())
                var lines := PackedStringArray()
                for key: String in catalog:
                    lines.append(JSON.stringify(key) + ":" + JSON.stringify(catalog[key]))
                text = "{\n" + ",\n".join(lines) + "\n}\n"
            digest = text.sha256_text()
        elif path.ends_with(".ttf"):
            var font := ResourceLoader.load(path, "FontFile", ResourceLoader.CACHE_MODE_IGNORE) as FontFile
            var hash_context := HashingContext.new()
            if font == null or hash_context.start(HashingContext.HASH_SHA256) != OK or hash_context.update(font.data) != OK:
                push_error("Cannot verify packed font: " + path)
                await _fail_audit()
                return
            digest = hash_context.finish().hex_encode()
        elif path.begins_with("res://dialogic/timelines/authored_week/") and path.ends_with(".dtl"):
            var timeline_bytes := FileAccess.get_file_as_bytes(path)
            digest = timeline_loader.source_text(timeline_bytes).sha256_text()
        else:
            digest = FileAccess.get_sha256(path)
        if digest != expected[path]:
            push_error("Pack data missing or changed: " + path)
            await _fail_audit()
            return
    for locale: String in story.LOCALES:
        if story.catalog(locale).is_empty():
            push_error("Missing packed story catalogue: " + locale)
            await _fail_audit()
            return
    for relative: String in audit.excluded:
        if FileAccess.file_exists("res://" + relative):
            push_error("Excluded file included in pack: " + relative)
            await _fail_audit()
            return
    if DirAccess.dir_exists_absolute("res://schemas/evidence"):
        push_error("Tooling evidence schemas included in pack")
        await _fail_audit()
        return
    for config in ["res://export_presets.cfg", "res://.mcp.json", "res://skills-lock.json",
            "res://assets/ui/contacts/fonts/sources.json", "res://assets/ui/gallery/fonts/sources.json"]:
        if FileAccess.file_exists(config):
            push_error("Development configuration included in pack: " + config)
            await _fail_audit()
            return
    if DirAccess.get_directories_at("res://.godot/shader_cache").is_empty():
        push_error("Windows release pack contains no baked shader directories")
        await _fail_audit()
        return
    for forbidden: String in ["tests", "tools", "docs", "evidence", "prompt_docs", "art_source", "temp-artifacts",
            "addons/gut", "addons/godot_state_charts", "addons/dialogic/Editor/Common",
            "addons/dialogic/Editor/Events", "addons/dialogic/Editor/Images/Interactable",
            "addons/dialogic/Modules/StyleEditor",
            "addons/dialogic/Editor/Images/Dropdown", "addons/dialogic/Editor/Images/Pieces",
            "addons/dialogic/Example Assets/backgrounds", "addons/dialogic/Example Assets/bbcode_transitions"]:
        if DirAccess.dir_exists_absolute("res://" + forbidden):
            push_error("Development directory included in pack: " + forbidden)
            await _fail_audit()
            return
    if not ResourceLoader.exists("res://addons/dialogic/Editor/CharacterEditor/character_prefix_suffix.gd"):
        push_error("Missing Dialogic character text support")
        await _fail_audit()
        return
    if not FileAccess.file_exists("res://addons/dialogic/plugin.cfg") or not ResourceLoader.exists("res://addons/dialogic/Editor/Images/plugin-icon.svg"):
        push_error("Missing Dialogic plugin marker or shared event icon")
        await _fail_audit()
        return
    if ResourceLoader.exists("res://addons/dialogic/plugin.gd"):
        push_error("Dialogic editor plugin included in pack")
        await _fail_audit()
        return
    var layouts := "res://addons/dialogic/Modules/DefaultLayoutParts/"
    for folder: String in ["Base_TextBubble", "Layer_Textbubble", "Layer_SpeakerPortraitTextbox", "Style_SpeakerTextbox", "Style_TextBubbles"]:
        if DirAccess.dir_exists_absolute(layouts + folder):
            push_error("Unused Dialogic layout included in pack: " + folder)
            await _fail_audit()
            return
    for required: String in [layouts + "Base_Default/default_layout_base.tscn", layouts + "Style_VN_Default/default_vn_style.tres",
            "res://dialogic/styles/witnessed_caption_style.tres", "res://addons/dialogic/Example Assets/next-indicator/next-indicator.png"]:
        if ResourceLoader.load(required) == null:
            push_error("Cannot load Dialogic resource: " + required)
            await _fail_audit()
            return
    for screen: String in ["TimelineEditor/timeline_editor", "CharacterEditor/character_editor", "Settings/settings_editor",
            "editor_main", "editors_manager", "Inspector/inspector_plugin", "TimelineEditor/TextEditor/syntax_highlighter"]:
        var path := "res://addons/dialogic/Editor/" + screen
        if ResourceLoader.exists(path + ".tscn") or ResourceLoader.exists(path + ".gd"):
            push_error("Dialogic authoring screen included in pack: " + screen)
            await _fail_audit()
            return
    for icon: String in ["Unknown.png", "Resources/icon_character.png", "Resources/portrait.svg"]:
        if ResourceLoader.exists("res://addons/dialogic/Editor/Images/" + icon):
            push_error("Dialogic editor icon included in pack: " + icon)
            await _fail_audit()
            return
    for icon: String in ["Audio/icon_music.png", "Audio/icon_sound.png", "Background/icon.png", "Call/icon.png",
            "Character/icon.svg", "Character/icon_position.png", "Character/portrait_position.svg",
            "Character/update_mirror.svg", "Character/update_portrait.svg", "Character/update_position.svg",
            "Character/update_z_index.svg", "Choice/icon.svg", "Clear/clear_background.svg",
            "Clear/clear_characters.svg", "Clear/clear_music.svg", "Clear/clear_positions.svg",
            "Clear/clear_style.svg", "Clear/clear_textbox.svg", "Clear/icon.png", "Comment/icon.png",
            "Condition/icon.svg", "Core/icon.png", "End/icon.png", "Glossary/icon.svg", "History/definition.svg",
            "History/icon.svg", "Jump/icon_jump.png", "Jump/icon_label.png", "Jump/icon_return.svg", "Save/icon.svg",
            "Settings/icon.svg", "Signal/icon.png", "Style/icon.png", "Text/icon.svg", "TextInput/icon.png",
            "Variable/icon.png", "Variable/variable.svg", "Voice/icon.png", "Wait/icon.svg", "WaitInput/icon.svg"]:
        if ResourceLoader.exists("res://addons/dialogic/Modules/" + icon):
            push_error("Dialogic event editor icon included in pack: " + icon)
            await _fail_audit()
            return
    for sample: String in ["Modules/Character/preview_character.tres", "Editor/Images/preview_character.png",
            "Editor/Images/preview_character_speaker.png", "Example Assets/already_read_indicator.gd", "Example Assets/default_event.gd",
            "Example Assets/next-indicator/next-indicator-dialogic-1.png", "Modules/DefaultLayoutParts/Layer_VN_Textbox/textbox_layer_icon.svg"]:
        if ResourceLoader.exists("res://addons/dialogic/" + sample):
            push_error("Dialogic editor sample included in pack: " + sample)
            await _fail_audit()
            return
    for module: String in ["Glossary", "Variable", "Text", "Character", "Audio", "Choice", "History", "Save", "Style"]:
        if not ResourceLoader.exists("res://addons/dialogic/Modules/" + module + "/index.gd"):
            push_error("Missing Dialogic module index: " + module)
            await _fail_audit()
            return
    for screen: String in ["Glossary/glossary_editor", "Variable/variables_editor/variables_editor",
            "Audio/settings_audio", "Choice/settings_choices", "History/settings_history", "Save/settings_save",
            "Text/settings_text", "Character/settings_portraits", "Style/character_settings_style", "Text/character_settings/character_moods_settings"]:
        if ResourceLoader.exists("res://addons/dialogic/Modules/" + screen + ".tscn"):
            push_error("Dialogic module editor included in pack: " + screen)
            await _fail_audit()
            return
    for path in ["res://audio/bgm/menu_theme.nsf", "res://audio/bgm/story_theme.nsf"]:
        var music := ResourceLoader.load(path) as AudioStream
        if music == null or not music.is_class("VGMStream") or music.get_length() != 0:
            push_error("Cannot load looping VRC6 score: " + path)
            await _fail_audit()
            return
    var license_directory: String = OS.get_cmdline_user_args()[1]
    var license_file := FileAccess.open(license_directory.path_join("LICENSE.txt"), FileAccess.WRITE)
    var notices_file := FileAccess.open(license_directory.path_join("THIRD-PARTY-NOTICES.json"), FileAccess.WRITE)
    if license_file == null or notices_file == null:
        push_error("Cannot preserve Godot's built-in copyright notices")
        await _fail_audit()
        return
    license_file.store_string(Engine.get_license_text())
    notices_file.store_string(JSON.stringify({"copyright": Engine.get_copyright_info(), "licenses": Engine.get_license_info()}, "\t"))
    license_file.close()
    notices_file.close()
    # Validate authored DTL against the registration inside the exact release pack.
    # Players reuse prepared tables; this build gate owns the full content check.
    var parser: Script = load("res://scripts/validation/StrictJson.gd")
    var source_root := OS.get_cmdline_user_args()[2]
    var art: Script = load("res://scripts/data/ArtManifest.gd")
    var authored_art: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(source_root.path_join("data/manifests/art_placements.json")))
    if not art.reload_placements() or var_to_bytes(art._catalog()) != var_to_bytes(authored_art):
        push_error("Packed art placements differ from source")
        await _fail_audit()
        return
    var paintings := {}
    for id: String in authored_art.assets:
        var path: String = authored_art.assets[id].get("path", "")
        if not path.begins_with("res://art/environments/paintings/") or not path.ends_with(".jpg") or paintings.has(path):
            continue
        paintings[path] = true
        var texture: Texture2D = art.get_texture(id, art.get_expected_size(path))
        if not expected.has(path) or FileAccess.file_exists(path + ".import") or texture == null or texture.resource_path != path or not is_same(texture, art.get_texture(id)):
            push_error("Invalid packed painting: " + path)
            await _fail_audit()
            return
    var ui_manifest: Dictionary = parser.parse_object(FileAccess.get_file_as_string("res://localization/manifest.json"))
    var schema: Script = load(source_root.path_join("scripts/localization/LocalizationSchema.gd"))
    if schema == null or not ui_manifest.get("ok", false) or not schema.validate_manifest(ui_manifest.value).ok:
        push_error("Pack UI localization manifest is invalid")
        await _fail_audit()
        return
    for profile: Dictionary in ui_manifest.value.font_profiles:
        for file: String in profile.font_files:
            var font_path := "res://localization/" + file
            if not ResourceLoader.load(font_path) is Font:
                push_error("Cannot load packed UI font: " + font_path)
                await _fail_audit()
                return
    var ui: Dictionary = load("res://scripts/localization/LocalizationCatalog.gd").load_bundle()
    if not ui.ok:
        push_error("Cannot load packed UI catalogs")
        await _fail_audit()
        return
    for record in ui_manifest.value.locales:
        var source_path := source_root.path_join("localization").path_join(record.ui_file)
        var authored_ui: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(source_path))
        var texts := {}
        for message: Dictionary in authored_ui.messages:
            texts[message.id] = message.text
        var restored: Dictionary = ui.value.catalogs[record.id]
        if restored.locale != record.id or restored.schema_version != 2 or texts.is_empty() \
                or var_to_bytes(restored.messages) != var_to_bytes(texts):
            push_error("Packed UI messages differ from source for " + record.id)
            await _fail_audit()
            return
    var presentation: Script = load("res://scripts/domain/narrative/PresentationSignature.gd")
    var reference: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(source_root.path_join("data/manifests/dialogic_entries.json")))
    for original: Dictionary in reference.entries:
        var projected := original
        if original.entry_id != "ending.alone.normal":
            projected = {}
            for field: String in ["entry_id", "day", "role", "ending_id", "allowed_ending_forms", "presentation_signature_schema"]:
                projected[field] = original[field]
        var located: Dictionary = presentation.entry_record_view(original.entry_id)
        if not located.ok or var_to_bytes(located.value) != var_to_bytes(projected):
            push_error("Packed presentation entry differs from source: " + original.entry_id)
            await _fail_audit()
            return
    var timelines: Dictionary = ProjectSettings.get_setting("dialogic/directories/dtl_directory", {})
    var sorted_identifiers := timelines.keys()
    sorted_identifiers.sort()
    if timelines.is_empty() or timelines.keys() != sorted_identifiers:
        push_error("Expected a nonempty timeline directory in canonical identifier order")
        await _fail_audit()
        return
    var contexts: Dictionary = parser.parse_object(FileAccess.get_file_as_string("res://data/manifests/dialogic_contexts.json"))
    if not contexts.get("ok", false) or contexts.value.schemas.size() != 1 or contexts.value.schemas[0].entry_id != "ending.alone.normal":
        push_error("Expected only the historical ending context in the pack")
        await _fail_audit()
        return
    var registration: Dictionary = parser.parse_object(registration_text)
    if not registration.get("ok", false):
        push_error("Pack story registration is unavailable")
        await _fail_audit()
        return
    var structural: Dictionary = load("res://scripts/domain/narrative/SceneEventContract.gd").validate_bundle_structure(registration.value)
    if not structural.get("ok", false):
        push_error("Pack story structure validation failed: " + str(structural))
        await _fail_audit()
        return
    var writer: Script = load("res://scripts/validation/CanonicalJsonWriter.gd")
    var canonical: Dictionary = writer.stringify(registration.value)
    if not canonical.get("ok", false) or registration_text != str(canonical.value) + "\n" or registration_text.trim_suffix("\n").sha256_text() != structural.value.fingerprint:
        push_error("Pack registration is not the canonical fingerprint input")
        await _fail_audit()
        return
    var authored: Dictionary = manifest.validate_scene_registration(registration.value)
    if not authored.get("ok", false):
        push_error("Pack authored story validation failed: " + str(authored))
        await _fail_audit()
        return
    var entries: Dictionary = manifest.load_default()
    var ids: Dictionary = manifest.load_ids_default()
    if not entries.ok or not ids.ok or entries.value != registration.value.entry_manifest or ids.value != registration.value.ids_registry:
        push_error("Player dialogue tables differ from packed story registration")
        await _fail_audit()
        return
    for line: Dictionary in ids.value.lines:
        var resolved: Dictionary = manifest.validate_line_id(entries.value, line.owning_entry_id, line.line_id)
        if not resolved.ok or resolved.value != line:
            push_error("Player cannot resolve registered line: " + line.line_id)
            await _fail_audit()
            return
    var passages: Dictionary = load("res://scripts/narrative/ScenePassageCatalog.gd").inspect(registration.value.duplicate(true))
    var generated: Dictionary = parser.parse_object(FileAccess.get_file_as_string("res://data/manifests/scene_passages.json"))
    if not passages.get("ok", false) or not generated.get("ok", false) or not writer._deep_same(generated.value, passages.value):
        push_error("Pack passage catalogue differs from authored registration")
        await _fail_audit()
        return
    print("WINDOWS_PACK_DATA_VERIFIED count=" + str(expected.size()))
    await root.get_node("ApplicationBootstrap").request_quit()

func _check_resource_indexes(excluded: Array) -> bool:
    # Godot 4.6.3 writes a count followed by (uint64 UID, Pascal path) pairs.
    var cache := FileAccess.open("res://.godot/uid_cache.bin", FileAccess.READ)
    if cache == null:
        push_error("Missing packed UID cache")
        return false
    var count := cache.get_32()
    var paths := PackedStringArray()
    for index in count:
        cache.get_64()
        paths.append(cache.get_pascal_string())
    if count == 0 or cache.get_position() != cache.get_length():
        push_error("Unexpected UID cache layout")
        return false
    var classes := ProjectSettings.get_global_class_list()
    if classes.is_empty():
        push_error("Missing packed global classes")
        return false
    for entry in classes:
        if not ResourceLoader.exists(entry.path):
            push_error("Missing packed class script: " + entry.path)
            return false
        paths.append(entry.path)
    for path in paths:
        for folder: String in excluded:
            if path.begins_with("res://" + folder + "/"):
                push_error("Development path in packed resource index: " + path)
                return false
    return true

func _fail_audit() -> void:
    await root.get_node("StartupLoader").shutdown()
    quit(1)
'@
    $probePath = Join-Path $work 'verify_pack.gd'
    Set-Content -LiteralPath $probePath -Value $probe -Encoding utf8NoBOM
    try {
        # The external editor resolves a packed GDExtension relative to its project path.
        # The exported player resolves this same DLL beside its executable.
        $audioDll = 'gd_libvgm.windows.template_release.x86_64.single.dll'
        $auditRoot = Join-Path $work 'editor-audit'
        $audioDirectory = Join-Path $auditRoot 'addons/gd_libvgm/bin/windows'
        New-Item -ItemType Directory -Force -Path $audioDirectory | Out-Null
        Copy-Item -LiteralPath (Join-Path $package $audioDll) -Destination $audioDirectory
        $auditLog = Invoke-CheckedProcess $env:GODOT_CONSOLE_PATH @('--headless', '--verbose', '--path', $auditRoot,
            '--main-pack', (Join-Path $package 'DWM.pck'), '--script', $probePath,
            '--log-file', (Join-Path $output 'pack-audit.log'), '--', (Join-Path $work 'expected.json'), $engineLicenses, $repositoryRoot) 'pack-audit' $exportUser
        if ($auditLog -notmatch "WINDOWS_PACK_DATA_VERIFIED count=$($expected.Count)\b") { throw 'Pack audit did not report success.' }
        $result.pack_audit = [ordered]@{ ok = $true; runtime_data_files_verified = $expected.Count }
    } catch {
        $result.pack_audit = [ordered]@{ ok = $false; failure = $_.Exception.Message }
        $validationFailures.Add('Pack audit: ' + $_.Exception.Message)
    }
    if ($validationFailures.Count -ne 0) { throw ($validationFailures -join '; ') }

    [string[]]$paths = @(Get-ChildItem -LiteralPath $package -Recurse -File -Force | ForEach-Object {
        [IO.Path]::GetRelativePath($package, $_.FullName).Replace('\', '/')
    })
    [Array]::Sort($paths, [StringComparer]::Ordinal)
    $files = @(foreach ($relative in $paths) {
        $file = Get-Item -LiteralPath (Join-Path $package $relative) -Force
        [ordered]@{ path = $relative; bytes = $file.Length
            sha256 = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant() }
    })
    $result.runtime_data_files_verified = $expected.Count
    $result.files = $files
    $result.ok = $true
    $result | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $package 'validation.json') -Encoding utf8
    $zipPath = Join-Path $output 'DWM-windows-x86_64-validation.zip'
    $zipMembers = $paths + 'validation.json'
    $memberHashes = [Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
    foreach ($file in $files) { $memberHashes.Add($file.path, $file.sha256) }
    $memberHashes.Add('validation.json', (Get-FileHash -LiteralPath (Join-Path $package 'validation.json')).Hash)
    $sevenZip = Get-Command 7z.exe -CommandType Application -ErrorAction SilentlyContinue
    if ($sevenZip) {
        Push-Location -LiteralPath $package
        try {
            & $sevenZip.Source a -tzip -mm=Deflate -mx=9 -mfb=128 -mpass=7 -mtm=off $zipPath @zipMembers
            if ($LASTEXITCODE -ne 0) { throw "7-Zip compression failed with exit code $LASTEXITCODE." }
        } finally {
            Pop-Location
        }
        $encoder = "7-Zip $($sevenZip.Version)"
    } else {
        $level = [IO.Compression.CompressionLevel]::Optimal
        if ([Enum]::IsDefined([IO.Compression.CompressionLevel], 'SmallestSize')) {
            $level = [IO.Compression.CompressionLevel]::SmallestSize
        }
        Write-ValidationZip $package $zipPath $zipMembers $level
        $encoder = ".NET $level"
    }
    $archive = [IO.Compression.ZipFile]::OpenRead($zipPath)
    try {
        if ($archive.Entries.Count -ne $zipMembers.Count) { throw 'Unexpected validation ZIP member count.' }
        foreach ($path in $zipMembers) {
            $entry = $archive.GetEntry($path)
            if ($null -eq $entry) { throw "Missing validation ZIP member: $path" }
            $stream = $entry.Open()
            try {
                if ((Get-FileHash -Algorithm SHA256 -InputStream $stream).Hash -ine $memberHashes[$path]) {
                    throw "Validation ZIP content changed: $path"
                }
            } finally { $stream.Dispose() }
        }
        $exeBytes = $archive.GetEntry('DWM.exe').CompressedLength
        $pckBytes = $archive.GetEntry('DWM.pck').CompressedLength
    } finally {
        $archive.Dispose()
    }
    $zipHash = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
    "$zipHash  $([IO.Path]::GetFileName($zipPath))" | Set-Content -LiteralPath (Join-Path $output 'SHA256SUMS.txt') -Encoding ascii
    $result.archive = [ordered]@{ file = [IO.Path]::GetFileName($zipPath); bytes = (Get-Item -LiteralPath $zipPath).Length; sha256 = $zipHash }
    $receipt = [ordered]@{
        ok = $true; commit = $result.commit; engine = $result.engine
        runtime_data_files_verified = $expected.Count
        templates_sha256 = $expectedTemplateHash
        release_template = $result.release_template
        executable_bytes = ($files | Where-Object { $_.path -ceq 'DWM.exe' }).bytes
        pck_bytes = ($files | Where-Object { $_.path -ceq 'DWM.pck' }).bytes
        executable_sha256 = ($files | Where-Object { $_.path -ceq 'DWM.exe' }).sha256
        pck_sha256 = ($files | Where-Object { $_.path -ceq 'DWM.pck' }).sha256
        archive_encoder = $encoder
        compressed_executable_bytes = $exeBytes
        compressed_pck_bytes = $pckBytes
        archive = $result.archive
    }
    if ($CompactArchive) {
        if (-not $sevenZip) { throw 'The compact build requires 7-Zip.' }
        $compactDir = New-Item -ItemType Directory -Path (Join-Path $output 'compact')
        $compactName = 'DWM-windows-x86_64.7z'
        $compactPath = Join-Path $compactDir.FullName $compactName
        Push-Location -LiteralPath $package
        try {
            $options = @('a', '-t7z', '-mx=9', '-mqs=on', '-ms=on', '-mmt=2', '-mtm=off')
            & $sevenZip.Source @options '-m0=LZMA2:d=16m:lc=4:pb=0:fb=273' '-xr!*.exe' '-xr!*.dll' $compactPath '*'
            if ($LASTEXITCODE -ne 0) { throw "Compact data compression failed with exit code $LASTEXITCODE." }
            & $sevenZip.Source @options '-m0=LZMA2:d=24m:lc=4:pb=2:fb=273' -r $compactPath '*.exe' '*.dll'
            if ($LASTEXITCODE -ne 0) { throw "Compact compression failed with exit code $LASTEXITCODE." }
        } finally {
            Pop-Location
        }
        $unpacked = Join-Path $work 'compact-check'
        & $sevenZip.Source x -mmt=1 $compactPath "-o$unpacked"
        if ($LASTEXITCODE -ne 0) { throw "Compact extraction failed with exit code $LASTEXITCODE." }

        foreach ($entry in Get-ChildItem -LiteralPath $unpacked -Recurse -File -Force) {
            $relative = [IO.Path]::GetRelativePath($unpacked, $entry.FullName).Replace('\', '/')
            if (-not $memberHashes.ContainsKey($relative) -or
                (Get-FileHash -LiteralPath $entry.FullName).Hash -ine $memberHashes[$relative]) {
                throw "Unexpected compact package file or hash: $relative"
            }
            $null = $memberHashes.Remove($relative)
        }
        if ($memberHashes.Count) { throw "Missing compact package files: $($memberHashes.Keys -join ', ')" }
        $compactHash = (Get-FileHash -LiteralPath $compactPath).Hash.ToLowerInvariant()
        "$compactHash  $compactName" | Set-Content -LiteralPath (Join-Path $compactDir.FullName 'SHA256SUMS.txt') -Encoding ascii
        $result.compact_archive = [ordered]@{ file = $compactName; bytes = (Get-Item -LiteralPath $compactPath).Length
            sha256 = $compactHash; verified_files = $files.Count + 1 }
        $receipt.compact_archive = $result.compact_archive
    }
    Write-Host ('WINDOWS_EXPORT_RECEIPT ' + ($receipt | ConvertTo-Json -Depth 4 -Compress))
    Write-Host "WINDOWS_EXPORT_VALIDATED: $zipPath"
} catch {
    $result.ok = $false
    $result.failure = $_.Exception.Message
    throw
} finally {
    $result | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $output 'validation.json') -Encoding utf8
    # All retained diagnostics and distributable files are outside this unique scratch directory.
    if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
}
