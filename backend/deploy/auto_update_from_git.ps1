#Requires -Version 5.1
<#
.SYNOPSIS
    Automatic Git-based Self-Updater for Windows Server (10.3.16.11).
    Checks remote Git branch; if new commits exist, pulls code, updates pip deps,
    runs migrations & collectstatic, and restarts the IndustrialProjMgmtAPI service.
    Never touches .env, media/, logs/, or PostgreSQL data.
#>

param(
    [string]$RepoRoot = "C:\Projects\TaskOrganizer",
    [string]$Branch = "main",
    [string]$ServiceName = "IndustrialProjMgmtAPI"
)

$ErrorActionPreference = "Stop"
$BackendDir = Join-Path $RepoRoot "backend"
$LogFile = Join-Path $BackendDir "logs\auto_update.log"
New-Item -ItemType Directory -Force -Path (Join-Path $BackendDir "logs") | Out-Null

function Write-Log([string]$Msg) {
    $line = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Msg"
    Add-Content -Path $LogFile -Value $line
    Write-Host $line
}

Set-Location $RepoRoot

git fetch origin $Branch --quiet
$localHash = (git rev-parse HEAD).Trim()
$remoteHash = (git rev-parse "origin/$Branch").Trim()

if ($localHash -eq $remoteHash) {
    # No new updates
    exit 0
}

Write-Log "New update detected ($($localHash.Substring(0,7)) -> $($remoteHash.Substring(0,7))). Deploying..."

# Pull latest changes cleanly (only tracked files; .env, venv, media are gitignored)
git reset --hard "origin/$Branch"

# Update Python dependencies if requirements.txt changed
Set-Location $BackendDir
Write-Log "Syncing Python dependencies..."
& "$BackendDir\venv\Scripts\pip.exe" install -r "$BackendDir\requirements.txt" --quiet

Write-Log "Running migrations & collectstatic..."
& "$BackendDir\venv\Scripts\python.exe" manage.py migrate --noinput
& "$BackendDir\venv\Scripts\python.exe" manage.py collectstatic --noinput

# Restart service cleanly (supports both NSSM Windows Service & Scheduled Task)
$nssm = Get-Command nssm -ErrorAction SilentlyContinue
if (-not $nssm -and (Test-Path "C:\Tools\nssm\nssm.exe")) {
    $nssm = "C:\Tools\nssm\nssm.exe"
}

if ($nssm -and (Get-Service -Name $ServiceName -ErrorAction SilentlyContinue)) {
    Write-Log "Restarting Windows Service '$ServiceName' via NSSM..."
    & $nssm restart $ServiceName
} elseif (Get-Service -Name $ServiceName -ErrorAction SilentlyContinue) {
    Write-Log "Restarting Windows Service '$ServiceName'..."
    Restart-Service -Name $ServiceName -Force
} elseif (Get-ScheduledTask -TaskName $ServiceName -ErrorAction SilentlyContinue) {
    Write-Log "Restarting Scheduled Task '$ServiceName'..."
    Stop-ScheduledTask -TaskName $ServiceName -ErrorAction SilentlyContinue
    Get-Process waitress-serve -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    Start-ScheduledTask -TaskName $ServiceName
}

Start-Sleep -Seconds 3
try {
    $resp = Invoke-RestMethod -Uri "http://127.0.0.1:8000/api/v1/health/" -TimeoutSec 10
    Write-Log "Deploy SUCCESS! Health status: $($resp.status) (v$($resp.version))"
} catch {
    Write-Log "[WARN] Health check did not respond immediately: $($_.Exception.Message)"
}
