from django.shortcuts import get_object_or_404
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework import parsers, permissions, status
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.accounts.models import User
from apps.projects.models import Project, ProjectUpdate

from .models import ChatMembership, ChatMessage, ChatRoom
from .services import (
    create_chat_message,
    get_or_create_direct_room,
    get_reference_options_payload,
    list_rooms_payload,
    mark_room_read,
    serialize_message,
    serialize_room_for_user,
    user_can_access_room,
)


class ChatRoomsListView(APIView):
    """GET /api/v1/chat/rooms/ — Team Group + Private DM rooms, unread counts, mute prefs & colleagues."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(responses=OpenApiTypes.OBJECT)
    def get(self, request):
        return Response(list_rooms_payload(request.user, request=request), status=status.HTTP_200_OK)


class ChatDirectStartView(APIView):
    """POST /api/v1/chat/direct/ — {user_id: int} opens or creates a private 1-on-1 DM room."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(request=OpenApiTypes.OBJECT, responses=OpenApiTypes.OBJECT)
    def post(self, request):
        raw_uid = request.data.get("user_id")
        try:
            uid = int(raw_uid)
        except (ValueError, TypeError):
            return Response({"detail": "Valid user_id is required."}, status=status.HTTP_400_BAD_REQUEST)
        if uid == request.user.pk:
            return Response({"detail": "Cannot start a private chat with yourself."}, status=status.HTTP_400_BAD_REQUEST)
        target = get_object_or_404(User, pk=uid, is_active=True)
        room = get_or_create_direct_room(request.user, target)
        return Response(serialize_room_for_user(room, request.user, request=request), status=status.HTTP_200_OK)


class ChatRoomMessagesView(APIView):
    """
    GET /api/v1/chat/rooms/<room_id>/messages/?after_id=0&limit=60
    POST /api/v1/chat/rooms/<room_id>/messages/ (JSON or multipart with optional image)
    """

    permission_classes = [permissions.IsAuthenticated]
    parser_classes = [parsers.JSONParser, parsers.MultiPartParser, parsers.FormParser]

    def _get_room(self, request, room_id: int) -> ChatRoom | None:
        room = get_object_or_404(ChatRoom, pk=room_id)
        if not user_can_access_room(request.user, room):
            return None
        return room

    @extend_schema(responses=OpenApiTypes.OBJECT)
    def get(self, request, room_id: int):
        room = self._get_room(request, room_id)
        if room is None:
            return Response({"detail": "Forbidden"}, status=status.HTTP_403_FORBIDDEN)

        try:
            after_id = int(request.query_params.get("after_id", 0) or 0)
        except (ValueError, TypeError):
            after_id = 0
        try:
            limit = max(1, min(int(request.query_params.get("limit", 60) or 60), 120))
        except (ValueError, TypeError):
            limit = 60

        qs = (
            room.messages.select_related(
                "sender",
                "referenced_project",
                "referenced_update",
                "referenced_update__project",
                "referenced_update__author",
                "reply_to",
                "reply_to__sender",
            )
            .prefetch_related("mentioned_users")
        )
        if after_id > 0:
            msgs = list(qs.filter(id__gt=after_id).order_by("id")[:limit])
        else:
            # Fetch latest N in descending order, then reverse for chronological display
            msgs = list(qs.order_by("-id")[:limit])
            msgs.reverse()

        mark_room_read(room, request.user)
        return Response(
            {
                "room": serialize_room_for_user(room, request.user, request=request),
                "messages": [serialize_message(m, request=request) for m in msgs],
            },
            status=status.HTTP_200_OK,
        )

    @extend_schema(request=OpenApiTypes.OBJECT, responses=OpenApiTypes.OBJECT)
    def post(self, request, room_id: int):
        room = self._get_room(request, room_id)
        if room is None:
            return Response({"detail": "Forbidden"}, status=status.HTTP_403_FORBIDDEN)

        body = (request.data.get("body") or "").strip()
        image = request.FILES.get("image")

        ref_project = None
        raw_pid = request.data.get("referenced_project")
        if raw_pid not in (None, ""):
            try:
                ref_project = Project.objects.filter(pk=int(raw_pid)).first()
            except (ValueError, TypeError):
                ref_project = None

        ref_update = None
        raw_uid = request.data.get("referenced_update")
        if raw_uid not in (None, ""):
            try:
                ref_update = (
                    ProjectUpdate.objects.select_related("project", "author")
                    .filter(pk=int(raw_uid))
                    .first()
                )
            except (ValueError, TypeError):
                ref_update = None

        reply_to = None
        raw_rid = request.data.get("reply_to")
        if raw_rid not in (None, ""):
            try:
                reply_to = ChatMessage.objects.filter(pk=int(raw_rid), room=room).first()
            except (ValueError, TypeError):
                reply_to = None

        if not body and image is None and ref_project is None and ref_update is None:
            return Response(
                {"detail": "Provide message text, image, or referenced update/project."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        msg = create_chat_message(
            room=room,
            sender=request.user,
            body=body,
            image=image,
            referenced_project=ref_project,
            referenced_update=ref_update,
            reply_to=reply_to,
        )
        msg = (
            ChatMessage.objects.select_related(
                "sender",
                "referenced_project",
                "referenced_update",
                "referenced_update__project",
                "referenced_update__author",
                "reply_to",
                "reply_to__sender",
            )
            .prefetch_related("mentioned_users")
            .get(pk=msg.pk)
        )
        return Response(serialize_message(msg, request=request), status=status.HTTP_201_CREATED)


class ChatRoomMarkReadView(APIView):
    """POST /api/v1/chat/rooms/<room_id>/read/"""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(responses=OpenApiTypes.OBJECT)
    def post(self, request, room_id: int):
        room = get_object_or_404(ChatRoom, pk=room_id)
        if not user_can_access_room(request.user, room):
            return Response({"detail": "Forbidden"}, status=status.HTTP_403_FORBIDDEN)
        last_id = mark_room_read(room, request.user)
        return Response({"room_id": room.pk, "last_read_message_id": last_id}, status=status.HTTP_200_OK)


class ChatRoomMuteView(APIView):
    """POST /api/v1/chat/rooms/<room_id>/mute/ — {is_muted: bool} toggles mute for this chat."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(request=OpenApiTypes.OBJECT, responses=OpenApiTypes.OBJECT)
    def post(self, request, room_id: int):
        room = get_object_or_404(ChatRoom, pk=room_id)
        if not user_can_access_room(request.user, room):
            return Response({"detail": "Forbidden"}, status=status.HTTP_403_FORBIDDEN)
        membership, _ = ChatMembership.objects.get_or_create(room=room, user=request.user)
        raw = request.data.get("is_muted")
        if raw is None:
            membership.is_muted = not membership.is_muted
        else:
            membership.is_muted = raw if isinstance(raw, bool) else str(raw).strip().lower() in {"1", "true", "yes", "on"}
        membership.save(update_fields=["is_muted"])
        return Response(
            {"room_id": room.pk, "is_muted": membership.is_muted},
            status=status.HTTP_200_OK,
        )


class ChatReferenceOptionsView(APIView):
    """GET /api/v1/chat/reference-options/ — active projects, recent field updates, and team members."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(responses=OpenApiTypes.OBJECT)
    def get(self, request):
        return Response(get_reference_options_payload(request.user), status=status.HTTP_200_OK)
