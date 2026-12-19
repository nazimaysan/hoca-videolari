// Right-hand Inspector for the selected clip.
import { S, on, emit, commit, selClip, val, setKey, hasKeyAt, delKey, KF_PROPS, defaultGrade } from './state.js';
import { markDirty } from './engine.js';
import { CAP_STYLES, SHAPES } from './draw.js';

const $ = id => document.getElementById(id);
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
let box;

export function initInspector() {
  box = $('insp');
  on('select', render); on('change', () => { if (!box.contains(document.activeElement)) render(); });
  on('time', () => { const c = selClip(); if (c && Object.keys(c.kf || {}).length && !box.contains(document.activeElement)) render(); });
  box.addEventListener('input', onInput);
  box.addEventListener('change', () => commit());
  box.addEventListener('click', onClick);
  render();
}

const kfBtn = (c, p) => `<button class="kfb ${hasKeyAt(c, p, S.t) ? 'on' : ''}" data-kf="${p}" title="Keyframe">${(c.kf[p] || []).length ? '◆' : '◇'}</button>`;
const num = (c, p, label, step = 1) => `<label><span class="lrow">${label} ${kfBtn(c, p)}</span><input type="number" step="${step}" data-p="${p}" value="${+(+val(c, p, S.t)).toFixed(3)}"></label>`;
const rng = (label, attr, v, min, max, out) => `<label class="lbl">${label}</label><div class="irange"><input type="range" ${attr} min="${min}" max="${max}" value="${v}"><output>${out ?? v}</output></div>`;

function render() {
  const c = selClip();
  if (!c) { box.innerHTML = '<p class="hint pad">Tap a clip on the timeline to edit it.</p>'; return; }
  const m = S.media.get(c.mediaId);
  const visual = c.track !== 'a1';
  const isMedia = c.type === 'video' || c.type === 'image';
  const isText = c.type === 'text' || c.type === 'caption';
  const nm = isText ? (c.text || 'Text') : c.type === 'shape' ? c.shape : m ? m.name : 'Clip';
  let h = `<div class="ihead"><b>${esc(nm)}</b><span class="tag">${c.type}</span></div>`;

  if (isText) h += `<div class="isec"><h4>TEXT</h4>
    <textarea data-p="text" rows="3">${esc(c.text)}</textarea>
    <div class="ig"><label>Style<select data-p="style">${Object.entries(CAP_STYLES).map(([k, s]) => `<option value="${k}" ${c.style === k ? 'selected' : ''}>${s.name}</option>`).join('')}</select></label>
    <label>Size<input type="number" data-p="size" value="${c.size}" min="8" max="400"></label></div>
    <label class="lbl">Colour</label><input type="color" data-p="color" value="${c.color || '#ffffff'}"></div>`;

  if (c.type === 'shape') h += `<div class="isec"><h4>SHAPE</h4><div class="ig">
    <label>Shape<select data-p="shape">${SHAPES.map(s => `<option ${c.shape === s ? 'selected' : ''}>${s}</option>`).join('')}</select></label>
    <label>Size<input type="number" data-p="size" value="${c.size}" min="20" max="2000"></label></div>
    <label class="lbl">Colour</label><input type="color" data-p="color" value="${c.color}"></div>`;

  if (visual) h += `<div class="isec"><h4>TRANSFORM</h4><div class="ig">
    ${num(c, 'x', 'X position')}${num(c, 'y', 'Y position')}${num(c, 'scale', 'Scale', 0.05)}${num(c, 'rotate', 'Rotate (°)')}</div>
    <div class="ibtns"><button class="btn" data-act="flipH">Flip H</button><button class="btn" data-act="flipV">Flip V</button>
    ${isMedia ? `<button class="btn" data-act="fit">Fit screen</button><button class="btn" data-act="fill">Fill screen</button>` : ''}
    <button class="btn" data-act="center">Centre</button><button class="btn" data-act="kfAll">Keyframe all</button></div></div>
    <div class="isec"><h4>OPACITY ${kfBtn(c, 'opacity')}</h4>${rng('', 'data-p="opacity" data-scale="100"', Math.round(val(c, 'opacity', S.t) * 100), 0, 100, Math.round(val(c, 'opacity', S.t) * 100) + '%')}</div>`;

  if (c.type === 'video' || c.type === 'audio') h += `<div class="isec"><h4>PLAYBACK</h4>
    <div class="ig"><label>Speed<select data-p="speed">${[0.25, 0.5, 0.75, 1, 1.25, 1.5, 2, 3, 4].map(s => `<option value="${s}" ${c.speed == s ? 'selected' : ''}>${s}x</option>`).join('')}</select></label>
    <label>Volume<input type="number" data-p="volume" min="0" max="2" step="0.1" value="${c.volume}"></label></div></div>`;

  if (isMedia) {
    const g = c.grade || defaultGrade();
    h += `<div class="isec"><h4>COLOUR</h4>
      ${rng('Brightness', 'data-g="bright"', Math.round(g.bright * 100), -60, 60)}
      ${rng('Contrast', 'data-g="contrast"', Math.round(g.contrast * 100), -60, 80)}
      ${rng('Saturation', 'data-g="sat"', Math.round(g.sat * 100), -100, 100)}
      ${rng('Warmth', 'data-g="temp"', Math.round(g.temp * 100), -100, 100)}
      ${rng('Tint', 'data-g="tint"', Math.round(g.tint * 100), -100, 100)}
      <div class="ig"><label>Shadows<input type="color" data-gc="shadow" value="${g.shadow || '#204060'}"></label><label>Highlights<input type="color" data-gc="high" value="${g.high || '#ffc080'}"></label></div>
      ${rng('Split-tone amount', 'data-g="split"', Math.round((g.split || 0) * 100), 0, 100)}
      <button class="btn" data-act="resetGrade">Reset colour</button></div>`;
  }
  if (visual) h += `<div class="isec"><h4>TRANSITION IN</h4><div class="ig">
    <label>Type<select data-tr="type">${[['none', 'Cut'], ['fade', 'Fade'], ['dissolve', 'Cross-dissolve'], ['dip', 'From black'], ['flash', 'Flash'], ['zoom', 'Zoom'], ['whip', 'Whip'], ['blur', 'Motion blur']].map(([s, n]) => `<option value="${s}" ${c.trans.type === s ? 'selected' : ''}>${n}</option>`).join('')}</select></label>
    <label>Length (s)<input type="number" data-tr="dur" min="0.1" max="3" step="0.1" value="${c.trans.dur}"></label></div></div>`;

  if (c.track === 'v1' && visual) { const fx = c.fx || {}; h += `<div class="isec"><h4>EFFECTS</h4>
    <label class="switch"><input type="checkbox" data-fx="bw" ${fx.bw ? 'checked' : ''}><span>Black and white</span></label>
    <label class="switch"><input type="checkbox" data-fx="bwBg" ${fx.bwBg ? 'checked' : ''}><span>B&amp;W background, person in colour</span></label>
    ${rng('Vignette', 'data-fx="vignette" data-scale="100"', Math.round((fx.vignette || 0) * 100), 0, 100)}
    <div class="ig"><label>Freeze start (s)<input type="number" data-p="hold" min="0" step="0.1" value="${c.hold || 0}"></label>
    <label>Fade to black (s)<input type="number" data-fx="out" min="0" max="3" step="0.1" value="${fx.out || 0}"></label></div></div>`; }
  if (c.track === 'overlay') h += `<div class="isec"><h4>LAYER</h4><label class="switch"><input type="checkbox" data-p="behind" ${c.behind ? 'checked' : ''}><span>Behind person</span></label>
    <p class="hint">Puts this between the background and the person in Video 1. Uses the free AI cut-out.</p></div>`;

  if (c.track === 'v1' && c.type === 'video' || c.type === 'image' && c.track === 'v1') h += `<div class="isec"><h4>AI EFFECTS</h4>
    <p class="hint">Background: <b>${c.bg.mode === 'none' ? 'original' : c.bg.mode}</b> · Clothes: <b>${c.clothes.on ? 'changed' : 'original'}</b></p>
    <button class="btn" data-act="openAI">Open AI Studio</button></div>`;

  h += `<div class="isec"><h4>TIMING</h4><div class="ig"><label>Start (s)<input type="number" step="0.1" data-p="start" value="${c.start.toFixed(2)}"></label>
    <label>Length (s)<input type="number" step="0.1" data-p="dur" value="${c.dur.toFixed(2)}"></label></div></div>`;
  box.innerHTML = h;
}

function onInput(e) {
  const c = selClip(); if (!c) return; const el = e.target;
  if (el.dataset.p) {
    const p = el.dataset.p;
    let v = el.type === 'checkbox' ? el.checked : el.type === 'number' || el.type === 'range' ? parseFloat(el.value) : el.value;
    if (typeof v === 'number' && isNaN(v)) return;
    if (el.dataset.scale) v = v / +el.dataset.scale;
    if (p === 'speed') { const old = c.speed; c.speed = v; c.dur = c.dur * old / v; }
    else if (KF_PROPS.includes(p) && (c.kf[p] || []).length) setKey(c, p, S.t, v);
    else c[p] = v;
    if (el.nextElementSibling && el.nextElementSibling.tagName === 'OUTPUT') el.nextElementSibling.textContent = p === 'opacity' ? Math.round(v * 100) + '%' : v;
  } else if (el.dataset.g) { c.grade[el.dataset.g] = parseFloat(el.value) / 100; el.nextElementSibling.textContent = el.value; }
  else if (el.dataset.gc) { c.grade[el.dataset.gc] = el.value; if (!c.grade.split) c.grade.split = 0.4; }
  else if (el.dataset.fx) {
    const k = el.dataset.fx; c.fx = c.fx || {};
    c.fx[k] = el.type === 'checkbox' ? el.checked : (parseFloat(el.value) || 0) / (el.dataset.scale ? +el.dataset.scale : 1);
    if (el.nextElementSibling && el.nextElementSibling.tagName === 'OUTPUT') el.nextElementSibling.textContent = el.value;
    if (k === 'bwBg' && el.checked) emit('change');
  }
  else if (el.dataset.tr) { c.trans[el.dataset.tr] = el.dataset.tr === 'dur' ? parseFloat(el.value) || 0.5 : el.value; }
  markDirty(); emit('live');
}

function onClick(e) {
  const b = e.target.closest('button'); if (!b) return; const c = selClip(); if (!c) return;
  if (b.dataset.kf) {
    const p = b.dataset.kf;
    if (hasKeyAt(c, p, S.t)) delKey(c, p, S.t); else setKey(c, p, S.t, val(c, p, S.t));
    commit(); render(); return;
  }
  const a = b.dataset.act;
  if (a === 'flipH') c.flipH = !c.flipH;
  if (a === 'flipV') c.flipV = !c.flipV;
  if (a === 'fit') { c.fit = 'fit'; c.scale = 1; c.x = 0; c.y = 0; }
  if (a === 'fill') { c.fit = 'fill'; c.scale = 1; c.x = 0; c.y = 0; }
  if (a === 'center') { c.x = 0; c.y = 0; delete c.kf.x; delete c.kf.y; }
  if (a === 'kfAll') KF_PROPS.forEach(p => setKey(c, p, S.t, val(c, p, S.t)));
  if (a === 'resetGrade') c.grade = defaultGrade();
  if (a === 'openAI') { emit('openPanel', 'ai'); return; }
  commit(); render();
}
