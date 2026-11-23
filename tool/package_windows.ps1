param()

$ErrorActionPreference = 'Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    if ($env:PROCESSOR_ARCHITECTURE -ne 'AMD64') { throw 'Run from x64 PowerShell on an x64 Windows build machine.' }
    & flutter build windows --release
    if ($LASTEXITCODE -ne 0) { throw 'Windows build failed; no archive was produced.' }
    $bundle = 'build/windows/x64/runner/Release'
    foreach ($entry in 'quraishi_tailor.exe', 'flutter_windows.dll', 'data/app.so', 'data/flutter_assets') {
        if (-not (Test-Path -LiteralPath (Join-Path $bundle $entry))) { throw "Missing runtime component: $entry" }
    }
    $out = New-Item -ItemType Directory -Force -Path 'build/packages'
    $archive = Join-Path $out.FullName ('Quraishi-Tailor-windows-x64-{0}.zip' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::CreateFromDirectory((Resolve-Path $bundle).Path, $archive)
    Get-FileHash -Algorithm SHA256 -LiteralPath $archive | Format-List Path, Hash
} finally {
    Pop-Location
}
