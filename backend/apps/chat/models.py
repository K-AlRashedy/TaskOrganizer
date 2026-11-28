from django.conf import settings
from django.db import models
from django.utils import timezone


class ChatRoom(models.Model):
    """WhatsApp-style chat room: either the global Team Group Chat or a Private 1-on-1 DM."""

    class RoomType(models.TextChoices):
        GROUP = "GROUP", "Team Group"
        DIRECT = "DIRECT", "Private Direct"

    room_type = models.CharField(
        max_length=12,
        choices=RoomType.choices,
        default=RoomType.DIRECT,
        db_index=True,
    )
    name = models.CharField(max_length=120, blank=True, default="")
    slug = models.SlugField(max_length=64, unique=True, null=True, blank=True)
    direct_key = models.CharField(max_length=64, unique=True, null=True, blank=True, db_index=True)
    last_message_at = models.DateTimeField(default=timezone.now, db_index=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-last_message_at", "-id"]

    def __str__(self) -> str:
        return f"[{self.room_type}] {self.name or self.direct_key or self.pk}"


class ChatMembership(models.Model):
    """Membership, per-chat unread read-cursor, and per-chat mute setting."""

    room = models.ForeignKey(
        ChatRoom,
        on_delete=models.CASCADE,
        related_name="memberships",
    )
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="chat_memberships",
    )
    is_muted = models.BooleanField(default=False)
    last_read_message_id = models.BigIntegerField(default=0)
    joined_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ("room", "user")
        indexes = [
            models.Index(fields=["user", "room"]),
        ]

    def __str__(self) -> str:
        return f"Room#{self.room_id} <-> User#{self.user_id} (muted={self.is_muted})"


class ChatMessage(models.Model):
    """
    Single chat message supporting text, optional photo attachment, @mentions,
    reply quote, and embedded Project or Field Update reference card.
    """

    room = models.ForeignKey(
        ChatRoom,
        on_delete=models.CASCADE,
        related_name="messages",
    )
    sender = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="sent_chat_messages",
    )
    body = models.TextField(blank=True, default="")
    image = models.ImageField(upload_to="chat/%Y/%m/", null=True, blank=True)
    referenced_project = models.ForeignKey(
        "projects.Project",
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="chat_mentions",
    )
    referenced_update = models.ForeignKey(
        "projects.ProjectUpdate",
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="chat_mentions",
    )
    reply_to = models.ForeignKey(
        "self",
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name="replies",
    )
    mentioned_users = models.ManyToManyField(
        settings.AUTH_USER_MODEL,
        blank=True,
        related_name="chat_mentions_received",
    )
    created_at = models.DateTimeField(auto_now_add=True, db_index=True)

    class Meta:
        ordering = ["id"]
        indexes = [
            models.Index(fields=["room", "id"]),
        ]

    def __str__(self) -> str:
        return f"Msg#{self.pk} in Room#{self.room_id} by {self.sender_id}"
