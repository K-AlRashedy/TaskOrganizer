#Requires -Version 5.1
<#
.SYNOPSIS
    Automatic Git-based Self-Updater for Windows Server (10.3.16.11).
    Checks remote Git branch; if new commits exist (or -Force is passed), pulls code,
    updates pip deps, runs migrations & collectstatic, and restarts the server service.
    Never touches .env, media/, logs/, or PostgreSQL data.
#>

param(
    [string]$RepoRoot = "C:\Projects\TaskOrganizer",
    [string]$Branch = "main",
    [string]$ServiceName = "IndustrialProjMgmtAPI",
    [switch]$Force
)

# Avoid PowerShell 5.1 terminating on normal git/pip/python stderr warnings
$ErrorActionPreference = "Continue"

$BackendDir = Join-Path $RepoRoot "backend"
$LogDir = Join-Path $BackendDir "logs"
$LogFile = Join-Path $LogDir "auto_update.log"
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

function Write-Log([string]$Msg) {
    $line = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Msg"
    Add-Content -Path $LogFile -Value $line
    Write-Host $line
}

# Locate git.exe reliably even under SYSTEM account PATH
$GitExe = (Get-Command git -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1)
if (-not $GitExe) {
    foreach ($candidate in @(
        "C:\Program Files\Git\cmd\git.exe",
        "C:\Program Files\Git\bin\git.exe",
        "C:\Program Files (x86)\Git\cmd\git.exe"
    )) {
        if (Test-Path $candidate) {
            $GitExe = $candidate
            break
        }
    }
}
if (-not $GitExe) {
    Write-Log "[ERROR] git.exe not found on PATH or standard install locations."
    exit 1
}

if (-not (Test-Path $RepoRoot)) {
    Write-Log "[ERROR] RepoRoot '$RepoRoot' does not exist."
    exit 1
}

Set-Location $RepoRoot

# Always pass safe.directory=* so SYSTEM never fails with dubious ownership
& $GitExe -c safe.directory=* fetch origin $Branch --quiet 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Log "[ERROR] git fetch origin $Branch failed (exit $LASTEXITCODE)."
    exit 1
}

$localHash = (& $GitExe -c safe.directory=* rev-parse HEAD 2>$null).Trim()
$remoteHash = (& $GitExe -c safe.directory=* rev-parse "origin/$Branch" 2>$null).Trim()

if (-not $remoteHash) {
    Write-Log "[ERROR] Could not resolve origin/$Branch."
    exit 1
}

if (-not $Force -and ($localHash -eq $remoteHash)) {
    exit 0
}

$fromShort = if ($localHash.Length -ge 7) { $localHash.Substring(0, 7) } else { "none" }
$toShort = if ($remoteHash.Length -ge 7) { $remoteHash.Substring(0, 7) } else { $remoteHash }
Write-Log "Deploying update ($fromShort -> $toShort, Force=$Force)..."

# Pull latest tracked files cleanly (.env, venv/, media/, logs/ are gitignored)
$resetOut = & $GitExe -c safe.directory=* reset --hard "origin/$Branch" 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Log "[ERROR] git reset failed: $resetOut"
    exit 1
}

Set-Location $BackendDir

# Sync Python dependencies
$PipExe = Join-Path $BackendDir "venv\Scripts\pip.exe"
$PyExe = Join-Path $BackendDir "venv\Scripts\python.exe"
if (-not (Test-Path $PyExe)) {
    Write-Log "[ERROR] Python venv not found at $PyExe"
    exit 1
}

Write-Log "Syncing Python dependencies..."
& $PipExe install -r (Join-Path $BackendDir "requirements.txt") --quiet 2>&1 | Out-Null

Write-Log "Running migrations & collectstatic..."
$migOut = & $PyExe manage.py migrate --noinput 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Log "[ERROR] migrate failed: $migOut"
    exit 1
}

$csOut = & $PyExe manage.py collectstatic --noinput 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Log "[ERROR] collectstatic failed: $csOut"
    exit 1
}

# Restart service cleanly (supports NSSM, Windows Service, or Scheduled Task)
$nssm = Get-Command nssm -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1
if (-not $nssm -and (Test-Path "C:\Tools\nssm\nssm.exe")) {
    $nssm = "C:\Tools\nssm\nssm.exe"
}

$restarted = $false
if ($nssm -and (Get-Service -Name $ServiceName -ErrorAction SilentlyContinue)) {
    Write-Log "Restarting Windows Service '$ServiceName' via NSSM..."
    & $nssm restart $ServiceName 2>&1 | Out-Null
    $restarted = $true
} elseif (Get-Service -Name $ServiceName -ErrorAction SilentlyContinue) {
    Write-Log "Restarting Windows Service '$ServiceName'..."
    Restart-Service -Name $ServiceName -Force
    $restarted = $true
} elseif (Get-ScheduledTask -TaskName $ServiceName -ErrorAction SilentlyContinue) {
    Write-Log "Restarting Scheduled Task '$ServiceName'..."
    Stop-ScheduledTask -TaskName $ServiceName -ErrorAction SilentlyContinue
    Get-Process waitress-serve -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    Start-ScheduledTask -TaskName $ServiceName
    $restarted = $true
} else {
    Write-Log "[WARN] Service/Task '$ServiceName' not found; checking for running waitress-serve process..."
    $proc = Get-Process waitress-serve -ErrorAction SilentlyContinue
    if ($proc) {
        $proc | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
        Start-Process -FilePath (Join-Path $BackendDir "deploy\start_server.bat") -WindowStyle Hidden
        $restarted = $true
    }
}

Start-Sleep -Seconds 3
try {
    $resp = Invoke-RestMethod -Uri "http://127.0.0.1:8000/api/v1/health/" -TimeoutSec 10
    Write-Log "Deploy SUCCESS! Health=$($resp.status) v$($resp.version) Restarted=$restarted"
} catch {
    Write-Log "[WARN] Health check did not respond immediately: $($_.Exception.Message)"
}
