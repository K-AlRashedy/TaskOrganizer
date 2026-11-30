import re

from django.db import IntegrityError
from PIL import Image, UnidentifiedImageError
from rest_framework import serializers

from apps.accounts.models import User
from apps.accounts.serializers import UserBriefSerializer

from .models import (
    Project,
    ProjectUpdate,
    SideTask,
    SideTaskPhoto,
    SideTaskUpdate,
    Task,
    UpdateComment,
    UpdatePhoto,
    recalculate_project_progress,
)


def _build_file_url(request, file_field) -> str | None:
    if not file_field:
        return None
    try:
        url = file_field.url
    except ValueError:
        return None
    if request is not None:
        return request.build_absolute_uri(url)
    return url


class UpdatePhotoSerializer(serializers.ModelSerializer):
    client_uuid = serializers.UUIDField(required=False, allow_null=True, validators=[])
    image_url = serializers.SerializerMethodField()
    thumbnail_url = serializers.SerializerMethodField()

    class Meta:
        model = UpdatePhoto
        fields = [
            "id",
            "client_uuid",
            "update",
            "image",
            "image_url",
            "thumbnail_url",
            "photo_tag",
            "caption",
            "uploaded_at",
        ]
        read_only_fields = ["id", "update", "image_url", "thumbnail_url", "uploaded_at"]
        extra_kwargs = {
            "image": {"write_only": True, "required": True},
        }

    def validate_image(self, value):
        try:
            value.seek(0)
            with Image.open(value) as img:
                img.verify()
            value.seek(0)
        except (UnidentifiedImageError, OSError, Exception) as exc:
            raise serializers.ValidationError("Uploaded file must be a valid image.") from exc
        return value

    def get_image_url(self, obj: UpdatePhoto) -> str | None:
        return _build_file_url(self.context.get("request"), obj.image)

    def get_thumbnail_url(self, obj: UpdatePhoto) -> str | None:
        target = obj.thumbnail if obj.thumbnail else obj.image
        return _build_file_url(self.context.get("request"), target)


class UpdateCommentSerializer(serializers.ModelSerializer):
    client_uuid = serializers.UUIDField(required=False, allow_null=True, validators=[])
    author_detail = UserBriefSerializer(source="author", read_only=True)
    mentioned_users = serializers.PrimaryKeyRelatedField(
        queryset=User.objects.filter(is_active=True),
        many=True,
        required=False,
    )
    mentioned_users_detail = UserBriefSerializer(
        source="mentioned_users",
        many=True,
        read_only=True,
    )

    class Meta:
        model = UpdateComment
        fields = [
            "id",
            "client_uuid",
            "update",
            "author",
            "author_detail",
            "body",
            "mentioned_users",
            "mentioned_users_detail",
            "created_at",
        ]
        read_only_fields = [
            "id",
            "update",
            "author",
            "author_detail",
            "mentioned_users_detail",
            "created_at",
        ]

    def create(self, validated_data):
        explicit_mentions = list(validated_data.pop("mentioned_users", []))
        body = validated_data.get("body", "")

        # Parse @username tokens from comment body automatically
        usernames = set(re.findall(r"@([A-Za-z0-9_.-]+)", body))
        if usernames:
            parsed_users = list(User.objects.filter(username__in=usernames, is_active=True))
        else:
            parsed_users = []

        all_mentions = {u.pk: u for u in explicit_mentions + parsed_users}
        try:
            comment = UpdateComment.objects.create(**validated_data)
        except IntegrityError:
            c_uuid = validated_data.get("client_uuid")
            if c_uuid:
                return UpdateComment.objects.get(client_uuid=c_uuid)
            raise
        if all_mentions:
            comment.mentioned_users.set(all_mentions.values())
        return comment


class ProjectUpdateSerializer(serializers.ModelSerializer):
    client_uuid = serializers.UUIDField(required=False, allow_null=True, validators=[])
    author_detail = UserBriefSerializer(source="author", read_only=True)
    edited_by_detail = UserBriefSerializer(source="edited_by", read_only=True)
    project_code = serializers.CharField(source="project.code", read_only=True)
    project_title = serializers.CharField(source="project.title", read_only=True)
    project_location = serializers.CharField(source="project.location", read_only=True)
    task_title = serializers.CharField(source="task.title", read_only=True, default=None)
    photos = UpdatePhotoSerializer(many=True, read_only=True)
    comments = UpdateCommentSerializer(many=True, read_only=True)
    comments_count = serializers.SerializerMethodField()

    class Meta:
        model = ProjectUpdate
        fields = [
            "id",
            "client_uuid",
            "project",
            "project_code",
            "project_title",
            "project_location",
            "task",
            "task_title",
            "author",
            "author_detail",
            "edited_by",
            "edited_by_detail",
            "update_type",
            "description",
            "location_note",
            "happened_at",
            "created_at",
            "updated_at",
            "photos",
            "comments",
            "comments_count",
        ]
        read_only_fields = [
            "id",
            "author",
            "author_detail",
            "edited_by",
            "edited_by_detail",
            "project_code",
            "project_title",
            "project_location",
            "task_title",
            "created_at",
            "updated_at",
            "photos",
            "comments",
            "comments_count",
        ]

    def get_comments_count(self, obj: ProjectUpdate) -> int:
        if hasattr(obj, "_prefetched_objects_cache") and "comments" in obj._prefetched_objects_cache:
            return len(obj.comments.all())
        return obj.comments.count()

    def validate(self, attrs):
        project = attrs.get("project") or getattr(self.instance, "project", None)
        task = attrs.get("task")
        if task is not None and project is not None and task.project_id != project.id:
            raise serializers.ValidationError(
                {"task": "Selected task does not belong to the specified project."}
            )
        return attrs


class TaskSerializer(serializers.ModelSerializer):
    client_uuid = serializers.UUIDField(required=False, allow_null=True, validators=[])
    project_code = serializers.CharField(source="project.code", read_only=True)
    project_title = serializers.CharField(source="project.title", read_only=True)
    project_location = serializers.CharField(source="project.location", read_only=True)
    project_progress_percent = serializers.SerializerMethodField()
    assigned_to = serializers.PrimaryKeyRelatedField(
        queryset=User.objects.filter(is_active=True),
        many=True,
        required=False,
    )
    assigned_to_detail = UserBriefSerializer(source="assigned_to", many=True, read_only=True)
    created_by_detail = UserBriefSerializer(source="created_by", read_only=True)
    completed_by_detail = UserBriefSerializer(source="completed_by", read_only=True)

    class Meta:
        model = Task
        fields = [
            "id",
            "client_uuid",
            "project",
            "project_code",
            "project_title",
            "project_location",
            "project_progress_percent",
            "title",
            "description",
            "stage",
            "status",
            "assigned_to",
            "assigned_to_detail",
            "created_by",
            "created_by_detail",
            "completed_by",
            "completed_by_detail",
            "due_date",
            "weight",
            "order",
            "completed_at",
            "created_at",
            "updated_at",
        ]
        read_only_fields = [
            "id",
            "project_code",
            "project_title",
            "project_location",
            "project_progress_percent",
            "assigned_to_detail",
            "created_by",
            "created_by_detail",
            "completed_by",
            "completed_by_detail",
            "completed_at",
            "created_at",
            "updated_at",
        ]

    def get_project_progress_percent(self, obj: Task) -> int:
        return (
            Project.objects.filter(pk=obj.project_id)
            .values_list("progress_percent", flat=True)
            .first()
            or 0
        )


class ProjectSerializer(serializers.ModelSerializer):
    lead_engineer_detail = UserBriefSerializer(source="lead_engineer", read_only=True)
    assigned_members = serializers.PrimaryKeyRelatedField(
        queryset=User.objects.filter(is_active=True),
        many=True,
        required=False,
    )
    assigned_members_detail = UserBriefSerializer(
        source="assigned_members",
        many=True,
        read_only=True,
    )
    created_by_detail = UserBriefSerializer(source="created_by", read_only=True)
    is_overdue = serializers.BooleanField(read_only=True)
    tasks_count = serializers.SerializerMethodField()
    completed_tasks_count = serializers.SerializerMethodField()
    updates_count = serializers.SerializerMethodField()

    class Meta:
        model = Project
        fields = [
            "id",
            "code",
            "title",
            "description",
            "location",
            "category",
            "status",
            "priority",
            "progress_percent",
            "manual_progress",
            "blocker_reason",
            "is_overdue",
            "start_date",
            "target_date",
            "completed_at",
            "lead_engineer",
            "lead_engineer_detail",
            "assigned_members",
            "assigned_members_detail",
            "created_by",
            "created_by_detail",
            "tasks_count",
            "completed_tasks_count",
            "updates_count",
            "created_at",
            "updated_at",
        ]
        read_only_fields = [
            "id",
            "code",
            "is_overdue",
            "completed_at",
            "lead_engineer_detail",
            "assigned_members_detail",
            "created_by",
            "created_by_detail",
            "tasks_count",
            "completed_tasks_count",
            "updates_count",
            "created_at",
            "updated_at",
        ]

    def get_tasks_count(self, obj: Project) -> int:
        if hasattr(obj, "annotated_tasks_count"):
            return obj.annotated_tasks_count
        return obj.tasks.count()

    def get_completed_tasks_count(self, obj: Project) -> int:
        if hasattr(obj, "annotated_completed_tasks_count"):
            return obj.annotated_completed_tasks_count
        return obj.tasks.filter(status=Task.Status.DONE).count()

    def get_updates_count(self, obj: Project) -> int:
        if hasattr(obj, "annotated_updates_count"):
            return obj.annotated_updates_count
        return obj.updates.count()

    def update(self, instance, validated_data):
        was_manual = instance.manual_progress
        instance = super().update(instance, validated_data)
        if was_manual and not instance.manual_progress:
            recalculate_project_progress(instance.pk)
            instance.refresh_from_db()
        return instance


class SideTaskPhotoSerializer(serializers.ModelSerializer):
    image_url = serializers.SerializerMethodField()
    thumbnail_url = serializers.SerializerMethodField()

    class Meta:
        model = SideTaskPhoto
        fields = [
            "id",
            "update",
            "image",
            "image_url",
            "thumbnail_url",
            "caption",
            "uploaded_at",
        ]
        read_only_fields = ["id", "update", "image_url", "thumbnail_url", "uploaded_at"]
        extra_kwargs = {"image": {"write_only": True, "required": True}}

    def get_image_url(self, obj: SideTaskPhoto) -> str | None:
        return _build_file_url(self.context.get("request"), obj.image)

    def get_thumbnail_url(self, obj: SideTaskPhoto) -> str | None:
        target = obj.thumbnail if obj.thumbnail else obj.image
        return _build_file_url(self.context.get("request"), target)


class SideTaskUpdateSerializer(serializers.ModelSerializer):
    author_detail = UserBriefSerializer(source="author", read_only=True)
    edited_by_detail = UserBriefSerializer(source="edited_by", read_only=True)
    photos = SideTaskPhotoSerializer(many=True, read_only=True)

    class Meta:
        model = SideTaskUpdate
        fields = [
            "id",
            "side_task",
            "author",
            "author_detail",
            "body",
            "edited_by",
            "edited_by_detail",
            "photos",
            "created_at",
            "updated_at",
        ]
        read_only_fields = [
            "id",
            "side_task",
            "author",
            "author_detail",
            "edited_by",
            "edited_by_detail",
            "photos",
            "created_at",
            "updated_at",
        ]


class SideTaskSerializer(serializers.ModelSerializer):
    created_by_detail = UserBriefSerializer(source="created_by", read_only=True)
    completed_by_detail = UserBriefSerializer(source="completed_by", read_only=True)
    assigned_to = serializers.PrimaryKeyRelatedField(
        queryset=User.objects.filter(is_active=True),
        many=True,
        required=False,
    )
    assigned_to_detail = UserBriefSerializer(source="assigned_to", many=True, read_only=True)
    updates = SideTaskUpdateSerializer(many=True, read_only=True)
    updates_count = serializers.SerializerMethodField()

    class Meta:
        model = SideTask
        fields = [
            "id",
            "code",
            "title",
            "source",
            "description",
            "what_happened",
            "status",
            "priority",
            "progress_percent",
            "created_by",
            "created_by_detail",
            "assigned_to",
            "assigned_to_detail",
            "completed_by",
            "completed_by_detail",
            "due_date",
            "completed_at",
            "created_at",
            "updated_at",
            "updates",
            "updates_count",
        ]
        read_only_fields = [
            "id",
            "code",
            "created_by",
            "created_by_detail",
            "assigned_to_detail",
            "completed_by",
            "completed_by_detail",
            "completed_at",
            "created_at",
            "updated_at",
            "updates",
            "updates_count",
        ]

    def get_updates_count(self, obj: SideTask) -> int:
        if hasattr(obj, "_prefetched_objects_cache") and "updates" in obj._prefetched_objects_cache:
            return len(obj.updates.all())
        return obj.updates.count()
