import type { Project } from '../project/types';
import { WEIGHT } from '../render/fonts';
import type { Ctx } from '../render/frame';
import { pagesOf } from './captions';

export function drawCaptions(ctx: Ctx, p: Project, t: number) {
  const c = p.captions; if (!c?.show) return; const page = pagesOf(p).find((x) => t >= x.start && t < x.end); if (!page) return;
  const { width: W, height: H } = p, max = W * 0.86; let size = c.size * Math.min(W, H);
  const say = page.words.map((w) => (c.upper ? w.text.toLocaleUpperCase(p.media.find((m) => m.id === w.media)?.lang ?? 'en') : w.text)), set = () => { ctx.font = `${WEIGHT[c.font]} ${size}px "${c.font}", "Inter", sans-serif`; };
  ctx.save(); set(); const widest = Math.max(...say.map((w) => ctx.measureText(w).width)); if (widest > max) { size *= max / widest; set(); }
  const gap = ctx.measureText(' ').width * (c.outline ? 1.25 : 1), lines: { k: number; x: number; w: number }[][] = [[]], wide = [0];
  say.forEach((s, k) => { const w = ctx.measureText(s).width; let l = lines.length - 1; if (lines[l].length && wide[l] + gap + w > max) { lines.push([]); wide.push(0); l++; } const x = lines[l].length ? wide[l] + gap : 0; lines[l].push({ k, x, w }); wide[l] = x + w; });
  const lh = size * 1.24, hh = (lines.length * lh) / 2, y = Math.min(H - hh - H * 0.03, Math.max(hh + H * 0.03, c.y * H)); let now = 0; page.words.forEach((w, k) => { if (w.start <= t + 0.02) now = k; });
  ctx.textBaseline = 'middle'; ctx.textAlign = 'left'; ctx.lineJoin = 'round'; ctx.translate(W / 2, y);
  if (c.pop) { const a = t - page.start, z = 1 - 0.22 * Math.exp(-22 * a) * Math.cos(26 * a); ctx.scale(z, z); }
  if (c.box) { ctx.fillStyle = c.box; const pad = size * 0.34; lines.forEach((_, l) => { ctx.beginPath(); ctx.roundRect(-wide[l] / 2 - pad, (l - lines.length / 2) * lh - size * 0.06, wide[l] + pad * 2, lh + size * 0.12, size * 0.2); ctx.fill(); }); }
  const each = (fn: (s: string, x: number, yy: number, k: number) => void) => lines.forEach((line, l) => line.forEach(({ k, x }) => fn(say[k], x - wide[l] / 2, (l + 0.5 - lines.length / 2) * lh + size * 0.04, k)));
  if (c.outline) { ctx.strokeStyle = c.outline; ctx.lineWidth = size * 0.2; each((s, x, yy) => ctx.strokeText(s, x, yy)); }
  each((s, x, yy, k) => { ctx.fillStyle = k === now ? c.active : c.color; ctx.fillText(s, x, yy); }); ctx.restore();
}
