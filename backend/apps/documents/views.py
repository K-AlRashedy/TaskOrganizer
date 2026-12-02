"""DRF REST API views for Design Documents, Versions, QA Review, and Spatial Annotations."""
from __future__ import annotations

import mimetypes

from django.core import signing
from django.db.models import Count, Q
from django.http import FileResponse, Http404
from django.shortcuts import get_object_or_404
from django.urls import reverse
from django.utils import timezone
from rest_framework import parsers, permissions, status
from rest_framework.authentication import SessionAuthentication
from rest_framework.exceptions import PermissionDenied, ValidationError
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.authentication import JWTAuthentication

from apps.accounts.permissions import IsAdminOrEngineer
from apps.notifications.service import set_current_actor
from apps.projects.views import _visible_projects_for_user

from .converter.queue import enqueue_conversion
from .models import DocumentAnnotation, DocumentVersion, ProjectDocument
from .permissions import (
    can_delete_document,
    can_review_document,
    can_upload_document,
)
from .serializers import (
    DocumentAnnotationReplySerializer,
    DocumentAnnotationSerializer,
    DocumentVersionSerializer,
    ProjectDocumentDetailSerializer,
    ProjectDocumentListSerializer,
)
from .services import (
    ConflictError,
    create_annotation,
    create_annotation_reply,
    create_document_with_v1,
    create_version,
    review_version,
    update_annotation,
)


class _DocumentsBaseAPIView(APIView):
    authentication_classes = [JWTAuthentication, SessionAuthentication]
    permission_classes = [permissions.IsAuthenticated]
    serializer_class = ProjectDocumentDetailSerializer

    def initial(self, request, *args, **kwargs):
        super().initial(request, *args, **kwargs)
        set_current_actor(request.user)

    def _get_visible_project(self, request, project_id: int):
        return get_object_or_404(_visible_projects_for_user(request.user), pk=project_id)

    def _get_visible_document(self, request, doc_id: int) -> ProjectDocument:
        visible_projects = _visible_projects_for_user(request.user).values("id")
        return get_object_or_404(
            ProjectDocument.objects.select_related("project", "created_by").prefetch_related(
                "versions__uploaded_by",
                "versions__reviewed_by",
            ),
            pk=doc_id,
            project_id__in=visible_projects,
        )

    def _get_visible_version(self, request, version_id: int) -> DocumentVersion:
        visible_projects = _visible_projects_for_user(request.user).values("id")
        return get_object_or_404(
            DocumentVersion.objects.select_related(
                "document",
                "document__project",
                "uploaded_by",
                "reviewed_by",
            ),
            pk=version_id,
            document__project_id__in=visible_projects,
        )

    def _get_visible_annotation(self, request, ann_id: int) -> DocumentAnnotation:
        visible_projects = _visible_projects_for_user(request.user).values("id")
        return get_object_or_404(
            DocumentAnnotation.objects.select_related(
                "version",
                "version__document",
                "version__document__project",
                "created_by",
                "resolved_by",
            ),
            pk=ann_id,
            version__document__project_id__in=visible_projects,
        )


class ProjectDocumentsListCreateView(_DocumentsBaseAPIView):
    parser_classes = [parsers.MultiPartParser, parsers.FormParser, parsers.JSONParser]

    def get(self, request, project_id: int):
        project = self._get_visible_project(request, project_id)
        docs = (
            ProjectDocument.objects.filter(project=project)
            .select_related("created_by")
            .prefetch_related("versions__uploaded_by", "versions__reviewed_by")
            .annotate(
                _open_cr_count=Count(
                    "versions__annotations",
                    filter=Q(
                        versions__annotations__kind=DocumentAnnotation.Kind.CHANGE_REQUEST,
                        versions__annotations__status=DocumentAnnotation.Status.OPEN,
                    ),
                    distinct=True,
                )
            )
            .order_by("doc_code", "id")
        )
        serializer = ProjectDocumentListSerializer(docs, many=True, context={"request": request})
        return Response(
            {
                "count": len(serializer.data),
                "results": serializer.data,
            }
        )

    def post(self, request, project_id: int):
        if not can_upload_document(request.user):
            raise PermissionDenied("Only Engineer, Manager, or Admin can upload design documents.")
        project = self._get_visible_project(request, project_id)
        uploaded_file = request.FILES.get("file")
        doc, version = create_document_with_v1(
            project=project,
            user=request.user,
            title=request.data.get("title", ""),
            uploaded_file=uploaded_file,
            doc_code=request.data.get("doc_code", ""),
            description=request.data.get("description", ""),
            doc_type=request.data.get("doc_type", ""),
            change_summary=request.data.get("change_summary", ""),
            main_file_name=request.data.get("main_file_name", ""),
        )
        doc_fresh = self._get_visible_document(request, doc.pk)
        return Response(
            ProjectDocumentDetailSerializer(doc_fresh, context={"request": request}).data,
            status=status.HTTP_201_CREATED,
        )


class DocumentDetailView(_DocumentsBaseAPIView):
    def get(self, request, pk: int):
        doc = self._get_visible_document(request, pk)
        return Response(ProjectDocumentDetailSerializer(doc, context={"request": request}).data)

    def patch(self, request, pk: int):
        if not can_upload_document(request.user):
            raise PermissionDenied("Not allowed to edit document metadata.")
        doc = self._get_visible_document(request, pk)
        changed = []
        for field in ("title", "description", "doc_code", "doc_type"):
            if field in request.data:
                val = str(request.data[field]).strip()
                if field == "title" and not val:
                    continue
                if field == "doc_type" and val not in dict(ProjectDocument.DocType.choices):
                    continue
                setattr(doc, field, val)
                changed.append(field)
        if changed:
            changed.append("updated_at")
            doc.save(update_fields=changed)
        return Response(ProjectDocumentDetailSerializer(doc, context={"request": request}).data)

    def delete(self, request, pk: int):
        if not can_delete_document(request.user):
            raise PermissionDenied("Only Admin can delete documents.")
        doc = self._get_visible_document(request, pk)
        if doc.versions.filter(qa_status=DocumentVersion.QAStatus.APPROVED).exists():
            raise ConflictError("Cannot delete a document that has an APPROVED version.")
        doc.delete()
        return Response(status=status.HTTP_204_NO_CONTENT)


class DocumentVersionCreateView(_DocumentsBaseAPIView):
    parser_classes = [parsers.MultiPartParser, parsers.FormParser]

    def post(self, request, pk: int):
        if not can_upload_document(request.user):
            raise PermissionDenied("Only Engineer, Manager, or Admin can upload new versions.")
        doc = self._get_visible_document(request, pk)
        version = create_version(
            document=doc,
            uploaded_file=request.FILES.get("file"),
            user=request.user,
            change_summary=request.data.get("change_summary", ""),
            main_file_name=request.data.get("main_file_name", ""),
        )
        return Response(
            DocumentVersionSerializer(version, context={"request": request}).data,
            status=status.HTTP_201_CREATED,
        )


class DocumentVersionDetailView(_DocumentsBaseAPIView):
    def get(self, request, pk: int):
        version = self._get_visible_version(request, pk)
        return Response(DocumentVersionSerializer(version, context={"request": request}).data)

    def delete(self, request, pk: int):
        if not can_delete_document(request.user):
            raise PermissionDenied("Only Admin can delete document versions.")
        version = self._get_visible_version(request, pk)
        if version.qa_status == DocumentVersion.QAStatus.APPROVED:
            raise ConflictError("Cannot delete an APPROVED document version.")
        doc = version.document
        version.delete()
        latest = doc.versions.order_by("-version_number").first()
        doc.latest_version_number = latest.version_number if latest else 0
        if latest:
            status_map = {
                DocumentVersion.QAStatus.APPROVED: ProjectDocument.CurrentStatus.APPROVED,
                DocumentVersion.QAStatus.REJECTED: ProjectDocument.CurrentStatus.CHANGES_REQUESTED,
            }
            doc.current_status = status_map.get(
                latest.qa_status, ProjectDocument.CurrentStatus.PENDING_REVIEW
            )
        doc.save(update_fields=["latest_version_number", "current_status", "updated_at"])
        return Response(status=status.HTTP_204_NO_CONTENT)


class DocumentVersionDownloadView(_DocumentsBaseAPIView):
    def get(self, request, pk: int):
        version = self._get_visible_version(request, pk)
        if not version.original_file:
            raise Http404("Original file not found.")
        fh = version.original_file.open("rb")
        ctype, _ = mimetypes.guess_type(version.original_filename)
        return FileResponse(
            fh,
            as_attachment=True,
            filename=version.original_filename,
            content_type=ctype or "application/octet-stream",
        )


class DocumentVersionViewableView(_DocumentsBaseAPIView):
    def get(self, request, pk: int):
        version = self._get_visible_version(request, pk)
        if not version.viewable_file:
            raise Http404("Viewable preview file not ready.")
        fmt_ctypes = {
            DocumentVersion.ViewableFormat.GLB: "model/gltf-binary",
            DocumentVersion.ViewableFormat.CAD2D_JSON: "application/json",
            DocumentVersion.ViewableFormat.PDF: "application/pdf",
            DocumentVersion.ViewableFormat.STL: "model/stl",
            DocumentVersion.ViewableFormat.STEP: "application/octet-stream",
        }
        ctype = fmt_ctypes.get(version.viewable_format)
        if not ctype:
            ctype, _ = mimetypes.guess_type(version.viewable_file.name)
        fh = version.viewable_file.open("rb")
        return FileResponse(
            fh,
            as_attachment=False,
            content_type=ctype or "application/octet-stream",
        )


class DocumentVersionReviewView(_DocumentsBaseAPIView):
    def post(self, request, pk: int):
        if not can_review_document(request.user):
            raise PermissionDenied("Only Department Manager or Admin can review versions.")
        version = self._get_visible_version(request, pk)
        updated = review_version(
            version=version,
            user=request.user,
            decision=request.data.get("decision", ""),
            note=request.data.get("note", ""),
        )
        return Response(DocumentVersionSerializer(updated, context={"request": request}).data)


class DocumentVersionRetryConversionView(_DocumentsBaseAPIView):
    def post(self, request, pk: int):
        if not can_upload_document(request.user):
            raise PermissionDenied("Not allowed to retry conversion.")
        version = self._get_visible_version(request, pk)
        if version.conversion_status == DocumentVersion.ConversionStatus.PROCESSING:
            raise ConflictError("Conversion is already running.")
        version.conversion_status = DocumentVersion.ConversionStatus.PENDING
        version.conversion_log = ""
        version.save(update_fields=["conversion_status", "conversion_log"])
        enqueue_conversion(version.pk)
        return Response(DocumentVersionSerializer(version, context={"request": request}).data)


class DocumentVersionAnnotationsView(_DocumentsBaseAPIView):
    def get(self, request, pk: int):
        version = self._get_visible_version(request, pk)
        # Own annotations + OPEN/RESOLVED Change Requests carried forward from earlier versions
        own = list(
            DocumentAnnotation.objects.filter(version=version)
            .select_related("version", "created_by", "resolved_by", "resolved_in_version")
            .prefetch_related("replies__author")
            .order_by("pin_number", "id")
        )
        carried = list(
            DocumentAnnotation.objects.filter(
                version__document=version.document,
                version__version_number__lt=version.version_number,
                kind=DocumentAnnotation.Kind.CHANGE_REQUEST,
                status__in=[
                    DocumentAnnotation.Status.OPEN,
                    DocumentAnnotation.Status.RESOLVED,
                ],
            )
            .select_related("version", "created_by", "resolved_by", "resolved_in_version")
            .prefetch_related("replies__author")
            .order_by("version__version_number", "pin_number", "id")
        )
        all_items = own + carried
        serializer = DocumentAnnotationSerializer(
            all_items,
            many=True,
            context={"request": request, "target_version_id": version.pk},
        )
        return Response({"count": len(all_items), "results": serializer.data})

    def post(self, request, pk: int):
        version = self._get_visible_version(request, pk)
        ann = create_annotation(
            version=version,
            user=request.user,
            kind=request.data.get("kind", DocumentAnnotation.Kind.COMMENT),
            body=request.data.get("body", ""),
            anchor_type=request.data.get("anchor_type", DocumentAnnotation.AnchorType.GENERAL),
            anchor_data=request.data.get("anchor_data") or {},
        )
        return Response(
            DocumentAnnotationSerializer(
                ann,
                context={"request": request, "target_version_id": version.pk},
            ).data,
            status=status.HTTP_201_CREATED,
        )


class DocumentAnnotationDetailView(_DocumentsBaseAPIView):
    def patch(self, request, pk: int):
        ann = self._get_visible_annotation(request, pk)
        updated = update_annotation(
            annotation=ann,
            user=request.user,
            status_value=request.data.get("status"),
            resolution_note=request.data.get("resolution_note"),
            resolved_in_version_id=request.data.get("resolved_in_version_id"),
            body=request.data.get("body"),
        )
        return Response(
            DocumentAnnotationSerializer(
                updated,
                context={"request": request, "target_version_id": updated.version_id},
            ).data
        )


class DocumentAnnotationReplyCreateView(_DocumentsBaseAPIView):
    def post(self, request, pk: int):
        ann = self._get_visible_annotation(request, pk)
        reply = create_annotation_reply(
            annotation=ann,
            user=request.user,
            body=request.data.get("body", ""),
        )
        return Response(
            DocumentAnnotationReplySerializer(reply, context={"request": request}).data,
            status=status.HTTP_201_CREATED,
        )


class DocumentViewerTicketView(_DocumentsBaseAPIView):
    """Issues a short-lived signed ticket so mobile/tablet WebViews can open the interactive CAD Studio."""

    def post(self, request, pk: int):
        doc = self._get_visible_document(request, pk)
        ticket = signing.dumps(
            {"uid": request.user.pk, "did": doc.pk},
            salt="cad-viewer-ticket-v1",
        )
        viewer_path = reverse(
            "web-document-viewer",
            kwargs={"project_id": doc.project_id, "doc_id": doc.pk},
        )
        return Response({"ticket": ticket, "viewer_path": viewer_path})


class CadWorkerPendingListView(_DocumentsBaseAPIView):
    permission_classes = [IsAdminOrEngineer]

    def get(self, request):
        include_failed = str(request.query_params.get("include_failed", "")).lower() in {
            "1",
            "true",
            "yes",
        }
        statuses = [DocumentVersion.ConversionStatus.PENDING]
        if include_failed:
            statuses.append(DocumentVersion.ConversionStatus.FAILED)
        qs = (
            DocumentVersion.objects.filter(conversion_status__in=statuses)
            .select_related("document")
            .order_by("created_at")[:10]
        )
        items = [
            {
                "id": v.pk,
                "document_id": v.document_id,
                "doc_code": v.document.doc_code,
                "version_number": v.version_number,
                "original_filename": v.original_filename,
                "original_ext": v.original_ext,
                "main_file_name": v.main_file_name,
                "download_url": reverse("api-document-version-download", kwargs={"pk": v.pk}),
            }
            for v in qs
        ]
        return Response({"count": len(items), "results": items})


class CadWorkerUploadViewableView(_DocumentsBaseAPIView):
    permission_classes = [IsAdminOrEngineer]
    parser_classes = [parsers.MultiPartParser, parsers.FormParser]

    def post(self, request, pk: int):
        version = get_object_or_404(DocumentVersion, pk=pk)
        target_status = str(
            request.data.get("conversion_status", DocumentVersion.ConversionStatus.READY)
        ).upper()
        if target_status not in {
            DocumentVersion.ConversionStatus.READY,
            DocumentVersion.ConversionStatus.FAILED,
        }:
            raise ValidationError({"conversion_status": "Must be READY or FAILED."})

        log_text = str(request.data.get("conversion_log", ""))[-8000:]
        now = timezone.now()

        if target_status == DocumentVersion.ConversionStatus.READY:
            fmt = str(request.data.get("viewable_format", "")).upper()
            if fmt not in dict(DocumentVersion.ViewableFormat.choices) or fmt == "NONE":
                raise ValidationError({"viewable_format": "Valid viewable_format is required."})
            vf = request.FILES.get("viewable_file")
            if not vf:
                raise ValidationError({"viewable_file": "viewable_file is required when READY."})
            version.viewable_file.save(vf.name, vf, save=False)
            version.viewable_format = fmt

        version.conversion_status = target_status
        version.conversion_log = log_text
        version.conversion_finished_at = now
        version.save(
            update_fields=[
                "viewable_file",
                "viewable_format",
                "conversion_status",
                "conversion_log",
                "conversion_finished_at",
            ]
        )
        return Response(DocumentVersionSerializer(version, context={"request": request}).data)
