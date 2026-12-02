from django.conf import settings
from django.shortcuts import redirect
from django.urls import include, path, re_path
from django.views.static import serve
from drf_spectacular.views import (
    SpectacularAPIView,
    SpectacularRedocView,
    SpectacularSwaggerView,
)
from rest_framework.routers import DefaultRouter
from rest_framework_simplejwt.views import TokenRefreshView

from apps.accounts.views import (
    HealthCheckView,
    LoginView,
    MeView,
    SetupQRPayloadView,
    UserViewSet,
)
from apps.attendance.views import (
    AttendanceBulkUpsertView,
    AttendanceHistoryView,
    AttendanceMonthlyReportView,
    DailyAttendanceView,
)
from apps.chat.views import (
    ChatDirectStartView,
    ChatReferenceOptionsView,
    ChatRoomMarkReadView,
    ChatRoomMessagesView,
    ChatRoomMuteView,
    ChatRoomsListView,
)
from apps.notifications.views import (
    NotificationListPollView,
    NotificationMarkReadView,
    NotificationPreferencesView,
)
from apps.projects.views import (
    DashboardSummaryView,
    ProjectTasksListCreateView,
    ProjectUpdateViewSet,
    ProjectViewSet,
    SideTaskUpdateDetailView,
    SideTaskUpdatesView,
    SideTaskViewSet,
    TaskViewSet,
    UpdateCommentsView,
    UpdatePhotosView,
)
from apps.reports.views import (
    DailySummaryPDFView,
    DailySummarySendTelegramView,
    DailySummaryView,
)

router = DefaultRouter()
router.register(r"users", UserViewSet, basename="user")
router.register(r"projects", ProjectViewSet, basename="project")
router.register(r"tasks", TaskViewSet, basename="task")
router.register(r"side-tasks", SideTaskViewSet, basename="side-task")
router.register(r"updates", ProjectUpdateViewSet, basename="project-update")

api_v1_patterns = [
    # Health & Smart Dual-URL QR Setup
    path("health/", HealthCheckView.as_view(), name="api-health"),
    path("setup/qr-payload/", SetupQRPayloadView.as_view(), name="api-setup-qr"),
    # Auth & Profile
    path("auth/login/", LoginView.as_view(), name="auth-login"),
    path("auth/refresh/", TokenRefreshView.as_view(), name="auth-refresh"),
    path("auth/me/", MeView.as_view(), name="auth-me"),
    # Dashboard
    path("dashboard/summary/", DashboardSummaryView.as_view(), name="dashboard-summary"),
    # Nested Project Tasks, Update Photos & Update Comments
    path(
        "projects/<int:project_id>/tasks/",
        ProjectTasksListCreateView.as_view(),
        name="project-tasks",
    ),
    path(
        "updates/<int:update_id>/photos/",
        UpdatePhotosView.as_view(),
        name="update-photos",
    ),
    path(
        "updates/<int:update_id>/comments/",
        UpdateCommentsView.as_view(),
        name="update-comments",
    ),
    path(
        "side-tasks/<int:side_task_id>/updates/",
        SideTaskUpdatesView.as_view(),
        name="side-task-updates",
    ),
    path(
        "side-task-updates/<int:update_id>/",
        SideTaskUpdateDetailView.as_view(),
        name="side-task-update-detail",
    ),
    # Attendance & Monthly Reports
    path("attendance/daily/", DailyAttendanceView.as_view(), name="attendance-daily"),
    path("attendance/history/", AttendanceHistoryView.as_view(), name="attendance-history"),
    path(
        "attendance/bulk-upsert/",
        AttendanceBulkUpsertView.as_view(),
        name="attendance-bulk-upsert",
    ),
    path(
        "attendance/monthly-report/",
        AttendanceMonthlyReportView.as_view(),
        name="attendance-monthly-report",
    ),
    # Daily Summary & RTL PDF Reports
    path("reports/daily-summary/", DailySummaryView.as_view(), name="reports-daily-summary"),
    path(
        "reports/daily-summary/pdf/",
        DailySummaryPDFView.as_view(),
        name="reports-daily-summary-pdf",
    ),
    path(
        "reports/daily-summary/send-telegram/",
        DailySummarySendTelegramView.as_view(),
        name="reports-daily-summary-telegram",
    ),
    # Real-Time System Notifications & Mute Settings
    path("notifications/", NotificationListPollView.as_view(), name="api-notifications"),
    path(
        "notifications/mark-read/",
        NotificationMarkReadView.as_view(),
        name="api-notifications-mark-read",
    ),
    path(
        "notifications/preferences/",
        NotificationPreferencesView.as_view(),
        name="api-notifications-preferences",
    ),
    # WhatsApp-Style Team Group & Private 1-on-1 Chat
    path("chat/rooms/", ChatRoomsListView.as_view(), name="api-chat-rooms"),
    path("chat/direct/", ChatDirectStartView.as_view(), name="api-chat-direct"),
    path(
        "chat/rooms/<int:room_id>/messages/",
        ChatRoomMessagesView.as_view(),
        name="api-chat-messages",
    ),
    path(
        "chat/rooms/<int:room_id>/read/",
        ChatRoomMarkReadView.as_view(),
        name="api-chat-read",
    ),
    path(
        "chat/rooms/<int:room_id>/mute/",
        ChatRoomMuteView.as_view(),
        name="api-chat-mute",
    ),
    path(
        "chat/reference-options/",
        ChatReferenceOptionsView.as_view(),
        name="api-chat-reference-options",
    ),
    # Design Documents, QA Versioning & CAD Viewer APIs
    path("", include("apps.documents.urls")),
    # Router ViewSets (/users/, /projects/, /tasks/, /updates/)
    path("", include(router.urls)),
]

urlpatterns = [
    # Legacy /admin/ completely retired -> managed inside Executive Dashboard (/team/)
    path("admin/", lambda request: redirect("web-team")),
    re_path(r"^admin/.*$", lambda request: redirect("web-team")),
    path("api/schema/", SpectacularAPIView.as_view(), name="schema"),
    path("api/docs/", SpectacularSwaggerView.as_view(url_name="schema"), name="swagger-ui"),
    path("api/redoc/", SpectacularRedocView.as_view(url_name="schema"), name="redoc"),
    path("api/v1/", include(api_v1_patterns)),
    path("", include("apps.webapp.urls")),
]

if settings.DEBUG or getattr(settings, "SERVE_MEDIA", True):
    urlpatterns += [
        re_path(r"^media/(?P<path>.*)$", serve, {"document_root": settings.MEDIA_ROOT}),
    ]
