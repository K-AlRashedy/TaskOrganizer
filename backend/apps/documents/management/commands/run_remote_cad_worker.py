"""Remote CAD conversion worker: polls a live TaskOrganizer server, converts CAD locally (SolidWorks/AutoCAD), and uploads viewable output."""
from __future__ import annotations

import shutil
import tempfile
import time
import traceback
from pathlib import Path

import requests
from django.core.management.base import BaseCommand

from apps.documents.converter.queue import convert_local_file


class Command(BaseCommand):
    help = "Poll a remote TaskOrganizer server for PENDING CAD jobs, convert locally, and upload viewable output."

    def add_arguments(self, parser):
        parser.add_argument("--server", required=True, help="Base server URL, e.g. http://10.3.16.11:8000")
        parser.add_argument("--username", required=True, help="Admin or Engineer username")
        parser.add_argument("--password", required=True, help="Password")
        parser.add_argument("--interval", type=float, default=5.0, help="Polling interval in seconds")
        parser.add_argument("--include-failed", action="store_true", help="Also retry FAILED jobs on server")
        parser.add_argument("--once", action="store_true", help="Process current queue once and exit")

    def _login(self, session: requests.Session, base: str, username: str, password: str) -> str:
        r = session.post(
            f"{base}/api/v1/auth/login/",
            json={"username": username, "password": password},
            timeout=20,
        )
        r.raise_for_status()
        token = r.json()["access"]
        session.headers["Authorization"] = f"Bearer {token}"
        return token

    def handle(self, *args, **options):
        base = options["server"].rstrip("/")
        interval = max(1.0, float(options["interval"]))
        session = requests.Session()
        self._login(session, base, options["username"], options["password"])
        self.stdout.write(self.style.SUCCESS(f"Connected remote CAD worker to {base}"))

        while True:
            try:
                params = {"include_failed": "1"} if options["include_failed"] else {}
                res = session.get(f"{base}/api/v1/cad-worker/pending/", params=params, timeout=20)
                if res.status_code == 401:
                    self._login(session, base, options["username"], options["password"])
                    res = session.get(f"{base}/api/v1/cad-worker/pending/", params=params, timeout=20)
                res.raise_for_status()
                items = res.json().get("results", [])

                for item in items:
                    vid = item["id"]
                    fname = item["original_filename"]
                    self.stdout.write(f"Converting remote DocumentVersion #{vid} ({fname})...")
                    tmp_dir = Path(tempfile.mkdtemp(prefix=f"remote_cad_{vid}_"))
                    try:
                        dl_url = base + item["download_url"]
                        src_path = tmp_dir / fname
                        with session.get(dl_url, stream=True, timeout=120) as dl:
                            dl.raise_for_status()
                            with open(src_path, "wb") as wf:
                                shutil.copyfileobj(dl.raw, wf)

                        out_path, fmt, log_text = convert_local_file(
                            src_path,
                            tmp_dir / "out",
                            main_file_name=item.get("main_file_name", ""),
                        )
                        with open(out_path, "rb") as vf:
                            up = session.post(
                                f"{base}/api/v1/document-versions/{vid}/upload-viewable/",
                                data={
                                    "conversion_status": "READY",
                                    "viewable_format": fmt,
                                    "conversion_log": log_text,
                                },
                                files={"viewable_file": (out_path.name, vf)},
                                timeout=120,
                            )
                            up.raise_for_status()
                        self.stdout.write(self.style.SUCCESS(f"Uploaded {fmt} preview for v#{vid}"))
                    except Exception as exc:
                        err_log = f"{exc}\n\n{traceback.format_exc()}"[-8000:]
                        self.stderr.write(f"Conversion failed for v#{vid}: {exc}")
                        try:
                            session.post(
                                f"{base}/api/v1/document-versions/{vid}/upload-viewable/",
                                data={
                                    "conversion_status": "FAILED",
                                    "conversion_log": err_log,
                                },
                                timeout=20,
                            )
                        except Exception:
                            pass
                    finally:
                        shutil.rmtree(tmp_dir, ignore_errors=True)
            except Exception as exc:
                self.stderr.write(f"Worker poll error: {exc}")

            if options["once"]:
                break
            time.sleep(interval)
