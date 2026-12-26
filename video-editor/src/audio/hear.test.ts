import { expect, it } from 'vitest';
import { applyPlan, newProject } from '../project/ops';
import { describe as profile } from './hear';

it('writes down loudness, peaks and pauses', () => {
  const loud = Array.from({ length: 200 }, (_, i) => (i >= 50 && i < 80 ? 0.0001 : i === 120 ? 0.9 : 0.1)), s = profile(loud);
  expect(s.pauses).toEqual([[5, 8]]); expect(s.loud).toContain(12); expect(s.voice).toBe(true); expect(s.levels[0]).toBe('9'); expect(s.levels[12]).toBe('0'); expect(s.levels.length).toBe(40);
  expect(profile(Array(100).fill(0))).toMatchObject({ levels: '', voice: false }); expect(profile(Array(100).fill(0.2)).voice).toBe(false);
});
it('adds captions only when asked and only with speech', () => {
  const p = newProject('x', '9:16'), m = { id: 'clip1', name: 'a', kind: 'video' as const, duration: 5, width: 1, height: 1, hasAudio: true };
  expect(applyPlan({ ...p, media: [m] }, { captions: { size: 0.1 } }).captions).toBeFalsy();
  const q = { ...p, media: [{ ...m, words: [{ text: 'a', start: 0, end: 1 }] }] }; expect(applyPlan(q, { captions: {} }).captions).toBeFalsy(); expect(applyPlan(q, { captions: { size: 0.1 } }).captions).toMatchObject({ size: 0.1, outline: '#111111' });
});
