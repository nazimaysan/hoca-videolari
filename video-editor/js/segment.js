// Free on-device person / clothes segmentation with MediaPipe (selfie multiclass model).
// Categories: 0 background, 1 hair, 2 body skin, 3 face skin, 4 clothes, 5 accessories.

let seg = null, loading = null, failed = null;
const SZ = 320; // longest side fed to the model
const inC = document.createElement('canvas');
const inX = inC.getContext('2d', { willReadFrequently: false });

export const segState = () => (seg ? 'ready' : failed ? 'failed' : loading ? 'loading' : 'idle');
export const segError = () => failed;

export function loadSegmenter(onStatus) {
  if (seg || loading) return loading || Promise.resolve(seg);
  onStatus && onStatus('Loading free AI model…');
  loading = (async () => {
    try {
      const base = new URL('../vendor/mediapipe/', import.meta.url).href;
      const { FilesetResolver, ImageSegmenter } = await import('../vendor/mediapipe/vision_bundle.js');
      const files = await FilesetResolver.forVisionTasks(base + 'wasm');
      const model = await modelBuffer(base);
      const opts = d => ({
        baseOptions: { modelAssetBuffer: model, delegate: d },
        runningMode: 'VIDEO', outputCategoryMask: true, outputConfidenceMasks: false,
      });
      try { seg = await ImageSegmenter.createFromOptions(files, opts('GPU')); }
      catch { seg = await ImageSegmenter.createFromOptions(files, opts('CPU')); }
      onStatus && onStatus('');
      return seg;
    } catch (e) {
      failed = (e && e.message) || String(e);
      console.error('segmenter', e);
      onStatus && onStatus('');
      return null;
    }
  })();
  return loading;
}

// The model ships beside the page when served from the repo, or as a zipped artifact asset.
const MODEL_ZIP = '/_blob/c0d5cd79d69ae13c09633a87ddebac80';
const isTflite = b => b.length > 1e6 && String.fromCharCode(b[4], b[5], b[6], b[7]) === 'TFL3';
async function modelBuffer(base) {
  try {
    const r = await fetch(base + 'selfie_multiclass_256x256.tflite');
    if (r.ok) { const b = new Uint8Array(await r.arrayBuffer()); if (isTflite(b)) return b; }
  } catch {}
  const r = await fetch(MODEL_ZIP);
  if (!r.ok) throw new Error('model download failed (' + r.status + ')');
  const z = new Uint8Array(await r.arrayBuffer());
  const dv = new DataView(z.buffer);
  if (dv.getUint32(0, true) !== 0x04034b50 || dv.getUint16(8, true) !== 0) throw new Error('model archive not readable');
  const size = dv.getUint32(18, true), start = 30 + dv.getUint16(26, true) + dv.getUint16(28, true);
  const b = z.subarray(start, start + size);
  if (!isTflite(b)) throw new Error('model archive damaged');
  return b;
}

let lastTs = 0;
// Returns {person, clothes} canvases (small, alpha masks) for a frame source.
export function segmentFrame(src, sw, sh, cache) {
  if (!seg || !sw || !sh) return null;
  const k = Math.min(1, SZ / Math.max(sw, sh));
  const w = Math.max(16, Math.round(sw * k)), h = Math.max(16, Math.round(sh * k));
  if (inC.width !== w || inC.height !== h) { inC.width = w; inC.height = h; }
  inX.drawImage(src, 0, 0, w, h);
  let ts = performance.now(); if (ts <= lastTs) ts = lastTs + 1; lastTs = ts;
  let out = null;
  try {
    seg.segmentForVideo(inC, ts, r => {
      const m = r.categoryMask; if (!m) return;
      const arr = m.getAsUint8Array(); const mw = m.width, mh = m.height;
      const c = cache || {};
      for (const key of ['person', 'clothes']) {
        if (!c[key]) { c[key] = document.createElement('canvas'); c[key + 'X'] = c[key].getContext('2d'); }
        if (c[key].width !== mw || c[key].height !== mh) { c[key].width = mw; c[key].height = mh; c[key + 'I'] = null; }
        if (!c[key + 'I']) c[key + 'I'] = c[key + 'X'].createImageData(mw, mh);
      }
      const P = c.personI.data, C = c.clothesI.data;
      for (let i = 0, j = 0; i < arr.length; i++, j += 4) {
        const v = arr[i];
        P[j] = P[j + 1] = P[j + 2] = 255; P[j + 3] = v ? 255 : 0;
        C[j] = C[j + 1] = C[j + 2] = 255; C[j + 3] = v === 4 ? 255 : 0;
      }
      c.personX.putImageData(c.personI, 0, 0);
      c.clothesX.putImageData(c.clothesI, 0, 0);
      m.close && m.close();
      out = c;
    });
  } catch (e) { console.warn('segment', e); }
  return out;
}
