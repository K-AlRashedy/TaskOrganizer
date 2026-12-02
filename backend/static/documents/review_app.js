(function () {
  function parseConfig() {
    const el = document.getElementById('viewer-config');
    if (!el) return null;
    try {
      return JSON.parse(el.textContent);
    } catch (e) {
      console.error('Invalid viewer-config JSON', e);
      return null;
    }
  }

  function registerComponent() {
    if (!window.Alpine) return;
    window.Alpine.data('cadReviewStudio', function () {
      const cfg = parseConfig();
      const doc = (cfg && cfg.doc) || { versions: [] };
      const versions = Array.isArray(doc.versions) ? doc.versions : [];
      const initVNum = (cfg && cfg.selectedVersionNumber) || (versions[0] && versions[0].version_number) || null;

      return {
        cfg,
        doc,
        versions,
        selectedVersionNumber: initVNum,
        annotations: [],
        annFilter: 'all', // 'all' | 'OPEN' | 'RESOLVED' | 'VERIFIED'
        sideTab: 'pins', // 'pins' | 'history' | 'props'
        sidebarOpen: window.innerWidth >= 768,
        isDarkTheme: document.documentElement.classList.contains('dark'),

        // Viewer state
        activeViewer: null,
        viewerLoading: false,
        viewerError: '',
        pollTimer: null,

        // 3D state
        displayMode3d: 'shaded_edges',
        sectionAxis3d: 'none',
        sectionRatio3d: 0.5,
        parts3d: [],
        partsPanelOpen: false,

        // 2D CAD state
        sheets2d: [],
        activeSheetIdx2d: 0,
        layers2d: [],
        layersPanelOpen: false,
        cadBgMode: 'dark',
        cadUnits: '',

        // PDF/Image state
        pdfPage: 1,
        pdfNumPages: 1,
        pdfZoom: 1.2,

        // Pin / Markup creation
        activeTool: null, // 'pin' | 'rect' | 'circle' | 'arrow' | 'freehand'
        pinModalOpen: false,
        pendingAnchor: null,
        newAnnKind: 'COMMENT',
        newAnnBody: '',
        annSaving: false,

        // Replies & Resolution
        replyInputs: {},
        selectedAnnotationId: null,

        // QA Review Modal
        reviewModalOpen: false,
        reviewDecision: 'APPROVE',
        reviewNote: '',
        reviewSaving: false,

        // Upload New Version Modal
        uploadModalOpen: false,
        upFile: null,
        upChangeSummary: '',
        upMainFile: '',
        upUploading: false,
        upProgress: 0,
        upError: '',

        // Local fullscreen toast
        toastMsg: '',
        toastLevel: 'success',
        toastTimer: null,

        get selectedVersion() {
          return this.versions.find((v) => v.version_number === this.selectedVersionNumber) || this.versions[0] || null;
        },
        get isLatestSelected() {
          const v = this.selectedVersion;
          return !!(v && v.version_number === this.doc.latest_version_number);
        },
        get openChangeRequests() {
          return this.annotations.filter((a) => a.kind === 'CHANGE_REQUEST' && a.status === 'OPEN');
        },
        get canApproveNow() {
          const v = this.selectedVersion;
          return !!(
            this.cfg.permissions.canReview &&
            v &&
            this.isLatestSelected &&
            v.qa_status === 'PENDING_REVIEW' &&
            this.openChangeRequests.length === 0
          );
        },
        get filteredAnnotations() {
          if (this.annFilter === 'all') return this.annotations;
          return this.annotations.filter((a) => a.status === this.annFilter);
        },
        get is3DFormat() {
          const v = this.selectedVersion;
          return v && ['GLB', 'STEP', 'STL'].includes(v.viewable_format);
        },
        get isCad2DFormat() {
          const v = this.selectedVersion;
          return v && v.viewable_format === 'CAD2D_JSON';
        },
        get isPdfOrImgFormat() {
          const v = this.selectedVersion;
          return v && ['PDF', 'IMAGE'].includes(v.viewable_format);
        },

        init() {
          this.loadVersionWorkspace();
          // Watch dark mode changes on <html>
          const obs = new MutationObserver(() => {
            this.isDarkTheme = document.documentElement.classList.contains('dark');
            if (this.activeViewer && this.activeViewer.setTheme) {
              this.activeViewer.setTheme(this.isDarkTheme);
            }
          });
          obs.observe(document.documentElement, { attributes: true, attributeFilter: ['class'] });
        },

        notify(message, level = 'success') {
          this.toastMsg = message;
          this.toastLevel = level;
          if (this.toastTimer) clearTimeout(this.toastTimer);
          this.toastTimer = setTimeout(() => { this.toastMsg = ''; }, 4200);
          document.body.dispatchEvent(new CustomEvent('showToast', { detail: { message, level } }));
        },

        toggleTheme() {
          const html = document.documentElement;
          const nextDark = !html.classList.contains('dark');
          html.classList.toggle('dark', nextDark);
          try { localStorage.setItem('theme', nextDark ? 'dark' : 'light'); } catch (_) {}
        },

        apiUrl(tpl, id) {
          return tpl.replace('__VID__', String(id)).replace('__AID__', String(id));
        },

        async apiFetch(url, options = {}) {
          const headers = Object.assign(
            { 'X-CSRFToken': this.cfg.csrfToken },
            options.headers || {}
          );
          if (options.body && !(options.body instanceof FormData) && !headers['Content-Type']) {
            headers['Content-Type'] = 'application/json';
          }
          const resp = await fetch(url, Object.assign({ credentials: 'same-origin' }, options, { headers }));
          const text = await resp.text();
          let data = null;
          try { data = text ? JSON.parse(text) : null; } catch (_) {}
          if (!resp.ok) {
            const msg = (data && (data.detail || Object.values(data).flat().join(' '))) || `HTTP ${resp.status}`;
            throw new Error(msg);
          }
          return data;
        },

        async selectVersion(vnum) {
          const n = Number(vnum);
          if (!n || n === this.selectedVersionNumber) return;
          this.selectedVersionNumber = n;
          try {
            const u = new URL(window.location.href);
            u.searchParams.set('v', String(n));
            window.history.replaceState({}, '', u.toString());
          } catch (_) {}
          await this.loadVersionWorkspace();
        },

        async loadVersionWorkspace() {
          if (this.pollTimer) { clearTimeout(this.pollTimer); this.pollTimer = null; }
          this.exitTool();
          const v = this.selectedVersion;
          if (!v) return;

          await this.fetchAnnotations();
          if (v.conversion_status === 'PENDING' || v.conversion_status === 'PROCESSING') {
            this.disposeActiveViewer();
            this.schedulePoll(v.id);
            return;
          }
          if (v.conversion_status === 'READY' && v.viewable_url) {
            await this.mountViewerForVersion(v);
          } else {
            this.disposeActiveViewer();
          }
          this.$nextTick(() => { if (window.refreshLucideIcons) window.refreshLucideIcons(); });
        },

        schedulePoll(versionId) {
          this.pollTimer = setTimeout(async () => {
            try {
              const fresh = await this.apiFetch(this.apiUrl(this.cfg.urls.versionDetailTpl, versionId));
              const idx = this.versions.findIndex((x) => x.id === versionId);
              if (idx >= 0) this.versions.splice(idx, 1, fresh);
              if (this.selectedVersion && this.selectedVersion.id === versionId) {
                if (fresh.conversion_status === 'READY' || fresh.conversion_status === 'FAILED' || fresh.conversion_status === 'NOT_SUPPORTED') {
                  await this.loadVersionWorkspace();
                } else {
                  this.schedulePoll(versionId);
                }
              }
            } catch (_) {
              this.schedulePoll(versionId);
            }
          }, 2500);
        },

        disposeActiveViewer() {
          if (this.activeViewer && this.activeViewer.dispose) {
            try { this.activeViewer.dispose(); } catch (_) {}
          }
          this.activeViewer = null;
          this.parts3d = [];
          this.sheets2d = [];
          this.layers2d = [];
          const stage = document.getElementById('cad-stage');
          if (stage) stage.innerHTML = '';
          const pinLayer = document.getElementById('cad-pin-overlay');
          if (pinLayer) pinLayer.innerHTML = '';
          const svgLayer = document.getElementById('cad-svg-overlay');
          if (svgLayer) svgLayer.innerHTML = '';
        },

        async mountViewerForVersion(v) {
          this.disposeActiveViewer();
          this.viewerLoading = true;
          this.viewerError = '';
          try {
            if (window.__docViewersReady) await window.__docViewersReady;
            const stage = document.getElementById('cad-stage');
            const pinOverlay = document.getElementById('cad-pin-overlay');
            const svgOverlay = document.getElementById('cad-svg-overlay');
            const coordEl = document.getElementById('cad-coord-readout');
            if (!stage || !window.DocViewers) return;

            if (['GLB', 'STEP', 'STL'].includes(v.viewable_format)) {
              const viewer = window.DocViewers.create3DViewer(stage, pinOverlay, this.cfg);
              this.activeViewer = viewer;
              const info = await viewer.load(v.viewable_url, v.viewable_format);
              this.parts3d = (info && info.parts) || [];
              this.displayMode3d = (info && info.displayMode) || 'shaded_edges';
              this.sectionAxis3d = 'none';
              viewer.onPinSelect((ann) => this.focusAnnotation(ann));
              viewer.setAnnotations(this.annotations);
            } else if (v.viewable_format === 'CAD2D_JSON') {
              const viewer = window.DocViewers.createCad2dViewer(stage, svgOverlay, coordEl);
              this.activeViewer = viewer;
              const info = await viewer.load(v.viewable_url);
              this.sheets2d = (info && info.sheets) || [];
              this.activeSheetIdx2d = 0;
              this.layers2d = ((info && info.layers) || []).map((l) => Object.assign({ visible: true }, l));
              this.cadUnits = (info && info.units) || '';
              viewer.onPinSelect((ann) => this.focusAnnotation(ann));
              viewer.setAnnotations(this.annotations);
            } else if (['PDF', 'IMAGE'].includes(v.viewable_format)) {
              const viewer = window.DocViewers.createPdfImageViewer(stage, this.cfg);
              this.activeViewer = viewer;
              const info = await viewer.load(v.viewable_url, v.viewable_format);
              this.pdfNumPages = (info && info.numPages) || 1;
              this.pdfPage = (info && info.page) || 1;
              this.pdfZoom = (info && info.zoom) || 1.2;
              viewer.onPinSelect((ann) => this.focusAnnotation(ann));
              viewer.setAnnotations(this.annotations);
            }
            if (this.cfg.initialPin) {
              const target = this.annotations.find((a) => a.pin_number === this.cfg.initialPin);
              if (target) this.focusAnnotation(target);
              this.cfg.initialPin = null;
            }
          } catch (err) {
            console.error(err);
            this.viewerError = err.message || 'Failed to render CAD preview.';
          } finally {
            this.viewerLoading = false;
            this.$nextTick(() => { if (window.refreshLucideIcons) window.refreshLucideIcons(); });
          }
        },

        async fetchAnnotations() {
          const v = this.selectedVersion;
          if (!v) return;
          try {
            const res = await this.apiFetch(this.apiUrl(this.cfg.urls.versionAnnotationsTpl, v.id));
            this.annotations = res.results || [];
            if (this.activeViewer && this.activeViewer.setAnnotations) {
              this.activeViewer.setAnnotations(this.annotations);
            }
          } catch (e) {
            console.error(e);
          }
        },

        // 3D actions
        set3dView(preset) {
          if (this.activeViewer && this.activeViewer.setView) this.activeViewer.setView(preset);
        },
        set3dDisplayMode(mode) {
          this.displayMode3d = mode;
          if (this.activeViewer && this.activeViewer.setDisplayMode) this.activeViewer.setDisplayMode(mode);
        },
        update3dSection() {
          if (this.activeViewer && this.activeViewer.setSection) {
            this.activeViewer.setSection(this.sectionAxis3d, Number(this.sectionRatio3d));
          }
        },
        toggle3dPart(part) {
          part.visible = !part.visible;
          if (this.activeViewer && this.activeViewer.togglePart) {
            this.activeViewer.togglePart(part.id, part.visible);
          }
        },

        // 2D CAD actions
        fitView() {
          if (this.activeViewer && this.activeViewer.fit) this.activeViewer.fit();
        },
        switchCadSheet(idx) {
          this.activeSheetIdx2d = idx;
          if (this.activeViewer && this.activeViewer.setSheet) {
            const ls = this.activeViewer.setSheet(idx) || [];
            this.layers2d = ls.map((l) => Object.assign({ visible: true }, l));
          }
        },
        toggleCadLayer(layer) {
          layer.visible = !layer.visible;
          if (this.activeViewer && this.activeViewer.setLayerVisible) {
            this.activeViewer.setLayerVisible(layer.name, layer.visible);
          }
        },
        setAllCadLayers(visible) {
          this.layers2d.forEach((l) => { l.visible = visible; });
          if (this.activeViewer && this.activeViewer.setAllLayers) {
            this.activeViewer.setAllLayers(visible);
          }
        },
        toggleCadBg() {
          this.cadBgMode = this.cadBgMode === 'dark' ? 'light' : 'dark';
          if (this.activeViewer && this.activeViewer.setBgMode) {
            this.activeViewer.setBgMode(this.cadBgMode);
          }
        },

        // PDF actions
        async changePdfPage(delta) {
          if (!this.activeViewer || !this.activeViewer.setPage) return;
          this.pdfPage = await this.activeViewer.setPage(this.pdfPage + delta);
        },
        async changePdfZoom(factor) {
          if (!this.activeViewer || !this.activeViewer.setZoom) return;
          this.pdfZoom = await this.activeViewer.setZoom(this.pdfZoom * factor);
        },
        async fitPdf() {
          if (!this.activeViewer || !this.activeViewer.fit) return;
          this.pdfZoom = await this.activeViewer.fit();
        },

        // Pin & Markup creation
        activateTool(tool) {
          if (!this.activeViewer || !this.activeViewer.enterPinMode) return;
          if (this.activeTool === tool) {
            this.exitTool();
            return;
          }
          this.activeTool = tool;
          this.activeViewer.enterPinMode(tool, (result) => {
            this.activeTool = null;
            this.pendingAnchor = result;
            const v = this.selectedVersion;
            const allowCR = this.cfg.permissions.canChangeRequest && v && !v.is_locked;
            this.newAnnKind = allowCR && this.cfg.permissions.canReview ? 'CHANGE_REQUEST' : 'COMMENT';
            this.newAnnBody = '';
            this.pinModalOpen = true;
          });
        },
        openGeneralCommentModal() {
          this.exitTool();
          this.pendingAnchor = { anchor_type: 'GENERAL', anchor_data: {} };
          const v = this.selectedVersion;
          const allowCR = this.cfg.permissions.canChangeRequest && v && !v.is_locked;
          this.newAnnKind = allowCR && this.cfg.permissions.canReview ? 'CHANGE_REQUEST' : 'COMMENT';
          this.newAnnBody = '';
          this.pinModalOpen = true;
        },
        exitTool() {
          this.activeTool = null;
          if (this.activeViewer && this.activeViewer.exitPinMode) {
            this.activeViewer.exitPinMode();
          }
        },
        async submitAnnotation() {
          const v = this.selectedVersion;
          if (!v || !this.newAnnBody.trim() || this.annSaving) return;
          this.annSaving = true;
          try {
            const payload = {
              kind: this.newAnnKind,
              body: this.newAnnBody.trim(),
              anchor_type: (this.pendingAnchor && this.pendingAnchor.anchor_type) || 'GENERAL',
              anchor_data: (this.pendingAnchor && this.pendingAnchor.anchor_data) || {},
            };
            const created = await this.apiFetch(
              this.apiUrl(this.cfg.urls.versionAnnotationsTpl, v.id),
              { method: 'POST', body: JSON.stringify(payload) }
            );
            this.pinModalOpen = false;
            this.pendingAnchor = null;
            this.newAnnBody = '';
            this.sideTab = 'pins';
            this.sidebarOpen = true;
            await this.fetchAnnotations();
            this.selectedAnnotationId = created.id;
          } catch (e) {
            this.notify(e.message, 'error');
          } finally {
            this.annSaving = false;
          }
        },

        async focusAnnotation(ann) {
          this.selectedAnnotationId = ann.id;
          this.sideTab = 'pins';
          this.sidebarOpen = true;
          if (this.activeViewer && this.activeViewer.focusAnnotation) {
            await this.activeViewer.focusAnnotation(ann);
          }
        },

        async updateAnnotationStatus(ann, newStatus) {
          try {
            const payload = { status: newStatus };
            if (newStatus === 'RESOLVED' && this.selectedVersion) {
              payload.resolved_in_version_id = this.selectedVersion.id;
            }
            await this.apiFetch(this.apiUrl(this.cfg.urls.annotationDetailTpl, ann.id), {
              method: 'PATCH',
              body: JSON.stringify(payload),
            });
            await this.fetchAnnotations();
          } catch (e) {
            this.notify(e.message, 'error');
          }
        },

        async submitReply(ann) {
          const txt = (this.replyInputs[ann.id] || '').trim();
          if (!txt) return;
          try {
            await this.apiFetch(this.apiUrl(this.cfg.urls.annotationRepliesTpl, ann.id), {
              method: 'POST',
              body: JSON.stringify({ body: txt }),
            });
            this.replyInputs[ann.id] = '';
            await this.fetchAnnotations();
          } catch (e) {
            this.notify(e.message, 'error');
          }
        },

        // QA Review
        openReviewModal(decision) {
          this.reviewDecision = decision;
          this.reviewNote = '';
          this.reviewModalOpen = true;
        },
        async submitReview() {
          const v = this.selectedVersion;
          if (!v || this.reviewSaving) return;
          this.reviewSaving = true;
          try {
            await this.apiFetch(this.apiUrl(this.cfg.urls.versionReviewTpl, v.id), {
              method: 'POST',
              body: JSON.stringify({
                decision: this.reviewDecision,
                note: this.reviewNote.trim(),
              }),
            });
            const docFresh = await this.apiFetch(this.cfg.urls.docDetail);
            this.doc = docFresh;
            this.versions = docFresh.versions || [];
            this.reviewModalOpen = false;
            await this.fetchAnnotations();
            this.notify(
              this.reviewDecision === 'APPROVE'
                ? this.cfg.strings.qa_banner_approved
                : this.cfg.strings.qa_banner_rejected,
              'success'
            );
          } catch (e) {
            this.notify(e.message, 'error');
          } finally {
            this.reviewSaving = false;
          }
        },

        async retryConversion() {
          const v = this.selectedVersion;
          if (!v) return;
          try {
            const fresh = await this.apiFetch(this.apiUrl(this.cfg.urls.versionRetryTpl, v.id), {
              method: 'POST',
            });
            const idx = this.versions.findIndex((x) => x.id === v.id);
            if (idx >= 0) this.versions.splice(idx, 1, fresh);
            await this.loadVersionWorkspace();
          } catch (e) {
            this.notify(e.message, 'error');
          }
        },

        // Upload new version
        submitNewVersion() {
          if (!this.upFile || this.upUploading) return;
          this.upUploading = true;
          this.upProgress = 0;
          this.upError = '';
          const fd = new FormData();
          fd.append('file', this.upFile);
          fd.append('change_summary', this.upChangeSummary.trim());
          fd.append('main_file_name', this.upMainFile.trim());
          const xhr = new XMLHttpRequest();
          xhr.open('POST', this.cfg.urls.uploadVersion);
          xhr.setRequestHeader('X-CSRFToken', this.cfg.csrfToken);
          xhr.upload.onprogress = (ev) => {
            if (ev.lengthComputable) this.upProgress = Math.round((ev.loaded / ev.total) * 100);
          };
          xhr.onload = async () => {
            this.upUploading = false;
            if (xhr.status >= 200 && xhr.status < 300) {
              const createdVer = JSON.parse(xhr.responseText);
              const docFresh = await this.apiFetch(this.cfg.urls.docDetail);
              this.doc = docFresh;
              this.versions = docFresh.versions || [];
              this.uploadModalOpen = false;
              this.upFile = null;
              this.upChangeSummary = '';
              this.upMainFile = '';
              await this.selectVersion(createdVer.version_number);
            } else {
              try {
                const err = JSON.parse(xhr.responseText);
                this.upError = err.detail || Object.values(err).flat().join(' ') || 'Upload failed';
              } catch (_) {
                this.upError = 'Upload failed (' + xhr.status + ')';
              }
            }
          };
          xhr.onerror = () => { this.upUploading = false; this.upError = 'Network error'; };
          xhr.send(fd);
        },

        formatBytes(bytes) {
          if (!bytes) return '0 B';
          const k = 1024;
          const sizes = ['B', 'KB', 'MB', 'GB'];
          const i = Math.floor(Math.log(bytes) / Math.log(k));
          return (bytes / Math.pow(k, i)).toFixed(i ? 1 : 0) + ' ' + sizes[i];
        },
        formatDate(iso) {
          if (!iso) return '—';
          try {
            return new Date(iso).toLocaleString(this.cfg.lang === 'ar' ? 'ar-EG' : 'en-GB', {
              dateStyle: 'medium',
              timeStyle: 'short',
            });
          } catch (_) {
            return iso;
          }
        },
      };
    });
  }

  document.addEventListener('alpine:init', registerComponent);
})();
