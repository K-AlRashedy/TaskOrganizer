import datetime
import io
import uuid

from django.core.files.base import ContentFile
from django.core.management.base import BaseCommand
from django.db import transaction
from django.utils import timezone
from PIL import Image, ImageDraw

from apps.accounts.models import User
from apps.attendance.models import DailyAttendance
from apps.projects.models import (
    Project,
    ProjectUpdate,
    Task,
    UpdateComment,
    UpdatePhoto,
)


def _create_sample_image(label: str, bg_color: tuple[int, int, int]) -> ContentFile:
    img = Image.new("RGB", (640, 420), color=bg_color)
    draw = ImageDraw.Draw(img)
    draw.rectangle([24, 24, 616, 396], outline=(255, 255, 255), width=4)
    draw.text((48, 180), label, fill=(255, 255, 255))
    buf = io.BytesIO()
    img.save(buf, format="WEBP", quality=80)
    buf.seek(0)
    return ContentFile(buf.read(), name=f"{uuid.uuid4().hex[:10]}.webp")


class Command(BaseCommand):
    help = "Seed realistic factory Projects & Maintenance demo data (idempotent)."

    @transaction.atomic
    def handle(self, *args, **options):
        today = timezone.localdate()
        now = timezone.now()

        # 1. Users (Admin, Lead Engineer, 4 Mechanical Technicians, Department Manager)
        users_spec = [
            {
                "username": "admin",
                "first_name": "System",
                "last_name": "Admin",
                "role": User.Role.ADMIN,
                "job_title": "System Administrator",
                "phone": "+201000000001",
                "preferred_language": User.Language.EN,
                "is_active_field_member": False,
                "is_staff": True,
                "is_superuser": True,
                "password": "Admin123!",
            },
            {
                "username": "eng_karim",
                "first_name": "Karim",
                "last_name": "Hassan",
                "role": User.Role.ENGINEER,
                "job_title": "Projects & Maintenance Lead Engineer",
                "phone": "+201000000002",
                "preferred_language": User.Language.AR,
                "is_active_field_member": False,
                "is_staff": True,
                "is_superuser": False,
                "password": "User1234!",
            },
            {
                "username": "mgr_tarek",
                "first_name": "Tarek",
                "last_name": "Mansour",
                "role": User.Role.MANAGER,
                "job_title": "Engineering Department Manager",
                "phone": "+201000000003",
                "preferred_language": User.Language.AR,
                "is_active_field_member": False,
                "is_staff": False,
                "is_superuser": False,
                "password": "User1234!",
            },
            {
                "username": "tech_ahmed",
                "first_name": "Ahmed",
                "last_name": "Saeed",
                "role": User.Role.TECHNICIAN,
                "job_title": "Senior Mechanical Technician",
                "phone": "+201000000011",
                "preferred_language": User.Language.AR,
                "is_active_field_member": True,
                "is_staff": False,
                "is_superuser": False,
                "password": "User1234!",
            },
            {
                "username": "tech_mahmoud",
                "first_name": "Mahmoud",
                "last_name": "Ali",
                "role": User.Role.TECHNICIAN,
                "job_title": "Mechanical & Welding Technician",
                "phone": "+201000000012",
                "preferred_language": User.Language.AR,
                "is_active_field_member": True,
                "is_staff": False,
                "is_superuser": False,
                "password": "User1234!",
            },
            {
                "username": "tech_youssef",
                "first_name": "Youssef",
                "last_name": "Nabil",
                "role": User.Role.TECHNICIAN,
                "job_title": "Hydraulics & Pneumatics Technician",
                "phone": "+201000000013",
                "preferred_language": User.Language.AR,
                "is_active_field_member": True,
                "is_staff": False,
                "is_superuser": False,
                "password": "User1234!",
            },
            {
                "username": "tech_mostafa",
                "first_name": "Mostafa",
                "last_name": "Gamal",
                "role": User.Role.TECHNICIAN,
                "job_title": "Fabrication & Alignment Technician",
                "phone": "+201000000014",
                "preferred_language": User.Language.AR,
                "is_active_field_member": True,
                "is_staff": False,
                "is_superuser": False,
                "password": "User1234!",
            },
        ]

        users: dict[str, User] = {}
        for spec in users_spec:
            pwd = spec.pop("password")
            user, created = User.objects.get_or_create(
                username=spec["username"],
                defaults=spec,
            )
            if created:
                user.set_password(pwd)
                user.save()
            users[user.username] = user

        lead = users["eng_karim"]
        mgr = users["mgr_tarek"]
        t1, t2, t3, t4 = (
            users["tech_ahmed"],
            users["tech_mahmoud"],
            users["tech_youssef"],
            users["tech_mostafa"],
        )

        # 2. Realistic Factory Projects
        projects_spec = [
            {
                "key": "ball_mill",
                "title": "Oxide Ball Mill Main Gearbox Overhaul",
                "description": (
                    "Full teardown, bearing inspection, gear backlash measurement, "
                    "oil seal replacement, and laser shaft alignment for Ball Mill #2."
                ),
                "location": "Oxide Ball Mill",
                "category": Project.Category.MAINTENANCE,
                "status": Project.Status.IN_PROGRESS,
                "priority": Project.Priority.URGENT,
                "blocker_reason": "",
                "start_date": today - datetime.timedelta(days=8),
                "target_date": today + datetime.timedelta(days=4),
                "members": [t1, t2],
                "tasks": [
                    ("Lockout/Tagout & gearbox draining", Task.Stage.DESIGN, Task.Status.DONE, 1, [t1]),
                    ("Order SKF 22226 spherical roller bearings", Task.Stage.PROCUREMENT, Task.Status.DONE, 2, [lead]),
                    ("Machine new bearing housing shims", Task.Stage.FABRICATION, Task.Status.DONE, 2, [t2]),
                    ("Install bearings & torque housing bolts", Task.Stage.INSTALLATION, Task.Status.IN_PROGRESS, 3, [t1, t2]),
                    ("Laser alignment & 4-hour load test", Task.Stage.TESTING, Task.Status.TODO, 2, [t1]),
                ],
            },
            {
                "key": "conveyor_mod",
                "title": "Assembly Line 2 Transfer Conveyor Upgrade",
                "description": (
                    "Fabricate heavy-duty side guides, install SEW variable-speed drive, "
                    "and upgrade emergency pull-cord safety switches."
                ),
                "location": "Assembly Line 2",
                "category": Project.Category.MODIFICATION,
                "status": Project.Status.WAITING_PARTS,
                "priority": Project.Priority.HIGH,
                "blocker_reason": "Waiting for SEW 5.5 kW helical bevel gearmotor from local distributor (ETA 3 days).",
                "start_date": today - datetime.timedelta(days=14),
                "target_date": today - datetime.timedelta(days=2),  # Overdue!
                "members": [t2, t4],
                "tasks": [
                    ("Measure conveyor frame & draft CAD brackets", Task.Stage.DESIGN, Task.Status.DONE, 2, [lead]),
                    ("Procure SEW 5.5 kW gearmotor & rollers", Task.Stage.PROCUREMENT, Task.Status.BLOCKED, 2, [lead]),
                    ("Weld steel guide frames in workshop", Task.Stage.FABRICATION, Task.Status.DONE, 3, [t2, t4]),
                    ("Mount gearmotor and tension modular belt", Task.Stage.INSTALLATION, Task.Status.TODO, 3, [t4]),
                    ("Run speed synchronization & safety stop test", Task.Stage.TESTING, Task.Status.TODO, 2, [t2, t4]),
                ],
            },
            {
                "key": "hydraulic_press",
                "title": "Hydraulic Press #4 Manifold & Cylinder Reseal",
                "description": (
                    "Resolve 220-bar main ram internal oil bypass, replace Viton seal kit, "
                    "and flush hydraulic tank to ISO 4406 cleanliness."
                ),
                "location": "Press Shop — Bay B",
                "category": Project.Category.MAINTENANCE,
                "status": Project.Status.IN_PROGRESS,
                "priority": Project.Priority.HIGH,
                "blocker_reason": "",
                "start_date": today - datetime.timedelta(days=4),
                "target_date": today + datetime.timedelta(days=2),
                "members": [t3],
                "tasks": [
                    ("Pressure test proportional valve bank", Task.Stage.DESIGN, Task.Status.DONE, 1, [t3]),
                    ("Confirm Viton seal kit stock from warehouse", Task.Stage.PROCUREMENT, Task.Status.DONE, 1, [t3]),
                    ("Hone cylinder bore & install seal kit", Task.Stage.INSTALLATION, Task.Status.IN_PROGRESS, 3, [t3]),
                    ("240-bar static hold test (30 min zero-drop)", Task.Stage.TESTING, Task.Status.TODO, 2, [t3]),
                ],
            },
            {
                "key": "dust_collector",
                "title": "Mixing Area Dust Collector Ductwork Relocation",
                "description": (
                    "Reroute 450mm galvanized extraction ducting to clear overhead crane path "
                    "and install motorized blast gates."
                ),
                "location": "Workshop & Mixing Hall",
                "category": Project.Category.INSTALLATION,
                "status": Project.Status.WAITING_DECISION,
                "priority": Project.Priority.MEDIUM,
                "blocker_reason": "Awaiting Plant Manager approval on Saturday 6-hour production shutdown window.",
                "start_date": today - datetime.timedelta(days=6),
                "target_date": today + datetime.timedelta(days=10),
                "members": [t4, t1],
                "tasks": [
                    ("Finalize isometric ductwork layout", Task.Stage.DESIGN, Task.Status.DONE, 2, [lead]),
                    ("Fabricate 450mm flanged elbows & hangers", Task.Stage.FABRICATION, Task.Status.IN_PROGRESS, 3, [t4]),
                    ("Install overhead ducting & blast gates", Task.Stage.INSTALLATION, Task.Status.TODO, 3, [t1, t4]),
                    ("Airflow anemometer verification", Task.Stage.TESTING, Task.Status.TODO, 1, [lead]),
                ],
            },
            {
                "key": "air_compressor",
                "title": "Atlas Copco GA55 Air Receiver Drain Retrofit",
                "description": (
                    "Replaced faulty float drains with zero-loss Bekomat electronic condensate drains "
                    "and calibrated safety relief valve."
                ),
                "location": "Utility Compressor Room",
                "category": Project.Category.PROJECT,
                "status": Project.Status.COMPLETED,
                "priority": Project.Priority.MEDIUM,
                "blocker_reason": "",
                "start_date": today - datetime.timedelta(days=18),
                "target_date": today - datetime.timedelta(days=5),
                "members": [t3, t4],
                "tasks": [
                    ("Isolate receiver & depressurize line", Task.Stage.DESIGN, Task.Status.DONE, 1, [t3]),
                    ("Install Bekomat zero-loss drain manifold", Task.Stage.INSTALLATION, Task.Status.DONE, 3, [t3, t4]),
                    ("Leak test at 8.5 bar & handover", Task.Stage.TESTING, Task.Status.DONE, 2, [t3]),
                ],
            },
        ]

        projects: dict[str, Project] = {}
        for p_spec in projects_spec:
            key = p_spec["key"]
            project, created = Project.objects.get_or_create(
                title=p_spec["title"],
                defaults={
                    "description": p_spec["description"],
                    "location": p_spec["location"],
                    "category": p_spec["category"],
                    "status": p_spec["status"],
                    "priority": p_spec["priority"],
                    "blocker_reason": p_spec["blocker_reason"],
                    "start_date": p_spec["start_date"],
                    "target_date": p_spec["target_date"],
                    "lead_engineer": lead,
                    "created_by": lead,
                },
            )
            if created:
                project.assigned_members.set(p_spec["members"])
                for idx, (t_title, t_stage, t_status, t_weight, t_assignees) in enumerate(p_spec["tasks"], start=1):
                    task = Task.objects.create(
                        client_uuid=uuid.uuid4(),
                        project=project,
                        title=t_title,
                        stage=t_stage,
                        status=t_status,
                        weight=t_weight,
                        order=idx,
                        due_date=p_spec["target_date"],
                    )
                    task.assigned_to.set(t_assignees)
            projects[key] = project

        # 3. Sample Site Logs (ProjectUpdates), Photos & Comments
        if not ProjectUpdate.objects.exists():
            ball_mill = projects["ball_mill"]
            conv = projects["conveyor_mod"]
            press = projects["hydraulic_press"]

            u1 = ProjectUpdate.objects.create(
                client_uuid=uuid.uuid4(),
                project=ball_mill,
                task=ball_mill.tasks.filter(stage=Task.Stage.INSTALLATION).first(),
                author=t1,
                update_type=ProjectUpdate.UpdateType.PROGRESS,
                description=(
                    "تم فك البلي التالف وتنظيف بيت البلي بالكامل وتجهيز الشيمز الجديدة. "
                    "Fitted inner race onto main pinion shaft using induction heater at 110°C."
                ),
                location_note="Oxide Ball Mill — North Gearbox Pit",
                happened_at=now - datetime.timedelta(hours=3),
            )
            UpdatePhoto.objects.create(
                client_uuid=uuid.uuid4(),
                update=u1,
                image=_create_sample_image("BEFORE: Worn Spherical Bearing", (30, 58, 138)),
                photo_tag=UpdatePhoto.PhotoTag.BEFORE,
                caption="Pitting visible on outer race of old 22226 bearing",
            )
            UpdatePhoto.objects.create(
                client_uuid=uuid.uuid4(),
                update=u1,
                image=_create_sample_image("DURING: Cleaned Housing & New Shims", (29, 78, 216)),
                photo_tag=UpdatePhoto.PhotoTag.DURING,
                caption="Machined stainless steel shims verified with micrometer",
            )
            c1 = UpdateComment.objects.create(
                client_uuid=uuid.uuid4(),
                update=u1,
                author=mgr,
                body="@eng_karim Great progress. Please share the laser alignment printout before restarting the mill.",
            )
            c1.mentioned_users.set([lead])

            u2 = ProjectUpdate.objects.create(
                client_uuid=uuid.uuid4(),
                project=conv,
                task=conv.tasks.filter(stage=Task.Stage.PROCUREMENT).first(),
                author=lead,
                update_type=ProjectUpdate.UpdateType.PARTS_REQUEST,
                description=(
                    "الموتور الجيربوكس SEW 5.5 kW ما زال في التخليص الجمركي لدى المورد. "
                    "Side guide fabrication is 100% ready in workshop awaiting motor delivery."
                ),
                location_note="Assembly Line 2 — Transfer Zone",
                happened_at=now - datetime.timedelta(hours=2),
            )
            UpdatePhoto.objects.create(
                client_uuid=uuid.uuid4(),
                update=u2,
                image=_create_sample_image("AFTER: Fabricated Guide Frames", (14, 116, 144)),
                photo_tag=UpdatePhoto.PhotoTag.AFTER,
                caption="Epoxy-primed guide brackets ready for Line 2 installation",
            )

            u3 = ProjectUpdate.objects.create(
                client_uuid=uuid.uuid4(),
                project=press,
                task=press.tasks.filter(stage=Task.Stage.INSTALLATION).first(),
                author=t3,
                update_type=ProjectUpdate.UpdateType.ISSUE,
                description=(
                    "Discovered minor scoring on secondary check valve seat while flushing tank. "
                    "Lapped valve seat and ordered spare cartridge as preventive backup."
                ),
                location_note="Press Shop — Hydraulic Press #4",
                happened_at=now - datetime.timedelta(minutes=45),
            )
            UpdatePhoto.objects.create(
                client_uuid=uuid.uuid4(),
                update=u3,
                image=_create_sample_image("DEFECT: Valve Seat Micro-Scoring", (180, 83, 9)),
                photo_tag=UpdatePhoto.PhotoTag.DEFECT,
                caption="Close-up of check valve seat before lapping",
            )

        # 4. Daily Attendance Records (last 5 days including Today)
        roster_templates = [
            (t1, DailyAttendance.Status.PRESENT, datetime.time(7, 55), projects["ball_mill"], "Gearbox bearing assembly & alignment"),
            (t2, DailyAttendance.Status.PRESENT, datetime.time(8, 0), projects["ball_mill"], "Gearbox housing torque & shim fitting"),
            (t3, DailyAttendance.Status.LATE, datetime.time(8, 25), projects["hydraulic_press"], "Press #4 cylinder resealing"),
            (t4, DailyAttendance.Status.PRESENT, datetime.time(7, 50), projects["dust_collector"], "Workshop 450mm duct elbow welding"),
        ]
        for day_offset in range(0, 5):
            rec_date = today - datetime.timedelta(days=day_offset)
            for idx, (tech, status, check_in, proj, note) in enumerate(roster_templates):
                day_status = status
                if day_offset == 2 and idx == 3:
                    day_status = DailyAttendance.Status.ERRAND
                elif day_offset == 3 and idx == 2:
                    day_status = DailyAttendance.Status.LEAVE
                DailyAttendance.objects.get_or_create(
                    date=rec_date,
                    technician=tech,
                    defaults={
                        "client_uuid": uuid.uuid4(),
                        "status": day_status,
                        "check_in_time": None if day_status in {DailyAttendance.Status.LEAVE, DailyAttendance.Status.ABSENT} else check_in,
                        "assigned_project": None if day_status in {DailyAttendance.Status.LEAVE, DailyAttendance.Status.ABSENT} else proj,
                        "assigned_task_note": "" if day_status in {DailyAttendance.Status.LEAVE, DailyAttendance.Status.ABSENT} else note,
                        "notes": "Seeded shift roster record",
                        "recorded_by": lead,
                    },
                )

        self.stdout.write(
            self.style.SUCCESS(
                "Successfully seeded Industrial Projects & Maintenance demo data!\n"
                "  Admin:      admin / Admin123!\n"
                "  Engineer:   eng_karim / User1234!\n"
                "  Manager:    mgr_tarek / User1234!\n"
                "  Technicians: tech_ahmed, tech_mahmoud, tech_youssef, tech_mostafa / User1234!"
            )
        )
