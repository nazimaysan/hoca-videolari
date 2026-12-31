import { decodeAudio, mono } from '../project/media';
import type { Word } from '../project/types';
import { level, packer, pieces, quietEnd, RATE, tidy, unpack, type Window } from './transcribe-core';
import SpeechWorker from './worker?worker';

type Raw = { text: string; start: number; end: number | null }[];
interface Ear { w: Worker; hear: (audio: Float32Array | null, model: string, lang: string, on: { load: (n: number) => void; say: (s: string) => void }) => Promise<Raw> }
const make = (): Ear => {
  const w = new SpeechWorker(); let last: Promise<unknown> = Promise.resolve();
  // One job at a time, so an answer always belongs to the job that asked.
  return { w, hear: (audio, model, lang, on) => { const job = last.then(() => new Promise<Raw>((ok, no) => {
    w.onerror = () => no(new Error('This device could not run speech recognition. Close other apps and try again'));
    w.onmessage = ({ data }) => { if (data.load !== undefined) on.load(data.load); else if (data.say !== undefined) on.say(data.say); else if (data.error) no(new Error(data.error)); else ok(data.words); };
    w.postMessage({ base: document.baseURI, model, audio, lang }, audio ? [audio.buffer] : []);
  })); last = job.catch(() => undefined); return job; } };
};
// A loaded model stays ready for a minute, then its memory is given back.
let ears: Ear[] = [], rest = 0, busy = 0;
const later = () => { clearTimeout(rest); if (!busy) rest = window.setTimeout(drop, 60000); };
const drop = () => { clearTimeout(rest); ears.forEach((e) => e.w.terminate()); ears = []; };
/** Two at once is nearly twice as fast, but needs 1.5 GB of memory, which would close the page on a small phone. */
const hands = (windows: number) => Math.min(windows, (navigator.hardwareConcurrency ?? 1) >= 4 && ((navigator as { deviceMemory?: number }).deviceMemory ?? 4) > 4 ? 2 : 1);

/** Gets the model ready while the person is still choosing, if it is already on the device. */
export async function warm(model = 'fast') {
  const box = await caches.open('firstcut-models-1').catch(() => null); if (!box || (await box.keys()).filter((r) => r.url.includes(`/models/${model}/`)).length < 4 || ears.length) return;
  ears.push(make()); await ears[0].hear(null, model, 'en', { load: () => {}, say: () => {} }).then(later, drop);
}
/** Runs on this device. Nothing is sent anywhere. */
export async function transcribe(files: { id: string; file: Blob; duration: number }[], lang: 'tr' | 'en', model: 'fast' | 'accurate', signal: AbortSignal, note: (text: string, done: number | null, said?: string) => void): Promise<Map<string, Word[]>> {
  const out = new Map<string, Word[]>(files.map((f) => [f.id, []])), jobs: Window[] = [], stop = () => { if (signal.aborted) throw new DOMException('Stopped', 'AbortError'); };
  busy++; clearTimeout(rest);
  try { return await run(); } finally { busy--; later(); }
  async function run() {
  note('Finding the speech', null);
  for (const f of files) {
    const pack = packer(f.id, (w) => jobs.push(w));
    for (let at = 0; at < f.duration - 0.1; ) {
      stop(); const b = await decodeAudio(f.file, at, Math.min(f.duration, at + 29)); if (!b) { at += 29; continue; }
      let a = mono(b, RATE); if (at + 29 < f.duration) a = a.slice(0, quietEnd(a));
      for (const [x, y] of pieces(a)) pack.add(level(a.slice(x, y)), at + x / RATE); at += Math.max(1, a.length / RATE);
    }
    pack.flush();
  }
  stop(); if (!jobs.length) return out;
  const all = jobs.reduce((n, j) => n + j.len, 0), part = jobs.map(() => 0), said = jobs.map(() => ''); let next = 0;
  const show = () => note('Listening', Math.min(0.99, part.reduce((a, b) => a + b, 0) / all), said.filter(Boolean).at(-1)?.slice(-90));
  let loaded = () => {}; const ready = new Promise<void>((ok) => { loaded = ok; }); if (ears.length) loaded();
  const work = async (ear: Ear, first: boolean) => {
    if (!first) await ready;
    for (let k = next++; k < jobs.length; k = next++) {
      const j = jobs[k], raw = await ear.hear(j.audio, model, lang, { load: (n) => { if (n >= 1) loaded(); else if (first) note('Loading the speech model', n); }, say: (t) => { said[k] += t; part[k] = Math.min(j.len * 0.95, said[k].length / 18); show(); } });
      part[k] = j.len; show(); out.get(j.file)!.push(...unpack(tidy(raw, 0, j.len), j.parts));
    }
  };
  let halt = () => {}; const halted = new Promise<never>((_, no) => { halt = () => { drop(); no(new DOMException('Stopped', 'AbortError')); }; }); signal.addEventListener('abort', halt, { once: true });
  try {
    const n = hands(jobs.length); while (ears.length < n) ears.push(make());
    // The second one starts after the first has the model, so it is downloaded once.
    await Promise.race([Promise.all(ears.slice(0, n).map((e, i) => work(e, i === 0))), halted]);
  } catch (e) { drop(); throw e; } finally { signal.removeEventListener('abort', halt); }
  out.forEach((l) => l.sort((a, b) => a.start - b.start)); return out;
  }
}
