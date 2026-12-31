import { buildMix, mixKey } from '../audio/mix';
import { duration, shotAt, shotStarts } from '../project/ops';
import { clipTime, speedAt } from '../project/speed';
import type { MotionLayer, Project, Shot } from '../project/types';
import { broken, keyOf, motionFrame } from '../motion/client';
import { drawFrame, type Picture } from './frame';
import { loadFonts } from './fonts';

type File = (id: string) => Blob | undefined;
/** Live preview. The sound is the clock and the picture follows it. */
export class Player {
  t = 0; playing = false; onTime = (_: number) => {}; onState = () => {}; onBroken = (_l: MotionLayer, _why: string) => {};
  private p: Project; private ac: AudioContext | null = null; private node: AudioBufferSourceNode | null = null; private mix: { key: string; b: Promise<AudioBuffer | null> } | null = null;
  private vids = new Map<string, { v: HTMLVideoElement; media: string; asked: number }>(); private urls = new Map<string, string>(); private pics = new Map<string, ImageBitmap | null>();
  private last = new Map<string, { b: ImageBitmap; t: number }>(); private busy = new Set<string>(); private raf = 0; private t0 = 0; private clock0 = 0; private dead = false; private run = 0; private told = new Set<string>();
  constructor(private canvas: HTMLCanvasElement, p: Project, private file: File) { this.p = p; void loadFonts().then(() => this.draw()); }

  set(p: Project) { const again = this.playing && mixKey(p) !== mixKey(this.p); this.p = p; this.t = Math.min(this.t, Math.max(0, duration(p) - 0.001)); if (again) { this.pause(); void this.play(); } else this.draw(); }
  private audio(p = this.p) { const key = mixKey(p); if (this.mix?.key !== key) this.mix = { key, b: buildMix(p, this.file).catch(() => null) }; return this.mix.b; }
  async play() {
    const total = duration(this.p); if (this.playing || !total) return;
    if (this.t >= total - 0.05) this.t = 0;
    const id = ++this.run; this.playing = true; this.onState();
    this.ac ??= new AudioContext(); const wake = this.ac.resume(), b = await this.audio(); await wake;
    if (id !== this.run || this.dead) return;
    if (b) { this.node = this.ac.createBufferSource(); this.node.buffer = b; this.node.connect(this.ac.destination); this.node.start(0, this.t); }
    this.t0 = this.t; this.clock0 = this.ac.currentTime; this.loop();
  }
  pause() { if (!this.playing) return; this.run++; this.playing = false; cancelAnimationFrame(this.raf); try { this.node?.stop(); } catch { /* not started */ } this.node = null; for (const { v } of this.vids.values()) v.pause(); this.onState(); this.draw(); }
  seek(t: number) { const was = this.playing; if (was) this.pause(); this.t = Math.min(Math.max(0, t), Math.max(0, duration(this.p) - 0.001)); this.draw(); this.onTime(this.t); if (was) void this.play(); }
  destroy() { this.pause(); this.dead = true; for (const { v } of this.vids.values()) { v.removeAttribute('src'); v.load(); } for (const u of this.urls.values()) URL.revokeObjectURL(u); for (const { b } of this.last.values()) b.close(); void this.ac?.close(); }

  private loop = () => {
    if (!this.playing) return; const total = duration(this.p); this.t = this.t0 + this.ac!.currentTime - this.clock0;
    if (this.t >= total) { this.t = total - 0.001; this.pause(); this.onTime(this.t); return; }
    this.draw(); this.onTime(this.t); this.raf = requestAnimationFrame(this.loop);
  };
  /** Keeps a video element ready for this shot and the next two, so cuts do not flash black. */
  private ready() {
    const hit = shotAt(this.p.shots, this.t); if (!hit) return null;
    const starts = shotStarts(this.p.shots), want = this.p.shots.slice(hit.i, hit.i + 3).filter((s) => this.p.media.find((m) => m.id === s.mediaId)?.kind === 'video'), ids = new Set(want.map((s) => s.id));
    const free = [...this.vids].filter(([id]) => !ids.has(id));
    for (const s of want) {
      let e = this.vids.get(s.id);
      if (!e || e.media !== s.mediaId) {
        const i = free.findIndex(([, x]) => x.media === s.mediaId), [old, re] = i >= 0 ? free.splice(i, 1)[0] : free.length + want.length > 4 && free.length ? free.shift()! : [null, null];
        if (old) this.vids.delete(old);
        const v = re?.v ?? Object.assign(document.createElement('video'), { muted: true, playsInline: true, preload: 'auto' });
        if (re?.media !== s.mediaId) { let u = this.urls.get(s.mediaId!); if (!u) { const f = this.file(s.mediaId!); if (!f) continue; u = URL.createObjectURL(f); this.urls.set(s.mediaId!, u); } v.src = u; }
        v.onseeked = v.onloadeddata = () => { if (!this.playing) this.draw(); };
        e = { v, media: s.mediaId!, asked: -1 }; this.vids.set(s.id, e);
      }
      const now = s.id === hit.shot.id, i = this.p.shots.indexOf(s), into = now ? Math.max(0, this.t - starts[i]) : 0, at = s.in + clipTime(s, into), rate = speedAt(s, into), { v } = e;
      if (now && this.playing) { e.asked = -1; v.playbackRate = Math.min(4, Math.max(0.1, rate)); if (Math.abs(v.currentTime - at) > 0.22 * Math.max(1, rate) && !v.seeking) v.currentTime = at; if (v.paused) void v.play().catch(() => undefined); }
      else { if (!v.paused) v.pause(); if (!v.seeking && Math.abs(v.currentTime - at) > 0.02 && Math.abs(e.asked - at) > 0.001) v.currentTime = e.asked = at; }
    }
    return hit;
  }
  private clip = (s: Shot): Picture | null => {
    const m = this.p.media.find((x) => x.id === s.mediaId); if (!m) return null;
    if (m.kind === 'video') { const v = this.vids.get(s.id)?.v; return v && v.readyState >= 2 ? { image: v, w: v.videoWidth, h: v.videoHeight } : null; }
    const b = this.pics.get(m.id); if (b) return { image: b, w: b.width, h: b.height };
    if (b === undefined) { const f = this.file(m.id); if (f) { this.pics.set(m.id, null); void createImageBitmap(f).then((x) => { this.pics.set(m.id, x); this.draw(); }).catch(() => undefined); } }
    return null;
  };
  private motion = (l: MotionLayer) => {
    const key = keyOf(l, this.p.width, this.p.height), have = this.last.get(l.id), t = this.t - l.start;
    if (!this.busy.has(l.id) && !broken.has(key) && (!have || Math.abs(have.t - t) > 0.01 || (have as { key?: string }).key !== key)) {
      this.busy.add(l.id);
      motionFrame(l, t, this.p.width, this.p.height, this.canvas.width / this.p.width).then((b) => { if (this.dead) return b.close(); this.last.get(l.id)?.b.close(); this.last.set(l.id, { b, t, key } as { b: ImageBitmap; t: number }); this.busy.delete(l.id); if (!this.playing) this.draw(false); }, (e: Error) => { this.busy.delete(l.id); if (!this.told.has(key)) { this.told.add(key); this.onBroken(l, e.message); } });
    }
    return have?.b ?? null;
  };
  draw(sync = true) {
    if (this.dead) return; const hit = sync ? this.ready() : shotAt(this.p.shots, this.t), v = hit && this.vids.get(hit.shot.id)?.v;
    // While a paused clip is still seeking, the last picture stays. Drawing now would flash black.
    if (!this.playing && v?.seeking && v.readyState < 2 && !v.error) return;
    drawFrame(this.canvas.getContext('2d')!, this.p, this.t, { clip: this.clip, motion: this.motion });
  }
}
