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
from django.http import HttpResponse, HttpResponseForbidden, JsonResponse
from django.shortcuts import get_object_or_404, redirect, render
from django.utils import timezone
from django.views.decorators.http import require_http_methods, require_POST

from apps.accounts.models import User, WorkspaceSettings
from apps.attendance.models import DailyAttendance
from apps.chat.models import ChatMembership, ChatMessage, ChatRoom
from apps.chat.services import (
    create_chat_message,
    ensure_team_group_room,
    get_or_create_direct_room,
    get_reference_options_payload,
    list_rooms_payload,
    mark_room_read,
    serialize_message,
    serialize_room_for_user,
    user_can_access_room,
)
from apps.notifications.models import SystemNotification
from apps.notifications.service import (
    emit_notification,
    get_notifications_payload,
    mark_notifications_read,
    update_mute_preferences,
)
from apps.notifications.telegram import (
    notify_comment_created,
    notify_project_update,
    send_telegram_message_sync,
)
from apps.notifications.trello import (
    fetch_trello_boards_and_lists,
    import_cards_from_trello,
    sync_all_projects_to_trello,
    sync_project_to_trello,
)
from apps.projects.models import (
    Project,
    ProjectUpdate,
    SideTask,
    SideTaskPhoto,
    SideTaskUpdate,
    Task,
    UpdateComment,
    UpdatePhoto,
    recalculate_project_progress,
)
from apps.documents.models import DocumentAnnotation, ProjectDocument
from apps.documents.permissions import can_upload_document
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
        status=DailyAttendance.Status.PRESENT,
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
            ws = WorkspaceSettings.get_solo()
            if ws.is_trello_ready and ws.trello_auto_sync:
                sync_project_to_trello(proj, ws=ws)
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
        project.tasks.select_related("created_by", "completed_by")
        .prefetch_related("assigned_to")
        .order_by("order", "id")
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
                user.is_technician_role
                and (user.pk in assigned_map[t.pk] or len(assigned_map[t.pk]) == 0)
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
        project.updates.select_related("author", "edited_by", "task")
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
    if active_tab not in {"tasks", "timeline", "documents", "overview"}:
        active_tab = "tasks"

    documents = list(
        ProjectDocument.objects.filter(project=project)
        .select_related("created_by")
        .prefetch_related("versions__uploaded_by", "versions__reviewed_by")
        .annotate(
            open_cr_count=Count(
                "versions__annotations",
                filter=Q(
                    versions__annotations__kind=DocumentAnnotation.Kind.CHANGE_REQUEST,
                    versions__annotations__status=DocumentAnnotation.Status.OPEN,
                ),
                distinct=True,
            )
        )
        .order_by("doc_code", "id")
    )
    for d in documents:
        vers = list(d.versions.all())
        d.latest_ver = max(vers, key=lambda v: v.version_number) if vers else None

    return render(
        request,
        "webapp/project_detail.html",
        {
            "active_nav": "projects",
            "project": project,
            "stage_groups": stage_groups,
            "all_tasks": list(project.tasks.order_by("order", "id")),
            "updates": updates,
            "documents": documents,
            "can_upload_documents": can_upload_document(request.user),
            "doc_types": ProjectDocument.DocType.choices,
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

    ws = WorkspaceSettings.get_solo()
    if ws.is_trello_ready and ws.trello_auto_sync:
        sync_project_to_trello(project, ws=ws)

    messages.success(request, t["toast_project_updated"].format(code=project.code))
    return redirect(f"/projects/{project.pk}/?tab=overview")


@login_required
@require_POST
def project_delete_view(request, project_id: int):
    if not (request.user.is_admin_role or request.user.is_engineer_role):
        return HttpResponseForbidden("Insufficient permissions.")
    project = get_object_or_404(Project, pk=project_id)
    lang = get_ui_lang(request)
    project.delete()
    messages.success(request, UI_STRINGS[lang]["toast_project_deleted"])
    return redirect("web-projects")


@login_required
@require_POST
def project_sync_trello_view(request, project_id: int):
    if not (request.user.is_admin_role or request.user.is_engineer_role):
        return HttpResponseForbidden("Insufficient permissions.")
    project = get_object_or_404(Project, pk=project_id)
    ok, msg = sync_project_to_trello(project)
    if ok:
        messages.success(request, msg)
    else:
        messages.warning(request, msg)
    return redirect("web-project-detail", project_id=project.pk)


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
                description=(request.POST.get("description") or "").strip(),
                stage=stage,
                weight=weight,
                order=next_order,
                due_date=datetime.date.fromisoformat(due_raw) if due_raw else None,
                created_by=request.user,
            )
            if assignee_ids:
                task.assigned_to.set(User.objects.filter(id__in=assignee_ids))

    project = _visible_projects_for_user(request.user).get(pk=project.pk)
    stage_groups = _group_project_tasks(project, request.user)
    team_users = list(User.objects.filter(is_active=True).order_by("role", "first_name", "username"))
    if request.headers.get("HX-Request") == "true":
        resp = render(
            request,
            "webapp/partials/project_tasks_panel.html",
            {
                "project": project,
                "stage_groups": stage_groups,
                "team_users": team_users,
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
        Task.objects.select_related("project", "completed_by").prefetch_related("assigned_to"),
        pk=task_id,
    )
    user = request.user
    is_assigned = task.assigned_to.filter(pk=user.pk).exists()
    is_unassigned = not task.assigned_to.exists()
    can_toggle = user.is_admin_role or user.is_engineer_role or (
        user.is_technician_role and (is_assigned or is_unassigned)
    )
    if not can_toggle:
        return HttpResponseForbidden("Insufficient permissions.")

    lang = get_ui_lang(request)
    t = UI_STRINGS[lang]

    old_status = task.status
    requested_status = request.POST.get("status")
    if requested_status in dict(Task.Status.choices):
        task.status = requested_status
    else:
        task.status = (
            Task.Status.TODO if task.status == Task.Status.DONE else Task.Status.DONE
        )
    if task.status == Task.Status.DONE and old_status != Task.Status.DONE:
        task.completed_by = user
    elif task.status != Task.Status.DONE:
        task.completed_by = None
    task.save()

    if task.status == Task.Status.DONE and user.is_technician_role and is_unassigned:
        task.assigned_to.add(user)

    if request.POST.get("from_my_tasks") == "1":
        messages.success(request, t["toast_task_updated"])
        next_u = request.POST.get("next") or "/my-tasks/"
        return redirect(next_u)

    project = _visible_projects_for_user(user).get(pk=task.project_id)
    stage_groups = _group_project_tasks(project, user)
    team_users = list(User.objects.filter(is_active=True).order_by("role", "first_name", "username"))
    resp = render(
        request,
        "webapp/partials/project_tasks_panel.html",
        {
            "project": project,
            "stage_groups": stage_groups,
            "team_users": team_users,
            "oob_progress": True,
        },
    )
    return _hx_toast_response(resp, t["toast_task_updated"])


@login_required
@require_POST
def task_assign_view(request, task_id: int):
    if not (request.user.is_admin_role or request.user.is_engineer_role):
        return HttpResponseForbidden("Insufficient permissions.")
    task = get_object_or_404(Task, pk=task_id)
    assignee_ids = [uid for uid in request.POST.getlist("assigned_to") if str(uid).isdigit()]
    task.assigned_to.set(User.objects.filter(id__in=assignee_ids, is_active=True))
    lang = get_ui_lang(request)
    t = UI_STRINGS[lang]
    if request.headers.get("HX-Request") == "true":
        project = _visible_projects_for_user(request.user).get(pk=task.project_id)
        stage_groups = _group_project_tasks(project, request.user)
        team_users = list(
            User.objects.filter(is_active=True).order_by("role", "first_name", "username")
        )
        resp = render(
            request,
            "webapp/partials/project_tasks_panel.html",
            {
                "project": project,
                "stage_groups": stage_groups,
                "team_users": team_users,
                "oob_progress": False,
            },
        )
        return _hx_toast_response(resp, t["toast_task_updated"])
    messages.success(request, t["toast_task_updated"])
    return redirect(f"/projects/{task.project_id}/?tab=tasks")


@login_required
@require_POST
def task_delete_view(request, task_id: int):
    if not (request.user.is_admin_role or request.user.is_engineer_role):
        return HttpResponseForbidden("Insufficient permissions.")
    task = get_object_or_404(Task, pk=task_id)
    project_id = task.project_id
    lang = get_ui_lang(request)
    t = UI_STRINGS[lang]
    task.delete()
    recalculate_project_progress(project_id)
    project = _visible_projects_for_user(request.user).get(pk=project_id)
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
        return _hx_toast_response(resp, t["toast_task_deleted"])
    messages.success(request, t["toast_task_deleted"])
    return redirect(f"/projects/{project_id}/?tab=tasks")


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
    if not (
        user.is_admin_role
        or user.is_engineer_role
        or user.is_manager_role
        or user.is_technician_role
    ):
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
def update_edit_view(request, update_id: int):
    if not (
        request.user.is_admin_role
        or request.user.is_engineer_role
        or request.user.is_manager_role
    ):
        return HttpResponseForbidden("Insufficient permissions.")
    upd = get_object_or_404(ProjectUpdate, pk=update_id)
    description = (request.POST.get("description") or "").strip()
    if description:
        upd.description = description
        if "location_note" in request.POST:
            upd.location_note = (request.POST.get("location_note") or "").strip()
        upd.edited_by = request.user
        upd.save(update_fields=["description", "location_note", "edited_by", "updated_at"])
        lang = get_ui_lang(request)
        messages.success(request, UI_STRINGS[lang]["toast_update_edited"])
    return redirect(f"/projects/{upd.project_id}/?tab=timeline")


@login_required
@require_POST
def update_delete_view(request, update_id: int):
    # ONLY Super Admin / Admin role can delete old updates
    if not request.user.is_admin_role:
        return HttpResponseForbidden("Only Super Admin can delete updates.")
    upd = get_object_or_404(ProjectUpdate, pk=update_id)
    project_id = upd.project_id
    upd.delete()
    lang = get_ui_lang(request)
    messages.success(request, UI_STRINGS[lang]["toast_update_deleted"])
    return redirect(f"/projects/{project_id}/?tab=timeline")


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
        valid_statuses = {c for c, _ in DailyAttendance.Status.choices}
        with transaction.atomic():
            for member in members:
                st = request.POST.get(f"status_{member.pk}") or DailyAttendance.Status.PRESENT
                if st not in valid_statuses:
                    st = DailyAttendance.Status.PRESENT
                proj_ids = [
                    int(pid)
                    for pid in request.POST.getlist(f"projects_{member.pk}")
                    if str(pid).isdigit()
                ]
                if not proj_ids:
                    proj_raw = request.POST.get(f"project_{member.pk}") or ""
                    if proj_raw.isdigit():
                        proj_ids = [int(proj_raw)]
                note = (request.POST.get(f"note_{member.pk}") or "").strip()
                absentish = st in {
                    DailyAttendance.Status.ABSENT,
                    DailyAttendance.Status.LEAVE,
                }
                if absentish:
                    proj_ids = []
                first_proj_id = proj_ids[0] if proj_ids else None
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
                rec, _ = DailyAttendance.objects.update_or_create(
                    date=target_date,
                    technician=member,
                    defaults={
                        "status": st,
                        "check_in_time": check_in,
                        "assigned_project_id": first_proj_id,
                        "assigned_task_note": "" if absentish else note,
                        "recorded_by": request.user,
                    },
                )
                rec.assigned_projects.set(Project.objects.filter(id__in=proj_ids))
        if request.headers.get("HX-Request") == "true":
            resp = HttpResponse(status=204)
            return _hx_toast_response(resp, t["att_saved_toast"])
        messages.success(request, t["att_saved_toast"])
        return redirect(f"/attendance/?date={target_date.isoformat()}")

    # Daily roster data — ALL authenticated users (including technicians) see the full day's attendance
    members = list(
        User.objects.filter(is_active=True, is_active_field_member=True).order_by(
            "first_name", "last_name", "username"
        )
    )
    saved_map = {
        r.technician_id: r
        for r in DailyAttendance.objects.filter(
            date=target_date, technician__in=members
        )
        .select_related("assigned_project")
        .prefetch_related("assigned_projects")
    }
    roster_rows = []
    present_total = 0
    absent_total = 0
    leave_total = 0
    for m in members:
        rec = saved_map.get(m.pk)
        st = rec.status if rec else DailyAttendance.Status.PRESENT
        if rec:
            if st == DailyAttendance.Status.PRESENT:
                present_total += 1
            elif st == DailyAttendance.Status.ABSENT:
                absent_total += 1
            elif st == DailyAttendance.Status.LEAVE:
                leave_total += 1
        assigned_projs = list(rec.assigned_projects.all()) if rec else []
        if rec and not assigned_projs and rec.assigned_project:
            assigned_projs = [rec.assigned_project]
        assigned_proj_ids = [p.pk for p in assigned_projs]
        is_supervisor = bool(m.is_admin_role or m.is_engineer_role or m.is_manager_role)
        roster_rows.append(
            {
                "member": m,
                "record": rec,
                "status": st,
                "assigned_project_id": assigned_proj_ids[0] if assigned_proj_ids else None,
                "assigned_project": assigned_projs[0] if assigned_projs else None,
                "assigned_projects": assigned_projs,
                "assigned_project_ids": assigned_proj_ids,
                "is_supervisor": is_supervisor,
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
        ).prefetch_related("assigned_projects")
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
        proj_ids = set()
        for r in t_recs:
            if r.assigned_project_id:
                proj_ids.add(r.assigned_project_id)
            for p in r.assigned_projects.all():
                proj_ids.add(p.pk)
        for u in t_upds:
            if u["project_id"]:
                proj_ids.add(u["project_id"])
        present_c = sum(1 for r in t_recs if r.status == DailyAttendance.Status.PRESENT)
        absent_c = sum(1 for r in t_recs if r.status == DailyAttendance.Status.ABSENT)
        leave_c = sum(1 for r in t_recs if r.status == DailyAttendance.Status.LEAVE)
        rate_pct = round((present_c / max(1, len(t_recs))) * 100) if t_recs else 0
        monthly_rows.append(
            {
                "member": m,
                "present": present_c,
                "absent": absent_c,
                "leave": leave_c,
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
            "absent_total": absent_total,
            "leave_total": leave_total,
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
    ws = WorkspaceSettings.get_solo()
    group_chat_id = ws.effective_telegram_chat_id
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
    tab = (request.GET.get("tab") or "members").strip().lower()
    if tab not in {"members", "workspace", "integrations"}:
        tab = "members"

    members = list(User.objects.all().order_by("-is_active", "role", "first_name", "username"))
    ws = WorkspaceSettings.get_solo()
    trello_boards = request.session.get("trello_boards_cache", [])

    return render(
        request,
        "webapp/team_settings.html",
        {
            "active_nav": "team",
            "tab": tab,
            "members": members,
            "ws": ws,
            "role_choices": User.Role.choices,
            "language_choices": User.Language.choices,
            "trello_boards": trello_boards,
            "trello_boards_json": json.dumps(trello_boards),
        },
    )


@login_required
@require_POST
def team_user_create_view(request):
    if not (request.user.is_admin_role or request.user.is_engineer_role):
        return HttpResponseForbidden("Insufficient permissions.")
    lang = get_ui_lang(request)
    t = UI_STRINGS[lang]

    username = (request.POST.get("username") or "").strip()
    password = request.POST.get("password") or ""
    if not username or not password:
        messages.warning(request, "Username and password are required.")
        return redirect("/team/?tab=members")

    if User.objects.filter(username__iexact=username).exists():
        messages.warning(request, f"Username @{username} already exists.")
        return redirect("/team/?tab=members")

    role = request.POST.get("role") or User.Role.TECHNICIAN
    if role == User.Role.ADMIN and not request.user.is_admin_role:
        role = User.Role.ENGINEER

    created_user = User.objects.create_user(
        username=username,
        password=password,
        first_name=(request.POST.get("first_name") or "").strip(),
        last_name=(request.POST.get("last_name") or "").strip(),
        role=role,
        job_title=(request.POST.get("job_title") or "").strip(),
        phone=(request.POST.get("phone") or "").strip(),
        telegram_chat_id=(request.POST.get("telegram_chat_id") or "").strip(),
        preferred_language=request.POST.get("preferred_language") or User.Language.AR,
        is_active_field_member=request.POST.get("is_active_field_member") == "on",
        is_staff=role in {User.Role.ADMIN, User.Role.ENGINEER},
        is_superuser=role == User.Role.ADMIN,
    )
    emit_notification(
        event_type=SystemNotification.EventType.TEAM_UPDATED,
        title_ar="تم إضافة عضو فريق جديد",
        title_en="New Team Member Added",
        body_ar=f"بواسطة {request.user.display_name} • {created_user.display_name} (@{created_user.username})",
        body_en=f"By {request.user.display_name} • {created_user.display_name} (@{created_user.username})",
        actor=request.user,
        link_url="/team/?tab=members",
    )
    messages.success(request, t["toast_user_created"].format(username=username))
    return redirect("/team/?tab=members")


@login_required
@require_POST
def team_user_edit_view(request, user_id: int):
    if not (request.user.is_admin_role or request.user.is_engineer_role):
        return HttpResponseForbidden("Insufficient permissions.")
    target = get_object_or_404(User, pk=user_id)
    lang = get_ui_lang(request)
    t = UI_STRINGS[lang]

    target.first_name = (request.POST.get("first_name") or "").strip()
    target.last_name = (request.POST.get("last_name") or "").strip()
    target.job_title = (request.POST.get("job_title") or "").strip()
    target.phone = (request.POST.get("phone") or "").strip()
    target.telegram_chat_id = (request.POST.get("telegram_chat_id") or "").strip()
    target.preferred_language = request.POST.get("preferred_language") or target.preferred_language
    target.is_active_field_member = request.POST.get("is_active_field_member") == "on"

    if target.pk != request.user.pk:
        target.is_active = request.POST.get("is_active") == "on"
        new_role = request.POST.get("role") or target.role
        if new_role != User.Role.ADMIN or request.user.is_admin_role:
            target.role = new_role
            target.is_staff = new_role in {User.Role.ADMIN, User.Role.ENGINEER}
            target.is_superuser = new_role == User.Role.ADMIN

    new_password = (request.POST.get("password") or "").strip()
    if new_password:
        target.set_password(new_password)

    target.save()
    emit_notification(
        event_type=SystemNotification.EventType.TEAM_UPDATED,
        title_ar="تحديث بيانات عضو فريق",
        title_en="Team Member Updated",
        body_ar=f"بواسطة {request.user.display_name} • {target.display_name} (@{target.username})",
        body_en=f"By {request.user.display_name} • {target.display_name} (@{target.username})",
        actor=request.user,
        link_url="/team/?tab=members",
    )
    messages.success(request, t["toast_user_updated"].format(username=target.username))
    return redirect("/team/?tab=members")


@login_required
@require_POST
def team_user_delete_view(request, user_id: int):
    if not request.user.is_admin_role:
        return HttpResponseForbidden("Admin role required to delete users.")
    target = get_object_or_404(User, pk=user_id)
    if target.pk == request.user.pk:
        messages.warning(request, "You cannot delete your own account.")
        return redirect("/team/?tab=members")
    deleted_label = f"{target.display_name} (@{target.username})"
    target.delete()
    emit_notification(
        event_type=SystemNotification.EventType.TEAM_UPDATED,
        title_ar="تم حذف عضو من الفريق",
        title_en="Team Member Removed",
        body_ar=f"بواسطة {request.user.display_name} • {deleted_label}",
        body_en=f"By {request.user.display_name} • {deleted_label}",
        actor=request.user,
        link_url="/team/?tab=members",
    )
    lang = get_ui_lang(request)
    messages.success(request, UI_STRINGS[lang]["toast_user_deleted"])
    return redirect("/team/?tab=members")


@login_required
@require_POST
def workspace_settings_save_view(request):
    if not (request.user.is_admin_role or request.user.is_engineer_role):
        return HttpResponseForbidden("Insufficient permissions.")
    ws = WorkspaceSettings.get_solo()
    ws.factory_name = (request.POST.get("factory_name") or "").strip()
    ws.lan_server_url = (request.POST.get("lan_server_url") or "").strip().rstrip("/")
    ws.remote_server_url = (request.POST.get("remote_server_url") or "").strip().rstrip("/")
    if "telegram_bot_token" in request.POST:
        ws.telegram_bot_token = (request.POST.get("telegram_bot_token") or "").strip()
    if "telegram_group_chat_id" in request.POST:
        ws.telegram_group_chat_id = (request.POST.get("telegram_group_chat_id") or "").strip()
    ws.save()

    # Keep CSRF_TRUSTED_ORIGINS updated dynamically for the current process
    for origin in (ws.effective_lan_url, ws.effective_remote_url):
        if origin and origin.startswith(("http://", "https://")) and origin not in settings.CSRF_TRUSTED_ORIGINS:
            settings.CSRF_TRUSTED_ORIGINS.append(origin)

    lang = get_ui_lang(request)
    messages.success(request, UI_STRINGS[lang]["toast_settings_saved"])
    next_tab = request.POST.get("tab") or "workspace"
    return redirect(f"/team/?tab={next_tab}")


@login_required
@require_POST
def trello_settings_save_view(request):
    if not (request.user.is_admin_role or request.user.is_engineer_role):
        return HttpResponseForbidden("Insufficient permissions.")
    ws = WorkspaceSettings.get_solo()
    ws.trello_enabled = request.POST.get("trello_enabled") == "on"
    ws.trello_auto_sync = request.POST.get("trello_auto_sync") == "on"
    ws.trello_api_key = (request.POST.get("trello_api_key") or "").strip()
    ws.trello_api_token = (request.POST.get("trello_api_token") or "").strip()
    ws.trello_board_id = (request.POST.get("trello_board_id") or "").strip()
    ws.trello_board_name = (request.POST.get("trello_board_name") or "").strip()
    ws.trello_list_id = (request.POST.get("trello_list_id") or "").strip()
    ws.trello_list_name = (request.POST.get("trello_list_name") or "").strip()
    ws.save()

    lang = get_ui_lang(request)
    messages.success(request, UI_STRINGS[lang]["toast_trello_saved"])
    return redirect("/team/?tab=integrations")


@login_required
@require_POST
def trello_fetch_boards_view(request):
    if not (request.user.is_admin_role or request.user.is_engineer_role):
        return HttpResponseForbidden("Insufficient permissions.")
    ws = WorkspaceSettings.get_solo()
    api_key = (request.POST.get("trello_api_key") or ws.trello_api_key).strip()
    api_token = (request.POST.get("trello_api_token") or ws.trello_api_token).strip()
    ws.trello_api_key = api_key
    ws.trello_api_token = api_token
    ws.trello_enabled = True
    ws.save()

    ok, boards, msg = fetch_trello_boards_and_lists(api_key, api_token)
    if ok:
        request.session["trello_boards_cache"] = boards
        messages.success(request, msg)
    else:
        messages.warning(request, msg)
    return redirect("/team/?tab=integrations")


@login_required
@require_POST
def trello_sync_all_view(request):
    if not (request.user.is_admin_role or request.user.is_engineer_role):
        return HttpResponseForbidden("Insufficient permissions.")
    qs = _visible_projects_for_user(request.user).exclude(status=Project.Status.CANCELLED)
    synced, failed, err = sync_all_projects_to_trello(qs)
    if failed == 0 and synced > 0:
        messages.success(request, f"Synced {synced} project(s) to Trello.")
    elif synced > 0:
        messages.warning(request, f"Synced {synced}, failed {failed}: {err}")
    else:
        messages.warning(request, err or "No projects synced.")
    return redirect("/team/?tab=integrations")


@login_required
@require_POST
def trello_import_cards_view(request):
    if not (request.user.is_admin_role or request.user.is_engineer_role):
        return HttpResponseForbidden("Insufficient permissions.")
    ok, created_c, updated_c, msg = import_cards_from_trello(request.user)
    if ok:
        messages.success(request, msg)
    else:
        messages.warning(request, msg)
    return redirect("/team/?tab=integrations")


@login_required
def notifications_poll_view(request):
    """GET /notifications/poll/?since_id=0 — Live JSON poll endpoint for Web Dashboard users."""
    try:
        since_id = int(request.GET.get("since_id", 0) or 0)
    except (ValueError, TypeError):
        since_id = 0
    try:
        limit = int(request.GET.get("limit", 25) or 25)
    except (ValueError, TypeError):
        limit = 25
    payload = get_notifications_payload(request.user, since_id=max(0, since_id), limit=limit)
    return JsonResponse(payload)


@login_required
@require_POST
def notifications_mark_read_view(request):
    """POST /notifications/mark-read/ — Marks notifications read for the logged-in web user."""
    raw_id = request.POST.get("last_read_id")
    up_to_id = None
    if raw_id not in (None, ""):
        try:
            up_to_id = int(raw_id)
        except (ValueError, TypeError):
            up_to_id = None
    payload = mark_notifications_read(request.user, up_to_id=up_to_id)
    return JsonResponse(payload)


@login_required
@require_POST
def notifications_preferences_view(request):
    """POST /notifications/preferences/ — Updates global mute preferences for the logged-in web user."""
    if request.content_type and "application/json" in request.content_type:
        try:
            body = json.loads(request.body.decode("utf-8") or "{}")
        except Exception:
            body = {}
    else:
        body = request.POST
    prefs = update_mute_preferences(request.user, body)
    return JsonResponse(prefs)


@login_required
def chat_page_view(request):
    """GET /chat/ — WhatsApp-style Team Group & Private DM Workspace."""
    group_room = ensure_team_group_room(for_user=request.user)
    initial_room_id = request.GET.get("room")
    try:
        selected_room_id = int(initial_room_id) if initial_room_id else group_room.pk
    except (ValueError, TypeError):
        selected_room_id = group_room.pk

    return render(
        request,
        "webapp/chat.html",
        {
            "active_nav": "chat",
            "initial_room_id": selected_room_id,
            "current_user_id": request.user.pk,
        },
    )


@login_required
def web_chat_rooms_view(request):
    return JsonResponse(list_rooms_payload(request.user, request=request))


@login_required
@require_POST
def web_chat_direct_start_view(request):
    raw_uid = request.POST.get("user_id")
    if not raw_uid and request.content_type and "application/json" in request.content_type:
        try:
            raw_uid = json.loads(request.body.decode("utf-8") or "{}").get("user_id")
        except Exception:
            raw_uid = None
    try:
        uid = int(raw_uid)
    except (ValueError, TypeError):
        return JsonResponse({"detail": "Invalid user_id"}, status=400)
    if uid == request.user.pk:
        return JsonResponse({"detail": "Cannot message yourself"}, status=400)
    target = get_object_or_404(User, pk=uid, is_active=True)
    room = get_or_create_direct_room(request.user, target)
    return JsonResponse(serialize_room_for_user(room, request.user, request=request))


@login_required
@require_http_methods(["GET", "POST"])
def web_chat_messages_view(request, room_id: int):
    room = get_object_or_404(ChatRoom, pk=room_id)
    if not user_can_access_room(request.user, room):
        return HttpResponseForbidden("Forbidden")

    if request.method == "GET":
        try:
            after_id = int(request.GET.get("after_id", 0) or 0)
        except (ValueError, TypeError):
            after_id = 0
        qs = (
            room.messages.select_related(
                "sender",
                "referenced_project",
                "referenced_update",
                "referenced_update__project",
                "referenced_update__author",
                "reply_to",
                "reply_to__sender",
            )
            .prefetch_related("mentioned_users")
        )
        if after_id > 0:
            msgs = list(qs.filter(id__gt=after_id).order_by("id")[:60])
        else:
            msgs = list(qs.order_by("-id")[:60])
            msgs.reverse()
        mark_room_read(room, request.user)
        return JsonResponse(
            {
                "room": serialize_room_for_user(room, request.user, request=request),
                "messages": [serialize_message(m, request=request) for m in msgs],
            }
        )

    # POST send message
    body = (request.POST.get("body") or "").strip()
    image = request.FILES.get("image")
    ref_project = None
    raw_pid = request.POST.get("referenced_project")
    if raw_pid and raw_pid.isdigit():
        ref_project = Project.objects.filter(pk=int(raw_pid)).first()

    ref_update = None
    raw_uid = request.POST.get("referenced_update")
    if raw_uid and raw_uid.isdigit():
        ref_update = (
            ProjectUpdate.objects.select_related("project", "author")
            .filter(pk=int(raw_uid))
            .first()
        )

    reply_to = None
    raw_rid = request.POST.get("reply_to")
    if raw_rid and raw_rid.isdigit():
        reply_to = ChatMessage.objects.filter(pk=int(raw_rid), room=room).first()

    if not body and image is None and ref_project is None and ref_update is None:
        return JsonResponse({"detail": "Empty message"}, status=400)

    msg = create_chat_message(
        room=room,
        sender=request.user,
        body=body,
        image=image,
        referenced_project=ref_project,
        referenced_update=ref_update,
        reply_to=reply_to,
    )
    msg = (
        ChatMessage.objects.select_related(
            "sender",
            "referenced_project",
            "referenced_update",
            "referenced_update__project",
            "referenced_update__author",
            "reply_to",
            "reply_to__sender",
        )
        .prefetch_related("mentioned_users")
        .get(pk=msg.pk)
    )
    return JsonResponse(serialize_message(msg, request=request), status=201)


@login_required
@require_POST
def web_chat_mute_view(request, room_id: int):
    room = get_object_or_404(ChatRoom, pk=room_id)
    if not user_can_access_room(request.user, room):
        return HttpResponseForbidden("Forbidden")
    membership, _ = ChatMembership.objects.get_or_create(room=room, user=request.user)
    raw = request.POST.get("is_muted")
    if raw is None and request.content_type and "application/json" in request.content_type:
        try:
            raw = json.loads(request.body.decode("utf-8") or "{}").get("is_muted")
        except Exception:
            raw = None
    if raw is None:
        membership.is_muted = not membership.is_muted
    else:
        membership.is_muted = raw if isinstance(raw, bool) else str(raw).strip().lower() in {"1", "true", "yes", "on"}
    membership.save(update_fields=["is_muted"])
    return JsonResponse({"room_id": room.pk, "is_muted": membership.is_muted})


@login_required
def web_chat_reference_options_view(request):
    return JsonResponse(get_reference_options_payload(request.user))


@login_required
@require_POST
def telegram_test_view(request):
    if not (request.user.is_admin_role or request.user.is_engineer_role):
        return HttpResponseForbidden("Insufficient permissions.")
    ws = WorkspaceSettings.get_solo()
    if "telegram_bot_token" in request.POST:
        ws.telegram_bot_token = (request.POST.get("telegram_bot_token") or "").strip()
    if "telegram_group_chat_id" in request.POST:
        ws.telegram_group_chat_id = (request.POST.get("telegram_group_chat_id") or "").strip()
    ws.save()

    sent, detail = send_telegram_message_sync(
        chat_id=ws.effective_telegram_chat_id,
        text=f"✅ {ws.effective_factory_name}: Telegram bot connected successfully!",
    )
    if sent:
        messages.success(request, detail)
    else:
        messages.warning(request, detail)
    return redirect("/team/?tab=integrations")


@login_required
def my_tasks_view(request):
    """Dedicated 'My Tasks' (المهام الخاصة) page showing tasks assigned to the user with their projects."""
    user = request.user
    can_pick_user = bool(user.is_admin_role or user.is_engineer_role or user.is_manager_role)
    target_user = user
    selected_user_id = (request.GET.get("user") or "").strip()
    if can_pick_user and selected_user_id.isdigit():
        candidate = User.objects.filter(pk=int(selected_user_id), is_active=True).first()
        if candidate is not None:
            target_user = candidate

    status_filter = (request.GET.get("status") or "open").strip().lower()
    tasks_qs = (
        Task.objects.filter(assigned_to=target_user)
        .select_related("project", "created_by", "completed_by")
        .prefetch_related("assigned_to")
        .order_by("status", "due_date", "-updated_at")
    )
    if status_filter == "open":
        tasks_qs = tasks_qs.exclude(status=Task.Status.DONE)
    elif status_filter == "done":
        tasks_qs = tasks_qs.filter(status=Task.Status.DONE)

    side_tasks_qs = (
        SideTask.objects.filter(assigned_to=target_user)
        .select_related("created_by", "completed_by")
        .prefetch_related("assigned_to", "updates__author")
        .order_by("-updated_at")
    )
    if status_filter == "open":
        side_tasks_qs = side_tasks_qs.exclude(
            status__in=[SideTask.Status.DONE, SideTask.Status.CANCELLED]
        )
    elif status_filter == "done":
        side_tasks_qs = side_tasks_qs.filter(status=SideTask.Status.DONE)

    team_users = (
        list(User.objects.filter(is_active=True).order_by("role", "first_name", "username"))
        if can_pick_user
        else []
    )
    today = timezone.localdate()
    today_att = (
        DailyAttendance.objects.filter(date=today, technician=target_user)
        .prefetch_related("assigned_projects")
        .first()
    )
    today_projects = list(today_att.assigned_projects.all()) if today_att else []

    return render(
        request,
        "webapp/my_tasks.html",
        {
            "active_nav": "my_tasks",
            "target_user": target_user,
            "can_pick_user": can_pick_user,
            "team_users": team_users,
            "status_filter": status_filter,
            "tasks": list(tasks_qs),
            "side_tasks": list(side_tasks_qs),
            "today_projects": today_projects,
        },
    )


@login_required
@require_http_methods(["GET", "POST"])
def side_tasks_view(request):
    """Standalone / Side Tasks (المهام الجانبية) not linked to any project."""
    lang = get_ui_lang(request)
    t = UI_STRINGS[lang]

    if request.method == "POST":
        title = (request.POST.get("title") or "").strip()
        if title:
            due_raw = (request.POST.get("due_date") or "").strip()
            assignee_ids = [
                uid for uid in request.POST.getlist("assigned_to") if str(uid).isdigit()
            ]
            with transaction.atomic():
                st = SideTask.objects.create(
                    title=title,
                    source=(request.POST.get("source") or "").strip(),
                    description=(request.POST.get("description") or "").strip(),
                    what_happened=(request.POST.get("what_happened") or "").strip(),
                    priority=request.POST.get("priority") or SideTask.Priority.MEDIUM,
                    status=request.POST.get("status") or SideTask.Status.TODO,
                    due_date=datetime.date.fromisoformat(due_raw) if due_raw else None,
                    created_by=request.user,
                )
                if assignee_ids:
                    st.assigned_to.set(User.objects.filter(id__in=assignee_ids, is_active=True))
            messages.success(request, t["toast_side_task_created"])
            return redirect("web-side-tasks")

    status_filter = (request.GET.get("status") or "all").strip().lower()
    q = (request.GET.get("q") or "").strip()
    qs = (
        SideTask.objects.select_related("created_by", "completed_by")
        .prefetch_related(
            "assigned_to",
            "updates__author",
            "updates__edited_by",
            "updates__photos",
        )
        .order_by("-updated_at", "-created_at")
    )
    if q:
        qs = qs.filter(
            Q(code__icontains=q)
            | Q(title__icontains=q)
            | Q(source__icontains=q)
            | Q(description__icontains=q)
            | Q(what_happened__icontains=q)
        )
    if status_filter == "open":
        qs = qs.exclude(status__in=[SideTask.Status.DONE, SideTask.Status.CANCELLED])
    elif status_filter == "done":
        qs = qs.filter(status=SideTask.Status.DONE)

    team_users = list(
        User.objects.filter(is_active=True).order_by("role", "first_name", "username")
    )
    return render(
        request,
        "webapp/side_tasks.html",
        {
            "active_nav": "side_tasks",
            "side_tasks": list(qs[:150]),
            "status_filter": status_filter,
            "q": q,
            "team_users": team_users,
            "priorities": SideTask.Priority.choices,
            "statuses": SideTask.Status.choices,
        },
    )


@login_required
@require_POST
def side_task_toggle_view(request, side_task_id: int):
    st = get_object_or_404(SideTask.objects.prefetch_related("assigned_to"), pk=side_task_id)
    user = request.user
    old_status = st.status
    requested_status = request.POST.get("status")
    if requested_status in dict(SideTask.Status.choices):
        st.status = requested_status
    else:
        st.status = (
            SideTask.Status.TODO if st.status == SideTask.Status.DONE else SideTask.Status.DONE
        )
    if st.status == SideTask.Status.DONE and old_status != SideTask.Status.DONE:
        st.completed_by = user
    elif st.status != SideTask.Status.DONE:
        st.completed_by = None
    st.save()
    if st.status == SideTask.Status.DONE and user.is_technician_role and not st.assigned_to.exists():
        st.assigned_to.add(user)
    lang = get_ui_lang(request)
    messages.success(request, UI_STRINGS[lang]["toast_side_task_updated"])
    next_u = request.POST.get("next") or "/side-tasks/"
    return redirect(next_u)


@login_required
@require_POST
def side_task_edit_view(request, side_task_id: int):
    st = get_object_or_404(SideTask, pk=side_task_id)
    user = request.user
    if not (
        user.is_admin_role
        or user.is_engineer_role
        or user.is_manager_role
        or st.created_by_id == user.pk
    ):
        return HttpResponseForbidden("Insufficient permissions.")
    st.title = (request.POST.get("title") or st.title).strip()
    st.source = (request.POST.get("source") or "").strip()
    st.description = (request.POST.get("description") or "").strip()
    st.what_happened = (request.POST.get("what_happened") or "").strip()
    if request.POST.get("status") in dict(SideTask.Status.choices):
        old_s = st.status
        st.status = request.POST["status"]
        if st.status == SideTask.Status.DONE and old_s != SideTask.Status.DONE:
            st.completed_by = user
        elif st.status != SideTask.Status.DONE:
            st.completed_by = None
    if request.POST.get("priority") in dict(SideTask.Priority.choices):
        st.priority = request.POST["priority"]
    if (request.POST.get("progress_percent") or "").isdigit():
        st.progress_percent = max(0, min(100, int(request.POST["progress_percent"])))
    st.save()
    if "assigned_to" in request.POST:
        assignee_ids = [
            uid for uid in request.POST.getlist("assigned_to") if str(uid).isdigit()
        ]
        st.assigned_to.set(User.objects.filter(id__in=assignee_ids, is_active=True))
    lang = get_ui_lang(request)
    messages.success(request, UI_STRINGS[lang]["toast_side_task_updated"])
    return redirect("web-side-tasks")


@login_required
@require_POST
def side_task_delete_view(request, side_task_id: int):
    if not request.user.is_admin_role:
        return HttpResponseForbidden("Only Super Admin can delete side tasks.")
    st = get_object_or_404(SideTask, pk=side_task_id)
    st.delete()
    lang = get_ui_lang(request)
    messages.success(request, UI_STRINGS[lang]["toast_side_task_deleted"])
    return redirect("web-side-tasks")


@login_required
@require_POST
def side_task_followup_create_view(request, side_task_id: int):
    st = get_object_or_404(SideTask, pk=side_task_id)
    body = (request.POST.get("body") or "").strip()
    if body:
        with transaction.atomic():
            upd = SideTaskUpdate.objects.create(
                side_task=st,
                author=request.user,
                body=body,
            )
            for img_file in request.FILES.getlist("photos"):
                SideTaskPhoto.objects.create(update=upd, image=img_file)
            # Also update latest what_happened summary if empty
            if not st.what_happened:
                st.what_happened = body
                st.save(update_fields=["what_happened", "updated_at"])
        lang = get_ui_lang(request)
        messages.success(request, UI_STRINGS[lang]["toast_followup_added"])
    next_u = request.POST.get("next") or "/side-tasks/"
    return redirect(next_u)


@login_required
@require_POST
def side_task_update_edit_view(request, update_id: int):
    if not (
        request.user.is_admin_role
        or request.user.is_engineer_role
        or request.user.is_manager_role
    ):
        return HttpResponseForbidden("Insufficient permissions.")
    upd = get_object_or_404(SideTaskUpdate, pk=update_id)
    body = (request.POST.get("body") or "").strip()
    if body:
        upd.body = body
        upd.edited_by = request.user
        upd.save(update_fields=["body", "edited_by", "updated_at"])
        lang = get_ui_lang(request)
        messages.success(request, UI_STRINGS[lang]["toast_update_edited"])
    return redirect("web-side-tasks")


@login_required
@require_POST
def side_task_update_delete_view(request, update_id: int):
    if not request.user.is_admin_role:
        return HttpResponseForbidden("Only Super Admin can delete updates.")
    upd = get_object_or_404(SideTaskUpdate, pk=update_id)
    upd.delete()
    lang = get_ui_lang(request)
    messages.success(request, UI_STRINGS[lang]["toast_update_deleted"])
    return redirect("web-side-tasks")
