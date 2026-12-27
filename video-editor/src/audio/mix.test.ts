import { describe, expect, it } from 'vitest';
import { blackEnd, darkStart } from '../render/edges';
import { speechGain, spoken } from './mix';

const word = (start: number, end: number) => ({ text: 'x', start, end }), tone = (v: number, n = 8000) => Float32Array.from({ length: n }, (_, i) => Math.sin(i * 0.3) * v * Math.SQRT2);
describe('speech level', () => {
  it('finds speech inside a piece and joins close words', () => { expect(spoken([word(0, 1), word(5, 5.5), word(5.7, 6.2), word(8, 9)], 4, 8.5)).toEqual([[1, 2.2], [4, 4.5]].map((r) => r.map((v) => expect.closeTo(v, 5)))); expect(spoken(undefined, 0, 5)).toEqual([]); });
  it('lifts a quiet voice, lowers a loud one and leaves silence alone', () => { expect(speechGain(tone(0.03), 8000, [[0, 1]])).toBeCloseTo(6, 0); expect(speechGain(tone(0.3), 8000, [[0, 1]])).toBeCloseTo(0.6, 1); expect(speechGain(tone(0.005), 8000, [[0, 1]])).toBe(12); expect(speechGain(new Float32Array(8000), 8000, [[0, 1]])).toBe(1); expect(speechGain(tone(0.1), 8000, [])).toBe(1); });
});
describe('edges', () => {
  it('measures a dark opening but accepts a night scene', () => { expect(darkStart([4, 6, 20, 50, 80, 80, 80, 80, 80])).toBe(0.3); expect(darkStart([12, 12, 13, 12, 12, 13, 12, 12, 12])).toBe(0); expect(darkStart([90, 90, 90, 90, 90, 90, 90, 90, 90])).toBe(0); });
  it('measures a black ending', () => { expect(blackEnd([0, 0, 0, 0, 3, 40, 50, 50, 50, 50])).toBe(0.6); expect(blackEnd([30, 30, 30, 30, 30, 30, 30, 30, 30, 30])).toBe(0); expect(blackEnd(Array(10).fill(0))).toBe(0); });
});
