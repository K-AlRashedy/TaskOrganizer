function hexLuminance(hex) {
  const c = (hex || '#ffffff').replace('#', '');
  if (c.length < 6) return 1;
  const r = parseInt(c.slice(0, 2), 16) / 255;
  const g = parseInt(c.slice(2, 4), 16) / 255;
  const b = parseInt(c.slice(4, 6), 16) / 255;
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

function adaptColorForBg(hex, bgMode) {
  const c = (hex || '#ffffff').toLowerCase();
  if (bgMode !== 'light') return c;
  if (c === '#ffffff' || c === '#fcfcfc' || c === '#fefefe') return '#0f172a';
  if (c === '#ffff00' || c === '#ff0') return '#b45309';
  if (c === '#00ffff' || c === '#0ff') return '#0369a1';
  if (c === '#00ff00' || c === '#0f0') return '#15803d';
  if (hexLuminance(c) > 0.82) return '#334155';
  return c;
}

export function createCad2dViewer(container, svgOverlay, coordEl) {
  const canvas = document.createElement('canvas');
  canvas.style.display = 'block';
  canvas.style.width = '100%';
  canvas.style.height = '100%';
  container.innerHTML = '';
  container.appendChild(canvas);
  const ctx = canvas.getContext('2d');

  let docData = null;
  let activeSheetIdx = 0;
  let bgMode = 'dark'; // 'dark' (#212830 AutoCAD classic) | 'light' (#ffffff)
  let layerVisibility = new Map();
  let pathBuckets = [];
  let cam = { cx: 0, cy: 0, scale: 1 };
  let isPanning = false;
  let lastPtr = { x: 0, y: 0 };
  let toolMode = null; // null | 'pin' | 'rect' | 'circle' | 'arrow' | 'freehand'
  let toolCallback = null;
  let drawStartWorld = null;
  let drawPoints = [];
  let annotations = [];
  let onPinSelectCallback = null;
  let disposed = false;

  function applyBg() {
    container.style.background = bgMode === 'light' ? '#ffffff' : '#212830';
  }
  applyBg();

  function buildPathBuckets() {
    pathBuckets = [];
    if (!docData || !docData.sheets.length) return;
    const sheet = docData.sheets[activeSheetIdx];
    const groups = new Map();

    for (const ent of sheet.entities) {
      const key = `${ent.t}|${ent.l}|${ent.c}|${ent.w || 0}`;
      let g = groups.get(key);
      if (!g) {
        g = {
          t: ent.t,
          layer: ent.l,
          color: ent.c,
          w: ent.w || 0.25,
          path: new Path2D(),
        };
        groups.set(key, g);
      }
      if (ent.t === 'poly' && ent.p && ent.p.length >= 4) {
        g.path.moveTo(ent.p[0], ent.p[1]);
        for (let i = 2; i < ent.p.length; i += 2) {
          g.path.lineTo(ent.p[i], ent.p[i + 1]);
        }
        if (ent.closed) g.path.closePath();
      } else if (ent.t === 'fill') {
        const rings = ent.rings || (ent.p ? [ent.p] : []);
        for (const ring of rings) {
          if (ring.length < 6) continue;
          g.path.moveTo(ring[0], ring[1]);
          for (let i = 2; i < ring.length; i += 2) {
            g.path.lineTo(ring[i], ring[i + 1]);
          }
          g.path.closePath();
        }
      }
    }
    pathBuckets = Array.from(groups.values());
  }

  function worldToScreen(wx, wy) {
    const w = container.clientWidth;
    const h = container.clientHeight;
    return [
      w / 2 + (wx - cam.cx) * cam.scale,
      h / 2 - (wy - cam.cy) * cam.scale,
    ];
  }

  function screenToWorld(sx, sy) {
    const w = container.clientWidth;
    const h = container.clientHeight;
    return [
      cam.cx + (sx - w / 2) / cam.scale,
      cam.cy - (sy - h / 2) / cam.scale,
    ];
  }

  function fit() {
    if (!docData || !docData.sheets.length) return;
    const sheet = docData.sheets[activeSheetIdx];
    const [minx, miny, maxx, maxy] = sheet.bbox || [0, 0, 100, 100];
    const bw = Math.max(maxx - minx, 1e-4);
    const bh = Math.max(maxy - miny, 1e-4);
    const w = Math.max(container.clientWidth, 100);
    const h = Math.max(container.clientHeight, 100);
    cam.cx = (minx + maxx) / 2;
    cam.cy = (miny + maxy) / 2;
    cam.scale = Math.min((w * 0.88) / bw, (h * 0.88) / bh);
    draw();
  }

  function draw() {
    if (disposed) return;
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const w = Math.max(container.clientWidth, 10);
    const h = Math.max(container.clientHeight, 10);
    if (canvas.width !== Math.round(w * dpr) || canvas.height !== Math.round(h * dpr)) {
      canvas.width = Math.round(w * dpr);
      canvas.height = Math.round(h * dpr);
    }

    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.clearRect(0, 0, w, h);

    // Subtle CAD crosshair grid at origin
    ctx.save();
    ctx.translate(w / 2, h / 2);
    ctx.scale(cam.scale, -cam.scale);
    ctx.translate(-cam.cx, -cam.cy);

    for (const b of pathBuckets) {
      if (layerVisibility.get(b.layer) === false) continue;
      const col = adaptColorForBg(b.color, bgMode);
      if (b.t === 'fill') {
        ctx.fillStyle = col;
        ctx.fill(b.path, 'evenodd');
      } else {
        ctx.strokeStyle = col;
        ctx.lineCap = 'round';
        ctx.lineJoin = 'round';
        // Ensure at least 1.15 screen px for razor-sharp thin CAD lines
        ctx.lineWidth = Math.max(1.15 / cam.scale, (b.w || 0.25) * 0.6);
        ctx.stroke(b.path);
      }
    }
    ctx.restore();
    renderOverlay();
  }

  function renderOverlay() {
    if (!svgOverlay) return;
    const sheetName = docData && docData.sheets[activeSheetIdx] ? docData.sheets[activeSheetIdx].name : 'Model';
    const w = container.clientWidth;
    const h = container.clientHeight;
    svgOverlay.setAttribute('viewBox', `0 0 ${w} ${h}`);
    svgOverlay.innerHTML = '';

    const ns = 'http://www.w3.org/2000/svg';
    const defs = document.createElementNS(ns, 'defs');
    const marker = document.createElementNS(ns, 'marker');
    marker.setAttribute('id', 'cad-arrow-head');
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

    const drawShape = (shape, pts, color, pinNumber, annObj) => {
      if (!pts || !pts.length) return;
      const sPts = pts.map(([wx, wy]) => worldToScreen(wx, wy));
      const g = document.createElementNS(ns, 'g');
      g.style.pointerEvents = annObj ? 'auto' : 'none';
      if (annObj) {
        g.style.cursor = 'pointer';
        g.addEventListener('click', (e) => {
          e.stopPropagation();
          if (onPinSelectCallback) onPinSelectCallback(annObj);
        });
      }

      if (shape === 'rect' && sPts.length >= 2) {
        const x = Math.min(sPts[0][0], sPts[1][0]);
        const y = Math.min(sPts[0][1], sPts[1][1]);
        const rw = Math.abs(sPts[1][0] - sPts[0][0]);
        const rh = Math.abs(sPts[1][1] - sPts[0][1]);
        const r = document.createElementNS(ns, 'rect');
        r.setAttribute('x', x); r.setAttribute('y', y);
        r.setAttribute('width', rw); r.setAttribute('height', rh);
        r.setAttribute('fill', color + '1a');
        r.setAttribute('stroke', color);
        r.setAttribute('stroke-width', '2');
        g.appendChild(r);
      } else if (shape === 'circle' && sPts.length >= 2) {
        const radius = Math.hypot(sPts[1][0] - sPts[0][0], sPts[1][1] - sPts[0][1]);
        const c = document.createElementNS(ns, 'circle');
        c.setAttribute('cx', sPts[0][0]); c.setAttribute('cy', sPts[0][1]);
        c.setAttribute('r', Math.max(radius, 4));
        c.setAttribute('fill', color + '1a');
        c.setAttribute('stroke', color);
        c.setAttribute('stroke-width', '2');
        g.appendChild(c);
      } else if (shape === 'arrow' && sPts.length >= 2) {
        const ln = document.createElementNS(ns, 'line');
        ln.setAttribute('x1', sPts[0][0]); ln.setAttribute('y1', sPts[0][1]);
        ln.setAttribute('x2', sPts[1][0]); ln.setAttribute('y2', sPts[1][1]);
        ln.setAttribute('stroke', color);
        ln.setAttribute('stroke-width', '2.5');
        ln.setAttribute('marker-end', 'url(#cad-arrow-head)');
        g.appendChild(ln);
      } else if (shape === 'freehand' && sPts.length >= 2) {
        const pl = document.createElementNS(ns, 'polyline');
        pl.setAttribute('points', sPts.map((p) => `${p[0]},${p[1]}`).join(' '));
        pl.setAttribute('fill', 'none');
        pl.setAttribute('stroke', color);
        pl.setAttribute('stroke-width', '2.5');
        pl.setAttribute('stroke-linecap', 'round');
        pl.setAttribute('stroke-linejoin', 'round');
        g.appendChild(pl);
      }

      if (pinNumber != null) {
        const [bx, by] = sPts[0];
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
        txt.textContent = `#${pinNumber}`;
        g.appendChild(circle);
        g.appendChild(txt);
      }
      svgOverlay.appendChild(g);
    };

    for (const ann of annotations) {
      if (!ann.anchor_data || ann.anchor_data.space !== 'world') continue;
      if ((ann.anchor_data.sheet || 'Model') !== sheetName) continue;
      const isCR = ann.kind === 'CHANGE_REQUEST';
      const isResolved = ann.status === 'RESOLVED' || ann.status === 'VERIFIED';
      const color = isResolved ? '#10b981' : isCR ? '#ef4444' : '#2563eb';
      const pts = ann.anchor_data.points && ann.anchor_data.points.length
        ? ann.anchor_data.points
        : [[ann.anchor_data.x, ann.anchor_data.y]];
      drawShape(ann.anchor_data.shape || 'pin', pts, color, ann.pin_number, ann);
    }

    if (drawPoints.length) {
      drawShape(toolMode, drawPoints, '#ef4444', null, null);
    }
  }

  function getLocalXY(e) {
    const rect = canvas.getBoundingClientRect();
    return [e.clientX - rect.left, e.clientY - rect.top];
  }

  function onWheel(e) {
    e.preventDefault();
    const [sx, sy] = getLocalXY(e);
    const [wx, wy] = screenToWorld(sx, sy);
    const factor = e.deltaY < 0 ? 1.15 : 1 / 1.15;
    cam.scale = Math.max(1e-5, Math.min(cam.scale * factor, 1e5));
    const [nx, ny] = screenToWorld(sx, sy);
    cam.cx += wx - nx;
    cam.cy += wy - ny;
    draw();
  }

  function onPointerDown(e) {
    const [sx, sy] = getLocalXY(e);
    lastPtr = { x: e.clientX, y: e.clientY };
    if (toolMode) {
      const [wx, wy] = screenToWorld(sx, sy);
      drawStartWorld = [wx, wy];
      drawPoints = [[wx, wy]];
      canvas.setPointerCapture(e.pointerId);
      return;
    }
    isPanning = true;
    canvas.style.cursor = 'grabbing';
    canvas.setPointerCapture(e.pointerId);
  }

  function onPointerMove(e) {
    const [sx, sy] = getLocalXY(e);
    const [wx, wy] = screenToWorld(sx, sy);
    if (coordEl) {
      coordEl.textContent = `X: ${wx.toFixed(2)}  Y: ${wy.toFixed(2)}`;
    }
    if (toolMode && drawStartWorld) {
      if (toolMode === 'freehand') {
        drawPoints.push([wx, wy]);
      } else if (toolMode !== 'pin') {
        drawPoints = [drawStartWorld, [wx, wy]];
      }
      renderOverlay();
      return;
    }
    if (isPanning) {
      const dx = e.clientX - lastPtr.x;
      const dy = e.clientY - lastPtr.y;
      lastPtr = { x: e.clientX, y: e.clientY };
      cam.cx -= dx / cam.scale;
      cam.cy += dy / cam.scale;
      draw();
    }
  }

  function onPointerUp(e) {
    if (toolMode && drawStartWorld) {
      const sheetName = docData && docData.sheets[activeSheetIdx] ? docData.sheets[activeSheetIdx].name : 'Model';
      const pts = drawPoints.map(([x, y]) => [Number(x.toFixed(4)), Number(y.toFixed(4))]);
      const mode = toolMode;
      const cb = toolCallback;
      drawStartWorld = null;
      drawPoints = [];
      toolMode = null;
      toolCallback = null;
      canvas.style.cursor = 'grab';
      renderOverlay();
      if (cb) {
        cb({
          anchor_type: mode === 'pin' ? 'PIN_2D' : 'MARKUP_2D',
          anchor_data: {
            sheet: sheetName,
            space: 'world',
            x: pts[0][0],
            y: pts[0][1],
            shape: mode,
            points: pts,
            color: '#ef4444',
          },
          screenX: e.clientX,
          screenY: e.clientY,
        });
      }
      return;
    }
    isPanning = false;
    canvas.style.cursor = toolMode ? 'crosshair' : 'grab';
  }

  canvas.addEventListener('wheel', onWheel, { passive: false });
  canvas.addEventListener('pointerdown', onPointerDown);
  canvas.addEventListener('pointermove', onPointerMove);
  canvas.addEventListener('pointerup', onPointerUp);
  canvas.style.cursor = 'grab';

  const resizeObs = new ResizeObserver(() => draw());
  resizeObs.observe(container);

  async function load(url) {
    const resp = await fetch(url, { credentials: 'same-origin' });
    docData = await resp.json();
    activeSheetIdx = 0;
    layerVisibility = new Map();
    if (docData.sheets && docData.sheets[0]) {
      docData.sheets[0].layers.forEach((l) => layerVisibility.set(l.name, true));
    }
    buildPathBuckets();
    fit();
    return {
      units: docData.units || '',
      sheets: (docData.sheets || []).map((s, idx) => ({ idx, name: s.name })),
      layers: docData.sheets && docData.sheets[0] ? docData.sheets[0].layers : [],
    };
  }

  return {
    load,
    fit,
    setSheet: (idx) => {
      if (!docData || !docData.sheets[idx]) return;
      activeSheetIdx = idx;
      layerVisibility = new Map();
      docData.sheets[idx].layers.forEach((l) => layerVisibility.set(l.name, true));
      buildPathBuckets();
      fit();
      return docData.sheets[idx].layers;
    },
    setLayerVisible: (name, visible) => {
      layerVisibility.set(name, visible);
      draw();
    },
    setAllLayers: (visible) => {
      if (!docData || !docData.sheets[activeSheetIdx]) return;
      docData.sheets[activeSheetIdx].layers.forEach((l) => layerVisibility.set(l.name, visible));
      draw();
    },
    setBgMode: (mode) => {
      bgMode = mode === 'light' ? 'light' : 'dark';
      applyBg();
      draw();
    },
    setAnnotations: (list) => {
      annotations = list || [];
      renderOverlay();
    },
    onPinSelect: (cb) => {
      onPinSelectCallback = cb;
    },
    focusAnnotation: (ann) => {
      if (!ann || !ann.anchor_data || ann.anchor_data.space !== 'world') return;
      const targetSheet = ann.anchor_data.sheet || 'Model';
      if (docData && docData.sheets) {
        const sIdx = docData.sheets.findIndex((s) => s.name === targetSheet);
        if (sIdx >= 0 && sIdx !== activeSheetIdx) {
          activeSheetIdx = sIdx;
          buildPathBuckets();
        }
      }
      cam.cx = ann.anchor_data.x;
      cam.cy = ann.anchor_data.y;
      draw();
    },
    enterPinMode: (tool, cb) => {
      toolMode = tool || 'pin';
      toolCallback = cb;
      canvas.style.cursor = 'crosshair';
    },
    exitPinMode: () => {
      toolMode = null;
      toolCallback = null;
      drawStartWorld = null;
      drawPoints = [];
      canvas.style.cursor = 'grab';
      renderOverlay();
    },
    setTheme: () => {},
    dispose: () => {
      disposed = true;
      resizeObs.disconnect();
      canvas.removeEventListener('wheel', onWheel);
      canvas.removeEventListener('pointerdown', onPointerDown);
      canvas.removeEventListener('pointermove', onPointerMove);
      canvas.removeEventListener('pointerup', onPointerUp);
    },
  };
}
