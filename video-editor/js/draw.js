// Text, caption and shape drawing on canvas. All flat fills, no gradients.
import { dims, val } from './state.js';

export const CAP_STYLES = {
  clean:   { name: 'Clean box', font: '700 {s}px Inter', color: '#ffffff', box: '#111111e6', pad: .35, upper: false },
  pop:     { name: 'Bold pop', font: '400 {s}px Anton', color: '#ffe600', stroke: '#000000', sw: .14, upper: true, scale: 1.25 },
  karaoke: { name: 'Word by word', font: '800 {s}px Inter', color: '#ffffff', stroke: '#000000', sw: .12, upper: true, hi: '#2f6bff' },
  minimal: { name: 'Minimal', font: '600 {s}px Inter', color: '#ffffff', stroke: '#00000099', sw: .08, upper: false, scale: .8 },
  boxed:   { name: 'Blue box', font: '800 {s}px Inter', color: '#ffffff', box: '#2f6bff', pad: .4, upper: false },
  news:    { name: 'Lower third', font: '700 {s}px Inter', color: '#111111', box: '#ffffff', pad: .45, upper: false, left: true, bar: '#e2600b' },
  title:   { name: 'Big title', font: '400 {s}px "Bebas Neue"', color: '#ffffff', stroke: '#00000066', sw: .05, upper: true, scale: 2 },
  plain:   { name: 'Plain', font: '600 {s}px Inter', color: '#ffffff', upper: false },
};

function wrap(ctx, text, maxW) {
  const out = [];
  for (const para of String(text).split('\n')) {
    const words = para.split(/\s+/).filter(Boolean); let line = '';
    for (const w of words) {
      const test = line ? line + ' ' + w : w;
      if (ctx.measureText(test).width > maxW && line) { out.push(line); line = w; } else line = test;
    }
    out.push(line);
  }
  return out;
}

function rr(ctx, x, y, w, h, r) {
  ctx.beginPath(); ctx.moveTo(x + r, y); ctx.arcTo(x + w, y, x + w, y + h, r); ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r); ctx.arcTo(x, y, x + w, y, r); ctx.closePath();
}

export function drawText(ctx, c, t, W, H, ex, isCaption) {
  const st = CAP_STYLES[c.style] || CAP_STYLES.clean;
  const [PW] = dims(); const k = W / PW;
  const sc = val(c, 'scale', t) * (ex ? ex.s : 1);
  const size = Math.max(6, (c.size || 64) * (st.scale || 1) * k * sc);
  ctx.save();
  ctx.translate(W / 2 + val(c, 'x', t) * k + (ex ? ex.x : 0), H / 2 + val(c, 'y', t) * k);
  ctx.rotate((val(c, 'rotate', t) || 0) * Math.PI / 180);
  ctx.font = st.font.replace('{s}', size.toFixed(1));
  ctx.textBaseline = 'middle'; ctx.lineJoin = 'round';
  const raw = st.upper ? String(c.text || '').toUpperCase() : String(c.text || '');
  const lines = wrap(ctx, raw, W * 0.86);
  const lh = size * 1.18;
  const widths = lines.map(l => ctx.measureText(l).width);
  const maxW = Math.max(1, ...widths);
  const totalH = lh * lines.length;
  const left = !!st.left;
  ctx.textAlign = left ? 'left' : 'center';
  const ox = left ? -maxW / 2 : 0;
  const color = c.color && c.color !== '#ffffff' && !st.box ? c.color : st.color;

  if (st.box) {
    const p = size * st.pad;
    ctx.fillStyle = st.box;
    if (left) {
      rr(ctx, ox - p, -totalH / 2 - p * .6, maxW + p * 2, totalH + p * 1.2, size * .18); ctx.fill();
      if (st.bar) { ctx.fillStyle = st.bar; ctx.fillRect(ox - p, -totalH / 2 - p * .6, size * .18, totalH + p * 1.2); }
    } else lines.forEach((l, i) => {
      const w = widths[i], y = -totalH / 2 + lh * i;
      rr(ctx, -w / 2 - p, y - p * .25, w + p * 2, lh + p * .5, size * .2); ctx.fill();
    });
  }

  // karaoke: highlight the current word
  let hiIdx = -1;
  if (st.hi) {
    const n = raw.split(/\s+/).filter(Boolean).length;
    hiIdx = Math.min(n - 1, Math.floor(((t - c.start) / (c.dur || 1)) * n));
  }
  let wi = 0;
  lines.forEach((l, i) => {
    const y = -totalH / 2 + lh * i + lh / 2;
    if (st.hi) {
      const words = l.split(' '); let x = -widths[i] / 2; const space = ctx.measureText(' ').width;
      ctx.textAlign = 'left';
      for (const w of words) {
        const ww = ctx.measureText(w).width;
        if (wi === hiIdx) { ctx.fillStyle = st.hi; rr(ctx, x - size * .12, y - lh / 2 + size * .05, ww + size * .24, lh - size * .1, size * .15); ctx.fill(); }
        if (st.stroke) { ctx.lineWidth = size * st.sw; ctx.strokeStyle = st.stroke; ctx.strokeText(w, x, y); }
        ctx.fillStyle = color; ctx.fillText(w, x, y);
        x += ww + space; wi++;
      }
      return;
    }
    if (st.stroke) { ctx.lineWidth = size * st.sw; ctx.strokeStyle = st.stroke; ctx.strokeText(l, ox, y); }
    ctx.fillStyle = color; ctx.fillText(l, ox, y);
  });
  ctx.restore();
}

export const SHAPES = ['arrow', 'circle', 'star', 'heart', 'burst', 'check', 'underline', 'box'];

export function drawShape(ctx, c, t, W, H, ex) {
  const [PW] = dims(); const k = W / PW;
  const s = (c.size || 300) * k * val(c, 'scale', t) * (ex ? ex.s : 1);
  ctx.save();
  ctx.translate(W / 2 + val(c, 'x', t) * k + (ex ? ex.x : 0), H / 2 + val(c, 'y', t) * k);
  ctx.rotate((val(c, 'rotate', t) || 0) * Math.PI / 180);
  shapePath(ctx, c.shape, s, c.color || '#ff5a1f');
  ctx.restore();
}

export function shapePath(ctx, shape, s, color) {
  const h = s / 2;
  ctx.fillStyle = color; ctx.strokeStyle = color; ctx.lineJoin = 'round'; ctx.lineCap = 'round';
  ctx.beginPath();
  switch (shape) {
    case 'arrow':
      ctx.moveTo(-h, -h * .18); ctx.lineTo(h * .2, -h * .18); ctx.lineTo(h * .2, -h * .5); ctx.lineTo(h, 0);
      ctx.lineTo(h * .2, h * .5); ctx.lineTo(h * .2, h * .18); ctx.lineTo(-h, h * .18); ctx.closePath(); ctx.fill(); break;
    case 'circle':
      ctx.lineWidth = s * .07; ctx.arc(0, 0, h * .85, 0, Math.PI * 2); ctx.stroke(); break;
    case 'star':
      for (let i = 0; i < 10; i++) { const r = i % 2 ? h * .42 : h; const a = -Math.PI / 2 + i * Math.PI / 5; ctx.lineTo(Math.cos(a) * r, Math.sin(a) * r); }
      ctx.closePath(); ctx.fill(); break;
    case 'heart':
      ctx.moveTo(0, h * .8);
      ctx.bezierCurveTo(-h * 1.2, 0, -h * .6, -h * .95, 0, -h * .35);
      ctx.bezierCurveTo(h * .6, -h * .95, h * 1.2, 0, 0, h * .8); ctx.fill(); break;
    case 'burst':
      for (let i = 0; i < 24; i++) { const r = i % 2 ? h * .72 : h; const a = i * Math.PI / 12; ctx.lineTo(Math.cos(a) * r, Math.sin(a) * r); }
      ctx.closePath(); ctx.fill(); break;
    case 'check':
      ctx.lineWidth = s * .13; ctx.moveTo(-h * .7, 0); ctx.lineTo(-h * .15, h * .5); ctx.lineTo(h * .75, -h * .55); ctx.stroke(); break;
    case 'underline':
      ctx.lineWidth = s * .08; ctx.moveTo(-h, h * .1); ctx.quadraticCurveTo(0, -h * .12, h, h * .05); ctx.stroke(); break;
    default:
      ctx.lineWidth = s * .06; ctx.rect(-h * .9, -h * .6, h * 1.8, h * 1.2); ctx.stroke();
  }
}
