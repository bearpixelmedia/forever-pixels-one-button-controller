# Fails when the addon's version is not identical everywhere it is declared.
#
# The .toc is the one place a release bumps. The changelog's top entry must
# agree, no .lua file may hardcode a version, and any archive already in dist/
# must be named after the same version.
#
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File scripts/verify-version.ps1

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$tocPath = Join-Path $root 'ForeverOneButtonPad\ForeverPixels_OneButtonPad.toc'
$logPath = Join-Path $root 'CHANGELOG.md'
$problems = New-Object System.Collections.ArrayList

function Add-Problem([string]$text) {
    [void]$problems.Add($text)
}

# --- the TOC -------------------------------------------------------------
$tocVersion = $null
if (-not (Test-Path $tocPath)) {
    Add-Problem "missing $tocPath"
} else {
    $toc = Get-Content -Raw -Path $tocPath
    $m = [regex]::Match($toc, '(?m)^##\s*Version:\s*(\S+)')
    if (-not $m.Success) {
        Add-Problem 'the TOC has no "## Version:" line'
    } else {
        $tocVersion = $m.Groups[1].Value
    }
}

# --- the changelog's top entry -------------------------------------------
$logVersion = $null
if (-not (Test-Path $logPath)) {
    Add-Problem "missing $logPath"
} else {
    $log = Get-Content -Raw -Path $logPath
    $m = [regex]::Match($log, '(?m)^##\s+(\d+\.\d+\.\d+)')
    if (-not $m.Success) {
        Add-Problem 'CHANGELOG.md has no "## <version>" heading'
    } else {
        $logVersion = $m.Groups[1].Value
    }
}

if ($tocVersion -and $logVersion -and ($tocVersion -ne $logVersion)) {
    Add-Problem "the TOC says $tocVersion and the changelog says $logVersion"
}

# --- no version written into Lua -----------------------------------------
$luaFiles = @(Get-ChildItem -Path (Join-Path $root 'ForeverOneButtonPad') -Recurse -Filter '*.lua')
$hardcoded = @($luaFiles | Select-String -Pattern 'version\s*=\s*"\d+\.\d+\.\d+"')
foreach ($hit in $hardcoded) {
    Add-Problem ("a version is written into {0}:{1} - read it from the TOC instead" -f $hit.Filename, $hit.LineNumber)
}

# --- archives already built ----------------------------------------------
$dist = Join-Path $root 'dist'
$zips = @()
if ((Test-Path $dist) -and $tocVersion) {
    $zips = @(Get-ChildItem -Path $dist -Filter 'ForeverPixels_OneButtonPad-*.zip' -File)
    foreach ($zip in $zips) {
        $expected = @("ForeverPixels_OneButtonPad-$tocVersion.zip", "ForeverPixels_OneButtonPad-Migration-$tocVersion.zip")
        if ($zip.Name -notin $expected) {
            Add-Problem "dist/$($zip.Name) does not match the current release"
        }
    }
}

# --- report --------------------------------------------------------------
if ($tocVersion) { Write-Host "TOC version:        $tocVersion" }
if ($logVersion) { Write-Host "changelog top:      $logVersion" }
Write-Host ("lua files scanned:  {0} (no hardcoded version)" -f $luaFiles.Count)
Write-Host ("archives in dist/:  {0}" -f $zips.Count)

if ($problems.Count -gt 0) {
    foreach ($p in $problems) { Write-Host "FAIL: $p" }
    exit 1
}

Write-Host "verify-version: ok - one version, declared once"
exit 0
