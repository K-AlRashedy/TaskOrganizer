from django.contrib.auth.models import AbstractUser
from django.db import models


class User(AbstractUser):
    class Role(models.TextChoices):
        ADMIN = "ADMIN", "Admin"
        ENGINEER = "ENGINEER", "Projects & Maintenance Lead"
        TECHNICIAN = "TECHNICIAN", "Technician"
        MANAGER = "MANAGER", "Department Manager"

    class Language(models.TextChoices):
        AR = "ar", "العربية"
        EN = "en", "English"

    role = models.CharField(
        max_length=20,
        choices=Role.choices,
        default=Role.TECHNICIAN,
        db_index=True,
    )
    job_title = models.CharField(max_length=120, blank=True)
    phone = models.CharField(max_length=32, blank=True)
    telegram_chat_id = models.CharField(max_length=64, blank=True)
    preferred_language = models.CharField(
        max_length=5,
        choices=Language.choices,
        default=Language.AR,
    )
    is_active_field_member = models.BooleanField(
        default=True,
        help_text="Controls inclusion in the Daily Attendance Roster.",
    )

    class Meta:
        ordering = ["first_name", "last_name", "username"]
        verbose_name = "Team Member"
        verbose_name_plural = "Team Members"

    def save(self, *args, **kwargs):
        if self.is_superuser and self.role != self.Role.ADMIN:
            self.role = self.Role.ADMIN
        super().save(*args, **kwargs)

    @property
    def display_name(self) -> str:
        full = self.get_full_name().strip()
        return full if full else self.username

    @property
    def is_admin_role(self) -> bool:
        return bool(self.is_superuser or self.role == self.Role.ADMIN)

    @property
    def is_engineer_role(self) -> bool:
        return self.role == self.Role.ENGINEER

    @property
    def is_technician_role(self) -> bool:
        return self.role == self.Role.TECHNICIAN

    @property
    def is_manager_role(self) -> bool:
        return self.role == self.Role.MANAGER

    def __str__(self) -> str:
        title = f" — {self.job_title}" if self.job_title else ""
        return f"{self.display_name}{title}"
