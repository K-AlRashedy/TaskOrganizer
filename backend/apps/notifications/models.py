from django.conf import settings
from django.db import models


class SystemNotification(models.Model):
    """
    Global broadcast notification event delivered to every logged-in web browser
    and every installed mobile/tablet app via zero-cloud LAN/Tailscale polling.
    """

    class EventType(models.TextChoices):
        PROJECT_CREATED = "PROJECT_CREATED", "Project Created"
        PROJECT_UPDATED = "PROJECT_UPDATED", "Project Updated"
        PROJECT_DELETED = "PROJECT_DELETED", "Project Deleted"
        TASK_CREATED = "TASK_CREATED", "Task Created"
        TASK_UPDATED = "TASK_UPDATED", "Task Updated"
        TASK_DELETED = "TASK_DELETED", "Task Deleted"
        SIDE_TASK_CREATED = "SIDE_TASK_CREATED", "Side Task Created"
        SIDE_TASK_UPDATE = "SIDE_TASK_UPDATE", "Side Task Follow-up"
        UPDATE_CREATED = "UPDATE_CREATED", "Field Update Created"
        UPDATE_DELETED = "UPDATE_DELETED", "Field Update Deleted"
        COMMENT_CREATED = "COMMENT_CREATED", "Comment Created"
        ATTENDANCE_SAVED = "ATTENDANCE_SAVED", "Attendance Roster Saved"
        TEAM_UPDATED = "TEAM_UPDATED", "Team Updated"
        CHAT_GROUP = "CHAT_GROUP", "Group Chat Message"
        CHAT_DIRECT = "CHAT_DIRECT", "Private Direct Message"
        DOC_VERSION_UPLOADED = "DOC_VERSION_UPLOADED", "Document Version Uploaded"
        DOC_APPROVED = "DOC_APPROVED", "Document Version Approved"
        DOC_CHANGES_REQUESTED = "DOC_CHANGES_REQUESTED", "Document Changes Requested"
        DOC_ANNOTATION = "DOC_ANNOTATION", "Document Annotation"
        SYSTEM = "SYSTEM", "System"

    event_type = models.CharField(
        max_length=32,
        choices=EventType.choices,
        default=EventType.SYSTEM,
        db_index=True,
    )
    actor = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="triggered_notifications",
    )
    recipient = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.CASCADE,
        related_name="direct_notifications",
        help_text="Null = broadcast to all logged-in users; set = strictly private to this recipient.",
    )
    actor_name = models.CharField(max_length=150, blank=True, default="")
    project_id_ref = models.PositiveBigIntegerField(null=True, blank=True, db_index=True)
    project_code = models.CharField(max_length=32, blank=True, default="")
    chat_room_id_ref = models.PositiveBigIntegerField(null=True, blank=True, db_index=True)
    title_ar = models.CharField(max_length=200)
    title_en = models.CharField(max_length=200)
    body_ar = models.TextField(blank=True, default="")
    body_en = models.TextField(blank=True, default="")
    link_url = models.CharField(max_length=255, blank=True, default="/dashboard/")
    created_at = models.DateTimeField(auto_now_add=True, db_index=True)

    class Meta:
        ordering = ["-id"]
        indexes = [
            models.Index(fields=["-id"]),
            models.Index(fields=["created_at"]),
        ]

    def __str__(self) -> str:
        return f"#{self.pk} [{self.event_type}] {self.title_en}"


class UserNotificationState(models.Model):
    """Tracks each user's read cursor and notification mute settings across web and mobile."""

    user = models.OneToOneField(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="notification_state",
    )
    last_read_id = models.BigIntegerField(default=0)
    mute_all_chat = models.BooleanField(default=False)
    mute_group_chat = models.BooleanField(default=False)
    mute_direct_chat = models.BooleanField(default=False)
    mute_system_alerts = models.BooleanField(default=False)
    updated_at = models.DateTimeField(auto_now=True)

    def __str__(self) -> str:
        return f"NotificationState({self.user_id}, last_read={self.last_read_id})"
