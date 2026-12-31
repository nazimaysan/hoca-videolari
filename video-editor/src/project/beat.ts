import { cleanShot, duration, shotStarts } from './ops';
import type { Project } from './types';

/** Beats of the music in timeline time. */
export function beatsOf(p: Project): number[] {
  const total = duration(p), all = p.sounds.filter((s) => s.role === 'music' && s.volume > 0).flatMap((s) => (p.media.find((m) => m.id === s.mediaId)?.beats ?? []).filter((b) => b >= s.in - 0.01 && b < s.in + s.dur).map((b) => b - s.in + s.start));
  return all.filter((b) => b >= 0 && b <= total).sort((a, b) => a - b);
}
let memo: { shots: unknown; sounds: unknown; media: unknown; beats: number[] } | null = null;
export function beatsCached(p: Project) { if (!memo || memo.shots !== p.shots || memo.sounds !== p.sounds || memo.media !== p.media) memo = { shots: p.shots, sounds: p.sounds, media: p.media, beats: beatsOf(p) }; return memo.beats; }
/** Moves every cut that is close to a beat onto it. Text and effects that sat on a cut move along. Cuts next to speech stay. */
export function snapCuts(p: Project, reach = 0.2): { project: Project; moved: number } {
  const beats = beatsOf(p); if (beats.length < 4 || p.shots.length < 2) return { project: p, moved: 0 };
  const half = beats.flatMap((b, i) => (i + 1 < beats.length ? [b, (b + beats[i + 1]) / 2] : [b])), talks = (i: number) => { const s = p.shots[i]; return s.volume >= 0.4 && !!p.media.find((m) => m.id === s.mediaId)?.words?.some((w) => w.end > s.in && w.start < s.in + s.dur * s.speed); };
  const old = shotStarts(p.shots), total = duration(p), at = [...old, total]; let moved = 0;
  const near = (t: number, from: number[]) => from.reduce((a, b) => (Math.abs(b - t) < Math.abs(a - t) ? b : a), Infinity);
  for (let i = 1; i < old.length; i++) {
    if (talks(i - 1) || talks(i)) continue;
    // Quick runs may land between beats, longer shots only on them.
    const quick = Math.min(old[i] - old[i - 1], (old[i + 1] ?? total) - old[i]) < (beats[1] - beats[0]) * 0.8, b = near(old[i], quick ? half : beats), d = Math.abs(b - old[i]);
    if (d < 0.004 || d > reach || b - at[i - 1] < 0.12 || at[i + 1] - b < 0.12) continue; at[i] = b; moved++;
  }
  if (!moved) return { project: p, moved };
  const shots = p.shots.map((s, i) => cleanShot({ ...s, dur: at[i + 1] - at[i] }, p.media)), now = shotStarts(shots), follow = <T extends { start: number }>(x: T): T => { const i = old.findIndex((t) => Math.abs(t - x.start) < 0.07); return i > 0 ? { ...x, start: Math.max(0, x.start + now[i] - old[i]) } : x; };
  return { project: { ...p, shots, layers: p.layers.map(follow), sounds: p.sounds.map((s) => (s.sfx ? follow(s) : s)) }, moved };
}
