"""Convert DXF drawings (Model space + Paper space layouts) into compact CAD2D JSON."""
from __future__ import annotations

import json
import math
from pathlib import Path
from typing import Any, Iterable

import ezdxf
from ezdxf import bbox as ez_bbox
from ezdxf import recover
from ezdxf.addons.drawing import Frontend, RenderContext
from ezdxf.addons.drawing.backend import BackendInterface, BkPath2d, BkPoints2d, ImageData
from ezdxf.addons.drawing.config import BackgroundPolicy, Configuration
from ezdxf.addons.drawing.properties import BackendProperties, Properties
from ezdxf.entities import DXFGraphic
from ezdxf.math import Vec2
from ezdxf.npshapes import single_paths

_INSUNITS_MAP = {
    0: "unitless",
    1: "in",
    2: "ft",
    3: "mi",
    4: "mm",
    5: "cm",
    6: "m",
    7: "km",
    8: "uin",
    9: "mil",
    10: "yd",
    14: "dm",
}


def _round_coord(val: float) -> float:
    if not math.isfinite(val):
        return 0.0
    if abs(val) < 1e-9:
        return 0.0
    return round(val, 4)


def _normalize_color(color: str) -> str:
    c = (color or "#ffffff").strip()
    if not c.startswith("#"):
        return "#ffffff"
    if len(c) == 9 and c.lower().endswith("ff"):
        return c[:7].lower()
    return c.lower()


class _CompactCAD2DBackend(BackendInterface):
    def __init__(self) -> None:
        self.entities: list[dict[str, Any]] = []
        self.layer_counts: dict[str, int] = {}
        self.layer_colors: dict[str, str] = {}
        self.max_sagitta: float = 0.01
        self.min_lineweight: float = 0.05
        self.lineweight_scaling: float = 1.0
        self.fixed_lineweight: float = 0.0
        self.minx = math.inf
        self.miny = math.inf
        self.maxx = -math.inf
        self.maxy = -math.inf

    def configure(self, config: Configuration) -> None:
        if config.min_lineweight:
            self.min_lineweight = max(0.05, config.min_lineweight * 25.4 / 300.0)
        self.lineweight_scaling = config.lineweight_scaling
        if self.lineweight_scaling == 0.0:
            self.fixed_lineweight = self.min_lineweight
        self.max_sagitta = max(1e-6, float(config.max_flattening_distance or 0.01))

    def enter_entity(self, entity: DXFGraphic, properties: Properties) -> None:
        pass

    def exit_entity(self, entity: DXFGraphic) -> None:
        pass

    def set_background(self, color: str) -> None:
        pass

    def draw_image(self, image_data: ImageData, properties: BackendProperties) -> None:
        pass

    def finalize(self) -> None:
        pass

    def clear(self) -> None:
        self.entities.clear()
        self.layer_counts.clear()
        self.layer_colors.clear()
        self.minx = math.inf
        self.miny = math.inf
        self.maxx = -math.inf
        self.maxy = -math.inf

    def _expand_bbox(self, x: float, y: float) -> None:
        if not (math.isfinite(x) and math.isfinite(y)):
            return
        if x < self.minx:
            self.minx = x
        if x > self.maxx:
            self.maxx = x
        if y < self.miny:
            self.miny = y
        if y > self.maxy:
            self.maxy = y

    def _props(self, properties: BackendProperties) -> tuple[str, str, float]:
        layer = (properties.layer or "0").strip() or "0"
        color = _normalize_color(properties.color)
        if self.fixed_lineweight:
            lw = self.fixed_lineweight
        else:
            lw = max(self.min_lineweight, properties.lineweight * self.lineweight_scaling)
        self.layer_counts[layer] = self.layer_counts.get(layer, 0) + 1
        if layer not in self.layer_colors:
            self.layer_colors[layer] = color
        return layer, color, round(lw, 2)

    def _flatten_coords(self, pts: Iterable[Vec2]) -> list[float]:
        out: list[float] = []
        prev_x = None
        prev_y = None
        for pt in pts:
            x = _round_coord(pt.x)
            y = _round_coord(pt.y)
            if prev_x is not None and x == prev_x and y == prev_y:
                continue
            self._expand_bbox(x, y)
            out.append(x)
            out.append(y)
            prev_x, prev_y = x, y
        return out

    def draw_point(self, pos: Vec2, properties: BackendProperties) -> None:
        layer, color, lw = self._props(properties)
        x = _round_coord(pos.x)
        y = _round_coord(pos.y)
        self._expand_bbox(x, y)
        self.entities.append(
            {
                "t": "poly",
                "l": layer,
                "c": color,
                "w": lw,
                "p": [x, y, x, y],
                "closed": False,
            }
        )

    def draw_line(self, start: Vec2, end: Vec2, properties: BackendProperties) -> None:
        layer, color, lw = self._props(properties)
        x0, y0 = _round_coord(start.x), _round_coord(start.y)
        x1, y1 = _round_coord(end.x), _round_coord(end.y)
        self._expand_bbox(x0, y0)
        self._expand_bbox(x1, y1)
        self.entities.append(
            {
                "t": "poly",
                "l": layer,
                "c": color,
                "w": lw,
                "p": [x0, y0, x1, y1],
                "closed": False,
            }
        )

    def draw_solid_lines(
        self, lines: Iterable[tuple[Vec2, Vec2]], properties: BackendProperties
    ) -> None:
        for start, end in lines:
            self.draw_line(start, end, properties)

    def draw_path(self, path: BkPath2d, properties: BackendProperties) -> None:
        if len(path) == 0:
            return
        for sub in single_paths([path]):
            pts = list(sub.flattening(self.max_sagitta))
            if len(pts) < 2:
                continue
            closed = len(pts) >= 3 and pts[0].isclose(pts[-1], abs_tol=1e-4)
            flat = self._flatten_coords(pts[:-1] if closed else pts)
            if len(flat) < 4:
                continue
            layer, color, lw = self._props(properties)
            self.entities.append(
                {
                    "t": "poly",
                    "l": layer,
                    "c": color,
                    "w": lw,
                    "p": flat,
                    "closed": closed,
                }
            )

    def draw_filled_paths(
        self, paths: Iterable[BkPath2d], properties: BackendProperties
    ) -> None:
        rings: list[list[float]] = []
        for sub in single_paths(list(paths)):
            if len(sub) == 0:
                continue
            pts = list(sub.flattening(self.max_sagitta))
            if len(pts) < 3:
                continue
            flat = self._flatten_coords(pts)
            if len(flat) >= 6:
                rings.append(flat)
        if not rings:
            return
        layer, color, _ = self._props(properties)
        if len(rings) == 1:
            self.entities.append(
                {"t": "fill", "l": layer, "c": color, "p": rings[0]}
            )
        else:
            self.entities.append(
                {"t": "fill", "l": layer, "c": color, "rings": rings}
            )

    def draw_filled_polygon(
        self, points: BkPoints2d, properties: BackendProperties
    ) -> None:
        vertices = points.vertices()
        if len(vertices) < 3:
            return
        flat = self._flatten_coords(vertices)
        if len(flat) < 6:
            return
        layer, color, _ = self._props(properties)
        self.entities.append({"t": "fill", "l": layer, "c": color, "p": flat})


def _render_layout_sheet(doc: ezdxf.document.Drawing, layout, sheet_name: str) -> dict[str, Any]:
    # Estimate reasonable sagitta from layout bounding box
    sagitta = 0.05
    try:
        box = ez_bbox.extents(layout, fast=True)
        if box.has_data:
            diag = math.hypot(box.size.x, box.size.y)
            if diag > 0:
                sagitta = max(1e-5, min(diag / 4000.0, 5.0))
    except Exception:
        pass

    ctx = RenderContext(doc)
    backend = _CompactCAD2DBackend()
    cfg = Configuration(
        background_policy=BackgroundPolicy.BLACK,
        max_flattening_distance=sagitta,
    )
    frontend = Frontend(ctx, backend, config=cfg)
    frontend.draw_layout(layout, finalize=True)

    # Seed layer metadata with official DXF layer colors when available
    layer_table_colors: dict[str, str] = {}
    try:
        for dxf_layer in doc.layers:
            lname = dxf_layer.dxf.name
            aci = getattr(dxf_layer.dxf, "color", 7)
            if aci in (7, -7):
                layer_table_colors[lname] = "#ffffff"
            else:
                rgb = ezdxf.colors.aci2rgb(abs(int(aci)))
                layer_table_colors[lname] = f"#{rgb[0]:02x}{rgb[1]:02x}{rgb[2]:02x}"
    except Exception:
        pass

    layers = []
    for lname, count in sorted(backend.layer_counts.items(), key=lambda kv: kv[0].lower()):
        layers.append(
            {
                "name": lname,
                "color": layer_table_colors.get(lname) or backend.layer_colors.get(lname, "#ffffff"),
                "count": count,
            }
        )

    if math.isfinite(backend.minx) and math.isfinite(backend.maxx):
        bbox = [
            _round_coord(backend.minx),
            _round_coord(backend.miny),
            _round_coord(backend.maxx),
            _round_coord(backend.maxy),
        ]
    else:
        bbox = [0.0, 0.0, 100.0, 100.0]

    return {
        "name": sheet_name,
        "bbox": bbox,
        "layers": layers,
        "entities": backend.entities,
    }


def dxf_to_json(dxf_path: str | Path, out_json_path: str | Path) -> tuple[Path, str]:
    """
    Parse a DXF file via ezdxf (recover mode) and write compact CAD2D JSON.
    Returns (out_json_path, log_text).
    """
    src = Path(dxf_path)
    dst = Path(out_json_path)
    dst.parent.mkdir(parents=True, exist_ok=True)

    doc, auditor = recover.readfile(str(src))
    units_code = int(doc.header.get("$INSUNITS", 0) or 0)
    units = _INSUNITS_MAP.get(units_code, "unitless")

    sheets: list[dict[str, Any]] = []
    # Model space first
    msp = doc.modelspace()
    msp_sheet = _render_layout_sheet(doc, msp, "Model")
    sheets.append(msp_sheet)

    # Paper-space layouts (tabs) that actually contain entities
    for layout in doc.layouts:
        if layout.name.lower() == "model":
            continue
        if len(layout) == 0:
            continue
        ps_sheet = _render_layout_sheet(doc, layout, layout.name)
        if ps_sheet["entities"]:
            sheets.append(ps_sheet)

    payload = {
        "version": 1,
        "units": units,
        "sheets": sheets,
    }
    dst.write_text(json.dumps(payload, separators=(",", ":")), encoding="utf-8")

    total_entities = sum(len(s["entities"]) for s in sheets)
    total_layers = len(msp_sheet["layers"])
    err_count = len(auditor.errors) if auditor else 0
    log = (
        f"DXF converted to CAD2D JSON: {len(sheets)} sheet(s), "
        f"{total_entities} render primitives, {total_layers} layer(s), "
        f"units={units}, recover_errors={err_count}."
    )
    return dst, log
