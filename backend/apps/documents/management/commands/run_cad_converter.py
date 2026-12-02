"""External CAD conversion worker loop for interactive Windows user sessions."""
from __future__ import annotations

import time

from django.core.management.base import BaseCommand
from django.db import close_old_connections

from apps.documents.converter.queue import process_version_conversion
from apps.documents.models import DocumentVersion


class Command(BaseCommand):
    help = "Poll PENDING DocumentVersion CAD conversion jobs and process them synchronously."

    def add_arguments(self, parser):
        parser.add_argument("--interval", type=float, default=5.0, help="Polling interval in seconds")
        parser.add_argument("--once", action="store_true", help="Process current pending jobs once and exit")

    def handle(self, *args, **options):
        interval = max(1.0, float(options["interval"]))
        self.stdout.write(self.style.SUCCESS("CAD converter worker started."))

        while True:
            close_old_connections()
            pending_ids = list(
                DocumentVersion.objects.filter(
                    conversion_status=DocumentVersion.ConversionStatus.PENDING
                )
                .order_by("created_at")
                .values_list("pk", flat=True)[:10]
            )
            for vid in pending_ids:
                self.stdout.write(f"Processing DocumentVersion #{vid}...")
                process_version_conversion(vid)

            if options["once"]:
                break
            time.sleep(interval)
