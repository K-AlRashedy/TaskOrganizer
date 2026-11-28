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
        UPDATE_CREATED = "UPDATE_CREATED", "Field Update Created"
        UPDATE_DELETED = "UPDATE_DELETED", "Field Update Deleted"
        COMMENT_CREATED = "COMMENT_CREATED", "Comment Created"
        ATTENDANCE_SAVED = "ATTENDANCE_SAVED", "Attendance Roster Saved"
        TEAM_UPDATED = "TEAM_UPDATED", "Team Updated"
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
    actor_name = models.CharField(max_length=150, blank=True, default="")
    project_id_ref = models.PositiveBigIntegerField(null=True, blank=True, db_index=True)
    project_code = models.CharField(max_length=32, blank=True, default="")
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
    """Tracks each user's read cursor across web and mobile sessions."""

    user = models.OneToOneField(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="notification_state",
    )
    last_read_id = models.BigIntegerField(default=0)
    updated_at = models.DateTimeField(auto_now=True)

    def __str__(self) -> str:
        return f"NotificationState({self.user_id}, last_read={self.last_read_id})"
