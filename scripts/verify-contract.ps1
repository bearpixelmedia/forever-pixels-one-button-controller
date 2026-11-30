# Fails when Forever One Button stops publishing anything this addon reads.
#
# This addon binds to the other addon's frames and fields by name. That is a
# runtime contract, not a private API, so it is checked against upstream on
# every release instead of being trusted.
#
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File scripts/verify-contract.ps1

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$root = Split-Path -Parent $PSScriptRoot
$base = 'https://raw.githubusercontent.com/DoctorB/forever-one-button/main/ForeverOneButton'
$problems = New-Object System.Collections.ArrayList

# file, literal that must appear, what it is in this addon
$checks = @(
    @('Panel/Actions.lua',      'ForeverOneButtonCell',        'cell frame name'),
    @('Panel/Actions.lua',      'type1',                       'cell action attribute'),
    @('Panel/Actions.lua',      'ClearOverrideBindings',        'override ownership'),
    @('Panel/Grid.lua',         'ForeverOneButtonGrid',        'grid frame'),
    @('Panel/Grid.lua',         'ForeverOneButtonQueueStrip',  'queue strip frame'),
    @('Panel/Grid.lua',         'queuePosition',               'queue position field'),
    @('Panel/Grid.lua',         'queueReady',                  'queue ready field'),
    @('Panel/Grid.lua',         'burst',                       'burst cue field'),
    @('Panel/Grid.lua',         'positionText',                'position text field'),
    @('Panel/Grid.lua',         'SetText("!")',                'interrupt mark'),
    @('Panel/Grid.lua',         'SetText("D")',                'defensive mark'),
    @('Panel/Reminders.lua',    'ForeverOneButtonReminders',   'reminder row frame'),
    @('Core/Settings.lua',      'ForeverOneButtonDB',          'account saved variables'),
    @('Core/Settings.lua',      'keys',                        'cell keys table')
)

$cache = @{}
foreach ($check in $checks) {
    $file = $check[0]
    $literal = $check[1]
    $label = $check[2]

    if (-not $cache.ContainsKey($file)) {
        $uri = "$base/$file"
        try {
            $cache[$file] = (Invoke-WebRequest -UseBasicParsing -Uri $uri -TimeoutSec 45).Content
        } catch {
            [void]$problems.Add("could not read $uri - $($_.Exception.Message)")
            continue
        }
    }

    if ($cache[$file].Contains($literal)) {
        Write-Host ("ok    {0,-22} {1,-26} {2}" -f $label, $literal, $file)
    } else {
        [void]$problems.Add("$literal is gone from $file ($label)")
    }
}

# The grid's cell ceiling: this addon must never claim more cells than upstream
# offers. Core/Init.lua is fetched here because no identifier check above needs
# it on its own.
$initFile = 'Core/Init.lua'
if (-not $cache.ContainsKey($initFile)) {
    $uri = "$base/$initFile"
    try {
        $cache[$initFile] = (Invoke-WebRequest -UseBasicParsing -Uri $uri -TimeoutSec 45).Content
    } catch {
        [void]$problems.Add("could not read $uri - $($_.Exception.Message)")
    }
}

if ($cache.ContainsKey($initFile)) {
    $upstreamText = $cache[$initFile]
    $up = [regex]::Match($upstreamText, 'MAX_SLOTS\s*=\s*(\d+)')
    $localText = Get-Content -Raw -Path (Join-Path $root 'ForeverOneButtonPad\Core\Init.lua')
    $ours = [regex]::Match($localText, 'MAX_SLOTS\s*=\s*(\d+)')
    if ($up.Success -and $ours.Success) {
        $upValue = [int]$up.Groups[1].Value
        $ourValue = [int]$ours.Groups[1].Value
        Write-Host ("ok    {0,-22} {1,-26} {2}" -f 'cell ceiling', "upstream $upValue / ours $ourValue", 'Core/Init.lua')
        if ($ourValue -gt $upValue) {
            [void]$problems.Add("this addon binds $ourValue cells but upstream only shows $upValue")
        }
    } else {
        [void]$problems.Add('could not find MAX_SLOTS in both copies of Core/Init.lua')
    }
} else {
    [void]$problems.Add('could not read Core/Init.lua to compare cell ceilings')
}

if ($problems.Count -gt 0) {
    foreach ($p in $problems) { Write-Host "FAIL: $p" }
    exit 1
}

Write-Host "verify-contract: ok - every identifier this addon reads still exists upstream"
exit 0
