from django.contrib.auth import get_user_model
from django.test import TestCase
from rest_framework.test import APIClient

from apps.notifications.models import SystemNotification
from apps.projects.models import Project, ProjectUpdate, Task

User = get_user_model()


class RealTimeNotificationsTestCase(TestCase):
    def setUp(self):
        self.admin = User.objects.create_user(
            username="admin_notif",
            password="Password123!",
            role=User.Role.ADMIN,
            first_name="Admin",
            last_name="One",
        )
        self.tech = User.objects.create_user(
            username="tech_notif",
            password="Password123!",
            role=User.Role.TECHNICIAN,
            first_name="Ali",
            last_name="Tech",
        )
        self.api = APIClient()
        self.api.force_authenticate(user=self.tech)

    def test_project_task_update_signals_emit_notifications_to_all_logged_in_users(self):
        SystemNotification.objects.all().delete()

        proj = Project.objects.create(
            title="Compressor Belt Overhaul",
            location="Line 3",
            created_by=self.admin,
        )
        task = Task.objects.create(project=proj, title="Replace V-Belts")
        ProjectUpdate.objects.create(
            project=proj,
            task=task,
            author=self.admin,
            update_type=ProjectUpdate.UpdateType.PROGRESS,
            description="Installed new belts and aligned pulleys.",
        )

        # Mobile JWT API poll by another logged-in user (tech)
        resp = self.api.get("/api/v1/notifications/")
        self.assertEqual(resp.status_code, 200)
        data = resp.json()
        self.assertEqual(data["unread_count"], 3)
        self.assertEqual(len(data["results"]), 3)
        event_types = {row["event_type"] for row in data["results"]}
        self.assertIn(SystemNotification.EventType.PROJECT_CREATED, event_types)
        self.assertIn(SystemNotification.EventType.TASK_CREATED, event_types)
        self.assertIn(SystemNotification.EventType.UPDATE_CREATED, event_types)

        # Mark read via Mobile JWT API
        mark_resp = self.api.post(
            "/api/v1/notifications/mark-read/",
            {"last_read_id": data["latest_id"]},
            format="json",
        )
        self.assertEqual(mark_resp.status_code, 200)
        self.assertEqual(mark_resp.json()["unread_count"], 0)

        # Updating/toggling a task status must NOT spam notifications
        since_id = data["latest_id"]
        task.status = Task.Status.DONE
        task.save()
        inc_resp = self.api.get(f"/api/v1/notifications/?since_id={since_id}")
        self.assertEqual(inc_resp.status_code, 200)
        self.assertEqual(len(inc_resp.json()["results"]), 0)

        # Creating a new update DOES emit a notification
        ProjectUpdate.objects.create(
            project=proj,
            author=self.admin,
            update_type=ProjectUpdate.UpdateType.PROGRESS,
            description="Belt tension verified",
        )
        inc_resp2 = self.api.get(f"/api/v1/notifications/?since_id={since_id}")
        self.assertEqual(inc_resp2.status_code, 200)
        inc_data = inc_resp2.json()
        self.assertEqual(len(inc_data["results"]), 1)
        self.assertEqual(
            inc_data["results"][0]["event_type"],
            SystemNotification.EventType.UPDATE_CREATED,
        )
        self.assertEqual(inc_data["unread_count"], 1)

    def test_web_session_notifications_poll_and_mark_read(self):
        SystemNotification.objects.all().delete()
        Project.objects.create(title="Chiller Pump Swap", location="Utility Bay")

        self.client.force_login(self.tech)
        poll_resp = self.client.get("/notifications/poll/")
        self.assertEqual(poll_resp.status_code, 200)
        payload = poll_resp.json()
        self.assertGreaterEqual(payload["unread_count"], 1)
        self.assertTrue(len(payload["results"]) >= 1)

        mark_resp = self.client.post(
            "/notifications/mark-read/",
            {"last_read_id": payload["latest_id"]},
        )
        self.assertEqual(mark_resp.status_code, 200)
        self.assertEqual(mark_resp.json()["unread_count"], 0)
