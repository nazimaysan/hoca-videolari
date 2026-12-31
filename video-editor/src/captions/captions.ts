import { shotStarts } from '../project/ops';
import { shotTime } from '../project/speed';
import type { Captions, Project, Word } from '../project/types';

export interface Spoken extends Word { media: string; i: number }
export interface Page { start: number; end: number; words: Spoken[] }
/** Everything that can be heard on the timeline, speech first. */
export function heard(p: Project) {
  const ids = (l: (string | null)[]) => [...new Set(l)].filter((x): x is string => !!x && !!p.media.find((m) => m.id === x)?.hasAudio);
  const speech = ids([...p.shots.filter((s) => s.volume > 0).map((s) => s.mediaId), ...p.sounds.filter((s) => s.role === 'voice' && s.volume > 0).map((s) => s.mediaId)]);
  return { speech, music: ids(p.sounds.filter((s) => s.role === 'music' && s.volume > 0).map((s) => s.mediaId)).filter((x) => !speech.includes(x)) };
}
/** Words live with their clip, so captions follow every cut, move and speed change. */
export function spoken(p: Project): Spoken[] {
  const starts = shotStarts(p.shots), out: Spoken[] = [];
  const add = (media: string | null, from: number, len: number, at: number, when: (clip: number) => number) => {
    p.media.find((m) => m.id === media)?.words?.forEach((w, i) => { const mid = (w.start + w.end) / 2; if (mid < from || mid >= from + len) return; out.push({ text: w.text, media: media!, i, start: at + when(Math.max(0, w.start - from)), end: at + when(Math.min(from + len, w.end) - from) }); });
  };
  p.shots.forEach((s, k) => { if (s.volume > 0) add(s.mediaId, s.in, s.dur * s.speed, starts[k], (c) => shotTime(s, c)); });
  p.sounds.forEach((s) => { if (s.role !== 'sfx' && s.volume > 0) add(s.mediaId, s.in, s.dur, s.start, (c) => c); });
  return out.sort((a, b) => a.start - b.start);
}
export function group(words: Spoken[], max: number): Page[] {
  const pages: Spoken[][] = [];
  for (const w of words) { const l = pages.at(-1), prev = l?.at(-1); if (!l || !prev || l.length >= max || w.start - prev.end > 0.7 || w.media !== prev.media || w.i !== prev.i + 1 || /[.!?…]$/.test(prev.text)) pages.push([w]); else l.push(w); }
  return pages.map((l, i) => ({ words: l, start: l[0].start, end: Math.max(l[0].start + 0.1, Math.min(l.at(-1)!.end + 0.35, pages[i + 1]?.[0].start ?? Infinity)) }));
}
let memo: { shots: unknown; sounds: unknown; media: unknown; n: number; pages: Page[] } | null = null;
export function pagesOf(p: Project): Page[] {
  if (!p.captions) return [];
  if (!memo || memo.shots !== p.shots || memo.sounds !== p.sounds || memo.media !== p.media || memo.n !== p.captions.words) memo = { shots: p.shots, sounds: p.sounds, media: p.media, n: p.captions.words, pages: group(spoken(p), p.captions.words) };
  return memo.pages;
}
/** Rewrites one line of captions. New words share the time of the old ones by length. */
export function retype(p: Project, page: Page, text: string): Project {
  const next = text.trim().split(/\s+/).filter(Boolean), a = page.words[0], count = page.words.length;
  return { ...p, media: p.media.map((m) => {
    if (m.id !== a.media || !m.words) return m;
    const old = m.words.slice(a.i, a.i + count); let fresh: Word[];
    if (next.length === old.length) fresh = old.map((w, k) => ({ ...w, text: next[k] }));
    else { const from = old[0].start, len = old.at(-1)!.end - from, all = next.reduce((n, w) => n + w.length + 1, 0); let t = from; fresh = next.map((w) => { const d = (len * (w.length + 1)) / all, x = { text: w, start: t, end: t + d }; t += d; return x; }); }
    return { ...m, words: [...m.words.slice(0, a.i), ...fresh, ...m.words.slice(a.i + count)] };
  }) };
}
export const LOOKS: { name: string; style: Partial<Captions> }[] = [
  { name: 'Bold', style: { font: 'Montserrat', size: 0.09, color: '#ffffff', active: '#ffe14d', outline: '#111111', box: null, upper: true, words: 3, pop: true } },
  { name: 'One word', style: { font: 'Anton', size: 0.16, color: '#ffffff', active: '#ffffff', outline: '#111111', box: null, upper: true, words: 1, pop: true } },
  { name: 'Clean', style: { font: 'Inter', size: 0.06, color: '#ffffff', active: '#ffffff', outline: null, box: '#111111', upper: false, words: 6, pop: false } },
  { name: 'Marker', style: { font: 'Poppins', size: 0.075, color: '#111111', active: '#0b6b34', outline: null, box: '#ffffff', upper: false, words: 4, pop: true } },
];
