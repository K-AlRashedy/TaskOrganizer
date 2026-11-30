import io
import os
import re
from pathlib import Path
from xml.sax.saxutils import escape

import arabic_reshaper
from bidi.algorithm import get_display
from django.conf import settings
from reportlab.lib import colors
from reportlab.lib.enums import TA_LEFT, TA_RIGHT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.units import mm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

ARABIC_RE = re.compile(r"[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF]")

# Modern Clean Blue Palette
NAVY_PRIMARY = colors.HexColor("#1E3A8A")
BLUE_ACCENT = colors.HexColor("#2563EB")
ICE_SURFACE = colors.HexColor("#EFF6FF")
SLATE_TEXT = colors.HexColor("#0F172A")
MUTED_TEXT = colors.HexColor("#475569")
BORDER_BLUE = colors.HexColor("#BFDBFE")
ALERT_AMBER_BG = colors.HexColor("#FFFBEB")
ALERT_RED_BG = colors.HexColor("#FEF2F2")

_FONTS_REGISTERED = False
_FONT_REGULAR = "Helvetica"
_FONT_BOLD = "Helvetica-Bold"
_ARABIC_PROBE = arabic_reshaper.reshape("التقرير اليومي للمشاريع والصيانة أإآةورزدذلا")


def _font_supports_reshaped_arabic(ttfont: TTFont) -> bool:
    cmap = getattr(ttfont.face, "charToGlyph", None) or {}
    for ch in _ARABIC_PROBE:
        if ch.isspace():
            continue
        if ord(ch) not in cmap:
            return False
    return True


def _ensure_fonts() -> tuple[str, str]:
    global _FONTS_REGISTERED, _FONT_REGULAR, _FONT_BOLD
    if _FONTS_REGISTERED:
        return _FONT_REGULAR, _FONT_BOLD

    fonts_dir = Path(getattr(settings, "FONTS_DIR", Path(settings.BASE_DIR) / "assets" / "fonts"))
    candidates = [
        # Windows system fonts with 100% Arabic Presentation Forms-B glyph coverage
        (Path(r"C:\Windows\Fonts\tahoma.ttf"), Path(r"C:\Windows\Fonts\tahomabd.ttf"), "TahomaCustom", "TahomaCustom-Bold"),
        (Path(r"C:\Windows\Fonts\arial.ttf"), Path(r"C:\Windows\Fonts\arialbd.ttf"), "ArialCustom", "ArialCustom-Bold"),
        # Linux / bundled static fonts fallback
        (Path("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"), Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"), "DejaVuCustom", "DejaVuCustom-Bold"),
        (fonts_dir / "Cairo-Regular.ttf", fonts_dir / "Cairo-Bold.ttf", "Cairo", "Cairo-Bold"),
    ]

    for reg_path, bold_path, reg_name, bold_name in candidates:
        if reg_path.exists():
            try:
                reg_font = TTFont(reg_name, str(reg_path))
                if not _font_supports_reshaped_arabic(reg_font):
                    continue
                pdfmetrics.registerFont(reg_font)
                if bold_path.exists():
                    bold_font = TTFont(bold_name, str(bold_path))
                    if _font_supports_reshaped_arabic(bold_font):
                        pdfmetrics.registerFont(bold_font)
                    else:
                        bold_name = reg_name
                else:
                    bold_name = reg_name
                _FONT_REGULAR = reg_name
                _FONT_BOLD = bold_name
                _FONTS_REGISTERED = True
                return _FONT_REGULAR, _FONT_BOLD
            except Exception:
                continue

    _FONTS_REGISTERED = True
    return _FONT_REGULAR, _FONT_BOLD


def _shape(text: str, is_rtl_doc: bool = False) -> str:
    """Shape Arabic glyphs and apply BiDi visual ordering safely for ReportLab."""
    if not text:
        return ""
    raw = str(text)
    if ARABIC_RE.search(raw):
        lines = raw.splitlines()
        shaped_lines = []
        for line in lines:
            if ARABIC_RE.search(line):
                reshaped = arabic_reshaper.reshape(line)
                shaped_lines.append(get_display(reshaped, base_dir="R" if is_rtl_doc else None))
            else:
                shaped_lines.append(line)
        return "<br/>".join(escape(line) for line in shaped_lines)
    return "<br/>".join(escape(line) for line in raw.splitlines())


def generate_daily_summary_pdf(summary_data: dict) -> bytes:
    """Render a clean, modern-blue bilingual (Arabic RTL / English LTR) PDF Daily Summary."""
    font_reg, font_bold = _ensure_fonts()
    lang = summary_data.get("lang", "ar")
    is_rtl = lang == "ar"
    align = TA_RIGHT if is_rtl else TA_LEFT

    buffer = io.BytesIO()
    doc = SimpleDocTemplate(
        buffer,
        pagesize=A4,
        leftMargin=16 * mm,
        rightMargin=16 * mm,
        topMargin=16 * mm,
        bottomMargin=16 * mm,
        title=f"Daily Summary {summary_data['date']}",
    )

    title_style = ParagraphStyle(
        "HeaderTitle",
        fontName=font_bold,
        fontSize=16,
        leading=22,
        textColor=colors.white,
        alignment=align,
    )
    subtitle_style = ParagraphStyle(
        "HeaderSub",
        fontName=font_reg,
        fontSize=10,
        leading=14,
        textColor=colors.HexColor("#DBEAFE"),
        alignment=align,
    )
    section_style = ParagraphStyle(
        "SectionHeading",
        fontName=font_bold,
        fontSize=12,
        leading=17,
        textColor=NAVY_PRIMARY,
        alignment=align,
        spaceBefore=10,
        spaceAfter=5,
    )
    body_style = ParagraphStyle(
        "Body",
        fontName=font_reg,
        fontSize=9.5,
        leading=14,
        textColor=SLATE_TEXT,
        alignment=align,
    )
    bold_body = ParagraphStyle(
        "BoldBody",
        parent=body_style,
        fontName=font_bold,
    )
    th_style = ParagraphStyle(
        "TableHead",
        fontName=font_bold,
        fontSize=9,
        leading=13,
        textColor=colors.white,
        alignment=align,
    )
    td_style = ParagraphStyle(
        "TableCell",
        fontName=font_reg,
        fontSize=8.8,
        leading=13,
        textColor=SLATE_TEXT,
        alignment=align,
    )

    def p(text: str, style=body_style) -> Paragraph:
        return Paragraph(_shape(text, is_rtl_doc=is_rtl), style)

    story = []
    usable_width = A4[0] - 32 * mm

    # 1. Blue Banner Header
    report_title = (
        "التقرير اليومي للمشاريع والصيانة"
        if is_rtl
        else "Daily Projects & Maintenance Summary"
    )
    meta_line = f"{summary_data['factory_name']}  |  {summary_data['date']}"
    banner = Table(
        [[p(report_title, title_style)], [p(meta_line, subtitle_style)]],
        colWidths=[usable_width],
    )
    banner.setStyle(
        TableStyle(
            [
                ("BACKGROUND", (0, 0), (-1, -1), NAVY_PRIMARY),
                ("LEFTPADDING", (0, 0), (-1, -1), 14),
                ("RIGHTPADDING", (0, 0), (-1, -1), 14),
                ("TOPPADDING", (0, 0), (0, 0), 12),
                ("BOTTOMPADDING", (0, 1), (0, 1), 12),
                ("ROUNDEDCORNERS", [8, 8, 8, 8]),
            ]
        )
    )
    story.append(banner)
    story.append(Spacer(1, 8))

    # 2. KPI Summary Ribbon
    att = summary_data["attendance"]
    updates_groups = summary_data["updates_by_project"]
    total_updates = sum(len(g["updates"]) for g in updates_groups)
    blockers = summary_data["active_blockers"]
    overdue = summary_data["overdue_projects"]

    kpi_items = [
        (
            "على رأس العمل" if is_rtl else "On Duty",
            f"{att['on_duty']} / {att['total_members']}",
        ),
        (
            "تحديثات اليوم" if is_rtl else "Today's Updates",
            str(total_updates),
        ),
        (
            "المعوقات النشطة" if is_rtl else "Active Blockers",
            str(len(blockers)),
        ),
        (
            "المتأخرة" if is_rtl else "Overdue",
            str(len(overdue)),
        ),
    ]
    if is_rtl:
        kpi_items.reverse()

    kpi_cells = [
        [
            p(
                f"{val}\n{lbl}",
                ParagraphStyle(
                    "KPI",
                    fontName=font_bold,
                    fontSize=10,
                    leading=14,
                    textColor=NAVY_PRIMARY,
                    alignment=1,
                ),
            )
            for lbl, val in kpi_items
        ]
    ]
    kpi_table = Table(kpi_cells, colWidths=[usable_width / 4] * 4)
    kpi_table.setStyle(
        TableStyle(
            [
                ("BACKGROUND", (0, 0), (-1, -1), ICE_SURFACE),
                ("BOX", (0, 0), (-1, -1), 0.75, BORDER_BLUE),
                ("INNERGRID", (0, 0), (-1, -1), 0.5, BORDER_BLUE),
                ("TOPPADDING", (0, 0), (-1, -1), 8),
                ("BOTTOMPADDING", (0, 0), (-1, -1), 8),
            ]
        )
    )
    story.append(kpi_table)
    story.append(Spacer(1, 8))

    # 3. Attendance Roster Table
    story.append(
        p(
            "1. كشف الحضور وتوزيع الفريق" if is_rtl else "1. Daily Attendance & Roster",
            section_style,
        )
    )
    headers = (
        ["الفني", "الحالة", "وقت الحضور", "المشروع المخصص", "ملاحظة المهمة"]
        if is_rtl
        else ["Technician", "Status", "Check-in", "Assigned Project", "Task Note"]
    )
    col_widths = [36 * mm, 24 * mm, 20 * mm, 50 * mm, usable_width - 130 * mm]
    if is_rtl:
        headers = list(reversed(headers))
        col_widths = list(reversed(col_widths))

    att_table_data = [[p(h, th_style) for h in headers]]
    for row in att["records"]:
        proj_label = row.get("assigned_projects_label") or (
            f"[{row['assigned_project_code']}] {row['assigned_project_title']}"
            if row.get("assigned_project_code")
            else "-"
        )
        cells = [
            p(row["technician_name"], td_style),
            p(row["status_label"], td_style),
            p(row["check_in_time"] or "-", td_style),
            p(proj_label, td_style),
            p(row["assigned_task_note"] or "-", td_style),
        ]
        if is_rtl:
            cells.reverse()
        att_table_data.append(cells)

    if len(att_table_data) == 1:
        empty_msg = "لا يوجد فنيون مسجلون." if is_rtl else "No active field members."
        story.append(p(empty_msg, body_style))
    else:
        att_table = Table(att_table_data, colWidths=col_widths, repeatRows=1)
        att_table.setStyle(
            TableStyle(
                [
                    ("BACKGROUND", (0, 0), (-1, 0), BLUE_ACCENT),
                    ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, ICE_SURFACE]),
                    ("GRID", (0, 0), (-1, -1), 0.5, BORDER_BLUE),
                    ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
                    ("LEFTPADDING", (0, 0), (-1, -1), 6),
                    ("RIGHTPADDING", (0, 0), (-1, -1), 6),
                    ("TOPPADDING", (0, 0), (-1, -1), 5),
                    ("BOTTOMPADDING", (0, 0), (-1, -1), 5),
                ]
            )
        )
        story.append(att_table)

    story.append(Spacer(1, 8))

    # 4. Today's Updates grouped by Project
    story.append(
        p(
            "2. تحديثات اليوم حسب المشروع" if is_rtl else "2. Today's Site Updates by Project",
            section_style,
        )
    )
    if not updates_groups:
        story.append(
            p(
                "لم يتم تسجيل تحديثات ميدانية لهذا التاريخ."
                if is_rtl
                else "No field updates logged for this date.",
                body_style,
            )
        )
    else:
        for grp in updates_groups:
            hdr_text = f"[{grp['project_code']}] {grp['project_title']} — {grp['progress_percent']}% ({grp['location']})"
            story.append(p(hdr_text, bold_body))
            for u in grp["updates"]:
                photos_txt = (
                    f" ({u['photos_count']} صور)"
                    if is_rtl and u["photos_count"]
                    else (f" ({u['photos_count']} photos)" if u["photos_count"] else "")
                )
                line = f"• [{u['time']}] {u['update_type_label']} — {u['author']}: {u['description']}{photos_txt}"
                story.append(p(line, body_style))
            story.append(Spacer(1, 4))

    # 5. Active Blockers
    story.append(
        p(
            "3. المعوقات والمشاريع بانتظار قطع غيار أو قرار"
            if is_rtl
            else "3. Active Blockers (Waiting Parts / Decision)",
            section_style,
        )
    )
    if not blockers:
        story.append(
            p("لا توجد معوقات نشطة." if is_rtl else "No active blockers.", body_style)
        )
    else:
        b_headers = (
            ["المشروع", "الحالة", "سبب التوقف"]
            if is_rtl
            else ["Project", "Status", "Blocker Reason"]
        )
        b_widths = [55 * mm, 32 * mm, usable_width - 87 * mm]
        if is_rtl:
            b_headers.reverse()
            b_widths.reverse()
        b_rows = [[p(h, th_style) for h in b_headers]]
        for b in blockers:
            row_cells = [
                p(f"[{b['code']}] {b['title']}", td_style),
                p(b["status_label"], td_style),
                p(b["blocker_reason"], td_style),
            ]
            if is_rtl:
                row_cells.reverse()
            b_rows.append(row_cells)
        b_table = Table(b_rows, colWidths=b_widths, repeatRows=1)
        b_table.setStyle(
            TableStyle(
                [
                    ("BACKGROUND", (0, 0), (-1, 0), NAVY_PRIMARY),
                    ("ROWBACKGROUNDS", (0, 1), (-1, -1), [ALERT_AMBER_BG, colors.white]),
                    ("GRID", (0, 0), (-1, -1), 0.5, BORDER_BLUE),
                    ("LEFTPADDING", (0, 0), (-1, -1), 6),
                    ("RIGHTPADDING", (0, 0), (-1, -1), 6),
                    ("TOPPADDING", (0, 0), (-1, -1), 5),
                    ("BOTTOMPADDING", (0, 0), (-1, -1), 5),
                ]
            )
        )
        story.append(b_table)

    story.append(Spacer(1, 6))

    # 6. Overdue Projects
    story.append(
        p(
            "4. المشاريع المتأخرة عن الموعد المستهدف"
            if is_rtl
            else "4. Overdue Projects",
            section_style,
        )
    )
    if not overdue:
        story.append(
            p("لا توجد مشاريع متأخرة." if is_rtl else "No overdue projects.", body_style)
        )
    else:
        o_headers = (
            ["المشروع", "الموقع", "الموعد المستهدف", "التأخير", "الإنجاز"]
            if is_rtl
            else ["Project", "Location", "Target Date", "Overdue", "Progress"]
        )
        o_widths = [64 * mm, 36 * mm, 28 * mm, 24 * mm, usable_width - 152 * mm]
        if is_rtl:
            o_headers.reverse()
            o_widths.reverse()
        o_rows = [[p(h, th_style) for h in o_headers]]
        for o in overdue:
            delay_label = f"{o['days_overdue']} يوم" if is_rtl else f"{o['days_overdue']}d"
            row_cells = [
                p(f"[{o['code']}] {o['title']}", td_style),
                p(o["location"], td_style),
                p(o["target_date"], td_style),
                p(delay_label, td_style),
                p(f"{o['progress_percent']}%", td_style),
            ]
            if is_rtl:
                row_cells.reverse()
            o_rows.append(row_cells)
        o_table = Table(o_rows, colWidths=o_widths, repeatRows=1)
        o_table.setStyle(
            TableStyle(
                [
                    ("BACKGROUND", (0, 0), (-1, 0), BLUE_ACCENT),
                    ("ROWBACKGROUNDS", (0, 1), (-1, -1), [ALERT_RED_BG, colors.white]),
                    ("GRID", (0, 0), (-1, -1), 0.5, BORDER_BLUE),
                    ("LEFTPADDING", (0, 0), (-1, -1), 6),
                    ("RIGHTPADDING", (0, 0), (-1, -1), 6),
                    ("TOPPADDING", (0, 0), (-1, -1), 5),
                    ("BOTTOMPADDING", (0, 0), (-1, -1), 5),
                ]
            )
        )
        story.append(o_table)

    doc.build(story)
    return buffer.getvalue()
