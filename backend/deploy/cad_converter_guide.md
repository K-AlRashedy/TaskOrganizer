# Running the CAD Converter Alongside Waitress Windows Service

When `TaskOrganizer` runs in production on Windows Server via **NSSM** (`LocalSystem` account), SolidWorks COM (`SldWorks.Application`) typically requires an **interactive logged-in Windows user session** with a valid license profile and desktop session.

## Recommended Production Setup

1. In `backend\.env`, disable in-process conversion inside the Waitress service:
   ```ini
   CAD_CONVERTER_ENABLED=True
   CAD_CONVERTER_INPROCESS=False
   ```
2. Open **Windows Task Scheduler** (`taskschd.msc`) and create a task:
   - **Trigger:** At log on (for the workstation/server user that has SolidWorks & AutoCAD licensed)
   - **Security options:** Run only when user is logged on
   - **Action:** Start a program
     - Program: `Z:\TaskOrganizer\backend\venv\Scripts\python.exe`
     - Arguments: `manage.py run_cad_converter --interval 5`
     - Start in: `Z:\TaskOrganizer\backend`
3. Restart the Waitress service (`nssm restart TaskOrganizer`).
4. Any `.SLDPRT`, `.SLDASM`, `.SLDDRW`, `.DWG`, or `.DXF` uploaded via Web or Mobile will stay `PENDING` for up to 5 seconds, then be processed seamlessly in the interactive user session.
