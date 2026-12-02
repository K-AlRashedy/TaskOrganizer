"""SolidWorks COM headless converter (3D -> GLB/STEP/STL, Drawing -> Vector PDF)."""
from __future__ import annotations

import json
import logging
import os
import struct
import subprocess
import threading
from pathlib import Path

from django.conf import settings

logger = logging.getLogger(__name__)

_thread_state = threading.local()


def _get_sw_app(logs: list[str]):
    import pythoncom
    import win32com.client

    pythoncom.CoInitialize()
    sw = getattr(_thread_state, "sw", None)
    if sw is not None:
        try:
            _ = sw.RevisionNumber()
            return sw
        except Exception:
            _thread_state.sw = None
            _thread_state.pid = None

    try:
        sw = win32com.client.DispatchEx("SldWorks.Application")
        logs.append("Started dedicated SolidWorks COM instance via DispatchEx.")
    except Exception:
        sw = win32com.client.Dispatch("SldWorks.Application")
        logs.append("Attached to SolidWorks COM instance via Dispatch.")

    try:
        sw.Visible = False
    except Exception:
        pass
    try:
        sw.UserControl = False
    except Exception:
        pass
    try:
        sw.CommandInProgress = True
    except Exception:
        pass
    try:
        # Configure STEP AP214 + Appearances (swStepAP=75, swStepExportAppearances=787)
        sw.SetUserPreferenceIntegerValue(75, 214)
        sw.SetUserPreferenceToggle(787, True)
    except Exception:
        pass

    pid = None
    try:
        pid = int(sw.GetProcessID())
    except Exception:
        pid = None

    _thread_state.sw = sw
    _thread_state.pid = pid
    return sw


def _kill_tracked_sw_process() -> None:
    pid = getattr(_thread_state, "pid", None)
    _thread_state.sw = None
    _thread_state.pid = None
    if pid:
        try:
            subprocess.run(
                ["taskkill", "/F", "/PID", str(pid)],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=10,
            )
        except Exception:
            pass


def _open_sw_doc(sw, file_path: Path, doc_type: int, logs: list[str]):
    import pythoncom
    import win32com.client

    abs_path = str(file_path.resolve())
    # swOpenDocOptions_Silent=1, ReadOnly=2
    options = 1 | 2
    err = win32com.client.VARIANT(pythoncom.VT_BYREF | pythoncom.VT_I4, 0)
    warn = win32com.client.VARIANT(pythoncom.VT_BYREF | pythoncom.VT_I4, 0)

    model = None
    try:
        model = sw.OpenDoc6(abs_path, doc_type, options, "", err, warn)
    except Exception as exc:
        logs.append(f"OpenDoc6 raised {exc}; trying OpenDoc fallback.")
        model = sw.OpenDoc(abs_path, doc_type)

    if model is None:
        raise RuntimeError(
            f"SolidWorks failed to open '{abs_path}' (err={err.value}, warn={warn.value})."
        )

    try:
        title = model.GetTitle()
        act_err = win32com.client.VARIANT(pythoncom.VT_BYREF | pythoncom.VT_I4, 0)
        sw.ActivateDoc3(title, False, 0, act_err)
    except Exception:
        pass

    if doc_type == 2:  # Assembly: resolve lightweight components so all geometry exports
        try:
            model.ResolveAllLightWeightComponents(False)
        except Exception:
            pass
    try:
        model.ForceRebuild3(False)
    except Exception:
        pass

    return model


def _is_valid_nonempty_glb(glb_path: Path) -> bool:
    """SolidWorks headless GLB export can emit an empty 2KB shell when Visible=False."""
    try:
        data = glb_path.read_bytes()
        if len(data) < 28 or data[:4] != b"glTF":
            return False
        json_len = struct.unpack("<I", data[12:16])[0]
        if 20 + json_len > len(data):
            return False
        meta = json.loads(data[20 : 20 + json_len].decode("utf-8", errors="ignore"))
        meshes = meta.get("meshes") or []
        buffers = meta.get("buffers") or []
        has_prims = any(bool(m.get("primitives")) for m in meshes if isinstance(m, dict))
        has_buf = any((b.get("byteLength") or 0) > 0 for b in buffers if isinstance(b, dict))
        return has_prims and has_buf
    except Exception:
        return False


def _save_as_with_fallbacks(model, out_path: Path, export_data, logs: list[str]) -> bool:
    import pythoncom
    import win32com.client

    target = str(out_path.resolve())
    if out_path.exists():
        out_path.unlink(missing_ok=True)

    if export_data is None:
        try:
            res = model.SaveAs3(target, 0, 1)
            if out_path.exists() and out_path.stat().st_size > 0:
                if out_path.suffix.lower() == ".glb" and not _is_valid_nonempty_glb(out_path):
                    logs.append("SolidWorks GLB export contained 0 mesh primitives; falling back to STEP.")
                    out_path.unlink(missing_ok=True)
                    return False
                return True
            logs.append(f"ModelDoc2.SaveAs3({out_path.suffix}) returned {res}")
        except Exception as exc:
            logs.append(f"ModelDoc2.SaveAs3({out_path.suffix}) exception: {exc}")

    err = win32com.client.VARIANT(pythoncom.VT_BYREF | pythoncom.VT_I4, 0)
    warn = win32com.client.VARIANT(pythoncom.VT_BYREF | pythoncom.VT_I4, 0)
    disp_none = win32com.client.VARIANT(pythoncom.VT_DISPATCH, None)
    exp_arg = export_data if export_data is not None else disp_none
    try:
        # swSaveAsCurrentVersion = 0, swSaveAsOptions_Silent = 1
        ok = bool(model.Extension.SaveAs3(target, 0, 1, exp_arg, disp_none, err, warn))
        if ok and out_path.exists() and out_path.stat().st_size > 0:
            if out_path.suffix.lower() == ".glb" and not _is_valid_nonempty_glb(out_path):
                logs.append("SolidWorks GLB export contained 0 mesh primitives; falling back to STEP.")
                out_path.unlink(missing_ok=True)
                return False
            return True
        logs.append(
            f"Extension.SaveAs3({out_path.suffix}) returned ok={ok}, err={err.value}, warn={warn.value}"
        )
    except Exception as exc:
        logs.append(f"Extension.SaveAs3({out_path.suffix}) exception: {exc}")

    try:
        res = model.SaveAs3(target, 0, 1)
        if out_path.exists() and out_path.stat().st_size > 0:
            if out_path.suffix.lower() == ".glb" and not _is_valid_nonempty_glb(out_path):
                out_path.unlink(missing_ok=True)
                return False
            return True
        logs.append(f"ModelDoc2.SaveAs3({out_path.suffix}) returned {res}")
    except Exception as exc:
        logs.append(f"ModelDoc2.SaveAs3({out_path.suffix}) exception: {exc}")

    return out_path.exists() and out_path.stat().st_size > 0


def export_solidworks(
    src_path: str | Path, out_dir: str | Path
) -> tuple[Path, str, str]:
    """
    Export a SolidWorks file (.SLDPRT, .SLDASM, .SLDDRW) using SolidWorks COM
    when available, automatically falling back to pure-Python OpenSW when COM
    is unavailable or disabled (for example on servers without SolidWorks).
    Returns (out_path, viewable_format, log_text).
    """
    from .opensw_fallback import export_solidworks_opensw

    src = Path(src_path).resolve()
    dest = Path(out_dir).resolve()
    dest.mkdir(parents=True, exist_ok=True)
    ext = src.suffix.lower().lstrip(".")
    doc_type_map = {"sldprt": 1, "sldasm": 2, "slddrw": 3}
    if ext not in doc_type_map:
        raise ValueError(f"Unsupported SolidWorks extension: .{ext}")

    if os.name != "nt":
        return export_solidworks_opensw(
            src,
            dest,
            prefix_logs=[f"SolidWorks COM skipped on non-Windows host ({os.name})."],
        )
    if not getattr(settings, "SOLIDWORKS_ENABLED", True):
        return export_solidworks_opensw(
            src,
            dest,
            prefix_logs=["SolidWorks COM is disabled in settings (SOLIDWORKS_ENABLED=False)."],
        )

    import pythoncom

    timeout = int(getattr(settings, "CAD_CONVERSION_TIMEOUT_SEC", 600))
    logs: list[str] = [f"Converting SolidWorks file: {src.name}"]
    timed_out = threading.Event()

    def _on_timeout():
        timed_out.set()
        logs.append(f"Timed out after {timeout}s; terminating SolidWorks COM process.")
        _kill_tracked_sw_process()

    timer = threading.Timer(timeout, _on_timeout)
    timer.daemon = True
    timer.start()

    model = None
    sw = None
    com_failed_exc: Exception | None = None
    try:
        sw = _get_sw_app(logs)
        doc_type = doc_type_map[ext]
        model = _open_sw_doc(sw, src, doc_type, logs)

        if doc_type == 3:
            # Drawing -> Vector PDF (all sheets)
            out_pdf = dest / f"{src.stem}.pdf"
            export_data = None
            try:
                export_data = sw.GetExportFileData(1)  # swExportPdfData = 1
                if export_data is not None:
                    export_data.SetSheets(1, None)  # swExportData_ExportAllSheets = 1
                    try:
                        export_data.ViewPdfAfterSaving = False
                    except Exception:
                        pass
            except Exception as exc:
                logs.append(f"GetExportFileData(PDF) warning: {exc}")
                export_data = None

            if _save_as_with_fallbacks(model, out_pdf, export_data, logs):
                logs.append(f"Exported SolidWorks Drawing to PDF ({out_pdf.stat().st_size} bytes).")
                return out_pdf, "PDF", "\n".join(logs)
            raise RuntimeError("Failed to export SolidWorks Drawing to PDF.\n" + "\n".join(logs))

        # 3D Part / Assembly -> STEP AP214 first (exact B-rep + colors + assembly parts via occt-import-js),
        # then GLB, then STL as fallbacks.
        try:
            sw.SetUserPreferenceIntegerValue(75, 214)
            sw.SetUserPreferenceToggle(787, True)
        except Exception:
            pass
        candidates = [
            (dest / f"{src.stem}.step", "STEP"),
            (dest / f"{src.stem}.glb", "GLB"),
            (dest / f"{src.stem}.stl", "STL"),
        ]
        for out_file, fmt in candidates:
            if timed_out.is_set():
                raise TimeoutError("SolidWorks export timed out.")
            if _save_as_with_fallbacks(model, out_file, None, logs):
                logs.append(f"Exported SolidWorks 3D to {fmt} ({out_file.stat().st_size} bytes).")
                return out_file, fmt, "\n".join(logs)

        raise RuntimeError(
            "Failed to export SolidWorks 3D model to GLB, STEP, or STL.\n" + "\n".join(logs)
        )
    except Exception as exc:
        com_failed_exc = exc
        logs.append(f"SolidWorks COM unavailable/failed ({exc}); trying pure-Python OpenSW fallback.")
    finally:
        timer.cancel()
        if sw is not None:
            try:
                if model is not None:
                    sw.CloseDoc(model.GetTitle())
            except Exception:
                pass
            try:
                sw.CloseAllDocuments(True)
            except Exception:
                pass
        try:
            pythoncom.CoUninitialize()
        except Exception:
            pass

    if com_failed_exc is not None:
        return export_solidworks_opensw(src, dest, prefix_logs=logs)
    raise RuntimeError("SolidWorks export ended unexpectedly.")
