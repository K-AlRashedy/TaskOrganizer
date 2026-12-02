"""DRF serializers for Design Documents, Versions, Annotations, and Replies."""
from __future__ import annotations

from django.urls import reverse
from rest_framework import serializers

from apps.accounts.models import User

from .models import (
    DocumentAnnotation,
    DocumentAnnotationReply,
    DocumentVersion,
    ProjectDocument,
)
from .permissions import (
    can_create_change_request,
    can_delete_document,
    can_resolve_change_request,
    can_review_document,
    can_upload_document,
    can_verify_or_reopen_change_request,
)


def _user_summary(user: User | None) -> dict | None:
    if user is None:
        return None
    return {
        "id": user.pk,
        "username": user.username,
        "display_name": user.display_name,
        "role": user.role,
    }


class DocumentAnnotationReplySerializer(serializers.ModelSerializer):
    author = serializers.SerializerMethodField()

    class Meta:
        model = DocumentAnnotationReply
        fields = ("id", "annotation", "body", "author", "created_at")
        read_only_fields = fields

    def get_author(self, obj: DocumentAnnotationReply):
        return _user_summary(obj.author)


class DocumentAnnotationSerializer(serializers.ModelSerializer):
    created_by = serializers.SerializerMethodField()
    resolved_by = serializers.SerializerMethodField()
    replies = DocumentAnnotationReplySerializer(many=True, read_only=True)
    version_number = serializers.IntegerField(source="version.version_number", read_only=True)
    version_label = serializers.CharField(source="version.label", read_only=True)
    resolved_in_version_number = serializers.SerializerMethodField()
    carried_from_version = serializers.SerializerMethodField()

    class Meta:
        model = DocumentAnnotation
        fields = (
            "id",
            "version",
            "version_number",
            "version_label",
            "pin_number",
            "kind",
            "status",
            "body",
            "anchor_type",
            "anchor_data",
            "created_by",
            "created_at",
            "resolved_by",
            "resolved_at",
            "resolved_in_version",
            "resolved_in_version_number",
            "resolution_note",
            "carried_from_version",
            "replies",
        )
        read_only_fields = fields

    def get_created_by(self, obj: DocumentAnnotation):
        return _user_summary(obj.created_by)

    def get_resolved_by(self, obj: DocumentAnnotation):
        return _user_summary(obj.resolved_by)

    def get_resolved_in_version_number(self, obj: DocumentAnnotation):
        return obj.resolved_in_version.version_number if obj.resolved_in_version else None

    def get_carried_from_version(self, obj: DocumentAnnotation) -> int | None:
        target_vid = self.context.get("target_version_id")
        if target_vid and obj.version_id != target_vid:
            return obj.version.version_number
        return None


class DocumentVersionSerializer(serializers.ModelSerializer):
    label = serializers.CharField(read_only=True)
    is_locked = serializers.BooleanField(read_only=True)
    uploaded_by = serializers.SerializerMethodField()
    reviewed_by = serializers.SerializerMethodField()
    download_url = serializers.SerializerMethodField()
    viewable_url = serializers.SerializerMethodField()
    open_change_requests_count = serializers.SerializerMethodField()
    annotations_count = serializers.SerializerMethodField()

    class Meta:
        model = DocumentVersion
        fields = (
            "id",
            "document",
            "version_number",
            "label",
            "original_filename",
            "original_ext",
            "file_size_bytes",
            "main_file_name",
            "viewable_format",
            "conversion_status",
            "conversion_log",
            "conversion_started_at",
            "conversion_finished_at",
            "change_summary",
            "qa_status",
            "is_locked",
            "uploaded_by",
            "created_at",
            "reviewed_by",
            "reviewed_at",
            "review_note",
            "download_url",
            "viewable_url",
            "open_change_requests_count",
            "annotations_count",
        )
        read_only_fields = fields

    def get_uploaded_by(self, obj: DocumentVersion):
        return _user_summary(obj.uploaded_by)

    def get_reviewed_by(self, obj: DocumentVersion):
        return _user_summary(obj.reviewed_by)

    def get_download_url(self, obj: DocumentVersion) -> str:
        return reverse("api-document-version-download", kwargs={"pk": obj.pk})

    def get_viewable_url(self, obj: DocumentVersion) -> str | None:
        if obj.viewable_file:
            return reverse("api-document-version-viewable", kwargs={"pk": obj.pk})
        return None

    def get_open_change_requests_count(self, obj: DocumentVersion) -> int:
        if hasattr(obj, "_open_cr_count"):
            return int(obj._open_cr_count)
        return obj.annotations.filter(
            kind=DocumentAnnotation.Kind.CHANGE_REQUEST,
            status=DocumentAnnotation.Status.OPEN,
        ).count()

    def get_annotations_count(self, obj: DocumentVersion) -> int:
        if hasattr(obj, "_ann_count"):
            return int(obj._ann_count)
        return obj.annotations.count()


class ProjectDocumentListSerializer(serializers.ModelSerializer):
    created_by = serializers.SerializerMethodField()
    latest_version = serializers.SerializerMethodField()
    open_change_requests_count = serializers.SerializerMethodField()
    viewer_url = serializers.SerializerMethodField()

    class Meta:
        model = ProjectDocument
        fields = (
            "id",
            "project",
            "doc_code",
            "title",
            "description",
            "doc_type",
            "current_status",
            "latest_version_number",
            "created_by",
            "created_at",
            "updated_at",
            "latest_version",
            "open_change_requests_count",
            "viewer_url",
        )
        read_only_fields = fields

    def get_created_by(self, obj: ProjectDocument):
        return _user_summary(obj.created_by)

    def get_latest_version(self, obj: ProjectDocument):
        versions = list(obj.versions.all())
        if not versions:
            return None
        latest = max(versions, key=lambda v: v.version_number)
        return DocumentVersionSerializer(latest, context=self.context).data

    def get_open_change_requests_count(self, obj: ProjectDocument) -> int:
        if hasattr(obj, "_open_cr_count"):
            return int(obj._open_cr_count)
        return DocumentAnnotation.objects.filter(
            version__document=obj,
            kind=DocumentAnnotation.Kind.CHANGE_REQUEST,
            status=DocumentAnnotation.Status.OPEN,
        ).count()

    def get_viewer_url(self, obj: ProjectDocument) -> str:
        return reverse(
            "web-document-viewer",
            kwargs={"project_id": obj.project_id, "doc_id": obj.pk},
        )


class ProjectDocumentDetailSerializer(ProjectDocumentListSerializer):
    versions = DocumentVersionSerializer(many=True, read_only=True)
    permissions = serializers.SerializerMethodField()

    class Meta(ProjectDocumentListSerializer.Meta):
        fields = ProjectDocumentListSerializer.Meta.fields + ("versions", "permissions")

    def get_permissions(self, obj: ProjectDocument) -> dict[str, bool]:
        request = self.context.get("request")
        user = getattr(request, "user", None)
        return {
            "can_upload": can_upload_document(user),
            "can_review": can_review_document(user),
            "can_change_request": can_create_change_request(user),
            "can_resolve": can_resolve_change_request(user),
            "can_verify_or_reopen": can_verify_or_reopen_change_request(user),
            "can_delete": can_delete_document(user),
        }
