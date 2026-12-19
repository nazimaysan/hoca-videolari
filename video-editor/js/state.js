// Project state, media registry, undo/redo and on-device saving.

export const TRACKS = [
  { id: 'overlay', name: 'Overlay', kind: 'overlay' },
  { id: 'v1', name: 'Video 1', kind: 'video' },
  { id: 'a1', name: 'Audio 1', kind: 'audio' },
  { id: 'cap', name: 'Captions', kind: 'caption' },
];

export const ASPECTS = {
  '16:9': [1920, 1080], '9:16': [1080, 1920], '1:1': [1080, 1080], '4:5': [1080, 1350],
  '4:3': [1440, 1080], '3:4': [1080, 1440],
};

const blankProject = () => ({
  aspect: '16:9',
  clips: [],
  tracks: { overlay: { lock: false, mute: false }, v1: { lock: false, mute: false }, a1: { lock: false, mute: false }, cap: { lock: false, mute: false } },
});

export const S = {
  project: blankProject(),
  media: new Map(),     // id -> media record (not part of undo)
  styles: [],           // learned styles
  sel: null,            // selected clip id
  t: 0,
  playing: false,
  zoom: 60,             // px per second
  snap: true,
  loop: false,
};

// ---- tiny event bus
const subs = {};
export const on = (ev, fn) => ((subs[ev] ||= []).push(fn), fn);
export const emit = (ev, data) => (subs[ev] || []).forEach(f => f(data));

export const uid = (p = 'c') => p + Math.random().toString(36).slice(2, 9);
export const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
export const dims = () => ASPECTS[S.project.aspect] || ASPECTS['16:9'];
export const clipEnd = c => c.start + c.dur;
export const projectEnd = () => S.project.clips.reduce((m, c) => Math.max(m, clipEnd(c)), 0);
export const getClip = id => S.project.clips.find(c => c.id === id);
export const selClip = () => getClip(S.sel);
export const trackOf = id => TRACKS.find(t => t.id === id);

export function defaultGrade() {
  return { bright: 0, contrast: 0, sat: 0, temp: 0, tint: 0, shadow: null, high: null, split: 0 };
}

export function makeClip(over) {
  return Object.assign({
    id: uid(), track: 'v1', type: 'video', mediaId: null, start: 0, dur: 4, in: 0,
    speed: 1, volume: 1, x: 0, y: 0, scale: 1, rotate: 0, flipH: false, flipV: false,
    fit: 'fit', opacity: 1, grade: defaultGrade(), trans: { type: 'none', dur: 0.5 },
    bg: { mode: 'none', color: '#2f6bff', mediaId: '', blur: 14, soft: 3 },
    clothes: { on: false, color: '#111111', strength: 0.85, texture: '' },
    fx: {}, hold: 0, kf: {}, behind: false, text: '', style: 'clean', shape: '', color: '#ffffff', size: 64,
  }, over);
}

// ---- keyframes
export const KF_PROPS = ['x', 'y', 'scale', 'rotate', 'opacity'];
export function val(c, prop, t) {
  const k = c.kf && c.kf[prop];
  if (!k || !k.length) return c[prop];
  const lt = t - c.start;
  if (lt <= k[0].t) return k[0].v;
  const last = k[k.length - 1];
  if (lt >= last.t) return last.v;
  for (let i = 0; i < k.length - 1; i++) {
    const a = k[i], b = k[i + 1];
    if (lt >= a.t && lt <= b.t) {
      const p = (lt - a.t) / ((b.t - a.t) || 1);
      const e = p * p * (3 - 2 * p); // smooth
      return a.v + (b.v - a.v) * e;
    }
  }
  return c[prop];
}
export function setKey(c, prop, t, v) {
  const lt = +(t - c.start).toFixed(3);
  const k = (c.kf[prop] ||= []);
  const ex = k.find(e => Math.abs(e.t - lt) < 0.04);
  if (ex) ex.v = v; else k.push({ t: lt, v });
  k.sort((a, b) => a.t - b.t);
}
export function hasKeyAt(c, prop, t) {
  const lt = t - c.start;
  return !!(c.kf[prop] || []).find(e => Math.abs(e.t - lt) < 0.04);
}
export function delKey(c, prop, t) {
  const lt = t - c.start;
  c.kf[prop] = (c.kf[prop] || []).filter(e => Math.abs(e.t - lt) >= 0.04);
  if (!c.kf[prop].length) delete c.kf[prop];
}

// ---- undo / redo
let past = [], future = [], cur = JSON.stringify(S.project);
export function commit() {
  const s = JSON.stringify(S.project);
  if (s === cur) return;
  past.push(cur); if (past.length > 150) past.shift();
  cur = s; future = [];
  emit('change'); saveSoon();
}
export function undo() {
  if (!past.length) return;
  future.push(cur); cur = past.pop(); S.project = JSON.parse(cur);
  if (S.sel && !getClip(S.sel)) S.sel = null;
  emit('change'); emit('aspect'); saveSoon();
}
export function redo() {
  if (!future.length) return;
  past.push(cur); cur = future.pop(); S.project = JSON.parse(cur);
  emit('change'); emit('aspect'); saveSoon();
}
export function resetProject() {
  S.project = blankProject(); S.sel = null; S.t = 0;
  past = []; future = []; cur = JSON.stringify(S.project);
  emit('change'); emit('aspect'); saveSoon();
}
export function loadProject(p) {
  S.project = Object.assign(blankProject(), p);
  past = []; future = []; cur = JSON.stringify(S.project);
}

// ---- IndexedDB (media blobs + project + styles stay on this device)
let dbp = null;
function db() {
  if (!dbp) dbp = new Promise((res, rej) => {
    try {
      const r = indexedDB.open('hoca-studio', 1);
      r.onupgradeneeded = () => { r.result.createObjectStore('media'); r.result.createObjectStore('kv'); };
      r.onsuccess = () => res(r.result);
      r.onerror = () => rej(r.error);
    } catch (e) { rej(e); }
  });
  return dbp;
}
async function tx(store, mode, fn) {
  const d = await db();
  return new Promise((res, rej) => {
    const t = d.transaction(store, mode); const st = t.objectStore(store);
    const r = fn(st); t.oncomplete = () => res(r && r.result); t.onerror = () => rej(t.error);
  });
}
export const idbPut = (store, key, v) => tx(store, 'readwrite', s => s.put(v, key)).catch(() => {});
export const idbDel = (store, key) => tx(store, 'readwrite', s => s.delete(key)).catch(() => {});
export const idbGet = (store, key) => tx(store, 'readonly', s => s.get(key)).catch(() => undefined);
export async function idbAll(store) {
  try {
    const d = await db();
    return await new Promise((res, rej) => {
      const out = []; const t = d.transaction(store, 'readonly');
      const r = t.objectStore(store).openCursor();
      r.onsuccess = () => { const c = r.result; if (c) { out.push(c.value); c.continue(); } else res(out); };
      r.onerror = () => rej(r.error);
    });
  } catch { return []; }
}
let saveT = 0;
export function saveSoon() {
  clearTimeout(saveT);
  saveT = setTimeout(() => { idbPut('kv', 'project', S.project); idbPut('kv', 'styles', S.styles); }, 600);
}
