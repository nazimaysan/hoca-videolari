import { ALL_FORMATS, AudioBufferSink, BlobSource, CanvasSink, Input } from 'mediabunny';
import { findBeats } from '../audio/beats';
import type { Media, Project } from './types';

export const openInput = (f: Blob) => new Input({ formats: ALL_FORMATS, source: new BlobSource(f) });
/** Decodes part of a file's sound into one continuous buffer. */
export async function decodeAudio(f: Blob, from = 0, to = Infinity): Promise<AudioBuffer | null> {
  const input = openInput(f);
  try {
    const track = await input.getPrimaryAudioTrack();
    if (!track || !(await track.canDecode())) return null;
    const end = Math.min(to, await track.computeDuration()); if (end <= from) return null;
    let out: AudioBuffer | null = null;
    for await (const { buffer, timestamp } of new AudioBufferSink(track).buffers(from, end)) {
      out ??= new AudioBuffer({ length: Math.ceil((end - from) * buffer.sampleRate) + 1, numberOfChannels: Math.min(2, buffer.numberOfChannels), sampleRate: buffer.sampleRate });
      const at = Math.round((timestamp - from) * out.sampleRate);
      for (let c = 0; c < out.numberOfChannels; c++) { const d = buffer.getChannelData(Math.min(c, buffer.numberOfChannels - 1)); if (at >= out.length) continue; const s = d.subarray(Math.max(0, -at), Math.max(0, Math.min(d.length, out.length - at))); if (s.length) out.copyToChannel(s, c, Math.max(0, at)); }
    }
    return out;
  } finally { input.dispose(); }
}
export function mono(b: AudioBuffer, rate = 11025) {
  const step = b.sampleRate / rate, out = new Float32Array(Math.floor(b.length / step)), ch = Array.from({ length: b.numberOfChannels }, (_, i) => b.getChannelData(i));
  for (let i = 0; i < out.length; i++) { let s = 0, n = 0; for (let j = Math.floor(i * step); j < (i + 1) * step && j < b.length; j++) for (const c of ch) { s += c[j]; n++; } out[i] = n ? s / n : 0; }
  return out;
}
async function findMoments(f: Blob, dur: number) {
  const input = openInput(f);
  try {
    const track = (await input.getPrimaryVideoTrack())!, n = Math.min(48, Math.max(4, Math.round(dur * 3))), at = Array.from({ length: n }, (_, i) => ((i + 0.5) * dur) / n);
    let prev: Uint8ClampedArray | null = null; const score: [number, number][] = [];
    for await (const r of new CanvasSink(track, { width: 48, height: 48, fit: 'fill', poolSize: 1 }).canvasesAtTimestamps(at)) {
      if (!r) continue; const d = (r.canvas.getContext('2d') as CanvasRenderingContext2D).getImageData(0, 0, 48, 48).data;
      if (prev) { let s = 0; for (let i = 0; i < d.length; i += 4) s += Math.abs(d[i + 1] - prev[i + 1]); score.push([s, r.timestamp]); }
      prev = d.slice();
    }
    const out: number[] = [];
    for (const [, t] of score.sort((a, b) => b[0] - a[0])) { if (out.length >= 6) break; if (out.every((x) => Math.abs(x - t) > Math.max(0.6, dur / 16))) out.push(+t.toFixed(2)); }
    return out;
  } finally { input.dispose(); }
}
/** Reads a file and works out what it is. Throws an Error with a message for the person. */
export async function readMedia(f: File, p: Project): Promise<Media> {
  const next = (k: string) => { let i = 1; while (p.media.some((m) => m.id === k + i)) i++; return k + i; };
  const base = { name: f.name, width: 0, height: 0, duration: 0, hasAudio: false };
  if (f.type.startsWith('image/')) {
    const b = await createImageBitmap(f).catch(() => { throw new Error(`${f.name} is not an image this browser can open`); });
    const m: Media = { ...base, id: next('image'), kind: 'image', width: b.width, height: b.height }; b.close(); return m;
  }
  const input = openInput(f);
  try {
    if (!(await input.canRead())) throw new Error(`${f.name} is not a video or audio file this app can read`);
    const v = await input.getPrimaryVideoTrack(), a = await input.getPrimaryAudioTrack(), duration = await input.computeDuration(), hasAudio = !!a && (await a.canDecode());
    if (v && !/^audio\//.test(f.type)) {
      if (!(await v.canDecode())) throw new Error(`${f.name} uses a format this device cannot play. Save it as H.264 MP4 and add it again`);
      const m: Media = { ...base, id: next('clip'), kind: 'video', duration, hasAudio, width: await v.getDisplayWidth(), height: await v.getDisplayHeight() };
      m.moments = await findMoments(f, duration).catch(() => []); return m;
    }
    if (!hasAudio) throw new Error(`${f.name} has no sound this device can play`);
    const b = await decodeAudio(f, 0, Math.min(duration, 420)), r = b ? findBeats(mono(b), 11025) : { bpm: 0, beats: [], drops: [] };
    return { ...base, id: next('song'), kind: 'audio', duration, hasAudio, ...r };
  } finally { input.dispose(); }
}
/** Frames at the given times on one sheet, each with its time above it. */
export async function frameSheet(f: Blob, times: number[], cols: number, w: number): Promise<Blob> {
  const input = openInput(f), order = times.map((t, i) => ({ t, i })).sort((a, b) => a.t - b.t);
  try {
    const track = (await input.getPrimaryVideoTrack())!, h = Math.round((w * (await track.getDisplayHeight())) / (await track.getDisplayWidth())), c = new OffscreenCanvas(cols * (w + 6), Math.ceil(times.length / cols) * (h + 28)), x = c.getContext('2d')!; let k = 0;
    x.fillStyle = '#ffffff'; x.fillRect(0, 0, c.width, c.height); x.font = '17px sans-serif'; x.textBaseline = 'top'; x.fillStyle = '#111111';
    for await (const g of new CanvasSink(track, { width: w, height: h, fit: 'fill', poolSize: 1 }).canvasesAtTimestamps(order.map((o) => o.t))) { const { t, i } = order[k++], px = (i % cols) * (w + 6), py = Math.floor(i / cols) * (h + 28); x.fillText(`${t.toFixed(2)}s`, px, py + 4); if (g) x.drawImage(g.canvas, px, py + 24); }
    return await c.convertToBlob({ type: 'image/jpeg', quality: 0.82 });
  } finally { input.dispose(); }
}
/** Labelled frames from the clips, a few clips per image, so Claude can see what it is cutting. */
export async function contactSheets(media: Media[], file: (id: string) => Blob | undefined, maxImages: number): Promise<Blob[]> {
  const clips = media.filter((m) => m.kind !== 'audio').slice(0, maxImages * 6); if (!clips.length || !maxImages) return [];
  const per = Math.ceil(clips.length / maxImages), out: Blob[] = [];
  for (let i = 0; i < clips.length; i += per) {
    const rows = clips.slice(i, i + per), c = new OffscreenCanvas(1152, rows.length * 216), x = c.getContext('2d')!; x.fillStyle = '#ffffff'; x.fillRect(0, 0, c.width, c.height); x.font = '18px sans-serif'; x.textBaseline = 'top';
    for (const [r, m] of rows.entries()) {
      const f = file(m.id), y = r * 216; if (!f) continue;
      const put = (img: CanvasImageSource, k: number, label: string) => { const z = Math.min(188 / m.width, 188 / m.height); x.drawImage(img, k * 192, y + 24, m.width * z, m.height * z); x.fillStyle = '#111111'; x.fillText(label, k * 192, y + 3); };
      if (m.kind === 'image') { const b = await createImageBitmap(f); put(b, 0, m.id); b.close(); continue; }
      const input = openInput(f);
      try { let k = 0; for await (const g of new CanvasSink((await input.getPrimaryVideoTrack())!, { width: 240 }).canvasesAtTimestamps(Array.from({ length: 6 }, (_, j) => ((j + 0.5) * m.duration) / 6))) { if (g) put(g.canvas, k, `${m.id} ${g.timestamp.toFixed(1)}s`); k++; } } finally { input.dispose(); }
    }
    out.push(await c.convertToBlob({ type: 'image/jpeg', quality: 0.8 }));
  }
  return out;
}
