"""Web UI view for the built-in 3D/2D CAD Document & QA Review Studio."""
from __future__ import annotations

from django.contrib.auth import login
from django.contrib.auth.views import redirect_to_login
from django.core import signing
from django.middleware.csrf import get_token
from django.shortcuts import get_object_or_404, render
from django.urls import reverse
from django.views.decorators.clickjacking import xframe_options_sameorigin

from apps.accounts.models import User
from apps.documents.models import ProjectDocument
from apps.documents.permissions import (
    can_create_change_request,
    can_delete_document,
    can_resolve_change_request,
    can_review_document,
    can_upload_document,
    can_verify_or_reopen_change_request,
)
from apps.documents.serializers import ProjectDocumentDetailSerializer
from apps.projects.views import _visible_projects_for_user

from .i18n import UI_STRINGS, get_ui_lang


@xframe_options_sameorigin
def document_viewer_view(request, project_id: int, doc_id: int):
    ticket = (request.GET.get("ticket") or "").strip()
    if ticket:
        try:
            payload = signing.loads(ticket, salt="cad-viewer-ticket-v1", max_age=300)
            if int(payload.get("did", 0)) == int(doc_id):
                ticket_user = User.objects.filter(pk=payload.get("uid"), is_active=True).first()
                if ticket_user is not None:
                    login(
                        request,
                        ticket_user,
                        backend="django.contrib.auth.backends.ModelBackend",
                    )
        except Exception:
            pass

    if not request.user.is_authenticated:
        return redirect_to_login(request.get_full_path())

    project = get_object_or_404(_visible_projects_for_user(request.user), pk=project_id)
    doc = get_object_or_404(
        ProjectDocument.objects.select_related("project", "created_by").prefetch_related(
            "versions__uploaded_by",
            "versions__reviewed_by",
        ),
        pk=doc_id,
        project=project,
    )
    versions = list(doc.versions.all().order_by("-version_number"))
    if not versions:
        selected_version = None
    else:
        req_v = request.GET.get("v")
        selected_version = None
        if req_v and req_v.isdigit():
            vnum = int(req_v)
            selected_version = next((v for v in versions if v.version_number == vnum), None)
        if selected_version is None:
            selected_version = versions[0]

    lang = get_ui_lang(request)
    strings = UI_STRINGS[lang]
    doc_payload = ProjectDocumentDetailSerializer(doc, context={"request": request}).data

    viewer_config = {
        "projectId": project.pk,
        "projectCode": project.code,
        "projectTitle": project.title,
        "documentId": doc.pk,
        "doc": doc_payload,
        "selectedVersionNumber": selected_version.version_number if selected_version else None,
        "initialPin": int(request.GET["pin"]) if request.GET.get("pin", "").isdigit() else None,
        "embedMode": request.GET.get("embed") == "1",
        "csrfToken": get_token(request),
        "lang": lang,
        "isRtl": lang == "ar",
        "currentUserId": request.user.pk,
        "isAdmin": bool(request.user.is_admin_role),
        "permissions": {
            "canUpload": can_upload_document(request.user),
            "canReview": can_review_document(request.user),
            "canChangeRequest": can_create_change_request(request.user),
            "canResolve": can_resolve_change_request(request.user),
            "canVerifyOrReopen": can_verify_or_reopen_change_request(request.user),
            "canDelete": can_delete_document(request.user),
        },
        "urls": {
            "backToProject": reverse("web-project-detail", kwargs={"project_id": project.pk}) + "?tab=documents",
            "docDetail": reverse("api-document-detail", kwargs={"pk": doc.pk}),
            "uploadVersion": reverse("api-document-versions-create", kwargs={"pk": doc.pk}),
            "versionDetailTpl": "/api/v1/document-versions/__VID__/",
            "versionReviewTpl": "/api/v1/document-versions/__VID__/review/",
            "versionRetryTpl": "/api/v1/document-versions/__VID__/retry-conversion/",
            "versionAnnotationsTpl": "/api/v1/document-versions/__VID__/annotations/",
            "annotationDetailTpl": "/api/v1/annotations/__AID__/",
            "annotationRepliesTpl": "/api/v1/annotations/__AID__/replies/",
            "occtWasm": "/static/vendor/occt/occt-import-js.wasm",
            "occtJs": "/static/vendor/occt/occt-import-js.js",
            "pdfJs": "/static/vendor/pdfjs/pdf.min.mjs",
            "pdfWorker": "/static/vendor/pdfjs/pdf.worker.min.mjs",
        },
        "strings": {k: strings[k] for k in strings if k.startswith(("doc_", "qa_", "viewer_", "btn_"))},
    }

    return render(
        request,
        "webapp/document_viewer.html",
        {
            "active_nav": "projects",
            "project": project,
            "doc": doc,
            "versions": versions,
            "selected_version": selected_version,
            "viewer_config": viewer_config,
        },
    )
