import re
from typing import Any

from django.db import transaction
from django.db.models import Max
from django.utils import timezone

from apps.accounts.models import User
from apps.notifications.models import SystemNotification, UserNotificationState
from apps.notifications.service import emit_notification, serialize_mute_preferences
from apps.projects.models import Project, ProjectUpdate

from .models import ChatMembership, ChatMessage, ChatRoom

TEAM_GROUP_SLUG = "team-general"
MENTION_RE = re.compile(r"@([A-Za-z0-9_.-]+)")


def ensure_team_group_room(for_user: User | None = None) -> ChatRoom:
    """Ensure the global Team Group Chat exists and includes the current user (and all active users)."""
    room, _ = ChatRoom.objects.get_or_create(
        slug=TEAM_GROUP_SLUG,
        defaults={
            "room_type": ChatRoom.RoomType.GROUP,
            "name": "مجموعة الفريق العامة — Team Group",
        },
    )
    if for_user is not None and getattr(for_user, "is_authenticated", False):
        ChatMembership.objects.get_or_create(room=room, user=for_user)
    return room


def get_or_create_direct_room(user_a: User, user_b: User) -> ChatRoom:
    """Idempotently create or fetch a private 1-on-1 DM room between two users."""
    lo, hi = sorted([user_a.pk, user_b.pk])
    dkey = f"dm:{lo}:{hi}"
    with transaction.atomic():
        room, _ = ChatRoom.objects.get_or_create(
            direct_key=dkey,
            defaults={
                "room_type": ChatRoom.RoomType.DIRECT,
                "name": "",
            },
        )
        ChatMembership.objects.get_or_create(room=room, user=user_a)
        ChatMembership.objects.get_or_create(room=room, user=user_b)
    return room


def user_can_access_room(user: User, room: ChatRoom) -> bool:
    if room.room_type == ChatRoom.RoomType.GROUP:
        ChatMembership.objects.get_or_create(room=room, user=user)
        return True
    return ChatMembership.objects.filter(room=room, user=user).exists()


def _abs_url(request, field) -> str:
    if not field:
        return ""
    try:
        url = field.url
    except Exception:
        return ""
    if request is not None:
        return request.build_absolute_uri(url)
    return url


def serialize_message(msg: ChatMessage, request=None) -> dict[str, Any]:
    ref_proj = None
    if msg.referenced_project_id and msg.referenced_project:
        p = msg.referenced_project
        ref_proj = {
            "id": p.pk,
            "code": p.code,
            "title": p.title,
            "status": p.status,
            "progress_percent": p.progress_percent,
        }

    ref_upd = None
    if msg.referenced_update_id and msg.referenced_update:
        u = msg.referenced_update
        ref_upd = {
            "id": u.pk,
            "project_id": u.project_id,
            "project_code": u.project.code if u.project_id else "",
            "project_title": u.project.title if u.project_id else "",
            "update_type": u.update_type,
            "author_name": u.author.display_name if u.author_id else "",
            "description": (u.description or "")[:180],
        }
        if ref_proj is None and u.project_id:
            ref_proj = {
                "id": u.project_id,
                "code": u.project.code,
                "title": u.project.title,
                "status": u.project.status,
                "progress_percent": u.project.progress_percent,
            }

    reply_payload = None
    if msg.reply_to_id and msg.reply_to:
        r = msg.reply_to
        reply_payload = {
            "id": r.pk,
            "sender_name": r.sender.display_name if r.sender_id else "",
            "body": (r.body or ("📷 Photo" if r.image else ""))[:120],
        }

    return {
        "id": msg.pk,
        "room_id": msg.room_id,
        "sender_id": msg.sender_id,
        "sender_username": msg.sender.username if msg.sender_id else "",
        "sender_name": msg.sender.display_name if msg.sender_id else "",
        "sender_role": msg.sender.role if msg.sender_id else "",
        "body": msg.body,
        "image_url": _abs_url(request, msg.image),
        "referenced_project": ref_proj,
        "referenced_update": ref_upd,
        "reply_to": reply_payload,
        "mentioned_usernames": [u.username for u in msg.mentioned_users.all()],
        "created_at": msg.created_at.isoformat(),
    }


def serialize_room_for_user(room: ChatRoom, user: User, request=None) -> dict[str, Any]:
    membership, _ = ChatMembership.objects.get_or_create(room=room, user=user)
    last_msg = (
        room.messages.select_related("sender", "referenced_project", "referenced_update")
        .order_by("-id")
        .first()
    )
    unread_count = (
        room.messages.filter(id__gt=membership.last_read_message_id)
        .exclude(sender=user)
        .count()
    )

    other_user = None
    if room.room_type == ChatRoom.RoomType.DIRECT:
        other_m = (
            room.memberships.select_related("user")
            .exclude(user=user)
            .first()
        )
        if other_m:
            other_user = {
                "id": other_m.user_id,
                "username": other_m.user.username,
                "display_name": other_m.user.display_name,
                "role": other_m.user.role,
                "job_title": other_m.user.job_title,
            }

    display_title_ar = (
        "جروب الفريق العام"
        if room.room_type == ChatRoom.RoomType.GROUP
        else (other_user["display_name"] if other_user else "محادثة خاصة")
    )
    display_title_en = (
        "Team Group Chat"
        if room.room_type == ChatRoom.RoomType.GROUP
        else (other_user["display_name"] if other_user else "Private Chat")
    )

    last_preview = ""
    if last_msg is not None:
        if last_msg.body:
            last_preview = last_msg.body.replace("\n", " ")[:90]
        elif last_msg.referenced_update_id:
            last_preview = "📌 تحديث ميداني"
        elif last_msg.referenced_project_id:
            last_preview = f"📁 {last_msg.referenced_project.code}"
        elif last_msg.image:
            last_preview = "📷 صورة"

    members_count = (
        User.objects.filter(is_active=True).count()
        if room.room_type == ChatRoom.RoomType.GROUP
        else room.memberships.count()
    )

    return {
        "id": room.pk,
        "room_type": room.room_type,
        "title_ar": display_title_ar,
        "title_en": display_title_en,
        "other_user": other_user,
        "members_count": members_count,
        "is_muted": membership.is_muted,
        "unread_count": unread_count,
        "last_message_id": last_msg.pk if last_msg else 0,
        "last_message_sender": last_msg.sender.display_name if last_msg and last_msg.sender_id else "",
        "last_message_preview": last_preview,
        "last_message_at": (
            last_msg.created_at.isoformat() if last_msg else room.last_message_at.isoformat()
        ),
    }


def list_rooms_payload(user: User, request=None) -> dict[str, Any]:
    group_room = ensure_team_group_room(for_user=user)
    dm_rooms = list(
        ChatRoom.objects.filter(
            room_type=ChatRoom.RoomType.DIRECT,
            memberships__user=user,
        )
        .distinct()
        .order_by("-last_message_at", "-id")
    )

    # Pinned Team Group first, then Private DMs by recency
    ordered_rooms = [group_room, *dm_rooms]
    serialized = [serialize_room_for_user(r, user, request=request) for r in ordered_rooms]
    total_unread = sum(r["unread_count"] for r in serialized)

    state, _ = UserNotificationState.objects.get_or_create(user=user)
    colleagues = [
        {
            "id": u.pk,
            "username": u.username,
            "display_name": u.display_name,
            "role": u.role,
            "job_title": u.job_title,
        }
        for u in User.objects.filter(is_active=True).exclude(pk=user.pk).order_by("first_name", "username")
    ]

    return {
        "total_unread": total_unread,
        "mute_preferences": serialize_mute_preferences(state),
        "rooms": serialized,
        "team_members": colleagues,
    }


def create_chat_message(
    *,
    room: ChatRoom,
    sender: User,
    body: str = "",
    image=None,
    referenced_project: Project | None = None,
    referenced_update: ProjectUpdate | None = None,
    reply_to: ChatMessage | None = None,
) -> ChatMessage:
    clean_body = (body or "").strip()
    if referenced_update is not None and referenced_project is None:
        referenced_project = referenced_update.project

    with transaction.atomic():
        msg = ChatMessage.objects.create(
            room=room,
            sender=sender,
            body=clean_body,
            image=image,
            referenced_project=referenced_project,
            referenced_update=referenced_update,
            reply_to=reply_to if (reply_to and reply_to.room_id == room.pk) else None,
        )
        # Parse @username mentions
        usernames = set(MENTION_RE.findall(clean_body))
        if usernames:
            mentioned = list(User.objects.filter(username__in=usernames, is_active=True))
            if mentioned:
                msg.mentioned_users.set(mentioned)

        room.last_message_at = timezone.now()
        room.save(update_fields=["last_message_at"])

        membership, _ = ChatMembership.objects.get_or_create(room=room, user=sender)
        if msg.pk > membership.last_read_message_id:
            membership.last_read_message_id = msg.pk
            membership.save(update_fields=["last_read_message_id"])

    # Build human-readable notification preview
    preview = clean_body.replace("\n", " ")[:160]
    if not preview:
        if referenced_update is not None:
            preview = f"أشار إلى تحديث على [{referenced_update.project.code}]"
        elif referenced_project is not None:
            preview = f"أشار إلى مشروع [{referenced_project.code}] {referenced_project.title}"
        elif image:
            preview = "أرسل صورة"

    preview_en = clean_body.replace("\n", " ")[:160]
    if not preview_en:
        if referenced_update is not None:
            preview_en = f"Referenced update on [{referenced_update.project.code}]"
        elif referenced_project is not None:
            preview_en = f"Referenced project [{referenced_project.code}] {referenced_project.title}"
        elif image:
            preview_en = "Sent a photo"

    if room.room_type == ChatRoom.RoomType.GROUP:
        emit_notification(
            event_type=SystemNotification.EventType.CHAT_GROUP,
            title_ar=f"جروب الفريق • {sender.display_name}",
            title_en=f"Team Group • {sender.display_name}",
            body_ar=preview,
            body_en=preview_en,
            actor=sender,
            actor_name=sender.display_name,
            recipient=None,  # Broadcast to all active users (sender & muted users filtered automatically)
            project_id=referenced_project.pk if referenced_project else None,
            project_code=referenced_project.code if referenced_project else "",
            chat_room_id=room.pk,
            link_url=f"/chat/?room={room.pk}",
        )
    else:
        other_membership = room.memberships.select_related("user").exclude(user=sender).first()
        if other_membership is not None:
            emit_notification(
                event_type=SystemNotification.EventType.CHAT_DIRECT,
                title_ar=f"رسالة خاصة من {sender.display_name}",
                title_en=f"Message from {sender.display_name}",
                body_ar=preview,
                body_en=preview_en,
                actor=sender,
                actor_name=sender.display_name,
                recipient=other_membership.user,  # Strictly private to this recipient!
                project_id=referenced_project.pk if referenced_project else None,
                project_code=referenced_project.code if referenced_project else "",
                chat_room_id=room.pk,
                link_url=f"/chat/?room={room.pk}",
            )

    return msg


def mark_room_read(room: ChatRoom, user: User) -> int:
    latest_id = room.messages.aggregate(m=Max("id"))["m"] or 0
    membership, _ = ChatMembership.objects.get_or_create(room=room, user=user)
    if latest_id > membership.last_read_message_id:
        membership.last_read_message_id = latest_id
        membership.save(update_fields=["last_read_message_id"])
    return membership.last_read_message_id


def get_reference_options_payload(user: User) -> dict[str, Any]:
    from apps.projects.views import _visible_projects_for_user

    projects_qs = _visible_projects_for_user(user).order_by("-updated_at")[:40]
    projects = [
        {
            "id": p.pk,
            "code": p.code,
            "title": p.title,
            "status": p.status,
            "progress_percent": p.progress_percent,
        }
        for p in projects_qs
    ]
    updates_qs = (
        ProjectUpdate.objects.filter(project__in=projects_qs)
        .select_related("project", "author")
        .order_by("-happened_at", "-id")[:25]
    )
    updates = [
        {
            "id": u.pk,
            "project_id": u.project_id,
            "project_code": u.project.code,
            "project_title": u.project.title,
            "update_type": u.update_type,
            "author_name": u.author.display_name,
            "description": (u.description or "").replace("\n", " ")[:140],
            "happened_at": u.happened_at.isoformat(),
        }
        for u in updates_qs
    ]
    users = [
        {
            "id": u.pk,
            "username": u.username,
            "display_name": u.display_name,
            "role": u.role,
        }
        for u in User.objects.filter(is_active=True).order_by("first_name", "username")
    ]
    return {
        "projects": projects,
        "updates": updates,
        "users": users,
    }
