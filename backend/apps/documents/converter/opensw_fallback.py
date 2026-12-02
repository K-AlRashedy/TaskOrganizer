"""Pure-Python SolidWorks fallback converter powered by vendored OpenSW (AGPL-3.0).

Used automatically when SolidWorks Desktop COM is unavailable, disabled, or fails
with ``Invalid class string`` (for example on Linux or headless Windows Servers
without a SolidWorks license installed).
"""
from __future__ import annotations

import logging
import re
import sys
from pathlib import Path

from django.conf import settings

logger = logging.getLogger(__name__)


def _ensure_opensw_on_path() -> None:
    opensw_dir = str(Path(settings.BASE_DIR) / "third_party" / "opensw")
    if opensw_dir not in sys.path:
        sys.path.insert(0, opensw_dir)


def _enhance_svg_backdrop(svg_text: str) -> str:
    """Ensure the entire SVG viewBox has an opaque white backdrop behind paper & notes."""
    match = re.search(r'viewBox="([^"]+)"', svg_text)
    if not match:
        return svg_text
    parts = match.group(1).split()
    if len(parts) != 4:
        return svg_text
    vx, vy, vw, vh = parts
    backdrop = f'<rect x="{vx}" y="{vy}" width="{vw}" height="{vh}" fill="#ffffff"/>'
    # Insert right after the opening <svg ...> tag
    return re.sub(r"(<svg\b[^>]*>)", rf"\1\n{backdrop}", svg_text, count=1)


def _combine_sheet_svgs(sheet_svgs: list[str]) -> str:
    """Stack multiple SolidWorks drawing sheet SVGs vertically into a single SVG."""
    if len(sheet_svgs) == 1:
        return _enhance_svg_backdrop(sheet_svgs[0])

    gap_mm = 20.0
    max_w = 0.0
    y_cursor = 0.0
    groups: list[str] = []

    for idx, raw_svg in enumerate(sheet_svgs):
        vb_match = re.search(r'viewBox="([^"]+)"', raw_svg)
        if vb_match:
            vx, vy, vw, vh = (float(p) for p in vb_match.group(1).split())
        else:
            vx, vy, vw, vh = 0.0, 0.0, 297.0, 210.0
        inner_match = re.search(r"<svg\b[^>]*>(.*)</svg>", raw_svg, flags=re.DOTALL)
        inner = inner_match.group(1) if inner_match else raw_svg
        tx = -vx
        ty = y_cursor - vy
        groups.append(
            f'<g data-sheet-index="{idx}" transform="translate({tx:.4f}, {ty:.4f})">\n'
            f'<rect x="{vx:.4f}" y="{vy:.4f}" width="{vw:.4f}" height="{vh:.4f}" '
            f'fill="#ffffff" stroke="#cbd5e1" stroke-width="0.4"/>\n'
            f"{inner}\n</g>"
        )
        max_w = max(max_w, vw)
        y_cursor += vh + gap_mm

    total_h = max(y_cursor - gap_mm, 1.0)
    max_w = max(max_w, 1.0)
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {max_w:.4f} {total_h:.4f}" '
        f'width="{max_w:.4f}mm" height="{total_h:.4f}mm" font-family="Century Gothic, sans-serif">\n'
        f'<rect x="0" y="0" width="{max_w:.4f}" height="{total_h:.4f}" fill="#f1f5f9"/>\n'
        + "\n".join(groups)
        + "\n</svg>"
    )


def _export_part_opensw(src: Path, dest: Path, logs: list[str]) -> tuple[Path, str, str]:
    from sldprt.load import load_model
    from sldprt.step import write_step

    model = load_model(src)
    out_step = dest / f"{src.stem}.step"
    report = write_step(model, out_step, name=src.stem)
    if not (out_step.exists() and out_step.stat().st_size > 0):
        raise RuntimeError(f"OpenSW produced an empty STEP file for {src.name}.")
    logs.append(
        f"OpenSW exported part to STEP ({out_step.stat().st_size} bytes; "
        f"bodies={report.bodies}, sheets={report.sheets}, faces={report.faces})."
    )
    return out_step, "STEP", "\n".join(logs)


def _collect_assembly_parts(asm, search_root: Path, logs: list[str]) -> dict:
    from sldprt.load import load_model

    candidates_by_lower: dict[str, Path] = {}
    for p in search_root.rglob("*"):
        if p.is_file() and p.suffix.lower() == ".sldprt":
            # Prefer shallowest match if duplicate filenames exist
            key = p.name.lower()
            existing = candidates_by_lower.get(key)
            if existing is None or len(p.parts) < len(existing.parts):
                candidates_by_lower[key] = p

    parts_dict: dict[str, object] = {}
    loaded_by_lower: dict[str, object] = {}
    for comp in getattr(asm, "composants", ()):
        if getattr(comp, "supprime", False) or getattr(comp, "cache", False):
            continue
        raw_ref = str(getattr(comp, "fichier", "") or "").strip()
        if not raw_ref:
            continue
        base_name = Path(raw_ref.replace("\\", "/")).name
        lower_key = base_name.lower()
        if lower_key not in loaded_by_lower:
            part_path = candidates_by_lower.get(lower_key)
            if part_path is None:
                continue
            try:
                loaded_by_lower[lower_key] = load_model(part_path)
            except Exception as exc:
                logs.append(f"OpenSW warning: could not load component {part_path.name}: {exc}")
                continue
        parts_dict[base_name] = loaded_by_lower[lower_key]
        if raw_ref != base_name:
            parts_dict[raw_ref] = loaded_by_lower[lower_key]

    logs.append(f"OpenSW found {len(loaded_by_lower)} companion .SLDPRT file(s) in {search_root.name}.")
    return parts_dict


def _export_assembly_opensw(src: Path, dest: Path, logs: list[str]) -> tuple[Path, str, str]:
    from sldprt.assembly import read_assembly, to_stl
    from sldprt.step_assembly import write_step_assembly

    asm = read_assembly(src)
    parts_dict = _collect_assembly_parts(asm, src.parent, logs)

    if parts_dict:
        out_step = dest / f"{src.stem}.step"
        try:
            report = write_step_assembly(asm, parts_dict, out_step, name=src.stem)
            if out_step.exists() and out_step.stat().st_size > 0:
                missing_msg = f", missing={dict(report.missing)}" if report.missing else ""
                logs.append(
                    f"OpenSW exported assembly to STEP ({out_step.stat().st_size} bytes; "
                    f"instances={report.instances}{missing_msg})."
                )
                return out_step, "STEP", "\n".join(logs)
        except Exception as exc:
            logs.append(f"OpenSW STEP assembly export failed ({exc}); falling back to embedded STL mesh.")

    # Standalone .SLDASM (or incomplete STEP assembly) -> embedded display tessellation STL
    stl_bytes = to_stl(asm)
    if not stl_bytes or len(stl_bytes) <= 84:
        raise RuntimeError(
            f"OpenSW could not extract 3D geometry from standalone {src.name}. "
            "Upload a Pack-and-Go .ZIP containing its .SLDPRT part files."
        )
    out_stl = dest / f"{src.stem}.stl"
    out_stl.write_bytes(stl_bytes)
    logs.append(
        f"OpenSW exported assembly embedded tessellation to STL ({len(stl_bytes)} bytes)."
    )
    return out_stl, "STL", "\n".join(logs)


def _export_drawing_opensw(src: Path, dest: Path, logs: list[str]) -> tuple[Path, str, str]:
    from sldprt.drawing import read_drawing, to_svg

    drawing = read_drawing(src)
    sheets = list(getattr(drawing, "feuilles", []) or [])
    if not sheets:
        raise RuntimeError(f"OpenSW found no sheets inside drawing {src.name}.")

    sheet_svgs = [to_svg(sheet) for sheet in sheets]
    combined_svg = _combine_sheet_svgs(sheet_svgs)
    out_svg = dest / f"{src.stem}.svg"
    out_svg.write_text(combined_svg, encoding="utf-8")

    non_read = getattr(drawing, "non_lus", None) or {}
    notes = f", unread_items={dict(non_read)}" if non_read else ""
    logs.append(
        f"OpenSW exported drawing ({len(sheets)} sheet(s)) to SVG ({out_svg.stat().st_size} bytes{notes})."
    )
    return out_svg, "IMAGE", "\n".join(logs)


def export_solidworks_opensw(
    src_path: str | Path, out_dir: str | Path, *, prefix_logs: list[str] | None = None
) -> tuple[Path, str, str]:
    """Convert .SLDPRT, .SLDASM, or .SLDDRW using pure-Python OpenSW without SolidWorks Desktop."""
    _ensure_opensw_on_path()

    src = Path(src_path).resolve()
    dest = Path(out_dir).resolve()
    dest.mkdir(parents=True, exist_ok=True)
    ext = src.suffix.lower().lstrip(".")

    logs = list(prefix_logs or [])
    logs.append(f"Using built-in pure-Python OpenSW converter for {src.name}.")

    if ext == "sldprt":
        return _export_part_opensw(src, dest, logs)
    if ext == "sldasm":
        return _export_assembly_opensw(src, dest, logs)
    if ext == "slddrw":
        return _export_drawing_opensw(src, dest, logs)
    raise ValueError(f"Unsupported SolidWorks extension for OpenSW: .{ext}")
