import { expect, it } from 'vitest';
import { grid, planFrames, readScenes } from './watch';
it('looks at the whole clip and closer where something happens', () => {
  const t = planFrames(60, 100, [30]); expect(t.length).toBeGreaterThan(65); expect(t.length).toBeLessThanOrEqual(100); expect(t[0]).toBeLessThan(1); expect(t.at(-1)!).toBeGreaterThan(59);
  expect(Math.max(...t.slice(1).map((x, i) => x - t[i]))).toBeLessThan(1.1); expect(t.filter((x) => Math.abs(x - 30) <= 0.7).length).toBeGreaterThanOrEqual(5); expect(new Set(t).size).toBe(t.length);
  for (const d of [0.2, 0.9, 3]) { const s = planFrames(d, 8, [0, d]); expect(s.length).toBeGreaterThan(3); expect(s.every((x) => x >= 0 && x <= d)).toBe(true); }
});
it('keeps images readable for every shape', () => { for (const [w, h] of [[1920, 1080], [1080, 1920], [1080, 1080], [400, 3000], [3000, 400]]) { const g = grid(w, h); expect(g.per).toBeGreaterThan(0); if (h < w * 3) expect((g.per / g.cols) * (g.w * h / w + 28)).toBeLessThan(1580); } });
it('refuses broken notes', () => {
  const s = readScenes([{ from: 2, to: 99, what: 'the  shot', good: 9, x: 'a', y: 2 }, { from: 5, to: 4, what: 'x' }, { from: 0, to: 1, what: '' }, { to: 1, what: 'x' }, null, { from: 0, to: 2, what: 'run up', good: 2 }], 10);
  expect(s).toEqual([{ from: 0, to: 2, what: 'run up', good: 2, x: 0.5, y: 0.5 }, { from: 2, to: 10, what: 'the shot', good: 5, x: 0.5, y: 1 }]);
});
