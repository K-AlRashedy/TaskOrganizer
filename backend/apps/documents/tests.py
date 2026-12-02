import json
import tempfile
from pathlib import Path
from unittest.mock import patch

import ezdxf
from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import Client, override_settings
from rest_framework import status
from rest_framework.test import APITestCase

from apps.accounts.models import User
from apps.documents.converter.dxf_json import dxf_to_json
from apps.documents.models import DocumentAnnotation, DocumentVersion, ProjectDocument
from apps.projects.models import Project

_TEMP_MEDIA = tempfile.mkdtemp(prefix="taskorg_doc_tests_")


@override_settings(CAD_CONVERTER_ENABLED=False, MEDIA_ROOT=_TEMP_MEDIA)
class DesignDocumentsTestSuite(APITestCase):
    def setUp(self):
        self.admin = User.objects.create_user(
            username="doc_admin",
            password="Password123!",
            role=User.Role.ADMIN,
            first_name="Admin",
        )
        self.manager = User.objects.create_user(
            username="doc_mgr",
            password="Password123!",
            role=User.Role.MANAGER,
            first_name="Tarek",
        )
        self.engineer = User.objects.create_user(
            username="doc_eng",
            password="Password123!",
            role=User.Role.ENGINEER,
            first_name="Karim",
        )
        self.tech_assigned = User.objects.create_user(
            username="doc_tech1",
            password="Password123!",
            role=User.Role.TECHNICIAN,
            first_name="Ahmed",
        )
        self.tech_unassigned = User.objects.create_user(
            username="doc_tech2",
            password="Password123!",
            role=User.Role.TECHNICIAN,
            first_name="Youssef",
        )

        self.project = Project.objects.create(
            title="Conveyor Drive Assembly",
            location="Line 1",
            lead_engineer=self.engineer,
            created_by=self.engineer,
        )
        self.project.assigned_members.add(self.tech_assigned)

        self.hidden_project = Project.objects.create(
            title="Private Boiler Retrofit",
            location="Utility",
            status=Project.Status.COMPLETED,
            lead_engineer=self.engineer,
            created_by=self.engineer,
        )
        self.hidden_project.assigned_members.clear()

    def _pdf_upload(self, name="drawing.pdf", content=b"%PDF-1.4\n%test\n"):
        return SimpleUploadedFile(name, content, content_type="application/pdf")

    def _glb_upload(self, name="housing.glb", content=b"glTF\x02\x00\x00\x00test"):
        return SimpleUploadedFile(name, content, content_type="model/gltf-binary")

    def _dwg_upload(self, name="layout.dwg", content=b"AC1032_DUMMY_DWG"):
        return SimpleUploadedFile(name, content, content_type="application/acad")

    def test_create_document_version_numbering_and_exact_download(self):
        self.client.force_authenticate(user=self.engineer)
        raw_bytes = b"glTF\x02\x00\x00\x00EXACT_ORIGINAL_BYTES_V1"
        resp = self.client.post(
            f"/api/v1/projects/{self.project.id}/documents/",
            {
                "title": "Main Drive Housing",
                "file": self._glb_upload("Main_Drive_Housing.glb", raw_bytes),
                "change_summary": "Initial 3D release",
            },
            format="multipart",
        )
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        doc_id = resp.data["id"]
        self.assertEqual(resp.data["latest_version_number"], 1)
        v1 = resp.data["latest_version"]
        self.assertEqual(v1["conversion_status"], DocumentVersion.ConversionStatus.READY)
        self.assertEqual(v1["viewable_format"], DocumentVersion.ViewableFormat.GLB)
        self.assertEqual(v1["qa_status"], DocumentVersion.QAStatus.PENDING_REVIEW)

        # Download returns exact original bytes and filename
        dl = self.client.get(v1["download_url"])
        self.assertEqual(dl.status_code, status.HTTP_200_OK)
        self.assertEqual(b"".join(dl.streaming_content), raw_bytes)
        self.assertIn("Main_Drive_Housing.glb", dl["Content-Disposition"])

        # Upload v2 and v3
        r2 = self.client.post(
            f"/api/v1/documents/{doc_id}/versions/",
            {"file": self._pdf_upload("Main_Drive_v2.pdf"), "change_summary": "Rev 2"},
            format="multipart",
        )
        self.assertEqual(r2.status_code, status.HTTP_201_CREATED)
        self.assertEqual(r2.data["version_number"], 2)
        self.assertEqual(r2.data["viewable_format"], DocumentVersion.ViewableFormat.PDF)

        r3 = self.client.post(
            f"/api/v1/documents/{doc_id}/versions/",
            {"file": self._pdf_upload("Main_Drive_v3.pdf"), "change_summary": "Rev 3"},
            format="multipart",
        )
        self.assertEqual(r3.status_code, status.HTTP_201_CREATED)
        self.assertEqual(r3.data["version_number"], 3)

    @patch("apps.documents.services.enqueue_conversion")
    def test_dwg_upload_enqueues_conversion(self, mock_enqueue):
        self.client.force_authenticate(user=self.engineer)
        with self.captureOnCommitCallbacks(execute=True):
            resp = self.client.post(
                f"/api/v1/projects/{self.project.id}/documents/",
                {"title": "Floor Plan", "file": self._dwg_upload("floor_plan.dwg")},
                format="multipart",
            )
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED)
        v1 = resp.data["latest_version"]
        self.assertEqual(v1["conversion_status"], DocumentVersion.ConversionStatus.PENDING)
        mock_enqueue.assert_called_once_with(v1["id"])

    def test_qa_review_rbac_and_change_request_blocking(self):
        self.client.force_authenticate(user=self.engineer)
        doc_resp = self.client.post(
            f"/api/v1/projects/{self.project.id}/documents/",
            {"title": "Flange Plate", "file": self._pdf_upload("flange.pdf")},
            format="multipart",
        )
        doc_id = doc_resp.data["id"]
        v1_id = doc_resp.data["latest_version"]["id"]

        # Engineer & Technician CANNOT approve or reject
        for non_reviewer in (self.engineer, self.tech_assigned):
            self.client.force_authenticate(user=non_reviewer)
            r = self.client.post(
                f"/api/v1/document-versions/{v1_id}/review/",
                {"decision": "APPROVE", "note": "Trying to self-approve"},
                format="json",
            )
            self.assertEqual(r.status_code, status.HTTP_403_FORBIDDEN)

        # Technician CANNOT upload or create CHANGE_REQUEST, CAN add COMMENT
        self.client.force_authenticate(user=self.tech_assigned)
        up_tech = self.client.post(
            f"/api/v1/projects/{self.project.id}/documents/",
            {"title": "Tech Upload", "file": self._pdf_upload()},
            format="multipart",
        )
        self.assertEqual(up_tech.status_code, status.HTTP_403_FORBIDDEN)

        cr_tech = self.client.post(
            f"/api/v1/document-versions/{v1_id}/annotations/",
            {"kind": "CHANGE_REQUEST", "body": "Change bore"},
            format="json",
        )
        self.assertEqual(cr_tech.status_code, status.HTTP_403_FORBIDDEN)

        cmt_tech = self.client.post(
            f"/api/v1/document-versions/{v1_id}/annotations/",
            {"kind": "COMMENT", "body": "Looks clear on shop floor"},
            format="json",
        )
        self.assertEqual(cmt_tech.status_code, status.HTTP_201_CREATED)

        # Manager adds a Change Request pin
        self.client.force_authenticate(user=self.manager)
        cr_resp = self.client.post(
            f"/api/v1/document-versions/{v1_id}/annotations/",
            {
                "kind": "CHANGE_REQUEST",
                "body": "Increase fillet radius to 5mm",
                "anchor_type": "PIN_2D",
                "anchor_data": {"page": 1, "space": "page_norm", "x": 0.4, "y": 0.5, "shape": "pin"},
            },
            format="json",
        )
        self.assertEqual(cr_resp.status_code, status.HTTP_201_CREATED)
        cr_id = cr_resp.data["id"]

        # Manager CANNOT approve while OPEN CR exists
        blk = self.client.post(
            f"/api/v1/document-versions/{v1_id}/review/",
            {"decision": "APPROVE", "note": "Ship it"},
            format="json",
        )
        self.assertEqual(blk.status_code, status.HTTP_409_CONFLICT)

        # Manager rejects v1 -> CHANGES_REQUESTED
        rej = self.client.post(
            f"/api/v1/document-versions/{v1_id}/review/",
            {"decision": "REJECT", "note": "Fix fillet radius"},
            format="json",
        )
        self.assertEqual(rej.status_code, status.HTTP_200_OK)
        self.assertEqual(rej.data["qa_status"], DocumentVersion.QAStatus.REJECTED)

        # Rejecting without note AND without open CR fails with 400 on a fresh version
        self.client.force_authenticate(user=self.engineer)
        v2_resp = self.client.post(
            f"/api/v1/documents/{doc_id}/versions/",
            {"file": self._pdf_upload("flange_v2.pdf"), "change_summary": "Updated fillet"},
            format="multipart",
        )
        v2_id = v2_resp.data["id"]

        # Carried-forward CR from v1 appears on v2 annotations GET
        anns_v2 = self.client.get(f"/api/v1/document-versions/{v2_id}/annotations/")
        self.assertEqual(anns_v2.status_code, status.HTTP_200_OK)
        carried_ids = [a["id"] for a in anns_v2.data["results"] if a["carried_from_version"] == 1]
        self.assertIn(cr_id, carried_ids)

        # Engineer marks v1 CR as RESOLVED in v2
        res_cr = self.client.patch(
            f"/api/v1/annotations/{cr_id}/",
            {"status": "RESOLVED", "resolved_in_version_id": v2_id, "resolution_note": "Done in v2"},
            format="json",
        )
        self.assertEqual(res_cr.status_code, status.HTTP_200_OK)
        self.assertEqual(res_cr.data["status"], DocumentAnnotation.Status.RESOLVED)

        # Manager approves v2 -> v2 APPROVED, resolved CR -> VERIFIED
        self.client.force_authenticate(user=self.manager)
        app_v2 = self.client.post(
            f"/api/v1/document-versions/{v2_id}/review/",
            {"decision": "APPROVE", "note": "Verified and approved"},
            format="json",
        )
        self.assertEqual(app_v2.status_code, status.HTTP_200_OK)
        self.assertEqual(app_v2.data["qa_status"], DocumentVersion.QAStatus.APPROVED)

        cr_obj = DocumentAnnotation.objects.get(pk=cr_id)
        self.assertEqual(cr_obj.status, DocumentAnnotation.Status.VERIFIED)

        # Adding CR on locked APPROVED v2 is rejected (409)
        cr_locked = self.client.post(
            f"/api/v1/document-versions/{v2_id}/annotations/",
            {"kind": "CHANGE_REQUEST", "body": "Late change"},
            format="json",
        )
        self.assertEqual(cr_locked.status_code, status.HTTP_409_CONFLICT)

        # Reviewing non-latest or already-reviewed version returns 409
        re_review = self.client.post(
            f"/api/v1/document-versions/{v1_id}/review/",
            {"decision": "APPROVE", "note": "Old"},
            format="json",
        )
        self.assertEqual(re_review.status_code, status.HTTP_409_CONFLICT)

        # Upload v3 and approve via Admin -> v2 becomes SUPERSEDED
        self.client.force_authenticate(user=self.engineer)
        v3_resp = self.client.post(
            f"/api/v1/documents/{doc_id}/versions/",
            {"file": self._pdf_upload("flange_v3.pdf"), "change_summary": "Chamfer"},
            format="multipart",
        )
        v3_id = v3_resp.data["id"]

        self.client.force_authenticate(user=self.admin)
        app_v3 = self.client.post(
            f"/api/v1/document-versions/{v3_id}/review/",
            {"decision": "APPROVE", "note": "Admin approval"},
            format="json",
        )
        self.assertEqual(app_v3.status_code, status.HTTP_200_OK)
        self.assertEqual(
            DocumentVersion.objects.get(pk=v2_id).qa_status,
            DocumentVersion.QAStatus.SUPERSEDED,
        )

    def test_reject_requires_note_or_open_cr(self):
        self.client.force_authenticate(user=self.engineer)
        doc_resp = self.client.post(
            f"/api/v1/projects/{self.project.id}/documents/",
            {"title": "Bracket", "file": self._pdf_upload("bracket.pdf")},
            format="multipart",
        )
        v1_id = doc_resp.data["latest_version"]["id"]
        self.client.force_authenticate(user=self.manager)
        r = self.client.post(
            f"/api/v1/document-versions/{v1_id}/review/",
            {"decision": "REJECT", "note": ""},
            format="json",
        )
        self.assertEqual(r.status_code, status.HTTP_400_BAD_REQUEST)

    def test_project_visibility_enforced_for_technician(self):
        self.client.force_authenticate(user=self.engineer)
        doc_resp = self.client.post(
            f"/api/v1/projects/{self.hidden_project.id}/documents/",
            {"title": "Hidden Doc", "file": self._pdf_upload()},
            format="multipart",
        )
        doc_id = doc_resp.data["id"]

        self.client.force_authenticate(user=self.tech_unassigned)
        r_list = self.client.get(f"/api/v1/projects/{self.hidden_project.id}/documents/")
        self.assertEqual(r_list.status_code, status.HTTP_404_NOT_FOUND)
        r_doc = self.client.get(f"/api/v1/documents/{doc_id}/")
        self.assertEqual(r_doc.status_code, status.HTTP_404_NOT_FOUND)

    def test_web_documents_tab_and_viewer_page_session_auth(self):
        self.client.force_authenticate(user=self.engineer)
        doc_resp = self.client.post(
            f"/api/v1/projects/{self.project.id}/documents/",
            {"title": "Web Viewer Part", "file": self._glb_upload()},
            format="multipart",
        )
        doc_id = doc_resp.data["id"]

        web_client = Client()
        web_client.force_login(self.manager)

        tab_res = web_client.get(f"/projects/{self.project.id}/?tab=documents")
        self.assertEqual(tab_res.status_code, 200)
        self.assertContains(tab_res, "Web Viewer Part")

        viewer_res = web_client.get(f"/projects/{self.project.id}/documents/{doc_id}/")
        self.assertEqual(viewer_res.status_code, 200)
        self.assertContains(viewer_res, "viewer-config")
        self.assertContains(viewer_res, "cadReviewStudio")

    def test_viewer_ticket_and_remote_worker_upload_viewable(self):
        self.client.force_authenticate(user=self.engineer)
        doc_resp = self.client.post(
            f"/api/v1/projects/{self.project.id}/documents/",
            {"title": "Remote CAD Test", "file": self._dwg_upload("pump_base.dwg")},
            format="multipart",
        )
        doc_id = doc_resp.data["id"]
        v1_id = doc_resp.data["latest_version"]["id"]

        # Issue mobile WebView ticket
        t_resp = self.client.post(f"/api/v1/documents/{doc_id}/viewer-ticket/")
        self.assertEqual(t_resp.status_code, status.HTTP_200_OK)
        ticket = t_resp.data["ticket"]
        viewer_path = t_resp.data["viewer_path"]

        # Fresh anonymous Django Client accesses viewer_path with ?ticket=...&embed=1
        anon = Client()
        res = anon.get(f"{viewer_path}?ticket={ticket}&embed=1")
        self.assertEqual(res.status_code, 200)
        self.assertContains(res, '"embedMode": true')

        # Remote CAD worker uploads viewable JSON
        up = self.client.post(
            f"/api/v1/document-versions/{v1_id}/upload-viewable/",
            {
                "conversion_status": "READY",
                "viewable_format": "CAD2D_JSON",
                "conversion_log": "Converted via remote worker",
                "viewable_file": SimpleUploadedFile(
                    "pump_base.json", b'{"version":1,"units":"mm","sheets":[]}', content_type="application/json"
                ),
            },
            format="multipart",
        )
        self.assertEqual(up.status_code, status.HTTP_200_OK)
        self.assertEqual(up.data["conversion_status"], DocumentVersion.ConversionStatus.READY)
        self.assertEqual(up.data["viewable_format"], DocumentVersion.ViewableFormat.CAD2D_JSON)

    def test_dxf_to_json_layers_and_paperspace(self):
        with tempfile.TemporaryDirectory() as td:
            dxf_path = Path(td) / "sample.dxf"
            out_json = Path(td) / "sample.json"

            doc = ezdxf.new("R2018")
            doc.layers.add("WALLS", color=1)    # red
            doc.layers.add("DIMS", color=3)     # green
            msp = doc.modelspace()
            msp.add_line((0, 0), (100, 0), dxfattribs={"layer": "WALLS"})
            msp.add_circle((50, 50), 20, dxfattribs={"layer": "DIMS"})
            msp.add_text("MOTOR MOUNT", height=5).set_placement((10, 10))

            layout = doc.layouts.new("Sheet_A1")
            layout.add_line((0, 0), (200, 100), dxfattribs={"layer": "WALLS"})
            doc.saveas(str(dxf_path))

            res_path, log = dxf_to_json(dxf_path, out_json)
            self.assertTrue(res_path.exists())
            data = json.loads(res_path.read_text(encoding="utf-8"))
            self.assertEqual(data["version"], 1)
            sheet_names = [s["name"] for s in data["sheets"]]
            self.assertIn("Model", sheet_names)
            self.assertIn("Sheet_A1", sheet_names)

            model_sheet = data["sheets"][0]
            layer_names = {l["name"] for l in model_sheet["layers"]}
            self.assertIn("WALLS", layer_names)
            self.assertIn("DIMS", layer_names)
            self.assertGreater(len(model_sheet["entities"]), 2)
            self.assertIn("CAD2D JSON", log)

    def test_solidworks_com_invalid_class_string_falls_back_to_opensw(self):
        from apps.documents.converter.solidworks import export_solidworks

        with tempfile.TemporaryDirectory() as td:
            src_part = Path(td) / "bracket.SLDPRT"
            src_part.write_bytes(b"mock-sldprt")
            out_dir = Path(td) / "out"

            def _fake_opensw(src_path, dest_dir, *, prefix_logs=None):
                dest_dir = Path(dest_dir)
                dest_dir.mkdir(parents=True, exist_ok=True)
                step_file = dest_dir / f"{Path(src_path).stem}.step"
                step_file.write_text("ISO-10303-21;\nEND-ISO-10303-21;\n", encoding="ascii")
                logs = list(prefix_logs or []) + ["OpenSW exported part to STEP."]
                return step_file, "STEP", "\n".join(logs)

            # Case 1: COM raises (-2147221005, 'Invalid class string', None, None)
            with (
                override_settings(SOLIDWORKS_ENABLED=True),
                patch(
                    "apps.documents.converter.solidworks._get_sw_app",
                    side_effect=RuntimeError("(-2147221005, 'Invalid class string', None, None)"),
                ),
                patch(
                    "apps.documents.converter.opensw_fallback.export_solidworks_opensw",
                    side_effect=_fake_opensw,
                ) as mock_opensw,
            ):
                out_path, fmt, log = export_solidworks(src_part, out_dir)
                self.assertEqual(fmt, "STEP")
                self.assertTrue(out_path.exists())
                self.assertIn("Invalid class string", log)
                mock_opensw.assert_called_once()

            # Case 2: SOLIDWORKS_ENABLED=False skips COM directly
            with (
                override_settings(SOLIDWORKS_ENABLED=False),
                patch(
                    "apps.documents.converter.opensw_fallback.export_solidworks_opensw",
                    side_effect=_fake_opensw,
                ) as mock_opensw_disabled,
            ):
                out_path, fmt, log = export_solidworks(src_part, out_dir)
                self.assertEqual(fmt, "STEP")
                self.assertIn("SOLIDWORKS_ENABLED=False", log)
                mock_opensw_disabled.assert_called_once()

    def test_vendored_opensw_importable_and_svg_helpers(self):
        from apps.documents.converter.opensw_fallback import _combine_sheet_svgs, _enhance_svg_backdrop
        from sldprt.assembly import read_assembly, to_stl
        from sldprt.drawing import read_drawing, to_svg
        from sldprt.load import load_model
        from sldprt.step import write_step
        from sldprt.step_assembly import write_step_assembly

        self.assertTrue(all([load_model, write_step, read_assembly, to_stl, write_step_assembly, read_drawing, to_svg]))
        single = _enhance_svg_backdrop(
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 50"><line x1="0" y1="0" x2="10" y2="10"/></svg>'
        )
        self.assertIn('fill="#ffffff"', single)
        combined = _combine_sheet_svgs([single, single])
        self.assertIn('data-sheet-index="0"', combined)
        self.assertIn('data-sheet-index="1"', combined)

    def test_dwg_tier3_ezdwg_fallback_when_autocad_and_oda_absent(self):
        from apps.documents.converter.queue import convert_local_file

        def _fake_ezdwg_to_dxf(dwg_in, dxf_out):
            doc = ezdxf.new("R2018")
            doc.modelspace().add_line((0, 0), (50, 25))
            doc.saveas(dxf_out)

        with tempfile.TemporaryDirectory() as td:
            src_dwg = Path(td) / "no_autocad_part.dwg"
            src_dwg.write_bytes(b"AC1032-placeholder")
            out_dir = Path(td) / "out"

            with (
                override_settings(ACCORECONSOLE_PATH="", ODA_CONVERTER_PATH=""),
                patch("ezdwg.to_dxf", side_effect=_fake_ezdwg_to_dxf) as mock_to_dxf,
            ):
                out_path, fmt, log = convert_local_file(src_dwg, out_dir)
                mock_to_dxf.assert_called_once()
                self.assertEqual(fmt, "CAD2D_JSON")
                self.assertTrue(out_path.exists())
                self.assertIn("ezdwg", log)
                payload = json.loads(out_path.read_text(encoding="utf-8"))
                self.assertEqual(payload["version"], 1)
                self.assertGreaterEqual(len(payload["sheets"][0]["entities"]), 1)
