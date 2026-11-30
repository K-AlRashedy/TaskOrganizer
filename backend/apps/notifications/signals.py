from typing import Any

from django.db.models.signals import post_delete, post_save
from django.dispatch import receiver

from apps.projects.models import (
    Project,
    ProjectUpdate,
    SideTask,
    SideTaskUpdate,
    Task,
    UpdateComment,
)

from .models import SystemNotification
from .service import emit_notification, get_current_actor

PROJECT_STATUS_AR = {
    "NEW": "جديد",
    "IN_PROGRESS": "قيد التنفيذ",
    "WAITING_PARTS": "بانتظار قطع غيار",
    "WAITING_DECISION": "بانتظار قرار",
    "COMPLETED": "مكتمل",
    "CANCELLED": "ملغي",
}

TASK_STATUS_AR = {
    "TODO": "لم تبدأ",
    "IN_PROGRESS": "قيد التنفيذ",
    "BLOCKED": "متوقفة",
    "DONE": "منجزة",
}

UPDATE_TYPE_AR = {
    "PROGRESS": "تقدم عمل",
    "ISSUE": "عطل / مشكلة",
    "PARTS_REQUEST": "طلب قطع غيار",
    "MILESTONE": "إنجاز رئيسي",
    "SAFETY": "سلامة مهنية",
    "HANDOVER": "تسليم",
}

_INTERNAL_PROJECT_UPDATE_FIELDS = frozenset(
    {"progress_percent", "updated_at", "trello_card_id", "trello_card_url"}
)


def _actor_label(fallback_user=None) -> tuple[Any, str]:
    actor = get_current_actor() or fallback_user
    if actor is not None and getattr(actor, "is_authenticated", True):
        return actor, getattr(actor, "display_name", "") or getattr(actor, "username", "")
    return None, ""


@receiver(post_save, sender=Project, dispatch_uid="notif_project_saved")
def on_project_saved(sender, instance: Project, created: bool, update_fields=None, **kwargs):
    # Only notify when a brand-new project is created (avoid edit spam)
    if not created:
        return

    actor, actor_name = _actor_label(instance.created_by)
    by_ar = f"بواسطة {actor_name} • " if actor_name else ""
    by_en = f"By {actor_name} • " if actor_name else ""

    emit_notification(
        event_type=SystemNotification.EventType.PROJECT_CREATED,
        title_ar=f"مشروع جديد [{instance.code}]",
        title_en=f"New Project [{instance.code}]",
        body_ar=f"{by_ar}{instance.title} ({instance.location})",
        body_en=f"{by_en}{instance.title} ({instance.location})",
        actor=actor,
        actor_name=actor_name,
        project_id=instance.pk,
        project_code=instance.code,
        link_url=f"/projects/{instance.pk}/",
    )


@receiver(post_save, sender=Task, dispatch_uid="notif_task_saved")
def on_task_saved(sender, instance: Task, created: bool, **kwargs):
    # Only notify when a new task is created — DO NOT broadcast on status toggles or edits
    if not created:
        return
    actor, actor_name = _actor_label(instance.created_by)
    by_ar = f"بواسطة {actor_name} • " if actor_name else ""
    by_en = f"By {actor_name} • " if actor_name else ""
    code = instance.project.code if instance.project_id else ""

    emit_notification(
        event_type=SystemNotification.EventType.TASK_CREATED,
        title_ar=f"مهمة جديدة في [{code}]",
        title_en=f"New Task in [{code}]",
        body_ar=f"{by_ar}{instance.title}",
        body_en=f"{by_en}{instance.title}",
        actor=actor,
        actor_name=actor_name,
        project_id=instance.project_id,
        project_code=code,
        link_url=f"/projects/{instance.project_id}/",
    )


@receiver(post_save, sender=ProjectUpdate, dispatch_uid="notif_update_saved")
def on_update_saved(sender, instance: ProjectUpdate, created: bool, **kwargs):
    if not created:
        return
    actor = instance.author
    actor_name = getattr(actor, "display_name", "") or getattr(actor, "username", "")
    code = instance.project.code if instance.project_id else ""
    type_ar = UPDATE_TYPE_AR.get(instance.update_type, instance.update_type)
    type_en = instance.get_update_type_display()
    snippet = (instance.description or "").strip().replace("\n", " ")[:180]
    emit_notification(
        event_type=SystemNotification.EventType.UPDATE_CREATED,
        title_ar=f"{type_ar} • [{code}]",
        title_en=f"{type_en} • [{code}]",
        body_ar=f"{actor_name}: {snippet}",
        body_en=f"{actor_name}: {snippet}",
        actor=actor,
        actor_name=actor_name,
        project_id=instance.project_id,
        project_code=code,
        link_url=f"/projects/{instance.project_id}/",
    )


@receiver(post_save, sender=SideTask, dispatch_uid="notif_side_task_saved")
def on_side_task_saved(sender, instance: SideTask, created: bool, **kwargs):
    if not created:
        return
    actor, actor_name = _actor_label(instance.created_by)
    by_ar = f"بواسطة {actor_name} • " if actor_name else ""
    by_en = f"By {actor_name} • " if actor_name else ""
    src = f" ({instance.source})" if instance.source else ""
    emit_notification(
        event_type=SystemNotification.EventType.SIDE_TASK_CREATED,
        title_ar=f"مهمة جانبية جديدة [{instance.code}]",
        title_en=f"New Side Task [{instance.code}]",
        body_ar=f"{by_ar}{instance.title}{src}",
        body_en=f"{by_en}{instance.title}{src}",
        actor=actor,
        actor_name=actor_name,
        link_url="/side-tasks/",
    )


@receiver(post_save, sender=SideTaskUpdate, dispatch_uid="notif_side_task_update_saved")
def on_side_task_update_saved(sender, instance: SideTaskUpdate, created: bool, **kwargs):
    if not created:
        return
    actor = instance.author
    actor_name = getattr(actor, "display_name", "") or getattr(actor, "username", "")
    code = instance.side_task.code if instance.side_task_id else ""
    snippet = (instance.body or "").strip().replace("\n", " ")[:180]
    emit_notification(
        event_type=SystemNotification.EventType.SIDE_TASK_UPDATE,
        title_ar=f"متابعة مهمة جانبية [{code}]",
        title_en=f"Side Task Follow-up [{code}]",
        body_ar=f"{actor_name}: {snippet}",
        body_en=f"{actor_name}: {snippet}",
        actor=actor,
        actor_name=actor_name,
        link_url="/side-tasks/",
    )


@receiver(post_save, sender=UpdateComment, dispatch_uid="notif_comment_saved")
def on_comment_saved(sender, instance: UpdateComment, created: bool, **kwargs):
    if not created:
        return
    # Notify only the update author (if different from commenter) rather than spamming everyone
    actor = instance.author
    actor_name = getattr(actor, "display_name", "") or getattr(actor, "username", "")
    upd = instance.update if instance.update_id else None
    if upd is None or upd.author_id == instance.author_id:
        return
    proj = upd.project if upd.project_id else None
    code = proj.code if proj else ""
    pid = proj.pk if proj else None
    snippet = (instance.body or "").strip().replace("\n", " ")[:180]
    emit_notification(
        event_type=SystemNotification.EventType.COMMENT_CREATED,
        title_ar=f"تعليق جديد على [{code}]",
        title_en=f"New Comment on [{code}]",
        body_ar=f"{actor_name}: {snippet}",
        body_en=f"{actor_name}: {snippet}",
        actor=actor,
        actor_name=actor_name,
        recipient=upd.author,
        project_id=pid,
        project_code=code,
        link_url=f"/projects/{pid}/" if pid else "/dashboard/",
    )
