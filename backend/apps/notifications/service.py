import logging
import threading
from typing import Any

from django.db.models import Max

from .models import SystemNotification, UserNotificationState

logger = logging.getLogger(__name__)

_actor_local = threading.local()


def set_current_actor(user) -> None:
    if user is not None and getattr(user, "is_authenticated", False):
        _actor_local.user = user
    else:
        _actor_local.user = None


def get_current_actor():
    return getattr(_actor_local, "user", None)


def clear_current_actor() -> None:
    _actor_local.user = None


def emit_notification(
    *,
    event_type: str,
    title_ar: str,
    title_en: str,
    body_ar: str = "",
    body_en: str = "",
    actor=None,
    actor_name: str = "",
    project_id: int | None = None,
    project_code: str = "",
    link_url: str = "/dashboard/",
) -> SystemNotification | None:
    """Create a broadcast SystemNotification visible to every logged-in web & mobile client."""
    try:
        resolved_actor = actor if (actor is not None and getattr(actor, "is_authenticated", False)) else get_current_actor()
        resolved_name = (actor_name or "").strip()
        if not resolved_name and resolved_actor is not None:
            resolved_name = getattr(resolved_actor, "display_name", "") or getattr(resolved_actor, "username", "")
        return SystemNotification.objects.create(
            event_type=event_type,
            actor=resolved_actor,
            actor_name=resolved_name[:150],
            project_id_ref=project_id,
            project_code=(project_code or "")[:32],
            title_ar=title_ar[:200],
            title_en=title_en[:200],
            body_ar=(body_ar or "")[:500],
            body_en=(body_en or "")[:500],
            link_url=(link_url or "/dashboard/")[:255],
        )
    except Exception as exc:
        logger.warning("Failed to create SystemNotification (%s): %s", event_type, exc)
        return None


def serialize_notification(item: SystemNotification, last_read_id: int) -> dict[str, Any]:
    return {
        "id": item.pk,
        "event_type": item.event_type,
        "actor_id": item.actor_id,
        "actor_name": item.actor_name,
        "project_id": item.project_id_ref,
        "project_code": item.project_code,
        "title_ar": item.title_ar,
        "title_en": item.title_en,
        "body_ar": item.body_ar,
        "body_en": item.body_en,
        "link_url": item.link_url,
        "is_read": item.pk <= last_read_id,
        "created_at": item.created_at.isoformat(),
    }


def get_notifications_payload(user, *, since_id: int = 0, limit: int = 25) -> dict[str, Any]:
    limit = max(1, min(limit, 60))
    state, _ = UserNotificationState.objects.get_or_create(user=user)
    latest_id = SystemNotification.objects.aggregate(m=Max("id"))["m"] or 0
    unread_count = SystemNotification.objects.filter(id__gt=state.last_read_id).count()

    if since_id > 0:
        # Return newly arrived items in chronological order (oldest-new -> newest)
        items = list(
            SystemNotification.objects.filter(id__gt=since_id).order_by("id")[:limit]
        )
    else:
        items = list(SystemNotification.objects.order_by("-id")[:limit])

    return {
        "latest_id": latest_id,
        "last_read_id": state.last_read_id,
        "unread_count": unread_count,
        "results": [serialize_notification(n, state.last_read_id) for n in items],
    }


def mark_notifications_read(user, *, up_to_id: int | None = None) -> dict[str, Any]:
    state, _ = UserNotificationState.objects.get_or_create(user=user)
    latest_id = SystemNotification.objects.aggregate(m=Max("id"))["m"] or 0
    target_id = latest_id if up_to_id is None else min(int(up_to_id), latest_id)
    if target_id > state.last_read_id:
        state.last_read_id = target_id
        state.save(update_fields=["last_read_id", "updated_at"])
    unread_count = SystemNotification.objects.filter(id__gt=state.last_read_id).count()
    return {
        "latest_id": latest_id,
        "last_read_id": state.last_read_id,
        "unread_count": unread_count,
    }
