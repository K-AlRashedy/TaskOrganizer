"""
Trello REST API Integration Service
Supports testing credentials, loading open Boards & Lists, syncing Projects -> Trello cards,
and importing Trello List cards -> Projects (idempotent via trello_card_id).
"""
import logging

import requests

logger = logging.getLogger(__name__)

TRELLO_API_BASE = "https://api.trello.com/1"


def fetch_trello_boards_and_lists(
    api_key: str,
    api_token: str,
    timeout: int = 12,
) -> tuple[bool, list[dict], str]:
    """
    Validate Trello API Key + Token and return open boards with their open lists.
    Returns (ok, boards_list, message).
    """
    key = (api_key or "").strip()
    token = (api_token or "").strip()
    if not key or not token:
        return False, [], "Trello API Key and Token are required."

    try:
        resp = requests.get(
            f"{TRELLO_API_BASE}/members/me/boards",
            params={
                "key": key,
                "token": token,
                "filter": "open",
                "fields": "id,name,url",
                "lists": "open",
                "list_fields": "id,name",
            },
            timeout=timeout,
        )
        if not resp.ok:
            return False, [], f"Trello API error ({resp.status_code}): {resp.text[:180]}"
        boards = resp.json() or []
        parsed = []
        for b in boards:
            parsed.append(
                {
                    "id": b.get("id", ""),
                    "name": b.get("name", ""),
                    "url": b.get("url", ""),
                    "lists": [
                        {"id": lst.get("id", ""), "name": lst.get("name", "")}
                        for lst in (b.get("lists") or [])
                    ],
                }
            )
        return True, parsed, f"Connected! Found {len(parsed)} open Trello board(s)."
    except requests.RequestException as exc:
        logger.warning("Trello connection test failed: %s", exc)
        return False, [], str(exc)


def _format_card_description(project) -> str:
    lines = [
        f"**Code:** {project.code}",
        f"**Location:** {project.location}",
        f"**Status:** {project.get_status_display()}",
        f"**Priority:** {project.get_priority_display()}",
        f"**Progress:** {project.progress_percent}%",
    ]
    if project.lead_engineer:
        lines.append(f"**Lead Engineer:** {project.lead_engineer.display_name}")
    if project.blocker_reason:
        lines.append(f"\n**Blocker / Hold Reason:**\n{project.blocker_reason}")
    if project.description:
        lines.append(f"\n**Technical Scope:**\n{project.description}")
    return "\n".join(lines)


def sync_project_to_trello(project, ws=None, timeout: int = 12) -> tuple[bool, str]:
    """
    Create or update a Trello card representing this Project.
    Saves trello_card_id and trello_card_url back onto the Project.
    """
    from apps.accounts.models import WorkspaceSettings

    ws = ws or WorkspaceSettings.get_solo()
    if not ws.is_trello_ready:
        return False, "Trello integration is not enabled or missing API Key / Token / List ID."

    auth_params = {
        "key": ws.trello_api_key.strip(),
        "token": ws.trello_api_token.strip(),
    }
    card_payload = {
        "name": f"[{project.code}] {project.title}",
        "desc": _format_card_description(project),
        "idList": ws.trello_list_id.strip(),
    }
    if project.target_date:
        card_payload["due"] = f"{project.target_date.isoformat()}T12:00:00.000Z"

    try:
        if project.trello_card_id:
            resp = requests.put(
                f"{TRELLO_API_BASE}/cards/{project.trello_card_id}",
                params=auth_params,
                json=card_payload,
                timeout=timeout,
            )
            if resp.status_code == 404:
                # Card was deleted on Trello — recreate it cleanly
                project.trello_card_id = ""
                resp = requests.post(
                    f"{TRELLO_API_BASE}/cards",
                    params=auth_params,
                    json=card_payload,
                    timeout=timeout,
                )
        else:
            resp = requests.post(
                f"{TRELLO_API_BASE}/cards",
                params=auth_params,
                json=card_payload,
                timeout=timeout,
            )

        if not resp.ok:
            return False, f"Trello sync error ({resp.status_code}): {resp.text[:180]}"

        data = resp.json() or {}
        card_id = data.get("id", "")
        card_url = data.get("shortUrl") or data.get("url") or ""
        if card_id:
            project.trello_card_id = card_id
            project.trello_card_url = card_url
            project.save(update_fields=["trello_card_id", "trello_card_url", "updated_at"])
        return True, f"Synced [{project.code}] to Trello."
    except requests.RequestException as exc:
        logger.warning("Trello sync failed for project %s: %s", project.code, exc)
        return False, str(exc)


def sync_all_projects_to_trello(projects_qs, ws=None) -> tuple[int, int, str]:
    """Sync all given projects to Trello. Returns (synced_count, failed_count, last_error)."""
    from apps.accounts.models import WorkspaceSettings

    ws = ws or WorkspaceSettings.get_solo()
    if not ws.is_trello_ready:
        return 0, 0, "Trello integration is not configured yet."

    synced = 0
    failed = 0
    last_err = ""
    for proj in projects_qs:
        ok, msg = sync_project_to_trello(proj, ws=ws)
        if ok:
            synced += 1
        else:
            failed += 1
            last_err = msg
    return synced, failed, last_err


def import_cards_from_trello(actor_user, ws=None, timeout: int = 12) -> tuple[bool, int, int, str]:
    """
    Import open cards from the configured Trello List into Projects (idempotent by trello_card_id).
    Returns (ok, created_count, updated_count, message).
    """
    from apps.accounts.models import WorkspaceSettings
    from apps.projects.models import Project

    ws = ws or WorkspaceSettings.get_solo()
    if not ws.is_trello_ready:
        return False, 0, 0, "Trello integration is not enabled or missing List ID."

    try:
        resp = requests.get(
            f"{TRELLO_API_BASE}/lists/{ws.trello_list_id.strip()}/cards",
            params={
                "key": ws.trello_api_key.strip(),
                "token": ws.trello_api_token.strip(),
                "fields": "id,name,desc,due,shortUrl,url",
            },
            timeout=timeout,
        )
        if not resp.ok:
            return False, 0, 0, f"Trello import error ({resp.status_code}): {resp.text[:180]}"

        cards = resp.json() or []
        created_c = 0
        updated_c = 0
        for card in cards:
            cid = (card.get("id") or "").strip()
            name = (card.get("name") or "").strip()
            if not cid or not name:
                continue
            desc = (card.get("desc") or "").strip()
            url = card.get("shortUrl") or card.get("url") or ""
            due_raw = card.get("due") or ""
            target_date = None
            if len(due_raw) >= 10:
                import datetime

                try:
                    target_date = datetime.date.fromisoformat(due_raw[:10])
                except ValueError:
                    target_date = None

            existing = Project.objects.filter(trello_card_id=cid).first()
            if existing:
                if existing.trello_card_url != url:
                    existing.trello_card_url = url
                    existing.save(update_fields=["trello_card_url", "updated_at"])
                updated_c += 1
            else:
                Project.objects.create(
                    title=name[:200],
                    location=ws.trello_board_name or "Trello Board",
                    description=desc,
                    status=Project.Status.IN_PROGRESS,
                    priority=Project.Priority.MEDIUM,
                    target_date=target_date,
                    lead_engineer=actor_user,
                    created_by=actor_user,
                    trello_card_id=cid,
                    trello_card_url=url,
                )
                created_c += 1
        return True, created_c, updated_c, f"Imported {created_c} new project(s), matched {updated_c} existing."
    except requests.RequestException as exc:
        logger.warning("Trello import failed: %s", exc)
        return False, 0, 0, str(exc)
