"""Reset stale PROCESSING (and optionally FAILED) CAD conversion jobs to PENDING."""
from __future__ import annotations

from datetime import timedelta

from django.conf import settings
from django.core.management.base import BaseCommand
from django.utils import timezone

from apps.documents.converter.queue import enqueue_conversion
from apps.documents.models import DocumentVersion


class Command(BaseCommand):
    help = "Reset stale PROCESSING CAD conversion jobs (and optionally FAILED) to PENDING and requeue."

    def add_arguments(self, parser):
        parser.add_argument(
            "--failed",
            action="store_true",
            help="Also reset FAILED conversions to PENDING and requeue.",
        )

    def handle(self, *args, **options):
        timeout_sec = int(getattr(settings, "CAD_CONVERSION_TIMEOUT_SEC", 600))
        cutoff = timezone.now() - timedelta(seconds=timeout_sec)

        stale_qs = DocumentVersion.objects.filter(
            conversion_status=DocumentVersion.ConversionStatus.PROCESSING,
            conversion_started_at__lt=cutoff,
        )
        ids = list(stale_qs.values_list("pk", flat=True))
        if ids:
            stale_qs.update(conversion_status=DocumentVersion.ConversionStatus.PENDING)

        if options["failed"]:
            failed_qs = DocumentVersion.objects.filter(
                conversion_status=DocumentVersion.ConversionStatus.FAILED
            )
            failed_ids = list(failed_qs.values_list("pk", flat=True))
            if failed_ids:
                failed_qs.update(conversion_status=DocumentVersion.ConversionStatus.PENDING)
                ids.extend(failed_ids)

        for vid in ids:
            enqueue_conversion(vid)

        self.stdout.write(self.style.SUCCESS(f"Requeued {len(ids)} CAD conversion job(s)."))
