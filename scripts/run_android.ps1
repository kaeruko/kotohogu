[CmdletBinding()]
param(
    [ValidatePattern('^emulator-[0-9]+$')]
    [string]$DeviceId
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Invoke-CheckedNative {
    param(
        [Parameter(Mandatory)][string]$Command,
        [Parameter(Mandatory)][string[]]$Arguments
    )
    & $Command @Arguments
    $code = $LASTEXITCODE
    if ($code -ne 0) {
        throw "Command failed (exit $code): $Command $($Arguments -join ' ')"
    }
}

# Use the first application in PowerShell's command search order, just as
# a normal native invocation does. Get-Command can return several matches.
$adb = (Get-Command adb -CommandType Application -ErrorAction Stop |
    Select-Object -First 1).Path
$flutter = (Get-Command flutter -CommandType Application -ErrorAction Stop |
    Select-Object -First 1).Path
Write-Host "adb: $adb"
Write-Host "flutter: $flutter"
$repoRoot = Split-Path -Parent $PSScriptRoot

$devices = @(Invoke-CheckedNative -Command $adb -Arguments @('devices'))
$emulators = @(
    foreach ($line in $devices) {
        if ($line -match '^(emulator-[0-9]+)\s+(\S+)\s*$') {
            [pscustomobject]@{ Id = $Matches[1]; State = $Matches[2] }
        }
    }
)
if (-not $PSBoundParameters.ContainsKey('DeviceId')) {
    if ($emulators.Count -ne 1) {
        throw "Expected exactly one emulator. Start one emulator or specify -DeviceId. adb devices: $($devices -join '; ')"
    }
    $DeviceId = $emulators[0].Id
}
$selected = @($emulators | Where-Object { $_.Id -eq $DeviceId })
if ($selected.Count -ne 1 -or $selected[0].State -ne 'device') {
    throw "Emulator '$DeviceId' is not connected and ready. adb devices: $($devices -join '; ')"
}

$boot = (Invoke-CheckedNative -Command $adb -Arguments @('-s', $DeviceId, 'shell', 'getprop', 'sys.boot_completed') | Out-String).Trim()
if ($boot -ne '1') {
    throw "Emulator '$DeviceId' has not finished booting (sys.boot_completed='$boot')."
}

Write-Host "Setting $DeviceId timezone to Asia/Tokyo..."
Invoke-CheckedNative -Command $adb -Arguments @('-s', $DeviceId, 'shell', 'settings', 'put', 'global', 'auto_time_zone', '0')
Invoke-CheckedNative -Command $adb -Arguments @('-s', $DeviceId, 'shell', 'cmd', 'alarm', 'set-timezone', 'Asia/Tokyo')

$auto = (Invoke-CheckedNative -Command $adb -Arguments @('-s', $DeviceId, 'shell', 'settings', 'get', 'global', 'auto_time_zone') | Out-String).Trim()
$zone = (Invoke-CheckedNative -Command $adb -Arguments @('-s', $DeviceId, 'shell', 'getprop', 'persist.sys.timezone') | Out-String).Trim()
$offset = (Invoke-CheckedNative -Command $adb -Arguments @('-s', $DeviceId, 'shell', 'date', '+%z') | Out-String).Trim()
if ($auto -ne '0' -or $zone -cne 'Asia/Tokyo' -or $offset -ne '+0900') {
    throw "Timezone verification failed for '$DeviceId': auto_time_zone='$auto', persist.sys.timezone='$zone', UTC offset='$offset'."
}
Invoke-CheckedNative -Command $adb -Arguments @('-s', $DeviceId, 'shell', 'date')

Push-Location -LiteralPath $repoRoot
try {
    Invoke-CheckedNative -Command $flutter -Arguments @('pub', 'get')
    Invoke-CheckedNative -Command $flutter -Arguments @('run', '-d', $DeviceId, '-t', 'lib/main.dart')
} finally {
    Pop-Location
}
