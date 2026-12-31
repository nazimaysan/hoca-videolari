import type { MotionLayer } from '../project/types';

type Wait = { ok: (b: ImageBitmap) => void; no: (e: Error) => void; timer: number };
let worker: Worker | null = null, n = 0;
const waits = new Map<number, Wait>();
/** Layers that failed, by key, with the reason. They are skipped until their code changes. */
export const broken = new Map<string, string>();
export const keyOf = (l: MotionLayer, w: number, h: number) => JSON.stringify([l.template, l.code, l.params, l.dur, w, h]);

function start() {
  worker = new Worker(new URL('./worker.ts', import.meta.url), { type: 'module' });
  worker.onmessage = (e) => { const w = waits.get(e.data.n); if (!w) { e.data.b?.close(); return; } waits.delete(e.data.n); clearTimeout(w.timer); if (e.data.b) w.ok(e.data.b); else w.no(new Error(e.data.error)); };
  worker.onerror = () => stop(new Error('The graphics worker stopped'));
}
function stop(err: Error) { worker?.terminate(); worker = null; const all = [...waits.values()]; waits.clear(); for (const w of all) { clearTimeout(w.timer); w.no(err); } }

/** Draws one frame of a motion graphic. A graphic that hangs is stopped after 8 seconds. */
export function motionFrame(l: MotionLayer, t: number, w: number, h: number, scale: number): Promise<ImageBitmap> {
  const key = keyOf(l, w, h), bad = broken.get(key);
  if (bad) return Promise.reject(new Error(bad));
  if (!worker) start();
  const first = n === 0;
  return new Promise<ImageBitmap>((ok, no) => {
    const id = ++n, timer = window.setTimeout(() => { if (waits.has(id)) stop(new Error('This graphic took too long to draw')); }, first ? 30000 : 8000);
    waits.set(id, { ok, no, timer });
    worker!.postMessage({ n: id, key, t, w, h, scale, layer: { template: l.template, code: l.code, params: l.params, dur: l.dur } });
  }).catch((e: Error) => { if (!/worker stopped/.test(e.message)) broken.set(key, e.message); throw e; });
}
