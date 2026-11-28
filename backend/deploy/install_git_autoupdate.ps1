#Requires -Version 5.1
<#
.SYNOPSIS
    One-time setup on Windows Server (10.3.16.11) to enable automatic deployment on every `git push`.
    Safely links an existing C:\Projects\TaskOrganizer folder to GitHub without touching .env, venv, or media/,
    then installs a 1-minute Windows Scheduled Task running auto_update_from_git.ps1 as SYSTEM.
#>

$ErrorActionPreference = "Stop"

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host " GitHub Auto-Update Setup for Industrial Projects & Maintenance   " -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan

# 1. Verify Git is installed on Windows Server
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Host "[ERROR] Git is not installed on this server. Install Git for Windows from https://git-scm.com/download/win then re-run." -ForegroundColor Red
    exit 1
}

$RepoRoot = Read-Host "Server project folder [default: C:\Projects\TaskOrganizer]"
if ([string]::IsNullOrWhiteSpace($RepoRoot)) { $RepoRoot = "C:\Projects\TaskOrganizer" }

$Branch = Read-Host "Git branch to track [default: main]"
if ([string]::IsNullOrWhiteSpace($Branch)) { $Branch = "main" }

$RepoUrl = Read-Host "GitHub Repo HTTPS URL (e.g. https://github.com/USERNAME/TaskOrganizer.git)"
$RepoUrl = $RepoUrl.Trim()
if ([string]::IsNullOrWhiteSpace($RepoUrl)) {
    Write-Host "[ERROR] Repository URL is required." -ForegroundColor Red
    exit 1
}

$PatSecure = Read-Host "GitHub Fine-Grained Read-Only Token (leave empty if Public repo)" -AsSecureString
$PatPlain = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($PatSecure))

if (-not [string]::IsNullOrWhiteSpace($PatPlain)) {
    # Embed read-only token cleanly so SYSTEM service can fetch even when no user is logged into RDP
    $cleanUrl = $RepoUrl -replace "^https://([^@]+@)?", ""
    $AuthUrl = "https://x-access-token:${PatPlain}@${cleanUrl}"
} else {
    $AuthUrl = $RepoUrl
}

# 2. Initialize / Attach Git to existing folder WITHOUT deleting .env, venv, or media/
New-Item -ItemType Directory -Force -Path $RepoRoot | Out-Null
Set-Location $RepoRoot

# Allow SYSTEM account to operate on this git repository
git config --system --add safe.directory $RepoRoot

if (-not (Test-Path (Join-Path $RepoRoot ".git"))) {
    Write-Host "[1/3] Linking existing folder to GitHub (preserving .env, venv, media/)..." -ForegroundColor Green
    git init
    git remote add origin $AuthUrl
} else {
    Write-Host "[1/3] Updating origin remote URL..." -ForegroundColor Green
    git remote set-url origin $AuthUrl
}

Write-Host "[2/3] Fetching branch '$Branch' and syncing tracked files (leaving .env, venv, media untouched)..." -ForegroundColor Green
git fetch origin $Branch
git checkout -f -B $Branch "origin/$Branch"

# 3. Register 1-minute Scheduled Task running as SYSTEM
Write-Host "[3/3] Installing 1-minute Auto-Update Windows Scheduled Task..." -ForegroundColor Green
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

Write-Host ""
Write-Host "[SUCCESS] GitHub Auto-Update is ACTIVE!" -ForegroundColor Green
Write-Host "  Every time you run 'git push' from your dev PC:" -ForegroundColor White
Write-Host "  -> Within 60 seconds, $env:COMPUTERNAME will automatically pull, migrate, collectstatic & restart!" -ForegroundColor White
Write-Host "  -> Update log: $RepoRoot\backend\logs\auto_update.log" -ForegroundColor Gray
