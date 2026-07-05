import * as THREE from 'three';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';
import { FBXLoader } from 'three/examples/jsm/loaders/FBXLoader.js';

const viewport = document.getElementById('viewport');
const fileList = document.getElementById('file-list');
const searchInput = document.getElementById('search');
const loadingEl = document.getElementById('loading');
const currentFileEl = document.getElementById('current-file');
const btnPlay = document.getElementById('btn-play');
const speedInput = document.getElementById('speed');
const speedVal = document.getElementById('speed-val');
const loopCheckbox = document.getElementById('loop');

const scene = new THREE.Scene();
scene.background = new THREE.Color(0x0f1117);
scene.fog = new THREE.Fog(0x0f1117, 12, 28);

const camera = new THREE.PerspectiveCamera(45, 1, 0.01, 200);
camera.position.set(2.5, 1.6, 3.5);

const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
viewport.appendChild(renderer.domElement);

const controls = new OrbitControls(camera, renderer.domElement);
controls.enableDamping = true;
controls.target.set(0, 0.9, 0);

const hemi = new THREE.HemisphereLight(0xddeeff, 0x334455, 1.1);
scene.add(hemi);

const keyLight = new THREE.DirectionalLight(0xffffff, 1.4);
keyLight.position.set(4, 8, 3);
keyLight.castShadow = true;
keyLight.shadow.mapSize.set(1024, 1024);
scene.add(keyLight);

const fillLight = new THREE.DirectionalLight(0x8899bb, 0.35);
fillLight.position.set(-3, 2, -2);
scene.add(fillLight);

const grid = new THREE.GridHelper(10, 20, 0x2a3142, 0x1c2230);
scene.add(grid);

const loader = new FBXLoader();
let currentModel = null;
let mixer = null;
let activeAction = null;
let selectedButton = null;
let files = [];

function groupFor(name) {
  const lower = name.toLowerCase();
  if (lower.includes('death')) return 'Death';
  if (lower.includes('jump')) return 'Jump';
  if (lower.includes('sprint')) return 'Sprint';
  if (lower.includes('run')) return 'Run';
  if (lower.includes('walk')) return 'Walk';
  if (lower.includes('crouch')) return 'Crouch';
  if (lower.includes('turn')) return 'Turn';
  if (lower.includes('idle')) return 'Idle';
  if (lower.includes('erika') || lower.includes('archer')) return 'Character';
  return 'Other';
}

function buildFileList(filter = '') {
  fileList.innerHTML = '';
  const query = filter.trim().toLowerCase();
  const filtered = files.filter((f) => f.toLowerCase().includes(query));

  const groups = new Map();
  for (const file of filtered) {
    const group = groupFor(file.replace('.fbx', ''));
    if (!groups.has(group)) groups.set(group, []);
    groups.get(group).push(file);
  }

  const order = ['Character', 'Idle', 'Walk', 'Run', 'Sprint', 'Jump', 'Crouch', 'Turn', 'Death', 'Other'];
  for (const group of order) {
    const items = groups.get(group);
    if (!items?.length) continue;

    const label = document.createElement('li');
    label.className = 'group-label';
    label.textContent = group;
    fileList.appendChild(label);

    for (const file of items) {
      const li = document.createElement('li');
      const btn = document.createElement('button');
      btn.textContent = file.replace('.fbx', '');
      btn.dataset.file = file;
      btn.addEventListener('click', () => loadFile(file, btn));
      li.appendChild(btn);
      fileList.appendChild(li);
    }
  }
}

function setLoading(show) {
  loadingEl.hidden = !show;
}

function disposeModel() {
  if (mixer) {
    mixer.stopAllAction();
    mixer = null;
  }
  activeAction = null;

  if (currentModel) {
    scene.remove(currentModel);
    currentModel.traverse((child) => {
      if (child.isMesh) {
        child.geometry?.dispose();
        if (Array.isArray(child.material)) {
          child.material.forEach((m) => m.dispose());
        } else {
          child.material?.dispose();
        }
      }
    });
    currentModel = null;
  }
}

function frameModel(object) {
  const box = new THREE.Box3().setFromObject(object);
  const size = box.getSize(new THREE.Vector3());
  const center = box.getCenter(new THREE.Vector3());

  object.position.sub(center);
  object.position.y += size.y / 2;

  const maxDim = Math.max(size.x, size.y, size.z);
  const dist = maxDim * 1.8;
  camera.position.set(dist * 0.7, dist * 0.45 + size.y * 0.3, dist);
  controls.target.set(0, size.y * 0.45, 0);
  controls.update();
}

function setupAnimations(object) {
  if (!object.animations.length) {
    mixer = null;
    activeAction = null;
    btnPlay.disabled = true;
    btnPlay.textContent = '—';
    return;
  }

  mixer = new THREE.AnimationMixer(object);
  activeAction = mixer.clipAction(object.animations[0]);
  activeAction.setLoop(loopCheckbox.checked ? THREE.LoopRepeat : THREE.LoopOnce);
  activeAction.clampWhenFinished = true;
  activeAction.play();
  btnPlay.disabled = false;
  btnPlay.textContent = '⏸';
}

async function loadFile(filename, button) {
  if (selectedButton) selectedButton.classList.remove('active');
  selectedButton = button;
  button.classList.add('active');

  currentFileEl.textContent = filename.replace('.fbx', '');
  setLoading(true);
  disposeModel();

  try {
    const url = `/fbx/${encodeURIComponent(filename)}`;
    const object = await loader.loadAsync(url);

    object.traverse((child) => {
      if (child.isMesh) {
        child.castShadow = true;
        child.receiveShadow = true;
      }
    });

    scene.add(object);
    currentModel = object;
    frameModel(object);
    setupAnimations(object);
  } catch (err) {
    console.error('Failed to load FBX:', err);
    currentFileEl.textContent = `Failed: ${filename}`;
  } finally {
    setLoading(false);
  }
}

btnPlay.addEventListener('click', () => {
  if (!activeAction) return;
  if (activeAction.isRunning()) {
    activeAction.paused = true;
    btnPlay.textContent = '▶';
  } else {
    activeAction.paused = false;
    btnPlay.textContent = '⏸';
  }
});

speedInput.addEventListener('input', () => {
  const speed = parseFloat(speedInput.value);
  speedVal.textContent = `${speed.toFixed(1)}×`;
  if (mixer) mixer.timeScale = speed;
});

loopCheckbox.addEventListener('change', () => {
  if (!activeAction) return;
  activeAction.setLoop(loopCheckbox.checked ? THREE.LoopRepeat : THREE.LoopOnce);
});

searchInput.addEventListener('input', () => buildFileList(searchInput.value));

function resize() {
  const w = viewport.clientWidth;
  const h = viewport.clientHeight;
  camera.aspect = w / h;
  camera.updateProjectionMatrix();
  renderer.setSize(w, h);
}

const clock = new THREE.Clock();

function animate() {
  requestAnimationFrame(animate);
  const delta = clock.getDelta();
  if (mixer) mixer.update(delta);
  controls.update();
  renderer.render(scene, camera);
}

async function init() {
  resize();
  window.addEventListener('resize', resize);

  const res = await fetch('/fbx-manifest.json');
  files = await res.json();
  buildFileList();

  const defaultFile = files.find((f) => f.toLowerCase().includes('idle.fbx')) ?? files[0];
  const defaultBtn = fileList.querySelector(`button[data-file="${CSS.escape(defaultFile)}"]`);
  if (defaultBtn) await loadFile(defaultFile, defaultBtn);

  animate();
}

init();
