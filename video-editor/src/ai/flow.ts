import { md5 } from './md5';
import { applyPlan, duration, list, shotStarts, uid } from '../project/ops';
import { contactSheets } from '../project/media';
import { ANIMS, FONTS, SFX, EFFECTS, RAMPS, TRANSITIONS, type MotionLayer, type Project } from '../project/types';
import { isRecipe } from '../skills/recipes';
import type { Skill } from '../skills/store';
import { broken, keyOf } from '../motion/client';
import { stills } from '../render/stills';
import { snapCuts } from '../project/beat';
import { tidyEdges } from '../render/edges';
import { ask, askJson, AskError, images, type ModelId } from './claude';

export interface Ref { title: string; url: string; why: string }
export interface Style { summary: string; pace: string; transitions: string; text: string; colour: string; sound: string }
export interface Question { id: string; question: string; options: string[] }
export interface Find { title: string; by: string; url: string; source: string; free: boolean; why: string; page?: string; at?: string; checked?: boolean }
export type Stage = 'refs' | 'questions' | 'finds' | 'files' | 'build' | 'edit';
export interface Flow { stage: Stage; model: ModelId; kind: string; refs: Ref[]; style: Style | null; questions: Question[]; answers: Record<string, string>; songs: Find[]; clips: Find[]; chat: { who: 'you' | 'claude'; text: string }[]; skill?: Skill | null }
type Files = (id: string) => Blob | undefined;
type Run = { signal: AbortSignal; note?: (s: string) => void };

const str = (v: unknown, n = 400) => (typeof v === 'string' ? v.trim().slice(0, n) : '');
const link = (v: unknown) => { try { const u = new URL(str(v, 2000)); return /^https?:$/.test(u.protocol) ? u.href : ''; } catch { return ''; } };
const LANG = 'Write every sentence the person will read in the language of their request.';
const about = (p: Project, f: Flow) => `The request: """${p.prompt}"""\nKind of video: ${f.kind || 'not said'}\nFormat: ${p.width} x ${p.height}, ${p.fps} fps`;
const decided = (f: Flow) => [f.skill?.rules ? `${isRecipe(f.skill.id) ? 'The edit recipe the person chose' : "The person's own edit skill"}, "${f.skill.name}". This is how they want their videos edited, so follow every rule that fits this footage. It wins over your own taste and over any references. The request and their answers win over it:\n${f.skill.rules}${f.skill.facts ? `\nMeasured in the example it was learned from:\n${f.skill.facts}` : ''}` : '', f.style ? `Approved style, taken from references:\n${JSON.stringify(f.style)}` : '', Object.keys(f.answers).length ? `The person's answers:\n${f.questions.map((q) => `- ${q.question} ${f.answers[q.id] || 'You decide'}`).join('\n')}` : ''].filter(Boolean).join('\n\n');

export async function findRefs(p: Project, f: Flow, r: Run, avoid: Ref[] = []) {
  const j = await askJson(`You are a video editor researching a job before starting it.\n${about(p, f)}\n\nSearch the web for 3 to 5 edits or videos close to this request, and for what editors say makes that kind of edit work: cut rhythm, speed ramps, transitions, text, colour, sound design. Prefer specific videos, breakdowns and tutorials over general articles.${avoid.length ? ` The person rejected these, so find different ones: ${avoid.map((x) => x.url).join(', ')}` : ''}\nYou read pages about these videos and cannot watch them. Describe only what the pages support, and never invent a link.\n${LANG}\n\nReply with only this JSON:\n{"references":[{"title":"","url":"","why":"one sentence on what to take from it"}],"style":{"summary":"two sentences","pace":"average shot length and where it changes","transitions":"","text":"","colour":"","sound":""}}`, { model: f.model, webSearch: true, signal: r.signal });
  const refs = list(j.references).map((x) => ({ title: str(x.title, 140), url: link(x.url), why: str(x.why) })).filter((x) => x.title && x.url).slice(0, 5), s = (j.style ?? {}) as Record<string, unknown>;
  if (!refs.length) throw new AskError('invalid_json', 'No references came back. Search again, or describe the edit in more detail');
  return { refs, style: { summary: str(s.summary), pace: str(s.pace), transitions: str(s.transitions), text: str(s.text), colour: str(s.colour), sound: str(s.sound) } };
}
export async function makeQuestions(p: Project, f: Flow, r: Run) {
  const j = await askJson(`You are a video editor about to start a job.\n${about(p, f)}\n${decided(f)}\n\nAsk the 3 to 5 questions whose answers would change the edit most, such as length, mood, the song, names and text on screen, or which moment matters. Do not ask what the request or the edit skill already says. Give each 2 to 4 short options. Put your recommendation first.\n${LANG}\n\nReply with only this JSON:\n{"questions":[{"question":"","options":["",""]}]}`, { model: f.model, signal: r.signal, effort: 'low' });
  const q = list(j.questions).map((x, i) => ({ id: `q${i}`, question: str(x.question, 200), options: (Array.isArray(x.options) ? x.options : []).map((o) => str(o, 80)).filter(Boolean).slice(0, 4) })).filter((x) => x.question).slice(0, 5);
  if (!q.length) throw new AskError('invalid_json', 'No questions came back. Try again'); return q;
}
/** Sites whose pages have a real download button. Everything else can only be opened and watched. */
const SAVES = ['pexels.com', 'pixabay.com', 'mixkit.co', 'coverr.co', 'videvo.net', 'freesound.org', 'archive.org', 'commons.wikimedia.org', 'freemusicarchive.org', 'incompetech.com'];
export const canSave = (url: string) => { try { const h = new URL(url).hostname; return SAVES.some((d) => h === d || h.endsWith('.' + d)); } catch { return false; } };
/** The address of the file itself, for free finds on sites where it follows from the page. Never for anything copyrighted or not checked. */
export function fileOf(x: Pick<Find, 'url' | 'free' | 'checked'>): string | null {
  if (!x.free || !x.checked) return null;
  try {
    const u = new URL(x.url), h = u.hostname.replace(/^(www|m)\./, ''); let m: RegExpMatchArray | null;
    if (h === 'pexels.com' && (m = u.pathname.match(/\/video\/(?:[^/]*-)?(\d+)\/?$/))) return `https://www.pexels.com/download/video/${m[1]}/`;
    if ((h === 'commons.wikimedia.org' || h === 'commons.m.wikimedia.org') && (m = u.pathname.match(/^\/wiki\/File:(.+)$/))) {
      const n = decodeURIComponent(m[1]).replace(/ /g, '_'), name = n[0].toUpperCase() + n.slice(1), k = md5(name); return `https://upload.wikimedia.org/wikipedia/commons/${k[0]}/${k.slice(0, 2)}/${encodeURIComponent(name)}?download`;
    }
    if (h === 'archive.org' && (m = u.pathname.match(/^\/details\/([^/]+)/))) return `https://archive.org/download/${m[1]}`;
  } catch { /* Not a web address. */ }
  return null;
}

export async function findMedia(p: Project, f: Flow, r: Run) {
  const j = await askJson(`You are a video editor gathering material.\n${about(p, f)}\n${decided(f)}\n\nFirst plan the moments this edit needs. Then search the web for 3 to 5 songs that fit the rhythm and mood, and for up to 8 clips, each filling one of those moments.\nRules for clips:\n- A clip must show the actual subject. If the request names a match, team, player, film or person, every clip must be of exactly that, including the right teams and year. Never offer a stranger or generic stock footage as a stand-in. Fewer clips, or none, is better than an unrelated one.\n- Prefer short highlights of the exact moment over a full match or a long compilation.\n- Copy pageTitle exactly from the search result with that url. If the title does not match what you are offering, leave it out. Never write a url from memory.\n- For generic subjects only, prefer sites with a download button: ${SAVES.slice(0, 8).join(', ')}. From pexels.com, commons.wikimedia.org and archive.org give the page of the one video or song, because its file can be saved in one tap.\n- If no clip is needed because everything is drawn as motion graphics, return an empty clips list.\nMark free as true only when the page itself states a licence that allows reuse, such as Creative Commons, public domain or the site's own free licence. Being free to watch is not enough. If unsure, free is false.\n${LANG}\n\nReply with only this JSON:\n{"songs":[{"title":"","by":"","url":"","pageTitle":"","source":"site name","free":true,"why":"one short sentence"}],"clips":[{"title":"","by":"","url":"","pageTitle":"","source":"","free":false,"why":"which moment of the edit this fills and what it shows","at":"where in the video the moment is, such as 1:24, only if the page says so"}]}`, { model: f.model, webSearch: true, signal: r.signal });
  const read = (v: unknown) => list(v).map((x) => ({ title: str(x.title, 140), by: str(x.by, 80), url: link(x.url), page: str(x.pageTitle, 200), source: str(x.source, 40), free: x.free === true, why: str(x.why, 240), at: str(x.at, 20) })).filter((x) => x.title && x.url).slice(0, 8);
  let songs: Find[] = read(j.songs), clips: Find[] = read(j.clips);
  if (songs.length || clips.length) {
    r.note?.('Checking every link');
    const all = [...songs, ...clips];
    try {
      const c = await askJson(`Check these links before a person opens them.\nThe request they are for: """${p.prompt}"""\n\n${all.map((x, i) => `${i}. ${x.url}\n   offered as: ${x.title}${x.by ? `, ${x.by}` : ''}\n   to be used for: ${x.why}`).join('\n')}\n\nLook up each url with web search. ok is true only if you found that exact url in a result and its real title is about the same thing it is offered as: the same teams, players, year, song or scene. ok is also false if it does not help the request. If you cannot find the url, ok is false.\n\nReply with only this JSON:\n{"links":[{"n":0,"pageTitle":"the real title found","ok":true}]}`, { model: f.model, webSearch: true, signal: r.signal });
      const good = new Map(list(c.links).filter((x) => x.ok === true).map((x) => [Number(x.n), str(x.pageTitle, 200)]));
      const keep = all.map((x, i) => (good.has(i) ? { ...x, page: good.get(i) || x.page, checked: true } : null));
      songs = keep.slice(0, songs.length).filter((x) => !!x); clips = keep.slice(all.length - clips.length).filter((x) => !!x);
    } catch (e) { if (r.signal.aborted) throw e; /* Shown as not checked. */ }
  }
  if (!songs.length && !clips.length) throw new AskError('invalid_json', 'No link passed the check. Search again, or skip and use your own files'); return { songs, clips };
}

const SCHEMA = `The timeline is JSON. Times are seconds.
shots: the picture, played back to back in order. Total length of the video is the sum of their dur.
  {"mediaId":"clip1" or null for a plain background,"bg":"#rrggbb","in":start time in the clip,"dur":length on the timeline,"speed":0.2-4,"zoomFrom":1-3,"zoomTo":1-3,"focusX":0-1,"focusY":0-1 (the point to keep in frame when the clip is cropped),"shake":0-1,"transition":one of ${TRANSITIONS.join('|')} (how this shot arrives),"volume":0-2 (sound of the clip itself),"ramp":one of ${RAMPS.join('|')} (speed change inside a video shot; speed is then the average),"effect":one of ${EFFECTS.join('|')}}
  pulse makes the picture jump on every beat of the music, mono is black and white, split pulls the colours apart, bars are cinema bars.
  A shot uses dur x speed seconds of its clip, so in + dur x speed must stay within the clip.
layers: drawn over the picture, later ones on top.
  {"kind":"text","start":0,"dur":2,"text":"","font":one of ${FONTS.join('|')},"size":fraction of the short side, 0.06-0.2,"color":"#rrggbb","outline":"#rrggbb" or null,"x":0-1,"y":0-1,"anim":one of ${ANIMS.join('|')}}
  {"kind":"motion","start":0,"dur":3,"name":"","template":"phone|title|score|player|counter","params":{}}
  {"kind":"motion","start":0,"dur":3,"name":"","brief":"what to draw, how it moves and when, exact words and colours, and whether the background is filled or see-through"}
  Templates, all params are strings: phone {title, app, lines "a|b|c" (rows shown inside the app), accent, color, bg "#rrggbb" or "" for see-through, ink (title colour), time} a 3D phone that spins in, wakes and opens an app, needs 3.5 s or more. title {text, font, color, bg}. score {home, away, homeScore, awayScore, note, accent, pos "top|bottom"}. player {name, detail, number, accent}. counter {from, to, prefix, suffix, label, color, bg}.
  Use a template when it is what the moment needs. Otherwise write a brief, and it will be drawn in code, 2D or 3D.
sounds: {"mediaId":"song1","start":0,"in":0,"dur":20,"volume":0.9,"role":"music|voice"} or {"sfx":one of ${SFX.join('|')},"start":1.5,"volume":0.2-0.8}
grade: {"contrast":1,"saturation":1,"brightness":1}
captions: subtitles of the speech. Return this part only if the person asked for captions or wants them changed, and only if a file has speech. They are made from the speech and follow the cuts by themselves, so never write the speech again as text layers. Style fields: {"show":true,"font":"","size":0.09,"y":0.72,"color":"#rrggbb","active":"#rrggbb" (word being spoken),"outline":"#rrggbb" or null,"box":"#rrggbb" or null,"upper":true,"words":1-8 at a time,"pop":true}`;
const TASTE = `How to make it good:
- Choose shots from the notes on what is seen in each clip. Build on stretches valued 4 and 5, leave out 1, start just before the action and end just after it, and set focusX and focusY to the subject.
- Open on the strongest moment, at full brightness from the very first frame. The first second decides whether people stay. No fade in from black and no black ending unless the person asked for it, so the video loops cleanly.
- With a song, put cuts on its beats. Use the beat times given, choose "in" of the song so its drop lands on the key moment, and remember that beat times are in song time, so timeline time = beat - in + start.
- Vary the rhythm: hold a shot before a drop, then cut fast after it. Use speed changes for a reason.
- The app moves cuts within 0.2 s of a beat exactly onto it, so aim close and do not worry about the last hundredth.
- Speed ramps are the signature of modern edits: fast-slow to arrive on a pose or hit, fast-slow-fast to hang on one moment, slow-fast to launch into the drop. Give a ramped shot 0.8 s or more and a clip with clear movement, and never one with speech.
- Most cuts are plain. Use a transition, effect or shake only where the music or action hits, and at most two kinds of each in one video, so it looks like one style.
- If someone speaks in a clip, that speech leads the edit: keep volume up, start and end shots in the pauses and never inside a word, keep sentences whole and in an order that makes sense, cut dead air and repeated takes, and put graphics and sounds on the words they belong to. The app makes quiet speech louder and lowers the music under it by itself, so give speech volume 1 and leave the music as it is.
- Loud peaks are often the shout, laugh, hit or goal. Compare them with the frames and the words.
- Sound design sells the edit: a whoosh into a move, a boom or impact on the drop, a riser before it. Two or three per ten seconds at most, never over speech.
- Few words on screen, large, inside the middle 80% of the frame. One or two fonts. Solid colours, no gradients.
- Never show the same stretch of a clip twice unless it is a deliberate replay.
- Never put text, captions or graphics over a face. Use the subject position in the notes and place words in the clear area above or below it.
- Do not hold one still picture for more than about 1.5 s while the music is at its loudest. Cut, or use another part of it.
- Use a file only for what it really shows. If a moment has no footage, do not cover it with an unrelated clip: draw it. For football that means a brief for a tactical board seen from above, with the pitch, both teams as numbered dots, the pass or shot as a moving line and the ball following it, using only facts in the request or answers.`;
const HEAR = `You cannot hear the files. The app listened for you and wrote down the speech, the loudness and the pauses, all in file time. Speech recognition is weak, so read past misheard words, and never say you listened yourself.`;
const speech = (m: Project['media'][number]) => (m.sound?.levels ? `, loudness every ${m.sound.step} s from 0 silent to 9 loudest: ${m.sound.levels}, loudest at ${m.sound.loud.join(', ') || 'no clear peak'} s, pauses: ${m.sound.pauses.map(([a, b]) => `${a}-${b}`).join(' ') || 'none'}` : m.sound ? ', the sound is silent' : '') + (m.words && !m.words.length ? ', no speech recognised' : m.words?.length ? `, speech with start times: ${m.words.slice(0, 900).map((w) => `${w.start.toFixed(1)} ${w.text}`).join(' | ')}` : '');
export const inventory = (p: Project) => p.media.map((m) => {
  if (m.kind !== 'audio') return `- ${m.id} (${m.kind}) "${m.name}" ${m.width}x${m.height}${m.kind === 'video' ? `, ${m.duration.toFixed(2)} s, sound: ${m.hasAudio ? 'yes' : 'no'}, most movement at ${m.moments?.join(', ') || 'unknown'} s` : ''}${speech(m)}${m.scenes?.length ? `\n  Seen in it, as from-to, value 1-5, subject at x,y:\n${m.scenes.map((s) => `  ${s.from}-${s.to} [${s.good}] (${s.x},${s.y}) ${s.what}`).join('\n')}` : ''}`;
  return `- ${m.id} (audio) "${m.name}" ${m.duration.toFixed(2)} s, ${m.bpm || 'unknown'} bpm, drops at ${m.drops?.join(', ') || 'none found'} s, beats: ${(m.beats ?? []).slice(0, 320).map((b) => b.toFixed(2)).join(' ') || 'none found'}${speech(m)}`;
}).join('\n') || '- No files. Build everything from backgrounds, text and motion graphics.';

const KIT = `Write JavaScript that is the body of function(kit, THREE). It must return {setup(){}, draw(ctx, t){}}; setup is optional. draw is called for any t from 0 to kit.dur, in any order, so everything must be computed from t alone. No timers, no Math.random, no DOM, no network, no images.
ctx is a 2D canvas context, already scaled, kit.w x kit.h, cleared before each call. Leave it see-through where the video should show.
kit.w, kit.h, kit.dur; kit.u = size unit, multiply pixel sizes meant for a 1080 wide frame by it.
kit.prog(t, a, b, ease) goes 0 to 1 between times a and b. Eases: kit.ease.out, in, inOut, back, spring, linear. kit.lerp(a, b, x), kit.clamp(x, min, max), kit.rand(seed) gives a fixed 0-1.
kit.font(name, px, weight) returns a font string. kit.fit(ctx, text, maxWidth, px, name) sets the largest font up to px that fits and returns its size. Fonts: ${FONTS.join(', ')}.
3D: const {scene, camera} = kit.stage() gives a lit scene, camera at z 12 with a 32 degree view. Build meshes in setup, move them in draw, then call kit.render3D(ctx).
const ph = kit.phone((x, w, h, t) => {...paint the screen on a 540 x 1130 2D canvas...}, "#2a2b2e") makes a detailed 3D phone 6 units tall in the scene. Move ph.group, and call ph.update(t) before kit.render3D(ctx).
Aim for the finish of a studio title sequence: strong hierarchy, overlapping timing with eased starts and settles, an exit in the last 0.3 s, solid colours, no gradients, no glow, no purple. Never cover the frame with black to fade in or out unless the brief says so. Keep it fast: under 300 shapes a frame.`;
function readCode(text: string) { const f = [...text.matchAll(/```(?:js|javascript)?\s*([\s\S]*?)```/g)].map((m) => m[1]).sort((a, b) => b.length - a.length)[0]; return (f ?? text).trim(); }

/** Writes one motion graphic, runs it, shows Claude the frames and lets it correct itself once. */
async function drawGraphic(p: Project, l: MotionLayer, brief: string, f: Flow, r: Run): Promise<MotionLayer> {
  const job = `${KIT}\n\nDraw this graphic for a ${p.width} x ${p.height} video. kit.dur is ${l.dur}.\nBrief: ${brief}\nThe video: ${p.prompt}\n`;
  let next: MotionLayer = { ...l, template: null, code: readCode(await ask(`${job}\nReply with only the code in one code block.`, { model: f.model, signal: r.signal })) };
  const solo = (x: MotionLayer): Project => ({ ...p, shots: [{ id: 's', mediaId: null, bg: '#7d8286', in: 0, dur: x.dur, speed: 1, zoomFrom: 1, zoomTo: 1, focusX: 0.5, focusY: 0.5, shake: 0, transition: 'cut', volume: 0, ramp: 'none', effect: 'none' }], layers: [{ ...x, start: 0 }], sounds: [] });
  const see = (x: MotionLayer) => stills(solo(x), [0.06, 0.2, 0.4, 0.6, 0.8, 0.96].map((k) => k * x.dur), () => undefined);
  const first = await see(next), max = await images();
  if (first.errors.length || max) {
    const reply = await ask(`${job}\nYour code:\n\`\`\`js\n${next.code}\n\`\`\`\n${first.errors.length ? `It failed: ${first.errors.join('; ')}\nFix it.` : 'The image shows its frames, labelled with their time, on a grey stand-in for the video. Check for text cut off or overlapping, empty frames, weak composition and motion that does not match the brief. If it is good, reply with only OK.'}\nTo change it, reply with only the full corrected code in one code block.`, { model: f.model, signal: r.signal, images: first.errors.length ? [] : [first.sheet] });
    if (/draw/.test(reply)) { const fixed = { ...next, code: readCode(reply) }, again = await see(fixed); if (!again.errors.length || first.errors.length) next = fixed; }
  }
  return next;
}
/** Applies a plan, then draws any graphics it asked for in words. */
async function realise(p: Project, plan: Record<string, unknown>, f: Flow, r: Run) {
  const briefs = new Map<string, string>();
  if (Array.isArray(plan.layers)) plan.layers = list(plan.layers).map((l) => { const id = typeof l.id === 'string' && l.id ? l.id : uid(), brief = str(l.brief, 2000); if (l.kind === 'motion' && brief) briefs.set(id, brief); return { ...l, id }; });
  let next = applyPlan(p, plan); const failed: string[] = []; let n = 0;
  const jobs = next.layers.filter((l): l is MotionLayer => l.kind === 'motion' && briefs.has(l.id));
  const work = async () => { for (let l = jobs.shift(); l; l = jobs.shift()) { const id = l.id; r.note?.(`Drawing ${l.name}`); try { const done = await drawGraphic(next, l, briefs.get(id)!, f, r); next = { ...next, layers: next.layers.map((x) => (x.id === id ? { ...done, start: x.start, dur: x.dur } : x)) }; } catch (e) { if (r.signal.aborted || (e instanceof AskError && ['rate_limited', 'not_granted'].includes(e.code))) throw e; failed.push(l.name); } n++; } };
  await Promise.all([work(), work()]);
  // Drop graphics that have nothing to draw rather than leave dead items on the timeline.
  next = { ...next, layers: next.layers.filter((l) => l.kind !== 'motion' || l.template || (l.code && !broken.has(keyOf(l, next.width, next.height)))) };
  return { project: next, failed, drawn: n };
}
const compact = (p: Project) => JSON.stringify({ shots: p.shots, layers: p.layers.map((l) => (l.kind === 'motion' ? { ...l, code: undefined, drawnInCode: !!l.code } : l)), sounds: p.sounds, grade: p.grade, captions: p.captions ?? undefined }, (_, v) => (typeof v === 'number' ? +v.toFixed(3) : v));

export async function build(p: Project, f: Flow, files: Files, r: Run) {
  r.note?.('Looking at your clips');
  const max = await images(), sheets = await contactSheets(p.media, files, max);
  r.note?.('Planning the cut');
  const plan = await askJson(`You are an excellent video editor. Make the finished edit as a timeline.\n${about(p, f)}\n${decided(f)}\n\n${HEAR}\nFiles:\n${inventory(p)}\n${sheets.length ? 'The images show six frames of each clip, labelled with the clip id and time.\n' : ''}\n${SCHEMA}\n\n${TASTE}\n\nReply with only JSON: {"name":"short title","shots":[],"layers":[],"sounds":[],"grade":{},"captions":{},"note":"two sentences telling the person what you made"}\n${LANG}`, { model: f.model, signal: r.signal, images: sheets, effort: 'high' });
  let { project, failed } = await realise(p, plan, f, r), note = str(plan.note, 600);
  if (!duration(project)) throw new AskError('invalid_json', 'Claude sent an empty timeline. Try again');
  // A dark opening loses people and a black ending breaks the loop, unless that was the wish.
  const faded = /fade|karar(arak|ma|s|t)|black (screen|start|end|intro|outro)|siyah ekran/i.test([p.prompt, f.skill?.rules, ...Object.values(f.answers)].join(' ')), tidy = async () => { if (!/off.?beat/i.test(p.prompt)) project = snapCuts(project).project; if (faded) return 0; try { const t = await tidyEdges(project, files); project = t.project; return t.dark; } catch (e) { console.warn(e); return 0; } };
  r.note?.('Checking the result'); const dark = await tidy();
  if (max) {
    const total = duration(project), starts = shotStarts(project.shots), some = (all: number[]) => { const m = [...new Set(all)].filter((t) => t < total).sort((a, b) => a - b); return m.length > 18 ? Array.from({ length: 18 }, (_, i) => m[Math.floor((i * m.length) / 18)]) : m; }, words = some(project.layers.map((l) => l.start + l.dur * 0.5)), cuts = some(starts.map((s, i) => s + project.shots[i].dur * 0.5)), both = max > 1 ? [cuts, words].filter((x) => x.length) : [some([...cuts, ...words])];
    try {
      const checks: Blob[] = []; for (const t of both) checks.push((await stills(project, t, files)).sheet);
      const fix = await askJson(`You are checking your own edit before the person sees it.\n${about(p, f)}\n${decided(f)}\n\n${HEAR}\nFiles:\n${inventory(p)}\n\n${SCHEMA}\n\nThe timeline now:\n${compact(project)}\n\nThe images show finished frames with their times${both.length > 1 ? ': first the middle of each shot, then each text and graphic while it is on screen' : ''}. ${dark ? `The video opens dark for the first ${dark} s. Make its first frame bright: use a brighter shot or remove what darkens it. ` : ''}Look at every frame with words: if they cover any part of a face, move them with x and y to a clear area. Look for subjects cropped out (change focusX, focusY or zoom), text that is unreadable, covered or clashing, empty or black frames, and repeated moments. Fix only real problems.\n\nReply with only JSON. {"ok":true} if it is good. Otherwise return the full corrected list for each part that changes, keeping the id of everything you keep: {"shots":[],"layers":[]}`, { model: f.model, signal: r.signal, images: checks });
      if (fix.ok !== true) { const again = await realise(project, fix, f, r); if (duration(again.project) > total * 0.5) { project = again.project; await tidy(); } }
    } catch (e) { if (r.signal.aborted) throw e; /* The first cut is still good to use. */ }
  }
  if (failed.length) note += `\nCould not draw: ${failed.join(', ')}.`;
  return { project, note };
}
export async function change(p: Project, f: Flow, request: string, at: number, files: Files, r: Run) {
  r.note?.('Reading the timeline'); const max = await images(), sheets = max && p.media.some((m) => m.kind !== 'audio') ? await contactSheets(p.media, files, Math.min(2, max)) : [];
  r.note?.('Working on it');
  const j = await askJson(`You are a video editor changing an edit the person already has.\n${about(p, f)}\n${decided(f)}\n\n${HEAR}\nFiles:\n${inventory(p)}\n\n${SCHEMA}\n\nThe timeline now:\n${compact(p)}\n\nEarlier messages:\n${f.chat.slice(-6).map((c) => `${c.who}: ${c.text}`).join('\n') || 'none'}\n\nThe playhead is at ${at.toFixed(2)} s. The person asks: """${request}"""\n\n${TASTE}\n\nChange only what they asked for. Return the full list for each part that changes, keep the id of everything you keep, and leave out parts that stay the same. To redraw a graphic that is drawn in code, keep its id and add a "brief".\n\nReply with only JSON: {"reply":"one or two sentences on what you changed, or a question if you cannot tell what they want","shots":[],"layers":[],"sounds":[],"grade":{},"captions":{}}\n${LANG}`, { model: f.model, signal: r.signal, images: sheets });
  const { project, failed } = await realise(p, j, f, r);
  return { project: p.shots.length && !project.shots.length ? p : project, reply: (str(j.reply, 800) || 'Done') + (failed.length ? `\nCould not draw: ${failed.join(', ')}.` : '') };
}

/** Corrects misheard words without moving them in time. */
export async function fixSpelling(p: Project, f: Flow, r: Run) {
  const all = p.media.flatMap((m) => (m.words ?? []).map((w, i) => ({ id: m.id, i, text: w.text }))).slice(0, 3000);
  const j = await askJson(`These are the words of a video, written down by speech recognition, in order. Language: ${p.media.find((m) => m.lang)?.lang === 'tr' ? 'Turkish' : 'English'}. The video: ${p.prompt || p.name}\n\n${all.map((w, n) => `${n}:${w.text}`).join(' ')}\n\nThe recognition is weak, so expect wrong words that only sound like the right ones. Correct spelling, names, capitals, punctuation and every misheard word that the context makes clear. If you cannot tell what was said, leave the word. Do not rephrase, translate or change what was said. Each number stays one entry. Return only the entries that change, and nothing if all are right.\n\nReply with only this JSON:\n{"fix":{"12":"corrected"}}`, { model: f.model, signal: r.signal, effort: 'low' });
  const fix = new Map(Object.entries((j.fix ?? {}) as object).flatMap(([n, v]) => { const w = all[Number(n)], t = str(v, 60); return w && t ? [[`${w.id}/${w.i}`, t] as const] : []; }));
  return p.media.map((m) => (m.words ? { ...m, words: m.words.map((w, i) => ({ ...w, text: fix.get(`${m.id}/${i}`) ?? w.text })) } : m));
}
