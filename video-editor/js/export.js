// Real-time MP4 export: plays the project once while recording a canvas + the mixed audio.
import { S, dims, projectEnd } from './state.js';
import { renderFrame, setExportHook, seek, play, pause, ensureAudio, recordAudioTrack } from './engine.js';

const $ = id => document.getElementById(id);
let downloads = null;
export function setDownloads(d) { downloads = d; }

function pickType() {
  const list = ['video/mp4;codecs=avc1.640028,mp4a.40.2', 'video/mp4;codecs=avc1,mp4a', 'video/mp4', 'video/webm;codecs=vp9,opus', 'video/webm;codecs=vp8,opus', 'video/webm'];
  return list.find(t => window.MediaRecorder && MediaRecorder.isTypeSupported && MediaRecorder.isTypeSupported(t)) || '';
}

export function initExport() {
  const modal = $('exportModal');
  $('exportBtn').onclick = () => {
    if (!projectEnd()) { status('Add something to the timeline first.', 'err'); }
    else status(downloads ? '' : 'Saving files needs the Claude app or claude.ai. You can still preview the export here.');
    modal.hidden = false;
  };
  $('expCancel').onclick = () => { if (running) stop(true); modal.hidden = true; };
  $('expGo').onclick = () => running ? stop(true) : start();
}

let running = false, rec = null, chunks = [], cancel = false;
function status(t, cls = '') { const s = $('expStatus'); s.className = 'status ' + cls; s.textContent = t; }

async function start() {
  const end = projectEnd(); if (!end) return;
  const type = pickType();
  if (!type) { status('This browser cannot record video. Try Chrome, Edge or Safari 16+.', 'err'); return; }
  const [PW, PH] = dims(); const res = +$('expRes').value; const fps = +$('expFps').value;
  const k = res / Math.min(PW, PH);
  const W = Math.round(PW * k / 2) * 2, H = Math.round(PH * k / 2) * 2;
  const canvas = document.createElement('canvas'); canvas.width = W; canvas.height = H;
  const ctx = canvas.getContext('2d');
  ensureAudio();
  const vs = canvas.captureStream(fps);
  const at = recordAudioTrack();
  const stream = new MediaStream([...vs.getVideoTracks(), ...(at ? [at] : [])]);
  chunks = []; cancel = false;
  try { rec = new MediaRecorder(stream, { mimeType: type, videoBitsPerSecond: res >= 1080 ? 12e6 : 6e6, audioBitsPerSecond: 192e3 }); }
  catch (e) { status('Could not start recording: ' + e.message, 'err'); return; }
  rec.ondataavailable = e => e.data && e.data.size && chunks.push(e.data);
  rec.onstop = finish;
  running = true; $('expGo').innerHTML = 'Stop'; status('Recording… keep this tab open.');
  pause(); seek(0);
  setExportHook({
    canvas,
    frame: t => { renderFrame(ctx, W, H, t, { playing: true, exporting: true }); $('expBar').style.width = Math.min(100, t / end * 100) + '%'; },
    done: () => stop(false),
  });
  // render first frame, then start
  renderFrame(ctx, W, H, 0, { playing: true, exporting: true });
  await new Promise(r => setTimeout(r, 300));
  rec.start(500);
  play();
}

function stop(user) {
  if (!running) return;
  cancel = user; running = false; pause(); setExportHook(null);
  try { rec && rec.state !== 'inactive' && rec.stop(); } catch {}
  $('expGo').innerHTML = 'Start export';
}

async function finish() {
  if (cancel) { status('Export stopped.'); $('expBar').style.width = '0'; return; }
  const type = rec.mimeType || 'video/mp4';
  const blob = new Blob(chunks, { type });
  const ext = type.includes('mp4') ? 'mp4' : 'webm';
  const name = `hoca-studio-${new Date().toISOString().slice(0, 16).replace(/[:T]/g, '-')}.${ext}`;
  $('expBar').style.width = '100%';
  const mb = (blob.size / 1048576).toFixed(1);
  if (ext !== 'mp4') status(`Done (${mb} MB). This browser records WebM, not MP4.`, 'ok');
  else status(`Done: ${mb} MB MP4.`, 'ok');
  if (!downloads) { status($('expStatus').textContent + ' Open this page in the Claude app or claude.ai to save it.', 'err'); return; }
  try { await downloads.save({ filename: name, data: blob }); status(`Saved ${name} (${mb} MB).`, 'ok'); }
  catch (e) { status('Saving was cancelled or blocked: ' + (e && (e.message || e.code)), 'err'); }
}
