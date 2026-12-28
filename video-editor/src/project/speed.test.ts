import { describe, expect, it } from 'vitest';
import { snapCuts } from './beat';
import { cleanShot, cleanSound, duration, newProject, shotStarts, split } from './ops';
import { clipTime, shotTime, speedAt } from './speed';
import { RAMPS, type Media } from './types';

const clip = { id: 'clip1', name: 'a', kind: 'video', duration: 60, width: 1920, height: 1080, hasAudio: false } as Media, song = { id: 'song1', name: 's', kind: 'audio', duration: 60, width: 0, height: 0, hasAudio: true, beats: Array.from({ length: 100 }, (_, i) => i * 0.5) } as Media;
const make = (durs: number[], extra: object = {}) => { const p = newProject('x'); p.media = [clip, song]; p.shots = durs.map((dur, i) => cleanShot({ id: `s${i}`, mediaId: 'clip1', in: i * 3, dur, ...extra }, p.media)); p.sounds = [cleanSound({ id: 'm', mediaId: 'song1', start: 0, in: 0, dur: 30, role: 'music' }, p.media)!]; return p; };
describe('speed ramps', () => {
  it('uses the same part of the clip as a steady shot and never runs backwards', () => { for (const ramp of RAMPS) { const s = { dur: 2, speed: 0.8, ramp }; expect(clipTime(s, 0)).toBe(0); expect(clipTime(s, 2)).toBeCloseTo(1.6); let last = -1; for (let t = 0; t <= 2; t += 0.05) { const v = clipTime(s, t); expect(v).toBeGreaterThan(last); last = v; expect(shotTime(s, v)).toBeCloseTo(t, 2); } } });
  it('is fast first and slow later', () => { const s = { dur: 1, speed: 1, ramp: 'fast-slow' as const }; expect(speedAt(s, 0)).toBeGreaterThan(2); expect(speedAt(s, 0.9)).toBeLessThan(0.7); });
  it('treats projects saved before ramps as steady', () => { const s = { dur: 2, speed: 2 } as Parameters<typeof clipTime>[0]; expect(clipTime(s, 1)).toBeCloseTo(2); expect(shotTime(s, 2)).toBeCloseTo(1, 2); });
  it('keeps the same pictures when a ramped shot is split', () => { const p = split(make([2], { ramp: 'fast-slow' }), 0.5), [a, b] = p.shots; expect(a.in + a.dur * a.speed).toBeCloseTo(b.in); expect(b.in + b.dur * b.speed).toBeCloseTo(2); expect(a.speed).toBeGreaterThan(b.speed); });
});
describe('beat snapping', () => {
  it('moves near cuts onto beats and keeps the length', () => { const p = make([1.08, 0.86, 1.2, 1]); p.layers = [{ id: 't', kind: 'text', start: 1.08, dur: 1, text: 'x' } as never]; const { project: q, moved } = snapCuts(p); expect(moved).toBe(3); expect(shotStarts(q.shots)[1]).toBeCloseTo(1); expect(shotStarts(q.shots)[2]).toBeCloseTo(2); expect(shotStarts(q.shots)[3]).toBeCloseTo(3); expect(duration(q)).toBeCloseTo(duration(p)); expect(q.layers[0].start).toBeCloseTo(1); });
  it('leaves cuts next to speech and songs without beats alone', () => { const p = make([1.08, 1.9]); p.shots[0].volume = 1; p.media = [{ ...clip, words: [{ text: 'a', start: 0.2, end: 0.6 }] }, song]; expect(snapCuts(p).moved).toBe(0); expect(snapCuts({ ...make([1.08, 1.9]), media: [clip, { ...song, beats: [] }] }).moved).toBe(0); });
});
