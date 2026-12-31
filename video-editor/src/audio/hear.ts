import { transcribe } from '../captions/transcribe';
import { decodeAudio, mono } from '../project/media';
import type { Media, Project, Sounding } from '../project/types';

// Claude cannot take sound. This writes down what is in it: the words, how loud each part is, and the pauses.
const RATE = 4000, WIN = 0.1, MAX = 600;
/** Loudness of every tenth of a second. */
export const loudness = (a: Float32Array, rate: number) => { const n = Math.round(rate * WIN); return Array.from({ length: Math.floor(a.length / n) }, (_, i) => { let s = 0; for (let j = i * n; j < (i + 1) * n; j++) s += a[j] * a[j]; return Math.sqrt(s / n); }); };
export function describe(loud: number[]): Sounding {
  const top = [...loud].sort((a, b) => a - b)[Math.floor(loud.length * 0.95)] ?? 0; if (top < 0.0008) return { step: 0, levels: '', loud: [], pauses: [], voice: false };
  const quiet = loud.map((v) => v < top * 0.08), k = Math.max(5, Math.ceil(loud.length / 240)), pauses: [number, number][] = [], peaks: number[] = [];
  let levels = ''; for (let i = 0; i < loud.length; i += k) { const part = loud.slice(i, i + k), m = part.reduce((a, b) => a + b, 0) / part.length; levels += Math.max(0, Math.min(9, Math.round(9 + 6 * Math.log10(Math.max(1e-6, m / top))))); }
  for (let i = 0; i < loud.length; ) { let j = i; while (j < loud.length && quiet[j]) j++; if (j - i >= 5) pauses.push([+(i * WIN).toFixed(1), +(j * WIN).toFixed(1)]); i = Math.max(j, i + 1); }
  for (const [v, i] of loud.map((v, i) => [v, i]).sort((a, b) => b[0] - a[0])) { if (peaks.length >= 8 || v < top) break; if (peaks.every((x) => Math.abs(x - i * WIN) > 1.5)) peaks.push(+(i * WIN).toFixed(1)); }
  // People stop between words and sentences. Music rarely does.
  return { step: +(k * WIN).toFixed(1), levels, loud: peaks.sort((a, b) => a - b), pauses: pauses.slice(0, 60), voice: quiet.filter(Boolean).length / loud.length > 0.1 };
}
const skipped = new Set<string>(); let skip: AbortController | null = null;
export const skipListening = () => skip?.abort();
export const language = (p: Project): 'tr' | 'en' => p.media.find((m) => m.words?.length && m.lang)?.lang ?? (/[ğışİ]/.test(p.prompt) || (typeof navigator !== 'undefined' && navigator.language.startsWith('tr')) ? 'tr' : 'en');
/** Listens to every file Claude knows nothing about yet. A file that cannot be heard never stops the edit. */
export async function hear(p: Project, file: (id: string) => Blob | undefined, learn: (id: string, what: Partial<Media>) => Project, r: { signal: AbortSignal; note: (s: string) => void }): Promise<Project> {
  const stop = () => { if (r.signal.aborted) throw new DOMException('Stopped', 'AbortError'); };
  for (const m of p.media.filter((x) => x.hasAudio && !x.sound)) {
    r.note(`Checking the sound of ${m.name}`); const f = file(m.id), loud: number[] = []; if (!f) continue;
    try { for (let at = 0; at < Math.min(MAX, m.duration); at += 30) { stop(); const b = await decodeAudio(f, at, Math.min(m.duration, at + 30)); if (b) loud.push(...loudness(mono(b, RATE), RATE)); } p = learn(m.id, { sound: describe(loud) }); } catch (e) { stop(); console.warn(e); }
  }
  const lang = language(p);
  for (const m of p.media.filter((x) => x.hasAudio && !x.words && !skipped.has(x.id + x.name) && (x.kind === 'video' ? !!x.sound?.levels : x.sound?.voice))) {
    const f = file(m.id); if (!f) continue; stop(); skip = new AbortController(); const off = () => skip?.abort(); r.signal.addEventListener('abort', off, { once: true });
    try { const got = await transcribe([{ id: m.id, file: f, duration: Math.min(MAX, m.duration) }], lang, 'fast', skip.signal, (t, d) => r.note(`${t}${t === 'Listening' ? ` to ${m.name}` : ''}${d === null ? '' : `, ${Math.round(d * 100)}%`}`)); p = learn(m.id, { words: got.get(m.id) ?? [], lang }); }
    catch (e) { stop(); skipped.add(m.id + m.name); console.warn(e); } finally { r.signal.removeEventListener('abort', off); skip = null; }
  }
  return p;
}
