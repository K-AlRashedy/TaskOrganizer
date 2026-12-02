from django.contrib import admin
from unfold.admin import ModelAdmin, TabularInline

from .models import (
    DocumentAnnotation,
    DocumentAnnotationReply,
    DocumentVersion,
    ProjectDocument,
)


class DocumentVersionInline(TabularInline):
    model = DocumentVersion
    extra = 0
    readonly_fields = (
        "version_number",
        "original_filename",
        "viewable_format",
        "conversion_status",
        "qa_status",
        "uploaded_by",
        "reviewed_by",
        "created_at",
    )
    fields = readonly_fields


@admin.register(ProjectDocument)
class ProjectDocumentAdmin(ModelAdmin):
    list_display = (
        "doc_code",
        "title",
        "project",
        "doc_type",
        "current_status",
        "latest_version_number",
        "updated_at",
    )
    list_filter = ("doc_type", "current_status")
    search_fields = ("doc_code", "title", "project__code", "project__title")
    inlines = [DocumentVersionInline]


@admin.register(DocumentVersion)
class DocumentVersionAdmin(ModelAdmin):
    list_display = (
        "document",
        "version_number",
        "original_filename",
        "viewable_format",
        "conversion_status",
        "qa_status",
        "uploaded_by",
        "reviewed_by",
        "created_at",
    )
    list_filter = ("qa_status", "conversion_status", "viewable_format")
    search_fields = ("document__doc_code", "document__title", "original_filename")


@admin.register(DocumentAnnotation)
class DocumentAnnotationAdmin(ModelAdmin):
    list_display = (
        "version",
        "pin_number",
        "kind",
        "status",
        "anchor_type",
        "created_by",
        "created_at",
    )
    list_filter = ("kind", "status", "anchor_type")
    search_fields = ("body", "version__document__doc_code")


@admin.register(DocumentAnnotationReply)
class DocumentAnnotationReplyAdmin(ModelAdmin):
    list_display = ("annotation", "author", "created_at")
    search_fields = ("body",)
