import datetime
import io
import shutil
import tempfile
import uuid
from unittest.mock import patch

from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import override_settings
from django.utils import timezone
from PIL import Image
from rest_framework import status
from rest_framework.test import APITestCase

from apps.accounts.models import User
from apps.attendance.models import DailyAttendance
from apps.projects.models import Project, ProjectUpdate, Task, UpdateComment, UpdatePhoto


def _make_test_image(name: str = "test.webp", fmt: str = "WEBP") -> SimpleUploadedFile:
    img = Image.new("RGB", (800, 600), color=(37, 99, 235))
    buf = io.BytesIO()
    img.save(buf, format=fmt)
    buf.seek(0)
    ctype = "image/webp" if fmt == "WEBP" else "image/png"
    return SimpleUploadedFile(name, buf.read(), content_type=ctype)


class IndustrialBackendAPITestSuite(APITestCase):
    @classmethod
    def setUpClass(cls):
        super().setUpClass()
        cls._temp_media = tempfile.mkdtemp(prefix="ind_media_")
        cls._media_override = override_settings(MEDIA_ROOT=cls._temp_media)
        cls._media_override.enable()

    @classmethod
    def tearDownClass(cls):
        cls._media_override.disable()
        shutil.rmtree(cls._temp_media, ignore_errors=True)
        super().tearDownClass()

    def setUp(self):
        self.admin = User.objects.create_user(
            username="admin_test",
            password="Password123!",
            first_name="Admin",
            last_name="One",
            role=User.Role.ADMIN,
            is_active_field_member=False,
        )
        self.engineer = User.objects.create_user(
            username="eng_test",
            password="Password123!",
            first_name="Karim",
            last_name="Lead",
            role=User.Role.ENGINEER,
            telegram_chat_id="10002",
            is_active_field_member=False,
        )
        self.manager = User.objects.create_user(
            username="mgr_test",
            password="Password123!",
            first_name="Tarek",
            last_name="Manager",
            role=User.Role.MANAGER,
            is_active_field_member=False,
        )
        self.tech1 = User.objects.create_user(
            username="tech_one",
            password="Password123!",
            first_name="Ahmed",
            last_name="Tech",
            role=User.Role.TECHNICIAN,
            telegram_chat_id="10004",
            is_active_field_member=True,
        )
        self.tech2 = User.objects.create_user(
            username="tech_two",
            password="Password123!",
            first_name="Mahmoud",
            last_name="Tech",
            role=User.Role.TECHNICIAN,
            is_active_field_member=True,
        )

        self.project = Project.objects.create(
            title="Ball Mill Gearbox Rebuild",
            description="Complete overhaul of drive gearbox",
            location="Oxide Ball Mill",
            category=Project.Category.MAINTENANCE,
            status=Project.Status.IN_PROGRESS,
            priority=Project.Priority.URGENT,
            target_date=timezone.localdate() + datetime.timedelta(days=5),
            lead_engineer=self.engineer,
            created_by=self.engineer,
        )
        self.project.assigned_members.set([self.tech1, self.tech2])

    def _auth_as(self, user: User):
        self.client.force_authenticate(user=user)

    def test_health_endpoint_unauthenticated(self):
        self.client.force_authenticate(user=None)
        resp = self.client.get("/api/v1/health/")
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(resp.data["status"], "ok")
        self.assertEqual(resp.data["version"], "1.0.0")
        self.assertIn("server_time", resp.data)

    def test_jwt_login_refresh_and_me(self):
        self.client.force_authenticate(user=None)
        login_resp = self.client.post(
            "/api/v1/auth/login/",
            {"username": "eng_test", "password": "Password123!"},
            format="json",
        )
        self.assertEqual(login_resp.status_code, status.HTTP_200_OK)
        self.assertIn("access", login_resp.data)
        self.assertIn("refresh", login_resp.data)
        self.assertEqual(login_resp.data["user"]["role"], "ENGINEER")

        # Use Bearer token for GET/PATCH /auth/me/
        access = login_resp.data["access"]
        self.client.credentials(HTTP_AUTHORIZATION=f"Bearer {access}")
        me_resp = self.client.patch(
            "/api/v1/auth/me/",
            {"preferred_language": "en", "phone": "+201112223334"},
            format="json",
        )
        self.assertEqual(me_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(me_resp.data["preferred_language"], "en")
        self.assertEqual(me_resp.data["role"], "ENGINEER")  # cannot escalate role

        refresh_resp = self.client.post(
            "/api/v1/auth/refresh/",
            {"refresh": login_resp.data["refresh"]},
            format="json",
        )
        self.assertEqual(refresh_resp.status_code, status.HTTP_200_OK)
        self.assertIn("access", refresh_resp.data)
        self.client.credentials()

    def test_setup_qr_payload_rbac(self):
        self._auth_as(self.tech1)
        self.assertEqual(
            self.client.get("/api/v1/setup/qr-payload/").status_code,
            status.HTTP_403_FORBIDDEN,
        )
        self._auth_as(self.engineer)
        resp = self.client.get("/api/v1/setup/qr-payload/")
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertIn("lan_url", resp.data)
        self.assertIn("remote_url", resp.data)

    def test_project_code_generation_and_rbac_delete(self):
        self.assertRegex(self.project.code, r"^PRJ-\d{4}-\d{3}$")

        # Manager cannot create project
        self._auth_as(self.manager)
        resp = self.client.post(
            "/api/v1/projects/",
            {"title": "Blocked Create", "location": "Workshop"},
            format="json",
        )
        self.assertEqual(resp.status_code, status.HTTP_403_FORBIDDEN)

        # Engineer can create project and delete an empty one, but cannot delete one with updates
        self._auth_as(self.engineer)
        create_resp = self.client.post(
            "/api/v1/projects/",
            {
                "title": "Conveyor Guard",
                "location": "Assembly Line 2",
                "status": "WAITING_PARTS",
                "blocker_reason": "Awaiting safety switch",
                "priority": "HIGH",
            },
            format="json",
        )
        self.assertEqual(create_resp.status_code, status.HTTP_201_CREATED)
        new_id = create_resp.data["id"]

        # Add history to self.project -> engineer cannot delete it
        ProjectUpdate.objects.create(
            project=self.project,
            author=self.engineer,
            description="Started teardown",
        )
        del_with_history = self.client.delete(f"/api/v1/projects/{self.project.id}/")
        self.assertEqual(del_with_history.status_code, status.HTTP_403_FORBIDDEN)

        # Admin CAN delete project with history
        self._auth_as(self.admin)
        del_empty = self.client.delete(f"/api/v1/projects/{new_id}/")
        self.assertEqual(del_empty.status_code, status.HTTP_204_NO_CONTENT)

    def test_weighted_task_progress_recalculation_and_idempotency(self):
        self._auth_as(self.engineer)
        t1_uuid = str(uuid.uuid4())
        r1 = self.client.post(
            f"/api/v1/projects/{self.project.id}/tasks/",
            {
                "client_uuid": t1_uuid,
                "title": "Remove coupling",
                "stage": "DESIGN",
                "status": "DONE",
                "weight": 1,
                "assigned_to": [self.tech1.id],
            },
            format="json",
        )
        self.assertEqual(r1.status_code, status.HTTP_201_CREATED)
        self.assertEqual(r1.data["project_progress_percent"], 100)

        # Re-sending same client_uuid MUST return 200 OK without duplicating
        r1_dup = self.client.post(
            f"/api/v1/projects/{self.project.id}/tasks/",
            {
                "client_uuid": t1_uuid,
                "title": "Remove coupling",
                "stage": "DESIGN",
                "status": "DONE",
                "weight": 1,
            },
            format="json",
        )
        self.assertEqual(r1_dup.status_code, status.HTTP_200_OK)
        self.assertEqual(r1_dup.data["id"], r1.data["id"])
        self.assertEqual(Task.objects.filter(project=self.project).count(), 1)

        # Add second task with weight 3 (TODO) -> progress = 1 / 4 = 25%
        r2 = self.client.post(
            f"/api/v1/projects/{self.project.id}/tasks/",
            {
                "client_uuid": str(uuid.uuid4()),
                "title": "Install SKF bearings",
                "stage": "INSTALLATION",
                "status": "TODO",
                "weight": 3,
                "assigned_to": [self.tech1.id],
            },
            format="json",
        )
        self.assertEqual(r2.status_code, status.HTTP_201_CREATED)
        self.assertEqual(r2.data["project_progress_percent"], 25)
        t2_id = r2.data["id"]

        # Technician assigned to t2 CAN toggle status -> progress jumps to 100%
        self._auth_as(self.tech1)
        patch_ok = self.client.patch(
            f"/api/v1/tasks/{t2_id}/",
            {"status": "DONE"},
            format="json",
        )
        self.assertEqual(patch_ok.status_code, status.HTTP_200_OK)
        self.assertEqual(patch_ok.data["project_progress_percent"], 100)

        # Unassigned tech2 CANNOT modify t2
        self._auth_as(self.tech2)
        patch_denied = self.client.patch(
            f"/api/v1/tasks/{t2_id}/",
            {"status": "TODO"},
            format="json",
        )
        self.assertEqual(patch_denied.status_code, status.HTTP_403_FORBIDDEN)

        # Deleting t2 recalculates progress back cleanly
        self._auth_as(self.engineer)
        self.assertEqual(
            self.client.delete(f"/api/v1/tasks/{t2_id}/").status_code,
            status.HTTP_204_NO_CONTENT,
        )
        self.project.refresh_from_db()
        self.assertEqual(self.project.progress_percent, 100)

    @patch("apps.projects.views.notify_project_update")
    @patch("apps.projects.views.notify_comment_created")
    def test_updates_photos_comments_idempotency_and_tailscale_urls(
        self, mock_comment_notify, mock_update_notify
    ):
        self._auth_as(self.tech1)
        upd_uuid = str(uuid.uuid4())
        payload = {
            "client_uuid": upd_uuid,
            "project": self.project.id,
            "update_type": "ISSUE",
            "description": "Detected shaft runout 0.18mm on pinion side",
            "location_note": "Mill #2 Pit",
            "happened_at": timezone.now().isoformat(),
        }
        u_resp = self.client.post("/api/v1/updates/", payload, format="json")
        self.assertEqual(u_resp.status_code, status.HTTP_201_CREATED)
        mock_update_notify.assert_called_once()
        upd_id = u_resp.data["id"]

        # Duplicate client_uuid returns 200 OK & does NOT re-trigger Telegram alert
        u_dup = self.client.post("/api/v1/updates/", payload, format="json")
        self.assertEqual(u_dup.status_code, status.HTTP_200_OK)
        self.assertEqual(u_dup.data["id"], upd_id)
        mock_update_notify.assert_called_once()

        # Upload photo with Tailscale Funnel proxy headers -> generates https://*.ts.net URL + thumbnail
        photo_uuid = str(uuid.uuid4())
        p_resp = self.client.post(
            f"/api/v1/updates/{upd_id}/photos/",
            {
                "image": _make_test_image("shaft.webp", "WEBP"),
                "photo_tag": "DEFECT",
                "caption": "Dial indicator reading",
                "client_uuid": photo_uuid,
            },
            format="multipart",
            HTTP_X_FORWARDED_PROTO="https",
            HTTP_X_FORWARDED_HOST="factory-server.tail1234.ts.net",
        )
        self.assertEqual(p_resp.status_code, status.HTTP_201_CREATED)
        self.assertTrue(
            p_resp.data["image_url"].startswith("https://factory-server.tail1234.ts.net/media/")
        )
        self.assertTrue(
            p_resp.data["thumbnail_url"].startswith("https://factory-server.tail1234.ts.net/media/updates/thumbs/")
        )

        # Duplicate photo client_uuid returns 200 OK without creating second file
        p_dup = self.client.post(
            f"/api/v1/updates/{upd_id}/photos/",
            {
                "image": _make_test_image("shaft_dup.webp", "WEBP"),
                "photo_tag": "DEFECT",
                "client_uuid": photo_uuid,
            },
            format="multipart",
        )
        self.assertEqual(p_dup.status_code, status.HTTP_200_OK)
        self.assertEqual(UpdatePhoto.objects.filter(update_id=upd_id).count(), 1)

        # Manager CAN edit update text and post comments, but CANNOT delete updates
        self._auth_as(self.manager)
        edit_resp = self.client.patch(
            f"/api/v1/updates/{upd_id}/",
            {"description": "Updated by manager after inspection"},
            format="json",
        )
        self.assertEqual(edit_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(
            self.client.delete(f"/api/v1/updates/{upd_id}/").status_code,
            status.HTTP_403_FORBIDDEN,
        )
        # Engineer also CANNOT delete updates (Super Admin only)
        self._auth_as(self.engineer)
        self.assertEqual(
            self.client.delete(f"/api/v1/updates/{upd_id}/").status_code,
            status.HTTP_403_FORBIDDEN,
        )
        self._auth_as(self.manager)
        c_uuid = str(uuid.uuid4())
        c_resp = self.client.post(
            f"/api/v1/updates/{upd_id}/comments/",
            {
                "client_uuid": c_uuid,
                "body": "@eng_test Please verify shaft sleeve tolerance before assembly.",
            },
            format="json",
        )
        self.assertEqual(c_resp.status_code, status.HTTP_201_CREATED)
        self.assertIn(self.engineer.id, c_resp.data["mentioned_users"])
        mock_comment_notify.assert_called_once()

        # Duplicate comment client_uuid -> 200 OK
        c_dup = self.client.post(
            f"/api/v1/updates/{upd_id}/comments/",
            {"client_uuid": c_uuid, "body": "@eng_test Duplicate send"},
            format="json",
        )
        self.assertEqual(c_dup.status_code, status.HTTP_200_OK)
        self.assertEqual(UpdateComment.objects.filter(update_id=upd_id).count(), 1)

    def test_attendance_roster_bulk_upsert_and_monthly_report(self):
        today = timezone.localdate()
        # Technician cannot bulk-upsert attendance
        self._auth_as(self.tech1)
        self.assertEqual(
            self.client.post(
                "/api/v1/attendance/bulk-upsert/",
                {"date": today.isoformat(), "records": []},
                format="json",
            ).status_code,
            status.HTTP_403_FORBIDDEN,
        )

        # Engineer bulk-upserts roster atomically
        self._auth_as(self.engineer)
        c1, c2 = str(uuid.uuid4()), str(uuid.uuid4())
        bulk_payload = {
            "date": today.isoformat(),
            "records": [
                {
                    "client_uuid": c1,
                    "technician": self.tech1.id,
                    "status": "PRESENT",
                    "check_in_time": "07:55:00",
                    "assigned_projects": [self.project.id],
                    "assigned_task_note": "Gearbox shaft alignment",
                },
                {
                    "client_uuid": c2,
                    "technician": self.tech2.id,
                    "status": "LEAVE",
                    "assigned_task_note": "",
                },
            ],
        }
        up_resp = self.client.post(
            "/api/v1/attendance/bulk-upsert/", bulk_payload, format="json"
        )
        self.assertEqual(up_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(up_resp.data["summary"]["present"], 1)
        self.assertEqual(up_resp.data["summary"]["leave"], 1)

        # Idempotent re-submission works cleanly
        up_resp2 = self.client.post(
            "/api/v1/attendance/bulk-upsert/", bulk_payload, format="json"
        )
        self.assertEqual(up_resp2.status_code, status.HTTP_200_OK)
        self.assertEqual(DailyAttendance.objects.filter(date=today).count(), 2)

        # Technicians CAN view the full day's attendance roster (read-only)
        self._auth_as(self.tech1)
        tech_daily = self.client.get(f"/api/v1/attendance/daily/?date={today.isoformat()}")
        self.assertEqual(tech_daily.status_code, status.HTTP_200_OK)
        self.assertGreaterEqual(len(tech_daily.data["records"]), 2)

        # Monthly report aggregates counts & distinct projects
        self._auth_as(self.manager)
        monthly = self.client.get(
            f"/api/v1/attendance/monthly-report/?year={today.year}&month={today.month}"
        )
        self.assertEqual(monthly.status_code, status.HTTP_200_OK)
        tech_rows = {row["technician"]: row for row in monthly.data["technicians"]}
        self.assertEqual(tech_rows[self.tech1.id]["present"], 1)
        self.assertEqual(tech_rows[self.tech1.id]["distinct_projects_count"], 1)

    def test_dashboard_and_daily_summary_json_pdf_and_telegram(self):
        today = timezone.localdate()
        ProjectUpdate.objects.create(
            project=self.project,
            author=self.tech1,
            update_type=ProjectUpdate.UpdateType.PROGRESS,
            description="تم تركيب البلي ومراجعة الخلوص",
            happened_at=timezone.now(),
        )
        DailyAttendance.objects.create(
            date=today,
            technician=self.tech1,
            status=DailyAttendance.Status.PRESENT,
            assigned_project=self.project,
            recorded_by=self.engineer,
        )

        self._auth_as(self.manager)
        dash = self.client.get("/api/v1/dashboard/summary/")
        self.assertEqual(dash.status_code, status.HTTP_200_OK)
        self.assertEqual(dash.data["open_projects_count"], 1)
        self.assertEqual(len(dash.data["recent_updates"]), 1)

        # Arabic JSON Daily Summary
        ar_resp = self.client.get(
            f"/api/v1/reports/daily-summary/?date={today.isoformat()}&lang=ar"
        )
        self.assertEqual(ar_resp.status_code, status.HTTP_200_OK)
        self.assertIn("التقرير اليومي", ar_resp.data["formatted_text"])

        # English JSON Daily Summary
        en_resp = self.client.get(
            f"/api/v1/reports/daily-summary/?date={today.isoformat()}&lang=en"
        )
        self.assertEqual(en_resp.status_code, status.HTTP_200_OK)
        self.assertIn("Daily Projects & Maintenance Summary", en_resp.data["formatted_text"])

        # Arabic RTL PDF generation
        pdf_ar = self.client.get(
            f"/api/v1/reports/daily-summary/pdf/?date={today.isoformat()}&lang=ar"
        )
        self.assertEqual(pdf_ar.status_code, status.HTTP_200_OK)
        self.assertEqual(pdf_ar["Content-Type"], "application/pdf")
        self.assertTrue(pdf_ar.content.startswith(b"%PDF-"))

        # English LTR PDF generation
        pdf_en = self.client.get(
            f"/api/v1/reports/daily-summary/pdf/?date={today.isoformat()}&lang=en"
        )
        self.assertEqual(pdf_en.status_code, status.HTTP_200_OK)
        self.assertTrue(pdf_en.content.startswith(b"%PDF-"))

        # Telegram send endpoint (gracefully no-ops when token unset)
        tg_resp = self.client.post(
            "/api/v1/reports/daily-summary/send-telegram/",
            {"date": today.isoformat(), "lang": "ar"},
            format="json",
        )
        self.assertEqual(tg_resp.status_code, status.HTTP_200_OK)
        self.assertFalse(tg_resp.data["sent"])

        # Technician denied daily summary report
        self._auth_as(self.tech1)
        self.assertEqual(
            self.client.get("/api/v1/reports/daily-summary/").status_code,
            status.HTTP_403_FORBIDDEN,
        )

    def test_swagger_docs_and_schema_available(self):
        self.client.force_authenticate(user=None)
        schema_resp = self.client.get("/api/schema/")
        self.assertEqual(schema_resp.status_code, status.HTTP_200_OK)
        docs_resp = self.client.get("/api/docs/")
        self.assertEqual(docs_resp.status_code, status.HTTP_200_OK)
