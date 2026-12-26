import { decodeAudio, mono } from '../project/media';
import type { Word } from '../project/types';
import { level, pieces, quietEnd, RATE, tidy } from './transcribe-core';
import SpeechWorker from './worker?worker';

/** Runs on this device. Nothing is sent anywhere. */
export async function transcribe(files: { id: string; file: Blob; duration: number }[], lang: 'tr' | 'en', model: 'fast' | 'accurate', signal: AbortSignal, note: (text: string, done: number | null) => void): Promise<Map<string, Word[]>> {
  const w = new SpeechWorker(), out = new Map<string, Word[]>(), total = files.reduce((a, f) => a + f.duration, 0); let before = 0;
  const ask = (audio: Float32Array) => new Promise<{ text: string; start: number; end: number | null }[]>((ok, no) => {
    const stop = () => { w.terminate(); no(new DOMException('Stopped', 'AbortError')); }; if (signal.aborted) return stop(); signal.addEventListener('abort', stop, { once: true });
    w.onerror = () => no(new Error('This device could not run speech recognition. Close other apps and try again'));
    w.onmessage = ({ data }) => { if (data.load !== undefined) { if (data.load < 1) note('Loading the speech model', data.load); return; } signal.removeEventListener('abort', stop); if (data.error) no(new Error(data.error)); else ok(data.words); };
    w.postMessage({ base: document.baseURI, model, audio, lang }, [audio.buffer]);
  });
  try {
    for (const f of files) {
      const words: Word[] = [];
      for (let at = 0; at < f.duration - 0.1; ) {
        note('Listening', (before + at) / total); const b = await decodeAudio(f.file, at, Math.min(f.duration, at + 29)); if (signal.aborted) throw new DOMException('Stopped', 'AbortError');
        if (!b) { at += 29; continue; }
        let a = mono(b, RATE); if (at + 29 < f.duration) a = a.slice(0, quietEnd(a));
        const len = a.length / RATE; for (const [x, y] of pieces(a)) words.push(...tidy(await ask(level(a.slice(x, y))), at + x / RATE, (y - x) / RATE)); at += Math.max(1, len);
      }
      out.set(f.id, words); before += f.duration;
    }
    return out;
  } finally { w.terminate(); }
}
