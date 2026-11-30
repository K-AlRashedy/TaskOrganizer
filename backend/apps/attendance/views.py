import calendar
import datetime

from django.db import transaction
from django.utils import timezone
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework import permissions, status
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.accounts.models import User
from apps.accounts.permissions import AttendancePermission, IsAdminOrEngineer
from apps.accounts.serializers import UserBriefSerializer
from apps.notifications.models import SystemNotification
from apps.notifications.service import emit_notification
from apps.projects.models import Project, ProjectUpdate

from .models import DailyAttendance
from .serializers import BulkAttendanceUpsertSerializer, DailyAttendanceSerializer


def _parse_date_param(raw_date: str | None) -> datetime.date:
    if not raw_date:
        return timezone.localdate()
    try:
        return datetime.date.fromisoformat(raw_date)
    except ValueError as exc:
        raise ValidationError({"date": "Use YYYY-MM-DD date format."}) from exc


def _build_daily_roster_payload(target_date: datetime.date, user: User) -> dict:
    # All authenticated users (including technicians) can view the full day's attendance roster
    members = User.objects.filter(
        is_active=True,
        is_active_field_member=True,
    ).order_by("first_name", "last_name", "username")

    saved_map = {
        rec.technician_id: rec
        for rec in DailyAttendance.objects.filter(
            date=target_date,
            technician__in=members,
        )
        .select_related("technician", "assigned_project", "recorded_by")
        .prefetch_related("assigned_projects")
    }

    counts = {choice: 0 for choice, _ in DailyAttendance.Status.choices}
    rows = []

    for member in members:
        rec = saved_map.get(member.pk)
        if rec is not None:
            if rec.status in counts:
                counts[rec.status] += 1
            proj_list = list(rec.assigned_projects.all())
            if not proj_list and rec.assigned_project is not None:
                proj_list = [rec.assigned_project]
            first_proj = proj_list[0] if proj_list else None
            rows.append(
                {
                    "id": rec.pk,
                    "client_uuid": str(rec.client_uuid) if rec.client_uuid else None,
                    "date": target_date.isoformat(),
                    "technician": member.pk,
                    "technician_detail": UserBriefSerializer(member).data,
                    "status": rec.status,
                    "check_in_time": rec.check_in_time.strftime("%H:%M:%S")
                    if rec.check_in_time
                    else None,
                    "assigned_project": first_proj.pk if first_proj else None,
                    "assigned_project_code": first_proj.code if first_proj else None,
                    "assigned_project_title": first_proj.title if first_proj else None,
                    "assigned_projects": [p.pk for p in proj_list],
                    "assigned_projects_detail": [
                        {"id": p.pk, "code": p.code, "title": p.title} for p in proj_list
                    ],
                    "assigned_task_note": rec.assigned_task_note,
                    "notes": rec.notes,
                    "recorded_by": rec.recorded_by_id,
                    "recorded_by_detail": UserBriefSerializer(rec.recorded_by).data
                    if rec.recorded_by
                    else None,
                    "is_recorded": True,
                }
            )
        else:
            rows.append(
                {
                    "id": None,
                    "client_uuid": None,
                    "date": target_date.isoformat(),
                    "technician": member.pk,
                    "technician_detail": UserBriefSerializer(member).data,
                    "status": DailyAttendance.Status.PRESENT,
                    "check_in_time": None,
                    "assigned_project": None,
                    "assigned_project_code": None,
                    "assigned_project_title": None,
                    "assigned_projects": [],
                    "assigned_projects_detail": [],
                    "assigned_task_note": "",
                    "notes": "",
                    "recorded_by": None,
                    "recorded_by_detail": None,
                    "is_recorded": False,
                }
            )

    return {
        "date": target_date.isoformat(),
        "total_members": len(rows),
        "recorded_count": len(saved_map),
        "summary": {
            "present": counts.get("PRESENT", 0),
            "late": 0,
            "absent": counts.get("ABSENT", 0),
            "leave": counts.get("LEAVE", 0),
            "errand": 0,
            "day_off": 0,
            "on_duty": counts.get("PRESENT", 0),
        },
        "records": rows,
    }


class DailyAttendanceView(APIView):
    """
    GET /api/v1/attendance/daily/?date=YYYY-MM-DD
    Returns all active field members pre-merged with saved attendance for the date.
    Technicians only see their own row.
    """

    permission_classes = [AttendancePermission]

    @extend_schema(responses=OpenApiTypes.OBJECT)
    def get(self, request):
        target_date = _parse_date_param(request.query_params.get("date"))
        return Response(
            _build_daily_roster_payload(target_date, request.user),
            status=status.HTTP_200_OK,
        )


class AttendanceHistoryView(APIView):
    """
    GET /api/v1/attendance/history/?date_from=YYYY-MM-DD&date_to=YYYY-MM-DD&technician=ID
    Technicians automatically see only their own history.
    """

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(responses=DailyAttendanceSerializer(many=True))
    def get(self, request):
        qs = DailyAttendance.objects.select_related(
            "technician", "assigned_project", "recorded_by"
        ).order_by("-date", "technician__first_name")

        if request.user.is_technician_role:
            qs = qs.filter(technician=request.user)
        elif tech_id := request.query_params.get("technician"):
            qs = qs.filter(technician_id=tech_id)

        if date_from := request.query_params.get("date_from"):
            qs = qs.filter(date__gte=_parse_date_param(date_from))
        if date_to := request.query_params.get("date_to"):
            qs = qs.filter(date__lte=_parse_date_param(date_to))

        serializer = DailyAttendanceSerializer(qs[:100], many=True)
        return Response(serializer.data, status=status.HTTP_200_OK)


class AttendanceBulkUpsertView(APIView):
    """
    POST /api/v1/attendance/bulk-upsert/
    Atomic save/update for the full team daily roster. Idempotent via client_uuid + (date, technician).
    """

    permission_classes = [IsAdminOrEngineer]

    @extend_schema(request=BulkAttendanceUpsertSerializer, responses=OpenApiTypes.OBJECT)
    def post(self, request):
        serializer = BulkAttendanceUpsertSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        target_date = serializer.validated_data["date"]
        items = serializer.validated_data["records"]

        saved_records: list[DailyAttendance] = []
        with transaction.atomic():
            for item in items:
                tech = item["technician"]
                c_uuid = item.get("client_uuid")

                existing = DailyAttendance.objects.filter(
                    date=target_date,
                    technician=tech,
                ).first()

                # If client_uuid belongs to an existing record for another date/tech, preserve idempotency
                uuid_owner = (
                    DailyAttendance.objects.filter(client_uuid=c_uuid).first()
                    if c_uuid
                    else None
                )

                proj_objs = list(item.get("assigned_projects") or [])
                single_proj = item.get("assigned_project")
                if not proj_objs and single_proj is not None:
                    proj_objs = [single_proj]
                first_proj = proj_objs[0] if proj_objs else None

                absentish = item["status"] in {
                    DailyAttendance.Status.ABSENT,
                    DailyAttendance.Status.LEAVE,
                }
                if absentish:
                    proj_objs = []
                    first_proj = None

                defaults = {
                    "status": item["status"],
                    "check_in_time": None if absentish else item.get("check_in_time"),
                    "assigned_project": first_proj,
                    "assigned_task_note": "" if absentish else item.get("assigned_task_note", ""),
                    "notes": item.get("notes", ""),
                    "recorded_by": request.user,
                }

                if existing is not None:
                    for field, val in defaults.items():
                        setattr(existing, field, val)
                    if c_uuid and (uuid_owner is None or uuid_owner.pk == existing.pk):
                        existing.client_uuid = c_uuid
                    existing.save()
                    existing.assigned_projects.set(proj_objs)
                    saved_records.append(existing)
                elif uuid_owner is not None:
                    # Already synced by this client_uuid
                    saved_records.append(uuid_owner)
                else:
                    rec = DailyAttendance.objects.create(
                        date=target_date,
                        technician=tech,
                        client_uuid=c_uuid,
                        **defaults,
                    )
                    rec.assigned_projects.set(proj_objs)
                    saved_records.append(rec)

        payload = _build_daily_roster_payload(target_date, request.user)
        return Response(
            payload,
            status=status.HTTP_200_OK,
        )


class AttendanceMonthlyReportView(APIView):
    """
    GET /api/v1/attendance/monthly-report/?year=YYYY&month=MM
    Per-technician monthly totals: present, absent, late, leave, errand, day_off,
    distinct projects worked, and updates logged.
    """

    permission_classes = [AttendancePermission]

    @extend_schema(responses=OpenApiTypes.OBJECT)
    def get(self, request):
        today = timezone.localdate()
        try:
            year = int(request.query_params.get("year", today.year))
            month = int(request.query_params.get("month", today.month))
            if not (1 <= month <= 12) or not (2000 <= year <= 2100):
                raise ValueError
        except ValueError as exc:
            raise ValidationError({"detail": "Provide valid integer year and month (1-12)."}) from exc

        _, days_in_month = calendar.monthrange(year, month)
        start_date = datetime.date(year, month, 1)
        end_date = datetime.date(year, month, days_in_month)

        if request.user.is_technician_role:
            members = list(User.objects.filter(pk=request.user.pk))
        else:
            active_field_ids = set(
                User.objects.filter(is_active=True, is_active_field_member=True).values_list(
                    "id", flat=True
                )
            )
            recorded_ids = set(
                DailyAttendance.objects.filter(
                    date__range=(start_date, end_date)
                ).values_list("technician_id", flat=True)
            )
            members = list(
                User.objects.filter(id__in=(active_field_ids | recorded_ids)).order_by(
                    "first_name", "last_name", "username"
                )
            )

        records = list(
            DailyAttendance.objects.filter(
                date__range=(start_date, end_date),
                technician__in=members,
            )
            .select_related("assigned_project")
            .prefetch_related("assigned_projects")
        )
        updates = list(
            ProjectUpdate.objects.filter(
                happened_at__date__range=(start_date, end_date),
                author__in=members,
            ).values("author_id", "project_id")
        )

        # Aggregate per technician
        by_tech: dict[int, dict] = {}
        for m in members:
            by_tech[m.pk] = {
                "technician": m.pk,
                "technician_detail": UserBriefSerializer(m).data,
                "present": 0,
                "absent": 0,
                "late": 0,
                "leave": 0,
                "errand": 0,
                "day_off": 0,
                "total_recorded_days": 0,
                "project_ids": set(),
                "updates_logged": 0,
            }

        status_key_map = {
            DailyAttendance.Status.PRESENT: "present",
            DailyAttendance.Status.ABSENT: "absent",
            DailyAttendance.Status.LEAVE: "leave",
        }

        for rec in records:
            entry = by_tech.get(rec.technician_id)
            if not entry:
                continue
            key = status_key_map.get(rec.status)
            if key:
                entry[key] += 1
            entry["total_recorded_days"] += 1
            if rec.assigned_project_id:
                entry["project_ids"].add(rec.assigned_project_id)
            for p in rec.assigned_projects.all():
                entry["project_ids"].add(p.pk)

        for upd in updates:
            entry = by_tech.get(upd["author_id"])
            if not entry:
                continue
            entry["updates_logged"] += 1
            if upd["project_id"]:
                entry["project_ids"].add(upd["project_id"])

        all_project_ids = set()
        for entry in by_tech.values():
            all_project_ids.update(entry["project_ids"])
        projects_map = {
            p.pk: {"id": p.pk, "code": p.code, "title": p.title}
            for p in Project.objects.filter(id__in=all_project_ids)
        }

        technicians_report = []
        for m in members:
            entry = by_tech[m.pk]
            pids = sorted(entry.pop("project_ids"))
            entry["distinct_projects_count"] = len(pids)
            entry["distinct_projects"] = [projects_map[pid] for pid in pids if pid in projects_map]
            technicians_report.append(entry)

        return Response(
            {
                "year": year,
                "month": month,
                "days_in_month": days_in_month,
                "technicians": technicians_report,
            },
            status=status.HTTP_200_OK,
        )
