import datetime
from collections import defaultdict

from django.conf import settings
from django.db.models import Q
from django.utils import timezone

from apps.accounts.models import User
from apps.attendance.models import DailyAttendance
from apps.projects.models import Project, ProjectUpdate

STATUS_LABELS_AR = {
    "PRESENT": "حاضر",
    "ABSENT": "غائب",
    "LEAVE": "إجازة",
    "ERRAND": "مأمورية",
    "LATE": "متأخر",
    "DAY_OFF": "راحة",
}

STATUS_LABELS_EN = {
    "PRESENT": "Present",
    "ABSENT": "Absent",
    "LEAVE": "Leave",
    "ERRAND": "Errand",
    "LATE": "Late",
    "DAY_OFF": "Day Off",
}

UPDATE_TYPE_AR = {
    "PROGRESS": "تقدم عمل",
    "ISSUE": "مشكلة / عطل",
    "PARTS_REQUEST": "طلب قطع غيار",
    "MILESTONE": "إنجاز رئيسي",
    "SAFETY": "سلامة مهنية",
    "HANDOVER": "تسليم",
}

UPDATE_TYPE_EN = {
    "PROGRESS": "Progress",
    "ISSUE": "Issue",
    "PARTS_REQUEST": "Parts Request",
    "MILESTONE": "Milestone",
    "SAFETY": "Safety",
    "HANDOVER": "Handover",
}

PROJECT_STATUS_AR = {
    "NEW": "جديد",
    "IN_PROGRESS": "قيد التنفيذ",
    "WAITING_PARTS": "بانتظار قطع غيار",
    "WAITING_DECISION": "بانتظار قرار",
    "COMPLETED": "مكتمل",
    "CANCELLED": "ملغي",
}

PROJECT_STATUS_EN = {
    "NEW": "New",
    "IN_PROGRESS": "In Progress",
    "WAITING_PARTS": "Waiting Parts",
    "WAITING_DECISION": "Waiting Decision",
    "COMPLETED": "Completed",
    "CANCELLED": "Cancelled",
}


def build_daily_summary(target_date: datetime.date, lang: str = "ar") -> dict:
    lang = "en" if str(lang).lower().startswith("en") else "ar"
    factory_name = getattr(settings, "FACTORY_NAME", "Industrial Projects & Maintenance")

    # 1. Attendance Roster for target_date
    members = list(
        User.objects.filter(is_active=True, is_active_field_member=True).order_by(
            "first_name", "last_name", "username"
        )
    )
    att_map = {
        rec.technician_id: rec
        for rec in DailyAttendance.objects.filter(
            date=target_date,
            technician__in=members,
        )
        .select_related("technician", "assigned_project")
        .prefetch_related("assigned_projects")
    }

    att_counts = {choice: 0 for choice, _ in DailyAttendance.Status.choices}
    attendance_rows = []
    for member in members:
        rec = att_map.get(member.pk)
        if rec:
            if rec.status in att_counts:
                att_counts[rec.status] += 1
            projs = list(rec.assigned_projects.all())
            if not projs and rec.assigned_project:
                projs = [rec.assigned_project]
            projs_label = " ، ".join(f"[{p.code}] {p.title}" for p in projs) if projs else ""
            attendance_rows.append(
                {
                    "technician_id": member.pk,
                    "technician_name": member.display_name,
                    "job_title": member.job_title,
                    "status": rec.status,
                    "status_label": (
                        STATUS_LABELS_AR.get(rec.status, rec.status)
                        if lang == "ar"
                        else STATUS_LABELS_EN.get(rec.status, rec.status)
                    ),
                    "check_in_time": rec.check_in_time.strftime("%H:%M")
                    if rec.check_in_time
                    else "",
                    "assigned_project_code": projs[0].code if projs else "",
                    "assigned_project_title": projs[0].title if projs else "",
                    "assigned_projects_label": projs_label,
                    "assigned_task_note": rec.assigned_task_note,
                    "is_recorded": True,
                }
            )
        else:
            attendance_rows.append(
                {
                    "technician_id": member.pk,
                    "technician_name": member.display_name,
                    "job_title": member.job_title,
                    "status": "UNRECORDED",
                    "status_label": "غير مسجل" if lang == "ar" else "Not Recorded",
                    "check_in_time": "",
                    "assigned_project_code": "",
                    "assigned_project_title": "",
                    "assigned_task_note": "",
                    "is_recorded": False,
                }
            )

    attendance_summary = {
        "total_members": len(members),
        "recorded_count": len(att_map),
        "on_duty": att_counts.get("PRESENT", 0),
        "present": att_counts.get("PRESENT", 0),
        "late": 0,
        "absent": att_counts.get("ABSENT", 0),
        "leave": att_counts.get("LEAVE", 0),
        "errand": 0,
        "day_off": 0,
        "records": attendance_rows,
    }

    # 2. Updates logged for target_date grouped by Project (using local date bounds)
    tz = timezone.get_current_timezone()
    start_dt = timezone.make_aware(
        datetime.datetime.combine(target_date, datetime.time.min), tz
    )
    end_dt = timezone.make_aware(
        datetime.datetime.combine(target_date, datetime.time.max), tz
    )

    day_updates = (
        ProjectUpdate.objects.filter(happened_at__range=(start_dt, end_dt))
        .select_related("project", "task", "author")
        .prefetch_related("photos")
        .order_by("project__code", "happened_at")
    )

    grouped: dict[int, dict] = {}
    for upd in day_updates:
        p = upd.project
        if p.pk not in grouped:
            grouped[p.pk] = {
                "project_id": p.pk,
                "project_code": p.code,
                "project_title": p.title,
                "location": p.location,
                "status": p.status,
                "status_label": (
                    PROJECT_STATUS_AR[p.status]
                    if lang == "ar"
                    else PROJECT_STATUS_EN[p.status]
                ),
                "progress_percent": p.progress_percent,
                "updates": [],
            }
        local_time = timezone.localtime(upd.happened_at).strftime("%H:%M")
        grouped[p.pk]["updates"].append(
            {
                "id": upd.pk,
                "time": local_time,
                "author": upd.author.display_name,
                "update_type": upd.update_type,
                "update_type_label": (
                    UPDATE_TYPE_AR[upd.update_type]
                    if lang == "ar"
                    else UPDATE_TYPE_EN[upd.update_type]
                ),
                "description": upd.description,
                "location_note": upd.location_note,
                "photos_count": upd.photos.count(),
            }
        )
    updates_by_project = list(grouped.values())

    # 3. Active Blockers (WAITING_PARTS or WAITING_DECISION)
    blockers_qs = Project.objects.filter(
        status__in=[Project.Status.WAITING_PARTS, Project.Status.WAITING_DECISION]
    ).order_by("priority", "target_date")
    active_blockers = [
        {
            "id": p.pk,
            "code": p.code,
            "title": p.title,
            "location": p.location,
            "status": p.status,
            "status_label": (
                PROJECT_STATUS_AR[p.status] if lang == "ar" else PROJECT_STATUS_EN[p.status]
            ),
            "progress_percent": p.progress_percent,
            "blocker_reason": p.blocker_reason or ("غير محدد" if lang == "ar" else "No reason specified"),
        }
        for p in blockers_qs
    ]

    # 4. Overdue Projects
    overdue_qs = (
        Project.objects.filter(target_date__lt=target_date)
        .exclude(status__in=[Project.Status.COMPLETED, Project.Status.CANCELLED])
        .order_by("target_date")
    )
    overdue_projects = [
        {
            "id": p.pk,
            "code": p.code,
            "title": p.title,
            "location": p.location,
            "target_date": p.target_date.isoformat() if p.target_date else "",
            "days_overdue": (target_date - p.target_date).days if p.target_date else 0,
            "progress_percent": p.progress_percent,
            "status": p.status,
            "status_label": (
                PROJECT_STATUS_AR[p.status] if lang == "ar" else PROJECT_STATUS_EN[p.status]
            ),
        }
        for p in overdue_qs
    ]

    data = {
        "date": target_date.isoformat(),
        "lang": lang,
        "factory_name": factory_name,
        "attendance": attendance_summary,
        "updates_by_project": updates_by_project,
        "active_blockers": active_blockers,
        "overdue_projects": overdue_projects,
    }
    data["formatted_text"] = format_daily_summary_text(data)
    return data


def format_daily_summary_text(data: dict) -> str:
    lang = data["lang"]
    date_str = data["date"]
    factory_name = data["factory_name"]
    att = data["attendance"]
    updates_by_project = data["updates_by_project"]
    blockers = data["active_blockers"]
    overdue = data["overdue_projects"]

    lines: list[str] = []

    if lang == "ar":
        lines.append(f"🏭 *التقرير اليومي للمشاريع والصيانة*")
        lines.append(f"📍 {factory_name} | 📅 {date_str}")
        lines.append("━━━━━━━━━━━━━━━━━━━━")
        lines.append(
            f"👷 *الحضور وتوزيع الفريق ({att['on_duty']}/{att['total_members']} على رأس العمل)*"
        )
        if att["records"]:
            for row in att["records"]:
                proj_part = (
                    f" ← [{row['assigned_project_code']}] {row['assigned_project_title']}"
                    if row["assigned_project_code"]
                    else ""
                )
                note_part = f" ({row['assigned_task_note']})" if row["assigned_task_note"] else ""
                time_part = f" [{row['check_in_time']}]" if row["check_in_time"] else ""
                lines.append(
                    f"• {row['technician_name']}: *{row['status_label']}*{time_part}{proj_part}{note_part}"
                )
        else:
            lines.append("• لا يوجد أعضاء ميدانيون مسجلون.")

        lines.append("")
        lines.append(f"🔧 *تحديثات اليوم حسب المشروع ({len(updates_by_project)})*")
        if updates_by_project:
            for grp in updates_by_project:
                lines.append(
                    f"\n*[{grp['project_code']}] {grp['project_title']}* ({grp['progress_percent']}% — {grp['location']})"
                )
                for u in grp["updates"]:
                    photo_tag = f" 📷{u['photos_count']}" if u["photos_count"] else ""
                    lines.append(
                        f"  - [{u['time']}] ({u['update_type_label']}) {u['author']}: {u['description']}{photo_tag}"
                    )
        else:
            lines.append("• لم يتم تسجيل تحديثات ميدانية لهذا اليوم.")

        lines.append("")
        lines.append(f"🚧 *المشاريع المتوقفة / بانتظار قطع غيار أو قرار ({len(blockers)})*")
        if blockers:
            for b in blockers:
                lines.append(
                    f"• *[{b['code']}] {b['title']}* ({b['status_label']}): {b['blocker_reason']}"
                )
        else:
            lines.append("• لا توجد معوقات نشطة.")

        lines.append("")
        lines.append(f"⏰ *المشاريع المتأخرة عن الموعد ({len(overdue)})*")
        if overdue:
            for o in overdue:
                lines.append(
                    f"• *[{o['code']}] {o['title']}* — الموعد: {o['target_date']} (تأخير {o['days_overdue']} يوم، الإنجاز {o['progress_percent']}%)"
                )
        else:
            lines.append("• لا توجد مشاريع متأخرة.")
    else:
        lines.append(f"🏭 *Daily Projects & Maintenance Summary*")
        lines.append(f"📍 {factory_name} | 📅 {date_str}")
        lines.append("━━━━━━━━━━━━━━━━━━━━")
        lines.append(
            f"👷 *Team Attendance & Roster ({att['on_duty']}/{att['total_members']} On Duty)*"
        )
        if att["records"]:
            for row in att["records"]:
                proj_part = (
                    f" -> [{row['assigned_project_code']}] {row['assigned_project_title']}"
                    if row["assigned_project_code"]
                    else ""
                )
                note_part = f" ({row['assigned_task_note']})" if row["assigned_task_note"] else ""
                time_part = f" [{row['check_in_time']}]" if row["check_in_time"] else ""
                lines.append(
                    f"• {row['technician_name']}: *{row['status_label']}*{time_part}{proj_part}{note_part}"
                )
        else:
            lines.append("• No active field members configured.")

        lines.append("")
        lines.append(f"🔧 *Today's Updates by Project ({len(updates_by_project)})*")
        if updates_by_project:
            for grp in updates_by_project:
                lines.append(
                    f"\n*[{grp['project_code']}] {grp['project_title']}* ({grp['progress_percent']}% — {grp['location']})"
                )
                for u in grp["updates"]:
                    photo_tag = f" 📷{u['photos_count']}" if u["photos_count"] else ""
                    lines.append(
                        f"  - [{u['time']}] ({u['update_type_label']}) {u['author']}: {u['description']}{photo_tag}"
                    )
        else:
            lines.append("• No site updates logged for this date.")

        lines.append("")
        lines.append(f"🚧 *Active Blockers / Waiting Parts or Decision ({len(blockers)})*")
        if blockers:
            for b in blockers:
                lines.append(
                    f"• *[{b['code']}] {b['title']}* ({b['status_label']}): {b['blocker_reason']}"
                )
        else:
            lines.append("• No active blockers.")

        lines.append("")
        lines.append(f"⏰ *Overdue Projects ({len(overdue)})*")
        if overdue:
            for o in overdue:
                lines.append(
                    f"• *[{o['code']}] {o['title']}* — Target: {o['target_date']} ({o['days_overdue']}d overdue, {o['progress_percent']}%)"
                )
        else:
            lines.append("• No overdue projects.")

    return "\n".join(lines)
