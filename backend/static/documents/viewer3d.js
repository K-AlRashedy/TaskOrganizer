import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { STLLoader } from 'three/addons/loaders/STLLoader.js';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';

let _occtPromise = null;
function loadOcct(jsUrl, wasmUrl) {
  if (window.occtimportjs) {
    return window.occtimportjs({ locateFile: () => wasmUrl });
  }
  if (!_occtPromise) {
    _occtPromise = new Promise((resolve, reject) => {
      const s = document.createElement('script');
      s.src = jsUrl;
      s.onload = () => {
        if (window.occtimportjs) {
          window.occtimportjs({ locateFile: () => wasmUrl }).then(resolve, reject);
        } else {
          reject(new Error('occtimportjs failed to initialize'));
        }
      };
      s.onerror = () => reject(new Error('Failed to load occt-import-js.js'));
      document.head.appendChild(s);
    });
  }
  return _occtPromise;
}

export function create3DViewer(container, overlayLayer, config) {
  const renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.05;
  renderer.localClippingEnabled = true;
  renderer.domElement.style.display = 'block';
  renderer.domElement.style.width = '100%';
  renderer.domElement.style.height = '100%';
  container.innerHTML = '';
  container.appendChild(renderer.domElement);

  const scene = new THREE.Scene();
  const pmrem = new THREE.PMREMGenerator(renderer);
  const envTex = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
  scene.environment = envTex;

  const hemi = new THREE.HemisphereLight(0xffffff, 0x475569, 0.75);
  scene.add(hemi);
  const keyLight = new THREE.DirectionalLight(0xffffff, 1.15);
  keyLight.position.set(10, 18, 14);
  scene.add(keyLight);
  const fillLight = new THREE.DirectionalLight(0xdbeafe, 0.5);
  fillLight.position.set(-14, -8, -10);
  scene.add(fillLight);

  const camera = new THREE.PerspectiveCamera(42, 1, 0.01, 10000);
  const controls = new OrbitControls(camera, renderer.domElement);
  controls.enableDamping = true;
  controls.dampingFactor = 0.08;

  const raycaster = new THREE.Raycaster();
  const pointerDownPos = new THREE.Vector2();

  let modelRoot = null;
  let meshes = [];
  let edgeLines = [];
  let partsList = [];
  let modelCenter = new THREE.Vector3();
  let modelRadius = 10;
  let bbox = new THREE.Box3();
  let displayMode = 'shaded_edges';
  let sectionAxis = 'none';
  let sectionRatio = 0.5;
  let clipPlane = new THREE.Plane(new THREE.Vector3(-1, 0, 0), 0);
  let pinModeCallback = null;
  let annotations = [];
  let pinElements = new Map();
  let onPinSelectCallback = null;
  let tweenState = null;
  let disposed = false;
  let rafId = 0;

  function applyTheme(dark) {
    container.style.background = dark
      ? 'linear-gradient(180deg, #1f2937 0%, #111827 55%, #0b1120 100%)'
      : 'linear-gradient(180deg, #dfe7f1 0%, #f8fafc 55%, #ffffff 100%)';
    edgeLines.forEach((line) => {
      line.material.color.setHex(dark ? 0x0f172a : 0x1e293b);
    });
  }
  applyTheme(document.documentElement.classList.contains('dark'));

  function resize() {
    if (disposed) return;
    const w = Math.max(container.clientWidth, 10);
    const h = Math.max(container.clientHeight, 10);
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
    renderer.setSize(w, h, false);
  }
  const resizeObs = new ResizeObserver(resize);
  resizeObs.observe(container);
  resize();

  function clearModel() {
    if (modelRoot) {
      scene.remove(modelRoot);
      modelRoot.traverse((obj) => {
        if (obj.geometry) obj.geometry.dispose();
        if (obj.material) {
          if (Array.isArray(obj.material)) obj.material.forEach((m) => m.dispose());
          else obj.material.dispose();
        }
      });
    }
    modelRoot = null;
    meshes = [];
    edgeLines = [];
    partsList = [];
  }

  function buildEdgesForMeshes(force) {
    if (edgeLines.length > 0) return;
    let totalTris = 0;
    for (const m of meshes) {
      const idx = m.geometry.index;
      totalTris += idx ? idx.count / 3 : m.geometry.attributes.position.count / 3;
    }
    if (!force && totalTris > 1500000) {
      displayMode = 'shaded';
      return;
    }
    const edgeMat = new THREE.LineBasicMaterial({
      color: document.documentElement.classList.contains('dark') ? 0x0f172a : 0x1e293b,
      transparent: true,
      opacity: 0.72,
    });
    for (const m of meshes) {
      const eg = new THREE.EdgesGeometry(m.geometry, 25);
      const seg = new THREE.LineSegments(eg, edgeMat.clone());
      seg.raycast = () => {};
      m.add(seg);
      edgeLines.push(seg);
    }
  }

  function applyDisplayMode(mode) {
    displayMode = mode;
    if (mode === 'shaded_edges') {
      buildEdgesForMeshes(true);
    }
    for (const line of edgeLines) {
      line.visible = mode === 'shaded_edges';
    }
    for (const m of meshes) {
      const mats = Array.isArray(m.material) ? m.material : [m.material];
      for (const mat of mats) {
        mat.wireframe = mode === 'wireframe';
        if (mode === 'xray') {
          mat.transparent = true;
          mat.opacity = 0.32;
          mat.depthWrite = false;
        } else {
          mat.transparent = mat.userData._origTransparent || false;
          mat.opacity = mat.userData._origOpacity ?? 1.0;
          mat.depthWrite = true;
        }
        mat.needsUpdate = true;
      }
    }
  }

  function updateClipping() {
    if (sectionAxis === 'none') {
      renderer.localClippingEnabled = false;
      for (const m of meshes) {
        const mats = Array.isArray(m.material) ? m.material : [m.material];
        mats.forEach((mat) => {
          mat.clippingPlanes = [];
          mat.needsUpdate = true;
        });
      }
      edgeLines.forEach((line) => {
        line.material.clippingPlanes = [];
        line.material.needsUpdate = true;
      });
      return;
    }
    renderer.localClippingEnabled = true;
    const min = bbox.min;
    const max = bbox.max;
    const normal = new THREE.Vector3();
    let val = 0;
    if (sectionAxis === 'x') {
      normal.set(-1, 0, 0);
      val = THREE.MathUtils.lerp(min.x, max.x, sectionRatio);
    } else if (sectionAxis === 'y') {
      normal.set(0, -1, 0);
      val = THREE.MathUtils.lerp(min.y, max.y, sectionRatio);
    } else {
      normal.set(0, 0, -1);
      val = THREE.MathUtils.lerp(min.z, max.z, sectionRatio);
    }
    clipPlane.set(normal, val);
    for (const m of meshes) {
      const mats = Array.isArray(m.material) ? m.material : [m.material];
      mats.forEach((mat) => {
        mat.clippingPlanes = [clipPlane];
        mat.side = THREE.DoubleSide;
        mat.needsUpdate = true;
      });
    }
    edgeLines.forEach((line) => {
      line.material.clippingPlanes = [clipPlane];
      line.material.needsUpdate = true;
    });
  }

  function tweenCamera(targetPos, targetLook) {
    tweenState = {
      startPos: camera.position.clone(),
      endPos: targetPos.clone(),
      startTarget: controls.target.clone(),
      endTarget: targetLook.clone(),
      t0: performance.now(),
      dur: 280,
    };
  }

  function setView(preset, immediate = false) {
    const dist = modelRadius * 2.45;
    const dirs = {
      iso: new THREE.Vector3(1, 0.8, 1).normalize(),
      front: new THREE.Vector3(0, 0, 1),
      top: new THREE.Vector3(0, 1, 0.001).normalize(),
      right: new THREE.Vector3(1, 0, 0),
    };
    const dir = dirs[preset] || dirs.iso;
    const pos = modelCenter.clone().addScaledVector(dir, dist);
    if (immediate) {
      camera.position.copy(pos);
      controls.target.copy(modelCenter);
      controls.update();
    } else {
      tweenCamera(pos, modelCenter);
    }
  }

  async function load(url, format) {
    clearModel();
    const fmt = (format || '').toUpperCase();
    let root = new THREE.Group();

    if (fmt === 'GLB') {
      const loader = new GLTFLoader();
      const gltf = await loader.loadAsync(url);
      root = gltf.scene || new THREE.Group();
    } else if (fmt === 'STL') {
      const loader = new STLLoader();
      const geom = await loader.loadAsync(url);
      geom.computeVertexNormals();
      const mat = new THREE.MeshStandardMaterial({
        color: 0xb8c4d0,
        metalness: 0.35,
        roughness: 0.42,
        side: THREE.DoubleSide,
      });
      const m = new THREE.Mesh(geom, mat);
      m.name = 'STL Body';
      root.add(m);
    } else if (fmt === 'STEP') {
      const occt = await loadOcct(config.urls.occtJs, config.urls.occtWasm);
      const resp = await fetch(url, { credentials: 'same-origin' });
      const buf = new Uint8Array(await resp.arrayBuffer());
      const res = occt.ReadStepFile(buf, null);
      if (!res || !res.success || !res.meshes || !res.meshes.length) {
        throw new Error('STEP file contains no displayable solid geometry.');
      }
      res.meshes.forEach((rm, idx) => {
        const geom = new THREE.BufferGeometry();
        geom.setAttribute('position', new THREE.Float32BufferAttribute(rm.attributes.position.array, 3));
        if (rm.attributes.normal) {
          geom.setAttribute('normal', new THREE.Float32BufferAttribute(rm.attributes.normal.array, 3));
        }
        if (rm.index) {
          geom.setIndex(Array.from(rm.index.array));
        }
        if (!rm.attributes.normal) geom.computeVertexNormals();
        const col = rm.color && rm.color.length >= 3
          ? new THREE.Color(rm.color[0], rm.color[1], rm.color[2])
          : new THREE.Color(0xcbd5e1);
        const mat = new THREE.MeshStandardMaterial({
          color: col,
          metalness: 0.25,
          roughness: 0.45,
          side: THREE.DoubleSide,
        });
        const mesh = new THREE.Mesh(geom, mat);
        mesh.name = rm.name || `Part ${idx + 1}`;
        root.add(mesh);
      });
    } else {
      throw new Error(`Unsupported 3D format: ${fmt}`);
    }

    modelRoot = root;
    scene.add(modelRoot);

    let partIdx = 0;
    modelRoot.traverse((obj) => {
      if (obj.isMesh) {
        partIdx += 1;
        const mats = Array.isArray(obj.material) ? obj.material : [obj.material];
        mats.forEach((mat) => {
          mat.userData._origTransparent = mat.transparent;
          mat.userData._origOpacity = mat.opacity;
          mat.side = THREE.DoubleSide;
        });
        obj.userData._partId = `part_${partIdx}`;
        meshes.push(obj);
        partsList.push({
          id: obj.userData._partId,
          name: obj.name || `Body ${partIdx}`,
          visible: true,
          mesh: obj,
        });
      }
    });

    bbox = new THREE.Box3().setFromObject(modelRoot);
    if (bbox.isEmpty()) {
      bbox.set(new THREE.Vector3(-1, -1, -1), new THREE.Vector3(1, 1, 1));
    }
    bbox.getCenter(modelCenter);
    const sphere = new THREE.Sphere();
    bbox.getBoundingSphere(sphere);
    modelRadius = Math.max(sphere.radius, 0.01);

    camera.near = Math.max(modelRadius * 0.002, 0.001);
    camera.far = Math.max(modelRadius * 250, 100);
    camera.updateProjectionMatrix();

    buildEdgesForMeshes(false);
    applyDisplayMode(displayMode);
    setView('iso', true);
    updateClipping();
    return { parts: partsList.map(({ id, name, visible }) => ({ id, name, visible })), displayMode };
  }

  function renderPins() {
    if (!overlayLayer) return;
    const w = container.clientWidth;
    const h = container.clientHeight;
    const visibleIds = new Set();

    for (const ann of annotations) {
      if (ann.anchor_type !== 'PIN_3D' || !ann.anchor_data || !ann.anchor_data.point) continue;
      visibleIds.add(ann.id);
      let el = pinElements.get(ann.id);
      if (!el) {
        el = document.createElement('button');
        el.type = 'button';
        el.className = 'cad-pin-badge';
        el.addEventListener('click', (e) => {
          e.stopPropagation();
          if (onPinSelectCallback) onPinSelectCallback(ann);
        });
        overlayLayer.appendChild(el);
        pinElements.set(ann.id, el);
      }
      el.textContent = `#${ann.pin_number}`;
      const isCR = ann.kind === 'CHANGE_REQUEST';
      const isResolved = ann.status === 'RESOLVED' || ann.status === 'VERIFIED';
      el.style.background = isResolved ? '#10b981' : isCR ? '#ef4444' : '#2563eb';
      el.style.opacity = isResolved ? '0.78' : '1';

      const pt = new THREE.Vector3(...ann.anchor_data.point);
      const projected = pt.clone().project(camera);
      if (projected.z > 1 || projected.z < -1) {
        el.style.display = 'none';
      } else {
        const sx = (projected.x * 0.5 + 0.5) * w;
        const sy = (-projected.y * 0.5 + 0.5) * h;
        el.style.display = 'inline-flex';
        el.style.transform = `translate(${sx}px, ${sy}px) translate(-50%, -50%)`;
      }
    }

    for (const [id, el] of pinElements.entries()) {
      if (!visibleIds.has(id)) {
        el.remove();
        pinElements.delete(id);
      }
    }
  }

  function onPointerDown(e) {
    pointerDownPos.set(e.clientX, e.clientY);
  }
  function onPointerUp(e) {
    if (!pinModeCallback) return;
    const dist = Math.hypot(e.clientX - pointerDownPos.x, e.clientY - pointerDownPos.y);
    if (dist > 6) return;
    const rect = renderer.domElement.getBoundingClientRect();
    const ndc = new THREE.Vector2(
      ((e.clientX - rect.left) / rect.width) * 2 - 1,
      -((e.clientY - rect.top) / rect.height) * 2 + 1
    );
    raycaster.setFromCamera(ndc, camera);
    const hits = raycaster.intersectObjects(meshes.filter((m) => m.visible), false);
    if (!hits.length) return;
    const hit = hits[0];
    const normal = hit.face ? hit.face.normal.clone().transformDirection(hit.object.matrixWorld) : new THREE.Vector3(0, 1, 0);
    const cb = pinModeCallback;
    pinModeCallback = null;
    renderer.domElement.style.cursor = 'grab';
    cb({
      anchor_type: 'PIN_3D',
      anchor_data: {
        point: [Number(hit.point.x.toFixed(4)), Number(hit.point.y.toFixed(4)), Number(hit.point.z.toFixed(4))],
        normal: [Number(normal.x.toFixed(4)), Number(normal.y.toFixed(4)), Number(normal.z.toFixed(4))],
        camera: {
          position: camera.position.toArray().map((n) => Number(n.toFixed(4))),
          target: controls.target.toArray().map((n) => Number(n.toFixed(4))),
        },
        part_name: hit.object.name || '',
      },
      screenX: e.clientX,
      screenY: e.clientY,
    });
  }

  renderer.domElement.addEventListener('pointerdown', onPointerDown);
  renderer.domElement.addEventListener('pointerup', onPointerUp);
  renderer.domElement.style.cursor = 'grab';

  function animate(now) {
    if (disposed) return;
    rafId = requestAnimationFrame(animate);
    if (tweenState) {
      const rawT = Math.min((now - tweenState.t0) / tweenState.dur, 1);
      const ease = 1 - Math.pow(1 - rawT, 3);
      camera.position.lerpVectors(tweenState.startPos, tweenState.endPos, ease);
      controls.target.lerpVectors(tweenState.startTarget, tweenState.endTarget, ease);
      if (rawT >= 1) tweenState = null;
    }
    controls.update();
    renderer.render(scene, camera);
    renderPins();
  }
  rafId = requestAnimationFrame(animate);

  return {
    load,
    setView,
    fit: () => setView('iso'),
    setDisplayMode: applyDisplayMode,
    setSection: (axis, ratio) => {
      sectionAxis = axis;
      sectionRatio = ratio;
      updateClipping();
    },
    togglePart: (id, visible) => {
      const p = partsList.find((item) => item.id === id);
      if (p) {
        p.visible = visible;
        p.mesh.visible = visible;
      }
    },
    setAnnotations: (list) => {
      annotations = list || [];
      renderPins();
    },
    onPinSelect: (cb) => {
      onPinSelectCallback = cb;
    },
    focusAnnotation: (ann) => {
      if (!ann || ann.anchor_type !== 'PIN_3D' || !ann.anchor_data) return;
      const ad = ann.anchor_data;
      if (ad.camera && ad.camera.position && ad.camera.target) {
        tweenCamera(new THREE.Vector3(...ad.camera.position), new THREE.Vector3(...ad.camera.target));
      } else if (ad.point) {
        const pt = new THREE.Vector3(...ad.point);
        const dir = camera.position.clone().sub(controls.target).normalize();
        tweenCamera(pt.clone().addScaledVector(dir, modelRadius * 1.4), pt);
      }
    },
    enterPinMode: (_tool, cb) => {
      pinModeCallback = cb;
      renderer.domElement.style.cursor = 'crosshair';
    },
    exitPinMode: () => {
      pinModeCallback = null;
      renderer.domElement.style.cursor = 'grab';
    },
    setTheme: applyTheme,
    dispose: () => {
      disposed = true;
      cancelAnimationFrame(rafId);
      resizeObs.disconnect();
      renderer.domElement.removeEventListener('pointerdown', onPointerDown);
      renderer.domElement.removeEventListener('pointerup', onPointerUp);
      clearModel();
      envTex.dispose();
      pmrem.dispose();
      controls.dispose();
      renderer.dispose();
      pinElements.forEach((el) => el.remove());
      pinElements.clear();
    },
  };
}
