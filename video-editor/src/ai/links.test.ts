import { expect, it } from 'vitest';
import { fileOf } from './flow';
const f = (url: string, free = true, checked = true) => fileOf({ url, free, checked });
it('gives the file only for free, checked finds', () => {
  expect(f('https://www.pexels.com/video/men-playing-football-3209828/')).toBe('https://www.pexels.com/download/video/3209828/');
  expect(f('https://commons.wikimedia.org/wiki/File:Free_kick.webm')).toBe('https://commons.wikimedia.org/wiki/Special:Redirect/file/Free_kick.webm');
  expect(f('https://www.pexels.com/video/men-3209828/', false)).toBe(null);
  expect(f('https://www.pexels.com/video/men-3209828/', true, false)).toBe(null);
  expect(f('https://www.youtube.com/watch?v=abc')).toBe(null);
  expect(f('https://pexels.com.example.com/video/3209828/')).toBe(null);
});
