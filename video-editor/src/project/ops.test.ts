import { describe, expect, it } from 'vitest';
import { applyPlan, duration, moveShot, newProject, patchItem, quickCut, removeItem, shotAt, split } from './ops';
import type { Media, MotionLayer } from './types';
import { findBeats } from '../audio/beats';

const clip: Media = { id: 'c', name: 'c.mp4', kind: 'video', duration: 10, width: 1920, height: 1080, hasAudio: true };
const song: Media = { id: 's', name: 's.mp3', kind: 'audio', duration: 60, width: 0, height: 0, hasAudio: true, beats: Array.from({ length: 100 }, (_, i) => i * 0.5) };
const base = () => ({ ...newProject('test'), media: [clip, song] });

describe('timeline', () => {
  it('survives broken plans', () => {
    for (const bad of [null, 'x', [], { shots: 'no' }, { shots: [null, 4, {}], layers: [null, { kind: 'text' }], sounds: [{}] }]) expect(() => applyPlan(base(), bad)).not.toThrow();
    const p = applyPlan(base(), { shots: [{ mediaId: 'nope', dur: 'NaN' }], layers: [{ kind: 'text' }], sounds: [{ mediaId: 'nope' }] });
    expect(p.shots[0].mediaId).toBeNull(); expect(p.layers).toHaveLength(0); expect(p.sounds).toHaveLength(0);
  });
  it('keeps shots inside their clip and keeps the length when it can', () => {
    const p = applyPlan(base(), { shots: [{ mediaId: 'c', in: 9.5, dur: 2, speed: 2 }, { mediaId: 'c', in: 0, dur: 50 }] });
    expect(p.shots[0]).toMatchObject({ in: 6, dur: 2 }); expect(p.shots[1].dur).toBe(10);
  });
  it('trims layers and sounds to the end', () => {
    const p = applyPlan(base(), { shots: [{ mediaId: 'c', dur: 4 }], layers: [{ kind: 'text', text: 'a', start: 3, dur: 9 }, { kind: 'text', text: 'b', start: 8 }], sounds: [{ mediaId: 's' }] });
    expect(p.layers).toHaveLength(1); expect(p.layers[0].dur).toBe(1); expect(p.sounds[0].dur).toBe(4);
  });
  it('keeps motion code Claude did not send back, and fixes duplicate ids', () => {
    const a = applyPlan(base(), { shots: [{ dur: 5, id: 'x' }, { dur: 5, id: 'x' }], layers: [{ id: 'm', kind: 'motion', code: 'draw', dur: 2 }] });
    expect(new Set(a.shots.map((s) => s.id)).size).toBe(2);
    expect((applyPlan(a, { layers: [{ id: 'm', kind: 'motion', dur: 3 }] }).layers[0] as MotionLayer).code).toBe('draw');
  });
  it('splits, moves, patches and removes without changing the original', () => {
    const p = applyPlan(base(), { shots: [{ id: 'a', mediaId: 'c', in: 1, dur: 4, speed: 2 }, { id: 'b', dur: 1 }] }), copy = structuredClone(p);
    const s = split(p, 1);
    expect(s.shots.map((x) => x.dur)).toEqual([1, 3, 1]); expect(s.shots[1].in).toBe(3); expect(duration(s)).toBe(duration(p));
    expect(split(p, 0.01)).toBe(p); expect(moveShot(p, 'b', -1).shots[0].id).toBe('b'); expect(moveShot(p, 'b', 1)).toBe(p);
    expect(removeItem(p, 'a').shots).toHaveLength(1); expect(patchItem(p, 'a', { speed: 99 }).shots[0].speed).toBe(4);
    expect(shotAt(p.shots, 4.5)?.shot.id).toBe('b'); expect(p).toEqual(copy);
  });
  it('quick cut lands on beats', () => {
    let t = 0; for (const s of quickCut(base()).shots) { t += s.dur; expect(Math.abs((t * 2) % 1)).toBeLessThan(1e-6); }
  });
});
describe('beats', () => {
  for (const bpm of [90, 128, 150]) it(`finds ${bpm} bpm and the drop`, () => {
    const rate = 11025, x = new Float32Array(rate * 40), gap = 60 / bpm;
    for (let i = 0; i < x.length; i++) { const t = i / rate, p = t % gap; x[i] = (t < 20 ? 0.08 : 0.8) * Math.sin(2 * Math.PI * 60 * p) * Math.exp(-p * 18) + 0.01 * Math.sin(i * 12.9898); }
    const r = findBeats(x, rate);
    expect(Math.abs(r.bpm - bpm)).toBeLessThanOrEqual(3);
    const mid = r.beats.filter((b) => b > 5 && b < 35), err = mid.map((b) => Math.min(b % gap, gap - (b % gap)));
    expect(err.reduce((a, b) => a + b) / err.length).toBeLessThan(0.04);
    expect(Math.min(...r.drops.map((d) => Math.abs(d - 20)))).toBeLessThan(1);
  });
});

it('picks readable words for a graphic with no background of its own', () => {
  const make = (bg: string) => applyPlan(newProject('x', '9:16'), { shots: [{ mediaId: null, bg, dur: 4 }], layers: [{ kind: 'motion', start: 0, dur: 4, template: 'phone', params: { title: 'Hi' } }] }).layers[0];
  expect(make('#f1f1ef')).toMatchObject({ params: { ink: '#111111' } }); expect(make('#101010')).toMatchObject({ params: { ink: '#ffffff' } });
});
