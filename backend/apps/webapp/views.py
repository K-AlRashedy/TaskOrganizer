import calendar
import datetime
import json
import re
import uuid

from django.contrib import messages
from django.contrib.auth import authenticate, login, logout
from django.contrib.auth.decorators import login_required
from django.db import transaction
from django.db.models import Count, Q
from django.http import HttpResponse, HttpResponseForbidden
from django.shortcuts import get_object_or_404, redirect, render
from django.utils import timezone
from django.views.decorators.http import require_http_methods, require_POST

from apps.accounts.models import User
from apps.attendance.models import DailyAttendance
from apps.notifications.telegram import (
    notify_comment_created,
    notify_project_update,
    send_telegram_message_sync,
)
from apps.projects.models import (
    Project,
    ProjectUpdate,
    Task,
    UpdateComment,
    UpdatePhoto,
    recalculate_project_progress,
)
from apps.projects.views import _visible_projects_for_user
from apps.reports.pdf_generator import generate_daily_summary_pdf
from apps.reports.services import build_daily_summary
from django.conf import settings

from .i18n import UI_STRINGS, get_ui_lang


def _hx_toast_response(
    response: HttpResponse,
    message: str,
    level: str = "success",
    extra_events: dict | None = None,
) -> HttpResponse:
    payload = {"showToast": {"message": message, "level": level}}
    if extra_events:
        payload.update(extra_events)
    response["HX-Trigger"] = json.dumps(payload)
    return response


def root_entry_view(request):
    """
    Smart Root Entry Routing (/):
    - Authenticated -> 302 to /dashboard/
    - Unauthenticated -> 302 to /login/
    """
    if request.user.is_authenticated:
        return redirect("web-dashboard")
    return redirect("web-login")


@require_http_methods(["GET", "POST"])
def web_login_view(request):
    if request.user.is_authenticated:
        return redirect("web-dashboard")

    lang = get_ui_lang(request)
    t = UI_STRINGS[lang]
    login_error = False
    username_val = ""

    if request.method == "POST":
        username_val = (request.POST.get("username") or "").strip()
        password_val = request.POST.get("password") or ""
        user = authenticate(request, username=username_val, password=password_val)
        if user is not None and user.is_active:
            login(request, user)
            pref_lang = getattr(user, "preferred_language", lang) or lang
            request.session["ui_lang"] = pref_lang
            t_user = UI_STRINGS["en" if pref_lang == "en" else "ar"]
            messages.success(
                request,
                t_user["welcome_back_toast"].format(name=user.display_name),
            )
            next_url = request.POST.get("next") or request.GET.get("next") or ""
            if next_url.startswith("/") and not next_url.startswith("//"):
                return redirect(next_url)
            return redirect("web-dashboard")
        login_error = True

    return render(
        request,
        "webapp/login.html",
        {
            "login_error": login_error,
            "username_val": username_val,
            "next_url": request.GET.get("next", ""),
            "t": t,
        },
    )


@require_http_methods(["GET", "POST"])
def web_logout_view(request):
    lang = get_ui_lang(request)
    logout(request)
    request.session["ui_lang"] = lang
    messages.info(request, UI_STRINGS[lang]["logged_out_toast"])
    return redirect("web-login")


@require_POST
def set_language_view(request):
    target = (request.POST.get("lang") or "ar").strip().lower()
    lang = "en" if target.startswith("en") else "ar"
    request.session["ui_lang"] = lang
    if request.user.is_authenticated and request.user.preferred_language != lang:
        request.user.preferred_language = lang
        request.user.save(update_fields=["preferred_language"])

    next_url = request.POST.get("next") or request.META.get("HTTP_REFERER") or "/"
    if not next_url.startswith("/") and "://" in next_url:
        # Strip scheme/host safely to prevent open redirects
        from urllib.parse import urlparse

        parsed = urlparse(next_url)
        next_url = parsed.path + (f"?{parsed.query}" if parsed.query else "")
    resp = redirect(next_url or "/")
    resp.set_cookie("ui_lang", lang, max_age=365 * 86400, samesite="Lax")
    return resp


@login_required
def dashboard_view(request):
    today = timezone.localdate()
    lang = get_ui_lang(request)
    t = UI_STRINGS[lang]
    projects_qs = _visible_projects_for_user(request.user)

    open_statuses = [
        Project.Status.NEW,
        Project.Status.IN_PROGRESS,
        Project.Status.WAITING_PARTS,
        Project.Status.WAITING_DECISION,
    ]
    active_count = projects_qs.filter(status__in=open_statuses).count()
    blocked_count = projects_qs.filter(
        status__in=[Project.Status.WAITING_PARTS, Project.Status.WAITING_DECISION]
    ).count()
    overdue_count = (
        projects_qs.filter(target_date__lt=today)
        .exclude(status__in=[Project.Status.COMPLETED, Project.Status.CANCELLED])
        .count()
    )

    field_members = User.objects.filter(is_active=True, is_active_field_member=True)
    total_field = field_members.count()
    on_duty = DailyAttendance.objects.filter(
        date=today,
        technician__in=field_members,
        status__in=[
            DailyAttendance.Status.PRESENT,
            DailyAttendance.Status.LATE,
            DailyAttendance.Status.ERRAND,
        ],
    ).count()
    presence_pct = round((on_duty / total_field) * 100) if total_field > 0 else 0

    priority_projects = list(
        projects_qs.filter(status__in=open_statuses)
        .prefetch_related("assigned_members")
        .order_by("-updated_at")[:8]
    )

    recent_updates = list(
        ProjectUpdate.objects.filter(project__in=projects_qs)
        .select_related("project", "task", "author")
        .prefetch_related("photos")
        .order_by("-happened_at", "-created_at")[:10]
    )

    greeting_text = t["greeting"].format(name=request.user.display_name)

    return render(
        request,
        "webapp/dashboard.html",
        {
            "active_nav": "dashboard",
            "greeting_text": greeting_text,
            "today": today,
            "active_count": active_count,
            "blocked_count": blocked_count,
            "overdue_count": overdue_count,
            "on_duty": on_duty,
            "total_field": total_field,
            "presence_pct": presence_pct,
            "priority_projects": priority_projects,
            "recent_updates": recent_updates,
        },
    )


@login_required
@require_http_methods(["GET", "POST"])
def projects_hub_view(request):
    lang = get_ui_lang(request)
    t = UI_STRINGS[lang]
    today = timezone.localdate()

    if request.method == "POST":
        if not (request.user.is_admin_role or request.user.is_engineer_role):
            return HttpResponseForbidden("Insufficient permissions.")
        title = (request.POST.get("title") or "").strip()
        location = (request.POST.get("location") or "").strip()
        if title and location:
            start_raw = (request.POST.get("start_date") or "").strip()
            target_raw = (request.POST.get("target_date") or "").strip()
            lead_id = request.POST.get("lead_engineer") or None
            member_ids = request.POST.getlist("assigned_members")

            proj = Project.objects.create(
                title=title,
                location=location,
                description=(request.POST.get("description") or "").strip(),
                category=request.POST.get("category") or Project.Category.PROJECT,
                priority=request.POST.get("priority") or Project.Priority.MEDIUM,
                status=request.POST.get("status") or Project.Status.IN_PROGRESS,
                blocker_reason=(request.POST.get("blocker_reason") or "").strip(),
                start_date=datetime.date.fromisoformat(start_raw) if start_raw else today,
                target_date=datetime.date.fromisoformat(target_raw) if target_raw else None,
                lead_engineer_id=int(lead_id) if lead_id else request.user.pk,
                created_by=request.user,
            )
            if member_ids:
                proj.assigned_members.set(User.objects.filter(id__in=member_ids))
            messages.success(
                request,
                t["toast_project_created"].format(code=proj.code),
            )
            return redirect("web-project-detail", project_id=proj.pk)

    qs = _visible_projects_for_user(request.user)
    q = (request.GET.get("q") or "").strip()
    status_filter = (request.GET.get("filter") or "all").strip().lower()
    view_mode = (request.GET.get("view") or "grid").strip().lower()
    if view_mode not in {"grid", "table"}:
        view_mode = "grid"

    if q:
        qs = qs.filter(
            Q(code__icontains=q)
            | Q(title__icontains=q)
            | Q(location__icontains=q)
            | Q(description__icontains=q)
        )

    if status_filter == "in_progress":
        qs = qs.filter(status__in=[Project.Status.NEW, Project.Status.IN_PROGRESS])
    elif status_filter == "waiting":
        qs = qs.filter(
            status__in=[Project.Status.WAITING_PARTS, Project.Status.WAITING_DECISION]
        )
    elif status_filter == "overdue":
        qs = qs.filter(target_date__lt=today).exclude(
            status__in=[Project.Status.COMPLETED, Project.Status.CANCELLED]
        )
    elif status_filter == "completed":
        qs = qs.filter(status=Project.Status.COMPLETED)

    projects = list(qs.order_by("-updated_at")[:150])
    engineers = list(
        User.objects.filter(
            is_active=True, role__in=[User.Role.ADMIN, User.Role.ENGINEER]
        ).order_by("first_name", "username")
    )
    team_users = list(
        User.objects.filter(is_active=True).order_by("role", "first_name", "username")
    )

    ctx = {
        "active_nav": "projects",
        "projects": projects,
        "q": q,
        "status_filter": status_filter,
        "view_mode": view_mode,
        "engineers": engineers,
        "team_users": team_users,
        "categories": Project.Category.choices,
        "priorities": Project.Priority.choices,
        "statuses": Project.Status.choices,
    }
    if request.headers.get("HX-Request") == "true":
        return render(request, "webapp/partials/projects_list_content.html", ctx)
    return render(request, "webapp/projects.html", ctx)


def _group_project_tasks(project: Project, user: User) -> list[dict]:
    tasks = list(
        project.tasks.prefetch_related("assigned_to").order_by("order", "id")
    )
    assigned_map: dict[int, set[int]] = {
        t.pk: {u.pk for u in t.assigned_to.all()} for t in tasks
    }
    is_mgr_or_eng = bool(user.is_admin_role or user.is_engineer_role)

    stage_groups = []
    for stage_code, _ in Task.Stage.choices:
        stage_tasks = [t for t in tasks if t.stage == stage_code]
        for t in stage_tasks:
            t.can_user_toggle = is_mgr_or_eng or (
                user.is_technician_role and user.pk in assigned_map[t.pk]
            )
        if stage_tasks:
            done_c = sum(1 for t in stage_tasks if t.status == Task.Status.DONE)
            stage_groups.append(
                {
                    "stage": stage_code,
                    "tasks": stage_tasks,
                    "done_count": done_c,
                    "total_count": len(stage_tasks),
                }
            )
    return stage_groups


@login_required
def project_detail_view(request, project_id: int):
    project = get_object_or_404(
        _visible_projects_for_user(request.user),
        pk=project_id,
    )
    stage_groups = _group_project_tasks(project, request.user)
    updates = list(
        project.updates.select_related("author", "task")
        .prefetch_related("photos", "comments__author", "comments__mentioned_users")
        .order_by("-happened_at", "-created_at")[:100]
    )
    engineers = list(
        User.objects.filter(
            is_active=True, role__in=[User.Role.ADMIN, User.Role.ENGINEER]
        ).order_by("first_name", "username")
    )
    team_users = list(
        User.objects.filter(is_active=True).order_by("role", "first_name", "username")
    )
    active_tab = request.GET.get("tab", "tasks")
    if active_tab not in {"tasks", "timeline", "overview"}:
        active_tab = "tasks"

    return render(
        request,
        "webapp/project_detail.html",
        {
            "active_nav": "projects",
            "project": project,
            "stage_groups": stage_groups,
            "all_tasks": list(project.tasks.order_by("order", "id")),
            "updates": updates,
            "active_tab": active_tab,
            "engineers": engineers,
            "team_users": team_users,
            "statuses": Project.Status.choices,
            "priorities": Project.Priority.choices,
            "categories": Project.Category.choices,
            "stages": Task.Stage.choices,
            "update_types": ProjectUpdate.UpdateType.choices,
            "photo_tags": UpdatePhoto.PhotoTag.choices,
        },
    )


@login_required
@require_POST
def project_edit_view(request, project_id: int):
    if not (request.user.is_admin_role or request.user.is_engineer_role):
        return HttpResponseForbidden("Insufficient permissions.")
    project = get_object_or_404(Project, pk=project_id)
    lang = get_ui_lang(request)
    t = UI_STRINGS[lang]

    # Inline quick status / blocker update via HTMX
    if request.POST.get("inline_status") == "1":
        new_status = request.POST.get("status") or project.status
        project.status = new_status
        if "blocker_reason" in request.POST:
            project.blocker_reason = (request.POST.get("blocker_reason") or "").strip()
        project.save()
        project = _visible_projects_for_user(request.user).get(pk=project.pk)
        resp = render(
            request,
            "webapp/partials/project_header_card.html",
            {
                "project": project,
                "statuses": Project.Status.choices,
            },
        )
        return _hx_toast_response(
            resp,
            t["toast_project_updated"].format(code=project.code),
        )

    # Full edit drawer submission
    project.title = (request.POST.get("title") or project.title).strip()
    project.location = (request.POST.get("location") or project.location).strip()
    project.description = (request.POST.get("description") or "").strip()
    project.category = request.POST.get("category") or project.category
    project.priority = request.POST.get("priority") or project.priority
    project.status = request.POST.get("status") or project.status
    project.blocker_reason = (request.POST.get("blocker_reason") or "").strip()

    start_raw = (request.POST.get("start_date") or "").strip()
    target_raw = (request.POST.get("target_date") or "").strip()
    project.start_date = (
        datetime.date.fromisoformat(start_raw) if start_raw else None
    )
    project.target_date = (
        datetime.date.fromisoformat(target_raw) if target_raw else None
    )

    was_manual = project.manual_progress
    project.manual_progress = request.POST.get("manual_progress") == "on"
    if project.manual_progress and request.POST.get("progress_percent"):
        project.progress_percent = max(
            0, min(100, int(request.POST["progress_percent"]))
        )

    lead_id = request.POST.get("lead_engineer") or None
    project.lead_engineer_id = int(lead_id) if lead_id else None
    project.save()

    member_ids = request.POST.getlist("assigned_members")
    project.assigned_members.set(User.objects.filter(id__in=member_ids))

    if was_manual and not project.manual_progress:
        recalculate_project_progress(project.pk)

    messages.success(request, t["toast_project_updated"].format(code=project.code))
    return redirect(f"/projects/{project.pk}/?tab=overview")


@login_required
@require_POST
def task_create_view(request, project_id: int):
    if not (request.user.is_admin_role or request.user.is_engineer_role):
        return HttpResponseForbidden("Insufficient permissions.")
    project = get_object_or_404(Project, pk=project_id)
    lang = get_ui_lang(request)
    t = UI_STRINGS[lang]

    title = (request.POST.get("title") or "").strip()
    if title:
        stage = request.POST.get("stage") or Task.Stage.INSTALLATION
        weight = max(1, min(100, int(request.POST.get("weight") or 1)))
        due_raw = (request.POST.get("due_date") or "").strip()
        assignee_ids = request.POST.getlist("assigned_to")
        next_order = project.tasks.count() + 1

        with transaction.atomic():
            task = Task.objects.create(
                client_uuid=uuid.uuid4(),
                project=project,
                title=title,
                stage=stage,
                weight=weight,
                order=next_order,
                due_date=datetime.date.fromisoformat(due_raw) if due_raw else None,
            )
            if assignee_ids:
                task.assigned_to.set(User.objects.filter(id__in=assignee_ids))

    project = _visible_projects_for_user(request.user).get(pk=project.pk)
    stage_groups = _group_project_tasks(project, request.user)
    if request.headers.get("HX-Request") == "true":
        resp = render(
            request,
            "webapp/partials/project_tasks_panel.html",
            {
                "project": project,
                "stage_groups": stage_groups,
                "oob_progress": True,
            },
        )
        return _hx_toast_response(resp, t["toast_task_created"])
    messages.success(request, t["toast_task_created"])
    return redirect(f"/projects/{project.pk}/?tab=tasks")


@login_required
@require_POST
def task_toggle_view(request, task_id: int):
    task = get_object_or_404(
        Task.objects.select_related("project").prefetch_related("assigned_to"),
        pk=task_id,
    )
    user = request.user
    can_toggle = user.is_admin_role or user.is_engineer_role or (
        user.is_technician_role and task.assigned_to.filter(pk=user.pk).exists()
    )
    if not can_toggle:
        return HttpResponseForbidden("Insufficient permissions.")

    lang = get_ui_lang(request)
    t = UI_STRINGS[lang]

    requested_status = request.POST.get("status")
    if requested_status in dict(Task.Status.choices):
        task.status = requested_status
    else:
        task.status = (
            Task.Status.TODO if task.status == Task.Status.DONE else Task.Status.DONE
        )
    task.save()

    project = _visible_projects_for_user(user).get(pk=task.project_id)
    stage_groups = _group_project_tasks(project, user)
    resp = render(
        request,
        "webapp/partials/project_tasks_panel.html",
        {
            "project": project,
            "stage_groups": stage_groups,
            "oob_progress": True,
        },
    )
    return _hx_toast_response(resp, t["toast_task_updated"])


@login_required
def project_tasks_options_view(request):
    project_id = request.GET.get("project")
    lang = get_ui_lang(request)
    general_label = UI_STRINGS[lang]["update_general"]
    options = [f'<option value="">{general_label}</option>']
    if project_id and str(project_id).isdigit():
        tasks = Task.objects.filter(
            project_id=int(project_id),
            project__in=_visible_projects_for_user(request.user),
        ).order_by("order", "id")
        for task in tasks:
            from django.utils.html import escape

            options.append(f'<option value="{task.pk}">{escape(task.title)}</option>')
    return HttpResponse("".join(options))


@login_required
@require_POST
def update_create_view(request):
    user = request.user
    if not (user.is_admin_role or user.is_engineer_role or user.is_technician_role):
        return HttpResponseForbidden("Insufficient permissions.")

    lang = get_ui_lang(request)
    t = UI_STRINGS[lang]

    project_id = request.POST.get("project")
    project = get_object_or_404(_visible_projects_for_user(user), pk=project_id)
    task_id = request.POST.get("task") or None
    if task_id and str(task_id).isdigit():
        task_obj = Task.objects.filter(pk=int(task_id), project=project).first()
    else:
        task_obj = None

    description = (request.POST.get("description") or "").strip()
    if not description:
        return redirect(f"/projects/{project.pk}/?tab=timeline")

    update_type = request.POST.get("update_type") or ProjectUpdate.UpdateType.PROGRESS
    location_note = (request.POST.get("location_note") or "").strip()

    with transaction.atomic():
        upd = ProjectUpdate.objects.create(
            client_uuid=uuid.uuid4(),
            project=project,
            task=task_obj,
            author=user,
            update_type=update_type,
            description=description,
            location_note=location_note,
            happened_at=timezone.now(),
        )
        uploaded_files = request.FILES.getlist("photos")
        tags = request.POST.getlist("photo_tags")
        captions = request.POST.getlist("photo_captions")
        for idx, img_file in enumerate(uploaded_files):
            tag = tags[idx] if idx < len(tags) and tags[idx] else UpdatePhoto.PhotoTag.GENERAL
            cap = captions[idx].strip() if idx < len(captions) else ""
            UpdatePhoto.objects.create(
                client_uuid=uuid.uuid4(),
                update=upd,
                image=img_file,
                photo_tag=tag,
                caption=cap,
            )

    if upd.update_type in {
        ProjectUpdate.UpdateType.ISSUE,
        ProjectUpdate.UpdateType.PARTS_REQUEST,
        ProjectUpdate.UpdateType.MILESTONE,
    }:
        notify_project_update(upd)

    messages.success(request, t["toast_update_created"])
    return redirect(f"/projects/{project.pk}/?tab=timeline")


@login_required
@require_POST
def comment_create_view(request, update_id: int):
    upd = get_object_or_404(
        ProjectUpdate.objects.filter(
            project__in=_visible_projects_for_user(request.user)
        ),
        pk=update_id,
    )
    lang = get_ui_lang(request)
    t = UI_STRINGS[lang]
    body = (request.POST.get("body") or "").strip()
    if body:
        comment = UpdateComment.objects.create(
            client_uuid=uuid.uuid4(),
            update=upd,
            author=request.user,
            body=body,
        )
        usernames = set(re.findall(r"@([A-Za-z0-9_.-]+)", body))
        if usernames:
            mentioned = User.objects.filter(username__in=usernames, is_active=True)
            comment.mentioned_users.set(mentioned)
        notify_comment_created(comment)

    comments = list(
        upd.comments.select_related("author")
        .prefetch_related("mentioned_users")
        .order_by("created_at", "id")
    )
    resp = render(
        request,
        "webapp/partials/update_comments_thread.html",
        {"update": upd, "comments": comments},
    )
    return _hx_toast_response(resp, t["toast_comment_created"])


@login_required
@require_http_methods(["GET", "POST"])
def attendance_view(request):
    lang = get_ui_lang(request)
    t = UI_STRINGS[lang]
    today = timezone.localdate()
    tab = request.GET.get("tab", "daily")
    if tab not in {"daily", "monthly"}:
        tab = "daily"

    raw_date = request.POST.get("date") or request.GET.get("date")
    try:
        target_date = datetime.date.fromisoformat(raw_date) if raw_date else today
    except ValueError:
        target_date = today

    if request.method == "POST":
        if not (request.user.is_admin_role or request.user.is_engineer_role):
            return HttpResponseForbidden("Insufficient permissions.")
        members = list(
            User.objects.filter(is_active=True, is_active_field_member=True)
        )
        with transaction.atomic():
            for member in members:
                st = request.POST.get(f"status_{member.pk}") or DailyAttendance.Status.PRESENT
                proj_raw = request.POST.get(f"project_{member.pk}") or ""
                note = (request.POST.get(f"note_{member.pk}") or "").strip()
                proj_id = int(proj_raw) if proj_raw.isdigit() else None
                absentish = st in {
                    DailyAttendance.Status.ABSENT,
                    DailyAttendance.Status.LEAVE,
                    DailyAttendance.Status.DAY_OFF,
                }
                existing = DailyAttendance.objects.filter(
                    date=target_date, technician=member
                ).first()
                check_in = (
                    None
                    if absentish
                    else (
                        existing.check_in_time
                        if existing and existing.check_in_time
                        else timezone.localtime().time().replace(microsecond=0)
                    )
                )
                DailyAttendance.objects.update_or_create(
                    date=target_date,
                    technician=member,
                    defaults={
                        "status": st,
                        "check_in_time": check_in,
                        "assigned_project_id": None if absentish else proj_id,
                        "assigned_task_note": "" if absentish else note,
                        "recorded_by": request.user,
                    },
                )
        if request.headers.get("HX-Request") == "true":
            resp = HttpResponse(status=204)
            return _hx_toast_response(resp, t["att_saved_toast"])
        messages.success(request, t["att_saved_toast"])
        return redirect(f"/attendance/?date={target_date.isoformat()}")

    # Daily roster data
    if request.user.is_technician_role:
        members = list(User.objects.filter(pk=request.user.pk))
    else:
        members = list(
            User.objects.filter(is_active=True, is_active_field_member=True).order_by(
                "first_name", "last_name", "username"
            )
        )
    saved_map = {
        r.technician_id: r
        for r in DailyAttendance.objects.filter(
            date=target_date, technician__in=members
        ).select_related("assigned_project")
    }
    roster_rows = []
    present_total = 0
    for m in members:
        rec = saved_map.get(m.pk)
        st = rec.status if rec else DailyAttendance.Status.PRESENT
        if rec and st in {
            DailyAttendance.Status.PRESENT,
            DailyAttendance.Status.LATE,
            DailyAttendance.Status.ERRAND,
        }:
            present_total += 1
        roster_rows.append(
            {
                "member": m,
                "record": rec,
                "status": st,
                "assigned_project_id": rec.assigned_project_id if rec else None,
                "assigned_project": rec.assigned_project if rec else None,
                "note": rec.assigned_task_note if rec else "",
                "is_saved": rec is not None,
            }
        )

    # Monthly report data
    try:
        year = int(request.GET.get("year", today.year))
        month = int(request.GET.get("month", today.month))
        if not (1 <= month <= 12):
            month = today.month
    except ValueError:
        year, month = today.year, today.month

    _, days_in_month = calendar.monthrange(year, month)
    m_start = datetime.date(year, month, 1)
    m_end = datetime.date(year, month, days_in_month)
    m_records = list(
        DailyAttendance.objects.filter(
            date__range=(m_start, m_end), technician__in=members
        )
    )
    m_updates = list(
        ProjectUpdate.objects.filter(
            happened_at__date__range=(m_start, m_end), author__in=members
        ).values("author_id", "project_id")
    )

    monthly_rows = []
    for m in members:
        t_recs = [r for r in m_records if r.technician_id == m.pk]
        t_upds = [u for u in m_updates if u["author_id"] == m.pk]
        proj_ids = {r.assigned_project_id for r in t_recs if r.assigned_project_id} | {
            u["project_id"] for u in t_upds if u["project_id"]
        }
        present_c = sum(1 for r in t_recs if r.status == DailyAttendance.Status.PRESENT)
        late_c = sum(1 for r in t_recs if r.status == DailyAttendance.Status.LATE)
        errand_c = sum(1 for r in t_recs if r.status == DailyAttendance.Status.ERRAND)
        active_days = present_c + late_c + errand_c
        rate_pct = round((active_days / max(1, len(t_recs))) * 100) if t_recs else 0
        monthly_rows.append(
            {
                "member": m,
                "present": present_c,
                "late": late_c,
                "absent": sum(1 for r in t_recs if r.status == DailyAttendance.Status.ABSENT),
                "leave": sum(1 for r in t_recs if r.status == DailyAttendance.Status.LEAVE),
                "errand": errand_c,
                "projects_count": len(proj_ids),
                "updates_count": len(t_upds),
                "rate_pct": rate_pct,
            }
        )

    open_projects = list(
        Project.objects.exclude(
            status__in=[Project.Status.COMPLETED, Project.Status.CANCELLED]
        ).order_by("code")
    )

    return render(
        request,
        "webapp/attendance.html",
        {
            "active_nav": "attendance",
            "tab": tab,
            "target_date": target_date,
            "prev_date": target_date - datetime.timedelta(days=1),
            "next_date": target_date + datetime.timedelta(days=1),
            "today": today,
            "roster_rows": roster_rows,
            "present_total": present_total,
            "attendance_choices": DailyAttendance.Status.choices,
            "open_projects": open_projects,
            "year": year,
            "month": month,
            "month_label": datetime.date(year, month, 1).strftime("%B %Y"),
            "monthly_rows": monthly_rows,
        },
    )


@login_required
def reports_view(request):
    if not (
        request.user.is_admin_role
        or request.user.is_engineer_role
        or request.user.is_manager_role
    ):
        return HttpResponseForbidden("Insufficient permissions.")

    today = timezone.localdate()
    raw_date = request.GET.get("date")
    try:
        target_date = datetime.date.fromisoformat(raw_date) if raw_date else today
    except ValueError:
        target_date = today

    report_lang = request.GET.get("lang") or get_ui_lang(request)
    report_lang = "en" if str(report_lang).lower().startswith("en") else "ar"

    summary = build_daily_summary(target_date=target_date, lang=report_lang)
    ctx = {
        "active_nav": "reports",
        "target_date": target_date,
        "report_lang": report_lang,
        "summary": summary,
    }
    if request.headers.get("HX-Request") == "true":
        return render(request, "webapp/partials/report_preview_card.html", ctx)
    return render(request, "webapp/reports.html", ctx)


@login_required
def reports_pdf_download_view(request):
    if not (
        request.user.is_admin_role
        or request.user.is_engineer_role
        or request.user.is_manager_role
    ):
        return HttpResponseForbidden("Insufficient permissions.")

    today = timezone.localdate()
    raw_date = request.GET.get("date")
    try:
        target_date = datetime.date.fromisoformat(raw_date) if raw_date else today
    except ValueError:
        target_date = today

    report_lang = request.GET.get("lang") or get_ui_lang(request)
    report_lang = "en" if str(report_lang).lower().startswith("en") else "ar"

    summary = build_daily_summary(target_date=target_date, lang=report_lang)
    pdf_bytes = generate_daily_summary_pdf(summary)
    filename = f"daily-summary-{target_date.isoformat()}-{report_lang}.pdf"
    response = HttpResponse(pdf_bytes, content_type="application/pdf")
    response["Content-Disposition"] = f'attachment; filename="{filename}"'
    return response


@login_required
@require_POST
def reports_send_telegram_view(request):
    if not (
        request.user.is_admin_role
        or request.user.is_engineer_role
        or request.user.is_manager_role
    ):
        return HttpResponseForbidden("Insufficient permissions.")

    today = timezone.localdate()
    raw_date = request.POST.get("date")
    try:
        target_date = datetime.date.fromisoformat(raw_date) if raw_date else today
    except ValueError:
        target_date = today

    report_lang = request.POST.get("lang") or get_ui_lang(request)
    report_lang = "en" if str(report_lang).lower().startswith("en") else "ar"

    summary = build_daily_summary(target_date=target_date, lang=report_lang)
    group_chat_id = getattr(settings, "TELEGRAM_GROUP_CHAT_ID", "").strip()
    sent, detail = send_telegram_message_sync(
        chat_id=group_chat_id,
        text=summary["formatted_text"],
    )
    resp = HttpResponse(status=204)
    return _hx_toast_response(
        resp,
        detail,
        level="success" if sent else "warning",
    )


@login_required
def team_settings_view(request):
    if not (request.user.is_admin_role or request.user.is_engineer_role):
        return HttpResponseForbidden("Insufficient permissions.")
    members = list(
        User.objects.filter(is_active=True).order_by("role", "first_name", "username")
    )
    return render(
        request,
        "webapp/team_settings.html",
        {
            "active_nav": "team",
            "members": members,
        },
    )
