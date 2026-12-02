import os
import re
import uuid

from django.conf import settings
from django.db import models


def _safe_filename(filename: str) -> str:
    base = os.path.basename((filename or "").strip()) or "file"
    name, ext = os.path.splitext(base)
    safe_name = re.sub(r"[^A-Za-z0-9._-]+", "_", name).strip("._") or "file"
    safe_ext = re.sub(r"[^A-Za-z0-9.]+", "", ext)
    return f"{safe_name[:120]}{safe_ext[:16]}"


def document_original_upload_to(instance: "DocumentVersion", filename: str) -> str:
    doc = instance.document
    uid = uuid.uuid4().hex[:8]
    safe = _safe_filename(filename or instance.original_filename)
    return f"documents/p{doc.project_id}/d{doc.pk}/v{instance.version_number}_{uid}/{safe}"


def document_viewable_upload_to(instance: "DocumentVersion", filename: str) -> str:
    doc = instance.document
    uid = uuid.uuid4().hex[:8]
    safe = _safe_filename(filename)
    return f"documents/p{doc.project_id}/d{doc.pk}/v{instance.version_number}_{uid}/viewable/{safe}"


class ProjectDocument(models.Model):
    class DocType(models.TextChoices):
        SOLIDWORKS_3D = "SOLIDWORKS_3D", "SolidWorks 3D"
        SOLIDWORKS_DRAWING = "SOLIDWORKS_DRAWING", "SolidWorks Drawing"
        AUTOCAD_2D = "AUTOCAD_2D", "AutoCAD 2D"
        MODEL_3D_NEUTRAL = "MODEL_3D_NEUTRAL", "3D CAD (STEP/GLB/STL)"
        PDF_SPEC = "PDF_SPEC", "PDF / Spec"
        IMAGE = "IMAGE", "Image"
        OTHER = "OTHER", "Other"

    class CurrentStatus(models.TextChoices):
        PENDING_REVIEW = "PENDING_REVIEW", "Pending Review"
        CHANGES_REQUESTED = "CHANGES_REQUESTED", "Changes Requested"
        APPROVED = "APPROVED", "Approved"

    project = models.ForeignKey(
        "projects.Project",
        on_delete=models.CASCADE,
        related_name="documents",
    )
    doc_code = models.CharField(max_length=40, blank=True, db_index=True)
    title = models.CharField(max_length=200)
    description = models.TextField(blank=True, default="")
    doc_type = models.CharField(
        max_length=25,
        choices=DocType.choices,
        default=DocType.OTHER,
        db_index=True,
    )
    current_status = models.CharField(
        max_length=25,
        choices=CurrentStatus.choices,
        default=CurrentStatus.PENDING_REVIEW,
        db_index=True,
    )
    latest_version_number = models.PositiveIntegerField(default=0)
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="created_documents",
    )
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True, db_index=True)

    class Meta:
        ordering = ["doc_code", "id"]
        unique_together = [("project", "doc_code")]

    def __str__(self) -> str:
        return f"[{self.doc_code}] {self.title}"


class DocumentVersion(models.Model):
    class ViewableFormat(models.TextChoices):
        GLB = "GLB", "GLB 3D"
        STEP = "STEP", "STEP 3D"
        STL = "STL", "STL 3D"
        CAD2D_JSON = "CAD2D_JSON", "AutoCAD 2D Vector"
        PDF = "PDF", "Vector PDF"
        IMAGE = "IMAGE", "Image"
        NONE = "NONE", "None"

    class ConversionStatus(models.TextChoices):
        PENDING = "PENDING", "Pending"
        PROCESSING = "PROCESSING", "Processing"
        READY = "READY", "Ready"
        FAILED = "FAILED", "Failed"
        NOT_SUPPORTED = "NOT_SUPPORTED", "Not Supported"

    class QAStatus(models.TextChoices):
        PENDING_REVIEW = "PENDING_REVIEW", "Pending Review"
        APPROVED = "APPROVED", "Approved"
        REJECTED = "REJECTED", "Rejected"
        SUPERSEDED = "SUPERSEDED", "Superseded"

    document = models.ForeignKey(
        ProjectDocument,
        on_delete=models.CASCADE,
        related_name="versions",
    )
    version_number = models.PositiveIntegerField()
    original_file = models.FileField(
        upload_to=document_original_upload_to,
        max_length=500,
    )
    original_filename = models.CharField(max_length=255)
    original_ext = models.CharField(max_length=16, blank=True, default="")
    file_size_bytes = models.BigIntegerField(default=0)
    main_file_name = models.CharField(max_length=255, blank=True, default="")

    viewable_file = models.FileField(
        upload_to=document_viewable_upload_to,
        max_length=500,
        blank=True,
    )
    viewable_format = models.CharField(
        max_length=20,
        choices=ViewableFormat.choices,
        default=ViewableFormat.NONE,
    )
    conversion_status = models.CharField(
        max_length=20,
        choices=ConversionStatus.choices,
        default=ConversionStatus.PENDING,
        db_index=True,
    )
    conversion_log = models.TextField(blank=True, default="")
    conversion_started_at = models.DateTimeField(null=True, blank=True)
    conversion_finished_at = models.DateTimeField(null=True, blank=True)

    change_summary = models.TextField(blank=True, default="")
    qa_status = models.CharField(
        max_length=20,
        choices=QAStatus.choices,
        default=QAStatus.PENDING_REVIEW,
        db_index=True,
    )
    uploaded_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="uploaded_document_versions",
    )
    created_at = models.DateTimeField(auto_now_add=True, db_index=True)

    reviewed_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="reviewed_document_versions",
    )
    reviewed_at = models.DateTimeField(null=True, blank=True)
    review_note = models.TextField(blank=True, default="")

    class Meta:
        ordering = ["-version_number"]
        unique_together = [("document", "version_number")]

    @property
    def is_locked(self) -> bool:
        return self.qa_status in {self.QAStatus.APPROVED, self.QAStatus.SUPERSEDED}

    @property
    def label(self) -> str:
        return f"v{self.version_number}"

    def __str__(self) -> str:
        return f"{self.document.doc_code} {self.label} ({self.qa_status})"


class DocumentAnnotation(models.Model):
    class Kind(models.TextChoices):
        COMMENT = "COMMENT", "Comment"
        CHANGE_REQUEST = "CHANGE_REQUEST", "Change Request"

    class Status(models.TextChoices):
        OPEN = "OPEN", "Open"
        RESOLVED = "RESOLVED", "Resolved"
        VERIFIED = "VERIFIED", "Verified"

    class AnchorType(models.TextChoices):
        GENERAL = "GENERAL", "General"
        PIN_3D = "PIN_3D", "3D Pin"
        PIN_2D = "PIN_2D", "2D Pin"
        MARKUP_2D = "MARKUP_2D", "2D Markup"

    version = models.ForeignKey(
        DocumentVersion,
        on_delete=models.CASCADE,
        related_name="annotations",
    )
    pin_number = models.PositiveIntegerField()
    kind = models.CharField(
        max_length=20,
        choices=Kind.choices,
        default=Kind.COMMENT,
        db_index=True,
    )
    status = models.CharField(
        max_length=16,
        choices=Status.choices,
        default=Status.OPEN,
        db_index=True,
    )
    body = models.TextField()
    anchor_type = models.CharField(
        max_length=16,
        choices=AnchorType.choices,
        default=AnchorType.GENERAL,
    )
    anchor_data = models.JSONField(default=dict, blank=True)
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="document_annotations",
    )
    created_at = models.DateTimeField(auto_now_add=True, db_index=True)

    resolved_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="resolved_document_annotations",
    )
    resolved_at = models.DateTimeField(null=True, blank=True)
    resolved_in_version = models.ForeignKey(
        DocumentVersion,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="resolved_annotations",
    )
    resolution_note = models.TextField(blank=True, default="")

    class Meta:
        ordering = ["pin_number", "id"]
        unique_together = [("version", "pin_number")]

    def __str__(self) -> str:
        return f"{self.version} #{self.pin_number} ({self.kind})"


class DocumentAnnotationReply(models.Model):
    annotation = models.ForeignKey(
        DocumentAnnotation,
        on_delete=models.CASCADE,
        related_name="replies",
    )
    body = models.TextField()
    author = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="document_annotation_replies",
    )
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["created_at", "id"]

    def __str__(self) -> str:
        return f"Reply #{self.pk} on Annotation #{self.annotation_id}"
