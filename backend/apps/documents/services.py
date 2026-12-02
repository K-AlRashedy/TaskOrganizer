"""Business logic, QA state machine, notifications, and upload validation for Design Documents."""
from __future__ import annotations

import logging
import os
import re
import zipfile
from pathlib import Path

from django.conf import settings
from django.core.files.base import ContentFile
from django.db import transaction
from django.db.models import Max
from django.utils import timezone
from rest_framework.exceptions import APIException, PermissionDenied, ValidationError

from apps.notifications.models import SystemNotification
from apps.notifications.service import emit_notification
from apps.notifications.telegram import _get_telegram_creds, send_telegram_async
from apps.projects.models import Project

from .converter.queue import (
    CONVERTIBLE_EXTENSIONS,
    DIRECT_VIEWABLE_FORMATS,
    enqueue_conversion,
)
from .models import (
    DocumentAnnotation,
    DocumentAnnotationReply,
    DocumentVersion,
    ProjectDocument,
)
from .permissions import (
    can_create_change_request,
    can_resolve_change_request,
    can_review_document,
    can_verify_or_reopen_change_request,
)

logger = logging.getLogger(__name__)

ALLOWED_EXTENSIONS = set(DIRECT_VIEWABLE_FORMATS.keys()) | CONVERTIBLE_EXTENSIONS


class ConflictError(APIException):
    status_code = 409
    default_detail = "Operation conflicts with current document QA state."
    default_code = "conflict"


def _inspect_zip_entry(uploaded_file, requested_main: str = "") -> tuple[str | None, str]:
    """Inspect an uploaded ZIP without extracting to disk; return (entry_name, entry_ext)."""
    pos = uploaded_file.tell() if hasattr(uploaded_file, "tell") else 0
    try:
        if hasattr(uploaded_file, "seek"):
            uploaded_file.seek(0)
        with zipfile.ZipFile(uploaded_file, "r") as zf:
            infos = [m for m in zf.infolist() if not m.is_dir()]
            if not infos:
                return None, ""
            if requested_main:
                req = requested_main.strip().lower()
                for m in infos:
                    if os.path.basename(m.filename).lower() == req or m.filename.lower().endswith(req):
                        return m.filename, Path(m.filename).suffix.lower().lstrip(".")

            drws = [m for m in infos if m.filename.lower().endswith(".slddrw")]
            if len(drws) == 1:
                return drws[0].filename, "slddrw"

            asms = [m for m in infos if m.filename.lower().endswith(".sldasm")]
            if asms:
                zip_stem = Path(getattr(uploaded_file, "name", "")).stem.lower()
                for m in asms:
                    if Path(m.filename).stem.lower() == zip_stem:
                        return m.filename, "sldasm"
                best = max(asms, key=lambda m: m.file_size)
                return best.filename, "sldasm"

            prts = [m for m in infos if m.filename.lower().endswith(".sldprt")]
            if prts:
                best = max(prts, key=lambda m: m.file_size)
                return best.filename, "sldprt"

            dwgs = [m for m in infos if m.filename.lower().endswith((".dwg", ".dxf"))]
            if dwgs:
                return dwgs[0].filename, Path(dwgs[0].filename).suffix.lower().lstrip(".")
            return None, ""
    except zipfile.BadZipFile:
        raise ValidationError({"file": "Uploaded ZIP archive is invalid or corrupted."})
    finally:
        if hasattr(uploaded_file, "seek"):
            uploaded_file.seek(pos)


def detect_doc_type(ext: str, zip_entry_ext: str = "") -> str:
    effective = (zip_entry_ext or ext or "").lower().lstrip(".")
    if effective in {"sldprt", "sldasm"}:
        return ProjectDocument.DocType.SOLIDWORKS_3D
    if effective == "slddrw":
        return ProjectDocument.DocType.SOLIDWORKS_DRAWING
    if effective in {"dwg", "dxf"}:
        return ProjectDocument.DocType.AUTOCAD_2D
    if effective in {"step", "stp", "glb", "gltf", "stl"}:
        return ProjectDocument.DocType.MODEL_3D_NEUTRAL
    if effective == "pdf":
        return ProjectDocument.DocType.PDF_SPEC
    if effective in {"png", "jpg", "jpeg", "webp"}:
        return ProjectDocument.DocType.IMAGE
    return ProjectDocument.DocType.OTHER


def validate_uploaded_file(uploaded_file) -> tuple[str, int]:
    if not uploaded_file:
        raise ValidationError({"file": "A CAD or document file is required."})
    max_mb = int(getattr(settings, "DOCUMENT_MAX_UPLOAD_MB", 1024))
    size_bytes = int(getattr(uploaded_file, "size", 0) or 0)
    if size_bytes <= 0:
        raise ValidationError({"file": "Uploaded file is empty."})
    if size_bytes > max_mb * 1024 * 1024:
        raise ValidationError({"file": f"File exceeds maximum allowed size of {max_mb} MB."})

    ext = Path(uploaded_file.name or "").suffix.lower().lstrip(".")
    if ext not in ALLOWED_EXTENSIONS:
        raise ValidationError(
            {
                "file": (
                    f"Unsupported file extension '.{ext}'. Allowed: "
                    + ", ".join(sorted(ALLOWED_EXTENSIONS))
                )
            }
        )
    return ext, size_bytes


def _generate_doc_code(project: Project) -> str:
    prefix = f"{project.code}-D"
    existing = list(
        ProjectDocument.objects.filter(project=project, doc_code__startswith=prefix)
        .values_list("doc_code", flat=True)
    )
    max_idx = 0
    pattern = re.compile(rf"^{re.escape(prefix)}(\d+)$")
    for code in existing:
        m = pattern.match(code)
        if m:
            max_idx = max(max_idx, int(m.group(1)))
    next_idx = max_idx + 1
    while ProjectDocument.objects.filter(project=project, doc_code=f"{prefix}{next_idx:02d}").exists():
        next_idx += 1
    return f"{prefix}{next_idx:02d}"


def _notify_telegram(lines: list[str]) -> None:
    token, group_id = _get_telegram_creds()
    if token and group_id:
        send_telegram_async(group_id, "\n".join(lines))


def create_document_with_v1(
    *,
    project: Project,
    user,
    title: str,
    uploaded_file,
    doc_code: str = "",
    description: str = "",
    doc_type: str = "",
    change_summary: str = "",
    main_file_name: str = "",
) -> tuple[ProjectDocument, DocumentVersion]:
    title_clean = (title or "").strip()
    if not title_clean:
        raise ValidationError({"title": "Document title is required."})

    ext, _ = validate_uploaded_file(uploaded_file)
    zip_entry_ext = ""
    if ext == "zip":
        _, zip_entry_ext = _inspect_zip_entry(uploaded_file, main_file_name)

    resolved_type = (doc_type or "").strip() or detect_doc_type(ext, zip_entry_ext)
    if resolved_type not in dict(ProjectDocument.DocType.choices):
        resolved_type = detect_doc_type(ext, zip_entry_ext)

    with transaction.atomic():
        code_clean = (doc_code or "").strip() or _generate_doc_code(project)
        if ProjectDocument.objects.filter(project=project, doc_code=code_clean).exists():
            raise ValidationError({"doc_code": f"Document code '{code_clean}' already exists in this project."})

        doc = ProjectDocument.objects.create(
            project=project,
            doc_code=code_clean,
            title=title_clean[:200],
            description=(description or "").strip(),
            doc_type=resolved_type,
            current_status=ProjectDocument.CurrentStatus.PENDING_REVIEW,
            latest_version_number=0,
            created_by=user,
        )
        version = create_version(
            document=doc,
            uploaded_file=uploaded_file,
            user=user,
            change_summary=change_summary or "Initial release",
            main_file_name=main_file_name,
        )
    return doc, version


def create_version(
    *,
    document: ProjectDocument,
    uploaded_file,
    user,
    change_summary: str = "",
    main_file_name: str = "",
) -> DocumentVersion:
    ext, size_bytes = validate_uploaded_file(uploaded_file)
    zip_entry_name = ""
    if ext == "zip":
        entry_name, _ = _inspect_zip_entry(uploaded_file, main_file_name)
        zip_entry_name = entry_name or ""

    orig_filename = os.path.basename(uploaded_file.name or f"file.{ext}")[:255]

    with transaction.atomic():
        doc = ProjectDocument.objects.select_for_update().get(pk=document.pk)
        next_num = (doc.latest_version_number or 0) + 1
        now = timezone.now()

        version = DocumentVersion(
            document=doc,
            version_number=next_num,
            original_filename=orig_filename,
            original_ext=ext,
            file_size_bytes=size_bytes,
            main_file_name=(main_file_name or zip_entry_name)[:255],
            change_summary=(change_summary or "").strip(),
            qa_status=DocumentVersion.QAStatus.PENDING_REVIEW,
            uploaded_by=user,
        )
        version.original_file = uploaded_file

        if ext in DIRECT_VIEWABLE_FORMATS:
            fmt = DIRECT_VIEWABLE_FORMATS[ext]
            version.viewable_format = fmt
            version.conversion_status = DocumentVersion.ConversionStatus.READY
            version.conversion_started_at = now
            version.conversion_finished_at = now
            version.conversion_log = f"Direct viewable format ({fmt}); ready immediately."
            version.save()
            # Copy original bytes into viewable_file so viewable endpoint serves cleanly
            with version.original_file.open("rb") as rf:
                data = rf.read()
            view_name = orig_filename
            if ext == "gltf" and not view_name.lower().endswith(".gltf"):
                view_name = f"{Path(orig_filename).stem}.gltf"
            version.viewable_file.save(view_name, ContentFile(data), save=True)
        elif ext == "zip" and not zip_entry_name:
            version.viewable_format = DocumentVersion.ViewableFormat.NONE
            version.conversion_status = DocumentVersion.ConversionStatus.NOT_SUPPORTED
            version.conversion_started_at = now
            version.conversion_finished_at = now
            version.conversion_log = (
                "No supported CAD entry file (.slddrw, .sldasm, .sldprt, .dwg, .dxf) found inside ZIP."
            )
            version.save()
        else:
            version.viewable_format = DocumentVersion.ViewableFormat.NONE
            version.conversion_status = DocumentVersion.ConversionStatus.PENDING
            version.save()
            transaction.on_commit(lambda vid=version.pk: enqueue_conversion(vid))

        doc.latest_version_number = next_num
        doc.current_status = ProjectDocument.CurrentStatus.PENDING_REVIEW
        doc.save(update_fields=["latest_version_number", "current_status", "updated_at"])

        project = doc.project
        link_url = f"/projects/{project.pk}/documents/{doc.pk}/?v={version.version_number}"

        def _send_notifs():
            emit_notification(
                event_type=SystemNotification.EventType.DOC_VERSION_UPLOADED,
                title_ar=f"إصدار تصميم جديد {doc.doc_code} ({version.label})",
                title_en=f"New design version {doc.doc_code} ({version.label})",
                body_ar=f"{doc.title} — تم رفعه بواسطة {user.display_name}",
                body_en=f"{doc.title} — uploaded by {user.display_name}",
                actor=user,
                project_id=project.pk,
                project_code=project.code,
                link_url=link_url,
            )
            _notify_telegram(
                [
                    f"📐 DESIGN VERSION UPLOADED / إصدار تصميم جديد",
                    f"Project: [{project.code}] {project.title}",
                    f"Document: [{doc.doc_code}] {doc.title} — {version.label}",
                    f"File: {version.original_filename}",
                    f"By: {user.display_name}",
                ]
            )

        transaction.on_commit(_send_notifs)
        return version


def review_version(
    *,
    version: DocumentVersion,
    user,
    decision: str,
    note: str = "",
) -> DocumentVersion:
    if not can_review_document(user):
        raise PermissionDenied("Only Department Manager or Admin can approve or reject versions.")

    decision_norm = (decision or "").strip().upper()
    if decision_norm not in {"APPROVE", "REJECT"}:
        raise ValidationError({"decision": "Decision must be 'APPROVE' or 'REJECT'."})
    note_clean = (note or "").strip()

    with transaction.atomic():
        doc = ProjectDocument.objects.select_for_update().get(pk=version.document_id)
        ver = DocumentVersion.objects.select_for_update().get(pk=version.pk)

        if ver.version_number != doc.latest_version_number:
            raise ConflictError("Only the latest document version can be reviewed.")
        if ver.qa_status != DocumentVersion.QAStatus.PENDING_REVIEW:
            raise ConflictError(f"Version {ver.label} has already been reviewed ({ver.qa_status}).")

        now = timezone.now()
        if decision_norm == "APPROVE":
            open_crs = list(
                DocumentAnnotation.objects.filter(
                    version__document=doc,
                    kind=DocumentAnnotation.Kind.CHANGE_REQUEST,
                    status=DocumentAnnotation.Status.OPEN,
                )
                .select_related("version")
                .order_by("version__version_number", "pin_number")
            )
            if open_crs:
                pins = ", ".join(f"{cr.version.label} #{cr.pin_number}" for cr in open_crs)
                raise ConflictError(
                    f"Cannot approve while change requests remain OPEN: {pins}."
                )

            # Promote resolved change requests across the document to VERIFIED
            DocumentAnnotation.objects.filter(
                version__document=doc,
                kind=DocumentAnnotation.Kind.CHANGE_REQUEST,
                status=DocumentAnnotation.Status.RESOLVED,
            ).update(status=DocumentAnnotation.Status.VERIFIED)

            # Mark earlier APPROVED versions as SUPERSEDED
            DocumentVersion.objects.filter(
                document=doc,
                qa_status=DocumentVersion.QAStatus.APPROVED,
            ).exclude(pk=ver.pk).update(qa_status=DocumentVersion.QAStatus.SUPERSEDED)

            ver.qa_status = DocumentVersion.QAStatus.APPROVED
            doc.current_status = ProjectDocument.CurrentStatus.APPROVED
        else:
            has_open_cr = DocumentAnnotation.objects.filter(
                version=ver,
                kind=DocumentAnnotation.Kind.CHANGE_REQUEST,
                status=DocumentAnnotation.Status.OPEN,
            ).exists()
            if not note_clean and not has_open_cr:
                raise ValidationError(
                    {"note": "Provide a rejection note or add at least one Change Request pin."}
                )
            ver.qa_status = DocumentVersion.QAStatus.REJECTED
            doc.current_status = ProjectDocument.CurrentStatus.CHANGES_REQUESTED

        ver.reviewed_by = user
        ver.reviewed_at = now
        ver.review_note = note_clean
        ver.save(update_fields=["qa_status", "reviewed_by", "reviewed_at", "review_note"])
        doc.save(update_fields=["current_status", "updated_at"])

        project = doc.project
        link_url = f"/projects/{project.pk}/documents/{doc.pk}/?v={ver.version_number}"

        def _send_review_notifs():
            if decision_norm == "APPROVE":
                ev = SystemNotification.EventType.DOC_APPROVED
                title_ar = f"تم اعتماد التصميم {doc.doc_code} ({ver.label})"
                title_en = f"Design approved: {doc.doc_code} ({ver.label})"
                tg_head = "✅ DESIGN APPROVED / اعتماد تصميم"
            else:
                ev = SystemNotification.EventType.DOC_CHANGES_REQUESTED
                title_ar = f"مطلوب تعديل التصميم {doc.doc_code} ({ver.label})"
                title_en = f"Changes requested: {doc.doc_code} ({ver.label})"
                tg_head = "🔄 CHANGES REQUESTED / مطلوب تعديل تصميم"

            body_ar = f"{doc.title} — {user.display_name}" + (f": {note_clean}" if note_clean else "")
            body_en = f"{doc.title} — {user.display_name}" + (f": {note_clean}" if note_clean else "")

            emit_notification(
                event_type=ev,
                title_ar=title_ar,
                title_en=title_en,
                body_ar=body_ar,
                body_en=body_en,
                actor=user,
                project_id=project.pk,
                project_code=project.code,
                link_url=link_url,
            )
            if ver.uploaded_by and ver.uploaded_by_id != user.pk:
                emit_notification(
                    event_type=ev,
                    title_ar=title_ar,
                    title_en=title_en,
                    body_ar=body_ar,
                    body_en=body_en,
                    actor=user,
                    recipient=ver.uploaded_by,
                    project_id=project.pk,
                    project_code=project.code,
                    link_url=link_url,
                )
            _notify_telegram(
                [
                    tg_head,
                    f"Project: [{project.code}] {project.title}",
                    f"Document: [{doc.doc_code}] {doc.title} — {ver.label}",
                    f"Reviewed by: {user.display_name}",
                    *( [f"Note: {note_clean}"] if note_clean else [] ),
                ]
            )

        transaction.on_commit(_send_review_notifs)
        return ver


def create_annotation(
    *,
    version: DocumentVersion,
    user,
    kind: str,
    body: str,
    anchor_type: str = DocumentAnnotation.AnchorType.GENERAL,
    anchor_data: dict | None = None,
) -> DocumentAnnotation:
    kind_norm = (kind or DocumentAnnotation.Kind.COMMENT).strip().upper()
    if kind_norm not in dict(DocumentAnnotation.Kind.choices):
        raise ValidationError({"kind": "Invalid annotation kind."})

    body_clean = (body or "").strip()
    if not body_clean:
        raise ValidationError({"body": "Annotation text cannot be empty."})

    if kind_norm == DocumentAnnotation.Kind.CHANGE_REQUEST:
        if not can_create_change_request(user):
            raise PermissionDenied("Technicians cannot create Change Requests.")
        if version.is_locked:
            raise ConflictError("Approved or superseded versions are locked against Change Requests.")

    anchor_norm = (anchor_type or DocumentAnnotation.AnchorType.GENERAL).strip().upper()
    if anchor_norm not in dict(DocumentAnnotation.AnchorType.choices):
        anchor_norm = DocumentAnnotation.AnchorType.GENERAL

    with transaction.atomic():
        ver = DocumentVersion.objects.select_for_update().get(pk=version.pk)
        max_pin = (
            DocumentAnnotation.objects.filter(version=ver).aggregate(m=Max("pin_number"))["m"] or 0
        )
        ann = DocumentAnnotation.objects.create(
            version=ver,
            pin_number=max_pin + 1,
            kind=kind_norm,
            status=DocumentAnnotation.Status.OPEN,
            body=body_clean,
            anchor_type=anchor_norm,
            anchor_data=anchor_data or {},
            created_by=user,
        )

        if kind_norm == DocumentAnnotation.Kind.CHANGE_REQUEST:
            doc = ver.document
            project = doc.project
            link_url = f"/projects/{project.pk}/documents/{doc.pk}/?v={ver.version_number}&pin={ann.pin_number}"
            transaction.on_commit(
                lambda: emit_notification(
                    event_type=SystemNotification.EventType.DOC_ANNOTATION,
                    title_ar=f"طلب تعديل #{ann.pin_number} على {doc.doc_code} ({ver.label})",
                    title_en=f"Change request #{ann.pin_number} on {doc.doc_code} ({ver.label})",
                    body_ar=body_clean[:300],
                    body_en=body_clean[:300],
                    actor=user,
                    project_id=project.pk,
                    project_code=project.code,
                    link_url=link_url,
                )
            )
        return ann


def update_annotation(
    *,
    annotation: DocumentAnnotation,
    user,
    status_value: str | None = None,
    resolution_note: str | None = None,
    resolved_in_version_id: int | None = None,
    body: str | None = None,
) -> DocumentAnnotation:
    update_fields: list[str] = []

    if body is not None:
        if not (user.is_admin_role or annotation.created_by_id == user.pk):
            raise PermissionDenied("Only the author or Admin can edit annotation text.")
        body_clean = body.strip()
        if not body_clean:
            raise ValidationError({"body": "Annotation text cannot be empty."})
        annotation.body = body_clean
        update_fields.append("body")

    if status_value is not None:
        target = status_value.strip().upper()
        if target not in dict(DocumentAnnotation.Status.choices):
            raise ValidationError({"status": "Invalid status."})
        if target == DocumentAnnotation.Status.RESOLVED:
            if not can_resolve_change_request(user):
                raise PermissionDenied("Not allowed to resolve change requests.")
            annotation.status = DocumentAnnotation.Status.RESOLVED
            annotation.resolved_by = user
            annotation.resolved_at = timezone.now()
            update_fields.extend(["status", "resolved_by", "resolved_at"])
            if resolution_note is not None:
                annotation.resolution_note = resolution_note.strip()
                update_fields.append("resolution_note")
            if resolved_in_version_id:
                rel_ver = DocumentVersion.objects.filter(
                    pk=resolved_in_version_id,
                    document=annotation.version.document,
                ).first()
                if rel_ver is None:
                    raise ValidationError({"resolved_in_version_id": "Version does not belong to this document."})
                annotation.resolved_in_version = rel_ver
                update_fields.append("resolved_in_version")
        elif target in {DocumentAnnotation.Status.VERIFIED, DocumentAnnotation.Status.OPEN}:
            if not can_verify_or_reopen_change_request(user):
                raise PermissionDenied("Only Manager or Admin can verify or reopen change requests.")
            annotation.status = target
            update_fields.append("status")
            if target == DocumentAnnotation.Status.OPEN:
                annotation.resolved_by = None
                annotation.resolved_at = None
                update_fields.extend(["resolved_by", "resolved_at"])

    elif resolution_note is not None:
        if not can_resolve_change_request(user):
            raise PermissionDenied("Not allowed to update resolution note.")
        annotation.resolution_note = resolution_note.strip()
        update_fields.append("resolution_note")

    if update_fields:
        annotation.save(update_fields=list(dict.fromkeys(update_fields)))
    return annotation


def create_annotation_reply(*, annotation: DocumentAnnotation, user, body: str) -> DocumentAnnotationReply:
    body_clean = (body or "").strip()
    if not body_clean:
        raise ValidationError({"body": "Reply text cannot be empty."})
    return DocumentAnnotationReply.objects.create(
        annotation=annotation,
        author=user,
        body=body_clean,
    )
