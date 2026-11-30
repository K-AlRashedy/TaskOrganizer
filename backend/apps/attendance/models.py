from django.conf import settings
from django.db import models


class DailyAttendance(models.Model):
    class Status(models.TextChoices):
        PRESENT = "PRESENT", "Present"
        ABSENT = "ABSENT", "Absent"
        LEAVE = "LEAVE", "Leave"

    client_uuid = models.UUIDField(unique=True, null=True, blank=True)
    date = models.DateField(db_index=True)
    technician = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="attendance_records",
    )
    status = models.CharField(
        max_length=15,
        choices=Status.choices,
        default=Status.PRESENT,
        db_index=True,
    )
    check_in_time = models.TimeField(null=True, blank=True)
    assigned_project = models.ForeignKey(
        "projects.Project",
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="attendance_assignments",
    )
    assigned_projects = models.ManyToManyField(
        "projects.Project",
        blank=True,
        related_name="daily_attendance_records",
    )
    assigned_task_note = models.CharField(max_length=255, blank=True)
    notes = models.TextField(blank=True)
    recorded_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="recorded_attendances",
    )
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        unique_together = ("date", "technician")
        ordering = ["-date", "technician__first_name", "technician__username"]
        verbose_name = "Daily Attendance"
        verbose_name_plural = "Daily Attendance Records"

    def __str__(self) -> str:
        return f"{self.date} — {self.technician.display_name} ({self.get_status_display()})"
