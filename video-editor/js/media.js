// Importing media: metadata, thumbnails, filmstrips and waveforms. Blobs are kept on this device.
import { S, uid, emit, idbPut, idbAll, idbDel } from './state.js';

const kind = f => (f.type || '').startsWith('video') ? 'video' : (f.type || '').startsWith('image') ? 'image' : (f.type || '').startsWith('audio') ? 'audio'
  : /\.(mp4|mov|webm|m4v)$/i.test(f.name) ? 'video' : /\.(png|jpe?g|gif|webp)$/i.test(f.name) ? 'image' : /\.(mp3|wav|aac|m4a|ogg)$/i.test(f.name) ? 'audio' : null;

const once = (el, ev) => new Promise((res, rej) => {
  const ok = () => { cl(); res(); }, bad = () => { cl(); rej(new Error('Could not read this file')); };
  const cl = () => { el.removeEventListener(ev, ok); el.removeEventListener('error', bad); };
  el.addEventListener(ev, ok); el.addEventListener('error', bad);
});

export async function importFiles(files) {
  const out = [];
  for (const f of files) {
    const type = kind(f); if (!type) continue;
    const rec = { id: uid('m'), name: f.name, type, blob: f };
    try { await hydrate(rec); } catch (e) { emit('toast', `Couldn't open ${f.name}`); continue; }
    S.media.set(rec.id, rec); out.push(rec);
    idbPut('media', rec.id, { id: rec.id, name: rec.name, type, blob: f });
    emit('media');
  }
  return out;
}

export async function restoreMedia() {
  const all = await idbAll('media');
  for (const r of all) {
    const rec = { id: r.id, name: r.name, type: r.type, blob: r.blob };
    try { await hydrate(rec); S.media.set(rec.id, rec); } catch {}
  }
  emit('media');
}

export function removeMedia(id) { S.media.delete(id); idbDel('media', id); emit('media'); }

async function hydrate(rec) {
  rec.url = URL.createObjectURL(rec.blob);
  if (rec.type === 'image') {
    const img = new Image(); img.src = rec.url; await once(img, 'load');
    rec.img = img; rec.w = img.naturalWidth; rec.h = img.naturalHeight; rec.dur = 0;
    rec.thumb = snap(img, rec.w, rec.h, 240);
    rec.strip = rec.thumb;
  } else if (rec.type === 'video') {
    const v = document.createElement('video'); v.muted = true; v.playsInline = true; v.preload = 'auto'; v.src = rec.url;
    await once(v, 'loadedmetadata');
    rec.dur = isFinite(v.duration) ? v.duration : 10; rec.w = v.videoWidth; rec.h = v.videoHeight;
    try {
      const frames = [];
      const n = 8;
      for (let i = 0; i < n; i++) {
        v.currentTime = Math.min(rec.dur - 0.05, (i + 0.5) * rec.dur / n);
        await once(v, 'seeked');
        frames.push(snapCanvas(v, rec.w, rec.h, 96));
      }
      rec.thumb = frames[Math.min(2, n - 1)].toDataURL('image/jpeg', 0.7);
      const fw = frames[0].width, fh = frames[0].height;
      const strip = document.createElement('canvas'); strip.width = fw * n; strip.height = fh;
      frames.forEach((f, i) => strip.getContext('2d').drawImage(f, i * fw, 0));
      rec.strip = strip.toDataURL('image/jpeg', 0.6); rec.stripN = n;
    } catch { rec.thumb = ''; }
    v.removeAttribute('src'); v.load();
    rec.wave = await waveform(rec.blob).catch(() => '');
  } else {
    const a = document.createElement('audio'); a.preload = 'metadata'; a.src = rec.url;
    await once(a, 'loadedmetadata');
    rec.dur = isFinite(a.duration) ? a.duration : 30;
    rec.wave = await waveform(rec.blob).catch(() => '');
  }
}

function snapCanvas(src, w, h, maxW) {
  const k = maxW / w; const c = document.createElement('canvas');
  c.width = Math.round(w * k); c.height = Math.round(h * k);
  c.getContext('2d').drawImage(src, 0, 0, c.width, c.height); return c;
}
function snap(src, w, h, maxW) { return snapCanvas(src, w, h, maxW).toDataURL('image/jpeg', 0.75); }

let decodeCtx = null;
export async function decodeAudio(blob) {
  decodeCtx ||= new (window.OfflineAudioContext || window.webkitOfflineAudioContext)(1, 44100, 44100);
  const buf = await blob.arrayBuffer();
  return await new Promise((res, rej) => {
    const p = decodeCtx.decodeAudioData(buf, res, rej); if (p && p.then) p.then(res, rej);
  });
}

async function waveform(blob) {
  if (blob.size > 300 * 1024 * 1024) return '';
  const ab = await decodeAudio(blob);
  const d = ab.getChannelData(0); const N = 600; const step = Math.max(1, Math.floor(d.length / N));
  const c = document.createElement('canvas'); c.width = N; c.height = 60; const x = c.getContext('2d');
  x.fillStyle = '#14864a';
  let peak = 0.0001; const vals = [];
  for (let i = 0; i < N; i++) { let m = 0; for (let j = i * step; j < (i + 1) * step && j < d.length; j += 4) m = Math.max(m, Math.abs(d[j])); vals.push(m); peak = Math.max(peak, m); }
  vals.forEach((m, i) => { const h = Math.max(1, (m / peak) * 56); x.fillRect(i, 30 - h / 2, 1, h); });
  return c.toDataURL('image/png');
}
