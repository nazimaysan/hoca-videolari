import { AudioBufferSource, BufferTarget, canEncodeVideo, CanvasSource, getFirstEncodableAudioCodec, Mp4OutputFormat, Output, VideoSampleSink, WebMOutputFormat, type Input, type VideoSample } from 'mediabunny';
import { buildMix } from '../audio/mix';
import { duration, shotAt, shotStarts } from '../project/ops';
import { openInput } from '../project/media';
import { clipTime } from '../project/speed';
import type { Project } from '../project/types';
import { motionFrame } from '../motion/client';
import { drawFrame, type Picture } from '../render/frame';
import { loadFonts } from '../render/fonts';

export interface Result { blob: Blob; ext: 'mp4' | 'webm'; skipped: string[] }
/** Renders the project frame by frame. scale 1 is full size. */
export async function exportVideo(p: Project, file: (id: string) => Blob | undefined, o: { scale: number; signal: AbortSignal; onProgress: (done: number, left: number | null) => void }): Promise<Result> {
  const total = duration(p), frames = Math.round(total * p.fps); if (!frames) throw new Error('The timeline is empty');
  await loadFonts();
  const even = (n: number) => Math.round((n * o.scale) / 2) * 2, w = even(p.width), h = even(p.height), bitrate = Math.round(w * h * p.fps * 0.22);
  const avc = await canEncodeVideo('avc', { width: w, height: h, bitrate }), vp9 = avc || (await canEncodeVideo('vp9', { width: w, height: h, bitrate }));
  if (!vp9) throw new Error('This device cannot save video at this size. Try 720p');
  const canvas = new OffscreenCanvas(w, h), ctx = canvas.getContext('2d', { alpha: false })!, target = new BufferTarget(), out = new Output({ format: avc ? new Mp4OutputFormat({ fastStart: 'in-memory' }) : new WebMOutputFormat(), target });
  const video = new CanvasSource(canvas, { codec: avc ? 'avc' : 'vp9', bitrate, keyFrameInterval: 2 }); out.addVideoTrack(video, { frameRate: p.fps });
  const mix = await buildMix(p, file), skipped = new Set<string>(), inputs = new Map<string, Input>(), pics = new Map<string, ImageBitmap>(), starts = shotStarts(p.shots);
  let sound: AudioBufferSource | null = null;
  if (mix) { const codec = await getFirstEncodableAudioCodec(avc ? ['aac', 'opus'] : ['opus'], { numberOfChannels: 2, sampleRate: mix.sampleRate, bitrate: 256000 }); if (codec) { sound = new AudioBufferSource({ codec, bitrate: 256000 }); out.addAudioTrack(sound); } else skipped.add('the sound, because this device cannot encode it'); }
  let samples: AsyncGenerator<VideoSample | null, void, unknown> | null = null, current: VideoSample | null = null, shot = -1;
  const close = async () => { current?.close(); current = null; await samples?.return(undefined); samples = null; };
  try {
    await out.start(); if (sound && mix) { await sound.add(mix); sound.close(); }
    const t0 = performance.now();
    for (let f = 0; f < frames; f++) {
      if (o.signal.aborted) throw new DOMException('Cancelled', 'AbortError');
      // Sample the middle of the frame so a cut never shows a frame of the previous shot.
      const t = (f + 0.5) / p.fps, hit = shotAt(p.shots, t); let pic: Picture | null = null;
      if (hit?.shot.mediaId) {
        const s = hit.shot, m = p.media.find((x) => x.id === s.mediaId), blob = file(s.mediaId!);
        if (m && blob && m.kind === 'video') {
          if (shot !== hit.i) {
            await close(); let input = inputs.get(m.id); if (!input) inputs.set(m.id, (input = openInput(blob)));
            const list: number[] = []; for (let g = f; (g + 0.5) / p.fps < starts[hit.i] + s.dur && g < frames; g++) list.push(Math.min(m.duration - 0.001, s.in + clipTime(s, (g + 0.5) / p.fps - starts[hit.i])));
            const track = await input.getPrimaryVideoTrack(); samples = track ? new VideoSampleSink(track).samplesAtTimestamps(list) : null;
          }
          const n = await samples?.next(); if (n && !n.done && n.value) { current?.close(); current = n.value; }
          if (current) { const c = current as VideoSample; pic = { image: c.toCanvasImageSource(), w: c.displayWidth, h: c.displayHeight }; }
        } else if (m && blob) { let b = pics.get(m.id); if (!b) pics.set(m.id, (b = await createImageBitmap(blob))); pic = { image: b, w: b.width, h: b.height }; }
        if (!pic) skipped.add(m?.name ?? s.mediaId!);
      }
      shot = hit?.i ?? -1;
      const motion = new Map<string, ImageBitmap>();
      for (const l of p.layers) if (l.kind === 'motion' && t >= l.start && t < l.start + l.dur) await motionFrame(l, t - l.start, p.width, p.height, w / p.width).then((b) => motion.set(l.id, b), () => skipped.add(l.name));
      drawFrame(ctx, p, t, { clip: () => pic, motion: (l) => motion.get(l.id) ?? null }); for (const b of motion.values()) b.close();
      await video.add(f / p.fps, 1 / p.fps);
      if (f % 6 === 0) { const s = (performance.now() - t0) / 1000; o.onProgress((f + 1) / frames, f > 20 ? (s / (f + 1)) * (frames - f - 1) : null); }
    }
    await close(); video.close(); await out.finalize(); o.onProgress(1, 0);
    return { blob: new Blob([target.buffer!], { type: avc ? 'video/mp4' : 'video/webm' }), ext: avc ? 'mp4' : 'webm', skipped: [...skipped] };
  } catch (e) { await close().catch(() => undefined); await out.cancel().catch(() => undefined); throw e; } finally { for (const i of inputs.values()) i.dispose(); for (const b of pics.values()) b.close(); }
}
