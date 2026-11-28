import datetime

from django.test import TestCase
from django.utils import timezone

from apps.accounts.models import User
from apps.projects.models import Project, Task


class WebAppSmartRoutingAndViewsTestSuite(TestCase):
    def setUp(self):
        self.engineer = User.objects.create_user(
            username="web_eng",
            password="Password123!",
            first_name="Karim",
            last_name="Hassan",
            role=User.Role.ENGINEER,
            preferred_language="ar",
            is_active_field_member=False,
        )
        self.tech = User.objects.create_user(
            username="web_tech",
            password="Password123!",
            first_name="Ahmed",
            last_name="Saeed",
            role=User.Role.TECHNICIAN,
            preferred_language="ar",
            is_active_field_member=True,
        )
        self.manager = User.objects.create_user(
            username="web_mgr",
            password="Password123!",
            first_name="Tarek",
            last_name="Mansour",
            role=User.Role.MANAGER,
            preferred_language="en",
            is_active_field_member=False,
        )

        self.project = Project.objects.create(
            title="Press Line Hydraulic Upgrade",
            location="Press Hall A",
            status=Project.Status.WAITING_PARTS,
            priority=Project.Priority.HIGH,
            blocker_reason="Waiting Rexroth directional valve",
            target_date=timezone.localdate() + datetime.timedelta(days=5),
            lead_engineer=self.engineer,
            created_by=self.engineer,
        )
        self.project.assigned_members.set([self.tech])
        self.task = Task.objects.create(
            project=self.project,
            title="Mount manifold block",
            stage=Task.Stage.INSTALLATION,
            status=Task.Status.TODO,
            weight=2,
        )
        self.task.assigned_to.set([self.tech])

    def test_smart_root_redirect_unauthenticated_and_authenticated(self):
        # Unauthenticated GET / -> 302 to /login/
        r_anon = self.client.get("/")
        self.assertEqual(r_anon.status_code, 302)
        self.assertEqual(r_anon["Location"], "/login/")

        # Login page renders cleanly (200 OK) with Tailwind CDN, Google Fonts & Lucide
        login_page = self.client.get("/login/")
        self.assertEqual(login_page.status_code, 200)
        self.assertContains(login_page, "https://cdn.tailwindcss.com")
        self.assertContains(login_page, "family=Cairo")
        self.assertContains(login_page, "https://unpkg.com/lucide@latest")

        # Authenticate via POST /login/
        post_login = self.client.post(
            "/login/",
            {"username": "web_eng", "password": "Password123!"},
        )
        self.assertEqual(post_login.status_code, 302)
        self.assertEqual(post_login["Location"], "/dashboard/")

        # Authenticated GET / -> 302 to /dashboard/
        r_auth = self.client.get("/")
        self.assertEqual(r_auth.status_code, 302)
        self.assertEqual(r_auth["Location"], "/dashboard/")

        # Dashboard renders interpolated greeting (no raw {name} placeholder)
        dash = self.client.get("/dashboard/")
        self.assertEqual(dash.status_code, 200)
        self.assertContains(dash, "Karim Hassan")
        self.assertNotContains(dash, "{name}")

        # Authenticated GET /login/ -> 302 to /dashboard/
        r_login_auth = self.client.get("/login/")
        self.assertEqual(r_login_auth.status_code, 302)
        self.assertEqual(r_login_auth["Location"], "/dashboard/")

        # POST /logout/ -> 302 to /login/
        r_logout = self.client.post("/logout/")
        self.assertEqual(r_logout.status_code, 302)
        self.assertEqual(r_logout["Location"], "/login/")

    def test_rtl_ar_and_ltr_en_language_switching(self):
        self.client.force_login(self.engineer)
        dash_ar = self.client.get("/dashboard/")
        self.assertEqual(dash_ar.status_code, 200)
        self.assertContains(dash_ar, 'lang="ar" dir="rtl"')

        # Switch to English LTR
        self.client.post("/set-language/", {"lang": "en", "next": "/dashboard/"})
        dash_en = self.client.get("/dashboard/")
        self.assertEqual(dash_en.status_code, 200)
        self.assertContains(dash_en, 'lang="en" dir="ltr"')

    def test_all_executive_web_views_htmx_and_rbac(self):
        self.client.force_login(self.engineer)

        # Projects Hub + HTMX partial filter
        self.assertEqual(self.client.get("/projects/").status_code, 200)
        htmx_res = self.client.get(
            "/projects/?filter=waiting", HTTP_HX_REQUEST="true"
        )
        self.assertEqual(htmx_res.status_code, 200)
        self.assertContains(htmx_res, self.project.code)

        # Project Detail + HTMX task toggle with OOB progress bar swap
        self.assertEqual(
            self.client.get(f"/projects/{self.project.id}/").status_code, 200
        )
        toggle_res = self.client.post(
            f"/tasks/{self.task.id}/toggle/", HTTP_HX_REQUEST="true"
        )
        self.assertEqual(toggle_res.status_code, 200)
        self.assertContains(toggle_res, 'hx-swap-oob="true"')
        self.assertContains(toggle_res, "100%")

        # Attendance GET & POST save
        self.assertEqual(self.client.get("/attendance/").status_code, 200)
        att_post = self.client.post(
            "/attendance/",
            {
                "date": timezone.localdate().isoformat(),
                f"status_{self.tech.id}": "PRESENT",
                f"project_{self.tech.id}": str(self.project.id),
                f"note_{self.tech.id}": "Manifold piping",
            },
            HTTP_HX_REQUEST="true",
        )
        self.assertEqual(att_post.status_code, 204)

        # Reports + PDF download + Team page
        self.assertEqual(self.client.get("/reports/").status_code, 200)
        pdf_res = self.client.get("/reports/pdf/?lang=ar")
        self.assertEqual(pdf_res.status_code, 200)
        self.assertEqual(pdf_res["Content-Type"], "application/pdf")
        self.assertEqual(self.client.get("/team/").status_code, 200)

        # Strict RBAC for Technician
        self.client.force_login(self.tech)
        self.assertEqual(self.client.get("/reports/").status_code, 403)
        self.assertEqual(self.client.get("/team/").status_code, 403)

    def test_admin_retired_dashboard_crud_and_trello_settings(self):
        admin_user = User.objects.create_user(
            username="web_admin",
            password="Password123!",
            role=User.Role.ADMIN,
            is_staff=True,
            is_superuser=True,
        )
        self.client.force_login(admin_user)

        # Legacy /admin/ redirects straight to Dashboard Team & Settings (/team/)
        r_admin = self.client.get("/admin/")
        self.assertEqual(r_admin.status_code, 302)
        self.assertEqual(r_admin["Location"], "/team/")

        # Create, edit, and delete a team member directly from Dashboard
        r_create = self.client.post(
            "/team/users/create/",
            {
                "username": "new_tech_01",
                "password": "Password123!",
                "first_name": "Omar",
                "last_name": "Ali",
                "role": User.Role.TECHNICIAN,
                "job_title": "Electrician",
                "is_active_field_member": "on",
            },
        )
        self.assertEqual(r_create.status_code, 302)
        created = User.objects.get(username="new_tech_01")
        self.assertEqual(created.job_title, "Electrician")

        r_edit = self.client.post(
            f"/team/users/{created.id}/edit/",
            {
                "first_name": "Omar",
                "last_name": "Hassan",
                "role": User.Role.ENGINEER,
                "job_title": "Controls Lead",
                "is_active": "on",
            },
        )
        self.assertEqual(r_edit.status_code, 302)
        created.refresh_from_db()
        self.assertEqual(created.role, User.Role.ENGINEER)

        r_del = self.client.post(f"/team/users/{created.id}/delete/")
        self.assertEqual(r_del.status_code, 302)
        self.assertFalse(User.objects.filter(pk=created.id).exists())

        # Save Trello settings & verify Dashboard Integrations tab renders
        r_trello = self.client.post(
            "/team/integrations/trello/save/",
            {
                "trello_enabled": "on",
                "trello_api_key": "testkey123",
                "trello_api_token": "testtoken456",
                "trello_board_id": "board1",
                "trello_board_name": "Factory Board",
                "trello_list_id": "list1",
                "trello_list_name": "Active Projects",
            },
        )
        self.assertEqual(r_trello.status_code, 302)
        team_page = self.client.get("/team/?tab=integrations")
        self.assertEqual(team_page.status_code, 200)
        self.assertContains(team_page, "trello.com/power-ups/admin")

        # Delete Task via HTMX + Delete Project directly from Dashboard
        r_del_task = self.client.post(
            f"/tasks/{self.task.id}/delete/", HTTP_HX_REQUEST="true"
        )
        self.assertEqual(r_del_task.status_code, 200)
        self.assertFalse(Task.objects.filter(pk=self.task.id).exists())

        r_del_proj = self.client.post(f"/projects/{self.project.id}/delete/")
        self.assertEqual(r_del_proj.status_code, 302)
        self.assertFalse(Project.objects.filter(pk=self.project.id).exists())
