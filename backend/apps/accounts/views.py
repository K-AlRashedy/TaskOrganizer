from django.conf import settings
from django.utils import timezone
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework import generics, permissions, status, viewsets
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.views import TokenObtainPairView

from .models import User
from .permissions import IsAdminOrEngineer, IsAdminRole
from .serializers import (
    CustomTokenObtainPairSerializer,
    MeUpdateSerializer,
    UserSerializer,
)


class HealthCheckView(APIView):
    """Unauthenticated health endpoint for LAN / Tailscale Funnel endpoint probing."""

    permission_classes = [permissions.AllowAny]
    authentication_classes = []

    @extend_schema(responses=OpenApiTypes.OBJECT)
    def get(self, request):
        return Response(
            {
                "status": "ok",
                "server_time": timezone.now().isoformat(),
                "version": getattr(settings, "APP_VERSION", "1.0.0"),
            },
            status=status.HTTP_200_OK,
        )


class SetupQRPayloadView(APIView):
    """
    Returns Dual-URL onboarding payload for 2-second QR scanning on team phones.
    Restricted to ADMIN and ENGINEER roles.
    """

    permission_classes = [IsAdminOrEngineer]

    @extend_schema(responses=OpenApiTypes.OBJECT)
    def get(self, request):
        lan_url = getattr(settings, "LAN_SERVER_URL", "").strip()
        if not lan_url:
            lan_url = request.build_absolute_uri("/").rstrip("/")
        remote_url = getattr(settings, "REMOTE_SERVER_URL", "").strip()
        return Response(
            {
                "lan_url": lan_url,
                "remote_url": remote_url,
                "factory_name": getattr(settings, "FACTORY_NAME", "Industrial Projects & Maintenance"),
            },
            status=status.HTTP_200_OK,
        )


class LoginView(TokenObtainPairView):
    serializer_class = CustomTokenObtainPairSerializer


class MeView(generics.RetrieveUpdateAPIView):
    serializer_class = MeUpdateSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_object(self):
        return self.request.user


class UserViewSet(viewsets.ModelViewSet):
    queryset = User.objects.filter(is_active=True).order_by("role", "first_name", "username")
    serializer_class = UserSerializer
    filterset_fields = ["role", "is_active_field_member", "preferred_language"]
    search_fields = ["username", "first_name", "last_name", "job_title", "phone"]
    ordering_fields = ["username", "first_name", "role"]

    def get_permissions(self):
        if self.action in {"list", "retrieve"}:
            return [permissions.IsAuthenticated()]
        return [IsAdminRole()]
