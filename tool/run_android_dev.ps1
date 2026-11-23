param([string]$DeviceId, [switch]$CheckOnly)

$ErrorActionPreference = 'Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    if ($CheckOnly) {
        & flutter devices
    } else {
        if ([string]::IsNullOrWhiteSpace($DeviceId)) { throw 'Provide the Android device ID from flutter devices.' }
        & flutter run -d $DeviceId
    }
    if ($LASTEXITCODE -ne 0) { throw "Flutter exited with code $LASTEXITCODE." }
} finally {
    Pop-Location
}
