// Renders world.json (parts dumped from the real WorldService build) with three.js.
function build(world) {
  const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
  renderer.setPixelRatio(window.devicePixelRatio);
  renderer.setSize(window.innerWidth, window.innerHeight);
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.05;
  document.body.appendChild(renderer.domElement);
  const scene = new THREE.Scene();
  scene.background = new THREE.Color('#bfe3f5');
  scene.fog = new THREE.Fog('#d9eef7', 220, 520);
  scene.add(new THREE.HemisphereLight('#eaf6ff', '#c7d9a8', 1.1));
  const sun = new THREE.DirectionalLight('#fff3df', 2.4);
  sun.position.set(-120, 160, 90);
  sun.castShadow = true;
  sun.shadow.mapSize.set(4096, 4096);
  const sc = sun.shadow.camera; sc.left = -200; sc.right = 200; sc.top = 200; sc.bottom = -200; sc.far = 600;
  sun.shadow.bias = -0.0004;
  scene.add(sun);

  const faceDir = {
    Front: [0, 0, -1, 0, Math.PI, 0], Back: [0, 0, 1, 0, 0, 0], Right: [1, 0, 0, 0, Math.PI / 2, 0],
    Left: [-1, 0, 0, 0, -Math.PI / 2, 0], Top: [0, 1, 0, -Math.PI / 2, 0, 0], Bottom: [0, -1, 0, Math.PI / 2, 0, 0],
  };
  function textTexture(t, w, h) {
    const scale = 64, c = document.createElement('canvas');
    c.width = Math.max(64, Math.round(w * scale)); c.height = Math.max(32, Math.round(h * scale));
    const g = c.getContext('2d');
    if (t.bgT < 0.99) { g.globalAlpha = 1 - t.bgT; g.fillStyle = t.bg; g.fillRect(0, 0, c.width, c.height); g.globalAlpha = 1; }
    g.fillStyle = t.color; g.textAlign = 'center'; g.textBaseline = 'middle';
    const lines = t.text.split('\n');
    let size = Math.min(c.height * 0.6, c.height * 0.8 / lines.length);
    const font = s => `bold ${s}px "DejaVu Sans", sans-serif`;
    g.font = font(size);
    while (Math.max(...lines.map(l => g.measureText(l).width)) > c.width * 0.9 && size > 8) { size *= 0.9; g.font = font(size); }
    lines.forEach((l, i) => g.fillText(l, c.width / 2, c.height / 2 + (i - (lines.length - 1) / 2) * size * 1.2));
    const tex = new THREE.CanvasTexture(c); tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = 8;
    return tex;
  }
  const geoCache = {};
  for (const p of world.parts) {
    const [x, y, z] = p.sz;
    let geo;
    if (p.s === 'Ball') { const d = Math.min(x, y, z); geo = new THREE.SphereGeometry(d / 2, 24, 16); }
    else if (p.s === 'Cylinder') { const d = Math.min(y, z); geo = new THREE.CylinderGeometry(d / 2, d / 2, x, 28); geo.rotateZ(Math.PI / 2); }
    else geo = new THREE.BoxGeometry(x, y, z);
    const mat = new THREE.MeshStandardMaterial({ color: new THREE.Color(p.c), roughness: 0.75, metalness: 0 });
    if (p.m === 'Wood' || p.m === 'WoodPlanks') mat.roughness = 0.9;
    if (p.m === 'Grass' || p.m === 'Plaster' || p.m === 'Fabric') mat.roughness = 1;
    if (p.m === 'SmoothPlastic' || p.m === 'Marble') mat.roughness = 0.5;
    if (p.m === 'Metal') { mat.metalness = 0.6; mat.roughness = 0.4; }
    if (p.m === 'Neon') { mat.emissive = new THREE.Color(p.c); mat.emissiveIntensity = 1.6; }
    if (p.m === 'Glass') { mat.transparent = true; mat.opacity = Math.min(0.55, 1 - p.t); mat.roughness = 0.1; }
    if (p.t > 0.02) { mat.transparent = true; mat.opacity = Math.min(mat.opacity, 1 - p.t); }
    const mesh = new THREE.Mesh(geo, mat);
    const r = p.r;
    const m = new THREE.Matrix4().set(r[0], r[1], r[2], p.p[0], r[3], r[4], r[5], p.p[1], r[6], r[7], r[8], p.p[2], 0, 0, 0, 1);
    mesh.applyMatrix4(m);
    mesh.castShadow = p.t < 0.5 && p.m !== 'Neon'; mesh.receiveShadow = true;
    scene.add(mesh);
    for (const t of p.tx) {
      const f = faceDir[t.face] || faceDir.Front;
      const w = (t.face === 'Left' || t.face === 'Right') ? z : x;
      const h = (t.face === 'Top' || t.face === 'Bottom') ? z : y;
      const plane = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshBasicMaterial({ map: textTexture(t, w, h), transparent: true }));
      plane.position.set(f[0] * (x / 2 + 0.02), f[1] * (y / 2 + 0.02), f[2] * (z / 2 + 0.02));
      plane.rotation.set(f[3], f[4], f[5]);
      mesh.add(plane);
    }
  }
  const camera = new THREE.PerspectiveCamera(55, window.innerWidth / window.innerHeight, 0.5, 1500);
  window.shot = (pos, target, fov) => {
    camera.fov = fov || 55; camera.updateProjectionMatrix();
    camera.position.set(...pos); camera.lookAt(...target);
    renderer.render(scene, camera);
  };
  window.ready = true;
}
