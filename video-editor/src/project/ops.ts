import { clipTime } from './speed';
import { ANIMS, EFFECTS, FONTS, RAMPS, SFX, TEMPLATES, TRANSITIONS } from './types';
import type { Captions, Layer, Media, Project, Shot, Sound } from './types';

export const uid = () => Math.random().toString(36).slice(2, 10);
export const MIN = 0.1;
const num = (v: unknown, d: number, lo: number, hi: number) => {
  const n = typeof v === 'string' && v.trim() ? Number(v) : v;
  return typeof n === 'number' && Number.isFinite(n) ? Math.min(hi, Math.max(lo, n)) : d;
};
const oneOf = <T extends string>(v: unknown, list: readonly T[], d: T): T => (list.includes(v as T) ? (v as T) : d);
const hex = (v: unknown, d: string) => (typeof v === 'string' && /^#[0-9a-f]{6}$/i.test(v) ? v : d);
const obj = (v: unknown): Record<string, unknown> => (v && typeof v === 'object' && !Array.isArray(v) ? (v as Record<string, unknown>) : {});
export const list = (v: unknown): Record<string, unknown>[] => (Array.isArray(v) ? v.map(obj) : []);

export const SIZES = { '9:16': [1080, 1920], '16:9': [1920, 1080], '1:1': [1080, 1080], '4:5': [1080, 1350] } as const;
export type Ratio = keyof typeof SIZES;

export function newProject(prompt = '', ratio: Ratio = '9:16'): Project {
  const [width, height] = SIZES[ratio];
  return {
    id: uid(), name: prompt.trim().split(/\s+/).slice(0, 6).join(' ').slice(0, 48) || 'Untitled', prompt, updated: Date.now(),
    width, height, fps: 30, media: [], shots: [], layers: [], sounds: [], grade: { contrast: 1, saturation: 1, brightness: 1 },
  };
}
export const shotStarts = (shots: Shot[]) => { let t = 0; return shots.map((s) => { const a = t; t += s.dur; return a; }); };
export const duration = (p: Project) => p.shots.reduce((a, s) => a + s.dur, 0) || Math.max(0, ...p.layers.map((l) => l.start + l.dur));
export function shotAt(shots: Shot[], t: number) {
  let a = 0;
  for (let i = 0; i < shots.length; i++) { if (t < a + shots[i].dur || i === shots.length - 1) return { i, start: a, shot: shots[i] }; a += shots[i].dur; }
  return null;
}
/** Longest a shot can run on the timeline before its clip ends. */
export function maxDur(s: Shot, media: Media[]) {
  const m = media.find((x) => x.id === s.mediaId);
  return m && m.kind === 'video' ? Math.max(MIN, (m.duration - s.in) / s.speed) : 600;
}

export function cleanShot(v: unknown, media: Media[]): Shot {
  const r = obj(v), m = media.find((x) => x.id === r.mediaId && x.kind !== 'audio');
  const speed = num(r.speed, 1, 0.2, 4);
  let start = num(r.in, 0, 0, 1e5), dur = num(r.dur, 1, MIN, 600);
  if (m?.kind === 'video') {
    // Slide the in point back before cutting the length, so cuts stay on the beat.
    start = Math.max(0, Math.min(start, m.duration - dur * speed));
    dur = Math.max(MIN, Math.min(dur, (m.duration - start) / speed));
  } else start = 0;
  return {
    id: typeof r.id === 'string' && r.id ? r.id : uid(), mediaId: m?.id ?? null, bg: hex(r.bg, '#111111'), in: start, dur, speed,
    zoomFrom: num(r.zoomFrom, 1, 1, 3), zoomTo: num(r.zoomTo, 1, 1, 3), focusX: num(r.focusX, 0.5, 0, 1), focusY: num(r.focusY, 0.5, 0, 1),
    shake: num(r.shake, 0, 0, 1), transition: oneOf(r.transition, TRANSITIONS, 'cut'), volume: num(r.volume, 0, 0, 2),
    ramp: m?.kind === 'video' ? oneOf(r.ramp, RAMPS, 'none') : 'none', effect: oneOf(r.effect, EFFECTS, 'none'),
  };
}
export function cleanLayer(v: unknown): Layer | null {
  const r = obj(v), base = { id: typeof r.id === 'string' && r.id ? r.id : uid(), start: num(r.start, 0, 0, 1e4), dur: num(r.dur, 2, MIN, 600) };
  if (r.kind === 'text') {
    const text = typeof r.text === 'string' ? r.text.slice(0, 300) : '';
    if (!text.trim()) return null;
    return { ...base, kind: 'text', text, font: oneOf(r.font, FONTS, 'Inter'), size: num(r.size, 0.08, 0.02, 0.4), color: hex(r.color, '#ffffff'),
      outline: r.outline === null || r.outline === undefined ? null : hex(r.outline, '#111111'), x: num(r.x, 0.5, 0, 1), y: num(r.y, 0.5, 0, 1), anim: oneOf(r.anim, ANIMS, 'none') };
  }
  if (r.kind === 'motion') {
    const template = TEMPLATES.includes(r.template as never) ? (r.template as (typeof TEMPLATES)[number]) : null;
    const code = typeof r.code === 'string' ? r.code : '';
    const params = Object.fromEntries(Object.entries(obj(r.params)).filter(([, x]) => ['string', 'number'].includes(typeof x)).map(([k, x]) => [k, String(x).slice(0, 200)]));
    return { ...base, kind: 'motion', name: String(r.name ?? template ?? 'Motion').slice(0, 60), template, code, params };
  }
  return null;
}
export function cleanSound(v: unknown, media: Media[]): Sound | null {
  const r = obj(v), m = media.find((x) => x.id === r.mediaId && x.hasAudio), sfx = SFX.includes(r.sfx as never) ? (r.sfx as Sound['sfx']) : null;
  if (!m && !sfx) return null;
  const start = num(r.in, 0, 0, m ? Math.max(0, m.duration - MIN) : 0);
  return { id: typeof r.id === 'string' && r.id ? r.id : uid(), mediaId: m?.id ?? null, sfx: m ? null : sfx, start: num(r.start, 0, 0, 1e4), in: start,
    dur: Math.min(num(r.dur, m ? m.duration : 5, MIN, 1e4), m ? m.duration - start : 15), volume: num(r.volume, m ? 0.9 : 0.6, 0, 2),
    role: m ? oneOf(r.role, ['music', 'voice', 'sfx'] as const, 'music') : 'sfx' };
}
export function cleanCaptions(v: unknown): Captions {
  const r = obj(v), some = (x: unknown) => (x === null || x === undefined ? null : hex(x, '#111111'));
  return { show: r.show !== false, font: oneOf(r.font, FONTS, 'Montserrat'), size: num(r.size, 0.09, 0.03, 0.25), y: num(r.y, 0.72, 0, 1), color: hex(r.color, '#ffffff'), active: hex(r.active, '#ffe14d'), outline: some(r.outline), box: some(r.box), upper: r.upper === true, words: Math.round(num(r.words, 3, 1, 8)), pop: r.pop !== false };
}
/** Turns whatever Claude returned into a timeline that can always be drawn. */
export function applyPlan(p: Project, plan: unknown): Project {
  const r = obj(plan), next = { ...p, updated: Date.now() };
  if (Array.isArray(r.shots)) next.shots = list(r.shots).slice(0, 400).map((s) => cleanShot(s, p.media));
  if (Array.isArray(r.layers)) next.layers = list(r.layers).slice(0, 200).map((l) => {
    const old = p.layers.find((x) => x.id === l.id);
    // Claude sees motion layers without their code, so keep the code we have.
    return cleanLayer(old?.kind === 'motion' && !l.code ? { ...l, code: old.code } : l);
  }).filter((x): x is Layer => !!x);
  if (Array.isArray(r.sounds)) next.sounds = list(r.sounds).slice(0, 200).map((s) => cleanSound(s, p.media)).filter((x): x is Sound => !!x);
  if (r.grade) { const g = obj(r.grade); next.grade = { contrast: num(g.contrast, 1, 0.5, 2), saturation: num(g.saturation, 1, 0, 2), brightness: num(g.brightness, 1, 0.5, 1.5) }; }
  if (Object.keys(obj(r.captions)).length && (p.captions || p.media.some((m) => m.words?.length))) next.captions = cleanCaptions({ ...(p.captions ?? { outline: '#111111', upper: true }), ...obj(r.captions) });
  if (typeof r.name === 'string' && r.name.trim()) next.name = r.name.trim().slice(0, 48);
  // Ids must be unique for selection to work.
  for (const k of ['shots', 'layers', 'sounds'] as const) { const seen = new Set<string>(); (next[k] as { id: string }[]) = next[k].map((x) => { const id = seen.has(x.id) ? uid() : x.id; seen.add(id); return { ...x, id }; }); }
  const end = duration(next);
  if (next.shots.length) {
    next.layers = next.layers.filter((l) => l.start < end).map((l) => ({ ...l, dur: Math.max(MIN, Math.min(l.dur, end - l.start)) }));
    // See-through graphics over a light plain background need dark words.
    next.layers = next.layers.map((l) => {
      if (l.kind !== 'motion' || !l.template || l.params.bg) return l;
      const key = l.template === 'phone' ? 'ink' : l.template === 'title' || l.template === 'counter' ? 'color' : '', under = shotAt(next.shots, l.start)?.shot;
      if (!key || l.params[key] || !under) return l;
      const n = parseInt(under.bg.slice(1), 16), light = !under.mediaId && (n >> 16) * 0.3 + ((n >> 8) & 255) * 0.59 + (n & 255) * 0.11 > 150;
      return { ...l, params: { ...l.params, [key]: light ? '#111111' : '#ffffff' } };
    });
    next.sounds = next.sounds.filter((s) => s.start < end).map((s) => ({ ...s, dur: Math.max(MIN, Math.min(s.dur, end - s.start)) }));
  }
  return next;
}
export function split(p: Project, t: number): Project {
  const hit = shotAt(p.shots, t);
  if (!hit) return p;
  const a = t - hit.start, b = hit.shot.dur - a;
  if (a < MIN || b < MIN) return p;
  const s = hit.shot, zoom = s.zoomFrom + (s.zoomTo - s.zoomFrom) * (a / s.dur);
  const shots = [...p.shots];
  // Each half of a ramped shot keeps the part of the clip it showed, at a steady speed.
  const used = clipTime(s, a), all = s.dur * s.speed;
  shots.splice(hit.i, 1, { ...s, dur: a, speed: used / a, ramp: 'none', zoomTo: zoom }, { ...s, id: uid(), in: s.in + used, dur: b, speed: (all - used) / b, ramp: 'none', zoomFrom: zoom, transition: 'cut' });
  return { ...p, shots };
}
export function patchItem(p: Project, id: string, patch: object): Project {
  return { ...p,
    shots: p.shots.map((s) => (s.id === id ? cleanShot({ ...s, ...patch }, p.media) : s)),
    layers: p.layers.map((l) => (l.id === id ? cleanLayer({ ...l, ...patch }) ?? l : l)),
    sounds: p.sounds.map((s) => (s.id === id ? cleanSound({ ...s, ...patch }, p.media) ?? s : s)) };
}
export const removeItem = (p: Project, id: string): Project => ({ ...p, shots: p.shots.filter((s) => s.id !== id), layers: p.layers.filter((l) => l.id !== id), sounds: p.sounds.filter((s) => s.id !== id) });
export function moveShot(p: Project, id: string, by: number): Project {
  const i = p.shots.findIndex((s) => s.id === id), j = i + by;
  if (i < 0 || j < 0 || j >= p.shots.length) return p;
  const shots = [...p.shots]; [shots[i], shots[j]] = [shots[j], shots[i]];
  return { ...p, shots };
}
/** A simple cut without Claude: one shot per clip, or shots on every other beat when there is a song. */
export function quickCut(p: Project): Project {
  const clips = p.media.filter((m) => m.kind !== 'audio'), song = p.media.find((m) => m.kind === 'audio');
  if (!clips.length) return p;
  const beats = song?.beats?.filter((b) => b < 30) ?? [];
  const shots = beats.length > 8
    ? beats.filter((_, i) => i % 2 === 0).slice(1).map((b, i, arr) => { const m = clips[i % clips.length], dur = b - (arr[i - 1] ?? 0); return cleanShot({ mediaId: m.id, in: (m.moments?.[Math.floor(i / clips.length) % (m.moments.length || 1)] ?? 0) - dur / 2, dur }, p.media); })
    : clips.map((m) => cleanShot({ mediaId: m.id, dur: m.kind === 'image' ? 3 : m.duration, volume: song ? 0 : 1 }, p.media));
  return applyPlan(p, { shots, layers: p.layers, sounds: song ? [{ mediaId: song.id, start: 0, in: 0, dur: song.duration, role: 'music' }] : [] });
}
