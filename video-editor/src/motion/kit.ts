import * as THREE from 'three';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';
import { WEIGHT } from '../render/fonts';
import type { Font } from '../project/types';

export type Ctx = OffscreenCanvasRenderingContext2D;
export type ScreenPainter = (ctx: Ctx, w: number, h: number, t: number) => void;
export interface Graphic { setup?: () => void; draw: (ctx: Ctx, t: number) => void }

const clamp = (v: number, a = 0, b = 1) => Math.min(b, Math.max(a, v));
export const ease = {
  linear: (x: number) => clamp(x),
  out: (x: number) => 1 - (1 - clamp(x)) ** 4,
  in: (x: number) => clamp(x) ** 3,
  inOut: (x: number) => { x = clamp(x); return x < 0.5 ? 8 * x ** 4 : 1 - (-2 * x + 2) ** 4 / 2; },
  back: (x: number) => { x = clamp(x); return 1 + 2.4 * (x - 1) ** 3 + 1.4 * (x - 1) ** 2; },
  spring: (x: number) => { x = clamp(x); return x === 1 ? 1 : 1 - Math.exp(-6.5 * x) * Math.cos(11 * x); },
};
let gl: THREE.WebGLRenderer | null = null, room: THREE.Texture | null = null;
function renderer(w: number, h: number) {
  if (!gl) {
    gl = new THREE.WebGLRenderer({ canvas: new OffscreenCanvas(w, h) as unknown as HTMLCanvasElement, alpha: true, antialias: true });
    gl.toneMapping = THREE.ACESFilmicToneMapping; gl.setClearColor(0, 0);
    const pm = new THREE.PMREMGenerator(gl); room = pm.fromScene(new RoomEnvironment(), 0.04).texture; pm.dispose();
  }
  const c = gl.domElement; if (c.width !== w || c.height !== h) gl.setSize(w, h, false);
  return gl;
}
function rounded(w: number, h: number, r: number) {
  const s = new THREE.Shape(), x = -w / 2, y = -h / 2;
  s.moveTo(x + r, y); s.lineTo(x + w - r, y); s.absarc(x + w - r, y + r, r, -Math.PI / 2, 0); s.lineTo(x + w, y + h - r); s.absarc(x + w - r, y + h - r, r, 0, Math.PI / 2);
  s.lineTo(x + r, y + h); s.absarc(x + r, y + h - r, r, Math.PI / 2, Math.PI); s.lineTo(x, y + r); s.absarc(x + r, y + r, r, Math.PI, Math.PI * 1.5);
  return s;
}
/** Everything a motion graphic may use. The same object is documented to Claude in src/ai/prompts.ts. */
export function makeKit(w: number, h: number, dur: number, params: Record<string, string>) {
  let px = 1, stage: { scene: THREE.Scene; camera: THREE.PerspectiveCamera } | null = null;
  const u = Math.min(w, h) / 1080;
  const kit = {
    THREE, w, h, dur, u, params, ease, clamp,
    lerp: (a: number, b: number, x: number) => a + (b - a) * x,
    /** 0 before a, 1 after b, eased in between. */
    prog: (t: number, a: number, b: number, e: (x: number) => number = ease.out) => e(clamp((t - a) / (b - a || 1e-6))),
    rand: (seed: number) => { const x = Math.sin(seed * 127.1 + 311.7) * 43758.5453; return x - Math.floor(x); },
    font: (name: Font, size: number, weight?: number) => `${weight ?? WEIGHT[name] ?? 700} ${size}px "${name}", "Inter", sans-serif`,
    /** Largest size up to `size` at which the text fits in maxW. Sets ctx.font too. */
    fit: (ctx: Ctx, text: string, maxW: number, size: number, name: Font = 'Inter', weight?: number) => {
      ctx.font = kit.font(name, size, weight); const m = ctx.measureText(text).width, s = m > maxW ? (size * maxW) / m : size;
      ctx.font = kit.font(name, s, weight); return s;
    },
    stage: () => {
      if (stage) return stage;
      renderer(w, h); const scene = new THREE.Scene(); scene.environment = room;
      const camera = new THREE.PerspectiveCamera(32, w / h, 0.1, 100); camera.position.z = 12;
      const key = new THREE.DirectionalLight(0xffffff, 2.2); key.position.set(3, 5, 6); scene.add(key);
      return (stage = { scene, camera });
    },
    /** Draws the 3D stage onto the 2D canvas. */
    render3D: (ctx: Ctx) => {
      const s = kit.stage(), r = renderer(Math.round(w * px), Math.round(h * px));
      r.render(s.scene, s.camera); ctx.drawImage(r.domElement as unknown as CanvasImageSource, 0, 0, w, h);
    },
    /** A phone about 6 units tall. paint() draws its screen on a 540 x 1130 canvas; call update(t) every frame. */
    phone: (paint: ScreenPainter, color = '#1b1b1d') => {
      const g = new THREE.Group(), W = 2.86, H = 6, D = 0.26, sw = 540, sh = 1130;
      const body = new THREE.Mesh(new THREE.ExtrudeGeometry(rounded(W - 0.08, H - 0.08, 0.42), { depth: D - 0.08, bevelThickness: 0.04, bevelSize: 0.04, bevelSegments: 4, curveSegments: 20 }), new THREE.MeshStandardMaterial({ color, metalness: 0.85, roughness: 0.32 }));
      body.position.z = -(D - 0.08) / 2; g.add(body);
      const front = new THREE.Mesh(new THREE.ShapeGeometry(rounded(W - 0.03, H - 0.03, 0.44), 20), new THREE.MeshStandardMaterial({ color: 0x050505, roughness: 0.15 })); front.position.z = D / 2 + 0.002; g.add(front);
      const c = new OffscreenCanvas(sw, sh), x = c.getContext('2d')!, tex = new THREE.CanvasTexture(c as unknown as HTMLCanvasElement); tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = 4;
      const screen = new THREE.Mesh(new THREE.PlaneGeometry(W - 0.18, H - 0.18), new THREE.MeshBasicMaterial({ map: tex, transparent: true, toneMapped: false })); screen.position.z = D / 2 + 0.006; g.add(screen);
      const metal = new THREE.MeshStandardMaterial({ color, metalness: 0.9, roughness: 0.25 }), glass = new THREE.MeshStandardMaterial({ color: 0x08080a, roughness: 0.05, metalness: 0.4 });
      const bump = new THREE.Mesh(new THREE.ExtrudeGeometry(rounded(1.15, 1.15, 0.3), { depth: 0.05, bevelSize: 0.02, bevelThickness: 0.02 }), metal); bump.position.set(0.72, 2.2, -D / 2 - 0.06); g.add(bump);
      for (const [a, b] of [[0.45, 2.47], [0.45, 1.93], [0.98, 2.2]]) { const l = new THREE.Mesh(new THREE.CylinderGeometry(0.21, 0.21, 0.08, 32), glass); l.rotation.x = Math.PI / 2; l.position.set(a, b, -D / 2 - 0.1); g.add(l); }
      for (const [y, l] of [[1.1, 0.6], [0.3, 0.42]]) { const b = new THREE.Mesh(new THREE.BoxGeometry(0.04, l, 0.09), metal); b.position.set(W / 2 + 0.012, y, 0); g.add(b); }
      kit.stage().scene.add(g);
      return { group: g, update: (t: number) => { x.clearRect(0, 0, sw, sh); x.save(); x.beginPath(); x.roundRect(0, 0, sw, sh, 74); x.clip(); paint(x, sw, sh, t); x.restore(); x.fillStyle = '#000'; x.beginPath(); x.roundRect(sw / 2 - 62, 20, 124, 34, 17); x.fill(); tex.needsUpdate = true; } };
    },
  };
  return { kit, setScale: (v: number) => { px = v; } };
}
export type Kit = ReturnType<typeof makeKit>['kit'];
