from django.urls import path

from . import document_views, views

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
    path(
        "projects/<int:project_id>/documents/<int:doc_id>/",
        document_views.document_viewer_view,
        name="web-document-viewer",
    ),
    path("projects/<int:project_id>/edit/", views.project_edit_view, name="web-project-edit"),
    path("projects/<int:project_id>/delete/", views.project_delete_view, name="web-project-delete"),
    path(
        "projects/<int:project_id>/sync-trello/",
        views.project_sync_trello_view,
        name="web-project-sync-trello",
    ),
    path(
        "projects/<int:project_id>/tasks/create/",
        views.task_create_view,
        name="web-task-create",
    ),
    path("tasks/<int:task_id>/toggle/", views.task_toggle_view, name="web-task-toggle"),
    path("tasks/<int:task_id>/assign/", views.task_assign_view, name="web-task-assign"),
    path("tasks/<int:task_id>/delete/", views.task_delete_view, name="web-task-delete"),
    path("my-tasks/", views.my_tasks_view, name="web-my-tasks"),
    path("side-tasks/", views.side_tasks_view, name="web-side-tasks"),
    path(
        "side-tasks/<int:side_task_id>/toggle/",
        views.side_task_toggle_view,
        name="web-side-task-toggle",
    ),
    path(
        "side-tasks/<int:side_task_id>/edit/",
        views.side_task_edit_view,
        name="web-side-task-edit",
    ),
    path(
        "side-tasks/<int:side_task_id>/delete/",
        views.side_task_delete_view,
        name="web-side-task-delete",
    ),
    path(
        "side-tasks/<int:side_task_id>/followups/create/",
        views.side_task_followup_create_view,
        name="web-side-task-followup-create",
    ),
    path(
        "side-task-updates/<int:update_id>/edit/",
        views.side_task_update_edit_view,
        name="web-side-task-update-edit",
    ),
    path(
        "side-task-updates/<int:update_id>/delete/",
        views.side_task_update_delete_view,
        name="web-side-task-update-delete",
    ),
    path(
        "updates/tasks-options/",
        views.project_tasks_options_view,
        name="web-project-tasks-options",
    ),
    path("updates/create/", views.update_create_view, name="web-update-create"),
    path("updates/<int:update_id>/edit/", views.update_edit_view, name="web-update-edit"),
    path("updates/<int:update_id>/delete/", views.update_delete_view, name="web-update-delete"),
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
    # Full Team CRUD, Workspace Settings & Integrations (Replaces Django Admin 100%)
    path("team/", views.team_settings_view, name="web-team"),
    path("team/users/create/", views.team_user_create_view, name="web-user-create"),
    path("team/users/<int:user_id>/edit/", views.team_user_edit_view, name="web-user-edit"),
    path("team/users/<int:user_id>/delete/", views.team_user_delete_view, name="web-user-delete"),
    path("team/settings/save/", views.workspace_settings_save_view, name="web-workspace-save"),
    path("team/integrations/trello/save/", views.trello_settings_save_view, name="web-trello-save"),
    path("team/integrations/trello/boards/", views.trello_fetch_boards_view, name="web-trello-boards"),
    path("team/integrations/trello/sync-all/", views.trello_sync_all_view, name="web-trello-sync-all"),
    path("team/integrations/trello/import/", views.trello_import_cards_view, name="web-trello-import"),
    path("team/integrations/telegram/test/", views.telegram_test_view, name="web-telegram-test"),
    # Real-Time Web Notifications & Mute Settings
    path("notifications/poll/", views.notifications_poll_view, name="web-notifications-poll"),
    path(
        "notifications/mark-read/",
        views.notifications_mark_read_view,
        name="web-notifications-mark-read",
    ),
    path(
        "notifications/preferences/",
        views.notifications_preferences_view,
        name="web-notifications-preferences",
    ),
    # WhatsApp-Style Team Group & Private Chat
    path("chat/", views.chat_page_view, name="web-chat"),
    path("chat/api/rooms/", views.web_chat_rooms_view, name="web-chat-rooms"),
    path("chat/api/direct/", views.web_chat_direct_start_view, name="web-chat-direct"),
    path(
        "chat/api/rooms/<int:room_id>/messages/",
        views.web_chat_messages_view,
        name="web-chat-messages",
    ),
    path(
        "chat/api/rooms/<int:room_id>/mute/",
        views.web_chat_mute_view,
        name="web-chat-mute",
    ),
    path(
        "chat/api/reference-options/",
        views.web_chat_reference_options_view,
        name="web-chat-references",
    ),
]
