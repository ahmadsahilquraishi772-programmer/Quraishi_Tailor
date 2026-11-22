param([switch]$CheckRegistry)

$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
$failed = $false
Push-Location $project
try {
    foreach ($platform in 'android', 'ios', 'web', 'windows', 'macos') {
        $present = Test-Path -LiteralPath $platform -PathType Container
        Write-Output ('Platform folder {0}: {1}' -f $platform, $present)
    }
    foreach ($check in @(
        @{ Tool = 'git'; Arguments = @('--version') },
        @{ Tool = 'flutter'; Arguments = @('--version') },
        @{ Tool = 'dart'; Arguments = @('--version') },
        @{ Tool = 'flutter'; Arguments = @('doctor', '-v') },
        @{ Tool = 'flutter'; Arguments = @('pub', 'get', '--enforce-lockfile') },
        @{ Tool = 'flutter'; Arguments = @('analyze', '--no-pub') },
        @{ Tool = 'flutter'; Arguments = @('test', '--no-pub') }
    )) {
        $arguments = $check.Arguments
        Write-Output ('> {0} {1}' -f $check.Tool, ($arguments -join ' '))
        & $check.Tool @arguments
        if ($LASTEXITCODE -ne 0) { $failed = $true; break }
    }
    if ($CheckRegistry -and -not $failed) {
        flutter pub outdated
        $failed = $LASTEXITCODE -ne 0
    }
} finally {
    Pop-Location
}
if ($failed) { exit 1 }
