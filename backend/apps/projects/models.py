import io
import logging
import os
import re

from django.conf import settings
from django.core.files.base import ContentFile
from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models, transaction
from django.db.models import Sum
from django.utils import timezone
from PIL import Image, ImageOps

logger = logging.getLogger(__name__)


def recalculate_project_progress(project_id: int) -> None:
    """Atomically recompute weighted progress_percent from child tasks unless manual_progress=True."""
    if not project_id:
        return
    with transaction.atomic():
        project = Project.objects.select_for_update().filter(pk=project_id).first()
        if project is None or project.manual_progress:
            return
        agg = project.tasks.aggregate(
            total_weight=Sum("weight"),
        )
        done_agg = project.tasks.filter(status=Task.Status.DONE).aggregate(
            done_weight=Sum("weight"),
        )
        total_weight = agg["total_weight"] or 0
        done_weight = done_agg["done_weight"] or 0
        new_progress = round((done_weight / total_weight) * 100) if total_weight > 0 else 0
        if project.progress_percent != new_progress:
            project.progress_percent = new_progress
            project.save(update_fields=["progress_percent", "updated_at"])


class Project(models.Model):
    class Category(models.TextChoices):
        PROJECT = "PROJECT", "Project"
        MAINTENANCE = "MAINTENANCE", "Maintenance"
        MODIFICATION = "MODIFICATION", "Modification"
        INSTALLATION = "INSTALLATION", "Installation"

    class Status(models.TextChoices):
        NEW = "NEW", "New"
        IN_PROGRESS = "IN_PROGRESS", "In Progress"
        WAITING_PARTS = "WAITING_PARTS", "Waiting Parts"
        WAITING_DECISION = "WAITING_DECISION", "Waiting Decision"
        COMPLETED = "COMPLETED", "Completed"
        CANCELLED = "CANCELLED", "Cancelled"

    class Priority(models.TextChoices):
        LOW = "LOW", "Low"
        MEDIUM = "MEDIUM", "Medium"
        HIGH = "HIGH", "High"
        URGENT = "URGENT", "Urgent"

    code = models.CharField(
        max_length=20,
        unique=True,
        blank=True,
        db_index=True,
        help_text="Auto-generated unique code (PRJ-YYYY-NNN).",
    )
    title = models.CharField(max_length=200)
    description = models.TextField(blank=True)
    location = models.CharField(
        max_length=150,
        db_index=True,
        help_text='e.g. "Assembly Line 2", "Oxide Ball Mill", "Workshop"',
    )
    category = models.CharField(
        max_length=20,
        choices=Category.choices,
        default=Category.PROJECT,
        db_index=True,
    )
    status = models.CharField(
        max_length=25,
        choices=Status.choices,
        default=Status.NEW,
        db_index=True,
    )
    priority = models.CharField(
        max_length=15,
        choices=Priority.choices,
        default=Priority.MEDIUM,
        db_index=True,
    )
    progress_percent = models.PositiveSmallIntegerField(
        default=0,
        validators=[MinValueValidator(0), MaxValueValidator(100)],
    )
    manual_progress = models.BooleanField(default=False)
    blocker_reason = models.TextField(
        blank=True,
        help_text="Required/highlighted when status is WAITING_PARTS or WAITING_DECISION.",
    )
    start_date = models.DateField(null=True, blank=True)
    target_date = models.DateField(null=True, blank=True, db_index=True)
    completed_at = models.DateTimeField(null=True, blank=True)
    trello_card_id = models.CharField(max_length=64, blank=True, default="", db_index=True)
    trello_card_url = models.URLField(max_length=500, blank=True, default="")

    lead_engineer = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="led_projects",
    )
    assigned_members = models.ManyToManyField(
        settings.AUTH_USER_MODEL,
        blank=True,
        related_name="assigned_projects",
    )
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="created_projects",
    )
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["-updated_at", "-created_at"]
        indexes = [
            models.Index(fields=["status", "priority"]),
            models.Index(fields=["target_date", "status"]),
        ]

    @classmethod
    def generate_next_code(cls) -> str:
        year = timezone.localdate().year
        prefix = f"PRJ-{year}-"
        existing = (
            cls.objects.filter(code__startswith=prefix)
            .values_list("code", flat=True)
        )
        max_seq = 0
        pattern = re.compile(rf"^{re.escape(prefix)}(\d+)$")
        for code in existing:
            match = pattern.match(code)
            if match:
                max_seq = max(max_seq, int(match.group(1)))
        return f"{prefix}{max_seq + 1:03d}"

    def save(self, *args, **kwargs):
        if self.status == self.Status.COMPLETED and self.completed_at is None:
            self.completed_at = timezone.now()
            if not self.manual_progress and self.progress_percent < 100 and not self.pk:
                self.progress_percent = 100
        elif self.status not in {self.Status.COMPLETED} and self.completed_at is not None:
            self.completed_at = None

        if not self.code:
            with transaction.atomic():
                self.code = self.generate_next_code()
                super().save(*args, **kwargs)
            return

        super().save(*args, **kwargs)

    @property
    def is_overdue(self) -> bool:
        if not self.target_date:
            return False
        if self.status in {self.Status.COMPLETED, self.Status.CANCELLED}:
            return False
        return self.target_date < timezone.localdate()

    def __str__(self) -> str:
        return f"[{self.code}] {self.title}"


class Task(models.Model):
    class Stage(models.TextChoices):
        DESIGN = "DESIGN", "Design"
        PROCUREMENT = "PROCUREMENT", "Procurement"
        FABRICATION = "FABRICATION", "Fabrication"
        INSTALLATION = "INSTALLATION", "Installation"
        TESTING = "TESTING", "Testing"
        OTHER = "OTHER", "Other"

    class Status(models.TextChoices):
        TODO = "TODO", "To Do"
        IN_PROGRESS = "IN_PROGRESS", "In Progress"
        BLOCKED = "BLOCKED", "Blocked"
        DONE = "DONE", "Done"

    client_uuid = models.UUIDField(unique=True, null=True, blank=True)
    project = models.ForeignKey(
        Project,
        on_delete=models.CASCADE,
        related_name="tasks",
    )
    title = models.CharField(max_length=200)
    description = models.TextField(blank=True)
    stage = models.CharField(
        max_length=20,
        choices=Stage.choices,
        default=Stage.OTHER,
        db_index=True,
    )
    status = models.CharField(
        max_length=20,
        choices=Status.choices,
        default=Status.TODO,
        db_index=True,
    )
    assigned_to = models.ManyToManyField(
        settings.AUTH_USER_MODEL,
        blank=True,
        related_name="assigned_tasks",
    )
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="created_tasks",
    )
    completed_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="completed_tasks",
    )
    due_date = models.DateField(null=True, blank=True)
    weight = models.PositiveSmallIntegerField(
        default=1,
        validators=[MinValueValidator(1), MaxValueValidator(100)],
    )
    order = models.PositiveIntegerField(default=0)
    completed_at = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["order", "id"]

    def save(self, *args, **kwargs):
        if self.status == self.Status.DONE and self.completed_at is None:
            self.completed_at = timezone.now()
        elif self.status != self.Status.DONE:
            if self.completed_at is not None:
                self.completed_at = None
            if self.completed_by_id is not None:
                self.completed_by = None
        super().save(*args, **kwargs)

    def __str__(self) -> str:
        return f"{self.project.code} — {self.title}"


class ProjectUpdate(models.Model):
    class UpdateType(models.TextChoices):
        PROGRESS = "PROGRESS", "Progress"
        ISSUE = "ISSUE", "Issue / Breakdown"
        PARTS_REQUEST = "PARTS_REQUEST", "Parts Request"
        MILESTONE = "MILESTONE", "Milestone"
        SAFETY = "SAFETY", "Safety"
        HANDOVER = "HANDOVER", "Handover"

    client_uuid = models.UUIDField(unique=True, null=True, blank=True)
    project = models.ForeignKey(
        Project,
        on_delete=models.CASCADE,
        related_name="updates",
    )
    task = models.ForeignKey(
        Task,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="updates",
    )
    author = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="project_updates",
    )
    update_type = models.CharField(
        max_length=20,
        choices=UpdateType.choices,
        default=UpdateType.PROGRESS,
        db_index=True,
    )
    description = models.TextField()
    location_note = models.CharField(max_length=200, blank=True)
    happened_at = models.DateTimeField(default=timezone.now, db_index=True)
    edited_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="edited_project_updates",
    )
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["-happened_at", "-created_at"]

    def __str__(self) -> str:
        return f"[{self.project.code}] {self.get_update_type_display()} by {self.author.display_name}"


class UpdatePhoto(models.Model):
    class PhotoTag(models.TextChoices):
        BEFORE = "BEFORE", "Before"
        DURING = "DURING", "During"
        AFTER = "AFTER", "After"
        DEFECT = "DEFECT", "Defect"
        DRAWING = "DRAWING", "Drawing"
        GENERAL = "GENERAL", "General"

    client_uuid = models.UUIDField(unique=True, null=True, blank=True)
    update = models.ForeignKey(
        ProjectUpdate,
        on_delete=models.CASCADE,
        related_name="photos",
    )
    image = models.ImageField(upload_to="updates/%Y/%m/")
    thumbnail = models.ImageField(upload_to="updates/thumbs/%Y/%m/", blank=True)
    photo_tag = models.CharField(
        max_length=20,
        choices=PhotoTag.choices,
        default=PhotoTag.GENERAL,
    )
    caption = models.CharField(max_length=255, blank=True)
    uploaded_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["uploaded_at", "id"]

    def _generate_thumbnail(self) -> None:
        if not self.image:
            return
        try:
            self.image.seek(0)
            with Image.open(self.image) as img:
                img = ImageOps.exif_transpose(img)
                if img.mode not in ("RGB", "RGBA"):
                    img = img.convert("RGB")
                img.thumbnail((420, 420), Image.Resampling.LANCZOS)
                buffer = io.BytesIO()
                img.save(buffer, format="WEBP", quality=78, method=4)
                buffer.seek(0)
                base_name = os.path.splitext(os.path.basename(self.image.name))[0]
                thumb_name = f"{base_name}_thumb.webp"
                self.thumbnail.save(thumb_name, ContentFile(buffer.read()), save=False)
            self.image.seek(0)
        except Exception as exc:
            logger.warning("Failed to generate thumbnail for UpdatePhoto %s: %s", self.pk, exc)

    def save(self, *args, **kwargs):
        if self.image and not self.thumbnail:
            self._generate_thumbnail()
        super().save(*args, **kwargs)

    def __str__(self) -> str:
        return f"Photo ({self.photo_tag}) for Update #{self.update_id}"


class UpdateComment(models.Model):
    client_uuid = models.UUIDField(unique=True, null=True, blank=True)
    update = models.ForeignKey(
        ProjectUpdate,
        on_delete=models.CASCADE,
        related_name="comments",
    )
    author = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="update_comments",
    )
    body = models.TextField()
    mentioned_users = models.ManyToManyField(
        settings.AUTH_USER_MODEL,
        blank=True,
        related_name="mentioned_in_comments",
    )
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["created_at", "id"]

    def __str__(self) -> str:
        return f"Comment by {self.author.display_name} on Update #{self.update_id}"


class SideTask(models.Model):
    """Standalone / side task not linked to any project."""

    class Status(models.TextChoices):
        TODO = "TODO", "To Do"
        IN_PROGRESS = "IN_PROGRESS", "In Progress"
        DONE = "DONE", "Done"
        CANCELLED = "CANCELLED", "Cancelled"

    class Priority(models.TextChoices):
        LOW = "LOW", "Low"
        MEDIUM = "MEDIUM", "Medium"
        HIGH = "HIGH", "High"
        URGENT = "URGENT", "Urgent"

    code = models.CharField(
        max_length=20,
        unique=True,
        blank=True,
        db_index=True,
        help_text="Auto-generated unique code (ST-YYYY-NNN).",
    )
    title = models.CharField(max_length=200)
    source = models.CharField(
        max_length=200,
        blank=True,
        help_text="Who requested or originated this side task.",
    )
    description = models.TextField(blank=True)
    what_happened = models.TextField(blank=True)
    status = models.CharField(
        max_length=20,
        choices=Status.choices,
        default=Status.TODO,
        db_index=True,
    )
    priority = models.CharField(
        max_length=15,
        choices=Priority.choices,
        default=Priority.MEDIUM,
        db_index=True,
    )
    progress_percent = models.PositiveSmallIntegerField(
        default=0,
        validators=[MinValueValidator(0), MaxValueValidator(100)],
    )
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="created_side_tasks",
    )
    assigned_to = models.ManyToManyField(
        settings.AUTH_USER_MODEL,
        blank=True,
        related_name="assigned_side_tasks",
    )
    completed_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="completed_side_tasks",
    )
    due_date = models.DateField(null=True, blank=True)
    completed_at = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["-updated_at", "-created_at"]

    @classmethod
    def generate_next_code(cls) -> str:
        year = timezone.localdate().year
        prefix = f"ST-{year}-"
        existing = cls.objects.filter(code__startswith=prefix).values_list("code", flat=True)
        max_seq = 0
        pattern = re.compile(rf"^{re.escape(prefix)}(\d+)$")
        for code in existing:
            match = pattern.match(code)
            if match:
                max_seq = max(max_seq, int(match.group(1)))
        return f"{prefix}{max_seq + 1:03d}"

    def save(self, *args, **kwargs):
        if self.progress_percent >= 100 and self.status not in {
            self.Status.DONE,
            self.Status.CANCELLED,
        }:
            self.status = self.Status.DONE
        if self.status == self.Status.DONE:
            self.progress_percent = 100
            if self.completed_at is None:
                self.completed_at = timezone.now()
        elif self.status != self.Status.DONE:
            if self.progress_percent >= 100:
                self.progress_percent = 0
            if self.completed_at is not None:
                self.completed_at = None
            if self.completed_by_id is not None:
                self.completed_by = None
        if not self.code:
            with transaction.atomic():
                self.code = self.generate_next_code()
                super().save(*args, **kwargs)
            return
        super().save(*args, **kwargs)

    def __str__(self) -> str:
        return f"[{self.code}] {self.title}"


class SideTaskUpdate(models.Model):
    """Follow-up log entry on a standalone SideTask."""

    side_task = models.ForeignKey(
        SideTask,
        on_delete=models.CASCADE,
        related_name="updates",
    )
    author = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="side_task_updates",
    )
    body = models.TextField()
    edited_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="edited_side_task_updates",
    )
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["-created_at", "-id"]

    def __str__(self) -> str:
        return f"Follow-up on [{self.side_task.code}] by {self.author.display_name}"


class SideTaskPhoto(models.Model):
    """Photo attached to a SideTaskUpdate."""

    update = models.ForeignKey(
        SideTaskUpdate,
        on_delete=models.CASCADE,
        related_name="photos",
    )
    image = models.ImageField(upload_to="side_tasks/%Y/%m/")
    thumbnail = models.ImageField(upload_to="side_tasks/thumbs/%Y/%m/", blank=True)
    caption = models.CharField(max_length=255, blank=True)
    uploaded_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["uploaded_at", "id"]

    def _generate_thumbnail(self) -> None:
        if not self.image:
            return
        try:
            self.image.seek(0)
            with Image.open(self.image) as img:
                img = ImageOps.exif_transpose(img)
                if img.mode not in ("RGB", "RGBA"):
                    img = img.convert("RGB")
                img.thumbnail((420, 420), Image.Resampling.LANCZOS)
                buffer = io.BytesIO()
                img.save(buffer, format="WEBP", quality=78, method=4)
                buffer.seek(0)
                base_name = os.path.splitext(os.path.basename(self.image.name))[0]
                thumb_name = f"{base_name}_thumb.webp"
                self.thumbnail.save(thumb_name, ContentFile(buffer.read()), save=False)
            self.image.seek(0)
        except Exception as exc:
            logger.warning("Failed to generate thumbnail for SideTaskPhoto %s: %s", self.pk, exc)

    def save(self, *args, **kwargs):
        if self.image and not self.thumbnail:
            self._generate_thumbnail()
        super().save(*args, **kwargs)

    def __str__(self) -> str:
        return f"Photo for SideTaskUpdate #{self.update_id}"
