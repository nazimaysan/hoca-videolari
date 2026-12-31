import { expect, it } from 'vitest';
import { applyPlan, cleanCaptions, newProject, split } from '../project/ops';
import type { Project } from '../project/types';
import { group, pagesOf, retype, spoken } from './captions';
import { level, packer, pieces, quietEnd, RATE, tidy, unpack, type Window } from './transcribe-core';

const words = ['Merhaba', 'nasılsın?', 'İyi', 'günler'].map((text, i) => ({ text, start: i, end: i + 0.8 }));
const make = (shots: object[]): Project => ({ ...applyPlan({ ...newProject('x', '9:16'), media: [{ id: 'clip1', name: 'a', kind: 'video', duration: 10, width: 1, height: 1, hasAudio: true, words, lang: 'tr' }] }, { shots }), captions: cleanCaptions({ words: 3 }) });
it('places words by cut and speed, and skips muted clips', () => {
  expect(spoken(make([{ mediaId: 'clip1', in: 1, dur: 1, speed: 2, volume: 1 }])).map((w) => [w.text, w.start])).toEqual([['nasılsın?', 0], ['İyi', 0.5]]);
  expect(spoken(make([{ mediaId: 'clip1', in: 0, dur: 4, volume: 0 }]))).toEqual([]);
});
it('keeps every word once when a shot is split', () => { const p = make([{ mediaId: 'clip1', in: 0, dur: 4, volume: 1 }]); expect(spoken(split(p, 1.4)).map((w) => w.text)).toEqual(words.map((w) => w.text)); });
it('breaks lines at sentence ends', () => { const p = make([{ mediaId: 'clip1', in: 0, dur: 4, volume: 1 }]); expect(group(spoken(p), 3).map((g) => g.words.length)).toEqual([2, 2]); });
it('retypes a line with more or fewer words', () => {
  const p = make([{ mediaId: 'clip1', in: 0, dur: 4, volume: 1 }]), q = retype(p, pagesOf(p)[0], 'Selam sen nasılsın?');
  expect(q.media[0].words!.map((w) => w.text)).toEqual(['Selam', 'sen', 'nasılsın?', 'İyi', 'günler']); expect(q.media[0].words![2].end).toBeCloseTo(1.8);
  expect(retype(p, pagesOf(p)[0], '').media[0].words!.length).toBe(2);
});
it('joins split words and finds the quiet spot', () => {
  expect(tidy([{ text: ' gel', start: 0, end: 0.3 }, { text: "'di", start: 0.3, end: null }, { text: ' [Müzik]', start: 1, end: 2 }], 10, 5)).toEqual([{ text: "gel'di", start: 10, end: 10.7 }]);
  const a = new Float32Array(10 * RATE).fill(0.5); a.fill(0, 7 * RATE, 7.4 * RATE); expect(quietEnd(a) / RATE).toBeCloseTo(7.1, 0);
});
it('splits at long silences, ignores clicks and raises quiet speech', () => {
  const a = new Float32Array(20 * RATE); for (let i = 0; i < a.length; i++) { const t = i / RATE; if ((t > 3 && t < 7) || (t > 12 && t < 15)) a[i] = 0.02 * Math.sin(t * 900); } a[9 * RATE] = 0.9;
  const p = pieces(a).map(([x, y]) => [x / RATE, y / RATE]); expect(p.length).toBe(2); expect(p[0][0]).toBeCloseTo(2.7, 0); expect(p[1][1]).toBeCloseTo(15.4, 0); expect(pieces(new Float32Array(RATE))).toEqual([]);
  const q = new Float32Array(20 * RATE); for (let i = 0; i < q.length; i++) { const t = i / RATE; q[i] = (t > 1 && t < 5 ? 0.002 : t > 14 && t < 19 ? 0.4 : 0) * Math.sin(t * 900); } expect(pieces(q).length).toBe(2);
  expect(Math.max(...level(a.slice(4 * RATE, 5 * RATE)))).toBeGreaterThan(0.5);
});
it('packs speech into full windows and puts words back in place', () => {
  const got: Window[] = [], p = packer('a', (w) => got.push(w), 10); p.add(new Float32Array(4 * RATE), 2); p.add(new Float32Array(3 * RATE), 20); p.add(new Float32Array(5 * RATE), 40); p.flush();
  expect(got.map((w) => w.parts.length)).toEqual([2, 1]); expect(got[0].len).toBeCloseTo(7.4);
  const words = unpack([{ text: 'a', start: 1, end: 2 }, { text: 'b', start: 5, end: 5.5 }, { text: 'c', start: 7, end: 9 }], got[0].parts); expect(words.map((w) => +w.start.toFixed(1))).toEqual([3, 20.6, 22.6]); expect(words[2].end).toBeCloseTo(23);
});
