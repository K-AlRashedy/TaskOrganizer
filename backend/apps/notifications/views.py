from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework import permissions, status
from rest_framework.response import Response
from rest_framework.views import APIView

from .service import get_notifications_payload, mark_notifications_read


class NotificationListPollView(APIView):
    """
    GET /api/v1/notifications/?since_id=0&limit=25
    Returns global system notifications and per-user unread badge count for
    every logged-in mobile/tablet device.
    """

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(responses=OpenApiTypes.OBJECT)
    def get(self, request):
        try:
            since_id = int(request.query_params.get("since_id", 0) or 0)
        except (ValueError, TypeError):
            since_id = 0
        try:
            limit = int(request.query_params.get("limit", 25) or 25)
        except (ValueError, TypeError):
            limit = 25

        payload = get_notifications_payload(
            request.user,
            since_id=max(0, since_id),
            limit=limit,
        )
        return Response(payload, status=status.HTTP_200_OK)


class NotificationMarkReadView(APIView):
    """POST /api/v1/notifications/mark-read/ — marks notifications read for the current user."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(responses=OpenApiTypes.OBJECT)
    def post(self, request):
        raw_id = request.data.get("last_read_id")
        up_to_id = None
        if raw_id not in (None, ""):
            try:
                up_to_id = int(raw_id)
            except (ValueError, TypeError):
                up_to_id = None
        payload = mark_notifications_read(request.user, up_to_id=up_to_id)
        return Response(payload, status=status.HTTP_200_OK)
