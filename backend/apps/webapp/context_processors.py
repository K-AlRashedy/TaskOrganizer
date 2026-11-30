import json

from django.conf import settings
from django.contrib.messages import get_messages

from apps.accounts.models import WorkspaceSettings
from apps.projects.views import _visible_projects_for_user

from .i18n import UI_STRINGS, get_ui_lang


def webapp_context(request) -> dict:
    # Skip heavy queries for API / media / static paths
    path = request.path or ""
    if path.startswith(("/api/", "/media/", "/static/")):
        return {}

    lang = get_ui_lang(request)
    is_rtl = lang == "ar"
    strings = UI_STRINGS[lang]

    try:
        ws = WorkspaceSettings.get_solo()
        factory_name = ws.effective_factory_name
        lan_url_eff = ws.effective_lan_url
        remote_url_eff = ws.effective_remote_url
        trello_ready = ws.is_trello_ready
    except Exception:
        ws = None
        factory_name = getattr(settings, "FACTORY_NAME", "Factory Ops")
        lan_url_eff = getattr(settings, "LAN_SERVER_URL", "")
        remote_url_eff = getattr(settings, "REMOTE_SERVER_URL", "")
        trello_ready = False

    user = getattr(request, "user", None)
    is_auth = bool(user and user.is_authenticated)

    global_projects = []
    qr_payload_json = ""
    can_manage_projects = False
    can_manage_attendance = False
    can_log_updates = False
    can_edit_updates = False
    can_access_reports = False
    can_view_team = False
    is_admin_role = False

    if is_auth:
        is_admin_role = bool(user.is_admin_role)
        can_manage_projects = bool(user.is_admin_role or user.is_engineer_role)
        can_manage_attendance = bool(user.is_admin_role or user.is_engineer_role)
        can_log_updates = bool(
            user.is_admin_role
            or user.is_engineer_role
            or user.is_manager_role
            or user.is_technician_role
        )
        can_edit_updates = bool(
            user.is_admin_role or user.is_engineer_role or user.is_manager_role
        )
        can_access_reports = bool(
            user.is_admin_role or user.is_engineer_role or user.is_manager_role
        )
        can_view_team = bool(user.is_admin_role or user.is_engineer_role)

        if can_log_updates:
            global_projects = list(
                _visible_projects_for_user(user)
                .exclude(status="CANCELLED")
                .values("id", "code", "title")
                .order_by("-updated_at")[:100]
            )

        if can_view_team:
            req_origin = request.build_absolute_uri("/").rstrip("/")
            req_host = (request.get_host() or "").split(":")[0].lower()
            is_remote_host = req_host.endswith(".ts.net") or (
                request.is_secure()
                and not req_host.startswith(("10.", "192.168.", "172.", "127.", "localhost"))
            )
            qr_lan = lan_url_eff or ("" if is_remote_host else req_origin)
            qr_remote = remote_url_eff or (req_origin if is_remote_host else "")
            # Pure ASCII JSON keeps the QR code low-density and avoids qrcode.min.js UTF-8 BOM issues
            qr_payload_json = json.dumps(
                {
                    "lan_url": qr_lan,
                    "remote_url": qr_remote,
                },
                ensure_ascii=True,
                separators=(",", ":"),
            )

    toast_messages = [
        {"message": str(m), "level": m.tags or "info"}
        for m in get_messages(request)
    ]

    return {
        "ui_lang": lang,
        "ui_dir": "rtl" if is_rtl else "ltr",
        "is_rtl": is_rtl,
        "t": strings,
        "factory_name": factory_name,
        "lan_server_url": lan_url_eff,
        "remote_server_url": remote_url_eff,
        "trello_ready": trello_ready,
        "ws_settings": ws,
        "qr_payload_json": qr_payload_json,
        "global_projects": global_projects,
        "is_admin_role": is_admin_role,
        "can_manage_projects": can_manage_projects,
        "can_manage_attendance": can_manage_attendance,
        "can_log_updates": can_log_updates,
        "can_edit_updates": can_edit_updates,
        "can_access_reports": can_access_reports,
        "can_view_team": can_view_team,
        "initial_toasts_json": json.dumps(toast_messages),
    }
