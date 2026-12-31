import { cleanShot, duration } from '../project/ops';
import type { Project } from '../project/types';
import { frameAt } from './stills';

type File = (id: string) => Blob | undefined;
const HEAD = [0, 0.1, 0.2, 0.3, 0.45, 0.6, 0.8, 1, 1.3], TAIL = [0.04, 0.15, 0.3, 0.45, 0.6, 0.8, 1, 1.3, 1.7, 2.1];
/** Seconds of darkness before the picture arrives. 0 when it opens bright, or when the whole start is meant to be dark. */
export function darkStart(light: number[], times = HEAD) { const best = Math.max(...light); if (light[0] >= 25 || light[0] >= best * 0.5) return 0; return times[light.findIndex((v) => v >= best * 0.6)] ?? 0; }
/** Seconds of plain black at the end. 0 when it is black all the way back. */
export function blackEnd(light: number[], times = TAIL) { const i = light.findIndex((v) => v >= 6); return i <= 0 ? 0 : times[i - 1]; }

async function lights(p: Project, times: number[], file: File) {
  const all: number[] = [];
  for (const t of times) { const c = await frameAt(p, Math.max(0, t), file, 48), d = c.getContext('2d')!.getImageData(0, 0, c.width, c.height).data; let s = 0; for (let i = 0; i < d.length; i += 4) s += d[i] * 0.299 + d[i + 1] * 0.587 + d[i + 2] * 0.114; all.push(s / (d.length / 4)); }
  return all;
}
/** Starts on the picture and stops before the black. dark is what is left of a dark opening that only a new plan can fix. */
export async function tidyEdges(p: Project, file: File): Promise<{ project: Project; dark: number }> {
  const total = duration(p); if (!p.shots.length || total < 4) return { project: p, dark: 0 };
  const cut = blackEnd(await lights(p, TAIL.map((t) => total - t), file)), last = p.shots.at(-1)!;
  // Only the last shot may shrink, and it must keep most of itself.
  if (cut && last.dur - cut > last.dur * 0.4) p = { ...p, shots: [...p.shots.slice(0, -1), { ...last, dur: last.dur - cut }] };
  const dark = darkStart(await lights(p, HEAD, file)), first = p.shots[0]; if (!dark) return { project: p, dark };
  if (p.media.find((m) => m.id === first.mediaId)?.kind === 'video') {
    const moved = cleanShot({ ...first, in: first.in + dark * first.speed }, p.media), next = { ...p, shots: [moved, ...p.shots.slice(1)] };
    if (Math.abs(moved.dur - first.dur) < 0.001) { const left = darkStart(await lights(next, HEAD, file)); if (left < dark) return { project: next, dark: left }; }
  }
  return { project: p, dark };
}
