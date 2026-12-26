import type { Word } from '../project/types';

export const RATE = 16000;
/** Ends a piece at the quietest moment of its last seconds, so no word is cut in half. */
export function quietEnd(a: Float32Array, search = 6 * RATE, win = RATE / 10) {
  let best = a.length, low = Infinity;
  for (let i = Math.max(win, a.length - search); i + win <= a.length; i += win / 2) { let s = 0; for (let j = i; j < i + win; j++) s += a[j] * a[j]; if (s < low) { low = s; best = i + win / 2; } }
  return best;
}
/** Joins pieces such as "gel" and "'di" and drops what the model invents over silence. */
export function tidy(raw: { text: string; start: number; end: number | null }[], from: number, len: number): Word[] {
  const out: Word[] = [];
  for (const w of raw) {
    const text = w.text.replace(/\[[^\]]*\]|\([^)]*\)|♪/g, ''), s = Math.min(len, Math.max(0, w.start)), e = Math.min(len, Math.max(s + 0.08, w.end ?? s + 0.4)), l = out.at(-1); if (!text.trim()) continue;
    if (l && !/^\s/.test(w.text)) { l.text += text.trim(); l.end = from + e; continue; }
    out.push({ text: text.trim(), start: from + s, end: from + e });
  }
  // A looping model puts many words on one instant.
  return out.filter((w, i) => !(i > 2 && w.start - out[i - 3].start < 0.05)).filter((w, i, out) => !(w.text === out[i - 1]?.text && w.text === out[i - 2]?.text && w.text === out[i - 3]?.text));
}
/** Finds where someone speaks. The model writes nothing, or invents words, when a piece opens with a long silence. */
export function pieces(a: Float32Array): [number, number][] {
  const win = RATE / 20, loud: number[] = []; for (let i = 0; i + win <= a.length; i += win) { let s = 0; for (let j = i; j < i + win; j++) s += a[j] * a[j]; loud.push(Math.sqrt(s / win)); }
  const top = [...loud].sort((x, y) => x - y)[Math.floor(loud.length * 0.95)] ?? 0; if (top < 0.0008) return [];
  const out: [number, number][] = [], gap = 1.4 * RATE;
  // Three windows in a row, so a click on its own does not count as speech.
  for (let i = 1; i < loud.length - 1; i++) { if (Math.min(loud[i - 1], loud[i], loud[i + 1]) < top * 0.06) continue; const from = (i - 1) * win, to = (i + 2) * win, l = out.at(-1); if (l && (from - l[1] < gap || l[1] - l[0] < 2 * RATE)) l[1] = to; else out.push([from, to]); }
  return out.map(([x, y]) => [Math.max(0, x - RATE * 0.3), Math.min(a.length, y + RATE * 0.4)]);
}
/** Brings quiet speech up to a normal level, ignoring single clicks. */
export function level(a: Float32Array) {
  const some: number[] = []; for (let i = 0; i < a.length; i += 7) some.push(Math.abs(a[i])); const g = Math.min(60, 0.6 / (some.sort((x, y) => x - y)[Math.floor(some.length * 0.995)] || 1));
  for (let i = 0; i < a.length; i++) a[i] = Math.max(-1, Math.min(1, a[i] * g)); return a;
}
