from django.contrib import admin
from django.utils.html import format_html
from unfold.admin import ModelAdmin, TabularInline

from .models import Project, ProjectUpdate, Task, UpdateComment, UpdatePhoto


class TaskInline(TabularInline):
    model = Task
    extra = 0
    fields = ("order", "title", "stage", "status", "weight", "due_date")
    ordering = ("order", "id")


class UpdatePhotoInline(TabularInline):
    model = UpdatePhoto
    extra = 0
    readonly_fields = ("thumbnail_preview", "uploaded_at")
    fields = ("thumbnail_preview", "image", "photo_tag", "caption", "uploaded_at")

    @admin.display(description="Preview")
    def thumbnail_preview(self, obj: UpdatePhoto):
        img = obj.thumbnail or obj.image
        if img:
            return format_html(
                '<img src="{}" style="height:56px;width:56px;object-fit:cover;border-radius:8px;" />',
                img.url,
            )
        return "-"


class UpdateCommentInline(TabularInline):
    model = UpdateComment
    extra = 0
    readonly_fields = ("created_at",)
    fields = ("author", "body", "created_at")


@admin.register(Project)
class ProjectAdmin(ModelAdmin):
    list_display = (
        "code",
        "title",
        "location",
        "category",
        "status",
        "priority",
        "progress_percent",
        "target_date",
        "lead_engineer",
    )
    list_filter = ("status", "priority", "category", "location", "lead_engineer")
    search_fields = ("code", "title", "location", "description", "blocker_reason")
    readonly_fields = ("code", "created_at", "updated_at")
    filter_horizontal = ("assigned_members",)
    inlines = [TaskInline]


@admin.register(Task)
class TaskAdmin(ModelAdmin):
    list_display = ("title", "project", "stage", "status", "weight", "order", "due_date", "completed_at")
    list_filter = ("stage", "status", "project")
    search_fields = ("title", "description", "project__code", "project__title")
    filter_horizontal = ("assigned_to",)


@admin.register(ProjectUpdate)
class ProjectUpdateAdmin(ModelAdmin):
    list_display = ("project", "update_type", "author", "location_note", "happened_at", "created_at")
    list_filter = ("update_type", "project", "author")
    search_fields = ("description", "location_note", "project__code", "project__title")
    readonly_fields = ("created_at",)
    inlines = [UpdatePhotoInline, UpdateCommentInline]


@admin.register(UpdatePhoto)
class UpdatePhotoAdmin(ModelAdmin):
    list_display = ("id", "update", "photo_tag", "caption", "thumbnail_preview", "uploaded_at")
    list_filter = ("photo_tag", "uploaded_at")
    search_fields = ("caption", "update__project__code")
    readonly_fields = ("thumbnail_preview", "uploaded_at")

    @admin.display(description="Thumbnail")
    def thumbnail_preview(self, obj: UpdatePhoto):
        img = obj.thumbnail or obj.image
        if img:
            return format_html(
                '<img src="{}" style="height:48px;width:48px;object-fit:cover;border-radius:6px;" />',
                img.url,
            )
        return "-"


@admin.register(UpdateComment)
class UpdateCommentAdmin(ModelAdmin):
    list_display = ("id", "update", "author", "short_body", "created_at")
    list_filter = ("author", "created_at")
    search_fields = ("body", "update__project__code")
    filter_horizontal = ("mentioned_users",)

    @admin.display(description="Comment")
    def short_body(self, obj: UpdateComment):
        return obj.body[:80] + ("..." if len(obj.body) > 80 else "")
