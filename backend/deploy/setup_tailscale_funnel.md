# Free External HTTPS Access with Tailscale Funnel (No Custom Domain Required)

This guide exposes your local Windows Server Django API (`localhost:8000`) to the public internet over **free, automatic TLS/HTTPS** at a permanent URL:

```text
https://<hostname>.<tailnet>.ts.net
```

Field engineers and managers outside the factory Wi-Fi (on mobile 4G/5G or at home) automatically fail over from the local LAN IP to this Tailscale Funnel URL with **zero paid domains, zero port forwarding on your factory router, and zero reverse-proxy maintenance**.

---

## Step 1 — Install Tailscale on Windows Server
1. Download and install Tailscale for Windows from [https://tailscale.com/download/windows](https://tailscale.com/download/windows).
2. Sign in to your free Tailscale account on the Windows Server.
3. Verify your machine's hostname and Tailnet DNS name in PowerShell:
   ```powershell
   tailscale status
   ```
   Example output hostname: `factory-server.tail1234.ts.net`.

---

## Step 2 — Enable MagicDNS, HTTPS & Funnel in Tailscale Admin Console
1. Open the Tailscale Admin Console: [https://login.tailscale.com/admin/dns](https://login.tailscale.com/admin/dns)
2. Under **MagicDNS**, click **Enable MagicDNS**.
3. Under **HTTPS Certificates**, click **Enable HTTPS**.
4. Open **Access Controls (ACL)** at [https://login.tailscale.com/admin/acls](https://login.tailscale.com/admin/acls) and ensure `nodeAttrs` includes the `funnel` attribute (Tailscale enables this automatically for newer tailnets; add it if missing):
   ```json
   {
     "nodeAttrs": [
       {
         "target": ["autogroup:member"],
         "attr": ["funnel"]
       }
     ]
   }
   ```
5. Click **Save**.

---

## Step 3 — Start Persistent Tailscale Funnel to Port 8000
Run the following command once in an **Administrator PowerShell** on the Windows Server:

```powershell
tailscale funnel --bg 8000
```

> The `--bg` flag persists the Funnel configuration inside the Tailscale Windows Service so it **automatically resumes after Windows Server reboots or power outages**.

Verify Funnel status:
```powershell
tailscale funnel status
```

Expected output:
```text
https://factory-server.tail1234.ts.net (Funnel on)
|-- / proxy http://127.0.0.1:8000
```

---

## Step 4 — Configure `backend/.env` for Dual-URL Support
Edit `backend\.env` on the Windows Server (copy from `backend\.env.example`):

```env
DEBUG=False
SECRET_KEY=replace-with-a-64-char-random-string

# Replace 192.168.1.50 with your server's static LAN IP
ALLOWED_HOSTS=localhost,127.0.0.1,192.168.1.50,.ts.net
CORS_ALLOWED_ORIGINS=http://localhost:8000,http://192.168.1.50:8000,https://factory-server.tail1234.ts.net
CSRF_TRUSTED_ORIGINS=http://localhost:8000,http://192.168.1.50:8000,https://*.ts.net

# Used to generate the 2-second Team Onboarding QR Code in the mobile app
LAN_SERVER_URL=http://192.168.1.50:8000
REMOTE_SERVER_URL=https://factory-server.tail1234.ts.net
```

Restart the backend service after updating `.env`.

---

## Step 5 — Verify External HTTPS & Media URLs
From any phone on cellular 4G/5G (NOT on factory Wi-Fi), open or curl:

```powershell
curl https://factory-server.tail1234.ts.net/api/v1/health/
```

Expected JSON response (`200 OK`):
```json
{
  "status": "ok",
  "server_time": "2026-11-28T10:15:00+02:00",
  "version": "1.0.0"
}
```

Also verify Swagger API Docs & Unfold Admin Panel remotely:
- Swagger UI: `https://factory-server.tail1234.ts.net/api/docs/`
- Admin Panel: `https://factory-server.tail1234.ts.net/admin/`

Because `SECURE_PROXY_SSL_HEADER = ('HTTP_X_FORWARDED_PROTO', 'https')` and `USE_X_FORWARDED_HOST = True` are enabled in `config/settings.py`, Django automatically returns `https://factory-server.tail1234.ts.net/media/...` URLs for remote clients and `http://192.168.1.50:8000/media/...` URLs for internal LAN clients.

---

## Stopping or Troubleshooting Funnel
- Disable Funnel: `tailscale funnel --https=443 off`
- Check Tailscale daemon state: `tailscale status`
- Confirm Django Waitress is listening locally: `curl http://127.0.0.1:8000/api/v1/health/`
