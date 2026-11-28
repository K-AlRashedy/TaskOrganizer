#Requires -Version 5.1
<#
.SYNOPSIS
    One-time setup on Windows Server (10.3.16.11) to enable automatic deployment on every `git push`.
    Must be run in an Administrator PowerShell window.
#>

$ErrorActionPreference = "Continue"

# 0. Require Administrator privileges upfront
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)
if (-not $isAdmin) {
    Write-Host "[ERROR] Please close this window, right-click PowerShell -> 'Run as administrator', and run this script again." -ForegroundColor Red
    exit 1
}

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host " GitHub Auto-Update Setup for Industrial Projects & Maintenance   " -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan

# 1. Verify Git is installed
$GitExe = (Get-Command git -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1)
if (-not $GitExe -and (Test-Path "C:\Program Files\Git\cmd\git.exe")) {
    $GitExe = "C:\Program Files\Git\cmd\git.exe"
}
if (-not $GitExe) {
    Write-Host "[ERROR] Git is not installed on this server. Install Git for Windows from https://git-scm.com/download/win then re-run." -ForegroundColor Red
    exit 1
}

$RepoRoot = Read-Host "Server project folder [default: C:\Projects\TaskOrganizer]"
if ([string]::IsNullOrWhiteSpace($RepoRoot)) { $RepoRoot = "C:\Projects\TaskOrganizer" }

$Branch = Read-Host "Git branch to track [default: main]"
if ([string]::IsNullOrWhiteSpace($Branch)) { $Branch = "main" }

$RepoUrl = Read-Host "GitHub Repo HTTPS URL [default: https://github.com/K-AlRashedy/TaskOrganizer.git]"
$RepoUrl = $RepoUrl.Trim()
if ([string]::IsNullOrWhiteSpace($RepoUrl)) {
    $RepoUrl = "https://github.com/K-AlRashedy/TaskOrganizer.git"
}

$PatSecure = Read-Host "GitHub Fine-Grained Read-Only Token (leave empty if Public repo)" -AsSecureString
$PatPlain = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($PatSecure))

if (-not [string]::IsNullOrWhiteSpace($PatPlain)) {
    $cleanUrl = $RepoUrl -replace "^https://([^@]+@)?", ""
    $AuthUrl = "https://x-access-token:${PatPlain}@${cleanUrl}"
} else {
    $AuthUrl = $RepoUrl
}

# 2. Link / Update Git repo safely (preserves .env, venv/, media/, logs/)
New-Item -ItemType Directory -Force -Path $RepoRoot | Out-Null
Set-Location $RepoRoot

# Trust repo for SYSTEM Scheduled Task (use wildcard so backslash/forward-slash never mismatches)
& $GitExe config --system --add safe.directory '*' 2>&1 | Out-Null

if (-not (Test-Path (Join-Path $RepoRoot ".git"))) {
    Write-Host "[1/4] Linking existing folder to GitHub..." -ForegroundColor Green
    & $GitExe -c safe.directory=* init
    & $GitExe -c safe.directory=* remote add origin $AuthUrl
} else {
    Write-Host "[1/4] Updating origin remote URL..." -ForegroundColor Green
    & $GitExe -c safe.directory=* remote set-url origin $AuthUrl
}

Write-Host "[2/4] Fetching branch '$Branch' and syncing tracked files..." -ForegroundColor Green
& $GitExe -c safe.directory=* fetch origin $Branch
if ($LASTEXITCODE -ne 0) {
    Write-Host "[ERROR] git fetch failed. Check internet/repo URL/token." -ForegroundColor Red
    exit 1
}
& $GitExe -c safe.directory=* checkout -f -B $Branch "origin/$Branch"
if ($LASTEXITCODE -ne 0) {
    Write-Host "[ERROR] git checkout failed." -ForegroundColor Red
    exit 1
}

# 3. Register 1-minute Scheduled Task running as SYSTEM
Write-Host "[3/4] Installing 1-minute Auto-Update Windows Scheduled Task..." -ForegroundColor Green
$UpdateScript = Join-Path $RepoRoot "backend\deploy\auto_update_from_git.ps1"
$TaskName = "IndustrialProjMgmtAutoUpdate"

$Action = New-ScheduledTaskAction `
    -Execute "powershell.exe" `
    -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$UpdateScript`" -RepoRoot `"$RepoRoot`" -Branch `"$Branch`""

$Trigger = New-ScheduledTaskTrigger `
    -Once -At (Get-Date).AddMinutes(1) `
    -RepetitionInterval (New-TimeSpan -Minutes 1) `
    -RepetitionDuration (New-TimeSpan -Days 3650)

$Principal = New-ScheduledTaskPrincipal `
    -UserId "SYSTEM" `
    -LogonType ServiceAccount `
    -RunLevel Highest

$Settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable `
    -MultipleInstances IgnoreNew `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 10)

Register-ScheduledTask `
    -TaskName $TaskName `
    -Action $Action `
    -Trigger $Trigger `
    -Principal $Principal `
    -Settings $Settings `
    -Force | Out-Null

# 4. Run first forced deploy immediately (pip + migrate + collectstatic + service restart)
Write-Host "[4/4] Running initial deploy (migrate, collectstatic & service restart)..." -ForegroundColor Green
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $UpdateScript -RepoRoot $RepoRoot -Branch $Branch -Force

Write-Host ""
Write-Host "[SUCCESS] GitHub Auto-Update is ACTIVE and deployed!" -ForegroundColor Green
Write-Host "  Every future 'git push' deploys automatically within 60 seconds." -ForegroundColor White
Write-Host "  Log file: $RepoRoot\backend\logs\auto_update.log" -ForegroundColor Gray
