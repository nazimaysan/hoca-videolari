import { beatsCached } from '../project/beat';
import { shotAt } from '../project/ops';
import type { MotionLayer, Project, Shot, TextLayer } from '../project/types';
import { drawCaptions } from '../captions/draw';
import { WEIGHT } from './fonts';

export type Ctx = CanvasRenderingContext2D | OffscreenCanvasRenderingContext2D;
export interface Picture { image: CanvasImageSource; w: number; h: number }
export interface Sources { clip: (s: Shot) => Picture | null; motion: (l: MotionLayer) => CanvasImageSource | null }
const clamp = (v: number) => Math.min(1, Math.max(0, v)), out = (x: number) => 1 - (1 - clamp(x)) ** 4;

/** Draws the video at time t. The preview and the export both call this, so they always match. */
export function drawFrame(ctx: Ctx, p: Project, t: number, src: Sources) {
  const { width: W, height: H } = p, hit = shotAt(p.shots, t);
  ctx.save(); ctx.scale(ctx.canvas.width / W, ctx.canvas.height / H);
  ctx.fillStyle = '#000000'; ctx.fillRect(0, 0, W, H);
  if (hit) drawShot(ctx, p, hit.shot, t - hit.start, src, hit.i > 0, t);
  for (const l of p.layers) {
    if (t < l.start || t >= l.start + l.dur) continue;
    if (l.kind === 'text') drawText(ctx, l, t - l.start, W, H);
    else { const b = src.motion(l); if (b) ctx.drawImage(b, 0, 0, W, H); }
  }
  drawCaptions(ctx, p, t);
  ctx.restore();
}
function drawShot(ctx: Ctx, p: Project, s: Shot, t: number, src: Sources, hasPrev: boolean, at: number) {
  const { width: W, height: H, grade: g } = p, k = clamp(t / s.dur);
  ctx.fillStyle = s.bg; ctx.fillRect(0, 0, W, H);
  const pic = s.mediaId ? src.clip(s) : null, tr = hasPrev ? s.transition : 'cut';
  if (pic && pic.w && pic.h) {
    let z = s.zoomFrom + (s.zoomTo - s.zoomFrom) * (1 - (1 - k) ** 2), dx = 0, dy = 0;
    if (tr === 'zoom') z *= 1 + 0.45 * (1 - out(t / 0.35));
    if (s.shake) { const a = s.shake * W * 0.03 * Math.exp(-t * 5); dx = Math.sin(t * 71) * a; dy = Math.cos(t * 57) * a; z *= 1 + s.shake * 0.05; }
    if (s.effect === 'pulse') { let last = -1; for (const b of beatsCached(p)) { if (b > at + 0.001) break; last = b; } if (last >= 0) z *= 1 + 0.09 * Math.exp(-(at - last) * 9); }
    const f = Math.max(W / pic.w, H / pic.h) * z, w = pic.w * f, h = pic.h * f;
    const x = Math.min(0, Math.max(W - w, W / 2 - s.focusX * w)) + dx, y = Math.min(0, Math.max(H - h, H / 2 - s.focusY * h)) + dy;
    const mono = s.effect === 'mono', filter = mono || g.contrast !== 1 || g.saturation !== 1 || g.brightness !== 1, put = (ox = 0, oy = 0) => ctx.drawImage(pic.image, x + ox, y + oy, w, h);
    ctx.save(); if (filter) ctx.filter = `contrast(${g.contrast}) saturate(${mono ? 0 : g.saturation}) brightness(${g.brightness})`;
    if (tr === 'whip' && t < 0.24) { const e = 1 - out(t / 0.24); for (let i = 4; i >= 0; i--) { ctx.globalAlpha = i ? 0.25 : 1 - e * 0.5; put(W * e * (0.7 + i * 0.07)); } }
    else if (tr === 'slide' && t < 0.3) { const e = 1 - out(t / 0.3); for (let i = 3; i >= 0; i--) { ctx.globalAlpha = i ? 0.3 : 1 - e * 0.4; put(0, H * e * (0.8 + i * 0.06)); } }
    else if (tr === 'spin' && t < 0.34) {
      // Turning copies stand in for motion blur. The extra zoom keeps the corners covered.
      const e = 1 - out(t / 0.34); for (let i = 3; i >= 0; i--) { ctx.save(); ctx.globalAlpha = i ? 0.45 : 1 - e * 0.45; ctx.translate(W / 2, H / 2); ctx.rotate(-e * (0.75 + i * 0.09)); const k = 1 + e * 1.1; ctx.scale(k, k); ctx.translate(-W / 2, -H / 2); put(); ctx.restore(); }
    } else if (tr === 'glitch' && t < 0.26) {
      const step = Math.floor(t * 30), r = (n: number) => { const v = Math.sin((n + step * 13.7) * 91.7) * 43758.5; return v - Math.floor(v); }, a = 1 - t / 0.26; put();
      for (let i = 0; i < 7; i++) { const top = r(i) * H, tall = (0.02 + r(i + 9) * 0.11) * H; ctx.save(); ctx.beginPath(); ctx.rect(0, top, W, tall); ctx.clip(); put((r(i + 20) - 0.5) * W * 0.34 * a); ctx.restore(); }
      splitColour(ctx, W, H, 0.022 * a);
    } else put();
    ctx.restore();
    if (s.effect === 'split') splitColour(ctx, W, H, 0.004 + 0.012 * Math.exp(-t * 5));
  }
  if (s.effect === 'bars') { const b = Math.round(H * (W < H ? 0.14 : 0.11) * out(hasPrev ? 1 : t / 0.6)); ctx.fillStyle = '#000000'; ctx.fillRect(0, 0, W, b); ctx.fillRect(0, H - b, W, b); }
  const veil = tr === 'flash' ? ['#ffffff', 0.9 * (1 - out(t / 0.3))] as const : tr === 'fade' ? ['#000000', 1 - clamp(t / 0.35)] as const : null;
  if (veil && veil[1] > 0.004) { ctx.globalAlpha = veil[1]; ctx.fillStyle = veil[0]; ctx.fillRect(0, 0, W, H); ctx.globalAlpha = 1; }
}
let spare: OffscreenCanvas | null = null;
/** Pulls the red and the blue of the picture apart. */
function splitColour(ctx: Ctx, W: number, H: number, by: number) {
  const c = ctx.canvas, w = c.width, h = c.height, d = Math.round(w * by); if (d < 1) return;
  if (!spare || spare.width !== w || spare.height !== h) spare = new OffscreenCanvas(w, h);
  const x = spare.getContext('2d')!; ctx.save(); ctx.scale(W / w, H / h);
  // Each pass keeps one colour of the finished picture, and adding the three gives it back.
  const base = new OffscreenCanvas(w, h), y = base.getContext('2d')!; y.drawImage(c, 0, 0);
  ctx.fillStyle = '#000000'; ctx.fillRect(0, 0, w, h); ctx.globalCompositeOperation = 'lighter';
  for (const [colour, off] of [['#ff0000', -d], ['#00ff00', 0], ['#0000ff', d]] as const) { x.globalCompositeOperation = 'source-over'; x.drawImage(base, 0, 0); x.globalCompositeOperation = 'multiply'; x.fillStyle = colour; x.fillRect(0, 0, w, h); ctx.drawImage(spare, off, 0); }
  ctx.restore();
}
export function wrap(ctx: Ctx, text: string, max: number) {
  return text.split('\n').flatMap((para) => { const lines: string[] = []; let line = ''; for (const w of para.split(/\s+/)) { const next = line ? `${line} ${w}` : w; if (line && ctx.measureText(next).width > max) { lines.push(line); line = w; } else line = next; } return [...lines, line]; });
}
function drawText(ctx: Ctx, l: TextLayer, t: number, W: number, H: number) {
  let size = l.size * Math.min(W, H); const max = W * 0.88, set = () => { ctx.font = `${WEIGHT[l.font]} ${size}px "${l.font}", "Inter", sans-serif`; };
  ctx.save(); set();
  // Shrink when one long word would run off the frame.
  const widest = Math.max(...l.text.split(/\s+/).map((w) => ctx.measureText(w).width)); if (widest > max) { size *= max / widest; set(); }
  const lines = wrap(ctx, l.text, max), lh = size * 1.14, e = out(t / 0.32), end = clamp((l.dur - t) / 0.12);
  ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.lineJoin = 'round';
  const half = Math.max(...lines.map((s) => ctx.measureText(s).width)) / 2, x = Math.min(W - half - W * 0.04, Math.max(half + W * 0.04, l.x * W)), hh = (lines.length * lh) / 2, y = Math.min(H - hh - H * 0.02, Math.max(hh + H * 0.02, l.y * H));
  ctx.translate(x, y); ctx.globalAlpha = l.anim === 'none' ? 1 : end;
  if (l.anim === 'pop') { const s = 1 - Math.exp(-14 * t) * Math.cos(22 * t); ctx.scale(Math.max(0.01, s), Math.max(0.01, s)); }
  if (l.anim === 'rise') { ctx.translate(0, (1 - e) * size * 0.7); ctx.globalAlpha *= e; }
  if (l.anim === 'slam') { const s = 1 + 1.1 * (1 - out(t / 0.2)); ctx.scale(s, s); ctx.globalAlpha *= clamp(t / 0.08); }
  if (l.anim === 'shake') { const a = size * (0.05 + 0.16 * Math.exp(-t * 7)); ctx.translate(Math.sin(t * 83) * a, Math.cos(t * 67) * a); }
  let nth = 0;
  let left = l.anim === 'type' ? Math.floor(t * 24) : Infinity;
  lines.forEach((s, i) => {
    const shown = left === Infinity ? s : [...s].slice(0, Math.max(0, left)).join(''); left -= s.length; const yy = (i - (lines.length - 1) / 2) * lh;
    if (l.anim === 'words') {
      // One word after the other, each landing with a small push.
      const gap = Math.min(0.22, (l.dur * 0.6) / Math.max(1, l.text.split(/\s+/).length)); let px = -ctx.measureText(s).width / 2; ctx.textAlign = 'left';
      for (const w of s.split(' ')) { const e2 = out((t - nth++ * gap) / 0.2), ww = ctx.measureText(w).width; if (e2 > 0) { ctx.save(); ctx.globalAlpha *= clamp(e2 * 1.5); ctx.translate(px + ww / 2, yy); const k = 1.35 - 0.35 * e2; ctx.scale(k, k); if (l.outline) { ctx.strokeStyle = l.outline; ctx.lineWidth = size * 0.16; ctx.strokeText(w, -ww / 2, 0); } ctx.fillStyle = l.color; ctx.fillText(w, -ww / 2, 0); ctx.restore(); } px += ctx.measureText(`${w} `).width; }
      return;
    }
    let xx = 0; if (l.anim === 'type') { ctx.textAlign = 'left'; xx = -ctx.measureText(s).width / 2; }
    if (l.outline) { ctx.strokeStyle = l.outline; ctx.lineWidth = size * 0.16; ctx.strokeText(shown, xx, yy); }
    ctx.fillStyle = l.color; ctx.fillText(shown, xx, yy);
  });
  ctx.restore();
}
