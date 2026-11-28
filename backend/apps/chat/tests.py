from django.contrib.auth import get_user_model
from django.test import TestCase
from rest_framework.test import APIClient

from apps.notifications.models import SystemNotification
from apps.projects.models import Project, ProjectUpdate

User = get_user_model()


class WhatsAppChatAndMuteTestCase(TestCase):
    def setUp(self):
        self.alice = User.objects.create_user(
            username="alice_eng",
            password="Password123!",
            role=User.Role.ENGINEER,
            first_name="Alice",
            last_name="Engineer",
        )
        self.bob = User.objects.create_user(
            username="bob_tech",
            password="Password123!",
            role=User.Role.TECHNICIAN,
            first_name="Bob",
            last_name="Tech",
        )
        self.charlie = User.objects.create_user(
            username="charlie_mgr",
            password="Password123!",
            role=User.Role.MANAGER,
            first_name="Charlie",
            last_name="Manager",
        )
        self.api_alice = APIClient()
        self.api_alice.force_authenticate(user=self.alice)
        self.api_bob = APIClient()
        self.api_bob.force_authenticate(user=self.bob)
        self.api_charlie = APIClient()
        self.api_charlie.force_authenticate(user=self.charlie)

    def test_group_chat_with_update_reference_and_mentions_notifies_all_except_sender(self):
        proj = Project.objects.create(title="Boiler Valve Inspection", location="Boiler Room")
        upd = ProjectUpdate.objects.create(
            project=proj,
            author=self.alice,
            update_type=ProjectUpdate.UpdateType.ISSUE,
            description="Pressure relief valve leaking slightly.",
        )
        SystemNotification.objects.all().delete()

        # Alice loads rooms -> pinned Team Group exists
        rooms_resp = self.api_alice.get("/api/v1/chat/rooms/")
        self.assertEqual(rooms_resp.status_code, 200)
        group_room = rooms_resp.json()["rooms"][0]
        self.assertEqual(group_room["room_type"], "GROUP")

        # Alice sends group message mentioning @bob_tech and referencing field update
        send_resp = self.api_alice.post(
            f"/api/v1/chat/rooms/{group_room['id']}/messages/",
            {
                "body": "Hey @bob_tech check this valve update asap!",
                "referenced_update": upd.pk,
            },
            format="json",
        )
        self.assertEqual(send_resp.status_code, 201)
        msg = send_resp.json()
        self.assertEqual(msg["referenced_update"]["id"], upd.pk)
        self.assertIn("bob_tech", msg["mentioned_usernames"])

        # Alice (sender) does NOT get buzzed by her own group chat message
        alice_notifs = self.api_alice.get("/api/v1/notifications/").json()
        self.assertEqual(alice_notifs["unread_count"], 0)

        # Bob and Charlie BOTH receive the group chat notification
        bob_notifs = self.api_bob.get("/api/v1/notifications/").json()
        charlie_notifs = self.api_charlie.get("/api/v1/notifications/").json()
        self.assertEqual(bob_notifs["unread_count"], 1)
        self.assertEqual(charlie_notifs["unread_count"], 1)
        self.assertEqual(bob_notifs["results"][0]["event_type"], SystemNotification.EventType.CHAT_GROUP)
        self.assertEqual(bob_notifs["results"][0]["chat_room_id"], group_room["id"])

    def test_private_dm_privacy_and_mute_controls(self):
        SystemNotification.objects.all().delete()

        # Alice starts a private DM with Bob
        dm_resp = self.api_alice.post("/api/v1/chat/direct/", {"user_id": self.bob.pk}, format="json")
        self.assertEqual(dm_resp.status_code, 200)
        dm_id = dm_resp.json()["id"]

        # Charlie cannot read Alice <-> Bob private DM
        forbidden_resp = self.api_charlie.get(f"/api/v1/chat/rooms/{dm_id}/messages/")
        self.assertEqual(forbidden_resp.status_code, 403)

        # Alice sends a DM to Bob
        send_resp = self.api_alice.post(
            f"/api/v1/chat/rooms/{dm_id}/messages/",
            {"body": "Private calibration code 4821"},
            format="json",
        )
        self.assertEqual(send_resp.status_code, 201)

        # Bob receives the DM notification; Charlie sees ZERO DM notifications!
        bob_notifs = self.api_bob.get("/api/v1/notifications/").json()
        charlie_notifs = self.api_charlie.get("/api/v1/notifications/").json()
        self.assertEqual(bob_notifs["unread_count"], 1)
        self.assertEqual(bob_notifs["results"][0]["event_type"], SystemNotification.EventType.CHAT_DIRECT)
        self.assertEqual(charlie_notifs["unread_count"], 0)

        # Bob mutes this specific DM room -> notification disappears from Bob's active alert feed
        mute_room_resp = self.api_bob.post(
            f"/api/v1/chat/rooms/{dm_id}/mute/",
            {"is_muted": True},
            format="json",
        )
        self.assertEqual(mute_room_resp.status_code, 200)
        self.assertTrue(mute_room_resp.json()["is_muted"])
        bob_after_room_mute = self.api_bob.get("/api/v1/notifications/").json()
        self.assertEqual(bob_after_room_mute["unread_count"], 0)

        # Bob unmutes the room, then enables global mute_direct_chat preference
        self.api_bob.post(f"/api/v1/chat/rooms/{dm_id}/mute/", {"is_muted": False}, format="json")
        pref_resp = self.api_bob.patch(
            "/api/v1/notifications/preferences/",
            {"mute_direct_chat": True},
            format="json",
        )
        self.assertEqual(pref_resp.status_code, 200)
        self.assertTrue(pref_resp.json()["mute_direct_chat"])
        bob_after_global_mute = self.api_bob.get("/api/v1/notifications/").json()
        self.assertEqual(bob_after_global_mute["unread_count"], 0)
