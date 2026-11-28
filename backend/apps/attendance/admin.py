from django.contrib import admin
from unfold.admin import ModelAdmin

from .models import DailyAttendance


@admin.register(DailyAttendance)
class DailyAttendanceAdmin(ModelAdmin):
    list_display = (
        "date",
        "technician",
        "status",
        "check_in_time",
        "assigned_project",
        "assigned_task_note",
        "recorded_by",
    )
    list_filter = ("date", "status", "assigned_project", "technician")
    search_fields = (
        "technician__first_name",
        "technician__last_name",
        "technician__username",
        "assigned_project__code",
        "assigned_project__title",
        "assigned_task_note",
        "notes",
    )
    date_hierarchy = "date"
