import * as THREE from 'three';
import { loadFonts } from '../render/fonts';
import type { MotionLayer } from '../project/types';
import { makeKit, type Graphic } from './kit';
import { templates } from './templates';

type Msg = { n: number; layer: Pick<MotionLayer, 'template' | 'code' | 'params' | 'dur'>; key: string; t: number; w: number; h: number; scale: number };
const post = self.postMessage.bind(self) as (m: unknown, t?: Transferable[]) => void;
const live = new Map<string, { g: Graphic; setScale: (v: number) => void }>();
const boot = loadFonts().then(() => {
  // Graphics written by Claude only need to draw. Take away the network, storage and messaging.
  for (const k of ['fetch', 'XMLHttpRequest', 'WebSocket', 'EventSource', 'WebTransport', 'indexedDB', 'caches', 'importScripts', 'BroadcastChannel', 'Worker', 'postMessage', 'close', 'navigator']) {
    for (let o: object | null = self; o; o = Object.getPrototypeOf(o)) { try { delete (o as Record<string, unknown>)[k]; } catch { /* fixed property */ } }
    try { Object.defineProperty(self, k, { value: undefined, configurable: false }); } catch { /* fixed property */ }
  }
});
let queue: Promise<unknown> = boot;
self.onmessage = (e: MessageEvent<Msg>) => { queue = queue.then(() => run(e.data)).catch(() => undefined); };

function run(m: Msg) {
  try {
    let it = live.get(m.key);
    if (!it) {
      if (live.size > 24) live.delete(live.keys().next().value!);
      const { kit, setScale } = makeKit(m.w, m.h, m.layer.dur, m.layer.params);
      const g: Graphic = m.layer.template && !m.layer.code ? templates[m.layer.template](kit) : (new Function('kit', 'THREE', `"use strict";${m.layer.code}`)(kit, THREE) as Graphic);
      if (typeof g?.draw !== 'function') throw new Error('The code must return an object with a draw(ctx, t) function');
      g.setup?.(); it = { g, setScale }; live.set(m.key, it);
    }
    const c = new OffscreenCanvas(Math.round(m.w * m.scale), Math.round(m.h * m.scale)), x = c.getContext('2d')!;
    x.scale(m.scale, m.scale); it.setScale(m.scale); it.g.draw(x, m.t);
    const b = c.transferToImageBitmap(); post({ n: m.n, b }, [b]);
  } catch (e) { live.delete(m.key); post({ n: m.n, error: String((e as Error)?.message ?? e).slice(0, 300) }); }
}
