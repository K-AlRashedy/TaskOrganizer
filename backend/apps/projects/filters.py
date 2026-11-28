import django_filters
from django.db.models import Q
from django.utils import timezone

from .models import Project, ProjectUpdate, Task


class CharInFilter(django_filters.BaseInFilter, django_filters.CharFilter):
    pass


class ProjectFilter(django_filters.FilterSet):
    status = CharInFilter(field_name="status", lookup_expr="in")
    priority = CharInFilter(field_name="priority", lookup_expr="in")
    category = CharInFilter(field_name="category", lookup_expr="in")
    location = django_filters.CharFilter(field_name="location", lookup_expr="icontains")
    overdue = django_filters.BooleanFilter(method="filter_overdue")
    blocked = django_filters.BooleanFilter(method="filter_blocked")
    lead_engineer = django_filters.NumberFilter(field_name="lead_engineer_id")
    assigned_member = django_filters.NumberFilter(field_name="assigned_members__id")

    class Meta:
        model = Project
        fields = [
            "status",
            "priority",
            "category",
            "location",
            "overdue",
            "blocked",
            "lead_engineer",
            "assigned_member",
        ]

    def filter_overdue(self, queryset, name, value):
        today = timezone.localdate()
        overdue_q = (
            Q(target_date__lt=today)
            & ~Q(status__in=[Project.Status.COMPLETED, Project.Status.CANCELLED])
        )
        return queryset.filter(overdue_q) if value else queryset.exclude(overdue_q)

    def filter_blocked(self, queryset, name, value):
        blocked_q = Q(
            status__in=[Project.Status.WAITING_PARTS, Project.Status.WAITING_DECISION]
        )
        return queryset.filter(blocked_q) if value else queryset.exclude(blocked_q)


class TaskFilter(django_filters.FilterSet):
    status = CharInFilter(field_name="status", lookup_expr="in")
    stage = CharInFilter(field_name="stage", lookup_expr="in")
    assigned_to = django_filters.NumberFilter(field_name="assigned_to__id")

    class Meta:
        model = Task
        fields = ["project", "status", "stage", "assigned_to"]


class ProjectUpdateFilter(django_filters.FilterSet):
    update_type = CharInFilter(field_name="update_type", lookup_expr="in")
    date = django_filters.DateFilter(field_name="happened_at", lookup_expr="date")
    date_from = django_filters.DateFilter(field_name="happened_at", lookup_expr="date__gte")
    date_to = django_filters.DateFilter(field_name="happened_at", lookup_expr="date__lte")

    class Meta:
        model = ProjectUpdate
        fields = ["project", "task", "author", "update_type", "date", "date_from", "date_to"]
