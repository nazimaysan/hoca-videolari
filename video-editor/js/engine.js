// Playback clock, media elements, audio graph and the frame compositor.
import { S, dims, clipEnd, projectEnd, val, emit, on } from './state.js';
import { segmentFrame, segState } from './segment.js';
import { drawText, drawShape } from './draw.js';

// ---------- audio graph
let ac = null, master = null, recDest = null;
const els = new Map(); // key -> {el, mediaId, src, gain}
export function ensureAudio() {
  if (!ac) {
    try {
      ac = new (window.AudioContext || window.webkitAudioContext)();
      master = ac.createGain(); master.connect(ac.destination);
      recDest = ac.createMediaStreamDestination(); master.connect(recDest);
      for (const r of els.values()) hookAudio(r);
    } catch (e) { console.warn('audio', e); }
  }
  if (ac && ac.state === 'suspended') ac.resume().catch(() => {});
  return ac;
}
export const recordAudioTrack = () => (recDest ? recDest.stream.getAudioTracks()[0] : null);
function hookAudio(r) {
  if (!ac || r.src || r.noAudio) return;
  try { r.src = ac.createMediaElementSource(r.el); r.gain = ac.createGain(); r.src.connect(r.gain); r.gain.connect(master); }
  catch (e) { r.noAudio = true; }
}

function getEl(key, m, opts = {}) {
  let r = els.get(key);
  if (r && r.mediaId !== m.id) { dropEl(key); r = null; }
  if (!r) {
    const el = document.createElement(m.type === 'audio' ? 'audio' : 'video');
    el.playsInline = true; el.setAttribute('playsinline', ''); el.preload = 'auto'; el.crossOrigin = 'anonymous';
    if (opts.muted) { el.muted = true; }
    if (opts.loop) el.loop = true;
    el.src = m.url;
    el.addEventListener('seeked', markDirty); el.addEventListener('loadeddata', markDirty);
    r = { el, mediaId: m.id, noAudio: !!opts.muted };
    els.set(key, r); hookAudio(r);
  }
  return r;
}
function dropEl(key) {
  const r = els.get(key); if (!r) return;
  try { r.el.pause(); r.el.removeAttribute('src'); r.el.load(); r.src && r.src.disconnect(); } catch {}
  els.delete(key);
}
on('change', () => {
  const ids = new Set(S.project.clips.map(c => c.id));
  for (const k of [...els.keys()]) if (!ids.has(k.slice(2))) dropEl(k);
  markDirty();
});

// ---------- clock
let dirty = true, t0 = 0, n0 = 0;
export const markDirty = () => { dirty = true; };
export function play() {
  ensureAudio();
  const end = projectEnd(); if (!end) return;
  if (S.t >= end - 0.02) S.t = 0;
  S.playing = true; t0 = S.t; n0 = performance.now(); emit('playstate');
}
export function pause() { S.playing = false; for (const r of els.values()) r.el.pause(); emit('playstate'); markDirty(); }
export function seek(t) {
  S.t = Math.max(0, t); t0 = S.t; n0 = performance.now(); markDirty(); emit('time');
}

const SOUND = ['video', 'audio'];
function sync(t, playing) {
  const end = projectEnd();
  for (const c of S.project.clips) {
    const m = S.media.get(c.mediaId);
    if (m && SOUND.includes(m.type)) {
      const near = t >= c.start - 1.5 && t < clipEnd(c) + 0.3;
      const active = t >= c.start && t < clipEnd(c);
      if (!near && !els.has('c:' + c.id)) continue;
      const r = getEl('c:' + c.id, m);
      const el = r.el;
      const held = (c.hold || 0) > t - c.start;
      const want = c.in + Math.max(0, t - c.start - (c.hold || 0)) * c.speed;
      const muted = S.project.tracks[c.track]?.mute;
      const vol = muted ? 0 : c.volume;
      if (r.gain) r.gain.gain.value = vol; else el.volume = Math.min(1, vol);
      if (active && playing && !held) {
        if (el.playbackRate !== c.speed) el.playbackRate = c.speed;
        if (el.paused) { if (Math.abs(el.currentTime - want) > 0.05) el.currentTime = want; el.play().catch(() => {}); }
        else if (Math.abs(el.currentTime - want) > 0.3) el.currentTime = want;
      } else {
        if (!el.paused) el.pause();
        const target = active ? want : c.in;
        if (Math.abs(el.currentTime - target) > (active ? 0.03 : 0.2) && el.readyState >= 1 && !el.seeking) el.currentTime = target;
      }
    }
    if (c.bg && c.bg.mode === 'video' && c.bg.mediaId) {
      const bm = S.media.get(c.bg.mediaId); if (!bm) continue;
      const active = t >= c.start && t < clipEnd(c);
      if (!active && !els.has('b:' + c.id)) continue;
      const r = getEl('b:' + c.id, bm, { muted: true, loop: true }); const el = r.el;
      const want = bm.dur ? (t - c.start) % bm.dur : 0;
      if (active && playing) { if (el.paused) { el.currentTime = want; el.play().catch(() => {}); } }
      else { if (!el.paused) el.pause(); if (Math.abs(el.currentTime - want) > 0.05 && el.readyState >= 1 && !el.seeking) el.currentTime = want; }
    }
  }
  return end;
}

// ---------- compositor
let filterOK = false;
{ const x = document.createElement('canvas').getContext('2d'); try { x.filter = 'blur(2px)'; filterOK = x.filter === 'blur(2px)'; } catch {} }

const layers = {};
function layer(name, W, H) {
  let l = layers[name];
  if (!l) { const c = document.createElement('canvas'); l = layers[name] = { c, x: c.getContext('2d') }; }
  if (l.c.width !== W || l.c.height !== H) { l.c.width = W; l.c.height = H; }
  l.x.setTransform(1, 0, 0, 1, 0, 0); l.x.globalAlpha = 1; l.x.globalCompositeOperation = 'source-over'; l.x.filter = 'none';
  l.x.clearRect(0, 0, W, H);
  return l;
}

export function sourceFor(c, key = 'c:') {
  const m = S.media.get(c.mediaId);
  if (!m) return null;
  if (m.type === 'image') return m.img && m.img.complete ? { img: m.img, sw: m.w, sh: m.h, m } : null;
  if (m.type === 'video') {
    const r = els.get(key + c.id) || getEl(key + c.id, m);
    const el = r.el;
    if (el.readyState < 2 || !el.videoWidth) return null;
    return { img: el, sw: el.videoWidth, sh: el.videoHeight, m };
  }
  return null;
}

function transExtras(c, t, W) {
  const tr = c.trans || {}; const lt = t - c.start;
  const ex = { s: 1, x: 0, a: 1, flash: 0, ghost: 0, blur: 0, dip: 0, mix: 0, fcol: tr.color || '#fff' };
  if (!tr.type || tr.type === 'none' || lt >= tr.dur || tr.dur <= 0) return ex;
  const p = Math.max(0, lt / tr.dur), q = 1 - p;
  if (tr.type === 'fade') ex.a = p;
  if (tr.type === 'flash') ex.flash = q;
  if (tr.type === 'zoom') ex.s = 1 + 0.35 * q * q;
  if (tr.type === 'whip') { ex.x = W * 0.5 * q * q; ex.ghost = q; }
  if (tr.type === 'blur') { ex.x = W * 0.12 * q * q; ex.s = 1 + 0.12 * q; ex.ghost = q; ex.blur = q; }
  if (tr.type === 'dip') ex.dip = q;
  if (tr.type === 'dissolve') ex.mix = q;
  return ex;
}

export function drawXf(x, img, sw, sh, c, t, W, H, ex) {
  const [PW] = dims(); const k = W / PW;
  const fitS = c.fit === 'fill' ? Math.max(W / sw, H / sh) : Math.min(W / sw, H / sh);
  const s = val(c, 'scale', t) * (ex ? ex.s : 1);
  const dw = sw * fitS * s, dh = sh * fitS * s;
  x.save();
  x.translate(W / 2 + val(c, 'x', t) * k + (ex ? ex.x : 0), H / 2 + val(c, 'y', t) * k);
  x.rotate((val(c, 'rotate', t) || 0) * Math.PI / 180);
  x.scale(c.flipH ? -1 : 1, c.flipV ? -1 : 1);
  x.drawImage(img, -dw / 2, -dh / 2, dw, dh);
  x.restore();
}

const isZero = g => !g || (!g.bright && !g.contrast && !g.sat && !g.temp && !g.tint && !(g.split && (g.shadow || g.high)));
function applyGrade(L, A, g, W, H) {
  if (isZero(g)) return;
  const x = L.x;
  if (filterOK && (g.bright || g.contrast || g.sat)) {
    const T = layer('tmp', W, H);
    T.x.filter = `brightness(${1 + g.bright}) contrast(${1 + g.contrast}) saturate(${Math.max(0, 1 + g.sat)})`;
    T.x.drawImage(L.c, 0, 0); T.x.filter = 'none';
    x.clearRect(0, 0, W, H); x.drawImage(T.c, 0, 0);
  } else {
    if (g.bright > 0) { x.globalCompositeOperation = 'screen'; x.globalAlpha = Math.min(1, g.bright * 0.8); x.fillStyle = '#808080'; x.fillRect(0, 0, W, H); }
    if (g.bright < 0) { x.globalCompositeOperation = 'multiply'; x.globalAlpha = Math.min(1, -g.bright); x.fillStyle = '#404040'; x.fillRect(0, 0, W, H); }
    if (g.contrast > 0) { x.globalCompositeOperation = 'overlay'; x.globalAlpha = Math.min(1, g.contrast * 1.2); x.drawImage(L.c, 0, 0); }
    if (g.contrast < 0) { x.globalCompositeOperation = 'source-over'; x.globalAlpha = Math.min(.8, -g.contrast * 0.6); x.fillStyle = '#808080'; x.fillRect(0, 0, W, H); }
    if (g.sat < 0) { x.globalCompositeOperation = 'saturation'; x.globalAlpha = Math.min(1, -g.sat); x.fillStyle = '#808080'; x.fillRect(0, 0, W, H); }
  }
  if (g.temp) { x.globalCompositeOperation = 'soft-light'; x.globalAlpha = Math.min(1, Math.abs(g.temp) * 0.55); x.fillStyle = g.temp > 0 ? '#ff8a1f' : '#1f7bff'; x.fillRect(0, 0, W, H); }
  if (g.tint) { x.globalCompositeOperation = 'soft-light'; x.globalAlpha = Math.min(1, Math.abs(g.tint) * 0.45); x.fillStyle = g.tint > 0 ? '#ff2fd0' : '#2fff6a'; x.fillRect(0, 0, W, H); }
  if (g.split && g.shadow) { x.globalCompositeOperation = 'lighten'; x.globalAlpha = Math.min(.6, g.split * 0.35); x.fillStyle = g.shadow; x.fillRect(0, 0, W, H); }
  if (g.split && g.high) { x.globalCompositeOperation = 'darken'; x.globalAlpha = Math.min(.6, g.split * 0.3); x.fillStyle = g.high; x.fillRect(0, 0, W, H); }
  x.globalAlpha = 1; x.globalCompositeOperation = 'destination-in'; x.drawImage(A.c, 0, 0);
  x.globalCompositeOperation = 'source-over';
}

function luma(hex) {
  const n = parseInt(hex.slice(1), 16); const r = (n >> 16) & 255, g = (n >> 8) & 255, b = n & 255;
  return (0.299 * r + 0.587 * g + 0.114 * b) / 255;
}

let checker = null;
function checkerPattern(x) {
  if (!checker) {
    const c = document.createElement('canvas'); c.width = c.height = 32; const g = c.getContext('2d');
    g.fillStyle = '#d9d9d9'; g.fillRect(0, 0, 32, 32); g.fillStyle = '#f4f4f4'; g.fillRect(0, 0, 16, 16); g.fillRect(16, 16, 16, 16);
    checker = c;
  }
  return x.createPattern(checker, 'repeat');
}

function coverDraw(x, img, sw, sh, W, H) {
  const s = Math.max(W / sw, H / sh); const dw = sw * s, dh = sh * s;
  x.drawImage(img, (W - dw) / 2, (H - dh) / 2, dw, dh);
}

const maskCache = new Map();
function masksFor(c, src, playing) {
  if (segState() !== 'ready') return null;
  let mc = maskCache.get(c.id);
  if (!mc) { mc = {}; maskCache.set(c.id, mc); }
  const st = src.img.currentTime ?? 0;
  if (!playing && mc.ok && mc.st === st && mc.src === src.img) return mc;
  const r = segmentFrame(src.img, src.sw, src.sh, mc);
  if (r) { mc.ok = true; mc.st = st; mc.src = src.img; }
  return mc.ok ? mc : null;
}
export const needsSegment = () => S.project.clips.some(c => (c.bg && c.bg.mode !== 'none') || (c.clothes && c.clothes.on) || c.behind || (c.fx && c.fx.bwBg));

// grey copy of a layer (keeps its alpha)
function desat(L, W, H, amt = 1, dark = 0) {
  const x = L.x;
  if (filterOK) {
    const T = layer('tmp', W, H);
    T.x.filter = `grayscale(${amt}) brightness(${1 - dark}) contrast(${1 + dark * 0.4})`; T.x.drawImage(L.c, 0, 0); T.x.filter = 'none';
    x.clearRect(0, 0, W, H); x.drawImage(T.c, 0, 0);
  } else {
    const A = layer('dA', W, H); A.x.drawImage(L.c, 0, 0);
    x.globalCompositeOperation = 'saturation'; x.globalAlpha = amt; x.fillStyle = '#808080'; x.fillRect(0, 0, W, H);
    if (dark) { x.globalCompositeOperation = 'multiply'; x.globalAlpha = dark; x.fillStyle = '#202020'; x.fillRect(0, 0, W, H); }
    x.globalAlpha = 1; x.globalCompositeOperation = 'destination-in'; x.drawImage(A.c, 0, 0); x.globalCompositeOperation = 'source-over';
  }
}
const inRanges = (rs, lt) => Array.isArray(rs) && rs.some(r => lt >= r[0] && lt < r[1]);
let vig = null;
function vignette(ctx, W, H, amt) {
  if (!vig || vig.W !== W || vig.H !== H) {
    const c = document.createElement('canvas'); c.width = W; c.height = H; const x = c.getContext('2d');
    const r = Math.hypot(W, H) / 2; const g = x.createRadialGradient(W / 2, H / 2, r * 0.35, W / 2, H / 2, r);
    g.addColorStop(0, 'rgba(0,0,0,0)'); g.addColorStop(0.6, 'rgba(0,0,0,0.45)'); g.addColorStop(1, 'rgba(0,0,0,0.95)');
    x.fillStyle = g; x.fillRect(0, 0, W, H); vig = { W, H, c };
  }
  ctx.save(); ctx.globalAlpha = Math.min(1, amt); ctx.drawImage(vig.c, 0, 0); ctx.restore();
}
// the last frame of the clip before, for dissolves
const snap = { last: null, prev: null, lastId: null, forId: null };
function canvasOf(name, W, H) {
  let c = snap[name]; if (!c) c = snap[name] = document.createElement('canvas');
  if (c.width !== W || c.height !== H) { c.width = W; c.height = H; }
  return c;
}

function drawMain(ctx, c, t, W, H, behind, opts) {
  const src = sourceFor(c); if (!src) return;
  const ex = transExtras(c, t, W);
  const op = Math.max(0, Math.min(1, val(c, 'opacity', t))) * ex.a;
  const bgOn = c.bg && c.bg.mode !== 'none';
  const fx = c.fx || {}; const lt = t - c.start;
  const bwBg = !!fx.bwBg && !inRanges(fx.colorAt, lt);
  const needSeg = bgOn || (c.clothes && c.clothes.on) || behind.length || bwBg;
  const L = layer('L', W, H);
  if (ex.blur && filterOK) L.x.filter = `blur(${(ex.blur * 14 * W / 1280).toFixed(1)}px)`;
  drawXf(L.x, src.img, src.sw, src.sh, c, t, W, H, ex);
  if (ex.ghost) { L.x.globalAlpha = 0.35 * ex.ghost; drawXf(L.x, src.img, src.sw, src.sh, c, t, W, H, { s: ex.s, x: ex.x * 1.25 }); drawXf(L.x, src.img, src.sw, src.sh, c, t, W, H, { s: ex.s, x: ex.x * 0.7 }); L.x.globalAlpha = 1; }
  const masks = needSeg ? masksFor(c, src, opts.playing) : null;
  const gradeOn = !isZero(c.grade);
  let A = null;
  if (gradeOn || masks) { A = layer('A', W, H); A.x.drawImage(L.c, 0, 0); }

  if (c.clothes && c.clothes.on && masks) {
    const B = layer('B', W, H); const x = B.x; const col = c.clothes.color || '#111111';
    x.drawImage(L.c, 0, 0);
    x.globalCompositeOperation = 'color'; x.fillStyle = col; x.fillRect(0, 0, W, H);
    const lu = luma(col);
    if (lu < 0.5) { x.globalCompositeOperation = 'multiply'; x.globalAlpha = Math.min(0.92, (0.5 - lu) * 1.9); x.fillRect(0, 0, W, H); }
    else { x.globalCompositeOperation = 'screen'; x.globalAlpha = Math.min(0.7, (lu - 0.5) * 1.4); x.fillRect(0, 0, W, H); }
    x.globalAlpha = 1;
    const tm = c.clothes.texture && S.media.get(c.clothes.texture);
    if (tm && tm.img && tm.img.complete) {
      x.globalCompositeOperation = 'overlay'; x.globalAlpha = 0.9;
      const p = x.createPattern(tm.img, 'repeat'); if (p) { x.fillStyle = p; x.fillRect(0, 0, W, H); }
      x.globalAlpha = 1;
    }
    x.globalCompositeOperation = 'destination-in';
    if (filterOK) x.filter = 'blur(1.5px)';
    drawXf(x, masks.clothes, src.sw, src.sh, c, t, W, H, ex);
    x.filter = 'none'; x.globalCompositeOperation = 'source-over';
    L.x.globalAlpha = Math.max(0, Math.min(1, c.clothes.strength ?? 0.85)); L.x.drawImage(B.c, 0, 0); L.x.globalAlpha = 1;
  }
  L.x.filter = 'none';
  if (gradeOn) applyGrade(L, A, c.grade, W, H);
  if (fx.bw || inRanges(fx.bwAt, lt) || (bwBg && !masks)) desat(L, W, H, 1, fx.bw ? (fx.bwDark || 0) : 0);

  if (masks && (bgOn || behind.length || bwBg)) {
    const P = layer('P', W, H);
    P.x.drawImage(L.c, 0, 0);
    P.x.globalCompositeOperation = 'destination-in';
    const soft = c.bg?.soft ?? 3;
    if (filterOK && soft) P.x.filter = `blur(${soft * W / 1280}px)`;
    drawXf(P.x, masks.person, src.sw, src.sh, c, t, W, H, ex);
    P.x.filter = 'none'; P.x.globalCompositeOperation = 'source-over';

    ctx.save(); ctx.globalAlpha = op;
    const mode = c.bg ? c.bg.mode : 'none';
    if (mode === 'none' && bwBg) { const G = layer('G', W, H); G.x.drawImage(L.c, 0, 0); desat(G, W, H, 1, fx.bgDark ?? 0.35); ctx.drawImage(G.c, 0, 0); }
    else if (mode === 'none') ctx.drawImage(L.c, 0, 0);
    else if (mode === 'color') { ctx.fillStyle = c.bg.color; ctx.fillRect(0, 0, W, H); }
    else if (mode === 'remove') { if (opts.exporting) { ctx.fillStyle = '#000'; } else ctx.fillStyle = checkerPattern(ctx); ctx.fillRect(0, 0, W, H); }
    else if (mode === 'blur') {
      const f = Math.max(2, c.bg.blur || 14);
      const sm = layer('sm', Math.max(8, Math.round(W / f)), Math.max(8, Math.round(H / f)));
      sm.x.drawImage(src.img, 0, 0, sm.c.width, sm.c.height);
      ctx.imageSmoothingQuality = 'high'; ctx.drawImage(sm.c, 0, 0, W, H);
    } else if (mode === 'image' || mode === 'video') {
      const bm = S.media.get(c.bg.mediaId);
      if (bm && bm.type === 'image' && bm.img && bm.img.complete) coverDraw(ctx, bm.img, bm.w, bm.h, W, H);
      else if (bm && bm.type === 'video') { const r = els.get('b:' + c.id); if (r && r.el.readyState >= 2) coverDraw(ctx, r.el, r.el.videoWidth, r.el.videoHeight, W, H); }
      else { ctx.fillStyle = '#000'; ctx.fillRect(0, 0, W, H); }
    }
    ctx.restore();
    for (const o of behind) drawOverlay(ctx, o, t, W, H, opts);
    ctx.save(); ctx.globalAlpha = op; ctx.drawImage(P.c, 0, 0); ctx.restore();
  } else {
    ctx.save(); ctx.globalAlpha = op; ctx.drawImage(L.c, 0, 0); ctx.restore();
    for (const o of behind) drawOverlay(ctx, o, t, W, H, opts);
  }
  if (ex.mix && snap.forId === c.id && snap.prev) { ctx.save(); ctx.globalAlpha = ex.mix * 0.9; ctx.drawImage(snap.prev, 0, 0, W, H); ctx.restore(); }
  if (fx.vignette) vignette(ctx, W, H, fx.vignette);
  if (ex.flash) { ctx.save(); ctx.globalAlpha = ex.flash; ctx.fillStyle = ex.fcol; ctx.fillRect(0, 0, W, H); ctx.restore(); }
  const rem = clipEnd(c) - t; const out = fx.out || 0;
  const dark = Math.max(ex.dip, out > 0 && rem < out ? 1 - rem / out : 0);
  if (dark > 0) { ctx.save(); ctx.globalAlpha = Math.min(1, dark); ctx.fillStyle = '#000'; ctx.fillRect(0, 0, W, H); ctx.restore(); }
}

function drawOverlay(ctx, c, t, W, H, opts) {
  const ex = transExtras(c, t, W);
  const op = Math.max(0, Math.min(1, val(c, 'opacity', t))) * ex.a;
  if (c.type === 'text') { ctx.save(); ctx.globalAlpha = op; drawText(ctx, c, t, W, H, ex); ctx.restore(); return; }
  if (c.type === 'shape') { ctx.save(); ctx.globalAlpha = op; drawShape(ctx, c, t, W, H, ex); ctx.restore(); return; }
  const src = sourceFor(c); if (!src) return;
  ctx.save(); ctx.globalAlpha = op;
  if (!isZero(c.grade)) {
    const L = layer('O', W, H); drawXf(L.x, src.img, src.sw, src.sh, c, t, W, H, ex);
    const A = layer('OA', W, H); A.x.drawImage(L.c, 0, 0); applyGrade(L, A, c.grade, W, H); ctx.drawImage(L.c, 0, 0);
  } else drawXf(ctx, src.img, src.sw, src.sh, c, t, W, H, ex);
  ctx.restore();
}

export function renderFrame(ctx, W, H, t, opts = {}) {
  ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.globalAlpha = 1; ctx.globalCompositeOperation = 'source-over';
  ctx.fillStyle = '#000'; ctx.fillRect(0, 0, W, H);
  const act = S.project.clips.filter(c => t >= c.start && t < clipEnd(c)).sort((a, b) => a.start - b.start);
  const mains = act.filter(c => c.track === 'v1');
  const overs = act.filter(c => c.track === 'overlay');
  const segMain = mains.find(m => (m.bg && m.bg.mode !== 'none') || (m.clothes && m.clothes.on) || true);
  const behind = overs.filter(o => o.behind);
  const top = mains[mains.length - 1];
  if (top && snap.lastId && snap.lastId !== top.id && snap.last && snap.forId !== top.id) {
    const p = canvasOf('prev', W, H); const g = p.getContext('2d'); g.clearRect(0, 0, W, H); g.drawImage(snap.last, 0, 0, W, H); snap.forId = top.id;
  }
  if (mains.length) mains.forEach((m, i) => drawMain(ctx, m, t, W, H, (i === mains.length - 1 && segMain) ? behind : [], opts));
  if (top && sourceFor(top)) { const l = canvasOf('last', W, H); const g = l.getContext('2d'); g.clearRect(0, 0, W, H); g.drawImage(ctx.canvas, 0, 0, W, H); snap.lastId = top.id; }
  else behind.forEach(o => drawOverlay(ctx, o, t, W, H, opts));
  overs.filter(o => !o.behind).forEach(o => drawOverlay(ctx, o, t, W, H, opts));
  act.filter(c => c.track === 'cap').forEach(c => { ctx.save(); ctx.globalAlpha = Math.max(0, Math.min(1, val(c, 'opacity', t))); drawText(ctx, c, t, W, H, null, true); ctx.restore(); });
}

// ---------- main loop
let view = null, vctx = null;
export let exportHook = null;
export const setExportHook = h => { exportHook = h; };
export function attachView(canvas) { view = canvas; vctx = canvas.getContext('2d'); }

function loop(now) {
  requestAnimationFrame(loop);
  if (S.playing) {
    S.t = t0 + (now - n0) / 1000;
    const end = projectEnd();
    if (S.t >= end) {
      if (S.loop && !exportHook) { seek(0); }
      else { S.t = end; pause(); if (exportHook) exportHook.done(); }
    }
    emit('time');
  }
  sync(S.t, S.playing);
  if (exportHook) {
    exportHook.frame(S.t);
    vctx.drawImage(exportHook.canvas, 0, 0, view.width, view.height);
    return;
  }
  if (S.playing || dirty) {
    dirty = false;
    if (view) renderFrame(vctx, view.width, view.height, S.t, { playing: S.playing });
  }
}
requestAnimationFrame(loop);
// keep redrawing while videos are still loading
setInterval(() => { if (!S.playing) markDirty(); }, 400);
