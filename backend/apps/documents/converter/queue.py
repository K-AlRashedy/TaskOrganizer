"""Background CAD conversion worker queue & routing."""
from __future__ import annotations

import logging
import queue
import shutil
import tempfile
import threading
import traceback
import zipfile
from pathlib import Path

from django.conf import settings
from django.core.files import File
from django.db import close_old_connections
from django.utils import timezone

logger = logging.getLogger(__name__)

_job_queue: queue.Queue[int] = queue.Queue()
_worker_lock = threading.Lock()
_worker_thread: threading.Thread | None = None
_conversion_lock = threading.Lock()

DIRECT_VIEWABLE_FORMATS = {
    "glb": "GLB",
    "gltf": "GLB",
    "step": "STEP",
    "stp": "STEP",
    "stl": "STL",
    "pdf": "PDF",
    "png": "IMAGE",
    "jpg": "IMAGE",
    "jpeg": "IMAGE",
    "webp": "IMAGE",
}

CONVERTIBLE_EXTENSIONS = {"dxf", "dwg", "sldprt", "sldasm", "slddrw", "zip"}


def is_supported_extension(ext: str) -> bool:
    e = (ext or "").lower().lstrip(".")
    return e in DIRECT_VIEWABLE_FORMATS or e in CONVERTIBLE_EXTENSIONS


def _safe_extract_zip(zip_path: Path, target_dir: Path) -> list[Path]:
    extracted: list[Path] = []
    root = target_dir.resolve()
    with zipfile.ZipFile(zip_path, "r") as zf:
        for member in zf.infolist():
            if member.is_dir():
                continue
            dest = (root / member.filename).resolve()
            if not str(dest).startswith(str(root)):
                raise RuntimeError(f"Unsafe ZIP entry path: {member.filename}")
            dest.parent.mkdir(parents=True, exist_ok=True)
            with zf.open(member, "r") as src_f, open(dest, "wb") as dst_f:
                shutil.copyfileobj(src_f, dst_f)
            extracted.append(dest)
    return extracted


def _pick_zip_entry_file(
    extracted: list[Path], zip_stem: str, requested_main: str = ""
) -> Path | None:
    if not extracted:
        return None
    if requested_main:
        req = requested_main.strip().lower()
        for p in extracted:
            if p.name.lower() == req or str(p).lower().endswith(req):
                return p

    drws = [p for p in extracted if p.suffix.lower() == ".slddrw"]
    if len(drws) == 1:
        return drws[0]

    asms = [p for p in extracted if p.suffix.lower() == ".sldasm"]
    if asms:
        for p in asms:
            if p.stem.lower() == zip_stem.lower():
                return p
        return max(asms, key=lambda p: p.stat().st_size)

    prts = [p for p in extracted if p.suffix.lower() == ".sldprt"]
    if len(prts) == 1:
        return prts[0]
    if prts:
        return max(prts, key=lambda p: p.stat().st_size)

    dwgs = [p for p in extracted if p.suffix.lower() in {".dwg", ".dxf"}]
    if dwgs:
        return dwgs[0]
    return None


def convert_local_file(
    input_path: str | Path,
    out_dir: str | Path,
    *,
    main_file_name: str = "",
) -> tuple[Path, str, str]:
    """
    Convert a standalone CAD file (or Pack-and-Go ZIP) into a viewable output inside out_dir.
    Returns (viewable_path, viewable_format, log_text).
    """
    src = Path(input_path).resolve()
    dest = Path(out_dir).resolve()
    dest.mkdir(parents=True, exist_ok=True)

    ext = src.suffix.lower().lstrip(".")
    logs: list[str] = []

    if ext == "zip":
        extract_dir = dest / "extracted"
        extracted = _safe_extract_zip(src, extract_dir)
        entry = _pick_zip_entry_file(extracted, src.stem, main_file_name)
        if entry is None:
            raise RuntimeError(
                "No supported CAD entry file (.slddrw, .sldasm, .sldprt, .dwg, .dxf) found inside ZIP."
            )
        logs.append(f"Selected ZIP entry file: {entry.relative_to(extract_dir)}")
        src = entry
        ext = src.suffix.lower().lstrip(".")

    if ext in DIRECT_VIEWABLE_FORMATS:
        fmt = DIRECT_VIEWABLE_FORMATS[ext]
        out_file = dest / src.name
        if src != out_file:
            shutil.copy2(src, out_file)
        logs.append(f"Direct viewable format {fmt}; copied without re-encoding.")
        return out_file, fmt, "\n".join(logs)

    if ext == "dxf":
        from .dxf_json import dxf_to_json

        out_json = dest / f"{src.stem}.json"
        out_path, dxf_log = dxf_to_json(src, out_json)
        logs.append(dxf_log)
        return out_path, "CAD2D_JSON", "\n".join(logs)

    if ext == "dwg":
        from .autocad import dwg_to_dxf
        from .dxf_json import dxf_to_json

        dxf_path, ac_log = dwg_to_dxf(src, dest)
        logs.append(ac_log)
        out_json = dest / f"{src.stem}.json"
        out_path, dxf_log = dxf_to_json(dxf_path, out_json)
        logs.append(dxf_log)
        return out_path, "CAD2D_JSON", "\n".join(logs)

    if ext in {"sldprt", "sldasm", "slddrw"}:
        from .solidworks import export_solidworks

        out_path, fmt, sw_log = export_solidworks(src, dest)
        logs.append(sw_log)
        return out_path, fmt, "\n".join(logs)

    raise RuntimeError(f"Unsupported CAD format '.{ext}' for automatic preview.")


def process_version_conversion(version_id: int) -> None:
    """Process a single DocumentVersion conversion job safely inside a temp directory."""
    from apps.documents.models import DocumentVersion

    with _conversion_lock:
        close_old_connections()
        version = DocumentVersion.objects.select_related("document").filter(pk=version_id).first()
        if version is None:
            return
        if version.conversion_status == DocumentVersion.ConversionStatus.READY:
            return

        version.conversion_status = DocumentVersion.ConversionStatus.PROCESSING
        version.conversion_started_at = timezone.now()
        version.save(update_fields=["conversion_status", "conversion_started_at"])

        tmp_dir = Path(tempfile.mkdtemp(prefix=f"cadconv_v{version.pk}_"))
        try:
            src_local = tmp_dir / (version.original_filename or f"input.{version.original_ext}")
            with version.original_file.open("rb") as rf, open(src_local, "wb") as wf:
                shutil.copyfileobj(rf, wf)

            out_path, fmt, log_text = convert_local_file(
                src_local,
                tmp_dir / "out",
                main_file_name=version.main_file_name,
            )

            with open(out_path, "rb") as vf:
                version.viewable_file.save(out_path.name, File(vf), save=False)
            version.viewable_format = fmt
            version.conversion_status = DocumentVersion.ConversionStatus.READY
            version.conversion_log = (log_text or "")[-8000:]
            version.conversion_finished_at = timezone.now()
            version.save(
                update_fields=[
                    "viewable_file",
                    "viewable_format",
                    "conversion_status",
                    "conversion_log",
                    "conversion_finished_at",
                ]
            )
        except Exception as exc:
            err_trace = traceback.format_exc()
            logger.exception("CAD conversion failed for DocumentVersion %s: %s", version_id, exc)
            version.conversion_status = DocumentVersion.ConversionStatus.FAILED
            version.conversion_log = f"{exc}\n\n{err_trace}"[-8000:]
            version.conversion_finished_at = timezone.now()
            version.save(
                update_fields=[
                    "conversion_status",
                    "conversion_log",
                    "conversion_finished_at",
                ]
            )
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)
            close_old_connections()


def _worker_loop() -> None:
    while True:
        version_id = _job_queue.get()
        try:
            process_version_conversion(version_id)
        except Exception as exc:
            logger.exception("Unhandled error in CAD worker loop for v=%s: %s", version_id, exc)
        finally:
            _job_queue.task_done()


def _ensure_worker_started() -> None:
    global _worker_thread
    with _worker_lock:
        if _worker_thread is None or not _worker_thread.is_alive():
            _worker_thread = threading.Thread(
                target=_worker_loop,
                name="cad-converter-worker",
                daemon=True,
            )
            _worker_thread.start()


def enqueue_conversion(version_id: int) -> None:
    """Queue a DocumentVersion for background conversion according to settings."""
    from apps.documents.models import DocumentVersion

    if not getattr(settings, "CAD_CONVERTER_ENABLED", True):
        DocumentVersion.objects.filter(pk=version_id).update(
            conversion_status=DocumentVersion.ConversionStatus.FAILED,
            conversion_log="CAD converter is disabled (CAD_CONVERTER_ENABLED=False).",
            conversion_finished_at=timezone.now(),
        )
        return

    if getattr(settings, "CAD_CONVERTER_INPROCESS", True):
        _ensure_worker_started()
        _job_queue.put(version_id)
    # Otherwise external `manage.py run_cad_converter` worker picks up PENDING rows.
