/** What one small frame looks like: its pixels and how its colours are spread. */
export interface Look { t: number; px: Uint8Array; hist: Float32Array; light: number; spread: number; colour: number }
export function look(t: number, d: Uint8ClampedArray): Look {
  const n = d.length / 4, px = new Uint8Array(n * 3), hist = new Float32Array(64); let sum = 0, sq = 0, col = 0;
  for (let i = 0; i < n; i++) {
    const r = d[i * 4], g = d[i * 4 + 1], b = d[i * 4 + 2], y = (0.299 * r + 0.587 * g + 0.114 * b) / 255, hi = Math.max(r, g, b);
    px[i * 3] = r; px[i * 3 + 1] = g; px[i * 3 + 2] = b; hist[(r >> 6) * 16 + (g >> 6) * 4 + (b >> 6)] += 1 / n; sum += y; sq += y * y; col += hi ? (hi - Math.min(r, g, b)) / hi : 0;
  }
  return { t, px, hist, light: sum / n, spread: Math.sqrt(Math.max(0, sq / n - (sum / n) ** 2)), colour: col / n };
}
const change = (a: Look, b: Look) => { let p = 0, h = 0; for (let i = 0; i < a.px.length; i++) p += Math.abs(a.px[i] - b.px[i]); for (let i = 0; i < 64; i++) h += Math.abs(a.hist[i] - b.hist[i]); return (p / a.px.length / 255) * 2 + h / 2; };
const mid = (l: number[]) => [...l].sort((a, b) => a - b)[l.length >> 1] ?? 0;
/** Times where the picture jumps to another shot. Fast movement changes many frames in a row, a cut only one. */
export function findCuts(f: Look[]): { cuts: number[]; flashes: number } {
  const c = f.slice(1).map((x, i) => change(f[i], x)), cuts: number[] = []; let flashes = 0, flashed = -1;
  for (let i = 0; i < c.length; i++) {
    const near = [...c.slice(Math.max(0, i - 6), i), ...c.slice(i + 1, i + 7)]; if (c[i] < 0.3 || c[i] < 2.2 * mid(near) + 0.08) continue;
    const t = f[i + 1].t; const last = cuts.at(-1) ?? -9, white = f.some((x) => x.t >= last - 0.01 && x.t < t && x.light > 0.8);
    // A white flash between two shots jumps twice, but is one cut.
    if (t - last < (white ? 0.4 : 0.2)) { if (white && flashed !== last) { flashes++; flashed = last; } continue; } cuts.push(+t.toFixed(2));
  }
  return { cuts, flashes };
}
export interface Sound { bpm: number; beats: number[]; drops: number[]; pauses: number; silent: boolean }
export function facts(dur: number, seen: number, size: string, f: Look[], cuts: number[], flashes: number, s: Sound | null) {
  const edges = [0, ...cuts, seen], lens = edges.slice(1).map((t, i) => t - edges[i]), avg = (k: 'light' | 'spread' | 'colour') => f.reduce((a, x) => a + x[k], 0) / (f.length || 1), pct = (v: number) => `${Math.round(v * 100)}%`;
  const part = Array.from({ length: 5 }, (_, i) => cuts.filter((t) => t >= (i * seen) / 5 && t < ((i + 1) * seen) / 5).length), out = [`${dur.toFixed(1)} s long, ${size}${seen < dur - 0.5 ? `, first ${Math.round(seen)} s measured` : ''}`];
  out.push(cuts.length ? `${cuts.length} cuts, usual shot ${mid(lens).toFixed(1)} s, shortest ${Math.min(...lens).toFixed(1)} s, longest ${Math.max(...lens).toFixed(1)} s` : 'No hard cuts found');
  if (cuts.length > 4) out.push(`Cuts in each fifth of the video: ${part.join(', ')}`); if (flashes) out.push(`White flashes at cuts: ${flashes}`);
  if (s?.silent || !s) out.push('No sound'); else {
    const on = cuts.filter((t) => s.beats.some((b) => Math.abs(b - t) <= 0.08)).length, luck = s.beats.length > 1 ? Math.min(1, 0.16 / ((s.beats.at(-1)! - s.beats[0]) / (s.beats.length - 1))) : 0;
    out.push(s.bpm ? `Beat near ${s.bpm} bpm${s.drops.length ? `, sound gets much stronger at ${s.drops.map((d) => d.toFixed(1)).join(', ')} s` : ''}` : 'No clear beat');
    if (s.bpm && cuts.length > 4) out.push(`${pct(on / cuts.length)} of cuts land on a beat, ${pct(luck)} would by chance`); if (s.pauses) out.push(`${s.pauses} quiet pauses`);
  }
  out.push(`Brightness ${pct(avg('light'))}, contrast ${pct(avg('spread') * 2)}, colour strength ${pct(avg('colour'))}`); return out.join('\n');
}
