/** MD5 as hex. Only used because Wikimedia sorts its files into folders by it. */
export function md5(text: string) {
  const b = new TextEncoder().encode(text), n = ((b.length + 8) >> 6) + 1, w = new Int32Array(n * 16); b.forEach((x, i) => (w[i >> 2] |= x << ((i % 4) * 8))); w[b.length >> 2] |= 128 << ((b.length % 4) * 8); w[n * 16 - 2] = b.length * 8;
  const S = [[7, 12, 17, 22], [5, 9, 14, 20], [4, 11, 16, 23], [6, 10, 15, 21]], h = [1732584193, -271733879, -1732584194, 271733878];
  for (let o = 0; o < w.length; o += 16) {
    let [a, x, c, d] = h;
    for (let i = 0; i < 64; i++) {
      const r = i >> 4, f = [(x & c) | (~x & d), (d & x) | (~d & c), x ^ c ^ d, c ^ (x | ~d)][r], g = [i, 5 * i + 1, 3 * i + 5, 7 * i][r] % 16;
      const t = (a + f + Math.floor(Math.abs(Math.sin(i + 1)) * 2 ** 32) + w[o + g]) | 0, s = S[r][i % 4]; a = d; d = c; c = x; x = (x + ((t << s) | (t >>> (32 - s)))) | 0;
    }
    [a, x, c, d].forEach((v, i) => (h[i] = (h[i] + v) | 0));
  }
  return h.map((v) => [0, 8, 16, 24].map((s) => ((v >>> s) & 255).toString(16).padStart(2, '0')).join('')).join('');
}
