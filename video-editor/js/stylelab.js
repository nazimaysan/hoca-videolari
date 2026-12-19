// Style Lab: measure reference edits into a reusable style, then auto-edit clips in that style.
// Method follows the "taste distillation" idea: measure the grade and cut rhythm instead of guessing;
// Claude (optional) adds what numbers can't see: caption look, transitions, feel.
import { S, uid, makeClip, emit, commit, dims, defaultGrade, saveSoon } from './state.js';
import { decodeAudio } from './media.js';

export const BUILTIN = [
  { id: 'b-cine', name: 'Cinematic', desc: 'Slow cuts, soft fades, teal and orange', shots: { median: 3.2, p25: 2.4, p75: 4.4 }, beat: false,
    grade: { bright: -0.04, contrast: 0.18, sat: -0.08, temp: 0.08, tint: 0, shadow: '#1e5a6e', high: '#ffb46a', split: 0.55 }, trans: { type: 'fade', dur: 0.6 }, punch: 0.04, caption: 'minimal', aspect: '16:9' },
  { id: 'b-vlog', name: 'Fast vlog', desc: 'Quick jump cuts, warm, word-by-word captions', shots: { median: 1.5, p25: 1.0, p75: 2.2 }, beat: false,
    grade: { bright: 0.05, contrast: 0.1, sat: 0.12, temp: 0.18, tint: 0, shadow: null, high: null, split: 0 }, trans: { type: 'none', dur: 0.2 }, punch: 0.06, caption: 'karaoke', aspect: '9:16' },
  { id: 'b-hype', name: 'Hype / beat edit', desc: 'Cuts on the beat, white flashes, punchy colour', shots: { median: 0.6, p25: 0.45, p75: 0.9 }, beat: true,
    grade: { bright: 0, contrast: 0.3, sat: 0.22, temp: 0, tint: 0, shadow: '#2a1a5e', high: null, split: 0.3 }, trans: { type: 'flash', dur: 0.15 }, punch: 0.1, caption: 'pop', aspect: '9:16' },
  { id: 'b-doc', name: 'Documentary', desc: 'Long shots, natural colour, lower-third titles', shots: { median: 4.6, p25: 3.5, p75: 6 }, beat: false,
    grade: { bright: 0, contrast: 0.06, sat: -0.12, temp: 0.02, tint: 0, shadow: null, high: null, split: 0 }, trans: { type: 'fade', dur: 0.4 }, punch: 0.03, caption: 'news', aspect: '16:9' },
  { id: 'b-music', name: 'Music video', desc: 'Beat-synced whips, saturated magenta', shots: { median: 0.9, p25: 0.6, p75: 1.3 }, beat: true,
    grade: { bright: 0, contrast: 0.2, sat: 0.18, temp: -0.06, tint: 0.2, shadow: null, high: null, split: 0 }, trans: { type: 'whip', dur: 0.25 }, punch: 0.07, caption: 'title', aspect: '16:9' },
  { id: 'b-calm', name: 'Calm aesthetic', desc: 'Gentle, bright, faded colour, long dissolves', shots: { median: 3.8, p25: 3, p75: 5 }, beat: false,
    grade: { bright: 0.08, contrast: -0.12, sat: -0.2, temp: 0.12, tint: 0, shadow: '#8a7a70', high: null, split: 0.35 }, trans: { type: 'fade', dur: 0.9 }, punch: 0.025, caption: 'minimal', aspect: '4:5' },
];

export const allStyles = () => [...S.styles, ...BUILTIN];

// ------------------------------------------------------------ analysis
const once = (el, ev) => new Promise((res, rej) => { const a = () => { el.removeEventListener(ev, a); res(); }; el.addEventListener(ev, a); el.addEventListener('error', () => rej(new Error('Could not read video')), { once: true }); });

export async function analyzeVideo(file, onProg) {
  const url = URL.createObjectURL(file);
  const v = document.createElement('video'); v.muted = true; v.playsInline = true; v.preload = 'auto'; v.src = url;
  await once(v, 'loadedmetadata');
  const dur = isFinite(v.duration) ? v.duration : 30, vw = v.videoWidth, vh = v.videoHeight;
  const fps = Math.min(8, Math.max(2, 420 / dur));
  const n = Math.floor(dur * fps);
  const aw = 64, ah = Math.max(16, Math.round(64 * vh / vw));
  const c = document.createElement('canvas'); c.width = aw; c.height = ah; const x = c.getContext('2d', { willReadFrequently: true });
  const samples = [];
  for (let i = 0; i < n; i++) {
    v.currentTime = Math.min(dur - 0.04, i / fps + 0.02);
    await once(v, 'seeked');
    x.drawImage(v, 0, 0, aw, ah);
    samples.push(measure(x.getImageData(0, 0, aw, ah).data));
    if (i % 5 === 0) onProg && onProg(`Watching ${file.name}… ${Math.round(i / n * 100)}%`);
  }
  // cuts: big histogram jump between samples
  const cuts = []; const diffs = [];
  for (let i = 1; i < samples.length; i++) {
    const a = samples[i - 1], b = samples[i];
    let h = 0; for (let k = 0; k < a.hist.length; k++) h += Math.abs(a.hist[k] - b.hist[k]);
    h /= 2; diffs.push(h);
    if (h > 0.38 || (h > 0.26 && Math.abs(a.L - b.L) > 0.12)) {
      if (!cuts.length || i / fps - cuts[cuts.length - 1] > 0.25) cuts.push(i / fps);
    }
  }
  const bounds = [0, ...cuts, dur];
  const shots = []; for (let i = 1; i < bounds.length; i++) shots.push(bounds[i] - bounds[i - 1]);
  // flashes: bright spike at a cut
  let flashes = 0;
  for (const ct of cuts) { const i = Math.round(ct * fps); const s = samples[i]; if (s && s.L > 0.85) flashes++; }
  // gradual transitions: several medium diffs in a row
  let gradual = 0; for (let i = 2; i < diffs.length; i++) if (diffs[i] > 0.12 && diffs[i] < 0.3 && diffs[i - 1] > 0.12 && diffs[i - 1] < 0.3 && diffs[i - 2] > 0.1) gradual++;
  // colour
  const avg = k => samples.reduce((s, o) => s + o[k], 0) / samples.length;
  const zone = k => { const z = samples.filter(o => o[k]); if (!z.length) return null; const r = [0, 1, 2].map(j => z.reduce((s, o) => s + o[k][j], 0) / z.length); return r; };
  const grade = {
    L: avg('L'), std: avg('std'), sat: avg('sat'), temp: avg('temp'), tint: avg('tint'),
    shadow: zone('shadow'), high: zone('high'),
  };
  // motion inside shots
  const motion = diffs.filter(d => d < 0.26).reduce((s, d) => s + d, 0) / Math.max(1, diffs.filter(d => d < 0.26).length);
  // key frames for Claude: middle of the longest shots
  const order = shots.map((d, i) => ({ d, mid: bounds[i] + d / 2 })).sort((a, b) => b.d - a.d).slice(0, 5).sort((a, b) => a.mid - b.mid);
  const frames = [];
  const fc = document.createElement('canvas'); const k = 512 / Math.max(vw, vh); fc.width = Math.round(vw * k); fc.height = Math.round(vh * k);
  for (const o of order) {
    v.currentTime = o.mid; await once(v, 'seeked');
    fc.getContext('2d').drawImage(v, 0, 0, fc.width, fc.height);
    frames.push(await new Promise(r => fc.toBlob(r, 'image/jpeg', 0.8)));
  }
  v.removeAttribute('src'); v.load(); URL.revokeObjectURL(url);
  // audio beat sync
  onProg && onProg('Listening for the beat…');
  let audio = null;
  try { audio = beatInfo(await decodeAudio(file)); } catch {}
  let onBeat = null;
  if (audio && audio.onsets.length && cuts.length) {
    const hit = cuts.filter(ct => audio.onsets.some(o => Math.abs(o - ct) < 0.1)).length;
    onBeat = hit / cuts.length;
  }
  return { name: file.name, dur, w: vw, h: vh, cuts, shots, flashes, gradual, grade, motion, frames, bpm: audio && audio.bpm, onBeat };
}

function measure(d) {
  const hist = new Float32Array(24); let sL = 0, sL2 = 0, sS = 0, sT = 0, sTi = 0, n = 0;
  const sh = [0, 0, 0], hi = [0, 0, 0]; let ns = 0, nh = 0;
  for (let i = 0; i < d.length; i += 4) {
    const r = d[i] / 255, g = d[i + 1] / 255, b = d[i + 2] / 255;
    const L = 0.299 * r + 0.587 * g + 0.114 * b;
    const mx = Math.max(r, g, b), mn = Math.min(r, g, b);
    hist[Math.min(7, r * 8 | 0)]++; hist[8 + Math.min(7, g * 8 | 0)]++; hist[16 + Math.min(7, b * 8 | 0)]++;
    sL += L; sL2 += L * L; sS += mx ? (mx - mn) / mx : 0; sT += r - b; sTi += g - (r + b) / 2; n++;
    if (L < 0.3) { sh[0] += r - L; sh[1] += g - L; sh[2] += b - L; ns++; }
    if (L > 0.7) { hi[0] += r - L; hi[1] += g - L; hi[2] += b - L; nh++; }
  }
  for (let k = 0; k < 24; k++) hist[k] /= n * 3;
  const L = sL / n;
  return { hist, L, std: Math.sqrt(Math.max(0, sL2 / n - L * L)), sat: sS / n, temp: sT / n, tint: sTi / n,
    shadow: ns > n * 0.05 ? sh.map(v => v / ns) : null, high: nh > n * 0.05 ? hi.map(v => v / nh) : null };
}

function beatInfo(ab) {
  const d = ab.getChannelData(0), sr = ab.sampleRate, hop = 512;
  const env = []; let prev = 0;
  for (let i = 0; i + hop < d.length; i += hop) {
    let e = 0; for (let j = i; j < i + hop; j += 2) e += d[j] * d[j];
    const le = Math.log(1e-6 + e); env.push(Math.max(0, le - prev)); prev = le;
  }
  const fr = sr / hop;
  // peaks
  const mean = env.reduce((s, v) => s + v, 0) / env.length;
  const sorted = [...env].sort((a, b) => b - a); const thr = Math.max(mean * 2, sorted[Math.floor(env.length * 0.12)] || 0);
  const onsets = [];
  for (let i = 1; i < env.length - 1; i++) if (env[i] > thr && env[i] >= env[i - 1] && env[i] >= env[i + 1]) { const t = i / fr; if (!onsets.length || t - onsets[onsets.length - 1] > 0.12) onsets.push(t); }
  // tempo by autocorrelation (60-180 bpm)
  let best = 0, bestLag = 0;
  for (let bpm = 60; bpm <= 180; bpm++) {
    const lag = Math.round(fr * 60 / bpm); let s = 0;
    for (let i = lag; i < env.length; i++) s += env[i] * env[i - lag];
    if (s > best) { best = s; bestLag = lag; }
  }
  const bpm = bestLag ? Math.round(60 * fr / bestLag) : null;
  return { onsets, bpm };
}

const hex = rgb => '#' + rgb.map(v => Math.max(0, Math.min(255, Math.round(v))).toString(16).padStart(2, '0')).join('');
const cl = (v, a, b) => Math.max(a, Math.min(b, v));

// Turn measurements of one or more references into a style.
export function styleFromAnalyses(name, list, claude) {
  const shots = list.flatMap(a => a.shots).filter(s => s > 0.1).sort((a, b) => a - b);
  const q = p => shots[Math.min(shots.length - 1, Math.floor(shots.length * p))] || 2;
  const g = k => list.reduce((s, a) => s + a.grade[k], 0) / list.length;
  const zone = k => { const z = list.map(a => a.grade[k]).filter(Boolean); if (!z.length) return null; return [0, 1, 2].map(j => z.reduce((s, v) => s + v[j], 0) / z.length); };
  const sh = zone('shadow'), hi = zone('high');
  const tint = (z) => { if (!z) return null; const m = Math.max(...z.map(Math.abs)); if (m < 0.025) return null; return hex(z.map(v => 128 + v / m * 110)); };
  const cuts = list.reduce((s, a) => s + a.cuts.length, 0);
  const flashes = list.reduce((s, a) => s + a.flashes, 0);
  const gradual = list.reduce((s, a) => s + a.gradual, 0);
  const onBeatVals = list.map(a => a.onBeat).filter(v => v != null);
  const onBeat = onBeatVals.length ? onBeatVals.reduce((s, v) => s + v, 0) / onBeatVals.length : 0;
  const motion = list.reduce((s, a) => s + a.motion, 0) / list.length;
  const median = q(0.5);
  let trans = { type: 'none', dur: 0.2 };
  if (cuts && flashes / cuts > 0.2) trans = { type: 'flash', dur: 0.15 };
  else if (gradual > Math.max(2, cuts * 0.3)) trans = { type: 'fade', dur: Math.min(1, Math.max(0.3, median * 0.18)) };
  const a0 = list[0]; const ar = a0.w / a0.h;
  const aspect = ar < 0.7 ? '9:16' : ar < 0.9 ? '4:5' : ar < 1.2 ? '1:1' : '16:9';
  const style = {
    id: uid('s'), name: name || 'My style', learned: true, created: Date.now(),
    desc: '', shots: { median: +median.toFixed(2), p25: +q(0.25).toFixed(2), p75: +q(0.75).toFixed(2), hist: histo(shots) },
    beat: onBeat > 0.45, bpm: list.find(a => a.bpm)?.bpm || null, onBeat: +onBeat.toFixed(2),
    grade: {
      bright: +cl((g('L') - 0.45) * 0.9, -0.4, 0.4).toFixed(2),
      contrast: +cl((g('std') - 0.21) * 3, -0.5, 0.6).toFixed(2),
      sat: +cl((g('sat') - 0.32) * 2.2, -0.8, 0.6).toFixed(2),
      temp: +cl(g('temp') * 3, -0.8, 0.8).toFixed(2),
      tint: +cl(g('tint') * 4, -0.6, 0.6).toFixed(2),
      shadow: tint(sh), high: tint(hi), split: (tint(sh) || tint(hi)) ? 0.45 : 0,
    },
    trans, punch: +cl(median < 1.2 ? 0.08 : median < 2.5 ? 0.05 : 0.03, 0, 0.15).toFixed(2),
    caption: median < 1.6 ? 'pop' : 'minimal', aspect, energy: +motion.toFixed(3),
    stats: { refs: list.length, cuts, length: +list.reduce((s, a) => s + a.dur, 0).toFixed(1), flashes, gradual },
  };
  if (claude) {
    if (claude.summary) style.desc = String(claude.summary).slice(0, 160);
    if (CAPS.includes(claude.caption)) style.caption = claude.caption;
    if (TRANS.includes(claude.transition) && claude.transition !== 'cut') style.trans = { type: claude.transition, dur: claude.transition === 'flash' ? 0.15 : claude.transition === 'whip' ? 0.25 : style.trans.dur || 0.5 };
    if (claude.transition === 'cut') style.trans = { type: 'none', dur: 0.2 };
    if (typeof claude.punchIn === 'number') style.punch = cl(claude.punchIn, 0, 0.15);
    if (claude.notes) style.notes = String(claude.notes).slice(0, 400);
  }
  if (!style.desc) style.desc = `${median < 1 ? 'Very fast' : median < 2 ? 'Fast' : median < 3.5 ? 'Medium' : 'Slow'} cuts (~${median.toFixed(1)}s)${style.beat ? ', on the beat' : ''}, ${style.trans.type === 'none' ? 'hard cuts' : style.trans.type + 's'}`;
  return style;
}
const CAPS = ['clean', 'pop', 'karaoke', 'minimal', 'boxed', 'news', 'title', 'none'];
const TRANS = ['cut', 'fade', 'flash', 'zoom', 'whip'];
function histo(shots) {
  const b = [0.5, 1, 1.5, 2, 3, 4, 6, 9, 1e9]; const h = b.map(() => 0);
  shots.forEach(s => { h[b.findIndex(x => s <= x)]++; }); return h;
}

export async function askClaude(sample, list, measured) {
  const imgs = list.flatMap(a => a.frames).slice(0, 8);
  const text = `You are a video editor. Here are frames from reference edits the user likes, plus measured facts.
Measured: median shot ${measured.shots.median}s (25%: ${measured.shots.p25}s, 75%: ${measured.shots.p75}s), ${measured.stats.cuts} cuts in ${measured.stats.length}s,
cuts on beat: ${Math.round(measured.onBeat * 100)}%, flash cuts: ${measured.stats.flashes}, gradual transitions: ${measured.stats.gradual}, aspect ${measured.aspect}.
Colour measured: brightness ${measured.grade.bright}, contrast ${measured.grade.contrast}, saturation ${measured.grade.sat}, warmth ${measured.grade.temp}.
Look at the frames for on-screen captions/text, zoom punch-ins, transitions and overall feel.
Reply with JSON only: {"summary": "one short sentence describing the editing style for a style picker", "caption": one of ${JSON.stringify(CAPS)}, "transition": one of ${JSON.stringify(TRANS)}, "punchIn": number 0 to 0.15 (how much the shots zoom in), "notes": "2 short tips to copy this style"}`;
  const opts = { modelTier: 'default' };
  try { const lim = sample.limits ? await sample.limits() : null; if (lim && lim.images && imgs.length) opts.images = imgs; } catch {}
  return await sample.json(text, opts);
}

// ------------------------------------------------------------ auto edit
function rnd(seed) { let s = seed >>> 0 || 1; return () => ((s = (s * 1664525 + 1013904223) >>> 0) / 4294967296); }

export async function makeVideo({ style, mediaIds, length, musicId, title }) {
  const r = rnd(Date.now() & 0xffff);
  const vids = mediaIds.map(id => S.media.get(id)).filter(m => m && (m.type === 'video' || m.type === 'image'));
  if (!vids.length) throw new Error('Pick at least one video or photo.');
  const music = musicId ? S.media.get(musicId) : null;
  const total = Math.max(3, Math.min(length || 30, 600));
  // shot lengths
  let lens = [];
  const sampleLen = () => {
    const { p25, median, p75 } = style.shots; const u = r();
    return Math.max(0.3, u < 0.5 ? p25 + (median - p25) * (u * 2) : median + (p75 - median) * ((u - 0.5) * 2));
  };
  let beat = null;
  if (style.beat && music) {
    try { beat = beatInfo(await decodeAudio(music.blob)); } catch {}
  }
  if (beat && beat.bpm) {
    const bi = 60 / beat.bpm; let t = 0;
    while (t < total) { let L = Math.max(1, Math.round(sampleLen() / bi)) * bi; if (t + L > total) L = total - t; if (L < 0.25) break; lens.push(L); t += L; }
  } else {
    let t = 0; while (t < total) { let L = sampleLen(); if (t + L > total) L = total - t; if (L < 0.3) { if (lens.length) lens[lens.length - 1] += L; break; } lens.push(L); t += L; }
  }
  // build clips
  if (style.aspect && !S.project.clips.length) S.project.aspect = style.aspect;
  S.project.clips = S.project.clips.filter(c => c.track === 'overlay');
  const cursor = new Map(vids.map(m => [m.id, m.type === 'video' ? Math.min(m.dur * 0.1, 1) : 0]));
  let t = 0;
  lens.forEach((L, i) => {
    const m = vids[i % vids.length];
    let inn = 0;
    if (m.type === 'video') {
      inn = cursor.get(m.id);
      if (inn + L > m.dur - 0.05) inn = Math.max(0, r() * Math.max(0, m.dur - L - 0.05));
      cursor.set(m.id, inn + L + Math.min(1.5, m.dur * 0.05));
    }
    const len = m.type === 'video' ? Math.min(L, m.dur - inn) : L;
    const c = makeClip({ type: m.type, mediaId: m.id, track: 'v1', start: t, dur: len, in: inn, fit: 'fill',
      grade: Object.assign(defaultGrade(), style.grade), volume: music ? 0 : 1,
      trans: i === 0 ? { type: style.trans.type === 'fade' ? 'fade' : 'none', dur: style.trans.dur } : { ...style.trans } });
    if (style.punch) {
      const zin = i % 2 === 0;
      c.kf.scale = [{ t: 0, v: zin ? 1 : 1 + style.punch }, { t: +len.toFixed(3), v: zin ? 1 + style.punch : 1 }];
    }
    S.project.clips.push(c); t += len;
  });
  if (music) S.project.clips.push(makeClip({ type: 'audio', mediaId: music.id, track: 'a1', start: 0, dur: Math.min(t, music.dur), in: 0 }));
  if (title && style.caption !== 'none') {
    const [, PH] = dims();
    S.project.clips.push(makeClip({ type: 'caption', track: 'cap', start: 0, dur: Math.min(3, t), text: title, style: style.caption === 'karaoke' ? 'pop' : style.caption, y: style.caption === 'title' ? 0 : PH * 0.3, size: 72, trans: { type: 'fade', dur: 0.3 } }));
  }
  S.sel = null; S.t = 0;
  commit(); emit('aspect');
  return { shots: lens.length, length: t, beat: !!(beat && beat.bpm), bpm: beat && beat.bpm };
}

export function saveStyle(st) { S.styles.unshift(st); saveSoon(); emit('styles'); }
export function deleteStyle(id) { S.styles = S.styles.filter(s => s.id !== id); saveSoon(); emit('styles'); }
