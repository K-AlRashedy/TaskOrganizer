from django.urls import path

from . import views

urlpatterns = [
    # Smart Root Entry & Session Auth
    path("", views.root_entry_view, name="web-root"),
    path("login/", views.web_login_view, name="web-login"),
    path("logout/", views.web_logout_view, name="web-logout"),
    path("set-language/", views.set_language_view, name="web-set-language"),
    # Main Executive Workspace Views
    path("dashboard/", views.dashboard_view, name="web-dashboard"),
    path("projects/", views.projects_hub_view, name="web-projects"),
    path("projects/<int:project_id>/", views.project_detail_view, name="web-project-detail"),
    path("projects/<int:project_id>/edit/", views.project_edit_view, name="web-project-edit"),
    path(
        "projects/<int:project_id>/tasks/create/",
        views.task_create_view,
        name="web-task-create",
    ),
    path("tasks/<int:task_id>/toggle/", views.task_toggle_view, name="web-task-toggle"),
    path(
        "updates/tasks-options/",
        views.project_tasks_options_view,
        name="web-project-tasks-options",
    ),
    path("updates/create/", views.update_create_view, name="web-update-create"),
    path(
        "updates/<int:update_id>/comments/create/",
        views.comment_create_view,
        name="web-comment-create",
    ),
    path("attendance/", views.attendance_view, name="web-attendance"),
    path("reports/", views.reports_view, name="web-reports"),
    path("reports/pdf/", views.reports_pdf_download_view, name="web-reports-pdf"),
    path(
        "reports/send-telegram/",
        views.reports_send_telegram_view,
        name="web-reports-telegram",
    ),
    path("team/", views.team_settings_view, name="web-team"),
]
