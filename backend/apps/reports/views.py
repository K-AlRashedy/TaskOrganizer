import datetime

from django.conf import settings
from django.http import HttpResponse
from django.utils import timezone
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework import status
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.accounts.permissions import IsAdminEngineerOrManager
from apps.notifications.telegram import send_telegram_message_sync

from .pdf_generator import generate_daily_summary_pdf
from .services import build_daily_summary


def _parse_report_params(request) -> tuple[datetime.date, str]:
    raw_date = request.query_params.get("date") or request.data.get("date")
    if raw_date:
        try:
            target_date = datetime.date.fromisoformat(str(raw_date))
        except ValueError as exc:
            raise ValidationError({"date": "Use YYYY-MM-DD format."}) from exc
    else:
        target_date = timezone.localdate()

    raw_lang = (
        request.query_params.get("lang")
        or request.data.get("lang")
        or getattr(request.user, "preferred_language", "ar")
        or "ar"
    )
    lang = "en" if str(raw_lang).lower().startswith("en") else "ar"
    return target_date, lang


class DailySummaryView(APIView):
    """
    GET /api/v1/reports/daily-summary/?date=YYYY-MM-DD&lang=ar|en
    Returns structured JSON + formatted WhatsApp/Telegram message.
    """

    permission_classes = [IsAdminEngineerOrManager]

    @extend_schema(responses=OpenApiTypes.OBJECT)
    def get(self, request):
        target_date, lang = _parse_report_params(request)
        summary = build_daily_summary(target_date=target_date, lang=lang)
        return Response(summary, status=status.HTTP_200_OK)


class DailySummaryPDFView(APIView):
    """
    GET /api/v1/reports/daily-summary/pdf/?date=YYYY-MM-DD&lang=ar|en
    Downloads formatted bilingual / RTL PDF report.
    """

    permission_classes = [IsAdminEngineerOrManager]

    @extend_schema(responses=OpenApiTypes.BINARY)
    def get(self, request):
        target_date, lang = _parse_report_params(request)
        summary = build_daily_summary(target_date=target_date, lang=lang)
        pdf_bytes = generate_daily_summary_pdf(summary)
        filename = f"daily-summary-{target_date.isoformat()}-{lang}.pdf"
        response = HttpResponse(pdf_bytes, content_type="application/pdf")
        response["Content-Disposition"] = f'attachment; filename="{filename}"'
        return response


class DailySummarySendTelegramView(APIView):
    """
    POST /api/v1/reports/daily-summary/send-telegram/
    Pushes formatted daily report directly to the configured Telegram group.
    """

    permission_classes = [IsAdminEngineerOrManager]

    @extend_schema(request=OpenApiTypes.OBJECT, responses=OpenApiTypes.OBJECT)
    def post(self, request):
        target_date, lang = _parse_report_params(request)
        summary = build_daily_summary(target_date=target_date, lang=lang)
        group_chat_id = getattr(settings, "TELEGRAM_GROUP_CHAT_ID", "").strip()
        sent, detail = send_telegram_message_sync(
            chat_id=group_chat_id,
            text=summary["formatted_text"],
        )
        return Response(
            {
                "sent": sent,
                "detail": detail,
                "date": summary["date"],
                "lang": summary["lang"],
                "formatted_text": summary["formatted_text"],
            },
            status=status.HTTP_200_OK,
        )
