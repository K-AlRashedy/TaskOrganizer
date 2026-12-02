export function createPdfImageViewer(container, config) {
  container.innerHTML = '';
  container.style.overflow = 'auto';
  container.style.display = 'flex';
  container.style.justifyContent = 'center';
  container.style.alignItems = 'flex-start';
  container.style.padding = '20px';

  const stage = document.createElement('div');
  stage.style.position = 'relative';
  stage.style.boxShadow = '0 10px 30px rgba(15, 23, 42, 0.22)';
  stage.style.background = '#ffffff';
  stage.style.lineHeight = '0';
  container.appendChild(stage);

  const canvas = document.createElement('canvas');
  canvas.style.display = 'block';
  const imgEl = document.createElement('img');
  imgEl.style.display = 'none';

  const svgOverlay = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  svgOverlay.style.position = 'absolute';
  svgOverlay.style.inset = '0';
  svgOverlay.style.width = '100%';
  svgOverlay.style.height = '100%';
  svgOverlay.style.pointerEvents = 'none';

  stage.appendChild(canvas);
  stage.appendChild(imgEl);
  stage.appendChild(svgOverlay);

  let mode = 'PDF';
  let pdfDoc = null;
  let currentPage = 1;
  let numPages = 1;
  let zoom = 1.2;
  let renderTask = null;
  let annotations = [];
  let onPinSelectCallback = null;
  let toolMode = null;
  let toolCallback = null;
  let drawStart = null;
  let drawPoints = [];

  async function renderPdfPage() {
    if (!pdfDoc) return;
    if (renderTask) {
      try { renderTask.cancel(); } catch (_) {}
    }
    const page = await pdfDoc.getPage(currentPage);
    const vpBase = page.getViewport({ scale: 1 });
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const cssW = Math.round(vpBase.width * zoom);
    const cssH = Math.round(vpBase.height * zoom);
    const vpRender = page.getViewport({ scale: zoom * dpr });

    canvas.width = Math.round(vpRender.width);
    canvas.height = Math.round(vpRender.height);
    canvas.style.width = `${cssW}px`;
    canvas.style.height = `${cssH}px`;
    stage.style.width = `${cssW}px`;
    stage.style.height = `${cssH}px`;

    const ctx = canvas.getContext('2d');
    renderTask = page.render({ canvasContext: ctx, viewport: vpRender });
    try {
      await renderTask.promise;
    } catch (e) {
      if (e && e.name !== 'RenderingCancelledException') throw e;
    }
    renderOverlay();
  }

  function renderImageStage() {
    if (!imgEl.naturalWidth) return;
    const cssW = Math.round(imgEl.naturalWidth * zoom);
    const cssH = Math.round(imgEl.naturalHeight * zoom);
    imgEl.style.width = `${cssW}px`;
    imgEl.style.height = `${cssH}px`;
    stage.style.width = `${cssW}px`;
    stage.style.height = `${cssH}px`;
    renderOverlay();
  }

  function renderOverlay() {
    const w = stage.clientWidth || 100;
    const h = stage.clientHeight || 100;
    svgOverlay.setAttribute('viewBox', `0 0 ${w} ${h}`);
    svgOverlay.innerHTML = '';

    const ns = 'http://www.w3.org/2000/svg';
    const defs = document.createElementNS(ns, 'defs');
    const marker = document.createElementNS(ns, 'marker');
    marker.setAttribute('id', 'pdf-arrow-head');
    marker.setAttribute('markerWidth', '10');
    marker.setAttribute('markerHeight', '10');
    marker.setAttribute('refX', '8');
    marker.setAttribute('refY', '3');
    marker.setAttribute('orient', 'auto');
    const pathM = document.createElementNS(ns, 'path');
    pathM.setAttribute('d', 'M0,0 L0,6 L9,3 z');
    pathM.setAttribute('fill', '#ef4444');
    marker.appendChild(pathM);
    defs.appendChild(marker);
    svgOverlay.appendChild(defs);

    const drawItem = (shape, normPts, color, pinNum, annObj) => {
      if (!normPts || !normPts.length) return;
      const pts = normPts.map(([nx, ny]) => [nx * w, ny * h]);
      const g = document.createElementNS(ns, 'g');
      g.style.pointerEvents = annObj ? 'auto' : 'none';
      if (annObj) {
        g.style.cursor = 'pointer';
        g.addEventListener('click', (e) => {
          e.stopPropagation();
          if (onPinSelectCallback) onPinSelectCallback(annObj);
        });
      }

      if (shape === 'rect' && pts.length >= 2) {
        const r = document.createElementNS(ns, 'rect');
        r.setAttribute('x', Math.min(pts[0][0], pts[1][0]));
        r.setAttribute('y', Math.min(pts[0][1], pts[1][1]));
        r.setAttribute('width', Math.abs(pts[1][0] - pts[0][0]));
        r.setAttribute('height', Math.abs(pts[1][1] - pts[0][1]));
        r.setAttribute('fill', color + '1a');
        r.setAttribute('stroke', color);
        r.setAttribute('stroke-width', '2');
        g.appendChild(r);
      } else if (shape === 'circle' && pts.length >= 2) {
        const c = document.createElementNS(ns, 'circle');
        c.setAttribute('cx', pts[0][0]); c.setAttribute('cy', pts[0][1]);
        c.setAttribute('r', Math.max(Math.hypot(pts[1][0] - pts[0][0], pts[1][1] - pts[0][1]), 4));
        c.setAttribute('fill', color + '1a');
        c.setAttribute('stroke', color);
        c.setAttribute('stroke-width', '2');
        g.appendChild(c);
      } else if (shape === 'arrow' && pts.length >= 2) {
        const ln = document.createElementNS(ns, 'line');
        ln.setAttribute('x1', pts[0][0]); ln.setAttribute('y1', pts[0][1]);
        ln.setAttribute('x2', pts[1][0]); ln.setAttribute('y2', pts[1][1]);
        ln.setAttribute('stroke', color);
        ln.setAttribute('stroke-width', '2.5');
        ln.setAttribute('marker-end', 'url(#pdf-arrow-head)');
        g.appendChild(ln);
      } else if (shape === 'freehand' && pts.length >= 2) {
        const pl = document.createElementNS(ns, 'polyline');
        pl.setAttribute('points', pts.map((p) => `${p[0]},${p[1]}`).join(' '));
        pl.setAttribute('fill', 'none');
        pl.setAttribute('stroke', color);
        pl.setAttribute('stroke-width', '2.5');
        g.appendChild(pl);
      }

      if (pinNum != null) {
        const [bx, by] = pts[0];
        const circle = document.createElementNS(ns, 'circle');
        circle.setAttribute('cx', bx); circle.setAttribute('cy', by);
        circle.setAttribute('r', '12');
        circle.setAttribute('fill', color);
        circle.setAttribute('stroke', '#ffffff');
        circle.setAttribute('stroke-width', '2');
        const txt = document.createElementNS(ns, 'text');
        txt.setAttribute('x', bx); txt.setAttribute('y', by + 4);
        txt.setAttribute('text-anchor', 'middle');
        txt.setAttribute('fill', '#ffffff');
        txt.setAttribute('font-size', '10');
        txt.setAttribute('font-weight', '700');
        txt.textContent = `#${pinNum}`;
        g.appendChild(circle);
        g.appendChild(txt);
      }
      svgOverlay.appendChild(g);
    };

    for (const ann of annotations) {
      if (!ann.anchor_data || ann.anchor_data.space !== 'page_norm') continue;
      if ((ann.anchor_data.page || 1) !== currentPage) continue;
      const isCR = ann.kind === 'CHANGE_REQUEST';
      const isResolved = ann.status === 'RESOLVED' || ann.status === 'VERIFIED';
      const color = isResolved ? '#10b981' : isCR ? '#ef4444' : '#2563eb';
      const pts = ann.anchor_data.points && ann.anchor_data.points.length
        ? ann.anchor_data.points
        : [[ann.anchor_data.x, ann.anchor_data.y]];
      drawItem(ann.anchor_data.shape || 'pin', pts, color, ann.pin_number, ann);
    }
    if (drawPoints.length) {
      drawItem(toolMode, drawPoints, '#ef4444', null, null);
    }
  }

  function normCoords(e) {
    const rect = stage.getBoundingClientRect();
    return [
      Math.max(0, Math.min(1, (e.clientX - rect.left) / Math.max(rect.width, 1))),
      Math.max(0, Math.min(1, (e.clientY - rect.top) / Math.max(rect.height, 1))),
    ];
  }

  stage.addEventListener('pointerdown', (e) => {
    if (!toolMode) return;
    const pt = normCoords(e);
    drawStart = pt;
    drawPoints = [pt];
    stage.setPointerCapture(e.pointerId);
  });
  stage.addEventListener('pointermove', (e) => {
    if (!toolMode || !drawStart) return;
    const pt = normCoords(e);
    if (toolMode === 'freehand') drawPoints.push(pt);
    else if (toolMode !== 'pin') drawPoints = [drawStart, pt];
    renderOverlay();
  });
  stage.addEventListener('pointerup', (e) => {
    if (!toolMode || !drawStart) return;
    const pts = drawPoints.map(([x, y]) => [Number(x.toFixed(4)), Number(y.toFixed(4))]);
    const shape = toolMode;
    const cb = toolCallback;
    drawStart = null;
    drawPoints = [];
    toolMode = null;
    toolCallback = null;
    stage.style.cursor = 'default';
    renderOverlay();
    if (cb) {
      cb({
        anchor_type: shape === 'pin' ? 'PIN_2D' : 'MARKUP_2D',
        anchor_data: {
          page: currentPage,
          space: 'page_norm',
          x: pts[0][0],
          y: pts[0][1],
          shape,
          points: pts,
          color: '#ef4444',
        },
        screenX: e.clientX,
        screenY: e.clientY,
      });
    }
  });

  async function load(url, fmt) {
    mode = (fmt || 'PDF').toUpperCase();
    currentPage = 1;
    if (mode === 'IMAGE') {
      canvas.style.display = 'none';
      imgEl.style.display = 'block';
      await new Promise((resolve, reject) => {
        imgEl.onload = resolve;
        imgEl.onerror = reject;
        imgEl.src = url;
      });
      numPages = 1;
      zoom = Math.min((container.clientWidth - 48) / Math.max(imgEl.naturalWidth, 1), 1.5);
      renderImageStage();
      return { numPages: 1, page: 1, zoom };
    }

    canvas.style.display = 'block';
    imgEl.style.display = 'none';
    const pdfjsLib = await import(config.urls.pdfJs);
    pdfjsLib.GlobalWorkerOptions.workerSrc = config.urls.pdfWorker;
    pdfDoc = await pdfjsLib.getDocument({ url, withCredentials: true }).promise;
    numPages = pdfDoc.numPages || 1;
    const p1 = await pdfDoc.getPage(1);
    const vp = p1.getViewport({ scale: 1 });
    zoom = Math.max(0.5, Math.min((container.clientWidth - 48) / Math.max(vp.width, 1), 2.5));
    await renderPdfPage();
    return { numPages, page: 1, zoom };
  }

  return {
    load,
    setPage: async (p) => {
      currentPage = Math.max(1, Math.min(numPages, p));
      if (mode === 'PDF') await renderPdfPage();
      else renderOverlay();
      return currentPage;
    },
    setZoom: async (z) => {
      zoom = Math.max(0.25, Math.min(8.0, z));
      if (mode === 'PDF') await renderPdfPage();
      else renderImageStage();
      return zoom;
    },
    fit: async () => {
      if (mode === 'IMAGE') {
        zoom = Math.min((container.clientWidth - 48) / Math.max(imgEl.naturalWidth, 1), 2.0);
        renderImageStage();
      } else if (pdfDoc) {
        const p = await pdfDoc.getPage(currentPage);
        const vp = p.getViewport({ scale: 1 });
        zoom = Math.max(0.25, Math.min((container.clientWidth - 48) / Math.max(vp.width, 1), 4.0));
        await renderPdfPage();
      }
      return zoom;
    },
    setAnnotations: (list) => {
      annotations = list || [];
      renderOverlay();
    },
    onPinSelect: (cb) => {
      onPinSelectCallback = cb;
    },
    focusAnnotation: async (ann) => {
      if (!ann || !ann.anchor_data || ann.anchor_data.space !== 'page_norm') return;
      const targetPage = ann.anchor_data.page || 1;
      if (targetPage !== currentPage) {
        currentPage = targetPage;
        if (mode === 'PDF') await renderPdfPage();
        else renderOverlay();
      }
    },
    enterPinMode: (tool, cb) => {
      toolMode = tool || 'pin';
      toolCallback = cb;
      stage.style.cursor = 'crosshair';
    },
    exitPinMode: () => {
      toolMode = null;
      toolCallback = null;
      drawStart = null;
      drawPoints = [];
      stage.style.cursor = 'default';
      renderOverlay();
    },
    setTheme: () => {},
    dispose: () => {
      if (renderTask) {
        try { renderTask.cancel(); } catch (_) {}
      }
      container.innerHTML = '';
    },
  };
}
