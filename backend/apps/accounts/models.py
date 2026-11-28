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


class WorkspaceSettings(models.Model):
    """
    Singleton workspace configuration managed directly from the Web Dashboard
    (no Django Admin or manual .env editing required).
    """

    factory_name = models.CharField(max_length=150, blank=True, default="")
    lan_server_url = models.CharField(max_length=255, blank=True, default="")
    remote_server_url = models.CharField(max_length=255, blank=True, default="")

    # Telegram Bot Integration
    telegram_bot_token = models.CharField(max_length=200, blank=True, default="")
    telegram_group_chat_id = models.CharField(max_length=100, blank=True, default="")

    # Trello Two-Way Sync Integration
    trello_enabled = models.BooleanField(default=False)
    trello_api_key = models.CharField(max_length=128, blank=True, default="")
    trello_api_token = models.CharField(max_length=256, blank=True, default="")
    trello_board_id = models.CharField(max_length=64, blank=True, default="")
    trello_board_name = models.CharField(max_length=150, blank=True, default="")
    trello_list_id = models.CharField(max_length=64, blank=True, default="")
    trello_list_name = models.CharField(max_length=150, blank=True, default="")
    trello_auto_sync = models.BooleanField(default=False)

    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        verbose_name = "Workspace Settings"
        verbose_name_plural = "Workspace Settings"

    @classmethod
    def get_solo(cls) -> "WorkspaceSettings":
        from django.conf import settings as dj_settings

        obj, created = cls.objects.get_or_create(
            pk=1,
            defaults={
                "factory_name": getattr(dj_settings, "FACTORY_NAME", "Industrial Projects & Maintenance"),
                "lan_server_url": getattr(dj_settings, "LAN_SERVER_URL", ""),
                "remote_server_url": getattr(dj_settings, "REMOTE_SERVER_URL", ""),
                "telegram_bot_token": getattr(dj_settings, "TELEGRAM_BOT_TOKEN", ""),
                "telegram_group_chat_id": getattr(dj_settings, "TELEGRAM_GROUP_CHAT_ID", ""),
            },
        )
        return obj

    @property
    def effective_factory_name(self) -> str:
        from django.conf import settings as dj_settings

        return (self.factory_name or getattr(dj_settings, "FACTORY_NAME", "Factory Ops")).strip()

    @property
    def effective_lan_url(self) -> str:
        from django.conf import settings as dj_settings

        return (self.lan_server_url or getattr(dj_settings, "LAN_SERVER_URL", "")).strip().rstrip("/")

    @property
    def effective_remote_url(self) -> str:
        from django.conf import settings as dj_settings

        return (self.remote_server_url or getattr(dj_settings, "REMOTE_SERVER_URL", "")).strip().rstrip("/")

    @property
    def effective_telegram_token(self) -> str:
        from django.conf import settings as dj_settings

        return (self.telegram_bot_token or getattr(dj_settings, "TELEGRAM_BOT_TOKEN", "")).strip()

    @property
    def effective_telegram_chat_id(self) -> str:
        from django.conf import settings as dj_settings

        return (self.telegram_group_chat_id or getattr(dj_settings, "TELEGRAM_GROUP_CHAT_ID", "")).strip()

    @property
    def is_trello_ready(self) -> bool:
        return bool(
            self.trello_enabled
            and self.trello_api_key.strip()
            and self.trello_api_token.strip()
            and self.trello_list_id.strip()
        )

