import type { Ramp, Shot } from './types';

// A speed ramp spends the same seconds of the clip as a steady shot, only unevenly. in, dur and speed keep their meaning, so speed is the average.
const N = 96, ease = (x: number) => { const v = Math.min(1, Math.max(0, x)); return v * v * (3 - 2 * v); }, mix = (a: number, b: number, x: number) => a + (b - a) * ease(x);
const RATE: Record<Exclude<Ramp, 'none'>, (k: number) => number> = {
  'fast-slow': (k) => mix(2.6, 0.45, (k - 0.12) / 0.26),
  'slow-fast': (k) => mix(0.45, 2.6, (k - 0.6) / 0.28),
  'fast-slow-fast': (k) => (k < 0.5 ? mix(2.4, 0.35, (k - 0.08) / 0.24) : mix(0.35, 2.4, (k - 0.68) / 0.24)),
};
const table = Object.fromEntries(Object.entries(RATE).map(([name, f]) => { const sum = [0]; for (let i = 0; i < N; i++) sum.push(sum[i] + f((i + 0.5) / N) / N); return [name, sum.map((v) => v / sum[N])]; })) as Record<string, number[]>;
type Timed = Pick<Shot, 'dur' | 'speed' | 'ramp'>;
/** Part of the clip used after part k of the shot, both 0 to 1. */
const used = (r: Ramp, k: number) => { const x = Math.min(1, Math.max(0, k)), t = table[r]; if (!t) return x; const i = Math.min(N - 1, Math.floor(x * N)); return t[i] + (t[i + 1] - t[i]) * (x * N - i); };
/** Seconds of the clip that have passed t seconds into the shot. */
export const clipTime = (s: Timed, t: number) => s.dur * s.speed * used(s.ramp, t / s.dur);
/** The other way round: when something at this point of the clip shows in the shot. */
export function shotTime(s: Timed, clip: number) { if (s.ramp === 'none') return clip / s.speed; let a = 0, b = 1; const want = clip / (s.dur * s.speed); for (let i = 0; i < 18; i++) { const m = (a + b) / 2; if (used(s.ramp, m) < want) a = m; else b = m; } return ((a + b) / 2) * s.dur; }
/** Playing speed t seconds into the shot. */
export const speedAt = (s: Timed, t: number) => { const d = s.dur / N, a = Math.min(Math.max(0, t), s.dur - d); return (clipTime(s, a + d) - clipTime(s, a)) / d; };
