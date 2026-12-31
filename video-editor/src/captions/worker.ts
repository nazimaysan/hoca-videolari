import { env, pipeline, WhisperTextStreamer, type AutomaticSpeechRecognitionPipeline, type WhisperTokenizer } from '@huggingface/transformers';
import mjs from 'onnxruntime-web/ort-wasm-simd-threaded.mjs?url';
import wasm from 'onnxruntime-web/ort-wasm-simd-threaded.wasm?url';

// Everything is one of this page's own files. Large ones are stored in parts and joined here.
interface Session { run: (feeds: Record<string, { dims: number[] }>, ...rest: unknown[]) => Promise<unknown> }
const LOCAL = '/firstcut-models/';
/** Keeps the model on the device, so only the first use downloads it. */
const kept = () => caches.open('firstcut-models-1').catch(() => null);
async function part(url: string) {
  const box = await kept(), old = await box?.match(url).catch(() => undefined); if (old) return old;
  const r = await fetch(url); if (!r.ok || !r.body) throw new Error('The speech model could not be loaded. Check your connection and try again');
  if (box) void box.put(url, r.clone()).catch(() => undefined); return r;
}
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
        if (!rd) { if (i === f.parts) return c.close(); rd = (await part(`${root}${key}.${i++}.bin`)).body!.getReader(); }
        const { done, value } = await rd.read(); if (done) { rd = null; continue; }
        got += value.length; postMessage({ load: Math.min(1, got / total) }); return c.enqueue(value);
      }
    } }, { highWaterMark: 0 });
    return new Response(body, { headers: { 'content-length': String(f.size) } });
  };
  const made = (await pipeline('automatic-speech-recognition', 'whisper', { dtype: 'q8', device: 'wasm', session_options: { enableCpuMemArena: false, enableMemPattern: false } })) as AutomaticSpeechRecognitionPipeline
  // After the first word the decoder no longer reads the 3 MB of sound data, so it is not copied in for every word.
  const d = (made.model as unknown as { sessions: Record<string, Session> }).sessions.decoder_model_merged, run = d.run.bind(d);
  d.run = (feeds, ...rest) => { const h = feeds.encoder_hidden_states, past = feeds['past_key_values.0.encoder.key']; return run(h && past?.dims[2] > 1 ? { ...feeds, encoder_hidden_states: new (h.constructor as new (t: string, x: Float32Array, dims: number[]) => typeof h)('float32', new Float32Array(h.dims[2]), [1, 1, h.dims[2]]) } : feeds, ...rest); };
  return made;
}
onmessage = async ({ data }: MessageEvent<{ base: string; model: string; audio: Float32Array | null; lang: 'tr' | 'en' }>) => {
  try {
    const run = await (asr ??= start(data.base, data.model)); if (!data.audio) return postMessage({ words: [] });
    const r = await run(data.audio, { return_timestamps: 'word', language: data.lang === 'tr' ? 'turkish' : 'english', task: 'transcribe', no_repeat_ngram_size: 4, streamer: new WhisperTextStreamer(run.tokenizer as WhisperTokenizer, { skip_prompt: true, callback_function: (say: string) => postMessage({ say }) }) });
    const one = Array.isArray(r) ? r[0] : r; postMessage({ words: (one.chunks ?? []).map((c: { text: string; timestamp: [number, number | null] }) => ({ text: c.text, start: c.timestamp[0], end: c.timestamp[1] })) });
  } catch (e) { asr = null; postMessage({ error: (e as Error).message || 'Speech recognition stopped' }); }
};
