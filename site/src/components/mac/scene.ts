import {
  ACESFilmicToneMapping, BoxGeometry, BufferGeometry, CanvasTexture, Color, CylinderGeometry, DirectionalLight, DoubleSide, ExtrudeGeometry, Group, InstancedMesh, MathUtils, Matrix4, Mesh,
  MeshBasicMaterial, MeshPhysicalMaterial, MeshStandardMaterial, NoBlending, PerspectiveCamera, PlaneGeometry, PMREMGenerator, Quaternion, RectAreaLight, Scene, Shape, ShapeGeometry, SRGBColorSpace, Vector3, WebGLRenderer,
} from "three";
import { CSS3DObject, CSS3DRenderer } from "three/examples/jsm/renderers/CSS3DRenderer.js";
import { RectAreaLightUniformsLib } from "three/examples/jsm/lights/RectAreaLightUniformsLib.js";
import { RoundedBoxGeometry } from "three/examples/jsm/geometries/RoundedBoxGeometry.js";

/** The canvas is this much larger than the laptop needs, so a turned corner is never cut. */
export const ROOM = 1.36;
/** Laptop measures in centimetres, close to a 14 inch notebook. */
const W = 31.3, D = 22.1, BASE = 0.95, LID = 0.42, R = 1.15;
export const SCREEN = { w: 1240, h: 805 };
const SW = 30.2, SH = (SW * SCREEN.h) / SCREEN.w;

function rounded(w: number, h: number, r: number) {
  const s = new Shape(), x = -w / 2, y = -h / 2;
  s.moveTo(x + r, y).lineTo(x + w - r, y).absarc(x + w - r, y + r, r, -Math.PI / 2, 0, false)
    .lineTo(x + w, y + h - r).absarc(x + w - r, y + h - r, r, 0, Math.PI / 2, false)
    .lineTo(x + r, y + h).absarc(x + r, y + h - r, r, Math.PI / 2, Math.PI, false)
    .lineTo(x, y + r).absarc(x + r, y + r, r, Math.PI, Math.PI * 1.5, false);
  return s;
}
/** A rounded slab, lying flat, its top at y = 0. */
function slab(w: number, d: number, h: number, r: number, bevel: number) {
  const g = new ExtrudeGeometry(rounded(w - bevel * 2, d - bevel * 2, r - bevel), { depth: h - bevel * 2, bevelEnabled: true, bevelThickness: bevel, bevelSize: bevel, bevelSegments: 5, curveSegments: 20 });
  g.rotateX(-Math.PI / 2);
  g.translate(0, -h + bevel, 0);
  return g;
}

type Key = { x: number; z: number; w: number; d: number; t: string; small?: boolean };
/** The rows of a US keyboard, as widths in key units. */
function keyboard(): Key[] {
  const unit = 1.905, gap = 0.27, out: Key[] = [], left = -13.85, full = 27.7;
  const row = (z: number, d: number, keys: [string, number][]) => {
    const total = keys.reduce((a, k) => a + k[1], 0);
    let x = left;
    for (const [t, u] of keys) {
      const w = (u / total) * full;
      out.push({ x: x + w / 2, z, w: w - gap, d, t, small: t.length > 1 });
      x += w;
    }
  };
  const chars = (s: string): [string, number][] => [...s].map((c) => [c, 1]);
  row(0.55, 1.5, [["esc", 1.5], ...Array.from({ length: 12 }, (_, i): [string, number] => [`F${i + 1}`, 1]), ["", 1]]);
  row(0.55 + unit, 1.62, [...chars("`1234567890-="), ["delete", 1.5]]);
  row(0.55 + unit * 2, 1.62, [["tab", 1.5], ...chars("QWERTYUIOP[]\\")]);
  row(0.55 + unit * 3, 1.62, [["caps", 1.78], ...chars("ASDFGHJKL;'"), ["return", 1.78]]);
  row(0.55 + unit * 4, 1.62, [["shift", 2.32], ...chars("ZXCVBNM,./"), ["shift", 2.32]]);
  row(0.55 + unit * 5, 1.62, [["fn", 1], ["⌃", 1], ["⌥", 1], ["⌘", 1.25], ["", 5.05], ["⌘", 1.25], ["⌥", 1], ["◀", 0.95], ["▲▼", 0.95], ["▶", 0.95]]);
  return out;
}

function legends(keys: Key[], w: number, d: number) {
  const px = 74, c = document.createElement("canvas");
  c.width = w * px; c.height = d * px;
  const g = c.getContext("2d")!;
  g.fillStyle = "rgba(226,238,255,.92)"; g.textAlign = "center"; g.textBaseline = "middle";
  for (const k of keys) {
    g.font = `${k.small ? 500 : 400} ${k.small ? 30 : 52}px -apple-system, system-ui, sans-serif`;
    g.fillText(k.t, (k.x + w / 2) * px, k.z * px);
  }
  // Speaker holes on both sides of the keys.
  g.fillStyle = "rgba(0,0,0,.7)";
  for (const side of [0.32, w - 1.02]) for (let x = 0; x < 4; x++) for (let y = 0; y < 62; y++) { g.beginPath(); g.arc((side + x * 0.2) * px, (0.2 + y * 0.176 + (x % 2) * 0.088) * px, 4.4, 0, 7); g.fill(); }
  const t = new CanvasTexture(c);
  t.colorSpace = SRGBColorSpace; t.anisotropy = 8;
  return t;
}

/** The room the metal reflects: soft boxes of cool light, one warm. */
function room(renderer: WebGLRenderer) {
  const s = new Scene();
  s.background = new Color(0x1b2536);
  const box = (x: number, y: number, z: number, w: number, h: number, color: number, power: number) => {
    const m = new Mesh(new PlaneGeometry(w, h), new MeshBasicMaterial({ color: new Color(color).multiplyScalar(power), side: DoubleSide }));
    m.position.set(x, y, z); m.lookAt(0, 0, 0); s.add(m);
  };
  box(0, 9, 1, 14, 5, 0xcfe4ff, 6); box(-10, 3, 3, 4, 9, 0x5aa0ff, 7); box(10, 4, 2, 4, 9, 0x9cc8ff, 5); box(0, 2, 11, 12, 2, 0x6f9fe6, 3); box(0, 5, -10, 16, 8, 0xbcd6ff, 5.5); box(9, 1, -7, 4, 3, 0xff9a78, 1.6);
  const p = new PMREMGenerator(renderer), map = p.fromScene(s, 0.03).texture;
  p.dispose();
  return map;
}

export type Laptop = { size: () => void; set: (yaw: number, pitch: number, open: number) => void; dispose: () => void };

/** Builds the laptop into `host`. `page` is real HTML, laid on the screen and still clickable. */
export function laptop(host: HTMLElement, page: HTMLElement): Laptop {
  const renderer = new WebGLRenderer({ alpha: true, antialias: true, powerPreference: "high-performance" });
  renderer.toneMapping = ACESFilmicToneMapping; renderer.setClearColor(0, 0);
  const css = new CSS3DRenderer();
  for (const el of [css.domElement, renderer.domElement]) { el.style.position = "absolute"; el.style.inset = "0"; host.append(el); }
  // The picture lies above the page and has a hole where the screen is, so metal can still pass in front of it.
  renderer.domElement.style.pointerEvents = "none";

  const scene = new Scene(), camera = new PerspectiveCamera(24, 1, 20, 260);
  scene.environment = room(renderer); scene.environmentIntensity = 0.85;
  const metal = new MeshPhysicalMaterial({ color: 0x656c79, metalness: 0.9, roughness: 0.42, clearcoat: 0.15, clearcoatRoughness: 0.5 });
  const dark = new MeshStandardMaterial({ color: 0x07080a, metalness: 0.2, roughness: 0.55 });
  const glass = new MeshPhysicalMaterial({ color: 0x020203, metalness: 0, roughness: 0.12, clearcoat: 1, clearcoatRoughness: 0.06 });
  const garbage: { dispose: () => void }[] = [metal, dark, glass];
  const mesh = (g: BufferGeometry, m: MeshStandardMaterial | MeshBasicMaterial | MeshPhysicalMaterial, parent: Group, x = 0, y = 0, z = 0) => {
    const o = new Mesh(g, m); o.position.set(x, y, z); parent.add(o); garbage.push(g, m); return o;
  };

  const body = new Group(), lid = new Group();
  scene.add(body);
  mesh(slab(W, D, BASE, R, 0.16), metal, body);
  // Keyboard: a dark well with a key for every key.
  const KW = 30.1, KD = 11.35, top = -D / 2 + 1.55;
  const well = mesh(new ShapeGeometry(rounded(28.1, KD, 0.5), 10), dark, body, 0, 0.012, top + KD / 2 - 0.2);
  well.rotation.x = -Math.PI / 2;
  const keys = keyboard(), cap = new RoundedBoxGeometry(1, 0.16, 1, 3, 0.05);
  const caps = new InstancedMesh(cap, new MeshStandardMaterial({ color: 0x111216, metalness: 0.05, roughness: 0.62 }), keys.length), m4 = new Matrix4();
  keys.forEach((k, i) => caps.setMatrixAt(i, m4.compose(new Vector3(k.x, 0.07, top + k.z), new Quaternion(), new Vector3(k.w, 1, k.d))));
  body.add(caps); garbage.push(cap, caps.material as MeshStandardMaterial);
  const map = legends(keys, KW, KD);
  const text = mesh(new PlaneGeometry(KW, KD), new MeshBasicMaterial({ map, transparent: true, depthWrite: false, toneMapped: false }), body, 0, 0.158, top + KD / 2);
  text.rotation.x = -Math.PI / 2; garbage.push(map);
  // Trackpad, with a hair of shadow around it.
  const pad = mesh(new ShapeGeometry(rounded(13.1, 7.9, 0.45), 10), new MeshPhysicalMaterial({ color: 0x5d6471, metalness: 0.85, roughness: 0.34 }), body, 0, 0.02, D / 2 - 4.45);
  const rim = mesh(new ShapeGeometry(rounded(13.22, 8.02, 0.5), 10), dark, body, 0, 0.011, D / 2 - 4.45);
  pad.rotation.x = rim.rotation.x = -Math.PI / 2;
  mesh(new BoxGeometry(4.2, 0.12, 0.5), dark, body, 0, -0.03, D / 2 - 0.16);
  const hinge = mesh(new CylinderGeometry(0.34, 0.34, 25, 20), dark, body, 0, -0.12, -D / 2 + 0.22);
  hinge.rotation.z = Math.PI / 2;

  // Lid. Built closed, face down, turning on the hinge.
  lid.position.set(0, 0.06, -D / 2 + 0.3); body.add(lid);
  const LD = D - 0.35, front = new Group();
  const shell = mesh(slab(W, LD, LID, R, 0.12), metal, lid, 0, LID, LD / 2 - 0.05);
  shell.renderOrder = 0;
  front.position.set(0, -0.004, LD / 2 - 0.05); front.rotation.x = Math.PI / 2; lid.add(front);
  // In `front`, x is right, y points away from the hinge, z leaves the glass.
  front.scale.y = 1;
  const face = mesh(new ShapeGeometry(rounded(W - 0.22, LD - 0.22, R - 0.1), 20), glass, front, 0, 0, 0.004);
  face.material.side = DoubleSide;
  const hole = mesh(new ShapeGeometry(rounded(SW, SH, 0.55), 16), new MeshBasicMaterial({ color: 0, opacity: 0, blending: NoBlending, side: DoubleSide }), front, 0, 0.42, 0.05);
  // The notch belongs to the glass, above the page.
  const nw = 3.7, nh = 0.7, lip = 0.3, notch = mesh(new ShapeGeometry(rounded(nw, nh + lip, 0.24), 10), new MeshBasicMaterial({ color: 0x000000, side: DoubleSide }), front, 0, 0.42 + SH / 2 + (lip - nh) / 2, 0.09);
  notch.renderOrder = 2; hole.renderOrder = 1;
  // The mark on the back, cut from brighter metal.
  const shine = new MeshPhysicalMaterial({ color: 0xc9d6ea, metalness: 1, roughness: 0.16, side: DoubleSide }), thin = new MeshPhysicalMaterial({ color: 0x7f8da6, metalness: 1, roughness: 0.2, side: DoubleSide });
  const part = (a: number, b: number, from: number, r = 2.1) => { const s = new Shape(); s.absarc(0, 0, r, a, b, false); s.closePath(); const g = new ShapeGeometry(s, 40); g.translate(from, 0, 0); return g; };
  const cut = Math.acos(0.2), cut2 = Math.acos(0.46);
  for (const [g, m] of [[part(cut, Math.PI * 2 - cut, 0), shine], [part(-cut2, cut2, 0), thin]] as const) { const o = mesh(g, m, lid, 0, LID + 0.006, LD / 2); o.rotation.x = -Math.PI / 2; o.rotation.z = Math.PI; }

  const screen = new CSS3DObject(page);
  screen.scale.setScalar(SW / SCREEN.w); screen.position.copy(hole.position); front.add(screen);
  page.style.backfaceVisibility = "hidden";

  const key = new DirectionalLight(0xbfdcff, 1.5), back = new DirectionalLight(0x4a86ff, 1.6)
  key.position.set(-12, 24, 18); back.position.set(14, 10, -20);
  // The screen lights the keys and the metal below it.
  RectAreaLightUniformsLib.init();
  const glow = new RectAreaLight(0x4f97f0, 0, SW, SH);
  glow.position.set(0, 0.42, 0.05); glow.rotation.y = Math.PI; front.add(glow); scene.add(key, back);

  let state = { yaw: 0, pitch: 0.2, open: 0 };
  const draw = () => {
    const a = MathUtils.lerp(0.01, 1.9, state.open);
    lid.rotation.x = -a;
    glow.intensity = 2.4 * Math.max(0, state.open - 0.15);
    body.rotation.y = state.yaw;
    const dist = camera.userData.dist as number, p = state.pitch;
    camera.position.set(0, 5.4 + Math.sin(p) * dist, Math.cos(p) * dist);
    camera.lookAt(0, 6.6, 0);
    page.style.visibility = state.open > 0.12 ? "visible" : "hidden";
    renderer.render(scene, camera); css.render(scene, camera);
  };
  const size = () => {
    const w = host.clientWidth, h = host.clientHeight;
    if (!w || !h) return;
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2)); renderer.setSize(w, h); css.setSize(w, h);
    camera.aspect = w / h;
    // Fit the laptop by whichever side is tighter.
    const half = Math.tan(MathUtils.degToRad(camera.fov / 2)) / ROOM;
    camera.userData.dist = Math.max(25.5 / 2 / half, 37 / 2 / (half * camera.aspect)) + 5;
    camera.updateProjectionMatrix(); draw();
  };
  size();
  return {
    size,
    set: (yaw, pitch, open) => { state = { yaw, pitch, open }; draw(); },
    dispose: () => { garbage.forEach((g) => g.dispose()); caps.dispose(); scene.environment?.dispose(); renderer.dispose(); renderer.domElement.remove(); css.domElement.remove(); },
  };
}
