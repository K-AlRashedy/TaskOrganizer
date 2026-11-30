from rest_framework import serializers

from apps.accounts.models import User
from apps.accounts.serializers import UserBriefSerializer
from apps.projects.models import Project

from .models import DailyAttendance


class ProjectMiniSerializer(serializers.ModelSerializer):
    class Meta:
        model = Project
        fields = ["id", "code", "title"]


class DailyAttendanceSerializer(serializers.ModelSerializer):
    client_uuid = serializers.UUIDField(required=False, allow_null=True, validators=[])
    technician_detail = UserBriefSerializer(source="technician", read_only=True)
    assigned_project_code = serializers.CharField(
        source="assigned_project.code", read_only=True, default=None
    )
    assigned_project_title = serializers.CharField(
        source="assigned_project.title", read_only=True, default=None
    )
    assigned_projects = serializers.PrimaryKeyRelatedField(
        queryset=Project.objects.all(),
        many=True,
        required=False,
    )
    assigned_projects_detail = ProjectMiniSerializer(
        source="assigned_projects",
        many=True,
        read_only=True,
    )
    recorded_by_detail = UserBriefSerializer(source="recorded_by", read_only=True)

    class Meta:
        model = DailyAttendance
        fields = [
            "id",
            "client_uuid",
            "date",
            "technician",
            "technician_detail",
            "status",
            "check_in_time",
            "assigned_project",
            "assigned_project_code",
            "assigned_project_title",
            "assigned_projects",
            "assigned_projects_detail",
            "assigned_task_note",
            "notes",
            "recorded_by",
            "recorded_by_detail",
            "updated_at",
        ]
        read_only_fields = [
            "id",
            "technician_detail",
            "assigned_project_code",
            "assigned_project_title",
            "assigned_projects_detail",
            "recorded_by",
            "recorded_by_detail",
            "updated_at",
        ]


class BulkAttendanceItemSerializer(serializers.Serializer):
    client_uuid = serializers.UUIDField(required=False, allow_null=True)
    technician = serializers.PrimaryKeyRelatedField(queryset=User.objects.filter(is_active=True))
    status = serializers.ChoiceField(choices=DailyAttendance.Status.choices)
    check_in_time = serializers.TimeField(required=False, allow_null=True)
    assigned_project = serializers.PrimaryKeyRelatedField(
        queryset=Project.objects.all(),
        required=False,
        allow_null=True,
    )
    assigned_projects = serializers.PrimaryKeyRelatedField(
        queryset=Project.objects.all(),
        many=True,
        required=False,
    )
    assigned_task_note = serializers.CharField(
        max_length=255, required=False, allow_blank=True, default=""
    )
    notes = serializers.CharField(required=False, allow_blank=True, default="")


class BulkAttendanceUpsertSerializer(serializers.Serializer):
    date = serializers.DateField()
    records = BulkAttendanceItemSerializer(many=True)

    def validate_records(self, value):
        if not value:
            raise serializers.ValidationError("At least one attendance record is required.")
        seen_techs = set()
        for item in value:
            tid = item["technician"].pk
            if tid in seen_techs:
                raise serializers.ValidationError(
                    f"Duplicate technician id {tid} in bulk payload."
                )
            seen_techs.add(tid)
        return value
