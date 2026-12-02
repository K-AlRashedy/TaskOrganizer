"""AutoCAD DWG -> DXF headless converter via accoreconsole.exe (with ODA fallback)."""
from __future__ import annotations

import os
import shutil
import subprocess
from pathlib import Path

from django.conf import settings


def dwg_to_dxf(dwg_path: str | Path, out_dir: str | Path) -> tuple[Path, str]:
    """
    Convert a DWG file to DXF (ACAD2018) inside out_dir.
    Returns (dxf_path, log_text).
    """
    dwg = Path(dwg_path).resolve()
    dest_dir = Path(out_dir).resolve()
    dest_dir.mkdir(parents=True, exist_ok=True)
    out_dxf = dest_dir / f"{dwg.stem}.dxf"

    accore = getattr(settings, "ACCORECONSOLE_PATH", "").strip()
    oda = getattr(settings, "ODA_CONVERTER_PATH", "").strip()
    timeout = int(getattr(settings, "CAD_CONVERSION_TIMEOUT_SEC", 600))
    logs: list[str] = []

    if accore and os.path.exists(accore):
        # Write AutoCAD script: disable file/command dialogs, DXFOUT R2018 with 16 decimal places
        scr_path = dest_dir / "convert_to_dxf.scr"
        out_str = str(out_dxf).replace("\\", "/")
        # Use DXFOUT (or SAVEAS) - test standard prompt sequence for AutoCAD 2027
        script_lines = [
            "FILEDIA 0",
            "CMDDIA 0",
            "_.DXFOUT",
            f'"{out_str}"',
            "_V",
            "2018",
            "16",
            "_.QUIT",
            "_Y",
        ]
        scr_path.write_text("\n".join(script_lines) + "\n", encoding="ascii", errors="ignore")

        cmd = [accore, "/i", str(dwg), "/s", str(scr_path), "/l", "en-US"]
        logs.append(f"Running accoreconsole: {' '.join(cmd)}")
        proc = subprocess.run(
            cmd,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=timeout,
            cwd=str(dest_dir),
        )
        stdout_txt = (proc.stdout or b"").decode("utf-16-le", errors="ignore") or (
            proc.stdout or b""
        ).decode("utf-8", errors="ignore")
        stderr_txt = (proc.stderr or b"").decode("utf-8", errors="ignore")
        if stdout_txt.strip():
            logs.append(stdout_txt[-2000:])
        if stderr_txt.strip():
            logs.append(f"STDERR: {stderr_txt[-1000:]}")

        if out_dxf.exists() and out_dxf.stat().st_size > 0:
            return out_dxf, "\n".join(logs)

        # Fallback script using _.SAVEAS DXF
        scr_path2 = dest_dir / "convert_saveas_dxf.scr"
        script_lines2 = [
            "FILEDIA 0",
            "CMDDIA 0",
            "_.SAVEAS",
            "DXF",
            "V",
            "2018",
            "16",
            f'"{out_str}"',
            "_.QUIT",
            "_Y",
        ]
        scr_path2.write_text("\n".join(script_lines2) + "\n", encoding="ascii", errors="ignore")
        cmd2 = [accore, "/i", str(dwg), "/s", str(scr_path2), "/l", "en-US"]
        logs.append(f"Retrying accoreconsole SAVEAS: {' '.join(cmd2)}")
        proc2 = subprocess.run(
            cmd2,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=timeout,
            cwd=str(dest_dir),
        )
        stdout2 = (proc2.stdout or b"").decode("utf-16-le", errors="ignore") or (
            proc2.stdout or b""
        ).decode("utf-8", errors="ignore")
        if stdout2.strip():
            logs.append(stdout2[-2000:])
        if out_dxf.exists() and out_dxf.stat().st_size > 0:
            return out_dxf, "\n".join(logs)

    if oda and os.path.exists(oda):
        oda_in = dest_dir / "oda_in"
        oda_out = dest_dir / "oda_out"
        oda_in.mkdir(exist_ok=True)
        oda_out.mkdir(exist_ok=True)
        shutil.copy2(dwg, oda_in / dwg.name)
        cmd = [oda, str(oda_in), str(oda_out), "ACAD2018", "DXF", "0", "1", "*.DWG"]
        logs.append(f"Running ODAFileConverter: {' '.join(cmd)}")
        proc = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        if proc.stdout:
            logs.append(proc.stdout[-1000:])
        if proc.stderr:
            logs.append(proc.stderr[-1000:])
        candidate = oda_out / f"{dwg.stem}.dxf"
        if candidate.exists() and candidate.stat().st_size > 0:
            shutil.move(str(candidate), str(out_dxf))
            return out_dxf, "\n".join(logs)

    # Tier 3: Built-in pure-Rust/Python ezdwg decoder (no AutoCAD or ODA required)
    try:
        import ezdwg

        logs.append(f"Running built-in ezdwg fallback on {dwg.name}")
        ezdwg.to_dxf(str(dwg), str(out_dxf))
        if out_dxf.exists() and out_dxf.stat().st_size > 0:
            logs.append(f"ezdwg exported DWG to DXF ({out_dxf.stat().st_size} bytes).")
            return out_dxf, "\n".join(logs)
        logs.append("ezdwg finished but produced an empty DXF output.")
    except Exception as exc:
        logs.append(f"ezdwg fallback failed: {exc}")

    raise RuntimeError(
        "Failed to convert DWG to DXF. "
        + (f"Log:\n" + "\n".join(logs) if logs else "Neither accoreconsole.exe, ODAFileConverter.exe, nor ezdwg succeeded.")
    )
