// Multi-track timeline: ruler, clips, drag / trim / snap, playhead scrubbing. Touch friendly (pointer events).
import { S, TRACKS, on, emit, commit, clipEnd, projectEnd, getClip, clamp } from './state.js';
import { seek, pause } from './engine.js';

const TH = 50; // track height
const $ = id => document.getElementById(id);
let labels, scroll, inner, ruler, tracksEl, ph;

const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const KIND = { video: 'video', image: 'video', audio: 'audio', caption: 'caption', text: 'overlay', shape: 'overlay' };

export function initTimeline() {
  labels = $('tlLabels'); scroll = $('tlScroll'); inner = $('tlInner'); ruler = $('ruler'); tracksEl = $('tracks'); ph = $('playhead');
  document.documentElement.style.setProperty('--th', TH + 'px');
  on('change', render); on('media', render); on('select', render); on('zoom', render);
  on('time', place);
  ruler.addEventListener('pointerdown', scrubStart);
  tracksEl.addEventListener('pointerdown', downOnTracks);
  render();
}

function tickStep(z) {
  for (const s of [0.5, 1, 2, 5, 10, 15, 30, 60, 120, 300]) if (s * z >= 70) return s;
  return 600;
}
const fmt = s => s >= 60 ? `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}` : (s % 1 ? s.toFixed(1) : s) + 's';

export function render() {
  const z = S.zoom;
  const total = Math.max(projectEnd() + 8, (scroll.clientWidth || 600) / z);
  inner.style.width = total * z + 'px';
  // labels
  labels.innerHTML = TRACKS.map(t => {
    const st = S.project.tracks[t.id] || {};
    return `<div class="tl-label"><span>${t.name}</span><span class="lm">
      <button data-lock="${t.id}" class="${st.lock ? 'on' : ''}" title="Lock">L</button>
      <button data-mute="${t.id}" class="${st.mute ? 'on' : ''}" title="${t.kind === 'audio' || t.kind === 'video' ? 'Mute' : 'Hide'}">M</button></span></div>`;
  }).join('');
  labels.querySelectorAll('button').forEach(b => b.onclick = () => {
    const id = b.dataset.lock || b.dataset.mute; const key = b.dataset.lock ? 'lock' : 'mute';
    S.project.tracks[id][key] = !S.project.tracks[id][key]; commit();
  });
  // ruler
  const step = tickStep(z); let h = '';
  for (let s = 0; s <= total; s += step) {
    h += `<div class="tick" style="left:${s * z}px">${fmt(+s.toFixed(2))}</div>`;
    if (step >= 1) for (let k = 1; k < 4; k++) h += `<div class="tick minor" style="left:${(s + step * k / 4) * z}px"></div>`;
  }
  ruler.innerHTML = h;
  // tracks
  tracksEl.innerHTML = TRACKS.map(t => `<div class="track" data-track="${t.id}">${
    S.project.clips.filter(c => c.track === t.id).map(clipHTML).join('')}</div>`).join('');
  place();
}

function clipHTML(c) {
  const z = S.zoom, m = S.media.get(c.mediaId);
  const cls = c.track === 'cap' ? 'caption' : c.track === 'a1' ? 'audio' : c.track === 'overlay' ? 'overlay' : 'video';
  let bg = '';
  if (m && m.type === 'video' && m.strip && c.track !== 'a1') bg = `<div class="strip" style="background-image:url(${m.strip})"></div>`;
  else if (m && m.type === 'image') bg = `<div class="strip" style="background-image:url(${m.thumb})"></div>`;
  else if (m && m.wave && (m.type === 'audio' || c.track === 'a1')) {
    const fullW = m.dur * z / c.speed;
    bg = `<div class="wave" style="background-image:url(${m.wave});background-size:${fullW}px 100%;background-position:${-c.in * z / c.speed}px 0;background-repeat:no-repeat"></div>`;
  }
  const name = c.type === 'caption' || c.type === 'text' ? (c.text || 'Text') : c.type === 'shape' ? c.shape : m ? m.name : 'Missing media';
  const kfs = new Set(); Object.values(c.kf || {}).forEach(a => a.forEach(k => kfs.add(k.t)));
  const fx = [];
  if (c.bg && c.bg.mode !== 'none') fx.push('BG');
  if (c.clothes && c.clothes.on) fx.push('CLOTHES');
  if (c.behind) fx.push('BEHIND');
  if (c.speed !== 1) fx.push(c.speed + 'x');
  return `<div class="clip ${cls} ${S.sel === c.id ? 'sel' : ''}" data-id="${c.id}" style="left:${c.start * z}px;width:${Math.max(6, c.dur * z)}px">
    ${bg}<span class="nm">${c.type === 'caption' ? 'CC ' : ''}${esc(name)}</span>
    ${fx.length ? `<span class="fx">${fx.map(f => `<span>${f}</span>`).join('')}</span>` : ''}
    ${[...kfs].map(t => `<i class="kf" style="left:${t * z}px"></i>`).join('')}
    <div class="h l" data-h="l"></div><div class="h r" data-h="r"></div></div>`;
}

export function place() {
  ph.style.left = S.t * S.zoom + 'px';
  if (S.playing) {
    const x = S.t * S.zoom, l = scroll.scrollLeft, w = scroll.clientWidth;
    if (x > l + w - 40 || x < l) scroll.scrollLeft = x - 60;
  }
}

// ---- scrub
function timeAt(ev) { const r = inner.getBoundingClientRect(); return Math.max(0, (ev.clientX - r.left) / S.zoom); }
function scrubStart(ev) {
  ev.preventDefault(); if (S.playing) pause();
  seek(timeAt(ev));
  const mv = e => seek(timeAt(e));
  const up = () => { removeEventListener('pointermove', mv); removeEventListener('pointerup', up); };
  addEventListener('pointermove', mv); addEventListener('pointerup', up);
}

// ---- clip drag / trim
let snapEl = null;
function snapPoints(skipId) {
  const pts = [0, S.t];
  for (const c of S.project.clips) if (c.id !== skipId) pts.push(c.start, clipEnd(c));
  return pts;
}
function snapTo(v, pts) {
  if (!S.snap) return { v, hit: null };
  const th = 10 / S.zoom; let best = null, bd = th;
  for (const p of pts) { const d = Math.abs(p - v); if (d < bd) { bd = d; best = p; } }
  return best === null ? { v, hit: null } : { v: best, hit: best };
}
function showSnap(x) {
  if (x === null) { snapEl && snapEl.remove(); snapEl = null; return; }
  if (!snapEl) { snapEl = document.createElement('div'); snapEl.className = 'snapline'; inner.appendChild(snapEl); }
  snapEl.style.left = x * S.zoom + 'px';
}

function trackAtY(y) {
  const r = tracksEl.getBoundingClientRect(); const i = Math.floor((y - r.top) / TH);
  return TRACKS[clamp(i, 0, TRACKS.length - 1)];
}
function okTrack(c, tid) {
  const k = KIND[c.type] || 'video';
  if (k === 'audio') return tid === 'a1';
  if (k === 'caption') return tid === 'cap';
  if (c.type === 'text' || c.type === 'shape') return tid === 'overlay';
  return tid === 'v1' || tid === 'overlay';
}

function downOnTracks(ev) {
  const el = ev.target.closest('.clip');
  if (!el) {
    if (S.playing) pause();
    S.sel = null; emit('select'); seek(timeAt(ev)); return;
  }
  const c = getClip(el.dataset.id); if (!c) return;
  const sel = S.sel !== c.id; S.sel = c.id; if (sel) emit('select');
  if (S.project.tracks[c.track]?.lock) return;
  ev.preventDefault();
  const mode = ev.target.dataset.h || 'move';
  const x0 = ev.clientX, y0 = ev.clientY; const o = { start: c.start, dur: c.dur, in: c.in, track: c.track };
  const m = S.media.get(c.mediaId);
  const maxDur = m && m.type !== 'image' && m.dur ? m.dur : Infinity;
  const pts = snapPoints(c.id);
  let moved = false;
  const node = () => tracksEl.querySelector(`[data-id="${c.id}"]`);
  const mv = e => {
    const dx = (e.clientX - x0) / S.zoom;
    if (!moved && Math.abs(e.clientX - x0) < 4 && Math.abs(e.clientY - y0) < 4) return;
    moved = true;
    if (mode === 'move') {
      let s = Math.max(0, o.start + dx);
      const a = snapTo(s, pts), b = snapTo(s + o.dur, pts);
      if (a.hit !== null) { s = a.v; showSnap(a.hit); } else if (b.hit !== null) { s = b.v - o.dur; showSnap(b.hit); } else showSnap(null);
      c.start = Math.max(0, s);
      const tr = trackAtY(e.clientY); if (okTrack(c, tr.id) && tr.id !== c.track) { c.track = tr.id; render(); }
    } else if (mode === 'l') {
      let s = clamp(o.start + dx, Math.max(0, o.start - o.in / c.speed), o.start + o.dur - 0.1);
      const a = snapTo(s, pts); if (a.hit !== null) s = clamp(a.v, 0, o.start + o.dur - 0.1); showSnap(a.hit);
      const d = s - o.start; c.start = s; c.dur = o.dur - d; if (m && m.type !== 'image') c.in = Math.max(0, o.in + d * c.speed);
    } else {
      let e2 = o.start + Math.max(0.1, o.dur + dx);
      const a = snapTo(e2, pts); if (a.hit !== null) e2 = a.v; showSnap(a.hit);
      c.dur = Math.max(0.1, Math.min(e2 - o.start, (maxDur - c.in) / c.speed));
    }
    const n = node(); if (n) { n.style.left = c.start * S.zoom + 'px'; n.style.width = Math.max(6, c.dur * S.zoom) + 'px'; }
    emit('live');
  };
  const up = () => {
    removeEventListener('pointermove', mv); removeEventListener('pointerup', up); removeEventListener('pointercancel', up);
    showSnap(null);
    if (moved) commit(); else render();
  };
  addEventListener('pointermove', mv); addEventListener('pointerup', up); addEventListener('pointercancel', up);
}
