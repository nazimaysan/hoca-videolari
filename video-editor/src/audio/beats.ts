/** Finds the tempo, beats and drops of a song from mono samples. */
export function findBeats(x: Float32Array, rate: number) {
  const hop = Math.round(rate * 0.01), n = Math.floor(x.length / hop), fps = rate / hop;
  if (n < 100) return { bpm: 0, beats: [] as number[], drops: [] as number[] };
  // Low band (kick) and full band energy per 10 ms.
  const low = new Float32Array(n), full = new Float32Array(n), k = 1 - Math.exp((-2 * Math.PI * 160) / rate);
  let lp = 0;
  for (let i = 0; i < n; i++) { let a = 0, b = 0; for (let j = i * hop; j < (i + 1) * hop; j++) { lp += k * (x[j] - lp); a += lp * lp; b += x[j] * x[j]; } low[i] = Math.log1p(1000 * Math.sqrt(a / hop)); full[i] = Math.log1p(1000 * Math.sqrt(b / hop)); }
  const flux = new Float32Array(n);
  for (let i = 2; i < n; i++) flux[i] = Math.max(0, low[i] - low[i - 2]) * 1.5 + Math.max(0, full[i] - full[i - 2]);
  const on = new Float32Array(n), w = Math.round(fps * 0.4);
  let sum = 0;
  for (let i = 0; i < n + w; i++) { if (i < n) sum += flux[i]; if (i - 2 * w - 1 >= 0) sum -= flux[i - 2 * w - 1]; const c = i - w; if (c >= 0 && c < n) on[c] = Math.max(0, flux[c] - sum / (2 * w + 1)); }
  let best = 0, lag = 0;
  const score = (l: number) => { let s = 0; for (let i = l; i < n; i++) s += on[i] * on[i - l]; return s / (n - l); };
  for (let l = Math.round((fps * 60) / 190); l <= Math.round((fps * 60) / 65); l++) {
    const bpm = (fps * 60) / l, prior = Math.exp(-0.5 * (Math.log2(bpm / 120) / 0.9) ** 2), s = (score(l) + 0.5 * score(l * 2)) * prior;
    if (s > best) { best = s; lag = l; }
  }
  if (!lag) return { bpm: 0, beats: [], drops: [] };
  // Dynamic programming beat tracking, so slow tempo drift is followed.
  const c = new Float32Array(n), back = new Int32Array(n).fill(-1);
  let mean = 0; for (const v of on) mean += v; mean = mean / n || 1;
  for (let i = 0; i < n; i++) {
    let m = 0;
    for (let j = i - Math.round(lag * 1.5); j <= i - Math.round(lag * 0.6); j++) { if (j < 0) continue; const v = c[j] - 6 * Math.log((i - j) / lag) ** 2 * 10; if (v > m) { m = v; back[i] = j; } }
    c[i] = on[i] / mean + m;
  }
  let e = n - 1; for (let i = Math.max(0, n - lag); i < n; i++) if (c[i] > c[e]) e = i;
  const beats: number[] = []; for (let i = e; i >= 0; i = back[i]) beats.push(+(i / fps).toFixed(3));
  beats.reverse();
  // A drop is where the next 4 seconds are much louder than the last 4.
  const win = Math.round(fps * 4), pre = new Float64Array(n + 1); for (let i = 0; i < n; i++) pre[i + 1] = pre[i] + low[i];
  const jumps: [number, number][] = [];
  for (const b of beats) { const i = Math.round(b * fps); if (i < win / 2 || i + win > n) continue; const p = Math.max(0, i - win); jumps.push([(pre[i + win] - pre[i]) / win - (pre[i] - pre[p]) / (i - p), b]); }
  const drops: number[] = [];
  for (const [d, b] of jumps.sort((a, z) => z[0] - a[0])) { if (d < 0.4 || drops.length >= 3) break; if (drops.every((x) => Math.abs(x - b) > 8)) drops.push(b); }
  const gaps = beats.slice(1).map((b, i) => b - beats[i]).sort((a, z) => a - z);
  return { bpm: gaps.length ? Math.round(60 / gaps[gaps.length >> 1]) : 0, beats, drops: drops.sort((a, z) => a - z) };
}
