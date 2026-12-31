// Hoca Studio: wiring of panels, transport, toolbar and capabilities.
import { S, on, emit, commit, undo, redo, resetProject, loadProject, makeClip, selClip, getClip, clipEnd, projectEnd, dims,
  uid, val, setKey, KF_PROPS, idbGet, saveSoon } from './state.js';
import { attachView, play, pause, seek, markDirty, ensureAudio, needsSegment } from './engine.js';
import { loadSegmenter, segState, segError } from './segment.js';
import { importFiles, restoreMedia, removeMedia } from './media.js';
import { initTimeline, render as renderTL } from './timeline.js';
import { initInspector } from './inspector.js';
import { initExport, setDownloads } from './export.js';
import { CAP_STYLES, SHAPES, shapePath, drawText } from './draw.js';
import { allStyles, analyzeVideo, styleFromAnalyses, askClaude, makeVideo, saveStyle, deleteStyle } from './stylelab.js';

const $ = id => document.getElementById(id);
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const icons = () => window.lucide && lucide.createIcons();
const fmtTC = t => { const h = Math.floor(t / 3600), m = Math.floor(t / 60) % 60, s = Math.floor(t) % 60, ms = Math.floor((t % 1) * 1000);
  return `${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}.${String(ms).padStart(3, '0')}`; };

let toastT = 0;
function toast(msg) { const t = $('toast'); t.textContent = msg; t.hidden = false; clearTimeout(toastT); toastT = setTimeout(() => t.hidden = true, 2800); }
on('toast', toast);
function busy(msg) { $('busy').hidden = !msg; $('busyText').textContent = msg || ''; }

// ------------------------------------------------------------ capabilities
let sample = null;
(async () => {
  if (!window.claude || !claude.use) return;
  claude.use('sample').then(s => { sample = s; }).catch(() => {});
  claude.use('downloads').then(d => setDownloads(d)).catch(() => {});
})();
async function getMcp() { try { return window.claude && claude.use ? await claude.use('mcp') : null; } catch { return null; } }

// ------------------------------------------------------------ layout & panels
const app = $('app');
function openPanel(name) {
  document.querySelectorAll('#railL .rail-btn[data-panel]').forEach(b => b.classList.toggle('on', b.dataset.panel === name));
  document.querySelectorAll('#sideL .panel').forEach(p => p.hidden = p.dataset.panel !== name);
  app.classList.remove('l-col'); app.classList.add('l-open');
}
on('openPanel', openPanel);
document.querySelectorAll('#railL .rail-btn[data-panel]').forEach(b => b.onclick = () => {
  const already = b.classList.contains('on') && app.classList.contains('l-open') && !app.classList.contains('l-col');
  if (already && innerWidth <= 860) { app.classList.remove('l-open'); return; }
  openPanel(b.dataset.panel);
});
$('collapseL').onclick = () => { app.classList.toggle('l-col'); app.classList.remove('l-open'); };
$('inspToggle').onclick = () => {
  if (innerWidth <= 1180) app.classList.toggle('r-open'); else app.classList.toggle('r-col');
  $('inspToggle').classList.toggle('on');
};
// close drawers when tapping the stage on small screens
$('stage').addEventListener('pointerdown', () => { if (innerWidth <= 860) app.classList.remove('l-open'); });
if (innerWidth > 860) app.classList.add('l-open');

const segBtns = (wrap, attr, cb) => wrap.querySelectorAll('button').forEach(b => b.onclick = () => {
  wrap.querySelectorAll('button').forEach(x => x.classList.toggle('on', x === b)); cb(b.dataset[attr]);
});
segBtns($('aiTabs'), 'ai', v => document.querySelectorAll('.ai-pane').forEach(p => p.hidden = p.dataset.ai !== v));
segBtns($('styleTabs'), 'st', v => document.querySelectorAll('.st-pane').forEach(p => p.hidden = p.dataset.st !== v));

// ------------------------------------------------------------ canvas size
const view = $('view');
function sizeView() {
  const [PW, PH] = dims(); const k = 1280 / Math.max(PW, PH);
  view.width = Math.round(PW * k); view.height = Math.round(PH * k);
  $('aspect').value = S.project.aspect; markDirty();
}
attachView(view);
on('aspect', sizeView);
$('aspect').onchange = e => { S.project.aspect = e.target.value; sizeView(); commit(); };

// ------------------------------------------------------------ media
const fileIn = $('fileIn');
fileIn.onchange = async () => { await addFiles([...fileIn.files]); fileIn.value = ''; };
$('emptyAdd').onclick = () => { openPanel('media'); fileIn.click(); };
function dropZone(el, fn) {
  el.addEventListener('dragover', e => { e.preventDefault(); el.classList.add('over'); });
  el.addEventListener('dragleave', () => el.classList.remove('over'));
  el.addEventListener('drop', e => { e.preventDefault(); el.classList.remove('over'); fn([...e.dataTransfer.files]); });
}
dropZone($('drop'), addFiles);
dropZone($('stage'), addFiles);
async function addFiles(files) {
  if (!files.length) return;
  busy(`Importing ${files.length} file${files.length > 1 ? 's' : ''}…`);
  const recs = await importFiles(files);
  busy('');
  // first video goes straight to the timeline so the editor isn't empty
  if (recs.length && !S.project.clips.length) { const v = recs.find(r => r.type !== 'audio') || recs[0]; addToTimeline(v); }
  if (recs.length) toast(`Added ${recs.length} file${recs.length > 1 ? 's' : ''}`);
}

function addToTimeline(m, track) {
  const [PW, PH] = dims();
  let c;
  if (m.type === 'audio') {
    const end = S.project.clips.filter(x => x.track === 'a1').reduce((a, x) => Math.max(a, clipEnd(x)), 0);
    c = makeClip({ type: 'audio', mediaId: m.id, track: 'a1', start: end, dur: m.dur, in: 0 });
  } else if (track === 'overlay') {
    c = makeClip({ type: m.type, mediaId: m.id, track: 'overlay', start: S.t, dur: m.type === 'image' ? 4 : m.dur, scale: 0.45, volume: 0 });
  } else {
    const end = S.project.clips.filter(x => x.track === 'v1').reduce((a, x) => Math.max(a, clipEnd(x)), 0);
    c = makeClip({ type: m.type, mediaId: m.id, track: 'v1', start: end, dur: m.type === 'image' ? 4 : m.dur, in: 0 });
    if (!S.project.clips.some(x => x.track === 'v1') && m.w && m.h) {
      const ar = m.w / m.h; S.project.aspect = ar < 0.7 ? '9:16' : ar < 0.9 ? '4:5' : ar < 1.2 ? '1:1' : '16:9'; sizeView();
    }
  }
  S.project.clips.push(c); S.sel = c.id; commit(); emit('select');
  return c;
}

function renderMedia() {
  const items = [...S.media.values()];
  $('mediaGrid').innerHTML = items.length ? items.map(m => `<div class="m-item" role="button" tabindex="0" data-id="${m.id}" title="Add to timeline">
    <div class="th" style="${m.thumb ? `background-image:url(${m.thumb})` : ''}">${m.thumb ? '' : `<i data-lucide="${m.type === 'audio' ? 'music' : 'film'}"></i>`}</div>
    ${m.dur ? `<span class="du">${m.dur.toFixed(1)}s</span>` : ''}<span class="add"><i data-lucide="plus"></i></span>
    <div class="nm">${esc(m.name)}</div></div>`).join('') : '<p class="hint">Nothing here yet.</p>';
  $('mediaGrid').querySelectorAll('.m-item').forEach(el => {
    el.onclick = () => { const m = S.media.get(el.dataset.id); if (m) { addToTimeline(m); toast('Added to timeline'); } };
    el.oncontextmenu = e => { e.preventDefault(); if (S.project.clips.some(c => c.mediaId === el.dataset.id)) return toast('It is used on the timeline'); removeMedia(el.dataset.id); };
  });
  const imgs = items.filter(m => m.type === 'image' || m.type === 'video');
  $('objMedia').innerHTML = imgs.map(m => `<button class="m-item" data-id="${m.id}"><div class="th" style="${m.thumb ? `background-image:url(${m.thumb})` : ''}"></div><div class="nm">${esc(m.name)}</div></button>`).join('') || '<p class="hint">Add photos in Media first.</p>';
  $('objMedia').querySelectorAll('.m-item').forEach(el => el.onclick = () => { addToTimeline(S.media.get(el.dataset.id), 'overlay'); toast('Added to Overlay'); });
  // selects
  const opts = (type, none) => `<option value="">${none}</option>` + items.filter(m => type.includes(m.type)).map(m => `<option value="${m.id}">${esc(m.name)}</option>`).join('');
  $('bgMedia').innerHTML = opts(['image', 'video'], 'Choose…');
  $('clothesTexture').innerHTML = opts(['image'], 'None');
  { const v = $('autoMusic').value; $('autoMusic').innerHTML = opts(['audio', 'video'], 'Clip sound'); musicChoices(v); }
  for (const id of ['autoLogo1', 'autoLogo2']) { const v = $(id).value; $(id).innerHTML = opts(['image'], 'None'); $(id).value = S.media.has(v) ? v : ''; }
  loadLogos();
  renderPick();
  syncAI();
  icons();
}
on('media', renderMedia);

// ------------------------------------------------------------ AI Studio: background + clothes
function aiTarget() {
  let c = selClip();
  if (c && c.track === 'v1' && (c.type === 'video' || c.type === 'image')) return c;
  c = S.project.clips.find(x => x.track === 'v1' && S.t >= x.start && S.t < clipEnd(x));
  return c || S.project.clips.find(x => x.track === 'v1');
}
async function needSeg() {
  if (segState() === 'ready') return true;
  busy('Loading free AI model (16 MB, once)…');
  await loadSegmenter();
  busy('');
  if (segState() !== 'ready') { toast('The AI model could not start on this device: ' + (segError() || 'unknown')); return false; }
  markDirty(); return true;
}
function syncAI() {
  const c = aiTarget();
  const mode = c ? c.bg.mode : 'none';
  $('bgModes').querySelectorAll('button').forEach(b => b.classList.toggle('on', b.dataset.bg === mode));
  $('bgColorRow').hidden = mode !== 'color';
  $('bgMediaRow').hidden = !(mode === 'image' || mode === 'video');
  $('bgBlurRow').hidden = mode !== 'blur';
  if (c) {
    $('bgColor').value = c.bg.color; $('bgBlur').value = c.bg.blur; $('edgeSoft').value = c.bg.soft ?? 3;
    if (c.bg.mediaId) $('bgMedia').value = c.bg.mediaId;
    $('clothesOn').checked = c.clothes.on; $('clothesColor').value = c.clothes.color;
    $('clothesStrength').value = Math.round(c.clothes.strength * 100); $('clothesTexture').value = c.clothes.texture || '';
  }
}
on('select', syncAI); on('change', syncAI);
$('bgModes').querySelectorAll('button').forEach(b => b.onclick = async () => {
  const c = aiTarget(); if (!c) return toast('Add a video to Video 1 first');
  const mode = b.dataset.bg;
  if (mode !== 'none' && !(await needSeg())) return;
  c.bg.mode = mode;
  if ((mode === 'image' || mode === 'video') && !c.bg.mediaId) {
    const m = [...S.media.values()].find(x => x.type === (mode === 'image' ? 'image' : 'video') && x.id !== c.mediaId);
    if (m) c.bg.mediaId = m.id; else toast(`Add a ${mode} in Media to use as the background`);
  }
  commit(); syncAI();
});
$('bgColor').oninput = e => { const c = aiTarget(); if (c) { c.bg.color = e.target.value; markDirty(); } };
$('bgColor').onchange = () => commit();
$('bgMedia').onchange = e => { const c = aiTarget(); if (c) { c.bg.mediaId = e.target.value; const m = S.media.get(e.target.value); if (m) c.bg.mode = m.type === 'video' ? 'video' : 'image'; commit(); } };
$('bgBlur').oninput = e => { const c = aiTarget(); if (c) { c.bg.blur = +e.target.value; markDirty(); } };
$('bgBlur').onchange = () => commit();
$('edgeSoft').oninput = e => { const c = aiTarget(); if (c) { c.bg.soft = +e.target.value; markDirty(); } };
$('edgeSoft').onchange = () => commit();
$('goObjects').onclick = () => openPanel('objects');

const SW = ['#111111', '#ffffff', '#d62828', '#2f6bff', '#14864a', '#f2b705', '#7444f0', '#e2600b', '#8a5a3c', '#ff6fb5', '#1e3a5f', '#6b6b70', '#c9a27e', '#00a6a6', '#5a2d0c', '#2b2b2b'];
$('clothesSwatches').innerHTML = SW.map(c => `<button style="background:${c}" data-c="${c}" aria-label="${c}"></button>`).join('');
$('clothesSwatches').querySelectorAll('button').forEach(b => b.onclick = async () => {
  const c = aiTarget(); if (!c) return toast('Add a video to Video 1 first');
  if (!(await needSeg())) return;
  c.clothes.on = true; c.clothes.color = b.dataset.c;
  $('clothesSwatches').querySelectorAll('button').forEach(x => x.classList.toggle('on', x === b));
  commit(); syncAI();
});
$('clothesOn').onchange = async e => {
  const c = aiTarget(); if (!c) { e.target.checked = false; return toast('Add a video to Video 1 first'); }
  if (e.target.checked && !(await needSeg())) { e.target.checked = false; return; }
  c.clothes.on = e.target.checked; commit();
};
$('clothesColor').oninput = e => { const c = aiTarget(); if (c) { c.clothes.color = e.target.value; c.clothes.on = true; $('clothesOn').checked = true; markDirty(); } };
$('clothesColor').onchange = async () => { await needSeg(); commit(); };
$('clothesStrength').oninput = e => { const c = aiTarget(); if (c) { c.clothes.strength = e.target.value / 100; markDirty(); } };
$('clothesStrength').onchange = () => commit();
$('clothesTexture').onchange = e => { const c = aiTarget(); if (c) { c.clothes.texture = e.target.value; commit(); } };

// ------------------------------------------------------------ AI Pro (Kling through the viewer's connector)
$('proIdeas').querySelectorAll('button').forEach(b => b.onclick = () => {
  const ideas = {
    'Black leather jacket': 'Change the clothes of the person in 视频1 into a black leather jacket. Keep the face, motion, camera and background exactly the same.',
    'Beach at sunset behind': 'Replace the background of 视频1 with a tropical beach at sunset. Keep the person, motion and lighting on the person the same.',
    'Add a red sports car behind': 'Add a red sports car parked in the background of 视频1. Keep everything else the same.',
    'Snow falling': 'Add gentle snow falling across the whole scene of 视频1. Keep everything else the same.',
  };
  $('proPrompt').value = ideas[b.textContent] || b.textContent;
});
let proBusy = false;
$('proGo').onclick = async () => {
  if (proBusy) return;
  const st = $('proStatus'); const say = (t, cls = '') => { st.className = 'status ' + cls; st.textContent = t; };
  const url = $('proUrl').value.trim(); let prompt = $('proPrompt').value.trim();
  if (!/^https:\/\//.test(url)) return say('Paste a public https link to the clip first.', 'err');
  if (!prompt) return say('Describe what to change.', 'err');
  if (!/视频1/.test(prompt)) prompt = 'In 视频1: ' + prompt;
  const mcp = await getMcp();
  if (!mcp) return say('AI Pro needs this page open in Claude with your Kling connector connected.', 'err');
  proBusy = true; $('proGo').disabled = true;
  try {
    say('Sending to Kling…');
    const keep = $('proSound').value === 'keep';
    const model = $('proModel').value;
    const args = [{ name: 'prompt', value: prompt }];
    if (model === 'kling-video-v3_0_omni') args.push({ name: 'aspect_ratio', value: 'auto' }, { name: 'enable_audio', value: 'false' }, { name: 'keepOriginalSound', value: keep ? 'true' : 'false' });
    const r = await mcp.callTool('kling-ai', 'omni_ref_video', { model, arguments: args, inputs: [{ name: 'video_1', inputType: 'URL', url }],
      rationale: 'User asked the Hoca Studio editor to edit their own clip with a text instruction.' });
    const p = payloadOf(r);
    const gid = findKey(p, 'generationId') || findKey(p, 'generation_id');
    if (!gid) throw new Error('Kling did not return a job id: ' + JSON.stringify(p).slice(0, 200));
    for (let i = 0; i < 90; i++) {
      say(`Kling is working… ${i * 10}s (usually 1 to 5 minutes)`);
      await new Promise(res => setTimeout(res, 10000));
      const q = payloadOf(await mcp.callTool('kling-ai', 'query_tasks', { generationId: gid }, { cache: false }));
      const s = JSON.stringify(q);
      const vid = (s.match(/https:\/\/[^"\s]+?\.mp4[^"\s]*/) || [])[0];
      if (vid) {
        st.className = 'status ok'; st.textContent = 'Done. ';
        const a = document.createElement('a'); a.href = vid; a.target = '_blank'; a.rel = 'noopener'; a.textContent = 'Open the edited clip';
        st.append(a, document.createTextNode(' — save it, then add it under Media. Link works for 24 hours.'));
        return;
      }
      if (/fail|error|reject|moderation/i.test(findKey(q, 'status') || '')) throw new Error(s.slice(0, 300));
    }
    say('Still running. Check your Kling account later.', 'err');
  } catch (e) {
    say('Kling: ' + (e && (e.message || e.code) || e), 'err');
  } finally { proBusy = false; $('proGo').disabled = false; }
};
function payloadOf(r) {
  let p = r && (r.payload ?? r);
  if (typeof p === 'string') { try { p = JSON.parse(p); } catch {} }
  if (p && !p.generationId && r && r.content) { for (const b of r.content) if (b.type === 'text') { try { return JSON.parse(b.text); } catch {} } }
  return p;
}
function findKey(o, k) {
  if (!o || typeof o !== 'object') return null;
  if (k in o && typeof o[k] !== 'object') return String(o[k]);
  for (const v of Object.values(o)) { const f = findKey(v, k); if (f) return f; }
  return null;
}

// ------------------------------------------------------------ Styles
let pickedStyle = 'r-hype';
function swatch(st) {
  const g = st.grade || {};
  const a = g.shadow || (g.temp > 0 ? '#c8762e' : g.temp < 0 ? '#2e6bc8' : '#555b66');
  const b = g.high || (g.sat > 0 ? '#ff5a1f' : g.sat < -0.1 ? '#b8b2a8' : '#e9e7e1');
  return `<span class="sw"><span style="background:${a}"></span><span style="background:${b}"></span></span>`;
}
function renderStyles() {
  $('styleList').innerHTML = allStyles().map(st => `<div class="style-item ${st.id === pickedStyle ? 'on' : ''}" role="button" tabindex="0" data-id="${st.id}">
    ${swatch(st)}<span><b>${esc(st.name)}${st.learned ? ' · learned' : st.recipe ? ' · from your edits' : ''}</b><small>${esc(st.desc)}</small></span>
    ${st.learned ? `<button class="x" data-del="${st.id}" aria-label="Delete style"><i data-lucide="trash-2"></i></button>` : '<span></span>'}</div>`).join('');
  $('styleList').querySelectorAll('.style-item').forEach(el => el.onclick = e => {
    if (e.target.closest('[data-del]')) { deleteStyle(e.target.closest('[data-del]').dataset.del); return; }
    pickedStyle = el.dataset.id; renderStyles();
    const st = allStyles().find(s => s.id === pickedStyle);
    if (st && (st.recipe || st.action)) $('autoLen').value = Math.round(st.natural);
    musicChoices(st && st.song ? '__style' : $('autoMusic').value);
  });
  const cur = allStyles().find(s => s.id === pickedStyle);
  $('autoLogos').hidden = !(cur && cur.logos);
  if (cur && cur.logos) { loadLogos(); ensureBuiltinLogos(cur); }
  icons();
}
on('styles', renderStyles);
// logos picked for a style are remembered and filled in whenever that style is picked again
const logoKey = id => 'hoca-logos:' + id;
function loadLogos() {
  let v = null; try { v = JSON.parse(localStorage.getItem(logoKey(pickedStyle)) || 'null'); } catch {}
  if (!v) return;
  ['autoLogo1', 'autoLogo2'].forEach((id, i) => { if (v[i] && S.media.has(v[i])) $(id).value = v[i]; });
}
// the GTA VI style brings its own two logos: added to Media and picked the first time the style is used
// files that ship with a style (its song, its logos): added to Media once, then reused by name
async function builtinMedia(url, name, type) {
  let m = [...S.media.values()].find(x => x.name === name && x.type === type.split('/')[0]);
  if (m) return m;
  try { const r = await fetch(url); if (!r.ok) return null; [m] = await importFiles([new File([await r.blob()], name, { type })]); return m || null; }
  catch { return null; }
}
// "Style's song" leads the music list for styles that bring their own song
function musicChoices(keep) {
  const sel = $('autoMusic'); const st = allStyles().find(s => s.id === pickedStyle);
  const old = sel.querySelector('option[value="__style"]'); if (old) old.remove();
  if (st && st.song) sel.insertAdjacentHTML('afterbegin', `<option value="__style">Style's song</option>`);
  if (keep !== undefined) sel.value = [...sel.options].some(o => o.value === keep) ? keep : (st && st.song ? '__style' : '');
}
let logoJob = null;
function ensureBuiltinLogos(st) {
  if (!logoJob) logoJob = addBuiltinLogos(st).finally(() => { logoJob = null; });
  return logoJob;
}
async function addBuiltinLogos(st) {
  if (!st || !st.builtinLogos) return;
  let v = null; try { v = JSON.parse(localStorage.getItem(logoKey(st.id)) || 'null'); } catch {}
  if (v) return;
  const ids = [];
  for (const [url, name] of st.builtinLogos) {
    const m = await builtinMedia(url, name, 'image/png');
    ids.push(m ? m.id : '');
  }
  if (pickedStyle !== st.id) return;
  $('autoLogo1').value = ids[0]; $('autoLogo2').value = ids[1];
  try { localStorage.setItem(logoKey(st.id), JSON.stringify(ids)); } catch {}
}
for (const id of ['autoLogo1', 'autoLogo2']) $(id).onchange = () => {
  try { localStorage.setItem(logoKey(pickedStyle), JSON.stringify([$('autoLogo1').value, $('autoLogo2').value])); } catch {}
};
function renderPick() {
  const vids = [...S.media.values()].filter(m => m.type === 'video' || m.type === 'image');
  const logoNames = new Set(allStyles().flatMap(s => (s.builtinLogos || []).map(l => l[1])));
  $('pickClips').innerHTML = vids.length ? vids.map(m => `<label><input type="checkbox" value="${m.id}" ${logoNames.has(m.name) ? '' : 'checked'}><span>${esc(m.name)}</span></label>`).join('')
    : '<span class="empty">Add videos or photos in Media first.</span>';
}
$('autoGo').onclick = async () => {
  const st = allStyles().find(s => s.id === pickedStyle);
  const out = $('autoStatus');
  if (st && st.builtinLogos) await ensureBuiltinLogos(st);
  const logos = st && st.logos ? [$('autoLogo1').value, $('autoLogo2').value] : [];
  let musicId = $('autoMusic').value, styleSong = false;
  if (musicId === '__style') {
    out.className = 'status'; out.textContent = 'Adding the style\'s song…';
    const m = st.song ? await builtinMedia(st.song[0], st.song[1], 'audio/mpeg') : null;
    musicId = m ? m.id : ''; styleSong = !!m;
    musicChoices('__style');
  }
  const ids = [...$('pickClips').querySelectorAll('input:checked')].map(i => i.value).filter(id => !logos.includes(id));
  if (!st) return;
  if (!ids.length) { out.className = 'status err'; out.textContent = 'Pick at least one clip.'; return; }
  out.className = 'status'; out.textContent = 'Editing…';
  try {
    const r = await makeVideo({ style: st, mediaIds: ids, length: +$('autoLen').value || 30, musicId, styleSong, title: $('autoTitle').value.trim(), logos, onProg: t => { out.textContent = t; } });
    out.className = 'status ok';
    out.textContent = `Made ${r.shots} shots, ${r.length.toFixed(1)}s${r.beat ? `, cut to the beat at ${r.bpm} BPM` : ''}${r.ff ? `, ${r.ff} fast-forwarded wait${r.ff > 1 ? 's' : ''}` : ''}. Press play.`;
    seek(0);
  } catch (e) { out.className = 'status err'; out.textContent = e.message; }
};
// learn
let refFiles = [];
$('refIn').onchange = e => { refFiles = [...e.target.files]; $('refNames').textContent = refFiles.map(f => f.name).join(', ') || 'No videos yet'; };
dropZone($('refDrop'), fs => { refFiles = fs.filter(f => /video/.test(f.type) || /\.(mp4|mov|webm)$/i.test(f.name)); $('refNames').textContent = refFiles.map(f => f.name).join(', '); });
$('learnGo').onclick = async () => {
  const out = $('learnStatus'); const say = (t, cls = '') => { out.className = 'status ' + cls; out.textContent = t; };
  if (!refFiles.length) return say('Add at least one example video.', 'err');
  $('learnGo').disabled = true;
  try {
    const list = [];
    for (const f of refFiles) list.push(await analyzeVideo(f, say));
    const name = $('styleName').value.trim() || refFiles[0].name.replace(/\.[^.]+$/, '') + ' style';
    let style = styleFromAnalyses(name, list);
    if ($('useClaude').checked && sample) {
      say('Claude is looking at the frames…');
      try { const cj = await askClaude(sample, list, style); style = styleFromAnalyses(name, list, cj); }
      catch (e) { say('Claude was not available (' + (e.code || e.message) + '). Saved from measurements only.'); }
    }
    saveStyle(style); pickedStyle = style.id; renderStyles();
    say('Learned. Pick clips under “Make a video”.', 'ok');
    showLearned(style);
  } catch (e) { say('Could not read that video: ' + e.message, 'err'); }
  finally { $('learnGo').disabled = false; }
};
function showLearned(st) {
  const h = st.shots.hist || []; const mx = Math.max(1, ...h);
  $('learnResult').innerHTML = `<div class="lr-out"><b>${esc(st.name)}</b><span class="hint">${esc(st.desc)}</span>
    <div class="kv"><span>Typical shot</span><span>${st.shots.median}s</span><span>Beat sync</span><span>${st.beat ? 'Yes' : 'No'}${st.bpm ? ` · ${st.bpm} BPM` : ''}</span>
    <span>Transition</span><span>${st.trans.type === 'none' ? 'Hard cut' : st.trans.type}</span><span>Zoom-in</span><span>${Math.round(st.punch * 100)}%</span>
    <span>Captions</span><span>${esc((CAP_STYLES[st.caption] || {}).name || st.caption)}</span><span>Format</span><span>${st.aspect}</span></div>
    <span class="lbl">Shot lengths (0.5s → 9s+)</span><div class="shotbars">${h.map(v => `<div style="height:${v / mx * 100}%"></div>`).join('')}</div>
    ${st.notes ? `<span class="hint">${esc(st.notes)}</span>` : ''}</div>`;
}

// ------------------------------------------------------------ captions
let capStyle = 'clean';
function renderCapStyles() {
  const W = 220, H = 62;
  $('capStyles').innerHTML = Object.entries(CAP_STYLES).map(([k]) => `<button data-k="${k}" class="${k === capStyle ? 'on' : ''}"><canvas width="${W}" height="${H}" style="width:100%;height:100%"></canvas></button>`).join('');
  $('capStyles').querySelectorAll('button').forEach(b => {
    const cv = b.querySelector('canvas'); const x = cv.getContext('2d');
    const [PW] = dims();
    drawText(x, { style: b.dataset.k, text: CAP_STYLES[b.dataset.k].name, size: 26 * PW / W, x: 0, y: 0, scale: 1, rotate: 0, kf: {}, start: 0, dur: 1, color: '#ffffff' }, 0.3, W, H, null, true);
    b.onclick = () => {
      capStyle = b.dataset.k; const c = selClip();
      if (c && (c.type === 'caption' || c.type === 'text')) { c.style = capStyle; commit(); }
      renderCapStyles();
    };
  });
}
function capY() { const [, PH] = dims(); return Math.round(PH * (S.project.aspect === '9:16' ? 0.22 : 0.32)); }
$('capAdd').onclick = () => {
  const text = $('capText').value.trim(); if (!text) return toast('Type the caption first');
  const c = makeClip({ type: 'caption', track: 'cap', start: S.t, dur: +$('capDur').value || 3, text, style: capStyle, y: capY(), size: 60 });
  S.project.clips.push(c); S.sel = c.id; commit(); emit('select'); $('capText').value = '';
};
$('capBulkGo').onclick = () => {
  const parts = $('capBulk').value.split(/(?<=[.!?])\s+|\n+/).map(s => s.trim()).filter(Boolean);
  if (!parts.length) return toast('Paste some text first');
  let t = S.t;
  for (const p of parts) {
    const d = Math.max(1.2, Math.min(6, p.split(/\s+/).length * 0.38));
    S.project.clips.push(makeClip({ type: 'caption', track: 'cap', start: t, dur: d, text: p, style: capStyle, y: capY(), size: 60 }));
    t += d;
  }
  commit(); toast(`${parts.length} captions added`);
};

// ------------------------------------------------------------ objects
$('stickers').innerHTML = SHAPES.map(s => `<button data-s="${s}" title="${s}"><canvas width="64" height="64"></canvas></button>`).join('');
$('stickers').querySelectorAll('button').forEach(b => {
  const x = b.querySelector('canvas').getContext('2d'); x.translate(32, 32); shapePath(x, b.dataset.s, 48, '#ff5a1f');
  b.onclick = () => {
    const c = makeClip({ type: 'shape', track: 'overlay', shape: b.dataset.s, color: '#ff5a1f', size: 300, start: S.t, dur: 3 });
    S.project.clips.push(c); S.sel = c.id; commit(); emit('select');
  };
});
$('objTextAdd').onclick = () => {
  const text = $('objText').value.trim() || 'Text';
  const c = makeClip({ type: 'text', track: 'overlay', text, style: 'title', size: 120, start: S.t, dur: 3 });
  S.project.clips.push(c); S.sel = c.id; commit(); emit('select'); $('objText').value = '';
};

// ------------------------------------------------------------ transport & toolbar
const playBtn = $('play');
function setPlayIcon() { playBtn.innerHTML = `<i data-lucide="${S.playing ? 'pause' : 'play'}"></i>`; icons(); }
on('playstate', setPlayIcon);
playBtn.onclick = () => (S.playing ? pause() : play());
$('toStart').onclick = () => seek(0);
$('toEnd').onclick = () => seek(projectEnd());
on('time', () => { $('tc').textContent = fmtTC(S.t); });
$('undo').onclick = undo; $('redo').onclick = redo;
$('snap').onchange = e => S.snap = e.target.checked;
$('loop').onchange = e => S.loop = e.target.checked;
$('zoom').oninput = e => { S.zoom = +e.target.value; emit('zoom'); };
$('zIn').onclick = () => { S.zoom = Math.min(300, S.zoom * 1.25); $('zoom').value = S.zoom; emit('zoom'); };
$('zOut').onclick = () => { S.zoom = Math.max(10, S.zoom / 1.25); $('zoom').value = S.zoom; emit('zoom'); };
$('newProj').onclick = () => {
  if (!S.project.clips.length) return;
  if ($('newProj').dataset.armed) { delete $('newProj').dataset.armed; resetProject(); sizeView(); toast('New project. Your media is still in Media.'); }
  else { $('newProj').dataset.armed = 1; toast('Tap New again to clear the timeline'); setTimeout(() => delete $('newProj').dataset.armed, 3000); }
};

function split() {
  const c = selClip() || S.project.clips.find(x => x.track === 'v1' && S.t > x.start && S.t < clipEnd(x));
  if (!c || S.t <= c.start + 0.05 || S.t >= clipEnd(c) - 0.05) return toast('Put the playhead inside a clip to split');
  const d = S.t - c.start;
  const b = JSON.parse(JSON.stringify(c)); b.id = uid();
  b.start = S.t; b.dur = c.dur - d; if (c.mediaId && S.media.get(c.mediaId)?.type !== 'image') b.in = c.in + d * c.speed;
  b.trans = { type: 'none', dur: c.trans.dur };
  for (const p of Object.keys(c.kf)) {
    const v = val(c, p, S.t);
    b.kf[p] = [{ t: 0, v }, ...c.kf[p].filter(k => k.t > d).map(k => ({ t: +(k.t - d).toFixed(3), v: k.v }))];
    c.kf[p] = [...c.kf[p].filter(k => k.t < d), { t: +d.toFixed(3), v }];
  }
  c.dur = d; S.project.clips.push(b); S.sel = b.id; commit(); emit('select');
}
function dup() {
  const c = selClip(); if (!c) return toast('Select a clip first');
  const b = JSON.parse(JSON.stringify(c)); b.id = uid(); b.start = clipEnd(c);
  S.project.clips.push(b); S.sel = b.id; commit(); emit('select');
}
function del() {
  const c = selClip(); if (!c) return toast('Select a clip first');
  S.project.clips = S.project.clips.filter(x => x.id !== c.id); S.sel = null; commit(); emit('select');
}
function kfAdd() {
  const c = selClip(); if (!c || c.track === 'a1') return toast('Select a video, photo, text or caption');
  if (S.t < c.start || S.t > clipEnd(c)) return toast('Move the playhead over the clip');
  KF_PROPS.forEach(p => setKey(c, p, S.t, val(c, p, S.t))); commit(); toast('Keyframe added. Change values at another time to animate.');
}
$('split').onclick = split; $('dup').onclick = dup; $('del').onclick = del; $('kfAdd').onclick = kfAdd;

addEventListener('keydown', e => {
  if (e.target.matches('input,textarea,select')) return;
  const k = e.key.toLowerCase();
  if (k === ' ') { e.preventDefault(); S.playing ? pause() : play(); }
  else if ((e.metaKey || e.ctrlKey) && k === 'z') { e.preventDefault(); e.shiftKey ? redo() : undo(); }
  else if ((e.metaKey || e.ctrlKey) && k === 'y') { e.preventDefault(); redo(); }
  else if ((e.metaKey || e.ctrlKey) && k === 'd') { e.preventDefault(); dup(); }
  else if (k === 's') split();
  else if (k === 'delete' || k === 'backspace') del();
  else if (k === 'arrowleft') seek(S.t - (e.shiftKey ? 1 : 1 / 30));
  else if (k === 'arrowright') seek(S.t + (e.shiftKey ? 1 : 1 / 30));
});

// drag the selected clip on the preview
view.addEventListener('pointerdown', e => {
  const c = selClip(); if (!c || c.track === 'a1' || S.t < c.start || S.t > clipEnd(c)) return;
  e.preventDefault(); view.setPointerCapture(e.pointerId);
  const r = view.getBoundingClientRect(); const [PW] = dims(); const k = PW / r.width;
  const x0 = e.clientX, y0 = e.clientY, ox = val(c, 'x', S.t), oy = val(c, 'y', S.t);
  const kx = (c.kf.x || []).length, ky = (c.kf.y || []).length;
  const mv = ev => {
    const nx = Math.round(ox + (ev.clientX - x0) * k), ny = Math.round(oy + (ev.clientY - y0) * k);
    if (kx) setKey(c, 'x', S.t, nx); else c.x = nx;
    if (ky) setKey(c, 'y', S.t, ny); else c.y = ny;
    markDirty();
  };
  const up = () => { view.removeEventListener('pointermove', mv); view.removeEventListener('pointerup', up); commit(); };
  view.addEventListener('pointermove', mv); view.addEventListener('pointerup', up);
});

// first gesture unlocks audio (iPad needs this)
addEventListener('pointerdown', () => ensureAudio(), { once: true });

// ------------------------------------------------------------ empty state & live updates
function emptyState() { $('stageEmpty').hidden = S.project.clips.length > 0; }
on('change', () => { emptyState(); markDirty(); if (needsSegment() && segState() === 'idle') needSeg(); });
on('live', markDirty);

// ------------------------------------------------------------ boot
(async () => {
  icons();
  initTimeline(); initInspector(); initExport();
  renderCapStyles(); renderStyles(); renderMedia();
  try {
    const [p, st] = await Promise.all([idbGet('kv', 'project'), idbGet('kv', 'styles')]);
    if (Array.isArray(st)) S.styles = st;
    await restoreMedia();
    if (p && p.clips) { p.clips = p.clips.filter(c => !c.mediaId || S.media.has(c.mediaId)); loadProject(p); }
  } catch (e) { console.warn('restore', e); }
  sizeView(); renderStyles(); emptyState(); emit('change'); emit('time');
  if (needsSegment()) needSeg();
})();
