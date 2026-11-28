@echo off
setlocal enabledelayedexpansion

REM ============================================================================
REM Industrial Projects & Maintenance Management System
REM Windows Server Production Launcher (Waitress Multi-Threaded WSGI)
REM Includes automatic PostgreSQL boot-readiness retry loop for power-outage recovery.
REM ============================================================================

set "SCRIPT_DIR=%~dp0"
for %%I in ("%SCRIPT_DIR%..") do set "BACKEND_DIR=%%~fI"
cd /d "%BACKEND_DIR%"

if not exist "logs" mkdir "logs"
if not exist "media" mkdir "media"

set "VENV_PYTHON=%BACKEND_DIR%\venv\Scripts\python.exe"
set "VENV_WAITRESS=%BACKEND_DIR%\venv\Scripts\waitress-serve.exe"

if not exist "%VENV_PYTHON%" (
    echo [ERROR] Python virtual environment not found at "%VENV_PYTHON%"
    exit /b 1
)

call "%BACKEND_DIR%\venv\Scripts\activate.bat"

REM Wait for PostgreSQL to finish booting after server restart / power outage (up to 12 attempts x 5s = 60s)
set /a ATTEMPT=0
:MIGRATE_RETRY
set /a ATTEMPT+=1
echo [%date% %time%] Applying database migrations (attempt !ATTEMPT!/12)...
"%VENV_PYTHON%" manage.py migrate --noinput
if errorlevel 1 (
    if !ATTEMPT! LSS 12 (
        echo [%date% %time%] Database not ready yet. Waiting 5 seconds...
        timeout /t 5 /nobreak >nul
        goto MIGRATE_RETRY
    )
    echo [ERROR] Database migration failed after 12 attempts!
    exit /b 1
)

echo [%date% %time%] Collecting static assets for WhiteNoise...
"%VENV_PYTHON%" manage.py collectstatic --noinput
if errorlevel 1 (
    echo [ERROR] collectstatic failed!
    exit /b 1
)

echo [%date% %time%] Starting Waitress WSGI server on 0.0.0.0:8000 (8 threads, Tailscale Funnel proxy-ready)...
"%VENV_WAITRESS%" --host=0.0.0.0 --port=8000 --threads=8 --channel-timeout=120 --trusted-proxy=127.0.0.1 --trusted-proxy-count=1 --trusted-proxy-headers="x-forwarded-for x-forwarded-proto x-forwarded-host" config.wsgi:application
