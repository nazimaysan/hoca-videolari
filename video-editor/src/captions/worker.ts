import { env, pipeline, type AutomaticSpeechRecognitionPipeline } from '@huggingface/transformers';
import mjs from 'onnxruntime-web/ort-wasm-simd-threaded.mjs?url';
import wasm from 'onnxruntime-web/ort-wasm-simd-threaded.wasm?url';

// Everything is one of this page's own files. Large ones are stored in parts and joined here.
const LOCAL = '/firstcut-models/';
let asr: Promise<AutomaticSpeechRecognitionPipeline> | null = null;
async function start(base: string, model: string) {
  const root = new URL(`models/${model}/`, base).href, parts: Record<string, { size: number; parts: number }> = await (await fetch(root + 'parts.json')).json(), total = Object.values(parts).reduce((a, x) => a + x.size, 0); let got = 0;
  env.allowRemoteModels = false; env.allowLocalModels = true; env.localModelPath = LOCAL; env.useBrowserCache = false; env.useWasmCache = false;
  env.backends.onnx.wasm!.numThreads = 1; env.backends.onnx.wasm!.wasmPaths = { mjs: new URL(mjs, self.location.href).href, wasm: new URL(wasm, self.location.href).href };
  // The library only looks for local files under a plain path, so it gets one and we turn it into an address.
  env.fetch = async (input, init) => {
    const path = String(input), key = path.startsWith(LOCAL) ? path.slice(LOCAL.length) : ''; if (!key) return fetch(path, init);
    const f = parts[key]; if (!f) return key.endsWith('.onnx') || key.endsWith('_data') ? new Response(null, { status: 404 }) : fetch(root + key, init);
    let i = 0, rd: ReadableStreamDefaultReader<Uint8Array> | null = null;
    // Nothing is downloaded until someone reads the body, because the library first only asks whether the file exists.
    const body = new ReadableStream<Uint8Array>({ async pull(c) {
      for (;;) {
        if (!rd) { if (i === f.parts) return c.close(); const r = await fetch(`${root}${key}.${i++}.bin`); if (!r.ok || !r.body) throw new Error('The speech model could not be loaded. Check your connection and try again'); rd = r.body.getReader(); }
        const { done, value } = await rd.read(); if (done) { rd = null; continue; }
        got += value.length; postMessage({ load: Math.min(1, got / total) }); return c.enqueue(value);
      }
    } }, { highWaterMark: 0 });
    return new Response(body, { headers: { 'content-length': String(f.size) } });
  };
  return pipeline('automatic-speech-recognition', 'whisper', { dtype: 'q8', device: 'wasm', session_options: { enableCpuMemArena: false, enableMemPattern: false } }) as Promise<AutomaticSpeechRecognitionPipeline>;
}
onmessage = async ({ data }: MessageEvent<{ base: string; model: string; audio: Float32Array; lang: 'tr' | 'en' }>) => {
  try {
    const run = await (asr ??= start(data.base, data.model)), r = await run(data.audio, { return_timestamps: 'word', language: data.lang === 'tr' ? 'turkish' : 'english', task: 'transcribe', no_repeat_ngram_size: 4 });
    const one = Array.isArray(r) ? r[0] : r; postMessage({ words: (one.chunks ?? []).map((c: { text: string; timestamp: [number, number | null] }) => ({ text: c.text, start: c.timestamp[0], end: c.timestamp[1] })) });
  } catch (e) { asr = null; postMessage({ error: (e as Error).message || 'Speech recognition stopped' }); }
};
