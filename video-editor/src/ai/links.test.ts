import { expect, it } from 'vitest';
import { createHash } from 'node:crypto';
import { fileOf } from './flow';
import { md5 } from './md5';
const f = (url: string, free = true, checked = true) => fileOf({ url, free, checked });
it('gives the file only for free, checked finds', () => {
  expect(f('https://www.pexels.com/video/men-playing-football-3209828/')).toBe('https://www.pexels.com/download/video/3209828/');
  expect(f('https://commons.wikimedia.org/wiki/File:Big_Buck_Bunny_4K.webm')).toBe('https://upload.wikimedia.org/wikipedia/commons/c/c0/Big_Buck_Bunny_4K.webm?download');
  expect(f('https://www.pexels.com/video/men-3209828/', false)).toBe(null);
  expect(f('https://www.pexels.com/video/men-3209828/', true, false)).toBe(null);
  for (const t of ['', 'Gol_ş.webm', 'a'.repeat(55), 'b'.repeat(64), 'c'.repeat(200)]) expect(md5(t)).toBe(createHash('md5').update(t).digest('hex'));
  expect(f('https://www.youtube.com/watch?v=abc')).toBe(null);
  expect(f('https://pexels.com.example.com/video/3209828/')).toBe(null);
});
