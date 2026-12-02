"""Management command to smoke-test standalone CAD conversion on a file."""
from __future__ import annotations

import tempfile
from pathlib import Path

from django.core.management.base import BaseCommand, CommandError

from apps.documents.converter.queue import convert_local_file


class Command(BaseCommand):
    help = "Run the CAD converter standalone on a file (no database writes)."

    def add_arguments(self, parser):
        parser.add_argument("input_path", type=str, help="Path to CAD file (.dwg, .dxf, .sldprt, .sldasm, .slddrw, .zip, etc.)")
        parser.add_argument("--out", type=str, default="", help="Output directory (defaults to a temp folder)")
        parser.add_argument("--main", type=str, default="", help="Optional entry filename inside a Pack-and-Go ZIP")

    def handle(self, *args, **options):
        src = Path(options["input_path"])
        if not src.exists():
            raise CommandError(f"File not found: {src}")

        out_dir = Path(options["out"]) if options["out"] else Path(tempfile.mkdtemp(prefix="cad_smoke_"))
        out_path, fmt, log_text = convert_local_file(src, out_dir, main_file_name=options["main"])
        self.stdout.write(self.style.SUCCESS(f"Format: {fmt}"))
        self.stdout.write(self.style.SUCCESS(f"Output: {out_path} ({out_path.stat().st_size} bytes)"))
        self.stdout.write("--- LOG ---")
        self.stdout.write(log_text)
