import { CanvasSink } from 'mediabunny';
import { shotAt } from '../project/ops';
import { openInput } from '../project/media';
import { clipTime } from '../project/speed';
import type { Project } from '../project/types';
import { motionFrame } from '../motion/client';
import { drawFrame, type Picture } from './frame';
import { loadFonts } from './fonts';

type File = (id: string) => Blob | undefined;
/** One finished frame, small. */
export async function frameAt(p: Project, t: number, file: File, cw: number, errors = new Set<string>()): Promise<OffscreenCanvas> {
  const ch = Math.round((cw * p.height) / p.width), hit = shotAt(p.shots, t), m = hit && p.media.find((k) => k.id === hit.shot.mediaId), f = m && file(m.id); let pic: Picture | null = null;
  if (hit && m && f) {
    if (m.kind === 'image') { const b = await createImageBitmap(f); pic = { image: b, w: b.width, h: b.height }; }
    else { const input = openInput(f); try { const g = await new CanvasSink((await input.getPrimaryVideoTrack())!, { width: 480 }).getCanvas(Math.min(m.duration - 0.01, hit.shot.in + clipTime(hit.shot, t - hit.start))); if (g) pic = { image: g.canvas, w: g.canvas.width, h: g.canvas.height }; } finally { input.dispose(); } }
  }
  const motion = new Map<string, ImageBitmap>();
  for (const l of p.layers) if (l.kind === 'motion' && t >= l.start && t < l.start + l.dur) await motionFrame(l, t - l.start, p.width, p.height, cw / p.width).then((b) => motion.set(l.id, b), (e: Error) => errors.add(`${l.name}: ${e.message}`));
  const c = new OffscreenCanvas(cw, ch); drawFrame(c.getContext('2d')!, p, t, { clip: () => pic, motion: (l) => motion.get(l.id) ?? null }); for (const b of motion.values()) b.close();
  return c;
}
/** Draws finished frames onto one labelled sheet, so Claude can check its own work. */
export async function stills(p: Project, times: number[], file: File): Promise<{ sheet: Blob; errors: string[] }> {
  await loadFonts();
  const cw = p.width > p.height ? 380 : 216, ch = Math.round((cw * p.height) / p.width), cols = Math.min(times.length, p.width > p.height ? 3 : 6), sheet = new OffscreenCanvas(cols * (cw + 8), Math.ceil(times.length / cols) * (ch + 30)), x = sheet.getContext('2d')!, errors = new Set<string>();
  x.fillStyle = '#ffffff'; x.fillRect(0, 0, sheet.width, sheet.height); x.font = '18px sans-serif'; x.textBaseline = 'top';
  for (const [i, t] of times.entries()) {
    const c = await frameAt(p, t, file, cw, errors), cx = (i % cols) * (cw + 8), cy = Math.floor(i / cols) * (ch + 30);
    x.drawImage(c, cx, cy + 24); x.fillStyle = '#111111'; x.fillText(`${t.toFixed(1)}s`, cx, cy + 3);
  }
  return { sheet: await sheet.convertToBlob({ type: 'image/jpeg', quality: 0.82 }), errors: [...errors] };
}
