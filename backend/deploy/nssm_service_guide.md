# Windows Server Auto-Start Service Guide (NSSM + Waitress)

This guide wraps `backend\deploy\start_server.bat` as a native **Windows Service** using **NSSM (the Non-Sucking Service Manager)** so your Industrial Projects & Maintenance API starts automatically on boot and recovers automatically after factory power outages or server crashes.

---

## Prerequisites
1. Python 3.11+ installed on Windows Server.
2. Backend virtual environment created and tested:
   ```powershell
   cd C:\Projects\TaskOrganizer\backend
   python -m venv venv
   .\venv\Scripts\pip.exe install -r requirements.txt
   copy .env.example .env
   # Edit .env with your SECRET_KEY, DATABASE_URL (or leave blank for SQLite), LAN_SERVER_URL, REMOTE_SERVER_URL
   .\venv\Scripts\python.exe manage.py migrate
   .\venv\Scripts\python.exe manage.py createsuperuser
   ```
3. Verify `deploy\start_server.bat` runs cleanly from a command prompt and responds on `http://127.0.0.1:8000/api/v1/health/`. Press `Ctrl+C` to stop it before installing the service.

---

## Step 1 — Download NSSM (100% Free)
1. Download NSSM from [https://nssm.cc/download](https://nssm.cc/download) (or install via winget/chocolatey: `winget install NSSM.NSSM`).
2. Extract `win64\nssm.exe` to `C:\Tools\nssm\nssm.exe` (or add to system `PATH`).

---

## Step 2 — Install the Windows Service
Open **Command Prompt or PowerShell as Administrator** and run (adjusting the path to your backend folder):

```powershell
$NSSM = "C:\Tools\nssm\nssm.exe"
$BACKEND = "C:\Projects\TaskOrganizer\backend"
$SERVICE = "IndustrialProjMgmtAPI"

& $NSSM install $SERVICE "$BACKEND\deploy\start_server.bat"
& $NSSM set $SERVICE AppDirectory "$BACKEND"
& $NSSM set $SERVICE DisplayName "Industrial Projects & Maintenance API"
& $NSSM set $SERVICE Description "Django 5 + Waitress backend for factory projects, maintenance site logs, attendance, and PDF reports."
& $NSSM set $SERVICE Start SERVICE_AUTO_START

# Log stdout & stderr with automatic 10 MB rotation
New-Item -ItemType Directory -Force -Path "$BACKEND\logs" | Out-Null
& $NSSM set $SERVICE AppStdout "$BACKEND\logs\service_stdout.log"
& $NSSM set $SERVICE AppStderr "$BACKEND\logs\service_stderr.log"
& $NSSM set $SERVICE AppRotateFiles 1
& $NSSM set $SERVICE AppRotateOnline 1
& $NSSM set $SERVICE AppRotateBytes 10485760

# Auto-restart after crashes or unexpected shutdowns (5s delay)
& $NSSM set $SERVICE AppExit Default Restart
& $NSSM set $SERVICE AppRestartDelay 5000

# Start service now
& $NSSM start $SERVICE
& $NSSM status $SERVICE
```

---

## Step 3 — Allow Factory LAN Devices Through Windows Firewall
So technicians' phones on the factory Wi-Fi can reach `http://<SERVER_LAN_IP>:8000` with zero external bandwidth, add an inbound TCP rule restricted to the Private/Domain LAN profile:

```powershell
New-NetFirewallRule `
  -DisplayName "Factory ProjMgmt API (LAN TCP 8000)" `
  -Direction Inbound `
  -Protocol TCP `
  -LocalPort 8000 `
  -Profile Private,Domain `
  -Action Allow
```

> **Tip:** Assign your Windows Server a **Static LAN IP** (e.g., `192.168.1.50`) in your factory router's DHCP reservations so the LAN URL never changes.

---

## Step 4 — Daily Service Management Commands
```powershell
# Check status
nssm status IndustrialProjMgmtAPI

# Restart after editing .env or pulling updates
nssm restart IndustrialProjMgmtAPI

# Stop service
nssm stop IndustrialProjMgmtAPI

# Tail live logs
Get-Content C:\Projects\TaskOrganizer\backend\logs\service_stderr.log -Wait -Tail 50

# Remove service (if ever needed)
nssm stop IndustrialProjMgmtAPI
nssm remove IndustrialProjMgmtAPI confirm
```

---

## Power Outage Recovery Checklist
When power returns to the Windows Server:
1. Windows boots -> **PostgreSQL** (if used) starts automatically.
2. **NSSM** starts `IndustrialProjMgmtAPI` (`start_server.bat` -> Waitress on `0.0.0.0:8000`).
3. **Tailscale Windows Service** automatically reconnects and restores `tailscale funnel --bg 8000`.
4. All mobile devices automatically detect connectivity restoration and flush their offline `SyncQueue` with zero duplicates (`client_uuid` idempotency).
