# Builds dist\ForeverPixels_OneButtonPad-<version>.zip to the manifest in GOAL.md
# section 9, and refuses to build when anything in the manifest is missing.
#
# What goes in: the addon folder with the TOC, every .lua the TOC loads, the
# README and the licence. What never goes in: GOAL.md, CHANGELOG.md, scripts/,
# the git folder and anything outside the addon folder.
#
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File scripts/package.ps1

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$addon = Join-Path $root 'ForeverOneButtonPad'
$packageName = 'ForeverPixels_OneButtonPad'
$tocPath = Join-Path $addon ($packageName + '.toc')
$problems = New-Object System.Collections.ArrayList

if (-not (Test-Path $tocPath)) {
    Write-Host "FAIL: missing $tocPath"
    exit 2
}

$toc = Get-Content -Raw -Path $tocPath
$m = [regex]::Match($toc, '(?m)^##\s*Version:\s*(\S+)')
if (-not $m.Success) {
    Write-Host 'FAIL: the TOC has no "## Version:" line'
    exit 2
}
$version = $m.Groups[1].Value

# Everything the zip must carry, relative to the addon folder.
$manifest = New-Object System.Collections.ArrayList
[void]$manifest.Add($packageName + '.toc')
[void]$manifest.Add('README.md')
[void]$manifest.Add('Media\native-outline.tga')
foreach ($line in ($toc -split "`r?`n")) {
    if ($line -match '\.lua\s*$') { [void]$manifest.Add($line.Trim()) }
}

# The licence sits at the repository root and is copied in.
$license = Join-Path $root 'LICENSE'
if (-not (Test-Path $license)) { [void]$problems.Add('LICENSE') }

foreach ($rel in $manifest) {
    if (-not (Test-Path (Join-Path $addon $rel))) { [void]$problems.Add($rel) }
}

if ($problems.Count -gt 0) {
    Write-Host "package: refused - the manifest is not complete (version $version)"
    foreach ($p in $problems) { Write-Host "  missing: $p" }
    Write-Host 'Nothing was written. A zip without these files is not the release the plan describes.'
    exit 2
}

$dist = Join-Path $root 'dist'
if (-not (Test-Path $dist)) { [void](New-Item -ItemType Directory -Path $dist) }
$zip = Join-Path $dist "$packageName-$version.zip"
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$temporary = Join-Path $dist ([guid]::NewGuid().ToString() + '.tmp')
try {
    $output = [System.IO.Compression.ZipFile]::Open($temporary, [System.IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($rel in $manifest) {
            $entry = $packageName + '/' + $rel.Replace('\', '/')
            [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($output, (Join-Path $addon $rel), $entry)
        }
        [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($output, $license, ($packageName + '/LICENSE'))
    } finally {
        $output.Dispose()
    }
    if (Test-Path -LiteralPath $zip) {
        [System.IO.File]::Replace($temporary, $zip, [NullString]::Value)
    } else {
        [System.IO.File]::Move($temporary, $zip)
    }
} finally {
    if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary }
}

$archive = [System.IO.Compression.ZipFile]::OpenRead($zip)
try {
    Write-Host "package: built dist\$packageName-$version.zip"
    foreach ($entry in $archive.Entries) { Write-Host ("  {0}" -f $entry.FullName) }
    Write-Host ("package: {0} entries, {1} bytes" -f $archive.Entries.Count, (Get-Item $zip).Length)
} finally {
    $archive.Dispose()
}
$migration = Join-Path $root 'migration\ForeverOneButtonPad'
Compress-Archive -LiteralPath $migration -DestinationPath (Join-Path $dist "$packageName-Migration-$version.zip") -Force
exit 0
