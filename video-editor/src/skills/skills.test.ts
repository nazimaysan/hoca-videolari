import { expect, it } from 'vitest';
import { facts, findCuts, look } from './measure';
import { cleanSkill, merge, type Skill } from './store';
const S = 16;
/** A shot is a moving pattern in its own colours. */
const frame = (t: number, shot: number, speed: number) => { const d = new Uint8ClampedArray(S * S * 4); for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) { const v = 0.5 + 0.5 * Math.sin((x + t * speed) * 0.6 + y * 0.3 * (shot % 3)), i = (y * S + x) * 4; d[i] = v * [220, 40, 90][shot % 3]; d[i + 1] = v * [60, 200, 90][shot % 3]; d[i + 2] = v * [40, 80, 230][shot % 3]; } return look(t, d); };
const film = (cuts: number[], len: number, speed: number) => Array.from({ length: Math.round(len * 13) }, (_, i) => i / 13).map((t) => frame(t, cuts.filter((c) => t >= c).length, speed));
it('finds cuts and not movement', () => {
  const at = [1, 2.2, 2.7, 4], got = findCuts(film(at, 6, 8)).cuts; expect(got.length).toBe(4); got.forEach((t, i) => expect(Math.abs(t - at[i])).toBeLessThan(0.1));
  expect(findCuts(film([], 6, 30)).cuts).toEqual([]);
  const w = film([2], 4, 8).map((x) => (x.t >= 2 && x.t < 2.25 ? look(x.t, new Uint8ClampedArray(S * S * 4).fill(255)) : x)); expect(findCuts(w)).toEqual({ cuts: [expect.closeTo(2, 1)], flashes: 1 });
});
it('says how many cuts land on a beat', () => { const beats = Array.from({ length: 13 }, (_, i) => i * 0.5); expect(facts(6, 6, '1x1', film([], 6, 1), [1, 2, 3, 4, 5.25], 0, { bpm: 120, beats, drops: [], pauses: 0, silent: false })).toMatch(/80% of cuts land on a beat, 32% would by chance/); });
it('keeps the newest copy and refuses broken ones', () => {
  const a: Skill = { id: 'skill-a', name: 'A', summary: '', rules: 'x', facts: '', from: '', updated: 1 };
  expect(merge([a], [{ ...a, name: 'B', updated: 2 }]).map((x) => x.name)).toEqual(['B']); expect(cleanSkill({ id: '../x', name: 'A' })).toBe(null); expect(cleanSkill({ id: 'skill-a', name: ' ' })).toBe(null); expect(cleanSkill(undefined)).toBe(null);
});
