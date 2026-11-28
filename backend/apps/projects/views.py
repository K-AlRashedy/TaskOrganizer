import uuid

from django.db import IntegrityError, transaction
from django.db.models import Count, Q
from django.shortcuts import get_object_or_404
from django.utils import timezone
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework import generics, parsers, permissions, status, viewsets
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.accounts.models import User
from apps.accounts.permissions import (
    CommentPermission,
    ProjectPermission,
    TaskPermission,
    UpdateAndPhotoPermission,
)
from apps.attendance.models import DailyAttendance
from apps.notifications.service import set_current_actor
from apps.notifications.telegram import notify_comment_created, notify_project_update

from .filters import ProjectFilter, ProjectUpdateFilter, TaskFilter
from .models import Project, ProjectUpdate, Task, UpdateComment, UpdatePhoto
from .serializers import (
    ProjectSerializer,
    ProjectUpdateSerializer,
    TaskSerializer,
    UpdateCommentSerializer,
    UpdatePhotoSerializer,
)


def _visible_projects_for_user(user: User):
    qs = (
        Project.objects.select_related("lead_engineer", "created_by")
        .prefetch_related("assigned_members")
        .annotate(
            annotated_tasks_count=Count("tasks", distinct=True),
            annotated_completed_tasks_count=Count(
                "tasks", filter=Q(tasks__status=Task.Status.DONE), distinct=True
            ),
            annotated_updates_count=Count("updates", distinct=True),
        )
    )
    if not getattr(user, "is_authenticated", False):
        return qs.none()
    if user.is_technician_role:
        open_statuses = [
            Project.Status.NEW,
            Project.Status.IN_PROGRESS,
            Project.Status.WAITING_PARTS,
            Project.Status.WAITING_DECISION,
        ]
        qs = qs.filter(
            Q(status__in=open_statuses)
            | Q(assigned_members=user)
            | Q(tasks__assigned_to=user)
            | Q(lead_engineer=user)
        ).distinct()
    return qs


def _parse_optional_uuid(raw_value) -> uuid.UUID | None:
    if raw_value in (None, ""):
        return None
    if isinstance(raw_value, uuid.UUID):
        return raw_value
    try:
        return uuid.UUID(str(raw_value))
    except (ValueError, TypeError) as exc:
        raise ValidationError({"client_uuid": "Must be a valid UUIDv4 string."}) from exc


class DashboardSummaryView(APIView):
    """
    Aggregated KPI summary for Home Dashboard:
    open projects, waiting parts/decision, overdue, completed this month,
    today's attendance snapshot, and latest 10 updates.
    """

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(responses=OpenApiTypes.OBJECT)
    def get(self, request):
        today = timezone.localdate()
        projects_qs = _visible_projects_for_user(request.user)

        open_statuses = [
            Project.Status.NEW,
            Project.Status.IN_PROGRESS,
            Project.Status.WAITING_PARTS,
            Project.Status.WAITING_DECISION,
        ]
        open_projects_count = projects_qs.filter(status__in=open_statuses).count()
        in_progress_count = projects_qs.filter(status=Project.Status.IN_PROGRESS).count()
        waiting_parts_count = projects_qs.filter(status=Project.Status.WAITING_PARTS).count()
        waiting_decision_count = projects_qs.filter(status=Project.Status.WAITING_DECISION).count()
        overdue_count = projects_qs.filter(
            target_date__lt=today,
        ).exclude(
            status__in=[Project.Status.COMPLETED, Project.Status.CANCELLED]
        ).count()
        completed_this_month_count = projects_qs.filter(
            status=Project.Status.COMPLETED,
            completed_at__year=today.year,
            completed_at__month=today.month,
        ).count()

        # Attendance snapshot for today
        field_members = User.objects.filter(is_active=True, is_active_field_member=True)
        total_field_members = field_members.count()
        today_records = DailyAttendance.objects.filter(
            date=today,
            technician__in=field_members,
        )
        counts = {choice: 0 for choice, _ in DailyAttendance.Status.choices}
        for row in today_records.values("status").annotate(c=Count("id")):
            counts[row["status"]] = row["c"]

        on_duty_count = counts["PRESENT"] + counts["LATE"] + counts["ERRAND"]

        updates_qs = (
            ProjectUpdate.objects.filter(project__in=projects_qs)
            .select_related("project", "task", "author")
            .prefetch_related("photos", "comments__author", "comments__mentioned_users")
            .order_by("-happened_at", "-created_at")[:10]
        )

        return Response(
            {
                "date": today.isoformat(),
                "open_projects_count": open_projects_count,
                "in_progress_count": in_progress_count,
                "waiting_parts_count": waiting_parts_count,
                "waiting_decision_count": waiting_decision_count,
                "blocked_count": waiting_parts_count + waiting_decision_count,
                "overdue_count": overdue_count,
                "completed_this_month_count": completed_this_month_count,
                "attendance_today": {
                    "date": today.isoformat(),
                    "total_field_members": total_field_members,
                    "recorded_count": today_records.count(),
                    "on_duty_count": on_duty_count,
                    "present_count": counts["PRESENT"],
                    "late_count": counts["LATE"],
                    "absent_count": counts["ABSENT"],
                    "leave_count": counts["LEAVE"],
                    "errand_count": counts["ERRAND"],
                    "day_off_count": counts["DAY_OFF"],
                },
                "recent_updates": ProjectUpdateSerializer(
                    updates_qs,
                    many=True,
                    context={"request": request},
                ).data,
            },
            status=status.HTTP_200_OK,
        )


class ProjectViewSet(viewsets.ModelViewSet):
    serializer_class = ProjectSerializer
    permission_classes = [ProjectPermission]
    filterset_class = ProjectFilter
    search_fields = ["code", "title", "location", "description", "blocker_reason"]
    ordering_fields = [
        "updated_at",
        "created_at",
        "target_date",
        "priority",
        "progress_percent",
        "code",
    ]

    def get_queryset(self):
        set_current_actor(self.request.user)
        return _visible_projects_for_user(self.request.user)

    def perform_create(self, serializer):
        set_current_actor(self.request.user)
        lead = serializer.validated_data.get("lead_engineer")
        if lead is None and self.request.user.role in {User.Role.ENGINEER, User.Role.ADMIN}:
            lead = self.request.user
        serializer.save(created_by=self.request.user, lead_engineer=lead)

    def perform_update(self, serializer):
        set_current_actor(self.request.user)
        serializer.save()

    def perform_destroy(self, instance):
        set_current_actor(self.request.user)
        instance.delete()


class ProjectTasksListCreateView(generics.ListCreateAPIView):
    """Nested CRUD list/create for tasks under /api/v1/projects/{project_id}/tasks/."""

    serializer_class = TaskSerializer
    permission_classes = [TaskPermission]
    filterset_class = TaskFilter
    search_fields = ["title", "description"]
    ordering_fields = ["order", "due_date", "status", "stage", "id"]

    def get_project(self) -> Project:
        return get_object_or_404(
            _visible_projects_for_user(self.request.user),
            pk=self.kwargs["project_id"],
        )

    def get_queryset(self):
        if getattr(self, "swagger_fake_view", False):
            return Task.objects.none()
        project = self.get_project()
        return (
            Task.objects.filter(project=project)
            .select_related("project")
            .prefetch_related("assigned_to")
            .order_by("order", "id")
        )

    def create(self, request, *args, **kwargs):
        set_current_actor(request.user)
        project = self.get_project()
        client_uuid = _parse_optional_uuid(request.data.get("client_uuid"))
        if client_uuid:
            existing = (
                Task.objects.filter(client_uuid=client_uuid)
                .select_related("project")
                .prefetch_related("assigned_to")
                .first()
            )
            if existing is not None:
                return Response(
                    self.get_serializer(existing).data,
                    status=status.HTTP_200_OK,
                )

        data = request.data.copy()
        data["project"] = project.pk
        serializer = self.get_serializer(data=data)
        serializer.is_valid(raise_exception=True)
        try:
            with transaction.atomic():
                task = serializer.save(project=project)
        except IntegrityError:
            if client_uuid:
                existing = Task.objects.get(client_uuid=client_uuid)
                return Response(
                    self.get_serializer(existing).data,
                    status=status.HTTP_200_OK,
                )
            raise
        return Response(self.get_serializer(task).data, status=status.HTTP_201_CREATED)


class TaskViewSet(viewsets.ModelViewSet):
    """Top-level Task endpoint (/api/v1/tasks/ and /api/v1/tasks/{id}/)."""

    serializer_class = TaskSerializer
    permission_classes = [TaskPermission]
    filterset_class = TaskFilter
    search_fields = ["title", "description", "project__code", "project__title"]
    ordering_fields = ["order", "due_date", "status", "stage", "id"]

    def get_queryset(self):
        set_current_actor(self.request.user)
        visible_projects = _visible_projects_for_user(self.request.user)
        return (
            Task.objects.filter(project__in=visible_projects)
            .select_related("project")
            .prefetch_related("assigned_to")
            .order_by("order", "id")
        )

    def create(self, request, *args, **kwargs):
        client_uuid = _parse_optional_uuid(request.data.get("client_uuid"))
        if client_uuid:
            existing = (
                Task.objects.filter(client_uuid=client_uuid)
                .select_related("project")
                .prefetch_related("assigned_to")
                .first()
            )
            if existing is not None:
                return Response(
                    self.get_serializer(existing).data,
                    status=status.HTTP_200_OK,
                )

        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            with transaction.atomic():
                task = serializer.save()
        except IntegrityError:
            if client_uuid:
                existing = Task.objects.get(client_uuid=client_uuid)
                return Response(
                    self.get_serializer(existing).data,
                    status=status.HTTP_200_OK,
                )
            raise
        return Response(self.get_serializer(task).data, status=status.HTTP_201_CREATED)


class ProjectUpdateViewSet(viewsets.ModelViewSet):
    serializer_class = ProjectUpdateSerializer
    permission_classes = [UpdateAndPhotoPermission]
    filterset_class = ProjectUpdateFilter
    search_fields = ["description", "location_note", "project__code", "project__title"]
    ordering_fields = ["happened_at", "created_at"]

    def get_queryset(self):
        set_current_actor(self.request.user)
        visible_projects = _visible_projects_for_user(self.request.user)
        return (
            ProjectUpdate.objects.filter(project__in=visible_projects)
            .select_related("project", "task", "author")
            .prefetch_related("photos", "comments__author", "comments__mentioned_users")
            .order_by("-happened_at", "-created_at")
        )

    def create(self, request, *args, **kwargs):
        client_uuid = _parse_optional_uuid(request.data.get("client_uuid"))
        if client_uuid:
            existing = (
                ProjectUpdate.objects.filter(client_uuid=client_uuid)
                .select_related("project", "task", "author")
                .prefetch_related("photos", "comments__author", "comments__mentioned_users")
                .first()
            )
            if existing is not None:
                return Response(
                    self.get_serializer(existing).data,
                    status=status.HTTP_200_OK,
                )

        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            with transaction.atomic():
                update_obj = serializer.save(author=request.user)
        except IntegrityError:
            if client_uuid:
                existing = ProjectUpdate.objects.get(client_uuid=client_uuid)
                return Response(
                    self.get_serializer(existing).data,
                    status=status.HTTP_200_OK,
                )
            raise

        # Fire async Telegram alert for critical/notable updates
        if update_obj.update_type in {
            ProjectUpdate.UpdateType.ISSUE,
            ProjectUpdate.UpdateType.PARTS_REQUEST,
            ProjectUpdate.UpdateType.MILESTONE,
        }:
            notify_project_update(update_obj)

        return Response(
            self.get_serializer(update_obj).data,
            status=status.HTTP_201_CREATED,
        )


class UpdatePhotosView(APIView):
    """
    GET /api/v1/updates/{update_id}/photos/
    POST /api/v1/updates/{update_id}/photos/
    Supports single multipart upload (`image`, `photo_tag`, `caption`, `client_uuid`)
    AND batch multipart upload (`images`, `photo_tags`, `captions`, `client_uuids`).
    Enforces client_uuid idempotency (returns 200 OK for already-synced UUIDs).
    """

    permission_classes = [UpdateAndPhotoPermission]
    parser_classes = [parsers.MultiPartParser, parsers.FormParser]
    serializer_class = UpdatePhotoSerializer

    def _get_update(self, request, update_id: int) -> ProjectUpdate:
        visible_projects = _visible_projects_for_user(request.user)
        return get_object_or_404(
            ProjectUpdate.objects.filter(project__in=visible_projects),
            pk=update_id,
        )

    def get(self, request, update_id: int):
        update_obj = self._get_update(request, update_id)
        serializer = UpdatePhotoSerializer(
            update_obj.photos.all(),
            many=True,
            context={"request": request},
        )
        return Response(serializer.data, status=status.HTTP_200_OK)

    def post(self, request, update_id: int):
        update_obj = self._get_update(request, update_id)

        batch_files = request.FILES.getlist("images")
        single_file = request.FILES.get("image")

        # Handle single upload mode
        if single_file is not None and not batch_files:
            client_uuid = _parse_optional_uuid(request.data.get("client_uuid"))
            if client_uuid:
                existing = UpdatePhoto.objects.filter(client_uuid=client_uuid).first()
                if existing is not None:
                    return Response(
                        UpdatePhotoSerializer(existing, context={"request": request}).data,
                        status=status.HTTP_200_OK,
                    )

            serializer = UpdatePhotoSerializer(
                data={
                    "image": single_file,
                    "photo_tag": request.data.get("photo_tag", UpdatePhoto.PhotoTag.GENERAL),
                    "caption": request.data.get("caption", ""),
                    "client_uuid": client_uuid,
                },
                context={"request": request},
            )
            serializer.is_valid(raise_exception=True)
            try:
                photo = serializer.save(update=update_obj)
            except IntegrityError:
                if client_uuid:
                    existing = UpdatePhoto.objects.get(client_uuid=client_uuid)
                    return Response(
                        UpdatePhotoSerializer(existing, context={"request": request}).data,
                        status=status.HTTP_200_OK,
                    )
                raise
            return Response(
                UpdatePhotoSerializer(photo, context={"request": request}).data,
                status=status.HTTP_201_CREATED,
            )

        # Handle batch upload mode
        if not batch_files:
            return Response(
                {"detail": "Provide 'image' or one or more 'images' files."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        tags = request.data.getlist("photo_tags") or request.data.getlist("photo_tag")
        captions = request.data.getlist("captions") or request.data.getlist("caption")
        uuids = request.data.getlist("client_uuids") or request.data.getlist("client_uuid")

        saved_photos: list[UpdatePhoto] = []
        created_any = False

        for idx, file_obj in enumerate(batch_files):
            raw_uuid = uuids[idx] if idx < len(uuids) else None
            c_uuid = _parse_optional_uuid(raw_uuid)
            if c_uuid:
                existing = UpdatePhoto.objects.filter(client_uuid=c_uuid).first()
                if existing is not None:
                    saved_photos.append(existing)
                    continue

            tag = tags[idx] if idx < len(tags) else UpdatePhoto.PhotoTag.GENERAL
            caption = captions[idx] if idx < len(captions) else ""
            serializer = UpdatePhotoSerializer(
                data={
                    "image": file_obj,
                    "photo_tag": tag,
                    "caption": caption,
                    "client_uuid": c_uuid,
                },
                context={"request": request},
            )
            serializer.is_valid(raise_exception=True)
            try:
                photo = serializer.save(update=update_obj)
                saved_photos.append(photo)
                created_any = True
            except IntegrityError:
                if c_uuid:
                    saved_photos.append(UpdatePhoto.objects.get(client_uuid=c_uuid))
                else:
                    raise

        return Response(
            UpdatePhotoSerializer(saved_photos, many=True, context={"request": request}).data,
            status=status.HTTP_201_CREATED if created_any else status.HTTP_200_OK,
        )


class UpdateCommentsView(generics.ListCreateAPIView):
    """
    GET/POST /api/v1/updates/{update_id}/comments/
    Idempotent via client_uuid; notifies mentioned users & update author via Telegram.
    """

    serializer_class = UpdateCommentSerializer
    permission_classes = [CommentPermission]

    def _get_update(self) -> ProjectUpdate:
        visible_projects = _visible_projects_for_user(self.request.user)
        return get_object_or_404(
            ProjectUpdate.objects.filter(project__in=visible_projects),
            pk=self.kwargs["update_id"],
        )

    def get_queryset(self):
        if getattr(self, "swagger_fake_view", False):
            return UpdateComment.objects.none()
        update_obj = self._get_update()
        return (
            UpdateComment.objects.filter(update=update_obj)
            .select_related("author")
            .prefetch_related("mentioned_users")
            .order_by("created_at", "id")
        )

    def create(self, request, *args, **kwargs):
        update_obj = self._get_update()
        client_uuid = _parse_optional_uuid(request.data.get("client_uuid"))
        if client_uuid:
            existing = (
                UpdateComment.objects.filter(client_uuid=client_uuid)
                .select_related("author")
                .prefetch_related("mentioned_users")
                .first()
            )
            if existing is not None:
                return Response(
                    self.get_serializer(existing).data,
                    status=status.HTTP_200_OK,
                )

        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        comment = serializer.save(update=update_obj, author=request.user)
        notify_comment_created(comment)
        return Response(
            self.get_serializer(comment).data,
            status=status.HTTP_201_CREATED,
        )
