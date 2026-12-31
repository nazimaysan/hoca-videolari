import { decodeAudio, mono } from '../project/media';
import { duration, shotStarts } from '../project/ops';
import { shotTime, speedAt } from '../project/speed';
import type { Media, Project } from '../project/types';

export const RATE = 48000;
const cache = new Map<string, Promise<AudioBuffer | null>>();
const cached = (k: string, fn: () => Promise<AudioBuffer | null>) => { let v = cache.get(k); if (!v) { if (cache.size > 40) cache.delete(cache.keys().next().value!); v = fn().catch(() => null); cache.set(k, v); } return v; };
/** Changes only when something you can hear changes. */
export const mixKey = (p: Project) => JSON.stringify([p.id, p.sounds, p.shots.map((s) => [s.mediaId, s.volume ? [s.in, s.speed, s.volume, s.ramp] : 0, s.dur]), p.media.map((m) => [m.words?.length, m.words?.[0]?.start, m.words?.at(-1)?.end])]);

/** Stretches of speech inside a piece of a file, in seconds from the start of that piece. Close words join up. */
export function spoken(words: Media['words'], from: number, to: number): [number, number][] {
  const all: [number, number][] = [];
  for (const w of words ?? []) { const a = Math.max(from, w.start) - from, b = Math.min(to, w.end) - from; if (b - a < 0.05) continue; const l = all.at(-1); if (l && a - l[1] < 0.5) l[1] = Math.max(l[1], b); else all.push([a, b]); }
  return all;
}
/** How much to turn a voice up or down so every speaker is heard equally well. */
export function speechGain(a: Float32Array, rate: number, ranges: [number, number][], target = 0.18) {
  const n = Math.max(1, Math.round(rate * 0.05)), loud: number[] = [];
  for (const [from, to] of ranges) for (let i = Math.floor(from * rate); i + n <= Math.min(a.length, to * rate); i += n) { let s = 0; for (let j = i; j < i + n; j++) s += a[j] * a[j]; loud.push(s / n); }
  // The gaps between syllables would make a voice look quieter than it is.
  const top = loud.sort((x, y) => y - x).slice(0, Math.ceil(loud.length * 0.6)), rms = Math.sqrt(top.reduce((x, y) => x + y, 0) / (top.length || 1));
  return rms < 0.001 ? 1 : Math.min(12, Math.max(0.5, target / rms));
}

/** Look-ahead limiter: catches peaks before they clip instead of squashing the whole song. */
export function limit(ch: Float32Array[], ceiling = 0.89, rate = RATE) {
  const look = Math.round(rate * 0.004), n = ch[0].length, rel = Math.exp(-1 / (rate * 0.09)), block = 32, m = Math.ceil(n / block), need = new Float32Array(m).fill(1);
  for (let b = 0; b < m; b++) { let pk = 0; for (const c of ch) for (let i = b * block; i < Math.min(n, (b + 1) * block); i++) { const a = Math.abs(c[i]); if (a > pk) pk = a; } if (pk > ceiling) need[b] = ceiling / pk; }
  const ahead = Math.ceil(look / block) + 1; let g = 1;
  for (let i = 0, target = 1; i < n; i++) {
    if (i % block === 0) { const b = i / block; target = 1; for (let j = b; j <= b + ahead && j < m; j++) if (need[j] < target) target = need[j]; }
    g = target < g ? Math.max(target, g - (1 - target) / look * 1.5) : target - (target - g) * rel;
    for (const c of ch) { const v = c[i] * g; c[i] = v > 0.98 ? 0.98 : v < -0.98 ? -0.98 : v; }
  }
}
/** Mixes the whole timeline to stereo. The preview plays this buffer and the export saves it. */
export async function buildMix(p: Project, file: (id: string) => Blob | undefined): Promise<AudioBuffer | null> {
  const total = duration(p); if (!total) return null;
  const ac = new OfflineAudioContext(2, Math.ceil(total * RATE), RATE), music = ac.createGain(), rest = ac.createGain(); music.connect(ac.destination); rest.connect(ac.destination);
  const speech: [number, number][] = []; let any = false;
  const add = (b: AudioBuffer | null, start: number, dur: number, vol: number, to: AudioNode, speed: number | Float32Array = 1, fade = 0.012) => {
    if (!b || dur <= 0) return; any = true;
    const s = ac.createBufferSource(), g = ac.createGain(), end = Math.min(total, start + dur); s.buffer = b; if (typeof speed === 'number') s.playbackRate.value = speed; else s.playbackRate.setValueCurveAtTime(speed, start, Math.max(0.02, end - start - 0.001)); s.connect(g).connect(to);
    g.gain.setValueAtTime(0, start); g.gain.linearRampToValueAtTime(vol, start + 0.008); g.gain.setValueAtTime(vol, Math.max(start + 0.008, end - fade)); g.gain.linearRampToValueAtTime(0, end); s.start(start); s.stop(end);
  };
  const media = (id: string, a: number, b: number) => cached(`${p.id}/${id}/${a.toFixed(3)}/${b.toFixed(3)}`, async () => { const f = file(id); return f ? decodeAudio(f, a, b) : null; });
  const starts = shotStarts(p.shots);
  await Promise.all([
    ...p.sounds.map(async (s) => {
      if (s.start >= total) return;
      const b = s.mediaId ? await media(s.mediaId, s.in, s.in + s.dur) : await cached(`sfx/${s.sfx}`, async () => ac.decodeAudioData(await (await fetch(new URL(`sfx/${s.sfx}.mp3`, document.baseURI))).arrayBuffer()));
      let vol = s.volume;
      if (s.role === 'voice' && b) { speech.push([s.start, s.start + s.dur]); const said = spoken(p.media.find((m) => m.id === s.mediaId)?.words, s.in, s.in + s.dur); vol *= speechGain(mono(b, 8000), 8000, said.length ? said : [[0, b.duration]]); }
      add(b, s.start, Math.min(s.dur, b?.duration ?? 0), vol, s.role === 'music' ? music : rest, 1, s.role === 'music' ? 0.5 : 0.03);
    }),
    ...p.shots.map(async (s, i) => {
      const m = p.media.find((x) => x.id === s.mediaId); if (!s.volume || !s.mediaId || !m?.hasAudio) return;
      const b = await media(s.mediaId, s.in, s.in + s.dur * s.speed), said = b && s.volume >= 0.4 ? spoken(m.words, s.in, s.in + s.dur * s.speed) : [];
      // Words in a clip count as speech too: they are brought up and the music makes room.
      for (const [x, y] of said) speech.push([starts[i] + shotTime(s, x), starts[i] + shotTime(s, y)]);
      add(b, starts[i], s.dur, s.volume * (b && said.length ? speechGain(mono(b, 8000), 8000, said) : 1), rest, s.ramp === 'none' ? s.speed : Float32Array.from({ length: 48 }, (_, k) => speedAt(s, (k / 47) * s.dur)));
    }),
  ]);
  if (!any) return null;
  // Music steps back while someone is speaking. Joined ranges stop it pumping between words.
  const joined: [number, number][] = [];
  for (const [a, b] of speech.sort((x, y) => x[0] - y[0])) { const l = joined.at(-1); if (l && a - l[1] < 0.8) l[1] = Math.max(l[1], b); else joined.push([a, b]); }
  music.gain.setValueAtTime(1, 0);
  for (const [a, b] of joined) { const s = Math.max(0, a - 0.2); music.gain.setValueAtTime(1, s); music.gain.linearRampToValueAtTime(0.28, s + 0.2); music.gain.setValueAtTime(0.28, b); music.gain.linearRampToValueAtTime(1, b + 0.4); }
  const out = await ac.startRendering(), ch = [out.getChannelData(0), out.getChannelData(1)];
  // Bring quiet and loud projects to a similar level, near what phones and YouTube expect.
  let sum = 0, n = 0; for (let i = 0; i < ch[0].length; i += 4) { const v = ch[0][i] ** 2 + ch[1][i] ** 2; if (v > 2e-5) { sum += v / 2; n++; } }
  if (n) { const g = Math.min(2.5, Math.max(0.3, 0.17 / Math.sqrt(sum / n))); for (const c of ch) for (let i = 0; i < c.length; i++) c[i] *= g; }
  limit(ch); return out;
}
