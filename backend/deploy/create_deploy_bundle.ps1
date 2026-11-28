<#
.SYNOPSIS
    Packages a clean, lightweight ZIP of /backend ready to transfer to Windows Server.
    Excludes venv, db.sqlite3, local media, staticfiles, .env, and __pycache__.
#>

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$BackendDir = (Resolve-Path (Join-Path $ScriptDir "..")).Path
$RootDir = (Resolve-Path (Join-Path $BackendDir "..")).Path
$OutZip = Join-Path $RootDir "TaskOrganizer-Server-Deploy.zip"
$TempStage = Join-Path $env:TEMP ("projmgmt_stage_" + [guid]::NewGuid().ToString("N").Substring(0, 8))

try {
    $StageBackend = Join-Path $TempStage "backend"
    New-Item -ItemType Directory -Force -Path $StageBackend | Out-Null

    # Copy clean backend source excluding local dev artifacts
    $excludeDirs = @("venv", ".venv", "__pycache__", "staticfiles", "media", "logs", ".git")
    $excludeFiles = @("db.sqlite3", ".env", "*.pyc", "*.pyo")

    $robocopyArgs = @(
        $BackendDir,
        $StageBackend,
        "/E",
        "/XD"
    ) + $excludeDirs + @("/XF") + $excludeFiles + @("/NFL", "/NDL", "/NJH", "/NJS")

    & robocopy @robocopyArgs | Out-Null
    if ($LASTEXITCODE -ge 8) {
        throw "robocopy failed with exit code $LASTEXITCODE"
    }

    if (Test-Path $OutZip) { Remove-Item $OutZip -Force }
    Compress-Archive -Path $StageBackend -DestinationPath $OutZip -CompressionLevel Optimal

    $sizeKb = [math]::Round((Get-Item $OutZip).Length / 1KB, 1)
    Write-Host "[OK] Created deployment bundle: $OutZip ($sizeKb KB)" -ForegroundColor Green
} finally {
    if (Test-Path $TempStage) {
        Remove-Item $TempStage -Recurse -Force -ErrorAction SilentlyContinue
    }
}
