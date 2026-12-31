import type { Template } from '../project/types';
import type { Ctx, Graphic, Kit } from './kit';

const on = (bg: string) => { const n = parseInt(bg.slice(1), 16); return (n >> 16) * 0.3 + ((n >> 8) & 255) * 0.59 + (n & 255) * 0.11 > 150 ? '#111111' : '#ffffff'; };
const isHex = (v?: string) => !!v && /^#[0-9a-f]{6}$/i.test(v);
const out = (k: Kit, t: number, len = 0.3) => 1 - k.prog(t, k.dur - len, k.dur, k.ease.in);

/** A 3D phone turns to face you, wakes up and opens an app. */
function phone(k: Kit): Graphic {
  const p = k.params, bg = isHex(p.bg) ? p.bg : '', app = p.app || 'Firstcut', accent = isHex(p.accent) ? p.accent : '#111111', ink = on(accent);
  const lines = (p.lines || '').split('|').map((s) => s.trim()).filter(Boolean).slice(0, 5);
  const a = Math.min(1.1, k.dur * 0.28), wake = a * 0.75, open = Math.max(wake + 0.5, k.dur * 0.4);
  const { u } = k; let ph: ReturnType<Kit['phone']>;
  const icon = (x: Ctx, cx: number, cy: number, s: number, fill: string) => { x.fillStyle = fill; x.beginPath(); x.roundRect(cx - s / 2, cy - s / 2, s, s, s * 0.24); x.fill(); };
  return {
    setup() {
      ph = k.phone((x, w, h, t) => {
        const lit = k.prog(t, wake, wake + 0.35); x.fillStyle = '#000'; x.fillRect(0, 0, w, h); x.globalAlpha = lit;
        x.fillStyle = '#dfe3e6'; x.fillRect(0, 0, w, h); x.textAlign = 'center';
        const go = k.prog(t, open, open + 0.55, k.ease.inOut), home = k.prog(t, open - 0.45, open - 0.05);
        x.save(); x.globalAlpha = lit * (1 - home); x.fillStyle = '#16181a'; x.font = k.font('Inter', 128, 600); x.fillText(p.time || '9:41', w / 2, 300 - home * 60); x.restore();
        x.save(); x.globalAlpha = lit * home; const grey = ['#ffffff', '#b9c2c8', '#8f9aa1', '#eef1f2'];
        for (let i = 0; i < 16; i++) { const cx = 90 + (i % 4) * 120, cy = 170 + Math.floor(i / 4) * 140; if (i !== 5) icon(x, cx, cy + (1 - home) * (30 + i * 3), 92, grey[(i * 7) % 4]); }
        x.restore();
        // The app icon grows into the full screen.
        const s0 = 92, cx = k.lerp(210, w / 2, go), cy = k.lerp(310, h / 2, go), aw = k.lerp(s0, w, go), ah = k.lerp(s0, h, go);
        x.globalAlpha = lit * Math.max(home, go); x.fillStyle = accent; x.beginPath(); x.roundRect(cx - aw / 2, cy - ah / 2, aw, ah, k.lerp(22, 74, go)); x.fill();
        x.fillStyle = ink; k.fit(x, app, w * 0.8, k.lerp(16, 92, go)); x.textBaseline = 'middle';
        const up = k.prog(t, open + 0.7, open + 1.1, k.ease.inOut) * (lines.length ? 1 : 0); x.fillText(app, cx, k.lerp(cy, 190, up));
        lines.forEach((l, i) => { const e = k.prog(t, open + 0.95 + i * 0.12, open + 1.45 + i * 0.12); x.globalAlpha = e; x.fillStyle = ink; x.beginPath(); x.roundRect(40, 300 + i * 148 + (1 - e) * 40, w - 80, 128, 28); x.fill(); x.fillStyle = accent; x.textAlign = 'left'; k.fit(x, l, w - 150, 42, 'Inter', 600); x.fillText(l, 76, 366 + i * 148 + (1 - e) * 40); x.textAlign = 'center'; });
        x.globalAlpha = 1; x.textBaseline = 'alphabetic';
      }, isHex(p.color) ? p.color : '#2a2b2e');
    },
    draw(ctx, t) {
      if (bg) { ctx.fillStyle = bg; ctx.fillRect(0, 0, k.w, k.h); }
      const e = k.prog(t, 0, a * 1.5), end = 1 - out(k, t, 0.35), { camera } = k.stage(), tall = k.h >= k.w;
      ph.group.position.set(!tall && p.title ? 2.6 : 0, (1 - e) * -8 + (p.title && tall ? -0.75 : 0) + Math.sin(t * 1.4) * 0.05 - end * 8, 0);
      ph.group.rotation.set((1 - e) * 0.7 + 0.04 * Math.sin(t), (1 - e) * -4.4 + 0.28 * Math.cos(t * 0.8) * (1 - k.prog(t, open, open + 0.8) * 0.7), (1 - e) * 0.35);
      camera.position.z = k.lerp(tall ? 17.5 : 12.5, tall ? 16 : 11.8, k.prog(t, open, k.dur, k.ease.inOut));
      ph.update(t); k.render3D(ctx);
      if (p.title) { const q = k.prog(t, open * 0.6, open * 0.6 + 0.6); ctx.globalAlpha = q * (1 - end); ctx.fillStyle = isHex(p.ink) ? p.ink : bg ? on(bg) : '#ffffff'; ctx.textAlign = tall ? 'center' : 'left'; ctx.textBaseline = 'middle'; k.fit(ctx, p.title, tall ? k.w * 0.86 : k.w * 0.42, 118 * u); ctx.fillText(p.title, tall ? k.w / 2 : k.w * 0.08, (tall ? k.h * 0.11 : k.h / 2) + (1 - q) * 50 * u); ctx.globalAlpha = 1; }
    },
  };
}
/** Words slam in one after another, each on its own line. */
function title(k: Kit): Graphic {
  const p = k.params, words = (p.text || 'Title').split(/\s+/).slice(0, 8), font = (p.font || 'Anton') as 'Anton', gap = Math.min(0.14, (k.dur * 0.4) / words.length);
  return { draw(ctx, t) {
    if (isHex(p.bg)) { ctx.fillStyle = p.bg; ctx.fillRect(0, 0, k.w, k.h); }
    ctx.fillStyle = isHex(p.color) ? p.color : isHex(p.bg) ? on(p.bg) : '#ffffff'; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    const sizes = words.map((w) => k.fit(ctx, w, k.w * 0.86, Math.min(k.h * 0.2, k.w * 0.34), font)), total = sizes.reduce((a, s) => a + s * 1.08, 0), f = Math.min(1, (k.h * 0.8) / total);
    let y = (k.h - total * f) / 2; const o = out(k, t, 0.2);
    words.forEach((w, i) => { const s = sizes[i] * f, e = k.prog(t, i * gap, i * gap + 0.28); y += s * 0.54; ctx.save(); ctx.globalAlpha = Math.min(1, e * 1.6) * o; ctx.translate(k.w / 2, y); const z = k.lerp(1.7, 1, e) * (1 + t * 0.012); ctx.scale(z, z); ctx.font = k.font(font, s); ctx.fillText(w, 0, 0); ctx.restore(); y += s * 0.54; });
  } };
}
/** A broadcast style score bar: home, away, homeScore, awayScore, note. */
function score(k: Kit): Graphic {
  const p = k.params, { u } = k, c = isHex(p.accent) ? p.accent : '#0f7a3d';
  return { draw(ctx, t) {
    const e = k.prog(t, 0, 0.45), n = k.prog(t, 0.2, 0.6), o = out(k, t), h = 148 * u, side = 360 * u, mid = 250 * u, y = k.h * (p.pos === 'bottom' ? 0.8 : 0.1), cx = k.w / 2;
    ctx.save(); ctx.globalAlpha = o; ctx.beginPath(); ctx.rect(cx - (side + mid / 2) * e, y, (side * 2 + mid) * e, h * 2); ctx.clip();
    ctx.fillStyle = '#ffffff'; ctx.fillRect(cx - side - mid / 2, y, side * 2 + mid, h); ctx.fillStyle = c; ctx.fillRect(cx - mid / 2, y, mid, h);
    ctx.textBaseline = 'middle'; ctx.textAlign = 'center'; ctx.fillStyle = '#111111';
    for (const [name, x] of [[p.home || 'HOME', cx - mid / 2 - side / 2], [p.away || 'AWAY', cx + mid / 2 + side / 2]] as const) { k.fit(ctx, name, side * 0.84, 92 * u, 'Bebas Neue'); ctx.fillText(name, x, y + h * 0.54); }
    ctx.fillStyle = '#ffffff'; k.fit(ctx, `${p.homeScore ?? 0} - ${p.awayScore ?? 0}`, mid * 0.84, 100 * u, 'Anton'); ctx.fillText(`${p.homeScore ?? 0} - ${p.awayScore ?? 0}`, cx, y + h * 0.53);
    if (p.note) { const nw = mid * 1.9, ny = y + h - h * 0.6 * (1 - n); ctx.beginPath(); ctx.rect(cx - nw, y + h, nw * 2, h); ctx.clip(); ctx.fillStyle = '#111111'; ctx.fillRect(cx - nw / 2, ny, nw, h * 0.58); ctx.fillStyle = '#ffffff'; k.fit(ctx, p.note, nw * 0.88, 48 * u, 'Inter', 600); ctx.fillText(p.note, cx, ny + h * 0.3); }
    ctx.restore();
  } };
}
/** Player name card: name, detail, number. */
function player(k: Kit): Graphic {
  const p = k.params, { u } = k, c = isHex(p.accent) ? p.accent : '#0f7a3d', H = 176 * u, D = 78 * u, pad = 34 * u;
  return { draw(ctx, t) {
    const x = k.w * 0.06, y = k.h * 0.7, o = out(k, t), a = k.prog(t, 0, 0.4), b = k.prog(t, 0.12, 0.55), d = k.prog(t, 0.24, 0.65), tall = H + (p.detail ? D : 0), nw = p.number ? 230 * u : 0, W = k.w * 0.88;
    ctx.save(); ctx.globalAlpha = o; ctx.textBaseline = 'middle';
    if (p.number) { ctx.save(); ctx.beginPath(); ctx.rect(x, y, nw, tall); ctx.clip(); ctx.fillStyle = c; ctx.fillRect(x, y + tall * (1 - a), nw, tall); ctx.fillStyle = on(c); ctx.textAlign = 'center'; k.fit(ctx, p.number, nw * 0.76, tall * 0.72, 'Anton'); ctx.fillText(p.number, x + nw / 2, y + tall * (0.52 + 1 - a)); ctx.restore(); }
    // Accents such as the dots on a capital U stand well above the letters, so centre the real outline.
    ctx.textAlign = 'left'; const name = p.name || 'PLAYER'; k.fit(ctx, name, W - nw - pad * 2, 116 * u, 'Anton'); const m = ctx.measureText(name), my = (m.actualBoundingBoxAscent - m.actualBoundingBoxDescent) / 2;
    ctx.save(); ctx.beginPath(); ctx.rect(x + nw, y, (m.width + pad * 2) * b, H); ctx.clip(); ctx.fillStyle = '#ffffff'; ctx.fillRect(x + nw, y, W, H); ctx.fillStyle = '#111111'; ctx.fillText(name, x + nw + pad - (1 - b) * 60 * u, y + H / 2 + my); ctx.restore();
    if (p.detail) { k.fit(ctx, p.detail, W - nw - pad * 2, 46 * u, 'Inter', 600); const dw = ctx.measureText(p.detail).width; ctx.beginPath(); ctx.rect(x + nw, y + H, (dw + pad * 2) * d, D); ctx.clip(); ctx.fillStyle = '#111111'; ctx.fillRect(x + nw, y + H, W, D); ctx.fillStyle = '#ffffff'; ctx.fillText(p.detail, x + nw + pad, y + H + D * 0.52); }
    ctx.restore();
  } };
}
/** A number counts up: from, to, prefix, suffix, label. */
function counter(k: Kit): Graphic {
  const p = k.params, a = Number(p.from) || 0, b = Number(p.to) || 100, dec = /\.(\d+)/.exec(p.to || '')?.[1].length ?? 0;
  return { draw(ctx, t) {
    if (isHex(p.bg)) { ctx.fillStyle = p.bg; ctx.fillRect(0, 0, k.w, k.h); }
    const e = k.prog(t, 0.1, k.dur * 0.65, k.ease.out), v = (p.prefix || '') + k.lerp(a, b, e).toLocaleString('en-US', { minimumFractionDigits: dec, maximumFractionDigits: dec }) + (p.suffix || ''), full = (p.prefix || '') + b.toLocaleString('en-US') + (p.suffix || '');
    ctx.globalAlpha = Math.min(1, t * 6) * out(k, t); ctx.fillStyle = isHex(p.color) ? p.color : isHex(p.bg) ? on(p.bg) : '#ffffff'; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    const s = k.fit(ctx, full, k.w * 0.84, 340 * k.u, 'Anton'), z = 1 + 0.06 * Math.exp(-Math.abs(t - k.dur * 0.6) * 9); ctx.save(); ctx.translate(k.w / 2, k.h / 2); ctx.scale(z, z); ctx.fillText(v, 0, 0); ctx.restore();
    if (p.label) { k.fit(ctx, p.label, k.w * 0.8, 58 * k.u, 'Inter', 600); ctx.fillText(p.label, k.w / 2, k.h / 2 + s * 0.62 + 40 * k.u); }
    ctx.globalAlpha = 1;
  } };
}
export const templates: Record<Template, (k: Kit) => Graphic> = { phone, title, score, player, counter };
