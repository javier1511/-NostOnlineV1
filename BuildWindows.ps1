[CmdletBinding()]
param(
    # The default is the same version-pinned console editor used by this project.
    [string]$GodotPath = (Join-Path $env:LOCALAPPDATA 'NostOnlineTools\Godot\Godot_v4.7.2-stable_win64_console.exe'),
    [switch]$NoTemplateDownload,
    # Keep the current playable EXE available while preparing a new release.
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9_-]*$')]
    [string]$ReleaseName
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProjectRoot = $PSScriptRoot
$GodotVersion = '4.7.2'
$TemplateRoot = Join-Path $env:APPDATA ("Godot\export_templates\{0}.stable" -f $GodotVersion)
$TemplatePath = Join-Path $TemplateRoot 'windows_release_x86_64.exe'
$TemplateManifest = Join-Path $ProjectRoot 'build-tools\windows-template.json'
$FetchScript = Join-Path $ProjectRoot 'build-tools\fetch_windows_template.py'
$PresetPath = Join-Path $ProjectRoot 'export_presets.cfg'
$BaseOutputDirectory = Join-Path $ProjectRoot 'windows_build'
$OutputDirectory = if ($ReleaseName) { Join-Path $BaseOutputDirectory $ReleaseName } else { $BaseOutputDirectory }
$OutputExe = Join-Path $OutputDirectory 'NostOnline.exe'
$CompatibilityLauncher = Join-Path $OutputDirectory 'JugarCompatible.cmd'
$Readme = Join-Path $OutputDirectory 'LEEME.txt'
$ReleaseZip = Join-Path $OutputDirectory 'NostOnline-Windows-x64.zip'

function Assert-X64Executable([string]$Path, [long]$MinimumBytes) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw ("Executable missing: {0}" -f $Path)
    }
    $stream = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    $reader = [IO.BinaryReader]::new($stream)
    try {
        if ($stream.Length -lt $MinimumBytes -or $stream.Length -lt 64 -or $reader.ReadUInt16() -ne 0x5A4D) {
            throw ("Invalid or incomplete PE executable: {0}" -f $Path)
        }
        $stream.Position = 0x3C
        $offset = $reader.ReadUInt32()
        if ($offset -lt 64 -or $offset -gt $stream.Length - 24) {
            throw ("Invalid PE header offset: {0}" -f $Path)
        }
        $stream.Position = $offset
        if ($reader.ReadUInt32() -ne 0x00004550 -or $reader.ReadUInt16() -ne 0x8664) {
            throw ("Executable is not Windows x86_64: {0}" -f $Path)
        }
    } finally {
        $reader.Dispose()
    }
}

function Assert-EmbeddedProject([string]$Path, [long]$TemplateBytes) {
    Assert-X64Executable $Path ($TemplateBytes + 1048576)
    # Godot writes a GDPC footer after an embedded project data pack. Validate
    # either the end of the executable or the named embedded PE section.
    $stream = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    $reader = [IO.BinaryReader]::new($stream)
    try {
        $magic = [Text.Encoding]::ASCII.GetBytes('GDPC')
        $stream.Position = $stream.Length - 4
        $trailer = $reader.ReadBytes(4)
        if ([BitConverter]::ToUInt32($trailer, 0) -eq [BitConverter]::ToUInt32($magic, 0)) {
            return
        }
        $stream.Position = 0x3C
        $pe = [long]$reader.ReadUInt32()
        $stream.Position = $pe + 6
        $sectionCount = [int]$reader.ReadUInt16()
        $stream.Position = $pe + 20
        $optionalHeaderSize = [int]$reader.ReadUInt16()
        $table = $pe + 24 + $optionalHeaderSize
        for ($i = 0; $i -lt $sectionCount; $i++) {
            $stream.Position = $table + 40 * $i
            $name = [Text.Encoding]::ASCII.GetString($reader.ReadBytes(8)).TrimEnd([char]0)
            if ($name -ne 'pck') { continue }
            $stream.Position = $table + 40 * $i + 16
            $rawSize = [long]$reader.ReadUInt32()
            $rawOffset = [long]$reader.ReadUInt32()
            if ($rawSize -gt 1048576 -and $rawOffset -ge 0 -and $rawOffset -le $stream.Length - 4) {
                $stream.Position = $rawOffset
                $embedded = $reader.ReadBytes(4)
                if ($embedded.Length -eq 4 -and [BitConverter]::ToUInt32($embedded, 0) -eq [BitConverter]::ToUInt32($magic, 0)) {
                    return
                }
            }
        }
        throw 'Embedded Godot data pack not found; refusing to package an executable that may require a loose .pck.'
    } finally {
        $reader.Dispose()
    }
}

if (-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
    throw ("Godot console editor not found: {0}. Pass -GodotPath to the {1} stable x64 editor." -f $GodotPath, $GodotVersion)
}
$GodotPath = (Resolve-Path -LiteralPath $GodotPath).Path
$editorVersionLines = & $GodotPath --version
$editorVersionExit = $LASTEXITCODE
$editorVersion = $editorVersionLines | Select-Object -First 1
if ($editorVersionExit -ne 0 -or -not $editorVersion -or ([string]$editorVersion) -notmatch ('^' + [regex]::Escape($GodotVersion) + '\.stable(?:\.|$)')) {
    throw ("Expected Godot {0}.stable; got {1}." -f $GodotVersion, $editorVersion)
}

if (-not (Test-Path -LiteralPath $TemplatePath -PathType Leaf)) {
    if ($NoTemplateDownload) {
        throw ("Windows template missing: {0}" -f $TemplatePath)
    }
    if (-not (Test-Path -LiteralPath $FetchScript -PathType Leaf)) {
        throw "Missing version-pinned template downloader: $FetchScript"
    }
    $pythonCommand = Get-Command 'python.exe' -ErrorAction SilentlyContinue
    if ($null -ne $pythonCommand) {
        & $pythonCommand.Source $FetchScript
    } else {
        $pyCommand = Get-Command 'py.exe' -ErrorAction SilentlyContinue
        if ($null -eq $pyCommand) { throw 'Python 3.11+ is required to obtain the missing official template.' }
        & $pyCommand.Source -3 $FetchScript
    }
    if ($LASTEXITCODE -ne 0) { throw 'Official Windows template download failed.' }
}
Assert-X64Executable $TemplatePath (20 * 1048576)
$versionFile = Join-Path $TemplateRoot 'version.txt'
if ((Test-Path -LiteralPath $versionFile -PathType Leaf) -and ((Get-Content -LiteralPath $versionFile -Raw).Trim() -ne "$GodotVersion.stable")) {
    throw ("Unexpected export template version marker: {0}" -f $versionFile)
}
$TemplateLength = (Get-Item -LiteralPath $TemplatePath).Length
if (Test-Path -LiteralPath $TemplateManifest -PathType Leaf) {
    $templateRecord = Get-Content -LiteralPath $TemplateManifest -Raw | ConvertFrom-Json
    if ($templateRecord.version -eq $GodotVersion -and $templateRecord.file_sha256) {
        $actualHash = (Get-FileHash -LiteralPath $TemplatePath -Algorithm SHA256).Hash
        if ($TemplateLength -ne [long]$templateRecord.file_size -or $actualHash -ne [string]$templateRecord.file_sha256) {
            throw 'Windows template does not match the downloaded official template checksum.'
        }
    }
}
if (-not (Test-Path -LiteralPath $PresetPath -PathType Leaf)) { throw 'export_presets.cfg is missing.' }
$presetText = Get-Content -LiteralPath $PresetPath -Raw
$presetSections = [regex]::Matches($presetText, '(?ms)^\[preset\.(\d+)\][^\S\r\n]*\r?\n(.*?)(?=^\[preset\.|\z)')
$windowsIndex = $null
foreach ($section in $presetSections) {
    if ($section.Groups[2].Value -match '(?m)^name="Windows"\s*$' -and $section.Groups[2].Value -match '(?m)^platform="Windows Desktop"\s*$') {
        $windowsIndex = $section.Groups[1].Value
        break
    }
}
if ($null -eq $windowsIndex) { throw 'Windows export preset is missing.' }
$optionsPattern = '(?ms)^\[preset\.' + [regex]::Escape($windowsIndex) + '\.options\][^\S\r\n]*\r?\n(.*?)(?=^\[preset\.|\z)'
$options = [regex]::Match($presetText, $optionsPattern)
if (-not $options.Success -or $options.Groups[1].Value -notmatch '(?m)^binary_format/embed_pck=true\s*$') {
    throw 'Windows preset must embed its project data pack.'
}

New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
if (-not (Test-Path -LiteralPath (Join-Path $OutputDirectory '.gdignore') -PathType Leaf)) {
    [IO.File]::WriteAllText((Join-Path $OutputDirectory '.gdignore'), '', [Text.UTF8Encoding]::new($false))
}
foreach ($artifact in @($CompatibilityLauncher, $Readme)) {
    if ($ReleaseName -and -not (Test-Path -LiteralPath $artifact -PathType Leaf)) {
        $source = Join-Path $BaseOutputDirectory (Split-Path -Leaf $artifact)
        if (Test-Path -LiteralPath $source -PathType Leaf) {
            Copy-Item -LiteralPath $source -Destination $artifact
        }
    }
    if (-not (Test-Path -LiteralPath $artifact -PathType Leaf)) {
        throw ("Portable package companion missing: {0}" -f $artifact)
    }
}

Write-Host ("Exporting Windows x64 from Godot {0}..." -f $editorVersion)
& $GodotPath --headless --path $ProjectRoot --export-release Windows $OutputExe
if ($LASTEXITCODE -ne 0) { throw ("Godot Windows export failed (exit {0})." -f $LASTEXITCODE) }
Assert-EmbeddedProject $OutputExe $TemplateLength

Add-Type -AssemblyName System.IO.Compression.FileSystem
$temporaryZip = Join-Path $OutputDirectory ('.NostOnline-export-{0}.zip' -f $PID)
try {
    Compress-Archive -LiteralPath @($OutputExe, $CompatibilityLauncher, $Readme) -DestinationPath $temporaryZip -CompressionLevel Optimal -Force
    $archive = [IO.Compression.ZipFile]::OpenRead($temporaryZip)
    try {
        $expected = @('NostOnline.exe', 'JugarCompatible.cmd', 'LEEME.txt')
        if ($archive.Entries.Count -ne $expected.Count) { throw 'Unexpected number of portable ZIP members.' }
        foreach ($name in $expected) {
            $entry = $archive.GetEntry($name)
            if ($null -eq $entry -or $entry.Length -ne (Get-Item -LiteralPath (Join-Path $OutputDirectory $name)).Length) {
                throw ("Invalid or missing portable ZIP member: {0}" -f $name)
            }
        }
    } finally {
        $archive.Dispose()
    }
    Move-Item -LiteralPath $temporaryZip -Destination $ReleaseZip -Force
} finally {
    if (Test-Path -LiteralPath $temporaryZip -PathType Leaf) {
        Remove-Item -LiteralPath $temporaryZip -Force
    }
}
$exeItem = Get-Item -LiteralPath $OutputExe
$zipItem = Get-Item -LiteralPath $ReleaseZip
Write-Host ("Windows EXE ready: {0} ({1:N1} MiB)" -f $exeItem.FullName, ($exeItem.Length / 1MB))
Write-Host ("Portable ZIP ready: {0} ({1:N1} MiB)" -f $zipItem.FullName, ($zipItem.Length / 1MB))
Write-Host ("EXE SHA256: {0}" -f (Get-FileHash -LiteralPath $OutputExe -Algorithm SHA256).Hash)
Write-Host ("ZIP SHA256: {0}" -f (Get-FileHash -LiteralPath $ReleaseZip -Algorithm SHA256).Hash)
