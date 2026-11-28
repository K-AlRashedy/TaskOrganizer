#Requires -Version 5.1
<#
.SYNOPSIS
    1-Click Direct Push Update from Dev PC -> Factory Windows Server (10.3.16.11) over OpenSSH.
    No GitHub account required! Safely preserves server .env, venv, media/, and PostgreSQL DB.
.EXAMPLE
    .\push_update_ssh.ps1 -ServerUser "Administrator" -ServerHost "10.3.16.11"
#>

param(
    [Parameter(Mandatory = $false)]
    [string]$ServerUser = "Administrator",
    [Parameter(Mandatory = $false)]
    [string]$ServerHost = "10.3.16.11",
    [Parameter(Mandatory = $false)]
    [string]$RemoteBackendDir = "C:\Projects\TaskOrganizer\backend",
    [Parameter(Mandatory = $false)]
    [string]$ServiceName = "IndustrialProjMgmtAPI"
)

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$BackendDir = (Resolve-Path (Join-Path $ScriptDir "..")).Path
$RootDir = (Resolve-Path (Join-Path $BackendDir "..")).Path
$ZipPath = Join-Path $RootDir "TaskOrganizer-Server-Deploy.zip"
$Target = "${ServerUser}@${ServerHost}"

Write-Host "[1/4] Building clean backend update bundle..." -ForegroundColor Cyan
& (Join-Path $ScriptDir "create_deploy_bundle.ps1")

Write-Host "[2/4] Uploading update ZIP to ${Target}..." -ForegroundColor Cyan
scp $ZipPath "${Target}:C:/Windows/Temp/TaskOrganizer-Update.zip"

Write-Host "[3/4] Extracting update, running pip/migrate/collectstatic & restarting service on ${ServerHost}..." -ForegroundColor Cyan
$remoteParent = Split-Path -Parent $RemoteBackendDir
$remoteCmd = @"
powershell -NoProfile -ExecutionPolicy Bypass -Command "
`$ErrorActionPreference = 'Stop';
Expand-Archive -Path 'C:\Windows\Temp\TaskOrganizer-Update.zip' -DestinationPath '$remoteParent' -Force;
Remove-Item 'C:\Windows\Temp\TaskOrganizer-Update.zip' -Force;
Set-Location '$RemoteBackendDir';
& '.\venv\Scripts\pip.exe' install -r requirements.txt --quiet;
& '.\venv\Scripts\python.exe' manage.py migrate --noinput;
& '.\venv\Scripts\python.exe' manage.py collectstatic --noinput;
if (Test-Path 'C:\Tools\nssm\nssm.exe') {
    & 'C:\Tools\nssm\nssm.exe' restart '$ServiceName'
} elseif (Get-Service -Name '$ServiceName' -ErrorAction SilentlyContinue) {
    Restart-Service -Name '$ServiceName' -Force
} elseif (Get-ScheduledTask -TaskName '$ServiceName' -ErrorAction SilentlyContinue) {
    Stop-ScheduledTask -TaskName '$ServiceName' -ErrorAction SilentlyContinue;
    Get-Process waitress-serve -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue;
    Start-Sleep -Seconds 2;
    Start-ScheduledTask -TaskName '$ServiceName'
}
"
"@

ssh $Target $remoteCmd

Write-Host "[4/4] Verifying live server health on http://${ServerHost}:8000/api/v1/health/ ..." -ForegroundColor Cyan
Start-Sleep -Seconds 3
$health = Invoke-RestMethod -Uri "http://${ServerHost}:8000/api/v1/health/" -TimeoutSec 10
Write-Host "[SUCCESS] Server updated and healthy: $($health | ConvertTo-Json -Compress)" -ForegroundColor Green
