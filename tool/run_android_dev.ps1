param(
    [Parameter(Mandatory)][string]$GoogleServices,
    [string]$DeviceId,
    [switch]$CheckOnly
)

$ErrorActionPreference = 'Stop'
$packageName = 'com.quraishi.quraishi_tailor'
$config = Get-Content -Raw -LiteralPath $GoogleServices | ConvertFrom-Json
if ($config.type -eq 'service_account' -or $config.private_key) {
    throw 'Use the Android client google-services.json, never a service account key.'
}
$clients = @($config.client | Where-Object {
    $_.client_info.android_client_info.package_name -ceq $packageName
})
if ($clients.Count -ne 1) {
    throw "Expected exactly one Android client for $packageName."
}
$client = $clients[0]
$defines = [ordered]@{
    FIREBASE_PROJECT_ID = $config.project_info.project_id
    FIREBASE_SENDER_ID = $config.project_info.project_number
    FIREBASE_APP_ID = $client.client_info.mobilesdk_app_id
    FIREBASE_API_KEY = @($client.api_key)[0].current_key
}
foreach ($entry in $defines.GetEnumerator()) {
    if ([string]::IsNullOrWhiteSpace([string]$entry.Value)) {
        throw "Missing client configuration: $($entry.Key)"
    }
}
if ($defines.FIREBASE_APP_ID -notmatch '^1:(\d+):android:[0-9a-fA-F]+$' -or
    $Matches[1] -ne [string]$defines.FIREBASE_SENDER_ID) {
    throw 'The Android app ID does not match the Firebase project number.'
}
Write-Output "Android client validated for project: $($defines.FIREBASE_PROJECT_ID)"
if ($CheckOnly) { return }
if ([string]::IsNullOrWhiteSpace($DeviceId)) { throw 'Provide the Android device ID from flutter devices.' }
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    $arguments = @('run', '-d', $DeviceId) + @(foreach ($entry in $defines.GetEnumerator()) {
        "--dart-define=$($entry.Key)=$($entry.Value)"
    })
    & flutter @arguments
    if ($LASTEXITCODE -ne 0) { throw "Flutter exited with code $LASTEXITCODE." }
} finally {
    Pop-Location
}
